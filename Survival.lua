local ADDON, ns = ...

-- Survival icon: when your health drops in a fight, a green-ringed icon
-- beside the rotation tracker shows the one thing to press to stay alive
-- (and to rest less between pulls). Like the stop-a-cast icon it's extra:
-- your place in the rotation doesn't change.
--
-- Each class has a short ladder, checked top to bottom; the first rung whose
-- health threshold you're under and whose spell is ready right now wins.
-- Cooldowns move you down the ladder on their own: after Hammer of Justice
-- the icon turns to Holy Light, which then lands while the mob is stunned.

local S = {}
ns.Survival = S

-- Health thresholds (percent): low = heal yourself, danger = bigger
-- defensive, critical = last resort. Only `low` is a setting; the other
-- two sit below it.
local DEFAULTS = { on = true, low = 50 }
local function Settings()
	ns.db.survival = ns.db.survival or {}
	local s = ns.db.survival
	for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
	return s
end
S.Settings = Settings

-- Rungs: id (rank 1; any rank counts), at = "low" / "danger" / "critical",
-- target = needs a hostile target, notWith = skip while you have this debuff,
-- why = shown in /rb survival.
local HOLY_LIGHT, HOJ, DIVINE_PROT, LAY_ON_HANDS = 635, 853, 498, 633
S.LADDER = {
	PALADIN = {
		{ id = LAY_ON_HANDS, at = "critical", why = "Lay on Hands: a full heal when nothing else will do." },
		{ id = DIVINE_PROT, at = "danger", notWith = "Forbearance",
			why = "Divine Protection: no damage for a few seconds, then heal." },
		{ id = HOJ, at = "low", target = true,
			why = "Hammer of Justice: stun the mob so your Holy Light isn't knocked back." },
		{ id = HOLY_LIGHT, at = "low", why = "Holy Light: heal yourself." },
	},
	-- (`shift`: shown in Cat or Bear Form too, where the game calls heals
	-- unusable: the icon means "shift out and cast this".)
	DRUID = {
		{ id = 8936, at = "danger", shift = true,
			why = "Regrowth: a big heal now plus more over time. Shift out of Cat or Bear Form first." },
		{ id = 774, at = "low", shift = true,
			why = "Rejuvenation: instant and cheap, heals while you fight. Shift out of Cat or Bear Form first." },
	},
	-- (Healthstones are covered by the potion reminder.)
	WARLOCK = {
		{ id = 6789, at = "danger", target = true,
			why = "Death Coil: the mob runs in horror for 3 sec while you get health back." },
		{ id = 689, at = "low", target = true,
			why = "Drain Life: damage that heals you. Your DoTs keep ticking while you channel." },
	},
}

local function R(v) return v ~= nil and ns.Readable(v) end
local function Num(v) if R(v) and type(v) == "number" then return v end end

function S.Thresholds()
	local low = Settings().low
	return { low = low, danger = math.floor(low / 2), critical = math.floor(low * 0.3) }
end

-- What the checks saw this session (shown on the Alerts tab), to tell
-- "the game hides your health" from "never low enough" from "no spell ready".
S.seen = { checks = 0, hidden = 0, lowest = nil, why = "no fight yet" }

local function HealthPct()
	local cur, max = Num(UnitHealth("player")), Num(UnitHealthMax("player"))
	if cur and max and max > 0 then return cur / max * 100 end
end

local function InCombat()
	return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

-- A debuff on you by name; nil when hidden.
local function HasDebuff(name)
	for i = 1, 40 do
		local n
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
			if not ok then return nil end
			if not a then return false end
			n = a.name
		elseif UnitAura then
			local ok, x = pcall(UnitAura, "player", i, "HARMFUL")
			if not ok then return nil end
			if x == nil then return false end
			n = x
		else
			return nil
		end
		if not R(n) then return nil end
		if n == name then return true end
	end
	return false
end

-- Known, off cooldown, and enough mana (unreadable answers count as yes).
local function CanCast(id, anyForm)
	if not ns.Profiles.Knows(id) then return false end
	local T = ns.Tracker
	if T.OnCooldown and T.OnCooldown(id) then return false end
	if anyForm and ns.ActiveFormSpell() then return true end -- (unusable in a form: you shift out)
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if fn then
		local ok, usable = pcall(fn, ns.SpellName(id))
		if ok and R(usable) and not usable then return false end
	end
	return true
end

local function HostileTarget()
	if not UnitExists("target") then return false end
	local ok, v = pcall(UnitCanAttack, "player", "target")
	return ok and R(v) and v and true or false
end

local function Casting()
	if not UnitCastingInfo then return false end
	local ok, name = pcall(UnitCastingInfo, "player")
	return ok and name ~= nil
end

-- The game hides your health from addons in combat (WoW Forever), so Lua
-- can't compare it to the thresholds. It can still hand the hidden value
-- to the game: UnitHealthPercent with a step curve gives 1 below the
-- threshold and 0 above, used directly as an icon's opacity. So there's one
-- icon per band (low / danger / critical) in the same spot, the more urgent
-- on top, each faded in by the game itself.
S.LEVELS = { "low", "danger", "critical" } -- (bottom to top)

local curves = {}
local function Curve(pct)
	local c = curves[pct]
	if c == nil then
		c = false
		if C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType then
			local ok, made = pcall(C_CurveUtil.CreateCurve)
			if ok and made then
				made:SetType(Enum.LuaCurveType.Step)
				made:AddPoint(0, 1)
				made:AddPoint(pct / 100, 0)
				c = made
			end
		end
		curves[pct] = c
	end
	return c or nil
end

-- Opacity for a band, and whether there is one: 1 / 0 when your health can
-- be read, else the game's hidden answer. That one goes straight to
-- SetAlpha: never compare it, not even to nil (the game raises an error).
function S.Alpha(level, hp)
	local pct = S.Thresholds()[level]
	if hp then return (hp <= pct and 1 or 0), true end
	local curve = Curve(pct)
	if curve and UnitHealthPercent then
		local ok, v = pcall(UnitHealthPercent, "player", false, curve)
		if ok then return v, true end
	end
	return nil, false
end

-- For each band, the first rung that's ready: { low = rung, danger = rung,
-- critical = rung } (any may be missing), or nil when nothing should show.
function S.Plan()
	local s = Settings()
	if not s.on then return nil end
	local _, class = UnitClass("player")
	local ladder = S.LADDER[class or ""]
	if not ladder then return nil end
	if S.preview and GetTime() < S.preview then
		return { low = ladder[#ladder] }, true
	end
	if not InCombat() then return nil end
	if Casting() then S.seen.why = "you were casting"; return nil end
	local plan = {}
	for _, rung in ipairs(ladder) do
		if not plan[rung.at] and CanCast(rung.id, rung.shift)
			and not (rung.target and not HostileTarget())
			and not (rung.notWith and HasDebuff(rung.notWith)) then
			plan[rung.at] = rung
		end
	end
	return plan
end

-- The rung you'd see now, when your health can be read (else nil).
local visible
function S.Current() return visible end

function S.Update()
	local plan, preview = S.Plan()
	local hp = (not preview) and HealthPct() or nil
	local bands = {}
	visible = nil
	if plan then
		local seen = S.seen
		if not preview then
			seen.checks = seen.checks + 1
			if hp then
				if not seen.lowest or hp < seen.lowest then seen.lowest = hp end
			else
				seen.hidden = seen.hidden + 1
			end
		end
		for _, level in ipairs(S.LEVELS) do
			local rung = plan[level]
			if rung then
				local a, have
				if preview then a, have = 1, true else a, have = S.Alpha(level, hp) end
				-- readable and above the threshold: don't show it at all. (Only
				-- compare when it's readable: comparing the game's hidden value
				-- is an error.)
				if have and not ((hp or preview) and a == 0) then
					bands[level] = { rung = rung, alpha = a }
					if hp or preview then visible = rung end -- (later = more urgent)
				end
			end
		end
		if not preview then
			if visible then seen.why = "showing " .. ns.SpellName(visible.id)
			elseif hp then seen.why = string.format("health %d%%, above %d%% (or nothing ready)", hp, S.Thresholds().low)
			elseif next(bands) then seen.why = "health hidden: the game fades the icon in below the threshold"
			else seen.why = "health hidden and the game's health curve isn't available" end
		end
	end
	if ns.Tracker.ShowSurvival then ns.Tracker.ShowSurvival(bands, visible) end
	return visible
end

-- Show Holy Light (or your class's last rung) for 4 seconds, to see where it sits.
function S.Preview()
	S.preview = GetTime() + 4
	S.Update()
	C_Timer.After(4.05, S.Update)
end

function S.Available()
	local _, class = UnitClass("player")
	return S.LADDER[class or ""] ~= nil
end

function S.Status()
	local s, th = Settings(), S.Thresholds()
	local hp = HealthPct()
	local lines = {
		"Survival icon: " .. (s.on and "|cff00ff00on|r" or "|cffff6060off|r") .. string.format(
			"   heal below %d%%, defensive below %d%%, last resort below %d%%", th.low, th.danger, th.critical),
		"  Your health now: " .. (hp and string.format("%d%%", hp) or "hidden by the game")
			.. ((C_CurveUtil and UnitHealthPercent) and "  (in fights the game fades the icon in for us)" or ""),
		string.format("  In fights this session: %d checks, health hidden in %d, lowest seen %s",
			S.seen.checks, S.seen.hidden, S.seen.lowest and string.format("%d%%", S.seen.lowest) or "-"),
		"  Last check: " .. S.seen.why,
	}
	local _, class = UnitClass("player")
	for _, rung in ipairs(S.LADDER[class or ""] or {}) do
		local state = not ns.Profiles.Knows(rung.id) and "not learned"
			or (CanCast(rung.id) and "ready" or "not ready")
		lines[#lines + 1] = string.format("  below %d%%: %s (%s)", th[rung.at], rung.why, state)
	end
	if not S.Available() then lines[#lines + 1] = "  (No survival ladder for your class yet.)" end
	return lines
end

local f = CreateFrame("Frame")
local acc = 0
f:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < 0.2 then return end
	acc = 0
	if InCombat() then S.Update() end -- (the opacity follows your health; leaving combat hides it via the event)
end)
f:SetScript("OnEvent", function(_, event)
	-- (after your cast: a moment later, once the tracker has noted it)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then C_Timer.After(0, S.Update) else S.Update() end
end)

function S.Init()
	Settings()
	-- saved with the addon's data on /reload or logout, so it can be read afterwards
	ns.db.survivalSeen = S.seen
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
	pcall(f.RegisterUnitEvent, f, "UNIT_HEALTH", "player")
end
