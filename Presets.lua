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
-- you have no Rage at the pull, so Charge (or the first hits) come first.
--
-- `old` lists earlier versions of a rotation's spells: an installed copy that
-- still matches one is updated to the new spells (an edited copy is left alone).

local P = {}
ns.Presets = P

local BATTLE_SHOUT, CHARGE, BLOODRAGE, REND = 6673, 100, 2687, 772
-- Slam is spell 1240193 on Forever (its rank 1, /rb dump 2026-12-23): the
-- classic 1464 doesn't exist here, so rotations with it never counted as
-- learned. OLD_SLAM is only in `old` lists, to upgrade installed copies.
local HEROIC_STRIKE, SLAM, OLD_SLAM, MORTAL_STRIKE = 78, 1240193, 1464, 12294
local WHIRLWIND, BLOODTHIRST = 1680, 23881
local OVERPOWER, EXECUTE = 7384, 5308
local SUNDER, REVENGE, SHIELD_BLOCK = 7386, 6572, 2565
local CONCUSSION_BLOW, SHIELD_SLAM = 12809, 23922
-- Victory Rush (Forever): usable for 20 sec after a kill, free damage and
-- 10% of your health back. First step of every loop: skipped until a kill
-- lights it up, then it's the next press (often the opener of the next pull).
-- Spearing Strike: Arms talent, 15 Rage and 75% weapon damage.
local VICTORY_RUSH, SPEARING_STRIKE = 402927, 1310222

-- Bloodrage isn't a step: it costs health, which means more eating between
-- pulls while levelling solo. Each rotation's notes say when it's worth it.
local BR_NOTE = " Bloodrage costs health: only press it when you're short on Rage with health to spare (above ~70%)."
local VR_NOTE = " Victory Rush lights up after a kill: free damage and 10% of your health back, so it's the next press while it lasts (20 sec)."

P.WARRIOR = {
	{
		name = "Basics", minLevel = 1,
		spells = { VICTORY_RUSH, HEROIC_STRIKE, BATTLE_SHOUT }, loopFrom = 1,
		optional = { VICTORY_RUSH },
		old = { { BATTLE_SHOUT, HEROIC_STRIKE }, { HEROIC_STRIKE, BATTLE_SHOUT } },
		notes = "Heroic Strike whenever you have the Rage. Battle Shout once you have spare Rage; the tracker skips it while it's up." .. VR_NOTE,
	},
	{
		name = "Charge & Rend", minLevel = 4,
		spells = { CHARGE, VICTORY_RUSH, REND, BATTLE_SHOUT, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { BATTLE_SHOUT, CHARGE, REND, HEROIC_STRIKE }, { CHARGE, REND, BATTLE_SHOUT, HEROIC_STRIKE } },
		notes = "Charge in for free Rage, Rend (skipped while it bleeds), Battle Shout if it's down, then spend spare Rage on Heroic Strike." .. VR_NOTE,
	},
	{
		name = "Charge, Rend, Overpower", minLevel = 10,
		oldNames = { "Charge, Bloodrage, Rend" },
		spells = { CHARGE, VICTORY_RUSH, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, HEROIC_STRIKE },
			{ CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, HEROIC_STRIKE },
			{ CHARGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, HEROIC_STRIKE } },
		notes = "Charge for Rage, Rend, Battle Shout if it's down, Heroic Strike with spare Rage. Overpower (12+) and Execute (24+) show up only when the game allows them (after a dodge / under 20% health)." .. VR_NOTE .. BR_NOTE,
	},
	{
		-- (RotationBuilder's Arms build takes Spearing Strike at 25)
		name = "Arms: Spearing Strike", minLevel = 25, spec = "Arms", added = true,
		spells = { CHARGE, VICTORY_RUSH, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, SPEARING_STRIKE, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		notes = "Spearing Strike (Arms talent) gives 15 Rage as it hits: use it on cooldown, it pays for your Rend and Heroic Strikes. Charge, Rend, Battle Shout if it's down, Overpower after a dodge, Execute below 20%." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Arms: Slam", minLevel = 30, spec = "Arms",
		spells = { CHARGE, VICTORY_RUSH, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, SPEARING_STRIKE, SLAM, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH, SPEARING_STRIKE },
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, OLD_SLAM, HEROIC_STRIKE },
			{ CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, OLD_SLAM, HEROIC_STRIKE },
			{ CHARGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, OLD_SLAM, HEROIC_STRIKE } },
		notes = "Slam is your main filler now (Improved Slam, 35, makes it quicker and stops it delaying your swing). Spearing Strike on cooldown for Rage. Execute below 20% health and Overpower after a dodge; the tracker shows them only when they're usable." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Arms: Mortal Strike", minLevel = 40, spec = "Arms",
		spells = { CHARGE, VICTORY_RUSH, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, MORTAL_STRIKE, SPEARING_STRIKE, SLAM, SLAM }, loopFrom = 2,
		optional = { VICTORY_RUSH, SPEARING_STRIKE },
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, REND, MORTAL_STRIKE, OLD_SLAM, OLD_SLAM },
			{ CHARGE, BLOODRAGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, MORTAL_STRIKE, OLD_SLAM, OLD_SLAM },
			{ CHARGE, REND, BATTLE_SHOUT, EXECUTE, OVERPOWER, MORTAL_STRIKE, OLD_SLAM, OLD_SLAM } },
		notes = "Mortal Strike is an Arms talent. Mortal Strike on cooldown, Spearing Strike for Rage, Slam between. Execute below 20%, Overpower on procs (Bloodthrill gives more of them while Rend is up). Sweeping Strikes for packs." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Fury: Whirlwind", minLevel = 36, spec = "Fury",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, EXECUTE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE },
			{ CHARGE, BLOODRAGE, BATTLE_SHOUT, EXECUTE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, EXECUTE, WHIRLWIND, HEROIC_STRIKE, HEROIC_STRIKE } },
		notes = "Whirlwind on cooldown, Heroic Strike with spare Rage. Execute below 20% health. Death Wish (talent) and Reckless Swings (talent, 15+ Rage) on tougher fights." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Fury: Bloodthirst", minLevel = 40, spec = "Fury",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, EXECUTE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { BATTLE_SHOUT, CHARGE, BLOODRAGE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE },
			{ CHARGE, BLOODRAGE, BATTLE_SHOUT, EXECUTE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, EXECUTE, BLOODTHIRST, WHIRLWIND, BLOODTHIRST, HEROIC_STRIKE } },
		notes = "Bloodthirst is a Fury talent. Whirlwind and Bloodthirst on cooldown; Heroic Strike only above ~65 Rage. Execute below 20% health. With Gore Drinker (talent), Bloodthirst and Death Wish also heal your next swings." .. VR_NOTE .. BR_NOTE,
	},

	-- Protection (Icy Veins priority: Shield Block, Shield Slam, Revenge,
	-- Thunder Clap, Rend, Sunder Armor, Heroic Strike with spare Rage).
	-- Charge only works in Battle Stance out of combat, or in Defensive Stance
	-- with Vanguard (talent, 25 in RotationBuilder's build); otherwise the
	-- tracker skips it. Battle Shout leads the loop: skipped while it's up,
	-- and it waits for the Rage the first hits give you.
	{
		name = "Prot: Revenge", minLevel = 14, spec = "Protection",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { CHARGE, BLOODRAGE, BATTLE_SHOUT, REVENGE, REND, SUNDER, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, REVENGE, REND, SUNDER, HEROIC_STRIKE } },
		notes = "Defensive Stance. Revenge whenever it lights up after a block, dodge or parry (it's skipped otherwise), Rend while it's off, Sunder Armor, Heroic Strike with spare Rage. Demoralizing Shout on hard-hitting mobs." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Prot: Shield Block", minLevel = 16, spec = "Protection",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, REND, SUNDER, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, REND, SUNDER, HEROIC_STRIKE } },
		notes = "Defensive Stance with a shield. Shield Block makes you block, which lights up Revenge (and Shield Specialization gives 5 Rage per block): block, Revenge, Rend, Sunder, then Heroic Strike with spare Rage. Thunder Clap for packs, Demoralizing Shout on hard hitters." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Prot: Concussion Blow", minLevel = 33, oldMinLevel = 30, spec = "Protection",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, CONCUSSION_BLOW, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, CONCUSSION_BLOW, REND, SUNDER, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, SHIELD_BLOCK, REVENGE, CONCUSSION_BLOW, REND, SUNDER, HEROIC_STRIKE } },
		notes = "Concussion Blow is a Protection talent (33 in RotationBuilder's build). Shield Block, Revenge, Concussion Blow on cooldown, Rend, Sunder, Heroic Strike with spare Rage." .. VR_NOTE .. BR_NOTE,
	},
	{
		name = "Prot: Shield Slam", minLevel = 40, spec = "Protection",
		spells = { CHARGE, VICTORY_RUSH, BATTLE_SHOUT, SHIELD_BLOCK, SHIELD_SLAM, REVENGE, REND, SUNDER, HEROIC_STRIKE }, loopFrom = 2,
		optional = { VICTORY_RUSH },
		old = { { CHARGE, BLOODRAGE, BATTLE_SHOUT, SHIELD_BLOCK, SHIELD_SLAM, REVENGE, REND, SUNDER, HEROIC_STRIKE },
			{ CHARGE, BATTLE_SHOUT, SHIELD_BLOCK, SHIELD_SLAM, REVENGE, REND, SUNDER, HEROIC_STRIKE } },
		notes = "Shield Slam is a Protection talent: save Rage for it. Shield Block, Shield Slam, Revenge, Rend, Sunder Armor, Heroic Strike only with extra Rage. Thunder Clap for packs. Bastion (talent) makes all of it hit 10% harder while you wear a shield." .. VR_NOTE .. BR_NOTE,
	},
}

-- Paladin: built from the Icy Veins "WoW Forever" Retribution and Protection
-- priorities (via ClassCodex) and their leveling talent builds: Seal of
-- Command at 22 (Ret), Holy Shield at 42 (Prot). Trainer levels are the
-- classic ones; auto-switch only picks a rotation once you know its spells,
-- so a level that's off here just delays the switch.
-- The tracker skips a Seal, Blessing or Righteous Fury while it's up,
-- Exorcism and Holy Wrath unless the target is Undead or a Demon, and
-- Hammer of Wrath above 20% health. Auto attack does most of the damage in
-- between.
-- Icy Veins' leveling builds put the first 12 points in Retribution (Prot and
-- Holy too), so the game reads a Prot paladin as Protection from about 33.
-- HOLY_STRIKE: the strike both Icy Veins lists say to use on cooldown (spell
-- 10333 there). In game it's Holy Strike, learned around level 6 (not yet
-- confirmed that 10333 is its ID here); `optional`, so it shows up once you
-- have it and never holds back auto-switch.
-- Blessings, Auras and Righteous Fury aren't steps: they last 5 to 60
-- minutes (or until changed), so the tracker's watch row (Watch.lua) shows
-- them above the rotation instead.
-- Seal of the Crusader opener (Icy Veins Ret: "Judgement with Seal of the
-- Crusader to apply the debuff if it is missing, then switch seals"): Judging
-- it puts Judgement of the Crusader on the target, which makes it take more
-- Holy damage (your Seal of Righteousness/Command hits and Judgements). Once
-- per fight, in the opener; then the main Seal and Judgement on cooldown.
local SEAL_RIGHT, SEAL_COMMAND, SEAL_CRUSADER, JUDGEMENT = 21084, 20375, 21082, 20271
local BLESSING_MIGHT, RIGHTEOUS_FURY = 19740, 25780 -- (only in `old` lists now)
local EXORCISM, CONSECRATION, HAMMER_WRATH = 879, 26573, 24275
-- Holy Strike is 679 here (rank 1, seen in recorded casts). Rotations
-- added before v0.16.1 used 10333, the ID the Icy Veins guide names.
local HOLY_WRATH, HOLY_SHIELD, HOLY_STRIKE, OLD_HOLY_STRIKE = 2812, 20925, 679, 10333
-- Seal of Fury: a WoW Forever tanking Seal, learned at level 10 (the Icy
-- Veins Protection list: "Maintain it when tanking"). Replaces Righteousness
-- in the shield rotations.
local SEAL_FURY = 1311649

local CRUSADER_NOTE = " Opener: Seal of the Crusader, then Judgement puts Judgement of the Crusader on the target (it takes more Holy damage), then switch to your main Seal."
local WATCH_NOTE = " Your Blessing and Aura are in the small row above the rotation: they glow when one is missing."

P.PALADIN = {
	{
		name = "Seal & Swing", minLevel = 1,
		spells = { SEAL_RIGHT }, loopFrom = 1,
		notes = "Seal of Righteousness, then auto attack. The tracker skips the Seal while it's on.",
	},
	{
		name = "Seal & Judgement", minLevel = 4,
		spells = { SEAL_RIGHT, JUDGEMENT }, loopFrom = 1,
		old = { { BLESSING_MIGHT, SEAL_RIGHT, JUDGEMENT } },
		notes = "Seal of Righteousness (skipped while it's up), then Judgement on cooldown. If Judgement uses up your Seal, the Seal comes straight back." .. WATCH_NOTE,
	},
	{
		-- The Crusader rotation without the Crusader opener: head-to-head
		-- against it, this shows what the opener alone is worth.
		name = "Righteousness & Holy Strike", minLevel = 6,
		spells = { SEAL_RIGHT, HOLY_STRIKE, JUDGEMENT }, loopFrom = 1,
		optional = { HOLY_STRIKE },
		notes = "Seal of Righteousness up, Holy Strike and Judgement on cooldown, auto attack between. If Judgement uses up your Seal, the Seal comes straight back." .. WATCH_NOTE,
	},
	{
		name = "Crusader & Righteousness", minLevel = 6,
		spells = { SEAL_CRUSADER, JUDGEMENT, SEAL_RIGHT, HOLY_STRIKE, JUDGEMENT }, loopFrom = 3,
		optional = { HOLY_STRIKE },
		notes = "Seal of Righteousness up, Holy Strike and Judgement on cooldown, auto attack between." .. CRUSADER_NOTE .. WATCH_NOTE,
	},
	{
		-- Picked while you have a shield on (/rb spec). Tanking wants threat
		-- at once, so no Crusader opener: Judgement straight away.
		name = "Prot: Righteousness", minLevel = 6, spec = "Protection", added = true,
		spells = { SEAL_RIGHT, JUDGEMENT, HOLY_STRIKE }, loopFrom = 1,
		optional = { HOLY_STRIKE },
		notes = "For a shield: Seal of Righteousness up, then Judgement the moment you pull (early threat, no Crusader opener), Holy Strike on cooldown. At 10 Seal of Fury takes over (Prot: Seal of Fury)." .. WATCH_NOTE,
	},
	{
		name = "Prot: Seal of Fury", minLevel = 10, spec = "Protection", added = true,
		spells = { SEAL_FURY, JUDGEMENT, HOLY_STRIKE }, loopFrom = 1,
		optional = { HOLY_STRIKE },
		notes = "For a shield: Seal of Fury up (the tanking Seal, skipped while it's on), Judgement the moment you pull for early threat, Holy Strike on cooldown. If Judgement uses up the Seal, it comes straight back. Righteous Fury is in the watch row: keep it on while you tank." .. WATCH_NOTE,
	},
	{
		name = "Judgement & Exorcism", minLevel = 20,
		spells = { SEAL_CRUSADER, JUDGEMENT, SEAL_RIGHT, HOLY_STRIKE, JUDGEMENT, CONSECRATION, EXORCISM }, loopFrom = 3,
		optional = { HOLY_STRIKE, CONSECRATION },
		old = { { BLESSING_MIGHT, SEAL_RIGHT, JUDGEMENT, CONSECRATION, EXORCISM, OLD_HOLY_STRIKE } },
		notes = "Seal of Righteousness up, Holy Strike and Judgement on cooldown, Consecration as Mana allows. Exorcism only shows against Undead and Demons." .. CRUSADER_NOTE,
	},
	{
		name = "Ret: Seal of Command", minLevel = 22, spec = "Retribution",
		spells = { SEAL_CRUSADER, JUDGEMENT, SEAL_COMMAND, HOLY_STRIKE, JUDGEMENT, CONSECRATION, EXORCISM }, loopFrom = 3,
		optional = { HOLY_STRIKE, CONSECRATION },
		old = { { BLESSING_MIGHT, SEAL_COMMAND, JUDGEMENT, CONSECRATION, EXORCISM, OLD_HOLY_STRIKE } },
		notes = "Seal of Command is a Retribution talent (level 22 in the Icy Veins leveling build) and replaces Righteousness. Holy Strike, Judgement and Consecration on cooldown; Exorcism against Undead and Demons. A slow two-hander suits Seal of Command best." .. CRUSADER_NOTE,
	},
	{
		name = "Ret: Hammer of Wrath", minLevel = 44, spec = "Retribution",
		spells = { SEAL_CRUSADER, JUDGEMENT, SEAL_COMMAND, HAMMER_WRATH, HOLY_STRIKE, JUDGEMENT, CONSECRATION, EXORCISM, HOLY_WRATH }, loopFrom = 3,
		optional = { HOLY_STRIKE, CONSECRATION, HOLY_WRATH },
		old = { { BLESSING_MIGHT, SEAL_COMMAND, HAMMER_WRATH, JUDGEMENT, CONSECRATION, EXORCISM, HOLY_WRATH, OLD_HOLY_STRIKE } },
		notes = "Hammer of Wrath shows up once the target is below 20% health. Holy Strike, Judgement and Consecration on cooldown; Exorcism and Holy Wrath (50+) against Undead and Demons." .. CRUSADER_NOTE,
	},
	{
		name = "Prot: Consecration", minLevel = 20, oldMinLevel = 33, spec = "Protection",
		spells = { SEAL_FURY, JUDGEMENT, CONSECRATION, HOLY_STRIKE, EXORCISM }, loopFrom = 1,
		optional = { CONSECRATION, HOLY_STRIKE },
		old = { { RIGHTEOUS_FURY, SEAL_RIGHT, JUDGEMENT, CONSECRATION, EXORCISM, OLD_HOLY_STRIKE },
			{ SEAL_RIGHT, JUDGEMENT, CONSECRATION, HOLY_STRIKE, EXORCISM } },
		notes = "Seal of Fury up while you tank. Keep Consecration down as much as your Mana allows, Judgement as often as possible, Holy Strike on cooldown, Exorcism against Undead and Demons. Pull several mobs and let Consecration hold them. Righteous Fury is in the watch row above the rotation: keep it on while tanking.",
	},
	{
		name = "Prot: Holy Shield", minLevel = 42, spec = "Protection",
		spells = { SEAL_FURY, HOLY_SHIELD, JUDGEMENT, CONSECRATION, HOLY_STRIKE, EXORCISM, HOLY_WRATH }, loopFrom = 1,
		optional = { CONSECRATION, HOLY_WRATH, HOLY_STRIKE },
		old = { { RIGHTEOUS_FURY, SEAL_RIGHT, HOLY_SHIELD, JUDGEMENT, CONSECRATION, EXORCISM, HOLY_WRATH, OLD_HOLY_STRIKE },
			{ SEAL_RIGHT, HOLY_SHIELD, JUDGEMENT, CONSECRATION, HOLY_STRIKE, EXORCISM, HOLY_WRATH } },
		notes = "Seal of Fury up while you tank. Holy Shield is a Protection talent (level 42 in the Icy Veins leveling build): keep it up as much as possible. Consecration and Judgement as Mana allows, Holy Strike on cooldown; Exorcism and Holy Wrath (50+) against Undead and Demons. Righteous Fury is in the watch row: keep it on while tanking.",
	},
}

-- Installed copies that still have the old Holy Strike ID get the new one.
for _, def in ipairs(P.PALADIN) do
	local swapped, any = {}, false
	for i, id in ipairs(def.spells) do
		if id == HOLY_STRIKE then swapped[i] = OLD_HOLY_STRIKE; any = true else swapped[i] = id end
	end
	if any then
		def.old = def.old or {}
		def.old[#def.old + 1] = swapped
	end
end

-- Warlock: built from the Icy Veins "WoW Forever" Affliction/Demonology/
-- Destruction priorities. On this client curses are "Banes" and several
-- talents are custom (Wrack, Conflagrate at row 4, Incinerate at row 7).
-- Levelling logic: DoTs are the most mana-efficient damage, the wand is free,
-- so DoT up and wand down = the least resting between pulls.
local SHADOW_BOLT, IMMOLATE, CORRUPTION, AGONY = 686, 348, 172, 980
local SHOOT, SIPHON_LIFE, WRACK = 5019, 18265, 1316697
local CONFLAGRATE, INCINERATE = 1293817, 412758
-- Amplify Curse (Affliction talent, 3 min cooldown): +50% on your next Bane
-- of Agony. Sits right before Agony; skipped while it recharges.
local AMPLIFY_CURSE = 18288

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
		-- (Conflagrate is in row 4: 15 points first, so 25 at the earliest)
		name = "Destruction: Conflagrate", minLevel = 25, oldMinLevel = 24, spec = "Destruction",
		spells = { AGONY, CORRUPTION, IMMOLATE, CONFLAGRATE, SHADOW_BOLT, SHADOW_BOLT }, loopFrom = 1,
		notes = "Conflagrate is a Destruction talent. It needs Immolate on the target, so each cycle re-applies Immolate first. Shadowburn to finish.",
	},
	{
		name = "Affliction: Siphon Life", minLevel = 30, spec = "Affliction",
		spells = { AGONY, CORRUPTION, SIPHON_LIFE, SHOOT }, loopFrom = 1,
		notes = "Siphon Life is an Affliction talent (row 5, level 30), not a trainer spell. Three DoTs, then wand. Cast Shadow Bolt when Nightfall makes it instant (the tracker won't wait for it).",
	},
	{
		-- (RotationBuilder's Affliction build takes Wrack at 40, Icy Veins' at 51)
		name = "Affliction: Wrack", minLevel = 40, oldMinLevel = 51, spec = "Affliction",
		spells = { AMPLIFY_CURSE, AGONY, CORRUPTION, SIPHON_LIFE, WRACK }, loopFrom = 1,
		optional = { AMPLIFY_CURSE },
		old = { { AGONY, CORRUPTION, SIPHON_LIFE, WRACK } },
		notes = "Amplify Curse (when it's ready), then your three DoTs, then channel Wrack: while it channels your DoTs tick twice as fast. Break it for an instant Nightfall Shadow Bolt. Low on mana: Life Tap if your health is high, else the wand.",
	},
	{
		name = "Destruction: Incinerate", minLevel = 40, spec = "Destruction",
		spells = { AGONY, CORRUPTION, IMMOLATE, CONFLAGRATE, INCINERATE, INCINERATE }, loopFrom = 1,
		notes = "Incinerate is a Destruction talent (row 7). Immolate, Conflagrate, then Incinerate as filler. Shadowburn when the Shadow and Flame buff is about to drop.",
	},
}

-- Druid: RotationBuilder's own, from Forever's tooltips (/rb dump of a
-- level 20 druid, 2026-12-23). Cat and Bear are both Feral, so Bear
-- rotations carry form = "bear": auto-switch uses them while you're in Bear
-- Form and goes back to Cat when you shift out. A form step is skipped while
-- you're already in that form. Cat abilities can't be used outside Cat Form
-- (and Bear ones outside Bear), so the tracker skips them there.
-- Mark of the Wild and Thorns live in the watch row.
local WRATH, MOONFIRE, STARFIRE, INSECT_SWARM = 5176, 8921, 2912, 5570
local MOONKIN_FORM = 24858
local CAT_FORM, CLAW, RAKE, RIP, BITE = 768, 1082, 9904, 1079, 31018
-- Shifting Power (Forever, Feral row 7): 40 Energy for mana, 8 sec cooldown.
-- It goes right after a finisher, when your Energy is low.
local SHIFTING_POWER = 1322605
local BEAR_FORM, MAUL, DEMO_ROAR, SWIPE = 5487, 6808, 1735, 779
-- Forever's Feral talents: Feral Charge (row 3), Lacerate (row 4, stacks to
-- 5), Primal Bite (row 7, Bear: big hit and threat, 6 sec cooldown).
local FERAL_CHARGE, LACERATE, PRIMAL_BITE = 1238122, 1328617, 407995
local BEAR_NOTE = " Swipe only shows with 2 or more enemies on you (/rb aoe)."

P.DRUID = {
	{
		name = "Wrath", minLevel = 1,
		spells = { WRATH }, loopFrom = 1,
		notes = "Wrath until the mob dies. Heal yourself with Healing Touch between pulls.",
	},
	{
		name = "Moonfire & Wrath", minLevel = 4,
		spells = { MOONFIRE, WRATH, WRATH }, loopFrom = 1,
		notes = "Moonfire, then Wrath; the tracker brings Moonfire back when it wears off. Rejuvenation on yourself if a mob reaches you.",
	},
	{
		name = "Bear: Maul", minLevel = 10, form = "bear",
		spells = { DEMO_ROAR, SWIPE, MAUL }, loopFrom = 1,
		notes = "Shows while you're in Bear Form. Demoralizing Roar (skipped while it's on the target), then Maul whenever you have the Rage. Growl if a mob turns on someone else." .. BEAR_NOTE,
	},
	{
		name = "Bear: Feral Charge", minLevel = 26, spec = "Feral", form = "bear",
		spells = { FERAL_CHARGE, DEMO_ROAR, SWIPE, MAUL }, loopFrom = 2,
		notes = "Feral Charge in (Feral talent: it also interrupts a cast), Demoralizing Roar, then Maul." .. BEAR_NOTE,
	},
	{
		name = "Bear: Lacerate", minLevel = 35, spec = "Feral", form = "bear",
		spells = { FERAL_CHARGE, DEMO_ROAR, LACERATE, SWIPE, MAUL, LACERATE, MAUL }, loopFrom = 2,
		notes = "Lacerate (Feral talent) stacks up to 5 times and holds threat; keep stacking it between Mauls." .. BEAR_NOTE,
	},
	{
		name = "Bear: Primal Bite", minLevel = 43, spec = "Feral", form = "bear",
		spells = { FERAL_CHARGE, DEMO_ROAR, PRIMAL_BITE, LACERATE, SWIPE, MAUL, LACERATE, MAUL }, loopFrom = 2,
		notes = "Primal Bite (Feral talent) on cooldown: a big hit with a lot of threat. Lacerate stacks between, Maul with spare Rage." .. BEAR_NOTE,
	},
	{
		name = "Cat: Claw & Rip", minLevel = 20, spec = "Feral",
		spells = { CAT_FORM, CLAW, CLAW, CLAW, RIP }, loopFrom = 2,
		notes = "Cat Form, three Claws, then Rip (skipped while it bleeds). Shift out to heal between pulls: Cat Form comes back as the first step.",
	},
	{
		name = "Cat: Rake & Rip", minLevel = 24, spec = "Feral",
		spells = { CAT_FORM, RAKE, CLAW, CLAW, CLAW, RIP }, loopFrom = 2,
		notes = "Rake and Rip bleed (each skipped while it's up), Claw builds combo points. Shred hits harder but needs you behind the mob, so it's for groups.",
	},
	{
		name = "Cat: Ferocious Bite", minLevel = 32, spec = "Feral",
		spells = { CAT_FORM, RAKE, CLAW, CLAW, CLAW, CLAW, RIP, CLAW, CLAW, CLAW, CLAW, BITE }, loopFrom = 2,
		notes = "Rake, four Claws, Rip; while Rip still bleeds, four more Claws and Ferocious Bite.",
	},
	{
		name = "Cat: Shifting Power", minLevel = 42, spec = "Feral",
		spells = { CAT_FORM, RAKE, CLAW, CLAW, CLAW, CLAW, RIP, SHIFTING_POWER, CLAW, CLAW, CLAW, CLAW, BITE, SHIFTING_POWER },
		loopFrom = 2,
		notes = "Shifting Power (Feral talent) right after each finisher, when your Energy is low: 40 Energy for mana. Skipped while it recharges.",
	},
	{
		name = "Balance: Starfire Opener", minLevel = 20, spec = "Balance",
		spells = { STARFIRE, MOONFIRE, WRATH }, loopFrom = 2,
		notes = "Open from range with Starfire (slow, big), then Moonfire and Wraths. Entangling Roots a mob that reaches you, and step back.",
	},
	{
		name = "Balance: Insect Swarm", minLevel = 25, spec = "Balance",
		spells = { STARFIRE, MOONFIRE, INSECT_SWARM, WRATH }, loopFrom = 2,
		notes = "Starfire to open, then keep Moonfire and Insect Swarm (Balance talent) up and Wrath in between.",
	},
	{
		name = "Balance: Eclipse", minLevel = 34, spec = "Balance",
		spells = { STARFIRE, MOONFIRE, INSECT_SWARM, WRATH, WRATH, STARFIRE, STARFIRE }, loopFrom = 2,
		notes = "With Eclipse (Balance talent), Wraths make your next two Starfires faster: two Wraths, two Starfires, DoTs kept up.",
	},
	{
		name = "Balance: Moonkin", minLevel = 40, spec = "Balance",
		spells = { MOONKIN_FORM, STARFIRE, MOONFIRE, INSECT_SWARM, WRATH, WRATH, STARFIRE, STARFIRE }, loopFrom = 3,
		notes = "Moonkin Form (skipped while you're in it), then the Eclipse loop. You can't heal in Moonkin Form: shift out first.",
	},
}

-- Hunter: built from the Icy Veins "WoW Forever" Beast Mastery priority
-- (Hunter's Mark before the pull, pet in first, keep Serpent Sting up, Summon
-- Hawk on cooldown keeping 2 hawks, Aimed Shot on cooldown, Arcane Shot while
-- 2 hawks are up) and its Leveling Talent Build (Summon Hawk ~25,
-- Intimidation ~36, Bestial Wrath at 40). RotationBuilder's own build
-- (TalentPicks.lua) takes Intimidation at 30.
-- Auto Shot is the filler, the way the wand is for warlocks. Cooldowns
-- (Arcane/Multi-Shot, Rapid Fire, Bestial Wrath) are skipped while they
-- recharge, so they can all sit in the loop.
-- `optional`: steps whose trainer level on this client isn't known for sure.
-- They show up once learned and never stop auto-switch from picking the
-- rotation before that.
local AUTO_SHOT, RAPTOR_STRIKE, SERPENT_STING, ARCANE_SHOT = 75, 2973, 1978, 3044
local HUNTERS_MARK, ASPECT_HAWK, MULTI_SHOT, AIMED_SHOT = 1130, 13165, 2643, 19434
local RAPID_FIRE, SUMMON_HAWK, INTIMIDATION, BESTIAL_WRATH = 3045, 1293241, 19577, 19574
local MONGOOSE_BITE, IMMOLATION_TRAP = 1495, 13795
-- Melee steps sit just before Auto Shot: the tracker skips them while you're
-- at range and skips the shots while the target is too close for them, so
-- you get the melee half up close and the shooting half at range.

-- Multi-Shot is an area spell (Enemies.lua) that also fills the Auto Shot
-- gaps on one enemy while your mana is at 50% or more.
local RANGE_NOTE = " Up close it switches to Mongoose Bite, Raptor Strike and Immolation Trap; back at range, the shots."
local AOE_NOTE = " Multi-Shot comes up on its cooldown while your mana is 50% or more, and always with 2 or more enemies on you. It hits 3 targets: mind mobs standing next to yours."
-- One sting per hunter on a target: Scorpid Sting would replace Serpent Sting.
local STING_NOTE = " Scorpid Sting isn't a step: it replaces your Serpent Sting (one sting per target), so only swap to it on a tough melee mob that's hurting you or your pet."
local PET_NOTE = " Send your pet in first and give it a couple of seconds to grab threat before you open up."

P.HUNTER = {
	{
		name = "Auto Shot", minLevel = 1,
		spells = { RAPTOR_STRIKE, AUTO_SHOT }, loopFrom = 1,
		old = { { AUTO_SHOT } },
		notes = "Auto Shot from range. Raptor Strike if something reaches you: it comes up on its own in melee.",
	},
	{
		name = "Sting & Shoot", minLevel = 4,
		spells = { SERPENT_STING, RAPTOR_STRIKE, AUTO_SHOT }, loopFrom = 1,
		old = { { SERPENT_STING, AUTO_SHOT } },
		notes = "Serpent Sting, then Auto Shot. The tracker brings the Sting back when it wears off.",
	},
	{
		name = "Mark, Sting, Arcane", minLevel = 6,
		spells = { HUNTERS_MARK, SERPENT_STING, ARCANE_SHOT, RAPTOR_STRIKE, AUTO_SHOT }, loopFrom = 2,
		old = { { HUNTERS_MARK, SERPENT_STING, ARCANE_SHOT, AUTO_SHOT } },
		notes = "Hunter's Mark before the pull, Serpent Sting, Arcane Shot when it's ready, Auto Shot between. Raptor Strike and Wing Clip if a mob gets to you.",
	},
	{
		name = "Pet & Hawk", minLevel = 10,
		spells = { ASPECT_HAWK, HUNTERS_MARK, SERPENT_STING, ARCANE_SHOT, RAPTOR_STRIKE, AUTO_SHOT }, loopFrom = 3,
		old = { { ASPECT_HAWK, HUNTERS_MARK, SERPENT_STING, ARCANE_SHOT, AUTO_SHOT } },
		notes = "Aspect of the Hawk (skipped while it's on), Hunter's Mark, then Sting, Arcane Shot and Auto Shot." .. PET_NOTE .. " Mend Pet when it gets low.",
	},
	{
		name = "Sting & Arcane", minLevel = 18, oldNames = { "Multi-Shot" },
		spells = { ASPECT_HAWK, HUNTERS_MARK, RAPID_FIRE, SERPENT_STING, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, MONGOOSE_BITE, RAPTOR_STRIKE, IMMOLATION_TRAP, AUTO_SHOT },
		old = { { ASPECT_HAWK, HUNTERS_MARK, RAPID_FIRE, SERPENT_STING, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, AUTO_SHOT } },
		optional = { RAPID_FIRE, AIMED_SHOT, MONGOOSE_BITE, IMMOLATION_TRAP }, loopFrom = 3,
		notes = "Keep Serpent Sting up and fire Arcane Shot when it's ready, Auto Shot between. Rapid Fire and Aimed Shot join in once you learn them." .. RANGE_NOTE .. AOE_NOTE .. STING_NOTE .. PET_NOTE,
	},
	{
		name = "BM: Summon Hawk", minLevel = 25, spec = "Beast Mastery",
		spells = { ASPECT_HAWK, HUNTERS_MARK, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, MONGOOSE_BITE, RAPTOR_STRIKE, IMMOLATION_TRAP, AUTO_SHOT },
		old = { { ASPECT_HAWK, HUNTERS_MARK, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, AUTO_SHOT } },
		optional = { RAPID_FIRE, AIMED_SHOT, MONGOOSE_BITE, IMMOLATION_TRAP }, loopFrom = 3,
		notes = "Summon Hawk is a Beast Mastery talent: use it on cooldown and keep 2 hawks out. Arcane Shot while both hawks are up." .. RANGE_NOTE .. AOE_NOTE .. STING_NOTE .. PET_NOTE,
	},
	{
		name = "BM: Intimidation", minLevel = 30, spec = "Beast Mastery",
		spells = { ASPECT_HAWK, HUNTERS_MARK, INTIMIDATION, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, MONGOOSE_BITE, RAPTOR_STRIKE, IMMOLATION_TRAP, AUTO_SHOT },
		old = { { ASPECT_HAWK, HUNTERS_MARK, INTIMIDATION, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, AUTO_SHOT } },
		optional = { RAPID_FIRE, AIMED_SHOT, MONGOOSE_BITE, IMMOLATION_TRAP }, loopFrom = 3,
		notes = "Intimidation (talent) stuns the target and gives your pet a big chunk of threat: use it right after your pet engages. Summon Hawk on cooldown, keep 2 hawks." .. RANGE_NOTE .. AOE_NOTE .. STING_NOTE .. PET_NOTE,
	},
	{
		name = "BM: Bestial Wrath", minLevel = 40, spec = "Beast Mastery",
		spells = { ASPECT_HAWK, HUNTERS_MARK, INTIMIDATION, BESTIAL_WRATH, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, MONGOOSE_BITE, RAPTOR_STRIKE, IMMOLATION_TRAP, AUTO_SHOT },
		old = { { ASPECT_HAWK, HUNTERS_MARK, INTIMIDATION, BESTIAL_WRATH, RAPID_FIRE, SERPENT_STING, SUMMON_HAWK, AIMED_SHOT, ARCANE_SHOT, MULTI_SHOT, AUTO_SHOT } },
		optional = { RAPID_FIRE, AIMED_SHOT, MONGOOSE_BITE, IMMOLATION_TRAP }, loopFrom = 3,
		notes = "Bestial Wrath (talent) with Rapid Fire on tougher mobs and elites; both are skipped while recharging. Summon Hawk on cooldown, keep 2 hawks." .. RANGE_NOTE .. AOE_NOTE .. STING_NOTE .. PET_NOTE,
	},
}

-- Shaman: built from the Icy Veins "WoW Forever" Elemental and Enhancement
-- single-target priorities (Searing Totem placed before the pull, Flame Shock
-- kept up, Chain Lightning on cooldown, Lightning Bolt filler for Elemental;
-- Flame Shock, Stormstrike, Earth Shock for Enhancement), scaled down for
-- levelling: below 20 it's the classic "pull with Lightning Bolt, then
-- shocks and melee" that saves the most mana.
-- Totem steps are skipped while a totem of that element is already down
-- (Tracker.TotemUp), so they come back only when it expires or you move on.
-- Flame Shock is a DoT (skipped while it ticks) and shares its cooldown with
-- Earth Shock, which the tracker skips while the shocks recharge.
-- Lightning Shield and your weapon imbue (Rockbiter, Flametongue, Windfury)
-- aren't steps: they're in the watch row above the rotation (Watch.lua).
local LIGHTNING_BOLT, EARTH_SHOCK, FLAME_SHOCK, CHAIN_LIGHTNING = 403, 8042, 8050, 421
local SEARING_TOTEM, STONESKIN_TOTEM, STRENGTH_EARTH_TOTEM, WINDFURY_TOTEM = 3599, 8071, 8075, 8512
local STORMSTRIKE, ELEMENTAL_MASTERY = 17364, 16166

local SH_WATCH_NOTE = " Lightning Shield and your weapon imbue are in the small row above the rotation: they light up when one is missing."
local SH_TOTEM_NOTE = " Totems are skipped while one of that element is still down, so they come back when it runs out, even mid-fight. Drop them where you'll fight: they don't follow you."
local SH_STRENGTH_NOTE = " Strength of Earth Totem only comes up in a group or against an elite or boss: a normal solo fight is too short to earn its mana back."
local SH_MELEE_NOTE = " Between shocks, melee: the tracker waits on the next shock while you swing."

P.SHAMAN = {
	{
		name = "Bolt & Melee", minLevel = 1,
		spells = { LIGHTNING_BOLT }, loopFrom = 1,
		notes = "Pull with Lightning Bolt (two if there's time), then melee to save mana. Cast more Bolts only if the fight drags or you have mana to spare." .. SH_WATCH_NOTE,
	},
	{
		name = "Bolt, Stoneskin & Shock", minLevel = 4, oldNames = { "Bolt & Earth Shock" },
		spells = { LIGHTNING_BOLT, LIGHTNING_BOLT, STONESKIN_TOTEM, EARTH_SHOCK }, loopFrom = 3,
		old = { { LIGHTNING_BOLT, LIGHTNING_BOLT, EARTH_SHOCK } },
		notes = "Two Lightning Bolts while it runs in, Stoneskin Totem as it reaches you, then Earth Shock every time it's ready." .. SH_MELEE_NOTE .. " Earth Shock also interrupts casters." .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
	{
		name = "Searing & Flame Shock", minLevel = 10,
		spells = { LIGHTNING_BOLT, SEARING_TOTEM, STONESKIN_TOTEM, FLAME_SHOCK, EARTH_SHOCK }, loopFrom = 2,
		old = { { SEARING_TOTEM, STONESKIN_TOTEM, LIGHTNING_BOLT, FLAME_SHOCK, EARTH_SHOCK } },
		notes = "Pull with Lightning Bolt, drop Searing Totem and Stoneskin Totem while it runs in, then keep Flame Shock ticking and Earth Shock when the shocks are ready." .. SH_MELEE_NOTE .. SH_TOTEM_NOTE .. "" .. SH_WATCH_NOTE,
	},
	{
		name = "Elemental: Searing & Bolt", minLevel = 20, spec = "Elemental",
		spells = { SEARING_TOTEM, FLAME_SHOCK, LIGHTNING_BOLT }, loopFrom = 1,
		notes = "Icy Veins Elemental: Searing Totem down before the pull, Flame Shock on the target (refresh when it falls off), Lightning Bolt as your filler." .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
	{
		name = "Elemental: Chain Lightning", minLevel = 32, spec = "Elemental",
		spells = { SEARING_TOTEM, FLAME_SHOCK, ELEMENTAL_MASTERY, CHAIN_LIGHTNING, LIGHTNING_BOLT },
		optional = { ELEMENTAL_MASTERY }, loopFrom = 1,
		notes = "Searing Totem, Flame Shock, Chain Lightning on cooldown, Lightning Bolt between. Elemental Mastery (talent) joins once you have it: use it on cooldown." .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
	{
		name = "Enhancement: Shocks", minLevel = 20, spec = "Enhancement",
		spells = { FLAME_SHOCK, SEARING_TOTEM, STRENGTH_EARTH_TOTEM, EARTH_SHOCK }, loopFrom = 1,
		old = { { SEARING_TOTEM, STRENGTH_EARTH_TOTEM, FLAME_SHOCK, EARTH_SHOCK } },
		notes = "Pull with Flame Shock, drop Searing Totem and Strength of Earth Totem as it reaches you, then Earth Shock when the shocks are ready." .. SH_MELEE_NOTE .. SH_STRENGTH_NOTE .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
	{
		-- (RotationBuilder's build takes Stormstrike at 25; Forever's Stormstrike
		-- makes the next Earth Shock or Lightning Bolt hit 20% harder)
		name = "Enhancement: Stormstrike", minLevel = 25, spec = "Enhancement", added = true,
		spells = { FLAME_SHOCK, SEARING_TOTEM, STRENGTH_EARTH_TOTEM, STORMSTRIKE, EARTH_SHOCK }, loopFrom = 1,
		old = { { SEARING_TOTEM, STRENGTH_EARTH_TOTEM, FLAME_SHOCK, STORMSTRIKE, EARTH_SHOCK } },
		notes = "Pull with Flame Shock, drop Searing Totem and Strength of Earth Totem as it reaches you, then Stormstrike (talent) and Earth Shock right after it: Stormstrike makes that Earth Shock hit 20% harder." .. SH_MELEE_NOTE .. SH_STRENGTH_NOTE .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
	{
		name = "Enhancement: Windfury", minLevel = 32, spec = "Enhancement",
		spells = { FLAME_SHOCK, SEARING_TOTEM, STRENGTH_EARTH_TOTEM, WINDFURY_TOTEM, STORMSTRIKE, EARTH_SHOCK },
		old = { { SEARING_TOTEM, STRENGTH_EARTH_TOTEM, WINDFURY_TOTEM, FLAME_SHOCK, STORMSTRIKE, EARTH_SHOCK } },
		optional = { STORMSTRIKE }, loopFrom = 1,
		notes = "Pull with Flame Shock, drop Searing, Strength of Earth and Windfury Totems as it reaches you, then Stormstrike (talent, once you have it) on cooldown, then Earth Shock: Stormstrike makes it hit harder."
			.. " From 35, Maelstrom Weapon (talent): at 5 stacks your Lightning Bolt is fast, cheap and 75% stronger; cast it then, ideally right after Stormstrike."
			.. " Rage of the Farseer (talent, 40) on tougher fights: 30% attack speed for 25 sec." .. SH_MELEE_NOTE .. SH_STRENGTH_NOTE .. SH_TOTEM_NOTE .. SH_WATCH_NOTE,
	},
}

-- Priest: RotationBuilder's own Smite leveling (Holy and Discipline), from
-- Forever's tooltips (/rb dump, 2026-12-23), the step-by-step version of the
-- holy list in Priorities.lua. Shadow Word: Pain is skipped while it ticks,
-- and Mind Blast and Penance while they recharge, so they sit in the loop.
-- Power in Light (talent) makes Smite hit 15% harder while your Shadow Word:
-- Pain or Holy Fire is on the target.
local SMITE, SW_PAIN, MIND_BLAST, HOLY_FIRE = 585, 589, 8092, 14914
local DEVOURING_PLAGUE, PENANCE = 2944, 402174
local PR_NOTE = " Inner Fire is in the small row above the rotation: it lights up when it's missing."
	.. " Power Word: Shield yourself when a mob reaches you: no pushback on your casts while it holds."
	.. " Low on mana: wand (Shoot) instead of Smite, or Dark Sacrifice if your health is high."

P.PRIEST = {
	{
		name = "Smite", minLevel = 1,
		spells = { SMITE }, loopFrom = 1,
		notes = "Smite until it dies." .. PR_NOTE,
	},
	{
		name = "Pain & Smite", minLevel = 4,
		spells = { SW_PAIN, SMITE }, loopFrom = 1,
		notes = "Shadow Word: Pain first (skipped while it ticks), then Smite." .. PR_NOTE,
	},
	{
		name = "Pain, Mind Blast, Smite", minLevel = 10,
		spells = { MIND_BLAST, SW_PAIN, MIND_BLAST, SMITE }, loopFrom = 2,
		optional = { MIND_BLAST },
		notes = "Pull with Mind Blast, Shadow Word: Pain, then Mind Blast whenever it's ready and Smite in between." .. PR_NOTE,
	},
	{
		name = "Holy Fire & Smite", minLevel = 20,
		spells = { HOLY_FIRE, SW_PAIN, MIND_BLAST, DEVOURING_PLAGUE, SMITE }, loopFrom = 2,
		optional = { HOLY_FIRE, MIND_BLAST, DEVOURING_PLAGUE },
		notes = "Pull with Holy Fire (a big hit, then a burn), Shadow Word: Pain, Mind Blast on cooldown, Devouring Plague on longer fights (it heals you), Smite in between. Power in Light (talent) makes Smite hit harder while Pain or Holy Fire is on the target." .. PR_NOTE,
	},
	{
		name = "Holy: Penance", minLevel = 47, spec = "Holy",
		spells = { HOLY_FIRE, SW_PAIN, PENANCE, MIND_BLAST, DEVOURING_PLAGUE, SMITE }, loopFrom = 2,
		optional = { DEVOURING_PLAGUE },
		notes = "Holy Fire to pull, Shadow Word: Pain, then Penance (talent) and Mind Blast on cooldown, Smite in between. Penance can heal you too: cast it on yourself in a bad fight." .. PR_NOTE,
	},
}

-- { id, ... } -> { [id] = true } for a preset's optional steps.
local function OptionalSet(def)
	if not def.optional then return nil end
	local set = {}
	for _, id in ipairs(def.optional) do set[id] = true end
	return set
end

local function ClassKey()
	local _, classFile = UnitClass("player")
	return classFile
end

-- A suggested rotation that was renamed: carry an installed copy under an
-- old name over to the new one (keeps it selected if it was active).
local function RenameOld(def)
	if ns.Profiles.Get(def.name) then return false end
	for _, old in ipairs(def.oldNames or {}) do
		local prof = ns.Profiles.Get(old)
		if prof and prof.preset then
			return ns.Profiles.Rename(old, def.name) == def.name
		end
	end
	return false
end

-- Bring already-added suggested rotations up to date (notes, loop start),
-- but only if you haven't changed their spells.
function P.Upgrade()
	local list = P[ClassKey() or ""]
	if not list then return 0 end
	local n = 0
	for _, def in ipairs(list) do
		if RenameOld(def) then n = n + 1 end
	end
	-- Suggested rotations added in a later version (`added`) are installed
	-- once for anyone who already has this class's suggestions; if you
	-- delete one it stays deleted.
	ns.db.presetsAdded = ns.db.presetsAdded or {}
	local key, hasAny = ClassKey() or "?", false
	for _, def in ipairs(list) do
		local p = ns.Profiles.Get(def.name)
		if p and p.preset and not def.added then hasAny = true; break end
	end
	for _, def in ipairs(list) do
		local mark = key .. ":" .. def.name
		if def.added and not ns.db.presetsAdded[mark] then
			ns.db.presetsAdded[mark] = true
			if hasAny and not ns.Profiles.Get(def.name) then
				local added = P.Install(def.name)
				if added > 0 then
					n = n + 1
					ns.Print("New suggested rotation:", def.name)
				end
			end
		end
	end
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
		if prof and prof.preset and def.oldMinLevel and prof.minLevel == def.oldMinLevel then
			prof.minLevel = def.minLevel -- the old suggested level, never changed by you
			n = n + 1
		end
		if prof and prof.preset and prof.form ~= def.form then
			prof.form = def.form
			n = n + 1
		end
		if prof and prof.preset then
			local expect = Installed(def.spells)
			local same = Matches(prof, expect)
			if not same then
				-- An older version you haven't edited: bring it up to date.
				for _, old in ipairs(def.old or {}) do
					-- (raw too: a copy installed with an ID this client has since
					-- stopped naming, like the classic Slam 1464)
					if Matches(prof, Installed(old)) or Matches(prof, old) then
						wipe(prof.spells)
						for _, id in ipairs(expect) do prof.spells[#prof.spells + 1] = id end
						prof.notes = def.notes
						prof.optional = OptionalSet(def)
						prof.loopFrom = math.min(def.loopFrom or 1, math.max(#prof.spells, 1))
						n = n + 1
						break
					end
				end
			elseif prof.notes ~= def.notes or prof.loopFrom ~= def.loopFrom then
				prof.notes = def.notes
				prof.optional = OptionalSet(def)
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
-- only (optional): just the suggested rotation with this name (case ignored).
function P.Install(only)
	local list = P[ClassKey() or ""]
	if not list then return 0, 0, {} end
	local added, skipped, missing, seen = 0, 0, {}, {}
	for _, def in ipairs(list) do
		if only and def.name:lower() ~= only:lower() then -- (not this one)
		else
			RenameOld(def)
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
				prof.form = def.form
				prof.notes = def.notes
				prof.optional = OptionalSet(def)
				prof.loopFrom = math.min(def.loopFrom or 1, math.max(#spells, 1))
				prof.preset = true
				added = added + 1
			end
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
	prof.minLevel, prof.spec, prof.optional, prof.form = base.minLevel, base.spec, base.optional, base.form
	prof.loop, prof.resetOnCombatEnd = base.loop, base.resetOnCombatEnd
	prof.loopFrom = math.min((base.loopFrom or 1) + #items, #prof.spells)
	prof.notes = "Opens with " .. table.concat(names, ", ") .. " (long cooldowns, so once per fight), then "
		.. baseName .. ". " .. (base.notes or "")
		.. " Auto-switch uses this version while you carry the items and falls back to the plain one when you run out."
	ns.Profiles.Changed(name)
	return name, names
end
