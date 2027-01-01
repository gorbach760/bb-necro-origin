// ---------------------------------------------------------------------------
// Barbarian Rotation (3.3.35) - a risen barbarian's muscle memory of the
// northern swap. Behavior is a straight copy of vanilla Barbarian Fury
// (switch places with an adjacent ally, once per turn, 3 AP / 5 Fatigue,
// ignores zones of control); only identity and art are ours for now. The
// master will tune the rules later and voice it with his own sounds - the
// vanilla barbarian calls below are placeholders he intends to replace.
// Nothing grants this skill yet.
// ---------------------------------------------------------------------------
this.necro_barbarian_rotation_skill <- this.inherit("scripts/skills/actives/barbarian_fury_skill", {
	m = {},

	function create()
	{
		this.barbarian_fury_skill.create();
		this.m.ID = "actives.necro_barbarian_rotation";
		this.m.Name = "Barbarian Rotation";
		this.m.Description = "The wild ones traded places mid-charge without breaking stride. Death only made the habit quieter.";
		this.m.Icon = "skills/necro_barbarian_rotation.png";
		this.m.IconDisabled = "skills/necro_barbarian_rotation_bw.png";
		// Overlay stays the vanilla barbarian fury brush - custom overlays can
		// never come from loose png files, they live in compiled .brush
		// atlases only.
		this.m.Overlay = "active_175";
		// PLACEHOLDER: inherited dlc4 barbarian_fury_*.wav calls, to be
		// replaced by the master's own recordings.
	}
});
