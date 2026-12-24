local ADDON, ns = ...

-- Talent reminder: which talent the levelling build takes next.
-- While you have an unspent point (out of combat) a small note sits above the
-- tracker; with the talent window open it sits on top of that window and
-- always shows the next pick. /rb talents turns it on or off.

local T = {}
ns.Talents = T

-- Build plans per class come from TalentPlans.lua (Icy Veins builds) and
-- TalentPicks.lua (RotationBuilder's own, where we differ; preferred). The one you follow is worked out from the points you have
-- already spent; with none spent, your spec (or the class default) decides.

local FIRST_LEVEL = 10 -- first talent point

local function Norm(s) return (tostring(s or "")):lower():gsub("[^%a]", "") end

-- Small edit distance, so a guide spelling ("Shadowy Mastery") still finds
-- the in-game talent.
local function Distance(a, b)
	if math.abs(#a - #b) > 2 then return 99 end
	local prev = {}
	for j = 0, #b do prev[j] = j end
	for i = 1, #a do
		local cur = { [0] = i }
		for j = 1, #b do
			local cost = a:sub(i, i) == b:sub(j, j) and 0 or 1
			cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
		end
		prev = cur
	end
	return prev[#b]
end

-- Classic talent API (GetTalentInfo). On WoW Forever these exist but return
-- nothing, so the modern one below does the work there.
local function ReadClassic()
	if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return nil end
	local tree, any = {}, false
	local ok = pcall(function()
		for tab = 1, GetNumTalentTabs() or 0 do
			for i = 1, GetNumTalents(tab) or 0 do
				local name, _, _, _, rank, maxRank = GetTalentInfo(tab, i)
				if type(name) == "string" and type(rank) == "number" then
					tree[Norm(name)] = { name = name, rank = rank, maxRank = maxRank, tab = tab }
					any = true
				end
			end
		end
	end)
	return (ok and any) and tree or nil
end

local function SpellNameOf(id)
	if not id then return nil end
	local n = ns.SpellName(id)
	if type(n) ~= "string" or n:find("^spell:") then return nil end
	return n
end

-- Modern talent API (C_ClassTalents / C_Traits): the window with loadouts and
-- "Apply Changes". Ranks are what you've bought and applied; free ranks the
-- game grants don't count. Also returns the unspent points, if it says.
local function ReadTraits()
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
		return nil
	end
	local tree, any, unspent = {}, false, nil
	local ok = pcall(function()
		local configID = C_ClassTalents.GetActiveConfigID()
		if not configID then return end
		local cfg = C_Traits.GetConfigInfo(configID)
		for _, treeID in ipairs(cfg and cfg.treeIDs or {}) do
			if C_Traits.GetTreeCurrencyInfo then
				local cur = C_Traits.GetTreeCurrencyInfo(configID, treeID, false)
				local c = cur and cur[1]
				if c and type(c.quantity) == "number" then unspent = (unspent or 0) + c.quantity end
			end
			for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
				local node = C_Traits.GetNodeInfo(configID, nodeID)
				if node and node.ID and node.ID ~= 0 and node.isVisible ~= false then
					local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
					local entry = entryID and C_Traits.GetEntryInfo(configID, entryID)
					local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
					local name = def and ((def.overrideName ~= "" and def.overrideName) or SpellNameOf(def.spellID or def.overriddenSpellID))
					local rank = node.ranksPurchased or node.activeRank or node.currentRank
					if type(name) == "string" and type(rank) == "number" then
						tree[Norm(name)] = { name = name, rank = rank, maxRank = node.maxRanks, tab = treeID,
							nodeID = node.ID, spellID = def.spellID or def.overriddenSpellID }
						any = true
					end
				end
			end
		end
	end)
	if ok and any then return tree, unspent end
	return nil
end

-- { normName = { name, rank, maxRank, tab } } for every talent, the unspent
-- point count if the API gave one, and which API answered. nil when this
-- client won't tell us.
function T.ReadTree()
	local tree = ReadClassic()
	if tree then return tree, nil, "classic" end
	local unspent
	tree, unspent = ReadTraits()
	if tree then return tree, unspent, "traits" end
	return nil
end

local function Find(tree, name)
	local key = Norm(name)
	if tree[key] then return tree[key] end
	local best, bestD, ties = nil, 3, 0
	for k, t in pairs(tree) do
		local d = Distance(key, k)
		if d < bestD then best, bestD, ties = t, d, 1
		elseif d == bestD then ties = ties + 1 end
	end
	return (ties == 1) and best or nil
end

local function Unspent(tree, fromApi)
	if type(fromApi) == "number" then return fromApi end
	if UnitCharacterPoints then
		local ok, n = pcall(UnitCharacterPoints, "player")
		if ok and type(n) == "number" then return n end
	end
	if tree then
		local spent = 0
		for _, t in pairs(tree) do spent = spent + t.rank end
		return math.max(0, (UnitLevel("player") or 0) - FIRST_LEVEL + 1 - spent)
	end
	return 0
end

-- The next talent the plan takes, given what you've spent. Returns a table:
--   { name, rank (the rank this point gives), target, level, unspent, offPlan }
-- or nil when there is no plan for your class, the plan is done, or the
-- talent tree can't be read.
-- How well your spent points fit a plan: points the plan also takes,
-- whether any point is outside it (a talent it never takes, or more ranks),
-- and of your points, how many the plan takes by your level (onTime: 5 in
-- Concussion fit Elemental, which takes them at 10, better than an
-- Enhancement build that takes them at 45).
local function Fit(tree, plan)
	local want, due = {}, {}
	for _, s in ipairs(plan.steps) do
		local t = Find(tree, s[1])
		if t then want[t] = math.max(want[t] or 0, s[2]) end
	end
	local byNow = (UnitLevel("player") or 0) - FIRST_LEVEL + 1
	for i, r in ipairs(T.PathRows(plan)) do
		if i > byNow then break end
		local t = Find(tree, r.name)
		if t then due[t] = math.max(due[t] or 0, r.rank) end
	end
	local score, off, onTime = 0, false, 0
	for _, t in pairs(tree) do
		if t.rank > 0 then
			if not want[t] or t.rank > want[t] then off = true end
			score = score + math.min(t.rank, want[t] or 0)
			onTime = onTime + math.min(t.rank, due[t] or 0)
		end
	end
	return score, off, onTime
end

-- The spec your spent points fit best ("Holy"), or nil with none spent.
-- For when the game's own spec answer is no use (Forever can answer with
-- the class name). Doesn't ask ns.GetSpec, so GetSpec can call it.
function T.SpecFromPoints()
	local tree = T.ReadTree()
	if not tree then return nil end
	local _, class = UnitClass("player")
	local best, bestScore, bestOff, bestOnTime
	for _, plan in ipairs(ns.TalentPlans and ns.TalentPlans[class or ""] or {}) do
		local score, off, onTime = Fit(tree, plan)
		local better
		if score == 0 then better = false
		elseif not best then better = true
		elseif off ~= bestOff then better = not off
		elseif score ~= bestScore then better = score > bestScore
		else better = onTime > bestOnTime end
		if better then best, bestScore, bestOff, bestOnTime = plan, score, off, onTime end
	end
	return best and (best.specLabel or best.spec) or nil
end

-- "Icy Veins Holy leveling build", "Icy Veins Full Throttle Group Healer build (Holy)"
function T.Source(plan)
	if plan.pick then return "RotationBuilder's " .. plan.label .. " leveling build" end
	if plan.leveling ~= false then return "Icy Veins " .. plan.label .. " leveling build" end
	local name = plan.label:lower():find("build$") and plan.label or (plan.label .. " build")
	return "Icy Veins " .. name .. " (" .. (plan.specLabel or plan.spec) .. ")"
end

-- The plan you're following: the best fit with nothing off-plan; on a tie
-- the one that takes your points by your level, then (nothing spent yet)
-- your spec, then RotationBuilder's own pick
-- (TalentPicks.lua), then leveling builds before finished ones, then the
-- class's default levelling spec.
-- Returns plan, offPlan (true when no plan fits all your points).
function T.Plan(tree)
	local _, class = UnitClass("player")
	local plans = ns.TalentPlans and ns.TalentPlans[class or ""]
	if not plans or #plans == 0 then return nil end
	-- A spec forced with /rb spec: only its builds, even if some points are
	-- elsewhere (they're listed as off the build).
	local forced = ns.ForcedSpec and ns.ForcedSpec()
	if forced then
		local only = {}
		for _, plan in ipairs(plans) do
			if Norm(plan.specLabel or plan.spec) == Norm(forced) then only[#only + 1] = plan end
		end
		if #only > 0 then plans = only end
	end
	local spec = Norm(forced or ns.GetSpec())
	local default = ns.Priorities and ns.Priorities.DEFAULT_SPEC and ns.Priorities.DEFAULT_SPEC[class]
	local best, bestScore, bestOff, bestOnTime, bestRank
	for _, plan in ipairs(plans) do
		local score, off, onTime = Fit(tree, plan)
		local rank = (Norm(plan.spec) == spec and 8 or 0) + (plan.pick and 4 or 0) + (plan.leveling ~= false and 2 or 0)
			+ (plan.spec == default and 1 or 0)
		local better
		if not best then better = true
		elseif off ~= bestOff then better = not off
		elseif score ~= bestScore then better = score > bestScore
		elseif onTime ~= bestOnTime then better = onTime > bestOnTime
		else better = rank > bestRank end
		if better then best, bestScore, bestOff, bestOnTime, bestRank = plan, score, off, onTime, rank end
	end
	return best, bestOff
end

function T.Next()
	local tree, apiUnspent = T.ReadTree()
	if not tree then return nil end
	local plan, offPlan = T.Plan(tree)
	if not plan then return nil end
	local source = T.Source(plan)

	local point = 0 -- planned points before this step
	local prevTarget = {}
	for _, s in ipairs(plan.steps) do
		local name, target = s[1], s[2]
		local t = Find(tree, name)
		local have = t and t.rank or 0
		local from = prevTarget[name] or 0
		if t and have < target then
			local level = FIRST_LEVEL + point + math.max(have - from, 0)
			return {
				name = t.name, rank = have + 1, target = target, level = level,
				unspent = Unspent(tree, apiUnspent), offPlan = offPlan, source = source, plan = plan.label, spec = plan.specLabel or plan.spec,
			}
		end
		point = point + (target - from)
		prevTarget[name] = target
	end
	return nil
end

---------------------------------------------------------------------------
-- The whole path: every point of a plan, level by level
---------------------------------------------------------------------------

-- One row per talent point: { level, name, rank }, in the order the plan
-- spends them (first point at level 10).
function T.PathRows(plan)
	local rows, prev = {}, {}
	for _, s in ipairs(plan.steps) do
		local name, target = s[1], s[2]
		for r = (prev[name] or 0) + 1, target do
			rows[#rows + 1] = { level = FIRST_LEVEL + #rows, name = name, rank = r }
		end
		prev[name] = math.max(prev[name] or 0, target)
	end
	return rows
end

-- A plan of your class by name: a spec ("holy", "ret", "destro" spells
-- the leveling build) or words from a build's name ("holy healer",
-- "dungeon farming"). Each word must start a word of the spec or build name,
-- one letter off allowed in words of four letters or more. Leveling builds
-- come first in the list, so they win when several match.
local function Words(s)
	local t = {}
	for word in tostring(s or ""):lower():gmatch("[%a']+") do t[#t + 1] = (word:gsub("'", "")) end
	return t
end

local function WordMatch(want, have, fuzzy)
	for _, h in ipairs(have) do
		local start = h:sub(1, #want)
		if start == want or (fuzzy and #want >= 4 and Distance(want, start) <= 1) then return true end
	end
	return false
end

function T.PlanByName(want)
	local _, class = UnitClass("player")
	local plans = ns.TalentPlans and ns.TalentPlans[class or ""] or {}
	local key = Norm(want)
	if key == "" then return nil end
	for _, plan in ipairs(plans) do
		if plan.leveling ~= false and (Norm(plan.label) == key or Norm(plan.spec) == key) then return plan end
	end
	for _, plan in ipairs(plans) do
		if Norm(plan.label) == key then return plan end
	end
	local words = Words(want)
	for _, fuzzy in ipairs({ false, true }) do
		for _, plan in ipairs(plans) do
			-- ("icy" finds Icy Veins' build where RotationBuilder has its own pick)
			local have = Words((plan.specLabel or plan.spec) .. " " .. plan.label
				.. (plan.pick and " rotationbuilder" or " icy veins"))
			local all = true
			for _, wd in ipairs(words) do
				if not WordMatch(wd, have, fuzzy) then all = false; break end
			end
			if all then return plan end
		end
	end
	return nil
end

local C_DONE, C_DUE, C_NEXT, C_LATER, C_DIM, C_HEAD, C_END =
	"|cff40c040", "|cffffd100", "|cffffff00", "|cffffffff", "|cff888888", "|cffffd100", "|r"

-- /rb talents path [spec]: lines for the main window.
function T.PathReport(want)
	local lines = {}
	local function add(s) lines[#lines + 1] = s end
	local _, class = UnitClass("player")
	local plans = ns.TalentPlans and ns.TalentPlans[class or ""]
	if not plans or #plans == 0 then
		return { "No levelling talent build for your class yet." }
	end
	local tree = T.ReadTree()
	local plan, offPlan, why
	if want and want ~= "" then
		plan = T.PlanByName(want)
		if not plan then
			local names = {}
			for _, p in ipairs(plans) do names[#names + 1] = p.label end
			return { "No " .. want .. " build. Your class has: " .. table.concat(names, ", ") .. "." }
		end
		why = "picked by name"
		if tree then offPlan = select(2, Fit(tree, plan)) end
	else
		plan, offPlan = T.Plan(tree or {})
		why = tree and (offPlan and "closest to your points" or "fits your points") or "your spec"
		if ns.ForcedSpec and ns.ForcedSpec() then why = ns.ForcedSpec() .. " set with /rb spec, " .. why end
	end
	local level = UnitLevel("player") or 0

	add(C_HEAD .. "Talent path: " .. plan.label .. C_END)
	add(C_DIM .. T.Source(plan) .. ", " .. why .. ". One point a level from 10 to 60; you are level " .. level .. "." .. C_END)
	if plan.pick then
		add(C_DIM .. "Why not Icy Veins' build:" .. C_END)
		for _, w in ipairs(plan.why or {}) do add(C_DIM .. "  - " .. w .. C_END) end
	elseif plan.order == "rotationbuilder" then
		add(C_DIM .. "Icy Veins gives only the finished build; this order is RotationBuilder's: the main tree first, row by row, so its deep talents come as early as the tree allows, then the rest." .. C_END)
	end
	if not tree then
		add(C_DIM .. "Your talents can't be read here, so nothing is marked as taken." .. C_END)
	elseif offPlan then
		add("|cffff8040Some of your points are outside this build (listed at the bottom)." .. C_END)
	end
	add(C_DONE .. "taken" .. C_END .. "   " .. C_NEXT .. ">> next" .. C_END .. "   "
		.. C_DUE .. "due (your level, not taken)" .. C_END .. "   " .. C_LATER .. "later" .. C_END)
	add("")

	-- Rows grouped: the same talent, back to back, in the same state.
	local rows = T.PathRows(plan)
	local function State(r)
		local t = tree and Find(tree, r.name)
		if t and t.rank >= r.rank then return "done" end
		return r.level <= level and "due" or "later"
	end
	local nextShown = false
	local i = 1
	while i <= #rows do
		local r, state = rows[i], State(rows[i])
		local j = i
		while j < #rows and rows[j + 1].name == r.name and State(rows[j + 1]) == state do j = j + 1 end
		local last = rows[j]
		local lv = (i == j) and tostring(r.level) or (r.level .. "-" .. last.level)
		local rk = (i == j) and ("rank " .. r.rank) or ("ranks " .. r.rank .. "-" .. last.rank)
		local color, mark = C_LATER, "    "
		if state == "done" then color = C_DONE
		elseif not nextShown then color, mark, nextShown = C_NEXT, ">> ", true
		elseif state == "due" then color = C_DUE end
		add(string.format("%s%sLv %-6s %s%s  %s%s", mark, color, lv, r.name, C_END, C_DIM, rk .. C_END))
		i = j + 1
	end

	-- Talents the build takes one rank of: mostly new buttons or big effects,
	-- the ones worth planning a level around.
	local final = {}
	for _, s in ipairs(plan.steps) do final[s[1]] = math.max(final[s[1]] or 0, s[2]) end
	local keys = {}
	for _, r in ipairs(rows) do
		if final[r.name] == 1 then keys[#keys + 1] = "Lv " .. r.level .. " " .. r.name end
	end
	if #keys > 0 then
		add("")
		add(C_HEAD .. "One-point talents" .. C_END .. C_DIM .. " (usually a new ability or a big effect)" .. C_END)
		for k = 1, #keys, 3 do
			add("    " .. table.concat({ keys[k], keys[k + 1], keys[k + 2] }, "     "))
		end
	end

	-- Your points this build doesn't take (a talent it skips, or more ranks).
	if tree and offPlan then
		local want = {}
		for _, s in ipairs(plan.steps) do
			local t = Find(tree, s[1])
			if t then want[t] = math.max(want[t] or 0, s[2]) end
		end
		local extra = {}
		for _, t in pairs(tree) do
			if t.rank > (want[t] or 0) then
				extra[#extra + 1] = want[t] and string.format("%s %d (build takes %d)", t.name, t.rank, want[t])
					or string.format("%s %d", t.name, t.rank)
			end
		end
		table.sort(extra)
		add("")
		add("|cffff8040Your points outside this build:|r " .. table.concat(extra, ", "))
	end

	if #plans > 1 then
		add("")
		add(C_HEAD .. "Other builds" .. C_END .. C_DIM .. " (/rb talents path <name>, a few words are enough):" .. C_END)
		for _, p in ipairs(plans) do
			if p ~= plan then
				local kind = p.pick and "  leveling, RotationBuilder's"
					or (p.leveling ~= false and "  leveling, Icy Veins" or ("  " .. (p.specLabel or p.spec)))
				add("    " .. p.label .. C_DIM .. kind .. C_END)
			end
		end
	end
	return lines
end

function T.ShowPath(want)
	if ns.UI and ns.UI.Show then ns.UI.Show(function() return T.PathReport(want) end, 3) end
end

---------------------------------------------------------------------------
-- The note
---------------------------------------------------------------------------

local note, text
-- Talent windows by client: modern (PlayerSpellsFrame, ClassTalentFrame),
-- classic (PlayerTalentFrame, TalentFrame).
local FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
local function TalentFrame()
	for _, name in ipairs(FRAMES) do
		local f = _G[name]
		if type(f) == "table" and f.IsShown and f:IsShown() then return f, name end
	end
	return nil
end

local function Enabled() return ns.db and ns.db.settings.talentReminder ~= false end
T.Find, T.TalentFrame, T.Enabled = Find, TalentFrame, Enabled

local function Create()
	if note then return end
	note = CreateFrame("Button", "RotationBuilderTalentNote", UIParent)
	note:SetSize(260, 20)
	note:SetFrameStrata("HIGH")
	local bg = note:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	text = note:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("CENTER")
	note:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	note:SetScript("OnClick", function(_, button)
		if button == "RightButton" then T.ShowPath(); return end
		if InCombatLockdown() then return end
		if ToggleTalentFrame then pcall(ToggleTalentFrame) end
	end)
	note:SetScript("OnEnter", function(self)
		local n = T.Next()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("RotationBuilder: talents")
		if n then
			GameTooltip:AddLine(string.format("Next: %s, rank %d of %d (planned at level %d).", n.name, n.rank, n.target, n.level), 1, 1, 1, true)
			GameTooltip:AddLine("From the " .. n.source .. ".", 0.8, 0.8, 0.8, true)
		end
		GameTooltip:AddLine("Click to open your talents. Right-click for the whole path, level by level.", 0.6, 0.8, 1, true)
		GameTooltip:AddLine("/rb talents to turn this off.", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	note:SetScript("OnLeave", GameTooltip_Hide)
	note:Hide()
end

-- What the note says right now, or nil to hide it (also used by tests).
function T.NoteText()
	if not Enabled() then return nil end
	local n = T.Next()
	if not n then return nil end
	local tf = TalentFrame()
	if n.offPlan then
		return tf and ("|cff999999Not following the " .. n.source .. "|r") or nil
	end
	local what = string.format("|cffffd100%s|r %d/%d |cff999999(%s)|r", n.name, n.rank, n.target, n.spec or "?")
	if n.unspent > 0 then return "Talent point: " .. what end
	if tf then return string.format("Next talent (level %d): %s", n.level, what) end
	return nil
end

function T.Update()
	if not ns.db then return end
	if ns.TalentOverlay then ns.TalentOverlay.Refresh() end
	Create()
	local tf = TalentFrame()
	local msg = (not T.inCombat or tf) and T.NoteText() or nil
	if not msg then note:Hide(); return end
	text:SetText(msg)
	note:SetWidth(math.max(160, (tonumber(text:GetStringWidth()) or 0) + 24))
	note:ClearAllPoints()
	if tf then
		note:SetPoint("BOTTOM", tf, "TOP", 0, 2)
	elseif _G.RotationBuilderHUD and RotationBuilderHUD:IsShown() then
		-- above the tracker: below it sits on the player frame for many layouts
		note:SetPoint("BOTTOM", RotationBuilderHUD, "TOP", 0, 4)
	else
		note:SetPoint("TOP", UIParent, "TOP", 0, -120)
	end
	note:Show()
end

-- /rb talents debug: what this client tells us, for troubleshooting.
function T.Debug()
	local p = ns.Print
	local tree, unspent, api = T.ReadTree()
	if not tree then
		p("Talents: no readable talent data. Classic API:", tostring(GetTalentInfo ~= nil),
			"| C_Traits:", tostring(C_Traits ~= nil), "| C_ClassTalents:", tostring(C_ClassTalents ~= nil))
		if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
			local ok, id = pcall(C_ClassTalents.GetActiveConfigID)
			p("Talents: active loadout id:", ok and tostring(id) or "error")
		end
	else
		local count, taken = 0, {}
		for _, t in pairs(tree) do
			count = count + 1
			if t.rank > 0 then taken[#taken + 1] = t.name .. " " .. t.rank end
		end
		p("Talents: read", count, "talents with the", api, "API. Unspent:", tostring(unspent),
			"| Taken:", #taken > 0 and table.concat(taken, ", ") or "none")
	end
	local _, fname = TalentFrame()
	p("Talents: talent window:", fname or "not found (open it, then run this again)")
	local n = T.Next()
	p("Talents: next:", n and string.format("%s %d/%d (level %d, %s plan), unspent %d%s", n.name, n.rank, n.target,
		n.level, n.plan, n.unspent, n.offPlan and ", off-plan" or "") or "nothing")
end

function T.Toggle()
	ns.db.settings.talentReminder = not Enabled()
	ns.Print("Talent reminder " .. (Enabled() and "|cff00ff00on|r" or "|cffff4040off|r"))
	T.Update()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local hooked = {}
local function HookTalentFrame()
	for _, name in ipairs(FRAMES) do
		local f = _G[name]
		if type(f) == "table" and f.HookScript and not hooked[f] then
			hooked[f] = true
			f:HookScript("OnShow", function()
				T.Update()
				-- the window may lay its icons out just after it opens
				if C_Timer and C_Timer.After then C_Timer.After(0.2, T.Update) end
			end)
			f:HookScript("OnHide", T.Update)
		end
	end
end

local function Later()
	if C_Timer and C_Timer.After then C_Timer.After(1, T.Update) end
	T.Update()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		-- Blizzard_TalentUI, Blizzard_ClassTalentUI, Blizzard_PlayerSpells...
		if type(name) == "string" and name:find("^Blizzard_") then HookTalentFrame() end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then HookTalentFrame() end
	-- InCombatLockdown() is still false while REGEN_DISABLED is handled
	if event == "PLAYER_REGEN_DISABLED" then T.inCombat = true
	elseif event == "PLAYER_REGEN_ENABLED" then T.inCombat = false end
	Later()
end)
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP",
	"CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
	events:RegisterEvent(e)
end
pcall(events.RegisterEvent, events, "PLAYER_TALENT_UPDATE")
