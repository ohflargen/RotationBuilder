local ADDON, ns = ...

ns.VERSION = "0.42.1"

-- Names shown in the game's Key Bindings menu (see Bindings.xml)
BINDING_HEADER_ROTATIONBUILDER = "RotationBuilder"
BINDING_NAME_ROTATIONBUILDER_TOGGLEHUD = "Show/hide sequence tracker"
BINDING_NAME_ROTATIONBUILDER_RESET = "Restart sequence"
ns.GCD = 1.5 -- used for the approximate downtime metric
ns.MELEE_ID = 6603 -- "Auto Attack"

local DEFAULT_SETTINGS = {
	minDuration = 4,     -- pulls shorter than this (seconds) are discarded
	maxPulls = 1000,     -- oldest pulls are dropped beyond this
	announce = true,     -- print a one-line summary after each pull
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

-- The client can hand addons "secret" values in restricted contexts.
-- Anything secret must not be compared or stored, so check before use.
function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

function ns.Print(...)
	print("|cff66ccffRotationBuilder:|r", ...)
end

function ns.CharKey()
	local name, realm = UnitFullName("player")
	realm = realm or GetRealmName() or "?"
	return (name or "?") .. "-" .. realm
end

local nameCache = {}
function ns.SpellName(id)
	if id == ns.MELEE_ID then return "Melee" end
	if nameCache[id] then return nameCache[id] end
	local name
	if type(id) == "number" and id < 0 then -- rotation step that uses an item
		local item = -id
		if C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(item) end
		if not name and GetItemInfo then name = GetItemInfo(item) end
		if not name then return "item:" .. item end -- not cached yet; don't remember
		nameCache[id] = name
		return name
	end
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(id)
	elseif GetSpellInfo then
		name = GetSpellInfo(id)
	end
	if not name then return "spell:" .. tostring(id) end -- not loaded yet; don't remember
	nameCache[id] = name
	return name
end

-- Returns the current spec name, trying modern and classic-style APIs, then
-- the talent build your points fit. Forever can answer with the class name
-- ("Priest", one talent tree for the whole class): that's no spec.
function ns.GetSpec()
	local className = UnitClass("player")
	local function Spec(name)
		if type(name) == "string" and name ~= "" and name ~= className then return name end
	end
	local ok, result = pcall(function()
		if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
			local idx = C_SpecializationInfo.GetSpecialization()
			if idx and idx > 0 and C_SpecializationInfo.GetSpecializationInfo then
				local _, name = C_SpecializationInfo.GetSpecializationInfo(idx)
				if Spec(name) then return name end
			end
		end
		if GetSpecialization and GetSpecializationInfo then
			local idx = GetSpecialization()
			if idx and idx > 0 then
				local _, name = GetSpecializationInfo(idx)
				if Spec(name) then return name end
			end
		end
		local fromPoints = ns.Talents and ns.Talents.SpecFromPoints and ns.Talents.SpecFromPoints()
		if fromPoints then return fromPoints end
		if GetTalentTabInfo then
			local bestName, bestPts = nil, 0
			local n = GetNumTalentTabs and GetNumTalentTabs() or 3
			for i = 1, n do
				local r = { GetTalentTabInfo(i) }
				local name, pts
				if type(r[1]) == "number" then
					name, pts = r[2], r[5] -- id, name, desc, icon, pointsSpent
				else
					name, pts = r[1], r[3] -- name, icon, pointsSpent
				end
				if type(pts) == "number" and pts > bestPts then
					bestName, bestPts = name, pts
				end
			end
			if Spec(bestName) then return bestName end
		end
		return nil
	end)
	return (ok and result) or "No spec"
end

-- What you're holding: "shield", "twohand" or "other" (one-hander, off-hand
-- item, nothing).
local function EquipLoc(slot)
	local id = GetInventoryItemID and GetInventoryItemID("player", slot)
	if not id then return nil end
	local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not f then return nil end
	local ok, _, _, _, loc = pcall(f, id)
	return ok and loc or nil
end
function ns.WeaponKind()
	if IsEquippedItemType then
		local ok, v = pcall(IsEquippedItemType, "Shields")
		if ok and v then return "shield" end
	end
	if EquipLoc(17) == "INVTYPE_SHIELD" then return "shield" end
	if EquipLoc(16) == "INVTYPE_2HWEAPON" then return "twohand" end
	return "other"
end

-- Classes whose rotations follow the weapon: a shield means you tank, a
-- two-hander means you deal damage. Talents can't tell before level 10 or
-- so, and a paladin swaps between the two while levelling.
ns.WEAPON_SPEC = {
	PALADIN = { shield = "Protection", twohand = "Retribution" },
}
-- Druids: Cat and Bear are both Feral, so the rotation follows the form
-- you're in (a preset with form = "bear" applies only in Bear Form, one with
-- form = "cat" only outside it). The form's name is compared, so Dire Bear
-- Form counts as Bear.
local BEAR_FORMS = { 5487, 9634 } -- Bear Form, Dire Bear Form
function ns.ActiveFormSpell()
	if not (GetNumShapeshiftForms and GetShapeshiftFormInfo) then return nil end
	local okN, n = pcall(GetNumShapeshiftForms)
	if not okN or not ns.Readable(n) or type(n) ~= "number" then return nil end
	for i = 1, n do
		local ok, _, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
		if ok and ns.Readable(active) and active and ns.Readable(spellID) then return spellID end
	end
end
function ns.InBearForm()
	local id = ns.ActiveFormSpell()
	if not id then return false end
	local name = ns.SpellName(id)
	for _, b in ipairs(BEAR_FORMS) do
		if ns.SpellName(b) == name then return true end
	end
	return false
end
function ns.FormFits(form)
	if form == "bear" then return ns.InBearForm() end
	if form == "cat" then return not ns.InBearForm() end
	return true
end

-- The specs of a class ("Elemental", "Enhancement", "Restoration"), from its
-- talent builds (TalentPlans.lua) and WEAPON_SPEC.
function ns.ClassSpecs(class)
	if not class then class = select(2, UnitClass("player")) end
	local out, seen = {}, {}
	local function add(s) if s and not seen[s] then seen[s] = true; out[#out + 1] = s end end
	for _, p in ipairs(ns.TalentPlans and ns.TalentPlans[class or ""] or {}) do add(p.specLabel) end
	for _, kind in ipairs({ "shield", "twohand" }) do add((ns.WEAPON_SPEC[class or ""] or {})[kind]) end
	return out
end

-- This character's setting: "weapon" (the default for a class in
-- WEAPON_SPEC), "talents" (everyone else's default), or a spec name forced
-- with /rb spec.
function ns.SpecSetting()
	local _, class = UnitClass("player")
	local s = ns.db and ns.db.specBy and ns.db.specBy[ns.CharKey()]
	if s == "talents" then return s end
	if s == "weapon" and ns.WEAPON_SPEC[class or ""] then return s end
	for _, name in ipairs(s and ns.ClassSpecs(class) or {}) do
		if name == s then return s end
	end
	return ns.WEAPON_SPEC[class or ""] and "weapon" or "talents"
end

-- The spec set with /rb spec, or nil when talents (or the weapon) decide.
function ns.ForcedSpec()
	local s = ns.SpecSetting()
	if s ~= "weapon" and s ~= "talents" then return s end
end

-- The spec rotations, the watch row and the talent build are picked for.
-- A spec set with /rb spec wins; then, for a class in WEAPON_SPEC, the
-- weapon; else your talents. The second value says why, for messages.
function ns.PlaySpec()
	local forced = ns.ForcedSpec()
	if forced then return forced, "set" end
	local _, class = UnitClass("player")
	local map = ns.WEAPON_SPEC[class or ""]
	if map and ns.SpecSetting() == "weapon" then
		local kind = ns.WeaponKind()
		if map[kind] then return map[kind], kind end
	end
	return ns.GetSpec(), "talents"
end

local REASON = { shield = "you have a shield on", twohand = "you have a two-hander on",
	set = "set with /rb spec", talents = "from your talents" }
function ns.PlaySpecText()
	local spec, why = ns.PlaySpec()
	return spec .. " (" .. (REASON[why] or why) .. ")"
end

-- Active (non-passive) spells in the player's spellbook, sorted by ID.
function ns.ScanKnownSpells()
	local list = {}
	local ok = pcall(function()
		if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookSpellBank) then
			return
		end
		local bank = Enum.SpellBookSpellBank.Player
		local spellType = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
		-- Line 1 is the "General" tab (Auto Attack, mounts, etc.); skip it.
		for line = 2, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			if info and not info.shouldHide and not info.offSpecID then
				for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
					if item and item.spellID and not item.isPassive and not item.isOffSpec
						and (spellType == nil or item.itemType == spellType) then
						list[#list + 1] = item.spellID
					end
				end
			end
		end
	end)
	if not ok then wipe(list) end
	table.sort(list)
	return list
end

-- Remember which spells this character had at its current level.
function ns.SnapshotKnownSpells()
	local key, level = ns.CharKey(), UnitLevel("player")
	local list = ns.ScanKnownSpells()
	if #list == 0 then return end
	ns.db.known[key] = ns.db.known[key] or {}
	local byLevel = ns.db.known[key]

	-- Compare with the most recent earlier snapshot to spot newly learned spells.
	local before = byLevel[level]
	if not before then
		local best
		for lvl in pairs(byLevel) do
			if lvl < level and (not best or lvl > best) then best = lvl end
		end
		before = best and byLevel[best]
	end
	byLevel[level] = list
	ns.Profiles.NoteNewSpells(before, list)
end

-- Snapshot of gear and combat stats, stored with each pull so results from
-- different gear can be told apart. Every read is guarded: missing APIs or
-- hidden values are simply left out.
function ns.GearSnapshot()
	local g = {}
	local function put(key, fn, ...)
		if type(fn) ~= "function" then return end
		local ok, a, b, c = pcall(fn, ...)
		if ok then g[key] = { a, b, c } end
	end
	put("ilvl", GetAverageItemLevel)
	put("ap", UnitAttackPower, "player")
	put("crit", GetCritChance)
	put("haste", GetHaste)
	put("mastery", GetMasteryEffect)
	put("str", UnitStat, "player", 1)
	put("agi", UnitStat, "player", 2)
	put("int", UnitStat, "player", 4)
	put("speed", UnitAttackSpeed, "player")

	local function num(v) if ns.Readable(v) and type(v) == "number" then return v end end
	local out = {}
	if g.ilvl then out.ilvl = num(g.ilvl[2]) or num(g.ilvl[1]) end -- equipped, else overall
	if g.ap then
		local base, pos, neg = num(g.ap[1]), num(g.ap[2]) or 0, num(g.ap[3]) or 0
		if base then out.ap = base + pos + neg end
	end
	for _, k in ipairs({ "crit", "haste", "mastery", "speed" }) do
		if g[k] then out[k] = num(g[k][1]) end
	end
	for _, k in ipairs({ "str", "agi", "int" }) do
		if g[k] then out[k] = num(g[k][1]) end -- effective stat
	end
	for k, v in pairs(out) do out[k] = math.floor(v * 10 + 0.5) / 10 end
	return out
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------

local function InitDB()
	RotationBuilderDB = RotationBuilderDB or {}
	local db = RotationBuilderDB
	db.version = 1
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULT_SETTINGS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	db.pulls = db.pulls or {}
	db.known = db.known or {}
	db.profiles = db.profiles or {}
	db.active = db.active or {}
	db.autoProfile = db.autoProfile or {}
	db.specBy = db.specBy or {}
	db.labelBy = db.labelBy or {} -- per character: the extra tag for new pulls
	ns.MigrateLabel(db)
	db.newSpells = db.newSpells or {}
	db.hud = db.hud or {}
	local hud = db.hud
	if hud.shown == nil then hud.shown = false end
	if hud.locked == nil then hud.locked = false end
	if hud.combatOnly == nil then hud.combatOnly = false end
	hud.point = hud.point or { "CENTER", "CENTER", 0, -180 }
	hud.scale = hud.scale or 1
	-- The tracker: "classic" = your step-by-step rotation ("sequence" mode)
	-- in the original look; "minimal" = the dynamic priority ("priority"
	-- mode) in the transparent look. /rb style switches both; /rb mode
	-- switches only what's shown, if you want to mix them.
	if hud.style == nil then hud.style = "classic" end
	if hud.mode == nil then hud.mode = (hud.style == "classic") and "sequence" or "priority" end
	-- v0.13.3: the classic look used to leave the priority display running
	-- underneath; put classic users back on their step-by-step rotation once.
	if not hud.styleV2 then
		if hud.style == "classic" then hud.mode = "sequence" end
		hud.styleV2 = true
	end
	if hud.potions == nil then hud.potions = true end
	if hud.cooldowns == nil then hud.cooldowns = true end -- combat buffs (Blood Fury etc.) in the priority
	if hud.queue == nil then hud.queue = 3 end            -- upcoming spells shown after the current one
	hud.healthPct = hud.healthPct or 20
	hud.manaPct = hud.manaPct or 10
	db.cd = db.cd or {}        -- learned cooldown lengths by spell name
	db.buffDur = db.buffDur or {} -- learned self-buff durations by spell name
	db.combatBuffs = db.combatBuffs or {} -- spells learned to be short combat buffs
	ns.db = db
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local HELP = {
	"|cffffff00/rb|r - open the window",
	"|cffffff00/rb profiles|r - edit rotation profiles and the on-screen tracker",
	"|cffffff00/rb hud|r - show/hide the on-screen sequence tracker",
	"|cffffff00/rb mode [dynamic|step]|r - what the tracker suggests: dynamic priority or your step-by-step profile (the look stays)",
	"|cffffff00/rb why|r - show how every spell in the priority is scored right now",
	"|cffffff00/rb potions|r - toggle the low health / mana potion reminder",
	"|cffffff00/rb hp <1-99>|r, |cffffff00/rb mana <1-99>|r - potion reminder thresholds (default 20 / 10)",
	"|cffffff00/rb queue <0-5>|r - how many upcoming spells to show after the current one",
	"|cffffff00/rb swing [on|off]|r - the auto attack line under the tracker: green = swinging (full = next hit), orange = too far away, red = an enemy is next to you and auto attack is off",
	"|cffffff00/rb talents|r - turn the \"next talent\" reminder on or off (Icy Veins leveling builds). |cffffff00/rb talents path [build]|r: the whole build level by level, 10 to 60; follows whichever Icy Veins build your points fit (leveling, dungeon, raid...), or name one (/rb talents path holy healer). The talent window shows each talent's planned level on its icon; /rb talents probe if it doesn't. /rb talents debug: what the game reports",
	"|cffffff00/rb look [classic|minimal|conveyor|compact]|r - how the tracker looks (the mode stays). Conveyor: the spell to press in the middle, the next ones on the right, your last casts on the left",
	"|cffffff00/rb style [classic|dynamic]|r - both at once: classic (step-by-step, classic look) or dynamic (priority, minimal look)",
	"|cffffff00/rb reset|r - restart the tracker at step 1",
	"|cffffff00/rb spec [name|talents|weapon]|r - force the spec rotations and the talent build are picked for (/rb spec enhancement), or go by your talent points (/rb spec talents, the default). Paladins: /rb spec weapon (the default there) picks by weapon: shield = Protection, two-hander = Retribution",
	"|cffffff00/rb use <profile>|r - make a profile active (turns off auto-switch)",
	"|cffffff00/rb auto|r - toggle auto-switching profiles by level",
	"|cffffff00/rb scale <0.5-2>|r - size of the on-screen tracker",
	"|cffffff00/rb label <tag>|r - extra tag for this character's new pulls (they're already saved under your rotation profile; 'default' = no tag)",
	"|cffffff00/rb heal|r - priest heal advisor: hover someone (e.g. in VuhDo) and the cheapest heal that covers what they're missing appears by your cursor. /rb heal opens its window (your heals per mana, suggested VuhDo clicks). /rb heal on|off, /rb heal emergency <percent>, /rb heal test (show the icons, and the health % the game sees)",
	"|cffffff00/rb heal panel|r - the old click-to-heal party panel. /rb heal panel lock|test, /rb heal panel renew|heal|flash|shield <percent>",
	"|cffffff00/rb alerts|r - big TAUNT! / SHIELD BASH! (stop a cast) / DISPEL! warnings (on by default, no setup). /rb alerts opens the Alerts tab: each kind on/off, size, opacity, time, position, sound",
	"|cffffff00/rb supplies [on|off|instance]|r - icons above the tracker when you're out of (or low on) food, drink, healing or mana potions; 'instance' also checks for an elixir before you leave town",
	"|cffffff00/rb survival [on|off|<20-95>|test]|r - green-ringed icon beside the tracker when your health is low: what to press to stay alive (paladins for now). The number is the health % where it starts",
	"|cffffff00/rb aoe [on|off|<2-5>]|r - single target or a pack: area spells (Consecration, Multi-Shot) only come up with 2 or more enemies on you (needs enemy nameplates on, V). /rb aoe opens what it sees",
	"|cffffff00/rb compare [level|all]|r - compare rotations (default: your current level)",
	"|cffffff00/rb vs [<A> vs <B>] [all]|r - compare two rotations side by side: kills per 10 min with rest, mana, damage taken, healing, best spell per mana. No names = the two you've fought most with. /rb vs shield vs twohand compares by weapon",
	"|cffffff00/rb ab <A> vs <B>|r - head-to-head test: alternate two rotations pull by pull and prove which is better. |cffffff00/rb ab|r results, |cffffff00/rb ab stop|r to end",
	"|cffffff00/rb last|r - detailed report of your last pull",
	"|cffffff00/rb status|r - which data sources this client allows",
	"|cffffff00/rb dmdump|r - show raw data from Blizzard's damage meter (for troubleshooting)",
	"|cffffff00/rb dump|r - save this character's talents and spells with their tooltip text, for reviewing builds and rotations",
	"|cffffff00/rb min <seconds>|r - ignore pulls shorter than this",
	"|cffffff00/rb announce|r - toggle the after-pull summary line",
	"|cffffff00/rb clear|r - delete this character's recorded pulls",
}

local function HandleSlash(msg)
	msg = strtrim(msg or "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()

	if cmd == "" then
		ns.UI.Toggle()
	elseif cmd == "profiles" then
		ns.UI.ShowProfiles()
	elseif cmd == "hud" then
		ns.Tracker.Toggle()
	elseif cmd == "reset" then
		ns.Tracker.Reset()
	elseif cmd == "mode" then
		local want = rest:lower()
		want = (want == "dynamic" or want == "priority") and "priority"
			or ((want == "step" or want == "sequence" or want == "step-by-step") and "sequence") or nil
		local mode = ns.Tracker.SetMode(want)
		ns.Print("Tracker mode:", mode == "priority"
			and "|cff00ff00dynamic priority|r (built-in " .. ns.Engine.SpecLabel() .. " priority)"
			or "|cffffd100step-by-step|r (your active profile)", "- the look stays", ns.db.hud.style or "classic")
		if ns.ProfilesUI and ns.ProfilesUI.Refresh then ns.ProfilesUI.Refresh() end
	elseif cmd == "spec" then
		local w = rest:lower():gsub("^%s+", ""):gsub("%s+$", "")
		local _, class = UnitClass("player")
		local byWeapon = ns.WEAPON_SPEC[class or ""] ~= nil
		local specs = ns.ClassSpecs(class)
		local pick
		if w == "weapon" or w == "auto" then pick = byWeapon and "weapon" or "talents"
		elseif w == "talents" or w == "talent" then pick = "talents"
		elseif class == "PALADIN" and w == "tank" then pick = "Protection"
		elseif class == "PALADIN" and w == "dps" then pick = "Retribution"
		elseif w ~= "" then
			for _, name in ipairs(specs) do
				if name:lower():sub(1, #w) == w then pick = name; break end
			end
		end
		if w ~= "" and not pick then ns.Print("No spec called", w .. ". Yours:", table.concat(specs, ", ")) end
		if pick then ns.db.specBy[ns.CharKey()] = pick end
		ns.Print("Rotations and the talent build are picked for", ns.PlaySpecText())
		if not pick then
			local lower = {}
			for _, name in ipairs(specs) do lower[#lower + 1] = "|cffffff00/rb spec " .. name:lower() .. "|r" end
			ns.Print(table.concat(lower, ", ") .. " forces one;"
				.. (byWeapon and " |cffffff00/rb spec weapon|r (shield = Protection, two-hander = Retribution);" or "")
				.. " |cffffff00/rb spec talents|r goes by your points.")
		end
		ns.Tracker.Refresh(true)
		if ns.Talents and ns.Talents.Update then ns.Talents.Update() end
	elseif cmd == "survival" or cmd == "survive" then
		local s, w = ns.Survival.Settings(), rest:lower()
		local n = tonumber(w)
		if w == "on" or w == "off" then s.on = (w == "on")
		elseif n and n >= 20 and n <= 95 then s.low = math.floor(n)
		elseif w == "test" then ns.Survival.Preview() end
		ns.Survival.Update()
		ns.UI.ShowAlerts() -- the Alerts tab: settings, and what each rung would do now
	elseif cmd == "supplies" or cmd == "supply" then
		local s, w = ns.Supplies.Settings(), rest:lower()
		if w == "on" or w == "off" then s.on = (w == "on")
		elseif w == "instance" or w == "instances" or w == "elixir" then s.instance = not s.instance
		else s.on = not s.on end
		ns.Print("Supplies check", s.on and "on" or "off", "- elixirs", s.instance and "always" or "only inside instances")
		ns.Tracker.Refresh(true)
		if ns.UI.RefreshAlerts then ns.UI.RefreshAlerts() end
	elseif cmd == "why" then
		ns.UI.Show(ns.Engine.WhyReport())
	elseif cmd == "potions" then
		ns.db.hud.potions = not ns.db.hud.potions
		ns.Print("Potion reminder", ns.db.hud.potions and "on" or "off")
		ns.Engine.UpdatePotions()
	elseif cmd == "hp" or cmd == "mana" then
		local n, key = tonumber(rest), cmd == "hp" and "healthPct" or "manaPct"
		if n and n >= 1 and n <= 99 then
			ns.db.hud[key] = n
			ns.Engine.ResetCurves()
		end
		ns.Print("Potion reminder at", ns.db.hud.healthPct .. "% health,", ns.db.hud.manaPct .. "% mana")
	elseif cmd == "look" then
		local want = rest:lower()
		if want == "b+" or want == "belt" then want = "conveyor" end
		local look = ns.Tracker.SetLook(want ~= "" and want or nil)
		local says = { classic = "|cffffd100classic|r (backdrop, name, step counter)",
			minimal = "|cffffd100minimal|r (transparent, keybinds)",
			conveyor = "|cffffd100conveyor|r (spell to press in the middle, next on the right, last casts on the left)",
			compact = "|cffffd100compact|r (four spots: starts at spot 1, then the highlight stays on spot 2 and the spells move through)" }
		ns.Print("Tracker look:", says[look] or look, "- the mode stays", ns.db.hud.mode == "priority" and "dynamic" or "step-by-step")
		if ns.ProfilesUI and ns.ProfilesUI.Refresh then ns.ProfilesUI.Refresh() end
	elseif cmd == "style" then
		local want = rest:lower()
		if want == "dynamic" then want = "minimal" end
		local style = ns.Tracker.SetStyle((want == "classic" or want == "minimal") and want or nil)
		ns.Print("Tracker:", style == "classic"
			and "|cffffd100classic|r (your step-by-step rotation: backdrop, name, step numbers)"
			or "|cffffd100dynamic|r (priority that reacts to procs and cooldowns: transparent, keybinds)")
		if ns.ProfilesUI and ns.ProfilesUI.Refresh then ns.ProfilesUI.Refresh() end
	elseif cmd == "talents" then
		local sub, arg = rest:match("^(%S*)%s*(.-)%s*$")
		sub = (sub or ""):lower()
		if sub == "debug" then ns.Talents.Debug()
		elseif sub == "path" or sub == "plan" then ns.Talents.ShowPath(arg)
		elseif sub == "probe" then ns.UI.Show(ns.TalentOverlay.ProbeReport, 3)
		else ns.Talents.Toggle() end
	elseif cmd == "swing" then
		local want = rest:lower()
		local on = ns.Swing.Toggle((want == "on" and true) or (want ~= "off" and nil))
		ns.Print("Auto attack bar under the tracker", on and "on" or "off")
	elseif cmd == "queue" then
		local n = tonumber(rest)
		if n and n >= 0 and n <= 5 then ns.db.hud.queue = math.floor(n); ns.Tracker.Refresh() end
		ns.Print("Upcoming spells shown:", ns.db.hud.queue)
	elseif cmd == "use" then
		if ns.Profiles.Get(rest) then
			ns.Profiles.SetAuto(false)
			ns.Profiles.SetActive(rest)
			ns.Print("Active profile:", rest)
		else
			ns.Print("No profile named '" .. rest .. "'. Profiles: " .. table.concat(ns.Profiles.List(), ", "))
		end
	elseif cmd == "auto" then
		ns.Profiles.SetAuto(not ns.Profiles.AutoEnabled())
		ns.Print("Auto-switch by level", ns.Profiles.AutoEnabled() and "on" or "off",
			"- now using:", ns.Profiles.ActiveName() or "none")
	elseif cmd == "scale" then
		local s = tonumber(rest)
		if s and s >= 0.5 and s <= 2 then
			ns.db.hud.scale = s
			if RotationBuilderHUD then RotationBuilderHUD:SetScale(s) end
		else
			ns.Print("Tracker scale:", ns.db.hud.scale, "(use a number from 0.5 to 2)")
		end
	elseif cmd == "label" then
		if rest == "" then
			ns.Print("Current tag:", ns.GetLabel())
		else
			ns.SetLabel(rest)
		end
	elseif cmd == "compare" then
		local arg = rest:lower()
		local level = (arg == "all") and "all" or tonumber(arg) or UnitLevel("player")
		ns.UI.ShowCompare(level)
	elseif cmd == "vs" or cmd == "versus" then
		local all = false
		local r = rest:gsub("%s+[aA][lL][lL]$", function() all = true; return "" end)
		if r:lower() == "all" then all, r = true, "" end
		local a, b = r:match("^(.-)%s+[vV][sS]%.?%s+(.+)$")
		if r ~= "" and not a then
			ns.Print("Use: /rb vs, /rb vs <A> vs <B> [all], /rb vs shield vs twohand")
			return
		end
		ns.UI.ShowVersus(a, b, all)
	elseif cmd == "ab" or cmd == "test" then
		local a, b = rest:match("^(.-)%s+[vV][sS]%.?%s+(.+)$")
		if rest:lower() == "stop" then
			if ns.AB.Stop() then ns.Print("Head-to-head test stopped. Results: /rb ab") else ns.Print("No head-to-head test running.") end
		elseif a then
			local ok, err = ns.AB.Start(a, b)
			if ok then
				local t = ns.AB.Test()
				ns.Print(string.format("Head-to-head: |cffffd100%s|r vs |cffffd100%s|r. The tracker alternates them each pull, starting with %s. Fight one similar mob at a time.", t.a, t.b, t.a))
			else
				ns.Print(err)
			end
		elseif rest ~= "" then
			ns.Print("Use: /rb ab <rotation A> vs <rotation B>   (e.g. /rb ab Seal & Judgement vs Crusader & Righteousness)")
		end
		if rest == "" or rest:lower() == "stop" then ns.UI.ShowHeadToHead() end
	elseif cmd == "aoe" then
		local EN = ns.Enemies
		local arg = rest:lower():match("^(%S*)")
		local num = tonumber(arg)
		if arg == "on" or arg == "off" then
			EN.Settings().on = (arg == "on")
			ns.Print(arg == "on" and ("Area spells only against " .. EN.Settings().min .. " or more enemies: on")
				or "Area spells always in the rotation (single-target rule off)")
		elseif num and num >= 2 and num <= 5 then
			EN.Settings().min = math.floor(num)
			ns.Print("Area spells need", math.floor(num), "or more enemies on you")
		elseif arg ~= "" then
			ns.Print("Use: /rb aoe, /rb aoe on|off, /rb aoe <2-5>")
			return
		end
		if ns.Tracker.EnemiesChanged then ns.Tracker.EnemiesChanged() end
		if arg == "" then ns.UI.Show(EN.Report) end
	elseif cmd == "heal" and not rest:lower():match("^panel") then
		local HA = ns.HealAdvisor
		local arg, num = rest:lower():match("^(%S*)%s*(%d*)$")
		if not HA.Data() then
			ns.Print("The heal advisor is for priests so far.")
		elseif arg == "on" or arg == "off" then
			HA.Settings().on = (arg == "on")
			ns.Print("Heal advisor icon", arg)
		elseif arg == "emergency" and tonumber(num) and tonumber(num) >= 5 and tonumber(num) <= 90 then
			HA.Settings().emergency = tonumber(num)
			ns.Print("Heal advisor: Flash Heal below", num .. "% health")
		elseif arg == "test" then
			HA.Test()
			ns.Print("Heal advisor test: all its icons by your cursor for 6 seconds. Until /reload, hovering someone shows the health % the game sees under the cursor.")
		elseif arg == "" then
			ns.UI.Show(HA.Report)
		else
			ns.Print("Use: /rb heal, /rb heal on|off, /rb heal emergency <5-90>, /rb heal panel")
		end
	elseif cmd == "heal" then
		local arg, num = rest:lower():gsub("^panel%s*", ""):match("^(%S*)%s*(%d*)$")
		if not ns.Healer.Data() then
			ns.Print("The healing panel is for priests so far.")
		elseif arg == "test" then
			ns.UI.Show(ns.Healer.Diagnostics())
		elseif arg == "lock" then
			ns.db.heal = ns.db.heal or {}
			local s = ns.db.heal
			s.locked = not s.locked
			ns.Healer.Refresh()
			ns.Print("Healing panel", s.locked and "locked (clicks heal, can't drag)" or "unlocked (drag to move)")
		elseif arg ~= "" and tonumber(num) then
			local pct = tonumber(num)
			if pct >= 1 and pct <= 100 and ns.Healer.SetThreshold(arg, pct) then
				ns.Print("Healing panel:", arg, "lights up below", pct .. "%")
			else
				ns.Print("Use: /rb heal panel renew|heal|flash|shield <1-100>")
			end
		else
			ns.Print("Healing panel", ns.Healer.Toggle() and "shown" or "hidden",
				"- left-click Heal, shift-left Flash Heal, right-click Renew, shift-right Shield, middle Dispel. /rb heal panel lock, /rb heal panel test")
		end
	elseif cmd == "alerts" or cmd == "alert" then
		local arg, val = rest:lower():match("^(%S*)%s*(.-)$")
		if arg == "move" then
			ns.Print("Alerts", ns.Alerts.ToggleMove() and "unlocked: drag the box, then /rb alerts move again" or "locked in place")
		elseif arg == "reset" then
			ns.Alerts.Reset()
			ns.Print("Alerts back to the default size, opacity, time and place")
		elseif arg ~= "" and arg ~= "test" and arg ~= "on" and arg ~= "off" and arg ~= "sound" then
			local msg = ns.Alerts.Tune(arg, val)
			ns.Print(msg or "Use: /rb alerts size 50-200 | opacity 20-100 | time 0.5-6 | move | reset | taunt|stop|dispel | sound | on|off")
		elseif arg == "on" or arg == "off" then
			ns.Alerts.SetEnabled(arg == "on")
			ns.Print("TAUNT / STOP A CAST / DISPEL alerts", arg)
		elseif arg == "sound" then
			ns.Print("Alert sound", ns.Alerts.ToggleSound() and "on" or "off")
		else -- (bare /rb alerts or /rb alerts test: the Alerts tab and samples, changing nothing)
			ns.UI.ShowAlerts()
			ns.Alerts.Samples()
		end
	elseif cmd == "last" then
		ns.UI.Show(ns.LastPullReport())
	elseif cmd == "status" then
		ns.UI.Show(ns.StatusReport())
	elseif cmd == "dmdump" then
		ns.UI.Show(ns.Recorder.DumpReport())
	elseif cmd == "dump" then
		ns.Dump.Run()
	elseif cmd == "min" then
		local n = tonumber(rest)
		if n and n >= 0 then
			ns.db.settings.minDuration = n
			ns.Print("Pulls shorter than", n, "seconds will be ignored.")
		else
			ns.Print("Minimum pull length:", ns.db.settings.minDuration, "s")
		end
	elseif cmd == "announce" then
		ns.db.settings.announce = not ns.db.settings.announce
		ns.Print("After-pull summary", ns.db.settings.announce and "on" or "off")
	elseif cmd == "clear" then
		if rest:lower() == "confirm" then
			local key, kept, removed = ns.CharKey(), {}, 0
			for _, p in ipairs(ns.db.pulls) do
				if p.char == key then removed = removed + 1 else kept[#kept + 1] = p end
			end
			ns.db.pulls = kept
			ns.Print("Deleted", removed, "pulls for", key)
		else
			ns.Print("This deletes every recorded pull for this character. Type |cffffff00/rb clear confirm|r to proceed.")
		end
	else
		for _, line in ipairs(HELP) do print(line) end
	end
end

-- The extra tag for this character's new pulls ("default" = none).
function ns.GetLabel()
	return (ns.db and ns.db.labelBy and ns.db.labelBy[ns.CharKey()]) or "default"
end

-- Before v0.27 the tag was one setting shared by every character. It goes
-- to the character that used it first (the one who set it); fights other
-- classes saved with it lose it, since it was never meant for them.
function ns.MigrateLabel(db)
	local old = db.settings.label
	db.settings.label = nil
	if not old or old == "default" then return end
	local owner, ownerClass, firstT
	for _, p in ipairs(db.pulls or {}) do
		if p.label == old and p.char and (not firstT or (p.time or 0) < firstT) then
			owner, ownerClass, firstT = p.char, p.class, p.time or 0
		end
	end
	owner = owner or ns.CharKey()
	if db.labelBy[owner] == nil then db.labelBy[owner] = old end
	local fixed = 0
	for _, p in ipairs(db.pulls or {}) do
		if p.label == old and p.char ~= owner and ownerClass and p.class ~= ownerClass then
			p.label = "default"
			fixed = fixed + 1
		end
	end
	ns.labelMigration = { tag = old, owner = owner, fixed = fixed }
end

-- An empty tag (or "default", "none") means no tag.
function ns.SetLabel(label)
	label = strtrim(label or "")
	local low = label:lower()
	if label == "" or low == "default" or low == "none" then label = "default" end
	ns.db.labelBy[ns.CharKey()] = (label ~= "default") and label or nil
	ns.Print("New pulls will be saved as |cff00ff00" .. ns.CurrentGroup() .. "|r")
	if ns.UI.RefreshLabel then ns.UI.RefreshLabel() end
end

---------------------------------------------------------------------------
-- Bootstrap
---------------------------------------------------------------------------

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, event, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	InitDB()
	local m = ns.labelMigration
	if m then
		ns.Print(string.format("The extra tag is now per character: |cff00ff00%s|r stays with %s%s.", m.tag,
			(m.owner:gsub("%-.*", "")), m.fixed > 0 and string.format("; %d fight(s) other classes saved with it are untagged", m.fixed) or ""))
	end
	SLASH_ROTATIONBUILDER1 = "/rb"
	SLASH_ROTATIONBUILDER2 = "/rotationbuilder"
	SlashCmdList.ROTATIONBUILDER = HandleSlash
	ns.Recorder.Init()
	pcall(ns.Presets.Upgrade) -- refresh suggested rotations added by older versions
	ns.Swing.Init()
	ns.Tracker.Init()
	ns.Enemies.Init()
	ns.Healer.Init()
	ns.HealAdvisor.Init()
	ns.Alerts.Init()
	ns.Survival.Init()
	ns.Supplies.Init()
	ns.Dump.Init()
end)
