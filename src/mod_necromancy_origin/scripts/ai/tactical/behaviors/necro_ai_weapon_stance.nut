// ---------------------------------------------------------------------------
// Sharing the Brains (tier 7 origin perk): one decision, made once - which
// weapon belongs in the thrall-archer's hand right now. The vanilla pair
// ai_switchto_melee / ai_switchto_ranged could both fire in the same turn
// when an enemy closed in (bow -> knife -> bow, 8 AP gone, not a single
// attack made), so awakened thralls use this instead:
//   * an enemy in its face        -> the back-up knife comes OUT of the bag
//   * nothing breathing down it   -> the bow comes BACK from the bag
// At most one swap per turn, and the scavenging behavior is taught the same
// rule so nothing second-guesses the decision mid-turn.
// ---------------------------------------------------------------------------
this.necro_ai_weapon_stance <- this.inherit("scripts/ai/tactical/behavior", {
	m = {
		WeaponToEquip = null,
		WantRanged = false,
		SwappedThisTurn = false
	},
	function create()
	{
		this.m.ID = this.Const.AI.Behavior.ID.NecroWeaponStance;
		this.m.Order = this.Const.AI.Behavior.Order.NecroWeaponStance;
		this.m.IsThreaded = false;
		this.m.SwappedThisTurn = false;
		this.behavior.create();
	}

	function onTurnStarted()
	{
		this.m.SwappedThisTurn = false;
	}

	function onTurnResumed()
	{
		this.m.SwappedThisTurn = false;
	}

	function onEvaluate( _entity )
	{
		this.m.WeaponToEquip = null;
		this.m.WantRanged = false;

		// Only the origin's awakened thrall-archers get to think this thought.
		if (!_entity.getFlags().has("NecroTemporaryThrall") || !_entity.getFlags().has("NecroSharedBrains"))
			return this.Const.AI.Behavior.Score.Zero;
		if (!_entity.getFlags().has("NecroArcher"))
			return this.Const.AI.Behavior.Score.Zero;
		if (this.m.SwappedThisTurn)
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getMoraleState() == this.Const.MoraleState.Fleeing)
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getCurrentProperties().IsStunned)
			return this.Const.AI.Behavior.Score.Zero;

		local items = _entity.getItems();
		if (items == null) return this.Const.AI.Behavior.Score.Zero;

		local mh = items.getItemAtSlot(this.Const.ItemSlot.Mainhand);
		local holdingRanged = ::NecroOrigin.isTrueRangedWeapon(mh);
		local holdingMelee = mh != null && mh.isItemType(this.Const.Items.ItemType.MeleeWeapon) && !holdingRanged;

		local bagMelee = null;
		local bagRanged = null;
		foreach (it in items.getAllItemsAtSlot(this.Const.ItemSlot.Bag))
		{
			if (it == null) continue;
			if (bagMelee == null && it.isItemType(this.Const.Items.ItemType.MeleeWeapon) && !::NecroOrigin.isTrueRangedWeapon(it))
				bagMelee = it;
			if (bagRanged == null && ::NecroOrigin.isTrueRangedWeapon(it))
				bagRanged = it;
		}

		// is an enemy inside its zone of control?
		local inMelee = false;
		try { inMelee = this.queryTargetsInMeleeRange(1, 1).len() > 0; }
		catch (e) { inMelee = ::NecroOrigin.thrallInMeleeRange(_entity); }

		if (holdingRanged && inMelee && bagMelee != null)
		{
			this.m.WeaponToEquip = bagMelee;
			this.m.WantRanged = false;
		}
		else if (!holdingRanged && !inMelee && bagRanged != null)
		{
			// no point shouldering a bow it cannot feed
			if (bagRanged.getAmmoMax() > 0 && bagRanged.getAmmoID() != "")
			{
				local fed = false;
				local ammo = items.getItemAtSlot(this.Const.ItemSlot.Ammo);
				if (ammo != null && ammo.getID() == bagRanged.getAmmoID() && ammo.getAmmo() > 0) fed = true;
				if (!fed)
				{
					foreach (it in items.getAllItemsAtSlot(this.Const.ItemSlot.Bag))
					{
						if (it != null && it.isItemType(this.Const.Items.ItemType.Ammo) && !it.isItemType(this.Const.Items.ItemType.Weapon) && it.getID() == bagRanged.getAmmoID() && it.getAmmo() > 0)
						{
							fed = true;
							break;
						}
					}
				}
				if (!fed) return this.Const.AI.Behavior.Score.Zero;
			}
			this.m.WeaponToEquip = bagRanged;
			this.m.WantRanged = true;
		}

		if (this.m.WeaponToEquip == null)
			return this.Const.AI.Behavior.Score.Zero;

		// the swap costs like any long item swap - no AP, no gymnastics
		if (!items.isActionAffordable([mh, this.m.WeaponToEquip]))
			return this.Const.AI.Behavior.Score.Zero;
		// Drawing STEEL in a clinch strictly needs a bag slot for the bow,
		// otherwise the bow would hit the dirt ("lost crossbow" bug, never
		// again). Shouldering the BOW has no such rule: a sidearm it cannot
		// bag simply stays lying at its feet - expendable, never vanished,
		// and not worth a crossbowman fighting the whole battle with a knife
		// because its bag was full (3.3.14 field report).
		if (!this.m.WantRanged && mh != null && items.getNumberOfEmptySlots(this.Const.ItemSlot.Bag) < 1)
			return this.Const.AI.Behavior.Score.Zero;

		local mult = 1.0;
		local props = this.getProperties();
		if (("BehaviorMult" in props) && props.BehaviorMult != null && (this.m.ID in props.BehaviorMult))
			mult = props.BehaviorMult[this.m.ID];
		if (mult == 0.0)
			return this.Const.AI.Behavior.Score.Zero;

		return this.Const.AI.Behavior.Score.NecroWeaponStance * mult;
	}

	function onExecute( _entity )
	{
		// An exception inside AI thinking can hang the whole turn sequence.
		try
		{
			return this.doExecute(_entity);
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] weapon stance error: " + e);
			this.m.WeaponToEquip = null;
			return true;
		}
	}

	function doExecute( _entity )
	{
		if (this.m.WeaponToEquip == null)
			return true;

		local items = _entity.getItems();
		local mh = items.getItemAtSlot(this.Const.ItemSlot.Mainhand);
		local newW = this.m.WeaponToEquip;
		this.m.WeaponToEquip = null;

		if (!items.isActionAffordable([mh, newW]))
			return true;
		// same stipulation as the evaluation: only the melee turn-in
		// insists on a bag slot; the bow draw may leave the knife behind
		if (!this.m.WantRanged && mh != null && items.getNumberOfEmptySlots(this.Const.ItemSlot.Bag) < 1)
			return true;
		// remember whether the sidearm is about to meet the floor
		local dropSidearm = this.m.WantRanged && mh != null && items.getNumberOfEmptySlots(this.Const.ItemSlot.Bag) < 1;

		if (this.Const.AI.VerboseMode)
			this.logInfo("* " + _entity.getName() + ": changing stance (" + (this.m.WantRanged ? "back to the bow" : "cornered - knife out") + ")!");

		if (::NecroOrigin.thrallHoldWeapon(items, _entity, newW))
		{
			items.payForAction([mh, newW]);
			this.m.SwappedThisTurn = true;
			::logInfo("[NecroOrigin] stance: " + (this.m.WantRanged ? "bow shouldered" : "melee drawn in the clinch") + " - AP left=" + _entity.getActionPoints() + (dropSidearm ? " (sidearm left on the field)" : ""));

			// a fresh bow wants its quiver out of the bag too, when it has one
			if (this.m.WantRanged && newW.getAmmoMax() > 0 && newW.getAmmoID() != "")
			{
				local ammo = items.getItemAtSlot(this.Const.ItemSlot.Ammo);
				if (ammo == null || ammo.getID() != newW.getAmmoID() || ammo.getAmmo() <= 0)
				{
					foreach (it in items.getAllItemsAtSlot(this.Const.ItemSlot.Bag))
					{
						if (it != null && it.isItemType(this.Const.Items.ItemType.Ammo) && !it.isItemType(this.Const.Items.ItemType.Weapon) && it.getID() == newW.getAmmoID() && it.getAmmo() > 0)
						{
							items.removeFromBag(it);
							if (items.equip(it)) break;
							items.addToBag(it);
							break;
						}
					}
				}
			}
		}
		else
		{
			::logWarning("[NecroOrigin] stance swap failed to equip");
		}

		this.getAgent().getIntentions().IsChangingWeapons = true;
		this.getAgent().declareEvaluationDelay(200);
		return true;
	}
});
