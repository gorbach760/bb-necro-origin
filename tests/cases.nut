// The runner inserts mod scripts from src/ and reference methods from a local archive.
// No changes to the archive or to any game files, no game engine required.
::Const <- {
    Perks = {PerkDefObjects = [{ID="perk.a",Const="A"},{ID="perk.b",Const="B"}]},
    BackgroundType = { Female=1, ConvertedCultist=2 },
    Tactical = {Settings={SwitchItemAPCost=4},DetailFlag={Corpse=1},RaiseUndeadParticles=[],Actor={}},
    Movement = {AnnounceDiscoveredEntities=true},
    EntityType = {Footman=26, StandardBearer=30, Swordmaster=49, Assassin=88},
    Strings={EntityName=array(120,null)}, Faction={Player=1,PlayerAnimals=2},
    Items={ItemType={Weapon=1, MeleeWeapon=2, Shield=4, Ammo=8, RangedWeapon=16, Named=32, Legendary=64, TwoHanded=128}},
    BodyPart={COUNT=0}, XP={MaxLevelWithPerkpoints=11}, SkillCounter=0, FatalityType={None=0},
    UI={Color={PositiveValue="green",NegativeValue="red"},getColorizedEntityName=@(e) e.getName()},
    SkillOrder={UtilityTargeted=0}, SkillType={Active=1}, MoraleState={Fleeing=1,Ignore=2},
    AI={Behavior={Score={Zero=0,NecroWeaponStance=25}},VerboseMode=false}
};
::Const.Strings.EntityName[26]="Footman";
::Const.Strings.EntityName[30]="Standard Bearer";
local gt=getroottable();
/*@attributes*/
/*@slots*/
/*@levelcap*/
::Const.Tactical.Actor.Footman <- {Hitpoints=0,MeleeSkill=0};
/*@footstats*/
::createColor <- @(c) c;
::Math <- {rand=@(lo,hi) hi, min=@(a,b) a<b?a:b, max=@(a,b) a>b?a:b, abs=@(a) a<0?-a:a, floor=@(n) ::floor(n), round=@(n) ::floor(n+0.5).tointeger()};
::Time <- {getVirtualTimeF=@() 0.0};
::Legends <- {Perk={A=0,B=1,NecroContagiousStrikes=4}, Active={NecroPermanentResurrection=1}, Actives={onCreate=@(a,b) null}, Effect={Stunned="stun",Dazed="daze"}};
::World <- { Assets={getOrigin=@() null, m={HiringCostMult=1.0,DailyWageMult=1.0}} };
::Tactical <- {isActive=@() false, EventLog={log=@(s) null}};
::NecroOrigin <- {CorpseData={},ContagionPending=[],BattleStartWeapons={},PermUsedThisCombat={},SoulRipUsedThisCombat={}};
::logWarning <- function(s){::warnings.push(s);};
::logInfo <- @(s) null;
::logError <- function(s){::warnings.push(s);};
::logDebug <- @(s) null;
::warnings <- [];
::empty <- function(){};
::inherit <- @(path, def) def;
::mods_registerMod <- @(id,ver,name) null;
::mods_queue <- function(id,after,callback){callback();};
::HooksByScript <- {};
::mods_hookExactClass <- function(id,callback){::HooksByScript[id] <- callback;};
::new <- function(s) {throw "unknown script: "+s;};
::tests <- 0;
::issues <- 0;
::inspect <- function(label,ok,detail){
    ::tests++;
    if(!ok) ::issues++;
    print((ok ? "  OK  " : "CHECK ")+label+" | "+detail+"\n");
};
::makeFlags <- function(){
    return {data={},has=function(k){return k in this.data;},get=function(k){return this.has(k)?this.data[k]:null;},
        add=function(k){this.data[k]<-true;}, set=function(k,v){this.data[k]<-v;},
        remove=function(k){if(this.has(k)) this.data.rawdelete(k);},
        getAsInt=function(k){return this.data[k].tointeger();}};
};
::World.Flags <- ::makeFlags();
::MSU <- {isKindOf=@(obj,kind) "ClassName" in obj && obj.ClassName==kind,Tile={canResurrectOnTile=@(tile) tile.IsCorpseSpawned && tile.Properties.get("Corpse").IsResurrectable}};
/*@core*/
/*@inventory*/
/*@table*/
/*@risen*/
/*@world*/
/*@traits*/
/*@perm*/
/*@raise*/
/*@rip*/
/*@penalty*/
/*@hooks*/
/*@stance*/
/*@cohesion*/
/*@container*/
/*@perkdefs*/
::legendsBase <- {onSerialize=null,onDeserialize=null};
{
    local o=::legendsBase;
    /*@serialize*/
    /*@build*/
    /*@getperk*/
}
::ammoMethods <- {
    /*@bowid*/
    /*@bowmax*/
};
::shotMethods <- {
    /*@shot*/
};
::rotten <- {
    /*@rotten*/
};
::actorMethods <- {
    /*@resurrect*/
};
::engineMethods <- {
    /*@use*/
    /*@pickup*/
    /*@remove*/
    /*@gettype*/
    /*@detach*/
    /*@zombie*/
};
::modHooks <- ::HooksByScript;
::HooksByScript = {};
/*@fix*/
::fixHooks <- ::HooksByScript;

::saveStream <- function() {
    local data=[], pos=0;
    local read=function(){ if(pos>=data.len())throw "read past end"; return data[pos++]; };
    local write=function(v){data.push(v);};
    return {data=data,writeString=write,writeU8=write,writeU16=write,writeU32=write,writeF32=write,writeBool=write,
            readString=read,readU8=read,readU16=read,readU32=read,readF32=read,readBool=read,remaining=@() data.len()-pos};
};
// Include Footman's actual donor tree declaration. Group contents are irrelevant
// to serialization. Use placeholders, while retaining their number and keys.
foreach(group in ["Spear","Throwing","Shield","Sword","HeavyArmor","Fast","Trained","Sturdy","Indestructible"])
    ::Const.Perks[group+"Tree"] <- {ID=group};
::makeDonor <- function() {
    local o={m={ID="background.legend_noble_shield",BackgroundType=0,Modifiers={ArmorParts=1},PerkTreeDynamicMins={Defense=1}}};
    /*@perkinit*/
    local init=function(){
        /*@donor*/
    };
    init.call(o);
    assert(o.m.PerkTreeDynamic.Weapon.len()==4 && o.m.CustomPerkTree==null);
    return o;
};
::Const.Perks.GetDynamicPerkTree <- @(mins,tree,dummy) {Tree=[[0]],Attributes={}};
::Const.Perks.MergeDynamicPerkTree <- @(rows,tree) rows;
::makeBackground <- function(){
    local bg=clone ::necro_risen_background;
    bg.m={Name="Risen Footman",BackgroundDescription="",Description="A",RawDescription="A",Level=1,IsNew=false,DailyCostMult=1.0,
       ID="background.legend_noble_shield",Icon="portrait",RisenType=26,DonorBg="legend_noble_shield",
       IsRisenChampion=false,LoadingPerkIDs=null,BackgroundType=0,PerkTreeDynamicMins={},Modifiers={},ExcludedTalents=[],PerkTree=null,PerkTreeMap=null,CustomPerkTree=null,PerkTreeDynamic=null};
    bg.isBackgroundType <- @(id) false;
    bg.setGender <- @(i) null;
    bg.skill <- {onDeserialize=@(s) null,onSerialize=@(s) null};
    bg.character_background <- {};
    foreach(k,f in ::legendsBase) {
        bg.character_background[k]<-f.bindenv(bg);
        if(!(k in bg)) bg[k]<-f;
    }
    bg.getPerkTreeDynamicMins <- @() {};
    return bg;
};
{
    local original=::new;
    foreach(mode in ["dynamic","static","legacy","legacyWithIDs"]){
        ::new=function(path){
            if(path!="scripts/skills/backgrounds/legend_noble_shield") throw "wrong donor";
            local donor=::makeDonor();
            if(mode=="static") {donor.m.CustomPerkTree=[[0]];donor.m.PerkTreeDynamic=null;}
            return donor;
        };
        local bg=::makeBackground();
        bg.m.CustomPerkTree=[[0],[1]];
        bg.buildPerkTree();
        local locked=mode!="legacy";
        if(locked) bg.m.PerkTreeMap["perk.b"].IsRefundable=false;
        if(mode.find("legacy")==0) bg.m.CustomPerkTree=null; // old save with missing rows
        for(local n=0;n<3;n++) {
            local stream=::saveStream();
            bg.onSerialize(stream);
            bg=::makeBackground();
            bg.onDeserialize(stream);
            assert(stream.remaining()==0);
            assert(bg.m.Modifiers.ArmorParts==1);
            if(mode!="static") assert(bg.m.PerkTreeDynamic.Weapon.len()==4);
            if(mode=="dynamic" || mode=="static") {
                assert(bg.m.PerkTreeMap["perk.a"].Row==0 && bg.m.PerkTreeMap["perk.b"].Row==1);
            }
            if(locked) assert(!bg.getPerk(1).IsRefundable);
            assert(bg.m.CustomPerkTree!=null && bg.m.CustomPerkTree.len()>0);
        }
        ::inspect("save / "+mode,bg.m.PerkTreeMap.len()==(locked?2:1),"loaded 3 times, ID count="+bg.m.PerkTreeMap.len());
    }
    ::new=original;
}
{
    local p={DamageDirectAdd=0.0};
    ::necro_one_with_the_sword_trait.onAnySkillUsed({isAttack=@() true,isRanged=@() false},null,p);
    ::inspect("One With the Sword",::Math.abs(p.DamageDirectAdd-0.15)<0.0001,format("DamageDirectAdd +%.2f, tooltip +0.15",p.DamageDirectAdd));
    local f=::makeFlags();
    local a={getFlags=@() f};
    local effect=::necro_undead_penalty_effect;
    local first=effect.necroTierMult(a,"MeleeSkill",76);
    local next=effect.necroTierMult(a,"MeleeSkill",87);
    ::inspect("Risen / locked tier",::Math.abs(first-0.8)<0.0001 && first==next,format("76 => %.2f, 87 => %.2f",first,next));
    local bro={m={Talents=array(8,3),Attributes=[]}};
    ::NecroOrigin.rollLevelUpValues(bro);
    local rows=bro.m.Attributes;
    ::inspect("three-star rolls / upper bound", rows.len()==8 && rows[4].len()==11 && rows[4][0]==4 && rows[0][0]==5,
        format("%d x %d, melee %d, HP %d",rows.len(),rows[4].len(),rows[4][0],rows[0][0]));
}

// Test doubles for the game objects. Keep the actual vanilla container and skill.use.
::idSeed <- 100;
::makeActor <- function(name="Footman") {
    local f=::makeFlags(), id=::idSeed++;
    local b={Hitpoints=80,MeleeSkill=65,ActionPoints=9,FatigueRecoveryRate=15,Armor=[0,0],AdditionalActionPointCost=0};
    local skills={update=@() null,hasPerk=@(id) false,hasSkill=@(id) false,add=@(s) null};
    local c=clone ::item_container;
    c.m=clone ::item_container.m;
    c.m.Items=[];
    local m={HireTime=0,Background=null,CurrentProperties=b,Level=0,XP=0,LevelUps=0,PerkPoints=0,Talents=[],Attributes=[],AP=9,Fatigue=0,Alive=true,HP=80};
    local t={Level=0,IsVisibleForPlayer=false,getDistanceTo=@(target) 1};
    local sprite={setBrush=@(s) null,getBrush=@() {Name="bust_base_normal"}};
    local a={m=m,getID=@() id,getFlags=@() f,getItems=@() c,getSkills=@() skills,isAlive=@() m.Alive,isDying=@() false,
        isPlayerControlled=@() false,isNull=@() false,isHiddenToPlayer=@() false,getName=@() name,setName=function(n){name=n;},
        getBaseProperties=@() b,getCurrentProperties=@() m.CurrentProperties,getTile=@() t,getFaction=@() 1,
        getSprite=@(s) sprite,getHitpointsMax=@() b.Hitpoints,setHitpoints=function(v){m.HP=v;},getHitpoints=@() m.HP,
        onHired=@() null,onAppearanceChanged=@(appearance) null,isAlliedWith=@(u) true,
        die=function(){m.Alive=false;},setPreviewSkillID=@(s) null,
        getActionPoints=@() m.AP,getFatigue=@() m.Fatigue,setActionPoints=function(v){m.AP=v;},setFatigue=function(v){m.Fatigue=v;}};
    a.get <- @() a;
    c.m.Actor=a;
    c.create();
    return a;
};
::makeItem <- function(id,slot=0,bits=3) {
    local m={Container=null,CurrentSlotType=::Const.ItemSlot.None};
    return {m=m,getID=@() id,getName=@() id,getSlotType=@() slot,getCurrentSlotType=@() m.CurrentSlotType,
        setCurrentSlotType=function(s){m.CurrentSlotType=s;},getBlockedSlotType=@() null,
        getContainer=@() m.Container,setContainer=function(c){m.Container=c;},removeFromContainer=::engineMethods.removeFromContainer,
        isAllowedInBag=@() true,isItemType=@(mask) (bits & mask) != 0,isInBag=@() m.CurrentSlotType==::Const.ItemSlot.Bag,
        isEquipped=@() m.CurrentSlotType>=0 && m.CurrentSlotType!=::Const.ItemSlot.Bag,
        onEquip=::empty,onUnequip=::empty,onPutIntoBag=::empty,onRemovedFromBag=::empty};
};
::makeThrall <- function(type=26){
    local t=::makeActor();
    t.getFlags().set("NecroSourceType",type);
    t.getFlags().add("NecroTemporaryThrall");
    return t;
};
::makeRoster <- function(limit,mode="") {
    local people=[];
    local r={getAll=@() people,remove=function(a){people.remove(people.find(a));},create=function(path){
        local bro=::makeActor();
        if(mode=="equip") bro.getItems().equip=@(it) false;
        if(mode=="bag rejected") bro.getItems().m.UnlockedBagSlots=0;
        if(mode=="socket") bro.getSprite=function(s){if(s=="socket")throw "test: socket failed";return {setBrush=@(b) null};};
        people.push(bro);
        return bro;
    }};
    ::World.getPlayerRoster <- @() r;
    ::World.Assets.getBrothersMax <- @() limit;
    return r;
};
{
    local orig=::new;
    foreach(mode in ["bag","background","socket","empty","consume","survives","reject","tree","equip","unequip","bag rejected","trait"]){
        local roster=::makeRoster(5,mode);
        local user=::makeActor("Necromancer"), target=::makeThrall();
        local sword=::makeItem("weapon.sword"), knife=::makeItem("weapon.knife");
        local source=target.getItems(), other=::makeActor("Looter").getItems();
        local copies=0;
        ::new=function(s){
            if(s=="scripts/skills/backgrounds/necro_risen_background")
                return {m={CustomPerkTree=[[0]],PerkTreeMap=mode=="tree"?{}:{valid=true}},setupRisen=function(v){if(mode=="background")throw "test: setup failed";},
                    buildDescription=::empty,buildPerkTree=::empty};
            if(mode=="trait" && s.find("necro_undead_penalty")!=null) return null;
            if(s=="scripts/items/weapons/test_sword") {copies++;return ::makeItem("weapon.sword");}
            return {getID=@() s};
        };
        if(mode!="empty") assert(source.equip(sword));
        if(mode!="empty") assert(source.addToBag(knife,1));
        if(mode=="unequip") source.unequip=@(item) false;
        if(mode=="consume") target.die=function(){throw "test: death failed";};
        if(mode=="reject") target.die=@() false;
        if(mode=="survives") target.die=::empty;
        if(mode=="empty"){
            assert(other.equip(sword));
            target.getFlags().set("NecroCorpseUID","test");
            ::NecroOrigin.CorpseData.test <- {Type=26,Gear=["scripts/items/weapons/test_sword"],Instances=[{Path="scripts/items/weapons/test_sword", Item=sword}]};
        }
        if(mode=="empty"){
            local rec=::NecroOrigin.CorpseData.test;
            assert(::NecroOrigin.findOriginalItem(rec,rec.Gear[0],[])=="looted");
        }
        local ok=false,exc="none";
        try {ok=::NecroOrigin.bindThrallPermanently(user,target);} catch(e){exc=e.tostring();}
        local people=roster.getAll();
        if(mode!="bag" && mode!="empty"){
            local restored=sword.getContainer()==source && source.m.Items[0][0]==sword &&
                knife.getContainer()==source && source.m.Items[::Const.ItemSlot.Bag][1]==knife;
            ::inspect("bind / induced "+mode+" failure",!ok && people.len()==0 && restored && exc=="none" &&
                target.isAlive() && target.getFlags().has("NecroTemporaryThrall"),
                "roster="+people.len()+", gear restored="+restored+", exception="+exc);
        } else {
            if(!ok || people.len()!=1) {foreach(w in ::warnings) print(w+"\n");print(exc+"\n");}
            assert(ok && people.len()==1 && !target.isAlive());
            local dest=people[0].getItems();
            if(mode=="bag") {
                ::inspect("bind / worn gear",sword.getContainer()==dest && sword.isEquipped(),"sword transferred="+(sword.getContainer()==dest));
                ::inspect("bind / bag",knife.getContainer()==dest && knife.isInBag() && dest.m.Items[::Const.ItemSlot.Bag][1]==knife,"knife still on source="+(knife.getContainer()==source));
            }
            if(mode=="empty"){
                ::inspect("bind / empty inventory with old gear record",copies==0,
                    "original worn by looter="+(sword.getContainer()==other)+", copies on Risen="+dest.getAllItems().len());
            }
        }
        ::NecroOrigin.CorpseData={};
    }
    ::new=orig;
}
{
    local roster=::makeRoster(1);
    local user=roster.create("test"), target=::makeThrall();
    local tile={IsOccupiedByActor=true,IsVisibleForPlayer=false,Level=0,getEntity=@() target};
    local skill=clone ::necro_permanent_resurrection_skill;
    local m={Container={getActor=@() user},IsRanged=false,IsAudibleWhenHidden=false,SoundOnUse=[],Item=null};
    foreach(k in ["Description","Icon","IconDisabled","Overlay","SoundOnHit","Type","Order","IsSerialized","IsActive","IsTargeted",
            "IsTargetingActor","IsVisibleTileNeeded","IsStacking","IsAttack","IsIgnoredAsAOO","ActionPointCost","FatigueCost","MinRange","MaxRange","MaxLevelDifference"])
        m[k]<-null;
    skill.m=m;
    skill.create();
    skill.skill <- {isUsable=@() true,onVerifyTarget=@(a,b) true};
    skill.getContainer <- @() m.Container;
    skill.isAffordable <- @() true;
    skill.getName <- @() "Permanent Resurrection";
    skill.isTargeted <- @() m.IsTargeted;
    skill.getMaxRange <- @() m.MaxRange;
    skill.getActionPointCost <- @() m.ActionPointCost;
    skill.getFatigueCost <- @() m.FatigueCost;
    skill.spawnOverlay <- @(a,b) null;
    local valid=skill.onVerifyTarget(user.getTile(),tile);
    skill.skill.use <- function(t,free){return ::engineMethods.use.call(skill,t,free);};
    local success=skill.use(tile);
    ::inspect("bind / full roster",!valid && !success && user.m.AP==9 && user.m.Fatigue==0,
        "valid="+valid+", success="+success+", AP 9 -> "+user.m.AP+", fatigue 0 -> "+user.m.Fatigue);
    ::World.Assets.getBrothersMax=@() 2;
    user.m.CurrentProperties.AdditionalActionPointCost=1;
    local before=::NecroOrigin.bindThrallPermanently;
    ::NecroOrigin.bindThrallPermanently=function(u,t){assert(u.m.AP==3 && u.m.Fatigue==60);return false;};
    local nope=skill.use(tile);
    ::inspect("bind / late failure refunds actual costs",!nope && user.m.AP==9 && user.m.Fatigue==0 && !skill.isUsedThisCombat(),
        "AP="+user.m.AP+", fatigue="+user.m.Fatigue);
    ::NecroOrigin.bindThrallPermanently=before;
    local validIDs=true;
    foreach(id in ["perk.mastery.sword","perk.shield_expert","perk.legend_mastery_dual_wield"])
        validIDs=validIDs && ::NecroOrigin.isCombatMastery(id);
    foreach(id in ["perk.legend_mastery_music","perk.legend_mastery_poison","perk.legend_mastery_bandage","perk.legend_vala_trance_mastery"])
        validIDs=validIDs && !::NecroOrigin.isCombatMastery(id);
    ::inspect("Lingering Memory / permanent",validIDs,"3 weapon/shield and 4 non-weapon IDs");
}
{
    foreach(block in [false,true]) {
        local from=::makeActor().getItems(), to=::makeActor().getItems(), sword=::makeItem("blade");
        assert(from.equip(sword));
        ::fixHooks["items/item_container"](from);
        if(block) from.unequip=@(it) false;
        from.transferTo(to);
        local left=from.getAllItems().find(sword)!=null, right=to.getAllItems().find(sword)!=null;
        ::inspect("hotfix transferTo / "+(block?"unequip returns false":"normal"),left!=right,
            "same item in source="+left+", in destination="+right);
    }
}


// Call the supplied actor.onResurrected, not just transferTo. Verify the
// item reference, source and destination rows, position and ownership.
{
    foreach(mode in ["stale body","stale bag","absent actor","expired actor","unequip refused","equip refused",
                     "full bag","two-handed","live source","exception","unrelated"]){
        local actor=::makeActor(), risen=::makeActor(), source=actor.getItems(), dest=risen.getItems();
        local item=::makeItem("weapon.test"), delegated=0, foreign=::makeActor().getItems();
        local bag=mode=="stale bag" || mode=="full bag";
        if(mode=="two-handed") item.getBlockedSlotType=@() ::Const.ItemSlot.Offhand;
        if(bag) assert(source.addToBag(item,1));
        else assert(source.equip(item));
        if(mode=="stale body" || mode=="absent actor" || mode=="expired actor" || mode=="stale bag")
            item.setCurrentSlotType(::Const.ItemSlot.None);
        if(mode=="unequip refused") source.unequip=@(it) false;
        if(mode=="equip refused" || mode=="two-handed") dest.equip=@(it) false;
        if(mode=="full bag") dest.m.UnlockedBagSlots=0;
        if(mode=="absent actor") source.m.Actor=null;
        if(mode=="expired actor") source.m.Actor={isNull=@() true};
        if(mode!="live source") actor.m.Alive=false;
        local previousMove=source.transferTo;
        source.transferTo=function(other){delegated++;return previousMove.call(this,other);};
        ::fixHooks["items/item_container"](source);
        risen.m.BaseProperties <- risen.getBaseProperties();
        risen.m.Hitpoints <- 0;
        risen.onUpdateInjuryLayer <- ::empty;
        risen.setFaction <- @(f) null;
        risen.onResurrected <- function(info){
            if(mode=="exception") throw "abort";
            if(mode=="unrelated") source.transferTo(foreign);
            return ::actorMethods.onResurrected.call(risen,info);
        };
        ::fixHooks["entity/tactical/actor"](risen);
        try {risen.onResurrected({Items=source,Faction=2,Name="",Description="",Hitpoints=0.5,Armor=[0,0]});}
        catch(e){if(mode!="exception" || e!="abort") throw e;}
        if(mode=="exception") source.transferTo(dest);
        local failed=["unequip refused","equip refused","full bag","two-handed"].find(mode)!=null;
        local owner=failed?source:(mode=="unrelated"?foreign:dest);
        local count=0;
        foreach(container in [source,dest,foreign])
            foreach(it in container.getAllItems()) if(it==item) count++;
        local ok=count==1 && item.getContainer()==owner && item.isInBag()==bag;
        if(failed && bag) ok=ok && source.m.Items[::Const.ItemSlot.Bag][1]==item;
        if(mode=="two-handed") ok=ok && source.m.Items[::Const.ItemSlot.Offhand][0]==-1;
        local passthrough=mode=="exception" || mode=="unrelated" || mode=="live source";
        ::inspect("hotfix resurrection / "+mode,ok && delegated==(passthrough?1:0),
            "occurrences="+count+", intended owner="+(item.getContainer()==owner)+", delegated="+delegated);
    }
}

// Simulate a corpse already on a tile, controlling only the engine spawn boundary.
::corpseTile <- function(uid="A"){
    local f=::makeFlags();
    f.Effect <- null;
    local t={Level=0,Properties=f,Coords={X=3,Y=5},IsCorpseSpawned=true,IsEmpty=true,IsVisibleForPlayer=false,
        IsContainingItems=false,Items=[],hasNextTile=@(i) false,clear=@(flag) null};
    f.set("Corpse",{Tile=t,Type="zombie",IsResurrectable=true,NecroUID=uid,CorpseName="Footman",IsPlayer=false,Custom=null,Faction=5});
    f.set("IsSpawningFlies",true);
    return t;
};
{
    local user=::makeActor("Necromancer");
    user.getFlags().add("IsNecromancerOrigin");
    user.getSkills().hasPerk=@(p) p==::Legends.Perk.NecroContagiousStrikes;
    ::Tactical.isActive=@() true;
    ::World.Flags.add("IsNecromancyOrigin");
    local tile=null, spawned=0, removed=0, spawnMode="throw", last=null;
    ::Tactical.Entities <- {getInstancesOfFaction=@(f) [user],removeCorpse=function(t){removed++;}};
    ::Tactical.getTile <- @(x,y) tile;
    ::Tactical.spawnEntity <- function(script,x,y) {
        spawned++;
        if(spawnMode=="throw") throw "test: spawn failed";
        local a=::makeActor("Zombie");
        a.getTile=@() tile;
        a.m.IsResurrected <- false;
        a.m.XP=20;
        a.actor <- {onResurrected=@(info) null};
        a.pickupMeleeWeaponAndShield <- ::engineMethods.pickupMeleeWeaponAndShield;
        a.onDeath <- @(killer,skill,t,fatal) null;
        a.onMovementFinish <- @(t) null;
        ::modHooks["entity/tactical/actor"](a);
        a.isArmedWithMeleeWeapon <- @() false;
        a.isArmedWithShield <- @() false;
        a.onResurrected <- ::engineMethods.onResurrected;
        if(spawnMode=="init") a.onResurrected=function(info){
            info.Items.transferTo(a.getItems());
            throw "test: init failed after item transfer";
        };
        last=a;
        return a;
    };
    tile=::corpseTile();
    ::Const.Movement.AnnounceDiscoveredEntities=false;
    local result=::NecroOrigin.resurrectAsThrall(user,tile);
    ::inspect("raise / induced spawn exception",result==null && tile.Properties.has("Corpse") && removed==0,
        "spawn attempts="+spawned+", corpse on tile="+tile.Properties.has("Corpse")+", registered removals="+removed);
    ::inspect("raise / restore previous movement setting",!::Const.Movement.AnnounceDiscoveredEntities,
        "announce="+::Const.Movement.AnnounceDiscoveredEntities);
    ::Const.Movement.AnnounceDiscoveredEntities=true;
    spawnMode="init";
    tile=::corpseTile();
    local original=tile.Properties.get("Corpse"), armor=::makeItem("mail",::Const.ItemSlot.Body,0);
    original.Items <- ::makeActor().getItems();
    assert(original.Items.equip(armor));
    result=::NecroOrigin.resurrectAsThrall(user,tile);
    ::inspect("raise / induced onResurrected exception",result==null && !last.isAlive() &&
        tile.Properties.get("Corpse")==original && original.Faction==5 && removed==0 &&
        armor.getContainer()==original.Items && last.getItems().getAllItems().len()==0,
        "returned entity="+(result!=null)+", thrall flag="+last.getFlags().has("NecroTemporaryThrall"));
    spawnMode="normal";
    tile=::corpseTile();
    local axe=::makeItem("foreign.axe");
    tile.IsContainingItems=true;
    tile.Items.push(axe);
    axe.removeFromTile <- function(){tile.Items.remove(tile.Items.find(this));};
    result=::NecroOrigin.resurrectAsThrall(user,tile);
    assert(result!=null && result.m.IsResurrected);
    ::inspect("raise / vanilla auto-pickup",axe.getContainer()==null,
        "unrelated melee weapon equipped="+(axe.getContainer()==result.getItems())+", items left on ground="+tile.Items.len());
    local ai={onEvaluate=@(actor) 8};
    ::modHooks["ai/tactical/behaviors/ai_pickup_weapon"](ai);
    local guarded=ai.onEvaluate(result)==0 && ai.onEvaluate(user)==8;
    ::World.Flags.remove("IsNecromancyOrigin");
    guarded=guarded && ai.onEvaluate(result)==8;
    result.pickupMeleeWeaponAndShield(tile);
    ::inspect("raise / pickup hooks scoped to temporary thralls in origin",guarded && axe.getContainer()==result.getItems(),
        "vanilla outside origin="+(axe.getContainer()==result.getItems()));
    ::World.Flags.add("IsNecromancyOrigin");
    foreach(mode in ["blocked","normal","unraisable","holy","replacement","changed type","occupied","no type","no corpse","veto"]){
        tile=::corpseTile();
        local corpse=tile.Properties.get("Corpse");
        if(mode=="blocked") corpse.NecroNoRaise <- true;
        if(mode=="unraisable") corpse.IsResurrectable=false;
        if(mode=="holy") tile.Properties.Effect={Type="legend_holyflame"};
        if(mode=="occupied") tile.IsEmpty=false;
        if(mode=="no type") corpse.Type="";
        if(mode=="changed type") corpse.Type="other";
        if(mode=="no corpse") tile.IsCorpseSpawned=false;
        local can=::MSU.Tile.canResurrectOnTile;
        if(mode=="veto") ::MSU.Tile.canResurrectOnTile=@(t) false;
        ::NecroOrigin.ContagionPending=[{X=3,Y=5,UID="A",Type="zombie"}];
        if(mode=="replacement") tile=::corpseTile("B");
        spawned=0;last=null;
        local manual=clone ::necro_raise_dead_skill;
        manual.skill <- {onVerifyTarget=@(a,b) true};
        local valid=manual.onVerifyTarget(user.getTile(),tile);
        ::inspect("Raise Dead / "+mode,valid==(mode=="normal" || mode=="replacement" || mode=="changed type"),"verified="+valid);
        ::NecroOrigin.processContagionRound();
        ::MSU.Tile.canResurrectOnTile=can;
        ::inspect("Contagious Strikes / "+mode,(mode=="normal"?1:0)==spawned,
            "spawn attempts="+spawned+", raised UID="+(last==null?"-":last.getFlags().get("NecroCorpseUID")));
    }
    ::Tactical.isActive=@() false;
}
{
    local requested=[], orig=::new;
    ::new=function(path) {
        requested.push(path);
        if(path=="scripts/items/tools/faction_banner") return ::makeItem("weapon.faction_banner");
        throw "missing item "+path;
    };
    local actor=::makeThrall(::Const.EntityType.StandardBearer);
    ::NecroOrigin.guaranteeBanner(actor,null);
    ::inspect("standard bearer / missing banner",::NecroOrigin.bearerHasBanner(actor),
        "calls="+requested.len()+", first path="+requested[0]+", items="+actor.getItems().getAllItems().len());
    local ng=::makeThrall(::Const.EntityType.StandardBearer);
    local cloth=::makeItem("weapon.player_banner");
    cloth.ClassName <- "faction_banner";
    assert(ng.getItems().equip(cloth));
    ::inspect("standard bearer / conditional NgGH ID",::NecroOrigin.bearerHasBanner(ng),
        "recognized weapon.player_banner="+::NecroOrigin.bearerHasBanner(ng));
    ::NecroOrigin.guaranteeBanner(ng,null);
    ::NecroOrigin.adoptBanner(ng);
    assert(ng.getItems().getAllItems().len()==1 && !("Name" in cloth.m));
    cloth.ClassName="player_banner";
    ::inspect("standard bearer / company standard",!::NecroOrigin.bearerHasBanner(ng),"same ID, different class");
    local bag=::makeThrall(::Const.EntityType.StandardBearer), standard=::makeItem("weapon.faction_banner");
    assert(bag.getItems().addToBag(standard));
    assert(bag.getItems().equip(::makeItem("knife")));
    ::NecroOrigin.guaranteeBanner(bag,null);
    ::inspect("standard bearer / bagged standard",standard.isEquipped() && requested.len()==1 && bag.getItems().getAllItems().len()==2,
        "new banners created in all cases="+requested.len());
    local calls=[];
    local leaf={m={ID="weapon.player_banner"},create=function(){calls.push("create");},
        updateVariant=function(){calls.push("variant");},onUnequip=function(){calls.push("unequip");}};
    ::modHooks["items/tools/faction_banner"](leaf);
    leaf.create();leaf.updateVariant();leaf.onUnequip();
    ::World.Flags.remove("IsNecromancyOrigin");
    leaf.updateVariant();leaf.onUnequip();
    ::inspect("standard bearer / chain existing hooks",calls.len()==5 && calls[1]=="variant" && calls[2]=="unequip",
        "other mod callbacks="+calls.len());
    local vanilla={m={ID="weapon.faction_banner"},create=::empty,weapon={onUnequip=function(){calls.push("base");}}};
    ::modHooks["items/tools/faction_banner"](vanilla);
    vanilla.updateVariant();vanilla.onUnequip();
    ::inspect("standard bearer / vanilla fallback",calls.top()=="base","no leaf override");

    ::new=orig;
}
{
    local wc={onShow=::empty};
    ::modHooks["states/world_state"](wc);
    ::World.Flags.add("IsNecromancyOrigin");
    wc.onShow();
    local assets=::World.Assets;
    ::inspect("economy / origin",assets.m.HiringCostMult==1.5 && assets.m.DailyWageMult==1.25,
        format("hiring %.2f, wages %.2f",assets.m.HiringCostMult,assets.m.DailyWageMult));
    ::World.Flags=::makeFlags();
    ::World.Assets=clone assets;
    ::World.Assets.m={HiringCostMult=0.75,DailyWageMult=0.80};
    wc.onShow();
    local m=::World.Assets.m;
    ::inspect("economy / switch world with persistent mod state",m.HiringCostMult==0.75 && m.DailyWageMult==0.80,
        format("hiring 0.75 -> %.2f, wages 0.80 -> %.2f",m.HiringCostMult,m.DailyWageMult));
    ::World.Assets=assets;
}
{
    local user=::makeActor("Attacker"), victim=::makeActor("Hit target"), checked="", applied="";
    local tile={IsEmpty=false,IsOccupiedByActor=true,IsVisibleForPlayer=true,Level=0,getEntity=@() victim};
    victim.isAttackable <- @() true;
    victim.getCurrentProperties().IsImmuneToBleeding <- true;
    victim.getCurrentProperties().IsImmuneToDaze <- false;
    victim.getCurrentProperties().IsImmuneToStun <- false;
    victim.getSkills().hasEffect <- function(id){checked=id;return false;};
    user.getTile().hasNextTile <- @(i) i==0;
    user.getTile().getNextTile <- @(i) tile;
    ::Const.Tactical.AttackEffectThresh <- 1;
    ::Legends.Effects <- {grant=function(target,id){applied=id;return {getLogEntryOnAdded=@(a,b) a+" hit "+b};}};
    local skill={onUse=null,m={IsChain=false,StunChance=100,SoundOnHit=[],Container={getActor=@() user}},
        spawnAttackEffect=@(a,b) null,attackEntity=@(a,b) true};
    ::fixHooks["skills/actives/thresh"](skill);
    foreach(chain in [true,false]){
        skill.m.IsChain=chain;
        checked="";applied="";
        assert(skill.onUse(user,null));
        ::inspect("hotfix / "+(chain?"Chain Thresh":"Thresh"),applied==checked && checked==(chain?"daze":"stun"),"checked="+checked+", applied="+applied);
        local immune=chain?"IsImmuneToDaze":"IsImmuneToStun";
        victim.getCurrentProperties()[immune]=true;
        applied="";
        assert(skill.onUse(user,null));
        ::inspect("hotfix / "+immune,applied=="","applied="+applied);
        victim.getCurrentProperties()[immune]=false;
    }
    local sounds=["hit"], swings=0;
    skill.m.SoundOnHit=sounds;
    user.getTile().hasNextTile=@(i) i<2;
    skill.attackEntity=function(a,b){
        swings++;
        if(swings==2){assert(this.m.SoundOnHit.len()==0);throw "induced";}
        return true;
    };
    try {skill.onUse(user,null);} catch(e){assert(e=="induced");}
    ::inspect("hotfix / sound restore",swings==2 && skill.m.SoundOnHit==sounds,"swings="+swings);
    foreach(condition in ["dead","replaced"]){
        applied="";
        local other=::makeActor("Replacement");
        tile.getEntity=@() victim;
        user.getTile().hasNextTile=@(i) i==0;
        skill.attackEntity=function(a,b){
            if(condition=="dead") b.m.Alive=false;
            else tile.getEntity=@() other;
            return true;
        };
        assert(skill.onUse(user,null));
        ::inspect("hotfix / "+condition+" victim",applied=="","applied="+applied);
        victim.m.Alive=true;
    }
}


// A waterlocked village, an inaccessible route, another usable village,
// a town-only map and a map with no reachable land. No unbounded retries.
{
    local oldWorld=::World;
    ::Const.World <- {TerrainTypeNavCost_Flat=[1],Settings={SizeX=42,SizeY=22},
        TerrainType={Ocean=0,Shore=1,Plains=2,Tundra=3,Steppe=4,Snow=5}};
    local makeVillage=function(x,size){
        local center={SquareCoords={X=x,Y=10}};
        return {getTile=@() center,isMilitary=@() false,isIsolatedFromRoads=@() false,getSize=@() size};
    };
    foreach(mode in ["second","town","none","empty"]){
        local villages=mode=="empty"?[]:(mode=="town"?[makeVillage(30,2)]:[makeVillage(10,1),makeVillage(30,1)]);
        local queries=0, paths=0;
        local nav={createSettings=@() {ActionPointCosts=null},findPath=function(t,center,settings,flags){
            paths++;
            assert(settings.ActionPointCosts==::Const.World.TerrainTypeNavCost_Flat);
            return {isEmpty=@() t.X<25 || mode=="none"};
        }};
        ::World={getNavigator=@() nav,EntityManager={getSettlements=@() villages},isValidTileSquare=@(x,y) true,
            getTileSquare=function(x,y){
                queries++;
                assert(queries<=740);
                local kind=y==10 && (x==12 || x==32)?2:0;
                if(mode=="town" && x==32 && y==10) kind=6;
                return {X=x,Type=kind,IsOccupied=false,getDistanceTo=@(c) ::Math.abs(c.SquareCoords.X-x)};
            }};
        local tile=::necromancy_origin_scenario.necroStartTile();
        local ok=(mode=="none" || mode=="empty")?tile==null:tile!=null && tile.X==32;
        ::inspect("world start / "+mode,ok && (mode!="second" || paths==2),"tiles="+queries+", routes="+paths);
    }
    ::World=oldWorld;
}

// Conversion runs in place. Test real healing, status removal and bonus dispatch.
::mockSkill <- function(id,kind=0){
    return {getID=@() id,getName=@() id,isGarbage=@() false,isHidden=@() false,isType=@(t) t==kind,
        onRemoved=::empty,setContainer=@(c) null};
};
{
    local orig=::new;
    ::new=function(script){return ::mockSkill(script);};
    ::Const.SkillType.Injury <- 16;
    ::Const.SkillType.PermanentInjury <- 32;
    ::Const.Tactical.Actor.ZombiePlayer <- {Hitpoints=90};
    ::Legends.Perk.NecroGreaterThralls <- 5;
    foreach(initial in [80,76]){
        local user=::makeActor("Necromancer"), target=::makeActor("Footman");
        user.setDirty <- @(b) null;
        target.setDirty <- @(b) null;
        target.m.Faction <- 5;
        target.getFaction=@() target.m.Faction;
        local removed=0;
        local squad={Party={isNull=@() false,removeTroop=function(t){removed++;}}};
        target.getWorldTroop <- @() squad;
        target.setWorldTroop <- function(t){squad=t;};
        target.setFaction <- function(f){this.m.Faction<-f;};
        target.isAlliedWith=@(a) false;
        target.getType <- @() 26;
        target.setHitpoints(initial);
        user.getSkills().hasPerk=@(p) p==::Legends.Perk.NecroGreaterThralls;
        local b=target.getBaseProperties();
        b.Initiative <- 50;
        b.MeleeSkill=60;
        local c=target.getSkills();
        c.m <- {Actor=target,IsUpdating=false,Skills=[::mockSkill("perk.legend_mastery_poison"),::mockSkill("perk.legend_poison_immunity"),
            ::mockSkill("perk.other"),::mockSkill("effects.bleeding"),::mockSkill("effects.spider_poison"),::mockSkill("injury.leg",16),
            ::mockSkill("effects.bleeding"),::mockSkill("effects.immune_to_poison"),::mockSkill("effects.poison_coat"),
            ::mockSkill("effects.legend_RSW_poison_effect"),::mockSkill("actives.apply_poison")]};
        c.getAllSkillsOfType <- ::engineMethods.getAllSkillsOfType;
        c.removeByID <- ::engineMethods.removeByID;
        c.add=function(sk){this.m.Skills.push(sk);};
        local tile={IsVisibleForPlayer=false,getEntity=@() target};
        local success=::necro_soul_rip_skill.onUse(user,tile);
        assert(success && (user.getID() in ::NecroOrigin.SoulRipUsedThisCombat));
        local converted=target.getFlags().has("NecroSoulRipped");
        ::inspect("Soul Rip / victim starts at "+initial+" of 80",user.getHitpoints()==16 && (initial==80?(target.getHitpoints()==4 && !converted):converted),
            "caster HP="+user.getHitpoints()+", victim HP="+target.getHitpoints()+", converted="+converted);
        ::inspect("Soul Rip / world troop at "+initial+" HP",converted ? (removed==1 && squad==null && target.getFaction()==2)
            : (removed==0 && squad!=null && target.getFaction()==5),"world removals="+removed);
        if(!converted) continue;
        local ids=c.m.Skills.map(@(sk) sk.getID());
        ::inspect("Soul Rip / injuries and effects",ids.find("effects.spider_poison")==null && ids.find("effects.bleeding")==null && ids.find("injury.leg")==null,
            "injury and damage effects cleared="+(ids.find("injury.leg")==null && ids.find("effects.spider_poison")==null && ids.find("effects.bleeding")==null));
        ::inspect("Soul Rip / keep poison-related perks",ids.find("perk.legend_mastery_poison")!=null && ids.find("perk.legend_poison_immunity")!=null,
            "poison mastery="+(ids.find("perk.legend_mastery_poison")!=null)+", immunity="+(ids.find("perk.legend_poison_immunity")!=null)+", other perk="+(ids.find("perk.other")!=null));
        ::inspect("Soul Rip / preserve helpful effects and actives",ids.find("effects.immune_to_poison")!=null &&
            ids.find("effects.poison_coat")!=null && ids.find("actives.apply_poison")!=null &&
            ids.find("effects.legend_RSW_poison_effect")==null,"two bleed stacks and one runic poison removed");
        assert(!target.getFlags().has("NecroSourceType") && !::NecroOrigin.isSoulRipHuman(target));
        target.getFlags().set("NecroSourceType",26); // a stale flag from another hook must not enable binding
        ::inspect("Soul Rip / intentional permanent-binding exclusion",!::NecroOrigin.isHumanThrall(target),
            "bindable="+::NecroOrigin.isHumanThrall(target));
        target.getFlags().remove("NecroSourceType");
        local control=::makeThrall();
        control.getBaseProperties().Initiative <- 50;
        control.getBaseProperties().MeleeSkill=60;
        ::NecroOrigin.applyTemporaryBonuses(user,control);
        ::inspect("Greater Thralls / compare base stats before debuff",b.MeleeSkill==control.getBaseProperties().MeleeSkill,
            "base 60, template 60, ordinary thrall="+control.getBaseProperties().MeleeSkill+", converted="+b.MeleeSkill);
        c.m.Skills.clear();
    }
    ::new=orig;
}
{
    // A failed Soul Rip may not charge HP, convert half a unit or strike a
    // world troop from its party. The status must exist before commitment.
    local orig=::new;
    foreach(mode in ["missing status","cannot add","faction refused","friendly","dead","already used"]){
        local user=::makeActor("Necromancer"), target=::makeActor();
        local removed=0, faction=5, applied=null;
        target.getType <- @() 26;
        target.setHitpoints(76);
        target.isAlliedWith=@(a) mode=="friendly";
        if(mode=="dead") target.m.Alive=false;
        if(mode=="already used") ::NecroOrigin.SoulRipUsedThisCombat[user.getID()]<-true;
        user.setDirty <- @(b) null;
        target.setDirty <- @(b) null;
        target.getFaction=@() faction;
        target.setFaction <- function(f){if(mode=="faction refused") throw "refused";faction=f;};
        local troop={Party={isNull=@() false,removeTroop=function(t){removed++;}}};
        target.getWorldTroop <- @() troop;
        target.setWorldTroop <- function(t){troop=t;};
        target.getSkills().add=function(sk){if(mode=="cannot add")throw "not added";applied=sk;};
        target.getSkills().remove <- function(sk){assert(applied==sk);applied=null;};
        ::new=function(s){if(mode=="missing status") throw "no status";return ::mockSkill(s);};
        local ok=::necro_soul_rip_skill.onUse(user,{IsVisibleForPlayer=false,getEntity=@() target});
        ::inspect("Soul Rip / "+mode,!ok && user.getHitpoints()==80 && target.getHitpoints()==76 &&
            !target.getFlags().has("NecroSoulRipped") && faction==5 && removed==0 && troop!=null && applied==null,
            "caster="+user.getHitpoints()+", removed="+removed+", faction="+faction);
    }
    ::new=orig;
}
{
    // Same world, full event wrappers for bite and crossbow gates.
    local t=::makeThrall();
    assert(t.getItems().equip(::makeItem("weapon.sword")));
    local mk=function(script){
        local skill={getContainer=@() {getActor=@() t},isUsable=@() true};
        ::modHooks[script](skill);
        return skill;
    };
    local bite=mk("skills/actives/zombie_bite"), reload=mk("skills/actives/reload_bolt");
    ::World.Flags.add("IsNecromancyOrigin");
    local a=bite.isUsable(), b=reload.isUsable();
    t.getFlags().add("NecroSharedBrains");
    local c=bite.isUsable(), d=reload.isUsable();
    ::inspect("Sharing the Brains / armed thrall",a && !b && !c && d,
        "bite "+a+" -> "+c+", reload "+b+" -> "+d);
    ::World.Flags.remove("IsNecromancyOrigin");
    ::inspect("outside scenario / bite and reload",bite.isUsable() && reload.isUsable(),
        "bite="+bite.isUsable()+", reload="+reload.isUsable());
}


// Real bow ID and Quick Shot test. Vanilla bows use a separate quiver.
// AmmoMax for the weapon itself starts at 0 in items/weapons/weapon.nut.
{
    ::Const.Items.AmmoType <- {Arrows=1};
    ::Tactical.isActive=@() true;
    foreach(mode in ["equipped","missing","bag","wrong","empty","quiver refused","weapon refused","empty before use","loaded","unloaded","only ammo","dry bow"]){
        local a=::makeThrall();
        a.getFlags().add("NecroSharedBrains");
        a.getFlags().add("NecroArcher");
        a.getMoraleState <- @() 0;
        a.getAlliedFactions <- @() [1];
        a.getTile().hasZoneOfControlOtherThan <- @(who) false;
        a.getCurrentProperties().IsStunned <- false;
        local items=a.getItems();
        local bow=::makeItem("weapon.hunting_bow",0,1|16|128), arrows=::makeItem("ammo.arrows",5,8);
        bow.m.AmmoMax <- 0;
        bow.getRangeMax <- @() 7;
        bow.getBlockedSlotType=@() 1;
        bow.getAmmoID <- ::ammoMethods.getAmmoID;
        bow.getAmmoMax <- ::ammoMethods.getAmmoMax;
        arrows.getAmmoType <- @() 1;
        arrows.getAmmo <- @() 8;
        local knife=::makeItem("knife");
        if(mode=="loaded" || mode=="unloaded") {
            bow.getAmmoID=@() "ammo.bolts";
            bow.isLoaded <- @() mode=="loaded";
        }
        local already=mode=="only ammo" || mode=="dry bow";
        assert(items.equip(already?bow:knife));
        assert(items.addToBag(already?knife:bow));
        local prev=null;
        if(mode=="equipped") assert(items.equip(arrows));
        if(mode=="wrong" || mode=="empty" || mode=="quiver refused"){
            prev=::makeItem(mode=="empty"?"ammo.arrows":"ammo.bolts",5,8);
            prev.getAmmoType <- @() 2;
            prev.getAmmo <- @() mode=="empty"?0:9;
            assert(items.equip(prev));
        }
        if(["bag","wrong","empty","quiver refused","weapon refused","empty before use","only ammo"].find(mode)!=null)
            assert(items.addToBag(arrows,1));
        if(mode=="quiver refused" || mode=="weapon refused"){
            local original=items.equip;
            items.equip=function(it){if(it==(mode=="quiver refused"?arrows:bow))return false;return original.call(items,it);};
        }
        local st=clone ::necro_ai_weapon_stance;
        st.m=clone st.m;
        st.getProperties <- @() {};
        st.queryTargetsInMeleeRange <- @(lo,hi) [];
        st.getAgent <- @() {getIntentions=@() {IsChangingWeapons=false},declareEvaluationDelay=@(m) null};
        local shot=clone ::shotMethods;
        shot.skill <- {isUsable=@() true};
        shot.getContainer <- @() {getActor=@() a};
        local score=st.onEvaluate(a);
        if(mode=="empty before use") arrows.getAmmo=@() 0;
        if(score>0) st.doExecute(a);
        local ready=bow.isEquipped() && (mode=="loaded" || shot.isUsable());
        local ok=ready && a.getActionPoints()==5 && knife.isInBag() && (prev==null || prev.isInBag());
        if(mode=="missing" || mode=="unloaded") ok=score==0 && a.getActionPoints()==9 && knife.isEquipped();
        if(mode=="dry bow") ok=score>0 && knife.isEquipped() && bow.isInBag() && a.getActionPoints()==5;
        if(mode=="quiver refused" || mode=="weapon refused" || mode=="empty before use")
            ok=score>0 && a.getActionPoints()==9 && knife.isEquipped() && bow.isInBag() && arrows.isInBag() &&
                items.m.Items[::Const.ItemSlot.Bag][1]==arrows && (prev==null || prev.isEquipped());
        ::inspect("archer / "+mode,ok,
            "bow equipped="+bow.isEquipped()+", AP 9 -> "+a.getActionPoints()+", ready="+ready);
        if(mode=="bag"){
            st.onTurnResumed();
            st.queryTargetsInMeleeRange=@(lo,hi) [1];
            local again=st.onEvaluate(a);
            st.onTurnStarted();
            local next=st.onEvaluate(a);
            ::inspect("archer / no second swap after waiting",again==0 && next>0,"after waiting="+again+", next turn="+next);
        }
    }
    ::Tactical.isActive=@() false;
}
// Exercise the Berserker equipment callback for every random weapon index.
{
    local original=::new, rand=::Math.rand;
    ::Legends.Armor <- {Standard={werewolf_hide_armor=1}};
    ::Const.World <- {Common={pickArmor=@(list) ::makeItem("armor",2,0)}};
    local choices={};
    for(local i=0;i<7;++i) {
        local actor=::makeActor();
        actor.getTalents <- function(){return this.m.Talents;};
        actor.fillTalentValues <- @(n,force) null;
        local background={getContainer=@() {getActor=@() actor},onAddEquipment=null};
        ::fixHooks["skills/backgrounds/legend_berserker_commander_background"](background);
        ::new=function(path){
            if(path.find("accessory/")!=null) return ::makeItem("wraps",4,0);
            if(path.find("throwing_axe")!=null) return ::makeItem("axe");
            choices[path]<-true;
            return ::makeItem(path);
        };
        ::Math.rand=@(lo,hi) i;
        background.onAddEquipment();
        assert(actor.getTalents()[0]==3 && actor.getTalents()[4]==3);
        assert(actor.getItems().getAllItems().len()==4 && actor.getItems().getItemAtBagSlot(0).getID()=="axe");
    }
    ::inspect("hotfix / Berserker equipment callback",choices.len()==7,"weapon variants="+choices.len()+", items per loadout=4 (mock items)");
    ::new=original;
    ::Math.rand=rand;
}


// Exercise the current death and round hooks. The fixture chooses the
// tile contents and deliberately simulates a skipped onBattleEnded callback.
{
    local user=::makeActor("Necromancer"), killer=::makeThrall();
    user.getFlags().add("IsNecromancerOrigin");
    user.getSkills().hasPerk=@(id) id==::Legends.Perk.NecroContagiousStrikes;
    ::World.Flags.add("IsNecromancyOrigin");
    ::Tactical.isActive=@() true;
    ::Tactical.Entities.getInstancesOfFaction=@(f) [user];
    local ally=::makeActor("Friend"), field=::corpseTile();
    ally.getType <- @() 26;
    ally.hasSprite <- @(s) false;
    ally.getSkills().m <- {Skills=[]};
    ally.onDeath <- @(killer,skill,tile,fatal) null;
    ally.onMovementFinish <- @(t) null;
    ::modHooks["entity/tactical/actor"](ally);
    ally.onDeath(killer,null,field,0);
    assert(ally.isAlliedWith(killer));
    ::inspect("Contagious Strikes / allied victim",::NecroOrigin.ContagionPending.len()==0,
        "pending entries="+::NecroOrigin.ContagionPending.len());
    local foe=::makeActor("Enemy");
    user.isAlliedWith=@(a) a!=foe;
    foe.isAlliedWith=@(a) false;
    foe.getType <- @() 26;
    foe.hasSprite <- @(s) false;
    foe.getSkills().m <- {Skills=[]};
    foe.onDeath <- @(killer,skill,tile,fatal) null;
    foe.onMovementFinish <- @(t) null;
    ::modHooks["entity/tactical/actor"](foe);
    local enemyTile=::corpseTile();
    foe.onDeath(killer,null,enemyTile,0);
    local pending=::NecroOrigin.ContagionPending;
    ::inspect("Contagious Strikes / genuine enemy",pending.len()==1 && pending[0].UID==enemyTile.Properties.get("Corpse").NecroUID && pending[0].Type=="zombie",
        "pending entries="+pending.len());
    local state={onBattleEnded=::empty,turnsequencebar_onNextRound=@(round) null};
    ::modHooks["states/tactical_state"](state);
    assert(::NecroOrigin.CorpseData.len()>0);
    ::NecroOrigin.StagedGear.earlier <- {};
    ::NecroOrigin.BattleStartWeapons.earlier <- {};
    ::NecroOrigin.ContagionPending=[{X=3,Y=5,UID="A",Type="zombie"}];
    local touched=0;
    ::Tactical.getTile=function(x,y){touched++;return null;};
    state.turnsequencebar_onNextRound(1);
    ::inspect("round one / skipped previous battle-end",touched==0 && ::NecroOrigin.CorpseData.len()==0 && ::NecroOrigin.StagedGear.len()==0,
        "previous tiles queried="+touched+", corpse keys="+::NecroOrigin.CorpseData.len()+", staged keys="+::NecroOrigin.StagedGear.len());
    ::NecroOrigin.CorpseData.wrong <- {Type=26,Name="Other Footman"};
    ::NecroOrigin.CorpseData.T90_91 <- ::NecroOrigin.CorpseData.wrong;
    local stranger=::makeThrall();
    stranger.getFlags().set("NecroCorpseUID","missing");
    stranger.getFlags().set("NecroCorpseTile","T90_91");
    local rec=::NecroOrigin.findCorpseRecord(stranger);
    ::inspect("corpse lookup / missing UID and tile",rec==null,"matched another Footman's record="+(rec!=null));
    state.onBattleEnded();
    ::inspect("onBattleEnded / normal cleanup",::NecroOrigin.CorpseData.len()==0 && ::NecroOrigin.StagedGear.len()==0 && ::NecroOrigin.BattleStartWeapons.len()==0,
        "corpse keys="+::NecroOrigin.CorpseData.len()+", staged keys="+::NecroOrigin.StagedGear.len());
    ::Tactical.isActive=@() false;
    ::World.Flags.remove("IsNecromancyOrigin");
}
{
    // Seven eligible perks and three already known. Pick highest indices first.
    local orig=::new, user=::makeActor("Necromancer"), t=::makeThrall();
    ::Legends.Perk.NecroLingeringMemory <- 6;
    user.getSkills().hasPerk=@(id) id==::Legends.Perk.NecroLingeringMemory;
    t.getFlags().set("NecroCorpseUID","memory");
    local perks=[], granted=[], known=[];
    ::Const.Perks.LookupMap <- {};
    for(local i=0;i<10;i++){
        local id="perk.test"+i;
        perks.push(id);
        ::Const.Perks.LookupMap[id] <- {Script=id};
        if(i>=7) known.push(id);
    }
    ::new=@(s) ::mockSkill(s);
    t.getSkills().hasSkill=@(id) known.find(id)!=null;
    t.getSkills().add=function(sk){granted.push(sk.getID());};
    ::NecroOrigin.CorpseData.memory <- {Type=26,Perks=perks};
    ::NecroOrigin.applyTemporaryBonuses(user,t);
    ::inspect("Lingering Memory / three already known",granted.len()>=5,
        "rolled 7, eligible 7, actually granted "+granted.len());
    ::NecroOrigin.CorpseData={};
    ::new=orig;
}


// Combined multiplier in a neutral setup and all tier boundaries.
{
    local t=::makeActor("Risen");
    local effect=clone ::necro_undead_penalty_effect;
    effect.getContainer <- @() {getActor=@() t};
    local p={IsImmuneToBleeding=false,IsImmuneToPoison=false,IsAffectedByNight=true,IsAffectedByFleeingAllies=true,IsAffectedByDyingAllies=true,
        IsAffectedByFreshInjuries=true,MoraleEffectMult=1.0,FatigueEffectMult=1.0,HitpointsRecoveryRateMult=1.0,
        MovementFatigueCostMult=1.0,XPGainMult=1.0,DailyWageMult=1.0,DailyFood=0,MovementAPCostAdditional=0,
        HitpointsMult=1.0,Bravery=80,Stamina=80,Initiative=80,MeleeSkill=76,RangedSkill=91,MeleeDefense=30,RangedDefense=51};
    ::rotten.onUpdate(p);
    effect.onUpdate(p);
    ::inspect("Risen / combined properties",::Math.abs(p.XPGainMult-0.35)<0.0001 && p.DailyWageMult==0 && ::Math.abs(p.HitpointsMult-1.15)<0.0001,
        format("XP %.5f, HP %.2f, wages %.2f, DailyFood delta %d",p.XPGainMult,p.HitpointsMult,p.DailyWageMult,p.DailyFood));
    local count=0,good=true;
    foreach(key,cases in {
            MeleeSkill=[[60,90],[61,83],[75,83],[76,80],[85,80],[86,75]],
            RangedSkill=[[60,86],[61,81],[75,81],[76,76],[90,76],[91,72]],
            MeleeDefense=[[29,80],[30,75],[40,75],[41,70],[50,70],[51,57]],
            RangedDefense=[[29,80],[30,75],[40,75],[41,70],[50,70],[51,57]]}) {
        foreach(c in cases){count++;if(effect.necroTierPctFor(key,c[0])!=c[1]) good=false;}
    }
    ::inspect("Risen / tier boundaries",good,"threshold cases="+count);
}
// A source, another nearby banner and a thrall at the radius boundary.
{
    local orig=::new, id="effects.necro_unnatural_cohesion";
    ::new=function(s){local e=clone ::necro_unnatural_cohesion_effect;e.m=clone e.m;e.getID<-@() id;return e;};
    local make=function(leader){
        local t=::makeThrall(leader?30:26), sk=t.getSkills(), eff={};
        sk.hasSkill=@(k) (k in eff) || (leader && k=="effects.necro_leading_the_horde");
        sk.getSkillByID <- @(k) (k in eff)?eff[k]:null;
        sk.add=function(v){eff[v.getID()]<-v;};
        sk.removeByID <- function(k){eff.rawdelete(k);};
        t.isPlacedOnMap <- @() true;
        if(leader) assert(t.getItems().equip(::makeItem("weapon.faction_banner")));
        return t;
    };
    local a=make(true),b=make(true),t=make(false),dist=5;
    t.getTile().getDistanceTo=@(tile) dist;
    ::Tactical.isActive=@() true;
    ::Tactical.Entities.getAllInstancesAsArray <- @() [a,b,t];
    ::NecroOrigin.refreshHordeAuras();
    local eff=t.getSkills().getSkillByID(id);
    ::inspect("horde aura / two banners at five tiles",eff!=null && eff.m.Rate==0.05 && !a.getSkills().hasSkill(id),
        "rate="+(eff==null?0:eff.m.Rate)+", bearer buffed="+a.getSkills().hasSkill(id));
    dist=6;
    ::NecroOrigin.refreshHordeAuras();
    ::inspect("horde aura / range",!t.getSkills().hasSkill(id),"buff at six tiles="+t.getSkills().hasSkill(id));
    dist=5;
    foreach(e in [a,b]){
        local c=e.getItems(),banner=c.getItemAtSlot(0);
        assert(c.unequip(banner) && c.addToBag(banner));
    }
    ::NecroOrigin.refreshHordeAuras();
    ::inspect("horde aura / both banners bagged",!t.getSkills().hasSkill(id),"buff="+t.getSkills().hasSkill(id));
    ::Tactical.isActive=@() false;
    ::new=orig;
}

// End-to-end script path: capture -> raise -> second death -> raise ->
// permanent binding -> three actual Legends background stream round trips.
// Use both hook combinations; equipment stays in the same five instances.
{
    local savedNew=::new;
    ::World.Flags.add("IsNecromancyOrigin");
    ::Const.SkillType.Perk <- 4;
    ::IO <- {scriptFilenameByHash=@(hash) hash};
    ::new=function(path){
        if(path=="scripts/skills/backgrounds/necro_risen_background"){
            local bg=::makeBackground();
            bg.buildDescription <- function(){this.m.RawDescription=this.onBuildDescription();};
            return bg;
        }
        if(path=="scripts/skills/backgrounds/legend_noble_shield")return ::makeDonor();
        return ::mockSkill(path);
    };
    foreach(withFix in [false,true]){
        ::NecroOrigin.resetBattle();
        local roster=::makeRoster(8), caster=::makeActor("Necromancer"), unit=::makeActor("Kurt");
        local field=null, spawned=0, removed=0;
        local deathHooks=function(a,type){
            a.getType <- @() type;
            a.hasSprite <- @(s) false;
            a.getNameOnly <- @() a.getName();
            a.getTitle <- @() "";
            a.getSkills().m <- {Skills=[]};
            a.onDeath <- @(killer,skill,tile,fatal) null;
            a.onMovementFinish <- @(t) null;
            ::modHooks["entity/tactical/actor"](a);
            if(withFix) ::fixHooks["items/item_container"](a.getItems());
        };
        deathHooks(unit,26);
        unit.getSkills().m.Skills.push({getType=@() 4,getID=@() "perk.shield_expert"});
        local gear=[::makeItem("weapon.sword"),::makeItem("shield",1,4),::makeItem("armor",2,0),
                    ::makeItem("ammo.arrows",5,8),::makeItem("knife")];
        foreach(n,it in gear){
            it.ClassNameHash <- "scripts/items/"+it.getID();
            it.m.Condition <- 41+n;
            if(n==4) assert(unit.getItems().addToBag(it,1));
            else assert(unit.getItems().equip(it));
        }
        ::Tactical.Entities.removeCorpse=function(t){removed++;};
        ::Tactical.spawnEntity=function(script,x,y){
            spawned++;
            local z=::makeActor("Wiederganger");
            z.getTile=@() field;
            z.setFaction <- function(f){this.m.Faction<-f;};
            z.onUpdateInjuryLayer <- ::empty;
            z.m.BaseProperties <- z.getBaseProperties();
            z.m.Hitpoints <- 0;
            z.m.IsResurrected <- false;
            z.m.XP=20;
            z.actor <- {onResurrected=::actorMethods.onResurrected.bindenv(z)};
            z.pickupMeleeWeaponAndShield <- ::engineMethods.pickupMeleeWeaponAndShield;
            z.onResurrected <- ::engineMethods.onResurrected;
            z.riseFromGround <- ::empty;
            deathHooks(z,99);
            if(withFix) ::fixHooks["entity/tactical/actor"](z);
            return z;
        };
        for(local cycle=0;cycle<2;cycle++){
            field=::corpseTile();
            local body=field.Properties.get("Corpse");
            body.Items <- unit.getItems();
            body.Armor <- [10,5];
            body.Hitpoints <- 0.5;
            body.Name <- "";
            body.Description <- "";
            unit.onDeath(null,null,field,0);
            unit.die();
            local old=unit, uid=body.NecroUID;
            unit=::NecroOrigin.resurrectAsThrall(caster,field);
            if(unit==null) {foreach(w in ::warnings)print(w+"\n");}
            assert(unit!=null);
            ::NecroOrigin.finishRise(caster,unit);
            local record=::NecroOrigin.findCorpseRecord(unit);
            assert(record!=null && record.Type==26 && record.Name=="Kurt" && record.Perks[0]=="perk.shield_expert");
            assert(unit.getFlags().get("NecroCorpseUID")==uid && unit.m.Faction==::Const.Faction.PlayerAnimals);
            assert(!field.Properties.has("Corpse") && old.getItems().getAllItems().len()==0);
        }
        ::inspect("lifecycle / re-raise, hotfix="+withFix,spawned==2 && removed==2 && ::NecroOrigin.isHumanThrall(unit),
            "spawns="+spawned+", removals="+removed+", current name="+unit.getName());
        local cast=clone ::necro_permanent_resurrection_skill;
        cast.getContainer <- @() {getActor=@() caster};
        local tile={getEntity=@() unit,IsVisibleForPlayer=false};
        local ok=cast.onUse(caster,tile);
        if(!ok){foreach(w in ::warnings)print(w+"\n");}
        assert(ok && cast.isUsedThisCombat() && roster.getAll().len()==1 && !unit.isAlive());
        local bro=roster.getAll()[0], bg=bro.m.Background;
        local held=bro.getItems().getAllItems();
        foreach(n,it in gear) assert(held.find(it)!=null && it.m.Condition==41+n && it.getContainer()==bro.getItems());
        for(local i=0;i<3;++i){
            local stream=::saveStream();
            bg.onSerialize(stream);
            bg=::makeBackground();
            bg.onDeserialize(stream);
            assert(stream.remaining()==0 && bg.m.CustomPerkTree.len()>0);
        }
        ::inspect("lifecycle / bind and reload, hotfix="+withFix,held.len()==5 && bro.getName()=="Kurt" && bg.m.RisenType==26 &&
            bg.m.DonorBg=="legend_noble_shield" && bro.m.Attributes.len()==8 && bg.m.PerkTreeMap.len()>0,
            "name="+bro.getName()+", real items="+held.len()+", background="+bg.m.Name);
    }
    ::new=savedNew;
}
/*@training*/
print("END OF PROBES: "+::tests+" observations, "+::issues+" flagged.\n");
