// Run from a temporary copy of the package. Only the engine's registration
// calls are stubbed. The actual preload, loader and every script are evaluated.
::logInfo <- @(msg) null;
::logWarning <- function(msg){throw msg;};
::Math <- {min=@(a,b) a<b?a:b,max=@(a,b) a>b?a:b};
::registry <- {};
::hooks <- {};
::queue <- [];
::loaded <- {};
::mods_registerMod <- function(id,ver,title){
    assert(!(id in ::registry));
    ::registry[id] <- ver;
};
::mods_queue <- function(id,after,fn){::queue.push(fn);};
::mods_hookExactClass <- function(path,fn){
    if(!(path in ::hooks)) ::hooks[path] <- [];
    ::hooks[path].push(fn);
};
::include <- function(file){
    assert(!(file in ::loaded));
    ::loaded[file] <- true;
    ::dofile(file);
};
::IO <- {enumerateFiles=function(folder){
    assert(folder=="mod_necromancy_origin/hooks");
    return ["mod_necromancy_origin/hooks/necro_hooks.nut"];
}};
::inherit <- function(path,child){child.parentPath <- path;return child;};
::Const <- {
    Strings={PerkName={},PerkDescription={}},
    AI={Behavior={ID={COUNT=0},Name=[],Order={},Score={}}},
    Perks={PerkDefObjects=[],addPerkDefObjects=function(defs){
        foreach(i,d in defs){
            assert(d.Const in ::Legends.Perk && ::Legends.Perk[d.Const]==null);
            ::Legends.Perk[d.Const]=i;
            this.PerkDefObjects.push(d);
        }
    }}
};
::Legends <- {Perk={},Active={},Actives={defs=[],addActiveDefObjects=function(objects){
    foreach(i,d in objects){
        assert(d.Const in ::Legends.Active && ::Legends.Active[d.Const]==null);
        ::Legends.Active[d.Const]=i;
        this.defs.push(d);
    }
}}};
::include("scripts/!mods_preload/necromancy_origin.nut");
assert(::queue.len()==1 && ::registry.mod_necromancy_origin=="3.3.51");
::queue[0]();
::queue[0](); // the guard should prevent a second registration
assert(::NecroOrigin.IsRegistered && ::Const.AI.Behavior.ID.COUNT==4);
assert(::Legends.Actives.defs.len()==4 && ::Const.Perks.PerkDefObjects.len()==9);
assert(::hooks.len()>0);
foreach(path in /*@scripts*/) ::include(path);
foreach(defs in [::Const.Perks.PerkDefObjects,::Legends.Actives.defs])
    foreach(d in defs) assert((d.Script+".nut") in ::loaded);
assert(::necro_barbarian_rotation_skill.parentPath=="scripts/skills/actives/barbarian_fury_skill");
assert("moveGear" in ::NecroOrigin && "canRaiseTile" in ::NecroOrigin);

local tree=[], bg={m={CustomPerkTree=[],PerkTreeMap={}},getPerkTree=@() tree};
local rows=[1,2,3,3,4,5,6,6,4];
foreach(index,def in ::Const.Perks.PerkDefObjects){
    local row=::NecroOrigin.OriginPerkRows[def.ID];
    assert(row==rows[index]);
    assert(::NecroOrigin.pinScenarioPerk(bg,index,row));
    assert(!::NecroOrigin.pinScenarioPerk(bg,index,row));
    assert(bg.m.CustomPerkTree[row].find(index)!=null && bg.m.PerkTreeMap[def.ID].Row==row);
    assert(!bg.m.PerkTreeMap[def.ID].IsRefundable);
}
assert(tree.len()==7 && bg.m.PerkTreeMap.len()==9);
::include("hotfix/scripts/!mods_preload/mod_legends_berserker_fix.nut");
assert(::queue.len()==2 && ::registry.mod_legends_berserker_fix==5);
::queue[1]();
assert(::hooks["items/item_container"].len()==2 && ::hooks["entity/tactical/actor"].len()==2);
::include("training/scripts/!mods_preload/necro_training.nut");
assert(::queue.len()==3 && ::registry.mod_necromancy_training==2);
::queue[2]();
::include("training/scripts/scenarios/tactical/necro_training_scenario.nut");
::include("training/scripts/skills/effects/necro_training_observer.nut");
assert(::necro_training_scenario.parentPath=="scripts/scenarios/tactical/scenario_template");
assert(::hooks["states/main_menu_state"].len()==1 && ::hooks["states/tactical_state"].len()==2);
// Optional local references supply both real Legends.grant methods.
/*@grants*/
if ("Perks" in ::Legends) {
    ::MSU <- {isKindOf=@(o,k) o.ClassName==k};
    ::Legends.Actives.ActiveDefObjects <- ::Legends.Actives.defs;
    ::Legends.Perks.onCreate <- function(s,i){s.m.ID <- ::Legends.Perks.getID(i);};
    ::new <- function(path){
        local s=clone getroottable()[split(path,"/").top()];
        s.m=clone s.m;
        s.ClassName <- "skill";
        s.getContainer <- function(){return this.m.Container;};
        if(path.find("/perks/")!=null) s.create();
        else foreach(def in ::Legends.Actives.defs) if(path==def.Script) s.m.ID <- def.ID;
        return s;
    };
    local scene=clone ::necro_training_scenario;
    local known={};
    local skills={update=@() null,hasSkill=@(id) id in known,getSkillByID=@(id) known[id],
        hasActive=@(idx) ::Legends.Actives.getID(idx) in known,add=function(s){
            s.m.Container <- this;
            known[s.m.ID] <- s;
            if("onAdded" in s) s.onAdded();
        }};
    local mage={ClassName="actor",getSkills=@() skills,getFlags=@() {set=@(k,v) null}};
    scene.player=@(tile,name) mage;
    scene.equip=@(a,path) null;
    scene.master(null,["NecroSharingTheBrains"]);
    assert("actives.necro_raise_dead" in known && "perk.necro_sharing_the_brains" in known && known.len()==3);
    known={};
    scene.master(null,["NecroPermanentResurrection","NecroSoulRip"]);
    assert("actives.necro_raise_dead" in known && "actives.necro_permanent_resurrection" in known &&
        "actives.necro_soul_rip" in known && known.len()==6);
    print("Legends grants OK: Raise Dead, Permanent Resurrection, Soul Rip via perk.onAdded.\n");
}
print("SMOKE OK: "+::loaded.len()+" scripts loaded, 9 perks in their assigned rows, 4 actives, 4 AI behaviors, "+::hooks.len()+" hook targets.\n");
