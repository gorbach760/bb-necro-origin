// ---------------------------------------------------------------------------
// One With the Sword - signature memory of a risen SWORDMASTER (3.3.26;
// 3.3.28, master's order: PERMANENTLY BOUND BROTHERS ONLY - temporary
// thralls wear no craft; 3.3.30 dial: 10% -> 15%, master's order). A
// solid slice of every melee blow slides past the armor exactly as it did
// when the blade was a living extension of the man - same mechanic as the
// Duelist perk (DamageDirectAdd), just gentler (Duelist itself is 25%).
// It converts damage to armor-ignoring, it never ADDS damage.
// ---------------------------------------------------------------------------
this.necro_one_with_the_sword_trait <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "traits.necro_one_with_the_sword";
		this.m.Name = "One With the Sword";
		this.m.Description = "The blade, the hand and the eye were never separate things - and death changed none of that. A part of every cut still finds the gap in the steel exactly where a living swordsman's would.";
		// the designer's own art, updated stock-style icon (3.3.26)
		this.m.Icon = "skills/necro_one_with_the_sword.png";
		// NOTE: no IconMini - loose PNG files can never become topbar mini
		// brushes (those live only inside compiled .brush atlases); an empty
		// mini simply shows nothing, like the roster-side Risen trait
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
				icon = "ui/icons/regular_damage.png",
				text = "[color=" + pos + "]15%[/color] of melee damage ignores armor"
			}
		];
	}

	// Duelist's mechanic, taken down a notch: convert a slice of the blow
	// into armor-ignoring damage. Melee only - the sword remembers the
	// sword, not the bowstring.
	function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		if (_skill == null) return;
		if (!_skill.isAttack() || _skill.isRanged()) return;
		_properties.DamageDirectAdd += 0.15;
	}
});
