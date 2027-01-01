// Optional battle-only companion. Never mark the world as a necromancer campaign.
::NecroTraining <- {
	ID = "mod_necromancy_training",
	OriginalCheck = null,
	TrainingCheck = null,
	Drills = [
		{
			Key = "range", Name = "Necro 1A - Brains ON",
			Brief = "Sharing the Brains is active. End your turn and watch five AI thralls. Compare Last Bolt, Empty, Spare, Pinned and Regular. Weapons and ammo appear in the combat log."
		},
		{
			Key = "control", Name = "Necro 1B - Brains OFF",
			Brief = "Same firing line, same loadouts. This time the necromancer lacks Sharing the Brains. No bow shots, bolt shots or reloads. Watch the AI close in and compare with 1A."
		},
		{
			Key = "bind", Name = "Necro 2 - Raise and Bind",
			Brief = "Raise a corpse and bind it for 5 AP. North - swordmaster. East - marksman. South - stripped thug. West - champion assassin on high ground. Check the roster report."
		},
		{
			Key = "soul", Name = "Necro 3 - Soul Rip",
			Brief = "Cast Soul Rip on Full or Wounded. Full survives as an enemy. Wounded becomes an AI ally that cannot be bound. Restart to test the other target."
		},
		{
			Key = "spread", Name = "Necro 4 - Contagion",
			Brief = "Wait while your AI thrall kills the weakened enemy. Leave the corpse free or step onto it before the next round. Only a free corpse may rise. The marked body behind you is forbidden."
		},
		{
			Key = "banner", Name = "Necro 5 - The Standard",
			Brief = "Two risen standard bearers lead the horde. Compare the round-one log for Overlap, Five and Six. Only the first two should gain cohesion. Watch it change as the line advances."
		},
		{
			Key = "rescue", Name = "Necro 6 - Break Contact",
			Brief = "Two archers are pinned. The northern guard has a shield, the southern one remembers Rotation. Watch the AI try to free each archer, then check the weapons they use."
		},
		{
			Key = "plain", Name = "Necro 7 - Bare Bones",
			Brief = "Raise the marksman without Sharing the Brains. Compare his choices with the firing line. A full training roster blocks binding. The nearby weapon belongs to someone else."
		},
		{
			Key = "flail", Name = "Necro 8 - Thresh",
			Brief = "Use Thresh and Chain Thresh on the targets named Click first. Check the surviving victims and immune targets. Both skills have a 100% effect chance on hits in this drill. Check the berserker's starting gear."
		}
	],

	function current()
	{
		if (!("Tactical" in getroottable()) || ::Tactical == null || !("State" in ::Tactical) || ::Tactical.State == null)
			return null;
		local state = ::Tactical.State;
		if (!state.isScenarioMode()) return null;
		local scene = state.m.Scenario;
		return scene != null && "NecroDrill" in scene.m && scene.m.NecroDrill != null ? scene : null;
	}

	// Core functions are defined in the scripts phase, after mods_queue.
	// Install for the exercise only. No scene or actor is captured.
	function install()
	{
		if (this.TrainingCheck != null) return;
		local active = ::NecroOrigin.isOriginActive;
		this.OriginalCheck = active;
		this.TrainingCheck = function ()
		{
			return ::NecroTraining.current() != null || active();
		}
		::NecroOrigin.isOriginActive = this.TrainingCheck;
	}

	function uninstall()
	{
		if (::NecroOrigin.isOriginActive != this.TrainingCheck) return;
		::NecroOrigin.isOriginActive = this.OriginalCheck;
		this.OriginalCheck = null;
		this.TrainingCheck = null;
	}
};

::mods_registerMod(::NecroTraining.ID, 1, "Necromancy Origin - Training Battles");
::mods_queue(::NecroTraining.ID, "mod_msu, mod_hooks, mod_legends, mod_necromancy_origin", function ()
{
	::mods_hookExactClass("states/main_menu_state", function (o)
	{
		local query = o.scenario_menu_module_onQueryData;
		o.scenario_menu_module_onQueryData = function ()
		{
			local rows = clone query();
			local used = {};
			foreach (row in rows) used[row.id] <- true;
			this.m.NecroTrainingIDs <- {};
			local patch = ::mods_getRegisteredMod("mod_legends_berserker_fix");
			local hotfix = false;
			if (patch != null)
			{
				// Mod Hooks reports numbers, Modern Hooks also supports semantic versions.
				local version = "Version" in patch ? patch.Version : patch.getVersion();
				hotfix = version.tostring().tointeger() >= 5;
			}
			// IDs >= 100 start the world map. Leave Legends' own 0..42 alone.
			local id = 99;
			foreach (drill in ::NecroTraining.Drills)
			{
				if (drill.Key == "flail" && !hotfix) continue;
				while (id > 42 && id in used) --id;
				if (id <= 42) break;
				this.m.NecroTrainingIDs[id] <- drill.Key;
				rows.push({
					id = id, name = drill.Name,
					description = "[p=c][img]gfx/ui/events/event_05.png[/img][/p]\n[p=c]" + drill.Brief + "[/p]"
				});
				--id;
			}
			return rows;
		}

		local sibling = o.onSiblingAdded;
		o.onSiblingAdded = function (_stateName)
		{
			if (_stateName == "TacticalState" && "NecroTrainingIDs" in this.m && this.m.SelectedScenarioID in this.m.NecroTrainingIDs)
			{
				local state = this.RootState.get(_stateName);
				if (state != null)
				{
					local scene = this.new("scripts/scenarios/tactical/necro_training_scenario");
					scene.m.NecroDrill = this.m.NecroTrainingIDs[this.m.SelectedScenarioID];
					state.setScenario(scene);
					return;
				}
			}
			return sibling(_stateName);
		}
	});

	// Legends normally reads the campaign origin and settlement list here.
	::mods_hookExactClass("states/world/asset_manager", function (o)
	{
		local limit = o.getBrothersMax;
		o.getBrothersMax = function ()
		{
			local scene = ::NecroTraining.current();
			if (scene == null) return limit();
			if (scene.m.NecroDrill == "plain") return 1;
			return scene.m.NecroDrill == "flail" ? 3 : 2;
		}
	});
	// The binder already created the roster entry. Legends' onHired then
	// dereferences the world party, reserve and campaign origin unconditionally.
	::mods_hookExactClass("entity/tactical/player", function (o)
	{
		local hired = o.onHired;
		o.onHired = function ()
		{
			if (::NecroTraining.current() != null && this.getFlags().has("PlayerZombie")) return;
			return hired();
		}
	});
	::mods_hookExactClass("skills/backgrounds/necro_risen_background", function (o)
	{
		local added = o.onAdded;
		o.onAdded = function ()
		{
			if (::NecroTraining.current() != null) this.addBackgroundType(this.Const.BackgroundType.Scenario);
			return added();
		}
	});

	::mods_hookExactClass("skills/actives/necro_permanent_resurrection_skill", function (o)
	{
		local use = o.onUse;
		o.onUse = function (_user, _targetTile)
		{
			local scene = ::NecroTraining.current();
			if (scene == null) return use(_user, _targetTile);
			local gear = ::NecroOrigin.snapshotGear(_targetTile.getEntity().getItems());
			local result = use(_user, _targetTile);
			if (result)
			{
				try { scene.reportBinding(gear); }
				catch (e) { ::logWarning("[NecroTraining] Binding report: " + e); }
			}
			return result;
		}
	});

	::mods_hookExactClass("skills/actives/necro_soul_rip_skill", function (o)
	{
		local use = o.onUse;
		o.onUse = function (_user, _targetTile)
		{
			local result = use(_user, _targetTile);
			local scene = ::NecroTraining.current();
			if (scene != null && result)
			{
				try
				{
					local actor = _targetTile.getEntity();
					local side = actor.isAlliedWith(_user) ? "ally" : "enemy";
					scene.say("Caster " + _user.getHitpoints() + " HP. Target " + actor.getHitpoints() + " HP, " + side
						+ ", " + actor.getActionPointsMax() + " AP. Bindable " + ::NecroOrigin.isHumanThrall(actor));
					if (actor.getFlags().has("NecroSoulRipped"))
						scene.say("Bleeding " + actor.getSkills().hasSkill("effects.bleeding") + ", poison immunity "
							+ ::NecroOrigin.hasPerkConst(actor, "LegendPoisonImmunity") + ", sword mastery "
							+ actor.getSkills().hasSkill("perk.mastery.sword"));
				}
				catch (e) { ::logWarning("[NecroTraining] Soul Rip report: " + e); }
			}
			return result;
		}
	});

	::mods_hookExactClass("states/tactical_state", function (o)
	{
		local nextRound = o.turnsequencebar_onNextRound;
		o.turnsequencebar_onNextRound = function (_round)
		{
			local result = nextRound(_round);
			local scene = ::NecroTraining.current();
			if (scene != null) scene.onDrillRound(_round);
			return result;
		}

		local finish = o.onFinish;
		o.onFinish = function ()
		{
			if (::NecroTraining.current() != null)
			{
				::NecroOrigin.resetBattle();
				::NecroTraining.uninstall();
			}
			return finish();
		}
	});
});
