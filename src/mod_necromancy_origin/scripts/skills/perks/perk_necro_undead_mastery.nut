this.perk_necro_undead_mastery <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroUndeadMastery);
	}

});
