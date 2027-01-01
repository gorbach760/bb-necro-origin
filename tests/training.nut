
// Run the supplied Legends menu, then the optional companion on top of it.
// Model the engine services only. Scripts inserted by check.py stay local.
::HooksByScript = {};
/*@menu*/
::drillWarnings <- [];
::logWarning=function(s){::drillWarnings.push(s);};
::logError=::logWarning;
::NecroOrigin.Version <- "3.3.51";
::baseMenuHook <- ::HooksByScript["states/main_menu_state"];
::HooksByScript = {};
/*@trainingPreload*/
/*@trainingScene*/
/*@observer*/
/*@protect*/
/*@rescue*/
::kbMethods <- {
    /*@kbCheck*/
};
::rotationMethods <- {
    /*@rotationCheck*/
};
::drillHooks <- ::HooksByScript;
::drillPatch <- null;
::mods_getRegisteredMod <- @(name) name=="mod_legends_berserker_fix" ? ::drillPatch : null;
::World.Flags=::makeFlags();
::Tactical.State <- null;
::drillState <- function(){
    local state={m={Scenario=null}, isScenarioMode=function(){return this.m.Scenario!=null;},
        setScenario=function(scene){this.m.Scenario=scene;},onBattleEnded=::empty,
        turnsequencebar_onNextRound=@(round) null, onFinish=function(){::Tactical.State=null;}};
    ::modHooks["states/tactical_state"](state);
    ::drillHooks["states/tactical_state"](state);
    return state;
};
::drillMenu <- function(release=true) {
    local world={file="",setCampaignToLoadFileName=function(n){this.file=n;}};
    local menu={onSiblingAdded=null,scenario_menu_module_onQueryData=null,m={SelectedScenarioID=0,SelectedCampaignFileName=null,NewCampaignSettings=null},
        isReleaseBuild=@() release,RootState={get=@(name) name=="WorldState"?world : ::Tactical.State},
        new=function(path){
            if(path!="scripts/scenarios/tactical/necro_training_scenario")return {Path=path,m={}};
            local s=clone ::necro_training_scenario;
            s.m=clone ::necro_training_scenario.m;
            s.m.Music <- null; // inherited from scenario_template in the engine
            return s;
        }};
    ::baseMenuHook(menu);
    return menu;
};
{
    ::Tactical.State=::drillState();
    foreach (release in [true,false]){
        local menu=::drillMenu(release), stock=menu.scenario_menu_module_onQueryData();
        ::drillHooks["states/main_menu_state"](menu);
        foreach(version in [null,4,5,"5.0.0"]){
            ::drillPatch=version==null ? null : {Version=version};
            local rows=menu.scenario_menu_module_onQueryData();
            local extra=rows.len()-stock.len(), found={};
            foreach(i,row in rows) {
                assert(row.id < 100 && !(row.id in found));
                found[row.id] <- true;
                if(i<stock.len()) assert(row.id==stock[i].id && row.name==stock[i].name);
            }
            ::inspect("training / Legends menu "+(release?"release":"debug"),extra==((version==null||version==4)?8:9),
                "hotfix="+version+", stock="+stock.len()+", exercises="+extra);
        }
        menu.m.SelectedScenarioID=42;
        menu.onSiblingAdded("TacticalState");
        ::inspect("training / stock scenario",::Tactical.State.m.Scenario.Path.find("enraged_hyena")!=null &&
            ::NecroTraining.current()==null,"Legends id 42 passed through");
        menu.m.SelectedScenarioID=99;
        menu.m.SelectedCampaignFileName="my-save";
        menu.onSiblingAdded("WorldState");
        ::inspect("training / load game",menu.RootState.get("WorldState").file=="my-save" &&
            menu.m.SelectedCampaignFileName==null,"Legends campaign handler intact");
    }
    local taken=[{id=99},{id=96},{id=87}], menu=::drillMenu();
    menu.scenario_menu_module_onQueryData=@() taken;
    ::drillHooks["states/main_menu_state"](menu);
    local generated=menu.scenario_menu_module_onQueryData();
    assert(generated[3].id==98 && generated[5].id==95 && taken.len()==3);
    for(local i=43;i<100;++i) taken.push({id=i});
    ::inspect("training / no available IDs",menu.scenario_menu_module_onQueryData().len()==taken.len() &&
        menu.m.NecroTrainingIDs.len()==0,"no duplicate or stale IDs, no campaign route");
    ::Tactical.State=null;
}

// Construct a hex board around the game's square/axial coordinate convention.
::drillBoard <- function(){
    local tiles={}, units=[], roster=[], reports=[], corpses={};
    local directions=[[0,-1],[1,-1],[1,0],[0,1],[-1,1],[-1,0]];
    local get=function(x,y){
        local key=x+","+y;
        if(key in tiles) return tiles[key];
        local t={Coords={X=x,Y=y},Level=1,IsEmpty=true,IsOccupiedByActor=false,IsVisibleForPlayer=false,
            IsCorpseSpawned=false,IsContainingItems=false,Items=[],Properties=::makeFlags(),entity=null,
            hasNextTile=@(i) true, getZoneOfControlCountOtherThan=@(f) 0, removeObject=::empty};
        t.Properties.Effect <- null;
        t.getDistanceTo <- function(other){
            local dx=x-other.Coords.X,dy=y-other.Coords.Y;
            return ::Math.max(::Math.max(::Math.abs(dx),::Math.abs(dy)),::Math.abs(dx+dy));
        };
        t.getNextTile <- @(i) ::Tactical.getTile(x+directions[i][0],y+directions[i][1]);
        t.getEntity <- @() t.entity;
        t.getDirectionTo <- function(other){
            for(local i=0;i<6;i++) if(t.getNextTile(i)==other) return i;
            throw "expected a neighbor";
        };
        t.hasZoneOfControlOtherThan <- function(factions){
            for(local i=0;i<6;i++){
                local e=t.getNextTile(i).entity;
                if(e!=null && factions.find(e.getFaction())==null) return true;
            }
            return false;
        };
        t.spawnDetail <- function(...){t.IsCorpseSpawned=true;};
        t.clear <- function(flag){t.IsCorpseSpawned=false;};
        tiles[key] <- t;
        return t;
    };
    local tm={getAllInstancesAsArray=@() units.filter(@(i,a) a.isAlive()),
        getInstancesOfFaction=@(f) units.filter(@(i,a) a.isAlive() && a.getFaction()==f),
        addCorpse=function(t){corpses[t]<-true;},removeCorpse=function(t){delete corpses[t];},makeEnemiesKnownToAI=::empty};
    tm.getAllInstances <- @() [tm.getInstancesOfFaction(1),tm.getInstancesOfFaction(2),tm.getInstancesOfFaction(5)];
    ::Tactical={State=::drillState(),isActive=@() true, getTile=get, getTileSquare=@(x,y) get(x,y-x/2),
        Entities=tm, EventLog={log=function(text){reports.push(text);}},
        getCamera=@() {Level=0},CameraDirector={addMoveToTileEvent=function(...){}},
        resizeScene=function(w,h){assert(w>=24 && h>=24);}};
    ::Tactical.spawnEntity <- function(path,x,y){
        local a=::drillActor(path,get(x,y));
        units.push(a);
        return a;
    };
    ::Stash <- {locked=false,clear=::empty,resize=@(n) null,setLocked=function(b){this.locked=b;}};
    ::MapGen <- {get=@(s) {getMinX=@() 32,getMinY=@() 32,fill=@(box,params) null}};
    ::World.getPlayerRoster <- @() {getAll=@() roster,add=function(a){roster.push(a);},
        create=function(path){local a=::drillActor(path,null);roster.push(a);return a;},
        remove=function(a){roster.remove(roster.find(a));}};
    local find=function(name){foreach(a in units) if(a.getName()==name && a.isAlive()) return a;return null;};
    return {units=units,logs=reports,roster=roster,find=find,corpses=corpses};
};
/*@corpseConfig*/
::Legends.Perk.LegendPoisonImmunity <- 40;
::Const.Faction.Bandits <- 5;
::Const.Items.AmmoType.Bolts <- 2;
::Const.SkillOrder.Last <- 900;
::Const.SkillType.Special <- 512;
::Const.Direction <- {N=0,S=3};
::Const.Combat <- {HumanCorpseOffset=0};
::Const.Movement.AutoEndTurnBelowAP <- 2;
::Const.AI.Behavior.Score.NecroProtectRanged <- 40;
::Const.AI.Behavior.Score.NecroRescueRotation <- 40;
::Const.Music <- {BeastsTracks=[]};
::Const.BackgroundType.Scenario <- 123;
::Const.EntityType.BanditMarksman <- 36;
::Const.EntityType.BanditThug <- 34;
::Const.Tactical.Actor.BanditMarksman <- {RangedSkill=75};
::NecroOrigin.EntityTypeNameCache=null;
::NecroOrigin.RisenTable={};
::NecroOrigin.RisenTableBuilt=false;
::Const.Strings.EntityName[36]="Marksman";
::Const.Strings.EntityName[34]="Thug";
::Const.Strings.EntityName[49]="Swordmaster";
::Const.Strings.EntityName[88]="Assassin";
::Const.Perks.LookupMap <- {};
foreach(pid in ["perk.rotation","perk.mastery.sword","perk.shield_expert","perk.mastery.crossbow"])
    ::Const.Perks.LookupMap[pid] <- {Script=pid};
foreach(i,p in ["NecroRaiseDead","NecroPermanentResurrection","NecroSoulRip","NecroGreaterThralls",
    "NecroSharingTheBrains","NecroLingeringMemory","NecroContagiousStrikes","NecroGraveHardened","NecroUndeadMastery"])
    ::Legends.Perk[p] <- i+20;
::Legends.Perks <- {grant=function(a,p){a.getSkills().perks[p]<-true;}};
::drillItem <- function(path) {
    local ammo=path.find("/ammo/")!=null, bow=path.find("hunting_bow")!=null, xbow=path.find("crossbow")!=null;
    local id="weapon."+split(path,"/").top();
    if(ammo) id=path.find("arrows")!=null?"ammo.arrows":"ammo.bolts";
    local slot=ammo?5:path.find("/armor/")!=null?2:path.find("/shields/")!=null?1:path.find("/accessory/")!=null?4:0;
    local item=::makeItem(id,slot,ammo?8:bow||xbow?145:slot==1?4:slot==0?3:0);
    item.ClassNameHash <- path;
    item.m.LastEquippedByFaction <- 0;
    item.m.Ammo <- ammo?10:0;
    item.m.AmmoMax <- item.m.Ammo;
    item.getAmmoType <- @() id=="ammo.arrows"?1:2;
    item.getAmmo <- function(){return this.m.Ammo;};
    item.setAmmo <- function(n){this.m.Ammo=n;};
    item.getAmmoMax <- ::ammoMethods.getAmmoMax;
    item.getAmmoID <- @() bow?"ammo.arrows":xbow?"ammo.bolts":null;
    item.getRangeMax <- @() bow?7:xbow?5:1;
    item.getVariant <- @() 1;
    item.drop <- function(tile){tile.Items.push(this);this.m.Tile<-tile;tile.IsContainingItems=true;};
    if(bow||xbow) item.getBlockedSlotType=@() 1;
    if(slot==1){
        item.onEquip=function(){
            local sk=this.getContainer().getActor().getSkills();
            local push=::mockSkill("actives.knock_back");
            push.getType <- @() ::Const.SkillType.Active;
            foreach(k,method in ::kbMethods) push[k] <- method;
            push.skill <- {onVerifyTarget=@(a,b) true};
            push.isUsable <- @() true;
            ::modHooks["skills/actives/knock_back"](push);
            sk.add(push);
        };
    }
    if(xbow){
        item.m.Loaded <- true;
        item.isLoaded <- function(){return this.m.Loaded;};
        item.setLoaded <- function(b){this.m.Loaded=b;};
    }
    if(path.find("two_handed_flail")!=null || path.find("legend_chain")!=null){
        item.onEquip=function(){
            local action=::mockSkill("actives.thresh");
            action.m <- {StunChance=20,IsChain=path.find("legend_chain")!=null};
            this.getContainer().getActor().getSkills().add(action);
        };
    }
    return item;
};

::actorControl <- {
    /*@control*/
};
::drillActor <- function(path,tile){
    local a=::makeActor(), m=a.m, sk=a.getSkills(), b=a.getBaseProperties();
    local player=path=="scripts/entity/tactical/player";
    m.Faction <- player?1:5;
    m.MoraleState <- 0;
    m.MaxEnemiesThisTurn <- 0;
    m.BaseProperties <- b;
    m.Hitpoints <- 0;
    m.IsResurrected <- false;
    m.Name <- "";m.Description <- "";
    b.Initiative <- 50;
    b.Stamina <- 100;
    b.Bravery <- 40;
    b.MeleeDefense <- 5;
    b.RangedDefense <- 5;
    b.RangedSkill <- 25;
    b.IsStunned <- false;
    b.IsImmuneToKnockBackAndGrab <- false;
    b.IsRooted <- false;
    b.IsImmuneToRotation <- false;
    b.IsMovable <- true;
    foreach(k in ["IsAffectedByDyingAllies","IsAffectedByLosingHitpoints","IsImmuneToStun","IsImmuneToDaze"]) b[k]<-false;
    a.getFaction=@() m.Faction;
    a.setFaction <- function(f){m.Faction=f;};
    m.IsControlledByPlayer <- player;
    a.isPlayerControlled=::actorControl.isPlayerControlled;
    if(player){
        a.onHired=function(){throw "No world party in a scenario";};
        ::drillHooks["entity/tactical/player"](a);
    }
    a.isAlliedWith=@(other) (m.Faction==5)==(other.getFaction()==5);
    a.getAlliedFactions <- @() m.Faction==5?[5]:[1,2];
    a.getMoraleState <- @() m.MoraleState;
    a.getActionPointsMax <- @() b.ActionPoints;
    a.getNameOnly <- @() a.getName();
    a.getTitle <- @() "";
    a.hasSprite <- @(s) false;
    a.getTalents <- @() m.Talents;
    a.fillTalentValues <- @(count,recruit) null;
    a.getTile=@() tile;
    a.isPlacedOnMap <- @() tile!=null && m.Alive;
    a.getType <- @() path.find("marksman")!=null?36:path.find("swordmaster")!=null?49:path.find("thug")!=null?34:path.find("assassin")!=null?88:99;
    a.setScenarioValues <- ::empty;
    a.setDirty <- @(v) null;
    a.onUpdateInjuryLayer <- ::empty;
    a.riseFromGround <- ::empty;
    a.actor <- {onResurrected=::actorMethods.onResurrected.bindenv(a)};
    a.onResurrected <- ::engineMethods.onResurrected;
    a.pickupMeleeWeaponAndShield <- ::engineMethods.pickupMeleeWeaponAndShield;
    a.onMovementFinish <- @(t) null;
    a.onDeath <- @(killer,skill,t,fatality) null;
    ::modHooks["entity/tactical/actor"](a);
    if(::drillPatch!=null){
        ::fixHooks["items/item_container"](a.getItems());
        ::fixHooks["entity/tactical/actor"](a);
    }
    a.killSilently <- function(killer=null){
        local c=clone ::Const.Corpse;
        c.Items=a.getItems();c.Tile=tile;c.IsResurrectable=true;
        c.Type="scripts/entity/tactical/enemies/zombie_player";
        tile.Properties.set("Corpse",c);tile.IsCorpseSpawned=true;
        ::Tactical.Entities.addCorpse(tile);
        a.onDeath(killer,null,tile,0);
        a.die();
    };
    a.die=function(){m.Alive=false;tile.entity=null;tile.IsOccupiedByActor=false;tile.IsEmpty=true;};
    if(tile!=null){assert(tile.IsEmpty && (tile.Level==0 || tile.Level==1 && tile.Coords.X==11));tile.entity=a;tile.IsOccupiedByActor=true;tile.IsEmpty=false;}
    local brains={behaviors={},getBehavior=function(id){return id in this.behaviors?this.behaviors[id]:null;},
        addBehavior=function(v){this.behaviors[v.m.ID]<-v;}};
    a.getAIAgent <- @() brains;
    sk.m <- {Skills=[],Actor=a,IsUpdating=false};
    sk.perks <- {};
    sk.getActor <- @() a;
    sk.hasPerk=@(id) id in sk.perks;
    sk.getSkillByID <- function(id){foreach(s in sk.m.Skills) if(s.getID()==id) return s;return null;};
    sk.hasSkill=@(id) sk.getSkillByID(id)!=null;
    sk.add=function(s){
        sk.m.Skills.push(s);
        if("onAnySkillExecuted" in s) s.getContainer <- @() sk;
        if("onAdded" in s) s.onAdded();
        if(s.getID()=="perk.rotation"){
            local swap=::mockSkill("actives.rotation");
            swap.getContainer <- @() sk;
            swap.skill <- {onVerifyTarget=@(a,b) true,isUsable=@() true};
            foreach(k,method in ::rotationMethods) swap[k] <- method;
            sk.m.Skills.push(swap);
        }
    };
    sk.removeByID <- ::engineMethods.removeByID;
    sk.getAllSkillsOfType <- ::engineMethods.getAllSkillsOfType;
    return a;
};
::new=function(path){
    if(path=="scripts/items/item_container"){
        local c=clone ::item_container;
        c.m=clone c.m;c.m.Items=[];c.create();
        return c;
    }
    if(path.find("scripts/items/")==0) return ::drillItem(path);
    if(path.find("scripts/ai/")==0) return {m={ID=split(path,"/").top()}};
    if(path=="scripts/skills/backgrounds/legend_berserker_commander_background"){
        local bg={onAddEquipment=null,setContainer=function(c){this.sk<-c;},getContainer=function(){return this.sk;}};
        ::fixHooks["skills/backgrounds/legend_berserker_commander_background"](bg);
        return bg;
    }
    if(path=="scripts/skills/backgrounds/necro_risen_background"){
        local bg=::makeBackground();
        bg.getID <- function(){return this.m.ID;};
        bg.addBackgroundType <- function(i){this.m.BackgroundType=i;};
        bg.character_background.onAdded <- ::empty;
        bg.buildDescription <- function(){assert(this.m.BackgroundType==::Const.BackgroundType.Scenario);};
        ::drillHooks["skills/backgrounds/necro_risen_background"](bg);
        return bg;
    }
    if(path.find("scripts/skills/backgrounds/")==0) return ::makeDonor();
    if(path=="scripts/skills/effects/necro_training_observer"){
        local probe=clone ::necro_training_observer;
        probe.m={ID="",Name="",Type=0,Order=0,IsHidden=false,IsActive=true,IsStacking=true,
            IsSerialized=true,BeforeAP=null,ActionName=null};
        probe.create();
        probe.getID <- function(){return this.m.ID;};
        probe.getType <- function(){return this.m.Type;};
        return probe;
    }
    local id=path;
    if(path.find("scripts/skills/")==0){
        local name=split(path,"/").top();
        local suffix=path.find("/traits/")!=null?"_trait":"_effect";
        id=(suffix=="_trait"?"traits.":"effects.")+name.slice(0,-suffix.len());
    }
    if(path.find("champion")!=null) id="racial.champion";
    local s=::mockSkill(id);
    s.m <- {Rate=0,BrothersOnly=false};
    s.getType <- @() id.find("perk.")==0?::Const.SkillType.Perk:0;
    return s;
};
::World.Assets.getBrothersMax=@() 20;
::drillHooks["states/world/asset_manager"](::World.Assets);
::Const.World.Common <- {pickArmor=@(list) ::makeItem("armor",2,0)};
::drillStart <- function(key){
    local board=::drillBoard(), menu=::drillMenu();
    ::drillHooks["states/main_menu_state"](menu);
    menu.scenario_menu_module_onQueryData();
    foreach(id,k in menu.m.NecroTrainingIDs) if(k==key) menu.m.SelectedScenarioID=id;
    menu.onSiblingAdded("TacticalState");
    local scene=::NecroTraining.current();
    assert(scene!=null && scene.m.NecroDrill==key);
    scene.createStash <- ::empty;
    scene.generate();
    local count=::NecroOrigin.CorpseData.len();
    ::Tactical.State.turnsequencebar_onNextRound(1);
    assert(::NecroOrigin.CorpseData.len()==count && scene.m.OpeningRecords==null);
    assert(::NecroOrigin.isOriginActive() && !::World.Flags.has("IsNecromancyOrigin") && ::Stash.locked);
    assert(board.logs.len()>0 && ::Tactical.Entities.getInstancesOfFaction(5).len()>0);
    return board;
};

{
    local active=::NecroOrigin.isOriginActive;
    foreach(drill in ::NecroTraining.Drills){
        local board=::drillStart(drill.Key);
        local summons=::Tactical.Entities.getInstancesOfFaction(2);
        foreach(a in summons) assert(!a.isPlayerControlled() && a.getFlags().has("NecroTemporaryThrall") && board.roster.find(a)==null);
        ::inspect("training / "+drill.Name,board.roster.len()==(drill.Key=="flail"?3:1),
            "AI thralls="+summons.len()+", roster="+board.roster.len()+", corpses="+board.corpses.len());
        ::Tactical.State.onFinish();
        assert(::NecroOrigin.isOriginActive==active && !::NecroOrigin.isOriginActive() && ::NecroOrigin.CorpseData.len()==0);
        assert(::World.Assets.getBrothersMax()==20);
    }
}

// Compare the actual vanilla skill predicates under the Legends reload patch
// and the origin's own perk gates. No hard-coded AI answers in either drill.
::HooksByScript={};
/*@legendsReload*/
::shotCheck <- {
    shoot_bolt={
        /*@bolt*/
    },
    reload_bolt={
        /*@reload*/
    },
    quick_shot=::shotMethods,
    aimed_shot={
        /*@aim*/
    }
};
::canShoot <- function(a,kind){
    local skill=clone ::shotCheck[kind];
    local path="skills/actives/"+kind;
    skill.m <- {};
    skill.skill <- {isUsable=@() true};
    skill.getContainer <- @() a.getSkills();
    skill.getItem <- @() a.getItems().getItemAtSlot(0);
    if(kind=="reload_bolt"){
        skill.onAfterUpdate <- ::empty;skill.onUse <- ::empty;skill.create <- ::empty;
        ::HooksByScript[path](skill);
    }
    ::modHooks[path](skill);
    return skill.isUsable();
};
::checkStance <- function(a,expect){
    local st=clone ::necro_ai_weapon_stance;
    st.m=clone st.m;
    st.getProperties <- @() {};
    st.queryTargetsInMeleeRange <- @(lo,hi) a.getTile().hasZoneOfControlOtherThan(a.getAlliedFactions())?[true]:[];
    st.getAgent <- @() {getIntentions=@() {IsChangingWeapons=false},declareEvaluationDelay=@(m) null};
    st.onTurnStarted();
    local ap=a.getActionPoints(), score=st.onEvaluate(a);
    if(score>0) st.doExecute(a);
    st.onTurnResumed();
    return (score>0)==expect && a.getActionPoints()==ap-(expect?4:0) && st.onEvaluate(a)==0;
};
{
    local setup={};
    foreach(brains in [true,false]){
        local board=::drillStart(brains?"range":"control"), scene=::NecroTraining.current();
        local troops=::Tactical.Entities.getInstancesOfFaction(2);
        assert(troops.len()==5 && board.roster.len()==1 && board.roster[0].isPlayerControlled());
        local label=brains?"1A":"1B";
        foreach(a in troops){
            local name=a.getName(),items=a.getItems();
            local loadout=scene.loadout(a)+" / "+items.getAllItems().len()+" / "+scene.nearestEnemy(a,board.units);
            if(brains) setup[name]<-loadout;
            assert(loadout==setup[name]);
            local hasAI=a.getAIAgent().getBehavior("necro_ai_weapon_stance")!=null;
            local swap=brains && (name=="Pinned" || name=="Empty" || name=="Spare");
            local ok=::checkStance(a,swap) && hasAI==brains && a.getFlags().has("NecroSharedBrains")==brains;
            if(name=="Regular" || name=="Last Bolt"){
                assert(::canShoot(a,"shoot_bolt")==brains);
                local crossbow=items.getItemAtSlot(0);
                crossbow.setLoaded(false);
                ok=ok && !::canShoot(a,"shoot_bolt") && ::canShoot(a,"reload_bolt")== (brains && name=="Regular");
            }
            if(name=="Empty" || name=="Pinned") ok=ok && (items.getItemAtSlot(0).getID()=="weapon.dagger")==brains;
            if(name=="Spare"){
                ok=ok && ::canShoot(a,"quick_shot")==brains && ::canShoot(a,"aimed_shot")==brains;
                // In the control group confirm that even a usable full quiver
                // would not let the shooter bypass the perk requirement.
                items.getItemAtSlot(5).setAmmo(10);
                ok=ok && ::canShoot(a,"quick_shot")==brains && ::canShoot(a,"aimed_shot")==brains;
            }
            ::inspect("training / "+label+" "+name,ok,"stance AI="+hasAI+", paid swap="+(a.getActionPoints()==5));
        }
        ::Tactical.State.turnsequencebar_onNextRound(2);
        ::inspect("training / "+label+" round report",board.logs.len()==11 && board.logs.top().find("distance ")!=null,
            "lines="+board.logs.len());
        ::Tactical.State.onFinish();
    }
}

{
    foreach(fix in [false,true]){
        ::drillPatch=fix?{Version=5}:null;
        foreach(coord in [[13,12],[15,15],[13,18],[11,15]]){
            local x=coord[0], y=coord[1];
            local board=::drillStart("bind"), mage=board.roster[0];
            local field=::Tactical.getTileSquare(x,y);
            assert(field.Level==(x==11?1:0));
            assert(::NecroOrigin.canRaiseTile(field));
            assert(::necro_raise_dead_skill.onUse(mage,field));
            local unit=field.getEntity(), plan=::NecroOrigin.snapshotGear(unit.getItems());
            assert(::NecroOrigin.isHumanThrall(unit) && !unit.isPlayerControlled() && board.roster.len()==1);
            local bind=clone ::necro_permanent_resurrection_skill;
            bind.getContainer <- @() mage.getSkills();
            ::drillHooks["skills/actives/necro_permanent_resurrection_skill"](bind);
            if(!bind.onUse(mage,field)){foreach(w in ::drillWarnings)print("WARN "+w+"\n");throw "Training bind failed";}
            local bro=board.roster[1],items=bro.getItems();
            assert(!unit.isAlive() && bind.isUsedThisCombat() && !::NecroOrigin.hasRosterSpace());
            foreach(entry in plan) assert(::NecroOrigin.hasItem(items,entry.Item));
            assert(items.getAllItems().len()==plan.len() && plan.len()==(x==11?1:y==12?3:y==15?4:0));
            if(y==12) assert(bro.getSkills().hasSkill("traits.necro_one_with_the_sword") &&
                bro.getSkills().hasSkill("perk.shield_expert") && bro.getSkills().hasSkill("perk.mastery.sword"));
            if(x==15) assert(bro.getSkills().hasSkill("perk.mastery.crossbow"));
            if(x==11) assert(bro.getSkills().hasSkill("traits.necro_hardened_skin") &&
                bro.getSkills().hasSkill("racial.champion") && bro.getName()=="Nadir");
            local lines=board.logs.filter(@(i,t) t.find("Roster +")!=null);
            ::inspect("training / ritual "+x+","+y+" hotfix="+fix,lines.len()==1 && bro.isPlayerControlled() &&
                bro.getFlags().has("PlayerZombie") && !bro.getFlags().has("NecroTemporaryThrall"),
                "original items="+plan.len()+", AI removed, permanent roster member created");
            ::Tactical.State.onFinish();
        }
    }
    local board=::drillStart("plain"), field=::Tactical.getTileSquare(15,15);
    assert(::necro_raise_dead_skill.onUse(board.roster[0],field));
    local temp=field.getEntity();
    ::inspect("training / bare bones",!::NecroOrigin.hasRosterSpace() &&
        !::NecroOrigin.bindThrallPermanently(board.roster[0],temp) && !temp.isPlayerControlled() && temp.isAlive() &&
        !temp.getFlags().has("NecroSharedBrains") && board.roster.len()==1, "full roster veto, thrall remains in play");
    ::Tactical.State.onFinish();
}

{
    ::Const.Sound <- {Volume={Actor=1}};
    ::Sound <- {play=@(file,volume,pos) null};
    foreach(name in ["Full","Wounded"]){
        local board=::drillStart("soul"), target=board.find(name), user=board.roster[0];
        local rip=clone ::necro_soul_rip_skill;
        ::drillHooks["skills/actives/necro_soul_rip_skill"](rip);
        target.getSprite=@(s) {Color=null,Visible=false,Saturation=1.0,HasBrush=false,setBrush=@(v) null,
            varyColor=@(a,b,c) null,varySaturation=@(v) null};
        target.getPos <- @() 0;
        target.setMoraleState <- function(v){this.m.MoraleState=v;};
        assert(::NecroOrigin.canRipSoul(user,target));
        assert(rip.onUse(user,target.getTile()) && !::NecroOrigin.canRipSoul(user,board.find("Full")));
        local sk=target.getSkills();
        local ok=name=="Full"? target.getHitpoints()==4 && target.getFaction()==5 : target.getFaction()==2 &&
            !target.isPlayerControlled() && sk.hasSkill("perk.mastery.sword") && !sk.hasSkill("effects.bleeding") &&
            ::NecroOrigin.hasPerkConst(target,"LegendPoisonImmunity") && target.getActionPointsMax()==10;
        ::inspect("training / Soul Rip "+name,ok && user.getHitpoints()==16 && !::NecroOrigin.isHumanThrall(target) &&
            board.logs.len()>1,"caster HP="+user.getHitpoints()+", target AP="+target.getActionPointsMax()+", faction="+target.getFaction());
        ::Tactical.State.onFinish();
    }
    foreach(occupied in [false,true]){
        local board=::drillStart("spread"), unit=board.find("Weak"), tile=unit.getTile();
        assert(!::NecroOrigin.canRaiseTile(::Tactical.getTileSquare(11,15)));
        unit.killSilently(board.find("Carrier"));
        assert(::NecroOrigin.ContagionPending.len()==1);
        if(occupied) tile.IsEmpty=false;
        ::Tactical.State.turnsequencebar_onNextRound(2);
        local summons=::Tactical.Entities.getInstancesOfFaction(2);
        ::inspect("training / Contagion",summons.len()==(occupied?1:2) && tile.Properties.has("Corpse")==occupied &&
            ::NecroOrigin.ContagionPending.len()==0,"occupied="+occupied+", AI thralls="+summons.len());
        ::Tactical.State.onFinish();
    }
    local board=::drillStart("banner");
    foreach(n in ["Overlap","Five","Six","North","South"]){
        local effect=board.find(n).getSkills().getSkillByID("effects.necro_unnatural_cohesion");
        ::inspect("training / standard "+n,(n=="Overlap" || n=="Five")?effect!=null && effect.m.Rate==0.05:effect==null,
            "rate="+(effect==null?0:effect.m.Rate));
    }
    ::Tactical.State.onFinish();
    board=::drillStart("rescue");
    local shield=board.find("Shield"), swap=board.find("Rotation");
    local near=board.find("Intruder 1"), far=board.find("Intruder 2");
    assert(shield.getTile().getDistanceTo(near.getTile())==1 && swap.getTile().getDistanceTo(far.getTile())==2);
    assert(board.find("North").getTile().getDistanceTo(near.getTile())==1 && board.find("South").getTile().getDistanceTo(far.getTile())==1);
    local behavior=function(template){
        local b=clone template;b.m=clone template.m;
        b.getAgent <- @() {hasVisibleOpponent=@() true};
        b.getProperties <- @() {};
        b.onTurnStarted();
        return b;
    };
    local kb=behavior(::necro_ai_protect_ranged), rot=behavior(::necro_ai_rescue_rotation);
    ::inspect("training / Knock Back",kb.onEvaluate(shield)>0 && kb.m.TargetTile==near.getTile(),
        "AI selects threat adjacent to north crossbow");
    near.getCurrentProperties().IsImmuneToKnockBackAndGrab=true;
    ::inspect("training / immune to knockback",kb.onEvaluate(shield)==0,"AI skips an immovable target");
    ::inspect("training / Rotation",rot.onEvaluate(swap)>0 && rot.m.TargetTile==board.find("South").getTile(),
        "AI selects pinned south crossbow");
    board.find("South").getCurrentProperties().IsRooted=true;
    ::inspect("training / rooted archer",rot.onEvaluate(swap)==0,"AI skips an invalid rescue");
    ::inspect("training / guards",shield.getItems().getItemAtSlot(1)!=null && !shield.getSkills().hasSkill("actives.rotation") &&
        swap.getSkills().hasSkill("actives.rotation") && swap.getItems().getItemAtSlot(1)==null,"shield adjacent, Rotation one safe tile behind");
    ::Tactical.State.onFinish();
    ::drillPatch={Version=5};
    board=::drillStart("flail");
    local chain=board.find("Chain").getSkills().getSkillByID("actives.thresh");
    local flail=board.find("Flail").getSkills().getSkillByID("actives.thresh");
    local immune=board.units.filter(@(i,v) v.getName()=="Immune");
    ::inspect("training / Thresh",chain.m.IsChain && !flail.m.IsChain && chain.m.StunChance==100 && flail.m.StunChance==100 &&
        immune[0].getCurrentProperties().IsImmuneToStun && immune[1].getCurrentProperties().IsImmuneToDaze &&
        board.find("Berserker").getItems().getAllItems().len()==4,"two rings and original hotfix equipment callback");
    ::Tactical.State.onFinish();
}

{
    local board=::drillStart("range"), actor=board.find("Regular");
    local effect=actor.getSkills().getSkillByID("effects.necro_training_observer"), skill=::mockSkill("Shoot Bolt");
    local count=board.logs.len();
    assert(effect.m.IsHidden && !effect.m.IsSerialized && !effect.m.IsActive);
    foreach(mode in ["veto","free","miss"]){
        local free=mode=="free";
        effect.onBeforeAnySkillExecuted(skill,null,null,free);
        if(mode=="miss") actor.setActionPoints(actor.getActionPoints()-3);
        effect.onAnySkillExecuted(skill,null,null,free);
    }
    ::inspect("training / action report",board.logs.len()==count+1 && board.logs.top()=="Regular - Shoot Bolt (3 AP)"
        && actor.getActionPoints()==6,"one paid miss logged, free and vetoed actions ignored");
    ::Tactical.State.onFinish();
}
/* insert probes */
foreach(w in ::drillWarnings) print("WARN "+w+"\n");
::inspect("training / clean generation",::drillWarnings.len()==0,"warnings="+::drillWarnings.len());
