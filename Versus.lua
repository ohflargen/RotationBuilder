local ADDON, ns = ...

-- Compare two: everything recorded about two rotations side by side, for
-- questions like "Ret or Prot for levelling?". The headline is enemies
-- killed per 10 minutes counting the rest between fights, because a faster
-- rotation that drinks after every second mob can still level slower.
--
--   /rb vs                     the two rotations you've fought most with
--   /rb vs <A> vs <B> [all]    two rotations by name ('all' = every level)
--   /rb vs shield vs twohand   by the weapon you fought with (any rotation,
--                              older fights included)

local V = {}
ns.Versus = V

local fmt = string.format
local C_HEAD, C_DIM, C_GOOD, C_WARN, C_END = "|cffffd100", "|cff888888", "|cff40ff40", "|cffff8040", "|r"

V.LEVELS = 3      -- by default: this level and the two below
V.REST_CAP = 180  -- a gap longer than this (s) wasn't rest (AFK, town, vendor)
V.MIN_CASTS = 3   -- a spell needs this many casts to be named most efficient

---------------------------------------------------------------------------
-- Mana cost per spell (rank by ID), learned while readable and remembered
---------------------------------------------------------------------------

function ns.ManaCost(id)
	if type(id) ~= "number" or id <= 0 then return nil end
	ns.db.spellCost = ns.db.spellCost or {}
	local fn = C_Spell and C_Spell.GetSpellPowerCost
	if fn then
		local ok, costs = pcall(fn, id)
		if ok and ns.Readable(costs) and type(costs) == "table" then
			local cost = 0
			for _, c in ipairs(costs) do
				if type(c) == "table" and ns.Readable(c.cost) and type(c.cost) == "number"
					and (c.type == nil or not ns.Readable(c.type) or c.type == 0) then
					cost = c.cost
					break
				end
			end
			ns.db.spellCost[id] = cost
			return cost
		end
	end
	return ns.db.spellCost[id]
end

---------------------------------------------------------------------------
-- Which fights, and which group each belongs to
---------------------------------------------------------------------------

local WEAPON = { shield = "shield", twohand = "twohand", ["two-hander"] = "twohand", ["2h"] = "twohand", twohander = "twohand" }
local WEAPON_NAME = { shield = "Shield", twohand = "Two-hander", other = "Other weapon" }

local function Pulls(all)
	local _, class = UnitClass("player")
	local spec, level = ns.GetSpec(), UnitLevel("player")
	local out = {}
	for _, p in ipairs(ns.db.pulls) do
		if p.class == class and p.spec == spec
			and (all or (p.level <= level and p.level > level - V.LEVELS)) then
			out[#out + 1] = p
		end
	end
	return out
end

local function GroupOf(p, byWeapon)
	if byWeapon then return WEAPON_NAME[p.weapon or "other"] or "Other weapon" end
	return ns.PullGroup(p)
end

---------------------------------------------------------------------------
-- Adding up one group
---------------------------------------------------------------------------

local function Emergency(name, class)
	if name:find("Healing Potion") or name:find("Healthstone") or name == "Divine Shield" then return true end
	local ladder = ns.Survival and ns.Survival.LADDER and ns.Survival.LADDER[class or ""]
	for _, rung in ipairs(ladder or {}) do
		if rung.at ~= "low" and ns.SpellName(rung.id) == name then return true end
	end
	return false
end

local function Agg(pulls)
	local _, class = UnitClass("player")
	local costs = {}
	local function Cost(id)
		if costs[id] == nil then costs[id] = ns.ManaCost(id) or false end
		return costs[id] or 0
	end
	local a = {
		n = #pulls, single = 0, pack = 0,
		sDmg = 0, sDur = 0, pDmg = 0, pDur = 0, dps = {},
		gapSum = 0, gapN = 0, cycleDur = 0, cycleKills = 0, kpm = {},
		manaSum = 0, manaN = 0, manaMaxSum = 0, manaMaxN = 0, dpmDmg = 0, dpmMana = 0, dpm = {},
		taken = 0, takenDur = 0, avoid = 0, avoidDur = 0,
		hpSum = 0, hpN = 0, healSum = 0, healN = 0, absSum = 0, absN = 0,
		emergency = 0, deaths = 0, intSum = 0, intN = 0,
		spells = {}, -- name -> { casts, mana, dmg, heal, abs }
	}
	local function S(name)
		local s = a.spells[name]
		if not s then s = { casts = 0, mana = 0, dmg = 0, heal = 0, abs = 0 }; a.spells[name] = s end
		return s
	end
	for _, p in ipairs(pulls) do
		local kills = math.max(p.targets or 0, 1)
		local single = (p.targets or 0) <= 1
		if single then a.single = a.single + 1 else a.pack = a.pack + 1 end
		if p.hasDamage and p.dur > 0 then
			if single then
				a.sDmg, a.sDur = a.sDmg + p.dmgDone, a.sDur + p.dur
				a.dps[#a.dps + 1] = p.dmgDone / p.dur
			else
				a.pDmg, a.pDur = a.pDmg + p.dmgDone, a.pDur + p.dur
			end
			a.taken, a.takenDur = a.taken + (p.dmgTaken or 0), a.takenDur + p.dur
			if p.avoidable then a.avoid, a.avoidDur = a.avoid + p.avoidable, a.avoidDur + p.dur end
			if p.manaUsed and p.manaUsed > 0 then
				a.dpmDmg, a.dpmMana = a.dpmDmg + p.dmgDone, a.dpmMana + p.manaUsed
				a.dpm[#a.dpm + 1] = p.dmgDone / p.manaUsed
			end
		end
		if p.gapAfter and p.gapAfter >= 0 and p.gapAfter <= V.REST_CAP then
			a.gapSum, a.gapN = a.gapSum + p.gapAfter, a.gapN + 1
			a.cycleDur, a.cycleKills = a.cycleDur + p.dur + p.gapAfter, a.cycleKills + kills
			a.kpm[#a.kpm + 1] = 600 * kills / math.max(p.dur + p.gapAfter, 1)
		end
		if p.manaUsed then a.manaSum, a.manaN = a.manaSum + p.manaUsed, a.manaN + 1 end
		if p.manaMax then a.manaMaxSum, a.manaMaxN = a.manaMaxSum + p.manaMax, a.manaMaxN + 1 end
		if p.healthLost and p.healthMax then
			a.hpSum, a.hpN = a.hpSum + p.healthLost / p.healthMax * 100, a.hpN + 1
		end
		if p.healDone then a.healSum, a.healN = a.healSum + p.healDone, a.healN + 1 end
		if p.absorbs then a.absSum, a.absN = a.absSum + p.absorbs, a.absN + 1 end
		if p.interrupts then a.intSum, a.intN = a.intSum + p.interrupts, a.intN + 1 end
		a.deaths = a.deaths + (p.deaths or 0)
		for _, id in ipairs(p.castID or {}) do
			local name = ns.SpellName(id)
			local s = S(name)
			s.casts = s.casts + 1
			s.mana = s.mana + Cost(id)
			if Emergency(name, class) then a.emergency = a.emergency + 1 end
		end
		for _, id in ipairs(p.preID or {}) do -- a Seal cast just before the pull
			local s = S(ns.SpellName(id))
			s.casts = s.casts + 1
			s.mana = s.mana + Cost(id)
		end
		for field, t in pairs({ dmg = p.hasDamage and p.bySpell, heal = p.healBySpell, abs = p.absorbBySpell }) do
			for id, amt in pairs(t or {}) do
				local s = S(ns.SpellName(id))
				s[field] = s[field] + amt
			end
		end
	end
	-- Damage that comes from a spell with a different name than the button
	-- ("Judgement of Righteousness" from "Judgement") counts for the button.
	for name, s in pairs(a.spells) do
		if s.casts == 0 then
			for other, o in pairs(a.spells) do
				if other ~= name and o.casts > 0 and name:sub(1, #other + 1) == other .. " " then
					o.dmg, o.heal, o.abs = o.dmg + s.dmg, o.heal + s.heal, o.abs + s.abs
					s.dmg, s.heal, s.abs, s.merged = 0, 0, 0, other
					break
				end
			end
		end
	end
	return a
end

local function Div(x, y) if y and y > 0 then return x / y end end

local function Summary(a)
	local manaPer = Div(a.manaSum, a.manaN)
	local manaMax = Div(a.manaMaxSum, a.manaMaxN)
	return {
		kpm = Div(a.cycleKills * 600, a.cycleDur),
		rest = Div(a.gapSum, a.gapN),
		restPct = a.cycleDur > 0 and a.gapSum / a.cycleDur * 100 or nil,
		dps = Div(a.sDmg, a.sDur), packDps = Div(a.pDmg, a.pDur),
		len = Div(a.sDur, #a.dps),
		manaPer = manaPer,
		manaPct = manaPer and manaMax and manaPer / manaMax * 100 or nil,
		perBar = manaPer and manaMax and manaPer > 0 and manaMax / manaPer or nil,
		dpm = Div(a.dpmDmg, a.dpmMana),
		dtps = Div(a.taken, a.takenDur),
		avoid = Div(a.avoid, a.avoidDur),
		hp = Div(a.hpSum, a.hpN),
		heal = Div(a.healSum, a.healN), abs = Div(a.absSum, a.absN),
		emergency = a.n > 0 and a.emergency / a.n * 10 or nil,
		ints = Div(a.intSum, a.intN),
	}
end

---------------------------------------------------------------------------
-- Report
---------------------------------------------------------------------------

local function N(v, f) return v and fmt(f or "%.1f", v) or (C_DIM .. "n/a" .. C_END) end

-- One row: label, A, B, and which is better (higher or lower), marked green.
local function Row(lines, label, va, vb, f, higherBetter)
	local ta, tb = N(va, f), N(vb, f)
	if va and vb and va ~= vb and higherBetter ~= nil then
		local aWins = (va > vb) == higherBetter
		if aWins then ta = C_GOOD .. ta .. C_END else tb = C_GOOD .. tb .. C_END end
	end
	lines[#lines + 1] = fmt("    %-34s %s  /  %s", label, ta, tb)
end

local function SpellLines(lines, name, a)
	local list, total, free = {}, 0, 0
	for n, s in pairs(a.spells) do
		if s.casts > 0 or s.dmg > 0 or s.heal > 0 or s.abs > 0 then
			list[#list + 1] = { name = n, s = s }
			total = total + s.dmg
			if s.mana == 0 then free = free + s.dmg end
		end
	end
	if #list == 0 then return end
	table.sort(list, function(x, y)
		local vx, vy = x.s.dmg + x.s.heal + x.s.abs, y.s.dmg + y.s.heal + y.s.abs
		if vx ~= vy then return vx > vy end
		return x.s.casts > y.s.casts
	end)
	local fights = math.max(a.n, 1)
	lines[#lines + 1] = fmt("  %s%s%s %s(per fight; mana is what the casts cost)%s", C_HEAD, name, C_END, C_DIM, C_END)
	-- Highlights
	local top, effDmg, effHeal
	for _, e in ipairs(list) do
		local s = e.s
		if s.dmg > 0 and (not top or s.dmg > top.s.dmg) then top = e end
		if s.dmg > 0 and s.mana > 0 and s.casts >= V.MIN_CASTS and (not effDmg or s.dmg / s.mana > effDmg.s.dmg / effDmg.s.mana) then effDmg = e end
		local h = s.heal + s.abs
		if h > 0 and s.mana > 0 and (not effHeal or h / s.mana > (effHeal.s.heal + effHeal.s.abs) / effHeal.s.mana) then effHeal = e end
	end
	if top then
		lines[#lines + 1] = fmt("    Top damage: %s%s%s (%.0f%% of your damage)", C_GOOD, top.name, C_END, top.s.dmg / math.max(total, 1) * 100)
	end
	if effDmg then
		lines[#lines + 1] = fmt("    Most damage per mana: %s%s%s (%.1f damage per mana)", C_GOOD, effDmg.name, C_END, effDmg.s.dmg / effDmg.s.mana)
	end
	if effHeal then
		lines[#lines + 1] = fmt("    Most healing per mana: %s%s%s (%.1f per mana)", C_GOOD, effHeal.name, C_END,
			(effHeal.s.heal + effHeal.s.abs) / effHeal.s.mana)
	end
	if total > 0 then
		lines[#lines + 1] = fmt("    Free damage (melee, procs, no mana): %.0f%%", free / total * 100)
	end
	for i, e in ipairs(list) do
		if i > 8 then break end
		local s = e.s
		local parts = { fmt("%.1f casts", s.casts / fights) }
		if s.dmg > 0 then parts[#parts + 1] = fmt("%.0f dmg", s.dmg / fights) end
		if s.heal > 0 then parts[#parts + 1] = fmt("%.0f healed", s.heal / fights) end
		if s.abs > 0 then parts[#parts + 1] = fmt("%.0f absorbed", s.abs / fights) end
		if s.mana > 0 then
			parts[#parts + 1] = fmt("%.0f mana", s.mana / fights)
			local out = s.dmg + s.heal + s.abs
			if out > 0 then parts[#parts + 1] = fmt("%s%.1f per mana%s", C_DIM, out / s.mana, C_END) end
		elseif s.casts > 0 or s.dmg > 0 then
			parts[#parts + 1] = C_DIM .. "free" .. C_END
		end
		lines[#lines + 1] = fmt("    %-24s %s", e.name, table.concat(parts, ", "))
	end
	lines[#lines + 1] = ""
end

-- Find a group by name, ignoring case.
local function Find(groups, name)
	name = strtrim(name or ""):lower()
	for g in pairs(groups) do
		if g:lower() == name then return g end
	end
end

function V.Report(nameA, nameB, all)
	local lines = {}
	local level = UnitLevel("player")
	local byWeapon = nameA and WEAPON[strtrim(nameA):lower()] and nameB and WEAPON[strtrim(nameB):lower()]
	if byWeapon then
		nameA, nameB = WEAPON_NAME[WEAPON[strtrim(nameA):lower()]], WEAPON_NAME[WEAPON[strtrim(nameB):lower()]]
	end
	local groups, counts = {}, {}
	for _, p in ipairs(Pulls(all)) do
		local g = GroupOf(p, byWeapon)
		groups[g] = groups[g] or {}
		table.insert(groups[g], p)
		counts[g] = (counts[g] or 0) + 1
	end
	local span = all and "all levels" or (level - V.LEVELS + 1 < level and fmt("levels %d-%d", math.max(level - V.LEVELS + 1, 1), level) or ("level " .. level))

	-- Pick the two: named, or the two with the most fights.
	local A, B
	if nameA and nameB then
		A, B = Find(groups, nameA), Find(groups, nameB)
	else
		local order = {}
		for g in pairs(groups) do order[#order + 1] = g end
		table.sort(order, function(x, y) if counts[x] ~= counts[y] then return counts[x] > counts[y] end return x < y end)
		A, B = order[1], order[2]
	end
	lines[#lines + 1] = fmt("%sCompare two%s", C_HEAD, C_END)
	lines[#lines + 1] = ""
	if not A or not B or A == B then
		if nameA and nameB then
			lines[#lines + 1] = fmt("No fights for %s at %s.", (not A) and nameA or nameB, span)
		else
			lines[#lines + 1] = fmt("Need fights with two different rotations at %s.", span)
		end
		local have = {}
		for g, n in pairs(counts) do have[#have + 1] = fmt("%s (%d)", g, n) end
		table.sort(have)
		if #have > 0 then lines[#lines + 1] = "Fights recorded: " .. table.concat(have, ", ") end
		lines[#lines + 1] = ""
		lines[#lines + 1] = "  /rb vs                       the two rotations you've fought most with"
		lines[#lines + 1] = "  /rb vs <A> vs <B>            two rotations by name (add 'all' for every level)"
		lines[#lines + 1] = "  /rb vs shield vs twohand     by the weapon you fought with"
		return lines
	end

	local a, b = Agg(groups[A]), Agg(groups[B])
	local sa, sb = Summary(a), Summary(b)
	lines[#lines + 1] = fmt("%s%s%s  vs  %s%s%s   %s(%s; the better of each pair is green)%s",
		C_GOOD, A, C_END, C_GOOD, B, C_END, C_DIM, span, C_END)
	lines[#lines + 1] = fmt("    %-34s %d (%d single, %d packs)  /  %d (%d single, %d packs)", "Fights",
		a.n, a.single, a.pack, b.n, b.single, b.pack)
	lines[#lines + 1] = ""

	lines[#lines + 1] = C_HEAD .. "  Levelling speed" .. C_END
	Row(lines, "Kills per 10 min, with rest", sa.kpm, sb.kpm, "%.1f", true)
	Row(lines, "Rest after a fight (s)", sa.rest, sb.rest, "%.0f", false)
	Row(lines, "Share of time resting (%)", sa.restPct, sb.restPct, "%.0f", false)
	Row(lines, "Fights per full mana bar", sa.perBar, sb.perBar, "%.1f", true)
	lines[#lines + 1] = ""
	lines[#lines + 1] = C_HEAD .. "  Damage" .. C_END
	Row(lines, "DPS, single target", sa.dps, sb.dps, "%.1f", true)
	Row(lines, "DPS, packs", sa.packDps, sb.packDps, "%.1f", true)
	Row(lines, "Single-target fight length (s)", sa.len, sb.len, "%.1f", false)
	Row(lines, "Damage per mana", sa.dpm, sb.dpm, "%.2f", true)
	Row(lines, "Mana per fight", sa.manaPer, sb.manaPer, "%.0f", false)
	Row(lines, "Mana per fight (% of your bar)", sa.manaPct, sb.manaPct, "%.0f", false)
	lines[#lines + 1] = ""
	lines[#lines + 1] = C_HEAD .. "  Staying alive" .. C_END
	Row(lines, "Damage taken per second", sa.dtps, sb.dtps, "%.1f", false)
	Row(lines, "Avoidable damage taken per second", sa.avoid, sb.avoid, "%.1f", false)
	Row(lines, "Health lost per fight (% of max)", sa.hp, sb.hp, "%.0f", false)
	Row(lines, "Healing done per fight", sa.heal, sb.heal, "%.0f", nil)
	Row(lines, "Absorbed per fight (shields)", sa.abs, sb.abs, "%.0f", true)
	Row(lines, "Emergency buttons per 10 fights", sa.emergency, sb.emergency, "%.1f", false)
	Row(lines, "Deaths", a.deaths, b.deaths, "%d", false)
	Row(lines, "Interrupts per fight", sa.ints, sb.ints, "%.1f", nil)
	lines[#lines + 1] = C_DIM .. "    Emergency buttons: Lay on Hands, Divine Protection, Divine Shield, healing potions, healthstones." .. C_END
	lines[#lines + 1] = ""

	-- Is the difference real? (Welch's t, as in the head-to-head test.)
	lines[#lines + 1] = C_HEAD .. "  Is the difference real?" .. C_END
	ns.AB.Lines(lines, "Kills per 10 min, with rest", "kills", ns.AB.Compare(a.kpm, b.kpm), A, B, true)
	ns.AB.Lines(lines, "DPS, single target", "DPS", ns.AB.Compare(a.dps, b.dps), A, B, true)
	ns.AB.Lines(lines, "Damage per mana", "dmg/mana", ns.AB.Compare(a.dpm, b.dpm), A, B, true)
	lines[#lines + 1] = ""

	SpellLines(lines, A, a)
	SpellLines(lines, B, b)

	lines[#lines + 1] = C_DIM .. "Rest is the time from the end of a fight to the next pull (gaps over " .. V.REST_CAP .. "s are left out)." .. C_END
	lines[#lines + 1] = C_DIM .. "Kills are the enemies you hit. Fights you picked yourself can differ in mobs and zones;" .. C_END
	lines[#lines + 1] = C_DIM .. "for a fair test, /rb ab <A> vs <B> alternates the two pull by pull." .. C_END
	return lines
end
