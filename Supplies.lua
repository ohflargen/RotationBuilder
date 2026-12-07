local ADDON, ns = ...

-- Supplies check: out of combat, the watch row above the tracker shows an
-- icon for anything you're out of (or low on) in your bags: food, drink,
-- healing and mana potions, and for instances an elixir. So you see it
-- before you leave town, not halfway through a dungeon.
--
-- Each kind hides while you have enough. Drink and mana potions only for
-- classes that use mana; elixirs only with the instance setting on, or
-- inside an instance. Items you're too low level to use don't count.

local S = {}
ns.Supplies = S

local DEFAULTS = { on = true, instance = false }
function S.Settings()
	ns.db.supplies = ns.db.supplies or {}
	local s = ns.db.supplies
	for k, v in pairs(DEFAULTS) do if s[k] == nil then s[k] = v end end
	return s
end

-- How an item is recognised: by the name of the spell it casts when used
-- (food "Food", water "Drink", both "Refreshment") or by words in its name.
local function UseIs(...)
	local want = { ... }
	return function(_, use)
		use = use:lower()
		for _, w in ipairs(want) do if use:find(w, 1, true) then return true end end
		return false
	end
end
local function NameHas(words)
	return function(name)
		name = name:lower()
		for _, w in ipairs(words) do if name:find(w, 1, true) then return true end end
		return false
	end
end

-- key, what to call it, the icon shown when you have none, how many count
-- as low, mana = mana classes only, instance = only for instances.
S.KINDS = {
	{ key = "food", label = "Food", low = 5, test = UseIs("food", "refreshment"),
		tex = "Interface\\Icons\\INV_Misc_Food_15",
		tip = "To eat between fights, so you rest less." },
	{ key = "drink", label = "Drink", low = 5, mana = true, test = UseIs("drink", "refreshment"),
		tex = "Interface\\Icons\\INV_Drink_07",
		tip = "Water to get your Mana back between fights." },
	{ key = "heal", label = "Healing potion", low = 2, test = function(n) return NameHas(ns.Engine.HEAL_WORDS)(n) end,
		tex = "Interface\\Icons\\INV_Potion_51",
		tip = "For when a fight goes wrong (the potion icon by the tracker tells you when)." },
	{ key = "mana", label = "Mana potion", low = 2, mana = true, test = function(n) return NameHas(ns.Engine.MANA_WORDS)(n) end,
		tex = "Interface\\Icons\\INV_Potion_72",
		tip = "For a long fight that drains your Mana." },
	{ key = "elixir", label = "Elixir", low = 1, instance = true, test = NameHas({ "elixir", "flask" }),
		tex = "Interface\\Icons\\INV_Potion_43",
		tip = "For instances: an elixir such as Elixir of Fortitude (more health) to drink before the first pull." },
}

local function ManaClass()
	local _, class = UnitClass("player")
	return ns.Engine.MANA_CLASSES[class or ""] or false
end

local function InInstance()
	if not IsInInstance then return false end
	local ok, inside, kind = pcall(IsInInstance)
	return ok and inside and kind ~= "pvp" and kind ~= "arena" or false
end

local function InCombat()
	return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

-- The kinds to check for you, in order.
function S.Kinds()
	local out = {}
	if not S.Settings().on then return out end
	local mana = ManaClass()
	for _, k in ipairs(S.KINDS) do
		if not k.mana or mana then out[#out + 1] = k end
	end
	return out
end

-- Bags -> per kind: { count = total, item = the one with the most }.
S.found, S.dirty = {}, true
function S.Scan()
	S.dirty = false
	local found = {}
	local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	local itemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
	if not (numSlots and itemID) then S.found = found; return found end
	local level = UnitLevel("player") or 1
	local seen = {}
	for bag = 0, 4 do
		for slot = 1, (numSlots(bag) or 0) do
			local item = itemID(bag, slot)
			if item and not seen[item] then
				seen[item] = true
				local use = ns.ItemUseSpell(-item)
				local name = use and ns.SpellName(-item)
				if name and not name:find("^item:") and ns.Engine.ItemLevelReq(item) <= level then
					local n = ns.ItemCount(-item)
					for _, k in ipairs(S.KINDS) do
						if k.test(name, use) then
							local f = found[k.key] or { count = 0 }
							f.count = f.count + n
							if not f.most or n > f.most then f.item, f.most = item, n end
							found[k.key] = f
						end
					end
				end
			end
		end
	end
	S.found = found
	return found
end

-- For one kind: "missing" / "low" / "fine" (hidden), the item you have
-- (nil when none) and how many.
function S.State(kind)
	if InCombat() then return "fine" end
	if kind.instance and not (S.Settings().instance or InInstance()) then return "fine" end
	if S.dirty then S.Scan() end
	local f = S.found[kind.key]
	local n = f and f.count or 0
	if n == 0 then return "missing", nil, 0 end
	if n < kind.low then return "low", f.item, n end
	return "fine", f.item, n
end

-- Tooltip text for an icon.
function S.Tooltip(kind, state, n)
	local head = state == "missing" and ("No " .. kind.label:lower() .. " in your bags")
		or string.format("Only %d %s left", n, kind.label:lower())
	return head, kind.tip .. " Shown when you have fewer than " .. kind.low .. ". Turn this off on the Alerts tab or with /rb supplies."
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function()
	S.dirty = true
	if ns.Tracker and ns.Tracker.UpdateWatch then ns.Tracker.UpdateWatch() end
end)
function S.Init()
	S.Settings()
	for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
		"ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		pcall(f.RegisterEvent, f, e)
	end
end
