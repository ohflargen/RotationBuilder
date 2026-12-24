local ADDON, ns = ...

-- Rotation profiles: named spell sequences, stored per class.
--   db.profiles[CLASS][name] = { spells = {id, ...}, loop = bool, resetOnCombatEnd = bool }
--   db.active[charKey] = name of the profile the tracker follows

local P = {}
ns.Profiles = P

P.MAX_SPELLS = 12

local function ClassKey()
	local _, classFile = UnitClass("player")
	return classFile or "UNKNOWN"
end

local function Store()
	local class = ClassKey()
	ns.db.profiles[class] = ns.db.profiles[class] or {}
	return ns.db.profiles[class]
end

function P.List()
	local names = {}
	for name in pairs(Store()) do names[#names + 1] = name end
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end

function P.Get(name)
	return name and Store()[name]
end

function P.Create(name, spells)
	local store = Store()
	local base = (name and strtrim(name) ~= "") and strtrim(name) or "New rotation"
	local final, n = base, 2
	while store[final] do final = base .. " " .. n; n = n + 1 end
	store[final] = { spells = spells or {}, loop = true, resetOnCombatEnd = true, minLevel = UnitLevel("player") }
	return final
end

function P.Rename(old, new)
	new = strtrim(new or "")
	local store = Store()
	if new == "" or new == old or not store[old] then return old end
	if store[new] then return old end -- don't overwrite another profile
	store[new], store[old] = store[old], nil
	local key = ns.CharKey()
	if ns.db.active[key] == old then ns.db.active[key] = new end
	return new
end

function P.Delete(name)
	Store()[name] = nil
	local key = ns.CharKey()
	if ns.db.active[key] == name then ns.db.active[key] = nil end
end

-- Auto mode: follow the profile whose "from level" best fits the character.
function P.AutoEnabled()
	return ns.db.autoProfile[ns.CharKey()] and true or false
end

function P.SetAuto(on)
	ns.db.autoProfile[ns.CharKey()] = on and true or nil
	if ns.Tracker then ns.Tracker.Refresh() end
	if ns.UI and ns.UI.RefreshLabel then ns.UI.RefreshLabel() end
end

-- The profile with the highest minLevel that is <= level, skipping profiles
-- tied to a different talent spec. Spec-specific ones win ties.
-- True if the player knows the spell (any rank, talents included). If the
-- client can't tell us, assume yes so we never hide a profile by mistake.
local function Knows(id)
	if ns.IsItem(id) then return ns.ItemCount(id) > 0 end -- in bags or equipped
	if IsPlayerSpell then
		local ok, known = pcall(IsPlayerSpell, id)
		if ok and known then return true end
	end
	if IsSpellKnown then
		local ok, known = pcall(IsSpellKnown, id)
		if ok and known then return true end
	end
	if not IsPlayerSpell and not IsSpellKnown then return true end
	-- Higher ranks have different IDs: fall back to matching by name.
	if not ns.knownByName then -- cleared on SPELLS_CHANGED
		ns.knownByName = {}
		for _, known in ipairs(ns.ScanKnownSpells()) do
			ns.knownByName[ns.SpellName(known)] = true
		end
	end
	return ns.knownByName[ns.SpellName(id)] and true or false
end
P.Knows = Knows

-- Spells in the profile the player hasn't learned (e.g. a talent not taken).
-- Optional steps (prof.optional[id]) don't count: the tracker skips them
-- until they're learned, so they never hold back auto-switch.
function P.MissingSpells(prof)
	local out = {}
	local opt = prof.optional
	for _, id in ipairs(prof.spells or {}) do
		if not (opt and opt[id]) and not Knows(id) then out[#out + 1] = id end
	end
	return out
end

function P.ForLevel(level)
	local spec = ns.PlaySpec()
	-- Highest level wins, then spec-specific, then item versions (only usable
	-- while you carry the items), then alphabetical.
	-- A druid in Bear Form gets a Bear rotation (form = "bear") whenever one
	-- fits, even over a higher-level Cat one; else the usual pick.
	local function Pick(bearOnly)
		local best, bestKey
		for name, prof in pairs(Store()) do
			local m = prof.minLevel
			-- (an empty rotation, one you made and never filled in, is never picked)
			local usable = (prof.spec == nil or prof.spec == spec) and #(prof.spells or {}) > 0
				and #P.MissingSpells(prof) == 0 and ns.FormFits(prof.form)
				and (not bearOnly or prof.form == "bear")
			if m and m <= level and usable then
				local key = { m, prof.spec and 1 or 0, prof.items and 1 or 0 }
				local better = not bestKey
				if not better then
					for i = 1, 3 do
						if key[i] ~= bestKey[i] then better = key[i] > bestKey[i]; break end
						if i == 3 then better = name < best end
					end
				end
				if better then best, bestKey = name, key end
			end
		end
		return best
	end
	return (ns.InBearForm() and Pick(true)) or Pick(false)
end

function P.ActiveName()
	-- A head-to-head test (ABTest.lua) picks the rotation for each pull.
	local test = ns.AB and ns.AB.Current()
	if test then return test end
	if P.AutoEnabled() then
		local auto = P.ForLevel(UnitLevel("player"))
		if auto then return auto end
	end
	local name = ns.db.active[ns.CharKey()]
	if name and Store()[name] then return name end
end

function P.Active()
	local name = P.ActiveName()
	return name and Store()[name], name
end

function P.SetActive(name)
	ns.db.active[ns.CharKey()] = (name and Store()[name]) and name or nil
	if ns.Tracker then ns.Tracker.Refresh() end
	if ns.UI and ns.UI.RefreshLabel then ns.UI.RefreshLabel() end -- (pulls are saved under it)
end

---------------------------------------------------------------------------
-- New spells learned while levelling
---------------------------------------------------------------------------

-- Called with the spell lists before and after a level-up / spellbook change.
function P.NoteNewSpells(before, after)
	if not before or #before == 0 then return end
	local had = {}
	for _, id in ipairs(before) do had[id] = true end
	local key = ns.CharKey()
	ns.db.newSpells[key] = ns.db.newSpells[key] or {}
	local found = {}
	for _, id in ipairs(after) do
		if not had[id] and not ns.db.newSpells[key][id] then
			ns.db.newSpells[key][id] = true
			found[#found + 1] = ns.SpellName(id)
		end
	end
	if #found > 0 then
		ns.Print("New spell(s) to try in your rotation: |cffffd100" .. table.concat(found, ", ")
			.. "|r. They're marked NEW in /rb > Profiles.")
		if ns.ProfilesUI and ns.ProfilesUI.Refresh then ns.ProfilesUI.Refresh() end
	end
end

function P.IsNewSpell(id)
	local t = ns.db.newSpells[ns.CharKey()]
	return t and t[id] or false
end

-- A spell stops being "new" once it's in any profile.
function P.ClearNewSpell(id)
	local t = ns.db.newSpells[ns.CharKey()]
	if t then t[id] = nil end
end

-- Notify the tracker after editing the active profile's contents.
function P.Changed(name)
	if name and name == P.ActiveName() and ns.Tracker then ns.Tracker.Refresh() end
end

---------------------------------------------------------------------------
-- Spell helpers shared by the tracker and editor
---------------------------------------------------------------------------

-- Rotation steps are spell IDs; a negative number is an item (-itemID), e.g.
-- a grenade or an on-use trinket.
function ns.IsItem(id) return type(id) == "number" and id < 0 end

-- The spell an item casts when used (name, id), or nil.
function ns.ItemUseSpell(id)
	local item = -id
	local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	if not fn then return end
	local ok, name, sid = pcall(fn, item)
	if ok and ns.Readable(name) then return name, ns.Readable(sid) and sid or nil end
end

function ns.ItemCount(id)
	local item = -id
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	local n = 0
	if fn then
		local ok, c = pcall(fn, item)
		if ok and type(c) == "number" then n = c end
	end
	local eq = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
	if n == 0 and eq then
		local ok, e = pcall(eq, item)
		if ok and e then n = 1 end
	end
	return n
end

-- Tooltip for a step (spell or item).
-- Rotations store rank 1; show the rank you actually have (the one in your
-- spellbook with the same name), falling back to the stored ID.
local function KnownRank(id)
	if not ns.knownIdByName then -- cleared on SPELLS_CHANGED
		ns.knownIdByName = {}
		for _, known in ipairs(ns.ScanKnownSpells()) do
			local name = ns.SpellName(known)
			local prev = ns.knownIdByName[name]
			-- several ranks listed: the later-learned one has the higher ID
			if not prev or known > prev then ns.knownIdByName[name] = known end
		end
	end
	return ns.knownIdByName[ns.SpellName(id)] or id
end
ns.KnownRank = KnownRank

function ns.SetStepTooltip(tt, id)
	if ns.IsItem(id) then
		tt:SetItemByID(-id)
	else
		tt:SetSpellByID(KnownRank(id))
	end
end

function ns.SpellIcon(id)
	local tex
	if ns.IsItem(id) then
		if C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(-id) end
		if not tex and GetItemIcon then tex = GetItemIcon(-id) end
		return tex or 134400
	end
	if C_Spell and C_Spell.GetSpellTexture then
		tex = C_Spell.GetSpellTexture(id)
	elseif GetSpellTexture then
		tex = GetSpellTexture(id)
	end
	return tex or 134400 -- question mark icon
end

-- True if a cast of `cast` should count as pressing `want`.
-- Matches exact ID, talent/form overrides, and other ranks of the same spell.
function ns.SameSpell(want, cast)
	if want == cast then return true end
	if ns.IsItem(want) then
		-- Using the item casts its use spell.
		if ns.IsItem(cast) then return false end
		local name, sid = ns.ItemUseSpell(want)
		if not name then return false end
		return cast == sid or ns.SpellName(cast) == name
	end
	if ns.IsItem(cast) then return false end
	if C_Spell and C_Spell.GetOverrideSpell then
		local ok, o = pcall(C_Spell.GetOverrideSpell, want)
		if ok and o == cast then return true end
	end
	local a, b = ns.SpellName(want), ns.SpellName(cast)
	return a ~= nil and a == b and not a:find("^spell:")
end
