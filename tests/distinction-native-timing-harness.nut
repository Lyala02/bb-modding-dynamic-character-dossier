// Execute installed native actor recovery and native property-clone builders.
// Disposable actor/tile facades provide the host; no game process is started.
local root=vargv[0],checks=0,hooks={},adjacent=[];
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::Math <- {min=function(a,b){return a<b?a:b;},max=function(a,b){return a>b?a:b;},floor=floor,ceil=ceil,
    minf=function(a,b){return a<b?a:b;},maxf=function(a,b){return a>b?a:b;},round=function(v){return floor(v+0.5);}};
::Const <- {};
::createColor <- function(v){return v;};::createVec <- function(a,b){return {X=a,Y=b};};::isSteamBuild <- function(){return true;};
::World <- {getTime=function(){return {SecondsPerDay=86400};}};
foreach(file in ["scripts/config/global","scripts/config/factions","scripts/config/character","scripts/skills/skill",
    "scripts/tools/weak_table_ref","scripts/skills/skill_container"])
    dofile("C:/path/to/reference/dossier/vanilla/"+file+".nut");
::Const.Tactical <- {MovementType={Default=0}};
::inherit <- function(path,value){return value;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/actor.nut");
::DynamicCharacterDossier <- {Loading=false,Mod={},Characters={unwrap=function(value){return value;}},
    MH={hook=function(path,callback){
        local q={create=null,show=null,onUpdate=null,startCombat=null,startScriptedCombat=null,onCombatFinished=null,onDeserialize=null,initMap=null,onHired=null,setScreen=null,
            onTurnStart=null,checkMorale=null,buildPropertiesForUse=null,buildPropertiesForDefense=null,buildPropertiesForBeingHit=null};
        hooks[path] <- q;callback(q);
    }}};
local D=::DynamicCharacterDossier;
foreach(file in ["core/store","core/milestones","core/distinctions","integration/distinctions"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
::inherit=function(path,value){
    local result=clone ::skill;result.m=clone ::skill.m;
    foreach(key,v in value)if(key!="m")result[key] <- v;
    foreach(key,v in value.m)result.m[key] <- v;
    return result;
};
dofile(root+"/mod/scripts/skills/effects/dcd_distinction_effect.nut");
local actor=clone ::actor;actor.m=clone ::actor.m;actor.setdelegate(getroottable());
actor.m.BaseProperties=::Const.CharacterProperties.getClone();
actor.m.BaseProperties.Hitpoints=60;actor.m.BaseProperties.Stamina=100;actor.m.BaseProperties.MeleeDefense=10;
actor.m.BaseProperties.Bravery=50;actor.m.CurrentProperties=actor.m.BaseProperties.getClone();
actor.m.Hitpoints=30;actor.m.Fatigue=40;actor.m.ActionPoints=0;actor.m.MoraleState=::Const.MoraleState.Steady;
actor.m.IsAlive <- true;actor.m.IsDirty <- false;
actor.isAlive <- function(){return true;};actor.getID <- function(){return 7;};actor.isPlacedOnMap <- function(){return true;};
actor.isPlayerControlled <- function(){return true;};actor.getFaction <- function(){return ::Const.Faction.Player;};
actor.getAlliedFactions <- function(){return [];};actor.logDebug <- function(v){};actor.showArrow <- function(v){};
actor.onSkillsUpdated <- function(){};actor.updateOverlay <- function(){};actor.updateVisibility <- function(tile,vision,faction){};
actor.onUpdateInjuryLayer <- function(){};
actor.setDirty <- function(value){this.m.IsDirty=value;};
actor.getLifetimeStats <- function(){return {Kills=0};};actor.isAlliedWith <- function(other){return other.Allied;};
actor.Tile <- {hasNextTile=function(i){return i<adjacent.len();},getNextTile=function(i){return {IsOccupiedByActor=true,getEntity=function(){return adjacent[i];}};},
    getZoneOfControlCountOtherThan=function(factions){return 0;}};
actor.getTile <- function(){return this.Tile;};
local container=clone ::skill_container;container.m=clone ::skill_container.m;container.m.Actor=actor;
container.m.Skills=[];container.m.SkillsToAdd=[];container.setdelegate(getroottable());
actor.m.Skills=container;
local effect=clone ::dcd_distinction_effect;effect.m=clone ::dcd_distinction_effect.m;effect.setdelegate(getroottable());
effect.m.Container=container;effect.create();effect.onAdded();container.m.Skills.push(effect);
local updates=0,nativeUpdate=::skill_container.update;
container.update <- function(){updates++;return nativeUpdate.call(this);};
function selected(id){local d=::DynamicCharacterDossier.Store.newData(1,1,1,0,0,false);d.Milestones[id] <- 1;
    ::DynamicCharacterDossier.Distinctions.ensure(d).ActiveID=id;return ::DynamicCharacterDossier.Distinctions.snapshot(d);}
function brother(){return {Allied=true,isAlive=function(){return true;},getType=function(){return ::Const.EntityType.Player;},isPlayerControlled=function(){return true;}};}
local actorHook=hooks["scripts/entity/tactical/actor"],skillHook=hooks["scripts/skills/skill_container"],R=D.DistinctionRuntime;
local turn=actorHook.onTurnStart(::actor.onTurnStart);
effect.configure(selected("company_relic"));adjacent=[brother(),brother()];container.update();
check(actor.getCurrentProperties().FatigueRecoveryRate==19,"published company-relic recovery initially sees two brothers");
adjacent=[];actor.m.Fatigue=40;turn.call(actor);
check(actor.m.Fatigue==25,"actual native recovery consumes fresh absent formation before its later skills turn-start update");
check(actor.m.Hitpoints==30,"condition refresh does not turn recovery or property publication into healing");
adjacent=[brother(),brother()];actor.m.Fatigue=40;turn.call(actor);
check(actor.m.Fatigue==21,"actual native recovery sees newly entered formation without another actor updating this one");
actor.m.BaseProperties.FatigueRecoveryRateMult=1.5;container.update();actor.m.Fatigue=40;turn.call(actor);
check(actor.m.Fatigue==12,"fresh formation recovery preserves native recovery multiplier and final native integer rounding");
actor.m.BaseProperties.FatigueRecoveryRateMult=1.0;
effect.configure(selected("arena_legend"));adjacent=[];container.update();
check(actor.getCurrentProperties().MeleeDefense==20,"published arena properties initially see isolation");
local target={Allied=false,m={IsMiniboss=false},getType=function(){return ::Const.EntityType.OrcYoung;}};
local attack={resetBeforeUse=function(){},isAttack=function(){return true;}};
local defense=skillHook.buildPropertiesForDefense(::skill_container.buildPropertiesForDefense);
local use=skillHook.buildPropertiesForUse(::skill_container.buildPropertiesForUse);
local hit=skillHook.buildPropertiesForBeingHit(::skill_container.buildPropertiesForBeingHit);
adjacent=[brother()];local p=defense.call(container,target,attack);
check(p.MeleeDefense==10 && actor.getCurrentProperties().MeleeDefense==10,"actual native defense clone loses stale arena isolation when a brother enters");
local stable=updates;p=defense.call(container,target,attack);p=use.call(container,attack,target);p=hit.call(container,target,attack,{});
check(updates==stable,"unchanged native attack/defense/damage builders reuse our context cache instead of updating all skills repeatedly");
adjacent=[];p=use.call(container,attack,target);
check(p.MeleeDefense==20 && p.Initiative==actor.m.BaseProperties.Initiative+20,"actual native use clone sees new isolation before cloning current properties");
adjacent=[brother()];p=hit.call(container,target,attack,{});
check(p.MeleeDefense==10,"actual native damage clone refreshes after another brother changes adjacency");
effect.configure(selected("the_unbroken_line"));adjacent=[];container.update();adjacent=[brother(),brother()];
local morale=actorHook.checkMorale(function(change,difficulty,type,icon,noNewLine){
    check(change==-1 && difficulty==9 && type==7 && icon=="test" && noNewLine,"morale wrapper forwards every native argument");
    return this.getCurrentProperties().Bravery;
});
check(morale.call(actor,-1,9,7,"test",true)==55,"native morale boundary sees fresh formation Resolve before it reads current properties");
container.m.IsUpdating=true;adjacent=[];stable=updates;
check(!R.refreshConditions(actor) && updates==stable,"native update recursion guard forbids reentering a current skills update");container.m.IsUpdating=false;
actor.m.DCDConditionRefreshing <- true;
check(!R.refreshConditions(actor) && updates==stable,"actor condition refresh guards callbacks after native clears its update flag");actor.m.DCDConditionRefreshing=false;
local disabled=selected("the_unbroken_line");disabled.Enabled=false;effect.configure(disabled);container.update();adjacent=[brother(),brother()];stable=updates;
check(!R.refreshConditions(actor) && updates==stable,"disabled owned effect cannot trigger new condition work");
effect.configure(selected("the_unbroken_line"));container.update();D.Loading=true;adjacent=[];stable=updates;
check(!R.refreshConditions(actor) && updates==stable,"loading excludes condition refresh work");D.Loading=false;
// A candidate table from an interrupted update is not the actor's published
// properties, even if its observed context matches the next native boundary.
effect.m.ConditionProperties=actor.getCurrentProperties().getClone();stable=updates;
check(R.refreshConditions(actor) && updates==stable+1 && effect.m.ConditionProperties==actor.getCurrentProperties(),
    "unpublished or replaced property tables invalidate the context cache and retry native publication");
local normalEffectAfterUpdate=effect.onAfterUpdate,failUpdate=true;
effect.onAfterUpdate=function(properties){normalEffectAfterUpdate.call(this,properties);if(failUpdate){failUpdate=false;throw "expected native property update error";}};
adjacent=[brother(),brother()];local error=null;seterrorhandler(function(value){});
try{R.refreshConditions(actor);}catch(e){error=e;}
check(error=="expected native property update error" && !container.m.IsUpdating && !actor.m.DCDConditionRefreshing,
    "failed actual native property update restores its iteration flag and the DCD reentry guard");
check(effect.m.ConditionProperties!=actor.getCurrentProperties(),"failed native candidate remains unpublished despite recording fresh context");
check(R.refreshConditions(actor) && actor.getCurrentProperties().Bravery==55 && effect.m.ConditionProperties==actor.getCurrentProperties(),
    "a failed actual native conditional update remains retryable at the next boundary");
effect.configure(selected("blooded"));container.update();adjacent=[];stable=updates;
check(!effect.m.HasConditionalGeneral && !R.refreshConditions(actor) && updates==stable,
    "universal-only earned passives and selected benefits skip adjacency scans and extra native updates");
effect.configure(selected("orcslayer"));container.update();adjacent=[brother(),brother()];stable=updates;
check(!effect.m.HasConditionalGeneral && !R.refreshConditions(actor) && updates==stable,
    "target-only hostile bonuses retain native per-target callbacks without general condition refresh work");
effect.configure(selected("the_unbroken_line"));container.update();stable=updates;container.m.IsUpdating=true;
local configured=false;try{R.configure(actor,selected("arena_legend"));configured=true;}catch(e){}
check(!configured && container.m.IsUpdating && effect.m.Snapshot.ActiveID=="the_unbroken_line" && updates==stable,
    "configuration refuses an existing legitimate foreign update without changing its flag or selected effect");
container.m.IsUpdating=false;
::new <- function(path) {
    check(path=="scripts/skills/effects/dcd_distinction_effect","native add creates only the owned effect");
    local result=clone ::dcd_distinction_effect;result.m=clone ::dcd_distinction_effect.m;result.setdelegate(getroottable());result.create();return result;
};
local foreign=clone ::skill;foreign.m=clone ::skill.m;foreign.setdelegate(getroottable());foreign.m.ID="effects.native_failure_fixture";
local foreignFails=true;foreign.onAfterUpdate=function(properties){if(foreignFails){foreignFails=false;throw "expected native inserted effect update error";}};
container.m.Skills=[foreign];error=null;
try{R.configure(actor,selected("arena_legend"));}catch(e){error=e;}
local inserted=container.getSkillByID(R.SkillID);
check(error=="expected native inserted effect update error" && inserted!=null && !container.m.IsUpdating,
    "actual native add failing after owned insertion restores the native update flag without removing foreign skills");
check(inserted.m.Snapshot==null && actor.m.DCDDistinctionConfigured==null,"failed actual native insertion cannot publish or reuse a configured cache");
adjacent=[];R.configure(actor,selected("arena_legend"));
check(inserted.m.Snapshot.ActiveID=="arena_legend" && actor.getCurrentProperties().MeleeDefense==20 && !container.m.IsUpdating,
    "next boundary configures a partially inserted actual native effect and genuinely publishes fresh attributes");
local threshold=D.Store.newData(1,1,1,0,0,false);threshold.Milestones.battle_hardened_100 <- 1;threshold.Milestones.winters_bane <- 1;
D.Distinctions.ensure(threshold).ActiveID="winters_bane";
actor.m.CurrentProperties=actor.m.BaseProperties.getClone();actor.m.Fatigue=50;stable=updates;
R.configure(actor,D.Distinctions.snapshot(threshold));
check(actor.getFatigueMax()==107 && actor.getCurrentProperties().Initiative==actor.m.BaseProperties.Initiative
    && !inserted.m.ConditionContext.HighFatigue && inserted.m.ConditionProperties==actor.getCurrentProperties(),
    "initial configuration uses the newly published maximum fatigue for Winter's Bane rather than the prior half-fatigue threshold");
check(updates==stable+2,"configuration performs one bounded native convergence refresh only when publication changed its condition context");
stable=updates;R.configure(actor,D.Distinctions.snapshot(threshold));
check(updates==stable,"an unchanged converged configuration remains a native cache hit");
// Native Dodge reads the actor's previously published Initiative in its
// onAfterUpdate. Exercise actual defense clones before any unrelated update.
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/effects/dodge_effect.nut");
local dodge=clone ::dodge_effect;dodge.m=clone ::dodge_effect.m;dodge.setdelegate(getroottable());dodge.m.Container=container;dodge.create();
actor.m.BaseProperties.Initiative=100;actor.m.BaseProperties.Stamina=100;actor.m.BaseProperties.MeleeDefense=10;actor.m.Fatigue=20;
container.m.Skills=[dodge,inserted];inserted.configure(selected("arena_legend"));adjacent=[brother()];container.update();container.update();
check(actor.getCurrentProperties().MeleeDefense==22,"actual native Dodge contributes twelve defense before tactical isolation");
adjacent=[];stable=updates;p=defense.call(container,target,attack);
check(p.MeleeDefense==35 && actor.getInitiative()==100,"new isolation publishes medal and native Dodge defense in the first actual defense clone");
check(updates==stable+2,"one Initiative change needs exactly one bounded Dodge convergence pass");
stable=updates;p=defense.call(container,target,attack);p=use.call(container,attack,target);p=hit.call(container,target,attack,{});
check(updates==stable && p.MeleeDefense==35,"settled Dodge properties remain cached across repeated native consumers");
adjacent=[brother()];stable=updates;p=defense.call(container,target,attack);
check(p.MeleeDefense==22 && updates==stable+2,"leaving isolation removes stale excess Dodge defense before native hit chance reads it");
inserted.configure(selected("winters_bane"));actor.m.Fatigue=20;container.update();container.update();actor.m.Fatigue=60;
p=defense.call(container,target,attack);
check(p.MeleeDefense==17,"entering high Fatigue applies Winter's Initiative to native Dodge immediately");
actor.m.Fatigue=20;p=defense.call(container,target,attack);
check(p.MeleeDefense==22,"leaving high Fatigue removes the old Winter-derived Dodge defense immediately");
// Maximum Fatigue first changes the condition, then the native Dodge read
// catches up with the final Initiative. This is a fixed three-pass bound.
actor.m.CurrentProperties=actor.m.BaseProperties.getClone();actor.m.Fatigue=50;actor.m.DCDDistinctionConfigured=null;stable=updates;
R.configure(actor,D.Distinctions.snapshot(threshold));
check(updates==stable+3 && actor.getCurrentProperties().MeleeDefense==17 && !inserted.m.ConditionContext.HighFatigue,
    "initial maximum-Fatigue threshold and actual native Dodge settle within three total passes");
stable=updates;R.configure(actor,D.Distinctions.snapshot(threshold));
check(updates==stable,"a converged maximum-Fatigue/Dodge configuration performs no further updates");
D.Loading=true;adjacent=[];stable=updates;
check(!R.refreshConditions(actor) && updates==stable,"loading still blocks all Dodge convergence work");D.Loading=false;
container.m.IsUpdating=true;stable=updates;
check(!R.updateSkills(container) && container.m.IsUpdating && updates==stable,"Dodge convergence cannot reenter a legitimate native update");container.m.IsUpdating=false;
// A failure in the added convergence pass retains the existing retry guards.
inserted.configure(selected("arena_legend"));actor.m.Fatigue=20;adjacent=[brother()];container.update();container.update();
local dodgeAfter=dodge.onAfterUpdate,passes=0;
dodge.onAfterUpdate=function(properties){dodgeAfter.call(this,properties);passes++;if(passes==2)throw "expected Dodge convergence error";};
adjacent=[];error=null;try{R.refreshConditions(actor);}catch(e){error=e;}
check(error=="expected Dodge convergence error" && !container.m.IsUpdating && !actor.m.DCDConditionRefreshing,
    "a failing added Dodge pass restores native and owned reentry guards");
dodge.onAfterUpdate=dodgeAfter;
check(R.refreshConditions(actor) && actor.getCurrentProperties().MeleeDefense==35,"failed Dodge publication remains retryable and settles exact native defense");
// Foreign callbacks may synchronously load a different campaign. Never add a
// convergence update after that transition or restore a replaced skills table.
local priorWorld=::World,originalAfter=inserted.onAfterUpdate;D.CampaignEpoch <- 1;
inserted.onAfterUpdate=function(properties){originalAfter.call(this,properties);D.CampaignEpoch++;};
adjacent=[brother()];stable=updates;error=null;
try{R.refreshConditions(actor);}catch(e){error=e;}
check(error=="Distinction properties changed campaigns during update" && updates==stable+1 && !container.m.IsUpdating && !actor.m.DCDConditionRefreshing,
    "epoch change after native publication prevents every added Dodge pass");
inserted.onAfterUpdate=originalAfter;
actor.m.CurrentProperties=actor.m.BaseProperties.getClone();actor.m.Fatigue=50;actor.m.DCDDistinctionConfigured=null;passes=0;
dodge.onAfterUpdate=function(properties){dodgeAfter.call(this,properties);passes++;if(passes==3)D.CampaignEpoch++;};
stable=updates;error=null;try{R.configure(actor,D.Distinctions.snapshot(threshold));}catch(e){error=e;}
check(error=="Distinction properties changed campaigns during update" && updates==stable+3 && actor.m.DCDDistinctionConfigured==null,
    "epoch change during the final bounded settling pass cannot publish a configured snapshot cache");
check(!container.m.IsUpdating,"final-pass campaign refusal restores only the owned native update guard");dodge.onAfterUpdate=dodgeAfter;
R.configure(actor,D.Distinctions.snapshot(threshold));
check(actor.m.DCDDistinctionConfigured!=null && actor.getCurrentProperties().MeleeDefense==17,
    "a fresh settlement retries the refused final-pass configuration without another gameplay award");
// Declared synchronous getter reentry exercises ownership guards; it does not
// claim that ordinary Initiative reads naturally load campaigns.
local nativeInitiative=actor.getInitiative,switched=false;
actor.getInitiative=function(){if(!switched){switched=true;D.CampaignEpoch++;}
    return nativeInitiative.call(this);};
stable=updates;error=null;try{R.updateSkills(container);}catch(e){error=e;}
check(error=="Distinction properties changed campaigns during update" && updates==stable && !container.m.IsUpdating,
    "declared initial native getter epoch reentry is refused before the first native update");
actor.getInitiative=nativeInitiative;
local nativeGetActor=container.getActor;switched=false;
container.getActor=function(){if(!switched){switched=true;D.CampaignEpoch++;}
    return nativeGetActor.call(this);};
stable=updates;error=null;try{R.updateSkills(container);}catch(e){error=e;}
check(error=="Distinction properties changed campaigns during update" && updates==stable,
    "declared initial native container getter epoch reentry retains the pre-getter campaign owner");
container.getActor=nativeGetActor;
check(R.updateSkills(container) && !container.m.IsUpdating,"a fresh owner can retry after a refused getter reentry");

// Real production public story reward facade and actual native Dodge/container.
seterrorhandler(function(error){});
::logInfo <- function(v){};::logWarning <- function(v){};
::isKindOf <- function(value,kind){return typeof value=="table" && "getID" in value;};
D.Personalization <- {ready=function(){return true;},advanceEpoch=function(){D.CampaignEpoch++;}};
D.Characters.active <- function(value){return D.Characters.unwrap(value)==actor;};
D.Characters.alive <- function(value){return value!=null && value.isAlive();};
D.Characters.callable <- function(value,key){try{return typeof value[key]=="function";}catch(e){return false;}};
D.Characters.get <- function(value){return value.m.DCDData;};
D.Characters.day <- function(){return 20;};D.Characters.savedUID <- function(f){return f.getAsInt("DCD.UID");};
D.Characters.unwrap=function(value){return typeof value=="instance" ? value.get():value;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
local actorFlags=clone ::tag_collection;actorFlags.m={};actorFlags.set("DCD.UID",9);
actor.getFlags <- function(){return actorFlags;};actor.getItems <- function(){return {getItemAtSlot=function(slot){return null;}};};
local worldFlags=clone ::tag_collection;worldFlags.m={};
::World={Flags=worldFlags,State={getCombatStartTime=function(){return 0;}},getPlayerRoster=function(){return {getAll=function(){return [actor];}};}};
::Tactical <- {isActive=function(){return false;}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
D.MH.hook=function(path,callback){callback({onUpdate=null,onCombatFinished=null,convertEntityToUIData=null,isPerkUnlockable=null,unlockPerk=null});};
foreach(name in ["extensions","narrative","apocryphal","story_rewards"])dofile(root+"/mod/dynamic_character_dossier/core/"+name+".nut");
::Dossier <- {};
foreach(name in ["extensions","narrative","story_rewards"])dofile(root+"/mod/dynamic_character_dossier/integration/"+name+".nut");
local S=D.StoryRewards,owner="reward_probe",api=D.ExtensionRuntime.facade(owner),reward=owner+":initiative";
api.registerStoryReward(reward,{Name="Initiative",Description="Declared supported reward fixture",Icon="",IconDisabled="",Mode="passive",SkillID="",Script="",
    Effects=[{Stat="Initiative",Value=20,Condition="always",Multiply=false}]});
actor.m.DCDData <- D.Store.newData(9,20,1,0,0,false);
actor.m.BaseProperties.Initiative=100;actor.m.BaseProperties.MeleeDefense=10;actor.m.Fatigue=20;
container.m.Skills=[dodge,inserted];container.m.SkillsToAdd=[];inserted.configure({Enabled=true,ActiveID=null,MedalIDs=[]});
container.update();container.update();
dofile(root+"/mod/scripts/skills/effects/dcd_story_rewards_effect.nut");
::new=function(path){if(path!="scripts/skills/effects/dcd_story_rewards_effect")throw "Unexpected creation "+path;
    local result=clone ::dcd_story_rewards_effect;result.m=clone ::dcd_story_rewards_effect.m;result.setdelegate(getroottable());result.create();return result;};
container.buildPropertiesForDefense <- defense;
local component=owner+":component";
api.registerStoryReward(component,{Name="Component",Description="Controlled native component",Icon="",IconDisabled="",Mode="skill",SkillID="skill.reward_component",Script="scripts/skills/actives/reward_component",Effects=[]});
D.ExtensionRuntime.tick();local handle=api.capture(actor);
local outcome={Event=owner+":event",Choice=owner+":choice",Instance=owner+":once",Title="Proof",Text="Accepted fixture",Participants=[],Item=""};
check(handle!=null && api.recordOutcome(handle,outcome),"actual public reward proof admitted");
check(api.grantStoryReward(handle,reward,D.Narrative.key(outcome)),"actual public Initiative reward granted");
S.synchronize(actor);
local read=function(label){local p=container.buildPropertiesForDefense(null,null),expected=10+floor(actor.getInitiative()*0.15);
    check(p.MeleeDefense==expected,"actual native Dodge consumes final story reward Initiative: "+label);};
read("first attachment");
check(api.setStoryRewardEnabled(handle,reward,false),"public reward disabled");read("disabled");
check(api.setStoryRewardEnabled(handle,reward,true),"public reward enabled");read("enabled");
local settledUpdates=updates;S.synchronize(actor);S.synchronize(actor);
check(updates==settledUpdates,"settled public passive synchronization neither stacks nor updates unchanged native skills");
container.m.IsUpdating=true;
check(!api.setStoryRewardEnabled(handle,reward,false) && api.getStoryRewards(handle)[reward].Enabled,"enabled status remains unchanged during legitimate native iteration");
check(container.m.IsUpdating,"story reward admission does not clear another native iteration");container.m.IsUpdating=false;
// An interrupted native property publication is retried once at the next
// synchronization, rather than replaying the earned reward or insertion.
local failNext=true,baseAfter=dodge.onAfterUpdate;
dodge.onAfterUpdate=function(properties){baseAfter.call(this,properties);if(failNext){failNext=false;throw "declared reward property interruption";}};
error=null;try{api.setStoryRewardEnabled(handle,reward,false);}catch(e){error=e;}
check(error=="declared reward property interruption" && !container.m.IsUpdating && container.m.DCDStoryRefreshPending,"interrupted story refresh preserves native exception, restores iteration flag and records process-only retry");
dodge.onAfterUpdate=baseAfter;S.synchronize(actor);read("retried disabled publication");
check(!container.m.DCDStoryRefreshPending && api.getOutcomes(handle).len()==1,"settling after interruption neither invents a learning outcome nor retains retry work");
// Real native add pushes before onAdded. Only the exact newly created skill
// may be owned after that callback fails; pre-existing skills remain foreign.
local added=0,created=0,failAdded=true,passiveNew=::new;
::new=function(path){if(path!="scripts/skills/actives/reward_component")return passiveNew(path);created++;
    local result=clone ::skill;result.m=clone ::skill.m;result.setdelegate(getroottable());result.m.ID="skill.reward_component";
    result.onAdded=function(){added++;if(failAdded)throw "declared component onAdded interruption";};return result;};
check(api.grantStoryReward(handle,component,D.Narrative.key(outcome)),"public proof earns the native component");
error=null;try{S.synchronize(actor);}catch(e){error=e;}
check(error=="declared component onAdded interruption" && container.getSkillByID("skill.reward_component")!=null && api.getStoryRewards(handle)[component].Attached,"interrupted actual native insertion retains exact owned skill receipt");
check(!container.m.IsUpdating && created==1 && added==1,"partial native attachment neither leaks iteration flag nor replays constructor/callback");
failAdded=false;S.synchronize(actor);S.synchronize(actor);
check(created==1 && added==1 && api.getStoryRewards(handle)[component].Attached,"settled partial attachment never repeats the native insertion");
check(api.setStoryRewardEnabled(handle,component,false) && container.getSkillByID("skill.reward_component")==null && !api.getStoryRewards(handle)[component].Attached,"disabled partial attachment removes the skill it really owns");
check(api.setStoryRewardEnabled(handle,component,true) && created==2 && added==2,"reenabling creates exactly one new owned component after removal");
// removeByID removes before update; retain that completed removal receipt if a
// later property hook fails, then settle without another onRemoved callback.
local removed=0,owned=D.Characters.unwrap(container.getSkillByID("skill.reward_component"));owned.onRemoved=function(){removed++;};
failNext=true;dodge.onAfterUpdate=function(properties){baseAfter.call(this,properties);if(failNext){failNext=false;throw "declared removal update interruption";}};
error=null;try{api.setStoryRewardEnabled(handle,component,false);}catch(e){error=e;}
check(error=="declared removal update interruption" && !container.m.IsUpdating && removed==1 && container.getSkillByID("skill.reward_component")==null && !api.getStoryRewards(handle)[component].Attached,"actual native post-removal failure retains completed receipt and restores iteration guard");
dodge.onAfterUpdate=baseAfter;S.synchronize(actor);check(removed==1 && !container.m.DCDStoryRefreshPending,"post-removal retry settles without repeating removal");

// Declared synchronous lookup reentry, not a claim of ordinary getter loads.
check(api.setStoryRewardEnabled(handle,component,true),"new component before controlled stale-lookup case");
check(api.setStoryRewardEnabled(handle,component,false),"clear owned component before stale-lookup case");
local oldData=actor.m.DCDData,oldGet=container.getSkillByID,switchedLookup=false;
container.getSkillByID=function(id){local result=oldGet.call(this,id);if(id=="skill.reward_component" && result!=null && !switchedLookup){switchedLookup=true;D.CampaignEpoch++;actor.m.DCDData=D.Store.copy(actor.m.DCDData);}
    return result;};
api.setStoryRewardEnabled(handle,component,true);
check(switchedLookup && !oldData.StoryRewards.Rewards[component].Attached && !actor.m.DCDData.StoryRewards.Rewards[component].Attached,"late native lookup campaign switch cannot claim a skill for either saved owner");
container.getSkillByID=oldGet;
// Complete insertion of an exact skill in an old owner cannot claim the same ID
// for a newly loaded actor, even when its onAdded callback also throws.
D.ExtensionRuntime.tick();handle=api.capture(actor);oldData=actor.m.DCDData;
container.m.Skills.remove(container.m.Skills.find(oldGet.call(container,"skill.reward_component")));
local previousNew=::new;
::new=function(path){local result=previousNew(path);if(path=="scripts/skills/actives/reward_component"){result.onAdded=function(){D.CampaignEpoch++;actor.m.DCDData=D.Store.copy(actor.m.DCDData);throw "declared onAdded owner transition";};}
    return result;};
error=null;try{S.synchronize(actor);}catch(e){error=e;}
check(error=="declared onAdded owner transition" && !oldData.StoryRewards.Rewards[component].Attached && !actor.m.DCDData.StoryRewards.Rewards[component].Attached,"interrupted native callback retains error without adopting old/new campaign skills");

print("PASS "+checks+" distinction native timing checks\n");
