local ADDON, ns = ...

local Recorder = {}
ns.Recorder = Recorder

local IsSecret = ns.IsSecret
local GetTime = GetTime

-- NOTE: this client does not allow addons to register COMBAT_LOG_EVENT_UNFILTERED
-- (doing so triggers the "blocked from an action" popup). Damage is read from
-- Blizzard's built-in damage meter (C_DamageMeter) after each fight instead.

local frame = CreateFrame("Frame")
local cur          -- the pull being recorded, or nil

-- What this client actually let us read (for /rb status).
Recorder.sources = {
	dmAvailable = false, -- does C_DamageMeter exist and report itself available?
	dmRead = false,      -- did we ever read our own damage total?
	dmSecret = false,    -- were damage meter values ever hidden?
	dmSpells = false,    -- did the per-spell breakdown ever work?
	dmLastError = nil,   -- why the most recent read failed, if it did
	castSecret = false,  -- were cast spell IDs ever secret?
	powerSecret = false, -- was our own resource ever secret?
}

local function round1(x) return math.floor(x * 10 + 0.5) / 10 end

---------------------------------------------------------------------------
-- Safe value access
---------------------------------------------------------------------------

local function Readable(v)
	if v == nil then return false end
	if canaccessvalue then return canaccessvalue(v) == true end
	return not IsSecret(v)
end
ns.Readable = Readable

local function Num(v)
	if Readable(v) and type(v) == "number" then return v end
end

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end

---------------------------------------------------------------------------
-- Damage meter reading
---------------------------------------------------------------------------

local DM = {}
Recorder.DM = DM

function DM.Available()
	if not (C_DamageMeter and Enum and Enum.DamageMeterType) then return false end
	if C_DamageMeter.IsDamageMeterAvailable then
		local ok, avail = pcall(C_DamageMeter.IsDamageMeterAvailable)
		if ok and Readable(avail) and not avail then return false end
	end
	return true
end

-- The most recent finished fight (highest session ID), plus its ID.
function DM.LatestSession(meterType)
	local list = SafeCall(C_DamageMeter.GetAvailableCombatSessions)
	local id
	if type(list) == "table" then
		for _, s in ipairs(list) do
			local sid = type(s) == "table" and Num(s.sessionID)
			if sid and (not id or sid > id) then id = sid end
		end
	end
	if id and C_DamageMeter.GetCombatSessionFromID then
		local s = SafeCall(C_DamageMeter.GetCombatSessionFromID, id, meterType)
		if type(s) == "table" then return s, id end
	end
	if Enum.DamageMeterSessionType and C_DamageMeter.GetCombatSessionFromType then
		local s = SafeCall(C_DamageMeter.GetCombatSessionFromType, Enum.DamageMeterSessionType.Current, meterType)
		if type(s) == "table" then return s, nil end
	end
end

local function IsMe(src)
	if type(src) ~= "table" then return false end
	if Readable(src.isLocalPlayer) and src.isLocalPlayer then return true end
	local guid = UnitGUID("player")
	if Readable(src.sourceGUID) and src.sourceGUID == guid then return true end
	local name = UnitName("player")
	if Readable(src.name) and src.name == name then return true end
	return false
end

-- Returns my totalAmount for a meter type, the source entry, the session ID,
-- and the number of sources (used for "enemies damaged").
function DM.MyTotal(meterType)
	local session, id = DM.LatestSession(meterType)
	if not session then return nil, "no session" end
	local sources = session.combatSources
	if type(sources) ~= "table" then return nil, "no combatSources" end
	for _, src in ipairs(sources) do
		if IsMe(src) then
			local amt = Num(src.totalAmount)
			if amt then return amt, src, id, #sources end
			Recorder.sources.dmSecret = true
			return nil, "my total is hidden"
		end
	end
	return nil, "player not in session", nil, #sources
end

-- Per-spell damage, if the client exposes a per-source breakdown.
function DM.MySpells(meterType, src, sessionID)
	local out = {}
	if type(src) ~= "table" or not Readable(src.sourceGUID) then return out end
	local detail
	if sessionID and C_DamageMeter.GetCombatSessionSourceFromID then
		detail = SafeCall(C_DamageMeter.GetCombatSessionSourceFromID, sessionID, meterType, src.sourceGUID)
	end
	if type(detail) ~= "table" and Enum.DamageMeterSessionType and C_DamageMeter.GetCombatSessionSourceFromType then
		detail = SafeCall(C_DamageMeter.GetCombatSessionSourceFromType, Enum.DamageMeterSessionType.Current, meterType, src.sourceGUID)
	end
	local spells = type(detail) == "table" and (detail.combatSpells or detail.spells)
	if type(spells) ~= "table" then return out end
	for _, sp in ipairs(spells) do
		if type(sp) == "table" then
			local id, amt = Num(sp.spellID), Num(sp.totalAmount)
			if id and amt and amt > 0 then out[id] = (out[id] or 0) + amt end
		end
	end
	return out
end

-- Fill a saved pull with damage numbers from the meter.
local function FillDamage(p)
	local S = Recorder.sources
	S.dmAvailable = DM.Available()
	if not S.dmAvailable then
		S.dmLastError = "C_DamageMeter not available"
		return
	end
	local T = Enum.DamageMeterType

	local done, src, sessionID, err = nil, nil, nil, nil
	if T.DamageDone ~= nil then
		local a, b, c = DM.MyTotal(T.DamageDone)
		if a then done, src, sessionID = a, b, c else err = b end
	end
	if not done then
		S.dmLastError = err or "DamageDone type missing"
		return
	end

	p.dmgDone = done
	p.hasDamage = true
	S.dmRead, S.dmLastError = true, nil

	local spells = DM.MySpells(T.DamageDone, src, sessionID)
	if next(spells) then
		p.bySpell = spells
		S.dmSpells = true
	end

	if T.DamageTaken ~= nil then
		local taken = DM.MyTotal(T.DamageTaken)
		if taken then p.dmgTaken = taken end
	end

	-- Healing, absorbs and the rest (for the Compare-two report). Not being
	-- listed in a session means none of it this fight: 0.
	local function Extra(meterType, withSpells)
		if meterType == nil then return nil end
		local amt, s, id = DM.MyTotal(meterType)
		if amt then
			return amt, withSpells and DM.MySpells(meterType, s, id) or nil
		elseif s == "player not in session" then
			return 0
		end
	end
	local heal, healSp = Extra(T.HealingDone, true)
	if heal then p.healDone = heal; if healSp and next(healSp) then p.healBySpell = healSp end end
	local abs, absSp = Extra(T.Absorbs, true)
	if abs then p.absorbs = abs; if absSp and next(absSp) then p.absorbBySpell = absSp end end
	p.avoidable = Extra(T.AvoidableDamageTaken)
	p.deaths = Extra(T.Deaths)
	p.interrupts = Extra(T.Interrupts)

	-- Every enemy you hit shows up as a source in "enemy damage taken".
	if T.EnemyDamageTaken ~= nil then
		local session = DM.LatestSession(T.EnemyDamageTaken)
		local list = session and session.combatSources
		if type(list) == "table" then p.targets = #list end
	end
end

---------------------------------------------------------------------------
-- Resource tracking: how long were we sitting at max rage/energy/etc.?
---------------------------------------------------------------------------

local function UpdatePower()
	if not cur then return end
	local now = GetTime()
	if cur.atCap then
		cur.capT = cur.capT + (now - cur.lastPowerT)
	end
	cur.lastPowerT = now

	local p, m = UnitPower("player"), UnitPowerMax("player")
	if not (Readable(p) and Readable(m)) then
		cur.atCap = false
		cur.flags.powerSecret = true
		Recorder.sources.powerSecret = true
		return
	end
	cur.atCap = (m or 0) > 0 and p >= m
end

---------------------------------------------------------------------------
-- Pull lifecycle
---------------------------------------------------------------------------

-- Before the pull: what you cast and how much mana you had, for the last few
-- seconds out of combat. A Seal or buff cast just before pulling belongs to
-- the fight, and the game hides your mana from addons once combat starts.
local PRE_PULL = 6
local preCasts, manaSamples, healthSamples = {}, {}, {}
local lastMana -- last mana we could read out of combat (no updates come while it's full)
local lastHealth
-- The last saved pull and when its fight ended: the time until the next
-- pull is its rest (drinking, eating, walking to the next mob).
local lastSaved, lastEndT

local function ReadMana()
	local mana = UnitPower("player", 0)
	if Readable(mana) and type(mana) == "number" then return mana end
end

-- Your own health is hidden from addons in combat; readable out of it.
local function ReadHealth()
	local h = UnitHealth("player")
	if Readable(h) and type(h) == "number" then return h end
end

local function ReadMax(fn, ...)
	local ok, v = pcall(fn, ...)
	if ok and Readable(v) and type(v) == "number" and v > 0 then return v end
end

-- Drop entries older than the pre-pull window. keepEntry: keep the newest
-- old one too (for mana: what you had when the window began, since no
-- update comes while your mana sits full).
local function Trim(list, now, keepEntry)
	local function old(i) return list[i] and now - list[i].t > PRE_PULL end
	while old(1) and (not keepEntry or old(2)) do table.remove(list, 1) end
end

local function SampleMana()
	if cur then return end
	local mana = ReadMana()
	if not mana then return end
	lastMana = mana
	local now = GetTime()
	manaSamples[#manaSamples + 1] = { t = now, mana = mana }
	Trim(manaSamples, now, true)
end

local function SampleHealth()
	if cur then return end
	local h = ReadHealth()
	if not h then return end
	lastHealth = h
	local now = GetTime()
	healthSamples[#healthSamples + 1] = { t = now, mana = h } -- (same shape as mana)
	Trim(healthSamples, now, true)
end

-- The most you had in the last few seconds before the pull.
local function PrePull(samples, now, read, last)
	Trim(samples, now, true)
	local v = read()
	for _, s in ipairs(samples) do
		if not v or s.mana > v then v = s.mana end
	end
	return v or last
end

local function StartPull()
	local _, classFile = UnitClass("player")
	local _, powerToken = UnitPowerType("player")
	local now = GetTime()

	cur = {
		v = 2,
		char = ns.CharKey(),
		class = classFile,
		spec = ns.GetSpec(),
		weapon = ns.WeaponKind(), -- shield / twohand / other
		level = UnitLevel("player"),
		label = ns.db.settings.label,
		profile = ns.Profiles.ActiveName(), -- the rotation the tracker was showing
		time = time(),
		power = powerToken,
		startT = now,
		castT = {}, castID = {},
		capT = 0, atCap = false, lastPowerT = now,
		flags = {},
		gear = ns.GearSnapshot(),
	}
	-- Mana at the pull (mana users), to see what each rotation costs: the most
	-- you had in the last few seconds, i.e. before any pre-pull casts.
	cur.manaStart = PrePull(manaSamples, now, ReadMana, lastMana)
	cur.healthStart = PrePull(healthSamples, now, ReadHealth, lastHealth)
	-- The time since the last fight is that fight's rest.
	if lastSaved and lastEndT and lastSaved.char == cur.char then
		lastSaved.gapAfter = round1(now - lastEndT)
	end
	lastSaved = nil
	Trim(preCasts, now)
	cur.preID = {}
	for _, c in ipairs(preCasts) do cur.preID[#cur.preID + 1] = c.id end
	wipe(preCasts)
	if ns.AB then ns.AB.TagPull(cur) end
	UpdatePower()
end

local function Announce(p)
	if not ns.db.settings.announce then return end
	local m = ns.Metrics(p)
	local dps = m.dps and string.format("%.1f DPS, ", m.dps) or "DPS n/a, "
	ns.Print(string.format("pull saved [%s] %.1fs, %s%d casts, ~%d%% downtime",
		ns.PullGroup(p), p.dur, dps, #p.castT, m.idlePct))
end

local function EndPull()
	if not cur then return end
	UpdatePower() -- close the final cap interval
	local p = cur
	cur = nil

	local dur = GetTime() - p.startT
	local settings = ns.db.settings
	lastEndT = GetTime()
	if dur < settings.minDuration or #p.castT == 0 then return end

	local saved = {
		v = p.v, char = p.char, class = p.class, spec = p.spec, weapon = p.weapon, level = p.level,
		label = p.label, profile = p.profile, time = p.time, power = p.power,
		dur = round1(dur),
		castT = p.castT, castID = p.castID,
		dmgDone = 0, dmgTaken = 0, bySpell = {}, targets = 0,
		hasDamage = false,
		capT = round1(p.capT),
		flags = p.flags,
		gear = p.gear,
		ab = p.ab, arm = p.arm, -- head-to-head test (ABTest.lua)
		preID = (p.preID and #p.preID > 0) and p.preID or nil, -- cast in the seconds before the pull
	}
	-- Mana used: read again once combat is over (hidden during it).
	local function ManaUsed()
		local mana = p.manaStart and ReadMana()
		if mana and p.manaStart - mana >= 0 then
			saved.manaUsed = p.manaStart - mana -- (less whatever regenerated during the fight)
		end
	end
	ManaUsed()
	-- Health lost: before the pull vs after it (hidden during the fight).
	-- Negative if you healed up past where you started.
	local function HealthLost()
		local h = p.healthStart and ReadHealth()
		if h then
			saved.healthLost = p.healthStart - h
			saved.healthMax = ReadMax(UnitHealthMax, "player")
		end
	end
	HealthLost()
	saved.manaMax = ReadMax(UnitPowerMax, "player", 0)

	local pulls = ns.db.pulls
	pulls[#pulls + 1] = saved
	while #pulls > settings.maxPulls do table.remove(pulls, 1) end
	if ns.AB then ns.AB.PullSaved(saved) end
	lastSaved = saved

	-- Give the damage meter a moment to close the session, then read it.
	C_Timer.After(1, function()
		if not saved.manaUsed then ManaUsed() end
		if not saved.healthLost then HealthLost() end
		if not saved.manaMax then saved.manaMax = ReadMax(UnitPowerMax, "player", 0) end
		-- Learn what each spell cast costs while it's readable (out of combat).
		if ns.ManaCost then
			for _, id in ipairs(saved.castID) do ns.ManaCost(id) end
		end
		FillDamage(saved)
		Announce(saved)
		if ns.UI.OnPullSaved then ns.UI.OnPullSaved() end
	end)
end

---------------------------------------------------------------------------
-- Event handlers
---------------------------------------------------------------------------

local function OnCast(unit, castGUID, spellID)
	if not cur then
		if Readable(spellID) then
			local now = GetTime()
			preCasts[#preCasts + 1] = { t = now, id = spellID }
			Trim(preCasts, now)
		end
		return
	end
	if not Readable(spellID) then
		if spellID ~= nil then
			cur.flags.castSecret = true
			Recorder.sources.castSecret = true
		end
		return
	end
	local i = #cur.castT + 1
	cur.castT[i] = round1(GetTime() - cur.startT)
	cur.castID[i] = spellID
end

frame:SetScript("OnEvent", function(_, event, ...)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		OnCast(...)
	elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
		UpdatePower()
		SampleMana()
	elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		SampleHealth()
	elseif event == "PLAYER_TARGET_CHANGED" then
		SampleMana() -- (picking a target is usually the start of a pull)
		SampleHealth()
	elseif event == "PLAYER_REGEN_DISABLED" then
		StartPull()
	elseif event == "PLAYER_REGEN_ENABLED" then
		EndPull()
	elseif event == "PLAYER_LEVEL_UP" then
		-- New spells usually arrive a moment after the level-up event.
		C_Timer.After(3, ns.SnapshotKnownSpells)
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
		if not InCombatLockdown() then ns.SnapshotKnownSpells() end
		SampleMana()
		SampleHealth()
	end
end)

function Recorder.Init()
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("PLAYER_LEVEL_UP")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("SPELLS_CHANGED")
	pcall(frame.RegisterEvent, frame, "PLAYER_TARGET_CHANGED")
	frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	frame:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	frame:RegisterUnitEvent("UNIT_MAXPOWER", "player")
	frame:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	frame:RegisterUnitEvent("UNIT_HEALTH", "player")
	frame:RegisterUnitEvent("UNIT_MAXHEALTH", "player")

	Recorder.sources.dmAvailable = DM.Available()

	-- Reloaded mid-fight: start recording now rather than losing the pull.
	if InCombatLockdown() or UnitAffectingCombat("player") then StartPull() end
end

function Recorder.IsRecording() return cur ~= nil end

---------------------------------------------------------------------------
-- /rb dmdump: show what the damage meter returns, to adapt field names.
---------------------------------------------------------------------------

local function Describe(t, depth, lines, indent)
	indent = indent or "  "
	if type(t) ~= "table" then return end
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do
		local v = t[k]
		local shown
		if not Readable(v) then
			shown = "<secret>"
		elseif type(v) == "table" then
			local n = 0
			for _ in pairs(v) do n = n + 1 end
			shown = "table (" .. n .. " entries)"
		else
			shown = tostring(v)
		end
		lines[#lines + 1] = indent .. tostring(k) .. " = " .. shown
		if type(v) == "table" and Readable(v) and depth > 0 then
			local first = v[1]
			if first ~= nil then
				lines[#lines + 1] = indent .. "  [1]:"
				Describe(first, depth - 1, lines, indent .. "    ")
			end
		end
	end
end

function Recorder.DumpReport()
	local lines = { "|cffffd100Damage meter dump|r", "" }
	if not C_DamageMeter then
		lines[#lines + 1] = "C_DamageMeter does not exist on this client."
		return lines
	end
	local fns = {}
	for k, v in pairs(C_DamageMeter) do if type(v) == "function" then fns[#fns + 1] = k end end
	table.sort(fns)
	lines[#lines + 1] = "Functions: " .. table.concat(fns, ", ")
	lines[#lines + 1] = "Available: " .. tostring(DM.Available())
	local types = {}
	for k, v in pairs(Enum.DamageMeterType or {}) do types[#types + 1] = k .. "=" .. tostring(v) end
	table.sort(types)
	lines[#lines + 1] = "Meter types: " .. table.concat(types, ", ")
	lines[#lines + 1] = ""

	local T = Enum.DamageMeterType or {}
	if T.DamageDone == nil then return lines end
	local session, id = DM.LatestSession(T.DamageDone)
	lines[#lines + 1] = "Latest DamageDone session (id " .. tostring(id) .. "):"
	if not session then
		lines[#lines + 1] = "  none. Fight something first."
		return lines
	end
	Describe(session, 2, lines)

	local amt, src, sid = DM.MyTotal(T.DamageDone)
	if type(src) == "table" then
		lines[#lines + 1] = ""
		lines[#lines + 1] = "My per-spell breakdown:"
		local detail
		if sid and C_DamageMeter.GetCombatSessionSourceFromID and Readable(src.sourceGUID) then
			detail = SafeCall(C_DamageMeter.GetCombatSessionSourceFromID, sid, T.DamageDone, src.sourceGUID)
		end
		if type(detail) == "table" then Describe(detail, 2, lines) else lines[#lines + 1] = "  not available" end
	else
		lines[#lines + 1] = ""
		lines[#lines + 1] = "Could not find my own total: " .. tostring(src)
	end
	return lines
end
