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
