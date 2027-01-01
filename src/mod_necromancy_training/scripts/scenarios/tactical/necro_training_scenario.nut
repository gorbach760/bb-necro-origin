this.necro_training_scenario <- this.inherit("scripts/scenarios/tactical/scenario_template", {
	m = {
		NecroDrill = null,
		OpeningRecords = null
	},

	function generate()
	{
		::NecroTraining.install();
		::NecroOrigin.resetBattle();
		this.createStash();
		this.Stash.clear();
		this.Stash.resize(8);
		this.Stash.setLocked(true);

		local map = this.MapGen.get("tactical.steppe");
		local w = map.getMinX();
		local h = map.getMinY();
		this.Tactical.resizeScene(w, h);
		map.fill({ X = 0, Y = 0, W = w, H = h }, null);
		// Use square coordinates for layout and axial Coords for engine calls.
		for (local x = 7; x <= 23; ++x)
		{
			for (local y = 7; y <= 23; ++y)
			{
				local tile = this.at(x, y);
				tile.removeObject();
				tile.Level = 0;
			}
		}

		switch (this.m.NecroDrill)
		{
			case "range": this.firingLine(true); break;
			case "control": this.firingLine(false); break;
			case "bind": this.rituals(false); break;
			case "plain": this.rituals(true); break;
			case "soul": this.soulRip(); break;
			case "spread": this.contagion(); break;
			case "banner": this.standard(); break;
			case "rescue": this.rescue(); break;
			case "flail": this.thresh(); break;
			default: throw "Unknown necromancy exercise";
		}

		// The normal first-round hook deliberately discards pre-battle records.
		// Retain only this scene's new ones, once, for bodies prepared above.
		this.m.OpeningRecords = ::NecroOrigin.CorpseData;
		this.Tactical.Entities.makeEnemiesKnownToAI();
		this.m.Music = this.Const.Music.BeastsTracks;
		this.Tactical.getCamera().Level = 1;
		this.Tactical.CameraDirector.addMoveToTileEvent(0, this.at(15, 15), 1, null, null, 0, 100);
	}

	function at(_x, _y)
	{
		return this.Tactical.getTileSquare(_x, _y);
	}

	function spawn(_path, _tile)
	{
		if (!_tile.IsEmpty) throw "Occupied training position for " + _path;
		return this.Tactical.spawnEntity(_path, _tile.Coords.X, _tile.Coords.Y);
	}

	function equip(_actor, _path, _bag = false)
	{
		local item = this.new(_path);
		local items = _actor.getItems();
		if (_bag) items.addToBag(item);
		else items.equip(item);
		if (!::NecroOrigin.hasItem(items, item)) throw "Could not give " + _path + " to " + _actor.getName();
		return item;
	}

	function player(_tile, _name)
	{
		local actor = this.spawn("scripts/entity/tactical/player", _tile);
		this.World.getPlayerRoster().add(actor);
		actor.setScenarioValues();
		actor.setName(_name);
		local b = actor.getBaseProperties();
		b.ActionPoints = 9;
		b.Initiative = 230;
		b.Stamina = 200;
		b.MeleeSkill = 120;
		b.Hitpoints = 80;
		b.Bravery = 100;
		actor.getSkills().update();
		actor.setHitpoints(actor.getHitpointsMax());
		actor.setActionPoints(actor.getActionPointsMax());
		return actor;
	}

	function master(_tile, _perks)
	{
		local actor = this.player(_tile, "Necromancer");
		actor.getFlags().set("IsNecromancerOrigin", true);
		this.equip(actor, "scripts/items/armor/monk_robe");
		this.equip(actor, "scripts/items/weapons/arming_sword");
		// Grant the real perks. Their own onAdded callbacks unlock the actives.
		foreach (perk in ["NecroRaiseDead"].extend(_perks))
			::Legends.Perks.grant(actor, ::Legends.Perk[perk]);
		actor.getSkills().update();
		return actor;
	}

	function target(_tile, _name, _hp = 140)
	{
		local actor = this.spawn("scripts/entity/tactical/enemies/bandit_thug", _tile);
		actor.setFaction(this.Const.Faction.Bandits);
		actor.setName(_name);
		actor.getItems().clear();
		// Stationary targets keep ranges and lines of sight reproducible.
		local b = actor.getBaseProperties();
		b.ActionPoints = 0;
		b.Initiative = 5;
		b.Hitpoints = _hp;
		b.MeleeDefense = 0;
		b.RangedDefense = 0;
		b.IsAffectedByDyingAllies = false;
		b.IsAffectedByLosingHitpoints = false;
		actor.m.MoraleState = this.Const.MoraleState.Ignore;
		actor.getSkills().update();
		actor.setHitpoints(actor.getHitpointsMax());
		actor.setActionPoints(0);
		return actor;
	}

	// Prepared summons go through the origin's actual spawn, resurrection and
	// bonus paths. Use a bare human corpse so random loot rolls cannot change
	// the comparison. No player clone, scripted attack or player AI switch.
	function raised(_master, _tile, _name, _type, _perks = null)
	{
		local corpse = clone this.Const.Corpse;
		corpse.Type = "scripts/entity/tactical/enemies/zombie_player";
		corpse.Tile = _tile;
		corpse.Name = _name;
		corpse.CorpseName = _name;
		corpse.Description = "";
		corpse.Faction = this.Const.Faction.Bandits;
		corpse.IsPlayer = false;
		corpse.IsResurrectable = true;
		corpse.Hitpoints = 1.0;
		corpse.Armor = [0, 0];
		corpse.Custom = null;
		corpse.Items = this.new("scripts/items/item_container");
		corpse.NecroUID <- "training-" + _name;
		::NecroOrigin.CorpseData[corpse.NecroUID] <- {
			Type = _type, Name = _name, IsChampion = false, Perks = _perks == null ? [] : _perks,
			Instances = [], Slots = {}, Gear = [], Attributes = {}, Appearance = {}
		};
		_tile.spawnDetail("dead_body_splatter", this.Const.Tactical.DetailFlag.Corpse, false, false, this.Const.Combat.HumanCorpseOffset);
		_tile.Properties.set("Corpse", corpse);
		this.Tactical.Entities.addCorpse(_tile);
		local actor = ::NecroOrigin.resurrectAsThrall(_master, _tile);
		if (actor == null || actor.isPlayerControlled() || actor.getFaction() != this.Const.Faction.PlayerAnimals)
			throw "Expected an AI-controlled temporary thrall for " + _name;
		actor.setName(_name);
		local key = this.m.NecroDrill;
		if (key == "range" || key == "control" || key == "rescue")
			actor.getSkills().add(this.new("scripts/skills/effects/necro_training_observer"));
		return actor;
	}

	function shooter(_master, _tile, _name, _bow = false)
	{
		local actor = this.raised(_master, _tile, _name, this.Const.EntityType.BanditMarksman);
		// This is normally inferred from the dead marksman's inventory. Only
		// applyTemporaryBonuses may decide whether he gets the brains perk.
		actor.getFlags().set("NecroArcher", true);
		local weapon = this.equip(actor, _bow ? "scripts/items/weapons/hunting_bow" : "scripts/items/weapons/crossbow");
		this.equip(actor, "scripts/items/weapons/dagger", true);
		if (!_bow)
		{
			weapon.setLoaded(_name != "Empty");
			if (_name != "Empty" && _name != "Last Bolt")
				this.equip(actor, "scripts/items/ammo/quiver_of_bolts");
		}
		::NecroOrigin.applyTemporaryBonuses(_master, actor);
		if (_bow)
		{
			// Stage a depleted quiver AFTER the initial shoulder-weapon pass.
			// The AI has to locate its own spare during its turn.
			this.equip(actor, "scripts/items/ammo/quiver_of_arrows").setAmmo(0);
			this.equip(actor, "scripts/items/ammo/quiver_of_arrows", true);
			actor.getSkills().update();
		}
		return actor;
	}

	function firingLine(_brains)
	{
		local mage = this.master(this.at(11, 15), _brains ? ["NecroSharingTheBrains"] : []);
		foreach (i, name in ["Regular", "Last Bolt", "Empty", "Spare", "Pinned"])
		{
			local y = 9 + 3 * i;
			local tile = this.at(13, y);
			this.shooter(mage, tile, name, name == "Spare");
			local aim = name == "Pinned" ? tile.getNextTile(1) : this.at(17, y);
			this.target(aim, "Target " + (i + 1));
		}
	}

	// These bodies use the full death/loot hooks rather than fixed equipment.
	// A live opposing side is already in place before any actor is killed.
	function fallen(_tile, _path, _name)
	{
		local actor = this.spawn(_path, _tile);
		actor.setFaction(this.Const.Faction.Bandits);
		actor.setName(_name);
		actor.getItems().clear();
		return actor;
	}

	function rituals(_full)
	{
		local perks = ["NecroPermanentResurrection"];
		if (!_full)
			perks.extend(["NecroLingeringMemory", "NecroSharingTheBrains", "NecroGraveHardened", "NecroUndeadMastery"]);
		this.master(this.at(13, 15), perks);
		this.target(this.at(19, 15), "Watchman", 220);

		local marksman = this.fallen(this.at(15, 15), "scripts/entity/tactical/enemies/bandit_marksman", "Marksman");
		this.equip(marksman, "scripts/items/weapons/crossbow");
		this.equip(marksman, "scripts/items/ammo/quiver_of_bolts");
		this.equip(marksman, "scripts/items/weapons/dagger", true);
		this.equip(marksman, "scripts/items/armor/padded_leather");
		::NecroOrigin.grantPerkByID(marksman, "perk.mastery.crossbow");
		marksman.killSilently();

		if (_full)
		{
			// Player-owned gear bypasses the random NPC loot filter. The test
			// weapon must be present even when the marksman dropped nothing.
			local spare = this.new("scripts/items/weapons/arming_sword");
			spare.m.LastEquippedByFaction = this.Const.Faction.Player;
			spare.drop(this.at(16, 15));
			return;
		}

		local north = this.at(13, 15), south = north;
		for (local i = 0; i < 3; ++i)
		{
			north = north.getNextTile(this.Const.Direction.N);
			south = south.getNextTile(this.Const.Direction.S);
		}
		local sword = this.fallen(north, "scripts/entity/tactical/humans/swordmaster", "Swordmaster");
		this.equip(sword, "scripts/items/weapons/arming_sword");
		this.equip(sword, "scripts/items/shields/wooden_shield");
		this.equip(sword, "scripts/items/weapons/dagger", true);
		::NecroOrigin.grantPerkByID(sword, "perk.mastery.sword");
		::NecroOrigin.grantPerkByID(sword, "perk.shield_expert");
		sword.killSilently();
		local high = this.at(11, 15);
		high.Level = 1;
		local assassin = this.fallen(high, "scripts/entity/tactical/humans/assassin", "Nadir");
		this.equip(assassin, "scripts/items/weapons/dagger");
		assassin.getSkills().add(this.new("scripts/skills/racial/champion_racial"));
		assassin.killSilently();
		this.fallen(south, "scripts/entity/tactical/enemies/bandit_thug", "Stripped").killSilently();
	}

	function soulRip()
	{
		local origin = this.at(14, 15);
		this.master(origin, ["NecroSoulRip", "NecroPermanentResurrection", "NecroGreaterThralls", "NecroGraveHardened"]);
		this.target(origin.getNextTile(0), "Full", 80);
		local wounded = this.target(origin.getNextTile(3), "Wounded", 80);
		// This target should be able to fight after changing sides.
		wounded.getBaseProperties().ActionPoints = 9;
		this.equip(wounded, "scripts/items/weapons/arming_sword");
		::NecroOrigin.grantPerkByID(wounded, "perk.mastery.sword");
		::Legends.Perks.grant(wounded, ::Legends.Perk.LegendPoisonImmunity);
		wounded.getSkills().add(this.new("scripts/skills/effects/bleeding_effect"));
		wounded.getSkills().add(this.new("scripts/skills/effects/bleeding_effect"));
		wounded.setHitpoints(this.Math.floor(wounded.getHitpointsMax() * 0.95));
		this.target(this.at(19, 15), "Watchman");
	}

	function contagion()
	{
		local mage = this.master(this.at(13, 15), ["NecroContagiousStrikes", "NecroSharingTheBrains"]);
		this.target(this.at(19, 15), "Watchman", 220);
		local body = this.at(11, 15);
		this.fallen(body, "scripts/entity/tactical/enemies/bandit_thug", "Forbidden").killSilently();
		if (body.Properties.has("Corpse")) body.Properties.get("Corpse").NecroNoRaise <- true;

		local mark = this.at(15, 15);
		local victim = this.target(mark, "Weak", 50);
		victim.setHitpoints(1);
		local actor = this.raised(mage, mark.getNextTile(0), "Carrier", this.Const.EntityType.Footman);
		this.equip(actor, "scripts/items/weapons/dagger");
		actor.getBaseProperties().MeleeSkill = 130;
		actor.getBaseProperties().Initiative = 130;
		::NecroOrigin.applyTemporaryBonuses(mage, actor);
	}

	function standard()
	{
		local mage = this.master(this.at(12, 16), ["NecroLingeringMemory", "NecroPermanentResurrection"]);
		this.target(this.at(19, 16), "Watchman", 280);
		foreach (i, name in ["North", "South"])
		{
			local actor = this.raised(mage, this.at(14, 13 + i), name, this.Const.EntityType.StandardBearer);
			if (i == 0)
			{
				local items = actor.getItems();
				local banner = items.getItemAtSlot(this.Const.ItemSlot.Mainhand);
				if (banner != null)
				{
					items.unequip(banner);
					items.addToBag(banner);
					::NecroOrigin.guaranteeBanner(actor, ::NecroOrigin.findCorpseRecord(actor));
					if (items.getItemAtSlot(this.Const.ItemSlot.Mainhand) != banner)
						::logWarning("[NecroTraining] North did not recover its original standard");
				}
			}
			::NecroOrigin.applyTemporaryBonuses(mage, actor);
		}
		foreach (i, name in ["Overlap", "Five", "Six"])
		{
			local actor = this.raised(mage, this.at(14, [15, 19, 20][i]), name, this.Const.EntityType.Footman);
			this.equip(actor, "scripts/items/weapons/arming_sword");
			::NecroOrigin.applyTemporaryBonuses(mage, actor);
		}
	}

	function rescue()
	{
		local mage = this.master(this.at(11, 15), ["NecroSharingTheBrains", "NecroLingeringMemory"]);
		foreach (i, y in [12, 18])
		{
			local ward = this.at(14, y);
			this.shooter(mage, ward, i == 0 ? "North" : "South");
			this.target(ward.getNextTile(1), "Intruder " + (i + 1));
			// Two sides of a triangle for Knock Back. Opposite sides of the
			// shooter for Rotation, so the rescuer's own hex is safe.
			local guard = this.raised(mage, ward.getNextTile(i == 0 ? 2 : 4),
				i == 0 ? "Shield" : "Rotation", this.Const.EntityType.Footman, i == 0 ? [] : ["perk.rotation"]);
			this.equip(guard, "scripts/items/weapons/arming_sword");
			if (i == 0) this.equip(guard, "scripts/items/shields/wooden_shield");
			guard.getBaseProperties().Initiative = 160;
			::NecroOrigin.applyTemporaryBonuses(mage, guard);
		}
	}

	function thresh()
	{
		foreach (i, y in [12, 18])
		{
			local tile = this.at(14, y);
			local fighter = this.player(tile, i == 0 ? "Flail" : "Chain");
			this.equip(fighter, i == 0 ? "scripts/items/weapons/two_handed_flail" : "scripts/items/weapons/legend_chain");
			fighter.getSkills().getSkillByID("actives.thresh").m.StunChance = 100;
			local first = this.target(tile.getNextTile(0), "Click first");
			first.setHitpoints(1);
			this.target(tile.getNextTile(1), i == 0 ? "Stun me" : "Daze me", 240);
			local immune = this.target(tile.getNextTile(2), "Immune", 240);
			if (i == 0) immune.getBaseProperties().IsImmuneToStun = true;
			else immune.getBaseProperties().IsImmuneToDaze = true;
			immune.getSkills().update();
		}

		local berserker = this.player(this.at(11, 15), "Berserker");
		// Exercise the real equipment callback without starting a campaign or
		// adding a second background to the scenario character.
		local bg = this.new("scripts/skills/backgrounds/legend_berserker_commander_background");
		bg.setContainer(berserker.getSkills());
		bg.onAddEquipment();
	}

	function say(_text)
	{
		::logInfo("[NecroTraining] " + _text);
		this.Tactical.EventLog.log(_text);
	}

	function loadout(_actor)
	{
		local items = _actor.getItems();
		local weapon = items.getItemAtSlot(this.Const.ItemSlot.Mainhand);
		local ammo = items.getItemAtSlot(this.Const.ItemSlot.Ammo);
		local text = weapon == null ? "empty hand" : weapon.getName();
		if (weapon != null && "isLoaded" in weapon) text += weapon.isLoaded() ? " (loaded)" : " (empty)";
		if (ammo != null) text += ", " + ammo.getAmmo() + " ammo";
		return text;
	}

	function nearestEnemy(_actor, _units)
	{
		local distance = 999;
		foreach (enemy in _units)
		{
			if (!enemy.isAlive() || !enemy.isPlacedOnMap() || _actor.isAlliedWith(enemy)) continue;
			distance = this.Math.min(distance, _actor.getTile().getDistanceTo(enemy.getTile()));
		}
		return distance == 999 ? "-" : distance.tostring();
	}

	function reportBinding(_gear)
	{
		foreach (bro in this.World.getPlayerRoster().getAll())
		{
			if (!bro.getFlags().has("PlayerZombie")) continue;
			local items = bro.getItems();
			local matched = 0;
			foreach (entry in _gear)
				if (::NecroOrigin.hasItem(items, entry.Item)) ++matched;
			this.say("Roster + " + bro.getName() + " - " + this.loadout(bro) + ". Original items "
				+ matched + "/" + _gear.len() + ", total " + items.getAllItems().len());
			local skills = bro.getSkills();
			local inherited = "";
			foreach (id in ["perk.mastery.sword", "perk.shield_expert", "perk.mastery.crossbow",
				"traits.necro_one_with_the_sword", "traits.necro_hardened_skin", "traits.necro_leading_the_horde", "racial.champion"])
				if (skills.hasSkill(id)) inherited += " " + skills.getSkillByID(id).getName();
			if (inherited.len() > 0) this.say("Retained -" + inherited);
			return;
		}
		this.say("ERROR - binding succeeded but no Risen was found in the roster.");
	}

	function onDrillRound(_round)
	{
		if (_round == 1 && this.m.OpeningRecords != null)
		{
			foreach (uid, record in this.m.OpeningRecords) ::NecroOrigin.CorpseData[uid] <- record;
			this.m.OpeningRecords = null;
		}
		// Reporting must not obstruct the turn sequence or change AI decisions.
		try
		{
			local key = this.m.NecroDrill;
			if (_round == 1)
			{
				if (key == "range" || key == "control")
				{
					local hasBrains = ::NecroOrigin.hasPerkConst(::NecroOrigin.findNecromancer(), "NecroSharingTheBrains");
					this.say("Sharing the Brains " + (hasBrains ? "ON" : "OFF") + ". End your turn to watch the AI.");
				}
				else if (key == "bind") this.say("Raise Dead (4 AP), then Permanent Resurrection (5 AP).");
				else if (key == "plain") this.say("No Sharing the Brains. Roster full. Raise the marksman.");
				else if (key == "soul") this.say("Soul Rip once. Full survives, Wounded turns.");
				else if (key == "spread") this.say("Wait for the kill. Cover the corpse to block the next rise.");
				else if (key == "rescue") this.say("Watch Shield and Rotation before the archers act.");
				else if (key == "flail") this.say("Use Thresh on Click first. The immune target should resist.");
			}
			if (_round > 5) return;
			local units = this.Tactical.Entities.getAllInstancesAsArray();
			foreach (actor in units)
			{
				if (!actor.isAlive() || !actor.isPlacedOnMap() || !actor.getFlags().has("NecroTemporaryThrall")) continue;
				local who = actor.isPlayerControlled() ? "ERROR player" : "AI";
				local info = this.loadout(actor);
				if (key == "range" || key == "control" || key == "rescue")
					info += ", distance " + this.nearestEnemy(actor, units);
				if (key == "banner")
				{
					local cohesion = actor.getSkills().hasSkill("effects.necro_unnatural_cohesion");
					info += cohesion ? ", cohesion ON" : ", cohesion OFF";
				}
				this.say("R" + _round + " " + who + " " + actor.getName() + " - " + info);
			}
		}
		catch (e) { ::logWarning("[NecroTraining] Round report: " + e); }
	}
});
