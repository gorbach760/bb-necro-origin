// ---------------------------------------------------------------------------
// Sharing the Brains (tier 7 origin perk): even a dead guardsman remembers
// the drill - keep the shooters shooting.
//
// 3.3.19 - THE WADE IS DEAD. Every custom navigator.travel in this mod has
// hung a battle sooner or later (the rescue wade in 3.3.16, this very
// bodyguard walk in 3.3.18): the native journey can stall on its first step
// out of a zone-of-control and never answer again, freezing the turn for
// good - and no amount of blacklisting or retry counters can catch a call
// that simply never comes back. So the drill is now strictly adjacent:
//   * an intruder already standing next to BOTH an allied bow/crossbow
//     wielder and this shield-bearer gets shoved off with Knock Back
//   * everything else - closing the distance, chasing marks - is left to
//     the vanilla attack behaviors, whose own movement is the only
//     movement this mod will ever run again
// One bash per mark per turn, hit or miss: an unshoved mark is never
// retried into infinity (that retry loop once froze a battle against an
// immovable target).
// ---------------------------------------------------------------------------
this.necro_ai_protect_ranged <- this.inherit("scripts/ai/tactical/behavior", {
	m = {
		TargetTile = null,      // the intruder's tile (the knockback mark)
		Skill = null,           // knockback when adjacent + shielded
		FailedTiles = null      // marks already swung at this turn
	},
	function create()
	{
		this.m.ID = this.Const.AI.Behavior.ID.NecroProtectRanged;
		this.m.Order = this.Const.AI.Behavior.Order.NecroProtectRanged;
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

	// Some marks cannot be shoved, and a bash at those is a noise-only loop:
	// either the mark stands immovable (Stalwart / Immovable Object and
	// their friends, anything rooted), or there is no free tile behind it
	// to be shoved into. Ask before swinging.
	function canShove( _kb, _myTile, _targetTile )
	{
		local target = null;
		try { target = _targetTile.getEntity(); } catch (e) { target = null; }
		if (target == null) return false;
		try
		{
			if (target.getCurrentProperties().IsImmuneToKnockBackAndGrab) return false;
			if (target.getCurrentProperties().IsRooted) return false;
		}
		catch (e) { return false; }
		try { if (_kb.findTileToKnockBackTo(_myTile, _targetTile) == null) return false; }
		catch (e) {}
		return true;
	}

	// Hostile tile that is physically touching an allied bow or crossbow
	// wielder AND the guardian itself. Null when no intruder stands within
	// arm's reach - the drill no longer walks anywhere.
	function findAdjacentThreat( _entity, _allied )
	{
		local myTile = _entity.getTile();

		local instances = this.Tactical.Entities.getAllInstances();
		foreach (list in instances)
		{
			if (list == null) continue;
			foreach (ally in list)
			{
				if (ally == null) continue;
				try
				{
					if (!ally.isAlive() || !ally.isPlacedOnMap()) continue;
					if (ally.getID() == _entity.getID()) continue;
					if (_allied.find(ally.getFaction()) == null) continue;
					// the ward must actually be a shooter: bow in hand -
					// or in the bag, when it redrew steel in the clinch
					if (!::NecroOrigin.isCarryingRanged(ally))
						continue;
				}
				catch (e) { continue; }

				local at = ally.getTile();
				for (local i = 0; i < 6; i = i + 1)
				{
					if (!at.hasNextTile(i)) continue;
					local t = at.getNextTile(i);
					if (t == null || !t.IsOccupiedByActor) continue;
					local foe = t.getEntity();
					if (foe == null) continue;
					try
					{
						if (!foe.isAlive() || !foe.isPlacedOnMap()) continue;
						if (_allied.find(foe.getFaction()) != null) continue;
					}
					catch (e) { continue; }

					if (this.isBlacklisted(t)) continue;
					// adjacent-only discipline: the intruder must already
					// stand next to the guardian, one arm's length away
					if (myTile.getDistanceTo(t) == 1)
						return t;
				}
			}
		}
		return null;
	}

	function onEvaluate( _entity )
	{
		this.m.TargetTile = null;
		this.m.Skill = null;

		// Only the origin's awakened thralls get to think this thought.
		if (!_entity.getFlags().has("NecroTemporaryThrall") || !_entity.getFlags().has("NecroSharedBrains"))
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getActionPoints() < this.Const.Movement.AutoEndTurnBelowAP)
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getMoraleState() == this.Const.MoraleState.Fleeing)
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getCurrentProperties().IsStunned)
			return this.Const.AI.Behavior.Score.Zero;
		if (!this.getAgent().hasVisibleOpponent())
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getTile() == null)
			return this.Const.AI.Behavior.Score.Zero;

		local allied = _entity.getAlliedFactions();
		if (allied == null) allied = [];
		if (allied.find(_entity.getFaction()) == null) allied.push(_entity.getFaction());

		local threat = this.findAdjacentThreat(_entity, allied);
		if (threat == null)
			return this.Const.AI.Behavior.Score.Zero;

		local mult = 1.0;
		local props = this.getProperties();
		if (("BehaviorMult" in props) && props.BehaviorMult != null && (this.m.ID in props.BehaviorMult))
			mult = props.BehaviorMult[this.m.ID];
		if (mult == 0.0)
			return this.Const.AI.Behavior.Score.Zero;

		// Standing next to the intruder: shove it off the shooter when a
		// shield says "push". Without a shield the vanilla attack
		// behaviors do the punching, so stay out of their way.
		local kb = null;
		try { kb = _entity.getSkills().getSkillByID("actives.knock_back"); } catch (e) { kb = null; }
		if (kb == null)
			return this.Const.AI.Behavior.Score.Zero;

		local usable = false;
		try { usable = kb.isUsable() && kb.onVerifyTarget(_entity.getTile(), threat) && this.canShove(kb, _entity.getTile(), threat); } catch (e) { usable = false; }
		if (!usable)
			return this.Const.AI.Behavior.Score.Zero;

		this.m.Skill = kb;
		this.m.TargetTile = threat;
		return this.Const.AI.Behavior.Score.NecroProtectRanged * 1.6 * mult;
	}

	function onExecute( _entity )
	{
		// An exception inside AI thinking can hang the whole turn sequence -
		// swallow it, blacklist the intruder and hand control back.
		try
		{
			return this.doExecute(_entity);
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] protect ranged execute error: " + e);
			if (this.m.TargetTile != null) this.m.FailedTiles.push(this.m.TargetTile);
			this.m.TargetTile = null;
			this.m.Skill = null;
			return true;
		}
	}

	function doExecute( _entity )
	{
		// Adjacent + shield: Knock Back, off the shooter it goes.
		if (this.m.Skill != null && this.m.TargetTile != null)
		{
			local usable = false;
			try { usable = this.m.Skill.isUsable() && this.m.Skill.onVerifyTarget(_entity.getTile(), this.m.TargetTile) && this.canShove(this.m.Skill, _entity.getTile(), this.m.TargetTile); } catch (e) { usable = false; }
			if (usable)
			{
				if (this.Const.AI.VerboseMode)
					this.logInfo("* " + _entity.getName() + ": Shielding the shooter - knock back!");
				::logInfo("[NecroOrigin] protect ranged: shield bash at " + this.m.TargetTile.SquareCoords.X + "," + this.m.TargetTile.SquareCoords.Y);
				local ok = false;
				try { ok = this.m.Skill.use(this.m.TargetTile); } catch (e) { ok = false; }
				if (!ok) ::logInfo("[NecroOrigin] protect ranged: bash fizzled");
			}
			// one bash per mark per turn, hit or miss
			this.m.FailedTiles.push(this.m.TargetTile);
			this.m.Skill = null;
			this.m.TargetTile = null;
			this.getAgent().declareEvaluationDelay(200);
			return true;
		}

		this.m.TargetTile = null;
		return true;
	}
});
