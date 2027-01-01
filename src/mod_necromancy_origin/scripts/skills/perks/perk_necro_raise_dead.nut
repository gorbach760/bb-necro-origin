this.perk_necro_raise_dead <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroRaiseDead);
	}

	function onAdded()
	{
		if (!this.m.Container.hasActive(::Legends.Active.NecroRaiseDead))
			::Legends.Actives.grant(this, ::Legends.Active.NecroRaiseDead);
	}

	function onRemoved()
	{
		::Legends.Actives.remove(this, ::Legends.Active.NecroRaiseDead);
	}
});
