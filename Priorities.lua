local ADDON, ns = ...

-- Built-in weighted priorities for the dynamic tracker, one list per class
-- and talent spec.
--
-- Source: the Icy Veins "WoW Forever" single-target priority lists (as shipped
-- in ClassCodex's db_icyveins.lua, Nov 2026), turned into weights. Spell IDs
-- are the ones those guides use (usually the top rank); the engine matches
-- by NAME, so any rank you know counts and spells you haven't learned yet are
-- simply left out. That's why a level 12 character gets a sensible list from
-- the same data as a level 60 one.
--
-- Entry fields
--   id      spell ID, or a list of alternatives (the first one you know is used)
--   w       base weight. Highest ready weight is "cast this now".
--           ~100 combat buffs/openers, 80-95 maintenance and procs,
--           50-80 main attacks, 20-40 fillers, 1-10 last resorts.
--   kind    "dot"    your damage-over-time on the target: skipped while it's
--                    up, comes back when it's missing or has < 2 s left
--           "debuff" same, for non-damage debuffs (Sunder, Hunter's Mark, ...)
--           "buff"   a buff on yourself: skipped while you have it
--           "totem"  a totem: skipped while one of that element is down
--           "cd"     a combat cooldown: only suggested in combat, whenever ready
--   aura    the buff/debuff's name or spell ID when it differs from the spell's
--   dur     fallback duration (seconds) for kind dot/debuff/buff/totem, used
--           when the game hides auras in combat. Learned values replace it.
--   ooc     also suggest it out of combat (pre-buffs, openers)
--   combat  only in combat, even with an enemy targeted (Bloodrage)
--   opener  suggest it out of combat with an enemy targeted, even if it
--           normally needs a proc (Pyroblast)
--   glow    only when the game lights it up (proc highlight), e.g. Nightfall
--           Shadow Bolt; or when `procAura` is on you
--   procAura buff on you that also counts as the proc (name or ID)
--   power   needs at least this much Rage/Energy/Mana (when readable)
--   below   only when your Rage/Energy is below this (Tiger's Fury)
--   cp      needs at least this many combo points (when readable; otherwise
--           the game's own "usable" check decides)
--   manaBelow / healthAbove  percent of your own mana / health (Life Tap)
--   creature list of creature types the target must be (Exorcism)
--   melee   only in melee range (when the game says)
--   boost   list of { add = N, glow = true | aura = X | creature = {...} | pack = true }:
--           (pack: while 2 or more enemies are on you, see Enemies.lua)
--           extra weight while that's true. This is how procs and buffs
--           re-order the priority mid-fight.
--   onMe    only while your target is attacking you, not your pet
--   maxActive / dur  a summon with a limit: skipped while you've cast it
--           maxActive times in the last dur seconds (Summon Hawk: 2, 18)
--   note    tooltip text
--
-- Long buffs listed in Watch.lua (Blessings, Auras, armors, Arcane Intellect,
-- Mark of the Wild, aspects, ...) are dropped from these lists when they're
-- built: the tracker shows them in its watch row instead.
--
-- The tracker also adds, for every class: your racial and class combat
-- buffs (COMBAT_CDS below) and equipped on-use trinkets at weight 99 in
-- combat, and the class's auto attack / wand as weight 0, shown only when
-- nothing else is available.

local P = {}
ns.Priorities = P

local function L(...) return { ... } end

---------------------------------------------------------------------------
-- Combat buffs: short (< 5 min) offensive cooldowns. Suggested in combat
-- whenever they're off cooldown, for maximum uptime. Long buffs (30/60 min)
-- are not in here; defensive ones (Shield Wall, Evasion, Ice Block) neither.
---------------------------------------------------------------------------
P.COMBAT_CDS = {
	ALL = {
		{ id = L(20572, 33697, 33702), note = "Racial: Blood Fury" },
		{ id = L(26297, 20554, 26296, 26635), note = "Racial: Berserking" },
	},
	WARRIOR = {
		-- (Bloodrage isn't here: it costs health, so it's a conditional entry
		-- in the warrior lists below instead of an on-cooldown buff.)
		{ id = 12328, note = "Death Wish" },
		{ id = 1719, note = "Recklessness" },
	},
	ROGUE = {
		{ id = 13750, note = "Adrenaline Rush" },
		{ id = 13877, note = "Blade Flurry (also +20% attack speed)" },
		{ id = 14177, note = "Cold Blood: use before a finisher" },
	},
	MAGE = {
		{ id = 12042, note = "Arcane Power" },
		{ id = 11129, note = "Combustion" },
		{ id = 12043, note = "Presence of Mind" },
	},
	HUNTER = {
		{ id = 3045, note = "Rapid Fire" },
		{ id = 19574, note = "Bestial Wrath" },
	},
	PRIEST = {
		{ id = 14751, note = "Inner Focus" },
		{ id = 10060, note = "Power Infusion" },
	},
	SHAMAN = {
		{ id = 16166, note = "Elemental Mastery" },
		{ id = 16582, note = "Elemental cooldown (Icy Veins: use on cooldown)" },
		{ id = 425336, note = "Enhancement cooldown: pair with trinkets and racials" },
	},
	WARLOCK = {
		{ id = 18288, note = "Amplify Curse: right before your Bane/Curse" },
	},
	PALADIN = {
		{ id = 31884, note = "Avenging Wrath" },
	},
	DRUID = {},
}

-- Last resort when nothing else is ready (weight 0). First usable wins.
P.FALLBACK = {
	WARRIOR = L(6603), ROGUE = L(6603), PALADIN = L(6603),
	HUNTER = L(75, 6603),          -- Auto Shot, Auto Attack in melee
	SHAMAN = L(6603),
	DRUID = L(6603),
	MAGE = L(5019, 6603),          -- Shoot (wand)
	PRIEST = L(5019, 6603),
	WARLOCK = L(5019, 6603),
}

-- Spec used before you have talent points (or for healer specs while you
-- level solo): the damage list that fits best.
P.DEFAULT_SPEC = {
	WARRIOR = "arms", ROGUE = "combat", MAGE = "fire", HUNTER = "marksmanship",
	PRIEST = "shadow", SHAMAN = "elemental", WARLOCK = "affliction",
	PALADIN = "retribution", DRUID = "balance",
}
P.SPEC_ALIAS = {
	PRIEST = { discipline = "holy" },
	SHAMAN = { restoration = "elemental" },
	PALADIN = { holy = "retribution" },
	DRUID = { restoration = "balance" },
}

---------------------------------------------------------------------------
-- WARRIOR
---------------------------------------------------------------------------
local W_CHARGE = { id = 100, w = 100, opener = true, note = "Opener: free Rage. Only out of combat (or with Intercept/Warbringer if you have it)." }
local W_SHOUT = { id = 25289, w = 92, kind = "buff", ooc = true, dur = 120, note = "Keep Battle Shout up." }
local W_HS = { id = 25286, w = 20, power = 50, note = "Heroic Strike only with spare Rage." }
local W_REND = { id = 11574, w = 55, kind = "dot", dur = 21, note = "Keep the bleed up; don't refresh it early." }
-- Victory Rush (Forever, /rb dump 2026-12-23): usable 20 sec after a kill,
-- free damage and 10% of your health back.
local W_VR = { id = 402927, w = 89, note = "Victory Rush after a kill: free damage and 10% of your health back." }
-- Bloodrage costs health, which means more eating between pulls. Starting
-- cut-offs: only in combat, with Rage under BLOODRAGE_RAGE and health above
-- BLOODRAGE_HEALTH %. If the game hides your health, it isn't suggested.
local BLOODRAGE_RAGE, BLOODRAGE_HEALTH = 20, 70
local W_BLOODRAGE = { id = 2687, w = 95, combat = true, below = BLOODRAGE_RAGE, healthAbove = BLOODRAGE_HEALTH,
	note = "Bloodrage: only when you're short on Rage (under " .. BLOODRAGE_RAGE .. ") with health to spare (above "
		.. BLOODRAGE_HEALTH .. "%). It costs health, so it means more eating between pulls." }

P.WARRIOR = {
	arms = {
		W_CHARGE, W_SHOUT, W_BLOODRAGE, W_VR,
		{ id = 11585, w = 90, note = "Overpower: only after a dodge, so use it while it's lit." },
		{ id = 20662, w = 86, note = "Execute: target below 20%." },
		{ id = 21553, w = 82, note = "Mortal Strike on cooldown; save Rage for it." },
		{ id = 1310222, w = 70, boost = { { creature = L("Giant", "Dragonkin"), add = 25 } },
			note = "Top damage priority against Giants, Dragonkin and mounted enemies." },
		W_REND,
		{ id = 11605, w = 45, note = "Slam when you won't need to move." },
		W_HS,
		{ id = 7373, w = 8, power = 70, note = "Hamstring with lots of spare Rage, to fish for procs." },
	},
	fury = {
		W_CHARGE, W_SHOUT, W_BLOODRAGE, W_VR,
		{ id = 1680, w = 88, note = "Whirlwind whenever it's ready, even in execute range." },
		{ id = 23894, w = 86, note = "Bloodthirst between Whirlwinds." },
		{ id = 20662, w = 84, note = "Execute below 20%, without delaying Whirlwind." },
		{ id = 1329555, w = 40, note = "When you need Rage and have health to spare." },
		{ id = 18499, w = 38, note = "Berserker Rage for Rage." },
		{ id = 11585, w = 35, note = "Overpower proc (Battle Stance)." },
		W_REND,
		{ id = 11605, w = 30, note = "Slam (filler while levelling, before Bloodthirst)." },
		{ id = 7373, w = 10, power = 70, note = "Hamstring with spare Rage to fish for Flurry/Windfury." },
		{ id = 25286, w = 20, power = 65, note = "Heroic Strike above ~65 Rage." },
	},
	protection = {
		W_CHARGE, W_SHOUT, W_BLOODRAGE, W_VR,
		{ id = 2565, w = 92, note = "Shield Block on cooldown against melee (off the GCD)." },
		{ id = 23925, w = 88, note = "Shield Slam: save Rage for it." },
		{ id = 25288, w = 86, note = "Revenge after a block, dodge or parry." },
		{ id = 12809, w = 75, note = "Concussion Blow on cooldown." },
		{ id = 11581, w = 65, kind = "debuff", dur = 30, note = "Thunder Clap: keep the attack speed slow up." },
		{ id = 11574, w = 55, kind = "dot", dur = 21, note = "Rend if the bleed is missing." },
		{ id = 11556, w = 50, kind = "debuff", dur = 30, note = "Demoralizing Shout, if nobody else covers it." },
		{ id = 11597, w = 40, note = "Sunder Armor between main attacks." },
		{ id = 25286, w = 20, power = 50, note = "Heroic Strike with extra Rage only." },
	},
}

---------------------------------------------------------------------------
-- ROGUE
---------------------------------------------------------------------------
local R_SND = { id = 6774, w = 90, kind = "buff", cp = 1, dur = 21, note = "Keep Slice and Dice up at all times." }
local R_RUPTURE = { id = 11275, w = 80, kind = "dot", cp = 5, dur = 16, note = "Rupture at 5 combo points if the target will live through it." }
local R_EVIS = { id = 31016, w = 72, cp = 5, note = "Eviscerate at 5 combo points once SnD and Rupture are up." }
local R_FORE = { id = 1329549, w = 85, note = "On cooldown; avoid it near full Energy." }

P.ROGUE = {
	assassination = {
		{ id = 11290, w = 100, opener = true, note = "Open from Stealth with Garrote." },
		R_SND, R_FORE, R_RUPTURE, R_EVIS,
		{ id = 399956, w = 34, note = "Mutilate to build combo points." },
		{ id = 11294, w = 30, note = "Sinister Strike to build combo points." },
	},
	combat = {
		{ id = 11290, w = 100, opener = true, note = "Open from Stealth with Garrote." },
		R_SND, R_FORE, R_RUPTURE, R_EVIS,
		{ id = 11294, w = 32, note = "Sinister Strike to build combo points." },
		{ id = 25300, w = 30, note = "Backstab (dagger builds, from behind)." },
	},
	subtlety = {
		{ id = 11269, w = 100, opener = true, note = "Ambush from Stealth." },
		{ id = 11275, w = 84, kind = "dot", cp = 5, dur = 16, note = "Rupture at 5 combo points." },
		{ id = 1316709, w = 82, cp = 5, note = "Maintain at 5 combo points: it buffs your other abilities." },
		R_SND,
		{ id = 1329549, w = 78, note = "On cooldown at 0-3 combo points." },
		{ id = 14278, w = 70, note = "Ghostly Strike on cooldown (don't overcap combo points)." },
		{ id = 16511, w = 34, note = "Hemorrhage: main builder." },
		{ id = 11294, w = 30, note = "Sinister Strike (before Hemorrhage)." },
		R_EVIS,
	},
}

---------------------------------------------------------------------------
-- MAGE
---------------------------------------------------------------------------
local M_ARMOR = { id = L(22783, 10220, 168), w = 90, kind = "buff", ooc = true, dur = 1800, note = "Keep an Armor up." }
local M_FIREBLAST = { id = 10199, w = 45, note = "Fire Blast: instant, on cooldown." }

P.MAGE = {
	arcane = {
		M_ARMOR,
		{ id = 25345, w = 80, glow = true, note = "Arcane Missiles when Missile Barrage is up." },
		{ id = 1326079, w = 65, note = "On cooldown." },
		M_FIREBLAST,
		{ id = 400574, w = 34, note = "Arcane Blast filler." },
		{ id = 25304, w = 30, note = "Frostbolt (filler while levelling)." },
		{ id = 25306, w = 28, note = "Fireball (filler while levelling)." },
	},
	fire = {
		M_ARMOR,
		{ id = 18809, w = 95, glow = true, opener = true, note = "Pyroblast to open, then when Heating Up / Hot Streak makes it instant." },
		{ id = 10207, w = 50, kind = "debuff", aura = 22959, dur = 30, note = "Scorch: keep Improved Scorch (Fire Vulnerability) up." },
		{ id = 10199, w = 60, note = "Fire Blast on cooldown." },
		{ id = 25345, w = 55, glow = true, note = "Arcane Missiles with Missile Barrage." },
		{ id = 401502, w = 34, note = "Main filler (Frostfire build)." },
		{ id = 25306, w = 32, note = "Fireball filler." },
		{ id = 400574, w = 31, note = "Arcane Blast (Combustion build)." },
	},
	frost = {
		M_ARMOR,
		{ id = 13033, w = 75, kind = "buff", dur = 60, note = "Ice Barrier: recast when Frigid Power has < 3 s left." },
		{ id = 400640, w = 70, glow = true, note = "Ice Lance with Fingers of Frost or on a frozen target." },
		{ id = 10161, w = 40, glow = true, note = "Cone of Cold with 5 Winter's Chill stacks." },
		M_FIREBLAST,
		{ id = 25304, w = 30, note = "Frostbolt, constantly." },
		{ id = 25306, w = 20, note = "Fireball (before Frostbolt is trained)." },
	},
}

---------------------------------------------------------------------------
-- HUNTER
---------------------------------------------------------------------------
local H_MARK = { id = 14325, w = 96, kind = "debuff", dur = 120, opener = true, note = "Hunter's Mark before you pull." }
local H_STING = { id = 25295, w = 70, kind = "dot", dur = 15, note = "Serpent Sting: don't reapply until it ends." }
local H_ASPECT = { id = L(25296, 13165), w = 90, kind = "buff", ooc = true, dur = 3600, note = "Aspect of the Hawk." }

-- From Forever's tooltips (/rb dump, 2026-12-23): Summon Hawk shares its
-- cooldown with Arcane Shot, and Multi-Shot shares one with Aimed Shot (and
-- Strider Kick). So: a hawk while fewer than 2 are out, else Arcane Shot.
-- Multi-Shot fills the Auto Shot gaps on one enemy too, while your mana is
-- at 50% or more (Enemies.lua). There it sits below Aimed Shot (the bigger
-- hit on their shared cooldown); with a pack it jumps above it.
local H_HAWK = { id = 1293241, w = 82, maxActive = 2, dur = 18,
	note = "Summon Hawk while fewer than 2 hawks are out (18 sec each). Shares its cooldown with Arcane Shot." }
local H_MULTI = { id = 25294, w = 76, boost = { { pack = true, add = 10 } },
	note = "Multi-Shot: with 2 or more enemies on you, before Aimed Shot (they share a cooldown). On one enemy, after Aimed Shot while your mana is 50% or more. It hits 3 targets: mind mobs standing next to yours." }
-- Intimidation: the pet's stun "generates high threat": the way to pull a
-- mob back off you. Kept for that rather than spent on cooldown.
local H_INTIM = { id = 19577, w = 97, combat = true, onMe = true,
	note = "Intimidation when your target turns on you: the stun and its threat put it back on your pet." }

P.HUNTER = {
	["beast"] = {
		H_ASPECT, H_MARK, H_INTIM,
		H_HAWK,
		{ id = 20904, w = 78, note = "Aimed Shot on cooldown." },
		H_STING,
		{ id = 14287, w = 60, note = "Arcane Shot when your hawks are out." },
		H_MULTI,
		{ id = 14271, w = 70, melee = true, note = "Mongoose Bite after a dodge, when something reaches you." },
		{ id = 14266, w = 50, melee = true, note = "Raptor Strike in melee." },
		{ id = 14305, w = 40, melee = true, note = "Immolation Trap in melee range." },
	},
	marksmanship = {
		H_ASPECT, H_MARK,
		{ id = 7032, w = 82, note = "On cooldown." },
		{ id = 20904, w = 80, note = "Aimed Shot on cooldown." },
		H_STING,
		{ id = 14287, w = 60, note = "Arcane Shot on cooldown." },
		H_MULTI,
		{ id = 14271, w = 70, melee = true, note = "Mongoose Bite after a dodge, when something reaches you." },
		{ id = 14266, w = 50, melee = true, note = "Raptor Strike in melee." },
		{ id = 14305, w = 40, melee = true, note = "Immolation Trap in melee range." },
	},
	survival = {
		H_ASPECT, H_MARK,
		{ id = 14271, w = 85, melee = true, note = "Mongoose Bite after a dodge." },
		{ id = 14305, w = 80, melee = true, kind = "debuff", dur = 15, note = "Immolation Trap: keep it active in melee." },
		{ id = 1293241, w = 78, maxActive = 2, dur = 18,
			note = "Summon Hawk while fewer than 2 are out, if talented. Shares its cooldown with Arcane Shot." },
		{ id = 14266, w = 74, melee = true, note = "Raptor Strike on cooldown." },
		{ id = 1317257, w = 72, note = "On cooldown." },
		{ id = 20904, w = 70, note = "Aimed Shot on cooldown." },
		H_STING,
		{ id = 14287, w = 60, note = "Arcane Shot on cooldown." },
		H_MULTI,
		{ id = 14271, w = 70, melee = true, note = "Mongoose Bite after a dodge, when something reaches you." },
	},
}

---------------------------------------------------------------------------
-- PRIEST (Holy and Discipline level as Smite priests: the holy list)
---------------------------------------------------------------------------
P.PRIEST = {
	-- RotationBuilder's own, from Forever's tooltips (/rb dump, 2026-12-23).
	-- Power in Light makes Smite and Penance hit 15% harder on a target with
	-- your Holy Fire or Shadow Word: Pain, so one of those stays up and Smite
	-- does the rest. Shadow spells a Holy priest has anyway (Mind Blast,
	-- Devouring Plague) fill the gaps; the wand and Dark Sacrifice cover
	-- mana.
	holy = {
		{ id = 10952, w = 91, kind = "buff", ooc = true, dur = 600, note = "Inner Fire." },
		{ id = 15261, w = 95, opener = true, note = "Holy Fire to pull: a big hit, and its burn switches Power in Light on." },
		{ id = 10894, w = 86, kind = "dot", dur = 18, note = "Shadow Word: Pain: keep it up (it also switches Power in Light on)." },
		{ id = 15261, w = 75, kind = "dot", dur = 10, note = "Holy Fire again once its burn has ended." },
		{ id = 19280, w = 70, kind = "dot", dur = 24, note = "Devouring Plague on longer fights: its damage heals you." },
		{ id = 402174, w = 68, note = "Penance on cooldown (talent): damage, or a heal on yourself in trouble." },
		{ id = 10947, w = 64, note = "Mind Blast on cooldown." },
		{ id = 1277324, w = 50, manaBelow = 25, healthAbove = 80,
			note = "Dark Sacrifice only when low on mana with health to spare: it costs health." },
		{ id = 5019, w = 35, manaBelow = 30, note = "Wand while mana is low; back to Smite once it recovers." },
		{ id = 10934, w = 30, note = "Smite: the filler." },
	},
	shadow = {
		{ id = 15473, w = 97, kind = "buff", ooc = true, dur = 3600, note = "Shadowform." },
		{ id = 10952, w = 91, kind = "buff", ooc = true, dur = 600, note = "Inner Fire." },
		{ id = 10947, w = 95, opener = true, note = "Pre-cast Mind Blast." },
		{ id = 10894, w = 86, kind = "dot", dur = 24, note = "Keep Shadow Word: Pain up." },
		{ id = 19280, w = 82, kind = "dot", dur = 24, note = "Keep Devouring Plague up." },
		{ id = 1309636, w = 66, note = "On cooldown." },
		{ id = 15286, w = 70, kind = "debuff", dur = 60, note = "Keep Vampiric Embrace up." },
		{ id = 10947, w = 64, note = "Mind Blast on cooldown." },
		{ id = 15261, w = 40, note = "Holy Fire (while levelling)." },
		{ id = 18807, w = 32, note = "Mind Flay filler." },
		{ id = 10934, w = 25, note = "Smite filler (before Mind Flay)." },
	},
}

---------------------------------------------------------------------------
-- WARLOCK (Banes are the curse-slot DoTs on this client)
---------------------------------------------------------------------------
local WL_ARMOR = { id = L(11735, 696, 706, 687), w = 90, kind = "buff", ooc = true, dur = 1800, note = "Keep Demon Armor up." }
local WL_TAP = { id = 11689, w = 50, manaBelow = 30, healthAbove = 60, note = "Life Tap when low on mana with health to spare." }
local WL_CORR = { id = 25311, w = 85, kind = "dot", dur = 18, note = "Corruption: refresh as it expires." }
local WL_AGONY = { id = 11713, w = 80, kind = "dot", dur = 24, note = "Bane of Agony: let it finish before reapplying." }
-- Affliction (checked against Forever's tooltips, /rb dump 2026-12-23): Bane
-- of Agony starts slowly and builds up over its 24 sec, so it goes on first.
local WL_AGONY_FIRST = { id = 11713, w = 87, kind = "dot", dur = 24,
	note = "Bane of Agony first: it starts slowly and builds up, so the sooner it's on, the more it does." }
local WL_IMMO = { id = 25309, w = 82, kind = "dot", dur = 15, note = "Immolate: time the next cast to land as it expires." }

P.WARLOCK = {
	affliction = {
		WL_ARMOR,
		{ id = 25307, w = 92, glow = true, procAura = 17941, note = "Shadow Bolt only when Nightfall (Shadow Trance) makes it instant." },
		WL_AGONY_FIRST, WL_CORR,
		{ id = 18881, w = 76, kind = "dot", dur = 30, note = "Siphon Life." },
		WL_TAP,
		{ id = 1316697, w = 30, note = "Wrack once all your DoTs are up: they tick twice as fast while you channel it." },
		{ id = 5019, w = 8, note = "Wand while the DoTs tick (free, saves mana)." },
		{ id = 25307, w = 5, note = "Shadow Bolt (no wand)." },
	},
	demonology = {
		WL_ARMOR, WL_CORR, WL_IMMO, WL_AGONY, WL_TAP,
		{ id = 25307, w = 30, note = "Shadow Bolt when everything else is covered." },
	},
	destruction = {
		WL_ARMOR,
		{ id = L(1293817, 18932), w = 88, note = "Conflagrate on cooldown while Immolate is up." },
		WL_IMMO, WL_CORR, WL_AGONY,
		{ id = 18871, w = 45, note = "Shadowburn when the fire buff is missing or about to drop." },
		WL_TAP,
		{ id = 412758, w = 33, note = "Incinerate filler." },
		{ id = 25307, w = 30, note = "Shadow Bolt filler." },
	},
}

---------------------------------------------------------------------------
-- PALADIN (Holy levels with the Retribution list)
---------------------------------------------------------------------------
local PA_SEAL = { id = L(20920, 20293, 21084), w = 93, kind = "buff", ooc = true, dur = 30, note = "Keep a Seal up (Command, else Righteousness)." }
local PA_BLESS = { id = L(25291, 19838, 19740), w = 88, kind = "buff", ooc = true, dur = 300, note = "Blessing of Might on yourself." }
local PA_UNDEAD = L("Undead", "Demon")

P.PALADIN = {
	retribution = {
		PA_SEAL, PA_BLESS,
		{ id = 24239, w = 90, note = "Hammer of Wrath below 20%." },
		{ id = 20271, w = 82, note = "Judgement on cooldown." },
		{ id = 10333, w = 78, note = "On cooldown." },
		{ id = 10314, w = 75, creature = PA_UNDEAD, note = "Exorcism against Undead and Demons." },
		{ id = 20924, w = 60, note = "Consecration on cooldown." },
		{ id = 20930, w = 58, note = "Holy Shock (Shockadin)." },
		{ id = 10318, w = 45, creature = PA_UNDEAD, note = "Holy Wrath against Undead and Demons." },
	},
	protection = {
		{ id = 25780, w = 96, kind = "buff", ooc = true, dur = 1800, note = "Righteous Fury when tanking." },
		PA_SEAL,
		{ id = 1311649, w = 92, kind = "buff", note = "Maintain when tanking." },
		{ id = 20924, w = 84, note = "Consecration, as Mana allows." },
		{ id = 20271, w = 82, note = "Judgement as much as possible." },
		{ id = 20928, w = 80, note = "Holy Shield as much as possible." },
		{ id = 10333, w = 70, note = "On cooldown." },
		{ id = 10314, w = 60, creature = PA_UNDEAD, note = "Exorcism against Undead and Demons." },
	},
}

---------------------------------------------------------------------------
-- SHAMAN (Restoration levels with the Elemental list)
---------------------------------------------------------------------------
local SH_SHIELD = { id = 10432, w = 90, kind = "buff", ooc = true, dur = 600, note = "Lightning Shield." }
local SH_FLAME = { id = 29228, w = 80, kind = "dot", dur = 12, note = "Flame Shock: refresh when it falls off." }

P.SHAMAN = {
	elemental = {
		SH_SHIELD, SH_FLAME,
		{ id = 10438, w = 70, kind = "totem", slot = 1, dur = 55, note = "Searing Totem (Fire)." },
		{ id = 10605, w = 60, note = "Chain Lightning on cooldown (outside your Elemental Mastery window)." },
		{ id = 15208, w = 30, note = "Lightning Bolt: main filler." },
		{ id = 10414, w = 25, note = "Earth Shock (moving / before Lightning Bolt ranks up)." },
	},
	-- Checked against Forever's tooltips (/rb dump, 2026-12-23): Stormstrike
	-- makes your next Earth Shock or Lightning Bolt hit 20% harder, so it
	-- comes before Earth Shock; Magma Totem and Fire Nova are area spells
	-- (packs only, see Enemies.lua), Searing Totem is the single-target one;
	-- Fire Nova is spell 408341 on this client.
	enhancement = {
		SH_SHIELD,
		{ id = 10587, w = 88, kind = "totem", slot = 1, dur = 20, note = "Magma Totem in a pack." },
		{ id = 10438, w = 87, kind = "totem", slot = 1, dur = 55, note = "Searing Totem (Fire)." },
		{ id = 8075, w = 84, kind = "totem", slot = 2, dur = 300, note = "Strength of Earth Totem (Earth): in a group, or on an elite or boss." },
		{ id = 8512, w = 83, kind = "totem", slot = 4, dur = 120, note = "Windfury Totem (Air)." },
		SH_FLAME,
		{ id = 17364, w = 85, note = "Stormstrike on cooldown: your next Earth Shock or Lightning Bolt hits 20% harder." },
		{ id = 15208, w = 92, glow = true, note = "Lightning Bolt with 5 Maelstrom Weapon stacks." },
		{ id = 10414, w = 60, note = "Earth Shock, best right after Stormstrike." },
		{ id = L(408341, 8349), w = 50, note = "Fire Nova in a pack, with a Fire Totem down." },
	},
}

---------------------------------------------------------------------------
-- DRUID (Restoration levels with the Balance list). Cat and Bear abilities
-- share one Feral list: the game reports the other form's abilities as
-- unusable, so only your current form's show up.
---------------------------------------------------------------------------
local D_MOTW = { id = 9885, w = 93, kind = "buff", ooc = true, dur = 1800, note = "Mark of the Wild." }
local D_THORNS = { id = 9910, w = 91, kind = "buff", ooc = true, dur = 600, note = "Thorns." }

P.DRUID = {
	balance = {
		D_MOTW, D_THORNS,
		{ id = 24858, w = 96, kind = "buff", ooc = true, dur = 3600, note = "Moonkin Form." },
		{ id = 9912, w = 95, opener = true, note = "Wrath to open." },
		{ id = 24977, w = 85, kind = "dot", dur = 12, note = "Insect Swarm: keep it up, don't refresh early." },
		{ id = 9835, w = 82, kind = "dot", dur = 12, note = "Moonfire: keep it up, don't refresh early." },
		{ id = 25298, w = 30, boost = { { aura = 408248, add = 40 }, { glow = true, add = 40 } },
			note = "Starfire: jumps ahead while Eclipse charges from Wrath are up." },
		{ id = 9912, w = 32, note = "Wrath, then Starfires." },
	},
	feral = {
		D_MOTW, D_THORNS,
		{ id = L(17392, 9907), w = 70, kind = "debuff", dur = 40, note = "Faerie Fire (Feral)." },
		-- Cat
		{ id = 1322605, w = 88, below = 50, note = "At ~50 Energy or less." },
		{ id = 9896, w = 82, kind = "dot", cp = 5, dur = 16, note = "Rip at 5 combo points unless it's up." },
		{ id = 9904, w = 78, kind = "dot", dur = 9, note = "Rake unless it's up." },
		{ id = 31018, w = 75, cp = 5, power = 35, note = "Ferocious Bite at 5 CP with Rip up (4+ s left)." },
		{ id = 9830, w = 34, boost = { { aura = 16870, add = 60 }, { glow = true, add = 60 } },
			note = "Shred; spend Clearcasting (Omen of Clarity) on it." },
		{ id = 9850, w = 36, note = "Claw to build combo points." },
		-- Bear (Forever's talents, /rb dump 2026-12-23: Feral Charge row 3,
		-- Lacerate row 4, Primal Bite row 7; Swipe only in a pack, Enemies.lua)
		{ id = 1238122, w = 96, opener = true, note = "Feral Charge in: it also interrupts a cast." },
		{ id = 407995, w = 80, note = "Primal Bite on cooldown: a big hit with a lot of threat." },
		{ id = 414644, w = 60, note = "Lacerate: stack it to 5 and keep it rolling (it holds threat)." },
		{ id = 9898, w = 50, kind = "debuff", dur = 30, note = "Demoralizing Roar." },
		{ id = 779, w = 45, note = "Swipe with 2 or more enemies on you." },
		{ id = 9881, w = 40, power = 35, note = "Maul at 35+ Rage." },
	},
}

---------------------------------------------------------------------------
-- Lookup
---------------------------------------------------------------------------

local function SpecKey(class, specName)
	local key = specName and specName:lower():match("^(%a+)")
	local lists = P[class]
	if not lists then return nil end
	local alias = P.SPEC_ALIAS[class]
	if key and alias and alias[key] then key = alias[key] end
	if key and lists[key] then return key, false end
	return P.DEFAULT_SPEC[class], true
end

-- Returns the list for your class and spec, its key, and whether it's the
-- default (no talent spec chosen yet).
function P.For(class, specName)
	local key, default = SpecKey(class, specName)
	local lists = P[class]
	return lists and key and lists[key], key, default
end
