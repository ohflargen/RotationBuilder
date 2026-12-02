local ADDON, ns = ...

-- Talent reminder: which talent the levelling build takes next.
-- While you have an unspent point (out of combat) a small note sits under the
-- tracker; with the talent window open it sits on top of that window and
-- always shows the next pick. /rb talents turns it on or off.

local T = {}
ns.Talents = T

-- Build plans, per class. Each step is { talent, rank reached }, in the order
-- the guide spends them; one point per level from level 10.
T.PLANS = {
	-- Icy Veins "WoW Forever" Affliction Warlock leveling build (40/11/0).
	WARLOCK = {
		source = "Icy Veins Affliction leveling build",
		steps = {
			{ "Suppression", 4 },
			{ "Improved Corruption", 5 },
			{ "Grim Reach", 1 },
			{ "Improved Bane of Agony", 2 },
			{ "Pandemic", 3 },
			{ "Nightfall", 2 },
			{ "Malevolence", 3 },
			{ "Siphon Life", 1 },
			{ "Demonic Embrace", 5 },
			{ "Demonic Aegis", 2 },
			{ "Fel Vitality", 3 },
			{ "Demonic Sacrifice", 1 },
			{ "Malevolence", 5 },
			{ "Improved Life Tap", 1 },
			-- The guide's level 60 tree has Grim Reach 2/2. Shadow Mastery needs
			-- 25 Affliction points, so this point has to come before it.
			{ "Grim Reach", 2 },
			{ "Shadow Mastery", 5 },
			{ "Wrack", 1 },
			{ "Improved Life Tap", 2 },
			{ "Soul Siphon", 3 },
			{ "Improved Drains", 3 },
			{ "Fel Concentration", 2 },
		},
	},
}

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

-- { normName = { name, rank, maxRank, tab } } for every talent, or nil when
-- this client won't tell us.
function T.ReadTree()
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

local function Unspent(tree)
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
function T.Next()
	local _, class = UnitClass("player")
	local plan = T.PLANS[class or ""]
	if not plan then return nil end
	local tree = T.ReadTree()
	if not tree then return nil end

	-- Points in talents the plan never takes = you're on another build.
	local inPlan = {}
	for _, s in ipairs(plan.steps) do
		local t = Find(tree, s[1])
		if t then inPlan[t] = true end
	end
	local offPlan = false
	for _, t in pairs(tree) do
		if t.rank > 0 and not inPlan[t] then offPlan = true end
	end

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
				unspent = Unspent(tree), offPlan = offPlan, source = plan.source,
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
local function TalentFrame()
	local f = _G.PlayerTalentFrame or _G.TalentFrame
	return (f and f.IsShown and f:IsShown()) and f or nil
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
	for _, name in ipairs({ "PlayerTalentFrame", "TalentFrame" }) do
		local f = _G[name]
		if f and f.HookScript and not hooked[f] then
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
		if name == "Blizzard_TalentUI" then HookTalentFrame() end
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
