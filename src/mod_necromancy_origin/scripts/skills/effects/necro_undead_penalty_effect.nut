// ---------------------------------------------------------------------------
// The "Risen" trait of permanently resurrected brothers, on top of Legends'
// own "Rotting Flesh" (which already handles zombie head and skin, undead
// voices, undead immunities, morale and wages):
//   * tiered attribute reductions as a DYNAMIC modifier. The brother keeps
//     the original living stats as his base values; this trait scales them
//     in onUpdate, so every future level-up is dampened by the same factor.
//     The sharper a weapon the dead man was in life, the more the grave
//     dulls it (anti-snowball by design, thresholds below).
//   * +15% Hitpoints - dead flesh does not tire or bleed.
//   * fire/holy damage taken stays at normal rates (the binding wards the
//     shell) - deliberately not advertised in the tooltip.
//   * the necromancer's Undead Mastery / Grave Hardened bonuses on top.
// ---------------------------------------------------------------------------
this.necro_undead_penalty_effect <- this.inherit("scripts/skills/skill", {
	m = {
		IsPenaltyApplied = true // kept for save-file symmetry with older builds
	},

	function create()
	{
		this.m.ID = "effects.necro_undead_penalty";
		this.m.Name = "Risen";
		this.m.Description = "Brought back from the dead and bound to a necromancer's will. The flesh obeys, but a shade slower than it did in life. Its hide is tougher than a living man's, and it knows no fear, hunger or pay - but the grave keeps its toll: the sharper the bladesman the dead man was in life, the duller the edge that comes back. Skills dulled, body hardened.";
		this.m.Icon = "ui/traits/rotting_flesh_trait.png";
		this.m.Type = this.Const.SkillType.Trait;
		this.m.Order = this.Const.SkillOrder.Trait;
		this.m.IsActive = false;
		this.m.IsStacking = false;
		this.m.IsRemovedAfterBattle = false;
		this.m.IsSerialized = true;
		this.m.IsHidden = false;
	}

	function getTooltip()
	{
		return [
			{
				id = 1,
				type = "title",
				text = this.getName()
			},
			{
				id = 2,
				type = "description",
				text = this.getDescription()
			},
			{
				id = 7,
				type = "text",
				icon = "ui/icons/health.png",
				text = "Gains a bonus to Hitpoints"
			},
			{
				id = 8,
				type = "text",
				icon = "ui/icons/melee_skill.png",
				text = "Its offense and defense are dulled - and the stronger the slain foe was in life, the deeper the grave cuts"
			},
			{
				id = 9,
				type = "text",
				icon = "ui/icons/xp_received.png",
				text = "Gains only [color=" + ::Const.UI.Color.NegativeValue + "]35%[/color] of normal experience in total"
			}
		];
	}

	function onAdded()
	{
		local actor = this.getContainer().getActor();
		if (actor == null) return;
		actor.getFlags().set("NecroPermanentRisen", true);
	}

	function onCombatStarted()
	{
		this.skill.onCombatStarted();
		this.syncNecromancerPerks();
	}

	// Grave Hardened hands out real perks, so they must be added as skills.
	function syncNecromancerPerks()
	{
		local actor = this.getContainer().getActor();
		local master = ::NecroOrigin.findNecromancer();
		if (actor == null || master == null) return;

		if (::NecroOrigin.hasPerkConst(master, "NecroGraveHardened"))
			::NecroOrigin.grantGraveHardened(actor);
	}

	// The tier tables, verbatim since ever: how sharp the man had been when
	// the grave took him. Returns the percent of the attribute that
	// SURVIVES the binding (75 = -25%).
	function necroTierPctFor( _key, _v )
	{
		if (_key == "MeleeSkill")
		{
			if (_v > 85) return 75;
			if (_v > 75) return 80;
			if (_v > 60) return 83;
			return 90;
		}
		if (_key == "RangedSkill")
		{
			if (_v > 90) return 72;
			if (_v > 75) return 76;
			if (_v > 60) return 81;
			return 86;
		}
		// the defenses
		if (_v > 50) return 57;
		if (_v > 40) return 70;
		if (_v >= 30) return 75;
		return 80;
	}

	// Established-at-binding tiers (3.3.49, master's ruling): the PENALTY
	// stays dynamic - it always bites the CURRENT value, exactly like an
	// injury (skill at 60 -> level it up +10 -> the cut moves from 12 to
	// 14) - but the TIER was fixed the moment the grave took him, and
	// leveling the attribute past a sharper threshold NEVER re-opens it
	// (a man bound at -20% keeps -20% for good). The locked tier lives in
	// a serialized flag; a brother bound before this build freezes his
	// tier on the first update he sees after patching.
	function necroTierMult( _actor, _key, _v )
	{
		if (_actor != null)
		{
			local flag = "NecroTier" + _key;
			try
			{
				if (_actor.getFlags().has(flag))
					return _actor.getFlags().getAsInt(flag) * 0.01;
			}
			catch (e) {}
			local pct = this.necroTierPctFor(_key, _v);
			try { _actor.getFlags().set(flag, pct); } catch (e) {}
			return pct * 0.01;
		}
		return this.necroTierPctFor(_key, _v) * 0.01;
	}

	function onUpdate( _properties )
	{
		local actor = this.getContainer().getActor();

		// Bravery, Stamina, Initiative: flat -25% (Level-up growth is
		// dampened the same way, because this is dynamic).
		foreach (key in ["Bravery", "Stamina", "Initiative"])
		{
			if (key in _properties)
				_properties[key] = ::Math.max(0, ::Math.round(_properties[key] * 0.75));
		}

		// Melee skill - tiered by how sharp the foe was in life; the tier
		// itself is locked at binding (see necroTierMult):
		// <=60: -10% | 61-75: -17% | 76-85: -20% | 86+: -25%
		if ("MeleeSkill" in _properties)
		{
			local v = _properties.MeleeSkill;
			_properties.MeleeSkill = ::Math.max(0, ::Math.round(v * this.necroTierMult(actor, "MeleeSkill", v)));
		}

		// Ranged skill - tiered:
		// <=60: -14% | 61-75: -19% | 76-90: -24% | 91+: -28%
		if ("RangedSkill" in _properties)
		{
			local v = _properties.RangedSkill;
			_properties.RangedSkill = ::Math.max(0, ::Math.round(v * this.necroTierMult(actor, "RangedSkill", v)));
		}

		// Defenses - tiered, then a flat -7 to both. Defenses may go
		// negative here: corpses don't duck, they endure.
		// <30: -20% | 30-40: -25% | 41-50: -30% | 51+: -43%
		foreach (key in ["MeleeDefense", "RangedDefense"])
		{
			if (!(key in _properties)) continue;
			local v = _properties[key];
			_properties[key] = ::Math.round(v * this.necroTierMult(actor, key, v)) - 7;
		}

		// Dead flesh abides: +15% Hitpoints for every risen brother.
		_properties.HitpointsMult *= 1.15;

		// No fire / holy vulnerability - the binding wards the shell. These
		// are modded properties, so assign defensively (they simply do
		// nothing on a build without them).
		try { _properties.DamageReceivedFireMult = 1.0; } catch (e) {}
		try { _properties.FireDamageMult = 1.0; } catch (e) {}
		try { _properties.HolyDamageMult = 1.0; } catch (e) {}

		// Rotting Flesh already applies x0.75; this brings the total to 35%.
		_properties.XPGainMult *= 0.4667;

		// The house tabard the unit died in. item_container.updateAppearance()
		// re-paints this sprite from the worn armor whenever gear changes, so
		// the captured brush is re-applied from the flag on every skills
		// update (world map and battle spawn alike). Brothers bound before
		// the surcoat fix have no flag yet - rebuild it once from their
		// (serialised) m.Surcoat banner number, which they still carry.
		local actor = this.getContainer().getActor();
		if (actor != null)
		{
			try
			{
				local brush = actor.getFlags().has("NecroSurcoatBrush") ? actor.getFlags().get("NecroSurcoatBrush") : null;
				if ((brush == null || brush == "") && ("Surcoat" in actor.m) && actor.m.Surcoat != null && actor.m.Surcoat != 0)
				{
					local sc = actor.m.Surcoat;
					brush = "surcoat_" + (sc < 10 ? "0" + sc : "" + sc);
					actor.getFlags().set("NecroSurcoatBrush", brush);
				}
				// 3.3.46 (master's order): a house tabard is sewn onto
				// ARMOR - a bare-chested risen has nothing to pin the
				// colours to. The decal hides while the body slot stands
				// empty and comes back the moment armor is worn again.
				local armored = true;
				try { armored = actor.getItems() != null && actor.getItems().getItemAtSlot(::Const.ItemSlot.Body) != null; } catch (e0) {}
				if (!armored)
				{
					if (actor.hasSprite("surcoat")) actor.getSprite("surcoat").Visible = false;
				}
				else if (brush != null && brush != "")
				{
					if (!actor.hasSprite("surcoat")) actor.addSprite("surcoat");
					actor.getSprite("surcoat").Visible = true;
					if (actor.getSprite("surcoat").getBrush() == null || actor.getSprite("surcoat").getBrush().Name != brush)
						actor.getSprite("surcoat").setBrush(brush);
				}
			}
			catch (e) {}
		}

		// Undead Mastery: +10% MS/RS/MD/RD for permanently risen brothers,
		// applied on top of the reductions. Never amplifies a negative
		// defense into a worse one.
		local master = ::NecroOrigin.findNecromancer();
		if (master == null) return;

		if (::NecroOrigin.hasPerkConst(master, "NecroUndeadMastery"))
		{
			foreach (key in ["MeleeSkill", "RangedSkill", "MeleeDefense", "RangedDefense"])
			{
				if (key in _properties && _properties[key] > 0)
					_properties[key] = ::Math.round(_properties[key] * 1.1);
			}
		}
	}

	function onSerialize( _out )
	{
		this.skill.onSerialize(_out);
		_out.writeBool(this.m.IsPenaltyApplied);
	}

	function onDeserialize( _in )
	{
		this.skill.onDeserialize(_in);
		this.m.IsPenaltyApplied = _in.readBool();
	}
});
