this.perk_necro_soul_rip <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroSoulRip);
	}

	function onAdded()
	{
		if (!this.m.Container.hasActive(::Legends.Active.NecroSoulRip))
			::Legends.Actives.grant(this, ::Legends.Active.NecroSoulRip);
	}

	function onRemoved()
	{
		::Legends.Actives.remove(this, ::Legends.Active.NecroSoulRip);
	}
});
