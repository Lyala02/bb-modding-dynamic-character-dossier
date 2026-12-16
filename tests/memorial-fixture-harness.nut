// Focused fixture-control boundaries. Combat/death ordering itself is covered
// separately by native statistics/player wrappers and final in-game validation.
local root=vargv[0],hooks={},checks=0,calls=[];
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
::DynamicCharacterDossier <- {Loading=false,MH={hook=function(path,fn){local q={onUpdate=null};hooks[path] <- q;fn(q);}}};
::MSU <- {Serialization={IsLoading=false}};
::Const <- {SkillType={Active=1},FatalityType={None=0,Decapitated=2},FactionType={Bandits=1},
    World={TerrainTacticalTemplate=["tactical.plains"],Spawn={Troops={BanditThug={ID=1,Script="scripts/entity/tactical/enemies/bandit_thug",Row=0}}}},
    Tactical={CombatInfo={getClone=function(){return {Players=[],Entities=[],CombatID="Default",Tile=null,TerrainTemplate=null,IsUsingSetPlayers=false,IsWithoutAmbience=false,IsLootingProhibited=false,IsFogOfWarVisible=true};}}}};
::Time <- {Round=1,getRound=function(){return this.Round;}};
::logWarning <- function(s){};::logInfo <- function(s){};
function flags(){return {data={},getAsInt=function(k){return k in this.data?this.data[k]:0;},get=function(k){return k in this.data?this.data[k]:false;},set=function(k,v){this.data[k] <- v;}};}
function actor(name,role) {
    local f=flags();f.set("DCD.Test.MemorialRole",role);
    return {name=name,placed=true,getFlags=function(){return f;},isPlacedOnMap=function(){return this.placed;},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [{isAttack=function(){return true;}}];}};},
        kill=function(killer,skill,fatality,silent){calls.push({name=this.name,killer=killer.name,fatality=fatality});}};
}
local original=actor("Original",0),first=actor("FixtureOne",1),second=actor("FixtureTwo",2);
local roster={list=[original,first,second],getAll=function(){return this.list;},getSize=function(){return this.list.len();}};
::World <- {Flags=flags(),Events={m={ActiveEvent=null}},Assets={getBrothersMax=function(){return 12;}},
    getPlayerRoster=function(){return roster;},FactionManager={getFactionOfType=function(type){return {getID=function(){return 3;}};}},
    State={props=null,getPlayer=function(){return {getTile=function(){return {TacticalType=0};}};},
        startScriptedCombat=function(p,initiated,visible,formation){this.props=p;calls.push({name="start"});}}};
::Tactical <- {State=null,Entities={hostiles=[actor("EnemyOne",0),actor("EnemyTwo",0)],getAllHostilesAsArray=function(){return this.hostiles;}}};
dofile(root+"/mod/dynamic_character_dossier/integration/test_world_ready.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/test_memorial.nut");
local D=::DynamicCharacterDossier,t=D.TestMemorial;
local savedRoster=clone roster.list;roster.list=[original];
check(t.startBattle()==false && D.TestLastStatus.find("Refused:")==0 && calls.len()==0,"missing Legacy roles visibly refuse without queuing an encounter");roster.list=savedRoster;
local nativeStart=::World.State.startScriptedCombat;
::World.State.startScriptedCombat=function(p,a,b,c){return false;};
check(t.startBattle()==false && !t.Armed && calls.len()==0,"native queue refusal disarms without fabricating a ready encounter");::World.State.startScriptedCombat=nativeStart;
local update=hooks["scripts/states/world_state"].onUpdate(function(){return 17;});
check(update.call({})==17 && calls.len()==0 && !t.Prepare && !t.Battle && !t.Archive && !t.Armed,"normal builds' default-off controls have no effects");
t.Battle=true;::World.Events.m.ActiveEvent={};update.call({});
check(t.Battle && calls.len()==0,"native active events defer fixture battle");::World.Events.m.ActiveEvent=null;
D.Loading=true;update.call({});D.Loading=false;check(t.Battle && calls.len()==0,"loading defers fixtures");
::Tactical.State={};update.call({});::Tactical.State=null;check(t.Battle && calls.len()==0,"tactical sessions defer world controls");
update.call({});local p=::World.State.props;
check(!t.Battle && t.Armed && p.DCDMemorialTestBattle && p.Entities.len()==2 && p.Players.len()==3,"opt-in native encounter includes two enemies and company players");
check(p.Entities[0].Faction==3 && p.Entities[0].Variant==0 && !("Faction" in ::Const.World.Spawn.Troops.BanditThug),"native troop template cloned without global mutation");
check(p.Players!=roster.list && p.IsLootingProhibited && !p.IsFogOfWarVisible,"battle owns its player array and needs no loot/grinding");
local state={m={StrategicProperties=p},loading=false,scenario=false,ended=false,isScenarioMode=function(){return this.scenario;},isInLoadingScreen=function(){return this.loading;},isBattleEnded=function(){return this.ended;}};
state.loading=true;t.resolve(state);check(calls.len()==1 && t.Armed,"wait for native loading screen");state.loading=false;
::Time.Round=0;t.resolve(state);check(calls.len()==1 && t.Armed,"wait for first native round");::Time.Round=1;
second.placed=false;t.resolve(state);check(calls.len()==1 && t.Armed,"missing fixture placement prevents irreversible deaths");second.placed=true;
t.resolve(state);
check(calls.len()==5 && calls[1].name=="EnemyOne" && calls[1].killer=="FixtureOne" && calls[2].name=="FixtureOne" && calls[3].name=="FixtureTwo" && calls[4].name=="EnemyTwo","final credited kill precedes exactly two fixture deaths");
check(calls[2].fatality==::Const.FatalityType.Decapitated && calls[3].fatality==::Const.FatalityType.Decapitated && calls[4].killer=="Original","native definite fatality and original survivor finish encounter");
check(!t.Armed && !p.DCDMemorialTestBattle,"fixture cannot resolve a second time");t.resolve(state);check(calls.len()==5,"repeat update harmless");
t.Armed=true;state.m.StrategicProperties={};t.resolve(state);check(!t.Armed && calls.len()==5,"unrelated battle disarms stale test request");
::World.Flags.set("DCD.Test.MemorialPrepared",true);t.prepare();check(calls.len()==5,"fixture recruitment is once per campaign");
::Math <- {max=function(a,b){return a>b?a:b;}};
local archive={Records={},Links=[]},rows=[],ensured=0;
D.Characters <- {ensureRoster=function(){ensured++;}};D.Memorials <- {current=function(){return archive;}};
dofile(root+"/mod/dynamic_character_dossier/core/store.nut");
D.MemorialArchive <- {project=function(s){return s;},maxUID=function(a){return 200;},
    uids=function(a){local result=[];foreach(snapshot in a.Records)result.push(snapshot.MemorialUID);return result;},
    get=function(a,uid){return uid.tostring() in a.Records ? ::DynamicCharacterDossier.Store.copy(a.Records[uid.tostring()]) : null;},
    rowUID=function(a,i,row){return a.Links[i].UID==row.DCDSnapshot.UID?a.Links[i].UID:null;}};
dofile(root+"/mod/dynamic_character_dossier/integration/fixture_archive.nut");
D.FixtureArchive.snapshot=function(uid,profile,catalogue=2,entries=null){return {UID=uid,MemorialUID=uid,OriginalDossierUID=uid,Fixture="DCD archive stress",FixtureProfile=profile,Name="Archive check "+uid,Death={Day=3,Cause="Unknown"},DaysWithCompany=1,Counters={battles=1,kills=0}};};
::World.Statistics <- {getFallen=function(){return rows;},addFallen=function(row){rows.push(row);archive.Records[row.DCDSnapshot.UID.tostring()] <- row.DCDSnapshot;archive.Links.push({UID=row.DCDSnapshot.UID});}};
t.Archive=true;D.Loading=true;update.call({});D.Loading=false;
check(t.Archive && rows.len()==0,"loading defers archive seeding");update.call({});
check(!t.Archive && ensured==1 && rows.len()==100 && roster.list.len()==3 && calls.len()==5,"archive fixture adds records without deaths or actor mutation");
check(::World.Flags.getAsInt("DCD.NextUID")==300 && archive.Records["201"].FixtureProfile=="maximum","fixture reserves independent UIDs above archived identities");
t.prepareArchive();check(rows.len()==100 && ensured==1,"archive fixture once-per-campaign guard prevents duplicate rows");
D.TestMode <- true;t.validateArchive();check(archive.Records.len()==100,"loaded fixture validates exact identity and links");
archive.Records["201"].Counters.kills=1;local rejected=false;try{t.validateArchive();}catch(e){rejected=true;}
check(rejected,"changed loaded fixture rejected");archive.Records["201"].Counters.kills=0;
archive.Links[0].UID=202;rejected=false;try{t.validateArchive();}catch(e){rejected=true;}
check(rejected,"wrong loaded fixture mapping rejected");archive.Links[0].UID=201;
delete archive.Records["201"];rejected=false;try{t.validateArchive();}catch(e){rejected=true;}
check(rejected,"missing loaded fixture rejected");D.TestMode=false;t.validateArchive();
check(true,"normal package does not run expensive fixture equality checks");
// Extend existing controls harness: the native scene/attribution is tested by
// the observer harness, while this checks scope and safe automatic resolution.
first.getFlags().set("DCD.Test.DeedsRole",1);second.getFlags().set("DCD.Test.DeedsRole",2);original.getFlags().set("DCD.Test.DeedsRole",3);
dofile(root+"/mod/dynamic_character_dossier/integration/test_deeds.nut");
local deeds=D.TestDeeds,baselineCalls=calls.len();
roster.list=[original];check(deeds.startBattle()==false && D.TestLastStatus.find("Refused:")==0 && calls.len()==baselineCalls,"missing Deeds roles visibly refuse without native side effects");roster.list=savedRoster;
check(deeds.startBattle(false,true)==false && D.TestLastStatus.find("Refused:")==0 && calls.len()==baselineCalls,"unprepared Story route cannot borrow Deeds roles");
check(!deeds.Prepare && !deeds.Battle && !deeds.Arena && !deeds.Memorial && !deeds.Armed,"Deeds controls disabled by default");
deeds.startBattle();p=::World.State.props;
check(p.CombatID=="SunkenLibrary" && p.Players.len()==2 && p.Players.find(original)==null && p.Entities.len()==8,"synthetic native library ID deploys only designated fixture participants");
::Tactical.Entities.hostiles=[];for(local i=0;i<8;i++)::Tactical.Entities.hostiles.push(actor("DeedsEnemy"+i,0));
state.m.StrategicProperties=p;state.loading=true;deeds.resolve(state);
check(deeds.Armed && calls.len()==baselineCalls+1,"Deeds resolution waits for native scene readiness");state.loading=false;
deeds.resolve(state);
check(!deeds.Armed && calls.len()==baselineCalls+9,"exactly eight enemy deaths resolve the fixture once");
foreach(index,call in calls) if(index>baselineCalls)check(call.killer=="FixtureTwo","threshold recruit receives all credited kills");
deeds.resolve(state);check(calls.len()==baselineCalls+9,"repeated frame cannot resolve the Deeds fixture again");
deeds.startBattle(true);p=::World.State.props;state.m.StrategicProperties=p;
::Tactical.Entities.hostiles=[actor("MemorialEnemy",0)];baselineCalls=calls.len();deeds.resolve(state);
check(calls.len()==baselineCalls+2 && calls[baselineCalls].name=="FixtureOne" && calls[baselineCalls].fatality==::Const.FatalityType.Decapitated && calls[baselineCalls+1].killer=="FixtureTwo","memorial helper uses real tactical death before native survivor finishes the encounter");
print("PASS "+checks+" memorial fixture boundary checks\n");
