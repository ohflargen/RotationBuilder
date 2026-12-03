local ADDON, ns = ...

-- Icy Veins "WoW Forever" leveling talent builds, one point per level from
-- level 10. Generated from ClassCodex's Data/db_icyveins.lua; don't edit by
-- hand. Each step is { talent, rank reached }, in the order the guide spends
-- the points.

ns.TalentPlans = {
	DRUID = {
		{ spec = "balance", label = "Balance", points = 51, steps = {
			{ "Starlight Wrath", 5 }, { "Nature's Reach", 2 }, { "Moonglow", 1 }, { "Nature's Majesty", 2 }, 
			{ "Nature's Splendor", 1 }, { "Moonglow", 3 }, { "Genesis", 2 }, { "Insect Swarm", 1 }, 
			{ "Nature's Focus", 5 }, { "Reflection", 3 }, { "Genesis", 5 }, { "Moon and Stars", 1 }, 
			{ "Nature's Grace", 1 }, { "Eclipse", 3 }, { "Moon and Stars", 2 }, { "Improved Starfire", 2 }, 
			{ "Vengeance", 3 }, { "Moonkin Form", 1 }, { "Vengeance", 5 }, { "Naturalist", 2 }, 
			{ "Bloom", 1 }, { "Naturalist", 5 }, { "Heart of the Wild", 4 }
		} },
		{ spec = "feral", label = "Feral", points = 51, steps = {
			{ "Ferocity", 5 }, { "Feral Instinct", 3 }, { "Feral Swiftness", 2 }, { "Feral Charge", 1 }, 
			{ "Savage Fury", 2 }, { "Sharpened Claws", 2 }, { "Lacerate", 1 }, { "Blood Frenzy", 2 }, 
			{ "Predatory Discipline", 1 }, { "Predatory Strikes", 1 }, { "Leader of the Pack", 1 }, 
			{ "Natural Instinct", 2 }, { "Predatory Strikes", 3 }, { "Rend and Tear", 5 }, 
			{ "Primal Bite", 1 }, { "Shifting Power", 1 }, { "Heart of the Wild", 5 }, { "Naturalist", 5 }, 
			{ "Genesis", 5 }, { "Nature's Reach", 2 }, { "Nature's Majesty", 2 }
		} },
		{ spec = "restoration", label = "Restoration", points = 51, steps = {
			{ "Improved Wrath", 5 }, { "Nature's Focus", 5 }, { "Reflection", 3 }, { "Nature's Reach", 2 }, 
			{ "Nature's Majesty", 2 }, { "Moonglow", 1 }, { "Nature's Splendor", 1 }, { "Moonglow", 3 }, 
			{ "Genesis", 2 }, { "Insect Swarm", 1 }, { "Naturalist", 2 }, { "Bloom", 1 }, 
			{ "Naturalist", 5 }, { "Gift of Nature", 1 }, { "Swiftmend", 1 }, { "Gift of Nature", 5 }, 
			{ "Nature's Swiftness", 1 }, { "Living Spirit", 3 }, { "Improved Rejuvenation", 3 }, 
			{ "Improved Regrowth", 5 }, { "Wild Growth", 1 }, { "Genesis", 4 }
		} },
	},
	HUNTER = {
		{ spec = "beast-mastery", label = "Beast Mastery", points = 51, steps = {
			{ "Deadly Aspects", 5 }, { "Focused Fire", 2 }, { "Improved Revive Pet", 2 }, 
			{ "Endurance Training", 1 }, { "Pathfinding", 2 }, { "Bestial Swiftness", 1 }, 
			{ "Unleashed Fury", 2 }, { "Summon Hawk", 1 }, { "Unleashed Fury", 5 }, { "Ferocity", 1 }, 
			{ "Bestial Discipline", 2 }, { "Ferocity", 5 }, { "Intimidation", 1 }, { "Frenzy", 3 }, 
			{ "Bestial Wrath", 1 }, { "Frenzy", 4 }, { "Lethal Attacks", 5 }, { "Careful Aim", 5 }, 
			{ "Rapid Killing", 2 }, { "Improved Tracking", 5 }, { "Improved Stings", 2 }
		} },
		{ spec = "marksmanship", label = "Marksmanship", points = 51, steps = {
			{ "Lethal Attacks", 5 }, { "Careful Aim", 5 }, { "Rapid Killing", 2 }, { "Improved Stings", 3 }, 
			{ "Trueshot Aura", 1 }, { "Mortal Shots", 4 }, { "Rapid Recuperation", 2 }, 
			{ "Mortal Shots", 5 }, { "Barrage", 2 }, { "Ranged Weapon Specialization", 5 }, 
			{ "Sniper Shot", 1 }, { "Deadly Aspects", 5 }, { "Focused Fire", 2 }, 
			{ "Improved Revive Pet", 2 }, { "Endurance Training", 1 }, { "Pathfinding", 2 }, 
			{ "Bestial Swiftness", 1 }, { "Barrage", 3 }, { "Unleashed Fury", 2 }, { "Summon Hawk", 1 }, 
			{ "Unleashed Fury", 5 }
		} },
		{ spec = "survival", label = "Survival", points = 51, steps = {
			{ "Improved Tracking", 5 }, { "Savage Strikes", 2 }, { "Survivalist", 3 }, { "Surefooted", 3 }, 
			{ "Clever Traps", 2 }, { "Predator's Edge", 5 }, { "Strider Kick", 1 }, 
			{ "Resourcefulness", 2 }, { "Expose Prey", 2 }, { "Deadly Aspects", 5 }, { "Focused Fire", 2 }, 
			{ "Lethal Attacks", 5 }, { "Careful Aim", 5 }, { "Lightning Reflexes", 5 }, 
			{ "Lacerating Strikes", 1 }, { "Survival Tactics", 2 }, { "Survivalist's Discipline", 1 }
		} },
	},
	MAGE = {
		{ spec = "arcane", label = "Arcane", points = 51, steps = {
			{ "Wand Specialization", 2 }, { "Improved Channeling", 3 }, { "Missile Barrage", 2 }, 
			{ "Arcane Concentration", 3 }, { "Arcane Blast", 1 }, { "Precision", 2 }, 
			{ "Improved Channeling", 5 }, { "Arcane Concentration", 5 }, { "Arcane Wrath", 1 }, 
			{ "Arcane Meditation", 3 }, { "Arcane Subtlety", 1 }, { "Presence of Mind", 1 }, 
			{ "Arcane Mind", 5 }, { "Arcane Instability", 3 }, { "Arcane Subtlety", 2 }, 
			{ "Arcane Power", 1 }, { "Incineration", 5 }, { "Accelerant", 5 }, { "Improved Fire Blast", 2 }, 
			{ "Ignite", 2 }, { "Pyroblast", 1 }, { "Heating Up", 1 }, { "Ignite", 3 }, { "Precision", 3 }
		} },
		{ spec = "fire", label = "Fire", points = 51, steps = {
			{ "Wand Specialization", 2 }, { "Improved Channeling", 3 }, { "Missile Barrage", 2 }, 
			{ "Arcane Concentration", 3 }, { "Arcane Blast", 1 }, { "Precision", 2 }, 
			{ "Improved Channeling", 5 }, { "Arcane Concentration", 5 }, { "Arcane Meditation", 3 }, 
			{ "Incineration", 5 }, { "Accelerant", 5 }, { "Improved Fire Blast", 2 }, { "Ignite", 2 }, 
			{ "Pyroblast", 1 }, { "Heating Up", 1 }, { "Ignite", 5 }, { "Improved Scorch", 1 }, 
			{ "Blast Wave", 1 }, { "Critical Mass", 3 }, { "Improved Scorch", 2 }, { "Fire Power", 3 }, 
			{ "Improved Scorch", 3 }, { "Master of Elements", 1 }, { "Combustion", 1 }
		} },
		{ spec = "frost", label = "Frost", points = 51, steps = {
			{ "Precision", 2 }, { "Improved Frostbolt", 3 }, { "Frostbite", 3 }, 
			{ "Improved Frostbolt", 5 }, { "Ice Lance", 1 }, { "Ice Shards", 4 }, { "Shatter", 3 }, 
			{ "Ice Shards", 5 }, { "Ice Block", 1 }, { "Fingers of Frost", 2 }, { "Cold Snap", 1 }, 
			{ "Improved Cone of Cold", 3 }, { "Frost Channeling", 3 }, { "Improved Blizzard", 1 }, 
			{ "Ice Barrier", 1 }, { "Precision", 3 }, { "Winter's Chill", 5 }, { "Arctic Reach", 2 }, 
			{ "Permafrost", 2 }, { "Improved Blizzard", 3 }, { "Frost Warding", 1 }, 
			{ "Arcane Resilience", 3 }, { "Wand Specialization", 2 }, { "Arcane Subtlety", 2 }
		} },
	},
	PALADIN = {
		{ spec = "holy", label = "Holy", points = 51, steps = {
			{ "Benediction", 5 }, { "Conviction", 3 }, { "Improved Judgement", 2 }, 
			{ "Pursuit of Justice", 2 }, { "Spiritual Focus", 5 }, { "Reverence", 2 }, 
			{ "Healing Light", 3 }, { "Illumination", 5 }, { "Oath of Light", 1 }, 
			{ "Infusion of Light", 2 }, { "Holy Conduit", 2 }, { "Holy Shock", 1 }, 
			{ "Boundless Light", 2 }, { "Divine Favor", 1 }, { "Consecrated Ground", 1 }, 
			{ "Holy Power", 5 }, { "Light's Vigil", 1 }, { "Divine Intellect", 5 }, 
			{ "Consecrated Ground", 2 }, { "Improved Seals", 2 }
		} },
		{ spec = "protection", label = "Protection", points = 51, steps = {
			{ "Benediction", 5 }, { "Conviction", 3 }, { "Improved Judgement", 2 }, 
			{ "Pursuit of Justice", 2 }, { "Redoubt", 5 }, { "Precision", 3 }, { "Sacred Duty", 2 }, 
			{ "Shield Specialization", 2 }, { "Templar's Bulwark", 1 }, { "Toughness", 2 }, 
			{ "Swift Judgement", 1 }, { "Improved Righteous Fury", 3 }, { "Anticipation", 1 }, 
			{ "Holy Shield", 1 }, { "Reckoning", 5 }, { "Iron Creed", 3 }, { "Anticipation", 2 }, 
			{ "Shieldsworn", 1 }, { "Anticipation", 5 }, { "Sanctified Judgement", 3 }, 
			{ "Sacred Arbiter", 1 }, { "Toughness", 3 }
		} },
		{ spec = "retribution", label = "Retribution", points = 51, steps = {
			{ "Deflection", 5 }, { "Improved Judgement", 2 }, { "Conviction", 3 }, 
			{ "Pursuit of Justice", 2 }, { "Seal of Command", 1 }, { "Sanctified Judgement", 2 }, 
			{ "Sacred Arbiter", 1 }, { "Two-Handed Weapon Specialization", 3 }, 
			{ "Sanctified Judgement", 3 }, { "Vengeance", 3 }, { "Repentance", 1 }, { "Vindication", 1 }, 
			{ "Champion of the Light", 5 }, { "Unsealed Wrath", 1 }, { "Divine Strength", 5 }, 
			{ "Reverence", 2 }, { "Improved Seals", 3 }, { "Holy Conduit", 2 }, { "Improved Seals", 5 }, 
			{ "Purifying Power", 2 }, { "Divine Precision", 2 }, { "Vindication", 3 }
		} },
	},
	PRIEST = {
		{ spec = "discipline", label = "Discipline", points = 51, steps = {
			{ "Wand Specialization", 2 }, { "Spirit Tap", 5 }, { "Twilight Focus", 3 }, 
			{ "Power in Light", 5 }, { "Mental Strength", 3 }, { "Meditation", 3 }, 
			{ "Mental Strength", 5 }, { "Improved Power Word: Shield", 3 }, { "Soul Warding", 1 }, 
			{ "Mental Agility", 1 }, { "Penance", 1 }, { "Renewed Hope", 4 }, { "Divine Aegis", 1 }, 
			{ "Renewed Hope", 5 }, { "Divine Aegis", 3 }, { "Mental Agility", 2 }, { "Power Infusion", 1 }, 
			{ "Holy Specialization", 5 }, { "Divine Fury", 5 }, { "Mental Agility", 3 }, { "Inner Focus", 1 }
		} },
		{ spec = "holy", label = "Holy", points = 51, steps = {
			{ "Wand Specialization", 2 }, { "Spirit Tap", 5 }, { "Twilight Focus", 3 }, 
			{ "Improved Renew", 3 }, { "Twin Disciplines", 3 }, { "Mental Strength", 5 }, 
			{ "Meditation", 3 }, { "Divine Fury", 4 }, { "Holy Nova", 1 }, { "Inspiration", 1 }, 
			{ "Divine Fury", 5 }, { "Holy Specialization", 2 }, { "Searing Light", 2 }, 
			{ "Improved Healing", 3 }, { "Spirit of Redemption", 1 }, { "Litany of Light", 2 }, 
			{ "Spiritual Guidance", 2 }, { "Spiritual Healing", 3 }, { "Spiritual Guidance", 4 }, 
			{ "Prayer of Mending", 1 }, { "Spiritual Guidance", 5 }, { "Inner Focus", 1 }
		} },
		{ spec = "shadow", label = "Shadow", points = 51, steps = {
			{ "Wand Specialization", 2 }, { "Spirit Tap", 5 }, { "Improved Shadow Word: Pain", 2 }, 
			{ "Improved Mind Blast", 3 }, { "Mind Flay", 1 }, { "Improved Mind Flay", 2 }, 
			{ "Improved Mind Blast", 4 }, { "Shadow Focus", 1 }, { "Vampiric Embrace", 1 }, 
			{ "Dark Inspiration", 5 }, { "Devouring Contagion", 2 }, { "Shadow Weaving", 2 }, 
			{ "Darkness", 5 }, { "Shadowform", 1 }, { "Twin Disciplines", 5 }, { "Mental Strength", 3 }, 
			{ "Meditation", 3 }, { "Twilight Focus", 3 }, { "Shadow Weaving", 3 }, { "Silence", 1 }, 
			{ "Shadow Focus", 3 }
		} },
	},
	ROGUE = {
		{ spec = "assassination", label = "Assassination", points = 51, steps = {
			{ "Remorseless Attacks", 2 }, { "Malice", 3 }, { "Ruthlessness", 3 }, { "Malice", 5 }, 
			{ "Blood Splatter", 1 }, { "Lethality", 2 }, { "Improved Slice and Dice", 2 }, 
			{ "Cold Blood", 1 }, { "Vile Poisons", 4 }, { "Venom", 1 }, { "Relentless Strikes", 4 }, 
			{ "Seal Fate", 3 }, { "Relentless Strikes", 5 }, { "Vile Poisons", 5 }, { "Mutilate", 1 }, 
			{ "Opportunity", 5 }, { "Coup de Grace", 3 }, { "Lightning Reflexes", 2 }, { "Precision", 3 }, 
			{ "Puncturing Wounds", 3 }, { "Composure", 2 }, { "Endurance", 2 }
		} },
		{ spec = "combat", label = "Combat", points = 51, steps = {
			{ "Efficient Strikes", 2 }, { "Coup de Grace", 3 }, { "Precision", 2 }, { "Deflection", 3 }, 
			{ "Riposte", 1 }, { "Precision", 3 }, { "Composure", 2 }, { "Endurance", 1 }, 
			{ "Flawless Execution", 1 }, { "Weapon Expertise", 2 }, { "Aggression", 2 }, 
			{ "Blade Flurry", 1 }, { "Hack and Slash", 4 }, { "Flash of Steel", 5 }, 
			{ "Adrenaline Rush", 1 }, { "Hack and Slash", 5 }, { "Aggression", 3 }, 
			{ "Dual Wield Specialization", 2 }, { "Remorseless Attacks", 2 }, { "Malice", 3 }, 
			{ "Ruthlessness", 3 }, { "Malice", 5 }, { "Blood Splatter", 1 }, { "Lethality", 2 }, 
			{ "Improved Slice and Dice", 2 }, { "Cold Blood", 1 }
		} },
		{ spec = "subtlety", label = "Subtlety", points = 51, steps = {
			{ "Opportunity", 5 }, { "Camouflage", 3 }, { "Dirty Deeds", 2 }, { "Premeditation", 1 }, 
			{ "Initiative", 3 }, { "Serrated Blades", 1 }, { "Ghostly Strike", 1 }, 
			{ "Serrated Blades", 3 }, { "Master of Deception", 2 }, { "Hemorrhage", 1 }, 
			{ "Preparation", 1 }, { "Setup", 3 }, { "Boot Knife", 5 }, { "Death Mark", 1 }, 
			{ "Efficient Strikes", 2 }, { "Malice", 5 }, { "Ruthlessness", 3 }, 
			{ "Improved Slice and Dice", 2 }, { "Blood Splatter", 1 }, { "Coup de Grace", 3 }, 
			{ "Precision", 3 }, { "Improved Slice and Dice", 3 }
		} },
	},
	SHAMAN = {
		{ spec = "elemental", label = "Elemental", points = 51, steps = {
			{ "Concussion", 5 }, { "Elemental Alacrity", 3 }, { "Call of Flame", 2 }, 
			{ "Elemental Focus", 1 }, { "Call of Flame", 3 }, { "Convection", 3 }, { "Earthbound", 1 }, 
			{ "Trial by Fire", 2 }, { "Eye of the Storm", 2 }, { "Call of Thunder", 1 }, 
			{ "Lightning Overload", 3 }, { "Eye of the Storm", 3 }, { "Elemental Fury", 5 }, 
			{ "Lightning Mastery", 1 }, { "Tidal Focus", 5 }, { "Mindfulness", 3 }, 
			{ "Improved Reincarnation", 2 }, { "Water Shield", 1 }, { "Thundering Strikes", 5 }, 
			{ "Convection", 5 }, { "Ancestral Knowledge", 2 }
		} },
		{ spec = "enhancement", label = "Enhancement", points = 51, steps = {
			{ "Thundering Strikes", 5 }, { "Mental Dexterity", 3 }, { "Ancestral Knowledge", 2 }, 
			{ "Shamanistic Focus", 1 }, { "Elemental Weapons", 3 }, { "Ancestral Knowledge", 3 }, 
			{ "Stormstrike", 1 }, { "Improved Ghost Wolf", 2 }, { "Flurry", 2 }, 
			{ "Improved Stormstrike", 2 }, { "Spirit Weapons", 1 }, { "Tidal Focus", 5 }, 
			{ "Mindfulness", 3 }, { "Mental Quickness", 2 }, { "Maelstrom Weapon", 1 }, 
			{ "Totemic Focus", 2 }, { "Water Shield", 1 }, { "Concussion", 5 }, 
			{ "Elemental Devastation", 3 }, { "Call of Flame", 2 }, { "Elemental Focus", 1 }, { "Flurry", 5 }
		} },
		{ spec = "restoration", label = "Restoration", points = 51, steps = {
			{ "Tidal Focus", 5 }, { "Mindfulness", 3 }, { "Improved Healing Wave", 2 }, 
			{ "Water Shield", 1 }, { "Improved Healing Wave", 5 }, { "Healing Focus", 1 }, 
			{ "Mana Tide Totem", 1 }, { "Tidal Mastery", 4 }, { "Nature's Swiftness", 1 }, 
			{ "Healing Way", 3 }, { "Tidal Mastery", 5 }, { "Purification", 5 }, { "Riptide", 1 }, 
			{ "Healing Focus", 3 }, { "Ancestral Healing", 3 }, { "Thundering Strikes", 5 }, 
			{ "Restorative Totems", 5 }, { "Ancestral Knowledge", 5 }
		} },
	},
	WARLOCK = {
		{ spec = "affliction", label = "Affliction", points = 51, steps = {
			{ "Suppression", 4 }, { "Improved Corruption", 5 }, { "Grim Reach", 1 }, 
			{ "Improved Bane of Agony", 2 }, { "Pandemic", 3 }, { "Nightfall", 2 }, { "Malevolence", 3 }, 
			{ "Siphon Life", 1 }, { "Demonic Embrace", 5 }, { "Demonic Aegis", 2 }, { "Fel Vitality", 3 }, 
			{ "Demonic Sacrifice", 1 }, { "Malevolence", 5 }, { "Grim Reach", 2 }, 
			{ "Improved Life Tap", 1 }, { "Shadow Mastery", 5 }, { "Wrack", 1 }, { "Improved Life Tap", 2 }, 
			{ "Soul Siphon", 3 }, { "Improved Drains", 3 }, { "Fel Concentration", 2 }
		} },
		{ spec = "demonology", label = "Demonology", points = 51, steps = {
			{ "Unholy Power", 5 }, { "Demonic Energies", 2 }, { "Fel Vitality", 3 }, 
			{ "Master Summoner", 2 }, { "Improved Voidwalker", 3 }, { "Demonic Brand", 3 }, 
			{ "Fel Domination", 1 }, { "Demonic Sacrifice", 1 }, { "Soul Link", 1 }, 
			{ "Demonic Knowledge", 3 }, { "Demonic Aegis", 1 }, { "Master Demonologist", 5 }, 
			{ "Demonic Pact", 1 }, { "Suppression", 4 }, { "Improved Corruption", 5 }, 
			{ "Improved Life Tap", 1 }, { "Improved Bane of Agony", 2 }, { "Pandemic", 3 }, 
			{ "Malevolence", 5 }
		} },
		{ spec = "destruction", label = "Destruction", points = 51, steps = {
			{ "Bane", 5 }, { "Aftermath", 5 }, { "Shadowburn", 1 }, { "Destructive Reach", 2 }, 
			{ "Ruin", 2 }, { "Conflagrate", 1 }, { "Intensity", 3 }, { "Agonizing Flames", 1 }, 
			{ "Fire and Brimstone", 3 }, { "Bane of Havoc", 1 }, { "Agonizing Flames", 2 }, 
			{ "Shadow and Flame", 5 }, { "Incinerate", 1 }, { "Agonizing Flames", 3 }, { "Suppression", 4 }, 
			{ "Demonic Embrace", 5 }, { "Demonic Aegis", 2 }, { "Fel Vitality", 3 }, 
			{ "Demonic Sacrifice", 1 }, { "Improved Life Tap", 2 }, { "Ruin", 4 }
		} },
	},
	WARRIOR = {
		{ spec = "arms", label = "Arms", points = 51, steps = {
			{ "Improved Rend", 3 }, { "Deflection", 2 }, { "Improved Overpower", 2 }, 
			{ "Improved Charge", 2 }, { "Improved Tactical Mastery", 3 }, { "Anger Management", 1 }, 
			{ "Deep Wounds", 2 }, { "Spearing Strike", 1 }, { "Two-Handed Weapon Specialization", 3 }, 
			{ "Deep Wounds", 3 }, { "Sweeping Strikes", 1 }, { "Bloodthrill", 2 }, { "Weaponmaster", 2 }, 
			{ "Improved Slam", 2 }, { "Weaponmaster", 5 }, { "Mortal Strike", 1 }, { "Cruelty", 5 }, 
			{ "Lingering Rage", 5 }, { "Enrage", 5 }, { "Reckless Swings", 1 }, { "Improved Bloodrage", 2 }, 
			{ "Impale", 2 }
		} },
		{ spec = "fury", label = "Fury", points = 51, steps = {
			{ "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Furious Precision", 3 }, { "Blood Craze", 2 }, 
			{ "Dual Wield Specialization", 5 }, { "Death Wish", 1 }, { "Blood Craze", 3 }, 
			{ "Gore Drinker", 2 }, { "Reckless Swings", 1 }, { "Improved Whirlwind", 2 }, { "Flurry", 3 }, 
			{ "Bloodthirst", 1 }, { "Improved Berserker Rage", 2 }, { "Deflection", 5 }, 
			{ "Improved Charge", 2 }, { "Improved Tactical Mastery", 3 }, { "Anger Management", 1 }, 
			{ "Improved Bloodrage", 2 }, { "Enrage", 5 }
		} },
		{ spec = "protection", label = "Protection", points = 51, steps = {
			{ "Shield Specialization", 5 }, { "Improved Revenge", 3 }, { "Improved Thunder Clap", 2 }, 
			{ "Master of Defense", 2 }, { "Improved Thunder Clap", 3 }, { "Last Stand", 1 }, 
			{ "Defiance", 1 }, { "Vanguard", 1 }, { "Improved Sunder Armor", 3 }, { "Defiance", 2 }, 
			{ "Focused Rage", 3 }, { "Concussion Blow", 1 }, { "Defiance", 3 }, { "Bastion", 5 }, 
			{ "Shield Slam", 1 }, { "Improved Rend", 3 }, { "Cruelty", 5 }, { "Unbridled Wrath", 5 }, 
			{ "Enrage", 5 }, { "Reckless Swings", 1 }, { "Deflection", 1 }
		} },
	},
}
