// ---------------------------------------------------------------------------
// Necromancy Origin - runtime logic.
//
// Temporary thralls are made via Legends'/vanilla ::Tactical.Entities.onResurrect,
// exactly like legend_raise_undead_skill.nut does.
//
// Permanent binding follows the pattern of NgGH's Magic Concept
// (nggh_mod_charm_captive_spell.nut -> Const.CharmedUtilities.setup): a fresh
// player entity is created and given a purpose-built background that is loaded
// from the data captured at the moment the enemy died. Nothing is read from
// the generic zombie template - that was the bug of the old versions: the
// risen got ~40 in every stat and random kitchen-knife gear, because the
// raised zombie literally *is* a generic zombie, and the old mod often ended
// up reading *its* stats and equipment instead of the dead unit's.
// ---------------------------------------------------------------------------

::NecroOrigin.AttributeKeys <- ["Hitpoints", "Bravery", "Stamina", "MeleeSkill", "RangedSkill", "MeleeDefense", "RangedDefense", "Initiative"];

// 3.3.50 (master's standing order): EVERYTHING this mod does is business of
// its own origin only. Every global hook asks this gate first; outside a
// Necromancy campaign they all collapse to plain passthroughs, so stock
// necromancers and other origins never so much as notice the mod is loaded.
::NecroOrigin.isOriginActive <- function ()
{
	// same proven check applyEconomicModifiers() has used since 3.1.x:
	// Flags.get of a missing flag is simply false
	try
	{
		return ::World != null && ::World.Flags != null && ::World.Flags.get("IsNecromancyOrigin");
	}
	catch (e) {}
	return false;
}

// Exact perk-tree rows for the origin perks (0-indexed, addScenarioPerk
// style). Legends' addPerk() forward-searches for a row with <13 entries
// and in a fat dynamic tree silently slides perks into neighbouring rows
// (or wraps around) - so we pin rows ourselves and never call addPerk.
::NecroOrigin.OriginPerkRows <- {};
::NecroOrigin.OriginPerkRows["perk.necro_raise_dead"] <- 1;
::NecroOrigin.OriginPerkRows["perk.necro_permanent_resurrection"] <- 2;
::NecroOrigin.OriginPerkRows["perk.necro_undead_mastery"] <- 3;
::NecroOrigin.OriginPerkRows["perk.necro_grave_hardened"] <- 3;
::NecroOrigin.OriginPerkRows["perk.necro_greater_thralls"] <- 4;
::NecroOrigin.OriginPerkRows["perk.necro_soul_rip"] <- 4;
::NecroOrigin.OriginPerkRows["perk.necro_lingering_memory"] <- 5;
::NecroOrigin.OriginPerkRows["perk.necro_contagious_strikes"] <- 6;
::NecroOrigin.OriginPerkRows["perk.necro_sharing_the_brains"] <- 6;

// ===========================================================================
// Small defensive helpers - they never throw, whatever Legends has or has not
// initialised yet.
// ===========================================================================

::NecroOrigin.perkID <- function ( _const )
{
	if (!("Perk" in ::Legends)) return -1;
	if (!(_const in ::Legends.Perk)) return -1;
	local id = ::Legends.Perk[_const];
	return id == null ? -1 : id;
}

::NecroOrigin.hasPerkConst <- function ( _actor, _const )
{
	local id = ::NecroOrigin.perkID(_const);
	if (id < 0) return false;
	try { return _actor.getSkills().hasPerk(id); } catch (e) {}
	return false;
}

::NecroOrigin.grantPerkConst <- function ( _actor, _const )
{
	local id = ::NecroOrigin.perkID(_const);
	if (id < 0) return;
	try
	{
		if (_actor.getSkills().hasPerk(id)) return;
		::Legends.Perks.grant(_actor, id);
	}
	catch (e) {}
}

::NecroOrigin.grantSkill <- function ( _actor, _script )
{
	try
	{
		local skill = ::new(_script);
		if (skill == null) return null;
		if (_actor.getSkills().hasSkill(skill.getID())) return null;
		_actor.getSkills().add(skill);
		return skill;
	}
	catch (e) { ::logWarning("[NecroOrigin] could not grant " + _script + ": " + e); }
	return null;
}

::NecroOrigin.stripArticle <- function ( _name )
{
	foreach (prefix in ["A ", "An ", "The ", "a ", "an ", "the "])
	{
		if (_name.len() > prefix.len() && _name.slice(0, prefix.len()) == prefix)
			return _name.slice(prefix.len());
	}
	return _name;
}

// ---------------------------------------------------------------------------
// Signature memories (3.3.26; thrall-side grant REMOVED by 3.3.28, master's
// order): some dead men never let go of their craft - but only the
// PERMANENTLY BOUND brother still carries it (the binding itself is the
// memory taking root). Temporary thralls wear no craft; the only signature
// awake on a thrall is the Standard Bearer's Leading the Horde (tier-6,
// banner in hands). The table:
//   Swordmaster -> One With the Sword (10% of melee damage slips past armor)
//   Assassin    -> Hardened Skin (35% less damage taken from ranged weapons)
// More dead trades can join the table the same way - one line each.
// ---------------------------------------------------------------------------
::NecroOrigin.grantSignatureTraits <- function ( _entity, _srcType )
{
	if (_srcType == null || _srcType < 0) return;
	if (_srcType == ::Const.EntityType.Swordmaster)
	{
		if (::NecroOrigin.grantSkill(_entity, "scripts/skills/traits/necro_one_with_the_sword_trait") != null)
			::logInfo("[NecroOrigin] the blade remembers: One With the Sword wakes in the risen swordmaster");
	}
	else if (_srcType == ::Const.EntityType.Assassin)
	{
		if (::NecroOrigin.grantSkill(_entity, "scripts/skills/traits/necro_hardened_skin_trait") != null)
			::logInfo("[NecroOrigin] the hide endures: Hardened Skin wakes in the risen assassin");
	}
}

// Throttled reason log so hovering the skill does not spam the log file.
::NecroOrigin.LastDebugReason <- "";
::NecroOrigin.debugTarget <- function ( _reason )
{
	if (_reason == ::NecroOrigin.LastDebugReason) return;
	::NecroOrigin.LastDebugReason = _reason;
	::logInfo("[NecroOrigin] " + _reason);
}

// The necromancer whose perk tree buffs the undead. In this origin it is the
// player character; looked up lazily (field first, roster second) so bonuses
// follow his perk picks instead of being frozen at resurrection time.
::NecroOrigin.findNecromancer <- function ()
{
	try
	{
		if (::Tactical != null && ::Tactical.isActive())
		{
			foreach (a in ::Tactical.Entities.getInstancesOfFaction(::Const.Faction.Player))
			{
				if (a != null && a.isAlive() && a.getFlags().has("IsNecromancerOrigin")) return a;
			}
		}
	}
	catch (e) {}

	try
	{
		foreach (bro in ::World.getPlayerRoster().getAll())
		{
			if (bro != null && bro.getFlags().has("IsNecromancerOrigin")) return bro;
		}
	}
	catch (e) {}

	return null;
}

// ===========================================================================
// Statistics of the *living* version of a unit type.
//
// Legends keeps every enemy's spawn template in ::Const.Tactical.Actor.<Key>,
// where <Key> is the same name as the EntityType const (HedgeKnight,
// LegendHalberdier, NobleEliteFootman, ...). We only need a value -> name
// reverse lookup of ::Const.EntityType.
// ===========================================================================

::NecroOrigin.EntityTypeNameCache <- null;

::NecroOrigin.getEntityTypeConstName <- function ( _type )
{
	if (::NecroOrigin.EntityTypeNameCache == null)
	{
		::NecroOrigin.EntityTypeNameCache = {};
		foreach (key, value in ::Const.EntityType)
		{
			if (typeof value == "integer") ::NecroOrigin.EntityTypeNameCache[value] <- key;
		}
	}
	return (_type in ::NecroOrigin.EntityTypeNameCache) ? ::NecroOrigin.EntityTypeNameCache[_type] : null;
}

// The raw living template table (::Const.Tactical.Actor.<TypeName>) of a
// unit type, or null when the type has none (beasts, constructs, ...).
::NecroOrigin.getLivingTemplate <- function ( _type )
{
	if (_type == null || _type < 0) return null;
	local constName = ::NecroOrigin.getEntityTypeConstName(_type);
	if (constName != null && (constName in ::Const.Tactical.Actor))
		return ::Const.Tactical.Actor[constName];
	return null;
}

// Roll attributes for a new risen brother: template values with a +/-3 spread.
// The brother keeps these ORIGINAL values as his base stats - the -25% of the
// Risen trait is a dynamic modifier on top of them, so level-up growth is
// dampened by the same trait. Hitpoints are rolled separately (80-105 band).
// Falls back to the death-time record if some type has no template table.
::NecroOrigin.rollAttributes <- function ( _type, _record, _thrall )
{
	local source = "zombie";
	local attributes = {};

	local constName = ::NecroOrigin.getEntityTypeConstName(_type);
	if (constName != null && (constName in ::Const.Tactical.Actor))
	{
		local tbl = ::Const.Tactical.Actor[constName];
		foreach (key in ::NecroOrigin.AttributeKeys)
		{
			if (key in tbl) attributes[key] <- ::Math.max(1, tbl[key] + ::Math.rand(-3, 3));
		}
		if ("FatigueRecoveryRate" in tbl) attributes.FatigueRecoveryRate <- tbl.FatigueRecoveryRate;
		if ("ActionPoints" in tbl) attributes.ActionPoints <- tbl.ActionPoints;
		if ("Vision" in tbl) attributes.Vision <- tbl.Vision;
		source = "Const.Tactical.Actor." + constName;
	}
	else if (_record != null && ("Attributes" in _record) && _record.Attributes != null && _record.Attributes.len() > 0)
	{
		foreach (key in ::NecroOrigin.AttributeKeys)
		{
			if (key in _record.Attributes) attributes[key] <- ::Math.max(1, _record.Attributes[key] + ::Math.rand(-3, 3));
		}
		source = "death record";
	}
	else if (_thrall != null)
	{
		// Worst case: the zombie standing there. Should never happen for any
		// unit in the risen table - log loudly if it does.
		local b = _thrall.getBaseProperties();
		foreach (key in ::NecroOrigin.AttributeKeys)
		{
			if (key in b) attributes[key] <- b[key];
		}
		::logWarning("[NecroOrigin] no stat source for type " + _type + " - falling back to zombie stats");
	}

	if (!("ActionPoints" in attributes)) attributes.ActionPoints <- 9;
	if (!("FatigueRecoveryRate" in attributes)) attributes.FatigueRecoveryRate <- 15;
	return { Attributes = attributes, Source = source };
}

// ===========================================================================
// Death-time records of everything that dies on the field (filled from
// hooks.nut). Everything the risen needs - stats, equipment, perks, champion
// status, name - is captured while the actor is still intact.
// ===========================================================================

::NecroOrigin.findCorpseRecord <- function ( _thrall )
{
	if (_thrall == null) return null;

	foreach (flag in ["NecroCorpseUID", "NecroCorpseTile"])
	{
		if (!_thrall.getFlags().has(flag)) continue;
		local key = _thrall.getFlags().get(flag);
		if (typeof key == "string" && key in ::NecroOrigin.CorpseData)
			return ::NecroOrigin.CorpseData[key];
	}

	// Last resort: match on the type we stored when the thrall was raised.
	if (_thrall.getFlags().has("NecroSourceType"))
	{
		local t = _thrall.getFlags().getAsInt("NecroSourceType");
		foreach (key, record in ::NecroOrigin.CorpseData)
		{
			if (("Type" in record) && record.Type == t) return record;
		}
	}

	return null;
}

// Vanilla-style random talents: _num picks of 1-3 stars (60/30/10), each in
// a uniformly picked attribute. Any attribute can star - this is what the
// user asked for ("как в обычной ванилле"). Skill icons update on their own.
::NecroOrigin.rollRandomTalents <- function ( _bro, _num )
{
	try
	{
		_bro.m.Talents = [];
		_bro.m.Talents.resize(::Const.Attributes.COUNT, 0);
		local pool = [];
		for (local i = 0; i < ::Const.Attributes.COUNT; i = ++i) pool.push(i);
		for (local n = 0; n < _num && pool.len() > 0; n = ++n)
		{
			local idx = ::Math.rand(0, pool.len() - 1);
			local attr = pool[idx];
			pool.remove(idx);
			local r = ::Math.rand(1, 100);
			_bro.m.Talents[attr] = r <= 60 ? 1 : (r <= 90 ? 2 : 3);
		}
	}
	catch (e) { ::logWarning("[NecroOrigin] rollRandomTalents: " + e); }
}

// Vanilla-true level-up rows: 8 attributes x (_rows) pre-rolled gains with
// the EXACT vanilla formula (player.nut fillAttributeLevelUpValues):
//   rand(Min + (3 stars ? 2 : stars), Max + (3 stars ? 1 : 0))
// - NOT "rand(Min, Max) + stars" (3.3.49, master's bug report: risen
// brothers rolled +5 Melee Skill with a max of 4, +6 HP with a max of 5).
// m.Attributes must always hold 8 rows - player onSerialize expects them.
::NecroOrigin.rollLevelUpValues <- function ( _bro, _rows = 0 )
{
	try
	{
		if (_rows <= 0)
		{
			_rows = 10;
			try { _rows = ::Const.XP.MaxLevelWithPerkpoints - 1; } catch (e) {}
		}

		local ranges = null;
		if ("AttributesLevelUp" in ::Const) ranges = ::Const.AttributesLevelUp;

		if (_bro.m.Talents == null || _bro.m.Talents.len() != ::Const.Attributes.COUNT)
			::NecroOrigin.rollRandomTalents(_bro, 3);

		_bro.m.Attributes = [];
		for (local i = 0; i < ::Const.Attributes.COUNT; i = ++i)
		{
			local lo = 1, hi = 3;
			if (ranges != null && i < ranges.len() && ranges[i] != null && ("Min" in ranges[i]) && ("Max" in ranges[i]))
			{
				lo = ranges[i].Min;
				hi = ranges[i].Max;
			}
			local stars = (_bro.m.Talents != null && i < _bro.m.Talents.len()) ? _bro.m.Talents[i] : 0;
			local row = [];
			for (local j = 0; j < _rows; j = ++j)
			{
				row.push(::Math.rand(lo + (stars == 3 ? 2 : stars), hi + (stars == 3 ? 1 : 0)));
			}
			_bro.m.Attributes.push(row);
		}
	}
	catch (e) { ::logError("[NecroOrigin] rollLevelUpValues: " + e); }
}

// ===========================================================================
// Raise Dead - temporary thrall
// ===========================================================================

::NecroOrigin.playRaiseEffects <- function ( _skill, _user, _targetTile, _verb )
{
	if (!_targetTile.IsVisibleForPlayer) return;

	if (::Const.Tactical.RaiseUndeadParticles.len() != 0)
	{
		foreach (p in ::Const.Tactical.RaiseUndeadParticles)
		{
			::Tactical.spawnParticleEffect(true, p.Brushes, _targetTile, p.Delay, p.Quantity, p.LifeTimeQuantity, p.SpawnRate, p.Stages);
		}
	}

	if (_user.isDiscovered() && !_user.isHiddenToPlayer())
	{
		::Tactical.EventLog.log(::Const.UI.getColorizedEntityName(_user) + " " + _verb);
		if (_skill.m.SoundOnHit.len() != 0)
			::Sound.play(_skill.m.SoundOnHit[::Math.rand(0, _skill.m.SoundOnHit.len() - 1)], ::Const.Sound.Volume.Skill * 1.2, _user.getPos());
	}
}

// Soul Rip theatre (3.3.36; body-covering smoke in 3.3.37, master's note:
// the rot-smoke used to hug the feet only). First the usual ground smoke of
// every raise, then a TALL twin burst modeled on the witch-charm particle
// envelope: a spawn rectangle reaching from above the head down through
// the feet, so the husk drowns in the dark whole. Brushes are borrowed at
// runtime from RaiseUndeadParticles (it is an engine-fed Const - its exact
// stage tables are invisible to us, but the brush list is fair game), the
// stage fields mirror charmed_effect's proven full-body geometry, recolored
// to grave-dark greens.
::NecroOrigin.playSoulRipEffects <- function ( _skill, _user, _targetTile )
{
	::NecroOrigin.playRaiseEffects(_skill, _user, _targetTile, "rips at a living soul");
	if (!_targetTile.IsVisibleForPlayer) return;
	if (::Const.Tactical.RaiseUndeadParticles.len() == 0) return;

	// Shroud the husk ENTIRELY in the grave-smoke (3.3.40 - third attempt,
	// master reviewed 3.3.39: the cloud still sat belly-high and see-through).
	// This time the exact anchoring of tile-fed emitters is bypassed by a
	// brute-force spawn rectangle that is TALLER THAN ANY BODY and stretches
	// both ways from the anchor (-135 to +50), so the shroud cannot miss the
	// head whatever the engine uses as origin. Two overlapping emitters run
	// at once: a core cloud plus a second pass with bigger puffs on top -
	// density by stacking passes, as the master suggested (a few hundred short-lived
	// 2D sprites are cheap - the vanilla meteor spawns far worse). The drift
	// stays near-still so the cloud lingers ON the body, and a long alpha-0
	// grow-out stage makes the dissipation legible afterwards.
	local shroud;
	try
	{
		local brushes = ::Const.Tactical.RaiseUndeadParticles[0].Brushes;
		shroud = [];
		// THE SIGN LESSON (3.3.43, master's blackboard note: POSITIVE Y is UP
		// for these vectors - every previous pass buried its band by flipping
		// the sign, which is why three versions of the shroud stopped at the
		// belly). Four passes, story by story, all in the +Y sky: feet near 0,
		// head cap up at +155, ~520 sprites, overlapping margins.
		foreach (spec in [
			// head cap: nothing above the collar line escapes
			// MASTER'S OWN NUMBERS (3.3.44 - he tuned the bands in the field,
			// these values are his, untouched)
			{ Q = 120, Rate = 280, Life0 = 2.2, Life1 = 3.0,
			  AlphaLo = "0e190ff0", AlphaHi = "182818ff",
			  ScaleLo = 1.0, ScaleHi = 1.6, YLo = 45, YHi = 65, XLo = -24, XHi = 24 },
			// torso
			{ Q = 150, Rate = 340, Life0 = 2.2, Life1 = 3.0,
			  AlphaLo = "0f1a0ff0", AlphaHi = "1a2a1aff",
			  ScaleLo = 1.0, ScaleHi = 1.8, YLo = 25, YHi = 45, XLo = -26, XHi = 26 },
			// legs and feet
			{ Q = 150, Rate = 340, Life0 = 2.0, Life1 = 2.8,
			  AlphaLo = "0f1a0fe8", AlphaHi = "1a2a1af8",
			  ScaleLo = 1.0, ScaleHi = 1.7, YLo = -10, YHi = 25, XLo = -26, XHi = 26 },
			// bulk: big puff balls over the whole height
			{ Q = 100, Rate = 240, Life0 = 2.0, Life1 = 2.8,
			  AlphaLo = "0f1c0fd8", AlphaHi = "1e301ef0",
			  ScaleLo = 1.8, ScaleHi = 2.6, YLo = -5, YHi = 65, XLo = -32, XHi = 32 }
		])
		{
			shroud.push({
				Delay = 0,
				Quantity = spec.Q,
				LifeTimeQuantity = spec.Q,
				SpawnRate = spec.Rate,
				Brushes = brushes,
				Stages = [
					{
						LifeTimeMin = spec.Life0,
						LifeTimeMax = spec.Life1,
						ColorMin = ::createColor(spec.AlphaLo),
						ColorMax = ::createColor(spec.AlphaHi),
						ScaleMin = spec.ScaleLo,
						ScaleMax = spec.ScaleHi,
						RotationMin = -8,
						RotationMax = 8,
						VelocityMin = 2,
						VelocityMax = 6,
						DirectionMin = ::createVec(-0.15, 0.2),
						DirectionMax = ::createVec(0.15, 0.55),
						SpawnOffsetMin = ::createVec(spec.XLo, spec.YLo),
						SpawnOffsetMax = ::createVec(spec.XHi, spec.YHi),
						ForceMin = ::createVec(0, 0),
						ForceMax = ::createVec(0, 0)
					},
					{
						LifeTimeMin = 1.4,
						LifeTimeMax = 1.4,
						ColorMin = ::createColor("0f1a0f00"),
						ColorMax = ::createColor("1a2a1a00"),
						ScaleMin = spec.ScaleHi + 0.3,
						ScaleMax = spec.ScaleHi + 0.8,
						RotationMin = -8,
						RotationMax = 8,
						VelocityMin = 4,
						VelocityMax = 8,
						DirectionMin = ::createVec(-0.15, 0.3),
						DirectionMax = ::createVec(0.15, 0.7),
						ForceMin = ::createVec(0, 0),
						ForceMax = ::createVec(0, 0)
					}
				]
			});
		}
		foreach (fx in shroud)
			::Tactical.spawnParticleEffect(true, fx.Brushes, _targetTile, fx.Delay, fx.Quantity, fx.LifeTimeQuantity, fx.SpawnRate, fx.Stages, ::createVec(0, 0));
	}
	catch (e) { ::logWarning("[NecroOrigin] soul rip smoke: " + e); }
}

::NecroOrigin.resurrectAsThrall <- function ( _user, _tile )
{
	local corpse = _tile.Properties.get("Corpse");
	if (corpse == null) return null;

	// a soul-ripped husk stays down (3.3.46) - belt and braces next to the
	// skill's own target check, covers the contagion rise queue as well
	if (("NecroNoRaise" in corpse) && corpse.NecroNoRaise) return null;

	// Note raised perks for the "Lingering Memory" perk (from the death record).
	local record = null;
	if (("NecroUID" in corpse) && corpse.NecroUID != null && (corpse.NecroUID in ::NecroOrigin.CorpseData))
		record = ::NecroOrigin.CorpseData[corpse.NecroUID];

	corpse.Faction = _user.getFaction();
	if (corpse.Faction == ::Const.Faction.Player)
		corpse.Faction = ::Const.Faction.PlayerAnimals;

	// The rise is staged BY HAND (3.3.48, master's review: thralls
	// "reassembled in mid-air", clothes blinking in before the head had a
	// brush). The engine's onResurrect spawns the shell and HAMMERS
	// riseFromGround() straight away, returning control only afterwards -
	// so every mutation of ours below (gear, banner, bonuses, naming)
	// dirtied sprites WHILE the render animation was already running, and
	// the husk climbed out of its grave in pieces. Here the engine's own
	// steps (corpse removal, spawn, onResurrected) run first, every
	// mutation below lands on an earth-quiet shell, and the CALLER fires
	// e.riseFromGround() only after the whole thrall package is on - one
	// clean climb out of the ground, exactly like the vanilla necromancer.
	::Tactical.Entities.removeCorpse(corpse.Tile);
	corpse.Tile.clear(::Const.Tactical.DetailFlag.Corpse);
	corpse.Tile.Properties.remove("Corpse");
	corpse.Tile.Properties.remove("IsSpawningFlies");
	::Const.Movement.AnnounceDiscoveredEntities = false;
	local e = null;
	try { e = ::Tactical.spawnEntity(corpse.Type, corpse.Tile.Coords.X, corpse.Tile.Coords.Y); }
	catch (ex) { e = null; }
	::Const.Movement.AnnounceDiscoveredEntities = true;
	if (e == null) return null;
	try { e.onResurrected(corpse); } catch (e0) {}

	e.getSprite("socket").setBrush(_user.getSprite("socket").getBrush().Name);
	e.getFlags().set("NecroTemporaryThrall", true);
	e.getFlags().set("undead", true);

	// Tag the thrall with everything Permanent Resurrection needs to identify
	// what it used to be. The resurrected entity itself is a generic zombie -
	// it knows nothing about the unit that died.
	local sourceType = -1;
	if (record != null && ("Type" in record) && record.Type >= 0) sourceType = record.Type;

	if (sourceType < 0)
	{
		// The death record missed this corpse - try to identify it anyway by its
		// name, so it can still be bound. Titles are looked up in the risen
		// table ("Wiedergaenger Halberdier" -> contains "Halberdier").
		local corpseName = "";
		if ("CorpseName" in corpse && corpse.CorpseName != null) corpseName = ::NecroOrigin.stripArticle(corpse.CorpseName).tolower();
		if (corpseName == "") corpseName = ::NecroOrigin.stripArticle(e.getName()).tolower();
		::NecroOrigin.buildRisenTable();
		foreach (typeInt, row in ::NecroOrigin.RisenTable)
		{
			if (!(row.Const in ::Const.EntityType)) continue;
			local t = ::NecroOrigin.getTypeTitle(::Const.EntityType[row.Const]).tolower();
			if (t.len() > 3 && corpseName.find(t) != null)
			{
				sourceType = typeInt;
				break;
			}
		}
	}

	if (sourceType >= 0) e.getFlags().set("NecroSourceType", sourceType);

	// a thrall's name never dies, however often it rises (3.3.47, master's
	// order, "шоб всегда было"): every resurrection spawns a FRESH zombie
	// shell carrying only the engine's plain zombie name - stitch the
	// soul's old trade back onto it, every single time:
	// "Wiedergaenger Footman", "Wiedergaenger Brigand Thug", ... The
	// hundredth rise names exactly like the first.
	if (sourceType >= 0)
	{
		local tname = ::NecroOrigin.getTypeTitle(sourceType);
		if (tname != "")
		{
			try
			{
				local baseName = e.getName();
				if (baseName != null && baseName.len() > 0 && baseName.find(tname) == null)
					e.setName(baseName + " " + tname);
			}
			catch (e) {}
		}
	}

	if (record != null)
	{
		if (("IsChampion" in record) && record.IsChampion) e.getFlags().set("NecroSourceChampion", true);
		e.getFlags().set("NecroPerks", true); // record holds them, looked up by UID
	}

	if (("NecroUID" in corpse) && corpse.NecroUID != null)
		e.getFlags().set("NecroCorpseUID", corpse.NecroUID);
	// Gear memory is Sharing the Brains business (tier 7), like every other
	// awakened trick. WITHOUT the perk the thrall is a plain dumb zombie,
	// exactly vanilla: the loot drop is default, pieces the vanilla filter
	// ate (a broken weapon, a shattered shield) are simply gone and the
	// corpse rises unarmed. WITH the perk the death record's ORIGINAL item
	// instances meet their three fates: handed back off the field (moved,
	// never duplicated), left pocketed when your side looted them first
	// (nothing is conjured - a stripped corpse rises stripped), or
	// reforged whole from the record when the loot filter destroyed them.
	local smart = ::NecroOrigin.hasPerkConst(_user, "NecroSharingTheBrains");
	if (smart && record != null)
	{
		local raiseUID = (("NecroUID" in corpse) && corpse.NecroUID != null) ? corpse.NecroUID : null;
		::NecroOrigin.reclaimDeathGear(e, _tile, record, raiseUID);
	}

	// the standard never falls (3.3.22 - DEFAULT, not a perk trick; the
	// brief 3.3.28 excursion into StB-gating was revoked by the master's
	// own word in 3.3.29: the bearer ALWAYS rises with its banner, perk
	// or no perk): if fate stripped the cloth anywhere earlier in the
	// flow, reissue it now
	try { ::NecroOrigin.guaranteeBanner(e, record); } catch (e) {}
	// a risen standard bearer marches under its own house colours
	try { ::NecroOrigin.repaintBanner(e, record); } catch (e) {}
	// and its cloth gets a proper name, epitaph and inventory picture
	try { ::NecroOrigin.adoptBanner(e); } catch (e) {}

	// NOTE (3.3.28): NO signature traits on temporary thralls at all. The
	// dead man's craft (One With the Sword, Hardened Skin, ...) belongs to
	// the permanently bound brother alone. The ONLY signature awake on a
	// thrall is the Standard Bearer's Leading the Horde - and that one
	// lives in applyTemporaryBonuses, behind Lingering Memory.

	// archers stay archers: the death record's slot snapshot says who
	// carried a real ranged weapon
	if (record != null && ("Slots" in record) && record.Slots != null && ("Ranged" in record.Slots))
		e.getFlags().set("NecroArcher", true);

	e.getFlags().set("NecroCorpseTile", "T" + _tile.Coords.X + "_" + _tile.Coords.Y);

	::logInfo("[NecroOrigin] thrall raised: type=" + sourceType + " uid=" + (("NecroUID" in corpse) ? corpse.NecroUID : "?") + (smart ? " brains" : " dumb"));
	return e;
}

// Soul Rip (tier 5, 3.3.36) helpers. The risen table doubles as the mod's
// own maintained list of human entity types - only those can be ripped.
::NecroOrigin.isSoulRipHuman <- function ( _entity )
{
	if (_entity == null) return false;
	::NecroOrigin.buildRisenTable();
	local t = -1;
	try { t = _entity.getType(); } catch (e) { return false; }
	if (t < 0) return false;
	return ::NecroOrigin.getRisenRow(t) != null;
}

// The walking dead do not limp (3.3.39, master's review): every injury -
// permanent ones included - and every bleed/poison tick is rinsed out of
// the husk at conversion, since the Soul-Ripped package makes him immune
// to all of it anyway. Icons for what he can never suffer again are pure
// clutter.
::NecroOrigin.rinseThrallWounds <- function ( _entity )
{
	local container = null;
	try { container = _entity.getSkills(); } catch (e) { return; }
	if (container == null) return;
	local ids = [];
	try { foreach (sk in container.getAllSkillsOfType(::Const.SkillType.Injury)) ids.push(sk.getID()); } catch (e) {}
	try { foreach (sk in container.getAllSkillsOfType(::Const.SkillType.PermanentInjury)) ids.push(sk.getID()); } catch (e) {}
	try {
		foreach (sk in container.m.Skills)
		{
			local id = sk.getID();
			if ((id.find("bleeding") != null || id.find("poison") != null) && ids.find(id) == null) ids.push(id);
		}
	} catch (e) {}
	foreach (id in ids)
	{
		try { container.removeByID(id); } catch (e) {}
	}
}

// Turn a LIVING human into a zombie thrall where it stands - the witch's
// charm trick, but permanent and necromantic: NO death, NO corpse, NO
// raise flow. The body keeps every skill it had in life and takes the
// Soul-Ripped mark (-20% to the seven, Hitpoints exempt - 3.3.45). Deliberately NOT tagged with
// NecroSourceType/NecroCorpseUID: there is no death record, so Permanent
// Resurrection has nothing to bind and rightly refuses the husk.
::NecroOrigin.convertToThrall <- function ( _user, _entity )
{
	// World-map bookkeeping BEFORE the flip, exactly what a real death does
	// (actor.nut onDeath/onRetreat): a tactical entity is struck off its
	// world party's troop roster only when it DIES or FLEES. A soul-ripped
	// convert does neither - and in 3.3.36 a barbarian camp kept the
	// converted pillager as a surviving garrison unit because of it. Strike
	// him off by hand; no corpse is spawned anywhere in this flow.
	local wt = null;
	try { wt = _entity.getWorldTroop(); } catch (e) { wt = null; }
	if (wt != null)
	{
		if (("Party" in wt) && wt.Party != null)
		{
			try { if (!wt.Party.isNull()) wt.Party.removeTroop(wt); } catch (e) {}
		}
		_entity.setWorldTroop(null);
	}

	local f = _user.getFaction();
	if (f == ::Const.Faction.Player) f = ::Const.Faction.PlayerAnimals;
	_entity.setFaction(f);
	try { _entity.getSprite("socket").setBrush(_user.getSprite("socket").getBrush().Name); } catch (e) {}
	_entity.getFlags().set("NecroTemporaryThrall", true);
	_entity.getFlags().set("NecroSoulRipped", true);
	_entity.getFlags().set("undead", true);

	// the grave shows on him (3.3.37 / 3.3.38 - master's order: a soul-ripped
	// body turns undead LOOKING and SOUNDING too, exactly the raised-thrall
	// package - Rotting Flesh rot over his own face and hair, undead voice)
	::NecroOrigin.zombifyThrall(_entity);
	::NecroOrigin.undeadVoice(_entity);
	// the master's own conversion sounds - ONE random pick from his pack,
	// played exactly when the victim turns (3.3.47); the use-cast sound
	// rides m.SoundOnUse on the skill itself
	try
	{
		local ripReady = [
			"sounds/enemies/necro_soul_rip_ready_01.wav",
			"sounds/enemies/necro_soul_rip_ready_02.wav",
			"sounds/enemies/necro_soul_rip_ready_03.wav",
			"sounds/enemies/necro_soul_rip_ready_04.wav",
			"sounds/enemies/necro_soul_rip_ready_05.wav",
			"sounds/enemies/necro_soul_rip_ready_06.wav",
			"sounds/enemies/necro_soul_rip_ready_07.wav",
			"sounds/enemies/necro_soul_rip_ready_08.wav",
			"sounds/enemies/necro_soul_rip_ready_09.wav",
			"sounds/enemies/necro_soul_rip_ready_10.wav",
			"sounds/enemies/necro_soul_rip_ready_11.wav",
			"sounds/enemies/necro_soul_rip_ready_12.wav",
			"sounds/enemies/necro_soul_rip_ready_13.wav",
			"sounds/enemies/necro_soul_rip_ready_14.wav",
			"sounds/enemies/necro_soul_rip_ready_15.wav",
			"sounds/enemies/necro_soul_rip_ready_16.wav",
			"sounds/enemies/necro_soul_rip_ready_17.wav",
			"sounds/enemies/necro_soul_rip_ready_18.wav",
			"sounds/enemies/necro_soul_rip_ready_19.wav",
			"sounds/enemies/necro_soul_rip_ready_20.wav",
			"sounds/enemies/necro_soul_rip_ready_21.wav",
			"sounds/enemies/necro_soul_rip_ready_22.wav",
			"sounds/enemies/necro_soul_rip_ready_23.wav"
		];
		::Sound.play(ripReady[::Math.rand(0, ripReady.len() - 1)], ::Const.Sound.Volume.Actor, _entity.getPos());
	}
	catch (e) { ::logWarning("[NecroOrigin] soul rip ready sound: " + e); }

	// rinse the wounds of the living out of the husk, and take the fear
	// flags off his token through the PROPER setter (3.3.39 - m.MoraleState
	// poked directly left the Wavering/Fleeing decals hanging over a
	// walking corpse that does no morale at all)
	::NecroOrigin.rinseThrallWounds(_entity);
	try { _entity.setMoraleState(::Const.MoraleState.Ignore); } catch (e) {}

	// The husk stands with the risen dead's health, not the living man's
	// (3.3.45, master's review: "здоровье как у траллов от Raise Dead").
	// EVERY human corpse in vanilla rises via zombie_player, so the bar a
	// Raise Dead thrall shows is exactly Const.Tactical.Actor.ZombiePlayer -
	// hand that very base over BEFORE applyTemporaryBonuses, so Greater
	// Thralls stacks on it the same way it does on a risen thrall. Falls
	// back to the plain Zombie row, then silently keeps the man's own.
	try
	{
		local row = null;
		try { row = ::Const.Tactical.Actor.ZombiePlayer; } catch (e) {}
		if (row == null) { try { row = ::Const.Tactical.Actor.Zombie; } catch (e) {} }
		if (row != null && ("Hitpoints" in row) && row.Hitpoints > 0)
			_entity.getBaseProperties().Hitpoints = row.Hitpoints;
	}
	catch (e) { ::logWarning("[NecroOrigin] soul rip hp swap: " + e); }

	_entity.getSkills().add(this.new("scripts/skills/effects/necro_soul_ripped_effect"));
	try { _entity.getSkills().update(); } catch (e) {}

	// Full thrall package perks and all (3.3.44, master's order): Greater
	// Thralls, Grave Hardened, Lingering Memory, Sharing the Brains,
	// Contagion - everything a Raise Dead thrall would get, because this
	// IS one, minus the dying part. The Lingering Memory pool is empty
	// (no death record), the rest applies normally.
	try { ::NecroOrigin.applyTemporaryBonuses(_user, _entity); } catch (e) { ::logWarning("[NecroOrigin] soul rip temp bonuses: " + e); }

	// and the husk stands a full bar high, exactly like a freshly risen
	// thrall ("здоровье как у обычных траллов") - no more 1-HP scraps
	try
	{
		_entity.getSkills().update();
		_entity.setHitpoints(_entity.getHitpointsMax());
	}
	catch (e) {}
	_entity.setDirty(true);

	// if the last hostile just changed sides, the battle is over - and it
	// is a VICTORY, even when nothing technically died yet (3.3.37)
	try
	{
		if (::Tactical.Entities.getHostilesNum() == 0)
			::Tactical.Entities.setLastCombatResult(::Const.Tactical.CombatResult.EnemyDestroyed);
		::Tactical.Entities.checkCombatFinished();
	}
	catch (e) {}
	::logInfo("[NecroOrigin] soul rip conversion: " + _entity.getName() + " type=" + _entity.getType());
	return _entity;
}

// Paint the soul-ripped husk with the exact Rotting Flesh recipe the
// Permanent Resurrection brothers wear (3.3.38, master's correction): the
// head and body stay the man's OWN - brushes untouched, only drained to
// grave-green with the rot layered on top, and the hair on his head and
// chin is NEVER swapped (Legends' own trait rolls zombie wigs, ours does
// not). The rot layer redraws itself by missing health through an
// onUpdateInjuryLayer override, or the first scratch would paint plain
// human skin back over the dead man.
::NecroOrigin.zombifyThrall <- function ( _entity )
{
	try
	{
		local head = _entity.getSprite("head");
		head.Saturation = 0.5;
		head.varySaturation(0.2);
		head.Color = ::createColor("#c1ddaa");
		head.varyColor(0.05, 0.05, 0.05);
		local body = _entity.getSprite("body");
		body.Color = head.Color;
		body.Saturation = head.Saturation;
		local blood = _entity.getSprite("body_blood");
		blood.setBrush("bust_body_bloodied_02");
		blood.Visible = true;
		local dirt = _entity.getSprite("dirt");
		dirt.setBrush("bust_body_dirt_02");
	}
	catch (e) { ::logWarning("[NecroOrigin] zombifyThrall paint: " + e); }

	try
	{
		// rot mask type 4 - NOT a random one (3.3.45): vanilla hardcodes
		// InjuryType = 4 into every human corpse's ghost data (human.nut),
		// so every Raise Dead thrall wears zombify_04 in life and leaves
		// zombify_04_dead when put down. The convert wears the same mask,
		// standing and lying.
		_entity.m.rawset("InjuryType", 4);
		_entity.onUpdateInjuryLayer = function ()
		{
			local injury = this.getSprite("injury");
			local injuryBody = this.getSprite("injury_body");
			local hp = this.m.Hitpoints.tofloat();
			local maxHp = this.getHitpointsMax().tofloat();
			local p = maxHp > 0.0 ? hp / maxHp : 0.0;
			local t = ("InjuryType" in this.m) ? this.m.InjuryType : 1;
			local brush = p > 0.5 ? "zombify_0" + t : "zombify_0" + t + "_injured";
			if (!injury.HasBrush || injury.getBrush().Name != brush) injury.setBrush(brush);
			injuryBody.setBrush(p > 0.5 ? "zombify_body_01" : "zombify_body_02");
			injury.Visible = true;
			injuryBody.Visible = true;
			this.setDirty(true);
		};
		_entity.onUpdateInjuryLayer();
	}
	catch (e) { ::logWarning("[NecroOrigin] zombifyThrall layers: " + e); }
}

// The voice of the horde: the husk growls, moans and dies with the very
// sound sets a raised zombie carries (zombie.nut / Rotting Flesh
// onCombatStarted), and its rising is announced with the rise growl.
::NecroOrigin.undeadVoice <- function ( _entity )
{
	try { _entity.m.Sound[::Const.Sound.ActorEvent.NoDamageReceived] = ["sounds/enemies/zombie_idle_14.wav", "sounds/enemies/zombie_idle_15.wav", "sounds/enemies/zombie_idle_16.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.DamageReceived] = ["sounds/enemies/zombie_hurt_01.wav", "sounds/enemies/zombie_hurt_02.wav", "sounds/enemies/zombie_hurt_03.wav", "sounds/enemies/zombie_hurt_04.wav", "sounds/enemies/zombie_hurt_05.wav", "sounds/enemies/zombie_hurt_06.wav", "sounds/enemies/zombie_hurt_07.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Death] = ["sounds/enemies/zombie_death_01.wav", "sounds/enemies/zombie_death_02.wav", "sounds/enemies/zombie_death_03.wav", "sounds/enemies/zombie_death_04.wav", "sounds/enemies/zombie_death_05.wav", "sounds/enemies/zombie_death_06.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Resurrect] = ["sounds/enemies/zombie_rise_01.wav", "sounds/enemies/zombie_rise_02.wav", "sounds/enemies/zombie_rise_03.wav", "sounds/enemies/zombie_rise_04.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Fatigue] = ["sounds/enemies/zombie_bite_01.wav", "sounds/enemies/zombie_bite_02.wav", "sounds/enemies/zombie_bite_03.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Flee] = _entity.m.Sound[::Const.Sound.ActorEvent.Fatigue]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Idle] = ["sounds/enemies/zombie_idle_01.wav", "sounds/enemies/zombie_idle_02.wav", "sounds/enemies/zombie_idle_03.wav", "sounds/enemies/zombie_idle_04.wav", "sounds/enemies/zombie_idle_05.wav", "sounds/enemies/zombie_idle_06.wav", "sounds/enemies/zombie_idle_07.wav", "sounds/enemies/zombie_idle_08.wav", "sounds/enemies/zombie_idle_09.wav", "sounds/enemies/zombie_idle_10.wav", "sounds/enemies/zombie_idle_11.wav", "sounds/enemies/zombie_idle_12.wav", "sounds/enemies/zombie_idle_13.wav"]; } catch (e) {}
	try { _entity.m.Sound[::Const.Sound.ActorEvent.Move] = _entity.m.Sound[::Const.Sound.ActorEvent.Fatigue]; } catch (e) {}
	try { _entity.m.SoundPitch = ::Math.rand(70, 120) * 0.01; } catch (e) {}
}

// Full kit snapshot for a dying actor, taken by the item_container.dropAll
// hook (see necro_hooks.nut). WHY: vanilla human.onDeath creates the corpse
// and drops all changeable items to the ground BEFORE the actor-level
// onDeath (where our identity capture lives) ever runs - by then only
// armor and helmets remain in the container, so weapons were invisible to
// the raise guarantee. Staged right before the drop, consumed by the death
// record hook, fresh for every death.
::NecroOrigin.StagedGear <- {};

// Real bows and crossbows only. A throwing axe answers "RangedWeapon"-type
// questions with a yes (and even carries the Ammo flag), so the type flags
// alone keep lying about who was an archer: range >= 5 plus "not its own
// ammo" is the honest test.
::NecroOrigin.isTrueRangedWeapon <- function ( _item )
{
	if (_item == null || !_item.isItemType(::Const.Items.ItemType.RangedWeapon)) return false;
	if (_item.isItemType(::Const.Items.ItemType.Ammo)) return false; // throwing hybrid
	return _item.getRangeMax() >= 5;
}

// Is this one carrying a real bow/crossbow ANYWHERE? A stance-drilled
// shooter bumped in a clinch holds steel while its bow rots in the bag -
// it is still a shooter worth a dead guardian's time. Throwing axes, as
// ever, do not count.
::NecroOrigin.isCarryingRanged <- function ( _actor )
{
	local items = null;
	try { items = _actor.getItems(); } catch (e) { items = null; }
	if (items == null) return false;

	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	if (mh != null && ::NecroOrigin.isTrueRangedWeapon(mh)) return true;
	foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (it != null && ::NecroOrigin.isTrueRangedWeapon(it)) return true;
	}
	return false;
}

// Is a living ENEMY of _ward standing right next to _tile? Decides whether a
// rotation landing on _tile actually FREES the shooter: if some hostile (from
// the ward's side of the field) has a tile beside the destination, the
// shooter would step from one zone of control straight into another - a
// rescue that rescues nothing, which the drill refuses to perform.
::NecroOrigin.tileHasAdjacentEnemy <- function ( _tile, _ward )
{
	if (_tile == null || _ward == null) return false;

	local allied = _ward.getAlliedFactions();
	if (allied == null) allied = [];
	if (allied.find(_ward.getFaction()) == null) allied.push(_ward.getFaction());

	for (local i = 0; i < 6; i = i + 1)
	{
		if (!_tile.hasNextTile(i)) continue;
		local nt = _tile.getNextTile(i);
		if (nt == null || !nt.IsOccupiedByActor) continue;

		local oe = nt.getEntity();
		if (oe == null) continue;

		local alive = true;
		try { alive = oe.isAlive(); } catch (e) { alive = false; }
		if (!alive) continue;

		if (allied.find(oe.getFaction()) == null) return true;
	}

	return false;
}

// Is a hostile unit standing right next to this one? Kept dependency-free
// (no agent states, no behavior helpers) so equipment juggling code can ask
// the question anywhere without dragging the whole AI framework along.
::NecroOrigin.thrallInMeleeRange <- function ( _entity )
{
	local t = null;
	try { t = _entity.getTile(); } catch (e) { t = null; }
	if (t == null) return false;

	local allied = _entity.getAlliedFactions();
	if (allied == null) allied = [];
	if (allied.find(_entity.getFaction()) == null) allied.push(_entity.getFaction());

	for (local i = 0; i < 6; i = i + 1)
	{
		if (!t.hasNextTile(i)) continue;
		local nt = t.getNextTile(i);
		if (nt == null || !nt.IsOccupiedByActor) continue;
		local o = nt.getEntity();
		if (o == null) continue;
		try
		{
			if (o.isAlive() && allied.find(o.getFaction()) == null) return true;
		}
		catch (e) {}
	}
	return false;
}

::NecroOrigin.stageDeathGear <- function ( _actor )
{
	if (_actor == null) return;
	local items = _actor.getItems();
	if (items == null) return;

	local pathOf = function ( _item )
	{
		if (_item == null) return null;
		local p = ::IO.scriptFilenameByHash(_item.ClassNameHash);
		return (p != null && p != "") ? p : null;
	};

	local gear = [];
	local slots = {};
	local instances = [];
	local ammoScripts = [];
	foreach (item in items.getAllItems())
	{
		local p = pathOf(item);
		if (p == null) continue;
		gear.push(p);

		// The ORIGINAL item instance joins the record (weapons, shields and
		// quivers only - armor stays on the corpse and answers no
		// reclamation questions). At raise time these live references are
		// how the mod tells "lying on the field somewhere" apart from
		// "already pocketed by your side" and "eaten by the loot filter".
		if (item.isItemType(::Const.Items.ItemType.Weapon)
			|| item.isItemType(::Const.Items.ItemType.Shield)
			|| item.isItemType(::Const.Items.ItemType.Ammo))
		{
			local entry = {};
			entry.Path <- p;
			entry.Item <- item;
			// the paint it bore in life: noble shields live and die by
			// Faction + Variant, so a piece reforged from memory must come
			// back wearing the same colours
			try
			{
				if (("Variant" in item.m) && item.m.Variant != null) entry.Variant <- item.m.Variant;
				if (("Faction" in item.m) && item.m.Faction != null) entry.Faction <- item.m.Faction;
			}
			catch (e) {}
			instances.push(entry);
			if (item.isItemType(::Const.Items.ItemType.Ammo)) ammoScripts.push(p);
		}
	}

	local p = pathOf(items.getItemAtSlot(::Const.ItemSlot.Mainhand));
	if (p != null) slots.Mainhand <- p;
	local offhandItem = items.getItemAtSlot(::Const.ItemSlot.Offhand);
	p = pathOf(offhandItem);
	if (p != null)
	{
		slots.Offhand <- p;
		if (offhandItem != null && offhandItem.isItemType(::Const.Items.ItemType.Shield))
			slots.OffhandShield <- p;
	}
	p = pathOf(items.getItemAtSlot(::Const.ItemSlot.Ammo));
	if (p != null) slots.Ammo <- p;

	// A shooter in life? Real bows/crossbows only - a fistful of throwing
	// axes never made anybody an archer (see isTrueRangedWeapon).
	foreach (item in items.getAllItems())
	{
		if (!::NecroOrigin.isTrueRangedWeapon(item)) continue;
		local rp = pathOf(item);
		if (rp == null) continue;
		slots.Ranged <- rp;
		break;
	}

	::NecroOrigin.StagedGear[_actor.getID() + ""] <- { Gear = gear, Slots = slots, Instances = instances, AmmoScripts = ammoScripts };
}
// Free the thrall's hand(s) for a fresh grip and equip the weapon. Whatever
// was held goes to the bag, or, failing that, to the floor at its feet.
// Handles the two-hander-versus-shield collision the raw item container
// API would just refuse. Returns true when the weapon ended up equipped.
::NecroOrigin.thrallHoldWeapon <- function ( _items, _entity, _weapon )
{
	if (_weapon == null) return false;
	local mh = _items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	local oldMH = mh != null && mh.isItemType(::Const.Items.ItemType.Weapon) ? mh : null;
	local oldOff = null;

	if (_weapon.getCurrentSlotType() == ::Const.ItemSlot.Bag) _items.removeFromBag(_weapon);
	if (oldMH != null) _items.unequip(oldMH);
	if (_weapon.isItemType(::Const.Items.ItemType.TwoHanded))
	{
		oldOff = _items.getItemAtSlot(::Const.ItemSlot.Offhand);
		if (oldOff != null) _items.unequip(oldOff);
	}

	if (_items.equip(_weapon) && _weapon.isEquipped())
	{
		foreach (old in [oldMH, oldOff])
		{
			if (old == null) continue;
			if (!_items.addToBag(old))
			{
				local t = _entity.getTile();
				if (t != null)
				{
					old.m.Tile = t;
					t.Items.push(old);
					t.IsContainingItems = true;
				}
			}
		}
		return true;
	}

	// rollback, best effort
	if (oldOff != null) _items.equip(oldOff);
	if (oldMH != null) _items.equip(oldMH);
	return false;
}

// ===========================================================================
// Gear memory of the origin - the reclamation machinery, installed by the
// tier-7 perk Sharing the Brains like every other awakened trick (without
// the perk a thrall is a plain dumb vanilla zombie: default loot drops, no
// reclamation, rises unarmed when its kit did not survive). The death
// record holds the ORIGINAL item instances
// of everything the unit carried (captured pre-drop in stageDeathGear), so
// at raise time each piece meets exactly one of three fates:
//   * still lying on the field  -> handed back AS-IS (moved, never cloned),
//     an archer reaching for its bow first, its shield and quiver after,
//     spares to the bag.
//   * already pocketed          -> a brother stripped the corpse or another
//     thrall scavenged the piece. NOTHING is conjured in its place: a
//     stripped corpse rises stripped (log: "rises bare ...").
//   * eaten by the loot filter  -> NPC weapons under 12 condition and the
//     flat 10% vanish roll destroyed it outright, so it is reforged whole
//     from the death record (the dark arts are generous that way).
// On top, the battlefield memory (the battle-start weapon snapshot) remembers
// the weapons the fight shattered BEFORE the killing blow - those never
// reached the staging hook at all.
// ===========================================================================

// Is this item lying loose on a battlefield tile? Answers the tile or null.
// Ground items sit in no container (slot type None) and know their tile.
::NecroOrigin.itemGroundTile <- function ( _item )
{
	if (_item == null) return null;
	try
	{
		if (_item.getCurrentSlotType() != ::Const.ItemSlot.None) return null;
		local t = null;
		try { t = _item.m.Tile; } catch (e) { t = null; }
		return t;
	}
	catch (e) { return null; }
}

// Where is this piece of the dead unit's kit now? Answers with the ORIGINAL
// item instance when it still lies on the field, the string "looted" when a
// living fighter (a brother stripping the corpse, another thrall of yours,
// honestly anyone breathing) already carries it, and null when it is gone
// for good. _used tracks instances already handed out during this very
// raise, so a unit that died with two identical quivers can never receive
// the same one twice.
::NecroOrigin.findOriginalItem <- function ( _record, _path, _used )
{
	if (_record == null || !("Instances" in _record) || _record.Instances == null) return null;

	local looted = false;
	foreach (entry in _record.Instances)
	{
		if (entry == null || !("Path" in entry) || entry.Path != _path) continue;
		if (!("Item" in entry) || entry.Item == null) continue;
		local it = entry.Item;
		if (_used != null && _used.find(it) != null) continue;

		try
		{
			if (it.getCurrentSlotType() == ::Const.ItemSlot.None)
			{
				// In no container: either lying on a tile (answer it) or
				// fully deleted (treat as destroyed).
				if (::NecroOrigin.itemGroundTile(it) != null) return it;
			}
			else
			{
				local holder = null;
				try
				{
					local c = it.getContainer();
					if (c != null)
					{
						local a = c.getActor();
						holder = (a != null && !a.isNull()) ? a.get() : null;
					}
				}
				catch (e) { holder = null; }

				// A living holder = the piece changed pockets before the
				// raise. A dead one = it never left the corpse, i.e. the
				// loot filter destroyed it as far as the field cares (the
				// corpse keeps only its harness).
				if (holder != null && holder.isAlive()) looted = true;
			}
		}
		catch (e) { /* stale reference - the item no longer exists */ }
	}

	return looted ? "looted" : null;
}

// Does the death record know this script path as a weapon?
::NecroOrigin.recordPathIsWeapon <- function ( _record, _path )
{
	if (_record == null || !("Instances" in _record) || _record.Instances == null) return false;
	foreach (entry in _record.Instances)
	{
		if (entry == null || !("Path" in entry) || entry.Path != _path) continue;
		if (!("Item" in entry) || entry.Item == null) continue;
		try { if (entry.Item.isItemType(::Const.Items.ItemType.Weapon)) return true; }
		catch (e) {}
	}
	return false;
}

::NecroOrigin.thrallHasHandWeapon <- function ( _items )
{
	local mh = _items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	return mh != null && mh.isItemType(::Const.Items.ItemType.Weapon);
}

// Take an item that lies on a battlefield tile and put it to use: into the
// hand for a weapon (thrallHoldWeapon swallows the two-hander-versus-shield
// collision), into its natural slot otherwise. Detaches it from its tile.
::NecroOrigin.thrallEquipGroundItem <- function ( _entity, _items, _item, _toHand )
{
	if (_item == null) return false;
	local ok = false;
	if (_toHand)
	{
		ok = ::NecroOrigin.thrallHoldWeapon(_items, _entity, _item);
	}
	else
	{
		try { ok = _items.equip(_item) && _item.isEquipped(); } catch (e) { ok = false; }
	}
	if (!ok) return false;
	try { _item.removeFromTile(); } catch (e) {}
	return true;
}

// Conjure a fresh copy of a destroyed piece named by its script path. Named
// and legendary originals are sacred: they always survive as loot, so when
// one is missing here somebody else holds it - never clone those.
// The paint is part of the memory: a noble shield remembers the exact house
// colours it bore (Faction + Variant) and comes back wearing them - no
// fresh random repaint.
::NecroOrigin.reforgeItem <- function ( _record, _path )
{
	if (_path == null || _path == "") return null;
	local variant = null;
	local faction = null;
	if (_record != null && ("Instances" in _record) && _record.Instances != null)
	{
		foreach (entry in _record.Instances)
		{
			if (entry == null || !("Path" in entry) || entry.Path != _path) continue;
			if (!("Item" in entry) || entry.Item == null) continue;
			try
			{
				if (entry.Item.isItemType(::Const.Items.ItemType.Named) || entry.Item.isItemType(::Const.Items.ItemType.Legendary))
					return null;
				if (("Variant" in entry) && entry.Variant != null && variant == null) variant = entry.Variant;
				if (("Faction" in entry) && entry.Faction != null && faction == null) faction = entry.Faction;
			}
			catch (e) {}
		}
	}
	local w = null;
	try { w = ::new(_path); } catch (e) { w = null; }
	if (w == null)
	{
		::logWarning("[NecroOrigin] could not reforge " + _path);
		return null;
	}

	// repaint: house first (setFaction rebuilds the sprite from Faction +
	// Variant), then the exact pattern variant it bore in life
	if (faction != null)
	{
		try { w.setFaction(faction); } catch (e) {}
	}
	if (variant != null)
	{
		try { w.setVariant(variant); } catch (e) {}
	}
	if (faction != null || variant != null)
	{
		try { ::logInfo("[NecroOrigin] reforged gear keeps its colours: " + w.getName() + " faction=" + (faction == null ? "-" : faction) + " variant=" + (variant == null ? "-" : variant)); } catch (e) {}
	}
	return w;
}

// Reforge a weapon whole from memory and put it into the thrall's hand.
::NecroOrigin.reforgeIntoHand <- function ( _entity, _record, _path, _cloned )
{
	local items = _entity.getItems();
	if (items == null) return false;
	local w = ::NecroOrigin.reforgeItem(_record, _path);
	if (w == null) return false;
	if (!w.isItemType(::Const.Items.ItemType.Weapon)) return false;
	if (!::NecroOrigin.thrallHoldWeapon(items, _entity, w)) return false;
	_cloned.push(w);
	::logInfo("[NecroOrigin] thrall weapon reforged from the death record: " + w.getName());
	return true;
}

// Reforge a quiver whole from memory (a fresh one carries a full load).
::NecroOrigin.reforgeQuiver <- function ( _record, _path )
{
	local q = ::NecroOrigin.reforgeItem(_record, _path);
	if (q == null) return null;
	try { if (!q.isItemType(::Const.Items.ItemType.Ammo)) return null; } catch (e) { return null; }
	return q;
}

// Restore the kit a raised thrall died in. REAL items first: every original
// of its own still lying on the field changes hands exactly once (moved,
// never duplicated). The memory passes follow: the hand weapon guarantee,
// shield and quiver reforge of whatever the vanilla loot filter ate - and a
// final polish so no piece exists twice. What your side already pocketed is
// never conjured again, anywhere in this flow.
::NecroOrigin.reclaimDeathGear <- function ( _entity, _tile, _record, _uid = null )
{
	local items = _entity.getItems();
	if (items == null) return;

	local used = [];    // original instances claimed during this raise
	local cloned = [];  // items conjured from the death record this raise
	local reclaimed = 0;

	local slots = (_record != null && ("Slots" in _record) && _record.Slots != null) ? _record.Slots : {};

	// ---- (1) hand weapon, originals off the field ----------------------
	// An archer claws its bow back first, then whatever main weapon it had;
	// a melee corpse reaches straight for its old main weapon.
	local handPaths = [];
	if ("Ranged" in slots) handPaths.push(slots.Ranged);
	if ("Mainhand" in slots && handPaths.find(slots.Mainhand) == null) handPaths.push(slots.Mainhand);

	foreach (path in handPaths)
	{
		if (::NecroOrigin.thrallHasHandWeapon(items)) break;
		local found = ::NecroOrigin.findOriginalItem(_record, path, used);
		if (found == null) continue;
		if (typeof found == "string")
		{
			::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + path);
			continue;
		}
		if (::NecroOrigin.thrallEquipGroundItem(_entity, items, found, true))
		{
			used.push(found);
			reclaimed = ++reclaimed;
		}
	}

	// ---- (2) the rest of its own kit, straight off the field -----------
	// Shield into the offhand while the grip allows one, quiver into the
	// ammo slot, every other surviving piece into the bag.
	if (_record != null && ("Instances" in _record) && _record.Instances != null)
	{
		foreach (entry in _record.Instances)
		{
			if (entry == null || !("Item" in entry) || entry.Item == null) continue;
			local it = entry.Item;
			if (used.find(it) != null) continue;
			if (::NecroOrigin.itemGroundTile(it) == null) continue;

			local placed = false;
			if (it.isItemType(::Const.Items.ItemType.Weapon))
			{
				if (::NecroOrigin.thrallHasHandWeapon(items))
				{
					try { placed = items.addToBag(it) && it.isInBag(); } catch (e) {}
				}
				else
				{
					placed = ::NecroOrigin.thrallHoldWeapon(items, _entity, it);
				}
			}
			else if (it.isItemType(::Const.Items.ItemType.Shield))
			{
				local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
				local twoHanded = mh != null && mh.isItemType(::Const.Items.ItemType.TwoHanded);
				if (!twoHanded && items.getItemAtSlot(::Const.ItemSlot.Offhand) == null)
				{
					try { placed = items.equip(it) && it.isEquipped(); } catch (e) {}
				}
				if (!placed)
				{
					try { placed = items.addToBag(it) && it.isInBag(); } catch (e) {}
				}
			}
			else if (it.isItemType(::Const.Items.ItemType.Ammo))
			{
				if (items.getItemAtSlot(::Const.ItemSlot.Ammo) == null)
				{
					try { placed = items.equip(it) && it.isEquipped(); } catch (e) {}
				}
				if (!placed)
				{
					try { placed = items.addToBag(it) && it.isInBag(); } catch (e) {}
				}
			}

			if (placed)
			{
				try { it.removeFromTile(); } catch (e) {}
				used.push(it);
				reclaimed = ++reclaimed;
			}
		}
	}

	if (reclaimed > 0)
		::logInfo("[NecroOrigin] thrall reclaimed " + reclaimed + " of its own items from the field");

	// ---- (3) memory passes ----------------------------------------------
	::NecroOrigin.recoverThrallShield(_entity, _record, used, cloned);
	::NecroOrigin.guaranteeThrallWeapon(_entity, _record, _uid, used, cloned);
	::NecroOrigin.ensureThrallSidearm(_entity, _record, used, cloned);
	::NecroOrigin.ensureThrallQuiver(_entity, _record, used, cloned);
	::NecroOrigin.polishThrallLoadout(_entity, _record, cloned);
}

// The shield of the death record: the original already came back in the
// recovery pass when it survived; here the reforge speaks - whole, straight
// into the offhand, while the grip allows one (a thrall swinging a
// two-hander gets no plank). A pocketed shield stays pocketed.
::NecroOrigin.recoverThrallShield <- function ( _entity, _record, _used, _cloned )
{
	if (_record == null || !("Slots" in _record) || _record.Slots == null) return;
	if (!("OffhandShield" in _record.Slots)) return;
	local path = _record.Slots.OffhandShield;
	local items = _entity.getItems();
	if (items == null) return;
	if (items.getItemAtSlot(::Const.ItemSlot.Offhand) != null) return;

	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	if (mh != null && mh.isItemType(::Const.Items.ItemType.TwoHanded)) return;

	// a real one in the bag (bagged by the recovery pass) beats reforging
	foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (it == null || !it.isItemType(::Const.Items.ItemType.Shield)) continue;
		::NecroOrigin.thrallShoulderBaggedShield(items, it);
		return;
	}

	local found = ::NecroOrigin.findOriginalItem(_record, path, _used);
	if (typeof found == "string")
	{
		::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + path);
		return;
	}
	if (found != null)
	{
		if (::NecroOrigin.thrallEquipGroundItem(_entity, items, found, false)) _used.push(found);
		return;
	}

	local s = ::NecroOrigin.reforgeItem(_record, path);
	if (s == null) return;
	try
	{
		if (items.equip(s) && s.isEquipped())
		{
			_cloned.push(s);
			::logInfo("[NecroOrigin] thrall shield reforged from the death record: " + s.getName());
		}
	}
	catch (e) {}
}

// The house standard, worn properly: the banner of a risen standard bearer
// must fly the colours of the noble house the unit marched for. The cloth
// lives on the BEARER's sprites ("background"/"shaft", painted by
// faction_banner.updateAppearance from the item's Variant), so a reforged
// or handed-back banner can end up flying nothing at all (or a ghost
// default) when no equip-time paint happened on this body. Standard
// bearers carry their house number as entity Surcoat (zombie resurrection
// restores it from the corpse) - that answers "whose colours" even when
// the death record is thin. Called at the very end of every raise flow
// (and once more inside permanent binding); a no-op for anything else.
// ---------------------------------------------------------------------------
// The standard marches on (master's standing order, 3.3.22 - and NOT one of
// the Sharing the Brains awakened tricks: DEFAULT, perk or no perk). A
// resurrected Standard Bearer ALWAYS comes back with its banner. The
// vanilla banner is born with 0/0 condition and IsDroppedAsLoot=false, so
// it kept dying a second death inside the drop flow long before any raise
// could find it - without tier-7 gear magic the bearer rose bare. Now the
// cloth is guaranteed separately from every other fate.
// ---------------------------------------------------------------------------
::NecroOrigin.guaranteeBanner <- function ( _entity, _record )
{
	local srcType = -1;
	try { srcType = _entity.getFlags().getAsInt("NecroSourceType"); } catch (e) { srcType = -1; }
	if (srcType != ::Const.EntityType.StandardBearer) return;

	local items = _entity.getItems();
	if (items == null) return;

	// a banner already aboard (hand or bag) - nothing to reissue
	local aboard = false;
	try
	{
		local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		if (mh != null && mh.getID() == "weapon.faction_banner") aboard = true;
		if (!aboard)
		{
			foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
			{
				if (it != null && it.getID() == "weapon.faction_banner") { aboard = true; break; }
			}
		}
	}
	catch (e) {}
	if (aboard) return;

	// prefer the memory-forged cloth (keeps its house paint from the death
	// record), fresh-loom fallback otherwise
	local b = null;
	try { b = ::NecroOrigin.reforgeItem(_record, "scripts/items/weapons/faction_banner"); } catch (e) { b = null; }
	if (b == null)
	{
		try { b = ::new("scripts/items/weapons/faction_banner"); } catch (e) { b = null; }
	}
	if (b == null) return;

	local ok = false;
	try { ok = ::NecroOrigin.thrallHoldWeapon(items, _entity, b); } catch (e) { ok = false; }
	if (!ok)
	{
		try { ok = items.equip(b) && b.isEquipped(); } catch (e) { ok = false; }
	}
	if (!ok)
	{
		try { ok = items.addToBag(b) && b.isInBag(); } catch (e) { ok = false; }
	}
	if (ok)
		::logInfo("[NecroOrigin] the standard marches on: the risen bearer keeps its banner");
}

// One banner, one makeover (3.3.22, master's order): the risen cloth gets a
// proper name, a grim little epitaph and - at last - an inventory picture,
// per noble house. The vanilla faction_banner is born with a placeholder
// name, NO description and NO icon, which is exactly why a banner dragged
// into the roster through Permanent Resurrection showed as a blank slot.
// The ambition's own Battle Standard is a DIFFERENT script
// (tools/player_banner) and is never touched by this.
::NecroOrigin.dressNobleStandard <- function ( _item )
{
	if (_item == null) return;
	_item.m.Name = "Noble Standard";
	_item.m.Description = "A standard that once heartened the loyal soldiers of a noble house. Now it merely proclaims the bleak fate of anyone who dared to stand against you.";
	// born at 0/0 condition - give the risen cloth a shred of substance
	try
	{
		if (_item.m.ConditionMax < 1.0) _item.m.ConditionMax = 1.0;
		if (_item.m.Condition < 1.0) _item.m.Condition = 1.0;
	}
	catch (e) {}
	local v = 0;
	try { v = _item.m.Variant; } catch (e) { v = 0; }
	if (v < 1 || v > 10) v = 1; // unpainted cloth wears the first house's colours as placeholder
	local vn = v < 10 ? "0" + v : ("" + v);
	_item.m.IconLarge = "weapons/faction_banner/necro_noble_standard_" + vn + ".png";
	_item.m.Icon = "weapons/faction_banner/necro_noble_standard_" + vn + "_70x70.png";
}

// Find the banner this bearer carries (hand first, bag second) and dress it.
::NecroOrigin.adoptBanner <- function ( _entity )
{
	local items = null;
	try { items = _entity.getItems(); } catch (e) { items = null; }
	if (items == null) return;
	try
	{
		local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		if (mh != null && mh.getID() == "weapon.faction_banner")
		{
			::NecroOrigin.dressNobleStandard(mh);
			return;
		}
		foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
		{
			if (it != null && it.getID() == "weapon.faction_banner")
			{
				::NecroOrigin.dressNobleStandard(it);
				return;
			}
		}
	}
	catch (e) {}
}

// Is THIS the banner high in both hands? (3.3.24 aura law: Leading the
// Horde speaks only while the Noble Standard itself is held - sitting in
// the bag or the stash it is just folded cloth. A two-hander blocks the
// offhand with -1, so guard that too.)
::NecroOrigin.bearerHasBanner <- function ( _entity )
{
	local mh = null;
	try { mh = _entity.getItems().getItemAtSlot(::Const.ItemSlot.Mainhand); } catch (e) { mh = null; }
	if (mh == null || mh == -1) return false;
	local id = "";
	try { id = mh.getID(); } catch (e) { id = ""; }
	return id == "weapon.faction_banner";
}

// Put the cloth down on the DOLL (3.3.24): vanilla faction_banner paints
// the "background"/"shaft" sprites in updateAppearance but never overrides
// onUnequip, so a banner dragged to the stash kept flying on the bearer
// forever. The ambition's Battle Standard (tools/player_banner) resets the
// same sprites by hand - same manners, generic helper.
::NecroOrigin.stripBannerSprites <- function ( _entity )
{
	local stripped = false;
	try
	{
		if (_entity.hasSprite("background")) { _entity.getSprite("background").resetBrush(); stripped = true; }
		if (_entity.hasSprite("shaft")) { _entity.getSprite("shaft").resetBrush(); stripped = true; }
	}
	catch (e) { return false; }
	if (stripped) { try { _entity.setDirty(true); } catch (e) {} }
	return stripped;
}

// Roster repair pass (3.3.24): figures baked BEFORE the onUnequip fix stay
// painted - the banner in the stash, the cloth on the back. On every
// world-screen show, any banner bearer whose hands do not hold the Noble
// Standard has the doll sprites reset. Deliberately narrow (the bearer's
// own trait only): nobody else's legitimate "background" content is
// touched.
::NecroOrigin.repairBearerSprites <- function ()
{
	local roster = [];
	try
	{
		if (::World.getPlayerRoster() != null) roster = ::World.getPlayerRoster().getAll();
	}
	catch (e) { return; }
	foreach (bro in roster)
	{
		if (bro == null) continue;
		local sk = null;
		try { sk = bro.getSkills(); } catch (e) { sk = null; }
		if (sk == null) continue;
		local bearer = false;
		try { bearer = sk.hasSkill("traits.necro_leading_the_horde"); } catch (e) { bearer = false; }
		if (!bearer) continue;
		if (::NecroOrigin.bearerHasBanner(bro)) continue;
		if (::NecroOrigin.stripBannerSprites(bro))
		{
			local who = "the bearer";
			try { who = bro.getName(); } catch (e) {}
			::logInfo("[NecroOrigin] the standard lies still: " + who + "'s doll no longer wears the folded banner");
		}
	}
}

::NecroOrigin.repaintBanner <- function ( _entity, _record = null )
{
	if (_entity == null) { ::logInfo("[NecroOrigin] banner paint: no entity"); return; }

	local items = null;
	try { items = _entity.getItems(); } catch (e) { items = null; }
	if (items == null) { ::logInfo("[NecroOrigin] banner paint: no item container"); return; }

	local banner = null;
	try
	{
		local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		if (mh != null && mh.getID() == "weapon.faction_banner") banner = mh;
	}
	catch (e) { ::logInfo("[NecroOrigin] banner paint: mainhand probe threw: " + e); banner = null; }
	if (banner == null)
	{
		try
		{
			foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
			{
				if (it != null && it.getID() == "weapon.faction_banner")
				{
					banner = it;
					break;
				}
			}
		}
		catch (e) { ::logInfo("[NecroOrigin] banner paint: bag probe threw: " + e); banner = null; }
	}
	if (banner == null) { ::logInfo("[NecroOrigin] banner paint: none aboard - skipped"); return; }

	::logInfo("[NecroOrigin] banner paint: banner on board, id=" + banner.getID());

	// whose colours, in order of trust: the entity's own surcoat number
	// (standard bearers ARE marked with their house banner there), the
	// death record's captured appearance, then the item's remembered paint
	local house = null;
	local fromSurcoat = null;
	local fromRecord = null;
	local fromItem = null;
	try { fromSurcoat = _entity.m.Surcoat; } catch (e) {}
	try
	{
		if (_record != null && ("Appearance" in _record) && _record.Appearance != null && ("Surcoat" in _record.Appearance) && _record.Appearance.Surcoat != null && _record.Appearance.Surcoat != 0)
			fromRecord = _record.Appearance.Surcoat;
	}
	catch (e) {}
	try { fromItem = banner.m.Variant; } catch (e) {}
	::logInfo("[NecroOrigin] banner paint: candidates surcoat=" + (fromSurcoat == null ? "-" : fromSurcoat) + " record=" + (fromRecord == null ? "-" : fromRecord) + " item=" + (fromItem == null ? "-" : fromItem));

	if (fromSurcoat != null && fromSurcoat != 0) house = fromSurcoat;
	else if (fromRecord != null) house = fromRecord;
	else if (fromItem != null && fromItem != 0) house = fromItem;
	if (house == null || house == 0)
	{
		::logInfo("[NecroOrigin] banner paint: house unknown - left as is");
		return;
	}

	try { banner.setVariant(house); } catch (e) { ::logInfo("[NecroOrigin] banner paint: setVariant threw: " + e); }

	// paint the cloth onto this body: first the item's own updater, then a
	// manual brush plant as fall-back (some bodies never got the equip-time
	// paint because the brushes live on the bearer's own sprites)
	local painted = false;
	local hasUpdater = true;
	try { if (!(("updateAppearance" in banner) && banner.updateAppearance != null)) hasUpdater = false; } catch (e) {}
	if (hasUpdater)
	{
		try { banner.updateAppearance(); painted = true; }
		catch (e) { ::logInfo("[NecroOrigin] banner paint: updateAppearance threw: " + e); }
	}
	if (!painted)
	{
		local v = house < 10 ? "0" + house : "" + house;
		try
		{
			if (_entity.hasSprite("background") && _entity.doesBrushExist("faction_banner_" + v))
				_entity.getSprite("background").setBrush("faction_banner_" + v);
			if (_entity.hasSprite("shaft") && _entity.doesBrushExist("faction_banner_shaft"))
				_entity.getSprite("shaft").setBrush("faction_banner_shaft");
			_entity.setDirty(true);
			painted = true;
		}
		catch (e) { ::logInfo("[NecroOrigin] banner paint: manual paint threw: " + e); }
	}
	::logInfo("[NecroOrigin] banner " + (painted ? "flies the colours of its old house" : "painted NOTHING") + ": variant=" + house);
}

// ===========================================================================
// Leading the Horde auras: the banner grant/revoke pass. Sources are any
// entity carrying the thrall-side effect (leading the horde on the field)
// or the roster-side trait (a permanently risen standard bearer) - AND
// holding the Noble Standard itself in both hands (3.3.24: bagged or
// stashed cloth rallies nobody). Recipients within 5 tiles wear Unnatural
// Cohesion with the matching parameters; everyone out of reach has it
// stripped again. Banner bearers are NEVER recipients (3.3.24: two
// standards cannot trade the rhythm, and nobody ever wears the coat twice).
// Re-entrancy is barred - granting/stripping the cohesion effect re-fires
// this pass through the skills' own onAdded/onRemoved hooks.
// ===========================================================================
::NecroOrigin.HordeRefreshBusy <- false;

::NecroOrigin.refreshHordeAuras <- function ()
{
	if (::NecroOrigin.HordeRefreshBusy) return;
	if (::Tactical == null || !::Tactical.isActive()) return;

	local entities = null;
	try { entities = ::Tactical.Entities.getAllInstancesAsArray(); } catch (e) { entities = null; }
	if (entities == null) return;

	::NecroOrigin.HordeRefreshBusy = true;
	try
	{
		local hordeSources = [];   // field banners (temporary thralls)
		local herderSources = [];  // roster banners (risen brothers)
		local holders = [];        // anyone already wearing cohesion

		foreach (e in entities)
		{
			if (e == null) continue;
			local alive = false;
			try { alive = e.isAlive() && e.isPlacedOnMap(); } catch (e) { alive = false; }
			if (!alive) continue;
			local sk = null;
			try { sk = e.getSkills(); } catch (e) { sk = null; }
			if (sk == null) continue;
			try
			{
				// 3.3.24 aura law: the banner speaks only from two hands
				// holding it. A bearer whose cloth is bagged, stashed or
				// swapped away radiates NOTHING this pass (and its flock
				// falls silent, since nobody stands in range of a source).
				if (sk.hasSkill("effects.necro_leading_the_horde"))
				{
					if (::NecroOrigin.bearerHasBanner(e)) hordeSources.push(e);
				}
				else if (sk.hasSkill("traits.necro_leading_the_horde"))
				{
					if (::NecroOrigin.bearerHasBanner(e)) herderSources.push(e);
				}
				// every coat of cohesion counts (a banner bearer stripped
				// below must not slip the cheap-out)
				if (sk.getSkillByID("effects.necro_unnatural_cohesion") != null) holders.push(e);
			}
			catch (e) {}
		}

		// 3.3.21 cheap out: no banner anywhere and nobody wearing cohesion -
		// the recipient sweep would strip nothing and grant nothing, so the
		// whole pass (fired on EVERY entity movement) costs one list scan
		// and nothing more
		if (hordeSources.len() == 0 && herderSources.len() == 0 && holders.len() == 0)
		{
			::NecroOrigin.HordeRefreshBusy = false;
			return;
		}

		foreach (e in entities)
		{
			if (e == null) continue;
			local alive = false;
			try { alive = e.isAlive() && e.isPlacedOnMap(); } catch (e) { alive = false; }
			if (!alive) continue;

			local tile = null;
			try { tile = e.getTile(); } catch (e) { tile = null; }
			if (tile == null) continue;

			local isThrall = false;
			try { isThrall = e.getFlags().has("NecroTemporaryThrall"); } catch (e) { isThrall = false; }

			// 3.3.24: the standard never marches to another standard's
			// rhythm. A banner bearer (field or roster, banner in hand or
			// not) is never a recipient - two Standard Bearers cannot hand
			// each other Unnatural Cohesion, and any stale coat is shed here
			local isBearer = false;
			try
			{
				local bsk = e.getSkills();
				isBearer = bsk.hasSkill("effects.necro_leading_the_horde") || bsk.hasSkill("traits.necro_leading_the_horde");
			}
			catch (e) { isBearer = false; }
			if (isBearer)
			{
				try
				{
					if (e.getSkills().getSkillByID("effects.necro_unnatural_cohesion") != null)
						e.getSkills().removeByID("effects.necro_unnatural_cohesion");
				}
				catch (e) {}
				continue;
			}

			// a temporary thrall in the horde's radius? (the banner itself
			// marches to nobody's rhythm - 3.3.19: a source never counts
			// as a recipient of its own aura)
			local wantThrall = false;
			local srcThrall = null;
			if (isThrall)
			{
				foreach (s in hordeSources)
				{
					if (s == e) continue;
					local st = null;
					try { st = s.getTile(); } catch (e) { st = null; }
					if (st != null && tile.getDistanceTo(st) <= 5) { wantThrall = true; srcThrall = s; break; }
				}
			}

			// a company brother in the herder's radius? (source excluded,
			// same as above). 3.3.25: the dead banner speaks ONLY to the
			// dead - the risen recipient must wear the "Risen" trait
			// (effects.necro_undead_penalty, bound to every brother at
			// resurrection). Living brothers and hired steel hear nothing.
			local wantBrother = false;
			local srcBrother = null;
			if (!isThrall && herderSources.len() > 0 && e.getFaction() == ::Const.Faction.Player)
			{
				local pc = false;
				try { pc = e.isPlayerControlled(); } catch (e) { pc = false; }
				local risen = false;
				try { risen = e.getSkills().hasSkill("effects.necro_undead_penalty"); } catch (e) { risen = false; }
				if (pc && risen)
				{
					foreach (s in herderSources)
					{
						if (s == e) continue;
						local st = null;
						try { st = s.getTile(); } catch (e) { st = null; }
						if (st != null && tile.getDistanceTo(st) <= 5) { wantBrother = true; srcBrother = s; break; }
					}
				}
			}

			local eff = null;
			try { eff = e.getSkills().getSkillByID("effects.necro_unnatural_cohesion"); } catch (e) { eff = null; }

			local want = wantThrall || wantBrother;
			if (want && eff == null)
			{
				eff = ::NecroOrigin.grantSkill(e, "scripts/skills/effects/necro_unnatural_cohesion_effect");
				if (eff != null)
				{
					// stamp the grant in the log - 3.3.20: proof in the field
					// that no bearer ever marches to its own banner
					local src = wantThrall ? srcThrall : srcBrother;
					local srcName = "the banner";
					try { if (src != null) srcName = src.getName(); } catch (e) {}
					::logInfo("[NecroOrigin] cohesion: " + e.getName() + " takes the horde's rhythm from " + srcName);
				}
			}
			if (want && eff != null)
			{
				eff.m.Rate = wantThrall ? 0.05 : 0.03;
				eff.m.BrothersOnly = !wantThrall;
			}
			else if (!want && eff != null)
			{
				try { e.getSkills().removeByID("effects.necro_unnatural_cohesion"); } catch (e) {}
			}
		}
	}
	catch (e) { ::logWarning("[NecroOrigin] refreshHordeAuras: " + e); }
	::NecroOrigin.HordeRefreshBusy = false;
}

::NecroOrigin.thrallShoulderBaggedShield <- function ( _items, _shield )
{
	// shoulder a bagged shield (kept apart so recoverThrallShield reads clean)
	_items.removeFromBag(_shield);
	try
	{
		if (_items.equip(_shield) && _shield.isEquipped()) return;
	}
	catch (e) {}
	_items.addToBag(_shield);
}

// The hand weapon guarantee: a thrall rises armed. Real steel first - a
// weapon the recovery pass bagged - and only when no real weapon of its own
// exists ANYWHERE does memory speak: the death record (plus the battle-start
// snapshot, for weapons the fight shattered before the killing blow)
// reforges it whole. A weapon your side pocketed is NEVER conjured a second
// time - the thrall simply rises bare.
::NecroOrigin.guaranteeThrallWeapon <- function ( _entity, _record, _uid, _used, _cloned )
{
	local items = _entity.getItems();
	if (items == null) return;

	// 3.3.21: an archer's bow is guaranteed BEFORE any melee sidearm may
	// count as "armed". The recovery pass arms in Ranged->Mainhand order:
	// when the bow's fate was destruction it finds nothing there and the
	// DAGGER off the ground happily goes into the hand - and the old
	// early-out below then decided "armed, job done", leaving a raised
	// arbalester with knife and quiver but NO crossbow (field report
	// 3.3.20). A shooter identity must be restored first: a destroyed bow
	// is reforged straight into the hand (the blade folds into the bag),
	// a pocketed bow still rises bare, honestly.
	local slots = (_record != null && ("Slots" in _record) && _record.Slots != null) ? _record.Slots : {};
	if ("Ranged" in slots)
	{
		local bowCarried = false;
		local mh0 = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		if (mh0 != null && ::NecroOrigin.isTrueRangedWeapon(mh0)) bowCarried = true;
		if (!bowCarried)
		{
			foreach (bit0 in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
			{
				if (bit0 != null && ::NecroOrigin.isTrueRangedWeapon(bit0)) { bowCarried = true; break; }
			}
		}

		if (!bowCarried)
		{
			local bowPaths = [slots.Ranged];
			if (_uid != null && (_uid in ::NecroOrigin.BattleStartWeapons))
			{
				local mem0 = ::NecroOrigin.BattleStartWeapons[_uid];
				if (("Ranged" in mem0) && mem0.Ranged != null && bowPaths.find(mem0.Ranged) == null)
					bowPaths.push(mem0.Ranged);
			}

			foreach (bpath in bowPaths)
			{
				local bstate = ::NecroOrigin.findOriginalItem(_record, bpath, _used);
				if (typeof bstate == "string")
				{
					::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + bpath);
					break;
				}
				if (bstate != null)
				{
					// still on the field after all (stray scatter) - take it
					if (::NecroOrigin.thrallEquipGroundItem(_entity, items, bstate, true))
					{
						_used.push(bstate);
						bowCarried = true;
						break;
					}
					continue;
				}
				if (::NecroOrigin.reforgeIntoHand(_entity, _record, bpath, _cloned))
				{
					bowCarried = true;
					break;
				}
			}
		}
	}

	if (::NecroOrigin.thrallHasHandWeapon(items)) return;

	// honor the bag first: a real weapon beats any memory
	foreach (bit in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (bit == null || !bit.isItemType(::Const.Items.ItemType.Weapon)) continue;
		if (::NecroOrigin.thrallHoldWeapon(items, _entity, bit)) return;
		break;
	}

	// candidate scripts - an archer reaches for the bow first
	local candidates = [];
	slots = (_record != null && ("Slots" in _record) && _record.Slots != null) ? _record.Slots : {};
	if ("Ranged" in slots) candidates.push(slots.Ranged);
	if ("Mainhand" in slots && candidates.find(slots.Mainhand) == null) candidates.push(slots.Mainhand);

	// every other weapon it died with (spares)
	if (_record != null && ("Gear" in _record) && _record.Gear != null)
	{
		foreach (p in _record.Gear)
		{
			if (p == null || candidates.find(p) != null) continue;
			if (!::NecroOrigin.recordPathIsWeapon(_record, p)) continue;
			candidates.push(p);
		}
	}

	// the battlefield memory remembers what the fight shattered pre-death
	if (_uid != null && (_uid in ::NecroOrigin.BattleStartWeapons))
	{
		local mem = ::NecroOrigin.BattleStartWeapons[_uid];
		if (("Ranged" in mem) && mem.Ranged != null && candidates.find(mem.Ranged) == null) candidates.push(mem.Ranged);
		if (("Mainhand" in mem) && mem.Mainhand != null && candidates.find(mem.Mainhand) == null) candidates.push(mem.Mainhand);
		if (("Weapons" in mem) && mem.Weapons != null)
		{
			foreach (p in mem.Weapons)
			{
				if (p != null && candidates.find(p) == null) candidates.push(p);
			}
		}
	}

	foreach (path in candidates)
	{
		local state = ::NecroOrigin.findOriginalItem(_record, path, _used);
		if (typeof state == "string")
		{
			::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + path);
			continue;
		}
		if (state != null)
		{
			// still on the field after all (stray scatter) - take it
			if (::NecroOrigin.thrallEquipGroundItem(_entity, items, state, true))
			{
				_used.push(state);
				return;
			}
			continue;
		}
		if (::NecroOrigin.reforgeIntoHand(_entity, _record, path, _cloned)) return;
	}
}

// The sidearm guarantee: an archer whose back-up blade was eaten by the
// loot filter has nothing to draw when something closes in (the stance
// swap lives and dies by a melee option in the bag). Its own melee weapon
// from the record first - bag, never the hand, the bow stays shouldered.
::NecroOrigin.ensureThrallSidearm <- function ( _entity, _record, _used, _cloned )
{
	local items = _entity.getItems();
	if (items == null) return;
	local slots = (_record != null && ("Slots" in _record) && _record.Slots != null) ? _record.Slots : {};
	if (!("Ranged" in slots)) return; // only those who lived by the bow
	if (items.getNumberOfEmptySlots(::Const.ItemSlot.Bag) < 1) return;

	// already owns a melee option somewhere (hand or bag)?
	local checked = [];
	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	if (mh != null) checked.push(mh);
	foreach (bit in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (bit != null) checked.push(bit);
	}
	foreach (wit in checked)
	{
		if (wit.isItemType(::Const.Items.ItemType.MeleeWeapon) && !::NecroOrigin.isTrueRangedWeapon(wit)) return;
	}

	// its old melee steel, straight from memory (never the looted one)
	if (_record == null || !("Gear" in _record) || _record.Gear == null) return;
	foreach (path in _record.Gear)
	{
		if (path == null || (("Ranged" in slots) && path == slots.Ranged)) continue;
		if (!::NecroOrigin.recordPathIsWeapon(_record, path)) continue;

		local state = ::NecroOrigin.findOriginalItem(_record, path, _used);
		if (typeof state == "string")
		{
			::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + path);
			continue;
		}
		if (state != null)
		{
			// still on the field after all - bag the real one
			try
			{
				if (items.addToBag(state) && state.isInBag())
				{
					try { state.removeFromTile(); } catch (e) {}
					_used.push(state);
					return;
				}
			}
			catch (e) {}
			continue;
		}

		local w = ::NecroOrigin.reforgeItem(_record, path);
		if (w == null) continue;
		try
		{
			if (!w.isItemType(::Const.Items.ItemType.MeleeWeapon) || ::NecroOrigin.isTrueRangedWeapon(w)) continue;
			if (items.addToBag(w) && w.isInBag())
			{
				_cloned.push(w);
				::logInfo("[NecroOrigin] thrall sidearm reforged from the death record: " + w.getName());
				return;
			}
		}
		catch (e) {}
	}
}

// The quiver guarantee: an archer without bolts is a club with delusions.
// Its own real quiver from the bag first, then the original off the field,
// then memory reforges a fresh full one - a pocketed quiver is never
// conjured twice.
::NecroOrigin.ensureThrallQuiver <- function ( _entity, _record, _used, _cloned )
{
	local items = _entity.getItems();
	if (items == null) return;
	if (items.getItemAtSlot(::Const.ItemSlot.Ammo) != null) return;

	local slots = (_record != null && ("Slots" in _record) && _record.Slots != null) ? _record.Slots : {};
	if (!("Ammo" in slots)) return; // died without a quiver - rises without one

	// shoulder one only for something that can spend it
	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	local hasRanged = mh != null && mh.isItemType(::Const.Items.ItemType.RangedWeapon);
	if (!hasRanged && !("Ranged" in slots) && !_entity.getFlags().has("NecroArcher")) return;

	local path = slots.Ammo;

	// a real one in the bag first
	foreach (bit in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
	{
		if (bit == null || !bit.isItemType(::Const.Items.ItemType.Ammo)) continue;
		items.removeFromBag(bit);
		try
		{
			if (items.equip(bit) && bit.isEquipped()) return;
		}
		catch (e) {}
		items.addToBag(bit);
		break;
	}

	local state = ::NecroOrigin.findOriginalItem(_record, path, _used);
	if (typeof state == "string")
	{
		::logInfo("[NecroOrigin] rises bare - pocketed before the raise: " + path);
		return;
	}
	if (state != null)
	{
		if (::NecroOrigin.thrallEquipGroundItem(_entity, items, state, false)) _used.push(state);
		return;
	}

	local q = ::NecroOrigin.reforgeQuiver(_record, path);
	if (q == null) return;
	try
	{
		if (items.equip(q) && q.isEquipped())
		{
			_cloned.push(q);
			::logInfo("[NecroOrigin] thrall quiver reforged from the death record: " + q.getName());
		}
	}
	catch (e) {}
}

// Final sweep so no piece of the returned kit exists twice. Anything the
// dark arts just reforged dissolves again when the thrall ALSO turns out to
// hold the real one; and when a record original somehow still lies on the
// ground although its script had to be cloned this raise, the ground copy
// is disposed of. Named and legendary gear is never touched.
::NecroOrigin.polishThrallLoadout <- function ( _entity, _record, _cloned )
{
	if (_cloned == null || _cloned.len() == 0) return;
	local items = _entity.getItems();
	if (items == null) return;

	// (a) doubles in its own paws and pockets: the real one stays, the echo goes
	foreach (c in _cloned)
	{
		if (c == null) continue;
		local cslot = null;
		try { cslot = c.getCurrentSlotType(); } catch (e) { cslot = null; }
		if (cslot == null || cslot == ::Const.ItemSlot.None) continue; // never made it on

		local twin = false;
		foreach (it in items.getAllItems())
		{
			if (it == null || it == c) continue;
			if (it.ClassNameHash != c.ClassNameHash) continue;
			twin = true;
			break;
		}
		if (!twin) continue;

		try
		{
			if (cslot == ::Const.ItemSlot.Bag) items.removeFromBag(c);
			else items.unequip(c);
			::logInfo("[NecroOrigin] duplicate gear dissolved: " + c.getName());
		}
		catch (e) {}
	}

	// (b) a surviving record original of a cloned script still litters the field
	if (_record == null || !("Instances" in _record) || _record.Instances == null) return;
	foreach (entry in _record.Instances)
	{
		if (entry == null || !("Path" in entry) || !("Item" in entry) || entry.Item == null) continue;
		local it = entry.Item;

		local isCloneTwin = false;
		foreach (c in _cloned)
		{
			if (c == null) continue;
			if (c.ClassNameHash == it.ClassNameHash) { isCloneTwin = true; break; }
		}
		if (!isCloneTwin) continue;

		try
		{
			if (it.isItemType(::Const.Items.ItemType.Named) || it.isItemType(::Const.Items.ItemType.Legendary)) continue;
			if (::NecroOrigin.itemGroundTile(it) == null) continue;
			it.removeFromTile();
			::logInfo("[NecroOrigin] duplicate gear disposed of on the ground: " + it.getName());
		}
		catch (e) {}
	}
}

// ---------------------------------------------------------------------------
// Battlefield memory (DEFAULT - no perk): at the battle's first round every
// armed combatant's weapons are noted, so a weapon the fight shattered
// BEFORE the killing blow - it never reached the death staging - can still
// be reforged from memory when the corpse rises.
// getAllInstancesAsArray() hands out DIRECT references to the fighters (isNull does
// not exist on them - that killed the old snapshot), so every fighter gets its
// try/catch instead.
// ---------------------------------------------------------------------------
::NecroOrigin.snapshotLivingWeapons <- function ()
{
	if (::Tactical == null || !::Tactical.isActive()) return;

	local remembered = 0;
	local all = null;
	// getAllInstances() answers FACTION BUCKETS, not fighters - flatten them
	// with the manager's own helper (walking buckets by hand as fallback)
	try { all = ::Tactical.Entities.getAllInstancesAsArray(); } catch (e) { all = null; }
	if (all == null)
	{
		all = [];
		try
		{
			foreach (bucket in ::Tactical.Entities.getAllInstances())
			{
				if (bucket == null || typeof bucket != "array") continue;
				foreach (e in bucket)
				{
					if (e != null) all.push(e);
				}
			}
		}
		catch (e) {}
	}
	if (all == null) return;

	foreach (e in all)
	{
		try
		{
			if (e == null) continue;
			if (!e.isAlive()) continue;
			local items = e.getItems();
			if (items == null) continue;

			local weapons = [];
			local mainhand = null;
			local ranged = null;

			local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
			if (mh != null && mh.isItemType(::Const.Items.ItemType.Weapon))
			{
				local mp = ::IO.scriptFilenameByHash(mh.ClassNameHash);
				if (mp != null && mp != "") mainhand = mp;
			}

			foreach (it in items.getAllItems())
			{
				if (it == null || !it.isItemType(::Const.Items.ItemType.Weapon)) continue;
				local p = ::IO.scriptFilenameByHash(it.ClassNameHash);
				if (p == null || p == "") continue;
				weapons.push(p);
				if (ranged == null && ::NecroOrigin.isTrueRangedWeapon(it)) ranged = p;
			}

			if (weapons.len() == 0) continue;

			local entry = {};
			entry.Weapons <- weapons;
			entry.Mainhand <- mainhand;
			entry.Ranged <- ranged;
			::NecroOrigin.BattleStartWeapons[e.getID() + ""] <- entry;
			remembered = ++remembered;
		}
		catch (e2) { /* one fighter's junk drawer must not sink the memory */ }
	}

	::logInfo("[NecroOrigin] battle-start weapon snapshot: " + remembered + " armed combatants remembered");
	// 3.3.20: version stamp right in the battle log, so any freeze/bug
	// report instantly tells which build actually ran the fight
	::logInfo("[NecroOrigin] --- build " + ::NecroOrigin.Version + " active ---");
}

// --------------------------------------------------------------------------
// Sharing the Brains scavenging helpers (drives necro_ai_pickup_gear)
// --------------------------------------------------------------------------

// What is this thrall still missing? Bag items count (they can be shouldered
// without stepping anywhere), archers only care about their bow and a quiver.
::NecroOrigin.thrallWantedGear <- function ( _entity )
{
	local wants = {
		Any = false, Melee = false, Ranged = false, Shield = false, Ammo = false,
		AmmoID = "", BagWeapon = false, BagShield = false, BagAmmo = false, NeedsTile = false
	};
	local items = _entity.getItems();
	if (items == null) return wants;

	local isArcher = _entity.getFlags().has("NecroArcher");
	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	local mainWeapon = mh != null && mh.isItemType(::Const.Items.ItemType.Weapon) ? mh : null;
	local bag = items.getAllItemsAtSlot(::Const.ItemSlot.Bag);
	local off = items.getItemAtSlot(::Const.ItemSlot.Offhand);

	// The master's standing order, straight from the field: an ARMED zombie
	// never runs after dropped shinies - it already has steel, so let it
	// swing what it holds. Vanilla ai_pickup_weapon refuses armed units
	// the same way. ONE exemption, 3.3.20: a magic-marked archer whose bow
	// is truly gone (filtered at death, pocketed by a looter) is still an
	// archer - the knife in its hand does not make it less of one, and it
	// wants exactly one thing off the ground: a bow/crossbow, plus any
	// quiver to feed it. Every other armed thrall still ignores shinies.
	if (mainWeapon == null)
	{
		foreach (it in bag)
		{
			if (it != null && it.isItemType(::Const.Items.ItemType.Weapon)) { mainWeapon = it; break; }
		}
	}

	// Is any true bow/crossbow carried at all, hand or bag?
	local carriedRanged = null;
	if (mainWeapon != null && ::NecroOrigin.isTrueRangedWeapon(mainWeapon))
		carriedRanged = mainWeapon;
	else
	{
		foreach (it in bag)
		{
			if (::NecroOrigin.isTrueRangedWeapon(it)) { carriedRanged = it; break; }
		}
	}
	local bowlessArcher = isArcher && carriedRanged == null;

	if (mainWeapon != null && !bowlessArcher) return wants;

	if (isArcher)
	{
		local rw = carriedRanged;

		if (bowlessArcher)
		{
			// knife in hand or not - the bow is gone: want a bow off the
			// ground, and any quiver to feed whatever it finds
			wants.Ranged = true;
			wants.Ammo = true;
			wants.AmmoID = "";
			wants.NeedsTile = true;
		}
		else if (rw != null && rw.getCurrentSlotType() != ::Const.ItemSlot.Mainhand)
		{
			wants.BagWeapon = true;
		}

		if (rw != null && rw.getAmmoMax() > 0 && rw.getAmmoID() != "")
		{
			local ammo = items.getItemAtSlot(::Const.ItemSlot.Ammo);
			if (ammo == null || ammo.getID() != rw.getAmmoID() || ammo.getAmmo() <= 0)
			{
				foreach (it in bag)
				{
					if (it != null && it.isItemType(::Const.Items.ItemType.Ammo) && it.getID() == rw.getAmmoID() && it.getAmmo() > 0) { wants.BagAmmo = true; break; }
				}
				if (!wants.BagAmmo)
				{
					wants.Ammo = true;
					wants.AmmoID = rw.getAmmoID();
					wants.NeedsTile = true;
				}
			}
		}
		else if (wants.Ranged)
		{
			// whatever bow it finds will want a quiver too
			wants.Ammo = true;
			wants.AmmoID = "";
			wants.NeedsTile = true;
		}
		// archers never hunt for melee gear - the back-up knife stays
	}
	else
	{
		if (mainWeapon == null || mainWeapon.isItemType(::Const.Items.ItemType.RangedWeapon))
		{
			local found = false;
			foreach (it in bag)
			{
				if (it != null && it.isItemType(::Const.Items.ItemType.MeleeWeapon)) { wants.BagWeapon = true; found = true; break; }
			}
			if (!found) { wants.Melee = true; wants.NeedsTile = true; }
		}

		// a shield while the grip allows one (one-handed or empty-handed)
		local hasShield = off != null && off.isItemType(::Const.Items.ItemType.Shield);
		if (!hasShield)
		{
			local gripAllows = mainWeapon == null
				|| (!mainWeapon.isItemType(::Const.Items.ItemType.TwoHanded) && !mainWeapon.isItemType(::Const.Items.ItemType.RangedWeapon));
			if (gripAllows)
			{
				foreach (it in bag)
				{
					if (it != null && it.isItemType(::Const.Items.ItemType.Shield)) { wants.BagShield = true; break; }
				}
				if (!wants.BagShield) { wants.Shield = true; wants.NeedsTile = true; }
			}
		}
	}

	if (wants.Melee || wants.Ranged || wants.Shield || wants.Ammo || wants.BagWeapon || wants.BagShield || wants.BagAmmo) wants.Any = true;
	return wants;
}

::NecroOrigin.tileHasWantedGear <- function ( _tile, _wants )
{
	if (_tile.Items == null || _tile.Items.len() == 0) return false;
	foreach (item in _tile.Items)
	{
		if (item == null) continue;
		if (_wants.Melee && item.isItemType(::Const.Items.ItemType.MeleeWeapon)) return true;
		if (_wants.Ranged && item.isItemType(::Const.Items.ItemType.RangedWeapon)) return true;
		if (_wants.Shield && item.isItemType(::Const.Items.ItemType.Shield)) return true;
		if (_wants.Ammo && item.isItemType(::Const.Items.ItemType.Ammo) && item.getAmmo() > 0
			&& (_wants.AmmoID == "" || item.getID() == _wants.AmmoID)) return true;
	}
	return false;
}

// Bend down and take it: shoulder anything useful from the bag, then loot the
// tile following the same priorities vanilla pickupMeleeWeaponAndShield uses,
// widened for archers. The vanilla pickup behaviour is left to judge melee
// pickups on its own - this is the superset for the awakened.
// RETURNS how many items actually changed hands (the AI uses 0 as
// "this tile was a dud - stop trying").
::NecroOrigin.thrallPickupFromTile <- function ( _entity, _tile )
{
	local items = _entity.getItems();
	if (items == null) return 0;
	local isArcher = _entity.getFlags().has("NecroArcher");
	local result = 0;

	// (1) rummage in the bag first - no need to bend down for your own junk
	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	local mainWeapon = mh != null && mh.isItemType(::Const.Items.ItemType.Weapon) ? mh : null;

	if (isArcher)
	{
		// shoulder the bow from the bag - but never in a clinch; that is
		// exactly the bow->knife->bow flip-flop the stance behavior killed,
		// and the two must agree on the rule
		local inMelee = ::NecroOrigin.thrallInMeleeRange(_entity);
		if (!inMelee && (mainWeapon == null || !::NecroOrigin.isTrueRangedWeapon(mainWeapon)))
		{
			local rw = null;
			foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
			{
				if (::NecroOrigin.isTrueRangedWeapon(it)) { rw = it; break; }
			}
			if (rw != null)
			{
				items.removeFromBag(rw);
				if (mainWeapon != null)
				{
					// knife out of the hand, bow in - knife back in the bag
					items.unequip(mainWeapon);
					if (items.equip(rw))
					{
						result = result + 1;
						if (!items.addToBag(mainWeapon))
						{
							mainWeapon.m.Tile = _tile;
							_tile.Items.push(mainWeapon);
							_tile.IsContainingItems = true;
						}
					}
					else
					{
						items.equip(mainWeapon); // rollback: knife back in hand
						items.addToBag(rw);
					}
				}
				else if (items.equip(rw))
				{
					result = result + 1;
				}
				else
				{
					items.addToBag(rw);
				}
			}
		}
	}
	else if (mainWeapon == null)
	{
		foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
		{
			if (it != null && it.isItemType(::Const.Items.ItemType.MeleeWeapon))
			{
				items.removeFromBag(it);
				if (items.equip(it)) result = result + 1;
				else items.addToBag(it);
				break;
			}
		}
	}

	// matching quiver waiting in the bag?
	local wants = ::NecroOrigin.thrallWantedGear(_entity);
	if (wants.BagAmmo)
	{
		mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		local rw = (mh != null && mh.isItemType(::Const.Items.ItemType.RangedWeapon)) ? mh : null;
		if (rw != null)
		{
			foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
			{
				if (it != null && it.isItemType(::Const.Items.ItemType.Ammo) && it.getID() == rw.getAmmoID() && it.getAmmo() > 0)
				{
					items.removeFromBag(it);
					if (items.equip(it)) result = result + 1;
					else items.addToBag(it);
					break;
				}
			}
		}
	}
	if (wants.BagShield)
	{
		foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
		{
			if (it != null && it.isItemType(::Const.Items.ItemType.Shield))
			{
				items.removeFromBag(it);
				if (items.equip(it)) { result = result + 1; break; }
				items.addToBag(it);
				break;
			}
		}
	}

	// (2) off the ground
	wants = ::NecroOrigin.thrallWantedGear(_entity);
	if (!wants.NeedsTile || !_tile.IsContainingItems || _tile.Items == null) return result;

	local taken = [];

	// weapons first, so the shield check below can see what the grip allows.
	// The tile item list is never modified while it is being iterated over.
	local chosen = null;
	foreach (item in _tile.Items)
	{
		if (item == null) continue;
		local isWantedWeapon = (wants.Melee && item.isItemType(::Const.Items.ItemType.MeleeWeapon))
			|| (wants.Ranged && ::NecroOrigin.isTrueRangedWeapon(item));
		if (!isWantedWeapon) continue;
		chosen = item;
		break;
	}

	if (chosen != null && ::NecroOrigin.thrallHoldWeapon(items, _entity, chosen) && chosen.isEquipped())
		taken.push(chosen);

	wants = ::NecroOrigin.thrallWantedGear(_entity);
	if (wants.Shield)
	{
		foreach (item in _tile.Items)
		{
			if (item == null || !item.isItemType(::Const.Items.ItemType.Shield)) continue;
			if (items.equip(item) && item.isEquipped())
			{
				taken.push(item);
				break;
			}
		}
	}
	if (wants.Ammo)
	{
		mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
		local rw = (mh != null && mh.isItemType(::Const.Items.ItemType.RangedWeapon)) ? mh : null;
		local ammoID = wants.AmmoID;
		if (ammoID == "" && rw != null) ammoID = rw.getAmmoID();
		foreach (item in _tile.Items)
		{
			if (item == null || !item.isItemType(::Const.Items.ItemType.Ammo) || item.getAmmo() <= 0) continue;
			if (ammoID != "" && item.getID() != ammoID) continue;
			if (items.equip(item) && item.isEquipped())
			{
				taken.push(item);
				break;
			}
		}
	}

	foreach (item in taken) item.removeFromTile();
	result = result + taken.len();
	if (result > 0 && this.Const.AI.VerboseMode)
		::logInfo("* " + _entity.getName() + ": Scavenged " + taken.len() + " item(s) off the battlefield!");
	// a scavenged bow earns the ranged AI pair - it may never have been
	// installed for a thrall raised bowless (3.3.20)
	if (result > 0)
	{
		try { ::NecroOrigin.ensureRangedAI(_entity); } catch (e) {}
	}
	return result;
}

// Perk synergies applied to the *temporary* thrall at raise time.
::NecroOrigin.applyTemporaryBonuses <- function ( _user, _entity )
{
	// Tier 5 - Greater Thralls: +10% of the thrall's own base attributes
	// plus +10% of the base attributes the unit had in LIFE (the living
	// template, fallen back to the death record) - so a risen Raider and a
	// risen Hedge Knight are no longer the same zombie. +20 Initiative and
	// +1 Action Point on top.
	if (::NecroOrigin.hasPerkConst(_user, "NecroGreaterThralls"))
	{
		local b = _entity.getBaseProperties();
		local living = null;
		if (_entity.getFlags().has("NecroSourceType"))
			living = ::NecroOrigin.getLivingTemplate(_entity.getFlags().getAsInt("NecroSourceType"));
		if (living == null)
		{
			local rec = ::NecroOrigin.findCorpseRecord(_entity);
			if (rec != null && ("Attributes" in rec) && rec.Attributes != null && rec.Attributes.len() > 0)
				living = rec.Attributes;
		}
		foreach (key in ::NecroOrigin.AttributeKeys)
		{
			if (!(key in b)) continue;
			local bonus = b[key] * 0.10;
			if (living != null && (key in living)) bonus = bonus + living[key] * 0.10;
			b[key] = ::Math.max(1, ::Math.round(b[key] + bonus));
		}
		b.Initiative += 20;
		b.ActionPoints += 1;
		_entity.setHitpoints(_entity.getBaseProperties().Hitpoints);
	}

	// Tier 4 - Grave Hardened: every undead gets Steel Brow + Pathfinder
	if (::NecroOrigin.hasPerkConst(_user, "NecroGraveHardened"))
		::NecroOrigin.grantGraveHardened(_entity);

	// Tier 6 - Lingering Memory: the thrall remembers 5-7 random perks it had in life
	if (::NecroOrigin.hasPerkConst(_user, "NecroLingeringMemory"))
	{
		local pool = [];
		local record = ::NecroOrigin.findCorpseRecord(_entity);
		if (record != null && ("Perks" in record) && record.Perks != null)
			pool = clone record.Perks;

		local granted = 0;
		local count = ::Math.min(pool.len(), ::Math.rand(5, 7));
		for (local i = 0; i < count; i = i + 1)
		{
			local idx = ::Math.rand(0, pool.len() - 1);
			if (::NecroOrigin.grantPerkByID(_entity, pool[idx])) granted = granted + 1;
			pool.remove(idx);
		}
		::logInfo("[NecroOrigin] lingering memory: granted=" + granted + "/" + count);
	}

	// Tier 7 - Sharing the Brains: armed bite gate, shield drill, rotation
	// and shooters (see the function for the gory details)
	if (::NecroOrigin.hasPerkConst(_user, "NecroSharingTheBrains"))
		::NecroOrigin.applySharingTheBrains(_entity);

	// Tier 7 - Contagious Strikes: poison in the teeth (the rise-on-kill
	// half is in the death hook - anything this thrall slays is queued to
	// rise at the start of the next round)
	if (::NecroOrigin.hasPerkConst(_user, "NecroContagiousStrikes"))
		::NecroOrigin.grantSkill(_entity, "scripts/skills/effects/necro_contagion_effect");

	// The banner remembers its work - but only for an awakened master
	// (3.3.27, master's order, superseding the 3.3.22 default): a
	// resurrected Standard Bearer leads the horde ONLY with Lingering
	// Memory taken - the memory of WHO marched behind the cloth must be
	// there for the cloth to lead anything. Without the perk the thrall
	// still rises with the banner in hand (3.3.22 default, an item, not
	// an awakening), it simply rallies nobody. The ROSTER-side trait of a
	// permanently bound bearer is unaffected - brothers as usual.
	local srcType = -1;
	if (_entity.getFlags().has("NecroSourceType")) srcType = _entity.getFlags().getAsInt("NecroSourceType");
	if (srcType == ::Const.EntityType.StandardBearer && ::NecroOrigin.hasPerkConst(_user, "NecroLingeringMemory") && ::NecroOrigin.grantSkill(_entity, "scripts/skills/effects/necro_leading_the_horde_effect") != null)
		::logInfo("[NecroOrigin] leading the horde: the standard bearer rallies the thralls");

	// keep the horde's aura honest after anything above added or removed
	try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}

	_entity.getSkills().update();
}

::NecroOrigin.grantGraveHardened <- function ( _entity )
{
	::NecroOrigin.grantPerkConst(_entity, "SteelBrow");
	::NecroOrigin.grantPerkConst(_entity, "Pathfinder");
}

// Contagious Strikes, rise half: at every round change, anything slain by a
// temporary thrall during the previous one crawls back up as a temporary
// thrall of yours (its corpse is still warm). Entries carry tile coords
// only - a corpse that has been looted or a tile that got reoccupied is
// silently skipped.
::NecroOrigin.processContagionRound <- function ()
{
	if (::NecroOrigin.ContagionPending.len() == 0) return;

	local pending = ::NecroOrigin.ContagionPending;
	::NecroOrigin.ContagionPending = [];

	if (::Tactical == null || !::Tactical.isActive()) return;
	local necro = ::NecroOrigin.findNecromancer();
	if (necro == null || !necro.isAlive()) return;
	if (!::NecroOrigin.hasPerkConst(necro, "NecroContagiousStrikes")) return;

	foreach (p in pending)
	{
		try
		{
			local tile = ::Tactical.getTile(p.X, p.Y);
			if (tile == null) continue;
			if (!tile.IsEmpty) continue;
			if (!tile.Properties.has("Corpse") || tile.Properties.get("Corpse") == null) continue;

			local entity = ::NecroOrigin.resurrectAsThrall(necro, tile);
			if (entity == null) continue;

			::NecroOrigin.applyTemporaryBonuses(necro, entity);
			// one clean climb out of the ground, package complete (3.3.48)
			try { entity.riseFromGround(); } catch (e) {}
			if (tile.IsVisibleForPlayer && ::Const.Tactical.RaiseUndeadParticles.len() != 0)
			{
				foreach (fx in ::Const.Tactical.RaiseUndeadParticles)
				{
					::Tactical.spawnParticleEffect(true, fx.Brushes, tile, fx.Delay, fx.Quantity, fx.LifeTimeQuantity, fx.SpawnRate, fx.Stages);
				}
			}
			::Tactical.EventLog.log("The fallen foe claws its way back up - bound to your will this time.");
			::logInfo("[NecroOrigin] contagion rises at " + p.X + "," + p.Y);
		}
		catch (e) { ::logWarning("[NecroOrigin] contagion rise: " + e); }
	}
}

::NecroOrigin.grantPerkByID <- function ( _entity, _perkID )
{
	if (_perkID == null || _perkID == "") return false;
	if (_entity.getSkills().hasSkill(_perkID)) return false;

	local script = null;
	if (("LookupMap" in ::Const.Perks) && (_perkID in ::Const.Perks.LookupMap))
	{
		script = ::Const.Perks.LookupMap[_perkID].Script;
	}
	else
	{
		foreach (def in ::Const.Perks.PerkDefObjects)
		{
			if (def != null && ("ID" in def) && def.ID == _perkID) { script = def.Script; break; }
		}
	}

	if (script == null) return false;
	try { _entity.getSkills().add(::new(script)); return true; }
	catch (e) { ::logWarning("[NecroOrigin] perk " + _perkID + ": " + e); }
	return false;
}

// ===========================================================================
// Permanent Resurrection - bind a thrall into the roster for good
// ===========================================================================

::NecroOrigin.isHumanThrall <- function ( _actor )
{
	if (_actor == null) return false;
	if (!_actor.getFlags().has("NecroSourceType")) return false;
	return ::NecroOrigin.isRisenHuman(_actor.getFlags().getAsInt("NecroSourceType"));
}

::NecroOrigin.bindThrallPermanently <- function ( _user, _thrall )
{
	local roster = ::World.getPlayerRoster();
	local slotsUsed = roster.getAll().len();
	local slotsMax = ::World.Assets.getBrothersMax();
	::logInfo("[NecroOrigin] roster space check: " + slotsUsed + "/" + slotsMax);
	if (slotsUsed >= slotsMax)
	{
		::Tactical.EventLog.log("There is no room in the company for another risen. (" + slotsUsed + "/" + slotsMax + ")");
		return false;
	}

	if (!_thrall.getFlags().has("NecroSourceType")) return false;
	local entityType = _thrall.getFlags().getAsInt("NecroSourceType");
	local row = ::NecroOrigin.getRisenRow(entityType);
	if (row == null) return false;

	local record = ::NecroOrigin.findCorpseRecord(_thrall);
	local title = ::NecroOrigin.getTypeTitle(entityType);
	if (title == "") title = "Thrall";

	// Stats of the living unit with a +/-3 spread. These stay the base stats;
	// the Risen trait reduces them dynamically (-25%), so the brother reads
	// "(living +/- 3) * 0.75" in play and grows slower on level-ups.
	local rolled = ::NecroOrigin.rollAttributes(entityType, record, _thrall);

	// Champion status: captured at death (the thrall lost the racial when it
	// became a generic zombie).
	local isChampion = _thrall.getFlags().has("NecroSourceChampion")
		|| (record != null && ("IsChampion" in record) && record.IsChampion);
	local keptName = (record != null && ("Name" in record) && record.Name != null) ? record.Name : "";
	local keptTitle = (record != null && ("ChampionTitle" in record) && record.ChampionTitle != null) ? record.ChampionTitle : "";
	local appearance = (record != null && ("Appearance" in record)) ? record.Appearance : null;

	// Final name/title: champions keep both; any unit born with a generated
	// name ("Sir William", "Vagn the Mad") keeps the name; plain Billmans and
	// Footmen get a regular recruit name (their old "name" was just the type).
	local finalName = "";
	local finalTitle = "";
	if (isChampion && keptName != "")
	{
		finalName = keptName;
		finalTitle = keptTitle;
	}
	else if (keptName != "" && keptName.tolower() != title.tolower())
	{
		finalName = keptName;
	}
	else
	{
		try { finalName = ::Const.Strings.CharacterNames[::Math.rand(0, ::Const.Strings.CharacterNames.len() - 1)]; } catch (e) {}
	}

	// Equipment: the risen zombie still wears what the unit died in - pieces
	// broken or dropped in the fight never made it onto the corpse (a dagger
	// through the visor leaves the harness beautifully intact). So we take
	// the thrall's ACTUAL item instances, condition included, straight off
	// the field zombie. The death-time record of script paths is fallback.
	local gearInstances = [];
	try
	{
		foreach (item in _thrall.getItems().getAllItems())
		{
			if (item == null) continue;
			_thrall.getItems().unequip(item);
			gearInstances.push(item);
		}
	}
	catch (e) { ::logWarning("[NecroOrigin] thrall gear transfer error: " + e); }

	local gear = [];
	if (record != null && ("Gear" in record) && record.Gear != null) gear = record.Gear;

	::logInfo("[NecroOrigin] binding: " + title + " type=" + entityType
		+ " stats=" + rolled.Source
		+ " mskill=" + (("MeleeSkill" in rolled.Attributes) ? rolled.Attributes.MeleeSkill : "?")
		+ " gear(thrall/record)=" + gearInstances.len() + "/" + gear.len()
		+ (isChampion ? " [CHAMPION " + keptName + "]" : ""));

	// ------------------------------------------------------------------
	// Build the company member (NgGH's charm() pattern: fresh player +
	// purpose-built background, everything else driven by captured data).
	// The whole assembly is TRANSACTIONAL: on any error the half-built
	// brother is removed from the roster and the thrall gets its gear
	// back, so a failed ritual can never leave behind a brother that
	// poisons the roster UI or - worst of all - the next save file
	// (that was the 3.1.1 "empty town screen + unloadable save" crash).
	// ------------------------------------------------------------------
	local bro = null;
	try { bro = roster.create("scripts/entity/tactical/player"); }
	catch (e) { bro = null; }
	if (bro == null)
	{
		foreach (item in gearInstances)
		{
			if (item == null) continue;
			try { _thrall.getItems().equip(item); } catch (e) {}
		}
		::logError("[NecroOrigin] could not create the roster entity - binding aborted, gear returned to the thrall");
		return false;
	}
	bro.m.HireTime = ::Time.getVirtualTimeF();
	bro.getFlags().add("PlayerZombie");
	bro.getFlags().add("undead");
	// Valid defaults FIRST, so serialisation always has proper strings
	// even if something further down fails halfway.
	try { bro.setName("Risen Thrall"); } catch (e) {}

	local background = ::new("scripts/skills/backgrounds/necro_risen_background");
	background.setupRisen({
		Type = entityType,
		Title = title,
		Icon = ::NecroOrigin.getRisenIcon(entityType),
		DonorBg = row.Bg,
		IsChampion = isChampion
	});
	bro.getSkills().add(background);
	try { background.buildDescription(); } catch (e) {}

	local assembled = false;
	try
	{
		::NecroOrigin.setupRisenBrother(bro, background, rolled.Attributes, gearInstances, gear, isChampion, finalName, finalTitle, appearance);
		assembled = true;
	}
	catch (e)
	{
		::logError("[NecroOrigin] risen assembly failed, rolling back: " + e);
	}

	// the risen standard bearer keeps marching under its old house colours
	if (assembled)
	{
		try { ::NecroOrigin.repaintBanner(bro, record); } catch (e) {}
		// 3.3.22: name, epitaph and per-house inventory icon for the roster
		try { ::NecroOrigin.adoptBanner(bro); } catch (e) {}
		// 3.3.26: the craft the dead man had survives the binding too
		try { ::NecroOrigin.grantSignatureTraits(bro, entityType); } catch (e) {}
	}

	// ... and its banner keeps rallying ranks: the roster-side Leading the
	// Horde trait (gentler +3% per brother, brothers only)
	if (assembled && entityType == ::Const.EntityType.StandardBearer)
	{
		if (::NecroOrigin.grantSkill(bro, "scripts/skills/traits/necro_leading_the_horde_trait") != null)
			::logInfo("[NecroOrigin] leading the horde: the risen standard bearer rallies the company");
		try { ::NecroOrigin.refreshHordeAuras(); } catch (e) {}
	}

	if (!assembled)
	{
		foreach (item in gearInstances)
		{
			if (item == null) continue;
			try { _thrall.getItems().equip(item); } catch (e) {}
		}
		try { roster.remove(bro); } catch (e) { ::logError("[NecroOrigin] rollback could not remove the brother: " + e); }
		::Tactical.EventLog.log("The ritual fails - the binding is not stable. The thrall remains yours, for now.");
		return false;
	}

	try { background.buildDescription(); } catch (e) {}

	// Tier 6 - Lingering Memory, permanent side: the risen remembers the
	// weapon masteries of the dead man (his whole perk list is in the death
	// record) - a Footman keeps his Shield Mastery, a Knight his mastery of
	// the blade. Filter is deliberately generous: anything that smells of a
	// (weapon) mastery perk counts, vanilla or Legends flavour.
	if (::NecroOrigin.hasPerkConst(_user, "NecroLingeringMemory") && record != null && ("Perks" in record) && record.Perks != null)
	{
		local granted = 0;
		foreach (pid in record.Perks)
		{
			if (typeof pid != "string") continue;
			if (pid.find("mastery") == null && pid.find(".spec.") == null) continue;
			if (::NecroOrigin.grantPerkByID(bro, pid)) granted = granted + 1;
		}
		if (granted > 0) ::logInfo("[NecroOrigin] lingering memory (permanent): masteries=" + granted);
	}

	// The field thrall is consumed by the binding - with a REAL killer this
	// time: die(null, ...) could silently fail before and leave a naked
	// thrall loitering on the field after its gear had been taken.
	_thrall.getFlags().remove("NecroTemporaryThrall");
	local consumed = false;
	try { _thrall.die(_user, null, ::Const.FatalityType.None, true); consumed = true; } catch (e) {}
	if (!consumed)
	{
		try { _thrall.kill(_user, null, ::Const.FatalityType.None, true); consumed = true; } catch (e) {}
	}
	if (!consumed) ::logWarning("[NecroOrigin] the field thrall could not be consumed after binding");

	// Sanity beacon: m.Attributes must be 8 rows deep or the next save dies
	// on this brother. If a log ever shows attributes<8 here, scream.
	try { ::logInfo("[NecroOrigin] risen joined the roster: " + bro.getName() + ", attributes=" + bro.m.Attributes.len() + "/8"); } catch (e) {}

	::Tactical.EventLog.log("A risen " + title + " joins the company for good.");
	return true;
}

// The actual assembly of a risen brother, driven by captured data only.
::NecroOrigin.setupRisenBrother <- function ( _bro, _background, _attributes, _gearInstances, _gear, _isChampion, _keptName, _keptTitle, _appearance )
{
	_bro.m.Background = _background;
	_bro.m.StarWeights <- []; // Legends-added member, so <- in case of an older build
	for (local i = 0; i < 8; i = i + 1) _bro.m.StarWeights.push(50);

	// Attributes of the living version, rolled above. Set directly - never
	// rolled from any donor background (that's how the old mod ended up with
	// 40-melee-skill Hedge Knights).
	local b = _bro.getBaseProperties();
	foreach (key, value in _attributes)
	{
		if (key in b) b[key] = value;
	}
	// Hitpoints of every risen brother sit in a fixed band - the shell is
	// dead flesh either way, whoever it used to be (51 HP Footmen and 122 HP
	// Pollaxes were silly).
	b.Hitpoints = ::Math.rand(80, 105);
	b.Armor = [0, 0];
	_bro.m.CurrentProperties = clone b;

	// Level 1, no free veteran perks.
	_bro.m.Level = 1;
	_bro.m.XP = 0;
	_bro.m.LevelUps = 0;
	_bro.m.PerkPoints = 0;

	// Talents: vanilla-random stars across ANY attribute (a 3-star Fatigue
	// zombie is a thing of beauty too), no donor-background exclusions and
	// no Legends zombie attribute locks (those lock Bravery/Fatigue/
	// Initiative for PlayerZombie-flagged brothers).
	::NecroOrigin.rollRandomTalents(_bro, 3);

	// Pending level-up gain rolls: 8 rows (one per attribute), pre-rolled
	// WITH the talent stars already on, so stars actually raise the gains.
	// We roll these ourselves (vanilla-style rand(Min,Max)+stars): it keeps
	// the brother 100% save-safe (player onSerialize walks m.Attributes in
	// a fixed 8-step loop - empty rows are what corrupted 3.1.x savefiles)
	// and removes any doubt about what other mods consider a good roll.
	::NecroOrigin.rollLevelUpValues(_bro);

	// Perk tree, names and camp modifiers come from the donor background -
	// done inside setupRisen()/buildPerkTree of necro_risen_background.
	try { _background.buildPerkTree(); } catch (e) { ::logWarning("[NecroOrigin] buildPerkTree: " + e); }

	// The face it had in life: hair and beard STYLES are restored from the
	// death record (the colour goes to Rotting Flesh - it paints everything
	// undead-green anyway). Falls back to a random human head.
	local headSet = false;
	if (_appearance != null)
	{
		try
		{
			foreach (s in ["head", "hair", "beard", "beard_top"])
			{
				if (!(s in _appearance) || _appearance[s] == null || _appearance[s] == "") continue;
				if (_bro.hasSprite(s))
				{
					_bro.getSprite(s).setBrush(_appearance[s]);
					if (s == "head") headSet = true;
				}
			}
		}
		catch (e) { ::logWarning("[NecroOrigin] appearance restore: " + e); }
	}
	if (!headSet)
	{
		try
		{
			local heads = ::Const.Faces.AllMale;
			_bro.getSprite("head").setBrush(heads[::Math.rand(0, heads.len() - 1)]);
		}
		catch (e) {}
	}

	// Legends' own undead trait: zombie appearance (green skin, zombie hair,
	// zombify injury layers), undead voice set, undead flags, immunities,
	// no morale, no wages, 75% XP.
	::NecroOrigin.grantSkill(_bro, "scripts/skills/traits/legend_rotten_flesh_trait");

	// Our own trait on top: the -25% "risen" attribute penalty. It is a
	// DYNAMIC modifier (applied in onUpdate), so the base stats above stay the
	// original living ones and every future level-up is dampened by 25% too.
	::NecroOrigin.grantSkill(_bro, "scripts/skills/effects/necro_undead_penalty_effect");

	// Zombie Bite perk, same as Legends hands to its own undead brothers.
	::NecroOrigin.grantPerkConst(_bro, "LegendZombieBite");

	// Strength in Numbers for every risen brother - the horde stands
	// shoulder to shoulder now.
	::NecroOrigin.grantPerkConst(_bro, "LegendStrengthInNumbers");

	// Champions stay champions: our own serialised, fully-described version of
	// Legends' champion numbers (the vanilla racial shows up empty in the
	// roster and is sketchy about save/load). +50% bravery/stamina, +15%
	// skills, +25% defenses and +35% hitpoints on top of the (already rolled)
	// living template - and the risen keeps its custom name.
	if (_isChampion)
	{
		::NecroOrigin.grantSkill(_bro, "scripts/skills/effects/necro_risen_champion_effect");
		try { _bro.getSprite("miniboss").setBrush("bust_miniboss_undead"); } catch (e) {}
	}

	// Name/title are decided by the caller: champions keep theirs, units born
	// with a generated name keep it, the rest got a recruit's name there.
	try { if (_keptName != null && _keptName != "") _bro.setName(_keptName); } catch (e) {}
	try { if (_keptTitle != null && _keptTitle != "") _bro.setTitle(_keptTitle); } catch (e) {}

	// Equipment of the fallen unit - and nothing else. Primary source: the
	// actual instances the thrall rose with (condition, ammo, everything).
	// Fallback: script paths captured at its death. Never a zombie's lucky dip.
	local items = _bro.getItems();
	foreach (slot in [::Const.ItemSlot.Mainhand, ::Const.ItemSlot.Offhand, ::Const.ItemSlot.Head, ::Const.ItemSlot.Body, ::Const.ItemSlot.Accessory])
	{
		try
		{
			local worn = items.getItemAtSlot(slot);
			if (worn != null) items.unequip(worn);
		}
		catch (e) {}
	}
	foreach (item in _gearInstances)
	{
		if (item == null) continue;
		try { items.equip(item); }
		catch (e) { ::logWarning("[NecroOrigin] gear instance: " + e); }
	}
	if (_gearInstances.len() == 0)
	{
		foreach (path in _gear)
		{
			if (path == null || path == "") continue;
			try { items.equip(::new(path)); }
			catch (e) { ::logWarning("[NecroOrigin] gear " + path + ": " + e); }
		}
	}
	try { items.updateAppearance(::Const.Items.Default.PlayerRosterBodyArmorType); } catch (e) {}
	try { items.updateAppearance(); } catch (e) {}

	// The house tabard it died serving - painted LAST, only after
	// item_container.updateAppearance() has re-drawn the doll from the worn
	// items. That call re-paints the surcoat sprite from the armor and used
	// to wipe this decal for everyone whose colours were a sprite decal
	// (Footman, Greatsword) - only self-colouring items like heraldic mail
	// (Elite Footman) survived it. The exact brush the unit wore is kept in
	// a flag and re-applied on every skills update (see the Risen effect),
	// so it also survives battle spawns and later repaints.
	try
	{
		local surBrush = (_appearance != null && ("SurcoatBrush" in _appearance)) ? _appearance.SurcoatBrush : null;
		local surInt = (_appearance != null && ("Surcoat" in _appearance)) ? _appearance.Surcoat : 0;
		if ((surBrush == null || surBrush == "") && surInt != null && surInt != 0)
			surBrush = "surcoat_" + (surInt < 10 ? "0" + surInt : "" + surInt);
		if (surInt != null && surInt != 0) _bro.m.Surcoat = surInt;
		// 3.3.46 (master's order): never glue the tabard onto bare skin -
		// without body armor there is no cloth for the colours. The flag
		// is kept either way; the Risen effect re-gates the decal on
		// every gear change, so it returns with the first worn armor.
		local hasBodyArmor = false;
		try { hasBodyArmor = items.getItemAtSlot(::Const.ItemSlot.Body) != null; } catch (e) {}
		if (surBrush != null && surBrush != "")
		{
			if (!_bro.hasSprite("surcoat")) _bro.addSprite("surcoat");
			if (hasBodyArmor)
			{
				_bro.getSprite("surcoat").Visible = true;
				_bro.getSprite("surcoat").setBrush(surBrush);
			}
			else
			{
				_bro.getSprite("surcoat").Visible = false;
			}
			_bro.getFlags().set("NecroSurcoatBrush", surBrush);
		}
	}
	catch (e) { ::logWarning("[NecroOrigin] surcoat restore: " + e); }

	_bro.getSprite("socket").setBrush("bust_base_undead");
	_bro.getSkills().update();
	_bro.setHitpoints(_bro.getHitpointsMax());
	try { _bro.onHired(); } catch (e) {}
}

// ===========================================================================
// Origin perk-tree pinning (scenario perks must sit in their exact tiers)
// ===========================================================================

// Add a perk def to the brother's tree at THE EXACT row given.
// This is what addScenarioPerk/addPerk should do but doesn't.
::NecroOrigin.pinScenarioPerk <- function ( _bg, _perkIdx, _row )
{
	if (_bg == null) return false;
	try
	{
		if (_bg.m.CustomPerkTree == null) return false;
		if (_bg.m.PerkTreeMap == null) return false;
		if (_perkIdx == null || _perkIdx < 0 || _perkIdx >= ::Const.Perks.PerkDefObjects.len()) return false;
		local baseDef = ::Const.Perks.PerkDefObjects[_perkIdx];
		if (baseDef == null || !("ID" in baseDef)) return false;
		if (baseDef.ID in _bg.m.PerkTreeMap) return false;

		local def = clone baseDef;
		_row = ::Math.max(0, ::Math.min(_row, 6));
		def.Row <- _row;
		def.Unlocks <- _row;
		def.IsRefundable <- false;

		local tree = _bg.getPerkTree();
		while (tree.len() <= _row) tree.push([]);
		while (_bg.m.CustomPerkTree.len() <= _row) _bg.m.CustomPerkTree.push([]);
		tree[_row].push(def);
		_bg.m.CustomPerkTree[_row].push(_perkIdx);
		_bg.m.PerkTreeMap[def.ID] <- def;
		return true;
	}
	catch (e) { ::logWarning("[NecroOrigin] pinScenarioPerk: " + e); }
	return false;
}

// Move any origin perk that ended up in the wrong row (e.g. in a save made
// while addPerk was still doing its <13 forward-search) back to its pinned
// row. Runs from buildPerkTree, i.e. on every save/load - quiet no-op when
// everything is already where it should be.
::NecroOrigin.repairOriginPerkRows <- function ( _bg )
{
	if (_bg == null) return;
	try
	{
		if (!("PerkTreeMap" in _bg.m) || _bg.m.PerkTreeMap == null) return;
		if (!("CustomPerkTree" in _bg.m) || _bg.m.CustomPerkTree == null) return;
		local tree = _bg.getPerkTree();
		local fixed = 0;

		foreach (id, wantRow in ::NecroOrigin.OriginPerkRows)
		{
			if (!(id in _bg.m.PerkTreeMap)) continue;
			local def = _bg.m.PerkTreeMap[id];
			local haveRow = ("Row" in def) && def.Row != null ? def.Row : -1;
			if (haveRow == wantRow) continue;

			// peel out of the old row, both representations + the index list
			if (haveRow >= 0 && haveRow < tree.len())
			{
				foreach (i, p in tree[haveRow])
				{
					if (p != null && ("ID" in p) && p.ID == id) { tree[haveRow].remove(i); break; }
				}
			}
			if (haveRow >= 0 && haveRow < _bg.m.CustomPerkTree.len())
			{
				foreach (i, p in _bg.m.CustomPerkTree[haveRow])
				{
					local pid = null;
					if (typeof p == "integer" && p >= 0 && p < ::Const.Perks.PerkDefObjects.len())
					{
						local d = ::Const.Perks.PerkDefObjects[p];
						if (d != null && ("ID" in d)) pid = d.ID;
					}
					if (pid == id) { _bg.m.CustomPerkTree[haveRow].remove(i); break; }
				}
			}

			// index of this def for the CustomPerkTree list
			local idx = null;
			for (local i = 0; i < ::Const.Perks.PerkDefObjects.len(); i = ++i)
			{
				local d = ::Const.Perks.PerkDefObjects[i];
				if (d != null && ("ID" in d) && d.ID == id) { idx = i; break; }
			}

			while (tree.len() <= wantRow) tree.push([]);
			while (_bg.m.CustomPerkTree.len() <= wantRow) _bg.m.CustomPerkTree.push([]);
			def.Row = wantRow;
			if ("Unlocks" in def) def.Unlocks = wantRow;
			tree[wantRow].push(def);
			if (idx != null) _bg.m.CustomPerkTree[wantRow].push(idx);
			fixed = ++fixed;
		}

		if (fixed > 0) ::logInfo("[NecroOrigin] origin perk rows repaired: " + fixed);
	}
	catch (e) { ::logWarning("[NecroOrigin] repairOriginPerkRows: " + e); }
}

// ===========================================================================
// Economy of the origin: nobody sane follows a necromancer for cheap.
// Both multipliers are World.Assets knobs the engine itself uses (town hire
// dialog: getHiringCost() * m.HiringCostMult; daily pay: * m.DailyWageMult),
// but asset_manager does NOT serialise them - so they are (re)applied on
// every world map show and once at campaign creation.
// ===========================================================================

::NecroOrigin.EconApplied <- false;

::NecroOrigin.applyEconomicModifiers <- function ()
{
	try
	{
		local ours = ::World.Flags != null && ::World.Flags.get("IsNecromancyOrigin");
		if (ours)
		{
			::World.Assets.m.HiringCostMult = 1.5;
			::World.Assets.m.DailyWageMult = 1.25;
			::NecroOrigin.EconApplied = true;
		}
		else if (::NecroOrigin.EconApplied)
		{
			// another campaign in the same session - put the knobs back
			::World.Assets.m.HiringCostMult = 1.0;
			::World.Assets.m.DailyWageMult = 1.0;
			::NecroOrigin.EconApplied = false;
		}
	}
	catch (e) { ::logWarning("[NecroOrigin] applyEconomicModifiers: " + e); }
}

// ===========================================================================
// Tier 7 - Sharing the Brains: thralls remember their drills.
// All of this is applied once at raise time:
//   * a per-thrall flag that makes armed biting impossible (the zombie_bite
//     hook checks it);
//   * Shield Wall skill + its AI behavior for shield bearers (Shield Bash
//     needs nothing - the knock-back skill comes with the shield and the
//     zombie agent already has ai_defend_knock_back);
//   * Rotation/Footwork skills + the rotation AI behavior;
//   * shooters: equip a carried ranged weapon (with matching ammo) and add
//     the ranged/swap AI behaviors the zombie agent lacks.
// ===========================================================================

::NecroOrigin.addAgentBehavior <- function ( _agent, _script )
{
	if (_agent == null) return false;
	try
	{
		local b = ::new(_script);
		if (b == null) return false;
		if (_agent.getBehavior(b.m.ID) != null) return false; // already there
		_agent.addBehavior(b);
		return true;
	}
	catch (e) { ::logWarning("[NecroOrigin] addAgentBehavior " + _script + ": " + e); }
	return false;
}

// The ranged AI pair (engage_ranged + weapon stance) is earned by actually
// CARRYING a true bow/crossbow - hand or bag - never by the biography
// alone. A knife-dragging zombie whose bow was lost moves and thinks as
// pure melee; a bowless "archer" with engage_ranged installed anyway used
// to suffer the approach/step-back shimmy (3.3.20 report), because the
// ranged engage desire had nothing to shoot with. A scavenged bow calls
// this again and flips the pair on mid-battle.
::NecroOrigin.ensureRangedAI <- function ( _entity )
{
	if (!_entity.getFlags().has("NecroSharedBrains")) return;
	local items = _entity.getItems();
	if (items == null) return;

	local hasBow = false;
	local mh = items.getItemAtSlot(::Const.ItemSlot.Mainhand);
	if (mh != null && ::NecroOrigin.isTrueRangedWeapon(mh))
		hasBow = true;
	if (!hasBow)
	{
		foreach (it in items.getAllItemsAtSlot(::Const.ItemSlot.Bag))
		{
			if (::NecroOrigin.isTrueRangedWeapon(it)) { hasBow = true; break; }
		}
	}
	if (!hasBow) return;

	local agent = null;
	try { agent = _entity.getAIAgent(); } catch (e) { agent = null; }
	if (agent == null) return;
	::NecroOrigin.addAgentBehavior(agent, "scripts/ai/tactical/behaviors/ai_engage_ranged");
	::NecroOrigin.addAgentBehavior(agent, "scripts/ai/tactical/behaviors/necro_ai_weapon_stance");
}

::NecroOrigin.applySharingTheBrains <- function ( _entity )
{
	_entity.getFlags().set("NecroSharedBrains", true);

	local items = _entity.getItems();
	local agent = null;
	try { agent = _entity.getAIAgent(); } catch (e) { agent = null; }
	local record = ::NecroOrigin.findCorpseRecord(_entity);

	// Memory of aim: every awakened thrall inherits the ranged skill of its
	// living version, less a fifth for the rot in its eyes. Never lowers it
	// below what the zombie body already knows (the Greater Thralls math
	// applied earlier stays as the floor).
	local living = null;
	if (_entity.getFlags().has("NecroSourceType"))
		living = ::NecroOrigin.getLivingTemplate(_entity.getFlags().getAsInt("NecroSourceType"));
	if (living == null && record != null && ("Attributes" in record) && record.Attributes != null && record.Attributes.len() > 0)
		living = record.Attributes;
	if (living != null && ("RangedSkill" in living))
	{
		local inherited = ::Math.round(living.RangedSkill * 0.8);
		local b = _entity.getBaseProperties();
		if (inherited > b.RangedSkill)
		{
			b.RangedSkill = inherited;
			::logInfo("[NecroOrigin] sharing the brains: ranged skill inherited from life (" + inherited + ")");
		}
	}

	// Shooters: a unit that carried a bow or crossbow in life remains an
	// archer in death. The bow may have been eaten by the vanilla drop
	// filter (NPC weapons under 12 durability are destroyed at death), in
	// which case it is reforged whole from the death record, quiver included.
	local slots = (record != null && ("Slots" in record) && record.Slots != null) ? record.Slots : null;
	local wasShooter = (slots != null && ("Ranged" in slots)) || _entity.getFlags().has("NecroArcher");

	if (wasShooter)
	{
		_entity.getFlags().set("NecroArcher", true);

		// shoulder a real bow it is already carrying (hand or bag). Nothing
		// is conjured: a bow the corpse never kept on its tile is fetched
		// the honest way - by the scavenging drill, off the battlefield.
		local rw = null;
		foreach (it in items.getAllItems())
		{
			if (::NecroOrigin.isTrueRangedWeapon(it)) { rw = it; break; }
		}

		if (rw != null && rw.getCurrentSlotType() != ::Const.ItemSlot.Mainhand)
		{
			// knife out of the hand, bow in, knife back in the bag
			if (::NecroOrigin.thrallHoldWeapon(items, _entity, rw))
				::logInfo("[NecroOrigin] sharing the brains: thrall shouldered a " + rw.getName());
		}

		// ranged AI: shoot, keep your distance, and - because the vanilla
		// SwitchToMelee/SwitchToRanged pair could burn a whole turn flipping
		// bow->knife->bow when something came close - draw the knife exactly
		// once when cornered (necro_ai_weapon_stance). 3.3.20: installed
		// STRICTLY when a true bow/crossbow is carried (hand or bag) - a
		// bowless archer fights as pure melee and earns the pair back the
		// moment a scavenged bow lands in its bag.
		::NecroOrigin.ensureRangedAI(_entity);
	}

	// Shield drill: the SHIELD ITEM grants Shieldwall and Knock Back when
	// equipped - the bare skills are never handed out (a thrall swinging
	// nothing but a knife raising a phantom wall was... embarrassing). The
	// AI half waits in the wings and wakes up when a shield actually lands
	// in the offhand.
	if (agent != null)
		::NecroOrigin.addAgentBehavior(agent, "scripts/ai/tactical/behaviors/ai_defend_shieldwall");

	// Formation memory, the drillmaster's rule: Sharing the Brains PERMITS
	// the use of old skills - it never hands them out. Rotation (and its
	// like) reaches a thrall only from its own life: a Footman who knew
	// the perk can see it return through Lingering Memory. Hand the bare
	// actives out here and you get the same farce as the phantom Shield
	// Wall on a shieldless zombie once was.
	// 3.3.19: the VANILLA ai_defend_rotation is no longer installed here -
	// it loves to walk before it rotates, and that exact walk once froze
	// a battle (3.3.16). Rotation on a thrall is thought only by the
	// adjacent-only necro_ai_rescue_rotation below.

	// Scavenging drill: SUSPENDED by the master (3.3.21). No loot pickup
	// at all anymore - the kit a thrall fights with is decided entirely
	// at raise time (field hand-backs + record reforges); the field is
	// for the living to rob. necro_ai_pickup_gear stays in the mod,
	// simply never installed.

	

	// Bodyguard drill: every awakened thrall keeps an eye on allied
	// bow/crossbow wielders and shoves an intruder off with a shield -
	// strictly when the intruder already stands within arm's reach
	// (necro_ai_protect_ranged, adjacent-only since 3.3.19: the wade
	// itself was the 3.3.18 battle-freezer).
	if (agent != null)
		::NecroOrigin.addAgentBehavior(agent, "scripts/ai/tactical/behaviors/necro_ai_protect_ranged");

	// "Yield your place, archer": pull a pinned shooter out of the clinch
	// with Rotation. The behavior fires STRICTLY when the thrall really
	// carries the rotation skill itself - no skill, no drill; the skill
	// itself comes from remembered life-perks (Lingering Memory), never
	// from this perk (necro_ai_rescue_rotation).
	if (agent != null)
		::NecroOrigin.addAgentBehavior(agent, "scripts/ai/tactical/behaviors/necro_ai_rescue_rotation");
}
