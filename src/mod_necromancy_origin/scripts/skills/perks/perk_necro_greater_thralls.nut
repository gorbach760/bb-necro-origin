this.perk_necro_greater_thralls <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroGreaterThralls);
	}

});
