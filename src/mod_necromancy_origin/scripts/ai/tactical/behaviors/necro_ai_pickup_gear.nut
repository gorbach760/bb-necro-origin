// ---------------------------------------------------------------------------
// Sharing the Brains (tier 7 origin perk): thralls smart enough to loot the
// battlefield. Vanilla ai_pickup_weapon only ever picks kit up from the
// tile the zombie is already standing on - and NEVER hangs doing it.
//
// 3.3.19: no more walking to loot - every custom navigator.travel in this
// mod froze a battle sooner or later, so the 6-tile scavenging shuffle is
// dead. 3.3.20: the drill reaches ONE step further instead - the tile the
// thrall stands on and the six tiles directly around it, taken by leaning
// over. No movement, no travel, nothing native that can stall mid-way;
// corpses drop their kit underfoot and next door, and that is where every
// risen thing already fights.
//
// Since 3.3.12 the scavenging drill answers "nothing wanted" for any
// thrall that holds ANY weapon (hand or bag): armed zombies fight with
// what they hold - the master's rule, and the same sanity vanilla
// ai_pickup_weapon applies. ONE exemption since 3.3.20: a marked archer
// whose bow is truly gone wants exactly a bow off the ground, knife or no
// knife (see thrallWantedGear).
//
// Anti-freeze discipline: a tile that yielded nothing is blacklisted for
// the rest of the turn, so evaluation can never spin on an undeliverable
// pickup.
// ---------------------------------------------------------------------------
this.necro_ai_pickup_gear <- this.inherit("scripts/ai/tactical/behavior", {
	m = {
		TargetTile = null,
		FailedTiles = null
	},
	function create()
	{
		this.m.ID = this.Const.AI.Behavior.ID.NecroPickupGear;
		this.m.Order = this.Const.AI.Behavior.Order.NecroPickupGear;
		this.m.IsThreaded = false;
		this.m.FailedTiles = [];
		this.behavior.create();
	}

	function onTurnStarted()
	{
		this.m.FailedTiles = [];
	}

	function onTurnResumed()
	{
		this.m.FailedTiles = [];
	}

	function isBlacklisted( _tile )
	{
		foreach (t in this.m.FailedTiles)
		{
			if (t != null && t.isSameTileAs(_tile)) return true;
		}
		return false;
	}

	function onEvaluate( _entity )
	{
		this.m.TargetTile = null;

		// Only the origin's awakened thralls get to think this thought.
		if (!_entity.getFlags().has("NecroTemporaryThrall") || !_entity.getFlags().has("NecroSharedBrains"))
			return this.Const.AI.Behavior.Score.Zero;

		if (_entity.getActionPoints() < this.Const.Tactical.Settings.SwitchItemAPCost)
			return this.Const.AI.Behavior.Score.Zero;

		if (_entity.getMoraleState() == this.Const.MoraleState.Fleeing)
			return this.Const.AI.Behavior.Score.Zero;

		if (_entity.getCurrentProperties().IsRooted || _entity.getCurrentProperties().IsStunned)
			return this.Const.AI.Behavior.Score.Zero;

		local wants = ::NecroOrigin.thrallWantedGear(_entity);
		if (!wants.Any)
			return this.Const.AI.Behavior.Score.Zero;

		local myTile = _entity.getTile();
		if (myTile == null)
			return this.Const.AI.Behavior.Score.Zero;

		// An archer in a clinch must NOT try to shoulder its bow back - the
		// stance behavior owns that decision now. It would bend down, take
		// nothing (by design), blacklist its own tile - and that used to
		// leave TargetTile = null down below, where getDistanceTo(null)
		// kills the whole process on the native level.
		if (_entity.getFlags().has("NecroArcher") && wants.BagWeapon && !wants.BagAmmo && !wants.BagShield && !wants.NeedsTile
			&& ::NecroOrigin.thrallInMeleeRange(_entity))
			return this.Const.AI.Behavior.Score.Zero;

		local adjacent = false;

		// Standing on loot: bend down and take it. Always the best option.
		if (myTile.IsContainingItems && !this.isBlacklisted(myTile) && ::NecroOrigin.tileHasWantedGear(myTile, wants))
		{
			this.m.TargetTile = myTile;
		}
		else if (!wants.NeedsTile && !this.isBlacklisted(myTile))
		{
			// Everything it lacks is already rotting in its own bag.
			this.m.TargetTile = myTile;
		}
		else if (wants.NeedsTile)
		{
			// One step of reach: the six tiles directly around - taken by
			// leaning over, never by walking there (3.3.20).
			for (local i = 0; i < 6; i = i + 1)
			{
				if (!myTile.hasNextTile(i)) continue;
				local t = myTile.getNextTile(i);
				if (t == null || !t.IsContainingItems) continue;
				if (this.isBlacklisted(t)) continue;
				if (!::NecroOrigin.tileHasWantedGear(t, wants)) continue;
				this.m.TargetTile = t;
				adjacent = true;
				break;
			}
		}

		// The one guard that must never be missing: a blacklisted own tile
		// above legitimately leaves TargetTile empty, and getDistanceTo(null)
		// is a native crash, not a script error - no try/catch can see it.
		if (this.m.TargetTile == null)
			return this.Const.AI.Behavior.Score.Zero;

		local mult = 1.0;
		local props = this.getProperties();
		if (("BehaviorMult" in props) && props.BehaviorMult != null && (this.m.ID in props.BehaviorMult))
			mult = props.BehaviorMult[this.m.ID];
		if (mult == 0.0)
			return this.Const.AI.Behavior.Score.Zero;

		// Same-tile loot scores fat; the lean-over grab is a close second.
		local urgency = adjacent ? 1.5 : 2.0;
		return this.Const.AI.Behavior.Score.NecroPickupGear * urgency * mult;
	}

	function onExecute( _entity )
	{
		// An exception inside AI thinking can hang the whole turn sequence -
		// swallow it here, blacklist the tile and hand control back instead.
		try
		{
			return this.doExecute(_entity);
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] pickup gear execute error: " + e);
			if (this.m.TargetTile != null) this.m.FailedTiles.push(this.m.TargetTile);
			this.m.TargetTile = null;
			return true;
		}
	}

	function doExecute( _entity )
	{
		if (this.m.TargetTile == null)
			return true;

		// NEVER moves: the loot must be underfoot or one arm's length away.
		// Anything further abandons the thought instead of walking.
		local myTile = _entity.getTile();
		if (myTile == null)
		{
			this.m.TargetTile = null;
			return true;
		}
		local dist = myTile.getDistanceTo(this.m.TargetTile);
		if (dist > 1)
		{
			this.m.TargetTile = null;
			return true;
		}

		// Actually pick things up. Anything short of a single item changing
		// hands permanently blacklists this tile for the turn - better to
		// shamble off to battle than to bend down in an endless loop.
		if (this.Const.AI.VerboseMode)
			this.logInfo("* " + _entity.getName() + ": Picking up scavenged gear!");

		::logInfo("[NecroOrigin] pickup gear: grabbing at " + this.m.TargetTile.SquareCoords.X + "," + this.m.TargetTile.SquareCoords.Y + " AP=" + _entity.getActionPoints());
		local got = 0;
		try
		{
			got = ::NecroOrigin.thrallPickupFromTile(_entity, this.m.TargetTile);
		}
		catch (e) { ::logWarning("[NecroOrigin] pickup gear failed: " + e); }
		::logInfo("[NecroOrigin] pickup gear: grab result=" + got);

		if (got <= 0)
		{
			this.m.FailedTiles.push(this.m.TargetTile);
			::logInfo("[NecroOrigin] pickup gear: nothing could be taken at " + this.m.TargetTile.SquareCoords.X + "," + this.m.TargetTile.SquareCoords.Y + " - blacklisted for this turn");
		}
		else if (_entity.getItems().isActionAffordable([]))
		{
			_entity.getItems().payForAction([]);
			::logInfo("[NecroOrigin] pickup gear: action paid, AP left=" + _entity.getActionPoints());
		}
		else
		{
			// AP drained between evaluation and execution (attacks
			// happen) - never let the pay dip under zero
			::logInfo("[NecroOrigin] pickup gear: grab kept, no AP left to pay with");
		}

		this.getAgent().declareEvaluationDelay(200);
		this.m.TargetTile = null;
		return true;
	}
});
