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
//   Use the actual surviving target and match effect, immunity and log.
//
// FIX 3 - Only repair equipment slots during actor.onResurrected. Require
//   the corpse row and the item's owner to agree. Other transfers keep
//   the installed implementation, including other mods' hooks.
// ---------------------------------------------------------------------------
::mods_registerMod("mod_legends_berserker_fix", 5, "Legends Hotfixes (Berserker + Thresh + Raise Undead gear, 19.4.17)");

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
		o.onUse = function ( _user, _targetTile )
		{
			local hit = false;
			local origin = _user.getTile();
			local sounds = this.m.SoundOnHit;
			local effectID = this.m.IsChain ? ::Legends.Effect.Dazed : ::Legends.Effect.Stunned;
			this.spawnAttackEffect(origin, this.Const.Tactical.AttackEffectThresh);
			try
			{
				for (local i = 0; i < 6; ++i)
				{
					if (!_user.isAlive() || _user.isDying()) break;
					if (!origin.hasNextTile(i)) continue;
					local tile = origin.getNextTile(i);
					if (tile.IsEmpty || this.Math.abs(tile.Level - origin.Level) > 1) continue;
					local target = tile.getEntity();
					if (target == null || !target.isAttackable()) continue;

					if (hit) this.m.SoundOnHit = [];
					if (!this.attackEntity(_user, target)) continue;
					hit = true;
					if (!_user.isAlive() || _user.isDying()) break;
					if (!tile.IsOccupiedByActor || tile.getEntity() != target || !target.isAlive() || target.isDying()) continue;
					if (this.Math.rand(1, 100) > this.m.StunChance) continue;
					local props = target.getCurrentProperties();
					if (this.m.IsChain ? props.IsImmuneToDaze : props.IsImmuneToStun) continue;
					if (target.getSkills().hasEffect(effectID)) continue;

					local effect = ::Legends.Effects.grant(target, effectID);
					if (effect != null && !_user.isHiddenToPlayer() && tile.IsVisibleForPlayer)
						this.Tactical.EventLog.log(effect.getLogEntryOnAdded(this.Const.UI.getColorizedEntityName(_user), this.Const.UI.getColorizedEntityName(target)));
				}
			}
			catch (e)
			{
				this.m.SoundOnHit = sounds;
				throw e;
			}
			this.m.SoundOnHit = sounds;
			return hit;
		}
	});

	// Keep the scope local to the synchronous callback. An unrelated
	// inventory operation, even inside the callback, uses the original.
	local active = null;
	::mods_hookExactClass("entity/tactical/actor", function ( o )
	{
		local onResurrected = o.onResurrected;
		o.onResurrected = function ( _info )
		{
			if (_info == null || !("Items" in _info) || _info.Items == null) return onResurrected(_info);
			local previous = active;
			active = { Source = _info.Items.m.Items, Destination = this.getItems() };
			local result = null;
			try { result = onResurrected(_info); }
			catch (e)
			{
				active = previous;
				throw e;
			}
			active = previous;
			return result;
		}
	});

	// Only the dead owner's inventory can be restored without calling
	// onEquip on a possibly expired actor. Preserve the exact bag position
	// and the blocked off hand of two-handed weapons.
	local putBack = function ( _source, _dest, _entry )
	{
		local item = _entry.Item;
		if (item.getContainer() != null || item.getCurrentSlotType() != ::Const.ItemSlot.None) return;
		// A late failure may occur after a target hook already wrote a row.
		// Never install a second reference to the same instance.
		foreach (container in [_source, _dest])
			foreach (row in container.m.Items)
				if (row.find(item) != null) return;
		if (_source.m.Items[_entry.Slot][_entry.Index] != null) return;
		_source.m.Items[_entry.Slot][_entry.Index] = item;
		item.setContainer(_source);
		item.setCurrentSlotType(_entry.Slot);
		if (_entry.Blocked != null && _source.m.Items[_entry.Blocked][0] == null)
			_source.m.Items[_entry.Blocked][0] = -1;
	}

	local move = function ( _source, _dest, _entry )
	{
		local item = _entry.Item;
		local slot = _entry.Slot;
		local container = item.getContainer();
		if (container == null || container.m.Items != _source.m.Items || _source.m.Items[slot][_entry.Index] != item)
			throw "ambiguous item owner";
		local bag = slot == ::Const.ItemSlot.Bag;
		if (!bag && slot != item.getSlotType()
			&& !(slot == ::Const.ItemSlot.Offhand && item.getSlotType() == ::Const.ItemSlot.Mainhand))
			throw "unexpected equipment slot";
		if (item.getCurrentSlotType() != slot)
		{
			// Repair only a demonstrably stale claim. Never force an
			// unequip after another hook refused a consistent placement.
			item.setCurrentSlotType(slot);
			::logInfo("[Hotfix] corrected corpse slot for " + item.getID());
		}
		local ok = bag ? _source.removeFromBag(item) : _source.unequip(item);
		if (!ok || item.getContainer() != null || item.getCurrentSlotType() != ::Const.ItemSlot.None)
			throw "source refused removal";
		foreach (row in _source.m.Items)
			if (row.find(item) != null) throw "source still contains item";
		ok = bag ? _dest.addToBag(item) : _dest.equip(item);
		if (!ok || item.getContainer() == null || item.getContainer().m.Items != _dest.m.Items
			|| item.getCurrentSlotType() == ::Const.ItemSlot.None
			|| _dest.m.Items[item.getCurrentSlotType()].find(item) == null)
			throw "destination refused item";
	}

	::mods_hookExactClass("items/item_container", function ( o )
	{
		local transferTo = o.transferTo;
		o.transferTo = function ( _other )
		{
			if (active == null || this.m.Items != active.Source || _other != active.Destination)
				return transferTo(_other);
			local owner = this.getActor();
			if (owner != null && !owner.isNull() && owner.isAlive()) return transferTo(_other);

			local entries = [];
			foreach (slot, row in this.m.Items)
			{
				foreach (index, item in row)
				{
					if (item == null || item == -1) continue;
					local blocked = slot == ::Const.ItemSlot.Bag ? null : item.getBlockedSlotType();
					entries.push({ Item = item, Slot = slot, Index = index, Blocked = blocked });
				}
			}
			foreach (entry in entries)
			{
				try { move(this, _other, entry); }
				catch (e)
				{
					::logWarning("[Hotfix] corpse gear in slot " + entry.Slot + ": " + e);
					try { putBack(this, _other, entry); }
					catch (err) { ::logError("[Hotfix] corpse gear rollback: " + err); }
				}
			}
		}
	});
});
