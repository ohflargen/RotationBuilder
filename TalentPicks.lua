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
}

ns.TalentPlans = ns.TalentPlans or {}
for class, picks in pairs(PICKS) do
	local list = ns.TalentPlans[class] or {}
	ns.TalentPlans[class] = list
	for i = #picks, 1, -1 do table.insert(list, 1, picks[i]) end
end
