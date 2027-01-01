::NecroOrigin <- {
	ID = "mod_necromancy_origin",
	Name = "Necromancy Origin",
	Version = "3.3.50",
	PermUsedThisCombat = {},
	SoulRipUsedThisCombat = {},
	CorpseData = {},
	ContagionPending = [],
	BattleStartWeapons = {},
	IsRegistered = false
};

::mods_registerMod(::NecroOrigin.ID, ::NecroOrigin.Version, ::NecroOrigin.Name);

// NOTE: mods_queue runs BEFORE the scripts/ folder is loaded, so all
// registration lives here. At this point mod_legends has already created
// ::Legends.Perk / Active / Trait helper tables.
::mods_queue(::NecroOrigin.ID, "mod_msu, mod_hooks, mod_legends", function ()
{
	if (::NecroOrigin.IsRegistered) return;
	::NecroOrigin.IsRegistered = true;

	// --- strings -----------------------------------------------------------
	::Const.Strings.PerkName.NecroRaiseDead <- "Raise Dead";
	::Const.Strings.PerkDescription.NecroRaiseDead <- "Tear a soul back into its ruined shell. Raise a corpse as a mindless thrall that fights for you until the end of the battle, then crumbles to dust. Costs 4 Action Points and builds 20 Fatigue. A risen thrall can be bound to the company permanently with \"Permanent Resurrection\".";
	::Const.Strings.PerkName.NecroPermanentResurrection <- "Permanent Resurrection";
	::Const.Strings.PerkDescription.NecroPermanentResurrection <- "Bind one of your own risen thralls to the company for good. It returns to the ranks of the company after the battle, keeping the equipment it fell in and the trade it knew in life - though its flesh is cold and its skills dulled. Only works on slain humans, once per battle. Costs 5 Action Points and builds 60 Fatigue.";
	::Const.Strings.PerkName.NecroUndeadMastery <- "Undead Mastery";
	::Const.Strings.PerkDescription.NecroUndeadMastery <- "Permanently risen brothers in your company fight harder under your command: [color=#135213]+10%[/color] Melee Skill, Ranged Skill, Melee Defense and Ranged Defense.";
	::Const.Strings.PerkName.NecroGraveHardened <- "Grave Hardened";
	::Const.Strings.PerkDescription.NecroGraveHardened <- "Your undead no longer flinch at grave dirt or cracked skulls. All of your undead - thralls and risen brothers alike - gain the Steel Brow and Pathfinder perks.";
	::Const.Strings.PerkName.NecroGreaterThralls <- "Greater Thralls";
	::Const.Strings.PerkDescription.NecroGreaterThralls <- "Your bindings grow stronger. Temporarily risen thralls gain [color=#135213]+10%[/color] to their own base attributes and a further [color=#135213]+10%[/color] of the base attributes they had in life - the mightier the fallen, the mightier the thrall. They also gain [color=#135213]+20[/color] Initiative and [color=#135213]+1[/color] Action Point.";
	::Const.Strings.PerkName.NecroLingeringMemory <- "Lingering Memory";
	::Const.Strings.PerkDescription.NecroLingeringMemory <- "Something of the living soul stays in the shell. Temporarily risen thralls remember 5 to 7 random combat skills (perks) they knew in life, and a risen standard bearer rallies the horde under its banner once more. Permanently risen brothers remember the weapon masteries they once trained in and the signature craft of their former trade.";
	::Const.Strings.PerkName.NecroContagiousStrikes <- "Contagious Strikes";
	::Const.Strings.PerkDescription.NecroContagiousStrikes <- "Your thralls carry the taint in their bites. Their blows can poison the living flesh they tear, and anyone slain by a temporary thrall of yours rises as a temporary thrall themselves at the start of the next round.";
	::Const.Strings.PerkName.NecroSharingTheBrains <- "Sharing the Brains";
	::Const.Strings.PerkDescription.NecroSharingTheBrains <- "Share a little of your mind with the horde, and the shambling starts to remember its drills. Your temporary thralls stop chewing on the living while a proper weapon is in hand, bearers of a shield raise a Shield Wall and brawl with it (Shield Bash), all of them can swap places with allies (Rotation, Footwork), and they remember most of the marksmanship they had in life. Former archers shoulder their bow or crossbow again - quiver included - and actually shoot it, and every thrall shambles over to pick up useful weapons, shields and quivers lying within a couple of paces.";
	::Const.Strings.PerkName.NecroSoulRip <- "Soul Rip";
	::Const.Strings.PerkDescription.NecroSoulRip <- "Tear at a living soul and leash the leftover husk to your will. Rips [color=#8f1e1e]95%[/color] of the maximum hitpoints from an adjacent human enemy - but the rite burns the caster too, at [color=#8f1e1e]80%[/color] of his current hitpoints. A victim that would drop to zero does not die: it turns on the spot - no corpse, no grave - into a zombie thrall under your control, keeping every skill it knew in life with [color=#8f1e1e]-20%[/color] to all attributes. Costs 9 Action Points and builds 60 Fatigue.";

	// --- actives -----------------------------------------------------------
	::Legends.Active.NecroRaiseDead <- null;
	::Legends.Active.NecroPermanentResurrection <- null;
	::Legends.Active.NecroBarbarianRotation <- null;
	::Legends.Active.NecroSoulRip <- null;
	::Legends.Actives.addActiveDefObjects([
		{
			ID = "actives.necro_raise_dead",
			Script = "scripts/skills/actives/necro_raise_dead_skill",
			Const = "NecroRaiseDead",
			Name = "Raise Dead"
		},
		{
			ID = "actives.necro_permanent_resurrection",
			Script = "scripts/skills/actives/necro_permanent_resurrection_skill",
			Const = "NecroPermanentResurrection",
			Name = "Permanent Resurrection"
		},
		// placeholder active on the master's drawing board (3.3.35) - rules
		// are vanilla Barbarian Fury for now, he will tune and voice it
		{
			ID = "actives.necro_barbarian_rotation",
			Script = "scripts/skills/actives/necro_barbarian_rotation_skill",
			Const = "NecroBarbarianRotation",
			Name = "Barbarian Rotation"
		},
		{
			ID = "actives.necro_soul_rip",
			Script = "scripts/skills/actives/necro_soul_rip_skill",
			Const = "NecroSoulRip",
			Name = "Soul Rip"
		}
	]);

	// --- perks -------------------------------------------------------------
	// Icons reuse Legends' own necromancy perk art, but shipped as our own
	// files with a green frame + glow added (tools/green_frame.py), so the
	// origin's perks are recognisable at a glance and can never be confused
	// with the skills they were borrowed from.
	::Legends.Perk.NecroRaiseDead <- null;
	::Legends.Perk.NecroPermanentResurrection <- null;
	::Legends.Perk.NecroUndeadMastery <- null;
	::Legends.Perk.NecroGraveHardened <- null;
	::Legends.Perk.NecroGreaterThralls <- null;
	::Legends.Perk.NecroLingeringMemory <- null;
	::Legends.Perk.NecroContagiousStrikes <- null;
	::Legends.Perk.NecroSharingTheBrains <- null;
	::Legends.Perk.NecroSoulRip <- null;
	::Const.Perks.addPerkDefObjects([
		{
			ID = "perk.necro_raise_dead",
			Script = "scripts/skills/perks/perk_necro_raise_dead",
			Name = ::Const.Strings.PerkName.NecroRaiseDead,
			Tooltip = ::Const.Strings.PerkDescription.NecroRaiseDead,
			Icon = "ui/perks/necro_raise_dead_circle.png",
			IconDisabled = "ui/perks/necro_raise_dead_circle_bw.png",
			Const = "NecroRaiseDead"
		},
		{
			ID = "perk.necro_permanent_resurrection",
			Script = "scripts/skills/perks/perk_necro_permanent_resurrection",
			Name = ::Const.Strings.PerkName.NecroPermanentResurrection,
			Tooltip = ::Const.Strings.PerkDescription.NecroPermanentResurrection,
			Icon = "ui/perks/necro_perm_res_circle.png",
			IconDisabled = "ui/perks/necro_perm_res_circle_bw.png",
			Const = "NecroPermanentResurrection"
		},
		{
			ID = "perk.necro_undead_mastery",
			Script = "scripts/skills/perks/perk_necro_undead_mastery",
			Name = ::Const.Strings.PerkName.NecroUndeadMastery,
			Tooltip = ::Const.Strings.PerkDescription.NecroUndeadMastery,
			Icon = "ui/perks/necro_undead_mastery_circle.png",
			IconDisabled = "ui/perks/necro_undead_mastery_circle_bw.png",
			Const = "NecroUndeadMastery"
		},
		{
			ID = "perk.necro_grave_hardened",
			Script = "scripts/skills/perks/perk_necro_grave_hardened",
			Name = ::Const.Strings.PerkName.NecroGraveHardened,
			Tooltip = ::Const.Strings.PerkDescription.NecroGraveHardened,
			Icon = "ui/perks/necro_grave_hardened_circle.png",
			IconDisabled = "ui/perks/necro_grave_hardened_circle_bw.png",
			Const = "NecroGraveHardened"
		},
		{
			ID = "perk.necro_greater_thralls",
			Script = "scripts/skills/perks/perk_necro_greater_thralls",
			Name = ::Const.Strings.PerkName.NecroGreaterThralls,
			Tooltip = ::Const.Strings.PerkDescription.NecroGreaterThralls,
			Icon = "ui/perks/necro_greater_thralls_circle.png",
			IconDisabled = "ui/perks/necro_greater_thralls_circle_bw.png",
			Const = "NecroGreaterThralls"
		},
		{
			ID = "perk.necro_lingering_memory",
			Script = "scripts/skills/perks/perk_necro_lingering_memory",
			Name = ::Const.Strings.PerkName.NecroLingeringMemory,
			Tooltip = ::Const.Strings.PerkDescription.NecroLingeringMemory,
			Icon = "ui/perks/necro_lingering_memory_circle.png",
			IconDisabled = "ui/perks/necro_lingering_memory_circle_bw.png",
			Const = "NecroLingeringMemory"
		},
		{
			ID = "perk.necro_contagious_strikes",
			Script = "scripts/skills/perks/perk_necro_contagious_strikes",
			Name = ::Const.Strings.PerkName.NecroContagiousStrikes,
			Tooltip = ::Const.Strings.PerkDescription.NecroContagiousStrikes,
			Icon = "ui/perks/necro_contagious_circle.png",
			IconDisabled = "ui/perks/necro_contagious_circle_bw.png",
			Const = "NecroContagiousStrikes"
		},
		{
			ID = "perk.necro_sharing_the_brains",
			Script = "scripts/skills/perks/perk_necro_sharing_the_brains",
			Name = ::Const.Strings.PerkName.NecroSharingTheBrains,
			Tooltip = ::Const.Strings.PerkDescription.NecroSharingTheBrains,
			Icon = "ui/perks/necro_sharing_the_brains.png",
			IconDisabled = "ui/perks/necro_sharing_the_brains_bw.png",
			Const = "NecroSharingTheBrains"
		},
		{
			ID = "perk.necro_soul_rip",
			Script = "scripts/skills/perks/perk_necro_soul_rip",
			Name = ::Const.Strings.PerkName.NecroSoulRip,
			Tooltip = ::Const.Strings.PerkDescription.NecroSoulRip,
			Icon = "ui/perks/necro_soul_rip_circle.png",
			IconDisabled = "ui/perks/necro_soul_rip_circle_bw.png",
			Const = "NecroSoulRip"
		}
	]);

	// No separate perk group/tree is registered on purpose (Legends'
	// perk_to_perk_groups_mapping walks every key of ::Const.Perks and expects
	// fully-formed Legends groups). Instead the perks are attached to the
	// origin character's own perk tree with addScenarioPerk(), exactly how
	// Legends' own scenarios (cultists etc.) do it.

	// --- AI behavior: scavenging drill for awakened thralls ----------------
	// Registration pattern lifted from NgGH's mod_nggh/config/ai.nut: a new
	// behavior ID appended after the last vanilla one. Order/Score shadow
	// vanilla PickupWeapon, since that is the slot this behavior widens
	// (vanilla only loots the tile the zombie already stands on).
	::Const.AI.Behavior.ID.NecroPickupGear <- ::Const.AI.Behavior.ID.COUNT;
	::Const.AI.Behavior.ID.COUNT = ::Const.AI.Behavior.ID.COUNT + 1;
	::Const.AI.Behavior.Name.push("NecroPickupGear");
	::Const.AI.Behavior.Order.NecroPickupGear <- ("PickupWeapon" in ::Const.AI.Behavior.Order) ? ::Const.AI.Behavior.Order.PickupWeapon : 30;
	::Const.AI.Behavior.Score.NecroPickupGear <- ("PickupWeapon" in ::Const.AI.Behavior.Score) ? ::Const.AI.Behavior.Score.PickupWeapon : 25;

	// --- AI behavior: weapon stance for awakened thralls ------------------
	// Replaces the vanilla SwitchToMelee/SwitchToRanged pair for our thralls
	// (the vanilla duo could burn a whole turn swapping bow->knife->bow when
	// an enemy came close). Order/Score shadow vanilla SwitchToMelee, since
	// that is exactly the decision slot this behavior takes over.
	::Const.AI.Behavior.ID.NecroWeaponStance <- ::Const.AI.Behavior.ID.COUNT;
	::Const.AI.Behavior.ID.COUNT = ::Const.AI.Behavior.ID.COUNT + 1;
	::Const.AI.Behavior.Name.push("NecroWeaponStance");
	::Const.AI.Behavior.Order.NecroWeaponStance <- ("SwitchToMelee" in ::Const.AI.Behavior.Order) ? ::Const.AI.Behavior.Order.SwitchToMelee : 31;
	::Const.AI.Behavior.Score.NecroWeaponStance <- ("SwitchToMelee" in ::Const.AI.Behavior.Score) ? ::Const.AI.Behavior.Score.SwitchToMelee : 25;

	// --- AI behavior: bodyguard drill for awakened thralls ----------------
	// Thralls close on enemies that engage an allied bow/crossbow wielder
	// (never a mere throwing weapon) and shove them off with a shield when
	// they carry one. Order/Score shadow vanilla EngageMelee, the slot this
	// behavior competes with.
	::Const.AI.Behavior.ID.NecroProtectRanged <- ::Const.AI.Behavior.ID.COUNT;
	::Const.AI.Behavior.ID.COUNT = ::Const.AI.Behavior.ID.COUNT + 1;
	::Const.AI.Behavior.Name.push("NecroProtectRanged");
	::Const.AI.Behavior.Order.NecroProtectRanged <- ("EngageMelee" in ::Const.AI.Behavior.Order) ? ::Const.AI.Behavior.Order.EngageMelee : 20;
	::Const.AI.Behavior.Score.NecroProtectRanged <- ("EngageMelee" in ::Const.AI.Behavior.Score) ? ::Const.AI.Behavior.Score.EngageMelee : 20;

	// --- AI behavior: "yield your place, archer" drill ---------------------
	// Thralls that carry Rotation pull a pinned allied bow/crossbow shooter
	// out of the clinch, swapping places with it. Order/Score shadow vanilla
	// Rotation, the slot this behavior competes with.
	::Const.AI.Behavior.ID.NecroRescueRotation <- ::Const.AI.Behavior.ID.COUNT;
	::Const.AI.Behavior.ID.COUNT = ::Const.AI.Behavior.ID.COUNT + 1;
	::Const.AI.Behavior.Name.push("NecroRescueRotation");
	::Const.AI.Behavior.Order.NecroRescueRotation <- ("Rotation" in ::Const.AI.Behavior.Order) ? ::Const.AI.Behavior.Order.Rotation : 65;
	::Const.AI.Behavior.Score.NecroRescueRotation <- ("Rotation" in ::Const.AI.Behavior.Score) ? ::Const.AI.Behavior.Score.Rotation : 40;

	// hooks wake up
	::logInfo("[NecroOrigin] definitions registered");

	// Load the mod_<id> folder (class hooks). Registered from INSIDE the
	// queue callback, exactly like Legends' register_legends.nut includes
	// mod_legends/load.nut - this is what makes the death-record hooks
	// actually fire (in 3.0.0/3.1.0 they never did: no "corpse cached",
	// gear=0, once-per-battle never resetting).
	::include("mod_necromancy_origin/load.nut");
});
