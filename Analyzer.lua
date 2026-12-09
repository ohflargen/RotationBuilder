local ADDON, ns = ...

local fmt = string.format
local C_HEAD, C_DIM, C_GOOD, C_WARN, C_END = "|cffffd100", "|cff888888", "|cff40ff40", "|cffff8040", "|r"

local function PowerName(token)
	return (token and _G[token]) or token or "resource"
end

---------------------------------------------------------------------------
-- Per-pull metrics
---------------------------------------------------------------------------

-- Approximate GCD downtime: every gap between casts longer than one GCD is
-- time you could have pressed something. Off-GCD abilities make this read a
-- little low, so treat it as a trend, not an exact number.
local function IdleTime(p)
	local gcd, idle, prev = ns.GCD, 0, 0
	for _, t in ipairs(p.castT) do
		local gap = t - prev
		if gap > gcd then idle = idle + (gap - gcd) end
		prev = t
	end
	local tail = p.dur - prev
	if tail > gcd then idle = idle + (tail - gcd) end
	return math.min(idle, p.dur)
end

function ns.Metrics(p)
	local dur = math.max(p.dur, 0.1)
	local idle = IdleTime(p)
	return {
		dps = p.hasDamage and (p.dmgDone / dur) or nil,
		dtps = p.hasDamage and (p.dmgTaken / dur) or nil,
		idle = idle,
		idlePct = math.floor(idle / dur * 100 + 0.5),
		capPct = math.floor((p.capT or 0) / dur * 100 + 0.5),
		cpm = #p.castT / dur * 60,
	}
end

---------------------------------------------------------------------------
-- Selecting pulls
---------------------------------------------------------------------------

local function CurrentIdentity()
	local _, classFile = UnitClass("player")
	return classFile, ns.GetSpec()
end

-- Pulls of the player's current class + spec, optionally at one level.
local function SelectPulls(level)
	local class, spec = CurrentIdentity()
	local out = {}
	for _, p in ipairs(ns.db.pulls) do
		if p.class == class and p.spec == spec and (level == "all" or p.level == level) then
			out[#out + 1] = p
		end
	end
	return out, class, spec
end

local function TargetKind(p)
	return (p.targets or 0) > 1 and "multi" or "single"
end

-- What a pull is grouped under in comparisons: the rotation profile the
-- tracker was following, plus the label as an extra tag when you set one
-- ("Seal Rotation [new gear]"). Pulls from before profile tagging, or with
-- no profile active, go by their label alone.
function ns.GroupName(profile, label)
	if not profile then return label or "default" end
	if label and label ~= "default" and label ~= profile then
		return profile .. " [" .. label .. "]"
	end
	return profile
end

function ns.PullGroup(p) return ns.GroupName(p.profile, p.label) end

-- The group the next pull will be saved under.
function ns.CurrentGroup()
	return ns.GroupName(ns.Profiles.ActiveName(), ns.db.settings.label)
end

---------------------------------------------------------------------------
-- Aggregation
---------------------------------------------------------------------------

local function NewGroup(label, kind, level)
	return {
		label = label, kind = kind, level = level, n = 0,
		dur = 0, dmgDur = 0, dmg = 0, taken = 0, idle = 0, cap = 0, casts = 0,
		bySpell = {}, castCount = {}, best = nil, power = nil,
	}
end

local function AddToGroup(g, p)
	local m = ns.Metrics(p)
	g.n = g.n + 1
	g.dur = g.dur + p.dur
	g.idle = g.idle + m.idle
	g.cap = g.cap + (p.capT or 0)
	g.casts = g.casts + #p.castT
	g.power = g.power or p.power
	if p.hasDamage then
		g.dmgDur = g.dmgDur + p.dur
		g.dmg = g.dmg + p.dmgDone
		g.taken = g.taken + p.dmgTaken
		for id, amt in pairs(p.bySpell) do
			g.bySpell[id] = (g.bySpell[id] or 0) + amt
		end
		if not g.best or m.dps > g.best then g.best = m.dps end
	end
	for _, id in ipairs(p.castID) do
		g.castCount[id] = (g.castCount[id] or 0) + 1
	end
	local ilvl = p.gear and p.gear.ilvl
	if ilvl then
		g.ilvlSum = (g.ilvlSum or 0) + ilvl
		g.ilvlN = (g.ilvlN or 0) + 1
		g.ilvlMin = math.min(g.ilvlMin or ilvl, ilvl)
		g.ilvlMax = math.max(g.ilvlMax or ilvl, ilvl)
	end
end

-- Time-weighted averages, so one long pull counts more than one short one.
local function Summarize(g)
	return {
		dps = g.dmgDur > 0 and g.dmg / g.dmgDur or nil,
		dtps = g.dmgDur > 0 and g.taken / g.dmgDur or nil,
		idlePct = g.dur > 0 and g.idle / g.dur * 100 or 0,
		capPct = g.dur > 0 and g.cap / g.dur * 100 or 0,
		cpm = g.dur > 0 and g.casts / g.dur * 60 or 0,
		avgDur = g.n > 0 and g.dur / g.n or 0,
	}
end

local function SortedByValue(t)
	local list = {}
	for k, v in pairs(t) do list[#list + 1] = { k = k, v = v } end
	table.sort(list, function(a, b) return a.v > b.v end)
	return list
end

local function Insights(g, s, lines)
	local power = PowerName(g.power)
	if g.power ~= "MANA" and s.capPct >= 10 then
		lines[#lines + 1] = fmt("    %s! %s was capped %.0f%% of the time. Spend it faster (add a %s dump).%s",
			C_WARN, power, s.capPct, power:lower(), C_END)
	end
	if s.idlePct >= 20 then
		lines[#lines + 1] = fmt("    %s! About %.0f%% of GCD time unused. Find a filler for the gaps.%s", C_WARN, s.idlePct, C_END)
	end
	if g.ilvlN then
		local now = ns.GearSnapshot().ilvl
		local avg = g.ilvlSum / g.ilvlN
		if now and now - avg >= 5 then
			lines[#lines + 1] = fmt("    %s! Recorded in older gear (avg ilvl %.0f, you're %.0f now). Re-test to confirm.%s",
				C_WARN, avg, now, C_END)
		end
	end
	if g.n < 5 then
		lines[#lines + 1] = fmt("    %sOnly %d pull(s): numbers are still noisy.%s", C_DIM, g.n, C_END)
	end
end

local function GroupLines(g, lines)
	local s = Summarize(g)
	local dps = s.dps and fmt("%s%.1f DPS%s (best %.1f)", C_GOOD, s.dps, C_END, g.best or 0) or (C_DIM .. "DPS n/a" .. C_END)
	local dtps = s.dtps and fmt(", %.1f dmg taken/s", s.dtps) or ""
	lines[#lines + 1] = fmt("  %s%s%s %s(%s, %d pulls, avg %.0fs)%s",
		C_HEAD, g.label, C_END, C_DIM, g.kind, g.n, s.avgDur, C_END)
	lines[#lines + 1] = fmt("    %s%s", dps, dtps)
	lines[#lines + 1] = fmt("    %.1f casts/min, ~%.0f%% downtime, %s capped %.0f%%",
		s.cpm, s.idlePct, PowerName(g.power), s.capPct)
	if g.ilvlN then
		local range = (g.ilvlMax - g.ilvlMin >= 1) and fmt("%.0f-%.0f", g.ilvlMin, g.ilvlMax) or fmt("%.0f", g.ilvlMin)
		lines[#lines + 1] = fmt("    %sGear: item level %s%s", C_DIM, range, C_END)
	end

	-- Where the damage came from
	local total = 0
	for _, amt in pairs(g.bySpell) do total = total + amt end
	if total > 0 then
		local parts = {}
		for i, e in ipairs(SortedByValue(g.bySpell)) do
			if i > 6 then break end
			parts[#parts + 1] = fmt("%s %.0f%%", ns.SpellName(e.k), e.v / total * 100)
		end
		lines[#lines + 1] = "    Damage: " .. table.concat(parts, ", ")
	end

	-- What was pressed, per minute
	local parts = {}
	for i, e in ipairs(SortedByValue(g.castCount)) do
		if i > 8 then break end
		parts[#parts + 1] = fmt("%s %.1f", ns.SpellName(e.k), e.v / math.max(g.dur, 1) * 60)
	end
	if #parts > 0 then lines[#lines + 1] = "    Casts/min: " .. table.concat(parts, ", ") end

	Insights(g, s, lines)
	return s
end

---------------------------------------------------------------------------
-- Reports
---------------------------------------------------------------------------

function ns.CompareReport(level)
	local pulls, class, spec = SelectPulls(level)
	local lines = {}
	local title = level == "all" and "all levels" or ("level " .. tostring(level))
	lines[#lines + 1] = fmt("%sRotation comparison: %s %s, %s%s", C_HEAD, spec, class or "?", title, C_END)
	lines[#lines + 1] = ""

	if #pulls == 0 then
		lines[#lines + 1] = "No pulls recorded yet for this spec at " .. title .. "."
		lines[#lines + 1] = ""
		lines[#lines + 1] = "How to use:"
		lines[#lines + 1] = "  1. Pick the rotation profile you want to try in the tracker (tab 2)."
		lines[#lines + 1] = "  2. Fight a handful of mobs with it. Each fight is saved under that profile."
		lines[#lines + 1] = "  3. Switch to another profile and fight a few more."
		lines[#lines + 1] = "  4. Come back here and compare."
		lines[#lines + 1] = "  (Optional: /rb label <tag> adds a tag, e.g. 'new gear', to tell fights with the same profile apart.)"
		return lines
	end

	-- Group by level, then by label + single/multi target
	local byLevel, levels = {}, {}
	for _, p in ipairs(pulls) do
		local L = byLevel[p.level]
		if not L then
			L = { groups = {}, order = {} }
			byLevel[p.level] = L
			levels[#levels + 1] = p.level
		end
		local name = ns.PullGroup(p)
		local key = name .. "\0" .. TargetKind(p)
		local g = L.groups[key]
		if not g then
			g = NewGroup(name, TargetKind(p), p.level)
			L.groups[key] = g
			L.order[#L.order + 1] = g
		end
		AddToGroup(g, p)
	end
	table.sort(levels)

	local key = ns.CharKey()
	for _, lvl in ipairs(levels) do
		local L = byLevel[lvl]
		if level == "all" then lines[#lines + 1] = fmt("%s== Level %d ==%s", C_HEAD, lvl, C_END) end

		local scored = {}
		for _, g in ipairs(L.order) do
			scored[#scored + 1] = { g = g, s = Summarize(g) }
		end
		-- Highest DPS first; groups without damage data go last
		table.sort(scored, function(a, b) return (a.s.dps or -1) > (b.s.dps or -1) end)

		local used = {}
		for _, e in ipairs(scored) do
			GroupLines(e.g, lines)
			lines[#lines + 1] = ""
			for id in pairs(e.g.castCount) do used[id] = true end
		end

		-- Verdict: best single-target rotation with enough samples
		local best
		for _, e in ipairs(scored) do
			if e.g.kind == "single" and e.s.dps and e.g.n >= 3 and (not best or e.s.dps > best.s.dps) then
				best = e
			end
		end
		if best then
			local nowIlvl = ns.GearSnapshot().ilvl
			local avgIlvl = best.g.ilvlN and best.g.ilvlSum / best.g.ilvlN
			local note = (nowIlvl and avgIlvl and nowIlvl - avgIlvl >= 5) and (C_WARN .. " (recorded in older gear)" .. C_END) or ""
			lines[#lines + 1] = fmt("  %sBest single-target rotation so far at level %d: %s (%.1f DPS)%s%s",
				C_GOOD, lvl, best.g.label, best.s.dps, C_END, note)
		elseif #scored > 1 then
			lines[#lines + 1] = fmt("  %sNeed at least 3 single-target pulls per rotation (with damage data) to pick a winner.%s", C_DIM, C_END)
		end

		-- Spells you have at this level but none of these rotations pressed
		local known = ns.db.known[key] and ns.db.known[key][lvl]
		if known then
			local unused = {}
			for _, id in ipairs(known) do
				if not used[id] then unused[#unused + 1] = ns.SpellName(id) end
			end
			if #unused > 0 then
				table.sort(unused)
				lines[#lines + 1] = fmt("  %sKnown at level %d but never used: %s%s", C_DIM, lvl, table.concat(unused, ", "), C_END)
			end
		end
		lines[#lines + 1] = ""
	end

	-- Statistical recommendation across all labels at this level
	if level ~= "all" then
		lines[#lines + 1] = fmt("%sStatistical recommendation (all fights at level %d, any label)%s", C_HEAD, level, C_END)
		local rec, why = ns.StatRecommendation(level)
		if not rec then
			lines[#lines + 1] = "  " .. C_DIM .. why .. C_END
		else
			local opener, loop = {}, {}
			for i, id in ipairs(rec.spells) do
				if i < rec.loopFrom then opener[#opener + 1] = ns.SpellName(id) else loop[#loop + 1] = ns.SpellName(id) end
			end
			lines[#lines + 1] = fmt("  %sOpener:%s %s", C_GOOD, C_END, #opener > 0 and table.concat(opener, " > ") or "(none)")
			lines[#lines + 1] = fmt("  %sRepeat:%s %s", C_GOOD, C_END, table.concat(loop, " > "))
			lines[#lines + 1] = fmt("  Based on %d fights; 'top' = your best %d by DPS. r = how usage tracks DPS (-1 to +1).", rec.n, rec.nTop)
			for _, l in ipairs(rec.lines) do lines[#lines + 1] = l end
			lines[#lines + 1] = "  " .. C_DIM .. "Correlation isn't proof: fight length and mob type also move DPS. More fights = more reliable." .. C_END
			lines[#lines + 1] = "  " .. C_DIM .. "Use it: tab 2 > Statistical pick." .. C_END
		end
	end
	return lines
end

-- How many pulls (and pulls with damage data) a group (ns.PullGroup) has at
-- a level, for the current class + spec.
function ns.CountPulls(group, level)
	local pulls = SelectPulls(level)
	local n, nd = 0, 0
	for _, p in ipairs(pulls) do
		if ns.PullGroup(p) == group then
			n = n + 1
			if p.hasDamage and TargetKind(p) == "single" then nd = nd + 1 end
		end
	end
	return n, nd
end

-- The cast sequence of the best single-target pull, from the label with the
-- best average DPS at this level. Prefers pulls made in gear close to what
-- you wear now (within 5 item levels); falls back to any gear.
-- Returns seq, label, avgDps, pullCount, usedOlderGear.
function ns.BestSequence(level, maxLen)
	local pulls = SelectPulls(level)
	local nowIlvl = ns.GearSnapshot().ilvl

	local function gearOK(p)
		local il = p.gear and p.gear.ilvl
		return not nowIlvl or not il or math.abs(il - nowIlvl) <= 5
	end

	local function pick(requireGear)
		local groups = {}
		for _, p in ipairs(pulls) do
			if p.hasDamage and TargetKind(p) == "single" and #p.castID > 0 and (not requireGear or gearOK(p)) then
				local name = ns.PullGroup(p)
				local g = groups[name]
				if not g then g = { dmg = 0, dur = 0, n = 0 }; groups[name] = g end
				g.dmg, g.dur, g.n = g.dmg + p.dmgDone, g.dur + p.dur, g.n + 1
				local dps = p.dmgDone / math.max(p.dur, 0.1)
				if not g.bestP or dps > g.bestDps then g.bestP, g.bestDps = p, dps end
			end
		end
		local best, bestLabel
		for label, g in pairs(groups) do
			g.avg = g.dmg / math.max(g.dur, 0.1)
			if not best or g.avg > best.avg then best, bestLabel = g, label end
		end
		return best, bestLabel
	end

	local g, label = pick(true)
	local olderGear = false
	if not g then
		g, label = pick(false)
		olderGear = g ~= nil
	end
	if not g then return nil end

	local seq = {}
	for i, id in ipairs(g.bestP.castID) do
		if i > maxLen then break end
		seq[#seq + 1] = id
	end
	return seq, label, g.avg, g.n, olderGear
end

---------------------------------------------------------------------------
-- Statistical recommendation
---------------------------------------------------------------------------
-- Looks at every single-target fight with damage data at a level (any label)
-- and asks which spells, used how often, go with higher DPS.
--   * Opener: spells cast about once per fight, in the order usually cast.
--   * Repeating part: the other spells, weighted by how often they were cast
--     in the better half of fights, spread out so the same spell isn't
--     stacked back to back.
--   * Evidence: per-spell casts/min (top half vs rest), correlation of usage
--     with DPS across all fights, and damage per cast where available.

ns.STAT_MIN_FIGHTS = 6

local function Pearson(xs, ys)
	local n = #xs
	if n < 3 then return nil end
	local mx, my = 0, 0
	for i = 1, n do mx, my = mx + xs[i], my + ys[i] end
	mx, my = mx / n, my / n
	local sxy, sxx, syy = 0, 0, 0
	for i = 1, n do
		local dx, dy = xs[i] - mx, ys[i] - my
		sxy, sxx, syy = sxy + dx * dy, sxx + dx * dx, syy + dy * dy
	end
	if sxx == 0 or syy == 0 then return nil end
	return sxy / math.sqrt(sxx * syy)
end

local function Median(t)
	if #t == 0 then return nil end
	table.sort(t)
	local m = math.floor((#t + 1) / 2)
	return (#t % 2 == 1) and t[m] or (t[m] + t[m + 1]) / 2
end

local function Strength(r)
	if not r then return "no signal" end
	local a = math.abs(r)
	if a >= 0.5 then return "strong" elseif a >= 0.3 then return "moderate" else return "weak" end
end

-- Returns rec = { spells, loopFrom, n, lines } or nil, reason.
function ns.StatRecommendation(level, maxLen)
	maxLen = maxLen or ns.Profiles.MAX_SPELLS
	local fights = {}
	for _, p in ipairs((SelectPulls(level))) do
		if p.hasDamage and TargetKind(p) == "single" and #p.castID > 0 and p.dur >= 5 then
			fights[#fights + 1] = p
		end
	end
	local n = #fights
	if n < ns.STAT_MIN_FIGHTS then
		return nil, fmt("Needs at least %d single-target fights with damage data at level %s (you have %d).",
			ns.STAT_MIN_FIGHTS, tostring(level), n)
	end

	-- Per-fight numbers
	local dpsList = {}
	for i, f in ipairs(fights) do
		f._dps = f.dmgDone / math.max(f.dur, 0.1)
		dpsList[i] = f._dps
	end
	local order = {}
	for i = 1, n do order[i] = i end
	table.sort(order, function(a, b) return fights[a]._dps > fights[b]._dps end)
	local isTop = {}
	local nTop = math.ceil(n / 2)
	for k = 1, nTop do isTop[order[k]] = true end

	-- Per-spell stats
	local S = {}
	for i, f in ipairs(fights) do
		local counts, first = {}, {}
		for k, id in ipairs(f.castID) do
			counts[id] = (counts[id] or 0) + 1
			if not first[id] then first[id] = f.castT[k] end
		end
		for id in pairs(counts) do
			if not S[id] then
				S[id] = { id = id, count = 0, fightsWith = 0, topWith = 0, cpm = {}, topCpm = 0, restCpm = 0,
					firstT = {}, dmg = 0, casts = 0 }
			end
		end
		for id, s in pairs(S) do
			local c = counts[id] or 0
			local cpm = c / f.dur * 60
			s.cpm[i] = cpm
			s.count = s.count + c
			if c > 0 then
				s.fightsWith = s.fightsWith + 1
				s.firstT[#s.firstT + 1] = first[id]
				if isTop[i] then s.topWith = s.topWith + 1 end
			end
			if isTop[i] then s.topCpm = s.topCpm + cpm else s.restCpm = s.restCpm + cpm end
			if f.bySpell and f.bySpell[id] then s.dmg = s.dmg + f.bySpell[id] end
			s.casts = s.casts + c
		end
	end
	-- Spells first seen in a later fight have no entry for earlier fights: treat as 0.
	local opener, core = {}, {}
	for id, s in pairs(S) do
		for i = 1, n do s.cpm[i] = s.cpm[i] or 0 end
		s.topCpm = s.topCpm / nTop
		s.restCpm = (n - nTop) > 0 and s.restCpm / (n - nTop) or 0
		s.perFight = s.count / n
		s.r = Pearson(s.cpm, dpsList)
		s.dpc = s.casts > 0 and s.dmg > 0 and s.dmg / s.casts or nil
		s.medFirst = Median(s.firstT) or 999
		local commonInTop = s.topWith >= math.ceil(nTop / 2)
		if commonInTop and s.perFight <= 1.3 then
			opener[#opener + 1] = s
		elseif s.topCpm >= 0.5 and not (s.r and s.r <= -0.3) then
			core[#core + 1] = s
		end
	end
	table.sort(opener, function(a, b) return a.medFirst < b.medFirst end)
	if #core == 0 then
		-- Nothing repeats clearly: use the most-cast spell in the better fights.
		local best
		for _, s in pairs(S) do if not best or s.topCpm > best.topCpm then best = s end end
		core[1] = best
	end

	-- Weights -> copies per cycle (1-3), trimmed to fit maxLen.
	local minW = math.huge
	for _, s in ipairs(core) do minW = math.min(minW, s.topCpm) end
	for _, s in ipairs(core) do
		s.copies = math.max(1, math.min(3, math.floor(s.topCpm / math.max(minW, 0.01) + 0.5)))
	end
	table.sort(core, function(a, b)
		if (a.dpc or 0) ~= (b.dpc or 0) then return (a.dpc or 0) > (b.dpc or 0) end
		return a.topCpm > b.topCpm
	end)
	while #opener > 0 and #opener + #core > maxLen do table.remove(opener) end
	while #core > maxLen do table.remove(core) end
	local function total() local t = 0 for _, s in ipairs(core) do t = t + s.copies end return t end
	while #opener + total() > maxLen do
		local big
		for _, s in ipairs(core) do if s.copies > 1 and (not big or s.copies > big.copies) then big = s end end
		if not big then break end
		big.copies = big.copies - 1
	end

	-- Spread copies: always take the spell with most remaining, avoiding repeats.
	local seq = {}
	for _, s in ipairs(opener) do seq[#seq + 1] = s.id end
	local loopFrom = #seq + 1
	local left = {}
	for _, s in ipairs(core) do left[#left + 1] = { s = s, n = s.copies } end
	local prev
	while true do
		local pick
		for _, e in ipairs(left) do
			if e.n > 0 then
				if not pick then
					pick = e
				else
					local eRep, pRep = e.s.id == prev, pick.s.id == prev
					if (pRep and not eRep) or (eRep == pRep and e.n > pick.n) then pick = e end
				end
			end
		end
		if not pick then break end
		seq[#seq + 1] = pick.s.id
		pick.n = pick.n - 1
		prev = pick.s.id
	end

	-- Evidence lines
	local lines = {}
	local all = {}
	for _, s in pairs(S) do all[#all + 1] = s end
	table.sort(all, function(a, b) return a.topCpm > b.topCpm end)
	for _, s in ipairs(all) do
		local role = "skip"
		for _, o in ipairs(opener) do if o == s then role = "opener" end end
		for _, c in ipairs(core) do if c == s then role = "repeat x" .. c.copies end end
		local rtxt = s.r and fmt("r=%+.2f %s", s.r, Strength(s.r)) or "no signal"
		local dpc = s.dpc and fmt(", %.0f dmg/cast", s.dpc) or ""
		lines[#lines + 1] = fmt("    %-20s %4.1f/min in top fights vs %4.1f in the rest; %s%s  -> %s",
			ns.SpellName(s.id), s.topCpm, s.restCpm, rtxt, dpc, role)
	end
	return { spells = seq, loopFrom = loopFrom, n = n, nTop = nTop, lines = lines }
end

function ns.LastPullReport()
	local key, last = ns.CharKey(), nil
	for i = #ns.db.pulls, 1, -1 do
		if ns.db.pulls[i].char == key then last = ns.db.pulls[i] break end
	end
	if not last then return { "No pulls recorded for this character yet." } end

	local p, m = last, ns.Metrics(last)
	local lines = {}
	lines[#lines + 1] = fmt("%sLast pull: [%s], level %d %s, %s%s", C_HEAD, ns.PullGroup(p), p.level, p.spec, date("%Y-%m-%d %H:%M", p.time), C_END)
	lines[#lines + 1] = fmt("Duration %.1fs, %d casts (%.1f/min), ~%d%% downtime, %s capped %d%%",
		p.dur, #p.castT, m.cpm, m.idlePct, PowerName(p.power), m.capPct)
	if m.dps then
		local tg = (p.targets or 0) > 0 and fmt(", %d enemies hit", p.targets) or ""
		lines[#lines + 1] = fmt("%.1f DPS, %.1f damage taken/s%s", m.dps, m.dtps, tg)
	else
		lines[#lines + 1] = C_DIM .. "Damage data unavailable for this pull (damage meter not readable; see /rb status)." .. C_END
	end
	local gr = p.gear
	if gr and next(gr) then
		local parts = {}
		if gr.ilvl then parts[#parts + 1] = fmt("ilvl %.0f", gr.ilvl) end
		if gr.ap then parts[#parts + 1] = fmt("AP %.0f", gr.ap) end
		if gr.str then parts[#parts + 1] = fmt("Str %.0f", gr.str) end
		if gr.agi then parts[#parts + 1] = fmt("Agi %.0f", gr.agi) end
		if gr.crit then parts[#parts + 1] = fmt("crit %.1f%%", gr.crit) end
		if gr.haste then parts[#parts + 1] = fmt("haste %.1f%%", gr.haste) end
		if gr.speed then parts[#parts + 1] = fmt("weapon %.2fs", gr.speed) end
		lines[#lines + 1] = C_DIM .. "Gear: " .. table.concat(parts, ", ") .. C_END
	end
	lines[#lines + 1] = ""

	if p.hasDamage and p.dmgDone > 0 and next(p.bySpell) then
		lines[#lines + 1] = C_HEAD .. "Damage by spell" .. C_END
		for _, e in ipairs(SortedByValue(p.bySpell)) do
			lines[#lines + 1] = fmt("  %-24s %7d  (%.0f%%)", ns.SpellName(e.k), e.v, e.v / p.dmgDone * 100)
		end
		lines[#lines + 1] = ""
	end

	lines[#lines + 1] = C_HEAD .. "Cast timeline" .. C_END
	local prev = 0
	for i, t in ipairs(p.castT) do
		local gap = t - prev
		local mark = gap > ns.GCD + 0.5 and fmt("  %s(+%.1fs gap)%s", C_WARN, gap, C_END) or ""
		lines[#lines + 1] = fmt("  %5.1fs  %s%s", t, ns.SpellName(p.castID[i]), mark)
		prev = t
	end
	return lines
end

function ns.StatusReport()
	local s = ns.Recorder.sources
	local function yn(v, good) return (v == good) and (C_GOOD .. "yes" .. C_END) or (C_WARN .. "no" .. C_END) end
	local key, mine, total = ns.CharKey(), 0, #ns.db.pulls
	for _, p in ipairs(ns.db.pulls) do if p.char == key then mine = mine + 1 end end
	local known = ns.db.known[key] and ns.db.known[key][UnitLevel("player")]

	return {
		C_HEAD .. "RotationBuilder " .. ns.VERSION .. " status" .. C_END,
		"",
		fmt("Character: %s, level %d, spec: %s", key, UnitLevel("player"), ns.GetSpec()),
		fmt("New pulls saved as: %s%s%s", C_GOOD, ns.CurrentGroup(), C_END),
		fmt("Recording now: %s", ns.Recorder.IsRecording() and "yes" or "no"),
		fmt("Pulls stored: %d for this character, %d total (max %d)", mine, total, ns.db.settings.maxPulls),
		fmt("Minimum pull length: %ss", ns.db.settings.minDuration),
		fmt("Spells known at this level: %s", known and #known or "not scanned yet"),
		"",
		C_HEAD .. "What this client lets the addon read" .. C_END,
		"  Blizzard damage meter available: " .. yn(s.dmAvailable, true),
		"  My damage read from meter:  " .. (s.dmRead and (C_GOOD .. "yes" .. C_END) or (C_DIM .. "not yet (fight something)" .. C_END)),
		"  Per-spell damage breakdown: " .. (s.dmSpells and (C_GOOD .. "yes" .. C_END) or (C_DIM .. "not yet" .. C_END)),
		"  Meter values hidden (secret): " .. (s.dmSecret and (C_WARN .. "sometimes" .. C_END) or (C_GOOD .. "no" .. C_END)),
		s.dmLastError and ("  Last damage read failed: " .. C_WARN .. s.dmLastError .. C_END) or "",
		"  Cast IDs hidden (secret):   " .. (s.castSecret and (C_WARN .. "sometimes" .. C_END) or (C_GOOD .. "no" .. C_END)),
		"  Resource hidden (secret):   " .. (s.powerSecret and (C_WARN .. "sometimes" .. C_END) or (C_GOOD .. "no" .. C_END)),
		"  Target debuffs (for DoTs):  " .. (function()
			local m = ns.Tracker and ns.Tracker.auraMode
			if m == "read" then return C_GOOD .. "readable" .. C_END end
			if m == "timer" then return C_WARN .. "hidden, timing DoTs instead" .. C_END end
			return C_DIM .. "not checked yet (cast a DoT)" .. C_END
		end)(),
		"",
		C_DIM .. "If something shows as hidden, those pulls still record what was readable;" .. C_END,
		C_DIM .. "DPS comparisons just skip pulls without damage data." .. C_END,
	}
end
