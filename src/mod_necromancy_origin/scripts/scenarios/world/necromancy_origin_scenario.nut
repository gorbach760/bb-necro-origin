// Modelled on scripts/scenarios/world/legends_solo_necro_scenario.nut
this.necromancy_origin_scenario <- this.inherit("scripts/scenarios/world/starting_scenario", {
	m = {},
	function create()
	{
		this.m.ID = "scenario.necromancy_origin";
		this.m.Name = "Necromancer";
		this.m.Description = "[p=c][img]gfx/ui/events/event_29.png[/img][/p][p]You were run out of your home town for what came back out of the grave with you. You start alone - but you will never fight alone for long.\n\n[color=#bcad8c]Alone:[/color] Start with a single first level necromancer. If he dies, the journey ends.\n[color=#bcad8c]Raise Dead:[/color] Learn to raise corpses as mindless thralls that fight for you until the battle ends.\n[color=#bcad8c]Permanent Resurrection:[/color] Bind slain human enemies to your company for good - they keep the equipment and the trade they had in life, but all their attributes suffer and they learn slowly.\n[color=#bcad8c]Cold Welcome:[/color] Word of your craft travels fast. Any brother willing to follow a necromancer asks [color=#bcad8c]+50%[/color] coin to sign on and [color=#bcad8c]+25%[/color] heavier wages.[/p]";
		this.m.Difficulty = 3;
		this.m.Order = 312;
		this.m.IsFixedLook = false;
		this.m.StartingRosterTier = this.Const.Roster.getTierForSize(4);
		this.m.RosterTierMax = this.Const.Roster.getTierForSize(27);
		this.m.StartingBusinessReputation = 0;
		this.setRosterReputationTiers(this.Const.Roster.createReputationTiers(this.m.StartingBusinessReputation));
	}

	function onSpawnAssets()
	{
		local roster = this.World.getPlayerRoster();
		local bro = roster.create("scripts/entity/tactical/player");
		bro.m.HireTime = this.Time.getVirtualTimeF();
		// setStartValuesEx accepts plain script names as well as Legends defs
		// (mod_legends/hooks/entity/tactical/player.nut), so the scenario never
		// depends on ::Legends.Background having been populated yet.
		// Our own background class inherits everything from the Legends
		// necromancer, minus his "Conduct Seance" line (see the file header).
		bro.setStartValuesEx([
			"necro_misunderstood_necromancer_background"
		]);
		bro.setPlaceInFormation(4);
		bro.getFlags().set("IsPlayerCharacter", true);
		bro.getFlags().set("IsNecromancerOrigin", true);
		::Legends.Traits.grant(bro, ::Legends.Trait.Player);
		::Legends.Traits.grant(bro, ::Legends.Trait.LegendNecromancer); // relationship flavour, removes Hate Undead

		// level 1 - no free veteran perks
		bro.m.Level = 1;
		bro.m.LevelUps = 0;
		bro.m.PerkPoints = 0;

		// Vanilla-random stars in ANY attribute (the necromancer background
		// would otherwise fix his talent spread to its own template), and a
		// fresh set of level-up rows with those stars already baked in.
		::NecroOrigin.rollRandomTalents(bro, 3);
		::NecroOrigin.rollLevelUpValues(bro);

		// Attach the necromancy perks to the character's own perk tree, spread
		// across the tiers (addScenarioPerk is 0-indexed):
		//   tier 2: Raise Dead          tier 3: Permanent Resurrection
		//   tier 4: Undead Mastery      tier 4: Grave Hardened
		//   tier 5: Greater Thralls     tier 5: Soul Rip
		//   tier 6: Lingering Memory    tier 7: Contagious Strikes + Sharing the Brains
		// This is exactly how Legends' own scenarios add scenario perks.
		// addScenarioPerk is a no-op while CustomPerkTree is null, and the
		// necromancer background starts with a PerkTreeDynamic - so build the
		// custom tree first (vanilla buildPerkTree, same call the player
		// entity itself makes during creation).
		local bg = bro.getBackground();
		if (bg != null && bg.m.CustomPerkTree == null)
		{
			try { bg.buildPerkTree(); } catch (e) { ::logWarning("[NecroOrigin] buildPerkTree: " + e); }
		}
		foreach (entry in [
			["NecroRaiseDead", 1],
			["NecroPermanentResurrection", 2],
			["NecroUndeadMastery", 3],
			["NecroGraveHardened", 3],
			["NecroGreaterThralls", 4],
			["NecroSoulRip", 4],
			["NecroLingeringMemory", 5],
			["NecroContagiousStrikes", 6],
			["NecroSharingTheBrains", 6]
		])
		{
			if (!(entry[0] in ::Legends.Perk)) continue;
			if (::Legends.Perk[entry[0]] == null) continue;
			// pinScenarioPerk, NOT addScenarioPerk: addPerk forward-searches
			// for a row with <13 perks and silently pushes ours a tier (or
			// two) down in a fat dynamic tree.
			::NecroOrigin.pinScenarioPerk(bg, ::Legends.Perk[entry[0]], entry[1]);
		}

		// NOTE: "Conduct Seance" (perk.legend_raise_undead) never reaches his
		// tree in the first place - the origin's own background class prunes
		// it from its private dynamic perk tree at creation (tier 7 of the
		// Necromancy magic group). The origin has Raise Dead at tier 2 instead.

		// Starting provisions: ~25 units of grain and a little coin.
		local stash = this.World.Assets.getStash();
		local first = this.new("scripts/items/supplies/ground_grains_item");
		stash.add(first);
		local second = this.new("scripts/items/supplies/ground_grains_item");
		second.m.Amount = 10.0;
		stash.add(second);

		this.World.Assets.m.Money = this.World.Assets.m.Money + 200;
		this.World.Flags.set("IsNecromancyOrigin", true);
	}

	// REQUIRED - Legends' world_state expects the scenario to create and
	// position the player party (all 24 Legends scenarios define this).
	function onSpawnPlayer()
	{
		local randomVillage;

		for( local i = 0; i != this.World.EntityManager.getSettlements().len(); i = i )
		{
			randomVillage = this.World.EntityManager.getSettlements()[i];

			if (!randomVillage.isMilitary() && !randomVillage.isIsolatedFromRoads() && randomVillage.getSize() == 1)
			{
				break;
			}

			i = ++i;
		}

		local randomVillageTile = randomVillage.getTile();
		local navSettings = this.World.getNavigator().createSettings();
	navSettings.ActionPointCosts = this.Const.World.TerrainTypeNavCost_Flat;

		do
		{
			local x = this.Math.rand(this.Math.max(2, randomVillageTile.SquareCoords.X - 4), this.Math.min(this.Const.World.Settings.SizeX - 2, randomVillageTile.SquareCoords.X + 4));
			local y = this.Math.rand(this.Math.max(2, randomVillageTile.SquareCoords.Y - 4), this.Math.min(this.Const.World.Settings.SizeY - 2, randomVillageTile.SquareCoords.Y + 4));

			if (!this.World.isValidTileSquare(x, y))
			{
			}
			else
			{
				local tile = this.World.getTileSquare(x, y);

				if (tile.Type == this.Const.World.TerrainType.Ocean || tile.Type == this.Const.World.TerrainType.Shore || tile.IsOccupied)
				{
				}
				else if (tile.getDistanceTo(randomVillageTile) <= 1)
				{
				}
				else if (tile.Type != this.Const.World.TerrainType.Plains && tile.Type != this.Const.World.TerrainType.Steppe && tile.Type != this.Const.World.TerrainType.Tundra && tile.Type != this.Const.World.TerrainType.Snow)
				{
				}
				else
				{
					local path = this.World.getNavigator().findPath(tile, randomVillageTile, navSettings, 0);

					if (!path.isEmpty())
					{
						randomVillageTile = tile;
						break;
					}
				}
			}
		}
		while (1);

		// Relations: default Neutral everywhere (noble houses, settlements and
		// city-states alike), exactly like New Company / Tutorial - the price
		// of necromancy is purely economic now. Hiring +50% and wages +25% for this
		// whole company, both via the game's own World.Assets multipliers.
		// (Re-applied on every world map show - asset_manager keeps these
		// knobs out of the save file.)
		::NecroOrigin.applyEconomicModifiers();

		this.World.State.m.Player = this.World.spawnEntity("scripts/entity/world/player_party", randomVillageTile.Coords.X, randomVillageTile.Coords.Y);
		this.World.Assets.updateLook(104);
		this.World.getCamera().setPos(this.World.State.m.Player.getPos());

		this.Time.scheduleEvent(this.TimeUnit.Real, 1000, function ( _tag )
		{
			this.Music.setTrackList(["music/retirement_02.ogg"], this.Const.Music.CrossFadeTime);
			this.World.Events.fire("event.necromancy_origin_intro");
		}, null);
	}

	function onInit()
	{
		this.starting_scenario.onInit();
		this.World.Flags.set("IsNecromancyOrigin", true);
	}

	// Losing the necromancer ends the run, same as the Legends necro origin.
	function onCombatFinished()
	{
		foreach (bro in this.World.getPlayerRoster().getAll())
		{
			if (bro.getFlags().get("IsPlayerCharacter")) return true;
		}
		return false;
	}
});
