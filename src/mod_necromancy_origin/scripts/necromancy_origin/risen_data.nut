// ---------------------------------------------------------------------------
// The "risen" unit table: every human enemy type that can be bound to the
// company with Permanent Resurrection, together with its "Risen <Title>"
// background donor and its background icon.
//
//   Bg    - donor player-background (perk tree, camp modifiers, talents).
//           Structure copied from NgGH's Magic Concept charmed_units.nut and
//           extended with every human enemy Legends 19.4.17 adds.
//   Icon  - EntityType number of the battle-summary ("orientation") icon to
//           reuse for this risen brother. The files shipped in
//           gfx/ui/backgrounds/background_risen_<N>.png are those orientation
//           portraits with an undead green ring (same idea as the green /
//           red ledgers of NgGH's Magic Concept). -1 = no specific icon,
//           falls back to Legends' own background_zombie.png.
//
// Stats are NOT in this table on purpose: they are read at runtime from the
// game's own ::Const.Tactical.Actor.<EntityTypeKey> table via the actor data
// helpers in core.nut - the very same numbers the living version of the unit
// spawns with - then rolled with a +/-3 spread and reduced by the Risen
// trait (x0.8), exactly as requested.
// ---------------------------------------------------------------------------

// Table (not array) - EntityType numbers reach 188 and Squirrel arrays do
// not auto-resize on index assignment.
::NecroOrigin.RisenTable <- {};
::NecroOrigin.RisenTableBuilt <- false;

::NecroOrigin.addRisen <- function ( _entityTypeConst, _donorBackground, _icon )
{
	if (!(_entityTypeConst in ::Const.EntityType)) return;
	::NecroOrigin.RisenTable[::Const.EntityType[_entityTypeConst]] <- {
		Const = _entityTypeConst,
		Bg = _donorBackground,
		Icon = _icon
	};
}

::NecroOrigin.buildRisenTable <- function ()
{
	if (::NecroOrigin.RisenTableBuilt) return;
	::NecroOrigin.RisenTableBuilt = true;

	// -- Battle Brothers (vanilla) humans ------------------------------------
	this.addRisen("Necromancer",         "legend_necromancer_background", 0);
	this.addRisen("Militia",             "militia_background", 17);
	this.addRisen("MilitiaRanged",       "poacher_background", 18);
	this.addRisen("MilitiaVeteran",      "retired_soldier_background", 19);
	this.addRisen("MilitiaCaptain",      "retired_soldier_background", 20);
	this.addRisen("BountyHunter",        "sellsword_background", 21);
	this.addRisen("Peasant",             "farmhand_background", 22);
	this.addRisen("CaravanHand",         "caravan_hand_background", 23);
	this.addRisen("CaravanGuard",        "sellsword_background", 24);
	this.addRisen("Footman",             "legend_noble_shield", 26);
	this.addRisen("Greatsword",          "legend_noble_2h", 27);
	this.addRisen("Billman",             "beast_hunter_background", 28);
	this.addRisen("Arbalester",          "legend_noble_ranged", 29);
	this.addRisen("StandardBearer",      "legend_noble_shield", 30);
	this.addRisen("Sergeant",            "legend_noble_shield", 31);
	this.addRisen("Knight",              "hedge_knight_background", 32);
	this.addRisen("BanditThug",          "beggar_background", 34);
	this.addRisen("BanditPoacher",       "poacher_background", 35);
	this.addRisen("BanditMarksman",      "hunter_background", 36);
	this.addRisen("BanditRaider",        "raider_background", 37);
	this.addRisen("BanditLeader",        "orc_slayer_background", 38);
	this.addRisen("Mercenary",           "sellsword_background", 47);
	this.addRisen("MercenaryRanged",     "sellsword_background", 48);
	this.addRisen("Swordmaster",         "swordmaster_background", 49);
	this.addRisen("HedgeKnight",         "hedge_knight_background", 50);
	this.addRisen("MasterArcher",        "legend_master_archer_background", 51);
	this.addRisen("Cultist",             "cultist_background", 53);
	this.addRisen("Hexe",                "cultist_background", -1);
	this.addRisen("Wildman",             "wildman_background", 70);
	this.addRisen("BarbarianThrall",     "barbarian_background", 70);
	this.addRisen("BarbarianMarauder",   "barbarian_background", 71);
	this.addRisen("BarbarianChampion",   "barbarian_background", 72);
	this.addRisen("BarbarianDrummer",    "minstrel_background", 73);
	this.addRisen("BarbarianBeastmaster", "barbarian_background", 74);
	this.addRisen("BarbarianChosen",     "orc_slayer_background", 77);
	this.addRisen("Conscript",           "legend_conscript_background", 84);
	this.addRisen("Gunner",              "legend_conscript_ranged_background", 85);
	this.addRisen("Officer",             "legend_noble_shield", 86);
	this.addRisen("Engineer",            "legend_noble_ranged", 87);
	this.addRisen("Assassin",            "assassin_southern_background", 88);
	this.addRisen("Slave",               "slave_background", 89);
	this.addRisen("Gladiator",           "gladiator_background", 90);
	this.addRisen("NomadCutthroat",      "nomad_background", 92);
	this.addRisen("NomadOutlaw",         "nomad_background", 93);
	this.addRisen("NomadSlinger",        "nomad_ranged_background", 94);
	this.addRisen("NomadArcher",         "nomad_ranged_background", 95);
	this.addRisen("NomadLeader",         "orc_slayer_background", 96);
	this.addRisen("DesertStalker",       "legend_master_archer_background", 97);
	this.addRisen("Executioner",         "hedge_knight_background", 98);
	this.addRisen("DesertDevil",         "swordmaster_background", 99);
	this.addRisen("PeasantSouthern",     "farmhand_background", 89);
	this.addRisen("Oathbringer",         "paladin_background", 106);
	// Humans added by the 1.5 patch (enum grows past the Oathbringer at 106):
	this.addRisen("ManAtArms",           "legend_man_at_arms_background", -1); // TODO icon: background_risen_107.png (enum 107 provisional)
	this.addRisen("BanditMarauder",      "raider_background", -1); // TODO icon: background_risen_108.png (enum 108 provisional)
	this.addRisen("BarbarianMadman",     "barbarian_background", -1); // TODO icon: background_risen_80.png

	// -- Legends (mod_legends 19.4.17) humans --------------------------------
	this.addRisen("BanditRabble",        "beggar_background", 22);
	this.addRisen("LegendRobberBaron",   "orc_slayer_background", 165);
	this.addRisen("LegendPeasantButcher", "butcher_background", 128);
	this.addRisen("LegendPeasantBlacksmith", "legend_blacksmith_background", 129);
	this.addRisen("LegendPeasantMonk",   "monk_background", 140);
	this.addRisen("LegendPeasantFarmhand", "farmhand_background", 22);
	this.addRisen("LegendPeasantMinstrel", "minstrel_background", 130);
	this.addRisen("LegendPeasantPoacher", "poacher_background", 133);
	this.addRisen("LegendPeasantWoodsman", "lumberjack_background", 134);
	this.addRisen("LegendPeasantMiner",  "miner_background", 132);
	this.addRisen("LegendPeasantSquire", "squire_background", 136);
	this.addRisen("LegendPeasantWitchHunter", "witchhunter_background", 135);
	this.addRisen("LegendHalberdier",    "legend_noble_2h", 138);
	this.addRisen("LegendSlinger",       "nomad_background", 139);
	this.addRisen("LegendFencer",        "adventurous_noble_background", 137);
	this.addRisen("BanditOutrider",      "raider_background", 37);
	this.addRisen("BanditRabblePoacher", "poacher_background", 35);
	this.addRisen("BanditVermes",        "beggar_background", 124);        // "Infected Bandit"
	this.addRisen("BanditVeteran",      "raider_background", 142);
	this.addRisen("LegendManhunter",     "sellsword_background", 92);
	this.addRisen("LegendManhunterVeteran", "sellsword_background", 96);
	this.addRisen("LegendManhunterRanged", "poacher_background", 95);
	this.addRisen("LegendManhunterVeteranRanged", "legend_master_archer_background", 97);
	this.addRisen("FreeCompanySpearman", "sellsword_background", 154);
	this.addRisen("FreeCompanySlayer",   "sellsword_background", 155);
	this.addRisen("FreeCompanyFootman",  "sellsword_background", 156);
	this.addRisen("FreeCompanyArcher",   "hunter_background", 157);
	this.addRisen("FreeCompanyCrossbow", "hunter_background", 158);
	this.addRisen("FreeCompanyLongbow",  "legend_master_archer_background", 159);
	this.addRisen("FreeCompanyBillman",  "sellsword_background", 160);
	this.addRisen("FreeCompanyPikeman",  "sellsword_background", 161);
	this.addRisen("FreeCompanyInfantry", "sellsword_background", 162);
	this.addRisen("FreeCompanyLeader",   "sellsword_background", 163);
	this.addRisen("FreeCompanyLeaderLow", "raider_background", 164);
	this.addRisen("LegendNobleGuard",    "legend_noble_shield", 169);      // "Royal Guard"
	this.addRisen("LegendManAtArms",     "legend_man_at_arms_background", 143); // "Veteran Knight"
	this.addRisen("LegendCaravanPolearm", "sellsword_background", 24);
	this.addRisen("NobleEliteFootman",   "legend_noble_shield", 168);      // "Elite Footman"
	this.addRisen("NoblePollax",         "legend_noble_2h", 28);           // "Pollaxe"
	this.addRisen("NobleSureshot",       "legend_noble_ranged", 29);       // "Sureshot"
	this.addRisen("LegendBarbarianPillager", "barbarian_background", 166);
	this.addRisen("LegendBarbarianBloodletter", "barbarian_background", 71);
	this.addRisen("LegendBarbarianRunechosen", "barbarian_background", 141);

	::logInfo("[NecroOrigin] risen table: " + ::NecroOrigin.RisenTable.len() + " bindable human types");
}

// Returns the table row for this EntityType, or null if the unit is not a
// bindable human (beasts, orcs, goblins, undead...).
::NecroOrigin.getRisenRow <- function ( _type )
{
	::NecroOrigin.buildRisenTable();
	if (_type == null || _type < 0) return null;
	if (_type in ::NecroOrigin.RisenTable) return ::NecroOrigin.RisenTable[_type];
	return null;
}

::NecroOrigin.isRisenHuman <- function ( _type )
{
	return ::NecroOrigin.getRisenRow(_type) != null;
}

// Background icon of a risen brother: per-type green-ringed orientation icon
// (if the png ships with this mod) or Legends' own zombie background icon.
::NecroOrigin.getRisenIcon <- function ( _type )
{
	local row = ::NecroOrigin.getRisenRow(_type);
	if (row != null && row.Icon >= 0)
		return "ui/backgrounds/background_risen_" + row.Icon + ".png";
	return "ui/backgrounds/background_zombie.png";
}

// Display title of the unit type, e.g. "Elite Footman".
::NecroOrigin.getTypeTitle <- function ( _type )
{
	if (_type != null && _type >= 0
		&& "EntityName" in ::Const.Strings
		&& _type < ::Const.Strings.EntityName.len()
		&& ::Const.Strings.EntityName[_type] != null)
	{
		return ::NecroOrigin.stripArticle(::Const.Strings.EntityName[_type]);
	}
	return "";
}
