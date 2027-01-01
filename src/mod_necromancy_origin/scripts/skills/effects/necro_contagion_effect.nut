// ---------------------------------------------------------------------------
// Passive marker on TEMPORARY thralls while the necromancer has the
// Contagious Strikes perk: their blows poison living flesh, like a
// webknecht's bite. The rising-on-kill half of the perk lives in the death
// hook (an enemy slain by a temporary thrall is queued to rise next round).
// ---------------------------------------------------------------------------
this.necro_contagion_effect <- this.inherit("scripts/skills/skill", {
	m = {},

	function create()
	{
		this.m.ID = "effects.necro_contagion";
		this.m.Name = "Contagious Strikes";
		this.m.Description = "The taint drips from its jaws.";
		this.m.Type = this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Last;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsHidden = true;      // temp-only passive, no UI clutter
		this.m.IsSerialized = false; // thralls never leave the battle anyway
	}

	function onTargetHit( _skill, _targetEntity, _bodyPart, _damageInflictedHitpoints, _damageInflictedArmor )
	{
		if (_damageInflictedHitpoints == null || _damageInflictedHitpoints <= 0) return;
		if (_targetEntity == null || !_targetEntity.isAlive()) return;
		if (_targetEntity.getFlags().has("undead")) return; // no veins to carry it

		try
		{
			local poison = ::new("scripts/skills/effects/spider_poison_effect");
			if (poison == null) return;
			if (_targetEntity.getSkills().hasSkill(poison.getID())) return;
			_targetEntity.getSkills().add(poison);
		}
		catch (e) { ::logWarning("[NecroOrigin] contagion poison: " + e); }
	}
});
