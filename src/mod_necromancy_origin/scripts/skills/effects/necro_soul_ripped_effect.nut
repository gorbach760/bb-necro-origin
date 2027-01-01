// ---------------------------------------------------------------------------
// Soul-Ripped (3.3.36): the Mark of a Soul Rip conversion. The husk keeps
// every skill it had in life, but every attribute runs at -20%. Removed
// after battle together with the thrall itself.
// ---------------------------------------------------------------------------
this.necro_soul_ripped_effect <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "effects.necro_soul_ripped";
		this.m.Name = "Soul-Ripped";
		this.m.Description = "This husk's soul was torn out and its body bound to the necromancer's will. It remembers everything it knew in life, but the grave has dulled every cord of its being.";
		// the master's own art - the skill that left the mark
		this.m.Icon = "skills/necro_soul_rip_active.png";
		// NOTE: no IconMini - loose PNG files can never become topbar mini
		// brushes (those live only inside compiled .brush atlases)
		this.m.Type = this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = true;
		this.m.IsSerialized = false;
		this.m.IsHidden = false;
	}

	function getTooltip()
	{
		local neg = ::Const.UI.Color.NegativeValue;
		return [
			{
				id = 1,
				type = "title",
				text = this.getName()
			},
			{
				id = 2,
				type = "description",
				text = this.getDescription()
			},
			{
				id = 10,
				type = "text",
				icon = "ui/icons/health.png",
				text = "[color=" + neg + "]-20%[/color] to all attributes except Hitpoints"
			},
			{
				id = 11,
				type = "text",
				icon = "ui/icons/damage_received.png",
				text = "Immune to injuries, bleeding and poison, as the walking dead are"
			},
			{
				id = 12,
				type = "text",
				icon = "ui/icons/morale.png",
				text = "Knows no fear and takes no morale checks, as the walking dead do"
			},
			{
				id = 13,
				type = "text",
				icon = "ui/icons/fatigue.png",
				text = "Builds no fatigue, and its strikes sap breath double, as the walking dead do"
			}
		];
	}

	// one clean multiplier per attribute, exactly as ordered - plus the
	// raised-zombie protection package (3.3.38, master's order: the convert
	// must resist injuries, bleed and poison, fear nothing and see in the
	// night like any thrall that rose from the dead).
	// NOTE (3.3.45, master's review): Hitpoints are NOT dulled. The husk
	// stands with the same HP bar a Raise Dead thrall would (the risen
	// zombie base is handed to it at conversion), so this effect leaves
	// _properties.Hitpoints untouched on purpose.
	function onUpdate( _properties )
	{
		_properties.BraveryMult *= 0.8;
		_properties.StaminaMult *= 0.8;
		_properties.MeleeSkillMult *= 0.8;
		_properties.RangedSkillMult *= 0.8;
		_properties.MeleeDefenseMult *= 0.8;
		_properties.RangedDefenseMult *= 0.8;
		_properties.InitiativeMult *= 0.8;
		_properties.IsAffectedByInjuries = false;
		_properties.IsImmuneToBleeding = true;
		_properties.IsImmuneToPoison = true;
		_properties.IsAffectedByNight = false;
		_properties.IsAffectedByFleeingAllies = false;
		_properties.IsAffectedByDyingAllies = false;
		_properties.MoraleEffectMult *= 0.0;
		// the husk tires like the walking dead, not like a man (3.3.47,
		// master's order): no fatigue ever mounts - blows, sprints and
		// skills all cost it nothing (FatigueEffectMult is THE multiplier
		// behind every fatigue gain in actor.nut, and the risen zombie
		// tables ride it at zero) - and its own strikes sap breath double,
		// the very rate zombie_player stamps onto every raised thrall
		_properties.FatigueEffectMult = 0.0;
		_properties.FatigueDealtPerHitMult = 2.0;
	}

	function onAdded()
	{
		local actor = this.getContainer().getActor();
		if (actor == null) return;
		actor.getFlags().set("zombie_minion", true);
		try { actor.setMoraleState(::Const.MoraleState.Ignore); } catch (e) {}
		try { actor.m.BloodType = ::Const.BloodType.Dark; } catch (e) {}
	}
});
