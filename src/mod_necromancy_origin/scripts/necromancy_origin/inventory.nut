// Keep the instances (including their durability, upgrades and ammo), never
// reconstruct an item from a death-time script path during permanent binding.
::NecroOrigin.snapshotGear <- function ( _items )
{
	local plan = [];
	foreach (slot, row in _items.m.Items)
	{
		foreach (index, item in row)
		{
			if (item == null || item == -1) continue;
			plan.push({ Item = item, Slot = slot, Index = index });
		}
	}
	return plan;
}

::NecroOrigin.hasItem <- function ( _items, _item )
{
	if (_items == null) return false;
	foreach (row in _items.m.Items)
		if (row.find(_item) != null) return true;
	return false;
}

::NecroOrigin.isLooseItem <- function ( _item )
{
	return _item.getCurrentSlotType() == ::Const.ItemSlot.None && _item.getContainer() == null;
}

::NecroOrigin.detachItem <- function ( _items, _item )
{
	if (!::NecroOrigin.hasItem(_items, _item)) return false;
	local ok = _item.getCurrentSlotType() == ::Const.ItemSlot.Bag
		? _items.removeFromBag(_item) : _items.unequip(_item);
	return ok && ::NecroOrigin.isLooseItem(_item) && !::NecroOrigin.hasItem(_items, _item);
}

::NecroOrigin.placeItem <- function ( _items, _entry, _allowBagFallback )
{
	local item = _entry.Item;
	if (!::NecroOrigin.isLooseItem(item)) return false;
	local ok = false;
	if (_entry.Slot == ::Const.ItemSlot.Bag)
	{
		if (_entry.Index < _items.m.UnlockedBagSlots && _items.m.Items[_entry.Slot][_entry.Index] == null)
			ok = _items.addToBag(item, _entry.Index);
		else if (_allowBagFallback)
			ok = _items.addToBag(item);
	}
	else
	{
		ok = _items.equip(item);
		// A Legends dual-wielding enemy may carry a second main-hand weapon.
		if (!ok && _allowBagFallback && _entry.Slot == ::Const.ItemSlot.Offhand
			&& item.getSlotType() == ::Const.ItemSlot.Mainhand && ::NecroOrigin.isLooseItem(item))
			ok = _items.addToBag(item);
	}
	return ok && ::NecroOrigin.hasItem(_items, item)
		&& (item.getCurrentSlotType() == _entry.Slot
			|| (_allowBagFallback && item.getCurrentSlotType() == ::Const.ItemSlot.Bag));
}

::NecroOrigin.moveGear <- function ( _source, _dest, _plan )
{
	// Free the off hand first. Equip the main hand before the off hand.
	for (local i = _plan.len() - 1; i >= 0; --i)
		if (!::NecroOrigin.detachItem(_source, _plan[i].Item)) throw "could not release item in slot " + _plan[i].Slot;
	foreach (entry in _plan)
		if (!::NecroOrigin.placeItem(_dest, entry, true)) throw "could not place item from slot " + entry.Slot;
}

// Also handles an exception *inside* equip, after the destination slot was
// written but before the method returned. Never detach an unrelated owner's item.
::NecroOrigin.restoreGear <- function ( _source, _dest, _plan )
{
	for (local i = _plan.len() - 1; i >= 0; --i)
	{
		local item = _plan[i].Item;
		try
		{
			// A weapon swap rolls back within one container. A rejected
			// unequip can leave the item in exactly its original slot.
			if (_source == _dest && _source.m.Items[_plan[i].Slot][_plan[i].Index] == item) continue;
			if (::NecroOrigin.hasItem(_dest, item) && !::NecroOrigin.detachItem(_dest, item))
				::logError("[NecroOrigin] could not release item during rollback: " + item.getID());
		}
		catch (e) { ::logError("[NecroOrigin] rollback detach: " + e); }
	}
	foreach (entry in _plan)
	{
		local item = entry.Item;
		try
		{
			if (::NecroOrigin.hasItem(_source, item)) continue;
			if (::NecroOrigin.placeItem(_source, entry, false)) continue;
			throw "original slot unavailable";
		}
		catch (e)
		{
			::logError("[NecroOrigin] rollback slot " + entry.Slot + ": " + e);
			// Last resort when another mod also refuses the original slot.
			try
			{
				if (::NecroOrigin.isLooseItem(item) && !::NecroOrigin.hasItem(_source, item)
					&& !::NecroOrigin.hasItem(_dest, item)) ::World.Assets.getOverflowItems().push(item);
			}
			catch (err) { ::logError("[NecroOrigin] overflow: " + err); }
		}
	}
}

// Bows use external ammo even with AmmoMax == 0. A loaded crossbow can
// still fire the last bolt with no quiver. Never select an empty stack.
::NecroOrigin.rangedAmmo <- function ( _items, _weapon )
{
	local id = _weapon.getAmmoID();
	if (id == null || id == "")
		return { Ready = _weapon.getAmmoMax() == 0 || _weapon.getAmmo() > 0, Swap = null };
	local current = _items.getItemAtSlot(::Const.ItemSlot.Ammo);
	if (current != null && current.getID() == id && current.getAmmo() > 0)
		return { Ready = true, Swap = null };
	foreach (item in _items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (item != null && item.getID() == id && item.getSlotType() == ::Const.ItemSlot.Ammo && item.getAmmo() > 0)
			return { Ready = true, Swap = item };
	}
	return { Ready = ("isLoaded" in _weapon) && _weapon.isLoaded(), Swap = null };
}

// Swap weapon and quiver as one action. Stow displaced items in the slots
// freed by the swap. A full bag or a failed equip cancels the whole action.
::NecroOrigin.thrallHoldWeapon <- function ( _items, _entity, _weapon, _prepareAmmo = false )
{
	if (_weapon == null) return false;
	local slot = ::Const.ItemSlot;
	local mh = _items.getItemAtSlot(slot.Mainhand);
	local changeWeapon = mh != _weapon;
	local loose = ::NecroOrigin.isLooseItem(_weapon);
	if (!loose && changeWeapon && (!_weapon.isInBag() || !::NecroOrigin.hasItem(_items, _weapon))) return false;

	local quiver = null;
	if (_prepareAmmo)
	{
		local ammo = ::NecroOrigin.rangedAmmo(_items, _weapon);
		if (!ammo.Ready) return false;
		quiver = ammo.Swap;
	}
	if (!changeWeapon && quiver == null) return true;

	local stow = [];
	if (changeWeapon)
	{
		if (mh != null) stow.push(mh);
		local off = _items.getItemAtSlot(slot.Offhand);
		if (off != null && (_weapon.getBlockedSlotType() == slot.Offhand || _weapon.isItemType(::Const.Items.ItemType.TwoHanded)))
			stow.push(off);
	}
	local oldAmmo = _items.getItemAtSlot(slot.Ammo);
	if (quiver != null && oldAmmo != null) stow.push(oldAmmo);

	local plan = [];
	foreach (entry in ::NecroOrigin.snapshotGear(_items))
		if ((changeWeapon && entry.Item == _weapon) || entry.Item == quiver || stow.find(entry.Item) != null)
			plan.push(entry);
	try
	{
		for (local n = plan.len() - 1; n >= 0; --n)
			if (!::NecroOrigin.detachItem(_items, plan[n].Item)) throw "slot unavailable";
		if (changeWeapon && (!_items.equip(_weapon) || _items.getItemAtSlot(slot.Mainhand) != _weapon))
			throw "weapon rejected";
		if (quiver != null && (!_items.equip(quiver) || _items.getItemAtSlot(slot.Ammo) != quiver))
			throw "quiver rejected";
		foreach (item in stow)
			if (!_items.addToBag(item) || !item.isInBag()) throw "no room for displaced equipment";
		return true;
	}
	catch (e)
	{
		::logWarning("[NecroOrigin] weapon swap cancelled: " + e);
		try
		{
			if (loose && ::NecroOrigin.hasItem(_items, _weapon)) ::NecroOrigin.detachItem(_items, _weapon);
		}
		catch (err) { ::logError("[NecroOrigin] swap rollback: " + err); }
		::NecroOrigin.restoreGear(_items, _items, plan);
		return false;
	}
}
