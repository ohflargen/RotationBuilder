local ADDON, ns = ...

-- /rb dump: write this character's talents and spells, with their tooltip
-- text, to RotationBuilderDump (its own SavedVariables file, so the main
-- settings stay small). Read outside the game to review talent builds and
-- rotations against what Forever's spells actually do.
--
-- Spell text can arrive late (the client loads it on demand), so the dump
-- asks for it, then fills the gaps twice more before it reports.

local D = {}
ns.Dump = D

local function Str(v)
	if v ~= nil and ns.Readable(v) and type(v) == "string" and v ~= "" then return v end
end

local function Desc(id)
	if not (id and C_Spell and C_Spell.GetSpellDescription) then return nil end
	local ok, s = pcall(C_Spell.GetSpellDescription, id)
	return ok and Str(s) or nil
end

local function Request(id)
	if id and C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, id) end
end

-- The tooltip's lines for a talent entry at a rank ("Rank 2/5", the text,
-- "Next rank: ..."), when this client offers C_TooltipInfo.GetTraitEntry.
local function TraitLines(entryID, rank)
	if not (entryID and C_TooltipInfo and C_TooltipInfo.GetTraitEntry) then return nil end
	local ok, info = pcall(C_TooltipInfo.GetTraitEntry, entryID, rank)
	if not ok or type(info) ~= "table" or type(info.lines) ~= "table" then return nil end
	local out = {}
	for _, l in ipairs(info.lines) do
		local left, right = Str(l.leftText), Str(l.rightText)
		if left or right then out[#out + 1] = (left or "") .. (right and ("  |  " .. right) or "") end
	end
	return #out > 0 and out or nil
end

-- Every talent of every tree, taken or not, with its place on the tree.
local function Talents()
	local list = {}
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
		return list, "no C_Traits"
	end
	local ok, err = pcall(function()
		local configID = C_ClassTalents.GetActiveConfigID()
		if not configID then return end
		local cfg = C_Traits.GetConfigInfo(configID)
		for _, treeID in ipairs(cfg and cfg.treeIDs or {}) do
			for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
				local node = C_Traits.GetNodeInfo(configID, nodeID)
				if node and node.ID and node.ID ~= 0 and node.isVisible ~= false then
					for _, entryID in ipairs(node.entryIDs or {}) do
						local entry = C_Traits.GetEntryInfo(configID, entryID)
						local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
						local spellID = def and (def.spellID or def.overriddenSpellID)
						local name = def and (Str(def.overrideName) or (spellID and ns.SpellName(spellID)))
						if name then
							Request(spellID)
							local t = {
								name = name, spellID = spellID, tree = treeID, node = node.ID, entry = entryID,
								posX = node.posX, posY = node.posY,
								rank = node.ranksPurchased or node.activeRank or node.currentRank,
								maxRank = node.maxRanks, choice = #(node.entryIDs or {}) > 1 or nil,
							}
							list[#list + 1] = t
						end
					end
				end
			end
		end
	end)
	return list, (not ok) and tostring(err) or nil
end

-- Spell IDs a table of this class mentions (id = n, or id = { n, ... }).
local function CollectIds(tbl, into, seen)
	if type(tbl) ~= "table" then return end
	seen = seen or {}
	if seen[tbl] then return end
	seen[tbl] = true
	for k, v in pairs(tbl) do
		if k == "id" and type(v) == "number" then into[v] = true
		elseif k == "id" and type(v) == "table" then
			for _, x in ipairs(v) do if type(x) == "number" then into[x] = true end end
		elseif type(v) == "table" then CollectIds(v, into, seen) end
	end
end

-- The spellbook (active and passive) plus every spell RotationBuilder
-- uses for this class, learned or not.
local function SpellIds(class)
	local ids, known = {}, {}
	pcall(function()
		local bank = Enum.SpellBookSpellBank.Player
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			if info then
				for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
					if item and item.spellID then
						ids[item.spellID] = true
						known[item.spellID] = { passive = item.isPassive and true or nil, tab = Str(info.name) }
					end
				end
			end
		end
	end)
	local P = ns.Priorities or {}
	CollectIds(P[class], ids)
	CollectIds(P.COMBAT_CDS and P.COMBAT_CDS[class], ids)
	CollectIds(P.COMBAT_CDS and P.COMBAT_CDS.ALL, ids)
	for _, mod in ipairs({ ns.Watch and ns.Watch.LIST, ns.Alerts and ns.Alerts.STOPS }) do
		if type(mod) == "table" then CollectIds(mod[class], ids) end
	end
	if ns.Alerts and type(ns.Alerts.STOPS) == "table" then
		for _, id in ipairs(ns.Alerts.STOPS[class] or {}) do ids[id] = true end
	end
	return ids, known
end

local pending -- the dump being filled in

local function Fill(rec)
	local missing, names = 0, {}
	for _, t in ipairs(rec.talents) do
		if not t.lines then
			t.lines = TraitLines(t.entry, math.max(t.rank or 0, 1))
			if t.lines and (t.maxRank or 1) > 1 and (t.rank or 0) >= 1 and (t.rank or 0) < t.maxRank then
				t.nextLines = TraitLines(t.entry, t.rank + 1)
			end
		end
		t.desc = t.desc or Desc(t.spellID)
		if not (t.desc or t.lines) then missing = missing + 1; names[#names + 1] = t.name .. " (talent)" end
	end
	for id, s in pairs(rec.spells) do
		local n = ns.SpellName(id)
		s.name = s.name or ((Str(n) and not n:find("^spell:")) and n or nil)
		s.desc = s.desc or Desc(id)
		if not s.desc then
			missing = missing + 1
			names[#names + 1] = (s.name or "unknown spell") .. " " .. id .. (s.known and "" or ", not learned")
		end
	end
	table.sort(names)
	rec.missing, rec.missingNames = missing, names
	return missing
end

-- Lines for the main window.
function D.Report(rec)
	rec = rec or pending
	if not rec then return { "No dump yet: /rb dump (out of combat)." } end
	local nt, nspell, taken = #rec.talents, 0, 0
	for _ in pairs(rec.spells) do nspell = nspell + 1 end
	for _, t in ipairs(rec.talents) do if (t.rank or 0) > 0 then taken = taken + 1 end end
	local lines = {
		"|cffffd100Talent and spell dump: " .. rec.name .. "|r",
		string.format("%s level %d, playing %s.", rec.classLabel or rec.class, rec.level, rec.spec or "?"),
		string.format("%d talents (%d taken), %d spells.", nt, taken, nspell),
	}
	if rec.missing and rec.missing > 0 then
		-- (some never get text: spell IDs this client doesn't have, or a rank it skips)
		lines[#lines + 1] = string.format("|cffff8040%d without text|r%s:", rec.missing,
			rec.filled and "" or " (still loading, the list updates in a few seconds)")
		local names = rec.missingNames or {}
		for i = 1, math.min(#names, 12) do lines[#lines + 1] = "    " .. names[i] end
		if #names > 12 then lines[#lines + 1] = string.format("    ... and %d more (all in the dump)", #names - 12) end
	end
	if rec.talentError then lines[#lines + 1] = "|cffff8040Talents:|r " .. rec.talentError end
	if nt == 0 then lines[#lines + 1] = "|cffff8040No talents read.|r Open the talent window once (N), then /rb dump again." end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "|cff40c040Saved when you /reload or log out.|r Then tell Claude Code which character you dumped."
	return lines
end

function D.Run()
	if InCombatLockdown() then ns.Print("Dump: out of combat, please (tooltips are hidden in combat).") return end
	local _, class = UnitClass("player")
	local classLabel = UnitClass("player")
	local key = ns.CharKey()
	RotationBuilderDump = RotationBuilderDump or {}
	local talents, err = Talents()
	local ids, known = SpellIds(class)
	local spells = {}
	for id in pairs(ids) do
		Request(id)
		spells[id] = { known = known[id] and true or nil, passive = known[id] and known[id].passive, tab = known[id] and known[id].tab }
	end
	local rec = {
		name = key, class = class, classLabel = classLabel, level = UnitLevel("player"),
		spec = ns.PlaySpec and (ns.PlaySpec()) or nil, version = ns.VERSION,
		at = date and date("%Y-%m-%d %H:%M") or nil, talentError = err,
		talents = talents, spells = spells,
	}
	RotationBuilderDump[key] = rec
	pending = rec
	Fill(rec)
	local function Show() if ns.UI and ns.UI.Show then ns.UI.Show(function() return D.Report(rec) end, 3) end end
	Show()
	-- the client loads missing spell text on request: fill the gaps twice more
	if C_Timer and C_Timer.After then
		C_Timer.After(1.5, function() Fill(rec); Show() end)
		C_Timer.After(4, function() Fill(rec); rec.filled = true; Show() end)
	else
		rec.filled = true
	end
end
