local ADDON, ns = ...

-- Boss-mod style warnings, with nothing to set up: big text in the middle
-- of the screen (and a sound) when you should act right now.
--
--   TAUNT!   you're tanking in a group and an enemy that's fighting you
--            turns on someone else (and your taunt is ready)
--   STOP!    an enemy casting at you (or your target) starts a cast: Shield
--            Bash, Pummel, Hammer of Justice, Kick... whichever is ready
--   DISPEL!  someone in your group gets a debuff you can remove
--
-- How it sees this on a client that hides so much in combat (the same ways
-- Deadly Boss Mods does): the game reports every visible enemy's casts
-- (target and nameplates), "is this the same unit?" checks still work in
-- combat (who an enemy is attacking), and an aura filter can ask for
-- "debuffs I can dispel". Threat numbers aren't needed.
--
-- /rb alerts           a sample of each, plus what this client lets it see
-- /rb alerts on|off    switch them on / off
-- /rb alerts sound     sound on / off

local A = {}
ns.Alerts = A

local fmt = string.format
local FADE = 0.5                -- seconds of fading after the hold
local REPEAT = { taunt = 4, stop = 2, dispel = 6 } -- don't repeat the same alert sooner

-- Taunts (rank 1 IDs; any rank counts) and the spells that remove each debuff type.
A.TAUNTS = {
	WARRIOR = { 355, 694 },  -- Taunt, Mocking Blow
	DRUID = { 6795 },        -- Growl
	PALADIN = { 20271 },     -- Judgement: taunts with Seal of Fury up (WoW Forever)
}
-- A taunt that only works with this Seal on: not known -> no taunt; not up
-- -> the alert says to put it on first.
A.TAUNT_SEAL = { PALADIN = 1311649 } -- Seal of Fury
-- Spells that stop a cast (interrupts and stuns), best first.
A.SHIELD_BASH = 72
A.STOPS = {
	WARRIOR = { 72, 6552, 12809 },   -- Shield Bash, Pummel (Berserker Stance), Concussion Blow
	PALADIN = { 853 },               -- Hammer of Justice
	ROGUE = { 1766, 1776 },          -- Kick, Gouge
	MAGE = { 2139 },                 -- Counterspell
	SHAMAN = { 8042 },               -- Earth Shock
	DRUID = { 5211 },                -- Bash (bear)
}
A.DISPELS = {
	PRIEST = { Magic = { 527 }, Disease = { 552, 528 } },
	PALADIN = { Magic = { 4987 }, Poison = { 4987, 1152 }, Disease = { 4987, 1152 } },
	DRUID = { Curse = { 2782 }, Poison = { 2893, 8946 } },
	MAGE = { Curse = { 475 } },
	SHAMAN = { Poison = { 526 }, Disease = { 2870 } },
}
local TANK_FORMS = { 71, 5487, 9634 }    -- Defensive Stance, Bear Form, Dire Bear Form
local TANK_AURAS = { 25780, 1311649 }    -- Righteous Fury, Seal of Fury

local COLORS = { taunt = { 1, 0.25, 0.2 }, stop = { 1, 0.6, 0.1 }, dispel = { 0.75, 0.45, 1 } }

local function R(v) return v ~= nil and ns.Readable(v) end

local function Settings()
	ns.db.alerts = ns.db.alerts or {}
	local s = ns.db.alerts
	if s.enabled == nil then s.enabled = true end
	if (s.v or 0) < 2 then -- v2: quiet and smaller by default (the raid warning was too loud)
		s.v, s.sound = 2, false
	end
	s.size = s.size or 100      -- percent
	s.alpha = s.alpha or 80     -- percent
	s.hold = s.hold or 1.5      -- seconds
	s.off = s.off or {}         -- [kind] = true: that kind switched off
	return s
end

local function Class()
	local _, c = UnitClass("player")
	return c
end

-- What this client let us see, for /rb alerts test.
A.seen = { casts = 0, castsAtMe = 0, targetChecks = 0, targetHidden = 0 }

---------------------------------------------------------------------------
-- Display
---------------------------------------------------------------------------

local frame, lines, moving = nil, {}, false

local function Place()
	local s = Settings()
	frame:ClearAllPoints()
	local p = s.point
	if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
	frame:SetScale(s.size / 100)
end

local function CreateDisplay()
	frame = CreateFrame("Frame", "RotationBuilderAlerts", UIParent)
	frame:SetSize(420, 72)
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) if moving then self:StartMoving() end end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p1, _, p2, x, y = self:GetPoint()
		Settings().point = { p1, p2, x, y }
	end)
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.4)
	frame.bg = bg
	bg:Hide()
	for i = 1, 3 do
		local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		fs:SetPoint("TOP", frame, "TOP", 0, -4 - (i - 1) * 22)
		if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
		fs:Hide()
		lines[i] = { fs = fs, kind = nil, at = 0 }
	end
	Place()
	frame:SetScript("OnUpdate", function()
		if moving then return end
		local s = Settings()
		local hold, top = s.hold, s.alpha / 100
		local now, any = GetTime(), false
		for _, l in ipairs(lines) do
			if l.kind then
				local age = now - l.at
				if age > hold + FADE then
					l.kind = nil
					l.fs:Hide()
				else
					l.fs:SetAlpha(top * (age > hold and (1 - (age - hold) / FADE) or 1))
					any = true
				end
			end
		end
		if not any then frame:Hide() end
	end)
end

local last = {} -- [kind .. key] = time shown

-- Show an alert. kind: taunt / stop / dispel; key: what it's about (so the
-- same mob or player doesn't repeat it every moment).
function A.Show(kind, text, key)
	local s = Settings()
	if not s.enabled or s.off[kind] then return false end
	local now = GetTime()
	local id = kind .. ":" .. tostring(key or "")
	if last[id] and now - last[id] < (REPEAT[kind] or 3) then return false end
	last[id] = now
	if not frame then CreateDisplay() end
	-- Same kind already up: replace it; else the oldest line.
	local slot
	for _, l in ipairs(lines) do if l.kind == kind then slot = l end end
	if not slot then
		for _, l in ipairs(lines) do if not l.kind then slot = l; break end end
	end
	if not slot then
		slot = lines[1]
		for _, l in ipairs(lines) do if l.at < slot.at then slot = l end end
	end
	local c = COLORS[kind] or { 1, 1, 1 }
	slot.kind, slot.at = kind, now
	slot.fs:SetText(text)
	slot.fs:SetTextColor(c[1], c[2], c[3])
	slot.fs:SetAlpha(s.alpha / 100)
	slot.fs:Show()
	frame:Show()
	if s.sound and PlaySound and SOUNDKIT then -- a soft click, not the raid warning
		local kit = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.U_CHAT_SCROLL_BUTTON
		if kit then pcall(PlaySound, kit, "SFX") end
	end
	A.lastText = text
	return true
end

---------------------------------------------------------------------------
-- Checks
---------------------------------------------------------------------------

local function Known(ids)
	for _, id in ipairs(ids or {}) do
		if ns.Profiles.Knows(id) then return id end
	end
end

-- Ready to cast now? (Unknown cooldowns count as ready.)
local function Ready(id)
	if not id then return false end
	local T = ns.Tracker
	return not (T.OnCooldown and T.OnCooldown(id))
end

local function InGroup() return IsInGroup and IsInGroup() or false end

-- true / false, or nil when the game hides the answer.
local function Same(a, b)
	local ok, v = pcall(UnitIsUnit, a, b)
	if not ok or not R(v) then return nil end
	return v and true or false
end

-- Are you the tank? Tank stance/form/aura, or the group role.
function A.Tanking()
	if UnitGroupRolesAssigned then
		local ok, role = pcall(UnitGroupRolesAssigned, "player")
		if ok and R(role) and role == "TANK" then return true end
	end
	if GetShapeshiftForm and GetShapeshiftFormInfo then
		local ok, form = pcall(GetShapeshiftForm)
		if ok and R(form) and type(form) == "number" and form > 0 then
			local _, _, _, sid = GetShapeshiftFormInfo(form)
			if sid then
				local name = ns.SpellName(sid)
				for _, t in ipairs(TANK_FORMS) do
					if ns.SpellName(t) == name then return true end
				end
			end
		end
	end
	for _, a in ipairs(TANK_AURAS) do
		if ns.Healer and ns.Healer.HasAura("player", "HELPFUL", ns.SpellName(a)) == true then return true end
	end
	return false
end

-- Group members other than you (the units an enemy might turn to).
local function Victim(unit)
	local tt = unit .. "target"
	if not UnitExists(tt) then return nil end
	A.seen.targetChecks = A.seen.targetChecks + 1
	local me = Same(tt, "player")
	if me == nil then A.seen.targetHidden = A.seen.targetHidden + 1; return nil end
	if me then return "me" end
	for i = 1, 4 do
		local p = "party" .. i
		if UnitExists(p) and Same(tt, p) then return p end
	end
end

local function EnemyUnits()
	local out = {}
	if UnitExists("target") then out[#out + 1] = "target" end
	for i = 1, 40 do
		local u = "nameplate" .. i
		if UnitExists(u) then out[#out + 1] = u end
	end
	return out
end

local function Hostile(unit)
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok or not R(can) or not can then return false end
	local ok2, dead = pcall(UnitIsDead, unit)
	if ok2 and R(dead) and dead then return false end
	local ok3, fighting = pcall(UnitAffectingCombat, unit)
	return not (ok3 and R(fighting) and not fighting)
end

local function KeyFor(unit)
	local g = UnitGUID(unit)
	return R(g) and g or unit
end

local function Name(unit)
	local n = UnitName(unit)
	return R(n) and n or "an enemy"
end

-- TAUNT: an enemy in the fight is on someone else in your group.
function A.CheckTaunt()
	if not (InGroup() and A.Tanking()) then return end
	local taunt = Known(A.TAUNTS[Class() or ""])
	if not taunt or not Ready(taunt) then return end
	local how = ns.SpellName(taunt)
	local seal = A.TAUNT_SEAL[Class() or ""]
	if seal then
		if not ns.Profiles.Knows(seal) then return end
		local up = ns.Healer and ns.Healer.HasAura("player", "HELPFUL", ns.SpellName(seal))
		-- (buffs hidden in a fight: the tracker knows from your casts)
		if up ~= true and not (ns.Tracker.BuffUp and ns.Tracker.BuffUp(seal)) then
			how = ns.SpellName(seal) .. ", then " .. how
		end
	end
	for _, u in ipairs(EnemyUnits()) do
		if Hostile(u) then
			local v = Victim(u)
			if v and v ~= "me" then
				local role
				if UnitGroupRolesAssigned then
					local ok, r = pcall(UnitGroupRolesAssigned, v)
					role = ok and R(r) and r or nil
				end
				if role ~= "TANK" then -- (another tank holding it is fine)
					A.Show("taunt", fmt("TAUNT!  %s is on %s  (%s)", Name(u), Name(v), how), KeyFor(u))
				end
			end
		end
	end
end

local function HasShield()
	if IsEquippedItemType then
		local ok, v = pcall(IsEquippedItemType, "Shields")
		if ok and v then return true end
	end
	return false
end

-- The cast can't be interrupted? true / false, or nil when hidden or unknown.
local function Uninterruptible(unit)
	for _, fn in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		if fn then
			local r = { pcall(fn, unit) }
			-- (r[2], the name, and the flag can be secret: compare with nil, never test them)
			if r[1] and r[2] ~= nil then
				-- casting: 9th value, channelling: 8th (classic-style returns)
				local v
				if fn == UnitCastingInfo then v = r[9] else v = r[8] end
				local ends = R(r[6]) and type(r[6]) == "number" and r[6] / 1000 or nil
				if R(v) and type(v) == "boolean" then return v, r[2], ends end
				return nil, r[2], ends
			end
		end
	end
end

-- Too far away for this spell (Hammer of Justice reaches 10 yards)? Only
-- when the game says so; unknown counts as in range.
local function OutOfRange(id, unit)
	local name = ns.SpellName(id)
	local fn = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
	if not fn then return false end
	local ok, v = pcall(fn, name, unit)
	if not ok or not R(v) then return false end
	return v == false or v == 0
end

-- The first stop spell you know that you could use right now.
function A.StopSpell()
	local T = ns.Tracker
	for _, id in ipairs(A.STOPS[Class() or ""] or {}) do
		if ns.Profiles.Knows(id) and not (id == A.SHIELD_BASH and not HasShield())
			-- (NotNow: wrong stance or form, no Rage; Shield Bash also needs a shield)
			and not (T.NotNow and T.NotNow(id)) and Ready(id) then
			return id
		end
	end
end

-- STOP: an enemy starts a cast at you, or your target starts one: stop it.
function A.OnEnemyCast(unit)
	if not unit or not (unit == "target" or unit:find("^nameplate")) then return end
	A.seen.casts = A.seen.casts + 1
	if not Hostile(unit) then return end
	local mine = unit == "target" or Same(unit, "target") == true
	if not mine then
		local tt = unit .. "target"
		if not UnitExists(tt) or Same(tt, "player") ~= true then return end
	end
	A.seen.castsAtMe = A.seen.castsAtMe + 1
	local locked, spell, ends = Uninterruptible(unit)
	if locked then return end
	local id = A.StopSpell()
	if not id or OutOfRange(id, unit) then return end
	-- On the rotation tracker until the cast ends or you use it (3 s when
	-- the game hides the cast's end).
	local now = GetTime()
	A.active = { id = id, unit = unit, key = KeyFor(unit),
		ends = (ends and ends > now and ends < now + 10) and ends or now + 3 }
	if ns.Tracker and ns.Tracker.ShowStop then ns.Tracker.ShowStop() end
	local what = R(spell) and type(spell) == "string" and spell ~= "" and ("casting " .. spell) or "casting"
	A.Show("stop", fmt("%s!  %s is %s", ns.SpellName(id):upper(), Name(unit), what), KeyFor(unit))
end

-- The stop spell to press right now, for the tracker: { id, unit, ends }, or nil.
function A.ActiveStop()
	local a = A.active
	if not a then return nil end
	if GetTime() > a.ends or not Ready(a.id) then A.active = nil; return nil end
	return a
end

-- The cast ended (finished, stopped, interrupted) or you used the stop spell.
function A.ClearStop(unit, spellID)
	local a = A.active
	if not a then return end
	if unit == "player" then
		if not (spellID and R(spellID) and ns.SameSpell(a.id, spellID)) then return end
	elseif unit ~= a.unit and KeyFor(unit) ~= a.key then
		return
	end
	A.active = nil
	if ns.Tracker and ns.Tracker.ShowStop then ns.Tracker.ShowStop() end
end

-- A debuff on this unit you can remove? Returns its type ("Magic", ...,
-- or true when the game hides which), false, or nil when hidden entirely.
local function Dispellable(unit)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) and not UnitAura then return nil end
	for i = 1, 40 do
		local ok, a, kind
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|RAID")
			if ok and a then kind = a.dispelName end
		else
			local n, k
			ok, n, _, _, k = pcall(UnitAura, unit, i, "HARMFUL|RAID")
			a, kind = n, k
		end
		if not ok then return nil end
		if not a then return false end
		-- The entry exists: it's one you can dispel ("RAID" filter), even if
		-- the game hides its details.
		if R(kind) and type(kind) == "string" and kind ~= "" then return kind end
		return true
	end
	return false
end
A.Dispellable = Dispellable

local hadDispel = {} -- unit -> had one at the last check (alert when one appears)

-- DISPEL: someone in the group just got a debuff you can remove.
function A.CheckDispel(unit)
	local spells = A.DISPELS[Class() or ""]
	if not spells then return end
	if unit ~= "player" and not unit:find("^party%d$") then return end
	if not UnitExists(unit) then hadDispel[unit] = nil; return end
	local kind = Dispellable(unit)
	if kind == nil then return end
	local was = hadDispel[unit]
	hadDispel[unit] = kind and true or false
	if not kind or was then return end
	-- Can you remove this type? (Unknown type: any dispel you have.)
	local id
	if kind == true then
		for _, ids in pairs(spells) do id = id or Known(ids) end
	else
		id = Known(spells[kind])
	end
	if not id or not Ready(id) then return end
	local who = unit == "player" and "you" or Name(unit)
	A.Show("dispel", fmt("DISPEL!  %s on %s (%s)", kind == true and "Debuff" or kind, who, ns.SpellName(id)), unit)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
local acc = 0
local function InCombat() return (InCombatLockdown() or UnitAffectingCombat("player")) and true or false end

events:SetScript("OnEvent", function(_, event, unit, _, spellID)
	-- (casts are followed even with the text alerts off: the tracker's stop icon uses them)
	if event:find("^UNIT_SPELLCAST_.*START") then
		A.OnEnemyCast(unit)
		return
	elseif event:find("^UNIT_SPELLCAST") then
		A.ClearStop(unit, spellID)
		return
	end
	if not Settings().enabled then return end
	if event == "UNIT_AURA" then
		A.CheckDispel(unit)
	elseif event == "UNIT_TARGET" then
		if InCombat() then A.CheckTaunt() end
	elseif event == "GROUP_ROSTER_UPDATE" then
		wipe(hadDispel)
	end
end)
-- Enemies switching targets don't always fire an event: check twice a second in combat.
events:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < 0.5 then return end
	acc = 0
	if Settings().enabled and InCombat() then A.CheckTaunt() end
end)

function A.Init()
	-- Cast events for every unit (nameplates included): the "unfiltered"
	-- versions where this client has them, as Deadly Boss Mods uses.
	for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_STOP",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED" }) do
		if not pcall(events.RegisterEvent, events, e .. "_UNFILTERED") then
			pcall(events.RegisterEvent, events, e)
		end
	end
	for _, e in ipairs({ "UNIT_AURA", "UNIT_TARGET", "GROUP_ROSTER_UPDATE" }) do
		pcall(events.RegisterEvent, events, e)
	end
end

function A.Toggle()
	local s = Settings()
	s.enabled = not s.enabled
	return s.enabled
end

-- Fine tuning: size / opacity (percent), time (seconds), or a kind on/off.
-- Returns a message, or nil for a bad value.
A.KINDS = { taunt = "TAUNT", stop = "stop a cast", dispel = "DISPEL" }
function A.Tune(what, value)
	local s = Settings()
	local n = tonumber(value)
	if what == "size" and n and n >= 50 and n <= 200 then s.size = n
	elseif (what == "opacity" or what == "alpha") and n and n >= 20 and n <= 100 then s.alpha = n
	elseif what == "time" and n and n >= 0.5 and n <= 6 then s.hold = n
	elseif A.KINDS[what] then
		s.off[what] = not s.off[what] or nil
		return A.KINDS[what] .. " alerts " .. (s.off[what] and "off" or "on")
	else return nil end
	if frame then Place() end
	A.Preview()
	return fmt("Alerts: size %d%%, opacity %d%%, shown %.1f s", s.size, s.alpha, s.hold)
end

-- Show a sample line (used while tuning).
function A.Preview()
	if moving then return end
	local s = Settings()
	local was = s.enabled
	s.enabled = true
	wipe(last)
	A.Show("stop", "SHIELD BASH!  Gnoll Mystic is casting Heal (sample)", "sample")
	s.enabled = was
end

-- Drag mode: a dark box you can move; run again to lock it.
function A.ToggleMove()
	if not frame then CreateDisplay() end
	moving = not moving
	if moving then
		frame.bg:Show(); frame:EnableMouse(true); frame:Show()
		for _, l in ipairs(lines) do
			l.fs:SetText(l.fs == lines[1].fs and "Drag me, then /rb alerts move again" or "")
			l.fs:SetAlpha(1); l.fs:Show()
		end
	else
		frame.bg:Hide(); frame:EnableMouse(false)
		for _, l in ipairs(lines) do l.kind = nil; l.fs:Hide() end
		frame:Hide()
	end
	return moving
end

function A.Moving() return moving end

function A.Reset()
	local s = Settings()
	s.size, s.alpha, s.hold, s.point, s.off = 100, 80, 1.5, nil, {}
	if frame then Place() end
	A.Preview()
end

function A.SetEnabled(on)
	Settings().enabled = on and true or false
end

function A.ToggleSound()
	local s = Settings()
	s.sound = not s.sound
	return s.sound
end

A.Get = Settings

-- One sample of each alert (each kind you have on).
function A.Samples()
	local s = Settings()
	local was = s.enabled
	s.enabled = true
	wipe(last)
	A.Show("taunt", "TAUNT!  Gnoll Brute is on Scabs (sample)", "test")
	A.Show("stop", "SHIELD BASH!  Gnoll Mystic is casting Heal (sample)", "test")
	A.Show("dispel", "DISPEL!  Curse on Wartz (sample)", "test")
	s.enabled = was
end

-- A sample of each alert, and what the client lets this see.
function A.Test()
	A.Samples()
	return A.Status()
end

-- What the client lets this see (for the Alerts tab and /rb alerts).
function A.Status()
	local s = Settings()
	local was = s.enabled
	local yes = function(b) return b and "|cff40ff40yes|r" or "|cffff8040no|r" end
	local S = A.seen
	local lines = {
		"|cffffd100Alerts: TAUNT / STOP A CAST / DISPEL|r  (" .. (was and "on" or "|cffff4040OFF|r: /rb alerts on") .. ", sound " .. (s.sound and "on" or "off") .. ")",
		"",
		"For you right now:",
		"  Tanking (stance, form, Righteous Fury or group role): " .. yes(A.Tanking()),
		"  In a group: " .. yes(InGroup()),
		"  Taunt known: " .. yes(Known(A.TAUNTS[Class() or ""]) ~= nil),
		"  Spell to stop a cast ready now: " .. (A.StopSpell() and ns.SpellName(A.StopSpell()) or "none") .. "  (shield on: " .. (HasShield() and "yes" or "no") .. ")",
		"  Dispels: " .. (A.DISPELS[Class() or ""] and "yes" or "none for your class"),
		"",
		"What the game has shown so far this session:",
		fmt("  Enemy casts seen: %d (at you or your target: %d)", S.casts, S.castsAtMe),
		fmt("  Who-is-the-enemy-attacking checks: %d, hidden: %d", S.targetChecks, S.targetHidden),
		"",
		"Fight a few mobs and look again: if casts stay at 0 or every check is hidden,",
		"tell me and I'll adapt it.",
	}
	return lines
end
