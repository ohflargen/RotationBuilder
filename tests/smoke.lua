local dir = arg[1]
local now, power, level, ilvl = 100, 0, 15, 20
local dmg, sid = 0, 0
local known = {772, 78, 1464, 6343}
function GetTime() return now end
function time() return 1764460000 end
function date(f, t) return os.date(f, t) end
function UnitFullName() return "Tester", "Realm" end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitLevel() return level end
function UnitGUID() return "P1" end
function UnitPowerType() return 1, "RAGE" end
function UnitPower() return power end
function UnitPowerMax() return 100 end
mockHealth, mockCreature = 1000, "Humanoid"
function UnitHealth() return mockHealth end
function UnitHealthMax() return 1000 end
function UnitCreatureType() return mockCreature end
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
mockTarget, mockAuras = false, {}
function UnitExists(u) return u == "target" and mockTarget end
function UnitCanAttack() return mockTarget end
function UnitIsDead() return false end
function UnitGUID(u) return u == "target" and mockTarget and "mob1" or "me" end
function UnitAura(u, i) return mockAuras[i] end
function GetAverageItemLevel() return ilvl + 1, ilvl end
function UnitAttackPower() return 100, 20, 0 end
function GetCritChance() return 7.25 end
function GetHaste() return 3 end
function UnitStat(_, i) return 50 + i end
function UnitAttackSpeed() return 3.6 end
RAGE = "Rage"
Enum = { DamageMeterType = { DamageDone = 0, DamageTaken = 7 }, DamageMeterSessionType = { Current = 1 },
	SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } }
C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 2 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #known } end,
	GetSpellBookItemInfo = function(slot) return { spellID = known[slot], itemType = 1 } end,
}
C_DamageMeter = {
	IsDamageMeterAvailable = function() return true end,
	GetAvailableCombatSessions = function() return { { sessionID = sid } } end,
	GetCombatSessionFromID = function(id, t)
		return { combatSources = { { isLocalPlayer = true, sourceGUID = "P1", totalAmount = (t == 0 and dmg or 10) } } }
	end,
}
local names = { [772] = "Rend", [78] = "Heroic Strike", [1464] = "Slam", [1240193] = "Slam", [402927] = "Victory Rush", [1310222] = "Spearing Strike", [6343] = "Thunder Clap", [100] = "Charge", [999] = "Mount",
	[6673] = "Battle Shout", [2687] = "Bloodrage", [12294] = "Mortal Strike", [1680] = "Whirlwind", -- 23881 left unknown on purpose
	[686] = "Shadow Bolt", [348] = "Immolate", [172] = "Corruption", [980] = "Bane of Agony", [5019] = "Shoot",
	[18265] = "Siphon Life", [1316697] = "Wrack", [1293817] = "Conflagrate", [412758] = "Incinerate",
	[7384] = "Overpower", [5308] = "Execute", [7386] = "Sunder Armor", [6572] = "Revenge", [2565] = "Shield Block",
	[12809] = "Concussion Blow", [23922] = "Shield Slam",
	[1978] = "Serpent Sting", [13165] = "Aspect of the Hawk", -- looked up early by the tracker's DoT/buff lists
	-- top-rank IDs used by Priorities.lua (the engine looks them up at load)
	[25289] = "Battle Shout", [23925] = "Shield Slam", [25288] = "Revenge", [11581] = "Thunder Clap",
	[11574] = "Rend", [11556] = "Demoralizing Shout", [11597] = "Sunder Armor", [25286] = "Heroic Strike",
	[20572] = "Blood Fury", [11585] = "Overpower", [20662] = "Execute", [21553] = "Mortal Strike",
	[11605] = "Slam", [7373] = "Hamstring",
	[25307] = "Shadow Bolt", [25311] = "Corruption", [11713] = "Bane of Agony", [17941] = "Shadow Trance", [18288] = "Amplify Curse",
	[11735] = "Demon Armor", [11689] = "Life Tap", [18881] = "Siphon Life",
	[25296] = "Aspect of the Hawk", [14325] = "Hunter's Mark", [25295] = "Serpent Sting", [14287] = "Arcane Shot",
	[25294] = "Multi-Shot", [2643] = "Multi-Shot", [14271] = "Mongoose Bite", [14266] = "Raptor Strike", [14305] = "Immolation Trap", [1495] = "Mongoose Bite", [13795] = "Immolation Trap", [2974] = "Wing Clip", [2973] = "Raptor Strike",
	[75] = "Auto Shot",
	-- paladin (seals / blessings / Exorcism are looked up early by the tracker)
	[21084] = "Seal of Righteousness", [20375] = "Seal of Command", [21082] = "Seal of the Crusader",
	[19740] = "Blessing of Might", [25780] = "Righteous Fury", [879] = "Exorcism", [2812] = "Holy Wrath",
	[20271] = "Judgement", [26573] = "Consecration", [24275] = "Hammer of Wrath", [20925] = "Holy Shield",
	[10333] = "Holy Strike", [679] = "Holy Strike", [1311649] = "Seal of Fury", [465] = "Devotion Aura", [19742] = "Blessing of Wisdom",
	-- shaman (DoT and totem lists are looked up early by the tracker)
	[8050] = "Flame Shock", [3599] = "Searing Totem", [8071] = "Stoneskin Totem", [8075] = "Strength of Earth Totem", [8512] = "Windfury Totem",
	-- druid (forms, DoTs and stacking debuffs are looked up early by the tracker)
	[5176] = "Wrath", [8921] = "Moonfire", [2912] = "Starfire", [5570] = "Insect Swarm", [24858] = "Moonkin Form",
	[768] = "Cat Form", [1082] = "Claw", [9904] = "Rake", [1079] = "Rip", [31018] = "Ferocious Bite", [1322605] = "Shifting Power",
	[5487] = "Bear Form", [9634] = "Dire Bear Form", [6808] = "Maul", [1735] = "Demoralizing Roar", [779] = "Swipe",
	[1238122] = "Feral Charge", [1328617] = "Lacerate", [414644] = "Lacerate", [407995] = "Primal Bite",
	[8936] = "Regrowth", [774] = "Rejuvenation" }
local mockSpec = "Arms"
function IsShiftKeyDown() return false end
C_Spell = { GetSpellName = function(id) return names[id] end, GetSpellTexture = function(id) return id end }
C_SpecializationInfo = { GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return 71, "Arms" end }
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
UISpecialFrames, SlashCmdList = {}, {}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert = table.insert
GameTooltip = setmetatable({}, { __index = function() return function() end end })
function GameTooltip_Hide() end
ChatFontNormal = {}
local function clean(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function print(...)
	local t = {}
	for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end
	io.write(clean(table.concat(t, " ")), "\n")
end

-- permissive widget mock
local Widget = {}
local function newWidget(kind)
	return setmetatable({ kind = kind, shown = true, ev = {}, scripts = {}, _text = "", w = 440, h = 10 }, Widget)
end
Widget.__index = function(t, k)
	local v = rawget(Widget, k)
	if v then return v end
	if k == "TitleText" or k == "Text" or k == "text" or k == "action" or k:sub(1, 1) == "_" then return nil end
	if k:match("^Create") then return function() return newWidget(k) end end
	return function() end
end
function Widget:RegisterEvent(e) if e:find("COMBAT_LOG") then error("FORBIDDEN") end self.ev[e] = true end
Widget.RegisterUnitEvent = Widget.RegisterEvent
function Widget:UnregisterEvent(e) self.ev[e] = nil end
function Widget:SetScript(n, fn) self.scripts[n] = fn end
function Widget:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Widget:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function Widget:SetShown(v) if v then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown end
function Widget:SetText(t) self._text = t end
function Widget:SetColorTexture(r, g, b, a) self._alpha = a end
function Widget:GetText() return self._text end
function Widget:GetStringWidth() return #tostring(self._text or "") * 7 end
function Widget:SetChecked(v) self.checked = v end
function Widget:GetChecked() return self.checked end
function Widget:GetWidth() return self.w end
function Widget:SetSize(w, h) self.w = w; self.h = h end
function Widget:GetFrameLevel() return 1 end
function Widget:GetFontString() return newWidget("fs") end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 0, -180 end
local frames = {}
function CreateFrame(kind, name)
	local w = newWidget(kind)
	frames[#frames + 1] = w
	if name then _G[name] = w end
	return w
end
UIParent = newWidget("UIParent")
local function fire(e, ...)
	for _, f in ipairs(frames) do
		if f.ev[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end
	end
end

local ns = {}
for _, file in ipairs({ "Core.lua", "Profiles.lua", "Presets.lua", "Priorities.lua", "Watch.lua", "Recorder.lua", "Analyzer.lua", "ABTest.lua", "Versus.lua", "Tracker.lua", "Swing.lua", "Enemies.lua", "Engine.lua", "Healer.lua", "HealAdvisor.lua", "Alerts.lua", "Survival.lua", "Supplies.lua", "TalentPlans.lua", "TalentPicks.lua", "Talents.lua", "TalentOverlay.lua", "Dump.lua", "ProfilesUI.lua", "UI.lua" }) do
	assert(loadfile(dir .. "/" .. file))("RotationBuilder", ns)
end
fire("ADDON_LOADED", "RotationBuilder")
ns.db.supplies.on = false -- (its own section at the end; the watch-row tests count icons)
assert(ns.db.hud.style == "classic" and ns.db.hud.mode == "sequence", "classic step-by-step tracker is the default")
-- (the dynamic priority has its own section below)
fire("PLAYER_ENTERING_WORLD")
print("== level 15 snapshot:", #ns.db.known["Tester-Realm"][15])

-- level up: learn Charge
level = 16
known[#known + 1] = 100
fire("PLAYER_LEVEL_UP")
runTimers()
assert(ns.Profiles.IsNewSpell(100), "Charge should be NEW")

-- pulls with damage + gear
local function pull(label, seq, total)
	SlashCmdList.ROTATIONBUILDER("label " .. label)
	now = 100
	fire("PLAYER_REGEN_DISABLED")
	for i, id in ipairs(seq) do now = 100 + i * 1.6; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
	now = now + 2
	sid = sid + 1
	dmg = total
	fire("PLAYER_REGEN_ENABLED")
	runTimers()
end
ns.db.settings.announce = false
for i = 1, 3 do pull("rend-first", { 772, 1464, 78, 1464, 1464 }, 250 + i) end
ilvl = 30 -- new gear
for i = 1, 3 do pull("slam-spam", { 1464, 1464, 78, 1464, 1464 }, 200 + i) end

local seq, label, dps, n, older = ns.BestSequence(16, 12)
print("== best seq:", label, string.format("%.1f", dps), n, older, table.concat(seq, ","))
assert(label == "slam-spam", "should prefer current-gear pulls")

print("== compare report")
for _, l in ipairs(ns.CompareReport(16)) do print(l) end
print("== last pull")
for _, l in ipairs(ns.LastPullReport()) do print(l) end

-- open editor, create profiles
SlashCmdList.ROTATIONBUILDER("profiles")
local function B(tag) print("BANNER[" .. tag .. "]", ns.ProfilesUI.BannerText()) end
B("no profiles")
assert(ns.ProfilesUI.BannerText():find("Step 1"), "should start at step 1")
local g = ns.Profiles.Create("Guided")
ns.ProfilesUI.Refresh(); B("empty profile")
assert(ns.ProfilesUI.BannerText():find("Step 2") and ns.ProfilesUI.BannerText():find("Statistical pick"), "step 2 / stat pick")
for _, id in ipairs({ 772, 1464 }) do table.insert(ns.Profiles.Get(g).spells, id) end
ns.ProfilesUI.Refresh(); B("has spells")
assert(ns.ProfilesUI.BannerText():find("Step 3"), "step 3 next")
ns.Profiles.SetActive(g); ns.ProfilesUI.Refresh(); B("active")
assert(ns.ProfilesUI.BannerText():find("Step 4"), "step 4 next")
ns.Tracker.Toggle(); B("tracker on")
assert(ns.ProfilesUI.BannerText():find("Ready"), "ready")
ns.Tracker.Toggle()
ns.Profiles.Delete(g)
-- tab switching
ns.UI.SelectTab(1); ns.UI.SelectTab(3); ns.UI.ShowCompare("all"); ns.UI.SelectTab(2)
local a =ns.Profiles.Create("Lvl 10 rotation", { 772, 78 })
ns.Profiles.Get(a).minLevel = 10
local b = ns.Profiles.Create("Lvl 16 rotation", { 772, 1464, 1464 })
ns.Profiles.SetActive(a)
ns.ProfilesUI.Refresh()
print("== active (manual):", ns.Profiles.ActiveName())
SlashCmdList.ROTATIONBUILDER("auto")
assert(ns.Profiles.ActiveName() == "Lvl 16 rotation", "auto should pick lvl 16")
level = 12
assert(ns.Profiles.ActiveName() == "Lvl 10 rotation", "auto should pick lvl 10 at level 12")
level = 16

-- HUD tracking
SlashCmdList.ROTATIONBUILDER("hud")
assert(RotationBuilderHUD:IsShown(), "HUD should show")
local T = ns.Tracker
local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
cast(772); assert(T.step == 2, "step 2 after Rend")
cast(999); assert(T.step == 2, "unrelated cast ignored")
cast(78); assert(T.step == 2, "wrong rotation spell doesn't advance")
cast(1464); cast(1464); assert(T.step == 1, "looped back to 1, got " .. T.step)
ns.Profiles.Get(b).loop = false; T.Refresh()
cast(772); cast(1464); cast(1464); assert(T.finished, "should be finished")
fire("PLAYER_REGEN_ENABLED"); assert(T.step == 1 and not T.finished, "reset on combat end")

-- combat-only visibility
ns.db.hud.combatOnly = true
T.UpdateVisibility()
assert(not RotationBuilderHUD:IsShown(), "hidden out of combat when combat-only")
-- opener cast while hidden counts; a stray cast long before the pull doesn't
now = 500; cast(772); assert(T.step == 2, "opener counted while hidden")
now = 501; fire("PLAYER_REGEN_DISABLED"); assert(T.step == 2, "kept opener progress")
fire("PLAYER_REGEN_ENABLED"); assert(T.step == 1)
now = 600; cast(772); now = 620; fire("PLAYER_REGEN_DISABLED"); assert(T.step == 1, "stale cast reset")
fire("PLAYER_REGEN_ENABLED")
print("  combat-only opener ok")
-- action bar glow follows the current step
ns.db.hud.combatOnly = false; T.UpdateVisibility(); T.Reset()
ActionButton1 = CreateFrame("Button"); ActionButton1.action = 1
ActionButton2 = CreateFrame("Button"); ActionButton2.action = 2
local slots = { [1] = { "spell", 772 }, [2] = { "macro", 7 } }
function GetActionInfo(s) local v = slots[s]; if v then return v[1], v[2] end end
function GetMacroSpell(m) return m == 7 and 1464 or nil end
fire("PLAYER_ENTERING_WORLD")
local function glowing(b) local g = T._glows[b]; return g and g:IsShown() end
T.UpdateGlow(); assert(not glowing(ActionButton1), "no glow out of combat")
UnitAffectingCombat = function() return true end; fire("PLAYER_REGEN_DISABLED")
assert(T.step == 1 and glowing(ActionButton1) and not glowing(ActionButton2), "glow on step-1 button")
cast(772); assert(not glowing(ActionButton1) and glowing(ActionButton2), "glow moves to macro button")
ns.db.hud.glowBars = false; T.UpdateGlow(); assert(not glowing(ActionButton2), "glow off")
ns.db.hud.glowBars = nil; T.Reset(); assert(glowing(ActionButton1))
UnitAffectingCombat = function() return false end; fire("PLAYER_REGEN_ENABLED")
assert(not glowing(ActionButton1), "glow off after combat")
print("  action bar glow ok")
-- glow-only: tracker hidden, glow still follows the rotation in combat
T.Toggle() -- user hides the tracker (glow stays)
assert(not RotationBuilderHUD:IsShown(), "HUD hidden")
UnitAffectingCombat = function() return true end; fire("PLAYER_REGEN_DISABLED")
assert(glowing(ActionButton1), "glow-only: step 1 glows with HUD hidden")
cast(772); assert(T.step == 2 and glowing(ActionButton2), "glow-only: follows casts")
ns.db.hud.glowBars = false; T.UpdateGlow(); assert(not glowing(ActionButton2), "both off: nothing")
cast(1464); assert(T.step == 2, "both off: not tracking")
ns.db.hud.glowBars = nil; T.Toggle() -- show it again
UnitAffectingCombat = function() return false end; fire("PLAYER_REGEN_ENABLED"); T.Refresh()
print("  glow-only mode ok")

-- secret cast doesn't advance or error
issecretvalue = function(v) return v == "SECRET" end
ns.db.hud.combatOnly = false; T.UpdateVisibility()
cast("SECRET"); assert(T.step == 1)
issecretvalue = nil

-- back to the report view
SlashCmdList.ROTATIONBUILDER("status")

------------------------------------------------------------------ presets
print("== presets")
for _, n in ipairs(ns.Profiles.List()) do ns.Profiles.Delete(n) end
ns.Profiles.SetAuto(false)
ns.UI.SelectTab(2)
print("BANNER[empty list]", ns.ProfilesUI.BannerText())
assert(ns.ProfilesUI.BannerText():find("Add suggested"), "step 1 suggests presets")
local added, skipped, missing = ns.Presets.Install()
print("added", added, "skipped", skipped, "missing ids", table.concat(missing, ","))
assert(added == 12 and #missing == 1, "12 presets, Bloodthirst x2 unknown in mock")
for _, def in ipairs(ns.Presets.WARRIOR) do
	assert(def.spells[1] ~= 6673, def.name .. ": no opener starts with Battle Shout (no Rage at the pull)")
end
ns.Profiles.SetAuto(true)
level = 16
print("auto at 16 (Arms):", ns.Profiles.ActiveName())
assert(ns.Profiles.ActiveName() == "Charge, Rend, Overpower", "level 16: " .. tostring(ns.Profiles.ActiveName()))

-- auto-switch on, looking at a rotation it isn't using right now: nothing
-- nudges you to "Use this one" (that would turn auto-switch off)
do
	local PUI = ns.ProfilesUI
	PUI.Select("Charge & Rend")
	assert(PUI.GlowTarget() ~= PUI.UseButton(), "auto on: Use this one must not glow")
	assert(not PUI.BannerText():find("Use this one"), "auto on: banner doesn't push Use this one: " .. PUI.BannerText())
	ns.db.hud.shown = true
	PUI.Refresh()
	print("BANNER[auto, other rotation]", PUI.BannerText())
	assert(PUI.BannerText():find("auto%-switch is using") and PUI.GlowTarget() == nil, "explains auto-switch, nothing glows")
	assert(ns.Profiles.AutoEnabled(), "auto-switch still on")
	-- a rotation with no starting level: step 3 asks for the level, not Use this one
	local mine = ns.Profiles.Create("Mine", { 78 })
	ns.Profiles.Get(mine).minLevel = nil
	PUI.Select(mine)
	assert(PUI.BannerText():find("Starts at level") and PUI.GlowTarget() ~= PUI.UseButton(), "no level: set the level")
	ns.Profiles.Delete(mine)
	ns.db.hud.shown = false
	-- auto-switch off: Use this one is the way to pick it
	ns.Profiles.SetAuto(false)
	PUI.Select("Charge & Rend")
	assert(PUI.GlowTarget() == PUI.UseButton(), "auto off: Use this one glows")
	ns.Profiles.SetAuto(true)
end
level = 45
print("auto at 45 (Arms):", ns.Profiles.ActiveName())
assert(ns.Profiles.ActiveName() == "Arms: Mortal Strike", "spec-specific at 45")
C_SpecializationInfo.GetSpecializationInfo = function() return 73, "Protection" end
level = 17
print("auto at 17 (Protection):", ns.Profiles.ActiveName())
assert(ns.Profiles.ActiveName() == "Prot: Shield Block", "prot preset at 17")
C_SpecializationInfo.GetSpecializationInfo = function() return 71, "Arms" end
level = 16
local a2, s2 = ns.Presets.Install()
assert(a2 == 0 and s2 == 12, "re-install skips existing")
for _, def in ipairs(ns.Presets.WARRIOR) do
	for _, id in ipairs(def.spells) do assert(id ~= 2687, def.name .. ": no Bloodrage step") end
end

-- an installed copy under the old name, with Bloodrage in the opener, is
-- renamed and brought up to date (and stays the active one)
ns.Profiles.SetAuto(false)
ns.Profiles.Rename("Charge, Rend, Overpower", "Charge, Bloodrage, Rend")
ns.Profiles.SetActive("Charge, Bloodrage, Rend")
local cbr = ns.Profiles.Get("Charge, Bloodrage, Rend")
wipe(cbr.spells); for _, id in ipairs({ 100, 2687, 772, 6673, 5308, 7384, 78 }) do cbr.spells[#cbr.spells + 1] = id end
cbr.loopFrom = 3
assert(ns.Presets.Upgrade() >= 2, "renamed + upgraded")
assert(not ns.Profiles.Get("Charge, Bloodrage, Rend") and ns.Profiles.Get("Charge, Rend, Overpower") == cbr, "renamed")
assert(cbr.spells[2] == 402927 and cbr.spells[3] == 772 and #cbr.spells == 7 and cbr.loopFrom == 2, "Bloodrage step removed, Victory Rush in")
assert(ns.Profiles.ActiveName() == "Charge, Rend, Overpower", "still the active rotation")
-- the even older version (Battle Shout first) upgrades too
wipe(cbr.spells); for _, id in ipairs({ 6673, 100, 2687, 772, 78 }) do cbr.spells[#cbr.spells + 1] = id end
assert(ns.Presets.Upgrade() >= 1 and cbr.spells[1] == 100 and cbr.loopFrom == 2, "old preset upgraded")
-- an edited copy is left alone
local mr = ns.Profiles.Get("Arms: Mortal Strike")
wipe(mr.spells); for _, id in ipairs({ 6673, 12294 }) do mr.spells[#mr.spells + 1] = id end
ns.Presets.Upgrade()
assert(mr.spells[1] == 6673 and #mr.spells == 2, "edited preset untouched")
-- an Arms: Slam installed with the classic Slam (1464, no such spell on
-- Forever) becomes Forever's Slam, with Victory Rush and Spearing Strike
local slam = ns.Profiles.Get("Arms: Slam")
wipe(slam.spells); for _, id in ipairs({ 100, 772, 6673, 5308, 7384, 1464, 78 }) do slam.spells[#slam.spells + 1] = id end
local oldName = names[1464]; names[1464] = nil; ns.nameCache = nil
ns.Presets.Upgrade()
names[1464] = oldName; ns.nameCache = nil
assert(slam.spells[2] == 402927 and slam.spells[8] == 1240193 and #slam.spells == 9,
	"classic Slam copy upgraded, got " .. table.concat(slam.spells, ","))
ns.Profiles.SetAuto(true)

-- opener plays once, then the repeating part loops.
-- Charge | Rend, Battle Shout, Execute, Overpower, Heroic Strike
-- (the tracker's mechanics, so without the Victory Rush step)
do
	local cro = ns.Profiles.Get("Charge, Rend, Overpower")
	assert(cro.spells[2] == 402927, "Victory Rush is step 2")
	table.remove(cro.spells, 2)
end
ns.db.hud.shown = false
ns.Tracker.Toggle()
local T = ns.Tracker
local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
for _, id in ipairs({ 100, 772 }) do cast(id) end
assert(T.step == 3, "after Charge + Rend at Battle Shout, got " .. T.step)
cast(6673); assert(T.step == 4, "no usability API: Execute shown, got " .. T.step)
cast(5308); cast(7384); cast(78)
assert(T.step == 2, "HS loops back to step 2 (repeat part), got " .. T.step)

-- the game's "can't use that now" skips procs/stance steps; lacking Rage waits
local usable = { Execute = false, Overpower = false }
local noRage = {}
C_Spell.IsSpellUsable = function(name)
	if usable[name] == nil then return not noRage[name], noRage[name] or false end
	return usable[name], false
end
local playerBuffs = {}
local targetAura = UnitAura
UnitAura = function(u, i, f) if u == "player" then return playerBuffs[i] end return targetAura(u, i, f) end
cast(772); assert(T.step == 3, "Battle Shout is down: shown, got " .. T.step)
cast(6673); assert(T.step == 6, "Execute/Overpower not usable: skipped to HS, got " .. T.step)
noRage["Heroic Strike"] = true
fire("SPELL_UPDATE_USABLE"); assert(T.step == 6, "out of Rage: waits on HS, got " .. T.step)
noRage["Heroic Strike"] = nil
cast(7384); assert(T.step == 6, "proc pressed out of order doesn't move the tracker")
cast(78); assert(T.step == 2, "loop back to Rend, got " .. T.step)
playerBuffs[1] = "Battle Shout"
usable.Execute = true
cast(772); assert(T.step == 4, "Battle Shout up: skipped to Execute (now usable), got " .. T.step)
usable.Execute = false
fire("SPELL_UPDATE_USABLE"); assert(T.step == 6, "Execute faded: moves on to HS, got " .. T.step)
C_Spell.IsSpellUsable, UnitAura = nil, targetAura
fire("PLAYER_REGEN_ENABLED"); assert(T.step == 1, "combat end restarts opener")

-- a step still on cooldown at the next pull is skipped (Charge, 15 s)
local cds = {}
C_Spell.GetSpellCooldown = function(name)
	local c = cds[name]
	return c and { startTime = c[1], duration = c[2], isEnabled = true } or { startTime = 0, duration = 0, isEnabled = true }
end
cds["Charge"] = { now - 5, 15 }
fire("SPELL_UPDATE_COOLDOWN"); assert(T.step == 2, "Charge on cooldown: skipped to Rend, got " .. T.step)
-- the global cooldown alone doesn't count
cds["Charge"] = { now, 1.5 }
fire("SPELL_UPDATE_COOLDOWN"); assert(T.step == 1, "GCD only: Charge still shown, got " .. T.step)
-- almost ready (under a second): wait for it
cds["Charge"] = { now - 14.5, 15 }
fire("SPELL_UPDATE_COOLDOWN"); assert(T.step == 1, "nearly ready: waits, got " .. T.step)
-- goes on cooldown while waiting on it: move on
cds["Charge"] = { now, 15 }
fire("SPELL_UPDATE_COOLDOWN"); assert(T.step == 2, "cooldown started: moves on, got " .. T.step)
C_Spell.GetSpellCooldown = nil
fire("PLAYER_REGEN_ENABLED")

-- before the pull: Defensive Stance skips Charge; Battle Stance brings it back
local chargeOk = false
C_Spell.IsSpellUsable = function(name) if name == "Charge" then return chargeOk, false end return true, false end
ns.Tracker.Reset(); assert(T.step == 2, "Defensive Stance: Charge skipped, got " .. T.step)
chargeOk = true
fire("UPDATE_SHAPESHIFT_FORM"); assert(T.step == 1, "Battle Stance: back to Charge, got " .. T.step)
chargeOk = false
fire("UPDATE_SHAPESHIFT_FORM"); assert(T.step == 2, "back to Defensive: skipped again, got " .. T.step)
-- once you've started the rotation it no longer jumps back
chargeOk = true
fire("UPDATE_SHAPESHIFT_FORM"); cast(100); assert(T.step == 2 and not T.untouched, "Charge cast: on to Rend")
fire("SPELL_UPDATE_USABLE"); assert(T.step == 2, "started: stays put, got " .. T.step)
C_Spell.IsSpellUsable = nil
fire("PLAYER_REGEN_ENABLED")
ns.Tracker.Toggle()


------------------------------------------------------------------ statistics
print("== statistical pick")
level = 20
-- 8 fights: opener Charge, Rend; then a mix of Slam/HS. More Slam -> more DPS.
local mixes = {
	{ 1464, 1464, 1464, 78 }, { 1464, 1464, 78, 1464 }, { 1464, 78, 1464, 1464 }, { 1464, 1464, 1464, 1464 },
	{ 78, 78, 1464, 78 }, { 78, 78, 78, 1464 }, { 78, 78, 78, 78 }, { 78, 1464, 78, 78 },
}
for i, mix in ipairs(mixes) do
	local seq = { 100, 772 }
	local slams = 0
	for _, id in ipairs(mix) do seq[#seq + 1] = id; if id == 1464 then slams = slams + 1 end end
	pull("mixed-" .. (i % 2), seq, 150 + slams * 30 + i)
end
local rec, why = ns.StatRecommendation(20)
assert(rec, why)
local names2 = {}
for i, id in ipairs(rec.spells) do names2[#names2 + 1] = (i == rec.loopFrom and "| " or "") .. ns.SpellName(id) end
print("stat pick:", table.concat(names2, " > "), "loopFrom", rec.loopFrom, "n", rec.n)
assert(rec.spells[1] == 100 and rec.spells[2] == 772 and rec.loopFrom == 3, "opener Charge > Rend")
local slamCount, hsCount = 0, 0
for i = rec.loopFrom, #rec.spells do
	if rec.spells[i] == 1464 then slamCount = slamCount + 1 elseif rec.spells[i] == 78 then hsCount = hsCount + 1 end
end
assert(slamCount >= hsCount and slamCount > 0, "Slam weighted at least as much as HS")
for _, l in ipairs(rec.lines) do print(l) end
print("== compare report tail")
local rep = ns.CompareReport(20)
for i = math.max(1, #rep - 9), #rep do print(rep[i]) end
local rec5 = ns.StatRecommendation(3)
assert(not rec5, "too few fights -> nil")
------------------------------------------------------------------ warlock
print("== warlock")
function UnitClass() return "Warlock", "WARLOCK" end
C_SpecializationInfo.GetSpecializationInfo = function() return 1, mockSpec end
mockSpec = "No spec"
ns.UI.SelectTab(2)
print("BANNER[warlock empty]", ns.ProfilesUI.BannerText())
assert(ns.ProfilesUI.BannerText():find("Add suggested"), "warlock sees suggested")
local wa, ws, wm = ns.Presets.Install()
print("warlock added", wa, "missing", #wm)
assert(wa == 8 and #wm == 0)
ns.Profiles.SetAuto(true)
local function at(lvl, spec) level = lvl; mockSpec = spec; return ns.Profiles.ActiveName() end
for _, c in ipairs({ { 3, "No spec" }, { 6, "No spec" }, { 16, "No spec" }, { 16, "Affliction" }, { 32, "Affliction" },
	{ 32, "Destruction" }, { 32, "Demonology" }, { 45, "Affliction" }, { 45, "Destruction" } }) do
	print(string.format("  level %2d %-12s -> %s", c[1], c[2], at(c[1], c[2])))
end
assert(at(16, "Affliction") == "DoTs & Wand")
assert(at(32, "Affliction") == "Affliction: Siphon Life")
assert(at(45, "Destruction") == "Destruction: Incinerate")
-- talents not taken: Siphon Life / Wrack unknown -> fall back
local unknown = { [18265] = true, [1316697] = true }
IsPlayerSpell = function(id) return not unknown[id] end
assert(at(32, "Affliction") == "DoTs & Wand", "skips Siphon Life without talent: " .. tostring(at(32, "Affliction")))
assert(at(45, "Affliction") == "DoTs & Wand")
local miss = ns.Profiles.MissingSpells(ns.Profiles.Get("Affliction: Siphon Life"))
assert(#miss == 1 and miss[1] == 18265)
unknown[1316697] = nil; unknown[18265] = nil
assert(at(51, "Affliction") == "Affliction: Wrack")
assert(at(40, "Affliction") == "Affliction: Wrack", "Wrack from 40 (RotationBuilder's build)")
assert(at(39, "Affliction") == "Affliction: Siphon Life", "Wrack waits for level 40")
-- an install from when Wrack waited for 51 moves to 40; Amplify Curse joins it
do
	local wr = ns.Profiles.Get("Affliction: Wrack")
	wr.minLevel = 51
	wr.spells = { 980, 172, 18265, 1316697 }
	ns.Presets.Upgrade()
	assert(wr.minLevel == 40, "old Wrack level upgraded: " .. tostring(wr.minLevel))
	assert(wr.spells[1] == 18288 and #wr.spells == 5, "Amplify Curse added to an unedited Wrack")
end
IsPlayerSpell = nil
print("  talent gating ok")
-- druid: Cat and Bear are both Feral, so the rotation follows the form
print("== druid")
do
	UnitClass = function() return "Druid", "DRUID" end
	local form -- the active form's spell ID, nil in caster form
	GetNumShapeshiftForms = function() return 2 end
	GetShapeshiftFormInfo = function(i)
		local id = (i == 1) and 5487 or 768
		return "icon", form == id, true, id
	end
	IsPlayerSpell = function() return true end
	local da, _, dm = ns.Presets.Install()
	assert(da == 14 and #dm == 0, "druid presets: " .. tostring(da) .. " added, " .. #dm .. " missing")
	ns.Profiles.SetAuto(true)
	local function at(lvl, spec) level = lvl; mockSpec = spec; return ns.Profiles.ActiveName() end
	assert(at(12, "No spec") == "Moonfire & Wrath", "caster form at 12")
	form = 5487
	assert(at(12, "No spec") == "Bear: Maul", "Bear Form at 12: the Bear rotation, got " .. tostring(at(12, "No spec")))
	assert(at(32, "Feral") == "Bear: Feral Charge", "in Bear Form, Bear beats a higher-level Cat rotation")
	form = 768
	assert(at(20, "Feral") == "Cat: Claw & Rip", "Cat at 20, got " .. tostring(at(20, "Feral")))
	assert(at(32, "Feral") == "Cat: Ferocious Bite", "Cat at 32")
	form = nil
	assert(at(32, "Feral") == "Cat: Ferocious Bite", "caster form: Cat (its first step shifts you)")
	assert(at(40, "Balance") == "Balance: Moonkin", "Balance at 40")
	assert(ns.Profiles.Get("Bear: Maul").form == "bear", "installed with its form")
	-- a form step is done while you're in that form
	form = 768; assert(ns.Tracker.BuffUp(768), "in Cat Form: the Cat Form step is skipped")
	form = nil; assert(not ns.Tracker.BuffUp(768), "caster form: shift into Cat")
	form = 5487; assert(not ns.Tracker.BuffUp(768), "Bear Form: Cat Form is still to do")
	-- Lacerate stacks to 5: never a DoT to wait on; Rip and Rake are
	assert(not ns.Tracker.IsDot(1328617) and ns.Tracker.IsDot(1079) and ns.Tracker.IsDot(9904), "Lacerate stacks, Rip waits")
	-- survival: heals show in a form (you shift out to cast them)
	assert(ns.Survival.LADDER.DRUID[1].shift and ns.Survival.LADDER.DRUID[2].id == 774, "druid survival ladder")
	form = nil
	GetNumShapeshiftForms, GetShapeshiftFormInfo, IsPlayerSpell = nil, nil, nil
	UnitClass = function() return "Warlock", "WARLOCK" end
	mockSpec = "Affliction"
	print("  druid forms ok")
end
-- known-only view when the window is closed, all steps when it's open
do
	local T = ns.Tracker
	local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
	level = 32; mockSpec = "Affliction"
	IsPlayerSpell = function(id) return id ~= 18265 end -- no Siphon Life talent
	ns.db.hud.shown = true; ns.db.hud.combatOnly = false
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive("Affliction: Siphon Life")
	if ns.UI.IsOpen() then ns.UI.Toggle() end
	T.Refresh()
	assert(#T.seq == 3 and T.loopFrom == 1, "closed: 3 known steps, got " .. #T.seq)
	UnitAffectingCombat = function() return true end -- mid-fight: keep place
	ns.UI.Toggle(); assert(ns.UI.IsOpen())
	assert(#T.seq == 4 and T.unknown[3], "open: all 4 steps, step 3 dimmed")
	cast(980); cast(172); assert(T.step == 4, "skips unknown Siphon Life, got " .. T.step)
	ns.UI.Toggle(); assert(not ns.UI.IsOpen())
	assert(#T.seq == 3 and T.step == 3, "closing keeps place (on Shoot), got " .. T.step)
	IsPlayerSpell = nil
	print("  open/closed views ok")
	UnitAffectingCombat = function() return false end
	-- learning a spell out of combat restarts at step 1 (new spell is next, not "done")
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive("Bolt & Burn"); level = 2
	IsPlayerSpell = function(id) return id ~= 348 end -- Immolate not bought yet
	ns.knownByName = nil; T.Refresh()
	assert(#T.seq == 1 and T.seq[1] == 686, "only Shadow Bolt before training")
	cast(686)
	IsPlayerSpell = nil; fire("SPELLS_CHANGED")
	assert(#T.seq == 2 and T.step == 1 and T.seq[1] == 348, "Immolate is the next cast, got step " .. T.step)
	print("  learn out of combat ok")
	-- DoT-aware loop: Shadow Bolt until Immolate drops, then Immolate again
	ns.Profiles.Get("Bolt & Burn").loopFrom = 2 -- as added by an older version
	assert(ns.Presets.Upgrade() >= 1 and ns.Profiles.Get("Bolt & Burn").loopFrom == 1, "preset upgraded to loop from 1")
	T.Refresh(); mockTarget = true
	cast(348); assert(T.step == 2, "Immolate -> Shadow Bolt")
	mockAuras = { "Immolate" }
	cast(686); assert(T.step == 2, "Immolate still up: Shadow Bolt again, got " .. T.step)
	cast(686); assert(T.step == 2)
	mockAuras = {}
	cast(686); assert(T.step == 1, "Immolate dropped: back to Immolate, got " .. T.step)
	mockAuras = { "Immolate" }; fire("UNIT_AURA", "target")
	assert(T.step == 2, "re-applied (seen via aura event): move on")
	mockTarget, mockAuras = false, {}
	print("  dot-aware loop ok")
	-- debuffs hidden by the client: time the DoT instead (Immolate 15s)
	issecretvalue = function(v) return v == "SECRET" end
	T.Reset(); mockTarget = true; mockAuras = { "SECRET" }
	now = 1000; cast(348); assert(T.step == 2)
	now = 1002; cast(686); assert(T.step == 2, "timer: Immolate still up at 2s, got " .. T.step)
	now = 1010; cast(686); assert(T.step == 2, "still up at 10s")
	assert(T.auraMode == "timer")
	now = 1016; cast(686); assert(T.step == 1, "timer: Immolate due at 16s, got " .. T.step)
	fire("PLAYER_REGEN_ENABLED")
	mockTarget, mockAuras = false, {}
	issecretvalue = nil
	print("  dot timer fallback ok")
	-- casts move the tracker on when they START; interrupts undo it
	local function start(id, g, castTime)
		UnitCastingInfo = function() return "x", "", 0, now * 1000, (now + castTime) * 1000 end
		fire("UNIT_SPELLCAST_START", "player", g, id)
	end
	local function land(id, g) UnitCastingInfo = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", g, id) end
	issecretvalue = function(v) return v == "SECRET" end
	T.Reset(); mockTarget = true; mockAuras = { "SECRET" } -- timer mode
	now = 2000; start(348, "c1", 2); assert(T.step == 2, "moves on as Immolate starts")
	now = 2002; land(348, "c1"); assert(T.step == 2, "no double move when it lands")
	start(686, "c2", 1.7); assert(T.step == 2, "Shadow Bolt start: Immolate up, bolt again")
	fire("UNIT_SPELLCAST_INTERRUPTED", "player", "c2", 686); assert(T.step == 2, "interrupt restores")
	now = 2005; start(686, "c3", 1.7); land(686, "c3")
	-- Immolate landed at 2002 (lasts to 2017) and is due again with < 2 s left
	-- (from 2015). At 2013.5 it has 3.5 s left, but the bolt started then lands
	-- at 2015.2, inside the refresh window, so Immolate is next.
	now = 2013.5; start(686, "c4", 1.7); assert(T.step == 1, "look-ahead: Immolate due when this bolt lands, got " .. T.step)
	T.Reset() -- (sanity) without a cast in progress, still up at 2013.5
	assert(T.step == 2, "still up at 2013.5 without look-ahead")
	now = 2015.5; T.Reset()
	assert(T.step == 1, "under 2 s left: refresh due, got " .. T.step)
	fire("PLAYER_REGEN_ENABLED"); issecretvalue = nil; mockTarget, mockAuras = false, {}
	print("  cast-start timing ok")

	-- item version
	local GRENADE, GSPELL = 4390, 4068
	local count = 5
	GetItemSpell = function(i) if i == GRENADE then return "Iron Grenade", GSPELL end end
	GetItemCount = function(i) return i == GRENADE and count or 0 end
	GetItemInfo = function(i) if i == GRENADE then return "Iron Grenade", nil, nil, 35, 0 end end
	GetItemInfoInstant = function(i) if i == GRENADE then return i, "", "", "", 0, 7, 2 end end
	GetItemIcon = function() return 133713 end
	C_Container = { GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
		GetContainerItemID = function(b, s) return (b == 0 and s == 1) and GRENADE or nil end }
	names[GSPELL] = "Iron Grenade"
	level = 16
	local name, used = ns.Presets.MakeItemVersion("DoTs & Wand")
	assert(name == "DoTs & Wand + items" and used[1] == "Iron Grenade", tostring(name) .. " " .. tostring(used))
	local p = ns.Profiles.Get(name)
	assert(p.spells[1] == -GRENADE and p.spells[2] == 980 and p.loopFrom == 2, "grenade opener, then the loop")
	ns.Profiles.SetAuto(true)
	assert(ns.Profiles.ActiveName() == name, "auto prefers item version: " .. tostring(ns.Profiles.ActiveName()))
	T.Refresh()
	cast(GSPELL); assert(T.step == 2, "grenade throw advances")
	count = 0; fire("BAG_UPDATE_DELAYED")
	assert(ns.Profiles.ActiveName() == "DoTs & Wand", "falls back when out of grenades")
	print("  item version ok")
end
-- warrior profiles untouched (stored per class)
function UnitClass() return "Warrior", "WARRIOR" end
assert(ns.Profiles.Get("Charge, Rend, Overpower"), "warrior presets still there")

------------------------------------------------------------------ hunter
print("== hunter")
function UnitClass() return "Hunter", "HUNTER" end
for id, n in pairs({ [75] = "Auto Shot", [2973] = "Raptor Strike", [1978] = "Serpent Sting", [3044] = "Arcane Shot",
	[1130] = "Hunter's Mark", [13165] = "Aspect of the Hawk", [2643] = "Multi-Shot", [19434] = "Aimed Shot",
	[3045] = "Rapid Fire", [1293241] = "Summon Hawk", [19577] = "Intimidation", [19574] = "Bestial Wrath" }) do
	names[id] = n
end
local ha, hs, hm = ns.Presets.Install()
print("hunter added", ha, "missing", table.concat(hm, ","))
assert(ha == 8 and #hm == 0, "8 hunter presets")
-- learned spells decide the pick; Aimed Shot / Rapid Fire are optional
local hunterKnows = {}
IsPlayerSpell = function(id) return hunterKnows[id] or false end
ns.knownByName = nil
for _, id in ipairs({ 75, 2973, 1978, 3044, 1130, 13165, 2643 }) do hunterKnows[id] = true end
known = {} -- nothing to find by name either
mockSpec = "No spec"
level = 20
print("hunter 20, no Aimed Shot / Rapid Fire:", ns.Profiles.ActiveName())
assert(ns.Profiles.ActiveName() == "Sting & Arcane", "optional steps don't block auto-switch")
mockSpec = "Beast Mastery"
level = 26
assert(ns.Profiles.ActiveName() == "Sting & Arcane", "BM without the Summon Hawk talent: stays on Sting & Arcane")
hunterKnows[1293241] = true
print("hunter 26 BM with Summon Hawk:", ns.Profiles.ActiveName())
assert(ns.Profiles.ActiveName() == "BM: Summon Hawk")
level = 40
hunterKnows[19577], hunterKnows[19574] = true, true
assert(ns.Profiles.ActiveName() == "BM: Bestial Wrath")
assert(#ns.Profiles.MissingSpells(ns.Profiles.Get("BM: Bestial Wrath")) == 0)
-- Icy Veins: Multi-Shot is for cleave/AoE, so it's an area spell (2+ enemies)
assert(ns.Enemies.IsAoe(2643) and ns.Enemies.IsAoe(25294), "Multi-Shot is an area spell")
-- priest: Smite presets; an empty rotation you made never wins auto-switch
function UnitClass() return "Priest", "PRIEST" end
for id, n in pairs({ [585] = "Smite", [589] = "Shadow Word: Pain", [8092] = "Mind Blast", [14914] = "Holy Fire",
	[2944] = "Devouring Plague", [402174] = "Penance" }) do
	names[id] = n
end
ns.Profiles.Create("Level 22 Healer", {})
ns.Profiles.Get("Level 22 Healer").minLevel = 22
local pa = ns.Presets.Install()
assert(pa == 5, "5 priest presets, got " .. tostring(pa))
ns.knownByName = nil
for _, id in ipairs({ 585, 589, 8092, 14914, 2944 }) do hunterKnows[id] = true end
mockSpec = "Holy"
level = 27
assert(ns.Profiles.ActiveName() == "Holy Fire & Smite", "priest 27: Holy Fire & Smite, not the empty one, got "
	.. tostring(ns.Profiles.ActiveName()))
level = 50
assert(ns.Profiles.ActiveName() == "Holy Fire & Smite", "no Penance yet: stays")
hunterKnows[402174] = true
assert(ns.Profiles.ActiveName() == "Holy: Penance", "Penance learned: Holy: Penance")
IsPlayerSpell = nil
ns.knownByName = nil
mockSpec = "Arms"
function UnitClass() return "Warrior", "WARRIOR" end
print("  hunter ok")

------------------------------------------------------------------ shaman
print("== shaman")
do
	function UnitClass() return "Shaman", "SHAMAN" end
	for id, n in pairs({ [403] = "Lightning Bolt", [8042] = "Earth Shock", [8050] = "Flame Shock", [421] = "Chain Lightning",
		[3599] = "Searing Totem", [8071] = "Stoneskin Totem", [8075] = "Strength of Earth Totem", [8512] = "Windfury Totem",
		[17364] = "Stormstrike", [16166] = "Elemental Mastery", [324] = "Lightning Shield",
		[8232] = "Windfury Weapon", [8024] = "Flametongue Weapon", [8033] = "Frostbrand Weapon", [8017] = "Rockbiter Weapon" }) do
		names[id] = n
	end
	local sa, _, sm = ns.Presets.Install()
	print("shaman added", sa, "missing", table.concat(sm, ","))
	assert(sa == 8 and #sm == 0, "8 shaman presets")
	local knows = {}
	IsPlayerSpell = function(id) return knows[id] or false end
	ns.knownByName = nil
	known = {}
	mockSpec = "No spec"
	-- totems sit inside the repeating part, so one that runs out mid-fight comes back
	for _, def in ipairs(ns.Presets.SHAMAN) do
		for i, id in ipairs(def.spells) do
			if ns.Tracker.TotemInfo and ns.Tracker.TotemInfo(id) or ({ [3599] = 1, [8071] = 1, [8075] = 1, [8512] = 1 })[id] then
				assert(i >= (def.loopFrom or 1), def.name .. ": totem step " .. i .. " is outside the loop")
			end
		end
	end
	for _, id in ipairs({ 403, 8042, 8071 }) do knows[id] = true end
	level = 6
	assert(ns.Profiles.ActiveName() == "Bolt, Stoneskin & Shock", "level 6: Bolt, Stoneskin & Shock")
	for _, id in ipairs({ 8050, 3599, 8075 }) do knows[id] = true end
	level = 12
	assert(ns.Profiles.ActiveName() == "Searing & Flame Shock", "level 12: Searing & Flame Shock")
	mockSpec = "Enhancement"
	level = 26
	assert(ns.Profiles.ActiveName() == "Enhancement: Shocks", "26 without Stormstrike: Shocks")
	knows[17364] = true
	assert(ns.Profiles.ActiveName() == "Enhancement: Stormstrike", "Stormstrike learned at 25+: Enhancement: Stormstrike")
	knows[17364] = nil
	assert(ns.Enemies.IsAoe(408341) and ns.Enemies.IsAoe(10587), "Fire Nova and Magma Totem are area spells")
	level = 34
	knows[8512] = true
	print("shaman 34 Enhancement:", ns.Profiles.ActiveName())
	assert(ns.Profiles.ActiveName() == "Enhancement: Windfury", "Stormstrike is optional")
	mockSpec = "Elemental"
	knows[421] = true
	assert(ns.Profiles.ActiveName() == "Elemental: Chain Lightning", "Elemental Mastery is optional")
	-- Flame Shock is a DoT; the shield and imbues are watched, not steps
	assert(ns.Tracker.IsDot(8050), "Flame Shock is a DoT")
	assert(ns.Watch.IsWatched(324) and ns.Watch.IsWatched(8017), "Lightning Shield and imbues are watched")
	-- Strength of Earth: only in a group or against an elite or boss
	do
		local class = "normal"
		local oldGroup, oldClass, oldExists = IsInGroup, UnitClassification, UnitExists
		local target = true
		UnitExists = function(u) if u == "target" then return target end return oldExists(u) end
		UnitClassification = function() return class end
		IsInGroup = function() return false end
		local entry = { id = 8075, w = 84, kind = "totem", slot = 2, dur = 300 }
		local function why()
			return ns.Engine._Evaluate({ id = 8075, name = "Strength of Earth Totem", kind = "totem", entry = entry }, { combat = true, target = true }).why
		end
		assert(ns.Tracker.NotWorth(8075), "solo on a normal mob: skipped")
		assert(why() == "only in a group or on an elite", "priority list skips it too")
		assert(not ns.Tracker.NotWorth(3599) and not ns.Tracker.NotWorth(8071), "Searing and Stoneskin aren't affected")
		for _, c in ipairs({ "elite", "rareelite", "worldboss" }) do
			class = c
			assert(not ns.Tracker.NotWorth(8075), c .. ": wanted")
			assert(why() ~= "only in a group or on an elite", c .. ": priority list wants it")
		end
		class = "rare"
		assert(ns.Tracker.NotWorth(8075), "a plain rare: skipped")
		class = {}
		local oldR = ns.Readable
		ns.Readable = function(v) return v ~= class and oldR(v) end
		assert(not ns.Tracker.NotWorth(8075), "hidden: not skipped")
		ns.Readable = oldR
		class, target = "normal", false
		assert(ns.Tracker.NotWorth(8075), "solo, no target: skipped")
		IsInGroup = function() return true end
		assert(not ns.Tracker.NotWorth(8075), "grouped: wanted")
		-- the real tracker, Enhancement: Shocks after Searing Totem
		target, level, mockSpec = true, 21, "Enhancement"
		knows[8512] = nil
		GetTotemInfo = function(slot) return slot == 1 end
		local function step()
			ns.Tracker.Refresh()
			return ns.SpellName(ns.Tracker.seq[ns.Tracker.step])
		end
		IsInGroup = function() return false end
		-- your own opener: casts out of order count, nothing gets stuck
		do
			local T, down = ns.Tracker, false
			local g = 0
			local function at() return ns.SpellName(T.seq[T.step]) end
			local function cast(id, sec)
				now = now + (sec or 2); g = g + 1
				fire("UNIT_SPELLCAST_SUCCEEDED", "player", "follow" .. g, id)
				return at()
			end
			GetTotemInfo = function(slot) return slot == 1 and down end
			fire("PLAYER_REGEN_ENABLED")
			assert(step() == "Flame Shock", "pull with Flame Shock")
			for _, id in ipairs(T._Upcoming(3)) do assert(id ~= 8075, "solo: Strength of Earth isn't shown as coming up either") end
			assert(cast(8050) == "Searing Totem", "then Searing Totem, got " .. at())
			down = true
			assert(cast(3599) == "Earth Shock", "solo: then Earth Shock (Flame Shock is ticking), got " .. at())
			-- cast past Searing: dropped for this fight
			down = false
			fire("PLAYER_REGEN_ENABLED"); step(); cast(8050)
			assert(cast(8042) ~= "Searing Totem" and T.Passed(3599), "Earth Shock instead: Searing is dropped")
			assert(cast(8050) ~= "Searing Totem", "and it stays dropped")
			cast(3599)
			assert(not T.Passed(3599), "cast after all: it counts again")
			fire("PLAYER_REGEN_ENABLED")
			-- totem first, then the shock
			step(); down = true
			assert(cast(3599) == "Flame Shock", "Searing first: Flame Shock next, got " .. at())
			fire("PLAYER_REGEN_ENABLED")
			assert(not next(T.passed), "a new fight starts clean")
			-- other classes still flash and wait
			local oldUC = UnitClass
			UnitClass = function() return "Warrior", "WARRIOR" end
			assert(not T.Follows(), "only shamans follow, for now")
			UnitClass = oldUC
			GetTotemInfo = function(slot) return slot == 1 end
			-- a saved copy in the old order is brought up to date
			local prof = ns.Profiles.Get("Enhancement: Shocks")
			wipe(prof.spells)
			for i, id in ipairs({ 3599, 8075, 8050, 8042 }) do prof.spells[i] = id end
			ns.Presets.Upgrade()
			assert(prof.spells[1] == 8050 and prof.spells[2] == 3599 and prof.spells[4] == 8042, "old order updated")
		end
		local solo = step()
		class = "elite"
		step()
		now = now + 5
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "elite1", 8050)
		local elite = ns.SpellName(ns.Tracker.seq[ns.Tracker.step])
		fire("PLAYER_REGEN_ENABLED")
		print("  Strength of Earth: solo ->", solo, " elite ->", elite)
		assert(solo == "Flame Shock", "solo: Flame Shock first")
		assert(elite == "Strength of Earth Totem", "elite: Strength of Earth")
		GetTotemInfo = nil
		knows[8512], level, mockSpec = true, 34, "Elemental"
		IsInGroup, UnitClassification, UnitExists = oldGroup, oldClass, oldExists
		ns.Tracker.Refresh()
	end
	-- totems: skipped while one of their element is down
	local slots = {}
	GetTotemInfo = function(slot) return slots[slot] or false end
	assert(not ns.Tracker.TotemUp(3599), "no fire totem: Searing wanted")
	slots[1] = true
	assert(ns.Tracker.TotemUp(3599), "a fire totem is down: Searing skipped")
	assert(not ns.Tracker.TotemUp(8071), "earth slot empty: Stoneskin wanted")
	assert(not ns.Tracker.TotemUp(403), "not a totem")
	-- hidden slots: the last cast of that element stands in
	GetTotemInfo = function() return setmetatable({}, {}) end
	local oldReadable = ns.Readable
	ns.Readable = function(v) return type(v) ~= "table" and oldReadable(v) end
	ns.Tracker.lastCastAt["Stoneskin Totem"] = now
	assert(ns.Tracker.TotemUp(8075), "hidden: Stoneskin cast just now covers Strength of Earth")
	ns.Tracker.lastCastAt["Stoneskin Totem"] = now - 200
	assert(not ns.Tracker.TotemUp(8075), "hidden: ran out after 2 minutes")
	ns.Readable = oldReadable
	GetTotemInfo = nil
	-- weapon imbue in the watch row
	local item = { entry = ns.Watch.LIST.SHAMAN[2], id = 8017 }
	GetWeaponEnchantInfo = function() return false end
	assert(ns.Watch.State(item) == "missing", "no imbue: missing")
	GetWeaponEnchantInfo = function() return true, 30000 end
	assert(ns.Watch.State(item) == "low", "30 s left: low")
	GetWeaponEnchantInfo = function() return true, 250000 end
	assert(ns.Watch.State(item) == "up", "imbue up")
	-- the icon shows the imbue that's really on
	do
		local function shown() return (select(2, ns.Watch.State(item))) end
		assert(shown() == 8017, "can't tell which: the usual one")
		ns.Tracker.lastCastAt["Frostbrand Weapon"] = now
		assert(shown() == 8033, "no enchant ID: the last one cast")
		GetWeaponEnchantInfo = function() return true, 250000, 0, 4 end
		assert(shown() == 8024, "enchant 4: Flametongue, whatever was cast last")
		GetWeaponEnchantInfo = function() return true, 30000, 0, 2 end
		assert(shown() == 8033 and ns.Watch.State(item) == "low", "enchant 2: Frostbrand, running out")
		local oldC = C_Item
		C_Item = setmetatable({ GetWeaponEnchantInfo = function(slot)
			return slot == 0 and { { hasEnchant = true, enchantID = 283, timeLeft = 100000 } } or {}
		end }, { __index = oldC })
		assert(shown() == 8232, "Forever's list wins: Windfury")
		C_Item = oldC
		GetWeaponEnchantInfo = function() return false end
		assert(shown() == 8017 and ns.Watch.State(item) == "missing", "missing: suggest the usual one, not Frostbrand")
		ns.Tracker.lastCastAt["Frostbrand Weapon"] = nil
	end
	GetWeaponEnchantInfo = nil
	-- out of mana: the rotation says melee (casters only)
	local oldUsable, oldPT = C_Spell.IsSpellUsable, UnitPowerType
	local broke = true
	C_Spell.IsSpellUsable = function() if broke then return false, true end return true, false end
	UnitPowerType = function() return 0, "MANA" end
	assert(ns.Tracker.OutOfMana(8042), "no mana for Earth Shock")
	broke = false
	assert(not ns.Tracker.OutOfMana(8042), "mana back")
	broke = true
	UnitPowerType = function() return 1, "RAGE" end
	assert(not ns.Tracker.OutOfMana(8042), "rage steps wait instead")
	-- what to press meanwhile: the wand when you have a usable one, else melee
	do
		local oldKnows = ns.Profiles.Knows
		ns.Profiles.Knows = function(id) return id == 5019 end
		C_Spell.IsSpellUsable = function() return true, false end
		assert(ns.Tracker.OomPress() == 5019, "wand when you have one")
		C_Spell.IsSpellUsable = function() return false, false end
		assert(ns.Tracker.OomPress() == 6603, "no wand equipped: melee")
		ns.Profiles.Knows = function() return false end
		assert(ns.Tracker.OomPress() == 6603, "no Shoot: melee")
		ns.Profiles.Knows = oldKnows
		C_Spell.IsSpellUsable = function() if broke then return false, true end return true, false end
	end
	-- hidden answer: compare readable mana with the cost
	UnitPowerType = function() return 0, "MANA" end
	C_Spell.IsSpellUsable = function() return setmetatable({}, {}) end
	local oldReadable2, oldCost, oldUP = ns.Readable, C_Spell.GetSpellPowerCost, UnitPower
	ns.Readable = function(v) return type(v) ~= "table" or getmetatable(v) == nil end
	C_Spell.GetSpellPowerCost = function() return { { type = 0, cost = 30 } } end
	UnitPower = function() return 12 end
	assert(ns.Tracker.OutOfMana(8042), "12 mana < 30")
	UnitPower = function() return 80 end
	assert(not ns.Tracker.OutOfMana(8042), "80 mana is enough")
	ns.Readable, C_Spell.GetSpellPowerCost, UnitPower = oldReadable2, oldCost, oldUP
	-- on screen: in a fight, Auto Attack and "out of mana: melee"
	C_Spell.IsSpellUsable = function() if broke then return false, true end return true, false end
	level = 6
	ns.Tracker.Refresh()
	local oldCombat = UnitAffectingCombat
	UnitAffectingCombat = function() return true end
	broke = true
	fire("SPELL_UPDATE_USABLE")
	local _, _, _, statusFS = ns.Tracker.Widgets()
	print("  oom status:", statusFS:GetText())
	assert(ns.Tracker.oom and statusFS:GetText():find("out of mana"), "out of mana: melee shown")
	broke = false
	fire("SPELL_UPDATE_USABLE")
	assert(not ns.Tracker.oom and not statusFS:GetText():find("out of mana"), "mana back: the spell again")
	UnitAffectingCombat = oldCombat
	C_Spell.IsSpellUsable, UnitPowerType = oldUsable, oldPT
	IsPlayerSpell = nil
	ns.knownByName = nil
	mockSpec = "Arms"
	level = 15
	function UnitClass() return "Warrior", "WARRIOR" end
	print("  shaman ok")
end

------------------------------------------------------------------ paladin
print("== paladin")
do
	function UnitClass() return "Paladin", "PALADIN" end
	local pa, ps, pm = ns.Presets.Install()
	print("paladin added", pa, "missing", table.concat(pm, ","))
	assert(pa == 11 and #pm == 0, "11 paladin presets")
	for _, def in ipairs(ns.Presets.PALADIN) do
		for _, id in ipairs(def.spells) do
			assert(not ns.Watch.IsWatched(id), def.name .. ": long buffs aren't steps")
		end
	end
	local knows = {}
	IsPlayerSpell = function(id) return knows[id] or false end
	ns.knownByName = nil; known = {}
	ns.Profiles.SetAuto(true)
	local function at(lvl, spec) level = lvl; mockSpec = spec; return ns.Profiles.ActiveName() end
	knows[21084] = true
	assert(at(2, "No spec") == "Seal & Swing")
	knows[19740], knows[20271] = true, true
	assert(at(5, "No spec") == "Seal & Judgement")
	assert(at(8, "No spec") == "Righteousness & Holy Strike", "no Seal of the Crusader yet: Holy Strike is optional")
	knows[21082] = true
	assert(at(6, "No spec") == "Crusader & Righteousness", "Holy Strike is optional, got " .. tostring(at(6, "No spec")))
	knows[879] = true -- Exorcism; Consecration and Holy Strike are optional
	assert(at(20, "Retribution") == "Judgement & Exorcism", "optional steps don't block, got " .. tostring(at(20, "Retribution")))
	assert(at(24, "Retribution") == "Judgement & Exorcism", "Ret without the Seal of Command talent stays put")
	knows[20375] = true
	assert(at(24, "Retribution") == "Ret: Seal of Command")
	knows[24275] = true
	assert(at(46, "Retribution") == "Ret: Hammer of Wrath")
	knows[25780] = true
	assert(at(8, "Protection") == "Prot: Righteousness", "Prot from 6, got " .. tostring(at(8, "Protection")))
	assert(at(12, "Protection") == "Prot: Righteousness", "no Seal of Fury yet")
	knows[1311649] = true
	assert(at(12, "Protection") == "Prot: Seal of Fury", "Seal of Fury from 10")
	assert(at(12, "Retribution") == "Crusader & Righteousness", "Seal of Fury is for tanking only")
	assert(at(30, "Protection") == "Prot: Consecration", "Prot: Consecration from 20 (Consecration optional)")
	assert(at(35, "Protection") == "Prot: Consecration")
	assert(at(42, "Protection") == "Prot: Consecration", "no Holy Shield talent yet")
	knows[20925] = true
	assert(at(42, "Protection") == "Prot: Holy Shield")
	print("  auto-switch ok")

	-- the weapon picks the spec: shield = Protection, two-hander = Retribution
	local inv, oldLevel = {}, level
	GetInventoryItemID = function(_, slot) return inv[slot] end
	C_Item = { GetItemInfoInstant = function(id)
		return id, "Weapon", "x", ({ "INVTYPE_2HWEAPON", "INVTYPE_WEAPON", "INVTYPE_SHIELD" })[id]
	end }
	assert(ns.WeaponKind() == "other" and ns.PlaySpec() == mockSpec, "nothing equipped: talents")
	inv = { [16] = 1 }
	assert(ns.WeaponKind() == "twohand" and ns.PlaySpec() == "Retribution")
	assert(at(8, "No spec") == "Crusader & Righteousness")
	inv = { [16] = 2, [17] = 3 }
	assert(ns.WeaponKind() == "shield" and at(8, "No spec") == "Prot: Righteousness", "shield: Prot at 8")
	assert(at(12, "No spec") == "Prot: Seal of Fury", "shield at 12: Seal of Fury")
	assert(at(24, "Retribution") == "Prot: Consecration", "the shield wins over talents")
	inv = { [16] = 2 }
	assert(at(8, "No spec") == "Crusader & Righteousness", "one-hander alone: talents decide")
	inv = { [16] = 2, [17] = 3 }
	SlashCmdList.ROTATIONBUILDER("spec ret")
	assert(ns.SpecSetting() == "Retribution" and at(8, "No spec") == "Crusader & Righteousness", "/rb spec ret")
	SlashCmdList.ROTATIONBUILDER("spec talents")
	assert(ns.PlaySpec() == "No spec", "/rb spec talents")
	SlashCmdList.ROTATIONBUILDER("spec weapon")
	assert(ns.PlaySpec() == "Protection" and ns.PlaySpecText():find("shield"), "/rb spec weapon")
	-- swapping weapons switches the tracker
	level = 8; ns.db.hud.shown = true
	ns.Tracker.Refresh()
	inv = { [16] = 1 }
	fire("PLAYER_EQUIPMENT_CHANGED")
	assert(ns.Tracker.lastActive == "Crusader & Righteousness", "two-hander on: Ret rotation, got " .. tostring(ns.Tracker.lastActive))
	inv = { [16] = 2, [17] = 3 }
	fire("PLAYER_EQUIPMENT_CHANGED")
	assert(ns.Tracker.lastActive == "Prot: Righteousness", "shield on: Prot rotation")
	-- warriors still go by talents
	UnitClass = function() return "Warrior", "WARRIOR" end
	assert(ns.PlaySpec() == mockSpec, "warriors: talents")
	UnitClass = function() return "Paladin", "PALADIN" end
	inv = {}; GetInventoryItemID, C_Item = nil, nil
	level = oldLevel
	-- a new suggested rotation shows up once for players who have the others
	ns.Profiles.Delete("Prot: Righteousness")
	ns.db.presetsAdded = {}
	assert(ns.Presets.Upgrade() >= 1 and ns.Profiles.Get("Prot: Righteousness"), "new preset installed")
	ns.Profiles.Delete("Prot: Righteousness")
	ns.Presets.Upgrade()
	assert(not ns.Profiles.Get("Prot: Righteousness"), "deleted stays deleted")
	ns.Presets.Install("Prot: Righteousness")
	print("  weapon spec ok")

	-- an installed older copy (Blessing of Might as a step) is brought up to date
	local sj = ns.Profiles.Get("Seal & Judgement")
	wipe(sj.spells); for _, id in ipairs({ 19740, 21084, 20271 }) do sj.spells[#sj.spells + 1] = id end
	assert(ns.Presets.Upgrade() >= 1 and #sj.spells == 2 and sj.spells[1] == 21084, "Blessing step removed")

	-- tracker: Crusader opener, Seals skipped while up, Exorcism only on
	-- Undead/Demons, and with everything recharging it waits on what's ready soonest
	local T = ns.Tracker
	local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
	for id in pairs({ [26573] = 1, [679] = 1, [2812] = 1 }) do knows[id] = true end
	ns.knownByName = nil
	mockSpec = "Retribution"
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive("Ret: Hammer of Wrath")
	ns.db.hud.shown = true; ns.db.hud.combatOnly = false
	if ns.UI.IsOpen() then ns.UI.Toggle() end
	local buffs, cds = {}, {}
	local oldAura = UnitAura
	UnitAura = function(u, i, f) if u == "player" then return buffs[i] end return oldAura(u, i, f) end
	C_Spell.IsSpellUsable = function(name) if name == "Hammer of Wrath" then return false, false end return true, false end
	C_Spell.GetSpellCooldown = function(name)
		local c = cds[name]
		return c and { startTime = c[1], duration = c[2] } or { startTime = 0, duration = 0 }
	end
	mockTarget, mockCreature = true, "Beast"
	local EN = ns.Enemies
	local oldCount, enemies = EN.Count, 2
	EN.Count = function() return enemies, "on you" end -- (a pack: Consecration is in)
	T.Reset()
	for _, id in ipairs(T.seq) do assert(id ~= 19740 and id ~= 25780, "no Blessing / Righteous Fury steps") end
	assert(T.seq[T.step] == 21082, "Seal of the Crusader first, got " .. tostring(T.seq[T.step]))
	buffs = { "Seal of the Crusader" }
	T.Reset()
	assert(T.seq[T.step] == 20271, "Crusader up: Judgement, got " .. tostring(T.seq[T.step]))
	buffs = {} -- Judgement used up the Seal
	cast(20271); cds["Judgement"] = { now, 10 }
	assert(T.seq[T.step] == 20375, "then Seal of Command, got " .. tostring(T.seq[T.step]))
	buffs = { "Seal of Command" }
	cast(20375)
	assert(T.seq[T.step] == 679, "Hammer not usable: Holy Strike, got " .. tostring(T.seq[T.step]))
	cast(679); cds["Holy Strike"] = { now, 6 }
	assert(T.seq[T.step] == 26573, "Judgement recharging: Consecration, got " .. tostring(T.seq[T.step]))
	cds["Consecration"] = { now, 8 }; cast(26573)
	assert(T.seq[T.step] == 679, "Exorcism/Holy Wrath skipped on a Beast; all recharging: the soonest (6 s), got " .. tostring(T.seq[T.step]))
	assert(T.loopFrom and T.seq[T.loopFrom] == 20375, "the Crusader opener doesn't repeat")
	-- one enemy on you: Consecration is skipped (in both modes)
	local consIdx
	for i, id in ipairs(T.seq) do if id == 26573 then consIdx = i end end
	cds = {}
	enemies = 1
	assert(T.TooFew(26573) and not T.TooFew(679), "one enemy: only the area spell is skipped")
	T.step, T.finished = consIdx, false; T.EnemiesChanged()
	assert(T.seq[T.step] ~= 26573, "single target: moved past Consecration, got " .. tostring(T.seq[T.step]))
	local st = ns.Engine._Evaluate({ id = 20924, name = "Consecration", entry = { id = 20924, w = 84 } }, { combat = true, target = true })
	assert(not st.ready and st.why:find("one enemy"), "priority: Consecration out vs one enemy, got " .. tostring(st.why))
	enemies = 3
	assert(not T.TooFew(26573), "a pack of 3: Consecration is in")
	assert(EN.Badge() == "x3", "badge x3, got " .. tostring(EN.Badge()))
	enemies = nil
	assert(not T.TooFew(26573) and EN.Badge() == nil, "can't tell (nameplates off): Consecration stays in")
	enemies = 1
	EN.Settings().on = false
	assert(not T.TooFew(26573) and EN.Badge() == nil, "rule off: Consecration always in")
	EN.Settings().on = true
	EN.Settings().min = 3; enemies = 2
	assert(T.TooFew(26573), "min 3: two enemies aren't enough")
	EN.Settings().min = 2
	-- Multi-Shot: on one enemy only with mana to spare; with a pack always
	do
		local oldPower = power
		enemies = 1
		power = 80
		assert(not EN.TooFew(nil, "Multi-Shot"), "one enemy, 80% mana: Multi-Shot stays in")
		power = 50
		assert(not EN.TooFew(nil, "Multi-Shot"), "one enemy, 50% mana: Multi-Shot stays in")
		power = 30
		assert(EN.TooFew(nil, "Multi-Shot"), "one enemy, 30% mana: Multi-Shot skipped")
		assert(EN.TooFew(26573), "Consecration isn't on the mana list")
		local ms = ns.Engine._Evaluate({ id = 25294, name = "Multi-Shot", entry = { id = 25294, w = 76 } }, { combat = true, target = true })
		assert(not ms.ready and ms.why == "one enemy: saving mana", "priority: why, got " .. tostring(ms.why))
		local oldReadable = ns.Readable
		ns.Readable = function(v) return v ~= power and oldReadable(v) end
		assert(not EN.TooFew(nil, "Multi-Shot"), "mana hidden: Multi-Shot stays in")
		ns.Readable = oldReadable
		enemies = 3
		assert(not EN.TooFew(nil, "Multi-Shot"), "a pack, 30% mana: Multi-Shot in")
		assert(EN.Pack(), "3 enemies: a pack")
		local entry = { id = 25294, w = 76, boost = { { pack = true, add = 10 } } }
		local p = ns.Engine._Evaluate({ id = 25294, name = "Multi-Shot", entry = entry }, { combat = true, target = true })
		assert(p.ready and p.score == 86, "pack: Multi-Shot above Aimed Shot (78), got " .. tostring(p.score))
		enemies, power = 1, 80
		p = ns.Engine._Evaluate({ id = 25294, name = "Multi-Shot", entry = entry }, { combat = true, target = true })
		assert(p.ready and p.score == 76, "one enemy: Multi-Shot below Aimed Shot, got " .. tostring(p.score))
		power = oldPower
		print("  multi-shot single target ok")
	end
	EN.Count = oldCount
	assert(T.WrongCreature(879))
	mockCreature = "Undead"
	assert(not T.WrongCreature(879), "Undead: Exorcism shows")
	mockCreature = "Humanoid"
	C_Spell.IsSpellUsable, C_Spell.GetSpellCooldown = nil, nil
	print("  tracker skips ok")

	-- watch row: Blessing and Aura (Righteous Fury only for Protection)
	local W = ns.Watch
	assert(W.IsWatched(19740) and W.IsWatched(19742) and W.IsWatched(465) and W.IsWatched(25780))
	assert(not W.IsWatched(20271) and not W.IsWatched(21084), "Judgement and Seals stay in the rotation")
	knows[465] = true; ns.knownByName = nil
	local items = W.Entries()
	assert(#items == 3 and items[1].id == 19740 and items[2].id == 465 and items[3].entry.avoid, "Ret: Blessing + Aura + Righteous Fury warning, got " .. #items)
	mockSpec = "Protection"
	assert(#W.Entries() == 3, "Prot also watches Righteous Fury")
	mockSpec = "Retribution"
	buffs = {}
	assert(W.State(items[1]) == "missing")
	buffs = { "Blessing of Wisdom" }
	local st, id = W.State(items[1])
	assert(st == "up" and id == 19742, "any of your Blessings counts, got " .. tostring(st))
	UnitAura = function(u, i)
		if u == "player" and i == 1 then return "Devotion Aura", nil, nil, nil, nil, now + 30 end
	end
	local st2, _, left = W.State(items[2])
	assert(st2 == "low" and left == 30 and W.FormatLeft(left) == "30s", "about to run out")
	assert(W.FormatLeft(1800) == "30m" and W.FormatLeft(3600) == "1h")
	UnitAura = function() error("hidden") end
	assert(W.State(items[2]) == "low", "hidden: the last thing we saw")
	UnitAura = function(u, i, f) if u == "player" then return buffs[i] end return oldAura(u, i, f) end
	buffs = {}
	T.Refresh()
	local wItems, wIcons = T._Watch()
	assert(#wItems == 3 and wIcons[1].state == "missing" and wIcons[1].shown, "watch icons drawn")
	assert(wIcons[3].state == "fine" and not wIcons[3].shown, "Righteous Fury off: no warning")
	buffs = { "Righteous Fury" }
	assert(W.State(items[3]) == "fine", "solo: Righteous Fury is harmless")
	IsInGroup = function() return true end
	T.UpdateWatch()
	assert(wIcons[3].state == "wrong" and wIcons[3].shown and wIcons[3].time:GetText() == "!", "in a group, Ret with Righteous Fury: warning")
	IsInGroup = nil; buffs = {}
	T.UpdateWatch()
	assert(wIcons[1].time:GetText() == "!", "missing shows !")
	local hud = T.Widgets()
	assert(hud.h > 26 + 36 * 1.25 + 34, "HUD taller with the watch row")
	UnitAura = oldAura
	mockTarget = false
	print("  watch row ok")

	-- talent plan: Prot and Holy share their first 12 points (all Retribution)
	local TL = ns.Talents
	local ranks = {}
	local talentNames = { "Benediction", "Conviction", "Improved Judgement", "Pursuit of Justice", "Deflection",
		"Seal of Command", "Redoubt", "Precision", "Spiritual Focus" }
	GetNumTalentTabs = function() return 1 end
	GetNumTalents = function() return #talentNames end
	GetTalentInfo = function(_, i) local n = talentNames[i]; return n, "icon", 1, 1, ranks[n] or 0, 5 end
	UnitCharacterPoints = function() return 1 end
	mockSpec = "No spec"
	local n = TL.Next()
	assert(n.plan == "Retribution" and n.name == "Deflection", "nothing spent: class default (Ret), got " .. n.plan)
	ranks.Benediction = 5; ranks.Conviction = 1
	n = TL.Next()
	assert((n.plan == "Protection" or n.plan == "Holy") and n.name == "Conviction" and n.level == 16,
		"Benediction first: Prot/Holy plan, got " .. n.plan .. " " .. n.name)
	ranks.Conviction = 3; ranks["Improved Judgement"] = 2; ranks["Pursuit of Justice"] = 2; ranks.Redoubt = 1
	n = TL.Next()
	assert(n.plan == "Protection" and n.name == "Redoubt" and n.rank == 2 and n.level == 23, "Redoubt: Prot plan")
	ranks.Redoubt = nil; ranks.Benediction = nil; ranks.Conviction = nil; ranks["Improved Judgement"] = nil; ranks["Pursuit of Justice"] = nil
	ranks.Deflection = 5
	n = TL.Next(); assert(n.plan == "Retribution" and n.name == "Improved Judgement" and n.level == 15, "Ret plan")
	GetNumTalentTabs, GetNumTalents, GetTalentInfo, UnitCharacterPoints = nil, nil, nil, nil
	print("  talent plans ok")

	IsPlayerSpell = nil; ns.knownByName = nil
	mockSpec = "Arms"
	function UnitClass() return "Warrior", "WARRIOR" end
	print("  paladin ok")
end

------------------------------------------------------------------ healing panel
print("== healing panel")
do
	function UnitClass() return "Priest", "PRIEST" end
	for id, n in pairs({ [139] = "Renew", [2050] = "Lesser Heal", [2054] = "Heal", [2060] = "Greater Heal",
		[2061] = "Flash Heal", [17] = "Power Word: Shield", [6788] = "Weakened Soul", [527] = "Dispel Magic",
		[528] = "Cure Disease", [552] = "Abolish Disease" }) do names[id] = n end
	local knows = { [139] = true, [2050] = true, [2054] = true, [2061] = true, [17] = true, [527] = true, [528] = true }
	IsPlayerSpell = function(id) return knows[id] or false end
	ns.knownByName = nil
	local Hl = ns.Healer
	assert(Hl.Data(), "priests get the panel")
	assert(select(2, Hl.Best({ 2060, 2054, 2050 })) == "Heal", "best known heal: Heal (no Greater Heal yet)")
	local attrs = {}
	Widget.SetAttribute = function(self, k, v) attrs[self] = attrs[self] or {}; attrs[self][k] = v end
	ns.db.heal = { shown = true }
	Hl.Init() -- (registers its events; at login this was a warrior)
	local panel, rows = Hl.Widgets()
	assert(panel and panel.shown and #rows == 5, "panel with 5 rows")
	local a = attrs[rows[2]]
	assert(a.unit == "party1" and a.type1 == "spell" and a.spell1 == "Heal" and a["shift-spell1"] == "Flash Heal"
		and a.spell2 == "Renew" and a["shift-spell2"] == "Power Word: Shield" and a.spell3 == "Dispel Magic"
		and a["ctrl-spell1"] == "Cure Disease", "click bindings")
	local tiers = Hl.Data().tiers
	mockHealth = 1000
	for _, t in ipairs(tiers) do assert(Hl.TierState("player", t) == "hide", "full health: nothing lit") end
	mockHealth = 550 -- 55%: Renew (90) and Heal (70) lit, not Flash Heal (45) or Shield (30)
	local lit = {}
	for _, t in ipairs(tiers) do lit[#lit + 1] = Hl.TierState("player", t) end
	assert(lit[1] == "show" and lit[2] == "show" and lit[3] == "hide" and lit[4] == "hide", "55%: Renew + Heal")
	assert(Hl.SetThreshold("flash", 60) and Hl.TierState("player", tiers[3]) == "show", "your own threshold")
	ns.db.heal.pct = {}
	-- in combat nothing secure changes; it waits for combat to end
	InCombatLockdown = function() return true end
	ns.db.heal.shown = false; Hl.Refresh()
	assert(panel.shown, "no hiding secure frames in combat")
	InCombatLockdown = function() return false end
	fire("PLAYER_REGEN_ENABLED")
	assert(not panel.shown, "hidden once combat ends")
	assert(table.concat(Hl.Diagnostics(), "\n"):find("reading health"), "diagnostics")
	Widget.SetAttribute = nil
	mockHealth = 1000
	IsPlayerSpell = nil; ns.knownByName = nil
	function UnitClass() return "Warrior", "WARRIOR" end
	print("  healing panel ok")
end

------------------------------------------------------------------ head-to-head
print("== head-to-head")
do
	local AB = ns.AB
	-- statistics
	local c = AB.Compare({ 10, 11, 12, 10, 11 }, { 15, 16, 14, 15, 16 })
	assert(AB.Verdict(c) == "better" and c.lo > 0, "clearly higher: proven better")
	assert(AB.Verdict(AB.Compare({ 15, 16, 14, 15, 16 }, { 10, 11, 12, 10, 11 })) == "worse")
	c = AB.Compare({ 100, 101, 99, 100, 100 }, { 100, 100, 101, 99, 100 })
	assert(AB.Verdict(c) == "equal", "tiny spread, same mean: proven equal, got " .. AB.Verdict(c))
	c = AB.Compare({ 5, 20, 9, 30, 12 }, { 8, 25, 14, 28, 18 })
	assert(AB.Verdict(c) == "unproven" and c.need and c.need > 5, "noisy: not proven, needs more pulls")
	assert(AB.Verdict(AB.Compare({ 1, 2, 3 }, { 4, 5, 6 })) == "too few")
	print("  statistics ok")

	-- flow: alternate two rotations, tag pulls, record mana
	local A, B = "Basics", "Charge, Rend, Overpower"
	assert(ns.Profiles.Get(A) and ns.Profiles.Get(B), "warrior profiles exist")
	local before = ns.Profiles.ActiveName()
	SlashCmdList.ROTATIONBUILDER("ab basics vs Charge, Rend, Overpower")
	assert(AB.Test() and ns.Profiles.ActiveName() == A, "starts with A")
	ns.db.hud.mode = "sequence"; ns.Tracker.Refresh()
	local _, _, titleFS = ns.Tracker.Widgets()
	assert(titleFS:GetText() == "Test A: Basics", "tracker title names the test rotation, got " .. tostring(titleFS:GetText()))
	local function abPull(total, manaStart, manaEnd)
		now = 1000; power = manaStart
		fire("PLAYER_REGEN_DISABLED")
		now = 1001.6; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 78)
		now = 1010; power = manaEnd
		sid = sid + 1; dmg = total
		fire("PLAYER_REGEN_ENABLED")
		runTimers()
	end
	local nBefore = #ns.db.pulls
	for i = 1, 6 do
		abPull(100 + i, 90, 40)                       -- A: ~10 DPS, 50 mana
		assert(ns.Profiles.ActiveName() == B, "then B")
		abPull(150 + i, 90, 60)                       -- B: ~15 DPS, 30 mana
		assert(ns.Profiles.ActiveName() == A, "back to A")
	end
	local p = ns.db.pulls[nBefore + 1]
	assert(p.arm == "a" and p.label == A and p.manaUsed == 50, "pull tagged with rotation and mana")
	-- a cast just before the pull counts for it (spell and mana), one long before doesn't
	now = 2000; power = 95; fire("UNIT_POWER_UPDATE", "player")
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 999)
	now = 2010; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 6673)
	power = 80; fire("UNIT_POWER_UPDATE", "player")
	now = 2012; fire("PLAYER_REGEN_DISABLED")
	now = 2013; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 78)
	now = 2022; power = 50; sid = sid + 1; dmg = 120
	fire("PLAYER_REGEN_ENABLED"); runTimers()
	p = ns.db.pulls[#ns.db.pulls]
	assert(p.preID and #p.preID == 1 and p.preID[1] == 6673, "pre-pull cast recorded")
	assert(p.manaUsed == 45, "mana from before the pre-pull cast (95 - 50), got " .. tostring(p.manaUsed))
	table.remove(ns.db.pulls) -- (keep the A/B counts below even)
	ns.AB.Test().next = (ns.AB.Test().next == "a") and "b" or "a"
	assert(ns.db.pulls[nBefore + 2].arm == "b" and ns.db.pulls[nBefore + 2].label == B)
	local text = table.concat(AB.Report(), "\n")
	print(clean(text))
	assert(text:find("6 with A, 6 with B") and text:find("PROVEN: " .. B:gsub("%p", "%%%0") .. " is better"), "B proven better")
	SlashCmdList.ROTATIONBUILDER("ab stop")
	assert(not AB.Test() and ns.Profiles.ActiveName() == before, "stopped: back to the normal pick")
	assert(table.concat(AB.Report(), "\n"):find("stopped"), "results kept")
	-- nearly the same, noisy: a range and "tie", not thousands of pulls
	local t = ns.db.ab[ns.CharKey()]
	t.id = t.id + 1
	local da = { 100, 110, 92, 108, 96, 104, 90, 100 }
	local db = { 101, 109, 93, 107, 97, 103, 91, 101 }
	for i = 1, 8 do
		ns.db.pulls[#ns.db.pulls + 1] = { ab = t.id, arm = "a", hasDamage = true, targets = 1, dur = 10, dmgDone = da[i] * 10, level = 6 }
		ns.db.pulls[#ns.db.pulls + 1] = { ab = t.id, arm = "b", hasDamage = true, targets = 1, dur = 10, dmgDone = db[i] * 10, level = 6 }
	end
	local tie = clean(table.concat(AB.Report(), "\n"))
	print(tie:match("Damage per second.-\n\n"))
	assert(tie:find("somewhere between") and not tie:find("more pulls of each to narrow"), "close: tie, no huge pull count")
	local big = { 60, 140, 70, 150, 65, 135, 80, 145 }
	for _, p in ipairs(ns.db.pulls) do if p.ab == t.id and p.arm == "b" then p.dmgDone = table.remove(big) * 10 end end
	local wide = clean(table.concat(AB.Report(), "\n"))
	print(wide:match("Damage per second.-\n\n"))
	assert(wide:find("narrow this to within 10%%"), "wide range: says how many pulls to narrow it")
	SlashCmdList.ROTATIONBUILDER("ab nope vs Basics")
	assert(not AB.Test(), "unknown profile: no test")
	power = 0
	print("  head-to-head ok")
end

------------------------------------------------------------------ dynamic priority
print("== dynamic priority")
do
	local E = ns.Engine
	local inCombat = false
	UnitAffectingCombat = function() return inCombat end
	local learned = {}
	IsPlayerSpell = function(id) return learned[id] or false end
	known = {}
	ns.knownByName, ns.knownIdByName = nil, nil
	-- a level 17 Protection warrior: no Shield Slam / Concussion Blow yet
	for _, id in ipairs({ 100, 2687, 25289, 2565, 25288, 11581, 11574, 11556, 11597, 25286, 20572 }) do learned[id] = true end
	C_SpecializationInfo.GetSpecializationInfo = function() return 73, "Protection" end
	local usable, cds = {}, {}
	C_Spell.IsSpellUsable = function(name)
		local u = usable[name]
		if u == nil then return true, false end
		if u == "power" then return false, true end
		return u, false
	end
	C_Spell.GetSpellCooldown = function(name)
		local c = cds[name]
		return c and { startTime = c[1], duration = c[2] } or { startTime = 0, duration = 0 }
	end
	local targetAuras = {} -- name -> expiry (nil = no timer)
	UnitAura = function(u, i, f)
		if u ~= "target" then return nil end
		local n = 0
		for name, exp in pairs(targetAuras) do
			n = n + 1
			if n == i then return name, nil, nil, nil, exp and 30 or 0, exp or 0 end
		end
	end
	local function listNames(list)
		local t = {}
		for _, st in ipairs(list) do t[#t + 1] = st.name end
		return table.concat(t, ", ")
	end
	local function upd() E.Update(); return E.now and E.now.name end

	assert(E.Rebuild() > 0, "warrior prot list built")
	assert(E.SpecLabel():find("Protection"), "spec label: " .. E.SpecLabel())
	for _, st in ipairs(E.queue) do assert(st.name ~= "Shield Slam", "unlearned talent left out") end

	-- before the pull, enemy targeted: Charge (opener)
	mockTarget, inCombat = true, false
	assert(upd() == "Charge", "opener: Charge, got " .. tostring(E.now and E.now.name))
	-- Defensive Stance: Charge not allowed, Battle Shout instead (a pre-buff)
	usable.Charge = false
	assert(upd() == "Battle Shout", "no Charge in Defensive: Battle Shout, got " .. tostring(E.now and E.now.name))
	usable.Charge = nil

	-- Bloodrage is never suggested before the pull (it costs health)
	power = 0
	for _, st in ipairs(E.queue) do assert(st.name ~= "Bloodrage", "no Bloodrage out of combat") end

	-- in combat: racial combat buffs first (Blood Fury at 99)
	inCombat = true
	assert(upd() == "Blood Fury", "combat cooldown first, got " .. tostring(E.now and E.now.name))
	cds["Blood Fury"] = { now - 10, 120 }
	-- Bloodrage: only with Rage under 20 AND health above 70%
	power, mockHealth = 10, 1000
	assert(upd() == "Bloodrage", "low Rage, full health: Bloodrage, got " .. tostring(E.now and E.now.name))
	power = 30
	assert(upd() ~= "Bloodrage", "Rage 30: no Bloodrage")
	power, mockHealth = 10, 600
	assert(upd() ~= "Bloodrage", "60% health: no Bloodrage")
	mockHealth = 710
	assert(upd() == "Bloodrage", "71% health, Rage 10: Bloodrage")
	local hp = UnitHealth
	UnitHealth = function() return "SECRET" end
	issecretvalue = function(v) return v == "SECRET" end
	assert(upd() ~= "Bloodrage", "health hidden: no Bloodrage")
	UnitHealth, issecretvalue, mockHealth, power = hp, nil, 1000, 0
	cds["Bloodrage"] = { now - 10, 60 }
	cds["Battle Shout"] = nil
	usable["Battle Shout"] = false -- (as if the buff were up)
	-- Revenge without its proc is left out; Shield Block is next
	usable.Revenge = false
	assert(upd() == "Shield Block", "Shield Block, got " .. tostring(E.now and E.now.name) .. " | queue " .. listNames(E.queue))
	cds["Shield Block"] = { now - 1, 5 }
	assert(upd() == "Thunder Clap", "Shield Block on cooldown: Thunder Clap, got " .. tostring(E.now and E.now.name))
	-- ...and it waits in the queue with its countdown, not "hit it" (the queue
	-- lists ready spells first, so show 5 to see past Rend/Demo/Sunder/HS)
	ns.db.hud.queue = 5; upd()
	local sbWait
	for _, st in ipairs(E.queue) do if st.name == "Shield Block" then sbWait = st.wait; assert(not st.ready) end end
	assert(sbWait and sbWait > 3.5 and sbWait <= 4, "Shield Block queued with ~4 s left, got " .. tostring(sbWait))
	ns.db.hud.queue = 3
	-- the proc lights up: Revenge snaps to the top
	usable.Revenge = nil
	assert(upd() == "Revenge", "Revenge proc jumps ahead, got " .. tostring(E.now and E.now.name))
	usable.Revenge = false

	-- DoT/debuff awareness: Thunder Clap's debuff up with 10 s left -> skipped
	targetAuras["Thunder Clap"] = now + 10
	targetAuras["Rend"] = now + 10
	assert(upd() == "Demoralizing Shout", "debuffs up: Demo Shout, got " .. tostring(E.now and E.now.name))
	-- Rend with 1.5 s left is due again (refresh window), outranking Demo Shout
	targetAuras["Rend"] = now + 1.5
	assert(upd() == "Rend", "Rend under 2 s: refresh, got " .. tostring(E.now and E.now.name))
	targetAuras["Rend"] = now + 10

	-- out of Rage for everything: auto attack is the last resort
	for _, n in ipairs({ "Demoralizing Shout", "Sunder Armor", "Heroic Strike", "Thunder Clap", "Rend" }) do usable[n] = "power" end
	targetAuras = {}
	assert(upd() == "Melee", "nothing ready: auto attack, got " .. tostring(E.now and E.now.name))
	assert(not E.now.entry.kind and E.now.fallback, "fallback entry")
	-- Rage-starved spells are queued (shown dimmed), not dropped
	assert(#E.queue > 0, "queue keeps upcoming spells")
	usable = {}

	-- potions: warriors get the health reminder only
	local POT = 929 -- Healing Potion
	C_Item = { GetItemNameByID = function(i) if i == POT then return "Healing Potion" end end,
		GetItemCount = function(i) return i == POT and 3 or 0 end }
	GetItemSpell = function(i) if i == POT then return "Healing Potion", 441 end end
	GetItemInfo = function(i) if i == POT then return "Healing Potion", nil, nil, 15, 12 end end
	C_Container = { GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
		GetContainerItemID = function(b, s) return (b == 0 and s == 1) and POT or nil end,
		GetItemCooldown = function() return 0, 0, 1 end }
	E.ScanPotions()
	assert(E.potion.health == POT and E.potion.mana == nil, "warrior: health potion, no mana reminder")
	mockHealth = 500; E.UpdatePotions()
	assert(E.potionState.health == "hide", "50% health: no potion")
	mockHealth = 150; E.UpdatePotions()
	assert(E.potionState.health == "show", "15% health: drink, got " .. tostring(E.potionState.health))
	-- health hidden in a fight (WoW Forever): the game's step curve answers
	do
		local SECRET = setmetatable({}, { __eq = function() error("compared a secret") end,
			__lt = function() error("compared a secret") end, __le = function() error("compared a secret") end })
		local oldCurve, oldEnum = C_CurveUtil, Enum
		local made
		C_CurveUtil = { CreateCurve = function()
			made = { pts = {} }
			function made:SetType(t) self.t = t end
			function made:AddPoint(x, y) self.pts[#self.pts + 1] = { x, y } end
			return made
		end }
		Enum = Enum or {}; Enum.LuaCurveType = Enum.LuaCurveType or { Step = 1 }
		issecretvalue = function(v) return rawequal(v, SECRET) end
		UnitHealth = function() return SECRET end
		local gotCurve
		UnitHealthPercent = function(u, pred, curve) gotCurve = curve; return SECRET end
		E.ResetCurves(); E.UpdatePotions()
		local st = E.potionState.health
		assert(type(st) == "table" and st.hidden and rawequal(st.alpha, SECRET), "hidden: the game's answer")
		assert(gotCurve and gotCurve.pts[2][1] == ns.db.hud.healthPct / 100, "curve at the threshold")
		assert(E.potionSeen.health.why:find("^hidden: the game fades"), "why: " .. tostring(E.potionSeen.health.why))
		assert(E.potionSeen.health.item == "Healing Potion")
		-- the potion icon takes it as its opacity, in step-by-step mode too
		local oldMode = ns.db.hud.mode
		ns.db.hud.mode = "sequence"
		local oldTracking = ns.Tracker.Tracking
		ns.Tracker.Tracking = function() return true end
		local hud = ns.Tracker.Widgets()
		hud:Show()
		ns.Tracker.RenderPotions()
		assert(hud.potions.health.shown, "step-by-step: the potion icon is up, faded by the game")
		-- and the game's per-frame ticks keep checking in step-by-step mode
		E.potionState.health = "hide"
		for _, f in ipairs(frames) do
			local fn = f.scripts and f.scripts.OnUpdate
			if fn then for _ = 1, 4 do pcall(fn, f, 0.11) end end
		end
		assert(type(E.potionState.health) == "table", "step-by-step: the ticker updates the potion")
		ns.Tracker.Tracking = oldTracking
		ns.db.hud.mode = oldMode
		UnitHealth = function() return mockHealth end
		UnitHealthPercent, issecretvalue, C_CurveUtil, Enum = nil, nil, oldCurve, oldEnum
		E.ResetCurves()
	end
	inCombat = false; E.UpdatePotions()
	assert(E.potionState.health == "hide", "out of combat: no potion prompt")
	mockHealth = 1000
	C_Item, GetItemSpell, GetItemInfo, C_Container = nil, nil, nil, nil

	-- procs from the game's spell highlight: Nightfall Shadow Bolt (warlock)
	function UnitClass() return "Warlock", "WARLOCK" end
	C_SpecializationInfo.GetSpecializationInfo = function() return 1, "Affliction" end
	for _, id in ipairs({ 25307, 25311, 11713, 18881, 5019, 11735 }) do learned[id] = true end
	usable["Demon Armor"] = false
	inCombat = true
	E.Rebuild()
	targetAuras = { Corruption = now + 12, ["Bane of Agony"] = now + 20, ["Siphon Life"] = now + 25 }
	local n0 = upd()
	assert(n0 == "Shoot", "DoTs up, no proc: wand, got " .. tostring(n0))
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 25307)
	assert(upd() == "Shadow Bolt", "Nightfall glow: Shadow Bolt jumps to the top, got " .. tostring(E.now and E.now.name))
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 25307)
	assert(upd() == "Shoot", "proc used: back to the wand")

	-- range: a Beast Mastery hunter
	function UnitClass() return "Hunter", "HUNTER" end
	C_SpecializationInfo.GetSpecializationInfo = function() return 1, "Beast Mastery" end
	for _, id in ipairs({ 25296, 14325, 25295, 14287, 25294, 14271, 14266, 14305, 75 }) do learned[id] = true end
	usable = { ["Aspect of the Hawk"] = false, ["Mongoose Bite"] = false } -- buff up; no dodge yet
	local range = {}
	C_Spell.IsSpellInRange = function(name) return range[name] end
	local SHOTS = { "Hunter's Mark", "Serpent Sting", "Arcane Shot", "Multi-Shot", "Auto Shot" }
	local function at(shots, melee)
		for _, n in ipairs(SHOTS) do range[n] = shots end
		range["Raptor Strike"], range["Mongoose Bite"] = melee, melee
		-- (Immolation Trap has no target range: the game answers nil)
	end
	local function inQueue(name)
		for _, st in ipairs(E.queue) do if st.name == name then return st end end
	end
	inCombat = true
	E.Rebuild()
	targetAuras = { ["Hunter's Mark"] = now + 100, ["Serpent Sting"] = now + 10 }
	-- shooting range: shots, no melee abilities anywhere
	at(true, false)
	assert(upd() == "Arcane Shot", "at range: Arcane Shot, got " .. tostring(E.now and E.now.name))
	E.Update()
	assert(not inQueue("Raptor Strike") and not inQueue("Immolation Trap"), "at range: no melee in the queue")
	-- in melee (inside the shots' minimum range): melee only, no shots
	at(false, true)
	assert(upd() == "Raptor Strike", "in melee: Raptor Strike, got " .. tostring(E.now and E.now.name))
	assert(not inQueue("Arcane Shot") and not inQueue("Multi-Shot"), "too close: shots dropped")
	usable["Mongoose Bite"] = nil -- dodged: Mongoose Bite lights up
	assert(upd() == "Mongoose Bite", "dodge in melee: Mongoose Bite, got " .. tostring(E.now and E.now.name))
	usable["Mongoose Bite"] = false
	-- melee with Raptor Strike on cooldown and the trap down: auto attack, not Auto Shot
	cds["Raptor Strike"], cds["Immolation Trap"] = { now, 6 }, { now, 15 }
	assert(upd() == "Melee", "melee fallback is Auto Attack, got " .. tostring(E.now and E.now.name))
	-- at range with every shot on cooldown: Auto Shot is the fallback
	at(true, false)
	cds["Arcane Shot"], cds["Multi-Shot"] = { now, 6 }, { now, 10 }
	assert(upd() == "Auto Shot", "ranged fallback is Auto Shot, got " .. tostring(E.now and E.now.name))
	-- too far for anything: shots wait dimmed in the queue, no auto attack prompt
	cds = { ["Blood Fury"] = { now, 120 } } -- (racial combat buffs are fine at any range)
	at(false, false)
	E.Update()
	assert(E.now == nil, "too far: nothing to press, got " .. tostring(E.now and E.now.name))
	local arc = inQueue("Arcane Shot")
	assert(arc and not arc.ready and arc.why == "out of range", "too far: Arcane Shot queued as out of range")
	-- the game can't tell the range: nothing is hidden
	range = {}
	assert(upd() == "Arcane Shot", "unknown range: Arcane Shot, got " .. tostring(E.now and E.now.name))
	-- Summon Hawk (shares Arcane Shot's cooldown): up to 2 hawks, then Arcane Shot
	learned[1293241], learned[19577] = true, true
	E.Rebuild()
	assert(upd() == "Summon Hawk", "no hawks out: Summon Hawk, got " .. tostring(E.now and E.now.name))
	ns.Tracker.LogCast("Summon Hawk", now - 7)
	assert(upd() == "Summon Hawk", "one hawk out: another")
	ns.Tracker.LogCast("Summon Hawk", now - 1)
	assert(upd() == "Arcane Shot", "two hawks out: Arcane Shot, got " .. tostring(E.now and E.now.name))
	now = now + 12 -- the first hawk (cast 7 s before) has run out
	assert(upd() == "Summon Hawk", "a hawk ran out: Summon Hawk again")
	-- Intimidation only when your target turns on you
	assert(not (E.now and E.now.name == "Intimidation"), "pet holds it: no Intimidation")
	local oldUIU = UnitIsUnit
	UnitIsUnit = function(a, b) if a == "targettarget" and b == "player" then return true end return oldUIU(a, b) end
	assert(upd() == "Intimidation", "target on you: Intimidation, got " .. tostring(E.now and E.now.name))
	UnitIsUnit = oldUIU
	learned[1293241], learned[19577] = nil, nil
	ns.Tracker.castLog["Summon Hawk"] = nil
	E.Rebuild()

	-- step-by-step: melee steps up close, shots at range (Tracker.WrongRange)
	do
		local T = ns.Tracker
		assert(T.IsMeleeStep(2973) and T.IsMeleeStep(14266) and T.IsMeleeStep(13795) and not T.IsMeleeStep(75))
		assert(T.InMelee() == nil and T.WrongRange(2973) and not T.WrongRange(3044), "can't tell: shots in, no melee steps")
		-- only Auto Shot answers (in range): you're past melee, at range
		range = { ["Auto Shot"] = true }
		assert(T.InMelee() == false and T.WrongRange(2973), "Auto Shot in range: not melee")
		-- Raptor Strike says "in range" at any distance (next swing): ignored
		range = { ["Raptor Strike"] = true }
		assert(T.InMelee() == nil and T.WrongRange(2973), "Raptor Strike's own range isn't trusted")
		range = {}
		at(true, false) -- shooting range
		assert(T.InMelee() == false and T.WrongRange(2973) and T.WrongRange(13795), "at range: melee steps skipped")
		assert(not T.WrongRange(3044) and not T.WrongRange(75), "at range: shots in")
		at(false, true) -- in melee
		assert(T.InMelee() == true and not T.WrongRange(2973) and not T.WrongRange(13795), "in melee: melee steps in")
		assert(T.WrongRange(3044) and T.WrongRange(75), "in melee: shots skipped (too close)")
		at(false, false) -- too far for anything
		assert(not T.WrongRange(3044), "too far: the shot stays (walk in)")
		-- the tracker switches halves when you move
		local oldMode, saved = ns.db.hud.mode, { T.seq, T.unknown, T.loopFrom, T.step, T.untouched, T.finished }
		ns.db.hud.mode = "sequence"
		cds, targetAuras = {}, {}
		usable = { ["Mongoose Bite"] = false }
		T.seq, T.unknown, T.loopFrom = { 3044, 1495, 2973, 75 }, {}, 1
		T.step, T.untouched, T.finished = 1, false, false
		at(true, false); T.RangeCheck() -- starts watching
		at(false, true); T.RangeCheck()
		assert(T.seq[T.step] == 2973, "moved into melee: Raptor Strike, got " .. tostring(T.seq[T.step]))
		at(true, false); T.RangeCheck()
		assert(T.seq[T.step] == 3044, "back at range: Arcane Shot, got " .. tostring(T.seq[T.step]))
		cds["Arcane Shot"] = { now, 6 }
		at(false, true); T.RangeCheck(); at(true, false); T.RangeCheck()
		assert(T.seq[T.step] == 75, "at range, Arcane recharging: Auto Shot, got " .. tostring(T.seq[T.step]))
		T.seq, T.unknown, T.loopFrom, T.step, T.untouched, T.finished = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
		ns.db.hud.mode = oldMode
		cds = {}
	end
	C_Spell.IsSpellInRange = nil
	usable, cds, targetAuras = {}, {}, {}

	-- tracker draws now + queue with no step numbers, title or counter
	ns.db.hud.mode = "priority"
	ns.db.hud.shown = false
	ns.Tracker.Toggle()
	ns.Tracker.RenderPriority()
	assert(ns.Tracker.Priority(), "priority mode on")

	-- reset mocks
	ns.Tracker.Toggle()
	ns.db.hud.mode = "sequence"
	targetAuras = {}
	UnitAura, IsPlayerSpell, C_Spell.IsSpellUsable, C_Spell.GetSpellCooldown = nil, nil, nil, nil
	UnitAffectingCombat = function() return false end
	C_SpecializationInfo.GetSpecializationInfo = function() return 71, "Arms" end
	function UnitClass() return "Warrior", "WARRIOR" end
	mockTarget = false
	ns.knownByName, ns.knownIdByName = nil, nil
	E.Rebuild()
end
print("  dynamic priority ok")

------------------------------------------------------------------ tracker look
print("== tracker look")
do
	local T = ns.Tracker
	assert(ns.db.hud.style == "classic", "classic is the default")
	ns.db.hud.mode = "sequence"
	ns.Profiles.SetAuto(false)
	ns.Profiles.SetActive("Charge, Rend, Overpower")
	ns.db.hud.shown = false
	T.Toggle()
	local hud, chain, title, status = T.Widgets()
	assert(title:IsShown() and status:IsShown(), "classic: name and step counter shown")
	assert(title:GetText() == "Charge, Rend, Overpower", "classic: rotation name, got " .. tostring(title:GetText()))
	-- out of combat with no enemy targeted it rests: nothing lit, "ready"
	assert(T.Resting() and status:GetText():find("ready"), "resting: ready, got " .. tostring(status:GetText()))
	assert(not chain.nodes[1].ring:IsShown(), "resting: no step lit")
	mockTarget = true; fire("PLAYER_TARGET_CHANGED")
	assert(not T.Resting(), "enemy targeted: awake")
	assert(status:GetText():find("/"), "classic: step counter, got " .. tostring(status:GetText()))
	assert(chain.nodes[T.step].ring:IsShown(), "awake: the current step is lit")
	mockTarget = false; fire("PLAYER_TARGET_CHANGED")
	assert(status:GetText():find("ready"), "target dropped: resting again")
	local oldCombat = UnitAffectingCombat
	UnitAffectingCombat = function() return true end
	fire("PLAYER_REGEN_DISABLED")
	assert(status:GetText():find("/"), "in combat: awake without a target")
	UnitAffectingCombat = oldCombat
	fire("PLAYER_REGEN_ENABLED")
	assert(status:GetText():find("ready"), "fight over: resting")
	assert(chain.keybinds and chain.nodes[1].num:GetText() ~= 1, "classic: keys under the icons, not step numbers")
	assert(chain.loopLine:IsShown(), "classic: repeats bracket")
	assert(hud.bg._alpha and hud.bg._alpha > 0, "classic: backdrop")
	-- wide enough for the name and the counter side by side
	assert(hud.w >= title:GetStringWidth() + status:GetStringWidth(), "classic: title fits, width " .. hud.w)

	-- switch to dynamic: the priority display in the transparent look
	assert(T.SetStyle() == "minimal")
	assert(ns.db.hud.mode == "priority", "dynamic: priority mode")
	assert(not title:IsShown() and not status:IsShown(), "dynamic: no name / counter")
	assert(not chain.loopLine:IsShown(), "dynamic: no repeats bracket")
	assert(hud.bg._alpha == 0, "dynamic: transparent")
	hud.scripts.OnEnter(hud)
	assert(hud.bg._alpha > 0, "dynamic, unlocked: faint backdrop on mouseover")
	hud.scripts.OnLeave(hud)
	assert(hud.bg._alpha == 0)

	-- back to classic: your step-by-step rotation again, not the priority
	assert(T.SetStyle("classic") == "classic")
	assert(ns.db.hud.mode == "sequence", "classic: step-by-step mode")
	assert(title:IsShown() and title:GetText() == "Charge, Rend, Overpower", "classic: your rotation, got " .. tostring(title:GetText()))
	assert(chain.keybinds and chain.nodes[1].num:GetText() ~= 1, "classic: keys again")
	-- re-applying classic mid-rotation keeps your place
	T.Reset(); cast(100)
	local step = T.step
	T.SetStyle("classic")
	assert(T.step == step, "keeps your place")

	-- /rb mode can still mix them: priority in the classic look, title fits
	ns.db.hud.mode = "priority"
	T.Refresh()
	assert(title:GetText():find("^Priority: "), "priority title, got " .. tostring(title:GetText()))
	assert(not title:GetText():find("no talent spec yet"), "short title")
	assert(hud.w >= title:GetStringWidth() + status:GetStringWidth(), "priority title fits, width " .. hud.w)
	ns.db.hud.mode = "sequence"

	-- look and mode are separate choices
	T.SetStyle("classic")
	assert(T.SetMode() == "priority" and ns.db.hud.style == "classic", "mode switch keeps the classic look")
	assert(title:IsShown() and hud.bg._alpha > 0 and chain.keybinds, "classic look, dynamic mode: backdrop, title, keybinds")
	assert(T.SetLook() == "minimal" and ns.db.hud.mode == "priority", "look switch keeps the mode")
	assert(T.SetLook("classic") == "classic" and T.SetMode("sequence") == "sequence")
	assert(chain.keybinds and chain.nodes[1].num:GetText() ~= 1, "classic step-by-step: keys too")
	SlashCmdList.ROTATIONBUILDER("mode dynamic")
	assert(ns.db.hud.mode == "priority" and ns.db.hud.style == "classic", "/rb mode keeps the look")
	SlashCmdList.ROTATIONBUILDER("look minimal")
	assert(ns.db.hud.style == "minimal" and ns.db.hud.mode == "priority", "/rb look keeps the mode")
	T.SetStyle("classic")
	-- /rb style
	SlashCmdList.ROTATIONBUILDER("style dynamic")
	assert(ns.db.hud.style == "minimal" and ns.db.hud.mode == "priority" and not title:IsShown(), "/rb style dynamic")
	SlashCmdList.ROTATIONBUILDER("style")
	assert(ns.db.hud.style == "classic" and ns.db.hud.mode == "sequence", "/rb style toggles back")
	T.Toggle()

	-- the engine notices talents that load (or change) after it was built
	local E = ns.Engine
	C_SpecializationInfo.GetSpecializationInfo = function() return 1, "No spec" end
	E.Rebuild()
	assert(E.SpecLabel():find("default"), "no spec yet: default list")
	C_SpecializationInfo.GetSpecializationInfo = function() return 73, "Protection" end
	now = now + 3; E.Update()
	assert(E.SpecLabel():find("Protection"), "spec picked up later, got " .. E.SpecLabel())
	C_SpecializationInfo.GetSpecializationInfo = function() return 71, "Arms" end
	now = now + 3; E.Update()
end
print("  tracker look ok")

-- hovering a tracker icon shows the spell tooltip, at the rank you know,
-- and still works with the tracker locked
print("== tracker tooltips")
names[6547] = "Rend"; known[#known + 1] = 6547 -- Rend rank 2 in the spellbook
ns.knownIdByName = nil
local shownSpell
GameTooltip.SetSpellByID = function(_, id) shownSpell = id end
local ch = ns.NewChain(CreateFrame("Frame"), 32, 8)
ch:SetSpells({ 100, 772 })
ch.nodes[2].scripts.OnEnter(ch.nodes[2])
assert(shownSpell == 6547, "tooltip shows the known rank of Rend, got " .. tostring(shownSpell))
ch.nodes[1].scripts.OnEnter(ch.nodes[1])
assert(shownSpell == 100, "Charge tooltip")
GameTooltip.SetSpellByID = nil
-- locked: icons keep hover (motion) but let clicks through
local motion, clicks
local W = getmetatable(ch.nodes[1])
W.SetMouseMotionEnabled = function(_, v) motion = v end
W.SetMouseClickEnabled = function(_, v) clicks = v end
ns.db.hud.shown = false
ns.Tracker.Toggle()
ns.db.hud.locked = true
ns.Tracker.ApplyLock()
assert(motion == true and clicks == false, "locked icons: hover on, clicks off")
ns.db.hud.locked = false
ns.Tracker.ApplyLock()
assert(clicks == true, "unlocked icons: clicks on")
W.SetMouseMotionEnabled, W.SetMouseClickEnabled = nil, nil
print("  tooltips ok")

-- talent reminder: the next pick of the Icy Veins Affliction leveling build
print("== talent reminder")
do
	local TL = ns.Talents
	local tabs = {
		{ "Improved Life Tap", "Suppression", "Improved Corruption", "Grim Reach", "Improved Drains",
			"Improved Bane of Agony", "Fel Concentration", "Amplify Curse", "Pandemic", "Malevolence",
			"Nightfall", "Siphon Life", "Soul Siphon", "Shadowy Mastery", "Wrack" }, -- client spelling differs on purpose
		{ "Demonic Embrace", "Demonic Aegis", "Fel Vitality", "Demonic Sacrifice" },
		{ "Conflagrate" },
	}
	local ranks = {}
	local function set(name, r) ranks[name] = r end
	GetNumTalentTabs = function() return #tabs end
	GetNumTalents = function(t) return #tabs[t] end
	GetTalentInfo = function(t, i) local n = tabs[t][i]; return n, "icon", 1, 1, ranks[n] or 0, 5 end
	local unspent = 1
	UnitCharacterPoints = function() return unspent end
	ns.db.settings.talentReminder = nil

	UnitClass = function() return "Warrior", "WARRIOR" end
	assert(TL.Next() == nil and TL.NoteText() == nil, "no plan for warriors (yet)")
	UnitClass = function() return "Warlock", "WARLOCK" end
	-- (these checks walk Icy Veins' Affliction build, so RotationBuilder's own
	-- warlock build is set aside here; it's checked further down)
	local wlPick = table.remove(ns.TalentPlans.WARLOCK, 1)
	assert(wlPick.pick and wlPick.label == "Affliction", "the warlock pick comes first")

	local n = TL.Next()
	assert(n.name == "Suppression" and n.rank == 1 and n.target == 4 and n.level == 10, "first point: Suppression at 10")
	assert(TL.NoteText():find("Talent point: .*Suppression.* 1/4"), TL.NoteText())
	set("Suppression", 4); set("Improved Corruption", 5); set("Grim Reach", 1)
	set("Improved Bane of Agony", 2); set("Pandemic", 1)
	n = TL.Next()
	assert(n.name == "Pandemic" and n.rank == 2 and n.level == 23, "Pandemic 2/3 at level 23, got " .. n.name .. " " .. n.level)
	-- the whole path: every build spends one point a level, 10 to 60
	for class, plans in pairs(ns.TalentPlans) do
		for _, plan in ipairs(plans) do
			local rows = TL.PathRows(plan)
			assert(#rows == 51 and rows[1].level == 10 and rows[51].level == 60, class .. " " .. plan.label .. ": 51 points, 10-60")
		end
	end
	local function has(lines, pat)
		for _, l in ipairs(lines) do if l:find(pat) then return l end end
	end
	local path = TL.PathReport()
	assert(has(path, "Talent path: Affliction"), "path: header names the build")
	assert(has(path, "40c040Lv 10%-13 +Suppression"), "path: taken ranks grouped and green")
	assert(has(path, "40c040Lv 22 +Pandemic.*rank 1"), "path: Pandemic rank 1 taken")
	assert(has(path, "^>> .*Lv 23%-24 +Pandemic.*ranks 2%-3"), "path: next is marked, got " .. tostring(has(path, ">>")))
	assert(#(function() local c = {} for _, l in ipairs(path) do if l:find("^>> ") then c[#c + 1] = l end end return c end)() == 1, "one next")
	assert(has(path, "One%-point talents") and has(path, "Siphon Life"), "path: one-point talents listed")
	assert(has(path, "Other builds") and has(path, "^    Destruction.*leveling") and has(path, "^    Wrack Build.*Affliction"), "path: other builds offered")
	assert(not has(path, "outside this build") and not has(path, "RotationBuilder's"), "on plan, Icy Veins order")
	assert(has(TL.PathReport("wrack"), "Icy Veins Wrack Build %(Affliction%), picked by name") , "a finished build by name")
	assert(has(TL.PathReport("wrack"), "this order is RotationBuilder's"), "finished builds say whose order it is")
	set("Conflagrate", 1)
	assert(has(TL.PathReport(), "Your points outside this build:.*Conflagrate 1"), "off-plan points listed")
	set("Conflagrate", 0)
	assert(TL.PlanByName("destro").label == "Destruction" and TL.PlanByName("Demonology").label == "Demonology", "plan by name")
	assert(has(TL.PathReport("destro"), "Destruction leveling build, picked by name"), "path for another build")
	assert(has(TL.PathReport("nope"), "No nope build"), "unknown build")
	SlashCmdList.ROTATIONBUILDER("talents path destro")
	assert(ns.db.settings.talentReminder ~= false, "/rb talents path doesn't turn the reminder off")
	set("Pandemic", 3); set("Nightfall", 2); set("Malevolence", 3); set("Siphon Life", 1)
	n = TL.Next(); assert(n.name == "Demonic Embrace" and n.level == 31, "Demonology detour at 31")
	set("Demonic Embrace", 5); set("Demonic Aegis", 2); set("Fel Vitality", 3); set("Demonic Sacrifice", 1)
	n = TL.Next(); assert(n.name == "Malevolence" and n.rank == 4 and n.level == 42, "Malevolence 4/5 at 42, got " .. n.level)
	set("Malevolence", 5); set("Improved Life Tap", 1)
	n = TL.Next(); assert(n.name == "Grim Reach" and n.rank == 2 and n.level == 44, "Grim Reach 2/2 at 44, got " .. n.level)
	set("Grim Reach", 2)
	n = TL.Next(); assert(n.name == "Shadowy Mastery" and n.level == 46, "fuzzy name match finds Shadow Mastery")
	set("Shadowy Mastery", 5)
	n = TL.Next(); assert(n.name == "Wrack" and n.level == 51, "Wrack at 51")
	-- no point to spend: hidden, except on the talent window
	unspent = 0
	assert(TL.NoteText() == nil, "nothing to spend: hidden")
	TalentFrame = CreateFrame("Frame"); TalentFrame:Show()
	assert(TL.NoteText():find("Next talent %(level 51%)"), TL.NoteText())
	TalentFrame:Hide()
	-- in combat: hidden even with a point to spend
	unspent = 1
	TL.Update(); assert(RotationBuilderTalentNote:IsShown(), "shown with a point to spend")
	fire("PLAYER_REGEN_DISABLED"); assert(not RotationBuilderTalentNote:IsShown(), "hidden in combat")
	fire("PLAYER_REGEN_ENABLED"); assert(RotationBuilderTalentNote:IsShown(), "back after combat")
	-- another build: stay quiet
	set("Conflagrate", 1)
	assert(TL.Next().offPlan and TL.NoteText() == nil, "off-plan: hidden")
	set("Conflagrate", 0)
	-- /rb talents turns it off and on
	SlashCmdList.ROTATIONBUILDER("talents")
	assert(TL.NoteText() == nil and not RotationBuilderTalentNote:IsShown(), "turned off")
	SlashCmdList.ROTATIONBUILDER("talents")
	assert(TL.NoteText() ~= nil, "turned back on")
	-- finished build: nothing to say
	set("Wrack", 1); set("Improved Life Tap", 2); set("Soul Siphon", 3); set("Improved Drains", 3); set("Fel Concentration", 2)
	assert(TL.Next() == nil, "build complete")
	-- RotationBuilder's warlock build: Papa's points (Suppression 4, Improved
	-- Corruption 3 at level 16) fit it, so it wins over Icy Veins'
	table.insert(ns.TalentPlans.WARLOCK, 1, wlPick)
	ranks = {}
	set("Suppression", 4); set("Improved Corruption", 3)
	n = TL.Next()
	assert(n and not n.offPlan and n.source == "RotationBuilder's Affliction leveling build"
		and n.name == "Improved Corruption" and n.rank == 4 and n.level == 17,
		"Papa's points: our Affliction build, got " .. tostring(n and n.source) .. " " .. tostring(n and n.name))
	set("Improved Corruption", 5)
	n = TL.Next()
	assert(n.name == "Suppression" and n.rank == 5 and n.level == 19, "Suppression 5/5 at 19")
	-- client without talent API: silent
	GetTalentInfo = nil
	assert(TL.Next() == nil and TL.NoteText() == nil, "no talent API: silent")
	GetNumTalentTabs, GetNumTalents, UnitCharacterPoints, TalentFrame = nil, nil, nil, nil
	-- a dungeon healer priest: the points fit Icy Veins' Full Throttle Group Healer
	UnitClass = function() return "Priest", "PRIEST" end
	tabs = {
		{ "Twin Disciplines", "Wand Specialization", "Mental Strength", "Silent Resolve", "Inner Focus", "Meditation" },
		{ "Improved Renew", "Holy Specialization", "Divine Fury", "Twilight Focus", "Holy Nova", "Inspiration",
			"Improved Healing", "Searing Light", "Litany of Light", "Spirit of Redemption", "Spiritual Guidance",
			"Spiritual Healing", "Prayer of Mending" },
		{ "Spirit Tap" },
	}
	ranks = {}
	GetNumTalentTabs = function() return #tabs end
	GetNumTalents = function(t) return #tabs[t] end
	GetTalentInfo = function(t, i) local n = tabs[t][i]; return n, "icon", 1, 1, ranks[n] or 0, 5 end
	UnitCharacterPoints = function() return 0 end
	set("Divine Fury", 5); set("Holy Specialization", 3); set("Twin Disciplines", 5); set("Improved Renew", 3)
	-- these points fit RotationBuilder's Holy build too: it wins
	n = TL.Next()
	assert(n and not n.offPlan and n.source == "RotationBuilder's Holy leveling build" and n.name == "Holy Specialization",
		"Smite priest points: our Holy build, got " .. tostring(n and n.source))
	local oldSpecInfo = C_SpecializationInfo.GetSpecializationInfo
	C_SpecializationInfo.GetSpecializationInfo = function() return 1, "Priest" end -- (what Forever said for Scabs)
	assert(ns.GetSpec() == "Holy", "the class name is no spec: the points decide, got " .. tostring(ns.GetSpec()))
	C_SpecializationInfo.GetSpecializationInfo = oldSpecInfo
	local PR = ns.Priorities
	assert(PR.For("PRIEST", "Holy") == PR.PRIEST.holy and PR.For("PRIEST", "Discipline") == PR.PRIEST.holy
		and PR.For("PRIEST", "Shadow") == PR.PRIEST.shadow, "Holy and Discipline: the Smite list; Shadow its own")
	-- Inspiration is only in Icy Veins' healer build
	set("Inspiration", 1)
	n = TL.Next()
	assert(n and not n.offPlan and n.plan == "Full Throttle Group Healer" and n.name == "Holy Specialization" and n.rank == 4,
		"healer points pick the healer build, got " .. tostring(n and n.plan) .. " " .. tostring(n and n.name))
	assert(n.source == "Icy Veins Full Throttle Group Healer build (Holy)", n.source)
	path = TL.PathReport()
	assert(has(path, "Full Throttle Group Healer build %(Holy%), fits your points"), "healer path header")
	assert(has(path, "^>> .*Holy Specialization.*ranks 4%-5"), "healer next")
	assert(TL.PlanByName("holy").label == "Holy" and TL.PlanByName("holy healer").label == "Full Throttle Group Healer"
		and TL.PlanByName("healer").label == "Full Throttle Group Healer" and TL.PlanByName("mitigation").label == "The Mitigation Machine",
		"builds by a few words")
	assert(TL.PlanByName("dungeon") == nil, "no such priest build")
	-- nothing spent: the leveling build of your spec, not a finished one
	ranks = {}
	assert(TL.Next().plan ~= "Full Throttle Group Healer" and TL.Plan({}).leveling, "fresh character: leveling build")
	-- a shaman with 5 points in Concussion (Elemental) who wants Enhancement:
	-- /rb spec enhancement forces it, and the points still fit an
	-- Enhancement build (Standard Endgame PvE takes Concussion 5)
	UnitClass = function() return "Shaman", "SHAMAN" end
	tabs = {
		{ "Convection", "Concussion", "Call of Flame", "Elemental Focus", "Lightning Mastery" },
		{ "Thundering Strikes", "Ancestral Knowledge", "Mental Dexterity", "Elemental Weapons", "Shamanistic Focus", "Flurry" },
		{ "Tidal Focus" },
	}
	ranks = {}
	UnitCharacterPoints = function() return 1 end
	set("Concussion", 5)
	assert(TL.Next().spec == "Elemental", "Concussion points: Elemental build")
	assert(TL.NoteText():find("%(Elemental%)"), "the note names the spec: " .. TL.NoteText())
	local oldSpecBy = ns.db.specBy[ns.CharKey()]
	SlashCmdList.ROTATIONBUILDER("spec enh")
	assert(ns.ForcedSpec() == "Enhancement" and ns.PlaySpec() == "Enhancement", "/rb spec enh forces Enhancement")
	n = TL.Next()
	assert(n.spec == "Enhancement" and not n.offPlan and n.name == "Thundering Strikes",
		"forced: Enhancement build that keeps Concussion, got " .. tostring(n.plan) .. " " .. tostring(n.name))
	assert(TL.NoteText():find("Thundering Strikes.*%(Enhancement%)"), TL.NoteText())
	assert(has(TL.PathReport(), "Enhancement set with /rb spec"), "path says it's forced")
	SlashCmdList.ROTATIONBUILDER("spec nonsense")
	assert(ns.ForcedSpec() == "Enhancement", "unknown spec name changes nothing")
	SlashCmdList.ROTATIONBUILDER("spec talents")
	assert(ns.ForcedSpec() == nil and TL.Next().spec == "Elemental", "/rb spec talents: back to the points")
	ns.db.specBy[ns.CharKey()] = oldSpecBy
	-- Mira (level 21, Enhancement): RotationBuilder's build, Ancestral Knowledge 3 next
	tabs[2][#tabs[2] + 1] = "Anticipation"
	ranks = {}
	local oldLevel = level
	level = 21
	set("Thundering Strikes", 5); set("Mental Dexterity", 3); set("Ancestral Knowledge", 2)
	set("Shamanistic Focus", 1); set("Anticipation", 1)
	n = TL.Next()
	assert(n.source == "RotationBuilder's Enhancement leveling build" and n.name == "Ancestral Knowledge" and n.rank == 3,
		"Mira: our Enhancement build, got " .. tostring(n.source) .. " " .. tostring(n.name))
	level = oldLevel
	ranks = {}
	-- a Beast Mastery hunter: RotationBuilder's own build wins over Icy Veins'
	UnitClass = function() return "Hunter", "HUNTER" end
	tabs = {
		{ "Deadly Aspects", "Endurance Training", "Focused Fire", "Improved Revive Pet", "Pathfinding",
			"Bestial Swiftness", "Unleashed Fury", "Ferocity", "Summon Hawk", "Intimidation",
			"Bestial Discipline", "Frenzy", "Bestial Wrath" },
		{ "Lethal Attacks", "Careful Aim", "Improved Stings", "Rapid Killing", "Mortal Shots" },
		{ "Improved Tracking" },
	}
	ranks = {}
	assert(ns.TalentPlans.HUNTER[1].pick, "the pick goes first")
	set("Deadly Aspects", 5); set("Focused Fire", 2)
	n = TL.Next()
	assert(n.name == "Endurance Training" and n.target == 3 and n.level == 17 and not n.offPlan,
		"both builds fit: RotationBuilder's wins, got " .. n.name .. " " .. tostring(n.source))
	assert(n.source == "RotationBuilder's Beast Mastery leveling build", n.source)
	set("Endurance Training", 2)
	n = TL.Next()
	assert(n.name == "Endurance Training" and n.rank == 3 and not n.offPlan, "Endurance Training 2 is on our build")
	path = TL.PathReport()
	assert(has(path, "Why not Icy Veins") and has(path, "Intimidation at 30"), "path gives the reasons")
	assert(has(path, "Lv 30 +Intimidation"), "Intimidation at 30")
	assert(has(path, "^    Beast Mastery.*leveling, Icy Veins"), "Icy Veins' build still offered")
	assert(TL.PlanByName("icy bm") == nil or not TL.PlanByName("icy beast").pick, "icy finds Icy Veins' build")
	assert(TL.PlanByName("beast").pick, "the spec name finds ours")
	GetNumTalentTabs, GetNumTalents, GetTalentInfo, UnitCharacterPoints = nil, nil, nil, nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	print("  talent reminder ok")
end

-- WoW Forever: the classic talent functions exist but return nothing; the
-- talents come from C_Traits (window with loadouts and "Apply Changes")
print("== talent reminder (modern talent API)")
do
	local TL = ns.Talents
	UnitClass = function() return "Warlock", "WARLOCK" end
	GetNumTalentTabs = function() end
	GetNumTalents = function() end
	GetTalentInfo = function() end
	UnitCharacterPoints = function() end
	-- node id -> { spell id, purchased ranks, active ranks, max }
	local nodes = {
		[101] = { 9001, 0, 0, 5 },  -- Suppression
		[102] = { 9002, 2, 2, 5 },  -- Improved Corruption (2 taken, like the screenshot)
		[103] = { 9003, 0, 1, 1 },  -- a rank the game grants for free: not "off-plan"
	}
	for id, n in pairs({ [9001] = "Suppression", [9002] = "Improved Corruption", [9003] = "Summon Imp Passive" }) do
		names[id] = n
	end
	ns.nameCache = nil
	local unspentQ = 1
	C_ClassTalents = { GetActiveConfigID = function() return 7 end }
	C_Traits = {
		GetConfigInfo = function(id) assert(id == 7); return { treeIDs = { 50 } } end,
		GetTreeCurrencyInfo = function() return { { quantity = unspentQ, spent = 2 } } end,
		GetTreeNodes = function() return { 101, 102, 103 } end,
		GetNodeInfo = function(_, id)
			local n = nodes[id]
			return { ID = id, isVisible = true, entryIDs = { id * 10 }, ranksPurchased = n[2], activeRank = n[3], maxRanks = n[4] }
		end,
		GetEntryInfo = function(_, e) return { definitionID = e } end,
		GetDefinitionInfo = function(d) return { spellID = nodes[d / 10][1] } end,
	}
	local tree, unspent, api = TL.ReadTree()
	assert(api == "traits" and unspent == 1, "read with C_Traits, got " .. tostring(api))
	local n = TL.Next()
	assert(n and n.name == "Suppression" and n.rank == 1 and n.unspent == 1 and not n.offPlan,
		"next: Suppression 1/4, not off-plan")
	assert(TL.NoteText():find("Talent point: .*Suppression"), tostring(TL.NoteText()))
	-- the modern talent window
	PlayerSpellsFrame = CreateFrame("Frame"); PlayerSpellsFrame:Show()
	unspentQ = 0
	assert(TL.NoteText():find("Next talent %(level 10%)"), tostring(TL.NoteText()))
	-- the overlay on the talent window: one button says its node, one only shows the icon
	local TO = ns.TalentOverlay
	local bSup = CreateFrame("Button"); bSup.nodeID = 101
	local bCor = CreateFrame("Button"); bCor.Icon = { GetTexture = function() return 9002 end }
	local bImp = CreateFrame("Button"); bImp.nodeID = 103
	local holder = CreateFrame("Frame")
	holder.GetChildren = function() return bSup, bCor, bImp end
	PlayerSpellsFrame.GetChildren = function() return holder end
	TO.Refresh()
	local shown = TO.Shown()
	assert(TO.last.how.node == 2 and TO.last.how.icon == 1, "found by node and by icon")
	-- (RotationBuilder's Affliction build: Suppression 1-4 at 10-13, its 5th point at 19)
	assert(shown.Suppression and shown.Suppression.text == "10-19" and shown.Suppression.glow,
		"next pick: levels and glow, got " .. tostring(shown.Suppression and shown.Suppression.text))
	assert(shown["Improved Corruption"] and shown["Improved Corruption"].text == "16-18" and not shown["Improved Corruption"].glow,
		"partly taken: the levels still to come")
	assert(not shown["Summon Imp Passive"], "not in the build, not taken: no label")
	local probe = TO.ProbeReport()
	local function find(lines, pat) for _, l in ipairs(lines) do if l:find(pat) then return true end end end
	assert(find(probe, "Talent icons found: 3 %(2 by talent node, 1 by icon art%)"), "probe counts")
	-- a point the build doesn't take is marked off
	nodes[103][2] = 1
	TO.Refresh()
	assert(TO.Shown()["Summon Imp Passive"].text == "off", "off-build point")
	nodes[103][2] = 0
	-- window closed or reminder off: nothing drawn
	ns.db.settings.talentReminder = false
	TO.Refresh(); assert(next(TO.Shown()) == nil, "reminder off: no overlay")
	assert(find(TO.ProbeReport(), "reminder is off"), "probe says why")
	ns.db.settings.talentReminder = nil
	PlayerSpellsFrame:Hide(); TO.Refresh(); assert(next(TO.Shown()) == nil, "window closed: no overlay")
	assert(find(TO.ProbeReport(), "isn't open"), "probe: open the window")
	PlayerSpellsFrame:Show()
	-- nothing recognisable: the probe describes the buttons
	holder.GetChildren = function() return CreateFrame("Button") end
	assert(find(TO.ProbeReport(), "No talent icons recognised"), "probe with no matches")
	TL.Debug() -- doesn't error
	-- /rb dump: every talent with its tooltip text, saved per character
	local oldDesc = C_Spell.GetSpellDescription
	C_Spell.GetSpellDescription = function(id) return id == 9001 and "Reduces the chance..." or nil end
	C_TooltipInfo = { GetTraitEntry = function(e, r)
		if e == 1020 then return { lines = { { leftText = "Improved Corruption" }, { leftText = "Rank " .. r .. "/5" } } } end
	end }
	RotationBuilderDump = nil
	SlashCmdList.ROTATIONBUILDER("dump")
	local rec = RotationBuilderDump[ns.CharKey()]
	assert(rec and rec.class == "WARLOCK" and #rec.talents == 3, "dump: 3 talents")
	local byName = {}
	for _, t in ipairs(rec.talents) do byName[t.name] = t end
	assert(byName.Suppression.desc == "Reduces the chance...", "dump: talent text from the spell")
	assert(byName["Improved Corruption"].lines[2] == "Rank 2/5" and byName["Improved Corruption"].nextLines[2] == "Rank 3/5",
		"dump: tooltip lines at this rank and the next")
	assert(find(ns.Dump.Report(rec), "3 talents %(1 taken%)"), "dump report")
	-- the silent refresh after login: only when the dump is old
	assert(not ns.Dump.Stale(), "a new dump isn't stale")
	rec.time = rec.time - 21 * 3600
	assert(ns.Dump.Stale(), "a day-old dump is stale")
	rec.time = time(); rec.level = rec.level - 1
	assert(ns.Dump.Stale(), "stale after a level")
	rec.level = rec.level + 1; rec.build = "1.0.0.1"
	assert(ns.Dump.Stale(), "stale after a new build")
	local shown, oldShow = 0, ns.UI.Show
	ns.UI.Show = function() shown = shown + 1 end
	ns.Dump.Run(true)
	assert(shown == 0 and RotationBuilderDump[ns.CharKey()] ~= rec, "silent refresh: new dump, no window")
	local kept, oldTraits = RotationBuilderDump[ns.CharKey()], C_ClassTalents
	C_ClassTalents = nil
	ns.Dump.Run(true)
	assert(RotationBuilderDump[ns.CharKey()] == kept, "silent refresh without talents keeps the old dump")
	C_ClassTalents, ns.UI.Show = oldTraits, oldShow
	C_Spell.GetSpellDescription, C_TooltipInfo = oldDesc, nil
	PlayerSpellsFrame:Hide()
	assert(TL.NoteText() == nil, "no point, window closed: hidden")
	C_ClassTalents, C_Traits, PlayerSpellsFrame = nil, nil, nil
	GetNumTalentTabs, GetNumTalents, GetTalentInfo, UnitCharacterPoints = nil, nil, nil, nil
	TL.Debug() -- nothing readable: still no error
	UnitClass = function() return "Warrior", "WARRIOR" end
	print("  modern talent API ok")
end

-- the Wrack rotation moved from level 51 back to 40 (RotationBuilder's
-- Affliction build); unedited copies follow, your own level is kept
do
	UnitClass = function() return "Warlock", "WARLOCK" end
	local w = ns.Profiles.Get("Affliction: Wrack")
	w.minLevel = 51; ns.Presets.Upgrade()
	assert(w.minLevel == 40, "old suggested level upgraded")
	w.minLevel = 44; ns.Presets.Upgrade()
	assert(w.minLevel == 44, "your own level is kept")
	w.minLevel = 40
	UnitClass = function() return "Warrior", "WARRIOR" end
	print("  wrack level upgrade ok")
end

------------------------------------------------------------------ alerts
print("== alerts")
do
	local A = ns.Alerts
	names[355], names[71], names[6795] = "Taunt", "Defensive Stance", "Growl"
	local knows = { [355] = true, [2565] = true }
	IsPlayerSpell = function(id) return knows[id] or false end
	-- a group of you + Scabs; one mob (nameplate1) whose target we control
	local mobOn = "party1"
	local units = { player = true, party1 = true, nameplate1 = true, ["nameplate1target"] = true }
	local oldExists, oldName, oldCombat = UnitExists, UnitName, UnitAffectingCombat
	UnitExists = function(u) return units[u] or false end
	UnitCanAttack = function(_, u) return u == "target" or u:find("^nameplate") ~= nil end
	UnitName = function(u) return u == "party1" and "Scabs" or u == "nameplate1" and "Gnoll Brute" or "Tester" end
	UnitIsUnit = function(a, b)
		if a == "nameplate1target" then return b == mobOn end
		return a == b
	end
	IsInGroup = function() return true end
	GetShapeshiftForm = function() return 2 end
	GetShapeshiftFormInfo = function(i) return nil, nil, nil, i == 2 and 71 or 2457 end
	IsEquippedItemType = function(t) return t == "Shields" end
	UnitAffectingCombat = function() return true end
	A.Init()
	assert(A.Tanking(), "Defensive Stance counts as tanking")

	A.lastText = nil
	A.CheckTaunt()
	assert(A.lastText and A.lastText:find("TAUNT") and A.lastText:find("Gnoll Brute is on Scabs"), "taunt alert: " .. tostring(A.lastText))
	-- paladins: Judgement taunts while Seal of Fury is up (this client)
	UnitClass = function() return "Paladin", "PALADIN" end
	names[1311649], names[20271] = "Seal of Fury", "Judgement"
	knows[20271] = true; ns.knownByName = nil
	A.lastText = nil; now = now + 5; A.CheckTaunt()
	assert(A.lastText == nil, "no Seal of Fury learned: no taunt")
	knows[1311649] = true; ns.knownByName = nil
	local oldHas = ns.Healer.HasAura
	local sealUp = false
	ns.Healer.HasAura = function(u, f, n) if n == "Seal of Fury" then return sealUp end return oldHas(u, f, n) end
	A.lastText = nil; now = now + 5; A.CheckTaunt()
	assert(A.lastText and A.lastText:find("%(Seal of Fury, then Judgement%)"), "seal down: " .. tostring(A.lastText))
	sealUp = true
	A.lastText = nil; now = now + 5; A.CheckTaunt()
	assert(A.lastText and A.lastText:find("%(Judgement%)"), "seal up: " .. tostring(A.lastText))
	ns.Healer.HasAura = oldHas
	knows[1311649], knows[20271] = nil, nil; ns.knownByName = nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	A.lastText = nil
	A.CheckTaunt()
	assert(A.lastText == nil, "not repeated straight away")
	now = now + 5; mobOn = "player"; A.CheckTaunt()
	assert(A.lastText == nil, "mob on you: no taunt")
	mobOn = "party1"; GetShapeshiftForm = function() return 1 end -- Battle Stance
	now = now + 5; A.CheckTaunt()
	assert(A.lastText == nil, "not tanking: no taunt")
	GetShapeshiftForm = function() return 2 end
	knows[355] = nil; now = now + 5; A.CheckTaunt()
	assert(A.lastText == nil, "no taunt known: no alert")
	knows[355] = true
	issecretvalue = function(v) return v == "SECRET" end
	UnitIsUnit = function() return "SECRET" end -- hidden answers: stay quiet, count them
	local hidden = A.seen.targetHidden
	now = now + 5; A.CheckTaunt()
	assert(A.lastText == nil and A.seen.targetHidden > hidden, "hidden target: quiet")
	issecretvalue = nil
	UnitIsUnit = function(a, b) if a == "nameplate1target" then return b == mobOn end return a == b end
	print("  taunt ok")

	-- STOP: the mob on you starts a cast -> Shield Bash
	names[72], names[6552], names[853] = "Shield Bash", "Pummel", "Hammer of Justice"
	knows[72] = true
	local locked = false
	UnitCastingInfo = function(u)
		if u == "nameplate1" then return "Heal", "", 1, 0, 0, false, 1, locked, 2054 end
	end
	mobOn = "player"
	local thud = ns.Tracker.Widgets()
	thud:Show()
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == "SHIELD BASH!  Gnoll Brute is casting Heal", "stop alert: " .. tostring(A.lastText))
	-- the tracker shows it beside the rotation, until the cast ends
	assert(A.ActiveStop() and A.ActiveStop().id == 72, "active stop spell")
	assert(thud.stop:IsShown() and thud.stop.spellID == 72, "stop icon on the tracker")
	fire("UNIT_SPELLCAST_STOP_UNFILTERED", "nameplate1")
	assert(not A.ActiveStop() and not thud.stop:IsShown(), "cast over: icon gone")
	-- ...or until you use it
	now = now + 3; fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(thud.stop:IsShown(), "icon back for the next cast")
	fire("UNIT_SPELLCAST_SUCCEEDED_UNFILTERED", "player", "g1", 6673)
	assert(thud.stop:IsShown(), "another spell of yours: still shown")
	fire("UNIT_SPELLCAST_SUCCEEDED_UNFILTERED", "player", "g2", 72)
	assert(not thud.stop:IsShown(), "you bashed it: icon gone")
	-- ...or after 3 s when the game hides when the cast ends
	now = now + 3; fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	now = now + 4; ns.Tracker.ShowStop()
	assert(not thud.stop:IsShown(), "expired")
	-- the text alert can be off and the icon still works; the icon has its own switch
	ns.db.alerts.enabled = false; now = now + 3
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(thud.stop:IsShown(), "icon works with text alerts off")
	ns.db.hud.interrupts = false; ns.Tracker.ShowStop()
	assert(not thud.stop:IsShown(), "icon switched off")
	ns.db.hud.interrupts, ns.db.alerts.enabled, A.active = nil, true, nil
	A.lastText = nil; now = now + 3
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == "SHIELD BASH!  Gnoll Brute is casting Heal", "stop alert again")
	A.active = nil; ns.Tracker.ShowStop()
	-- out of reach: nothing
	IsSpellInRange = function() return 0 end
	A.lastText = nil; now = now + 3
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == nil and not A.ActiveStop(), "caster out of range: quiet")
	IsSpellInRange = nil
	A.lastText = nil; now = now + 3
	mobOn = "party1"; fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == nil, "casting at someone else, not your target: quiet")
	mobOn = "player"; locked = true
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == nil, "can't be interrupted: quiet")
	locked = false; IsEquippedItemType = function() return false end
	fire("UNIT_SPELLCAST_START_UNFILTERED", "nameplate1")
	assert(A.lastText == nil, "no shield, no Pummel: quiet")
	IsEquippedItemType = function(t) return t == "Shields" end
	fire("UNIT_SPELLCAST_START_UNFILTERED", "party1")
	assert(A.lastText == nil, "a friend casting: ignored")
	-- a paladin: Hammer of Justice on your target's cast, even when it's on someone else
	UnitClass = function() return "Paladin", "PALADIN" end
	knows[853] = true; mobOn = "party1"; now = now + 3
	units.target = true
	UnitCastingInfo = function(u) if u == "target" then return "Fireball" end end
	fire("UNIT_SPELLCAST_START_UNFILTERED", "target")
	assert((A.lastText or ""):find("^HAMMER OF JUSTICE!  .* is casting Fireball$"),
		"paladin stop: " .. tostring(A.lastText))
	units.target = nil; UnitCastingInfo = nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	A.lastText = nil
	print("  stop a cast ok")

	-- DISPEL (as a priest)
	UnitClass = function() return "Priest", "PRIEST" end
	knows[527] = true
	local debuffs = {}
	C_UnitAuras = { GetAuraDataByIndex = function(u, i) return debuffs[u] and debuffs[u][i] end }
	A.CheckDispel("party1")
	assert(A.lastText == nil, "no debuff: quiet")
	debuffs.party1 = { { name = "Shadow Word: Pain", dispelName = "Magic" } }
	A.CheckDispel("party1")
	assert(A.lastText and A.lastText:find("DISPEL") and A.lastText:find("Magic on Scabs"), "dispel alert: " .. tostring(A.lastText))
	A.lastText = nil; now = now + 10
	A.CheckDispel("party1")
	assert(A.lastText == nil, "same debuff still there: told once")
	debuffs.party1 = nil; A.CheckDispel("party1")
	debuffs.party1 = { { name = "Curse", dispelName = "Curse" } }; now = now + 10
	A.CheckDispel("party1")
	assert(A.lastText == nil, "a curse: priests can't remove it")
	print("  dispel ok")

	-- off switch and the test window
	ns.db.alerts.enabled = false
	debuffs.party1 = nil; A.CheckDispel("party1")
	debuffs.party1 = { { name = "Shadow Word: Pain", dispelName = "Magic" } }; now = now + 10
	A.CheckDispel("party1")
	assert(A.lastText == nil, "switched off: nothing")
	local report = table.concat(A.Test(), "\n")
	assert(report:find("Enemy casts seen") and A.lastText:find("sample"), "test window and samples")
	assert(ns.db.alerts.enabled == false, "test leaves the switch alone")
	ns.db.alerts.enabled = true

	-- quiet by default (also for anyone who had the loud version), and tunable
	assert(ns.db.alerts.sound == false and ns.db.alerts.v == 2, "no sound by default")
	assert(A.Tune("size", "70"):find("size 70%%") and ns.db.alerts.size == 70, "size")
	assert(A.Tune("opacity", "50") and ns.db.alerts.alpha == 50, "opacity")
	assert(A.Tune("time", "9") == nil and ns.db.alerts.hold == 1.5, "time out of range refused")
	assert(A.Tune("taunt"):find("off"), "taunt off")
	now = now + 10; A.lastText = nil; A.CheckTaunt()
	assert(A.lastText == nil, "switched-off kind stays quiet")
	assert(A.ToggleMove() and not A.ToggleMove(), "move mode on and off")
	A.Reset()
	assert(ns.db.alerts.size == 100 and not ns.db.alerts.off.taunt, "reset")
	-- the Alerts tab opens with /rb alerts and changes nothing
	SlashCmdList.ROTATIONBUILDER("alerts")
	assert(ns.UI.IsOpen() and ns.db.alerts.enabled == true, "/rb alerts opens the tab, still on")
	SlashCmdList.ROTATIONBUILDER("alerts off")
	assert(ns.db.alerts.enabled == false, "/rb alerts off")
	SlashCmdList.ROTATIONBUILDER("alerts on")
	assert(ns.db.alerts.enabled == true, "/rb alerts on")
	SlashCmdList.ROTATIONBUILDER("alerts size 120")
	assert(ns.db.alerts.size == 120, "/rb alerts size")
	A.Reset()

	C_UnitAuras, UnitIsUnit, IsInGroup, GetShapeshiftForm, GetShapeshiftFormInfo, IsEquippedItemType = nil, nil, nil, nil, nil, nil
	UnitExists, UnitName, UnitAffectingCombat = oldExists, oldName, oldCombat
	UnitCanAttack = function() return mockTarget end
	IsPlayerSpell = nil; ns.knownByName = nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	print("  alerts ok")
end

------------------------------------------------------------------ survival
print("== survival")
do
	local SV, T = ns.Survival, ns.Tracker
	UnitClass = function() return "Paladin", "PALADIN" end
	names[635], names[498], names[633], names[853] = "Holy Light", "Divine Protection", "Lay on Hands", "Hammer of Justice"
	local knows = { [635] = true, [853] = true, [498] = true, [633] = true }
	IsPlayerSpell = function(id) return knows[id] or false end
	ns.knownByName = nil
	local cds, noMana, debuffs = {}, false, {}
	C_Spell.GetSpellCooldown = function(name)
		local c = cds[name]
		return c and { startTime = c[1], duration = c[2] } or { startTime = 0, duration = 0 }
	end
	C_Spell.IsSpellUsable = function(name) if noMana and name == "Holy Light" then return false, true end return true, false end
	local oldAura = UnitAura
	UnitAura = function(u, i, f) if u == "player" and f == "HARMFUL" then return debuffs[i] end return oldAura(u, i, f) end
	local oldLockdown = InCombatLockdown
	local fighting = true
	InCombatLockdown = function() return fighting end
	mockTarget = true
	UnitCanAttack = function() return mockTarget end
	ns.db.hud.shown = true
	T.Refresh()
	local hud = T.Widgets()
	hud:Show()
	local function pick() local r = SV.Update(); return r and r.id end

	mockHealth = 900
	assert(pick() == nil and not hud.save.shown, "healthy: nothing")
	mockHealth = 450 -- 45%: stun first, so Holy Light isn't knocked back
	assert(pick() == 853 and hud.save.shown and hud.save.spellID == 853, "low: Hammer of Justice first")
	assert(hud.save.bands.low.key:GetText() ~= nil and hud.save.bands.low.shown, "key under the icon")
	assert(not hud.save.bands.danger.shown, "readable 45%: the danger band stays hidden")
	cds["Hammer of Justice"] = { now, 60 }
	assert(pick() == 635, "Hammer used: Holy Light")
	-- the game hides cooldowns in a fight: your cast + its cooldown instead
	cds["Hammer of Justice"] = nil
	local oldCd = C_Spell.GetSpellCooldown
	C_Spell.GetSpellCooldown = function() return { startTime = "SECRET", duration = "SECRET" } end
	issecretvalue = function(v) return v == "SECRET" end
	assert(pick() == 853, "hidden cooldown, never cast: Hammer counts as ready")
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 853)
	runTimers()
	assert(pick() == 635, "hidden cooldown, just cast: Holy Light")
	now = now + 61
	assert(pick() == 853, "a minute later the Hammer is back")
	now = now - 61
	C_Spell.GetSpellCooldown, issecretvalue = oldCd, nil
	T.lastCastAt["Hammer of Justice"] = nil
	mockTarget = false; cds["Hammer of Justice"] = nil
	assert(pick() == 635, "no target to stun: Holy Light")
	mockTarget = true
	UnitCastingInfo = function(u) if u == "player" then return "Holy Light" end end
	assert(pick() == nil and not hud.save.shown, "while casting: hidden")
	UnitCastingInfo = nil
	mockHealth = 200 -- 20%: Divine Protection
	assert(pick() == 498, "danger: Divine Protection")
	debuffs = { "Forbearance" }
	assert(pick() == 853, "Forbearance: no Divine Protection")
	debuffs = {}
	mockHealth = 100 -- 10%: Lay on Hands
	assert(pick() == 633, "critical: Lay on Hands")
	cds["Lay on Hands"] = { now, 600 }
	assert(pick() == 498, "Lay on Hands used: the next rung")
	cds = { ["Divine Protection"] = { now, 300 }, ["Lay on Hands"] = { now, 600 }, ["Hammer of Justice"] = { now, 60 } }
	noMana = true
	assert(pick() == nil, "out of mana and everything used: nothing to show")
	noMana = false; cds = {}
	mockHealth = 450
	fighting = false
	assert(pick() == nil, "out of combat: hidden")
	fighting = true
	-- the glow follows it; with a cast to stop too, both show side by side
	assert(pick() == 853)
	SV.Settings().low = 40
	assert(pick() == nil, "threshold lowered to 40%")
	SlashCmdList.ROTATIONBUILDER("survival 60")
	assert(SV.Settings().low == 60 and pick() == 853, "/rb survival 60")
	SlashCmdList.ROTATIONBUILDER("survival off")
	assert(not SV.Settings().on and pick() == nil, "/rb survival off")
	SlashCmdList.ROTATIONBUILDER("survival on")
	assert(SV.Settings().on and pick() == 853, "/rb survival on")
	local th = SV.Thresholds()
	assert(th.low == 60 and th.danger == 30 and th.critical == 18)
	local st = table.concat(SV.Status(), "\n")
	assert(st:find("Lay on Hands") and st:find("below 60%%"), "status lines")
	-- other classes: no ladder yet
	UnitClass = function() return "Warrior", "WARRIOR" end
	assert(pick() == nil and not SV.Available())
	UnitClass = function() return "Paladin", "PALADIN" end
	-- preview shows the last rung out of combat
	fighting = false; mockHealth = 1000
	hud:Show() -- (the tests' Warrior detour emptied the rotation)
	SV.Preview()
	assert(SV.Current() and SV.Current().id == 635 and hud.save.shown, "preview " .. tostring(SV.Current() and SV.Current().id) .. " " .. tostring(hud.save.shown) .. " " .. tostring(hud.shown))
	now = now + 5; runTimers()
	assert(not hud.save.shown, "preview ends")
	SV.Settings().low = 50

	-- the game hides your health in a fight (WoW Forever): every band with a
	-- ready spell is up, faded in by the game's own curve, no glow
	fighting = true; cds = {}
	issecretvalue = function(v) return v == "SECRET" end
	local oldHealth = UnitHealth
	UnitHealth = function() return "SECRET" end
	local made = {}
	Enum.LuaCurveType = { Step = 1 }
	C_CurveUtil = { CreateCurve = function()
		local c = { pts = {} }
		function c:SetType(t) self.t = t end
		function c:AddPoint(x, y) self.pts[#self.pts + 1] = { x, y } end
		made[#made + 1] = c
		return c
	end }
	local asked = {}
	-- like the game's hidden value: any comparison or arithmetic is an error
	local SECRET = setmetatable({}, { __eq = function() error("compared a secret") end,
		__lt = function() error("compared a secret") end, __le = function() error("compared a secret") end,
		__add = function() error("arithmetic on a secret") end })
	issecretvalue = function(v) return v == "SECRET" or rawequal(v, SECRET) end
	UnitHealthPercent = function(u, pred, curve) asked[#asked + 1] = curve; return SECRET end
	assert(SV.Update() == nil, "which one you see isn't known")
	local bands = hud.save.bands
	assert(hud.save.shown and bands.low.shown and bands.danger.shown and bands.critical.shown, "all three bands up")
	assert(bands.low.spellID == 853 and bands.danger.spellID == 498 and bands.critical.spellID == 633)
	assert(rawequal(bands.low.alphaSrc, SECRET) and rawequal(bands.critical.alphaSrc, SECRET), "opacity straight from the game")
	assert(type(hud.save.spellID) ~= "number", "no glow while hidden") -- (the mock returns a function for unset fields)
	assert(#asked == 3 and made[1].t == 1 and made[1].pts[2][1] == 0.5, "step curve at 50%")
	assert(SV.seen.hidden > 0 and SV.seen.why:find("fades"), "status explains it: " .. SV.seen.why)
	cds["Lay on Hands"] = { now, 600 }
	SV.Update()
	assert(not bands.critical.shown and bands.danger.shown, "a band with nothing ready is hidden")
	fighting = false; fire("PLAYER_REGEN_ENABLED")
	assert(not hud.save.shown, "fight over: hidden")
	UnitHealth, UnitHealthPercent, C_CurveUtil, issecretvalue = oldHealth, nil, nil, nil
	cds = {}

	InCombatLockdown = oldLockdown
	UnitAura = oldAura
	C_Spell.GetSpellCooldown, C_Spell.IsSpellUsable = nil, nil
	IsPlayerSpell = nil; ns.knownByName = nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	mockHealth, mockTarget = 1000, false
	print("  survival ok")
end

------------------------------------------------------------------ seal of fury loop
print("== seal of fury loop")
do
	local T = ns.Tracker
	UnitClass = function() return "Paladin", "PALADIN" end
	names[1311649], names[20271], names[679] = "Seal of Fury", "Judgement", "Holy Strike"
	local knows = { [1311649] = true, [20271] = true, [679] = true, [21084] = true }
	IsPlayerSpell = function(id) return knows[id] or false end
	ns.knownByName = nil
	if not ns.Profiles.Get("Prot: Seal of Fury") then ns.Presets.Install("Prot: Seal of Fury") end
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive("Prot: Seal of Fury")
	ns.db.hud.shown = true
	local cds, buffs, hidden = {}, {}, false
	C_Spell.GetSpellCooldown = function(name)
		if hidden then return { startTime = "SECRET", duration = "SECRET" } end
		local c = cds[name]
		return c and { startTime = c[1], duration = c[2] } or { startTime = 0, duration = 0 }
	end
	issecretvalue = function(v) return v == "SECRET" end
	local oldAura = UnitAura
	UnitAura = function(u, i, f)
		if u == "player" and f == "HELPFUL" then if hidden then return "SECRET" end return buffs[i] end
		return oldAura(u, i, f)
	end
	local oldLockdown = InCombatLockdown
	InCombatLockdown = function() return true end
	local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g" .. now, id) end
	local function cur() return names[T.seq[T.step]] or T.seq[T.step] end

	-- buffs readable: Seal up -> Judgement; Judgement uses it up -> Seal back
	buffs = { "Seal of Fury" }
	T.Reset()
	assert(cur() == "Judgement", "Seal up: Judgement first, got " .. tostring(cur()))
	buffs = {}; cast(20271); cds["Judgement"] = { now, 10 }
	assert(cur() == "Holy Strike", "then Holy Strike, got " .. tostring(cur()))
	cast(679); cds["Holy Strike"] = { now, 6 }
	assert(cur() == "Seal of Fury", "Seal used up: put it back, got " .. tostring(cur()))
	now = now + 1.5
	buffs = { "Seal of Fury" }; cast(1311649)
	assert(cur() ~= "Seal of Fury", "Seal cast: not asked again, got " .. tostring(cur()))

	-- in a fight the game hides buffs and cooldowns: your casts tell instead
	hidden = true; cds = {}
	now = now + 20
	T.Reset()
	cast(20271) -- Judgement (uses up the Seal)
	assert(cur() == "Holy Strike", "hidden: Holy Strike next, got " .. tostring(cur()))
	now = now + 1.5; cast(679)
	assert(cur() == "Seal of Fury", "hidden: Seal used up by Judgement, got " .. tostring(cur()))
	now = now + 1.5; cast(1311649)
	assert(cur() ~= "Seal of Fury", "hidden: just cast the Seal, don't ask again, got " .. tostring(cur()))
	assert(T.BuffUp(1311649), "hidden: Seal counts as up after your cast")
	now = now + 31
	assert(not T.BuffUp(1311649), "after 30 s it's gone")

	hidden = false
	C_Spell.GetSpellCooldown, issecretvalue = nil, nil
	UnitAura, InCombatLockdown = oldAura, oldLockdown
	IsPlayerSpell = nil; ns.knownByName = nil
	UnitClass = function() return "Warrior", "WARRIOR" end
	print("  seal of fury loop ok")
end

------------------------------------------------------------------ conveyor look
print("== conveyor look")
do
	local T = ns.Tracker
	UnitClass = function() return "Warrior", "WARRIOR" end
	ns.knownByName = nil
	local name = ns.Profiles.Create("Conveyor test", { 772, 78, 1464, 6343 })
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive(name)
	ns.db.hud.shown, ns.db.hud.mode = true, "sequence"
	local oldLockdown = InCombatLockdown
	InCombatLockdown = function() return true end
	assert(T.SetLook("conveyor") == "conveyor" and ns.db.hud.style == "conveyor")
	wipe(T.history) -- (casts from the earlier tests)
	T.Reset()
	local hud, chain = T.Widgets()
	local conv, slots = T._Conveyor()
	local function id(i) return slots[i].node.shown and slots[i].node.spellID or nil end
	assert(#slots == 7, "3 left, the middle, 3 right")
	assert(not chain.nodes[1].shown, "the classic chain is hidden")
	assert(id(4) == 772 and slots[4].node.ring:IsShown(), "middle: the spell to press, ringed")
	assert(id(5) == 78 and id(6) == 1464 and id(7) == 6343, "right: what comes next")
	assert(id(1) == nil and id(2) == nil and id(3) == nil, "left: nothing cast yet")
	local midX = slots[4].x
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 772)
	conv, slots = T._Conveyor()
	assert(id(4) == 78 and id(3) == 772, "after Rend: Heroic Strike in the middle, Rend on the left, got " .. tostring(id(4)))
	assert(slots[4].x == midX, "the middle doesn't move")
	assert(id(7) == 772, "the loop comes round on the right")
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 78)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c3", 1464)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c4", 6343)
	conv, slots = T._Conveyor()
	assert(id(1) == 78 and id(2) == 1464 and id(3) == 6343, "keeps the last 3, newest nearest the middle")
	assert(id(4) == T.seq[T.step], "the middle is the current step (Rend is skipped while its bleed is up)")
	-- a step on cooldown shows its seconds on the right
	C_Spell.GetSpellCooldown = function(n)
		if n == "Slam" then return { startTime = now, duration = 8 } end
		return { startTime = 0, duration = 0 }
	end
	T.Reset()
	conv, slots = T._Conveyor()
	assert(id(6) == 1464 and slots[6].node.cdText:GetText() == "8", "cooldown seconds on an upcoming step, got " .. tostring(slots[6].node.cdText:GetText()))
	C_Spell.GetSpellCooldown = nil
	-- resting: nothing lit
	InCombatLockdown = function() return false end
	mockTarget = false
	fire("PLAYER_REGEN_ENABLED")
	conv, slots = T._Conveyor()
	assert(not slots[4].node.ring:IsShown(), "resting: the middle isn't lit")
	assert(#T.history == 0 and id(3) == nil, "a new fight starts with nothing on the left")
	-- dynamic mode in the conveyor look
	InCombatLockdown = function() return true end
	T.SetMode("priority")
	conv, slots = T._Conveyor()
	assert(not chain.nodes[1].shown or chain.nodes[1].priority, "dynamic: drawn by the conveyor")
	assert(slots and slots[4], "dynamic: conveyor slots")
	T.SetMode("sequence")
	-- the look button goes round all four
	assert(T.SetLook() == "compact" and T.SetLook() == "classic" and T.SetLook() == "minimal" and T.SetLook() == "conveyor")
	SlashCmdList.ROTATIONBUILDER("look classic")
	assert(ns.db.hud.style == "classic", "/rb look classic")
	conv, slots = T._Conveyor()
	assert(not slots[4].node.shown, "conveyor hidden in another look")
	assert(chain.nodes[1].shown, "the chain is back")
	SlashCmdList.ROTATIONBUILDER("look conveyor")
	assert(ns.db.hud.style == "conveyor", "/rb look conveyor")
	SlashCmdList.ROTATIONBUILDER("look classic")
	InCombatLockdown = oldLockdown
	ns.Profiles.Delete(name)
	print("  conveyor look ok")
end

------------------------------------------------------------------ compact look
print("== compact look")
do
	local T = ns.Tracker
	local name = ns.Profiles.Create("Compact test", { 772, 78, 1464, 6343 })
	ns.Profiles.SetAuto(false); ns.Profiles.SetActive(name)
	ns.db.hud.shown, ns.db.hud.mode = true, "sequence"
	local oldLockdown = InCombatLockdown
	InCombatLockdown = function() return true end
	SlashCmdList.ROTATIONBUILDER("look compact")
	assert(ns.db.hud.style == "compact", "/rb look compact")
	wipe(T.history)
	T.Reset()
	local _, chain = T.Widgets()
	local conv, slots = T._Conveyor()
	local function at(i) return slots[i] and slots[i].node.shown and slots[i].node.spellID or nil end
	assert(#slots == 4, "four spots, got " .. #slots)
	assert(not chain.nodes[1].shown, "the classic chain is hidden")
	assert(at(1) == 772 and slots[1].node.ring:IsShown(), "fight start: spot 1 lit")
	assert(at(2) == 78 and at(3) == 1464 and at(4) == 6343, "then the rotation in order")
	local x = {}
	for i = 1, 4 do x[i] = slots[i].x end
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "k1", 772)
	conv, slots = T._Conveyor()
	assert(at(1) == 772 and not slots[1].node.ring:IsShown(), "spot 1: what you just cast, greyed")
	assert(at(2) == 78 and slots[2].node.ring:IsShown(), "the highlight steps to spot 2")
	assert(at(3) == 1464 and at(4) == 6343, "the rest stay put")
	for i = 1, 4 do assert(slots[i].x == x[i], "same four spots, spot " .. i) end
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "k2", 78)
	conv, slots = T._Conveyor()
	assert(at(1) == 78 and at(2) == 1464 and slots[2].node.ring:IsShown(), "then the spells move through spot 2")
	assert(at(4) ~= nil, "spot 4 filled from the loop")
	assert(slots[2].x == x[2], "the highlight stays on spot 2")
	-- leaving the fight puts it back to spot 1
	InCombatLockdown = function() return false end
	mockTarget = false
	fire("PLAYER_REGEN_ENABLED")
	conv, slots = T._Conveyor()
	assert(#slots == 4 and slots[1].node.shown and not slots[1].node.ring:IsShown(), "resting: back to spot 1, not lit")
	assert(at(1) == T.seq[T.step] and T.step <= 2, "resting: back to the start of the rotation, got step " .. T.step)
	assert(slots[1].node:GetWidth() == slots[2].node:GetWidth(), "resting: all the same size")
	InCombatLockdown = function() return true end
	T.SetMode("priority")
	conv, slots = T._Conveyor()
	assert(slots and #slots == 4, "dynamic mode: four spots too")
	T.SetMode("sequence")
	assert(T.SetLook() == "classic", "the look button goes round after compact")
	InCombatLockdown = oldLockdown
	ns.Profiles.Delete(name)
	print("  compact look ok")
end

------------------------------------------------------------------ supplies
print("== supplies check")
do
	local T, SP = ns.Tracker, ns.Supplies
	UnitClass = function() return "Warrior", "WARRIOR" end
	local BREAD, POT, ELIX = 4540, 118, 2458
	local bag = { BREAD, POT }
	local names = { [BREAD] = "Tough Hunk of Bread", [POT] = "Minor Healing Potion", [ELIX] = "Elixir of Minor Fortitude" }
	local uses = { [BREAD] = "Food", [POT] = "Healing Potion", [ELIX] = "Health II" }
	local counts = { [BREAD] = 10, [POT] = 1, [ELIX] = 2 }
	local old = { C_Item, GetItemSpell, GetItemInfo, C_Container, IsInInstance }
	C_Item = { GetItemNameByID = function(i) return names[i] end, GetItemCount = function(i) return counts[i] or 0 end }
	GetItemSpell = function(i) if uses[i] then return uses[i], 1000 + i end end
	GetItemInfo = function(i) if names[i] then return names[i], nil, nil, 5, 1 end end
	C_Container = { GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end,
		GetContainerItemID = function(b, s) return b == 0 and bag[s] or nil end,
		GetItemCooldown = function() return 0, 0, 1 end }
	IsInInstance = function() return false, "none" end
	local oldLockdown = InCombatLockdown
	InCombatLockdown = function() return false end
	ns.db.supplies.on, ns.db.supplies.instance = true, false
	SP.dirty = true
	T.Refresh(true)
	local items, icons = T._Watch()
	local function icon(key)
		for i, it in ipairs(items) do if it.supply and it.supply.key == key then return icons[i] end end
	end
	assert(#SP.Kinds() == 3, "warrior: food, healing potion, elixir (no drink, no mana potion)")
	assert(icon("food") and not icon("food").shown, "10 bread: enough, hidden")
	assert(icon("heal").shown and icon("heal").state == "low" and icon("heal").time:GetText() == "1", "1 potion: low, shows 1")
	assert(not icon("elixir").shown, "elixirs: only with the instance setting")
	SlashCmdList.ROTATIONBUILDER("supplies instance")
	items, icons = T._Watch()
	assert(icon("elixir").shown and icon("elixir").state == "missing" and icon("elixir").time:GetText() == "!", "instance setting: no elixir")
	bag[3] = ELIX; SP.dirty = true; T.UpdateWatch()
	assert(not icon("elixir").shown, "an elixir in the bags: hidden")
	bag[1] = nil; bag[1], bag[2], bag[3] = POT, ELIX, nil; SP.dirty = true; T.UpdateWatch()
	assert(icon("food").shown and icon("food").state == "missing", "no food: missing")
	-- a shown icon sits where a hidden one would have been (no gaps)
	local _, _, _, x1 = icon("food"):GetPoint(1)
	assert(x1 ~= nil, "placed")
	InCombatLockdown = function() return true end
	T.UpdateWatch()
	assert(not icon("food").shown and not icon("heal").shown, "in a fight: no supply icons")
	InCombatLockdown = function() return false end
	SlashCmdList.ROTATIONBUILDER("supplies off")
	items = T._Watch()
	assert(not icon("food"), "turned off: no supply icons")
	C_Item, GetItemSpell, GetItemInfo, C_Container, IsInInstance = old[1], old[2], old[3], old[4], old[5]
	InCombatLockdown = oldLockdown
	ns.db.supplies.instance = false
	print("  supplies check ok")
end
------------------------------------------------------------------ heal advisor
print("== heal advisor")
do
	local HA = ns.HealAdvisor
	local saved = { UnitClass, UnitExists, UnitCanAssist, UnitHealth, UnitHealthMax, ns.ScanKnownSpells, level }
	UnitClass = function() return "Priest", "PRIEST" end
	level = 23
	for name, ranks in pairs(HA.RANKS) do
		for r, row in ipairs(ranks) do names[row[1]] = name end
	end
	names[17], names[527] = "Power Word: Shield", "Dispel Magic"
	-- Scabs at 23: Lesser Heal 1-3, Heal 1, Flash Heal 1, Renew 1-3 (Heal rank 2 not trained)
	local book = { 2050, 2052, 2053, 2054, 2061, 139, 6074, 6075, 17, 527 }
	ns.ScanKnownSpells = function() return book end
	ns.knownByName = nil
	fire("SPELLS_CHANGED")
	local hovered = true
	UnitExists = function(u) return u == "mouseover" and hovered end
	UnitCanAssist = function() return true end
	local hp, maxHp = 1000, 1000
	UnitHealth = function() return hp end
	UnitHealthMax = function() return maxHp end
	local function pick() local _, p = HA.Update(); return p and p.id, p end

	-- Scabs's VuhDo today: Flash Heal on left-click, no slow heal bound
	VUHDO_SPELL_ASSIGNMENTS = {
		["1"] = { "", "1", "Flash Heal" }, ["2"] = { "", "2", "Renew" }, ["3"] = { "", "3", "Fear Ward" },
		["shift2"] = { "shift-", "2", "Power Word: Shield" }, ["ctrl2"] = { "ctrl-", "2", "Dispel Magic" },
		["ctrl1"] = { "ctrl-", "1", "Prayer of Healing" },
	}
	local opts = HA.Options()
	assert(opts.fromVuhDo and #opts.direct == 1 and opts.direct[1].id == 2061, "only Flash Heal bound: it's the direct heal")
	hp = 700
	assert(pick() == 2061, "missing 300 with only Flash Heal bound: Flash Heal")
	local report = table.concat(HA.Report(), "\n")
	if os.getenv("SHOW_HEAL") then print(report) end
	assert(report:find("\n  Left%s+Lesser Heal%s+[^\n]*change[^\n]*Flash Heal"), "basic heal on left-click instead of Flash Heal")
	assert(report:find("Shift%-Left%s+Heal%s+[^\n]*change[^\n]*now nothing"), "big heal on shift-left")
	assert(report:find("Shift%-Right%s+Power Word: Shield%s+[^\n]*ok") and report:find("\n  Right%s+Renew%s+[^\n]*ok"), "Shield and Renew already right")
	assert(not report:find("Ctrl%-Left") and not report:find("Flash Heal%s+change"), "no Flash Heal or ctrl-left suggestion")
	assert(report:find("At the trainer:[^\n]*Heal %(rank 2%) %(level 22%)"), "Heal rank 2 is waiting at the trainer")
	assert(not report:find("At the trainer:[^\n]*Greater"), "Greater Heal isn't trainable at 23")

	-- the suggested layout
	-- (your layout, plus Flash Heal on ctrl-left to test the emergency icon)
	VUHDO_SPELL_ASSIGNMENTS["1"] = { "", "1", "Lesser Heal" }
	VUHDO_SPELL_ASSIGNMENTS["shift1"] = { "shift-", "1", "Heal" }
	VUHDO_SPELL_ASSIGNMENTS["ctrl1"] = { "ctrl-", "1", "Flash Heal" }
	opts = HA.Options()
	assert(#opts.direct == 2 and opts.direct[1].id == 2053 and opts.direct[2].id == 2054, "Lesser Heal r3 and Heal r1")
	assert(opts.emergency.id == 2061 and opts.hot.id == 6075, "Flash Heal for emergencies, Renew r3")
	report = table.concat(HA.Report(), "\n")
	assert(not report:find("change"), "layout matches: nothing to change")
	hp = 950; assert(pick() == nil, "missing 50: nothing")
	hp = 900; assert(pick() == 6075, "missing 100: Renew")
	local oldHas = ns.Healer.HasAura
	ns.Healer.HasAura = function(_, _, n) return n == "Renew" end
	assert(pick() == nil, "Renew already on them: nothing")
	ns.Healer.HasAura = oldHas
	local id, p = pick()
	hp = 800; id, p = pick()
	assert(id == 2053 and p.short == "L" and p.rank == 3, "missing 200: Lesser Heal r3 on left-click")
	local holder, icons = HA._Icons()
	assert(holder.shown and icons[1].key:GetText() == "L" and icons[1].rank:GetText() == "", "icon with the click, no rank")
	hp = 600; id, p = pick(); assert(id == 2054 and p.short == "S-L", "missing 400: Heal on shift-left")
	hp = 300; assert(pick() == 2061, "30% health: Flash Heal")
	-- a rank written in VuhDo counts as that rank
	VUHDO_SPELL_ASSIGNMENTS["1"] = { "", "1", "Lesser Heal(Rank 2)" }
	assert(HA.Options().direct[1].id == 2052, "Lesser Heal(Rank 2) bound: rank 2")
	VUHDO_SPELL_ASSIGNMENTS["1"] = { "", "1", "Lesser Heal" }
	-- without Flash Heal bound (your layout): no emergency icon, Heal covers big hits
	VUHDO_SPELL_ASSIGNMENTS["ctrl1"] = nil
	assert(HA.Options().emergency == nil and pick() == 2054, "30% with no Flash Heal bound: Heal")
	assert(not table.concat(HA.Report(), "\n"):find("change"), "your layout: nothing to change")
	VUHDO_SPELL_ASSIGNMENTS["shift1"] = { "shift-", "1", "Flash Heal(Rank 1)" }
	local rep = table.concat(HA.Report(), "\n")
	assert(not rep:find("change") and rep:find("Shift%-Left%s+Flash Heal%(Rank 1%)%s+[^\n]*ok"), "Flash Heal on shift-left is fine too")
	VUHDO_SPELL_ASSIGNMENTS["shift1"] = { "shift-", "1", "Heal" }
	VUHDO_SPELL_ASSIGNMENTS["ctrl1"] = { "ctrl-", "1", "Flash Heal" }

	-- health hidden, max health readable: the game fades in the matching icon
	issecretvalue = function(v) return v == "SECRET" end
	local function stepEval(pts, x)
		local y = 0
		for _, pt in ipairs(pts) do if x >= pt[1] then y = pt[2] end end
		return y
	end
	C_CurveUtil = { CreateCurve = function()
		local c = { pts = {} }
		function c:SetType() end
		function c:AddPoint(x, y) self.pts[#self.pts + 1] = { x, y } end
		function c:Evaluate(x) return stepEval(self.pts, x) end
		return c
	end }
	Enum.LuaCurveType = { Step = 1 }
	local realHp = 800
	UnitHealth = function() return "SECRET" end
	UnitHealthPercent = function(_, _, curve) return curve:Evaluate(realHp / maxHp) end
	local function lit()
		local out = {}
		for _, f in ipairs(icons) do if f.shown and f._a == 1 then out[#out + 1] = f.opt.id end end
		return table.concat(out, ",")
	end
	Widget.SetAlpha = function(self, a) self._a = a end
	assert(HA.Update() == "percent", "hidden health: by percent")
	assert(lit() == "2053", "missing 200, hidden: Lesser Heal lit")
	realHp = 600; HA.Update(); assert(lit() == "2054", "missing 400, hidden: Heal lit")
	realHp = 300; HA.Update(); assert(lit() == "2061", "30%, hidden: only Flash Heal")
	realHp = 980; HA.Update(); assert(lit() == "", "nearly full, hidden: nothing")
	-- max health hidden too: curves over missing health
	UnitHealthMax = function() return "SECRET" end
	UnitHealthMissing = function() return 1000 - realHp end
	realHp = 800
	assert(HA.Update() == "missing" and lit() == "2053", "max hidden too: by missing health")
	assert(HA.seen.percent > 0 and HA.seen.missing > 0, "counted")
	-- a party member in VuhDo whose max health the fight hides: the one
	-- noted before the fight is used
	VUHDO_getCurrentMouseOver = function() return "party1" end
	local oldEx = UnitExists
	UnitExists = function(u) return u == "party1" end
	HA.maxSeen.party1 = 1000
	assert(HA.Update() == "percent" and lit() == "2053", "max hidden in a fight: remembered max, Lesser Heal lit")
	assert(HA.seen.maxRemembered > 0, "counted as remembered")
	HA.maxSeen.party1 = nil
	assert(HA.Update() == "missing", "never noted: the missing-health curve")
	-- party max hidden always, yours readable: estimated from yours (a warrior has more)
	UnitHealthMax = function(u) if u == "player" then return 1000 end return "SECRET" end
	local oldClass = UnitClass
	UnitClass = function(u) if u == "party1" then return "Warrior", "WARRIOR" end return "Priest", "PRIEST" end
	assert(HA.EstimateMax("party1") == 1300, "warrior: 1.3x your max")
	realHp = 800 -- 20% down: 260 of an estimated 1300, so Heal
	assert(HA.Update() == "percent" and lit() == "2054" and HA.seen.maxEstimated > 0, "estimated max: Heal lit")
	UnitClass = oldClass
	UnitHealthMax = function() return "SECRET" end
	UnitHealthMissing = nil
	realHp = 200
	assert(HA.Update() == "emergencyOnly" and lit() == "2061", "max unknown: only the emergency heal, counted as such")
	UnitHealthMissing = function() return 1000 - realHp end
	realHp = 800
	UnitHealthMax = function() return 900 end
	HA.NoteMaxHealth()
	assert(HA.maxSeen.party1 == 900 and HA.maxSeen.player == 900, "out of combat: max health noted for the group")
	fire("GROUP_ROSTER_UPDATE")
	assert(HA.maxSeen.party1 == 900, "group changed: noted again")
	UnitHealthMax = function() return "SECRET" end
	VUHDO_getCurrentMouseOver, UnitExists = nil, oldEx
	wipe(HA.maxSeen)
	-- nothing usable: nothing shown
	UnitHealthMissing, UnitHealthPercent, C_CurveUtil = nil, nil, nil
	HA.Update()
	assert(not holder.shown, "no curves: hidden")
	issecretvalue = nil
	UnitHealthMax = function() return maxHp end
	UnitHealth = function() return hp end

	-- a party member in VuhDo, while the game hides "can I assist them?"
	issecretvalue = function(v) return v == "SECRET" end
	local oldExists, oldAssist = UnitExists, UnitCanAssist
	UnitExists = function(u) return u == "party1" end
	UnitCanAssist = function() return "SECRET" end
	assert(HA.Unit() == nil, "no VuhDo, hidden answers: can't tell")
	VUHDO_getCurrentMouseOver = function() return "party1" end
	local u, from = HA.Unit()
	assert(u == "party1" and from == "vuhdo", "VuhDo says who you're hovering")
	UnitExists = function(u) return u == "party1" and "SECRET" end
	assert(HA.Unit() == "party1", "hidden 'exists' counts as yes")
	hp = 800; HA.Update()
	assert(HA.seen.vuhdo > 0 and HA.seen.lastUnit == "party1 (vuhdo)", "counted as a VuhDo hover")
	VUHDO_getCurrentMouseOver = function() return nil end
	UnitExists = function(u) return u == "party1" end
	assert(HA.Unit() == nil, "off the VuhDo frames: nobody")
	VUHDO_getCurrentMouseOver, UnitExists, UnitCanAssist, issecretvalue = nil, oldExists, oldAssist, nil

	-- /rb heal test: every icon side by side, even with nobody hovered
	hovered = false
	SlashCmdList.ROTATIONBUILDER("heal test")
	assert(HA.Update() == "test" and holder.shown, "test mode shows")
	local shownIcons = 0
	for _, f in ipairs(icons) do if f.shown and f._a == 1 then shownIcons = shownIcons + 1 end end
	assert(shownIcons == 4, "Renew, Lesser Heal, Heal, Flash Heal side by side")
	now = now + 7
	assert(HA.Update() == nil and not holder.shown, "test over: hidden again")
	now = now - 7
	HA.showPct, HA.preview = nil, nil
	assert(HA.Update() == nil and not holder.shown, "nobody hovered: hidden")
	hovered = true
	SlashCmdList.ROTATIONBUILDER("heal off")
	assert(HA.Update() == nil, "/rb heal off")
	SlashCmdList.ROTATIONBUILDER("heal on")
	SlashCmdList.ROTATIONBUILDER("heal emergency 50")
	hp = 450; assert(pick() == 2061 and HA.Settings().emergency == 50, "/rb heal emergency 50")
	HA.Settings().emergency = 35
	VUHDO_SPELL_ASSIGNMENTS = nil
	opts = HA.Options()
	assert(not opts.fromVuhDo and #opts.direct == 2 and opts.emergency.id == 2061, "no VuhDo: all your heals")

	Widget.SetAlpha = nil
	UnitClass, UnitExists, UnitCanAssist, UnitHealth, UnitHealthMax, ns.ScanKnownSpells, level = unpack(saved)
	fire("SPELLS_CHANGED")
	ns.knownByName = nil
	print("  heal advisor ok")
end

-- Single target or a pack: counting enemies from nameplates.
do
	local EN = ns.Enemies
	local old = { UnitExists, UnitCanAttack, UnitIsDead, UnitAffectingCombat, UnitIsUnit, GetCVar }
	-- nameplate1 = your target (on you), nameplate2 on you, nameplate3 on
	-- Scabs, nameplate4 idle (not in the fight), nameplate5 friendly
	local units = { target = true, party1 = true, nameplate1 = true, nameplate2 = true, nameplate3 = true,
		nameplate4 = true, nameplate5 = true, nameplate1target = true, nameplate2target = true,
		nameplate3target = true, targettarget = true }
	local on = { nameplate1target = "player", targettarget = "player", nameplate2target = "player", nameplate3target = "party1" }
	local hide, plates = false, "1"
	UnitExists = function(u) return units[u] or false end
	UnitCanAttack = function(_, u) return u == "target" or (u:find("^nameplate") ~= nil and u ~= "nameplate5") end
	UnitIsDead = function() return false end
	UnitAffectingCombat = function(u) return u ~= "nameplate4" end
	UnitIsUnit = function(a, b)
		if hide and a:find("target$") then return "SECRET" end
		if on[a] then return on[a] == b end
		if a == "nameplate1" and b == "target" then return true end
		return a == b
	end
	GetCVar = function(k) if k == "nameplateShowEnemies" then return plates end end
	local n, how = EN.Scan()
	assert(n == 2 and how == "on you", "two on you (target counted once), got " .. tostring(n) .. " " .. tostring(how))
	on.nameplate2target = "party1"
	n = EN.Scan()
	assert(n == 1, "one on you, one on Scabs: single target, got " .. tostring(n))
	hide = true; issecretvalue = function(v) return v == "SECRET" end
	n, how = EN.Scan()
	assert(n == 3 and how == "in the fight", "who they're on hidden: count the 3 in the fight, got " .. tostring(n) .. " " .. tostring(how))
	hide, plates = false, "0"; issecretvalue = nil
	n = EN.Scan()
	assert(n == nil, "nameplates off: can't tell")
	plates = "1"
	units.nameplate1 = nil -- your target without a nameplate still counts
	on.nameplate2target = "player"
	n = EN.Scan()
	assert(n == 2, "target without a plate + one plate on you, got " .. tostring(n))
	-- the window, and the slash command
	local text = table.concat(EN.Report(), "\n")
	assert(text:find("Consecration") and text:find("2 or more"), "report names the rule")
	SlashCmdList.ROTATIONBUILDER("aoe 3")
	assert(EN.Settings().min == 3)
	SlashCmdList.ROTATIONBUILDER("aoe off")
	assert(EN.Settings().on == false)
	SlashCmdList.ROTATIONBUILDER("aoe on"); SlashCmdList.ROTATIONBUILDER("aoe 2")
	assert(EN.Settings().on and EN.Settings().min == 2)
	SlashCmdList.ROTATIONBUILDER("aoe")
	UnitExists, UnitCanAttack, UnitIsDead, UnitAffectingCombat, UnitIsUnit, GetCVar = unpack(old, 1, 6)
	print("  enemy count ok")
end

do -- pulls are saved under the rotation profile the tracker follows
	print("== profile tagging")
	assert(ns.GroupName(nil, "rend-first") == "rend-first", "old pulls: label alone")
	assert(ns.GroupName("Seals", "default") == "Seals", "no tag: profile alone")
	assert(ns.GroupName("Seals", "new gear") == "Seals [new gear]", "tag added to the profile")
	assert(ns.GroupName("Seals", "Seals") == "Seals", "head-to-head label = profile")
	ns.AB.Stop(); ns.Profiles.SetAuto(false)
	local name = ns.Profiles.Create("Tag Test", { 1464 })
	ns.Profiles.SetActive(name)
	pull("default", { 1464, 1464, 1464 }, 300)
	local p = ns.db.pulls[#ns.db.pulls]
	assert(p.profile == name and ns.PullGroup(p) == name, "pull saved under the active profile")
	assert(ns.CurrentGroup() == name)
	assert(ns.CountPulls(name, level) >= 1, "counted under the profile")
	assert(table.concat(ns.CompareReport(level), "\n"):find(name, 1, true), "compare groups by profile")
	pull("new gear", { 1464, 1464, 1464 }, 300)
	assert(ns.PullGroup(ns.db.pulls[#ns.db.pulls]) == name .. " [new gear]", "tag kept as extra")
	SlashCmdList.ROTATIONBUILDER("label default")
	print("  profile tagging ok")
end

do -- Compare two: Ret vs Prot side by side
	print("== compare two")
	names[635] = "Holy Light"
	local T = Enum.DamageMeterType
	T.HealingDone, T.Absorbs, T.Deaths = 2, 4, 9
	local oldSession, healAmt = C_DamageMeter.GetCombatSessionFromID, 0
	C_DamageMeter.GetCombatSessionFromID = function(_, t)
		local amt = ({ [0] = dmg, [7] = 10, [2] = healAmt, [4] = 20, [9] = 0 })[t] or 10
		return { combatSources = { { isLocalPlayer = true, sourceGUID = "P1", totalAmount = amt } } }
	end
	C_DamageMeter.GetCombatSessionSourceFromID = function(_, t)
		if t == 0 then return { combatSpells = { { spellID = 1464, totalAmount = dmg } } } end
		if t == 2 then return { combatSpells = { { spellID = 635, totalAmount = healAmt } } } end
	end
	C_Spell.GetSpellPowerCost = function(id) return { { type = 0, cost = ({ [1464] = 10, [635] = 35 })[id] or 0 } } end
	local ret, prot = ns.Profiles.Create("Ret Test", { 1464 }), ns.Profiles.Create("Prot Test", { 1464 })
	local function vpull(profile, total, heal, rest)
		ns.Profiles.SetActive(profile)
		now = now + rest
		power, mockHealth = 100, 1000
		fire("UNIT_POWER_UPDATE", "player"); fire("UNIT_HEALTH", "player")
		fire("PLAYER_REGEN_DISABLED")
		local t0 = now
		for i, id in ipairs({ 1464, 1464, 1464, 635 }) do now = t0 + i * 1.6; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
		now = t0 + 8
		power, mockHealth = 70, 800
		sid = sid + 1; dmg = total; healAmt = heal
		fire("PLAYER_REGEN_ENABLED")
		runTimers()
	end
	for i = 1, 6 do
		vpull(ret, 300 + i, 40, 30)  -- (rest before a pull counts for the fight before it)
		vpull(prot, 200 + i, 60, 10)
	end
	vpull(ret, 300, 40, 30) -- (gives the last Prot fight its rest)
	local p = ns.db.pulls[#ns.db.pulls - 1]
	assert(p.profile == prot and p.gapAfter == 30, "rest recorded on the fight before: " .. tostring(p.gapAfter))
	assert(p.healDone == 60 and p.absorbs == 20 and p.deaths == 0, "healing, absorbs, deaths read")
	assert(p.healthLost == 200 and p.healthMax == 1000 and p.manaUsed == 30 and p.manaMax == 100, "health and mana")
	assert(p.healBySpell and p.healBySpell[635] == 60, "healing by spell")
	assert(ns.ManaCost(1464) == 10 and ns.db.spellCost[635] == 35, "mana costs learned")
	local text = clean(table.concat(ns.Versus.Report("ret test", "PROT TEST"), "\n"))
	for l in text:gmatch("[^\n]+") do print(l) end
	assert(text:find("Kills per 10 min", 1, true) and text:find("Ret Test", 1, true) and text:find("Prot Test", 1, true))
	assert(text:find("Most damage per mana: Slam", 1, true), "best damage spell per mana")
	assert(text:find("Most healing per mana: Holy Light", 1, true), "best heal per mana")
	assert(text:find("Fights per full mana bar", 1, true))
	-- no names: the two most fought; by weapon; slash command; nothing to compare
	assert(table.concat(ns.Versus.Report(), "\n"):find("Ret Test", 1, true), "default pair")
	assert(table.concat(ns.Versus.Report("shield", "twohand"), "\n"):find("Compare two", 1, true), "by weapon runs")
	assert(table.concat(ns.Versus.Report("nope", "Ret Test"), "\n"):find("No fights for nope", 1, true))
	SlashCmdList.ROTATIONBUILDER("vs Ret Test vs Prot Test all")
	SlashCmdList.ROTATIONBUILDER("vs")
	C_DamageMeter.GetCombatSessionFromID, C_DamageMeter.GetCombatSessionSourceFromID = oldSession, nil
	C_Spell.GetSpellPowerCost, T.HealingDone, T.Absorbs, T.Deaths = nil, nil, nil, nil
	print("  compare two ok")
end

print("== extra tag per character")
do
	local db = ns.db
	local oldPulls, oldLabelBy, oldName = db.pulls, db.labelBy, UnitFullName
	-- each character has its own tag; empty, "default" or "none" clears it
	db.labelBy = {}
	UnitFullName = function() return "Carb", "Realm" end
	SlashCmdList.ROTATIONBUILDER("label Ret - Basic")
	assert(ns.GetLabel() == "Ret - Basic", "set on the paladin")
	UnitFullName = function() return "Scabs", "Realm" end
	assert(ns.GetLabel() == "default", "the priest has no tag")
	ns.SetLabel("new gear"); assert(ns.GetLabel() == "new gear", "priest tag")
	ns.SetLabel(""); assert(ns.GetLabel() == "default" and db.labelBy["Scabs-Realm"] == nil, "empty clears it")
	ns.SetLabel("None"); assert(ns.GetLabel() == "default", "'none' clears it")
	UnitFullName = function() return "Carb", "Realm" end
	assert(ns.GetLabel() == "Ret - Basic", "the paladin keeps theirs")

	-- the old shared tag: the first character to use it keeps it, other
	-- classes' fights with it lose it
	db.labelBy = {}
	db.settings.label = "Ret - Basic"
	db.pulls = {
		{ char = "Carb-Realm", class = "PALADIN", label = "Ret - Basic", time = 100 },
		{ char = "Carb-Realm", class = "PALADIN", label = "default", time = 50 },
		{ char = "Scabs-Realm", class = "PRIEST", label = "Ret - Basic", time = 200 },
		{ char = "Scabs-Realm", class = "PRIEST", label = "Ret - Basic", time = 210 },
		{ char = "Scabs-Realm", class = "PRIEST", label = "old test", time = 20 },
	}
	ns.MigrateLabel(db)
	assert(db.settings.label == nil, "shared setting removed")
	assert(db.labelBy["Carb-Realm"] == "Ret - Basic" and db.labelBy["Scabs-Realm"] == nil, "tag goes to the paladin only")
	assert(db.pulls[1].label == "Ret - Basic", "the paladin's fights keep it")
	assert(db.pulls[3].label == "default" and db.pulls[4].label == "default", "the priest's fights lose it")
	assert(db.pulls[5].label == "old test", "other tags untouched")
	assert(ns.labelMigration.fixed == 2, "two fights fixed")
	-- nothing to move: no-op
	ns.labelMigration = nil
	ns.MigrateLabel(db)
	assert(ns.labelMigration == nil and db.labelBy["Carb-Realm"] == "Ret - Basic", "second run changes nothing")

	db.pulls, db.labelBy, UnitFullName = oldPulls, oldLabelBy, oldName
	print("  extra tag ok")
end

-- the auto attack line under the tracker
do
	local SW = ns.Swing
	local oldClass, oldSpec, oldGet, oldTarget, oldRange, oldEnum = SW.class, ns.PlaySpec, GetTime, mockTarget, C_Spell.IsSpellInRange, Enum.PlayerSwingType
	local t, reach = 1000, true
	GetTime = function() return t end
	Enum.PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 }
	C_Spell.IsSpellInRange = function(id) return reach end
	SW.class, ns.PlaySpec, mockTarget = "SHAMAN", function() return "Enhancement" end, true
	local function tick() SW.driver.scripts.OnUpdate(SW.driver, 0.25) end
	fire("PLAYER_LEAVE_COMBAT"); tick()
	assert(SW.State() == "off" and SW.bar:IsShown() and SW.bar.text:GetText() == "AUTO ATTACK IS OFF", "in reach, not attacking: red")
	reach = false; tick()
	assert(SW.State() == nil and not SW.bar:IsShown(), "enemy far away, not attacking: hidden")
	fire("PLAYER_ENTER_COMBAT"); tick()
	assert(SW.State() == "far", "attacking out of reach: orange")
	reach = true; tick()
	assert(SW.State() == "ready", "attacking, no swing seen yet")
	fire("PLAYER_SWING", 3.6, 0); t = 1000.9; tick()
	local st, fill, left = SW.State()
	assert(st == "swing" and math.abs(fill - 0.25) < 0.001 and math.abs(left - 2.7) < 0.001, "a quarter through a 3.6 sec swing")
	fire("PLAYER_SWING", 1.5, 1)
	assert(math.abs(select(2, SW.State()) - 0.25) < 0.001, "the off hand doesn't restart it")
	-- a spell with a cast time restarts the swing, an instant doesn't
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 8042)
	assert(select(2, SW.State()) > 0.2, "instant: swing goes on")
	fire("UNIT_SPELLCAST_START", "player", "g2", 403); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 403)
	assert(select(2, SW.State()) == 0, "hard cast: swing starts over")
	-- haste halfway through: half of the new, shorter swing is left
	t = t + 1.8
	local oldSpeed = UnitAttackSpeed
	UnitAttackSpeed = function() return 1.8 end
	fire("UNIT_ATTACK_SPEED", "player")
	st, fill, left = SW.State()
	assert(math.abs(fill - 0.5) < 0.001 and math.abs(left - 0.9) < 0.001, "haste rescales the time left")
	-- numbers the game hides: still says you're attacking, no error
	issecretvalue = function(v) return v == "SECRET" end
	UnitAttackSpeed = function() return "SECRET" end
	fire("PLAYER_SWING", "SECRET", "SECRET"); tick()
	assert(SW.State() == "ready", "hidden swing time: attacking, no countdown")
	issecretvalue, UnitAttackSpeed = nil, oldSpeed
	-- casters aren't told to melee
	fire("PLAYER_LEAVE_COMBAT")
	ns.PlaySpec = function() return "Elemental" end; tick()
	assert(SW.State() == nil, "elemental: no nagging")
	SW.class = "MAGE"; tick()
	assert(SW.State() == nil, "mage: no nagging")
	SW.class = "WARRIOR"; tick()
	assert(SW.State() == "off", "warrior: red")
	SlashCmdList.ROTATIONBUILDER("swing off"); tick()
	assert(not SW.bar:IsShown(), "/rb swing off hides it")
	SlashCmdList.ROTATIONBUILDER("swing"); tick()
	assert(SW.bar:IsShown(), "/rb swing brings it back")
	mockTarget = false; tick()
	assert(not SW.bar:IsShown(), "no target: hidden")
	SW.class, ns.PlaySpec, GetTime, mockTarget, C_Spell.IsSpellInRange, Enum.PlayerSwingType = oldClass, oldSpec, oldGet, oldTarget, oldRange, oldEnum
	print("  swing bar ok")
end

print("ALL CHECKS PASSED")
