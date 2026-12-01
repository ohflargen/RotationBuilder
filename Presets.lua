local ADDON, ns = ...

-- Suggested rotations, one per level bracket. Auto-switch picks the right one
-- as you level (and, for spec-specific ones, by talent spec).
--
-- Built from the Icy Veins "WoW Forever" Arms/Fury/Protection priority lists
-- (as shipped in ClassCodex), scaled down to the spells a warrior has at each
-- level.
--
-- Spell IDs are rank 1; the tracker matches any rank by name, so higher ranks
-- count too. `loopFrom` marks where the repeating part starts: steps before it
-- are the opener, played once per fight.
--
-- The tracker skips a step the game won't allow right now (Revenge/Overpower
-- without their proc, Execute above 20%, Charge in combat or in the wrong
-- stance, Shield Block without a shield) and Battle Shout while you have it,
-- so those can sit in the sequence without stalling it. It waits on a step
-- that only lacks Rage. That's also why no opener starts with Battle Shout:
-- you have no Rage at the pull, so Charge or Bloodrage come first.
--
-- `old` lists earlier versions of a rotation's spells: an installed copy that
-- still matches one is updated to the new spells (an edited copy is left alone).

local P = {}
ns.Presets = P

local BATTLE_SHOUT, CHARGE, BLOODRAGE, REND = 6673, 100, 2687, 772
local HEROIC_STRIKE, SLAM, MORTAL_STRIKE = 78, 1464, 12294
local WHIRLWIND, BLOODTHIRST = 1680, 23881
local OVERPOWER, EXECUTE = 7384, 5308
local SUNDER, REVENGE, SHIELD_BLOCK = 7386, 6572, 2565
local CONCUSSION_BLOW, SHIELD_SLAM = 12809, 23922

P.WARRIOR = {
	{
		name = "Basics", minLevel = 1,
		spells = { HEROIC_STRIKE, BATTLE_SHOUT }, loopFrom = 1,
		old = { { BATTLE_SHOUT, HEROIC_STRIKE } },
		notes = "Heroic Strike whenever you have the Rage. Battle Shout once you have spare Rage; the tracker skips it while it's up.",
	},
	{
		name = "Charge & Rend", minLevel = 4,
		spells = { CHARGE, REND, BATTLE_SHOUT, HEROIC_STRIKE }, loopFrom = 2,
		old = { { BATTLE_SHOUT, CHARGE, REND, HEROIC_STRIKE } },
		notes = "Charge in for free Rage, Rend (skipped while it bleeds), Battle Shout if it's down, then spend spare Rage on Heroic Strike.",
	},
	{
		name = "Charge, Bloodrage, Rend", minLevel = 10,
		spells = { CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, HEROIC_STRIKE }, loopFrom = 3,
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, HEROIC_STRIKE } },
		notes = "Charge, then Bloodrage for extra Rage. Overpower (12+) and Execute (24+) show up only when the game allows them (after a dodge / under 20% health).",
	},
	{
		name = "Arms: Slam", minLevel = 30, spec = "Arms",
		spells = { CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, SLAM, HEROIC_STRIKE }, loopFrom = 3,
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, SLAM, HEROIC_STRIKE } },
		notes = "Slam is your main filler now. Execute below 20% health and Overpower after a dodge; the tracker shows them only when they're usable.",
	},
	{
		name = "Arms: Mortal Strike", minLevel = 40, spec = "Arms",
		spells = { CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, MORTAL_STRIKE, SLAM, SLAM }, loopFrom = 3,
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, MORTAL_STRIKE, SLAM, SLAM } },
		notes = "Mortal Strike is an Arms talent. Mortal Strike on cooldown, Slam between. Execute below 20%, Overpower on procs. Sweeping Strikes for packs.",
	},
	{
		name = "Fury: Whirlwind", minLevel = 36, spec = "Fury",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, EXECUTE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE }, loopFrom = 3,
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE } },
		notes = "Whirlwind on cooldown, Heroic Strike with spare Rage. Execute below 20% health.",
	},
	{
		name = "Fury: Bloodthirst", minLevel = 40, spec = "Fury",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, EXECUTE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE }, loopFrom = 3,
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE } },
		notes = "Bloodthirst is a Fury talent. Whirlwind and Bloodthirst on cooldown; Heroic Strike only above ~65 Rage. Execute below 20% health.",
	},

	-- Protection (Icy Veins priority: Shield Block, Shield Slam, Revenge,
	-- Thunder Clap, Rend, Sunder Armor, Heroic Strike with spare Rage).
	-- Charge only works in Battle Stance out of combat; in Defensive Stance
	-- the tracker skips it and you open with Bloodrage.
	{
		name = "Prot: Revenge", minLevel = 14, spec = "Protection",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 4,
		notes = "Defensive Stance. Revenge whenever it lights up after a block, dodge or parry (it's skipped otherwise), Rend while it's off, Sunder Armor, Heroic Strike with spare Rage. Demoralizing Shout on hard-hitting mobs.",
	},
	{
		name = "Prot: Shield Block", minLevel = 16, spec = "Protection",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 4,
		notes = "Defensive Stance with a shield. Shield Block makes you block, which lights up Revenge: block, Revenge, Rend, Sunder, then Heroic Strike with spare Rage. Thunder Clap for packs, Demoralizing Shout on hard hitters.",
	},
	{
		name = "Prot: Concussion Blow", minLevel = 30, spec = "Protection",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, CONCUSSION_BLOW, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 4,
		notes = "Concussion Blow is a Protection talent. Shield Block, Revenge, Concussion Blow on cooldown, Rend, Sunder, Heroic Strike with spare Rage.",
	},
	{
		name = "Prot: Shield Slam", minLevel = 40, spec = "Protection",
		spells = { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, SHIELD_SLAM, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 4,
		notes = "Shield Slam is a Protection talent: save Rage for it. Shield Block, Shield Slam, Revenge, Rend, Sunder Armor, Heroic Strike only with extra Rage. Thunder Clap for packs.",
	},
}

-- Warlock: built from the Icy Veins "WoW Forever" Affliction/Demonology/
-- Destruction priorities. On this client curses are "Banes" and several
-- talents are custom (Wrack, Conflagrate at row 4, Incinerate at row 7).
-- Levelling logic: DoTs are the most mana-efficient damage, the wand is free,
-- so DoT up and wand down = the least resting between pulls.
local SHADOW_BOLT, IMMOLATE, CORRUPTION, AGONY = 686, 348, 172, 980
local SHOOT, SIPHON_LIFE, WRACK = 5019, 18265, 1316697
local CONFLAGRATE, INCINERATE = 1293817, 412758

P.WARLOCK = {
	{
		name = "Bolt & Burn", minLevel = 1,
		spells = { IMMOLATE, SHADOW_BOLT }, loopFrom = 1,
		notes = "Immolate, then Shadow Bolt while it burns. The tracker brings Immolate back as soon as it wears off. Keep your Imp out.",
	},
	{
		name = "Corruption & Bolt", minLevel = 4,
		spells = { CORRUPTION, IMMOLATE, SHADOW_BOLT }, loopFrom = 1,
		notes = "Corruption and Immolate tick while you Shadow Bolt; each comes back when it wears off. Life Tap (6+) instead of drinking when your health is high.",
	},
	{
		name = "DoTs & Wand", minLevel = 8,
		spells = { AGONY, CORRUPTION, SHOOT }, loopFrom = 1,
		notes = "Agony + Corruption, then wand (free) until one wears off. Life Tap for mana, Drain Life (14+) to heal, Drain Soul (10+) as it dies for a shard.",
	},
	{
		name = "Demonology: DoTs & Bolt", minLevel = 20, spec = "Demonology",
		spells = { AGONY, CORRUPTION, IMMOLATE, SHADOW_BOLT }, loopFrom = 1,
		notes = "All DoTs, then Shadow Bolt. Your demon does a big share of the work; keep it on the target.",
	},
	{
		name = "Destruction: Conflagrate", minLevel = 24, spec = "Destruction",
		spells = { AGONY, CORRUPTION, IMMOLATE, CONFLAGRATE, SHADOW_BOLT, SHADOW_BOLT }, loopFrom = 1,
		notes = "Conflagrate is a Destruction talent. It needs Immolate on the target, so each cycle re-applies Immolate first. Shadowburn to finish.",
	},
	{
		name = "Affliction: Siphon Life", minLevel = 30, spec = "Affliction",
		spells = { AGONY, CORRUPTION, SIPHON_LIFE, SHOOT }, loopFrom = 1,
		notes = "Siphon Life is an Affliction talent (row 5, about level 30), not a trainer spell. Three DoTs, then wand. Cast Shadow Bolt when Nightfall makes it instant (the tracker won't wait for it).",
	},
	{
		name = "Affliction: Wrack", minLevel = 40, spec = "Affliction",
		spells = { AGONY, CORRUPTION, SIPHON_LIFE, WRACK }, loopFrom = 1,
		notes = "Wrack is an Affliction talent (row 7, about level 40). DoTs, then channel Wrack. Break it for instant Nightfall Shadow Bolts and to refresh DoTs on long fights.",
	},
	{
		name = "Destruction: Incinerate", minLevel = 40, spec = "Destruction",
		spells = { AGONY, CORRUPTION, IMMOLATE, CONFLAGRATE, INCINERATE, INCINERATE }, loopFrom = 1,
		notes = "Incinerate is a Destruction talent (row 7). Immolate, Conflagrate, then Incinerate as filler. Shadowburn when the Shadow and Flame buff is about to drop.",
	},
}

local function ClassKey()
	local _, classFile = UnitClass("player")
	return classFile
end

-- Bring already-added suggested rotations up to date (notes, loop start),
-- but only if you haven't changed their spells.
function P.Upgrade()
	local list = P[ClassKey() or ""]
	if not list then return 0 end
	local n = 0
	-- The spells as installed (IDs this client doesn't know are dropped).
	local function Installed(spells)
		local out = {}
		for _, id in ipairs(spells) do
			if not ns.SpellName(id):find("^spell:") then out[#out + 1] = id end
		end
		return out
	end
	local function Matches(prof, spells)
		if #spells ~= #prof.spells then return false end
		for i = 1, #spells do
			if spells[i] ~= prof.spells[i] then return false end
		end
		return true
	end
	for _, def in ipairs(list) do
		local prof = ns.Profiles.Get(def.name)
		if prof and prof.preset then
			local expect = Installed(def.spells)
			local same = Matches(prof, expect)
			if not same then
				-- An older version you haven't edited: bring it up to date.
				for _, old in ipairs(def.old or {}) do
					if Matches(prof, Installed(old)) then
						wipe(prof.spells)
						for _, id in ipairs(expect) do prof.spells[#prof.spells + 1] = id end
						prof.notes = def.notes
						prof.loopFrom = math.min(def.loopFrom or 1, math.max(#prof.spells, 1))
						n = n + 1
						break
					end
				end
			elseif prof.notes ~= def.notes or prof.loopFrom ~= def.loopFrom then
				prof.notes = def.notes
				prof.loopFrom = math.min(def.loopFrom or 1, math.max(#prof.spells, 1))
				n = n + 1
			end
		end
	end
	return n
end

function P.Available()
	local list = P[ClassKey() or ""]
	return list ~= nil and #list > 0
end

-- Add the class's suggested profiles. Existing profiles with the same name are
-- left alone. Returns added, skipped (existing), missing (unknown spell names).
function P.Install()
	local list = P[ClassKey() or ""]
	if not list then return 0, 0, {} end
	local added, skipped, missing, seen = 0, 0, {}, {}
	for _, def in ipairs(list) do
		local existing = ns.Profiles.Get(def.name)
		if existing then
			if existing.preset then existing.notes = def.notes end -- keep tips current
			skipped = skipped + 1
		else
			local spells = {}
			for _, id in ipairs(def.spells) do
				if ns.SpellName(id):find("^spell:") then
					if not seen[id] then -- this client doesn't know the ID
						seen[id] = true
						missing[#missing + 1] = id
					end
				else
					spells[#spells + 1] = id
				end
			end
			local name = ns.Profiles.Create(def.name, spells)
			local prof = ns.Profiles.Get(name)
			prof.minLevel = def.minLevel
			prof.spec = def.spec
			prof.notes = def.notes
			prof.loopFrom = math.min(def.loopFrom or 1, math.max(#spells, 1))
			prof.preset = true
			added = added + 1
		end
	end
	return added, skipped, missing
end

---------------------------------------------------------------------------
-- Item versions: the same rotation with combat items in the opener.
-- Items have long cooldowns (grenades 1 min, trinkets 2-3 min), so they go
-- once per fight, before the spells. Steps are stored as -itemID.
---------------------------------------------------------------------------

local EXPLOSIVE_NAMES = { "grenade", "bomb", "dynamite", "sapper" }

local function ItemInfo(item)
	local name, ilvl, reqLevel
	if C_Item and C_Item.GetItemInfo then
		local n, _, _, l, r = C_Item.GetItemInfo(item)
		name, ilvl, reqLevel = n, l, r
	end
	if not name and GetItemInfo then
		local n, _, _, l, r = GetItemInfo(item)
		name, ilvl, reqLevel = n, l, r
	end
	return name, ilvl or 0, reqLevel or 0
end

local function IsExplosive(item)
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if fn then
		local ok, _, _, _, _, _, classID, subClassID = pcall(fn, item)
		if ok and classID == 7 and subClassID == 2 then return true end -- Trade Goods: Explosives
	end
	local name = (ItemInfo(item) or ""):lower()
	for _, word in ipairs(EXPLOSIVE_NAMES) do
		if name:find(word, 1, true) then return true end
	end
	return false
end

local function BagItems()
	local out, seen = {}, {}
	local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	local itemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
	if not (numSlots and itemID) then return out end
	for bag = 0, 4 do
		for slot = 1, (numSlots(bag) or 0) do
			local id = itemID(bag, slot)
			if id and not seen[id] then
				seen[id] = true
				out[#out + 1] = id
			end
		end
	end
	return out
end

-- Usable combat items: explosives in your bags (best first) and equipped
-- on-use trinkets. Returns { explosives = {...}, trinkets = {...} } of item IDs.
function P.CombatItems()
	local level = UnitLevel("player")
	local explosives, trinkets = {}, {}
	for _, item in ipairs(BagItems()) do
		if ns.ItemUseSpell(-item) and IsExplosive(item) then
			local _, _, req = ItemInfo(item)
			if req <= level then explosives[#explosives + 1] = item end
		end
	end
	table.sort(explosives, function(a, b)
		local _, la = ItemInfo(a)
		local _, lb = ItemInfo(b)
		if la ~= lb then return la > lb end
		return a > b
	end)
	if GetInventoryItemID then
		for _, slot in ipairs({ 13, 14 }) do
			local item = GetInventoryItemID("player", slot)
			if item and ns.ItemUseSpell(-item) then trinkets[#trinkets + 1] = item end
		end
	end
	return { explosives = explosives, trinkets = trinkets }
end

-- Make (or update) "<name> + items": on-use trinkets, then your best
-- explosive, then the original rotation. Returns the new name and the items
-- used, or nil and a reason.
function P.MakeItemVersion(baseName)
	local base = ns.Profiles.Get(baseName)
	if not base then return nil, "Pick a rotation first." end
	if base.items then return nil, "That's already an item version; pick the plain rotation." end
	local found = P.CombatItems()
	local items = {}
	for _, t in ipairs(found.trinkets) do items[#items + 1] = t end
	if found.explosives[1] then items[#items + 1] = found.explosives[1] end
	if #items == 0 then
		return nil, "No combat items found: carry a grenade, bomb or dynamite, or equip a trinket with a Use: effect."
	end

	local spells = {}
	for _, item in ipairs(items) do spells[#spells + 1] = -item end
	for _, id in ipairs(base.spells) do
		if #spells >= ns.Profiles.MAX_SPELLS then break end
		spells[#spells + 1] = id
	end

	local name = baseName .. " + items"
	local prof = ns.Profiles.Get(name)
	if prof then
		wipe(prof.spells)
		for _, id in ipairs(spells) do prof.spells[#prof.spells + 1] = id end
	else
		name = ns.Profiles.Create(name, spells)
		prof = ns.Profiles.Get(name)
	end
	local names = {}
	for _, item in ipairs(items) do names[#names + 1] = ns.SpellName(-item) end
	prof.items = true
	prof.minLevel, prof.spec = base.minLevel, base.spec
	prof.loop, prof.resetOnCombatEnd = base.loop, base.resetOnCombatEnd
	prof.loopFrom = math.min((base.loopFrom or 1) + #items, #prof.spells)
	prof.notes = "Opens with " .. table.concat(names, ", ") .. " (long cooldowns, so once per fight), then "
		.. baseName .. ". " .. (base.notes or "")
		.. " Auto-switch uses this version while you carry the items and falls back to the plain one when you run out."
	ns.Profiles.Changed(name)
	return name, names
end
