// Test our actual wrappers at the game boundary, not an imitation game engine.
local root=vargv[0], hooks={};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
::DynamicCharacterDossier <- {Loading=false, TestMode=false, CampaignEpoch=0, MH={hook=function(path,fn) { local q={initMap=null,gatherBrothers=null,onActorKilled=null,add=null,onHired=null,onSerialize=null,onDeserialize=null,convertEntityToUIData=null,setCurrentProperties=null,onUpdate=null,setScreen=null}; hooks[path] <- q; fn(q); }}};
::DCDTestLog <- [];
::logInfo <- function(s) {::DCDTestLog.push(s);}; ::logWarning <- function(s) {};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={Injury=1,PermanentInjury=2}};
// Load actual installed type/faction definitions, including the native classifier.
::isSteamBuild <- function(){return true;};
::createColor <- function(value){return value;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/global.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/factions.nut");
::Const.Tactical <- {CombatResult={None=0,EnemyRetreated=1,EnemyDestroyed=2,PlayerRetreated=3,PlayerDestroyed=4}};
::isKindOf <- function(actor,kind){return "kind" in actor && actor.kind==kind;};
function flags() { return {values={},has=function(k){return k in this.values;},get=function(k){return k in this.values?this.values[k]:false;},getAsInt=function(k){return k in this.values?this.values[k]:0;},set=function(k,v){this.values[k] <- v;},increment=function(k,v){this.set(k,this.getAsInt(k)+v);}}; }
local roster={Brothers=[],getAll=function(){return this.Brothers;},getSize=function(){return this.Brothers.len();}};
::World <- {Flags=flags(),State={},getPlayerRoster=function(){return roster;},getTime=function(){return {Days=7};}};
function brother(id) {
    local f=flags();
    return {m={DCDData=null},id=id,stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},injuries=[],
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
        getDaysWithCompany=function(){return 2;},getNameOnly=function(){return "Brother"+this.id;},getName=function(){return this.getNameOnly();},getTitle=function(){return "";},
        getBackground=function(){return {getName=function(){return "Farmer";}};},
        getSkills=function(){local owner=this;return {getAllSkillsOfType=function(type){return owner.injuries;}};}
    };
}
local a=brother(100),b=brother(101),reserve=brother(102);roster.Brothers=[a,b,reserve];
foreach(file in ["core/store","core/milestones","core/presentation","core/observations","integration/characters","integration/combat_context","api"]) dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,C=D.Characters,checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
C.ensureRoster();check(a.getFlags().get("DCD.UID")!=b.getFlags().get("DCD.UID"),"allocated identities independent");
local uid=a.getFlags().get("DCD.UID");a.id=900;check(C.uid(a)==uid,"runtime ID changes preserve dossier identity");
local impostor=brother(a.id);impostor.getFlags().set("DCD.UID",uid);
check(!C.active(impostor) && !C.active(::WeakTableRef(impostor)),"reused runtime ID and UID cannot make a detached actor active");
local detachedRejected=false;try{::Dossier.record(impostor,"narrative_event",{event="stale",choice="write"});}catch(e){detachedRejected=true;}
check(detachedRejected && impostor.m.DCDData==null && !::Dossier.has(a,"stale"),"public API cannot initialize or write through a same-ID detached actor");
::World.Flags.set("DCD.NextUID",0);C.ensureRoster();check(::World.Flags.getAsInt("DCD.NextUID")==3,"allocator reconciled after load");
local newcomer=brother(103);roster.Brothers.insert(0,newcomer);::World.Flags.set("DCD.NextUID",0);
check(C.uid(newcomer)==4,"new brother before restored actors cannot collide");roster.Brothers.remove(0);
::Dossier.record(a,"narrative_event",{event="road",choice="help"});check(::Dossier.has(a,"road","help")&&!::Dossier.has(b,"road"),"consumer query through public API");
local snap=::Dossier.get(a);snap.Counters.kills=99;check(C.get(a).Counters.kills==0,"API copy immutable to caller");
dofile(root+"/mod/dynamic_character_dossier/integration/observers.nut");
local nativeObserverPlayer=hooks["scripts/entity/tactical/player"],nativeObserverTactical=hooks["scripts/states/tactical_state"];
local skillHooks=hooks["scripts/skills/skill_container"];
function injury() {return {container=null,getID=function(){return "injury.eye";},getType=function(){return 3;},getName=function(){return "Missing Eye";},getNameOnly=function(){return "Missing Eye";},isStacking=function(){return false;},isGarbage=function(){return false;},getContainer=function(){return this.container;}};}
local ownerRef=::WeakTableRef(a);
check(C.active(ownerRef) && C.get(ownerRef)==C.get(a),"native weak-reference skill owner is active");
check(!C.active(::WeakTableRef(null)),"null native weak reference ignored");
local container={m={Skills=[],SkillsToAdd=[]},getActor=function(){return ownerRef;}};
local add=skillHooks.add(function(skill,order){foreach(s in this.m.Skills)if(s.getID()==skill.getID())return;foreach(s in this.m.SkillsToAdd)if(s.getID()==skill.getID())return;this.m.Skills.push(skill);skill.container=this;});
add.call(container,injury(),0);check(C.get(a).Counters.injuries==1 && C.get(a).Counters.permanent_injuries==1,"actual injury wrapper");
add.call(container,injury(),0);check(C.get(a).Counters.injuries==1,"duplicate injury refresh ignored");
container.m.Skills=[];container.m.SkillsToAdd=[injury()];add.call(container,injury(),0);check(C.get(a).Counters.injuries==1,"pending injury duplicate ignored");
container.m.SkillsToAdd=[];D.Loading=true;add.call(container,injury(),0);D.Loading=false;check(C.get(a).Counters.injuries==1,"loading injuries ignored");
local contextual=C.get(b);
D.Store.record(contextual,"narrative_event",{event="injury_story",choice="help",injury="injury.context_only"},7);
check(contextual.PermanentInjuryIDs.len()==0 && !::Dossier.hasMilestone(b,"scarred_once"),"narrative context cannot fabricate a permanent injury");
function enemy(type,champion=false,friendly=false,kind="actor",noncombatant=false) {
    // Native derived enemies inherit the actor's m fields. Squirrel `in`
    // ignores a table delegate, even when a normal field read resolves it.
    return {m={}.setdelegate({IsMiniboss=champion}),enemyType=type,allied=friendly,kind=kind,noncombatant=noncombatant,
        getKilledName=function(){return "Opponent";},getXPValue=function(){return 100;},
        isPlayerControlled=function(){return false;},isAlliedWithPlayer=function(){return this.allied;},
        getType=function(){return this.enemyType;},isAlive=function(){return true;},isNonCombatant=function(){return this.noncombatant;}};
}
local E=::Const.EntityType, target=enemy(E.BanditThug);
check(!("IsMiniboss" in target.m) && target.m.IsMiniboss==false,"native delegated actor fields resolve without own-slot membership");
local kill=hooks["scripts/entity/tactical/player"].onActorKilled(function(target,tile,skill){this.stats.Kills++;});
kill.call(b,target,null,null);check(C.get(b).Counters.kills==1 && C.get(b).FirstKill.first_lifetime,"actual credited-kill wrapper");
::Tactical <- {Entities={Hostiles=[],Result=::Const.Tactical.CombatResult.EnemyDestroyed,
    getAllInstancesAsArray=function(){return [a,b];},
    getAllHostilesAsArray=function(){return this.Hostiles;},getCombatResult=function(){return this.Result;}},
    getRetreatRoster=function(){return {getAll=function(){return [b];}};},getSurvivorRoster=function(){return {getAll=function(){return [a];}};}};
local tactical={m={CombatResultRoster=[]}.setdelegate({StrategicProperties=null}),isScenarioMode=function(){return false;},getStrategicProperties=function(){return this.m.StrategicProperties;}};
local initMap=hooks["scripts/states/tactical_state"].initMap(function(){return "native map result";});
::Tactical.Entities.Hostiles=[enemy(E.Zombie),enemy(E.BanditThug),enemy(E.BanditRaider)];
check(initMap.call(tactical)=="native map result" && !tactical.m.DCDCombatContext.Undead,"one undead in a mixed initial force does not qualify");
::Tactical.Entities.Hostiles=[enemy(E.Zombie),enemy(E.BanditThug)];initMap.call(tactical);
check(!tactical.m.DCDCombatContext.Undead,"exactly half undead is not a strict majority");
::Tactical.Entities.Hostiles=[enemy(E.Zombie),enemy(E.Vampire),enemy(E.Lindwurm),enemy(E.Lindwurm,false,false,"lindwurm_tail"),enemy(E.BanditThug,false,false,"actor",true)];
initMap.call(tactical);
check(tactical.m.DCDCombatContext.Undead && tactical.m.DCDCombatContext.Hostiles==3 && tactical.m.DCDCombatContext.UndeadHostiles==2,"native initial majority excludes noncombatants and companion tails");
::Tactical.Entities.Hostiles.clear();
check(tactical.m.DCDCombatContext.Undead && tactical.m.DCDCombatContext.Hostiles==3,"death and resurrection roster changes cannot alter the captured initial force");
check(!D.CombatContext.undead(E.Ghoul) && !D.CombatContext.undead(E.Alp) && D.CombatContext.undead(E.Necromancer),"native army types distinguish beasts from undead forces");
check(D.CombatContext.notableOrc(E.OrcWarrior) && D.CombatContext.notableOrc(E.OrcBerserker) && D.CombatContext.notableOrc(E.OrcWarlord) && !D.CombatContext.notableOrc(E.OrcYoung),"explicit notable Orc whitelist excludes Young");
check(D.CombatContext.majorBeast(E.Unhold) && D.CombatContext.majorBeast(E.UnholdFrost) && D.CombatContext.majorBeast(E.UnholdBog) && D.CombatContext.majorBeast(E.BarbarianUnhold) && D.CombatContext.majorBeast(E.BarbarianUnholdFrost) && D.CombatContext.majorBeast(E.Schrat) && D.CombatContext.majorBeast(E.Lindwurm) && !D.CombatContext.majorBeast(E.SchratSmall) && !D.CombatContext.majorBeast(E.Direwolf),"major beast whitelist excludes saplings and small wildlife");
local gather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){a.stats.Battles++;b.stats.Battles++;this.m.CombatResultRoster=[a,b,{Name="Dead"}];});
gather.call(tactical,true);check(C.get(a).Counters.victories==1 && C.get(b).Counters.retreats==1,"actual result roster and individual retreat");
check(C.get(a).Counters.company_retreats==0 && C.get(b).Counters.company_retreats==0,"individual flight on company victory is not a company retreat");
check(C.get(a).Counters.undead_battles==1 && C.get(b).Counters.undead_battles==1,"only actual returning participants receive initial-force undead battle credit");
check(::Dossier.hasMilestone(a,"survivor") && !::Dossier.hasMilestone(b,"survivor"),"native survivor roster excludes retreating brothers");
check(::Dossier.getCounter(a,"battles")==1 && ::Dossier.getMilestones(a).len()>0,"small milestone/counter API");
local repeatGather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){this.m.CombatResultRoster=[a,b];});
local survivorRows=D.Store.count(C.get(a),"struck_down_survived");
repeatGather.call(tactical,true);
check(C.get(a).Survivals==1 && D.Store.count(C.get(a),"struck_down_survived")==survivorRows && C.get(a).Counters.undead_battles==1,"duplicate result callback cannot duplicate severe survival or undead credit");
::Tactical.Entities.Result=::Const.Tactical.CombatResult.PlayerRetreated;
::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [];}};};
gather.call(tactical,false);
check(C.get(a).Counters.company_retreats==1 && C.get(b).Counters.company_retreats==1,"native company retreat is recorded for returning battle participants");
::Tactical.Entities.Result=::Const.Tactical.CombatResult.PlayerDestroyed;
gather.call(tactical,false);
check(C.get(a).Counters.company_retreats==1,"non-victory without the retreat enum does not fabricate a company retreat");
::Tactical.Entities.Hostiles=[];initMap.call(tactical);
check(!tactical.m.DCDCombatContext.Undead && tactical.m.DCDCombatContext.Hostiles==0,"new battle clears old composition including empty force");
local scenario={m={DCDCombatContext={Undead=true}},isScenarioMode=function(){return true;}};
initMap.call(scenario);
check(scenario.m.DCDCombatContext==null,"scenario map never inherits campaign context");
local uncredited=hooks["scripts/entity/tactical/player"].onActorKilled(function(target,tile,skill){});
uncredited.call(reserve,enemy(E.OrcWarrior,true),null,null);
check(!::Dossier.hasMilestone(reserve,"orcslayer") && !::Dossier.hasMilestone(reserve,"champions_bane"),"uncounted kill cannot grant enemy medals");
kill.call(reserve,enemy(E.OrcYoung),null,null);
check(!::Dossier.hasMilestone(reserve,"orcslayer"),"trivial Young kill is not an Orcslayer deed");
kill.call(reserve,enemy(E.OrcWarrior),null,null);
check(::Dossier.hasMilestone(reserve,"orcslayer"),"credited Warrior grants Orcslayer through native boundary");
kill.call(reserve,enemy(E.SchratSmall),null,null);
check(!::Dossier.hasMilestone(reserve,"beast_hunter"),"spawned Schrat sapling is not a major beast");
local beforeTail=reserve.stats.Kills;
kill.call(reserve,enemy(E.Lindwurm,false,false,"lindwurm_tail"),null,null);
check(C.get(reserve).Counters.kills==beforeTail+1 && !::Dossier.hasMilestone(reserve,"beast_hunter"),"native credited Lindwurm tail kill does not grant a separate beast medal");
kill.call(reserve,enemy(E.UnholdFrost),null,null);
check(::Dossier.hasMilestone(reserve,"beast_hunter"),"credited major beast grants Beast Hunter");
kill.call(reserve,enemy(E.BarbarianChampion),null,null);
check(!::Dossier.hasMilestone(reserve,"champions_bane"),"named enemy type Champion is not the actual champion flag");
kill.call(reserve,enemy(E.OrcWarlord,true,true),null,null);
check(!::Dossier.hasMilestone(reserve,"champions_bane"),"allied NPC champion remains excluded despite credited native kill");
local mutateTarget=hooks["scripts/entity/tactical/player"].onActorKilled(function(target,tile,skill){this.stats.Kills++;target.m.IsMiniboss=false;target.enemyType=E.BanditThug;});
local inheritedChampion=enemy(E.OrcWarlord,true);
check(!("IsMiniboss" in inheritedChampion.m) && inheritedChampion.m.IsMiniboss,"a delegated true champion flag is available before native credit");
mutateTarget.call(reserve,inheritedChampion,null,null);
check(::Dossier.hasMilestone(reserve,"champions_bane"),"native champion flag captured before another callback changes target metadata");
local championData=C.get(reserve).MilestoneDetails.champions_bane.Data;
check(championData.enemyType==E.OrcWarlord && championData.enemy=="Opponent","champion medal retains exact credited opponent context");
check(::Dossier.addMilestone(b,"veteran",{event="consumer"}) && !::Dossier.addMilestone(b,"veteran"),"explicit consumer milestone idempotent");
::DCDTestLog.clear();D.TestMode=false;C.logRoster("SAVE");
local snapshots=0,facts=0,milestones=0;
foreach(line in ::DCDTestLog) {
    if(line.find("[DCD] SNAPSHOT ")==0)snapshots++;
    if(line.find("[DCD] FACT ")==0)facts++;
    if(line.find("[DCD] MILESTONE ")==0)milestones++;
}
check(snapshots==roster.getSize() && facts==0 && milestones==0,"release save diagnostics stay concise");
::DCDTestLog.clear();D.TestMode=true;C.logRoster("LOAD");facts=0;milestones=0;
foreach(line in ::DCDTestLog) {
    if(line.find("[DCD] FACT ")==0)facts++;
    if(line.find("[DCD] MILESTONE ")==0)milestones++;
}
check(facts>0 && milestones>0,"test mode retains detailed fact and milestone persistence diagnostics");D.TestMode=false;
check(C.get(reserve).Counters.observed_battles==0,"reserves excluded");
::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [reserve];}};};
local arenaGather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){reserve.stats.Battles++;this.m.CombatResultRoster=[reserve];});
arenaGather.call(tactical,false);
check(::Dossier.hasMilestone(reserve,"survivor") && C.get(reserve).History.top().Type=="struck_down_survived","active native survivor can return after arena non-victory");
local removed=roster.Brothers.remove(1);check(!C.active(removed),"dismissed brother is not an active API target");roster.Brothers.push(removed);
local persisted={};D.Mod <- {Serialization={flagSerialize=function(id,data,f){persisted[f.get("DCD.UID")] <- D.Store.copy(data);},flagDeserialize=function(id,value,obj,f){return D.Store.copy(persisted[f.get("DCD.UID")]);}}};
D.ArchiveStorage <- {deserializeFlags=function(id,f){return D.Store.copy(persisted[f.get("DCD.UID")]);}};
dofile(root+"/mod/dynamic_character_dossier/integration/persistence.nut");
local player=hooks["scripts/entity/tactical/player"], world=hooks["scripts/states/world_state"];
player.onSerialize(function(out){check(a.getFlags().get("DCD.UID")==uid,"identity present before native player serialization");}).call(a,null);
player.onDeserialize(function(input){check(D.Loading,"load guard surrounds native skill restoration");}).call(a,null);
check(!D.Loading && ::Dossier.has(a,"road","help") && C.uid(a)==uid,"actor restore keeps facts identity and clears guard");
check(::Dossier.hasMilestone(a,"survivor") && C.get(a).MilestoneDetails.survivor.day==7,"milestone survives actual persistence wrapper");
::Dossier.addMilestone(a,"killer");
player.onDeserialize(function(input){}).call(a,null);
check(!::Dossier.hasMilestone(a,"killer") && ::Dossier.hasMilestone(a,"survivor"),"rollback removes future milestone but preserves saved milestone");
world.onSerialize(function(out){check(reserve.getFlags().has("DCD.UID"),"all active IDs prepared before world flag serialization");}).call({},null);
// sq.exe reports exceptions crossing native .call even when the caller catches them.
seterrorhandler(function(e){if(["native load error","native save error"].find(e)==null)print("FAIL unexpected exception "+e+"\n");});
local catches=0;try{player.onDeserialize(function(input){throw "native load error";}).call(b,null);}catch(e){catches++;}
check(catches==1&&!D.Loading,"load guard restored after failure");
local cleanups=0;::MSU <- {System={Serialization={clearFlags=function(){cleanups++;}}}};
local beforeCleanups=cleanups;
try{player.onSerialize(function(out){throw "native save error";}).call(a,null);}catch(e){check(e=="native save error","player save retains native exception");}
check(cleanups==beforeCleanups+1,"player save failure clears temporary installed-MSU flags");
beforeCleanups=cleanups;
try{world.onSerialize(function(out){throw "native save error";}).call({},null);}catch(e){check(e=="native save error","world save retains native exception");}
check(cleanups==beforeCleanups+1,"world save failure clears temporary installed-MSU flags");
::MSU.System.Serialization.clearFlags=function(){throw "MSU cleanup error";};
seterrorhandler(function(e){if(["native load error","native save error","MSU cleanup error"].find(e)==null)print("FAIL unexpected exception "+e+"\n");});
local retainedSaveError=false;try{player.onSerialize(function(out){throw "native save error";}).call(a,null);}catch(e){retainedSaveError=e=="native save error";}
check(retainedSaveError,"MSU cleanup failure cannot replace the original player serialization error");
D.Loading=true;
world.onDeserialize(function(input){check(D.Loading,"nested world load remains guarded during native callback");}).call({},null);
check(D.Loading,"nested world load restores the prior outer guard");
try{world.onDeserialize(function(input){throw "native load error";}).call({},null);}catch(e){}
check(D.Loading,"failed nested world load preserves the prior outer guard");D.Loading=false;
// Execute the real MSU tooltip callback with focused service stand-ins.
local tooltipDefinitions=null;
D.Mod.Tooltips <- {setTooltips=function(definitions){tooltipDefinitions=definitions;}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
D.Personalization <- {project=function(bro){local view=::Dossier.get(bro);view.MilestoneList <- ::Dossier.getMilestones(bro);return view;}};
dofile(root+"/mod/dynamic_character_dossier/integration/ui.nut");
local tooltip=tooltipDefinitions.Milestone;
local view=tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="survivor"});
check(view.len()>=2 && view[0].type=="title" && D.Store.copy(a.m.DCDData.MilestoneDetails.survivor).day==7,"native tooltip renders earned medal; structured projection preserves known date");
D.Milestones.award(a.m.DCDData,"veteran",null,"legacy",null,false);
local legacyTooltip=tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="veteran"});
local inventedDate=false;foreach(row in legacyTooltip) if(row.text.find("Earned on Day ")==0)inventedDate=true;
check(legacyTooltip.len()>=2 && !inventedDate && a.m.DCDData.MilestoneDetails.veteran.day==null,"legacy medal tooltip and structured projection do not invent an award date");
check(tooltip({entityId=a.getID(),dossierUID=C.uid(a)+1,milestoneId="survivor"}).len()==0,"stale campaign UID cannot expose a different brother's medal");
check(tooltip({entityId=a.getID()+10000,dossierUID=C.uid(a),milestoneId="survivor"}).len()==0,"stale native entity ID returns no tooltip");
check(tooltip({entityId=b.getID(),dossierUID=C.uid(b),milestoneId="survivor"}).len()==0,"brother switching resolves independent live medals");
check(tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="unknown"}).len()==0 && tooltip({}).len()==0 && tooltip(null).len()==0,"missing and unknown tooltip identifiers are harmless");
check(tooltip(17).len()==0 && tooltip("stale").len()==0 && tooltip({entityId="900",dossierUID=C.uid(a),milestoneId="survivor"}).len()==0 && tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId=17}).len()==0,"malformed browser payloads return no tooltip rather than throw");
::Dossier.addMilestone(a,"orcslayer",{enemy="[img]x[/img] & <b>"});
local escaped=tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="orcslayer"});
check(escaped.len()>0 && D.UI.plainText(a.m.DCDData.MilestoneDetails.orcslayer.Data.enemy)=="&#91;img&#93;x&#91;/img&#93; &amp; &lt;b&gt;","enemy context stays plain text through native BBCode and HTML formatting");
local getMilestones=::Dossier.getMilestones;
::Dossier.getMilestones=function(bro){return [{ID="veteran",Name="Veteran",Description="Survived 25 battles",Day=null,ProgressionFamily=null}];};
check(tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="veteran"}).len()==2,"tooltip handles missing optional flavour text");
::Dossier.getMilestones=getMilestones;
::World.State=null;
check(tooltip({entityId=a.getID(),dossierUID=C.uid(a),milestoneId="survivor"}).len()==0,"closed campaign suppresses stale tooltip");
::World.State={};
// The opt-in combat helper is not a milestone effect. Test its actual wrappers
// with only the property-setter/skill-refresh boundary, not a combat simulation.
::MSU.Serialization <- {IsLoading=false};
::World.Events <- {m={ActiveEvent=null}};
::Tactical.State <- null;
dofile(root+"/mod/dynamic_character_dossier/integration/test_combat.nut");
local boost=D.TestCombat;
function combatProperties() {
    return {MeleeSkill=52,RangedSkill=40,MeleeDefense=5,RangedDefense=3,Bravery=38,Stamina=80,
        DamageTotalMult=1.0,DamageReceivedTotalMult=1.0,Hitpoints=60,ActionPoints=9};
}
local setter=hooks["scripts/entity/tactical/player"].setCurrentProperties(function(p){this.m.CurrentProperties <- p;return "native setter result";});
foreach(bro in roster.Brothers) {
    bro.m.BaseProperties <- combatProperties();bro.m.Refreshes <- 0;
    bro.getSkills=function(){local owner=this;return {update=function(){owner.m.Refreshes++;setter.call(owner,clone owner.m.BaseProperties);}};};
}
check(!boost.Enabled && !boost.Pending,"combat boost is off by default and not queued");
check(setter.call(a,clone a.m.BaseProperties)=="native setter result" && a.m.CurrentProperties.MeleeSkill==52,"disabled setter preserves native properties and return value");
boost.request(true);::Tactical.State={};
check(!boost.refresh() && boost.Pending && !boost.Enabled,"boost activation waits until outside tactical combat");
::Tactical.State=null;D.Loading=true;
check(!boost.refresh() && boost.Pending,"boost refresh suppressed during dossier loading");D.Loading=false;
::MSU.Serialization.IsLoading=true;
check(!boost.refresh() && boost.Pending,"boost refresh suppressed during native MSU loading");::MSU.Serialization.IsLoading=false;
::World.Events.m.ActiveEvent={};
check(!boost.refresh() && boost.Pending,"active events defer the combat helper");::World.Events.m.ActiveEvent=null;
check(boost.refresh() && boost.Enabled && !boost.Pending,"explicit activation refreshes once on the world map");
local allBoosted=true,allBaseUntouched=true;
foreach(bro in roster.Brothers) {
    local p=bro.m.CurrentProperties,baseline=bro.m.BaseProperties;
    if(p.MeleeSkill!=300 || p.RangedSkill!=300 || p.MeleeDefense!=300 || p.RangedDefense!=300 || p.Bravery!=300 || p.Stamina!=500 || p.DamageTotalMult!=20.0 || p.DamageReceivedTotalMult!=0.0) allBoosted=false;
    if(baseline.MeleeSkill!=52 || baseline.DamageTotalMult!=1.0 || baseline.DamageReceivedTotalMult!=1.0 || p.Hitpoints!=60 || p.ActionPoints!=9) allBaseUntouched=false;
}
check(allBoosted && allBaseUntouched,"company-wide boost changes only derived combat fields, never saved base stats, HP or AP");
local refreshes=a.m.Refreshes;
check(!boost.refresh() && a.m.Refreshes==refreshes,"ordinary world ticks do not repeatedly walk or refresh the roster");
local p=a.m.CurrentProperties;boost.apply(p);
check(p.MeleeSkill==300 && p.DamageTotalMult==20.0,"repeated property application cannot multiply the boost");
D.Loading=true;setter.call(a,clone a.m.BaseProperties);D.Loading=false;
check(a.m.CurrentProperties.MeleeSkill==52,"native restoration never receives boosted properties");
local outsider=brother(10000);setter.call(outsider,combatProperties());
check(outsider.m.CurrentProperties.MeleeSkill==52,"player actors outside the active company are not boosted");
boost.request(false);
check(boost.refresh() && !boost.Enabled && a.m.CurrentProperties.MeleeSkill==52 && a.m.CurrentProperties.DamageReceivedTotalMult==1.0,"switching off recalculates normal properties without restoration snapshots");
boost.request(true);boost.request(false);
check(!boost.Pending && !boost.refresh(),"cancelled request does not boost or refresh brothers");
local update=hooks["scripts/states/world_state"].onUpdate(function(){return "native world result";});
check(update.call({})=="native world result","test world wrapper preserves native result");
// 0.4: execute the actual observer with native type enums and roster boundaries.
local mythic=brother(1001),quiet=brother(1002),fallen=brother(1003);
roster.Brothers=[mythic,quiet,fallen];C.ensureRoster();
::Tactical.Entities.getAllInstancesAsArray <- function(){return [mythic,fallen];};
local location={m={}.setdelegate({TypeID="location.black_monolith"}),getName=function(){return "Black Monolith";},getTypeID=function(){return this.m.TypeID;}};
::World.State.getLastLocation <- function(){return location;};
local nativeEntityManager=::Tactical.Entities,nativeWorldState=::World.State;
::Tactical.Entities=::WeakTableRef(nativeEntityManager);
::World.State=::WeakTableRef(nativeWorldState);
check(!("getAllInstancesAsArray" in ::Tactical.Entities) && !("getLastLocation" in ::World.State),"native weak managers hide forwarded methods from existence checks");
tactical.m.StrategicProperties = {IsAttackingLocation=true,CombatID="LocationBattle"};
check(!("TypeID" in location.m) && location.getTypeID()=="location.black_monolith","native location accessor resolves delegated TypeID");
check(!("StrategicProperties" in tactical.m) && tactical.getStrategicProperties()!=null,"native tactical accessor resolves delegated strategic properties");
::Tactical.State=::WeakTableRef(tactical);initMap.call(tactical);
check(tactical.m.DCDCombatContext.Deed=="the_unbroken_line" && tactical.m.DCDCombatContext.Participants.len()==2,"actual map wrapper captures location and deployed roster before removal");
roster.Brothers.remove(2); // A dead participant cannot receive a surviving-victory distinction.
local mythicGather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){mythic.stats.Battles++;this.m.CombatResultRoster=[mythic,quiet,fallen];});
mythicGather.call(tactical,true);
check(::Dossier.hasMilestone(mythic,"the_unbroken_line") && !::Dossier.hasMilestone(quiet,"the_unbroken_line") && !D.Milestones.has(fallen.m.DCDData,"the_unbroken_line"),"only initially deployed active survivor receives mythic deed");
local mythicRows=D.Store.count(C.get(mythic),"legendary_deed");
hooks["scripts/states/tactical_state"].gatherBrothers(function(v){this.m.CombatResultRoster=[mythic];}).call(tactical,true);
check(D.Store.count(C.get(mythic),"legendary_deed")==mythicRows,"repeated native result callback cannot duplicate a mythic row");
foreach(pair in [["location.kraken_cult","leviathans_bane"],["location.tundra_elk_location","winters_bane"],["location.icy_cave_location",null],["location.undead_monolith",null],["location.sunken_library",null]]) {
    location.m.TypeID=pair[0];initMap.call(tactical);
    check(tactical.m.DCDCombatContext.Deed==pair[1],"native location ID classification "+pair[0]);
}
location.m.TypeID="location.sunken_library";tactical.m.StrategicProperties.IsAttackingLocation=false;tactical.m.StrategicProperties.CombatID="SunkenLibrary";
initMap.call(tactical);check(tactical.m.DCDCombatContext.Deed=="lorebreaker","native scripted library CombatID does not require location assault flag");
local retreatRoster=::Tactical.getRetreatRoster;
::Tactical.getRetreatRoster=function(){return {getAll=function(){return [mythic];}};};
mythicGather.call(tactical,true);
check(::Dossier.hasMilestone(mythic,"lorebreaker"),"initial participant who flees individually but remains alive shares the company's legendary victory");
local flightDeed=null;foreach(row in C.get(mythic).History)if(row.Type=="legendary_deed" && row.Data.milestone=="lorebreaker")flightDeed=row;
check(flightDeed!=null && flightDeed.Data.battleResult=="withdrawal","legendary participation does not rewrite personal flight as victory");
check(C.get(mythic).MilestoneDetails.lorebreaker.Data.battleResult=="withdrawal","deed award and retained row share the personal outcome");
::Tactical.getRetreatRoster=retreatRoster;
tactical.m.StrategicProperties.CombatID="OrdinaryBattle";initMap.call(tactical);
check(tactical.m.DCDCombatContext.Deed==null,"stale LastLocation cannot qualify an ordinary scripted fight");
mythic.stats.Kills+=8;mythicGather.call(tactical,true);
check(D.Store.count(C.get(mythic),"notable_battle")==1,"native before/after personal tally creates exceptional battle entry");
local noWinRows=C.get(mythic).History.len();initMap.call(tactical);mythicGather.call(tactical,true);
check(C.get(mythic).History.len()==noWinRows,"ordinary following fight does not create recurring prose");
::Tactical.State=null;
// Native flag is authoritative: the contract wrapper observes after its screen.
mythic.getFlags().set("ArenaFightsWon",4);C.get(mythic);quiet.getFlags().set("ArenaFightsWon",0);C.get(quiet);
local arenaContract={getType=function(){return "contract.arena";}};
local arenaScreen=hooks["scripts/contracts/contract"].setScreen(function(s,restart){mythic.getFlags().increment("ArenaFightsWon",1);return "native screen";});
check(arenaScreen.call(arenaContract,"Success")=="native screen" && ::Dossier.getCounter(mythic,"arena_victories")==5 && ::Dossier.hasMilestone(mythic,"arena_blooded"),"arena wrapper detects native participating win and preserves return value");
check(::Dossier.getCounter(quiet,"arena_victories")==0 && !::Dossier.hasMilestone(quiet,"arena_blooded"),"reserve without native win flag receives no arena credit");
local arenaRows=C.get(mythic).History.len();
hooks["scripts/contracts/contract"].setScreen(function(s,restart){}).call(arenaContract,"Failure1");
check(::Dossier.getCounter(mythic,"arena_victories")==5 && C.get(mythic).History.len()==arenaRows,"loss/repeated screen with unchanged native wins never duplicates counter or prose");
local highest=::Dossier.getHighestMilestoneInFamily(mythic,"arena");highest.Name="Changed";
check(::Dossier.getHighestMilestoneInFamily(mythic,"arena").Name=="Arena Blooded" && ::Dossier.getHighestMilestoneInFamily(mythic,"unknown")==null,"highest-family API is copied and missing family returns null");
// Execute vanilla's real arena success callback, not a copied increment routine.
::inherit <- function(path,definition){return definition;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/contracts/contracts/arena_contract.nut");
::arena_contract.m={Screens=[]};::arena_contract.createScreens();
local nativeSuccess=null;foreach(screen in ::arena_contract.m.Screens) if(screen.ID=="Success") nativeSuccess=screen;
check(nativeSuccess!=null,"installed arena success callback discovered");
local statisticsFlags=flags();::World.Statistics <- {getFlags=function(){return statisticsFlags;}};
::Const.ItemSlot <- {Accessory=0};
foreach(bro in roster.Brothers) {
    local participant=bro==mythic;
    bro.getItems <- function(){return {getItemAtSlot=function(slot){return participant ? {getID=function(){return "accessory.arena_collar";}} : null;}};};
}
mythic.getFlags().set("ArenaFightsWon",24);C.get(mythic);
local invoke=hooks["scripts/contracts/contract"].setScreen(function(screen,restart){screen.start.call(screen.setdelegate(getroottable()));});
invoke.call(arenaContract,nativeSuccess,true);
check(mythic.getFlags().getAsInt("ArenaFightsWon")==25 && ::Dossier.getCounter(mythic,"arena_victories")==25 && ::Dossier.hasMilestone(mythic,"arena_champion"),"real native arena result advances the participant from 24 to 25 wins");
check(quiet.getFlags().getAsInt("ArenaFightsWon")==0 && !::Dossier.hasMilestone(quiet,"arena_champion"),"real native collar selection excludes the reserve");
// New service ranks retain the current observed crossing.
local crossingService=brother(2002);crossingService.getDaysWithCompany=function(){return 249;};roster.Brothers.push(crossingService);
local crossingData=C.get(crossingService);crossingService.getDaysWithCompany=function(){return 250;};C.get(crossingService);
check(crossingData.MilestoneDetails.company_relic.day==7 && crossingData.MilestoneDetails.company_relic.source=="observed","a newly observed 249 to 250 service crossing retains today's real recognition day");
local crossingRows=crossingData.History.len();C.get(crossingService);
check(crossingData.History.len()==crossingRows,"service-rank reconciliation remains idempotent after the first observation");
roster.Brothers.push(a);roster.Brothers.push(b);
foreach(bro in [a,b]) bro.getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};};
check(::Dossier.record(a,"narrative_event",{event="anchor_probe",choice="keep",text="Kept faith."},{importance="anchor",source="consumer.a",dedupeKey="oath"}),"API v1 optional authored options accepted");
check(!::Dossier.record(a,"narrative_event",{event="anchor_probe",choice="break"},{source="consumer.a",dedupeKey="oath"}) && !::Dossier.has(a,"anchor_probe","break"),"public keyed repeat returns false without changing facts");
check(::Dossier.record(b,"narrative_event",{event="anchor_probe",choice="keep"},{source="consumer.a",dedupeKey="oath"}),"same author/key remains independent across brothers");
local anchorCopy=::Dossier.get(a);anchorCopy.AuthoredKeys.clear();
check(!::Dossier.record(a,"note",{text="Repeat"},{source="consumer.a",dedupeKey="oath"}),"API snapshot cannot mutate internal dedupe ledger");
local apiInvalid=0;foreach(target in [null,{}, {UID=1,MemorialUID=1}])try{::Dossier.record(target,"note",{text="No"},{importance="anchor"});}catch(e){apiInvalid++;}
check(apiInvalid==3,"null/invalid/memorial targets rejected by active-brother boundary");
// Native managers/wrappers populate and flush the actual transient journal.
a.m.DCDEpisode <- {Rows=[]};local journalData=C.get(a),journalBefore=journalData.History.len();
kill.call(a,enemy(E.BanditThug,true),null,null);
container.m.Skills=[];container.m.SkillsToAdd=[];local newWound=injury();newWound.getID=function(){return "injury.missing_nose";};
add.call(container,newWound,0);
check(a.m.DCDEpisode.Rows.len()==2,"actual kill and wrapped skill owner feed one participant's journal");
check(D.Observations.finishEpisode(journalData,a.m.DCDEpisode),"actual native observer paths compose a champion and permanent wound");
local composed=null;foreach(row in journalData.History)if(row.Type=="battle_episode" && "injury" in row.Data && row.Data.injury=="injury.missing_nose")composed=row;
check(composed!=null && D.Presentation.categories(composed).find("injuries")!=null && "war_worn" in journalData.Milestones,"composed native wound retains its injury filter and the separately earned War-Worn award");
// Future kill observations consume the same pre-callback native fact adapter.
local factTarget=enemy(E.OrcWarrior,true),facts=D.CombatContext.killFacts(factTarget);
check(facts.Name=="Opponent" && facts.XP==100 && facts.Type==E.OrcWarrior && facts.Champion && facts.Orc && !facts.Friendly && !facts.Beast,"native attribution adapter preserves the inherited champion and explicit enemy sets");
facts.Champion=false;
check(factTarget.m.IsMiniboss && !("IsMiniboss" in factTarget.m),"captured facts do not mutate delegated native target state");
check(!D.CombatContext.killFacts(enemy(E.Lindwurm,false,false,"lindwurm_tail")).Beast,"native attribution adapter excludes credited companion body parts");
check(D.CombatContext.killFacts(enemy(E.BanditThug,true,true)).Friendly,"attribution keeps allied champions distinct from hostile credit");
// Campaign identity owns a captured baseline, even if another mod replaces an
// initially deployed actor with a living company actor at the same engine ID.
location.m.TypeID="location.black_monolith";
tactical.m.StrategicProperties.IsAttackingLocation=true;tactical.m.StrategicProperties.CombatID="LocationBattle";
initMap.call(tactical);
local replacement=brother(mythic.id);
roster.Brothers.remove(roster.Brothers.find(mythic));roster.Brothers.push(replacement);C.ensureRoster();
check(C.uid(replacement)!=C.uid(mythic),"replacement fixture has a distinct campaign identity");
local replacedGather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){replacement.stats.Battles++;this.m.CombatResultRoster=[replacement];});
replacedGather.call(tactical,true);
check(!D.Milestones.has(C.get(replacement),"the_unbroken_line") && D.Store.count(C.get(replacement),"legendary_deed")==0,
    "same engine ID with a new campaign UID cannot inherit a captured legendary deed");
tactical.m.DCDCombatContext.Deed=null;replacement.stats.Kills=8;replacedGather.call(tactical,true);
check(D.Store.count(C.get(replacement),"notable_battle")==0,"same engine ID cannot inherit a captured exceptional-kill baseline");
// Honest post-load absence and non-monotone native totals cannot claim a deed.
nativeEntityManager.getAllInstancesAsArray=function(){return [replacement];};
replacement.stats.Kills=8;initMap.call(tactical);replacement.stats.Kills=7;replacedGather.call(tactical,true);
check(!D.Milestones.has(C.get(replacement),"the_unbroken_line"),"a regressed native tally cannot validate the captured battle");
replacement.stats.Kills=8;initMap.call(tactical);delete tactical.m.DCDCombatContext.ParticipantUIDs;replacedGather.call(tactical,true);
check(!D.Milestones.has(C.get(replacement),"the_unbroken_line"),"missing captured identity after a tactical load gives no legendary attestation");
initMap.call(tactical);replacedGather.call(tactical,true);
check(D.Milestones.has(C.get(replacement),"the_unbroken_line"),"the same captured campaign actor retains a zero-kill surviving victory deed");
// A native setter/wrapper may synchronously load or replace its owner. These
// tests invoke the real production observers and inspect captured data directly;
// a later lazy native-total reconciliation must not hide invented observations.
D.CampaignEpoch <- 0;
foreach(mode in ["epoch","flags","removed","data","uid","loading"]) {
    local observed=brother(3000+checks);roster.Brothers.push(observed);
    local oldData=C.get(observed),oldFlags=::World.Flags;
    local staleKill=nativeObserverPlayer.onActorKilled(function(target,tile,skill) {
        this.stats.Kills++;
        if(mode=="epoch")D.CampaignEpoch++;
        if(mode=="flags")::World.Flags=flags();
        if(mode=="removed")roster.Brothers.remove(roster.Brothers.find(this));
        if(mode=="data")this.m.DCDData=D.Store.copy(oldData);
        if(mode=="uid")this.getFlags().set("DCD.UID",oldData.UID+1000);
        if(mode=="loading")D.Loading=true;
    });
    staleKill.call(observed,enemy(E.OrcWarrior,true),null,null);
    check(observed.stats.Kills==1,"native kill consequence remains intact across "+mode);
    check(oldData.FirstKill==null && D.Store.count(oldData,"champion_kill")==0
        && !D.Milestones.has(oldData,"champions_bane"),"stale kill cannot record or award across "+mode);
    ::World.Flags=oldFlags;
    D.Loading=false;
    observed.getFlags().set("DCD.UID",oldData.UID);
}
local woundOwner=brother(4000);roster.Brothers.push(woundOwner);
local woundData=C.get(woundOwner),wound=injury();
local woundContainer={m={Skills=[],SkillsToAdd=[]},getActor=function(){return woundOwner;}};
local staleAdd=skillHooks.add(function(skill,order){this.m.Skills.push(skill);skill.container=this;D.CampaignEpoch++;});
staleAdd.call(woundContainer,wound,0);
check(woundContainer.m.Skills.len()==1 && woundData.Counters.injuries==0,
    "native wound remains but a load inside add cannot record in the prior epoch");
local otherOwner=brother(4001);roster.Brothers.push(otherOwner);local otherData=C.get(otherOwner);
woundContainer.m.Skills=[];wound=injury();
staleAdd=skillHooks.add(function(skill,order){this.m.Skills.push(skill);skill.container=this;this.getActor=function(){return otherOwner;};});
staleAdd.call(woundContainer,wound,0);
check(woundData.Counters.injuries==0 && otherData.Counters.injuries==0,
    "native skill-owner replacement cannot assign the former actor's wound to either dossier");
local nativeAdd=skillHooks.add(function(skill,order){this.m.Skills.push(skill);skill.container=::WeakTableRef(this);});
woundContainer.m.Skills=[];wound=injury();nativeAdd.call(woundContainer,wound,0);
check(otherData.Counters.injuries==1 && woundData.Counters.injuries==0,
    "the installed native WeakTableRef container representation records a genuine wound once");
local thrownKill=nativeObserverPlayer.onActorKilled(function(target,tile,skill){throw "native kill fault";}),nativeFault=null;
seterrorhandler(function(error){if(error!="native kill fault")print("FAIL unexpected exception "+error+"\n");});
try{thrownKill.call(otherOwner,enemy(E.BanditThug),null,null);}catch(error){nativeFault=error;}
seterrorhandler(function(error){print("FAIL unexpected exception "+error+"\n");});
check(nativeFault=="native kill fault" && otherData.FirstKill==null,"native observer exception is preserved without a success record");
local settled=brother(5000);roster.Brothers.push(settled);local settledData=C.get(settled);
local staleGather=nativeObserverTactical.gatherBrothers(function(v){
    settled.stats.Battles++;this.m.CombatResultRoster=[settled];D.CampaignEpoch++;
});
staleGather.call(tactical,true);
check(settled.stats.Battles==1 && settledData.Counters.victories==0,
    "settlement returning after a load cannot attest a victory to the loaded campaign");
local staleMap=nativeObserverTactical.initMap(function(){D.CampaignEpoch++;return "native switched map";});
check(staleMap.call(tactical)=="native switched map" && tactical.m.DCDCombatContext==null,
    "map callback returning after a load preserves native return without capturing a foreign baseline");
local rejectedOwner=brother(6000);roster.Brothers.push(rejectedOwner);local rejectedData=C.get(rejectedOwner);
local rejectedContainer={m={Skills=[],SkillsToAdd=[]},getActor=function(){return rejectedOwner;}};
local rejectedAdd=skillHooks.add(function(skill,order){skill.container=this;skill.isGarbage=function(){return true;};});
rejectedAdd.call(rejectedContainer,injury(),0);
check(rejectedData.Counters.injuries==0 && rejectedData.PermanentInjuryIDs.len()==0,
    "a rejected garbage injury cannot fabricate a wound or lasting injury award");
rejectedAdd=skillHooks.add(function(skill,order){skill.container=this;});
rejectedAdd.call(rejectedContainer,injury(),0);
check(rejectedData.Counters.injuries==0,"a stale container pointer without the exact admitted skill is not injury evidence");
local pendingAdd=skillHooks.add(function(skill,order){skill.container=this;this.m.SkillsToAdd.push(skill);});
pendingAdd.call(rejectedContainer,injury(),0);
check(rejectedData.Counters.injuries==1,"the exact pending native injury remains observable");
// The same exact native result used for personal bests must describe retained
// exceptional-battle facts, including flight on a company victory.
foreach(mode in ["individual_flight","company_flight","defeat","victory"]) {
    local proofBro=brother(7000+checks);roster.Brothers=[proofBro];C.ensureRoster();
    ::Tactical.Entities={getAllInstancesAsArray=function(){return [proofBro];},getAllHostilesAsArray=function(){return [];},
        getCombatResult=function(){return mode=="defeat" ? ::Const.Tactical.CombatResult.PlayerDestroyed
            :mode=="company_flight" ? ::Const.Tactical.CombatResult.PlayerRetreated: ::Const.Tactical.CombatResult.EnemyDestroyed;}};
    ::Tactical.getRetreatRoster=function(){return {getAll=function(){return mode=="individual_flight" ? [proofBro]:[];}};};
    ::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [];}};};
    tactical.m.StrategicProperties=null;nativeObserverTactical.initMap(function(){}).call(tactical);
    proofBro.stats.Kills=8;
    nativeObserverTactical.gatherBrothers(function(v){proofBro.stats.Battles++;this.m.CombatResultRoster=[proofBro];})
        .call(tactical,mode=="individual_flight" || mode=="victory");
    local expected=mode=="defeat" ? "non_victory":mode=="victory" ? "victory":"withdrawal",row=null;
    foreach(entry in proofBro.m.DCDData.History)if(entry.Type=="notable_battle")row=entry;
    check(row!=null && row.Data.battleResult==expected,"notable battle keeps exact native personal/company result: "+mode);
    local restored=D.Store.restore(D.Store.copy(proofBro.m.DCDData),proofBro.m.DCDData.UID),saved=null;
    foreach(entry in restored.History)if(entry.Type=="notable_battle")saved=entry;
    check(saved!=null && saved.Data.battleResult==expected,"same-build restore preserves exceptional battle attribution: "+mode);
    nativeObserverTactical.gatherBrothers(function(v){this.m.CombatResultRoster=[proofBro];}).call(tactical,mode=="victory");
    check(D.Store.count(proofBro.m.DCDData,"notable_battle")==1,"duplicate settled native tally never writes another exceptional battle: "+mode);
}
foreach(mode in ["individual_flight","company_flight","defeat","victory"]) {
    local proof=D.Store.newData(9000+checks,1,1,0,0,false),expected=mode=="defeat" ? "non_victory":mode=="victory" ? "victory":"withdrawal";
    D.Observations.battle(proof,1,mode=="individual_flight" || mode=="victory",mode=="individual_flight",20,true,mode=="company_flight");
    local recovery=null;foreach(row in proof.History)if(row.Type=="struck_down_survived")recovery=row;
    check(recovery!=null && recovery.Data.battleResult==expected,"rescued-knockout row retains personal result: "+mode);
}
print("PASS "+checks+" hook boundary checks\n");
