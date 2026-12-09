local ADDON, ns = ...

-- Head-to-head test of two rotation profiles: proof instead of guessing.
--
--   /rb ab <profile A> vs <profile B>   start (the tracker alternates them)
--   /rb ab                               results
--   /rb ab stop                          stop (results are kept)
--
-- The tracker shows A on one pull and B on the next, so whatever changes as
-- you play (mob level and type, your level and gear, zone) hits both about
-- equally. Every pull is tagged with the rotation and the mana it used.
--
-- The verdict uses only single-target pulls with damage data. For damage per
-- second and for damage per mana it gives B's difference from A with a 95%
-- confidence range (Welch's t interval):
--   * range entirely above / below 0      -> proven better / worse
--   * range entirely within +-EQUAL_PCT %  -> proven equal (no real difference)
--   * otherwise                            -> not proven yet, with roughly
--     how big the difference can be at most ("call it a tie" when it's
--     under TIE_PCT % either way), and how many pulls would narrow it

local AB = {}
ns.AB = AB

local MIN_PULLS = 5   -- per rotation before any verdict
local EQUAL_PCT = 5   -- differences smaller than this count as "the same"
local TIE_PCT = 10    -- not proven, but at most this big either way: "call it a tie"

local fmt = string.format
local C_HEAD, C_DIM, C_GOOD, C_BAD, C_WARN, C_END = "|cffffd100", "|cff888888", "|cff40ff40", "|cffff6060", "|cffff8040", "|r"

local function Store()
	ns.db.ab = ns.db.ab or {}
	return ns.db.ab
end

-- The running test for this character, or nil.
function AB.Test()
	local t = Store()[ns.CharKey()]
	return t and not t.stopped and t or nil
end

-- The last test (running or stopped), for the results.
local function LastTest() return Store()[ns.CharKey()] end

-- Profile name the tracker should show now, or nil when no test runs.
function AB.Current()
	local t = AB.Test()
	if not t then return nil end
	local name = t[t.next] -- t.a / t.b
	if name and ns.Profiles.Get(name) then return name end
end

-- Find a profile by name, ignoring case.
local function FindProfile(name)
	name = strtrim(name or ""):lower()
	for _, n in ipairs(ns.Profiles.List()) do
		if n:lower() == name then return n end
	end
end

function AB.Start(a, b)
	-- A suggested rotation you haven't added yet is added now.
	for _, n in ipairs({ a, b }) do
		if not FindProfile(n) and ns.Presets then ns.Presets.Install(strtrim(n)) end
	end
	local pa, pb = FindProfile(a), FindProfile(b)
	if not pa or not pb then
		return nil, "No profile named '" .. ((not pa) and a or b) .. "'. Profiles: " .. table.concat(ns.Profiles.List(), ", ")
	end
	if pa == pb then return nil, "Pick two different rotations." end
	Store()[ns.CharKey()] = { id = time(), a = pa, b = pb, next = "a", startLevel = UnitLevel("player") }
	if ns.Tracker then ns.Tracker.Refresh() end
	return true
end

function AB.Stop()
	local t = AB.Test()
	if not t then return false end
	t.stopped = true
	if ns.Tracker then ns.Tracker.Refresh() end
	return true
end

-- Called by the recorder when a pull starts: tag it.
function AB.TagPull(p)
	local t = AB.Test()
	if not t or not AB.Current() then return end
	p.ab, p.arm = t.id, t.next
	p.label = t[t.next]
end

-- Called by the recorder when a tagged pull was saved: switch rotations.
function AB.PullSaved(p)
	local t = AB.Test()
	if not t or p.ab ~= t.id then return end
	t.next = (t.next == "a") and "b" or "a"
	if ns.Tracker then ns.Tracker.Refresh() end
	ns.Print(fmt("Head-to-head: next pull uses |cffffd100%s|r. (/rb ab for results)", t[t.next]))
end

---------------------------------------------------------------------------
-- Statistics
---------------------------------------------------------------------------

-- Two-sided 95% critical values of Student's t, df 1-30.
local T95 = { 12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228,
	2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086,
	2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042 }

local function TCrit(df)
	if df < 1 then return T95[1] end
	if df <= 30 then
		local lo = math.floor(df)
		local hi = math.min(lo + 1, 30)
		return T95[lo] + (T95[hi] - T95[lo]) * (df - lo)
	end
	return 1.96 + 2.5 / df
end

local function MeanVar(xs)
	local n, sum = #xs, 0
	for _, x in ipairs(xs) do sum = sum + x end
	local mean = n > 0 and sum / n or 0
	local ss = 0
	for _, x in ipairs(xs) do ss = ss + (x - mean) ^ 2 end
	return mean, n > 1 and ss / (n - 1) or 0, n
end

-- B minus A: difference, 95% low/high, plus means. nil if too few values.
function AB.Compare(xa, xb)
	local ma, va, na = MeanVar(xa)
	local mb, vb, nb = MeanVar(xb)
	if na < 2 or nb < 2 then return nil end
	local sa, sb = va / na, vb / nb
	local se = math.sqrt(sa + sb)
	local diff = mb - ma
	local df = (se > 0) and ((sa + sb) ^ 2 / ((na > 1 and sa ^ 2 / (na - 1) or 0) + (nb > 1 and sb ^ 2 / (nb - 1) or 0))) or (na + nb - 2)
	if df ~= df or df == math.huge then df = na + nb - 2 end -- (0/0: identical values)
	local half = TCrit(df) * se
	-- Pulls per rotation that would detect this difference (80% power).
	local need
	if math.abs(diff) > 0 then
		local sd = math.sqrt((va + vb) / 2)
		need = math.ceil(2 * ((1.96 + 0.84) * sd / math.abs(diff)) ^ 2)
	end
	return { diff = diff, lo = diff - half, hi = diff + half, ma = ma, mb = mb, na = na, nb = nb, need = need,
		sd = math.sqrt((va + vb) / 2) }
end

-- "proven better" / "proven worse" / "proven equal" / "not proven"
function AB.Verdict(c)
	if not c or c.na < MIN_PULLS or c.nb < MIN_PULLS then return "too few" end
	local band = math.abs(c.ma) * EQUAL_PCT / 100
	if c.lo > 0 then return "better" end
	if c.hi < 0 then return "worse" end
	if c.lo >= -band and c.hi <= band then return "equal" end
	return "unproven"
end

---------------------------------------------------------------------------
-- Report
---------------------------------------------------------------------------

local function Pct(x, base) return base ~= 0 and (x / base * 100) or 0 end

local function Lines(lines, what, unit, c, nameA, nameB, higherBetter)
	if not c then
		lines[#lines + 1] = fmt("  %s: %snot enough data yet%s", what, C_DIM, C_END)
		return
	end
	lines[#lines + 1] = fmt("  %s%s%s", C_HEAD, what, C_END)
	lines[#lines + 1] = fmt("    %s: %.1f %s   %s: %.1f %s", nameA, c.ma, unit, nameB, c.mb, unit)
	lines[#lines + 1] = fmt("    %s vs %s: %+.1f %s (%+.0f%%), 95%% range %+.1f to %+.1f",
		nameB, nameA, c.diff, unit, Pct(c.diff, c.ma), c.lo, c.hi)
	local v = AB.Verdict(c)
	if not higherBetter and (v == "better" or v == "worse") then v = (v == "better") and "worse" or "better" end
	if v == "better" then
		lines[#lines + 1] = fmt("    %sPROVEN: %s is better.%s", C_GOOD, nameB, C_END)
	elseif v == "worse" then
		lines[#lines + 1] = fmt("    %sPROVEN: %s is better.%s", C_GOOD, nameA, C_END)
	elseif v == "equal" then
		lines[#lines + 1] = fmt("    %sPROVEN: no real difference (within %d%%).%s", C_GOOD, EQUAL_PCT, C_END)
	elseif v == "too few" then
		lines[#lines + 1] = fmt("    %sNeed at least %d pulls of each before a verdict.%s", C_DIM, MIN_PULLS, C_END)
	else
		-- Not proven either way. Say how big the difference can be at most,
		-- rather than how many pulls it'd take to prove a tiny one (that
		-- runs into the thousands when the two are nearly the same).
		local loP, hiP = Pct(c.lo, c.ma), Pct(c.hi, c.ma)
		local function word(p, good, bad)
			if not higherBetter then good, bad = bad, good end
			return fmt("%.0f%% %s", math.abs(p), p >= 0 and good or bad)
		end
		lines[#lines + 1] = fmt("    %sNot proven: %s is somewhere between %s and %s than %s.%s", C_WARN,
			nameB, word(loP, "better", "worse"), word(hiP, "better", "worse"), nameA, C_END)
		if math.max(math.abs(loP), math.abs(hiP)) <= TIE_PCT then
			lines[#lines + 1] = fmt("    %sEither way it's under %d%%: call it a tie.%s", C_GOOD, TIE_PCT, C_END)
		else
			-- Pulls of each to narrow the range to +-TIE_PCT %.
			local n = math.ceil(2 * (1.96 * c.sd / (math.abs(c.ma) * TIE_PCT / 100)) ^ 2)
			local more = n - math.min(c.na, c.nb)
			local spread = Pct(c.sd, c.ma)
			if more > 0 then
				lines[#lines + 1] = fmt("    %sOne pull to the next varies by about %.0f%%, so it takes about %d more pulls of each to narrow this to within %d%%.%s",
					C_DIM, spread, more, TIE_PCT, C_END)
			end
		end
	end
end

AB.Lines = Lines -- (also used by Compare two, Versus.lua)

function AB.Report()
	local t = LastTest()
	local lines = {}
	if not t then
		lines[#lines + 1] = C_HEAD .. "Head-to-head test" .. C_END
		lines[#lines + 1] = ""
		lines[#lines + 1] = "Prove which of two rotations is better, instead of guessing:"
		lines[#lines + 1] = "  /rb ab <rotation A> vs <rotation B>"
		lines[#lines + 1] = "  e.g.  /rb ab Seal & Judgement vs Crusader & Righteousness"
		lines[#lines + 1] = ""
		lines[#lines + 1] = "The tracker then alternates them, one pull each. Fight similar mobs one at a"
		lines[#lines + 1] = "time and play what the tracker shows. Come back here (or type /rb ab) for the verdict."
		lines[#lines + 1] = ""
		lines[#lines + 1] = "Your rotations: " .. table.concat(ns.Profiles.List(), ", ")
		return lines
	end
	local A, B = t.a, t.b
	lines[#lines + 1] = fmt("%sHead-to-head: %s (A) vs %s (B)%s%s", C_HEAD, A, B, C_END,
		t.stopped and (C_DIM .. "  [stopped]" .. C_END) or "")
	if not t.stopped then
		lines[#lines + 1] = fmt("Next pull: %s%s%s. /rb ab stop to end the test.", C_GOOD, t[t.next], C_END)
	end
	lines[#lines + 1] = ""

	local dps, dpm, ttk = { a = {}, b = {} }, { a = {}, b = {} }, { a = {}, b = {} }
	local count, skipped, levels = { a = 0, b = 0 }, 0, {}
	local bySpell = { a = {}, b = {} } -- total damage per spell
	local used = { a = {}, b = {} }    -- spell name -> pulls it was cast in (incl. just before)
	for _, p in ipairs(ns.db.pulls) do
		if p.ab == t.id and (p.arm == "a" or p.arm == "b") then
			if p.hasDamage and (p.targets or 0) <= 1 and p.dur and p.dur > 0 then
				local arm = p.arm
				count[arm] = count[arm] + 1
				dps[arm][#dps[arm] + 1] = p.dmgDone / p.dur
				ttk[arm][#ttk[arm] + 1] = p.dur
				if p.manaUsed and p.manaUsed > 0 then dpm[arm][#dpm[arm] + 1] = p.dmgDone / p.manaUsed end
				levels[p.level] = true
				for id, amt in pairs(p.bySpell or {}) do bySpell[arm][id] = (bySpell[arm][id] or 0) + amt end
				local seen = {}
				for _, list in ipairs({ p.castID or {}, p.preID or {} }) do
					for _, id in ipairs(list) do seen[ns.SpellName(id)] = true end
				end
				for n in pairs(seen) do used[arm][n] = (used[arm][n] or 0) + 1 end
			else
				skipped = skipped + 1
			end
		end
	end
	local lv = {}
	for l in pairs(levels) do lv[#lv + 1] = l end
	table.sort(lv)
	lines[#lines + 1] = fmt("Single-target pulls: %d with A, %d with B%s.", count.a, count.b,
		#lv > 0 and (" (level " .. lv[1] .. (#lv > 1 and ("-" .. lv[#lv]) or "") .. ")") or "")
	if skipped > 0 then
		lines[#lines + 1] = fmt("%s%d pull(s) left out: more than one enemy, or no damage data.%s", C_DIM, skipped, C_END)
	end
	lines[#lines + 1] = ""
	Lines(lines, "Damage per second (how fast you kill)", "DPS", AB.Compare(dps.a, dps.b), A, B, true)
	lines[#lines + 1] = ""
	Lines(lines, "Damage per mana (how long you go before drinking)", "dmg/mana", AB.Compare(dpm.a, dpm.b), A, B, true)
	lines[#lines + 1] = ""
	Lines(lines, "Fight length", "s", AB.Compare(ttk.a, ttk.b), A, B, false)
	lines[#lines + 1] = ""
	-- Where the damage comes from (average per pull), biggest differences first.
	if count.a > 0 and count.b > 0 then
		local rows, have = {}, {}
		for _, arm in ipairs({ "a", "b" }) do
			for id in pairs(bySpell[arm]) do
				if not have[id] then
					have[id] = true
					local va, vb = (bySpell.a[id] or 0) / count.a, (bySpell.b[id] or 0) / count.b
					rows[#rows + 1] = { name = ns.SpellName(id), a = va, b = vb }
				end
			end
		end
		table.sort(rows, function(x, y) return math.abs(x.b - x.a) > math.abs(y.b - y.a) end)
		if #rows > 0 then
			lines[#lines + 1] = fmt("  %sWhere the damage comes from (per pull, A / B)%s", C_HEAD, C_END)
			for i, r in ipairs(rows) do
				if i > 6 then break end
				lines[#lines + 1] = fmt("    %-26s %6.1f / %6.1f  (%+.1f)", r.name, r.a, r.b, r.b - r.a)
			end
			lines[#lines + 1] = ""
		end
	end
	-- Did each rotation's spells actually get cast? (A test only means
	-- something if you played what the tracker showed.)
	local function Followed(arm, name)
		local prof = ns.Profiles.Get(name)
		if not prof or count[arm] == 0 then return end
		local parts, done = {}, {}
		for _, id in ipairs(prof.spells) do
			local n = ns.SpellName(id)
			if not done[n] and not (ns.Watch and ns.Watch.IsWatched(id)) and ns.Profiles.Knows(id) then
				done[n] = true
				parts[#parts + 1] = fmt("%s %d%%", n, (used[arm][n] or 0) / count[arm] * 100)
			end
		end
		if #parts > 0 then lines[#lines + 1] = fmt("    %s: %s", name, table.concat(parts, ", ")) end
	end
	if count.a > 0 or count.b > 0 then
		lines[#lines + 1] = fmt("  %sSpells cast (share of pulls, counting the seconds before the pull)%s", C_HEAD, C_END)
		Followed("a", A)
		Followed("b", B)
		lines[#lines + 1] = ""
	end
	lines[#lines + 1] = C_DIM .. "Fair test: fight one mob at a time, similar mobs, and play what the tracker shows." .. C_END
	lines[#lines + 1] = C_DIM .. "Alternating every pull spreads mob and level differences evenly over both." .. C_END
	return lines
end
