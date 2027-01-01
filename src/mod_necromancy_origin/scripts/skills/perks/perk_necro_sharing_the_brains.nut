// Tier 7: Sharing the Brains. Everything it does is applied at raise time
// (see ::NecroOrigin.applySharingTheBrains in core.nut): a per-thrall flag
// for the armed-bite gate in the zombie_bite hook, battle drill skills +
// AI behaviors for shield/rotation/footwork, and ranged weapons for the
// ones who carried bows or crossbows in life.
this.perk_necro_sharing_the_brains <- this.inherit("scripts/skills/skill", {
	m = {},
	function create()
	{
		::Legends.Perks.onCreate(this, ::Legends.Perk.NecroSharingTheBrains);
	}

});
