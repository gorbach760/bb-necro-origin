// ---------------------------------------------------------------------------
// Soul Rip (tier 5 perk, 3.3.36): tear 95% of a human enemy's MAXIMUM
// hitpoints out of their body, paying 80% of the caster's CURRENT hitpoints
// in blood. Range 1 (a touch rite), 9 AP / 60 Fatigue. The skill never
// kills: a victim that would drop to 0 or less does NOT fall - no corpse,
// no raise - it TURNS on the spot into a zombie thrall under the player's
// control (witch-charm style faction flip, but permanent and zombified),
// keeping every skill it had in life with -20% to all attributes but Hitpoints (3.3.45)
// (necro_soul_ripped_effect). Sounds are vanilla necromancer placeholders -
// the master will record his own.
// ---------------------------------------------------------------------------
this.necro_soul_rip_skill <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Actives.onCreate(this, ::Legends.Active.NecroSoulRip);
		this.m.Description = "Rip the soul from an adjacent human enemy, tearing away 95% of their maximum hitpoints and paying 80% of your own current hitpoints in blood. A victim reduced to nothing does not die - it turns into a zombie thrall under your control, keeping its skills and a risen thrall's health, but losing 20% of its other attributes. The body never falls and cannot be raised again.";
		// the master's own art (3.3.36)
		this.m.Icon = "skills/necro_soul_rip_active.png";
		this.m.IconDisabled = "skills/necro_soul_rip_active_bw.png";
		// the overhead icon stays the engine's own (3.3.47): the custom
		// brushes/necro_skills.brush experiment (3.3.44) snubbed - the
		// engine silence-reads sprites by a name hash we never cracked,
		// master's verdict after a cast: blank overhead, so back to the
		// raise-undead overlay and the brush files are gone from the zip
		this.m.Overlay = "active_26";
		// the master's own recording, EVERY cast, even when the victim only
		// takes the wound without turning (3.3.47)
		this.m.SoundOnUse = [
			"sounds/enemies/necro_soul_rip_use_01.wav"
		];
		this.m.Type = this.Const.SkillType.Active;
		this.m.Order = this.Const.SkillOrder.UtilityTargeted + 28;
		this.m.IsSerialized = false;
		this.m.IsActive = true;
		this.m.IsTargeted = true;
		this.m.IsTargetingActor = true;
		this.m.IsVisibleTileNeeded = false;
		this.m.IsStacking = false;
		this.m.IsAttack = false;
		this.m.IsIgnoredAsAOO = true;
		this.m.IsDoingForwardMove = false;
		this.m.ActionPointCost = 9;
		this.m.FatigueCost = 60;
		this.m.MinRange = 1;
		this.m.MaxRange = 1;
		// Same fix as Permanent Resurrection: without this the base skill
		// rejects targets on a different terrain level ("Invalid target").
		this.m.MaxLevelDifference = 4;
	}

	// One rip per battle per necromancer (3.3.44, master's order) - mirrors
	// Permanent Resurrection's PermUsedThisCombat, reset in the same
	// onBattleEnded hook.
	function isUsedThisCombat()
	{
		local actor = this.getContainer().getActor();
		return actor != null && (actor.getID() in ::NecroOrigin.SoulRipUsedThisCombat);
	}

	function isUsable()
	{
		return this.skill.isUsable() && !this.isUsedThisCombat();
	}

	function getTooltip()
	{
		local ret = this.getDefaultUtilityTooltip();
		ret.push({
			id = 9,
			type = "text",
			icon = "ui/icons/special.png",
			text = this.isUsedThisCombat()
				? "[color=" + this.Const.UI.Color.NegativeValue + "]Already used this battle[/color]"
				: "Can be used once per battle"
		});
		return ret;
	}

	// Adjacent living human enemies only - the risen table doubles as the
	// mod's own maintained list of "human" entity types.
	function onVerifyTarget( _originTile, _targetTile )
	{
		if (!this.skill.onVerifyTarget(_originTile, _targetTile)) return false;
		if (!_targetTile.IsOccupiedByActor) return false;

		local target = _targetTile.getEntity();
		if (target == null || !target.isAlive()) return false;
		if (target.isAlliedWith(this.getContainer().getActor())) return false;
		if (!::NecroOrigin.isSoulRipHuman(target)) return false;
		return true;
	}

	function onUse( _user, _targetTile )
	{
		// Errors are refunded instead of being let loose on the script VM
		// mid-battle (a hard error here can break UI state for the session).
		try
		{
			local target = _targetTile.getEntity();
			if (target == null) return false;

			// the blood price first: 80% of the caster's CURRENT hitpoints
			// (can never self-kill - 20% of current always remains)
			local cur = _user.getHitpoints();
			local selfDmg = this.Math.floor(cur * 0.8);
			if (selfDmg > 0)
			{
				_user.setHitpoints(this.Math.max(1, cur - selfDmg));
				_user.setDirty(true);
			}

			::NecroOrigin.playSoulRipEffects(this, _user, _targetTile);

			// the rip: 95% of the victim's MAXIMUM hitpoints, no armor,
			// no hitchance - a soul does not dodge
			local dmg = this.Math.floor(target.getHitpointsMax() * 0.95);
			local left = target.getHitpoints() - dmg;

			if (left > 0)
			{
				// the victim endures, gutted but still his own man - and it
				// HURT (3.3.38): his own damage grunt, the hit shake and the
				// wound decal, exactly like any damage ever taken
				target.setHitpoints(left);
				target.setDirty(true);
				try { target.playSound(::Const.Sound.ActorEvent.DamageReceived, ::Const.Sound.Volume.Actor, 1.0); } catch (e) {}
				try { target.onUpdateInjuryLayer(); } catch (e) {}
				try { ::Tactical.getShaker().shake(target, _user.getTile(), 2); } catch (e) {}
				if (_targetTile.IsVisibleForPlayer)
					::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(target) + " clings to the last scraps of a torn soul");
			}
			else
			{
				// 0 or less: NO death, NO corpse - the body turns instead
				::NecroOrigin.convertToThrall(_user, target);
				if (_targetTile.IsVisibleForPlayer)
					::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(target) + "'s soul is ripped away - the husk rises as a thrall");
			}
			::NecroOrigin.SoulRipUsedThisCombat[_user.getID()] <- true;
			return true;
		}
		catch (e)
		{
			::logWarning("[NecroOrigin] soul rip error: " + e);
			return false;
		}
	}
});
