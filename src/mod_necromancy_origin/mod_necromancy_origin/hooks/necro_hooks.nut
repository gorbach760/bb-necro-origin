// ---------------------------------------------------------------------------
// Gear staging: in the REAL 1.5.2.3 death flow (what Legends keeps), human
// onDeath asks item_container.getDroppableLoot() for the loot list and
// drops it long BEFORE the actor-level onDeath ever fires - by then the
// container holds armor only, so the death hook would miss the kit.
// Snapshot happens here: script paths, slot roles AND the original item
// instances - so the raise can hand back what still lies on the field, tell
// when your side pocketed a piece, and reforge what the loot filter ate.
// The loot list itself passes through untouched, exactly vanilla's.
// ---------------------------------------------------------------------------
::mods_hookExactClass("items/item_container", function ( o )
{
	local dropAll = o.dropAll;
	o.dropAll = function ( _tile, _killer, _flip = false )
	{
		// 3.3.50: gear staging is origin business only (master's standing
		// order - outside the origin the mod is a silent passenger)
		if (::NecroOrigin.isOriginActive())
		{
			try
			{
				local actor = (this.m.Actor != null && !this.m.Actor.isNull()) ? this.m.Actor.get() : null;
				if (actor != null) ::NecroOrigin.stageDeathGear(actor);
			}
			catch (e) { ::logWarning("[NecroOrigin] dropAll gear staging error: " + e); }
		}
		return dropAll(_tile, _killer, _flip);
	}

	if ("getDroppableLoot" in o)
	{
		local getDroppableLoot = o.getDroppableLoot;
		o.getDroppableLoot = function ( _killer )
		{
			if (::NecroOrigin.isOriginActive())
			{
				try
				{
					local actor = (this.m.Actor != null && !this.m.Actor.isNull()) ? this.m.Actor.get() : null;
					if (actor != null) ::NecroOrigin.stageDeathGear(actor);
				}
				catch (e) { ::logWarning("[NecroOrigin] droppable loot staging error: " + e); }
			}
			return getDroppableLoot(_killer);
		}
	}
	else
	{
		::logWarning("[NecroOrigin] item_container.getDroppableLoot not found - pre-drop gear staging limited to dropAll path");
	}

	// 3.3.24: the banner's voice is tied to two hands holding it, so every
	// equipment change re-evaluates the auras immediately (a bearer swapping
	// to a sidearm or bagging the cloth silences the horde the same breath,
	// without waiting for the next movement or turn). The sweep cheap-outs
	// instantly when no banner story is on the field, and early-returns to
	// nothing when the world map has no tactical state at all
	local equip = o.equip;
	o.equip = function ( _item )
	{
		local r = equip(_item);
		if (::NecroOrigin.isOriginActive())
		{
			try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
		}
		return r;
	}
	local unequip = o.unequip;
	o.unequip = function ( _item )
	{
		local r = unequip(_item);
		if (::NecroOrigin.isOriginActive())
		{
			try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
		}
		return r;
	}
});

// ---------------------------------------------------------------------------
// Cache the identity of every dying actor so a permanent resurrection can
// rebuild it exactly: the template stats of its type, the equipment it died
// in, the perks it knew, its champion status and its name.
// Enemies have NO character_background - the real identity of an enemy is
// ::Const.Strings.EntityName[m.Type] ("Elite Footman", "Hedge Knight", ...).
// Same hook style Legends itself uses for actor-wide behaviour
// (mod_legends/hooks/entity/tactical/actor.nut).
// ---------------------------------------------------------------------------
::mods_hookExactClass("entity/tactical/actor", function ( o )
{
	local onDeath = o.onDeath;
	o.onDeath = function ( _killer, _skill, _tile, _fatalityType )
	{
		// 3.3.50: outside the Necromancy origin the mod is a silent
		// passenger - no death records, no gear staging, nothing
		// (master's standing order: stock necromancers and other
		// origins are never touched by our mechanics)
		if (!::NecroOrigin.isOriginActive())
		{
			onDeath(_killer, _skill, _tile, _fatalityType);
			return;
		}

		local title = "";
		local entityType = -1;
		local isChampion = false;
		local actorName = "";
		local championTitle = "";
		local perks = [];

		try
		{
			try { entityType = this.getType(); } catch (e) {}
			if (entityType == null || entityType < 0)
			{
				if (("Type" in this.m) && this.m.Type != null) entityType = this.m.Type;
			}
			if (entityType == null) entityType = -1;

			title = ::NecroOrigin.getTypeTitle(entityType);
			if (title == "" && this.getBackground != null && this.getBackground() != null)
				title = this.getBackground().getName();
			if (title == "") title = ::NecroOrigin.stripArticle(this.getName());

			try { actorName = this.getNameOnly(); } catch (e) {}
			try { isChampion = this.getSkills().hasSkill("racial.champion"); } catch (e) {}
			try { championTitle = this.getTitle(); } catch (e) {}
			if (championTitle == null) championTitle = "";

			foreach (s in this.getSkills().m.Skills)
			{
				if (s != null && (s.getType() & ::Const.SkillType.Perk)) perks.push(s.getID());
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] onDeath identity capture error: " + e); }

		// Appearance of the living unit: hair/beard styles, the EXACT surcoat
		// brush it wears (banner surcoat_XX or decorative bust_body_noble_XX)
		// and the banner number - so the risen brother looks like it did in
		// life. Captured before the fatality, so no bloodied variants.
		local appearance = {};
		try
		{
			foreach (s in ["head", "hair", "beard", "beard_top"])
			{
				if (this.hasSprite(s) && this.getSprite(s).HasBrush)
					appearance[s] <- this.getSprite(s).getBrush().Name;
			}
			if (this.hasSprite("surcoat") && this.getSprite("surcoat").HasBrush)
				appearance.SurcoatBrush <- this.getSprite("surcoat").getBrush().Name;
			if ("Surcoat" in this.m && this.m.Surcoat != null && this.m.Surcoat != 0)
				appearance.Surcoat <- this.m.Surcoat;
		}
		catch (e) { ::logWarning("[NecroOrigin] onDeath appearance capture error: " + e); }

		// Snapshot the living base attributes
		local attributes = {};
		try
		{
			local b = this.getBaseProperties();
			foreach (key in ::NecroOrigin.AttributeKeys)
			{
				if (key in b) attributes[key] <- b[key];
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] onDeath attribute capture error: " + e); }

		// Snapshot the equipment while the actor is still intact: prefer the
		// pre-drop staging (weapons are already on the ground by now, staged
		// by the dropAll hook above); fall back to whatever the container
		// still holds for creatures that never drop their kit.
		// NOTE: vanilla's item.drop() filter DESTROYS any NPC weapon with less
		// than 12 durability (and randomly deletes 10% of the rest) instead of
		// dropping it - the slot snapshot lets a raise reforge what the
		// battle ate.
		local gear = [];
		local slots = {};
		local instances = [];
		local ammoScripts = [];
		try
		{
			local uid = this.getID() + "";
			if (uid in ::NecroOrigin.StagedGear)
			{
				local staged = ::NecroOrigin.StagedGear[uid];
				::NecroOrigin.StagedGear.rawdelete(uid);
				gear = staged.Gear;
				slots = staged.Slots;
				if (("Instances" in staged) && staged.Instances != null) instances = staged.Instances;
				if (("AmmoScripts" in staged) && staged.AmmoScripts != null) ammoScripts = staged.AmmoScripts;
			}
			else if (this.getItems() != null)
			{
				local items = this.getItems();

				local pathOf = function ( _item )
				{
					if (_item == null) return null;
					local p = ::IO.scriptFilenameByHash(_item.ClassNameHash);
					return (p != null && p != "") ? p : null;
				};

				foreach (item in items.getAllItems())
				{
					local p = pathOf(item);
					if (p == null) continue;
					gear.push(p);

					// original instances of weapons/shields/quivers -
					// the same three-fates bookkeeping as stageDeathGear
					if (item.isItemType(::Const.Items.ItemType.Weapon)
						|| item.isItemType(::Const.Items.ItemType.Shield)
						|| item.isItemType(::Const.Items.ItemType.Ammo))
					{
						local entry = {};
						entry.Path <- p;
						entry.Item <- item;
						// the paint it bore in life (Faction + Variant) -
						// so a reforged shield keeps its house colours
						try
						{
							if (("Variant" in item.m) && item.m.Variant != null) entry.Variant <- item.m.Variant;
							if (("Faction" in item.m) && item.m.Faction != null) entry.Faction <- item.m.Faction;
						}
						catch (e) {}
						instances.push(entry);
						if (item.isItemType(::Const.Items.ItemType.Ammo)) ammoScripts.push(p);
					}
				}

				local p = pathOf(items.getItemAtSlot(::Const.ItemSlot.Mainhand));
				if (p != null) slots.Mainhand <- p;
				local offhandItem = items.getItemAtSlot(::Const.ItemSlot.Offhand);
				p = pathOf(offhandItem);
				if (p != null)
				{
					slots.Offhand <- p;
					if (offhandItem != null && offhandItem.isItemType(::Const.Items.ItemType.Shield))
						slots.OffhandShield <- p;
				}
				p = pathOf(items.getItemAtSlot(::Const.ItemSlot.Ammo));
				if (p != null) slots.Ammo <- p;

				// A shooter in life? Real bows/crossbows are what counts -
				// a hand full of throwing axes never did.
				foreach (item in items.getAllItems())
				{
					if (!::NecroOrigin.isTrueRangedWeapon(item)) continue;
					local rp = pathOf(item);
					if (rp == null) continue;
					slots.Ranged <- rp;
					break;
				}
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] onDeath gear capture error: " + e); }

		onDeath(_killer, _skill, _tile, _fatalityType);

		// Contagious Strikes, queue half: an enemy slain by one of our
		// temporary thralls is marked to rise as a temporary thrall itself
		// at the start of the next round (processed on the round change).
		try
		{
			if (_tile != null && _killer != null && _killer.getFlags().has("NecroTemporaryThrall"))
			{
				local necro = ::NecroOrigin.findNecromancer();
				if (necro != null && ::NecroOrigin.hasPerkConst(necro, "NecroContagiousStrikes"))
				{
					::NecroOrigin.ContagionPending.push({ X = _tile.Coords.X, Y = _tile.Coords.Y });
					::logInfo("[NecroOrigin] contagion pending at " + _tile.Coords.X + "," + _tile.Coords.Y);
				}
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] contagion check: " + e); }

		// -------------------------------------------------------------------
		// A risen thrall that falls again is STILL the man he used to be
		// (3.3.46, master's bug report): the tactical entity the horde
		// fielded was a zombie, so the fresh capture above stored zombie
		// identity - Type came out as ZombieYeoman (the vanilla
		// zombie_player quirk), living attributes reverted to a zombie's,
		// the life-perk pool mutated, the champion's light guttered, and
		// Permanent Resurrection then refused the "generic zombie". The
		// thrall carries its first life's identity in flags - restore it,
		// and inherit the ORIGINAL death memory wherever the old record
		// is still cached. Gear/slots stay fresh on purpose: what the
		// husk wore at its final fall is what it wears.
		// -------------------------------------------------------------------
		try
		{
			local fl = this.getFlags();
			local wasRisen = fl.has("NecroSourceType");
			if (wasRisen)
			{
				entityType = fl.getAsInt("NecroSourceType");
				local restoredTitle = ::NecroOrigin.getTypeTitle(entityType);
				if (restoredTitle != "") title = restoredTitle;
			}
			if (fl.has("NecroSourceChampion")) isChampion = true;

			local oldUid = null;
			try { if (fl.has("NecroCorpseUID")) oldUid = fl.get("NecroCorpseUID"); } catch (e) {}
			if (oldUid != null && (oldUid in ::NecroOrigin.CorpseData))
			{
				local old = ::NecroOrigin.CorpseData[oldUid];
				if (("Title" in old) && old.Title != null && old.Title != "") title = old.Title;
				if (("Type" in old) && old.Type != null && old.Type >= 0) entityType = old.Type;
				if (("IsChampion" in old) && old.IsChampion) isChampion = true;
				if (("ChampionTitle" in old) && old.ChampionTitle != null && old.ChampionTitle != "") championTitle = old.ChampionTitle;
				if (("Name" in old) && old.Name != null && old.Name != "") actorName = old.Name;
				if (("Perks" in old) && old.Perks != null && old.Perks.len() > 0) perks = clone old.Perks;
				if (("Attributes" in old) && old.Attributes != null && old.Attributes.len() > 0) attributes = clone old.Attributes;
				if (("Appearance" in old) && old.Appearance != null && old.Appearance.len() > 0) appearance = clone old.Appearance;
			}
			if (wasRisen)
				::logInfo("[NecroOrigin] thrall fell again: identity restored, type=" + entityType + " title=" + title);
		}
		catch (e) { ::logWarning("[NecroOrigin] thrall identity restore: " + e); }

		try
		{
			if (_tile != null)
			{
				local uid = this.getID() + "";
				::NecroOrigin.CorpseData[uid] <- {
					Title = title,
					Type = entityType,
					IsChampion = isChampion,
					Name = actorName,
					ChampionTitle = championTitle,
					Perks = perks,
					Gear = gear,
					Slots = slots,
					Instances = instances,
					AmmoScripts = ammoScripts,
					Attributes = attributes,
					Appearance = appearance
				};
				// Tile key as well: survives the corpse table being replaced.
				::NecroOrigin.CorpseData["T" + _tile.Coords.X + "_" + _tile.Coords.Y] <- ::NecroOrigin.CorpseData[uid];

				if (_tile.Properties.has("Corpse"))
				{
					local corpse = _tile.Properties.get("Corpse");
					try
					{
						corpse.NecroUID <- uid;
						corpse.NecroPerks <- perks;
					}
					catch (e)
					{
						corpse.NecroUID = uid;
						corpse.NecroPerks = perks;
					}
				}

				::logInfo("[NecroOrigin] corpse cached: " + title + " type=" + entityType + " gear=" + gear.len() + " perks=" + perks.len());
			}
			else
			{
				::logWarning("[NecroOrigin] onDeath without tile - corpse not cached");
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] onDeath cache error: " + e); }

		// a fallen banner stops singing - re-evaluate the horde auras
		try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
	}

	// Anyone crossing the field can step in or out of a banner's reach -
	// re-evaluate the horde auras on every finished step (cheap pass,
	// re-entrancy is barred inside).
	local onMovementFinish = o.onMovementFinish;
	o.onMovementFinish = function ( _tile )
	{
		onMovementFinish(_tile);
		if (::NecroOrigin.isOriginActive())
		{
			try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
		}
	}
});

// Self-heal for campaigns started on 3.1.x where the starter still has
// Legends' own necromancer background (its "Conduct Seance" visibly stuck
// in the top tier). Without this, that save would need a fresh campaign to
// benefit - here the séance is stripped one final time when the tree is
// (re)built on save/load. New campaigns use our own
// necro_misunderstood_necromancer_background class that never contains the
// séance, so for them this hook is a no-op. Function-existence guard on
// "buildPerkTree" is mandatory: hookExactClass wraps at class load, when
// the Legends patch adding that member may not have run yet - the 3.1.8
// unguarded version threw exactly there and got the whole hook skipped.
::mods_hookExactClass("skills/backgrounds/legend_necromancer_background", function ( o )
{
	if (!("buildPerkTree" in o)) return;
	local buildPerkTree = o.buildPerkTree;
	o.buildPerkTree = function ()
	{
		local ret = buildPerkTree();
		try
		{
			if (this.getContainer() == null) return ret;
			local actor = this.getContainer().getActor();
			if (actor == null) return ret;
			if (!actor.getFlags().has("IsNecromancerOrigin")) return ret;
			if (!("Perk" in ::Legends)) return ret;
			if (("LegendRaiseUndead" in ::Legends.Perk) && ::Legends.Perk.LegendRaiseUndead != null && this.m.PerkTreeMap != null)
			{
				if (this.hasPerk(::Legends.Perk.LegendRaiseUndead))
				{
					this.removePerk(::Legends.Perk.LegendRaiseUndead);
					::logInfo("[NecroOrigin] seance stripped from a pre-3.1.9 origin necromancer");
				}
			}
			// old saves may also carry the origin perks in wrong tiers
			::NecroOrigin.repairOriginPerkRows(this);
		}
		catch (e) {}
		return ret;
	}
});

// The tax collectors of the origin: asset_manager does not serialise
// HiringCostMult/DailyWageMult, so re-apply them whenever the world map
// comes up. applyEconomicModifiers checks the campaign flag itself and
// restores 1.0/1.0 if another campaign is running, so other scenarios are
// never affected even in the same session.
::mods_hookExactClass("states/world_state", function ( o )
{
	if (!("onShow" in o)) return;
	local onShow = o.onShow;
	o.onShow = function ()
	{
		onShow();
		if ("NecroOrigin" in getroottable())
		{
			::NecroOrigin.applyEconomicModifiers();
			// 3.3.24: figures baked before the onUnequip fix kept wearing
			// the banner on the doll with the cloth in the stash - sweep
			// once per world-screen show (3.3.50: origin campaign only)
			if (::NecroOrigin.isOriginActive())
			{
				try { ::NecroOrigin.repairBearerSprites(); } catch (e) {}
			}
		}
	}
});

// Reset per-battle state, plus process Contagious Strikes rises on the
// round change (turnsequencebar_onNextRound is where the game itself
// announces "Next round issued" - hooked here so the risen crawl up
// exactly as the new round begins).
::mods_hookExactClass("states/tactical_state", function ( o )
{
	local onBattleEnded = o.onBattleEnded;
	o.onBattleEnded = function ()
	{
		::NecroOrigin.PermUsedThisCombat = {};
		::NecroOrigin.SoulRipUsedThisCombat = {};
		::NecroOrigin.CorpseData = {};
		::NecroOrigin.StagedGear = {};
		::NecroOrigin.ContagionPending = [];
		::NecroOrigin.BattleStartWeapons = {};
		onBattleEnded();
	}

	local turnsequencebar_onNextRound = o.turnsequencebar_onNextRound;
	o.turnsequencebar_onNextRound = function ( _round )
	{
		if (!::NecroOrigin.isOriginActive())
		{
			turnsequencebar_onNextRound(_round);
			return;
		}
		if (_round == 1)
		{
			// once-per-battle gates re-arm with every NEW battle, not only
			// when one cleanly ENDS (3.3.45, master's bug report): loading
			// a save made BEFORE the fight never runs onBattleEnded, so
			// the old flags leaked into the fresh battle and the master
			// was told "Already used this battle" on the very first cast
			::NecroOrigin.PermUsedThisCombat = {};
			::NecroOrigin.SoulRipUsedThisCombat = {};
			// the battlefield memory wakes with the battle - but only for an
			// awakened master: no Sharing the Brains, no memory (dumb thralls
			// fight bare-handed like any vanilla zombie, so there is nothing
			// to remember for them)
			try
			{
				local necro = ::NecroOrigin.findNecromancer();
				if (necro != null && ::NecroOrigin.hasPerkConst(necro, "NecroSharingTheBrains"))
					::NecroOrigin.snapshotLivingWeapons();
			}
			catch (e) { ::logWarning("[NecroOrigin] weapon snapshot: " + e); }
		}
		turnsequencebar_onNextRound(_round);
		try { ::NecroOrigin.processContagionRound(); } catch (e) { ::logWarning("[NecroOrigin] processContagionRound: " + e); }
		try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
	}
});

// NOTE: temporary thralls are resurrected tactical entities that never enter
// the roster, so they disappear on their own when the battle ends.

// ---------------------------------------------------------------------------
// A dead Soul-Ripped husk must LIE like a zombie, not like a man (3.3.44,
// master's review): human.onDeath already paints the corpse with the head
// sprite's own green tint and saturation (decal.Color/Saturation carry
// over), so the skin is right - what is missing is the rot on the face.
// This adds the very decal a vanilla zombie's corpse gets (zombie.nut
// onDeath: zombify_0<InjuryType>_dead at Scale 0.9, brightness 0.75).
// ---------------------------------------------------------------------------
::mods_hookExactClass("entity/tactical/human", function ( o )
{
	local onDeath = o.onDeath;
	o.onDeath = function ( _killer, _skill, _tile, _fatalityType )
	{
		onDeath(_killer, _skill, _tile, _fatalityType);
		if (_tile == null) return;
		if (!::NecroOrigin.isOriginActive()) return;
		local isSoulRipped = false;
		try { isSoulRipped = this.getFlags().has("NecroSoulRipped"); } catch (e) {}
		if (!isSoulRipped) return;
		// the rip already tore the soul out once - nothing left in the
		// shell for a second call to answer (3.3.46, master's order). Mark
		// the corpse so our Raise Dead (and only ours) refuses it, no
		// matter how the husk met its end.
		try
		{
			if (_tile.Properties.has("Corpse"))
			{
				local corpse = _tile.Properties.get("Corpse");
				if (corpse != null)
				{
					try { corpse.NecroNoRaise <- true; }
					catch (e) { corpse.NecroNoRaise = true; }
				}
			}
		}
		catch (e) {}
		// no rot where no head lies (decapitation flings it away as a
		// single composite decal) or where the gear hides the face -
		// exactly the vanilla zombie's own guards (zombie.nut onDeath)
		if (_fatalityType == this.Const.FatalityType.Decapitated) return;
		local appearance = null;
		try { appearance = this.getItems().getAppearance(); } catch (e) {}
		if (appearance != null && ("HideCorpseHead" in appearance) && appearance.HideCorpseHead) return;
		try
		{
			local injuryType = 4;
			try { injuryType = this.m.InjuryType; } catch (e) {}
			// 3.3.45 - the rot must LIE with the corpse, not stand with
			// the living man: human.onDeath rolled the corpse's flip at
			// random (m.IsCorpseFlipped) and laid every corpse decal with
			// it, exactly like zombie.nut does. The old code mirrored the
			// STANDING sprite's facing instead, so half of the husks had
			// their rot floating mirrored off the face ("голова не та").
			local flip = false;
			try { flip = this.m.IsCorpseFlipped; } catch (e) {}
			local decal = _tile.spawnDetail("zombify_0" + injuryType + "_dead", this.Const.Tactical.DetailFlag.Corpse, flip, false, this.Const.Combat.HumanCorpseOffset);
			decal.Scale = 0.9;
			decal.setBrightness(0.75);
			::logInfo("[NecroOrigin] soul-ripped corpse rot: type=" + injuryType + " flip=" + flip + " corpseflip=" + this.m.IsCorpseFlipped);
		}
		catch (e) { ::logWarning("[NecroOrigin] soul-ripped corpse rot: " + e); }
	}
});

// ---------------------------------------------------------------------------
// Thrall AI, bite etiquette: our temporary thralls carry whatever weapons
// they died with, but the zombie AI's ai_attack_default happily picks
// Zombie Bite over them (Legends even pumps the bite to a fixed 15-35
// damage + head bonus when a weapon is held, so it scores well against the
// weighted-random pick in behavior.selectSkill). Since 3.3.0 this is the
// business of the tier-7 perk Sharing the Brains: applySharingTheBrains
// marks thralls with NecroSharedBrains, and for those the bite is unusable
// while a weapon sits in the main hand. The gate is dynamic, so it also
// covers weapons picked up mid-battle and hands the bite back if the
// weapon is shattered. Permanent risen lack the flags and keep the bite.
// ---------------------------------------------------------------------------
::mods_hookExactClass("skills/actives/zombie_bite", function ( o )
{
	local isUsable = o.isUsable;
	o.isUsable = function ()
	{
		try
		{
			if (::NecroOrigin.isOriginActive())
			{
				local actor = this.getContainer() != null ? this.getContainer().getActor() : null;
				if (actor != null && actor.getFlags().has("NecroTemporaryThrall") && actor.getFlags().has("NecroSharedBrains"))
				{
					local mainhand = actor.getItems().getItemAtSlot(::Const.ItemSlot.Mainhand);
					if (mainhand != null && mainhand.isItemType(::Const.Items.ItemType.Weapon))
						return false;
				}
			}
		}
		catch (e) {}
		return isUsable();
	}

	// Contagion discipline: Legends NATIVELY revives a humanoid victim of a
	// player-side zombie's killing bite as an allied plain wiederganger on
	// the next round (its own zombie_bite.onTargetKilled - the biter must
	// be player-kind, so it is the risen BROTHERS whose bites spawn them,
	// not the mindless thralls). Those natives rise flagless: none of the
	// origin's perk bonuses, and Permanent Resurrection cannot bind them.
	// In this origin resurrection-on-kill is business of OUR tier-7 perk
	// Contagious Strikes and its own gated queue - nothing else. Suppress
	// the native revive for every zombie of the origin (outside the
	// origin, Legends zombie brothers keep their native gift untouched).
	if (("onTargetKilled" in o))
	{
		local onTargetKilled = o.onTargetKilled;
		o.onTargetKilled = function ( _targetEntity, _skill )
		{
			try
			{
				if (::NecroOrigin.isOriginActive())
				{
					local actor = this.getContainer() != null ? this.getContainer().getActor() : null;
					if (actor != null && (actor.getFlags().has("NecroTemporaryThrall") || actor.getFlags().has("PlayerZombie")))
						return;
				}
			}
			catch (e) {}
			onTargetKilled(_targetEntity, _skill);
		}
	}
});

// ---------------------------------------------------------------------------
// Contagion discipline 2.0: the bite was NOT the real engine. Every human
// corpse is remembered as scripts/entity/tactical/enemies/zombie_player
// (human.nut generateCorpse), so every thrall we raise IS a vanilla zombie
// CLASS entity - and vanilla zombie.nut.onActorKilled revives ANY
// human/player victim of a zombie's killing blow on the killer's faction
// 2-3 rounds later. No _skill check at all in there: a sword shove counts
// exactly like a bite, which is why enemies kept clawing back up with
// Contagious Strikes unpicked even after 3.3.13 had gagged the bite
// (reported 3.3.13: "killed with weapons, not bites, and they still rose").
// In this origin ALL resurrection-on-kill is business of OUR tier-7 perk
// Contagious Strikes and its own gated, bonus-carrying queue (one round
// later, flagged, bindable). Suppress the native zombie-class revive for
// our thralls unconditionally; untouched for genuine vanilla zombies.
// ---------------------------------------------------------------------------
::mods_hookExactClass("entity/tactical/enemies/zombie", function ( o )
{
	local onActorKilled = o.onActorKilled;
	o.onActorKilled = function ( _actor, _tile, _skill )
	{
		try
		{
			if (::NecroOrigin.isOriginActive()
				&& (this.getFlags().has("NecroTemporaryThrall") || this.getFlags().has("PlayerZombie")))
			{
				::logInfo("[NecroOrigin] native zombie revive suppressed (thrall kill - rising is Contagious Strikes business)");
				return;
			}
		}
		catch (e) {}
		onActorKilled(_actor, _tile, _skill);
	}
});

// ---------------------------------------------------------------------------
// Thrall AI, dumb hands: a temporary thrall can be handed its old bow thanks
// to the battle-start weapon memory (default, no perk needed), but AIMING it
// is Sharing the Brains business. A thrall whose master lacks the tier-7
// perk finds the trigger incomprehensible - Shoot Bolt / Quick Shot / Aimed
// Shot stay greyed out and even Reload is beyond it, so the zombie simply
// shambles into melee and gnaws like any other wiederganger. The gate only
// ever touches OUR temporary thralls (flags); permanent risen, NPCs and
// players are never affected.
// ---------------------------------------------------------------------------
foreach (necroGateScript in [
	"skills/actives/shoot_bolt",
	"skills/actives/quick_shot",
	"skills/actives/aimed_shot",
	"skills/actives/reload_bolt"
])
{
	::mods_hookExactClass(necroGateScript, function ( o )
	{
		local isUsable = o.isUsable;
		o.isUsable = function ()
		{
			try
			{
				if (::NecroOrigin.isOriginActive())
				{
					local actor = this.getContainer() != null ? this.getContainer().getActor() : null;
					if (actor != null && actor.getFlags().has("NecroTemporaryThrall") && !actor.getFlags().has("NecroSharedBrains"))
						return false;
				}
			}
			catch (e) {}
			return isUsable();
		}
	});
}

// ---------------------------------------------------------------------------
// Knock Back realism: a target that CANNOT be shoved is not a target at all.
// Vanilla's onVerifyTarget only checked IsRooted and happily let the AI (our
// shield thralls, but vanilla shield-bashers too) swing noise-only bashes
// into immovable marks forever - Stalwart, Legends' Immovable Object and
// friends grant IsImmuneToKnockBackAndGrab, and a mark with no free tile
// behind it cannot be shoved either. Both cases now verify false, so nobody
// wastes a turn (or an evening) trying.
// ---------------------------------------------------------------------------
::mods_hookExactClass("skills/actives/knock_back", function ( o )
{
	if (!("onVerifyTarget" in o)) return;
	local onVerifyTarget = o.onVerifyTarget;
	o.onVerifyTarget = function ( _originTile, _targetTile )
	{
		if (!onVerifyTarget(_originTile, _targetTile)) return false;
		if (!::NecroOrigin.isOriginActive()) return true; // 3.3.50: vanilla targeting outside the origin
		local target = _targetTile != null ? _targetTile.getEntity() : null;
		if (target == null) return false;
		try
		{
			if (target.getCurrentProperties().IsImmuneToKnockBackAndGrab) return false;
			if (target.getCurrentProperties().IsRooted) return false;
		}
		catch (e) {}
		try
		{
			if (("findTileToKnockBackTo" in this) && this.findTileToKnockBackTo(_originTile, _targetTile) == null) return false;
		}
		catch (e) {}
		return true;
	}
});

// ---------------------------------------------------------------------------
// The banner's identity papers (3.3.22). Vanilla creates every faction
// banner with a placeholder name, an empty description and NO inventory
// icon - fine for an NPC item nobody was ever meant to inspect, but our
// risen standard bearers can join the roster through Permanent
// Resurrection, and item serialization saves neither Name nor Icon: after
// every load the cloth would revert to a nameless blank. Vanilla calls
// updateVariant on every deserialize (and setVariant), so dressing the
// banner there makes the makeover permanent. The ambition's own Battle
// Standard (tools/player_banner) is a different script - never touched.
// ---------------------------------------------------------------------------
::mods_hookExactClass("items/tools/faction_banner", function ( o )
{
	local create = o.create;
	o.create = function ()
	{
		create();
		if ("NecroOrigin" in getroottable() && ::NecroOrigin.isOriginActive())
		{
			local id = "";
			try { id = this.m.ID; } catch (e) { id = ""; }
			if (id == "weapon.faction_banner")
			{
				try { ::NecroOrigin.dressNobleStandard(this); } catch (e) {}
			}
		}
	}

	// 3.3.23: the leaf class does NOT define updateVariant itself - it sits
	// two ancestors up as an empty stub (item.nut), so reading the raw
	// index off the hook table throws "index does not exist". Assign a
	// method of our own instead of chaining; the base is an empty
	// function, nothing is lost.
	o.updateVariant <- function ()
	{
		if ("NecroOrigin" in getroottable() && ::NecroOrigin.isOriginActive())
		{
			// never dress somebody else's cloth: coexisting mods (NgGH)
			// repurpose this class for the player's own standard under a
			// different ID - that one wears THEIR name and THEIR icons
			local id = "";
			try { id = this.m.ID; } catch (e) { id = ""; }
			if (id == "weapon.faction_banner")
			{
				try { ::NecroOrigin.dressNobleStandard(this); } catch (e) {}
			}
		}
	}

	// 3.3.24: the vanilla leaf defines updateAppearance (which PAINTS the
	// "background"/"shaft" sprites on equip) but never defines onUnequip -
	// so the cloth stayed on the doll even after the banner was bagged,
	// stashed or handed away (visible in the roster: the risen Standard
	// Bearer marched under a banner that wasn't in his hands). Vanilla
	// never noticed because no human player character can own this item
	// outside our mod. The ambition's Battle Standard (tools/player_banner)
	// resets those sprites by hand in its own onUnequip - same manners
	// here. Assigned, NOT chained: the leaf lacks the index entirely (same
	// trap as updateVariant above), so the base weapon.onUnequip is invoked
	// explicitly instead.
	o.onUnequip <- function ()
	{
		local id = "";
		try { id = this.m.ID; } catch (e) { id = ""; }
		if (id == "weapon.faction_banner" && "NecroOrigin" in getroottable() && ::NecroOrigin.isOriginActive())
		{
			local actor = null;
			try { actor = this.getContainer().getActor(); } catch (e) { actor = null; }
			if (actor != null)
			{
				try { ::NecroOrigin.stripBannerSprites(actor); } catch (e) {}
			}
		}
		this.weapon.onUnequip();
	}
});
