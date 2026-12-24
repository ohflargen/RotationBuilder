local ADDON, ns = ...

-- RotationBuilder's own talent builds: written by hand where we have a reason
-- to differ from Icy Veins. Same shape as TalentPlans.lua (one point a level
-- from 10, each step { talent, rank reached }), plus pick = true and why =
-- { reasons }. A pick goes first in its class's list and is preferred over
-- Icy Veins' builds of the same spec whenever your points fit both.
--
-- Row gates checked against ClassCodex's tree data (row N needs 5*(N-1)
-- points in the tree): every point below is legal at its level.

local PICKS = {
	HUNTER = {
		{ spec = "beast-mastery", label = "Beast Mastery", specLabel = "Beast Mastery", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			-- (from Forever's own tooltips, /rb dump of a level 26 hunter, 2026-12-23)
			why = {
				"Intimidation at 30, not 36: it comes the moment row 5 opens, ahead of Bestial Discipline and the last Ferocity points.",
				"Endurance Training 3 (+9% pet health and armor) instead of Improved Revive Pet and Pathfinding: row 3 needs 3 points beyond Deadly Aspects and Focused Fire, and while leveling your pet tanks, so its health beats a faster revive or Cheetah.",
				"Frenzy 5, not 3-4: it feeds on the pet crits Ferocity buys.",
				"After Bestial Wrath, for leveling: Spirit Bond 2 (you and your pet regain 2% health every 10 sec, less eating and Mend Pet) and Improved Tracking 5 (+5% damage to the creature type you track, always on while questing).",
				"For dungeons and raids at 60, swap Spirit Bond, Improved Tracking and Improved Stings for Mortal Shots 5 and Improved Stings 3 (Icy Veins' PvE build: /rb talents path pve).",
			},
			steps = {
				-- 10-40: Beast Mastery to Bestial Wrath (31 points)
				{ "Deadly Aspects", 5 }, { "Focused Fire", 2 }, { "Endurance Training", 3 },
				{ "Bestial Swiftness", 1 }, { "Unleashed Fury", 4 }, { "Summon Hawk", 1 },
				{ "Unleashed Fury", 5 }, { "Ferocity", 3 }, { "Intimidation", 1 },
				{ "Bestial Discipline", 2 }, { "Ferocity", 5 }, { "Frenzy", 5 }, { "Bestial Wrath", 1 },
				-- 41-60: leveling extras (20 points)
				{ "Spirit Bond", 2 }, { "Improved Tracking", 5 }, { "Lethal Attacks", 5 },
				{ "Careful Aim", 5 }, { "Rapid Killing", 2 }, { "Improved Stings", 1 },
			} },
	},
	PRIEST = {
		-- (from Forever's tooltips, /rb dump of a level 27 Holy priest, 2026-12-23)
		{ spec = "holy", label = "Holy", specLabel = "Holy", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"A Smite priest: Holy and Discipline talents that make Smite hit hard and cheap, and still heal well in a group. Icy Veins' Holy leveling build starts in Shadow (Spirit Tap, Wand Specialization) and only becomes Holy later.",
				"Power in Light 5 early: Smite hits 15% harder on a target with your Holy Fire or Shadow Word: Pain, and the rotation keeps one of them up.",
				"Divine Fury 5 (Smite 0.5 sec faster), Searing Light 2 (+10% Holy damage), Mental Agility 3 and Meditation 3 (mana).",
				"Twilight Focus and Holy Reach also open the deeper Holy rows; Twilight Focus keeps Smite from being pushed back while a mob hits you.",
				"Penance at 47: a Discipline talent, but the best spell you get either way: damage, or a heal when you're in trouble.",
			},
			steps = {
				{ "Holy Specialization", 5 }, { "Divine Fury", 5 }, { "Power in Light", 5 },
				{ "Twin Disciplines", 5 }, { "Mental Agility", 3 }, { "Improved Renew", 3 },
				{ "Twilight Focus", 2 }, { "Searing Light", 2 }, { "Meditation", 3 },
				{ "Mental Strength", 4 }, { "Penance", 1 }, { "Twilight Focus", 3 }, { "Holy Reach", 2 },
				{ "Spiritual Guidance", 5 }, { "Mental Strength", 5 }, { "Spiritual Healing", 3 },
				{ "Inner Focus", 1 },
			} },
	},
	SHAMAN = {
		-- (from Forever's tooltips, /rb dump of a level 21 Enhancement shaman, 2026-12-23)
		{ spec = "enhancement", label = "Enhancement", specLabel = "Enhancement", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Intellect is a damage stat here: Mental Dexterity turns all of it into Attack Power and Mental Quickness 30% of it into spell power, so Ancestral Knowledge 5 (+10% Intellect) beats Anticipation's dodge.",
				"Flurry 5 right after Stormstrike (25-30), not at the very end: with Thundering Strikes' crit it's your biggest melee boost.",
				"Maelstrom Weapon 5 (35-39), not 1: at 5 stacks Lightning Bolt is instant, free and 75% stronger.",
				"Rage of the Farseer at 40 (30% attack speed) and Elemental Weapons 3; Icy Veins' leveling build takes neither, and drifts into Restoration (Tidal Focus, Mindfulness) instead.",
				"Then Elemental for the shocks: Concussion, Elemental Devastation, Call of Flame (Searing Totem and Flame Shock), Elemental Focus, Convection.",
			},
			steps = {
				{ "Thundering Strikes", 5 }, { "Mental Dexterity", 3 }, { "Ancestral Knowledge", 2 },
				{ "Shamanistic Focus", 1 }, { "Anticipation", 1 }, { "Ancestral Knowledge", 5 },
				{ "Stormstrike", 1 }, { "Flurry", 5 }, { "Mental Quickness", 2 }, { "Improved Stormstrike", 2 },
				{ "Maelstrom Weapon", 5 }, { "Rage of the Farseer", 1 }, { "Elemental Weapons", 3 },
				{ "Spirit Weapons", 1 },
				-- 45-60: Elemental (16 points)
				{ "Concussion", 5 }, { "Elemental Devastation", 3 }, { "Call of Flame", 3 },
				{ "Elemental Focus", 1 }, { "Convection", 4 },
			} },
	},
	-- (from Forever's tooltips, /rb dump of a level 20 druid, 2026-12-23. The
	-- tree: Balance left, Feral middle, Restoration right; Heart of the Wild
	-- and Naturalist sit in Restoration's first two rows on this client.)
	DRUID = {
		{ spec = "feral", label = "Feral", specLabel = "Feral", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"One build for both forms: Cat for questing (no drinking between pulls), Bear when a group needs a tank. Thick Hide 3 early: more armor in either form.",
				"Genesis: on Forever it makes all your periodic damage and healing stronger, so your Rake, Rip and Lacerate bleeds and your Rejuvenation too. Icy Veins only takes it at the very end.",
				"Feral Swiftness 2 at 20-21: 30% faster in Cat Form before you have Travel Form, and 4% dodge.",
				"Savage Fury 2 (+20% to Claw, Rake, Shred, Maul and Swipe) at 22-23, then Sharpened Claws (crit), Feral Charge (Bear: charge in, interrupt) and Predatory Strikes.",
				"Leader of the Pack and Natural Instinct at 32-34: Natural Instinct also adds 25% of your Intellect to your healing, so you can still heal yourself or a group between forms.",
				"Rend and Tear 5 (+20% on bleeding targets) at 37-41: Rake, Rip and Lacerate keep the target bleeding. Then Shifting Power (Cat: mana into Energy) and Primal Bite (Bear) at 42-43; Lacerate (Bear) at 35.",
				"After 43, Restoration's first rows: Heart of the Wild (+10% Strength in Cat, +20% Stamina in Bear) and Naturalist. The last point is the Starlight Wrath you already have.",
			},
			steps = {
				{ "Ferocity", 5 }, { "Thick Hide", 3 }, { "Genesis", 2 },
				{ "Feral Swiftness", 2 }, { "Savage Fury", 2 }, { "Sharpened Claws", 2 }, { "Feral Charge", 1 },
				{ "Predatory Strikes", 3 }, { "Blood Frenzy", 2 }, { "Leader of the Pack", 1 },
				{ "Natural Instinct", 2 }, { "Lacerate", 1 }, { "Predatory Discipline", 1 }, { "Rend and Tear", 5 },
				{ "Shifting Power", 1 }, { "Primal Bite", 1 },
				-- 44-60
				{ "Heart of the Wild", 5 }, { "Naturalist", 5 }, { "Genesis", 5 }, { "Nature's Majesty", 2 },
				{ "Furor", 1 }, { "Starlight Wrath", 1 },
			} },
		{ spec = "balance", label = "Balance", specLabel = "Balance", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Mana first: Starlight Wrath 5 (Wrath faster and half the mana) and Moonglow 3 (cheaper damage spells) by 17, so you drink less while leveling.",
				"Nature's Reach (hit), Nature's Splendor (longer Moonfire) and Moon and Stars (stronger Moonfire) at 18-22; Insect Swarm at 25.",
				"Vengeance 5 (bigger crits), Nature's Grace and Eclipse at 26-34, then Nature's Majesty and Genesis so Moonkin Form lands at 40, the earliest it can.",
				"No Dreamstate: it only helps when you Innervate someone else.",
				"After 40, Restoration's first rows: Heart of the Wild (+10% Intellect), Reflection (mana regeneration while casting), Naturalist and Nature's Focus (fewer pushbacks when hit).",
			},
			steps = {
				{ "Starlight Wrath", 5 }, { "Moonglow", 3 }, { "Nature's Reach", 2 }, { "Nature's Splendor", 1 },
				{ "Moon and Stars", 2 }, { "Genesis", 2 }, { "Insect Swarm", 1 }, { "Vengeance", 5 },
				{ "Nature's Grace", 1 }, { "Eclipse", 3 }, { "Nature's Majesty", 2 }, { "Genesis", 5 },
				{ "Moonkin Form", 1 },
				-- 41-60
				{ "Heart of the Wild", 5 }, { "Reflection", 3 }, { "Naturalist", 5 }, { "Nature's Focus", 5 },
				{ "Improved Starfire", 2 },
			} },
		{ spec = "restoration", label = "Restoration", specLabel = "Restoration", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"A healer who levels in groups. Icy Veins' Restoration leveling build spends its first 20 points in Balance; this one heals from the start.",
				"Heart of the Wild 5 (+10% Intellect) and Reflection 3 (50% of your mana regeneration keeps going while you cast) by 17: more mana for long dungeons.",
				"Bloom at 20 (Rejuvenation and Regrowth end with an extra heal), Gift of Nature 5 (+10% healing), Swiftmend at 26, Improved Rejuvenation.",
				"Nature's Swiftness at 30, Living Spirit (+15% Spirit, so Bloom heals more), Improved Regrowth, and Wild Growth (a group heal) at 40, the earliest it can.",
				"After 40: Nature's Focus (fewer pushbacks when hit), Genesis (stronger heals over time), Naturalist, Tranquil Spirit, Subtlety (less threat from heals).",
			},
			steps = {
				{ "Heart of the Wild", 5 }, { "Reflection", 3 }, { "Naturalist", 2 }, { "Bloom", 1 },
				{ "Gift of Nature", 5 }, { "Swiftmend", 1 }, { "Improved Rejuvenation", 3 },
				{ "Nature's Swiftness", 1 }, { "Living Spirit", 3 }, { "Tranquil Spirit", 1 },
				{ "Improved Regrowth", 5 }, { "Wild Growth", 1 },
				-- 41-60
				{ "Nature's Focus", 5 }, { "Genesis", 5 }, { "Naturalist", 5 }, { "Tranquil Spirit", 5 },
				{ "Subtlety", 3 },
			} },
	},
	-- (from Forever's tooltips, /rb dump of a level 16 Affliction warlock, 2026-12-23)
	WARLOCK = {
		{ spec = "affliction", label = "Affliction", specLabel = "Affliction", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Wrack at 40, not 51: while you channel it your Corruption, Bane of Agony and Siphon Life tick twice as fast, and Soul Siphon adds up to 36% to it. It's the best spell in the tree, so the first 30 points all go to Affliction.",
				"Improved Corruption 5 by 18: Corruption becomes instant (2 sec off its cast) and hits 10% harder. Suppression 5 for hit.",
				"Improved Drains and Soul Harvest at 20-24: Drain Life heals 20% more, and finishing a mob with Drain Soul doubles your mana regeneration for 10 sec. Less eating and drinking.",
				"Malevolence 5 (+5% Shadow crit) at 25-29, Siphon Life at 30, Soul Siphon, then Shadow Mastery 5 at 35-39: 2% more Shadow damage a point, so 10% on everything you cast. (Its tooltip shows one point's worth.)",
				"After Wrack: Nightfall and Pandemic (on Forever your DoTs can crit, and Pandemic doubles their crit bonus), Amplify Curse, Fel Concentration (Wrack and Drain Life keep going when you're hit).",
				"Then Demonology: Demonic Embrace (+15% Stamina), Fel Vitality (+15% mana, and pet health), Demonic Energies (your spells heal your pet) and Demonic Aegis.",
				"No Improved Bane of Agony (2% a point) or Improved Life Tap (its tooltip reads 0%).",
			},
			steps = {
				-- 10-40: Affliction to Wrack (31 points)
				{ "Suppression", 4 }, { "Improved Corruption", 5 }, { "Suppression", 5 },
				{ "Improved Drains", 3 }, { "Soul Harvest", 2 }, { "Malevolence", 5 },
				{ "Siphon Life", 1 }, { "Soul Siphon", 3 }, { "Nightfall", 1 }, { "Shadow Mastery", 5 },
				{ "Wrack", 1 },
				-- 41-60
				{ "Nightfall", 2 }, { "Pandemic", 3 }, { "Amplify Curse", 1 }, { "Fel Concentration", 3 },
				{ "Demonic Embrace", 5 }, { "Fel Vitality", 3 }, { "Demonic Energies", 2 }, { "Demonic Aegis", 2 },
			} },
	},
	-- (from Forever's tooltips, /rb dump of a level 20 Protection warrior, 2026-12-23)
	WARRIOR = {
		{ spec = "arms", label = "Arms", specLabel = "Arms", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Rage first, solo: Improved Charge at 15, Anger Management at 20, Spearing Strike (15 Rage a hit) at 25.",
				"No Improved Tactical Mastery: leveling solo you stay in Battle Stance (Overpower lives there), so keeping Rage through stance changes buys nothing.",
				"Weaponmaster 5 at 30 (crit, armor or extra attacks, by weapon) ahead of Improved Slam and Bloodthrill; Mortal Strike at 40 either way.",
				"No Lingering Rage (Icy Veins takes 5): it only slows Rage decay after a fight. Instead Cruelty, Unbridled Wrath, Sweeping Strikes for packs, Enrage, Reckless Swings and Blood Craze.",
			},
			steps = {
				{ "Improved Rend", 3 }, { "Deflection", 2 }, { "Improved Charge", 2 }, { "Improved Overpower", 2 },
				{ "Deflection", 3 }, { "Anger Management", 1 }, { "Deep Wounds", 3 }, { "Deflection", 4 },
				{ "Spearing Strike", 1 }, { "Two-Handed Weapon Specialization", 3 }, { "Impale", 1 },
				{ "Weaponmaster", 5 }, { "Improved Slam", 2 }, { "Bloodthrill", 2 }, { "Impale", 2 },
				{ "Mortal Strike", 1 },
				-- 41-60
				{ "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Sweeping Strikes", 1 }, { "Enrage", 5 },
				{ "Reckless Swings", 1 }, { "Blood Craze", 3 },
			} },
		{ spec = "fury", label = "Fury", specLabel = "Fury", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Enrage 5 at 20, not at the very end: while leveling you're hit all the time, and every hit can make your next ones stronger.",
				"Gore Drinker 2 (34-35): Death Wish, Bloodrage, Reckless Swings and Bloodthirst make your next swings heal you: less eating.",
				"Bloodthirst still at 40; Improved Whirlwind right after it.",
				"After 42: Blood Craze, Improved Berserker Rage, then Arms for Rage (Improved Heroic Strike, Improved Charge, Anger Management) and Improved Execute. No Improved Tactical Mastery: Fury stays in Berserker Stance.",
			},
			steps = {
				{ "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Enrage", 5 }, { "Furious Precision", 3 },
				{ "Dual Wield Specialization", 5 }, { "Death Wish", 1 }, { "Gore Drinker", 2 },
				{ "Reckless Swings", 1 }, { "Flurry", 3 }, { "Bloodthirst", 1 }, { "Improved Whirlwind", 2 },
				-- 43-60
				{ "Blood Craze", 3 }, { "Improved Berserker Rage", 2 }, { "Improved Heroic Strike", 3 },
				{ "Deflection", 5 }, { "Improved Charge", 2 }, { "Anger Management", 1 }, { "Improved Execute", 2 },
			} },
		{ spec = "protection", label = "Protection", specLabel = "Protection", leveling = true,
			pick = true, order = "rotationbuilder", points = 51,
			why = {
				"Same core as Icy Veins (it's good): Shield Specialization, Improved Revenge, Concussion Blow at 33, Bastion 35-39, Shield Slam at 40.",
				"Vanguard at 25 (Charge in Defensive Stance), Improved Sunder Armor and Focused Rage before Defiance: cheaper attacks and no stance dancing.",
				"Defiance (threat) waits until after Shield Slam: leveling solo, you're the only target. Tanking dungeons while you level? Take it earlier: /rb talents path dungeon shows Icy Veins' order.",
				"Then Improved Shield Wall and Fury's Cruelty, Unbridled Wrath and Enrage.",
			},
			steps = {
				{ "Shield Specialization", 5 }, { "Improved Revenge", 3 }, { "Improved Thunder Clap", 2 },
				{ "Master of Defense", 2 }, { "Last Stand", 1 }, { "Improved Thunder Clap", 3 },
				{ "Anticipation", 1 }, { "Vanguard", 1 }, { "Improved Sunder Armor", 3 }, { "Anticipation", 2 },
				{ "Focused Rage", 3 }, { "Concussion Blow", 1 }, { "Anticipation", 3 }, { "Bastion", 5 },
				{ "Shield Slam", 1 },
				-- 41-60
				{ "Defiance", 3 }, { "Improved Shield Wall", 2 }, { "Cruelty", 5 }, { "Unbridled Wrath", 5 },
				{ "Enrage", 5 },
			} },
	},
}

ns.TalentPlans = ns.TalentPlans or {}
for class, picks in pairs(PICKS) do
	local list = ns.TalentPlans[class] or {}
	ns.TalentPlans[class] = list
	for i = #picks, 1, -1 do table.insert(list, 1, picks[i]) end
end
