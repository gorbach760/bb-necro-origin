// ---------------------------------------------------------------------------
// The "Risen <Title>" background of permanently resurrected brothers.
// Modelled on NgGH's Magic Concept nggh_mod_charmed_background.nut: a custom
// background that stores what the brother used to be, takes its look (perk
// tree, camp modifiers, excluded talents) from a fitting donor background,
// and serialises its custom name and icon so both survive save/load.
// ---------------------------------------------------------------------------
this.necro_risen_background <- this.inherit("scripts/skills/backgrounds/character_background", {
	m = {
		RisenType = -1,       // EntityType of the unit this brother used to be
		DonorBg = "",         // script name of the donor background
		IsRisenChampion = false
	},

	function create()
	{
		this.character_background.create();
		this.m.ID = "background.necro_risen";
		this.m.Name = "Risen";
		this.m.Icon = "ui/backgrounds/background_zombie.png"; // Legends' own zombie icon, always exists
		this.m.IconMini = "";
		this.m.BackgroundDescription = "Dead men tell no tales. They do, however, follow orders.";
		this.m.GoodEnding = null;
		this.m.BadEnding = null;
		this.m.HiringCost = 0;
		this.m.DailyCost = 0;
		this.m.Order = -1;
		this.m.Excluded = [
			"trait.dastard",
			"trait.insecure",
			"trait.disloyal",
			"trait.greedy",
			"trait.craven",
			"trait.fainthearted",
			"trait.arena_fighter",
			"trait.hate_undead",
			"trait.fear_undead"
		];
	}

	function onBuildDescription()
	{
		return this.m.BackgroundDescription;
	}

	function onUpdate( _properties )
	{
		this.character_background.onUpdate(_properties);
	}

	function onAdded()
	{
		this.character_background.onAdded();
		if (!this.isHuman()) this.addBackgroundType(::Const.BackgroundType.Combat);
	}

	function isHuman()
	{
		return true;
	}

	function isRisen()
	{
		return true;
	}

	// Deep copy helper (donor tables contain nested tables/arrays).
	function necroDeepCopy( _src )
	{
		if (_src == null) return null;
		if (typeof _src == "table")
		{
			local ret = {};
			foreach (k, v in _src) ret[k] <- this.necroDeepCopy(v);
			return ret;
		}
		if (typeof _src == "array")
		{
			local ret = [];
			foreach (v in _src) ret.push(this.necroDeepCopy(v));
			return ret;
		}
		return _src;
	}

	// The background header name for a unit that used to be <_title> -
	// including the one pun the commander insists on.
	function necroRisenName( _title )
	{
		if (_title == "Miner") return "Risen Minor";
		return "Risen " + _title;
	}

	// One source of truth for the flavour text, so setup and save/load can
	// never disagree (the description is rebuilt deterministically from
	// RisenType on every load - old saves get the fixed casing and the pun
	// for free). Both mentions of the trade are lower-case.
	function necroBuildDescription( _title )
	{
		local low = _title.tolower();
		if (low == "miner")
		{
			return "%name% once was a minor, and fell in battle. Perhaps, in the past he knew the location of some sort of an island with endless parties and fun, but now he serves you - bound to your will, cold to the touch, and unburdened by such things as fear, hunger or pay.";
		}
		return "%name% once was " + this.necroArticle(low) + ", and fell in battle. Death, as it turned out, was negotiable. What shuffles beside you wearing his face is " + this.necroArticle(low) + " still - bound to your will, cold to the touch, and unburdened by such things as fear, hunger or pay.";
	}

	// Configure this background for one specific unit type. Called by
	// ::NecroOrigin.bindThrallPermanently BEFORE the background is added.
	function setupRisen( _data )
	{
		this.m.RisenType = _data.Type;
		this.m.DonorBg = _data.DonorBg;
		this.m.IsRisenChampion = _data.IsChampion;

		this.m.Name = this.necroRisenName(_data.Title);
		if (("Icon" in _data) && _data.Icon != null && _data.Icon != "")
			this.m.Icon = _data.Icon;

		this.m.BackgroundDescription = this.necroBuildDescription(_data.Title);

		this.rebuildFromDonor();
	}

	// Take the donor's identity: perk tree, camp modifiers, excluded talents,
	// background type and ID (for events/tooltips), exactly like NgGH's
	// processingCharmedBackground does it. Name, icon and description are
	// NOT touched here - they are serialised and restored separately.
	// The base character_background does not save these donor fields, so this
	// is also re-run from onDeserialize after a save/load.
	function rebuildFromDonor()
	{
		if (this.m.DonorBg == null || this.m.DonorBg == "") return;

		local donor = null;
		foreach (script in [this.m.DonorBg, "sellsword_background"])
		{
			try { donor = ::new("scripts/skills/backgrounds/" + script); }
			catch (e) { donor = null; }
			if (donor != null) break;
		}
		if (donor == null)
		{
			::logWarning("[NecroOrigin] no donor background: " + this.m.DonorBg);
			return;
		}

		this.m.ID = donor.m.ID;
		this.m.ExcludedTalents = this.necroDeepCopy(("ExcludedTalents" in donor.m) ? donor.m.ExcludedTalents : []);
		this.m.BackgroundType = donor.m.BackgroundType;
		this.m.Modifiers = this.necroDeepCopy(donor.m.Modifiers);

		// PerkTreeDynamic / PerkGroupMultipliers are Legends-added members, so
		// use <- in case the key is not there yet.
		if (donor.m.CustomPerkTree != null)
		{
			this.m.CustomPerkTree = this.necroDeepCopy(donor.m.CustomPerkTree);
			this.m.PerkTreeDynamic <- null;
		}
		else if (donor.m.PerkTreeDynamic != null)
		{
			this.m.CustomPerkTree = null;
			this.m.PerkTreeDynamic <- this.necroDeepCopy(donor.m.PerkTreeDynamic);
		}

		if ("PerkGroupMultipliers" in donor.m && donor.m.PerkGroupMultipliers != null)
			this.m.PerkGroupMultipliers <- this.necroDeepCopy(donor.m.PerkGroupMultipliers);
	}

	function necroArticle( _name )
	{
		if (_name.len() == 0) return _name;
		local c = _name.slice(0, 1);
		local vowel = (c == "a" || c == "e" || c == "i" || c == "o" || c == "u");
		return (vowel ? "an " : "a ") + _name;
	}

	// Endings are already over for this one.
	function onJustDied( _trueEnding ) {}

	function onSerialize( _out )
	{
		this.character_background.onSerialize(_out);
		// never let a null reach writeString - one bad string here produces a
		// save that can never be loaded again
		if (this.m.RawDescription == null) this.m.RawDescription = this.m.BackgroundDescription;
		if (this.m.RawDescription == null) this.m.RawDescription = "A risen thrall.";
		_out.writeString(this.m.ID == null ? "background.necro_risen" : this.m.ID);
		_out.writeString(this.m.Icon);
		_out.writeString(this.m.Name);
		_out.writeString(this.m.RawDescription);
		_out.writeU32(this.m.RisenType < 0 ? 65535 : this.m.RisenType);
		_out.writeString(this.m.DonorBg);
		_out.writeBool(this.m.IsRisenChampion);
	}

	function onDeserialize( _in )
	{
		this.character_background.onDeserialize(_in);
		this.m.ID = _in.readString(); // donor ID; re-confirmed by rebuildFromDonor()
		this.m.Icon = _in.readString();
		this.m.Name = _in.readString();
		this.m.RawDescription = _in.readString();
		local t = _in.readU32();
		this.m.RisenType = t == 65535 ? -1 : t;
		this.m.DonorBg = _in.readString();
		this.m.IsRisenChampion = _in.readBool();
		// Donor-derived fields (perk tree, modifiers, background type) are not
		// serialised by the base background - rebuild them from the donor.
		this.rebuildFromDonor();
		// Name and flavour text are derived from RisenType - regenerate them
		// (also back-ports the lower-case casing and the Miner pun to saves
		// made on older versions). Nothing in the stream itself changes.
		try
		{
			if (this.m.RisenType >= 0)
			{
				local title = ::NecroOrigin.getTypeTitle(this.m.RisenType);
				if (title != null && title != "")
				{
					this.m.Name = this.necroRisenName(title);
					this.m.BackgroundDescription = this.necroBuildDescription(title);
					if (this.m.RawDescription != null && this.m.RawDescription.find("%name%") != null)
						this.m.RawDescription = this.m.BackgroundDescription;
				}
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] risen text regen: " + e); }
	}
});
