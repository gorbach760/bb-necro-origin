// ---------------------------------------------------------------------------
// Sharing the Brains (tier 7 origin perk): the old line-drill a guardsman
// never forgets - YIELD YOUR PLACE. A thrall watches allied bow / crossbow
// wielders (throwing weapons do not count) that ended up pinned by melee,
// and pulls them out of the clinch with Rotation, planting its own dead
// bulk on the firing step instead.
//
// STRICTLY ADJACENT-ONLY (3.3.17): the "wade to the ward first" half of
// this behavior is GONE - its custom pathfinding is the one thing both
// rescue freezes in the field history had in common (3.3.14 stalling
// wade, 3.3.16 wade hanging mid-travel). A thrall that fate already put
// next to a pinned shooter yields its place; nobody dashes across tiles
// to rescue anyone. This is MORE conservative than the standing 3-tile
// rule - deliberately, until the engine's travel API stops biting.
//
// Rescue discipline (player-mandated, 3.3.15, still in force):
//   1. NO rescue while the thrall itself is in a zone of control.
//   2. (wade removed - distance is trivially 1 now)
//   3. No rotation that frees nothing: if the ward's destination tile is
//      also inside an enemy zone of control, the swap is refused.
//   0. (3.3.16) A shooter with a bow of its own minds its own lane -
//      the rescue belongs to the dead men of the line.
// Fires STRICTLY when the thrall really carries the Rotation skill itself.
// Sharing the Brains grants NO skills - it permits their use (the skill
// comes back through Lingering Memory). The NecroSharedBrains flag gates
// this behavior; all validity rules of the skill apply unchanged
// (adjacent, allied, neither side stunned/rooted/immovable). One ward gets
// one swap per turn, hit or miss - no yo-yo.
// ---------------------------------------------------------------------------
this.necro_ai_rescue_rotation <- this.inherit("scripts/ai/tactical/behavior", {
	m = {
		TargetTile = null,      // the ward's tile (the rotation target)
		Skill = null,           // actives.rotation, when carried and usable
		FailedTiles = null      // wards already served this turn
	},
	function create()
	{
		this.m.ID = this.Const.AI.Behavior.ID.NecroRescueRotation;
		this.m.Order = this.Const.AI.Behavior.Order.NecroRescueRotation;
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

	// Adjacent allied tile whose owner (a) carries a true bow/crossbow in
	// hand or bag and (b) has an enemy breathing down its neck, and whose
	// swap would actually FREE it. Null when no shooter needs a dead man
	// to take its place - or when the swap would free nobody.
	function findWard( _entity, _allied, _rot )
	{
		local myTile = _entity.getTile();
		if (myTile == null) return null;

		for (local i = 0; i < 6; i = i + 1)
		{
			if (!myTile.hasNextTile(i)) continue;
			local wt = myTile.getNextTile(i);
			if (wt == null || !wt.IsOccupiedByActor) continue;
			if (this.isBlacklisted(wt)) continue;

			local ward = wt.getEntity();
			if (ward == null) continue;

			local ok = false;
			try
			{
				if (ward.isAlive() && ward.isPlacedOnMap()
					&& ward.getID() != _entity.getID()
					&& _allied.find(ward.getFaction()) != null
					&& ::NecroOrigin.isCarryingRanged(ward)
					&& ::NecroOrigin.thrallInMeleeRange(ward)
					&& !ward.getCurrentProperties().IsStunned
					&& !ward.getCurrentProperties().IsRooted
					&& !ward.getCurrentProperties().IsImmuneToRotation)
					ok = true;
			}
			catch (e) { ok = false; }
			if (!ok) continue;

			// rule 3: the ward would land on MY tile - if an enemy reaches
			// that tile too, the swap frees nothing
			if (::NecroOrigin.tileHasAdjacentEnemy(myTile, ward)) continue;

			local usable = false;
			try { usable = _rot.isUsable() && _rot.onVerifyTarget(myTile, wt); } catch (e) { usable = false; }
			if (!usable) continue;

			return wt;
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
		if (_entity.getCurrentProperties().IsStunned || _entity.getCurrentProperties().IsRooted)
			return this.Const.AI.Behavior.Score.Zero;
		if (!this.getAgent().hasVisibleOpponent())
			return this.Const.AI.Behavior.Score.Zero;
		if (_entity.getTile() == null)
			return this.Const.AI.Behavior.Score.Zero;

		// rule 1: a thrall in somebody's clinch minds its own survival
		if (::NecroOrigin.thrallInMeleeRange(_entity))
			return this.Const.AI.Behavior.Score.Zero;

		// rule 0: a shooter with a bow of its own minds its own firing lane
		if (::NecroOrigin.isCarryingRanged(_entity))
			return this.Const.AI.Behavior.Score.Zero;

		// THE drill exists only if the thrall actually carries Rotation -
		// the drill is the skill, not the other way around.
		local rot = null;
		try { rot = _entity.getSkills().getSkillByID("actives.rotation"); } catch (e) { rot = null; }
		if (rot == null)
			return this.Const.AI.Behavior.Score.Zero;

		local allied = _entity.getAlliedFactions();
		if (allied == null) allied = [];
		if (allied.find(_entity.getFaction()) == null) allied.push(_entity.getFaction());

		local ward = this.findWard(_entity, allied, rot);
		if (ward == null)
			return this.Const.AI.Behavior.Score.Zero;

		local mult = 1.0;
		local props = this.getProperties();
		if (("BehaviorMult" in props) && props.BehaviorMult != null && (this.m.ID in props.BehaviorMult))
			mult = props.BehaviorMult[this.m.ID];
		if (mult == 0.0)
			return this.Const.AI.Behavior.Score.Zero;

		this.m.Skill = rot;
		this.m.TargetTile = ward;
		return this.Const.AI.Behavior.Score.NecroRescueRotation * 1.6 * mult;
	}

	function onExecute( _entity )
	{
		// An exception inside AI thinking can hang the whole turn sequence -
		// swallow it, blacklist the ward and hand control back.
		try
		{
			return this.doExecute(_entity);
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] rescue rotation execute error: " + e);
			if (this.m.TargetTile != null) this.m.FailedTiles.push(this.m.TargetTile);
			this.m.TargetTile = null;
			this.m.Skill = null;
			return true;
		}
	}

	function doExecute( _entity )
	{
		if (this.m.Skill == null || this.m.TargetTile == null)
		{
			this.m.TargetTile = null;
			this.m.Skill = null;
			return true;
		}

		// the discipline still holds at the moment of truth:
		// rule 1 (we are not pinned) and rule 3 (the landing tile
		// really is out of every enemy zone of control)
		local myTile = _entity.getTile();
		local usable = false;
		try
		{
			local ward = this.m.TargetTile.getEntity();
			usable = ward != null && ward.isAlive() && myTile.getDistanceTo(this.m.TargetTile) == 1
				&& !::NecroOrigin.thrallInMeleeRange(_entity)
				&& !::NecroOrigin.tileHasAdjacentEnemy(myTile, ward);
			if (usable) usable = this.m.Skill.isUsable() && this.m.Skill.onVerifyTarget(myTile, this.m.TargetTile);
		}
		catch (e) { usable = false; }

		if (usable)
		{
			if (this.Const.AI.VerboseMode)
				this.logInfo("* " + _entity.getName() + ": Yield your place, archer - rotation!");
			::logInfo("[NecroOrigin] rescue rotation: swapping with the pinned shooter at " + this.m.TargetTile.SquareCoords.X + "," + this.m.TargetTile.SquareCoords.Y);
			local ok = false;
			try { ok = this.m.Skill.use(this.m.TargetTile); } catch (e) { ok = false; }
			if (!ok) ::logInfo("[NecroOrigin] rescue rotation: swap fizzled");
		}
		// one swap per ward per turn, hit or miss - never a yo-yo
		this.m.FailedTiles.push(this.m.TargetTile);
		this.m.Skill = null;
		this.m.TargetTile = null;
		this.getAgent().declareEvaluationDelay(200);
		return true;
	}
});
