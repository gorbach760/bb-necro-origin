// Modelled on scripts/skills/actives/legend_raise_undead_skill.nut (Legends).
// Same costs (4 AP / 20 Fatigue) and the same MaxLevelDifference = 4 - the
// old versions of this mod lacked it and got "Invalid target" on any corpse
// lying on a different terrain level.
this.necro_raise_dead_skill <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Actives.onCreate(this, ::Legends.Active.NecroRaiseDead);
		this.m.Description = "Tear a soul back into its ruined shell. The corpse rises as a mindless thrall that fights for you until the battle ends, then crumbles to dust.";
		// Our own copies of the art with a green frame (tools/green_frame.py),
		// so the origin's skills are not confused with the donor skills.
		this.m.Icon = "skills/necro_raise_dead_active.png";
		this.m.IconDisabled = "skills/necro_raise_dead_active_bw.png";
		this.m.Overlay = "active_26";
		this.m.SoundOnHit = [
			"sounds/enemies/necromancer_01.wav",
			"sounds/enemies/necromancer_02.wav",
			"sounds/enemies/necromancer_03.wav"
		];
		this.m.Type = this.Const.SkillType.Active;
		this.m.Order = this.Const.SkillOrder.UtilityTargeted;
		this.m.IsSerialized = false;
		this.m.IsActive = true;
		this.m.IsTargeted = true;
		this.m.IsTargetingActor = false;
		this.m.IsVisibleTileNeeded = false;
		this.m.IsStacking = false;
		this.m.IsAttack = false;
		this.m.IsIgnoredAsAOO = true;
		this.m.ActionPointCost = 4;
		this.m.FatigueCost = 20;
		this.m.MinRange = 1;
		this.m.MaxRange = 8;
		this.m.MaxLevelDifference = 4;
	}

	function getTooltip()
	{
		return [
			{ id = 1, type = "title", text = this.getName() },
			{ id = 2, type = "description", text = this.getDescription() },
			{ id = 3, type = "text", text = this.getCostString() },
			{
				id = 9,
				type = "text",
				icon = "ui/icons/special.png",
				text = "Target a corpse on the ground - the risen thrall is yours until the battle ends"
			}
		];
	}

	function onVerifyTarget( _originTile, _targetTile )
	{
		if (!this.skill.onVerifyTarget(_originTile, _targetTile)) return false;
		if (!this.MSU.Tile.canResurrectOnTile(_targetTile)) return false;
		if (!_targetTile.IsEmpty) return false;
		// A soul-ripped husk rose once already - there is no soul left in
		// the shell to tear back (3.3.46, master's order: killed converts
		// must stay down; Raise Dead refuses their corpses)
		if (_targetTile.Properties.has("Corpse"))
		{
			local corpse = _targetTile.Properties.get("Corpse");
			if (corpse != null && ("NecroNoRaise" in corpse) && corpse.NecroNoRaise) return false;
		}
		return true;
	}

	function onUse( _user, _targetTile )
	{
		// Errors are refunded instead of being let loose on the script VM
		// mid-battle (a hard error here can break UI state for the session).
		try
		{
			::NecroOrigin.playRaiseEffects(this, _user, _targetTile, "raises the dead");
			local entity = ::NecroOrigin.resurrectAsThrall(_user, _targetTile);
			if (entity == null) return false;
			::NecroOrigin.applyTemporaryBonuses(_user, entity);
			// the shell climbs out of its grave ONLY now that it wears the
			// full thrall package (3.3.48 - mutations mid-rise made it
			// reassemble in pieces in the air)
			try { entity.riseFromGround(); } catch (e) {}
			return true;
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] raise dead error: " + e);
			return false;
		}
	}
});
