// ---------------------------------------------------------------------------
// Sharing the Brains (tier 7 origin perk): one decision, made once - which
// weapon belongs in the thrall-archer's hand right now. The vanilla pair
// ai_switchto_melee / ai_switchto_ranged could both fire in the same turn
// when an enemy closed in (bow -> knife -> bow, 8 AP gone, not a single
// attack made), so awakened thralls use this instead:
//   * an enemy in its face        -> the back-up knife comes OUT of the bag
//   * nothing breathing down it   -> the bow comes BACK from the bag
// One swap attempt per turn, including after waiting.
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
		// Waiting resumes the same turn. Only onTurnStarted resets the gate.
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
		local bagMelee = null;
		local bagRanged = null;
		foreach (it in items.getAllItemsAtSlot(this.Const.ItemSlot.Bag))
		{
			if (it == null) continue;
			if (bagMelee == null && it.isItemType(this.Const.Items.ItemType.MeleeWeapon) && !::NecroOrigin.isTrueRangedWeapon(it))
				bagMelee = it;
			if (bagRanged == null && ::NecroOrigin.isTrueRangedWeapon(it) && ::NecroOrigin.rangedAmmo(items, it).Ready)
				bagRanged = it;
		}

		// is an enemy inside its zone of control?
		local inMelee = false;
		try { inMelee = this.queryTargetsInMeleeRange(1, 1).len() > 0; }
		catch (e) { inMelee = ::NecroOrigin.thrallInMeleeRange(_entity); }

		if (holdingRanged)
		{
			local ammo = ::NecroOrigin.rangedAmmo(items, mh);
			if ((inMelee || !ammo.Ready) && bagMelee != null)
				this.m.WeaponToEquip = bagMelee;
			else if (!inMelee && ammo.Swap != null)
			{
				this.m.WeaponToEquip = mh;
				this.m.WantRanged = true;
			}
		}
		else if (!inMelee && bagRanged != null)
		{
			this.m.WeaponToEquip = bagRanged;
			this.m.WantRanged = true;
		}

		if (this.m.WeaponToEquip == null)
			return this.Const.AI.Behavior.Score.Zero;

		// the swap costs like any long item swap - no AP, no gymnastics
		if (!items.isActionAffordable([mh, this.m.WeaponToEquip]))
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
		this.m.SwappedThisTurn = true;
		if (!::NecroOrigin.hasItem(items, newW) || !items.isActionAffordable([mh, newW])) return true;

		// Check quiver and ammo again, since evaluation and execution are
		// separate engine callbacks. Only charge a completed swap.
		if (!::NecroOrigin.thrallHoldWeapon(items, _entity, newW, this.m.WantRanged)) return true;
		items.payForAction([mh, newW]);
		this.getAgent().getIntentions().IsChangingWeapons = true;
		this.getAgent().declareEvaluationDelay(200);
		return true;
	}
});
