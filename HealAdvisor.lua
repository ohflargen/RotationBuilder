local ADDON, ns = ...

-- Heal advisor: hover someone (in VuhDo, or in the world) and an icon next
-- to your cursor shows the cheapest heal that covers what they're missing,
-- with the click that casts it in VuhDo. Nothing shows while they're nearly
-- full. Flash Heal only when they're in danger: it costs the most mana for
-- the healing it does.
--
-- How it picks: your direct heals sorted by how much they heal. Each one
-- covers a band of missing health, from 80% of its own heal (a little
-- overhealing is fine) up to where the next bigger heal starts. Below the
-- smallest heal's band: Renew, if half of it still lands. Below that:
-- nothing to do.
--
-- The game hides health from addons in combat, so this can't always do the
-- maths in Lua. In order of preference:
--   read     health readable: Lua picks the heal, one icon shows.
--   percent  only max health readable: each heal's band becomes a range of
--            health percent, handed to the game as a curve
--            (UnitHealthPercent); the game fades in the right icon.
--   missing  max health hidden too: each band as a curve over missing
--            health, evaluated by the game (curve:Evaluate on
--            UnitHealthMissing).
-- All icons sit in one spot; only one band can match at a time.

local A = {}
ns.HealAdvisor = A

local fmt = string.format
local FIT = 0.8 -- a heal fits once they're missing 80% of what it heals
local HOT_FIT = 0.5 -- Renew: at least half of it should land

-- Ranks (classic values; the spell's own tooltip and cost win when the game
-- gives them). Direct heals: { id, level, mana, min, max }. HoT: { id,
-- level, mana, total }.
A.RANKS = {
	["Lesser Heal"] = { { 2050, 1, 30, 46, 56 }, { 2052, 4, 45, 71, 85 }, { 2053, 10, 75, 135, 157 } },
	["Heal"] = { { 2054, 16, 155, 295, 341 }, { 2055, 22, 205, 429, 491 }, { 6063, 28, 255, 566, 642 }, { 6064, 34, 305, 712, 804 } },
	["Greater Heal"] = { { 2060, 40, 370, 899, 1013 }, { 10963, 46, 455, 1149, 1289 }, { 10964, 52, 545, 1437, 1609 },
		{ 10965, 58, 655, 1798, 2006 }, { 25314, 60, 710, 1966, 2194 } },
	["Flash Heal"] = { { 2061, 20, 125, 193, 237 }, { 9472, 26, 155, 258, 314 }, { 9473, 32, 185, 327, 393 },
		{ 9474, 38, 215, 400, 478 }, { 10915, 44, 265, 518, 616 }, { 10916, 50, 315, 644, 764 }, { 10917, 56, 380, 812, 958 } },
	["Renew"] = { { 139, 8, 30, 45 }, { 6074, 14, 65, 100 }, { 6075, 20, 105, 175 }, { 6076, 26, 140, 245 },
		{ 6077, 32, 170, 315 }, { 6078, 38, 205, 400 }, { 10927, 44, 250, 510 }, { 10928, 50, 305, 650 },
		{ 10929, 56, 365, 810 }, { 25315, 60, 410, 970 } },
}

-- Per class: direct heals (small to big), the emergency heal, the HoT, and
-- the VuhDo clicks we suggest (key as VuhDo stores it).
A.CLASSES = {
	PRIEST = {
		direct = { "Lesser Heal", "Heal", "Greater Heal" },
		emergency = "Flash Heal",
		hot = "Renew",
		-- (your layout: basic heal on left, big heal on shift-left, HoT on
		-- right, Shield on shift-right. main = 1 is your biggest heal, 2 the
		-- next one down.)
		layout = {
			{ key = "1", main = 2, why = "basic heal: for most hits, little wasted" },
			{ key = "shift1", main = 1, also = { "Flash Heal" }, why = "big or fast heal: for big hits" },
			{ key = "2", spell = "Renew", why = "heal over time: chip damage, or while you move" },
			{ key = "shift2", spell = "Power Word: Shield", why = "buys time for a heal" },
			{ key = "ctrl2", spell = "Dispel Magic", why = "magic debuffs" },
		},
	},
}

local DEFAULTS = { on = true, emergency = 35 }
local function Settings()
	ns.db.healAdvisor = ns.db.healAdvisor or {}
	local s = ns.db.healAdvisor
	for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
	return s
end
A.Settings = Settings

local function R(v) return v ~= nil and ns.Readable(v) end
local function Num(v) if R(v) and type(v) == "number" then return v end end
local function True(v) return R(v) and v and true or false end

function A.Data()
	local _, c = UnitClass("player")
	return A.CLASSES[c or ""]
end

---------------------------------------------------------------------------
-- Your heals
---------------------------------------------------------------------------

local known -- spell ID -> true, from the spellbook (cleared on SPELLS_CHANGED)
local function Knows(id)
	if not known then
		known = {}
		for _, k in ipairs(ns.ScanKnownSpells()) do known[k] = true end
	end
	if next(known) then return known[id] or false end
	if IsPlayerSpell then return IsPlayerSpell(id) and true or false end
	return false
end

-- "1,234" -> 1234
local function N(s) return s and tonumber((s:gsub(",", ""))) end

-- How much a rank heals and costs: the game's tooltip and cost when it
-- gives them, else the classic numbers.
local infoCache = {}
local function Info(name, rank)
	local row = A.RANKS[name] and A.RANKS[name][rank]
	if not row then return nil end
	local id = row[1]
	if infoCache[id] then return infoCache[id] end
	local hot = #row == 4
	local e = { id = id, name = name, rank = rank, level = row[2], cost = row[3], hot = hot,
		avg = hot and row[4] or math.floor((row[4] + row[5]) / 2), source = "classic numbers" }
	local desc = C_Spell and C_Spell.GetSpellDescription and select(2, pcall(C_Spell.GetSpellDescription, id))
	if R(desc) and type(desc) == "string" then
		local lo, hi = desc:match("(%d[%d,]*) to (%d[%d,]*)")
		local total = desc:match("(%d[%d,]*) damage over") or desc:match("for (%d[%d,]*) over")
		if not hot and N(lo) and N(hi) then e.avg = math.floor((N(lo) + N(hi)) / 2); e.source = "tooltip"
		elseif hot and N(total) then e.avg = N(total); e.source = "tooltip" end
	end
	local costs = C_Spell and C_Spell.GetSpellPowerCost and select(2, pcall(C_Spell.GetSpellPowerCost, id))
	if R(costs) and type(costs) == "table" then
		for _, c in ipairs(costs) do
			local n = type(c) == "table" and Num(c.cost)
			if n and n > 0 then e.cost = n; break end
		end
	end
	infoCache[id] = e
	return e
end
A.Info = Info

-- Highest rank of a heal you know (an Info), or nil.
local function Top(name)
	local ranks = A.RANKS[name]
	for r = #(ranks or {}), 1, -1 do
		if Knows(ranks[r][1]) then return Info(name, r) end
	end
end
A.Top = Top

-- The next rank of a heal you could train now: an Info, or nil.
local function Trainable(name)
	local top = Top(name)
	local ranks = A.RANKS[name]
	local r = top and top.rank + 1 or 1
	local row = ranks and ranks[r]
	if row and not Knows(row[1]) and (UnitLevel("player") or 0) >= row[2] then return Info(name, r) end
end

---------------------------------------------------------------------------
-- VuhDo clicks
---------------------------------------------------------------------------

local BUTTON = { ["1"] = "Left", ["2"] = "Right", ["3"] = "Middle" }
local SHORT = { ["1"] = "L", ["2"] = "R", ["3"] = "M" }

-- "shift-", "1" -> "Shift-Left" (and short "S-L")
local function ClickLabel(mod, btn)
	local long, short = "", ""
	for _, m in ipairs({ "alt", "ctrl", "shift" }) do
		if (mod or ""):find(m, 1, true) then
			long = long .. m:sub(1, 1):upper() .. m:sub(2) .. "-"
			short = short .. m:sub(1, 1):upper() .. "-"
		end
	end
	return long .. (BUTTON[btn] or ("Button " .. tostring(btn))), short .. (SHORT[btn] or tostring(btn))
end
A.ClickLabel = ClickLabel

-- "Heal(Rank 2)" -> "Heal", 2
local function ParseSpell(s)
	local name, rank = s:match("^%s*(.-)%s*%(%s*[Rr]ank%s*(%d+)%s*%)%s*$")
	if name then return name, tonumber(rank) end
	return (s:gsub("^%s+", ""):gsub("%s+$", "")), nil
end
A.ParseSpell = ParseSpell

-- Your VuhDo mouse bindings: key ("1", "shift1", ...) -> { label, short,
-- spell }. nil when VuhDo isn't loaded.
function A.VuhDoClicks()
	local t = rawget(_G, "VUHDO_SPELL_ASSIGNMENTS")
	if type(t) ~= "table" then return nil end
	local out = {}
	for key, v in pairs(t) do
		if type(v) == "table" and type(v[3]) == "string" and v[3] ~= "" then
			local label, short = ClickLabel(v[1], tostring(v[2]))
			out[key] = { label = label, short = short, spell = v[3] }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Choosing
---------------------------------------------------------------------------

-- Your heal options: { direct = {Info...} (small to big), emergency = Info,
-- hot = Info }, each with .click (VuhDo label) when bound. Only heals bound
-- in VuhDo count when VuhDo binds any (advice you can't click is no use).
function A.Options()
	local data = A.Data()
	if not data then return nil end
	local opts = { direct = {} }
	local isDirect = {}
	for _, n in ipairs(data.direct) do isDirect[n] = true end
	local function add(e, click, short)
		if not e then return end
		local copy = setmetatable({ click = click, short = short }, { __index = e })
		if e.name == data.emergency then
			if not opts.emergency or e.avg > opts.emergency.avg then opts.emergency = copy end
		elseif e.name == data.hot then
			if not opts.hot or e.avg > opts.hot.avg then opts.hot = copy end
		elseif isDirect[e.name] then
			for _, d in ipairs(opts.direct) do if d.id == e.id then return end end
			opts.direct[#opts.direct + 1] = copy
		end
	end
	local clicks = A.VuhDoClicks()
	local keys = {}
	for k in pairs(clicks or {}) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return #a < #b or (#a == #b and a < b) end) -- plain clicks first
	for _, k in ipairs(keys) do
		local c = clicks[k]
		local name, rank = ParseSpell(c.spell)
		if A.RANKS[name] then
			local e
			if rank then e = Knows((A.RANKS[name][rank] or {})[1]) and Info(name, rank) or nil else e = Top(name) end
			add(e, c.label, c.short)
		end
	end
	opts.fromVuhDo = (#opts.direct > 0 or opts.emergency or opts.hot) and true or false
	if not opts.fromVuhDo then
		for _, n in ipairs(data.direct) do add(Top(n)) end
		add(Top(data.emergency))
		add(Top(data.hot))
	end
	-- no slow heal at all: Flash Heal does the job
	if #opts.direct == 0 and opts.emergency then opts.direct[1] = opts.emergency end
	table.sort(opts.direct, function(a, b) return a.avg < b.avg end)
	return opts
end

-- Missing-health bands: { { opt, lo, hi }, ... } (hi = math.huge for the last).
function A.Bands(opts)
	local bands = {}
	for k, e in ipairs(opts.direct) do
		local nxt = opts.direct[k + 1]
		local lo, hi = FIT * e.avg, nxt and FIT * nxt.avg or math.huge
		if hi > lo then bands[#bands + 1] = { opt = e, lo = lo, hi = hi } end
	end
	if opts.hot then
		local lo, hi = HOT_FIT * opts.hot.avg, bands[1] and bands[1].lo or math.huge
		if hi > lo then table.insert(bands, 1, { opt = opts.hot, lo = lo, hi = hi, hot = true }) end
	end
	return bands
end

-- The pick when health is readable: an option, or nil (nothing to do).
function A.Pick(opts, bands, missing, pct)
	if opts.emergency and pct < Settings().emergency then return opts.emergency end
	for _, b in ipairs(bands) do
		if missing >= b.lo and missing < b.hi then return b.opt, b end
	end
end

---------------------------------------------------------------------------
-- Curves (the game does the comparing when health is hidden)
---------------------------------------------------------------------------

local curves = {}
-- Step curve through points { {x, y}, ... }; cached by key.
local function Curve(key, points)
	local c = curves[key]
	if c == nil then
		c = false
		if C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType then
			local ok, made = pcall(C_CurveUtil.CreateCurve)
			if ok and made then
				pcall(made.SetType, made, Enum.LuaCurveType.Step)
				local good = true
				for _, p in ipairs(points) do
					if not pcall(made.AddPoint, made, p[1], p[2]) then good = false end
				end
				if good then c = made end
			end
		end
		curves[key] = c
	end
	return c or nil
end

-- Alpha 1 while health (fraction of max) is in [a, b), else 0.
local function PercentCurve(a, b)
	a, b = math.max(0, a), math.min(1, b)
	if b <= a then return nil end
	local pts = a > 0 and { { 0, 0 }, { a, 1 }, { b, 0 } } or { { 0, 1 }, { b, 0 } }
	return Curve(fmt("p%.4f:%.4f", a, b), pts)
end

-- Alpha 1 while missing health is in [lo, hi), else 0.
local function MissingCurve(lo, hi)
	local pts = { { 0, 0 }, { lo, 1 } }
	if hi < math.huge then pts[3] = { hi, 0 } end
	return Curve(fmt("m%d:%s", lo, tostring(hi)), pts)
end

---------------------------------------------------------------------------
-- The icon by the cursor
---------------------------------------------------------------------------

local SIZE = 30
local holder, icons = nil, {}

local function MakeIcon(i)
	local f = CreateFrame("Frame", nil, holder)
	f:SetSize(SIZE, SIZE)
	f:SetPoint("TOPLEFT")
	f:SetFrameLevel(holder:GetFrameLevel() + i)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	f.rank = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	f.rank:SetPoint("TOPRIGHT", 2, 2)
	f.key = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.key:SetPoint("TOP", f, "BOTTOM", 0, -1)
	icons[i] = f
	return f
end

local function Create()
	holder = CreateFrame("Frame", "RotationBuilderHealAdvisor", UIParent)
	holder:SetSize(SIZE, SIZE)
	holder:SetFrameStrata("TOOLTIP")
	holder:EnableMouse(false) -- never steal the mouseover from VuhDo
	-- (test mode: the health % the game sees for who you're hovering)
	holder.pct = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	holder.pct:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -16)
	holder:Hide()
end

-- Draw `opt` on icon i with the given opacity (a hidden value is fine).
-- x: offset to the right (test mode shows them side by side).
local function SetIcon(i, opt, alpha, x)
	local f = icons[i] or MakeIcon(i)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", holder, "TOPLEFT", x or 0, 0)
	f.opt = opt
	f.tex:SetTexture(ns.SpellIcon(opt.id))
	f.rank:SetText("") -- (the click decides the rank; no need to show it)
	f.key:SetText(opt.short or "")
	f:SetAlpha(alpha)
	f:Show()
end

local function HideIcons(from)
	for i = from or 1, #icons do icons[i]:Hide(); icons[i].opt = nil end
end

local function FollowCursor()
	if not GetCursorPosition then return end
	local x, y = GetCursorPosition()
	local s = UIParent:GetEffectiveScale() or 1
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + 22, y / s - 6)
end

-- Who to advise on: whoever you're hovering, if you can heal them.
-- A VuhDo frame first: VuhDo knows its unit ("party1"), and only shows
-- people you can heal. Otherwise the game's mouseover, but on this client
-- most questions about other players ("can I assist them?", "in my party?")
-- come back hidden, so for party members it often can't tell.
function A.Unit()
	local getVuhDo = rawget(_G, "VUHDO_getCurrentMouseOver")
	if type(getVuhDo) == "function" then
		local ok, u = pcall(getVuhDo)
		if ok and type(u) == "string" and u ~= "" then
			local exists = UnitExists(u)
			if not R(exists) or exists then -- (a hidden answer counts as yes; never test it)
				if UnitIsDeadOrGhost and True(UnitIsDeadOrGhost(u)) then return nil end
				return u, "vuhdo"
			end
		end
	end
	local unit = "mouseover"
	if not True(UnitExists(unit)) then return nil end
	if UnitIsDeadOrGhost and True(UnitIsDeadOrGhost(unit)) then return nil end
	if UnitCanAssist and True(UnitCanAssist("player", unit)) then return unit end
	if (UnitIsUnit and True(UnitIsUnit(unit, "player"))) or True(UnitInParty and UnitInParty(unit)) or True(UnitInRaid and UnitInRaid(unit)) then
		return unit
	end
end

-- What the checks saw (shown by /rb heal; saved for reading afterwards).
A.seen = { checks = 0, read = 0, percent = 0, missing = 0, none = 0, vuhdo = 0, mouseover = 0, lastUnit = "-", why = "nobody hovered yet" }

-- Their max health, guessed from yours when the game hides it: scaled by
-- class (plate wearers and stamina talents have more) and by level. Off by
-- maybe a fifth either way; that only moves where one heal hands over to
-- the next.
A.CLASS_HP = { WARRIOR = 1.3, PALADIN = 1.2, DEATHKNIGHT = 1.3, ROGUE = 1.1, HUNTER = 1.1, DRUID = 1.1, SHAMAN = 1.1 }
function A.EstimateMax(unit)
	local own = Num(UnitHealthMax("player"))
	if not own or own <= 0 then return nil end
	local function factor(u)
		local ok, _, c = pcall(UnitClass, u)
		if ok and R(c) then return A.CLASS_HP[c] or 1 end
		return 1
	end
	local est = own * factor(unit) / factor("player")
	local theirs, mine = Num(UnitLevel(unit)), Num(UnitLevel("player"))
	if theirs and mine and theirs > 0 and mine > 0 then
		est = est * math.min(2, math.max(0.5, theirs / mine))
	end
	return math.floor(est)
end

local function HasRenew(unit, opt)
	if not (ns.Healer and ns.Healer.HasAura) then return false end
	return ns.Healer.HasAura(unit, "HELPFUL|PLAYER", opt.name) == true
end

-- Test mode (/rb heal test): every icon side by side by the cursor for a
-- few seconds, and until /reload the game's health % for who you hover.
function A.Test()
	A.preview = GetTime() + 6
	A.showPct = true
end

local pctCurve
local function ShowPct(unit)
	holder.pct:SetText("")
	if not (A.showPct and unit and UnitHealthPercent) then return end
	if pctCurve == nil then
		pctCurve = (CurveConstants and CurveConstants.ScaleTo100)
			or Curve("pct100", { { 0, 0 }, { 1, 100 } }) or false
		if pctCurve and not (CurveConstants and CurveConstants.ScaleTo100) and Enum.LuaCurveType.Linear then
			pcall(pctCurve.SetType, pctCurve, Enum.LuaCurveType.Linear)
		end
	end
	local ok = pctCurve and pcall(function()
		holder.pct:SetFormattedText("game sees %.0f%%", UnitHealthPercent(unit, false, pctCurve))
	end)
	if not ok then holder.pct:SetText("game sees: ?") end
end

-- One refresh. Returns the mode used and (when readable) the pick.
function A.Update()
	if not holder then Create() end
	local s = Settings()
	if A.preview and GetTime() < A.preview then
		local opts = A.Options()
		if not opts then holder:Hide(); return nil end
		FollowCursor()
		holder:Show()
		local list = {}
		if opts.hot then list[#list + 1] = opts.hot end
		for _, d in ipairs(opts.direct) do if d ~= opts.emergency then list[#list + 1] = d end end
		if opts.emergency then list[#list + 1] = opts.emergency end
		for i, o in ipairs(list) do SetIcon(i, o, 1, (i - 1) * (SIZE + 6)) end
		HideIcons(#list + 1)
		ShowPct(A.Unit())
		return "test"
	end
	local unit, from
	if s.on and A.Data() then unit, from = A.Unit() end
	if not unit then holder:Hide(); return nil end
	local opts = A.Options()
	if not opts or (#opts.direct == 0 and not opts.hot) then holder:Hide(); return nil end
	local bands = A.Bands(opts)
	local seen = A.seen
	seen.checks = seen.checks + 1
	from = from or "mouseover"
	seen[from] = (seen[from] or 0) + 1
	seen.lastUnit = unit .. " (" .. from .. ")"
	FollowCursor()
	holder:Show()
	ShowPct(unit)

	local cur, max = Num(UnitHealth(unit)), Num(UnitHealthMax(unit))
	-- In a fight the game may hide max health too: use the last one we
	-- could read for this unit (it hardly changes mid-fight).
	if max and max > 0 then
		if unit ~= "mouseover" then A.maxSeen[unit] = max end
	else
		max = unit ~= "mouseover" and A.maxSeen[unit] or nil
		if max then seen.maxRemembered = (seen.maxRemembered or 0) + 1
		else
			-- (party members' max health is hidden even out of combat)
			max = A.EstimateMax(unit)
			if max then seen.maxEstimated = (seen.maxEstimated or 0) + 1
			else seen.maxUnknown = (seen.maxUnknown or 0) + 1 end
		end
	end
	if cur and max and max > 0 then
		local pick = A.Pick(opts, bands, max - cur, cur / max * 100)
		if pick and pick.hot and HasRenew(unit, pick) then pick = nil end
		HideIcons()
		if pick then SetIcon(1, pick, 1) end
		seen.read = seen.read + 1
		seen.why = pick and fmt("health readable: %s", ns.SpellName(pick.id)) or "health readable: nobody needs a heal"
		return "read", pick
	end

	-- Hidden: one icon per band, the game fades in the one that matches.
	-- (the game's answers are hidden values: never compare them, not even
	-- to nil; `got` says whether there is one)
	local n, mode = 0, nil
	local renewUp = opts.hot and HasRenew(unit, opts.hot)
	-- below the emergency line only the emergency heal shows
	local floor = opts.emergency and Settings().emergency / 100 or 0
	for _, b in ipairs(bands) do
		local alpha, got
		if max and max > 0 and UnitHealthPercent then
			local curve = PercentCurve(math.max(floor, 1 - b.hi / max), 1 - b.lo / max)
			if curve then
				local ok, v = pcall(UnitHealthPercent, unit, false, curve)
				if ok then alpha, got, mode = v, true, mode or "percent" end
			end
		end
		if not got and UnitHealthMissing then
			local curve = MissingCurve(b.lo, b.hi)
			if curve then
				local ok, v = pcall(function() return curve:Evaluate(UnitHealthMissing(unit)) end)
				if ok then alpha, got, mode = v, true, mode or "missing" end
			end
		end
		if got and not (b.hot and renewUp) then
			n = n + 1
			SetIcon(n, b.opt, alpha)
		end
	end
	if opts.emergency then
		local curve = PercentCurve(0, Settings().emergency / 100)
		local ok, v = false, nil
		if curve and UnitHealthPercent then ok, v = pcall(UnitHealthPercent, unit, false, curve) end
		if ok then n = n + 1; SetIcon(n, opts.emergency, v) end -- (on top: it wins)
	end
	HideIcons(n + 1)
	mode = mode or (n > 0 and "emergencyOnly") or "none"
	seen[mode] = (seen[mode] or 0) + 1
	seen.why = mode == "none" and "health hidden and the game's curves didn't work: nothing shown"
		or mode == "emergencyOnly" and "max health unknown: only the emergency heal can show"
		or ("health hidden: the game fades the icon in (" .. mode .. ")")
	if n == 0 and not A.showPct then holder:Hide() end
	return mode
end

---------------------------------------------------------------------------
-- The /rb heal window
---------------------------------------------------------------------------

local function Short(e)
	return fmt("%s (rank %d)", e.name, e.rank)
end

-- What the game lets the advisor read, right now, on you.
function A.Probe()
	local p = {}
	local unit = "player"
	p.health = Num(UnitHealth(unit)) ~= nil
	p.max = Num(UnitHealthMax(unit)) ~= nil
	p.missingFn = UnitHealthMissing ~= nil
	local c = PercentCurve(0, 0.5)
	p.percentCurve = c ~= nil and UnitHealthPercent ~= nil and pcall(UnitHealthPercent, unit, false, c)
	local m = MissingCurve(1, math.huge)
	p.missingCurve = m ~= nil and p.missingFn and pcall(function() return m:Evaluate(UnitHealthMissing(unit)) end)
	-- Does "Heal(Rank 1)" resolve to a rank? (needed to put a lower rank on a VuhDo click)
	local first = A.RANKS["Lesser Heal"][1][1]
	local info = C_Spell and C_Spell.GetSpellInfo and select(2, pcall(C_Spell.GetSpellInfo, "Lesser Heal(Rank 1)"))
	p.rankNames = type(info) == "table" and R(info.spellID) and info.spellID == first
	return p
end

function A.Report()
	local data = A.Data()
	local lines = { "|cffffd100Heal advisor|r", "" }
	if not data then
		lines[#lines + 1] = "For priests so far."
		return lines
	end
	local s = Settings()
	local function yes(b) return b and "|cff40ff40yes|r" or "|cffff8040no|r" end
	lines[#lines + 1] = "Mouseover icon: " .. (s.on and "|cff00ff00on|r" or "|cffff6060off|r")
		.. "   (/rb heal on|off, /rb heal emergency <percent>)"
	lines[#lines + 1] = "Hover someone (in VuhDo or in the world): next to your cursor, the cheapest heal that covers what they're missing,"
	lines[#lines + 1] = fmt("with the VuhDo click under it. Nothing when they're nearly full. Flash Heal (if you bind it) only below %d%% health.", s.emergency)
	lines[#lines + 1] = ""

	-- Your heals, best value first
	lines[#lines + 1] = "|cffffd100Your heals, most healing per mana first|r"
	local list = {}
	for name in pairs(A.RANKS) do
		for r = 1, #A.RANKS[name] do
			if Knows(A.RANKS[name][r][1]) then list[#list + 1] = Info(name, r) end
		end
	end
	table.sort(list, function(a, b) return a.avg / a.cost > b.avg / b.cost end)
	for _, e in ipairs(list) do
		lines[#lines + 1] = fmt("  %-24s %4d %s for %3d mana = %.2f per mana", Short(e), e.avg,
			e.hot and "over time" or "healing  ", e.cost, e.avg / e.cost)
	end
	if #list == 0 then lines[#lines + 1] = "  (no heals found in your spellbook)" end
	for _, name in ipairs({ "Lesser Heal", "Heal", "Greater Heal", "Flash Heal", "Renew" }) do
		local t = Trainable(name)
		if t then
			lines[#lines + 1] = fmt("  |cff40ff40At the trainer:|r %s (level %d), %d healing for %d mana.", Short(t), t.level, t.avg, t.cost)
		end
	end
	lines[#lines + 1] = ""

	-- What the icon will show
	local opts = A.Options()
	lines[#lines + 1] = "|cffffd100What the icon shows|r" .. (opts.fromVuhDo and "  (heals bound in VuhDo)" or "  (VuhDo binds no heals: all your heals)")
	for _, b in ipairs(A.Bands(opts)) do
		local range = b.hi < math.huge and fmt("%d to %d", math.floor(b.lo), math.floor(b.hi)) or fmt("%d or more", math.floor(b.lo))
		lines[#lines + 1] = fmt("  missing %-14s %s%s", range, Short(b.opt), b.opt.click and ("   [" .. b.opt.click .. "]") or "")
	end
	if opts.emergency then
		lines[#lines + 1] = fmt("  %-22s %s%s", fmt("below %d%% health", s.emergency), Short(opts.emergency),
			opts.emergency.click and ("   [" .. opts.emergency.click .. "]") or "")
	end
	lines[#lines + 1] = ""

	-- Suggested VuhDo clicks
	local clicks = A.VuhDoClicks()
	lines[#lines + 1] = "|cffffd100Suggested VuhDo clicks|r" .. (clicks and "" or "  (VuhDo isn't loaded)")
	local mains = {}
	for i = #data.direct, 1, -1 do
		local t = Top(data.direct[i])
		if t then mains[#mains + 1] = t.name end
	end
	local changes = 0
	for _, row in ipairs(data.layout) do
		local want = row.spell or mains[row.main]
		if want then
			local mod, btn = row.key:match("^(%a*)(%d)$")
			local label = ClickLabel(mod, btn)
			local now = clicks and clicks[row.key] and clicks[row.key].spell
			local nowName = now and ParseSpell(now)
			local same = nowName == want
			for _, alt in ipairs(row.also or {}) do if nowName == alt then same = true end end
			local state
			if same then state = "|cff40ff40ok|r"
			else
				changes = changes + 1
				state = "|cffff8040change|r, now " .. (now or "nothing")
			end
			lines[#lines + 1] = fmt("  %-12s %-20s %s  - %s", label, same and now or want, state, row.why)
		end
	end
	if clicks and changes > 0 then
		lines[#lines + 1] = "  Set these in VuhDo's options under Key/Mouse bindings, then /reload."
	end
	lines[#lines + 1] = ""

	-- What the game lets it read
	local p = A.Probe()
	lines[#lines + 1] = "|cffffd100What the game lets it read|r (run once in a fight too)"
	lines[#lines + 1] = "  In combat now: " .. yes(InCombatLockdown())
	lines[#lines + 1] = "  Health as a number: " .. yes(p.health) .. "    max health: " .. yes(p.max)
	lines[#lines + 1] = "  Game curve on health percent: " .. yes(p.percentCurve) .. "    on missing health: " .. yes(p.missingCurve) .. (p.missingFn and "" or " (no UnitHealthMissing)")
	lines[#lines + 1] = "  \"Heal(Rank 1)\" names work: " .. yes(p.rankNames) .. "  (to bind a lower rank in VuhDo)"
	local seen = A.seen
	lines[#lines + 1] = fmt("  This session: %d checks; readable %d, by percent %d, by missing health %d, emergency only %d, nothing %d",
		seen.checks, seen.read, seen.percent, seen.missing, seen.emergencyOnly or 0, seen.none)
	lines[#lines + 1] = fmt("  Hovered via VuhDo %d, via the game's mouseover %d; last: %s", seen.vuhdo or 0, seen.mouseover or 0, seen.lastUnit or "-")
	lines[#lines + 1] = fmt("  Their max health hidden: remembered %d, estimated from yours %d, unknown %d", seen.maxRemembered or 0, seen.maxEstimated or 0, seen.maxUnknown or 0)
	lines[#lines + 1] = "  Last check: " .. seen.why
	return lines
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

-- Max health of you and your party, noted out of combat so it's known
-- when the game hides it in a fight. Unit tokens shift when the group
-- changes, so the notes start over then.
A.maxSeen = {}
local GROUP = { "player", "party1", "party2", "party3", "party4" }
function A.NoteMaxHealth()
	for _, u in ipairs(GROUP) do
		local m = Num(UnitHealthMax(u))
		if m and m > 0 then A.maxSeen[u] = m end
	end
end

local driver = CreateFrame("Frame")
local acc, noteAcc = 0, 0
driver:SetScript("OnUpdate", function(_, dt)
	acc, noteAcc = acc + dt, noteAcc + dt
	if noteAcc >= 1 and not InCombatLockdown() then noteAcc = 0; A.NoteMaxHealth() end
	if acc < 0.1 then return end
	acc = 0
	A.Update()
end)
driver:SetScript("OnEvent", function(_, event)
	if event == "GROUP_ROSTER_UPDATE" then
		wipe(A.maxSeen)
		A.NoteMaxHealth()
		return
	end
	known = nil
	wipe(infoCache)
end)

function A.Init()
	Settings()
	ns.db.healSeen = A.seen
	if not A.Data() then driver:SetScript("OnUpdate", nil); return end
	for _, e in ipairs({ "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE" }) do pcall(driver.RegisterEvent, driver, e) end
end

function A._Icons() return holder, icons end -- (for the tests)
