// ---------------------------------------------------------------------------
// Legends 19.4.17 - community bugfixes, nothing more.
//
// FIX 1 - Legend Berserker origin (startNewCampaign crash):
//   legend_berserker_commander_background.onAddEquipment() carries two trip
//   wires left over from an old codebase:
//     a) the weapon pool array is declared WITHOUT `local` ->
//        the index 'weapons' does not exist (line ~310)
//     b) this.m.Items is a relic of OLD Legends versions (vanilla
//        character_background has no such member) ->
//        the index 'Items' does not exist
//
// FIX 2 - Thresh (tactical crash on kill):
//   mod_legends/hooks/skills/actives/thresh.nut:79 logs the applied
//   Daze/Stun with the entity on the CLICKED tile (_targetTile), not the
//   entity actually hit on the iterated tile. When the clicked target died
//   to that very swing, its tile is empty ->
//        the index 'isPlayerControlled' does not exist
//        (getColorizedEntityName called with null entity)
//   and even without a death, the log credited the wrong victim.
//   Fixed below: log the iterated tile's entity, null-guarded, else verbatim.
//
// FIX 3 - enemy Raise Undead leaving the risen undead naked (tactical):
//   When a corpse is raised (stock raise_undead, any side's necromancer),
//   actor.onResurrected() moves the corpse's kept gear onto the fresh undead
//   via item_container.transferTo(). If a piece sits in the corpse container
//   with a stale slot claim (gear the NPC-vs-NPC loot filter left on the
//   body: no player killer, no drop pass), the vanilla unequip() inside
//   transferTo() silently fails to clear it and the following equip()
//   refuses with
//        "Attempted to equip item X, but it is already placed somewhere else"
//   -> the risen undead stands up naked.
//   transferTo() below is vanilla VERBATIM plus one repair: when the piece
//   still claims a slot after the vanilla removal attempt, the stale claim
//   is force-cleared (item.removeFromContainer()) and the move proceeds.
//   Soothing is logged once per repaired piece so reports stay diagnosable.
// ---------------------------------------------------------------------------
::mods_registerMod("mod_legends_berserker_fix", 4, "Legends Hotfixes (Berserker + Thresh + Raise Undead gear, 19.4.17)");

::mods_queue(null, "mod_legends", function ()
{
	::mods_hookExactClass("skills/backgrounds/legend_berserker_commander_background", function ( o )
	{
		o.onAddEquipment = function ()
		{
			local talents = this.getContainer().getActor().getTalents();
			talents.resize(this.Const.Attributes.COUNT, 0);
			talents[this.Const.Attributes.MeleeSkill] = 3;
			talents[this.Const.Attributes.Hitpoints] = 3;
			this.getContainer().getActor().fillTalentValues(2, true);
			local items = this.getContainer().getActor().getItems();
			items.equip(this.Const.World.Common.pickArmor([
				[
					1,
					::Legends.Armor.Standard.werewolf_hide_armor
				]
			]));

			local weapons = [ // <- FIX 1a: the single missing keyword
				"weapons/barbarians/crude_axe",
				"weapons/barbarians/blunt_cleaver",
				"weapons/barbarians/antler_cleaver",
				"weapons/barbarians/claw_club",
				"weapons/barbarians/axehammer",
				"weapons/woodcutters_axe",
				"weapons/hatchet"
			];

			// FIX 1b: `items` (the actor's item container) for the long-gone
			// this.m.Items of ancient Legends builds
			items.equip(this.new("scripts/items/" + weapons[this.Math.rand(0, weapons.len() - 1)]));
			items.equip(this.new("scripts/items/accessory/gloves/legend_hand_wraps_item"));
			items.addToBag(this.new("scripts/items/weapons/throwing_axe"));
		}
	});

	::mods_hookExactClass("skills/actives/thresh", function ( o )
	{
		// the whole function is Legends' thresh hook VERBATIM except for the
		// victim's name in the combat log (see FIX 2 above)
		o.onUse = function ( _user, _targetTile )
		{
			local ret = false;
			local ownTile = this.m.Container.getActor().getTile();
			local soundBackup = [];
			local skillToApply = this.m.IsChain ? ::Legends.Effect.Dazed : ::Legends.Effect.Stunned;
			this.spawnAttackEffect(ownTile, this.Const.Tactical.AttackEffectThresh);

			for( local i = 0; i != 6; i = ++i )
			{
				if (!ownTile.hasNextTile(i))
				{
				}
				else
				{
					local tile = ownTile.getNextTile(i);

					if (!tile.IsEmpty && tile.getEntity().isAttackable() && this.Math.abs(tile.Level - ownTile.Level) <= 1)
					{
						if (ret && soundBackup.len() == 0)
						{
							soundBackup = this.m.SoundOnHit;
							this.m.SoundOnHit = [];
						}

						local success = this.attackEntity(_user, tile.getEntity());
						ret = success || ret;

						if (_user.isAlive() && !_user.isDying())
						{
							if (success && tile.IsOccupiedByActor && this.Math.rand(1, 100) <= this.m.StunChance && !tile.getEntity().getCurrentProperties().IsImmuneToBleeding && !tile.getEntity().getSkills().hasEffect(skillToApply))
							{
								local effect = ::Legends.Effects.grant(tile.getEntity(), ::Legends.Effect.Dazed);

								// FIX 2: credit the entity ACTUALLY dazed on THIS
								// adjacent tile (stock tried the clicked _targetTile,
								// which is empty once the clicked target died to the
								// very swing - null -> crash in getColorizedEntityName)
								if (!_user.isHiddenToPlayer() && tile.IsVisibleForPlayer && tile.getEntity() != null)
								{
									this.Tactical.EventLog.log(effect.getLogEntryOnAdded(this.Const.UI.getColorizedEntityName(_user), this.Const.UI.getColorizedEntityName(tile.getEntity())));
								}
							}
						}
					}
				}
			}

			if (ret && this.m.SoundOnHit.len() == 0)
			{
				this.m.SoundOnHit = soundBackup;
			}

			return ret;
		}
	});

	// FIX 3 - see header. Vanilla flow, repaired: a piece whose stale slot
	// claim survives the vanilla removal gets force-cleared and STILL moves
	// over to the recipient instead of being refused (and lost with the
	// corpse container). Behavior unchanged whenever the container state
	// was sane to begin with.
	::mods_hookExactClass("items/item_container", function ( o )
	{
		o.transferTo = function ( _other )
		{
			local toTransfer = [];

			for( local i = 0; i < this.Const.ItemSlot.COUNT; i = ++i )
			{
				for( local j = 0; j < this.m.Items[i].len(); j = ++j )
				{
					if (this.m.Items[i][j] == null || this.m.Items[i][j] == -1)
					{
					}
					else
					{
						toTransfer.push(this.m.Items[i][j]);
					}
				}
			}

			foreach( item in toTransfer )
			{
				if (item.isInBag())
				{
					this.removeFromBag(item);

					if (item.getCurrentSlotType() == this.Const.ItemSlot.Bag)
					{
						// removeFromBag refused (stale/mismatched claim) -
						// free the piece by force so the move can proceed
						::logInfo("[Hotfix] gear transfer: freed <" + item.getName() + "> from a stale bag claim");
						item.removeFromContainer();
					}

					if (!_other.addToBag(item))
					{
						// not bag-legal (or no free bag slot) on the recipient -
						// wear it instead, exactly what an undead wants anyway
						_other.equip(item);
					}
				}
				else
				{
					this.unequip(item);

					if (item.getCurrentSlotType() != this.Const.ItemSlot.None)
					{
						// unequip refused (stale/mismatched claim) - the vanilla
						// equip() below would reject the piece with "already
						// placed somewhere else" and the risen undead kept
						// standing up naked; free it by force and move on
						::logInfo("[Hotfix] gear transfer: freed <" + item.getName() + "> from a stale slot claim (" + item.getCurrentSlotType() + " -> clean)");
						item.removeFromContainer();
					}

					_other.equip(item);
				}
			}
		}
	});
});
