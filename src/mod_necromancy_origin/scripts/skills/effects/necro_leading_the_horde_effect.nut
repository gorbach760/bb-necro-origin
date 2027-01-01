// ---------------------------------------------------------------------------
// Leading the Horde - the STANDARD BEARER aura of the horde, for AWAKENED
// masters only (3.3.27, master's order): the field effect is granted to a
// resurrected standard bearer only when the necromancer has tier-6
// Lingering Memory (3.3.27, master's order, superseding the 3.3.22
// default) - and speaks only while the Noble Standard is held in both
// hands (3.3.24). Every TEMPORARY thrall fighting within 5 tiles of it
// then receives Unnatural Cohesion. Risen brothers (permanent
// resurrection) count as brothers, not thralls - they answer to the
// roster-side trait of the same name instead, ungated as usual.
// The aura itself carries no numbers - the actual +5% lives on the
// cohesion effect each recipient gets from ::NecroOrigin.refreshHordeAuras.
// ---------------------------------------------------------------------------
this.necro_leading_the_horde_effect <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "effects.necro_leading_the_horde";
		this.m.Name = "Leading the Horde";
		this.m.Description = "The standard never falls - while it is held high. Every temporary thrall within 5 tiles marches to the banner's rhythm for as long as the bearer grips the cloth in both hands.";
		this.m.Icon = "skills/necro_leading_the_horde.png";
		// 3.3.19: custom loose PNG can never be a mini brush - brushes live
		// only inside compiled .brush atlases (NgGH/Legends ship those,
		// built with the SDK brush tool). The big icon above loads by path
		// and shows fine; the topbar mini borrows a REAL Legends brush -
		// 3.3.21: "perk_42_mini" turned out not to exist (92 Unknown Brush
		// warnings a battle), the legion command standard does.
		this.m.IconMini = "legend_status_effect_legion_command_mini";
		this.m.Type = this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.First;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = false; // temporary thralls never leave the battle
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
				text = "Temporary thralls within [color=" + pos + "]5[/color] tiles gain Unnatural Cohesion: [color=" + pos + "]+5%[/color] melee damage for each temporary thrall surrounding the same foe"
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
