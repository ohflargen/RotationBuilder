local ADDON, ns = ...

-- Group healing panel: one row per party member with a health bar and the
-- heals that fit how hurt they are, lit left to right as their health drops
-- (Renew, then Heal, then Flash Heal, then Power Word: Shield). Click a row
-- to cast on that person: the buttons are the game's secure unit buttons,
-- the same click-casting healing addons use.
--
-- This client hides health from addons in combat. When it does, the panel
-- doesn't do the maths itself: the health bar takes the hidden value
-- directly, and each heal icon's "below X%" check is handed to the game as
-- a step curve (the same trick as the potion reminder). Out of combat, or
-- if Forever shows health after all, it reads the numbers.
--
-- Built from the Icy Veins WoW Forever Holy/Discipline healing priorities:
-- Shield to buy time, Lesser Heal/Heal as the main heal, Greater Heal for
-- big hits, Renew for chip damage, Flash Heal in emergencies, dispels when
-- needed. The thresholds are a starting point (/rb heal <tier> <percent>).

local H = {}
ns.Healer = H

local fmt = string.format

-- Per class: the heal tiers (lit left to right as health drops) and the
-- click bindings. Spell lists: the first one you know is used (best first);
-- casting is by name, so you always get your highest rank.
--   click  which mouse button casts it (also shown on the icon)
--   skipMine  hidden while your own buff of this name is on them (Renew)
--   blockAura hidden while they have this debuff (Weakened Soul)
H.CLASSES = {
	PRIEST = {
		tiers = {
			{ key = "renew", ids = { 139 }, pct = 90, click = "type2", skipMine = 139,
				note = "Renew: for chip damage, or to top someone up while you move. Not while your Renew is already on them." },
			{ key = "heal", ids = { 2060, 2054, 2050 }, pct = 70, click = "type1",
				note = "Your main heal (Lesser Heal, then Heal at 16, Greater Heal at 40): slow but the most healing for your mana." },
			{ key = "flash", ids = { 2061 }, pct = 45, click = "shift-type1",
				note = "Flash Heal: fast but expensive. For emergencies, when a slow heal would land too late." },
			{ key = "shield", ids = { 17 }, pct = 30, click = "shift-type2", blockAura = 6788,
				note = "Power Word: Shield: buys time to get a heal off. Not while Weakened Soul is on them. Also good on the tank as the pull starts." },
		},
		clicks = {
			{ attr = "type3", ids = { 527 }, label = "Middle", note = "Dispel Magic" },
			{ attr = "ctrl-type1", ids = { 552, 528 }, label = "Ctrl-Left", note = "Abolish / Cure Disease" },
		},
	},
}

local CLICK_LABEL = {
	["type1"] = "Left", ["shift-type1"] = "Shift-Left", ["ctrl-type1"] = "Ctrl-Left",
	["type2"] = "Right", ["shift-type2"] = "Shift-Right", ["type3"] = "Middle",
}
local CLICK_SHORT = { ["type1"] = "L", ["shift-type1"] = "⇧L", ["type2"] = "R", ["shift-type2"] = "⇧R" }

local UNITS = { "player", "party1", "party2", "party3", "party4" }
local ROW_W, ROW_H, ICON, GAP, PAD = 150, 22, 20, 3, 6

local panel, rows = nil, {}
local pending -- secure changes waiting for combat to end

local function R(v) return v ~= nil and ns.Readable(v) end
local function Num(v) if R(v) and type(v) == "number" then return v end end
local function InCombat() return InCombatLockdown() end

local function Class()
	local _, c = UnitClass("player")
	return c
end

function H.Data() return H.CLASSES[Class() or ""] end

local function Settings()
	ns.db.heal = ns.db.heal or {}
	local s = ns.db.heal
	s.point = s.point or { "LEFT", "LEFT", 40, 0 }
	s.pct = s.pct or {}
	return s
end

-- Threshold for a tier (your setting, else the default).
function H.Threshold(tier) return Settings().pct[tier.key] or tier.pct end

-- First spell of the list you know, and its name.
local function Best(ids)
	for _, id in ipairs(ids) do
		if ns.Profiles.Knows(id) then return id, ns.SpellName(id) end
	end
end
H.Best = Best

---------------------------------------------------------------------------
-- Reads (guarded: anything hidden comes back nil)
---------------------------------------------------------------------------

-- Health percent, or nil when hidden.
local function HealthPct(unit)
	local cur, max = Num(UnitHealth(unit)), Num(UnitHealthMax(unit))
	if cur and max and max > 0 then return cur / max * 100 end
end
H.HealthPct = HealthPct

-- Is an aura of this name on the unit? true/false, nil when hidden.
local function HasAura(unit, filter, name)
	for i = 1, 40 do
		local aName
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
			if not ok then return nil end
			if not a then return false end
			aName = a.name
		elseif UnitAura then
			local ok, n = pcall(UnitAura, unit, i, filter)
			if not ok then return nil end
			if n == nil then return false end
			aName = n
		else
			return nil
		end
		if not R(aName) then return nil end
		if aName == name then return true end
	end
	return false
end
H.HasAura = HasAura

-- A debuff you can dispel? Returns its type ("Magic", "Disease", ...),
-- false, or nil when hidden.
local function Dispellable(unit)
	for i = 1, 40 do
		local name, kind
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|RAID")
			if not ok then return nil end
			if not a then return false end
			name, kind = a.name, a.dispelName
		elseif UnitAura then
			local ok, n, _, _, k = pcall(UnitAura, unit, i, "HARMFUL|RAID")
			if not ok then return nil end
			if n == nil then return false end
			name, kind = n, k
		else
			return nil
		end
		if not R(name) then return nil end
		if R(kind) and kind then return kind end
		return "Magic"
	end
	return false
end

-- Step curve: alpha 1 below pct, 0 above (the game evaluates it).
local curves = {}
local function StepCurve(pct)
	if curves[pct] ~= nil then return curves[pct] or nil end
	local c = false
	if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
		local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
		if ok and curve then
			if Enum and Enum.LuaCurveType then pcall(curve.SetType, curve, Enum.LuaCurveType.Step) end
			local ok1 = pcall(curve.AddPoint, curve, 0, CreateColor(1, 1, 1, 1))
			local ok2 = pcall(curve.AddPoint, curve, pct / 100, CreateColor(1, 1, 1, 0))
			if ok1 and ok2 then c = curve end
		end
	end
	curves[pct] = c
	return c or nil
end

-- How to show a tier icon for this unit: "show", "hide", or a (hidden)
-- colour whose alpha the game decides. Also returns how it was decided.
function H.TierState(unit, tier)
	local thr = H.Threshold(tier)
	local pct = HealthPct(unit)
	if pct then return (pct < thr) and "show" or "hide", "read" end
	local curve = StepCurve(thr)
	if curve and UnitHealthPercent then
		local ok, color = pcall(UnitHealthPercent, unit, true, curve)
		if ok and color then return color, "curve" end
	end
	return "hide", "hidden"
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local function ApplyState(icon, state)
	if state == "show" then icon:SetVertexColor(1, 1, 1, 1); icon:Show(); return end
	if state == "hide" then icon:Hide(); return end
	icon:Show()
	local ok = pcall(function() local _, _, _, a = state:GetRGBA(); icon:SetVertexColor(1, 1, 1, a) end)
	if not ok then icon:Hide() end
end

local function ClassColor(unit)
	local _, c = UnitClass(unit)
	local cc = c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
	if cc then return cc.r, cc.g, cc.b end
	return 0.2, 0.8, 0.2
end

-- Secure click bindings for one row (out of combat only).
local function ApplyClicks(b)
	local data = H.Data()
	if not data then return end
	local function set(attr, ids)
		local _, name = Best(ids)
		local spellAttr = attr:gsub("type", "spell")
		b:SetAttribute(attr, name and "spell" or nil)
		b:SetAttribute(spellAttr, name)
	end
	for _, tier in ipairs(data.tiers) do set(tier.click, tier.ids) end
	for _, c in ipairs(data.clicks) do set(c.attr, c.ids) end
end

local function RowTooltip(self)
	local data = H.Data()
	if not data then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(UnitName(self.unit) or self.unit)
	local pct = HealthPct(self.unit)
	if pct then GameTooltip:AddLine(fmt("Health %.0f%%", pct), 1, 1, 1) end
	GameTooltip:AddLine("Click to heal:", 1, 0.82, 0)
	for _, tier in ipairs(data.tiers) do
		local _, name = Best(tier.ids)
		if name then GameTooltip:AddDoubleLine(CLICK_LABEL[tier.click], fmt("%s (lights up below %d%%)", name, H.Threshold(tier)), 0.6, 0.8, 1, 1, 1, 1) end
	end
	for _, c in ipairs(data.clicks) do
		local _, name = Best(c.ids)
		if name then GameTooltip:AddDoubleLine(c.label, name, 0.6, 0.8, 1, 1, 1, 1) end
	end
	GameTooltip:Show()
end

local function IconTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.spellID then ns.SetStepTooltip(GameTooltip, self.spellID) end
	if self.tier then
		GameTooltip:AddLine(fmt("%s-click the row. Lights up below %d%% health.", CLICK_LABEL[self.tier.click], H.Threshold(self.tier)), 0.6, 0.8, 1, true)
		GameTooltip:AddLine(self.tier.note, 0.6, 0.8, 1, true)
	end
	GameTooltip:Show()
end

local function CreateRow(i, unit)
	local template = "SecureUnitButtonTemplate"
	local b = CreateFrame("Button", "RotationBuilderHealRow" .. i, panel, template)
	b.unit = unit
	b:SetSize(ROW_W, ROW_H)
	b:SetAttribute("unit", unit)
	b:RegisterForClicks("AnyUp", "AnyDown")

	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0, 0, 0, 0.5)

	b.bar = CreateFrame("StatusBar", nil, b)
	b.bar:SetPoint("TOPLEFT", 1, -1)
	b.bar:SetPoint("BOTTOMRIGHT", -1, 1)
	b.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	b.bar:SetMinMaxValues(0, 1)
	b.bar:SetValue(1)

	b.name = b.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.name:SetPoint("LEFT", 4, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetWidth(ROW_W - 44)
	b.pct = b.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.pct:SetPoint("RIGHT", -4, 0)

	b.dispel = b:CreateTexture(nil, "OVERLAY")
	b.dispel:SetSize(10, ROW_H - 4)
	b.dispel:SetPoint("LEFT", b, "RIGHT", 2, 0)
	b.dispel:Hide()

	b.icons = {}
	local data = H.Data()
	for t, tier in ipairs(data and data.tiers or {}) do
		local f = CreateFrame("Frame", nil, b)
		f:SetSize(ICON, ICON)
		f:SetPoint("LEFT", b, "RIGHT", 14 + (t - 1) * (ICON + GAP), 0)
		f.tex = f:CreateTexture(nil, "ARTWORK")
		f.tex:SetAllPoints()
		f.tier = tier
		f:EnableMouse(true)
		f:SetScript("OnEnter", IconTooltip)
		f:SetScript("OnLeave", GameTooltip_Hide)
		b.icons[t] = f
	end

	b:SetScript("OnEnter", RowTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	ApplyClicks(b)
	-- The game shows/hides each row as the party changes, also in combat.
	if RegisterUnitWatch then RegisterUnitWatch(b) end
	return b
end

-- Redraw one row from the unit's current state.
local function UpdateRow(b)
	local unit = b.unit
	if not UnitExists(unit) then return end
	local data = H.Data()
	b.name:SetText(UnitName(unit) or unit)
	b.bar:SetStatusBarColor(ClassColor(unit))
	-- Health bar: the game accepts a hidden value here.
	pcall(function()
		b.bar:SetMinMaxValues(0, UnitHealthMax(unit))
		b.bar:SetValue(UnitHealth(unit))
	end)
	local pct = HealthPct(unit)
	b.pct:SetText(pct and fmt("%.0f%%", pct) or "")
	if not pct and UnitHealthPercent then
		pcall(function() b.pct:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true) * 100) end)
	end

	local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)
	local offline = UnitIsConnected and not UnitIsConnected(unit)
	if dead or offline then b.pct:SetText(dead and "dead" or "offline") end

	-- Out of range: faded.
	local inRange = true
	if UnitInRange and unit ~= "player" then
		local ok, r, checked = pcall(UnitInRange, unit)
		if ok and R(r) and R(checked) and checked then inRange = r and true or false end
	end
	b:SetAlpha((inRange and not dead and not offline) and 1 or 0.45)

	-- Heal tiers
	for t, tier in ipairs(data and data.tiers or {}) do
		local f = b.icons[t]
		local id = Best(tier.ids)
		f.spellID = id
		if not id or dead or offline then
			f:Hide()
		else
			f.tex:SetTexture(ns.SpellIcon(id))
			f:Show()
			local skip = (tier.skipMine and HasAura(unit, "HELPFUL|PLAYER", ns.SpellName(tier.skipMine)) == true)
				or (tier.blockAura and HasAura(unit, "HARMFUL", ns.SpellName(tier.blockAura)) == true)
			ApplyState(f.tex, skip and "hide" or (H.TierState(unit, tier)))
		end
	end

	-- Dispel badge
	local kind = not dead and Dispellable(unit)
	if kind then
		local c = (DebuffTypeColor and DebuffTypeColor[kind]) or { r = 0.2, g = 0.6, b = 1 }
		b.dispel:SetColorTexture(c.r, c.g, c.b, 1)
		b.dispel:Show()
	else
		b.dispel:Hide()
	end
end

function H.Update()
	if not panel or not panel:IsShown() then return end
	for _, b in ipairs(rows) do UpdateRow(b) end
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

local function SavePosition()
	local point, _, relPoint, x, y = panel:GetPoint(1)
	Settings().point = { point, relPoint, x, y }
end

local function Create()
	local s = Settings()
	panel = CreateFrame("Frame", "RotationBuilderHealer", UIParent)
	panel:SetFrameStrata("MEDIUM")
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", function(self) if not s.locked and not InCombat() then self:StartMoving() end end)
	panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
	panel.bg = panel:CreateTexture(nil, "BACKGROUND")
	panel.bg:SetAllPoints()
	panel.bg:SetColorTexture(0, 0, 0, 0.25)

	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	panel.title:SetPoint("TOPLEFT", PAD, -4)
	panel.title:SetText("Healing")

	-- Column headings over the heal icons: which click casts each one.
	local data = H.Data()
	panel.heads = {}
	for t, tier in ipairs(data and data.tiers or {}) do
		local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		fs:SetPoint("TOP", panel, "TOPLEFT", PAD + ROW_W + 14 + (t - 1) * (ICON + GAP) + ICON / 2, -4)
		fs:SetText(CLICK_SHORT[tier.click] or "")
		panel.heads[t] = fs
	end

	for i, unit in ipairs(UNITS) do
		local b = CreateRow(i, unit)
		b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -18 - (i - 1) * (ROW_H + 3))
		rows[i] = b
	end
	local n = #(data and data.tiers or {})
	panel:SetSize(PAD * 2 + ROW_W + 14 + n * (ICON + GAP), 18 + #UNITS * (ROW_H + 3) + PAD)
	panel:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
	panel:SetScale(s.scale or 1)
	panel:Hide()

	-- Range changes don't fire events: a light refresh while shown.
	local acc = 0
	panel:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc >= 0.25 then acc = 0; H.Update() end
	end)
end

-- Shown? Your choice (/rb heal), else automatically while you're in a group.
local function Wanted()
	if not H.Data() then return false end
	local s = Settings()
	if s.shown ~= nil then return s.shown end
	return IsInGroup and IsInGroup() or false
end

-- Apply visibility and click bindings. Secure frames can't change in
-- combat: anything asked for then waits until it ends.
function H.Refresh()
	if not H.Data() then return end
	if InCombat() then pending = true; return end
	pending = false
	if not panel then Create() end
	for _, b in ipairs(rows) do ApplyClicks(b) end
	panel:SetShown(Wanted())
	panel:EnableMouse(not Settings().locked)
	H.Update()
end

function H.Toggle()
	local s = Settings()
	s.shown = not (panel and panel:IsShown())
	if InCombat() then
		ns.Print("Healing panel: changes after combat.")
	end
	H.Refresh()
	return s.shown
end

function H.SetThreshold(key, pct)
	local data = H.Data()
	for _, tier in ipairs(data and data.tiers or {}) do
		if tier.key == key then
			Settings().pct[key] = pct
			H.Update()
			return true
		end
	end
	return false
end

-- What this client lets the panel read, for /rb heal test.
function H.Diagnostics()
	local lines = { "|cffffd100Healing panel: what the game lets it read|r", "" }
	local function yes(b) return b and "|cff40ff40yes|r" or "|cffff8040no|r" end
	local inCombat = InCombat()
	lines[#lines + 1] = "In combat right now: " .. yes(inCombat)
	lines[#lines + 1] = "Your health as a number: " .. yes(HealthPct("player") ~= nil)
	local data = H.Data()
	if data then
		local _, how = H.TierState("player", data.tiers[1])
		lines[#lines + 1] = "Heal icons decided by: " .. (how == "read" and "reading health"
			or how == "curve" and "the game (health hidden, curve works)" or "|cffff8040nothing: health hidden and no curve support|r")
	end
	lines[#lines + 1] = "Your buffs readable: " .. yes(HasAura("player", "HELPFUL", "?") ~= nil)
	lines[#lines + 1] = "Click-casting buttons: " .. yes(rows[1] ~= nil)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "Run this once out of combat and once in combat (e.g. fighting a training dummy or a mob)."
	return lines
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_ENABLED" then
		if pending then H.Refresh() end
	elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "SPELLS_CHANGED" then
		H.Refresh()
	else
		H.Update()
	end
end)

function H.Init()
	if not H.Data() then return end
	for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
		"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_AURA", "UNIT_CONNECTION" }) do
		pcall(events.RegisterEvent, events, e)
	end
	H.Refresh()
end

function H.Widgets() return panel, rows end -- (for the tests)
