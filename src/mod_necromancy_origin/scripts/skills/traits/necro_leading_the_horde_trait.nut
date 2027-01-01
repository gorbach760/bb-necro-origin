// ---------------------------------------------------------------------------
// Leading the Horde - the ROSTER-SIDE trait of a permanently resurrected
// standard bearer. Same banner, gentler grip: it rallies only the DEAD on
// the company payroll (3.3.25), granting Unnatural Cohesion (+3% instead
// of +5%) to risen brothers - brothers wearing the "Risen" trait - within
// 5 tiles. Living brothers hear nothing, and the risen brother's own
// temporary thralls answer to nobody - in life this banner spoke to the
// sworn men of the line, in death it still does.
// The trait itself carries no numbers - the actual +3% lives on the
// cohesion effect each recipient gets from ::NecroOrigin.refreshHordeAuras.
// ---------------------------------------------------------------------------
this.necro_leading_the_horde_trait <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "traits.necro_leading_the_horde";
		this.m.Name = "Leading the Horde";
		this.m.Description = "The standard never falls - while it is held high. It once gathered the sworn men of a noble house - now, for as long as the cloth stays in the bearer's hands, it gathers the risen dead of the company that dared bind it; the living hear nothing.";
		this.m.Icon = "skills/necro_leading_the_horde.png";
		// see necro_leading_the_horde_effect: mini brushes must come from a
		// compiled atlas - borrowing Legends' legion command standard
		this.m.IconMini = "legend_status_effect_legion_command_mini";
		this.m.Type = this.Const.SkillType.Trait | this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = true; // lives on a roster brother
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
				icon = "ui/icons/melee_damage.png",
				text = "Risen brothers within [color=" + pos + "]5[/color] tiles gain Unnatural Cohesion: [color=" + pos + "]+3%[/color] melee damage for each risen brother surrounding the same foe"
			},
			{
				id = 11,
				type = "text",
				icon = "ui/tooltips/warning.png",
				text = "Only while the Noble Standard is held in the bearer's hands - bag or drop it and the rhythm dies"
			}
		];
	}

	function onAdded()
	{
		::NecroOrigin.refreshHordeAuras();
	}

	function onTurnStart()
	{
		::NecroOrigin.refreshHordeAuras();
	}

	function onMovementFinished()
	{
		::NecroOrigin.refreshHordeAuras();
	}

	function onRemoved()
	{
		::NecroOrigin.refreshHordeAuras();
	}
});
