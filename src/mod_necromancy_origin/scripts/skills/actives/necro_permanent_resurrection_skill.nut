// Tier 3: bind an ALREADY RAISED thrall to the company for good (5 AP / 60
// Fatigue, once per battle, human thralls only). All the heavy lifting -
// identity, stats of the living version, equipment, champion status - lives
// in ::NecroOrigin.bindThrallPermanently (core.nut), which rebuilds the unit
// from the record captured at its death, never from the generic zombie it
// became on the field.
this.necro_permanent_resurrection_skill <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Actives.onCreate(this, ::Legends.Active.NecroPermanentResurrection);
		this.m.Description = "Bind one of your risen thralls to your banner for good. It keeps the gear it still carries and the trade it knew in life - only its warmth is gone.";
		// Our own copies of the art with a green frame (tools/green_frame.py),
		// so the origin's skills are not confused with the donor skills.
		this.m.Icon = "skills/necro_perm_res_active.png";
		this.m.IconDisabled = "skills/necro_perm_res_active_bw.png";
		this.m.Overlay = "active_26";
		this.m.SoundOnHit = [
			"sounds/enemies/necromancer_01.wav",
			"sounds/enemies/necromancer_02.wav",
			"sounds/enemies/necromancer_03.wav"
		];
		this.m.Type = this.Const.SkillType.Active;
		this.m.Order = this.Const.SkillOrder.UtilityTargeted + 27;
		this.m.IsSerialized = false;
		this.m.IsActive = true;
		this.m.IsTargeted = true;
		this.m.IsTargetingActor = true;
		this.m.IsVisibleTileNeeded = false;
		this.m.IsStacking = false;
		this.m.IsAttack = false;
		this.m.IsIgnoredAsAOO = true;
		this.m.ActionPointCost = 5;
		this.m.FatigueCost = 60;
		this.m.MinRange = 1;
		this.m.MaxRange = 4;
		// Without this the base skill rejects any target standing on a different
		// terrain level ("Invalid target"). Both of Legends' own necromancer
		// skills set it to 4.
		this.m.MaxLevelDifference = 4;
	}

	function getTooltip()
	{
		local ret = [
			{ id = 1, type = "title", text = this.getName() },
			{ id = 2, type = "description", text = this.getDescription() },
			{ id = 3, type = "text", text = this.getCostString() },
			{
				id = 9,
				type = "text",
				icon = "ui/icons/special.png",
				text = "Target must be one of your own risen thralls - raise a human corpse with Raise Dead first"
			}
		];
		ret.push({
			id = 10,
			type = "text",
			icon = "ui/icons/special.png",
			text = this.isUsedThisCombat()
				? "[color=" + this.Const.UI.Color.NegativeValue + "]Already used this battle[/color]"
				: "Can be used on one thrall per battle"
		});
		if (!::NecroOrigin.hasRosterSpace())
			ret.push({ id = 11, type = "text", icon = "ui/icons/warning.png",
				text = "[color=" + this.Const.UI.Color.NegativeValue + "]No room in the company[/color]" });
		return ret;
	}

	function isUsedThisCombat()
	{
		local actor = this.getContainer().getActor();
		return actor != null && (actor.getID() in ::NecroOrigin.PermUsedThisCombat);
	}

	function isUsable()
	{
		return this.skill.isUsable() && !this.isUsedThisCombat() && ::NecroOrigin.hasRosterSpace();
	}

	function onVerifyTarget( _originTile, _targetTile )
	{
		if (!::NecroOrigin.hasRosterSpace() || !this.skill.onVerifyTarget(_originTile, _targetTile))
		{
			::NecroOrigin.debugTarget("base skill check failed");
			return false;
		}

		if (!_targetTile.IsOccupiedByActor)
		{
			::NecroOrigin.debugTarget("tile has no actor");
			return false;
		}

		local target = _targetTile.getEntity();
		if (target == null || !target.isAlive())
		{
			::NecroOrigin.debugTarget("target null or dead");
			return false;
		}

		local user = this.getContainer().getActor();
		if (!user.isAlliedWith(target))
		{
			::NecroOrigin.debugTarget("target is not allied");
			return false;
		}

		if (!target.getFlags().has("NecroTemporaryThrall"))
		{
			::NecroOrigin.debugTarget("target is not a raised thrall");
			return false;
		}

		if (!::NecroOrigin.isHumanThrall(target))
		{
			local t = target.getFlags().has("NecroSourceType") ? target.getFlags().getAsInt("NecroSourceType") : -1;
			::NecroOrigin.debugTarget("thrall is not a bindable human, type=" + t);
			return false;
		}

		return true;
	}

	// Vanilla debits AP and fatigue before onUse. Restore the exact values
	// (including modifiers) if the engine or a third-party hook vetoes binding.
	function use( _targetTile, _forFree = false )
	{
		local user = this.getContainer().getActor();
		local ap = user.getActionPoints(), fatigue = user.getFatigue();
		local ok = this.skill.use(_targetTile, _forFree);
		if (!ok && !_forFree)
		{
			if (user.getActionPoints() != ap) user.setActionPoints(ap);
			if (user.getFatigue() != fatigue) user.setFatigue(fatigue);
		}
		return ok;
	}

	function onUse( _user, _targetTile )
	{
		try
		{
			if (this.isUsedThisCombat() || !::NecroOrigin.bindThrallPermanently(_user, _targetTile.getEntity())) return false;
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] permanent resurrection error: " + e);
			return false;
		}
		::NecroOrigin.PermUsedThisCombat[_user.getID()] <- true;
		try { ::NecroOrigin.playRaiseEffects(this, _user, _targetTile, "binds a thrall for good"); }
		catch (e) { ::logWarning("[NecroOrigin] binding visuals: " + e); }
		return true;
	}
});
