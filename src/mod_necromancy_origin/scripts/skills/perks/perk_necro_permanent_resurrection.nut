this.perk_necro_permanent_resurrection <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroPermanentResurrection);
	}

	function onAdded()
	{
		if (!this.m.Container.hasActive(::Legends.Active.NecroPermanentResurrection))
			::Legends.Actives.grant(this, ::Legends.Active.NecroPermanentResurrection);
	}

	function onRemoved()
	{
		::Legends.Actives.remove(this, ::Legends.Active.NecroPermanentResurrection);
	}
});
