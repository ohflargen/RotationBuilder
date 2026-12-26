local ADDON, ns = ...

-- Long buffs you keep up between fights (Blessings, Auras, Fortitude, Arcane
-- Intellect, armors, aspects). They last 10 minutes to an hour, or until you
-- turn them off, so they aren't rotation steps: the tracker shows them in a
-- small "watch" row above the rotation instead, bright with a ring when one
-- is missing or about to run out, dimmed while it's up.
--
-- Each entry is a group of spells (rank 1 IDs, matched by name so every rank
-- counts) where having any one of them up is enough: a paladin has one
-- Blessing and one Aura of their own on at a time. The icon shows the one
-- that's up, else the first one you know.
--
-- Any spell listed here is also left out of rotations (step-by-step and
-- dynamic), including rotations you made yourself.

local W = {}
ns.Watch = W

local LOW = 60 -- seconds left that count as "about to run out"
W.LOW = LOW

W.LIST = {
	PALADIN = {
		{ ids = { 19740, 19742, 20217, 1038, 19977, 20911, 25782, 25894, 25898, 25895 },
			note = "Keep a Blessing on yourself: Might for damage, Wisdom if you keep running out of Mana. You can only have one of your own Blessings on a target." },
		{ ids = { 465, 7294, 19746, 20218, 19876, 19888, 19891 },
			note = "Keep an Aura on: Devotion while levelling, Retribution once you have it. Auras last until you change them." },
		{ ids = { 25780 }, spec = "Protection",
			note = "Righteous Fury: on while you tank, for the extra threat." },
		-- (`avoid`: shown only while it's up, and only in a group)
		{ ids = { 25780 }, spec = "Retribution", avoid = true,
			note = "Righteous Fury is on but you're not tanking: in a group it pulls mobs off your tank. Right-click the buff to cancel it." },
	},
	PRIEST = {
		{ ids = { 1243, 21562 }, note = "Power Word: Fortitude." },
		{ ids = { 588 }, note = "Inner Fire." },
		{ ids = { 14752, 27681 }, note = "Divine Spirit." },
	},
	MAGE = {
		{ ids = { 1459, 23028 }, note = "Arcane Intellect." },
		{ ids = { 6117, 7302, 168 }, note = "Keep an Armor up (Mage, Ice or Frost Armor)." },
	},
	DRUID = {
		{ ids = { 1126, 21849 }, note = "Mark of the Wild." },
		{ ids = { 467 }, note = "Thorns." },
	},
	WARLOCK = {
		{ ids = { 706, 687 }, note = "Demon Armor (Demon Skin before you have it)." },
	},
	HUNTER = {
		{ ids = { 13165, 13163 }, note = "Aspect of the Hawk (or the Monkey before you have Hawk). Swap back after using Cheetah." },
		{ ids = { 19506 }, note = "Trueshot Aura." },
	},
	SHAMAN = {
		{ ids = { 324 }, note = "Lightning Shield: recast when its charges are used up." },
		-- (`weapon`: a weapon imbue, read from your main hand, not your buffs)
		-- (Frostbrand last: shown while it's on, never the one suggested)
		{ ids = { 8232, 8024, 8017, 8033 }, weapon = true,
			note = "Keep a weapon imbue on: Rockbiter early, Flametongue from 10, Windfury from 30 (Enhancement). Frostbrand when you want the slow (runners, kiting, PvP). It lasts an hour." },
	},
}

local function Class()
	local _, c = UnitClass("player")
	return c
end

local function Readable(v) return v ~= nil and ns.Readable(v) end

-- Every watched spell name for your class -> true. Used to keep them out of
-- rotations. (Rebuilt if the class changes, which only happens in the tests.)
local watchedNames, watchedFor
function W.IsWatched(id)
	if not id or ns.IsItem(id) then return false end
	local class = Class()
	if watchedFor ~= class then
		watchedNames, watchedFor = {}, class
		for _, e in ipairs(W.LIST[class or ""] or {}) do
			for _, sid in ipairs(e.ids) do
				local n = ns.SpellName(sid)
				if not n:find("^spell:") then watchedNames[n] = true end
			end
		end
	end
	return watchedNames[ns.SpellName(id)] or false
end

-- The groups to show: ones you know a spell from, for your spec.
function W.Entries()
	local out, spec = {}, ns.PlaySpec()
	for _, e in ipairs(W.LIST[Class() or ""] or {}) do
		if not e.spec or e.spec == spec then
			local first
			for _, sid in ipairs(e.ids) do
				if ns.Profiles.Knows(sid) then first = sid; break end
			end
			if first then out[#out + 1] = { entry = e, id = first } end
		end
	end
	-- the supplies check (Supplies.lua): one icon per kind, hidden while you have enough
	if ns.Supplies then
		for _, k in ipairs(ns.Supplies.Kinds()) do
			out[#out + 1] = { entry = { supply = k, note = k.tip }, supply = k }
		end
	end
	return out
end

-- Your buffs: name -> expiry time (math.huge for ones with no timer), or nil
-- when the game hides them from addons right now.
local lastSeen = {} -- the last readable answer, used while auras are hidden
local function PlayerBuffs()
	local up = {}
	for i = 1, 40 do
		local name, expires
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok then return nil end
			if not a then break end
			name, expires = a.name, a.expirationTime
		elseif UnitAura then
			local ok, n, _, _, _, _, e = pcall(UnitAura, "player", i, "HELPFUL")
			if not ok then return nil end
			if n == nil then break end
			name, expires = n, e
		else
			return nil
		end
		if not Readable(name) then return nil end
		local e = Readable(expires) and type(expires) == "number" and expires > 0 and expires or math.huge
		up[name] = e
	end
	lastSeen = up
	return up
end

-- Weapon imbues by the enchant they put on the weapon, every rank (checked
-- against Wowhead's Forever pages, 2026-12-25) -> the rank 1 spell.
local IMBUES = {
	[8017] = { 29, 6, 1, 503, 1663, 683, 1664 }, -- Rockbiter
	[8024] = { 5, 4, 3, 523, 1665, 1666 },       -- Flametongue
	[8033] = { 2, 12, 524, 1667, 1668 },         -- Frostbrand
	[8232] = { 283, 284, 525, 1669 },            -- Windfury
}
local imbueByEnchant = {}
for sid, list in pairs(IMBUES) do
	for _, eid in ipairs(list) do imbueByEnchant[eid] = sid end
end

-- Which imbue is on your main hand (rank 1 spell ID), or nil when it can't be
-- told. Forever's own list first, then the enchant ID from the classic call,
-- then the last imbue you cast this session.
local function ImbueOn(entry, enchantID)
	if C_Item and C_Item.GetWeaponEnchantInfo then
		local ok, list = pcall(C_Item.GetWeaponEnchantInfo, 0) -- (0 = main hand)
		if ok and Readable(list) and type(list) == "table" then
			for _, e in ipairs(list) do
				if Readable(e) and type(e) == "table" and Readable(e.enchantID) and Readable(e.timeLeft)
					and type(e.timeLeft) == "number" and e.timeLeft > 0 and imbueByEnchant[e.enchantID] then
					return imbueByEnchant[e.enchantID]
				end
			end
		end
	end
	if Readable(enchantID) and imbueByEnchant[enchantID] then return imbueByEnchant[enchantID] end
	local best, bestAt
	for _, sid in ipairs(entry.ids) do
		local at = ns.Tracker and ns.Tracker.lastCastAt[ns.SpellName(sid)]
		if at and (not bestAt or at > bestAt) then best, bestAt = sid, at end
	end
	return best
end

-- State of one group: "up" / "low" / "missing" / "unknown" (or for an
-- `avoid` entry "wrong" / "fine"), the spell to
-- show, and seconds left (nil when it has no timer or can't be read).
function W.State(item)
	if item.supply then
		-- "missing" / "low" / "fine" (hidden), the item, how many
		local state, have, n = ns.Supplies.State(item.supply)
		return state, have and -have or nil, n
	end
	if item.entry.avoid then
		-- "wrong" while it's up in a group, else "fine" (the icon hides)
		local buffs = PlayerBuffs() or lastSeen
		local grouped = IsInGroup and IsInGroup()
		for _, sid in ipairs(item.entry.ids) do
			if grouped and buffs[ns.SpellName(sid)] then return "wrong", sid end
		end
		return "fine", item.id
	end
	if item.entry.weapon then
		if not GetWeaponEnchantInfo then return "unknown", item.id end
		local ok, has, ms, _, enchantID = pcall(GetWeaponEnchantInfo)
		if not ok or not Readable(has) then return "unknown", item.id end
		if not has then return "missing", item.id end
		local left = Readable(ms) and type(ms) == "number" and ms / 1000 or nil
		return (left and left <= LOW) and "low" or "up", ImbueOn(item.entry, enchantID) or item.id, left
	end
	local buffs = PlayerBuffs()
	local hidden = buffs == nil
	if hidden then buffs = lastSeen end
	local now = GetTime()
	for _, sid in ipairs(item.entry.ids) do
		local e = buffs[ns.SpellName(sid)]
		if e and e > now then
			local left = e ~= math.huge and (e - now) or nil
			return (left and left <= LOW) and "low" or "up", sid, left
		end
	end
	if hidden then return "unknown", item.id end
	return "missing", item.id
end

-- "58m", "4m", "45s"
function W.FormatLeft(left)
	if not left then return "" end
	if left >= 3600 then return string.format("%dh", math.floor(left / 3600)) end
	if left >= 60 then return string.format("%dm", math.floor(left / 60)) end
	return string.format("%ds", math.floor(left))
end
