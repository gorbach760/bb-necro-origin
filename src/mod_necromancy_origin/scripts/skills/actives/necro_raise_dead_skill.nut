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
		return this.skill.onVerifyTarget(_originTile, _targetTile) && ::NecroOrigin.canRaiseTile(_targetTile);
	}

	function use( _targetTile, _forFree = false )
	{
		return ::NecroOrigin.useRitual(this, _targetTile, _forFree);
	}

	function onUse( _user, _targetTile )
	{
		local entity = null;
		try { entity = ::NecroOrigin.resurrectAsThrall(_user, _targetTile); }
		catch (e) { ::logWarning("[NecroOrigin] raise dead error: " + e); }
		if (entity == null) return false;
		try { ::NecroOrigin.playRaiseEffects(this, _user, _targetTile, "raises the dead"); }
		catch (e) { ::logWarning("[NecroOrigin] raise visuals: " + e); }
		::NecroOrigin.finishRise(_user, entity);
		return true;
	}
});
