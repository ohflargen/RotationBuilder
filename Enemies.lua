local ADDON, ns = ...

-- Single target or a pack? Counts the enemies attacking you, so area spells
-- (Consecration, Multi-Shot) only come up in the rotation when there's more than one to
-- hit. Against a lone mob they're skipped, like Exorcism against a beast.
--
-- How it sees this on a client that hides so much in combat: every visible
-- enemy nameplate is a unit ("nameplate1".."nameplate40"), and "is that
-- enemy's target me?" (UnitIsUnit) still answers in fights. If the game hides
-- that answer, it counts the enemies in the fight instead, whoever they're on.
-- With enemy nameplates off (V) it can only see your target, so it doesn't
-- know: area spells stay in the rotation then.
--
-- /rb aoe            what it sees right now, and this session
-- /rb aoe on|off     switch the rule on / off (off: area spells always show)
-- /rb aoe <2-5>      how many enemies an area spell needs

local E = {}
ns.Enemies = E

local DEFAULTS = { on = true, min = 2 }
local function Settings()
	ns.db.aoe = ns.db.aoe or {}
	local s = ns.db.aoe
	for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
	return s
end
E.Settings = Settings

-- Area spells (rank 1 IDs; any rank counts by name) and what they're for.
E.AOE = {
	[26573] = "Consecration", -- (its rank 1 ID on this client)
	[20924] = "Consecration", -- (the ID the priority lists use)
	[2643] = "Multi-Shot", -- (see SOLO_MANA: also single target, with mana to spare)
	[25294] = "Multi-Shot", -- (the ID the priority lists use)
	[8190] = "Magma Totem", [10587] = "Magma Totem", -- (Searing Totem is the single-target one)
	[408341] = "Fire Nova", [8349] = "Fire Nova", -- (Forever's Fire Nova bursts from your Fire totem)
	[779] = "Swipe", -- (druid Bear Form: hits 3 nearby enemies)
}

-- Area spells that are still worth it on one enemy, while your mana is at
-- or above this percent. Multi-Shot has its own cooldown (shared only with
-- Aimed Shot), so it fills the Auto Shot gaps between Arcane Shot and
-- Summon Hawk. With a pack it comes up whatever your mana. It hits up to 3
-- targets, so mind mobs standing next to yours. Mana hidden: it stays in.
E.SOLO_MANA = { ["Multi-Shot"] = 50 }

local function R(v) return v ~= nil and ns.Readable(v) end

local function ManaPct()
	local ok, cur, max = pcall(function() return UnitPower("player", 0), UnitPowerMax("player", 0) end)
	if not ok or not R(cur) or not R(max) or type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
	return cur / max * 100
end
E._ManaPct = ManaPct

-- On one enemy: the mana an area spell needs to still come up, or nil if it never does.
function E.SoloMana(id, name)
	name = name or (id and not ns.IsItem(id) and ns.SpellName(id))
	return name and E.SOLO_MANA[name] or nil
end

local aoeByName
function E.IsAoe(id, name)
	if not aoeByName then
		aoeByName = {}
		for sid in pairs(E.AOE) do
			local n = ns.SpellName(sid)
			if n then aoeByName[n] = true end
		end
	end
	if id and E.AOE[id] then return true end
	name = name or (id and not ns.IsItem(id) and ns.SpellName(id))
	return name ~= nil and aoeByName[name] == true
end

-- true / false, or nil when the game hides the answer.
local function Same(a, b)
	local ok, v = pcall(UnitIsUnit, a, b)
	if not ok or not R(v) then return nil end
	return v and true or false
end

-- An enemy that's alive and (as far as the game says) in a fight.
local function Hostile(unit)
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok or not R(can) or not can then return false end
	local ok2, dead = pcall(UnitIsDead, unit)
	if ok2 and R(dead) and dead then return false end
	local ok3, fighting = pcall(UnitAffectingCombat, unit)
	return not (ok3 and R(fighting) and not fighting)
end

local function PlatesOn()
	local get = (C_CVar and C_CVar.GetCVar) or GetCVar
	if not get then return true end
	local ok, v = pcall(get, "nameplateShowEnemies")
	if not ok or not R(v) then return true end
	return v ~= "0" and v ~= false
end
E.PlatesOn = PlatesOn

E.seen = { checks = 0, hidden = 0, most = 0, noPlates = 0, last = "no check yet" }

-- Count now: n, how. how is "on you" (enemies whose target is you), "in the
-- fight" (who they're on is hidden: every enemy in the fight) or nil with n
-- nil when it can't tell (nameplates off).
function E.Scan()
	if not PlatesOn() then return nil, nil end
	local onMe, fighting, hidden, targetSeen = 0, 0, false, false
	local function tally(u)
		if not Hostile(u) then return end
		fighting = fighting + 1
		local tt = u .. "target"
		if not UnitExists(tt) then return end
		local me = Same(tt, "player")
		if me == nil then hidden = true elseif me then onMe = onMe + 1 end
	end
	for i = 1, 40 do
		local u = "nameplate" .. i
		if UnitExists(u) then
			if Same(u, "target") == true then targetSeen = true end
			tally(u)
		end
	end
	if not targetSeen and UnitExists("target") then tally("target") end
	if hidden then return fighting, "in the fight" end
	return onMe, "on you"
end

-- Cached for a moment: the tracker asks for every step it looks at.
local cache, cacheHow, cacheAt
function E.Count()
	local now = GetTime()
	if cacheAt and now - cacheAt < 0.2 then return cache, cacheHow end
	cache, cacheHow = E.Scan()
	cacheAt = now
	return cache, cacheHow
end

-- Skip this step? Only for an area spell, with the rule on, when the count
-- is known and below the minimum. One in SOLO_MANA stays in while your mana
-- is at or above its level (or hidden).
function E.TooFew(id, name)
	local s = Settings()
	if not s.on or not E.IsAoe(id, name) then return false end
	local n = E.Count()
	if n == nil or n >= s.min then return false end
	local need = E.SoloMana(id, name)
	if need then
		local m = ManaPct()
		if m == nil or m >= need then return false end
	end
	return true
end

-- A pack on you right now (known, and at or above the minimum)?
function E.Pack()
	local n = E.Count()
	return n ~= nil and n >= Settings().min
end

-- Short text for the tracker ("x3"), or nil when nothing worth showing.
function E.Badge()
	if not Settings().on then return nil end
	local n = E.Count()
	if not n or n < 2 then return nil end
	return string.format("x%d", n)
end

local function InCombat()
	return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

-- Twice a second in a fight: note what it sees, and tell the tracker when
-- the count changes (an area spell may come up, or drop out).
local last
local function Tick()
	if not InCombat() then
		if last ~= nil then last = nil; cacheAt = nil; if ns.Tracker.EnemiesChanged then ns.Tracker.EnemiesChanged() end end
		return
	end
	cacheAt = nil
	local n, how = E.Count()
	local seen = E.seen
	seen.checks = seen.checks + 1
	if n == nil then
		seen.noPlates = seen.noPlates + 1
		seen.last = "enemy nameplates are off: can't tell (area spells stay in)"
	else
		if how == "in the fight" then seen.hidden = seen.hidden + 1 end
		if n > seen.most then seen.most = n end
		seen.last = string.format("%d %s", n, how)
	end
	if n ~= last then
		last = n
		if ns.Tracker.EnemiesChanged then ns.Tracker.EnemiesChanged() end
	end
end
E._Tick = Tick

function E.Report()
	local s = Settings()
	local min = s.min
	local function yes(b) return b and "|cff40ff40yes|r" or "|cffff8040no|r" end
	local names, done = {}, {}
	for sid in pairs(E.AOE) do
		local n = ns.SpellName(sid)
		if n and not done[n] then done[n] = true; names[#names + 1] = n end
	end
	table.sort(names)
	local n, how = E.Count()
	local S = E.seen
	return {
		"|cffffd100Single target or a pack|r",
		"",
		"Rule: " .. (s.on and "|cff40ff40on|r" or "|cffff6060off|r") .. string.format(
			"   area spells (%s) only with %d or more enemies on you", table.concat(names, ", "), min),
		"  Against one enemy they're skipped, and come back as soon as a second one joins.",
		"  Except Multi-Shot: on one enemy it stays in while your mana is at 50% or more.",
		"  The tracker shows the count (x2, x3...) while there's more than one.",
		"",
		"|cffffd100What the game lets it see|r",
		"  Enemy nameplates on: " .. yes(PlatesOn()) .. "   (V; without them it only sees your target, so area spells stay in)",
		"  Right now: " .. (n and string.format("%d %s", n, how) or "can't tell"),
		string.format("  In fights this session: %d checks, who-they're-on hidden in %d, nameplates off in %d",
			S.checks, S.hidden, S.noPlates),
		string.format("  Most enemies at once: %d", S.most),
		"  Last check: " .. S.last,
		"",
		"/rb aoe on|off, /rb aoe <2-5> (enemies an area spell needs)",
	}
end

local f = CreateFrame("Frame")
local acc = 0
f:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < 0.5 then return end
	acc = 0
	Tick()
end)

function E.Init()
	Settings()
	-- saved with the addon's data on /reload or logout, so it can be read afterwards
	ns.db.enemiesSeen = E.seen
end
