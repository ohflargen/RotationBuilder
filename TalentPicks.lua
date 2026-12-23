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
			why = {
				"Intimidation at 30, not 36: it comes the moment row 5 opens, ahead of Bestial Discipline and the last Ferocity points.",
				"Endurance Training 3 instead of Improved Revive Pet and Pathfinding: while leveling your pet tanks, so pet health beats faster revives and a faster Cheetah.",
				"Bestial Wrath at 40, then the same Marksmanship finish as Icy Veins' PvE build.",
			},
			steps = {
				-- 10-40: Beast Mastery to Bestial Wrath (31 points)
				{ "Deadly Aspects", 5 }, { "Focused Fire", 2 }, { "Endurance Training", 3 },
				{ "Bestial Swiftness", 1 }, { "Unleashed Fury", 4 }, { "Summon Hawk", 1 },
				{ "Unleashed Fury", 5 }, { "Ferocity", 3 }, { "Intimidation", 1 },
				{ "Bestial Discipline", 2 }, { "Ferocity", 5 }, { "Frenzy", 5 }, { "Bestial Wrath", 1 },
				-- 41-60: Marksmanship (20 points)
				{ "Lethal Attacks", 5 }, { "Careful Aim", 5 }, { "Improved Stings", 3 },
				{ "Rapid Killing", 2 }, { "Mortal Shots", 5 },
			} },
	},
}

ns.TalentPlans = ns.TalentPlans or {}
for class, picks in pairs(PICKS) do
	local list = ns.TalentPlans[class] or {}
	ns.TalentPlans[class] = list
	for i = #picks, 1, -1 do table.insert(list, 1, picks[i]) end
end
