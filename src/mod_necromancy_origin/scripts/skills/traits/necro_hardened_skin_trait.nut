// ---------------------------------------------------------------------------
// Hardened Skin - signature memory of a risen southern ASSASSIN (3.3.26;
// 3.3.28, master's order: PERMANENTLY BOUND BROTHERS ONLY - temporary
// thralls wear no craft). The desert's knives never wrote their names on
// this hide - arrows and bolts find it just as thankless: 35% less damage
// from any ranged attack, applied to the total (armor and flesh alike -
// one clean number, as ordered).
// ---------------------------------------------------------------------------
this.necro_hardened_skin_trait <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "traits.necro_hardened_skin";
		this.m.Name = "Hardened Skin";
		this.m.Description = "Wind-thrown steel never meant much to this man in life, and the grave only taught the skin more stubbornness. Arrows, bolts and slingstones glance off it like rain off sunbaked rock.";
		// the designer's own art, updated stock-style icon (3.3.26)
		this.m.Icon = "skills/necro_hardened_skin.png";
		// NOTE: no IconMini - loose PNG files can never become topbar mini
		// brushes (those live only inside compiled .brush atlases)
		this.m.Type = this.Const.SkillType.Trait | this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = true; // the brother carries his memory in the save
		this.m.IsHidden = false;
	}

	function getTooltip()
	{
		local pos = ::Const.UI.Color.PositiveValue;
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
				icon = "ui/icons/ranged_defense.png",
				text = "Takes [color=" + pos + "]35%[/color] less damage from ranged weapons"
			}
		];
	}

	// any projectile - the blanket isRanged() of the attack skill covers
	// arrows, bolts, stakes, slingstones, thrown steel and handgonne shot
	function onBeforeDamageReceived( _attacker, _skill, _hitInfo, _properties )
	{
		if (_skill == null) return;
		if (!_skill.isRanged()) return;
		_properties.DamageReceivedTotalMult *= 0.65;
	}
});
