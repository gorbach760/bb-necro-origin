this.perk_necro_lingering_memory <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroLingeringMemory);
	}

});
