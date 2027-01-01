// ---------------------------------------------------------------------------
// Drilled - the grave could not beat the formation out of this one.
// PLACEHOLDER (3.3.35): the master designed the art and the name, the
// rules effect is still on his drawing board - the trait does nothing but
// exist in the files until then. Nothing grants it yet.
// ---------------------------------------------------------------------------
this.necro_drilled_trait <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "traits.necro_drilled";
		this.m.Name = "Drilled";
		this.m.Description = "Old habits die hard - and this one did not die at all. The drills of the parade ground still march somewhere behind those clouded eyes.";
		this.m.Icon = "skills/necro_drilled.png";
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
