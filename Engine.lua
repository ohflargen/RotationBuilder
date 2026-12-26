local ADDON, ns = ...

-- Dynamic priority engine.
--
-- Several times a second it scores every spell in your class/spec priority
-- (Priorities.lua) plus your combat buffs and trinkets:
--   * not learned, wrong form/stance, no target, proc not lit  -> left out
--   * on cooldown, DoT/buff still up, waiting for Rage/mana    -> queued, with
--                                                                 the time until ready
--   * ready                                                     -> weight + boosts
-- The highest-scoring ready spell is "now"; the next few (ready ones by
-- score, then the soonest off cooldown) are the queue. When nothing at all
-- is ready, your auto attack / wand is "now".
--
-- WoW Forever runs on the Midnight client, where target debuffs, your own
-- buffs, cooldowns and health can be hidden from addons in combat ("secret"
-- values). Every read below checks for that and falls back to timers the
-- engine keeps itself: when you cast a DoT/buff it starts a timer using the
-- real duration (learned out of combat, when the game shows it) or the
-- guide's default. Health/mana for the potion reminder fall back to a
-- client-drawn curve (the game evaluates the threshold; we never see the
-- number).

local E = {}
ns.Engine = E

local REFRESH = 2       -- re-apply DoTs/buffs with this many seconds or less left
local GCD_MAX = 1.6     -- cooldowns this short are just the global cooldown
local READY_SLACK = 0.4 -- a cooldown about to finish counts as ready
local NEVER = math.huge

E.now, E.queue, E.states = nil, {}, {}

---------------------------------------------------------------------------
-- Safe reads
---------------------------------------------------------------------------

local function R(v) return v ~= nil and ns.Readable(v) end
local function Num(v) if R(v) and type(v) == "number" then return v end end

local function Name(id)
	local n = ns.SpellName(id)
	if not n or n:find("^spell:") or n:find("^item:") then return nil end
	return n
end

local function InCombat() return (InCombatLockdown() or UnitAffectingCombat("player")) and true or false end

local function HostileTarget()
	if not UnitExists("target") then return false end
	local ok, can = pcall(UnitCanAttack, "player", "target")
	local ok2, dead = pcall(UnitIsDead, "target")
	if not ok or not R(can) then return true end -- unknown: assume yes
	return can and not (ok2 and R(dead) and dead) or false
end

local function TargetKey()
	local g = UnitGUID("target")
	return R(g) and g or "target"
end

-- Percent of your health / a power type, or nil if hidden.
local function Pct(cur, max)
	cur, max = Num(cur), Num(max)
	if cur and max and max > 0 then return cur / max * 100 end
end
local function HealthPct() return Pct(UnitHealth("player"), UnitHealthMax("player")) end
local function ManaPct() return Pct(UnitPower("player", 0), UnitPowerMax("player", 0)) end
local function Power() return Num(UnitPower("player")) end -- your main resource (Rage/Energy/Mana)

local function ComboPoints()
	if GetComboPoints then
		local ok, n = pcall(GetComboPoints, "player", "target")
		if ok and Num(n) then return n end
	end
	local cp = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4
	return Num(UnitPower("player", cp))
end

local function CreatureType()
	if not UnitCreatureType then return nil end
	local ok, t = pcall(UnitCreatureType, "target")
	if ok and R(t) then return t end
end

-- Is the target in range for this spell? true / false, or nil when the game
-- can't say (no range limit, unknown, or hidden). Ranged shots also report
-- "out of range" when the target is inside their minimum range.
local function SpellInRange(name)
	local fn = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
	if not fn or not name then return nil end
	local ok, r = pcall(fn, name, "target")
	if ok and R(r) and r ~= nil then return r == true or r == 1 end
	return nil
end
E.SpellInRange = SpellInRange

---------------------------------------------------------------------------
-- Auras (with timer fallback)
---------------------------------------------------------------------------

-- Find an aura by name. Returns true/false plus expiry time and duration
-- when readable, or nil if the game hides auras right now.
local function FindAura(unit, filter, name)
	for i = 1, 40 do
		local aName, dur, expires
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
			if not ok then return nil end
			if not a then return false end
			aName, dur, expires = a.name, a.duration, a.expirationTime
		elseif UnitAura then
			local ok, n, _, _, _, d, e = pcall(UnitAura, unit, i, filter)
			if not ok then return nil end
			if n == nil then return false end
			aName, dur, expires = n, d, e
		else
			return nil
		end
		if not R(aName) then return nil end
		if aName == name then
			local d, e = Num(dur), Num(expires)
			return true, (e and e > 0) and e or nil, (d and d > 0) and d or nil
		end
	end
	return false
end
E.FindAura = FindAura

-- Timers from your own casts: [targetKey][auraName] = cast time; "player" for self buffs.
local timers = {}
local lastCast = {} -- [spellName] = time of your last successful cast

local function StartTimer(key, aura)
	timers[key] = timers[key] or {}
	timers[key][aura] = GetTime()
end

local function TimerLeft(key, aura, dur)
	local t = timers[key] and timers[key][aura]
	if not t or not dur then return nil end
	return t + dur - GetTime()
end

-- Expiry times seen while auras were readable: [key][auraName] = expiry
-- (math.huge for forms/long buffs). Used in combat when auras are hidden, so
-- a buff applied before the fight (or before a /reload) isn't "missing".
local seenExpiry = {}

local function SeenLeft(key, aura)
	local t = seenExpiry[key] and seenExpiry[key][aura]
	if t then return t - GetTime() end
end

local function AuraName(st) return st.auraName or st.name end

-- How long the effect lasts: learned (exact), else the guide's default.
local function Duration(st)
	local a = AuraName(st)
	local learned = (st.kind == "buff") and ns.db.buffDur[a] or (ns.db.dotDur and ns.db.dotDur[a])
	return learned or st.entry.dur or 12
end

-- true when the client says auras are hidden from addons right now, false
-- when it says they aren't, nil when it can't tell us.
local function AurasHidden()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret then
		local ok, v = pcall(C_Secrets.ShouldAurasBeSecret)
		if ok and R(v) then return v and true or false end
	end
end

-- Seconds left on your DoT/debuff/buff (0 if missing).
local function EffectLeft(st)
	local a = AuraName(st)
	local onTarget = st.kind ~= "buff"
	local hidden = AurasHidden()
	local key = onTarget and TargetKey() or "player"
	if hidden ~= true then
		local found, expires = FindAura(onTarget and "target" or "player", onTarget and "HARMFUL|PLAYER" or "HELPFUL", a)
		if found == true then
			E.auraMode = "read"
			seenExpiry[key] = seenExpiry[key] or {}
			seenExpiry[key][a] = expires or NEVER -- no timer: a form or a long buff
			if expires then return expires - GetTime() end
			return NEVER
		end
		-- Not found. Trust that out of combat, or when the client says auras
		-- are visible; in combat an empty list may just mean "hidden".
		if found == false and (hidden == false or not InCombat()) then
			if seenExpiry[key] then seenExpiry[key][a] = nil end
			return 0
		end
	end
	-- Hidden: use our own cast timer, or the expiry we last saw, whichever
	-- is later.
	E.auraMode = "timer"
	local left = TimerLeft(key, a, Duration(st))
	local seen = SeenLeft(key, a)
	if seen and (not left or seen > left) then left = seen end
	return left and math.max(left, 0) or 0
end

local function TotemLeft(st)
	if GetTotemInfo then
		local ok, have, _, start, dur = pcall(GetTotemInfo, st.entry.slot or 1)
		if ok and R(have) then
			if not have then return 0 end
			start, dur = Num(start), Num(dur)
			if start and dur then return start + dur - GetTime() end
			return NEVER
		end
	end
	local left = TimerLeft("player", "totem" .. (st.entry.slot or 1), Duration(st))
	return left and math.max(left, 0) or 0
end

---------------------------------------------------------------------------
-- Cooldowns, usability, procs
---------------------------------------------------------------------------

local function BaseCooldown(id)
	if not GetSpellBaseCooldown or id < 0 then return nil end
	local ok, ms = pcall(GetSpellBaseCooldown, id)
	ms = ok and Num(ms)
	if ms and ms > GCD_MAX * 1000 then return ms / 1000 end
end

-- Seconds until it's off cooldown (0 = ready). Falls back to your last cast
-- + the learned (or base) cooldown when the game hides cooldowns.
local function CooldownLeft(id, name)
	local ok, start, duration
	if id < 0 then
		local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
		if fn then ok, start, duration = pcall(fn, -id) end
	elseif C_Spell and C_Spell.GetSpellCooldown then
		local info
		ok, info = pcall(C_Spell.GetSpellCooldown, name)
		if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		ok, start, duration = pcall(GetSpellCooldown, name)
	end
	start, duration = Num(start), Num(duration)
	if ok and start and duration then
		if start <= 0 or duration <= GCD_MAX then return 0 end
		ns.db.cd[name] = duration -- remember for when it's hidden
		return math.max(start + duration - GetTime(), 0)
	end
	local t = lastCast[name]
	local cd = ns.db.cd[name] or (id > 0 and BaseCooldown(id))
	if t and cd then return math.max(t + cd - GetTime(), 0) end
	return 0
end
E.CooldownLeft = CooldownLeft

-- "yes", "power" (only lacks Rage/mana), "no" (wrong form, needs a proc,
-- target above 20%, ...). Hidden answers count as "yes".
local function Usable(id, name)
	if id < 0 then
		local fn = (C_Item and C_Item.IsUsableItem) or IsUsableItem
		if not fn then return "yes" end
		local ok, u, noMana = pcall(fn, -id)
		if not ok or not R(u) then return "yes" end
		if u then return "yes" end
		return (R(noMana) and noMana) and "power" or "no"
	end
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return "yes" end
	local ok, u, noPower = pcall(fn, name)
	if not ok or not R(u) then return "yes" end
	if u then return "yes" end
	return (R(noPower) and noPower) and "power" or "no"
end

-- Proc highlights: the game lights up a spell's action button when a proc
-- makes it worth casting (Nightfall, Missile Barrage, Maelstrom, ...).
local glowing = {} -- [spellName] = true
local function Glowing(id, name)
	if glowing[name] then return true end
	local fn = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
	if fn and id > 0 then
		local ok, on = pcall(fn, ns.KnownRank and ns.KnownRank(id) or id)
		if ok and R(on) and on then return true end
	end
	return false
end

local function AuraIdName(a) return type(a) == "number" and Name(a) or a end

local function PlayerHas(aura)
	local n = AuraIdName(aura)
	return n and FindAura("player", "HELPFUL", n) == true
end

---------------------------------------------------------------------------
-- Building the list
---------------------------------------------------------------------------

local list = {}    -- resolved entries for the current class/spec
local specLabel = "?"
local fallback = {}

local knownCache = {}
local function Known(id)
	local k = knownCache[id]
	if k == nil then
		k = ns.Profiles.Knows(id) and true or false
		-- Racials and Shoot live on the spellbook's General tab, which the
		-- name scan skips; ask the game directly too.
		local fn = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnownOrOverridesKnown
		if not k and fn and id > 0 then
			local ok, v = pcall(fn, id)
			if ok and R(v) and v then k = true end
		end
		knownCache[id] = k
	end
	return k
end

-- Pick the first alternative you know.
local function Resolve(ids)
	if type(ids) ~= "table" then ids = { ids } end
	for _, id in ipairs(ids) do
		if Name(id) and Known(id) then return id, Name(id) end
	end
end

local function Classify(class)
	local _, classFile = UnitClass("player")
	return class or classFile
end

local SPEC_NAMES = {
	beast = "Beast Mastery", feral = "Feral",
}

function E.SpecLabel() return specLabel end

-- Rebuild from your class, spec, spellbook and trinkets.
function E.Rebuild()
	wipe(knownCache)
	wipe(list)
	local class = Classify()
	local spec = ns.PlaySpec()
	E.builtSpec, E.builtClass = spec, class
	local data, key, default = ns.Priorities.For(class, spec)
	local nice = SPEC_NAMES[key or ""] or (key and (key:sub(1, 1):upper() .. key:sub(2))) or "?"
	local cls = class and (class:sub(1, 1) .. class:sub(2):lower()) or "?"
	specLabel = nice .. " " .. cls .. (default and " (default)" or "")

	local seen = {}
	local function add(entry, extra)
		local id, name = Resolve(entry.id)
		if not id then return end
		-- Long buffs (Blessings, Auras, armors) are in the watch row instead.
		if ns.Watch and ns.Watch.IsWatched(id) then return end
		-- The same spell may appear twice with different conditions (Shadow
		-- Bolt on a Nightfall proc and as a plain filler), but not as two
		-- combat buffs, and an entry shared between lists counts once.
		local k = entry.kind == "cd" and (name .. "#cd") or entry
		if seen[k] or (entry.kind ~= "cd" and seen[name .. "#cd"]) then return end
		seen[k] = true
		local st = { entry = entry, id = id, name = name, kind = entry.kind }
		if entry.aura then st.auraName = AuraIdName(entry.aura) end
		for k2, v in pairs(extra or {}) do st[k2] = v end
		list[#list + 1] = st
	end

	if ns.db.hud.cooldowns ~= false then
		local P = ns.Priorities.COMBAT_CDS
		for _, group in ipairs({ P.ALL, P[class] or {} }) do
			for _, e in ipairs(group) do
				add({ id = e.id, w = 99, kind = "cd", note = e.note })
			end
		end
		-- Equipped on-use trinkets
		if GetInventoryItemID then
			for _, slot in ipairs({ 13, 14 }) do
				local item = GetInventoryItemID("player", slot)
				if item and ns.ItemUseSpell(-item) then
					local nm = ns.SpellName(-item)
					if nm and not nm:find("^item:") and not seen[nm] then
						seen[nm] = true
						list[#list + 1] = { entry = { w = 98, kind = "cd", note = "On-use trinket" }, id = -item, name = nm, kind = "cd" }
					end
				end
			end
		end
	end
	for _, e in ipairs(data or {}) do add(e) end

	wipe(fallback)
	for _, id in ipairs(ns.Priorities.FALLBACK[class] or { 6603 }) do
		local n = Name(id)
		if n then fallback[#fallback + 1] = { entry = { w = 0, note = "Nothing else is ready: auto attack / wand." }, id = id, name = n, fallback = true } end
	end
	E.dirty = true
	return #list
end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------

-- Evaluate one entry. Sets st.ready, st.wait (seconds), st.score, st.why.
local function Evaluate(st, ctx)
	local e = st.entry
	st.ready, st.wait, st.score, st.why = false, NEVER, e.w or 0, nil
	local function no(why, wait) st.why = why; st.wait = wait or NEVER; return st end

	local selfOnly = st.kind == "buff" or st.kind == "cd" or st.kind == "totem"
	if (st.kind == "cd" or e.combat) and not ctx.combat then return no("combat only") end
	if not ctx.combat then
		if e.opener then
			if not ctx.target then return no("needs an enemy target") end
		elseif not (e.ooc and selfOnly) and not ctx.target then
			return no("out of combat")
		end
	end
	if not selfOnly and not ctx.target then return no("needs an enemy target") end
	if e.opener and ctx.combat and not e.glow then
		-- Openers that are also part of the fight (Hunter's Mark, Pyroblast)
		-- fall through; pure openers (Charge, Garrote) wait for next pull.
		if not e.kind then return no("opener: next pull") end
	end
	-- Only while your target is hitting you, not your pet (Intimidation).
	-- Unknown (hidden) counts as no.
	if e.onMe and ctx.onMe ~= true then return no("your target isn't on you") end
	-- A summon with a limit (Summon Hawk: 2 out for 18 sec): wait for one to end.
	if e.maxActive and ns.Tracker and ns.Tracker.RecentCasts then
		local n, ends = ns.Tracker.RecentCasts(st.name, e.dur or 0)
		if n >= e.maxActive then return no(n .. " already out", ends - GetTime()) end
	end
	if e.creature then
		local ct = ctx.creature
		local match = false
		for _, c in ipairs(e.creature) do if c == ct then match = true end end
		if ct and not match then return no("only vs " .. table.concat(e.creature, "/")) end
	end
	-- Strength of Earth Totem on a normal mob, solo: the fight's too short.
	if st.id > 0 and ns.Tracker and ns.Tracker.NotWorth and ns.Tracker.NotWorth(st.id) then
		return no("only in a group or on an elite")
	end
	-- Area spells (Consecration) against a single enemy: not worth the mana.
	if ns.Enemies and st.id > 0 and ns.Enemies.TooFew(st.id, st.name) then
		if ns.Enemies.SoloMana(st.id, st.name) then return no("one enemy: saving mana") end
		return no("one enemy: area spells need " .. ns.Enemies.Settings().min .. "+")
	end
	-- Range. Melee abilities drop out entirely while you're at range; a shot
	-- or spell that's out of range either drops out (you're too close to
	-- shoot, e.g. the hunter dead zone) or waits dimmed in the queue (you're
	-- just too far: walk in). Unknown range never hides anything.
	if not selfOnly and st.id > 0 and ctx.target then
		local inRange = SpellInRange(st.name)
		if e.melee then
			-- Traps etc. have no target range: use "are you in melee range".
			-- "Are you in melee range", not the spell's own answer: Raptor
			-- Strike waits for your next swing, so the game takes it at any
			-- distance. Unknown counts as out: a hunter at range never sees it.
			if ctx.melee ~= true then return no("out of melee range") end
		elseif inRange == false then
			if ctx.melee then return no("too close") end
			return no("out of range", 1)
		end
	end

	-- Effect already up?
	if st.kind == "dot" or st.kind == "debuff" or st.kind == "buff" then
		local left = EffectLeft(st)
		if left and left > REFRESH + (ctx.ahead or 0) then
			return no("active", left - REFRESH)
		end
	elseif st.kind == "totem" then
		local left = TotemLeft(st)
		if left > REFRESH then return no("totem already placed", left - REFRESH) end
	end

	-- Needs a proc?
	local proc = false
	if e.glow then
		proc = Glowing(st.id, st.name) or (e.procAura and PlayerHas(e.procAura)) or false
		if not proc and not (e.opener and not ctx.combat) then return no("waiting for proc") end
	end

	-- Cooldown first, so "why" shows the real wait.
	local cd = CooldownLeft(st.id, st.name)
	if cd > READY_SLACK then return no("cooldown", cd) end

	-- Resource conditions (skipped when hidden)
	if e.cp and ctx.cp and ctx.cp < e.cp then return no(e.cp .. " combo points") end
	if e.power and ctx.power and ctx.power < e.power then return no("needs " .. e.power .. " power", 1.5) end
	-- "Only when low" needs to actually see your Rage/Energy (Bloodrage, Tiger's Fury).
	if e.below and (not ctx.power or ctx.power >= e.below) then return no("only below " .. e.below .. " power") end
	if e.manaBelow then
		if not ctx.mana or ctx.mana >= e.manaBelow then return no("mana is fine") end
	end
	if e.healthAbove then
		if not ctx.health or ctx.health <= e.healthAbove then return no("health too low") end
	end

	local u = Usable(st.id, st.name)
	if u == "no" then return no("not usable now") end
	if u == "power" then return no("waiting for rage/energy/mana", 1) end

	-- Ready: apply boosts.
	local score = e.w or 0
	for _, b in ipairs(e.boost or {}) do
		local on = false
		if b.glow then on = proc or Glowing(st.id, st.name)
		elseif b.aura then on = PlayerHas(b.aura)
		elseif b.pack then on = ns.Enemies and ns.Enemies.Pack() or false
		elseif b.creature and ctx.creature then
			for _, c in ipairs(b.creature) do if c == ctx.creature then on = true end end
		end
		if on then score = score + (b.add or 0) end
	end
	if proc then score = score + 5 end
	st.ready, st.wait, st.score, st.why = true, 0, score, "ready"
	return st
end

E._Evaluate = Evaluate -- (for tests)

local function Context()
	return {
		combat = InCombat(),
		target = HostileTarget(),
		power = Power(),
		cp = ComboPoints(),
		mana = ManaPct(),
		health = HealthPct(),
		creature = CreatureType(),
		ahead = E.ahead or 0,
	}
end

local function Better(a, b)
	if a.ready ~= b.ready then return a.ready end
	if a.ready then
		if a.score ~= b.score then return a.score > b.score end
	else
		-- Up next: most important first (Mortal Strike back in 3 s beats a
		-- Heroic Strike waiting on Rage), then whichever is back sooner.
		if a.score ~= b.score then return a.score > b.score end
		if a.wait ~= b.wait then return a.wait < b.wait end
	end
	return a.name < b.name
end

-- Recompute "now" and the queue. Returns true if what's shown changed.
local specCheck = 0
function E.Update()
	if #list == 0 and #fallback == 0 then E.Rebuild() end
	-- Talents can load a moment after login (or change): every 2 s, rebuild
	-- if the spec the list was built for is out of date.
	local t = GetTime()
	if t - specCheck > 2 then
		specCheck = t
		local _, class = UnitClass("player")
		if ns.PlaySpec() ~= E.builtSpec or class ~= E.builtClass then E.Rebuild() end
	end
	local ctx = Context()
	if ctx.target then
		-- Mongoose Bite / Wing Clip, Auto Shot in range, interact distance
		-- (Tracker.InMelee). true / false / nil: false must stay false.
		if ns.Tracker and ns.Tracker.InMelee then ctx.melee = ns.Tracker.InMelee() end
		-- Is your target attacking you? true / false / nil (hidden).
		local ok, v = pcall(UnitIsUnit, "targettarget", "player")
		if ok and R(v) then ctx.onMe = v and true or false end
	end
	E.ctx = ctx
	local ready, waiting = {}, {}
	for _, st in ipairs(list) do
		Evaluate(st, ctx)
		if st.ready then ready[#ready + 1] = st
		elseif st.wait < 30 then waiting[#waiting + 1] = st end
	end
	table.sort(ready, Better)
	table.sort(waiting, Better)

	local now = ready[1]
	if not now and (ctx.combat or ctx.target) then
		for _, f in ipairs(fallback) do
			-- Auto Attack is always there; Shoot / Auto Shot need the spell (and a wand).
			-- (ns.SpellName calls 6603 "Melee", which isn't a castable name, so
			-- don't ask the game whether it's usable.)
			-- Auto Shot / wand only when the target is in range for it (a hunter
			-- in melee falls back to Auto Attack).
			-- Auto Attack only when you're not known to be out of melee range.
			if (f.id == 6603 and not (ctx.target and ctx.melee == false))
				or (f.id ~= 6603 and Known(f.id) and Usable(f.id, f.name) == "yes"
				and not (ctx.target and SpellInRange(f.name) == false)) then
				f.ready, f.wait, f.score, f.why = true, 0, 0, "nothing else is ready"
				now = f
				break
			end
		end
	end

	local q, want = {}, (ns.db.hud.queue or 3)
	local shown = {}
	if now then shown[now.name] = true end
	local function push(st)
		if #q >= want or shown[st.name] then return end
		shown[st.name] = true
		q[#q + 1] = st
	end
	for i = 2, #ready do push(ready[i]) end
	for _, st in ipairs(waiting) do push(st) end

	-- Did anything visible change?
	local sig = (now and now.name or "-") .. (now and now.ready and "+" or "")
	for _, st in ipairs(q) do
		sig = sig .. "|" .. st.name .. (st.ready and "+" or math.floor(st.wait))
	end
	local changed = sig ~= E.sig or E.dirty
	E.sig, E.dirty = sig, false
	E.now, E.queue = now, q
	return changed
end

---------------------------------------------------------------------------
-- Potions: separate from the priority. Flags a healing potion / Healthstone
-- below hud.healthPct health and a mana potion below hud.manaPct mana.
---------------------------------------------------------------------------

local HEAL_WORDS = { "healthstone", "healing potion", "healing draught", "rejuvenation potion", "healing tonic" }
local MANA_WORDS = { "mana potion", "mana draught", "rejuvenation potion", "mana agate", "mana jade",
	"mana citrine", "mana ruby", "mana tonic" }
local MANA_CLASSES = { MAGE = true, PRIEST = true, WARLOCK = true, PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = true }

E.potion = { health = nil, mana = nil } -- item IDs (positive)
E.HEAL_WORDS, E.MANA_WORDS, E.MANA_CLASSES = HEAL_WORDS, MANA_WORDS, MANA_CLASSES

local function ItemLevelReq(item)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not fn then return 0, 0 end
	local ok, _, _, _, ilvl, req = pcall(fn, item)
	if not ok then return 0, 0 end
	return Num(req) or 0, Num(ilvl) or 0
end
E.ItemLevelReq = ItemLevelReq

local function Matches(name, words)
	name = name:lower()
	for _, w in ipairs(words) do if name:find(w, 1, true) then return true end end
	return false
end

function E.ScanPotions()
	local best = {}
	local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	local itemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
	if not (numSlots and itemID) then return end
	local level = UnitLevel("player") or 1
	local function consider(kind, item, name)
		local req, ilvl = ItemLevelReq(item)
		if req > level then return end
		-- Healthstones first (own cooldown), then the best potion.
		local rank = (name:lower():find("healthstone", 1, true) and 1000 or 0) + ilvl
		if not best[kind] or rank > best[kind].rank then best[kind] = { item = item, rank = rank } end
	end
	for bag = 0, 4 do
		for slot = 1, (numSlots(bag) or 0) do
			local item = itemID(bag, slot)
			if item and ns.ItemUseSpell(-item) then
				local name = ns.SpellName(-item)
				if name and not name:find("^item:") then
					if Matches(name, HEAL_WORDS) then consider("health", item, name) end
					if Matches(name, MANA_WORDS) then consider("mana", item, name) end
				end
			end
		end
	end
	local _, class = UnitClass("player")
	E.potion.health = best.health and best.health.item
	E.potion.mana = MANA_CLASSES[class] and best.mana and best.mana.item or nil
end

-- Number step curve (1 below pct, 0 above): the way the survival icon reads
-- hidden health, proven in game. The answer only ever goes to SetAlpha.
local numCurves = {}
local function NumCurve(pct)
	if numCurves[pct] ~= nil then return numCurves[pct] or nil end
	local c = false
	if C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType then
		local ok, curve = pcall(C_CurveUtil.CreateCurve)
		if ok and curve then
			local ok1 = pcall(curve.SetType, curve, Enum.LuaCurveType.Step)
			local ok2 = pcall(curve.AddPoint, curve, 0, 1)
			local ok3 = pcall(curve.AddPoint, curve, pct / 100, 0)
			if ok1 and ok2 and ok3 then c = curve end
		end
	end
	numCurves[pct] = c
	return c or nil
end
function E.ResetCurves() wipe(numCurves) end

-- For one potion kind: "show" / "hide", or { hidden = true, alpha = the
-- game's hidden answer } (1 below the threshold, 0 above) for the widgets
-- to pass to SetAlpha. Never compare that answer, not even to nil.
-- (why: what the last check in a fight decided, saved for /rb why and
-- for reading the saved data after a /reload)
local function PotionState(kind)
	local item = E.potion[kind]
	if not InCombat() then return "hide" end
	local seen = E.potionSeen[kind]
	seen.checks = (seen.checks or 0) + 1
	if not ns.db.hud.potions then seen.why = "potion reminder is off"; return "hide" end
	if not item then
		seen.why = kind == "mana" and not MANA_CLASSES[select(2, UnitClass("player")) or ""]
			and "not a mana class" or "no potion found in your bags"
		return "hide"
	end
	seen.item = ns.SpellName(-item)
	local count = ns.ItemCount(-item)
	if not (R(count) and count > 0) then seen.why = "none left"; return "hide" end
	local left = CooldownLeft(-item, ns.SpellName(-item))
	if left > READY_SLACK then seen.why = string.format("on cooldown (%ds)", math.floor(left)); return "hide" end
	local pctNow, threshold
	if kind == "health" then pctNow, threshold = HealthPct(), ns.db.hud.healthPct
	else pctNow, threshold = ManaPct(), ns.db.hud.manaPct end
	if pctNow then
		seen.why = string.format("readable: %d%% (shows below %d%%)", math.floor(pctNow), threshold)
		return pctNow < threshold and "show" or "hide"
	end
	-- Hidden value: let the game evaluate the threshold.
	seen.why = string.format("hidden: the game fades the icon in below %d%%", threshold)
	seen.hidden = (seen.hidden or 0) + 1
	local curve = NumCurve(threshold)
	if not curve then seen.why = "hidden, and the game's curve isn't available"; return "hide" end
	local ok, alpha
	if kind == "health" and UnitHealthPercent then
		ok, alpha = pcall(UnitHealthPercent, "player", false, curve)
	elseif kind == "mana" and UnitPowerPercent then
		ok, alpha = pcall(UnitPowerPercent, "player", 0, false, curve)
	end
	if ok then return { hidden = true, alpha = alpha } end
	seen.why = "hidden, and the game wouldn't read it: " .. tostring(alpha)
	return "hide"
end

E.potionState = { health = "hide", mana = "hide" }
E.potionSeen = { health = {}, mana = {} }
function E.UpdatePotions()
	for _, kind in ipairs({ "health", "mana" }) do
		local ok, st = pcall(PotionState, kind)
		if not ok then E.potionSeen[kind].why = "error: " .. tostring(st); st = "hide" end
		E.potionState[kind] = st
	end
	if ns.Tracker.RenderPotions then ns.Tracker.RenderPotions() end
	-- what the icon did (after drawing)
	local hud = ns.Tracker.Widgets and ns.Tracker.Widgets()
	if hud and hud.potions and InCombat() then
		for kind, b in pairs(hud.potions) do
			E.potionSeen[kind].icon = (b:IsShown() and "up (opacity up to the game)" or "hidden")
				.. (hud:IsShown() and "" or ", tracker hidden")
		end
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function StateFor(name)
	for _, st in ipairs(list) do if st.name == name then return st end end
end

-- After a cast: start DoT/buff timers and learn real durations when the
-- game shows them (out of combat, or if Forever allows it).
local function OnCast(spellID)
	local name = Name(spellID)
	if not name then return end
	local now = GetTime()
	lastCast[name] = now
	local st = StateFor(name)
	-- Items cast their use spell: credit the item too.
	for _, s in ipairs(list) do
		if s.id < 0 and ns.SameSpell(s.id, spellID) then lastCast[s.name] = now end
	end
	for kind, item in pairs(E.potion) do
		if item and ns.SameSpell(-item, spellID) then lastCast[ns.SpellName(-item)] = now end
	end
	if not st then return end
	local aura = AuraName(st)
	if st.kind == "dot" or st.kind == "debuff" then
		local key = TargetKey()
		StartTimer(key, aura)
		C_Timer.After(0.8, function()
			if TargetKey() ~= key then return end
			local found, _, dur = FindAura("target", "HARMFUL|PLAYER", aura)
			if found and dur then
				ns.db.dotDur = ns.db.dotDur or {}
				ns.db.dotDur[aura] = dur
			end
		end)
	elseif st.kind == "buff" then
		StartTimer("player", aura)
		C_Timer.After(0.5, function()
			local found, _, dur = FindAura("player", "HELPFUL", aura)
			if found and dur and dur < 7200 then ns.db.buffDur[aura] = dur end
		end)
	elseif st.kind == "totem" then
		StartTimer("player", "totem" .. (st.entry.slot or 1))
	end
	E.dirty = true
end
E.OnCast = OnCast

local frame = CreateFrame("Frame")
local elapsed, ticks = 0, 0
local function Active()
	return ns.db and ns.db.hud.mode == "priority" and ns.Tracker.Tracking and ns.Tracker.Tracking()
end

frame:SetScript("OnUpdate", function(_, dt)
	elapsed = elapsed + dt
	if elapsed < 0.1 then return end
	elapsed = 0
	-- Potions in every mode (step-by-step too), ~3x a second.
	ticks = ticks + 1
	if ticks % 3 == 0 and ns.db and ns.Tracker.Tracking and ns.Tracker.Tracking() then E.UpdatePotions() end
	if not Active() then return end
	E.ahead = 0
	if UnitCastingInfo then
		local ok, _, _, _, _, endMS = pcall(UnitCastingInfo, "player")
		endMS = ok and Num(endMS)
		if endMS then E.ahead = math.max(endMS / 1000 - GetTime(), 0) end
	end
	if E.Update() then ns.Tracker.RenderPriority() end
end)

frame:SetScript("OnEvent", function(_, event, a1, a2, a3)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if R(a3) then OnCast(a3) end
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		local n = R(a1) and Name(a1)
		if n then glowing[n] = (event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW") or nil end
		E.dirty = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- Fight over: forget DoTs on enemies, but keep your own buffs' timers
		-- (Battle Shout, Seals, Armor still run into the next pull).
		local mine, seenMine = timers.player, seenExpiry.player
		wipe(timers); wipe(seenExpiry); wipe(glowing)
		timers.player, seenExpiry.player = mine, seenMine
		E.dirty = true
	elseif event == "PLAYER_TARGET_CHANGED" then
		if timers.target then timers.target = nil end
		E.dirty = true
	elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
		E.ScanPotions()
		E.Rebuild()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "CHARACTER_POINTS_CHANGED"
		or event == "PLAYER_TALENT_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
		C_Timer.After(0.5, function()
			ns.knownByName, ns.knownIdByName = nil, nil
			E.ScanPotions()
			E.Rebuild()
		end)
	end
end)

function E.Init()
	pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")
	for _, ev in ipairs({ "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
		"PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
		"SPELLS_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE",
		"PLAYER_ENTERING_WORLD" }) do
		pcall(frame.RegisterEvent, frame, ev)
	end
	E.ScanPotions()
	E.Rebuild()
	-- saved with the addon's data on /reload, so it can be read afterwards
	E.potionSeen = { health = {}, mana = {} }
	ns.db.potionSeen = E.potionSeen
end

---------------------------------------------------------------------------
-- /rb why
---------------------------------------------------------------------------

function E.WhyReport()
	E.Rebuild()
	E.Update()
	local ctx = E.ctx or {}
	local lines = {
		"|cffffd100Dynamic priority:|r " .. specLabel,
		"",
		"Right now: " .. (E.now and ("|cff40ff40" .. E.now.name .. "|r") or "nothing") ..
			(ctx.combat and "  (in combat)" or "  (out of combat)") .. (ctx.target and "" or "  - no enemy targeted"),
		"",
		"|cffffd100Weight  State             Spell|r",
	}
	local sorted = {}
	for _, st in ipairs(list) do sorted[#sorted + 1] = st end
	table.sort(sorted, function(a, b) return (a.entry.w or 0) > (b.entry.w or 0) end)
	for _, st in ipairs(sorted) do
		local state = st.ready and ("|cff40ff40ready " .. st.score .. "|r")
			or ("|cff999999" .. (st.why or "?") .. (st.wait < 60 and string.format(" (%.0fs)", st.wait) or "") .. "|r")
		lines[#lines + 1] = string.format("  %3d   %-30s %s", st.entry.w or 0, state, st.name)
	end
	local function yes(v) return v and "|cff40ff40readable|r" or "|cffff8040hidden (using timers)|r" end
	local secretAuras = C_Secrets and C_Secrets.ShouldAurasBeSecret and select(2, pcall(C_Secrets.ShouldAurasBeSecret))
	local secretCDs = C_Secrets and C_Secrets.ShouldCooldownsBeSecret and select(2, pcall(C_Secrets.ShouldCooldownsBeSecret))
	lines[#lines + 1] = ""
	lines[#lines + 1] = "|cffffd100What the game lets addons see right now|r"
	lines[#lines + 1] = "  Auras (DoTs, buffs):   " .. yes(not (R(secretAuras) and secretAuras))
	lines[#lines + 1] = "  Cooldowns:             " .. yes(not (R(secretCDs) and secretCDs))
	lines[#lines + 1] = "  Your health:           " .. yes(ctx.health ~= nil)
	lines[#lines + 1] = "  Your power:            " .. yes(ctx.power ~= nil)
	lines[#lines + 1] = "  Combo points:          " .. yes(ctx.cp ~= nil)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "|cffffd100Potion reminder|r " .. (ns.db.hud.potions and "on" or "off") ..
		string.format(" (health < %d%%, mana < %d%%)", ns.db.hud.healthPct, ns.db.hud.manaPct)
	lines[#lines + 1] = "  Healing: " .. (E.potion.health and ns.SpellName(-E.potion.health) or "none in bags")
	lines[#lines + 1] = "  Mana:    " .. (E.potion.mana and ns.SpellName(-E.potion.mana) or "none in bags / not a mana class")
	for _, kind in ipairs({ "health", "mana" }) do
		local s = E.potionSeen[kind]
		if s.checks then
			lines[#lines + 1] = string.format("  %s, last check in a fight: %s; icon %s (%d checks)",
				kind == "health" and "Healing" or "Mana", s.why or "-", s.icon or "-", s.checks)
		end
	end
	return lines
end
