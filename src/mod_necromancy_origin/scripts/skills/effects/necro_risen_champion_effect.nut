// ---------------------------------------------------------------------------
// The Champion effect of permanently risen brothers who were champions in
// life. The vanilla champion_racial has an EMPTY name and description on
// brothers (players were never meant to see it - NgGH's fake champion and
// their create-hook exist precisely because of that), and it is unsure
// about its own serialisation. This effect shows properly in the roster and
// survives save/load, while using the exact numbers of Legends' champion
// racial (mod_legends/hooks/skills/racial/champion_racial.nut).
// It KEEPS the vanilla ID "racial.champion", so everything that looks for
// champions by that ID (our own death hook, other mods) still sees it.
// ---------------------------------------------------------------------------
this.necro_risen_champion_effect <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "racial.champion";
		this.m.Name = "Champion";
		this.m.Description = "The toughest among the strongest, and death has changed nothing about that.";
		this.m.Icon = "skills/status_effect_108.png"; // same brush as the vanilla champion racial (exists in base gfx)
		this.m.IconMini = "status_effect_108_mini";
		this.m.Type = this.Const.SkillType.Racial | this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = true;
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
				id = 7,
				type = "text",
				icon = "ui/icons/bravery.png",
				text = "[color=" + pos + "]+50%[/color] Resolve"
			},
			{
				id = 8,
				type = "text",
				icon = "ui/icons/fatigue.png",
				text = "[color=" + pos + "]+50%[/color] Max Fatigue"
			},
			{
				id = 9,
				type = "text",
				icon = "ui/icons/melee_skill.png",
				text = "[color=" + pos + "]+15%[/color] Melee Skill"
			},
			{
				id = 10,
				type = "text",
				icon = "ui/icons/ranged_skill.png",
				text = "[color=" + pos + "]+15%[/color] Ranged Skill"
			},
			{
				id = 11,
				type = "text",
				icon = "ui/icons/initiative.png",
				text = "[color=" + pos + "]+15%[/color] Initiative"
			},
			{
				id = 12,
				type = "text",
				icon = "ui/icons/melee_defense.png",
				text = "[color=" + pos + "]+25%[/color] Melee Defense"
			},
			{
				id = 13,
				type = "text",
				icon = "ui/icons/ranged_defense.png",
				text = "[color=" + pos + "]+25%[/color] Ranged Defense"
			},
			{
				id = 14,
				type = "text",
				icon = "ui/icons/health.png",
				text = "[color=" + pos + "]+35%[/color] Hitpoints"
			}
		];
	}

	function onUpdate( _properties )
	{
		// Legends' champion_racial numbers - WITHOUT the conditional
		// "battle-hardened" second stage (extra +25% defenses or +35% HP).
		// Stacked on top of the risen's own trait that was far too much.
		_properties.BraveryMult *= 1.5;
		_properties.StaminaMult *= 1.5;
		_properties.MeleeSkillMult *= 1.15;
		_properties.RangedSkillMult *= 1.15;
		_properties.MeleeDefenseMult *= 1.25;
		_properties.RangedDefenseMult *= 1.25;
		_properties.InitiativeMult *= 1.15;
		_properties.HitpointsMult *= 1.35;
	}
});
