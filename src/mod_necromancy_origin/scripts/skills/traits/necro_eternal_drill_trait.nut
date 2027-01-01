// ---------------------------------------------------------------------------
// Eternal Drill - death is no excuse to fall out of line. EVER.
// PLACEHOLDER (3.3.35): the master designed the art and the name, the
// rules effect is still on his drawing board - the trait does nothing but
// exist in the files until then. Nothing grants it yet.
// ---------------------------------------------------------------------------
this.necro_eternal_drill_trait <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "traits.necro_eternal_drill";
		this.m.Name = "Eternal Drill";
		this.m.Description = "The drill sergeant's voice outlives the drill sergeant. And the recruit. And the grave both were buried in.";
		this.m.Icon = "skills/necro_eternal_drill.png";
		this.m.Type = this.Const.SkillType.Trait | this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = true;
		this.m.IsHidden = false;
	}

	function getTooltip()
	{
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
			}
		];
	}
});
