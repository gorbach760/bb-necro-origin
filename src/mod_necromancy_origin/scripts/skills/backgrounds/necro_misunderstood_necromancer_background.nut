// ---------------------------------------------------------------------------
// The origin's own starting background: the necromancer run out of his home
// town (see the intro event). It inherits EVERYTHING from Legends'
// legend_necromancer_background - stats template, equipment, traits
// exclusions, face/hair sets, camp modifiers, description - and differs in
// exactly two things: the name shown in the character sheet and the dynamic
// perk tree, from which Legends' "Conduct Seance"
// (::Legends.Perk.LegendRaiseUndead, tier 7 of the Necromancy magic group)
// is pruned for good. The origin replaces that line with its own tier-2
// Raise Dead, so the séance icon must not squat the top tier of the tree.
//
// Doing it in the background CLASS (instead of pruning on the live brother)
// is what actually sticks: Legends rebuilds + re-merges the dynamic tree on
// every save/load (character_background.onDeserialize -> buildPerkTree ->
// rebuildPerkTree -> MergeDynamicPerkTree), so anything only deleted from
// the built tree used to crawl back after the first load if it still sat in
// m.PerkTreeDynamic. Here the private clone of the dynamic tree simply never
// contains the séance, so there is nothing left to re-merge.
//
// The shared global group tables (::Const.Perks.BasicNecroMagicTree etc.)
// are NOT touched - other necromancer backgrounds in the world (hires,
// mods, the Legends solo necro origin) keep their full trees.
// ---------------------------------------------------------------------------
this.necro_misunderstood_necromancer_background <- this.inherit("scripts/skills/backgrounds/legend_necromancer_background", {
	m = {},
	function create()
	{
		this.legend_necromancer_background.create();
		this.m.ID = "background.necro_misunderstood_necromancer";
		this.m.Name = "Misunderstood Necromancer";

		// Private copy of the dynamic perk tree with the séance pruned.
		// Groups are shared globals, so a group is replaced by a clone with
		// a new Tree, never edited in place.
		if (!(::Legends.Perk.LegendRaiseUndead != null)) return;
		if (this.m.PerkTreeDynamic == null) return;

		local seance = ::Legends.Perk.LegendRaiseUndead;
		local pruned = {};
		foreach (category, groups in this.m.PerkTreeDynamic)
		{
			if (typeof groups != "array")
			{
				pruned[category] <- groups;
				continue;
			}

			local newGroups = [];
			foreach (g in groups)
			{
				if (typeof g != "table" || !("Tree" in g) || g.Tree == null)
				{
					newGroups.push(g);
					continue;
				}

				local hasSeance = false;
				local newRows = [];
				foreach (row in g.Tree)
				{
					local newRow = [];
					foreach (p in row)
					{
						if (p == seance) { hasSeance = true; continue; }
						newRow.push(p);
					}
					newRows.push(newRow);
				}

				if (hasSeance)
				{
					local gNew = clone g;
					gNew.Tree = newRows;
					newGroups.push(gNew);
					::logInfo("[NecroOrigin] seance pruned from origin background group: " + g.ID);
				}
				else
				{
					newGroups.push(g);
				}
			}
			pruned[category] <- newGroups;
		}
		this.m.PerkTreeDynamic = pruned;
	}

	// After every build/rebuild (creation, save/load), make sure the origin
	// perks still sit in their pinned tiers - saves made while Legends'
	// addPerk did its <13 forward-search have them scattered over wrong rows.
	// NOTE: buildPerkTree itself is patched onto the Legends background
	// classes; if that patch is ever missing, this would throw - but then
	// the scenario could not build this character's tree either, so there
	// is no silent broken state here, only a loud one.
	function buildPerkTree()
	{
		local ret = this.legend_necromancer_background.buildPerkTree();
		if ("NecroOrigin" in getroottable())
			::NecroOrigin.repairOriginPerkRows(this);
		return ret;
	}
});
