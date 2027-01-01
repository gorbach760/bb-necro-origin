// ---------------------------------------------------------------------------
// Unnatural Cohesion - granted per-recipient by the Leading the Horde aura
// (::NecroOrigin.refreshHordeAuras decides who is close enough to a banner
// and tunes the two parameters below). The dead answer the dead (3.3.25):
//   thrall mode  (BrothersOnly=false, Rate=0.05): worn by and counting
//                 TEMPORARY THRALLS only
//   brother mode (BrothersOnly=true,  Rate=0.03): worn by and counting
//                 RISEN BROTHERS only (the "Risen" trait is the mark)
// Strength in Numbers logic, as ordered: melee blows at an enemy gain +Rate
// total damage for each eligible ally already surrounding that enemy. The
// attacker itself counts too - it IS one more of the horde in that ring.
// ---------------------------------------------------------------------------
this.necro_unnatural_cohesion_effect <- this.inherit("scripts/skills/skill", {
	m = {
		Rate = 0.05,
		BrothersOnly = false
	},

	function create()
	{
		this.m.ID = "effects.necro_unnatural_cohesion";
		this.m.Name = "Unnatural Cohesion";
		this.m.Description = "The horde moves as one - every other one of its own pressed against the same foe guides its hand.";
		this.m.Icon = "skills/necro_unnatural_cohesion.png";
		// see necro_leading_the_horde_effect: mini brushes must come from a
		// compiled atlas - borrowing Legends' Band of Brothers brush (the
		// mod always runs with Legends, so the brush is guaranteed there)
		this.m.IconMini = "band_of_brothers_mini";
		this.m.Type = this.Const.SkillType.StatusEffect;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = true;  // a battle-aura, nothing to save
		this.m.IsSerialized = false;
		this.m.IsHidden = false;
	}

	function getTooltip()
	{
		local pos = ::Const.UI.Color.PositiveValue;
		local pct = this.Math.round(this.m.Rate * 100.0);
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
				text = "[color=" + pos + "]+" + pct + "%[/color] melee damage for each " + (this.m.BrothersOnly ? "risen brother" : "temporary thrall") + " surrounding the same foe"
			}
		];
	}

	// How many eligible allies ring the target? (the attacker itself is one
	// more of the horde in that ring and counts as well)
	function countCompany( _targetTile )
	{
		local actor = this.getContainer().getActor();
		local allied = actor.getAlliedFactions();
		if (allied == null) allied = [];
		if (allied.find(actor.getFaction()) == null) allied.push(actor.getFaction());

		local count = 0;
		for (local i = 0; i < 6; i = i + 1)
		{
			if (!_targetTile.hasNextTile(i)) continue;
			local nt = _targetTile.getNextTile(i);
			if (nt == null || !nt.IsOccupiedByActor) continue;

			local oe = nt.getEntity();
			if (oe == null) continue;

			local ok = true;
			try { ok = oe.isAlive() && allied.find(oe.getFaction()) != null; } catch (e) { ok = false; }
			if (!ok) continue;

			if (this.m.BrothersOnly)
			{
				// 3.3.25: only the bound count - a "brother" in the ring is
				// one wearing the Risen trait, not any man on the payroll
				local pc = false;
				try { pc = oe.isPlayerControlled() && !oe.getFlags().has("NecroTemporaryThrall") && oe.getSkills().hasSkill("effects.necro_undead_penalty"); } catch (e) { pc = false; }
				if (pc) count = count + 1;
			}
			else
			{
				local th = false;
				try { th = oe.getFlags().has("NecroTemporaryThrall"); } catch (e) { th = false; }
				if (th) count = count + 1;
			}
		}
		return count;
	}

	function onAnySkillUsed( _skill, _targetEntity, _properties )
	{
		if (_skill == null || _targetEntity == null) return;
		if (!_skill.isAttack() || _skill.isRanged()) return;

		local tile = null;
		try { tile = _targetEntity.getTile(); } catch (e) { tile = null; }
		if (tile == null) return;

		local count = this.countCompany(tile);
		if (count <= 0) return;
		_properties.DamageTotalMult += this.m.Rate * count;
	}
});
