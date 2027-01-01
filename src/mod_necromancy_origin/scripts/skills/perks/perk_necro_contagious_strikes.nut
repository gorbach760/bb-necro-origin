// Tier 7: Contagious Strikes. The perk itself is a marker - the heavy
// lifting is split in two:
//   * bites of TEMPORARY thralls can poison (necro_contagion_effect, granted
//     at raise time in ::NecroOrigin.applyTemporaryBonuses)
//   * anyone slain by a temporary thrall rises as a temporary thrall at the
//     start of the next round (tracked in hooks/necro_hooks.nut onDeath,
//     processed by ::NecroOrigin.processContagionRound on the round change)
this.perk_necro_contagious_strikes <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		this.m.ID = "perk.necro_contagious_strikes";
		this.m.Name = this.Const.Strings.PerkName.NecroContagiousStrikes;
		this.m.Description = this.Const.Strings.PerkDescription.NecroContagiousStrikes;
		this.m.Icon = "ui/perks/necro_contagious_circle.png";
		this.m.IconMini = "reclamation_circle_mini";
		this.m.Type = this.Const.SkillType.Perk;
		this.m.Order = this.Const.SkillOrder.Perk;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsHidden = false;
	}
});
