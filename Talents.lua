local ADDON, ns = ...

-- Talent reminder: which talent the levelling build takes next.
-- While you have an unspent point (out of combat) a small note sits under the
-- tracker; with the talent window open it sits on top of that window and
-- always shows the next pick. /rb talents turns it on or off.

local T = {}
ns.Talents = T

-- Build plans per class come from TalentPlans.lua (Icy Veins leveling builds,
-- one per spec). The one you follow is worked out from the points you have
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
						tree[Norm(name)] = { name = name, rank = rank, maxRank = node.maxRanks, tab = treeID }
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
-- How well your spent points fit a plan: points the plan also takes, and
-- whether any point is outside it (a talent it never takes, or more ranks).
local function Fit(tree, plan)
	local want = {}
	for _, s in ipairs(plan.steps) do
		local t = Find(tree, s[1])
		if t then want[t] = math.max(want[t] or 0, s[2]) end
	end
	local score, off = 0, false
	for _, t in pairs(tree) do
		if t.rank > 0 then
			if not want[t] or t.rank > want[t] then off = true end
			score = score + math.min(t.rank, want[t] or 0)
		end
	end
	return score, off
end

-- The plan you're following: the best fit with nothing off-plan; on a tie
-- (nothing spent yet) your spec, else the class's default levelling spec.
-- Returns plan, offPlan (true when no plan fits all your points).
function T.Plan(tree)
	local _, class = UnitClass("player")
	local plans = ns.TalentPlans and ns.TalentPlans[class or ""]
	if not plans or #plans == 0 then return nil end
	local spec = Norm(ns.GetSpec())
	local default = ns.Priorities and ns.Priorities.DEFAULT_SPEC and ns.Priorities.DEFAULT_SPEC[class]
	local best, bestScore, bestOff, bestRank
	for _, plan in ipairs(plans) do
		local score, off = Fit(tree, plan)
		local rank = (Norm(plan.spec) == spec and 2) or (plan.spec == default and 1) or 0
		local better
		if not best then better = true
		elseif off ~= bestOff then better = not off
		elseif score ~= bestScore then better = score > bestScore
		else better = rank > bestRank end
		if better then best, bestScore, bestOff, bestRank = plan, score, off, rank end
	end
	return best, bestOff
end

function T.Next()
	local tree, apiUnspent = T.ReadTree()
	if not tree then return nil end
	local plan, offPlan = T.Plan(tree)
	if not plan then return nil end
	local source = "Icy Veins " .. plan.label .. " leveling build"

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
				unspent = Unspent(tree, apiUnspent), offPlan = offPlan, source = source, plan = plan.label,
			}
		end
		point = point + (target - from)
		prevTarget[name] = target
	end
	return nil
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
	note:SetScript("OnClick", function()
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
		GameTooltip:AddLine("Click to open your talents. /rb talents to turn this off.", 0.6, 0.8, 1, true)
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
	local what = string.format("|cffffd100%s|r %d/%d", n.name, n.rank, n.target)
	if n.unspent > 0 then return "Talent point: " .. what end
	if tf then return string.format("Next talent (level %d): %s", n.level, what) end
	return nil
end

function T.Update()
	if not ns.db then return end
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
		note:SetPoint("TOP", RotationBuilderHUD, "BOTTOM", 0, -2)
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
			f:HookScript("OnShow", T.Update)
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
