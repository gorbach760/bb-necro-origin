this.perk_necro_grave_hardened <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroGraveHardened);
	}

});
