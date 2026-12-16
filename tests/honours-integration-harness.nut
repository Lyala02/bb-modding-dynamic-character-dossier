// Real native queryData/addFallen and production honours wrappers. The narrow
// actor facade permits native removal to make all later actor reads fail.
local root=vargv[0],checks=0,hooks={},callbacks={},warnings=[],roster=[],deployed=[],survivors=[],tactical=true,registered=[];
function check(value,label){if(!value)throw "FAIL "+label;checks++;}
function throws(fn,label){local caught=false;try{fn();}catch(e){caught=true;}check(caught,label);}
seterrorhandler(function(e){if(["native load error","native collect error"].find(e)==null)print("AN ERROR HAS OCCURED ["+e+"]\n");});
::logWarning <- function(value){warnings.push(value);};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Hooks <- {registerJS=function(value){registered.push(value);},registerCSS=function(value){registered.push(value);}};
::World <- {};
::Tactical <- {State=null,Entities={getAllInstancesAsArray=function(){return deployed;}},getSurvivorRoster=function(){return {getAll=function(){return survivors;}};}};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=3,MH={hook=function(path,fn){
    local q={queryData=null,onDCDHonoursPresentation=null,addFallen=null,onDeserialize=null,onInit=null,gatherBrothers=null,setScreen=null};
    if(!(path in hooks)){hooks[path] <- [];callbacks[path] <- [];}
    hooks[path].push(q);callbacks[path].push(fn);fn(q);
}}};
foreach(file in ["core/store","core/milestones","core/personal_records","core/memorial_archive","core/honours"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier;
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
D.Characters <- {unwrap=function(value){return typeof value=="instance" && value instanceof ::WeakTableRef ? value.get() : value;},active=function(bro){return roster.find(this.unwrap(bro))!=null;},get=function(bro){return bro.m.DCDData;},day=function(){return 10;}};
D.Personalization <- {ready=function(){return true;}};
D.DistinctionRuntime <- {locked=function(){return tactical;}};
local archive=D.MemorialArchive.newData();D.Memorials <- {current=function(){return archive;}};
dofile(root+"/mod/dynamic_character_dossier/integration/honours.nut");
local R=D.HonoursRuntime;
dofile("C:/path/to/reference/dossier/vanilla/scripts/ui/screens/tactical/tactical_combat_result_screen.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
function latest(path,key){local result=null;foreach(q in hooks[path])if(q[key]!=null)result=q[key];return result;}
function brother(id,uid) {
    local f={UID=uid,Wins=0,getAsInt=function(key){return key=="ArenaFightsWon" ? this.Wins : this.UID;},
        increment=function(key,n){if(key=="ArenaFightsWon")this.Wins+=n;}};
    return {ID=id,Removed=false,m={DCDData=::DynamicCharacterDossier.Store.newData(uid,10,1,0,0,false)},
        getID=function(){if(this.Removed)throw "removed actor read";return this.ID;},
        getFlags=function(){if(this.Removed)throw "removed actor read";return f;},getName=function(){return "Hermann";},isAlive=function(){return !this.Removed;}};
}
local resets=[];
function state() {return {Scenario=false,m={CombatResultRoster=[],StrategicProperties={IsArenaMode=false},DCDCombatContext={Participants={},ParticipantUIDs={},Encounter="Old Watchtower"},
    TacticalCombatResultScreen={m={JSHandle={asyncCall=function(method,data){resets.push({Method=method,Data=data});}}}}},
    isScenarioMode=function(){return this.Scenario;}};}
function start(brothers) {
    local s=state();roster=brothers;deployed=brothers;survivors=[];::Tactical.State=::WeakTableRef(s);tactical=true;
    foreach(bro in brothers){s.m.DCDCombatContext.Participants[bro.ID] <- bro.m.DCDData.Counters.kills;s.m.DCDCombatContext.ParticipantUIDs[bro.ID] <- bro.getFlags().UID;}
    R.begin(s);check(R.Start!=null && R.Start.Cohort.len()==brothers.len(),"exact deployed baseline captured");return s;
}
function earn(bro,id,kills=0){local D=::DynamicCharacterDossier;D.Milestones.award(bro.m.DCDData,id,10,"test");bro.m.DCDData.Counters.kills+=kills;if(kills>0)D.Records.considerBest(bro.m.DCDData,kills,10,false);}
function finalSnapshot(bro){local result=::DynamicCharacterDossier.Store.copy(bro.m.DCDData);result.OriginalDossierUID <- result.UID;result.MemorialUID <- result.UID;result.Death <- {Kind="battle",Day=10,Cause="Slain"};return result;}
local a=brother(101,1),b=brother(102,2),s=start([a,b]);
earn(a,"first_blood",4);earn(b,"champions_bane");s.m.CombatResultRoster=[a,b];R.observeOutcome(s,true,{},false);
local calls=0,collect=latest("scripts/states/tactical_state","gatherBrothers")(function(victory){calls++;return 91;});
check(collect.call(s,true)==91 && calls==1 && R.Start==null && R.Completed.AwardCount==1,"native collector return preserved and one plain sheet finalized");
check(R.Completed.Entries.len()==2 && R.Completed.Entries[1].UID==1,"PB of another deployed brother supplements the meaningful award");
collect.call(s,true);check(calls==2 && R.Completed.AwardCount==1,"repeated native collect cannot replay completed honours");
local native=clone ::tactical_combat_result_screen,queries=0;
native.onQueryCombatInformation=function(){queries++;return {Native=true};};native.onQueryStatistics=function(){return [{NativeStat=11}];};native.onQueryItemList=function(id){return id;};
native.queryData=latest("scripts/ui/screens/tactical/tactical_combat_result_screen","queryData")(native.queryData);
local view=native.queryData();check(queries==1 && view.statistics[0].NativeStat==11 && view.foundLoot=="tactical-combat-result-screen.found-loot" && view.DCDHonours.AwardCount==1,"actual native results query stays intact with detached additive honours");
view.DCDHonours.Entries[0].Title="browser overwrite";check(R.Completed.Entries[0].Title!="browser overwrite","UI cannot rewrite transient completed state");
check(R.peekNotice(2)==null,"battle lock suppresses world fallback");tactical=false;
local notice=R.peekNotice(2),again=R.peekNotice(2);check(notice!=null && again!=null && notice.BattleID==again.BattleID,"projection peeks do not consume next-dossier notice");
notice.Text="browser overwrite";check(R.peekNotice(2).Text!="browser overwrite","fallback DTO is detached");
check(R.peekNotice(1)==null,"PB-only brother has no standalone fallback notice");
check(!R.acknowledgeNotice(2,D.CampaignEpoch+1,R.Completed.BattleID) && !R.acknowledgeNotice(2,D.CampaignEpoch,R.Completed.BattleID+1),"stale epoch and battle acknowledgements fail closed");
local payload={Epoch=D.CampaignEpoch,BattleID=R.Completed.BattleID,Available=true};
check(R.presentation(payload) && R.peekNotice(2)==null,"available safe results button suppresses fallback");payload.Available=false;
check(R.presentation(payload) && R.peekNotice(2)!=null,"occupied slot restores fallback");
check(R.acknowledgeNotice(2.0,D.CampaignEpoch.tofloat(),R.Completed.BattleID.tofloat()) && R.peekNotice(2)==null,"actual matching dossier acknowledgement consumes only that brother once");
foreach(bad in [null,false,{}, {Epoch=3,BattleID=0,Available=true},{Epoch=3,BattleID=1,Available=1}])check(!R.presentation(bad),"malformed presentation acknowledgement rejected");
// Runtime IDs can be reused. The exact object and stable UID are both required.
a=brother(101,3);s=start([a]);earn(a,"killer",4);local impostor=brother(101,4);roster=[impostor];s.m.CombatResultRoster=[impostor];R.observeOutcome(s,true,{},false);collect.call(s,true);
check(R.Completed==null,"reused native ID or replacement object cannot inherit the deployed actor honours");
a=brother(101,5);s=start([a]);earn(a,"killer");a.getFlags().UID=6;s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);
check(R.Completed==null,"same native actor with changed stable UID fails closed");
// Real native addFallen is wrapped around the existing archive commit: snapshot
// is consumed inside that callback, then actor access becomes invalid.
a=brother(101,7);s=start([a]);earn(a,"killer",5);D.Records.considerBest(a.m.DCDData,6,10,true);a.m.DCDData.Counters.kills=6;
local snapshot=finalSnapshot(a);snapshot.Name <- "Rolf";snapshot.Title <- "the Last";
local fallen={DCDSnapshot=snapshot},manager=clone ::statistics_manager;manager.m={Fallen=[]};
local nativeAdd=manager.addFallen,adds=0;
manager.addFallen=latest("scripts/statistics/statistics_manager","addFallen")(function(row){adds++;local snap=row.DCDSnapshot;delete row.DCDSnapshot;nativeAdd.call(this,row);D.MemorialArchive.add(archive,snap);a.Removed=true;roster=[];});
manager.addFallen(fallen);check(adds==1 && manager.m.Fallen[0]==fallen && ! ("DCDSnapshot" in fallen) && R.Start.Cohort[0].Actor==null,"committed fatal final is captured without retaining removed native actor");
s.m.CombatResultRoster=[];R.observeOutcome(s,true,{},false);collect.call(s,true);
check(R.Completed.AwardCount==1 && R.Completed.Entries[0].Fatal && R.Completed.Entries[1].Fatal && R.Completed.Entries[1].Outcome=="unknown","fatal award and final observed best survive removal without victory attribution");
check(R.Completed.Entries[0].Name=="Rolf the Last" && R.Completed.Entries[1].Name=="Rolf the Last","fatal honours use the committed final name without reading a removed actor");
// Left-behind archival happens after wrapped observers, rather than addFallen.
a=brother(101,8);s=start([a]);earn(a,"killer",5);survivors=[a];local left=finalSnapshot(a);
local leftCollector=latest("scripts/states/tactical_state","gatherBrothers")(function(victory){
    R.observeOutcome(this,false,{},true);a.Removed=true;roster=[];this.m.CombatResultRoster=[];
    D.MemorialArchive.add(archive,left);return "native left behind";
});
check(leftCollector.call(s,false)=="native left behind" && R.Completed.AwardCount==1 && R.Completed.Entries[0].Fatal,"outer collection sees committed left-behind final without reading destroyed actor");
local prior=brother(111,8),priorState=start([prior]);survivors=[prior];
check(R.prepareFallen({DCDSnapshot=finalSnapshot(prior)})==null && R.prepareLeftBehind(priorState,false).len()==0,"a pre-existing memorial with reused UID is never replayed as this deployment's fatal final");
a=brother(101,9);s=start([a]);earn(a,"killer");survivors=[a];leftCollector=latest("scripts/states/tactical_state","gatherBrothers")(function(victory){R.observeOutcome(this,false,{},true);a.Removed=true;roster=[];this.m.CombatResultRoster=[];});
leftCollector.call(s,false);check(R.Completed==null,"missing final archive cannot fabricate a left-behind award");
a=brother(101,10);s=start([a]);earn(a,"killer");s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{[101]=true},false);collect.call(s,true);
check(R.Completed.Entries[0].Outcome=="withdrawal","individual retreat remains withdrawal despite company victory");
local oldID=R.Completed.BattleID;R.reset();check(R.Start==null && R.Completed==null && R.peekNotice(10)==null && resets[resets.len()-1].Method=="dcdResetHonours" && resets[resets.len()-1].Data.BattleID>oldID,"reset invalidates both backend and mounted frontend identities");
a=brother(101,11);s=start([a]);s.Scenario=true;R.begin(s);check(R.Start==null,"scenario battles never create campaign recognition");
s.Scenario=false;D.Loading=true;R.begin(s);check(R.Start==null && R.view()==null,"loading does not manufacture deployment context");D.Loading=false;
deployed=[a];delete s.m.DCDCombatContext.ParticipantUIDs[101];R.begin(s);check(R.Start==null,"missing exact UID context skips whole recognition instead of partial guessing");
s=start([a]);local loading=latest("scripts/states/tactical_state","onDeserialize")(function(input){throw "native load error";});
throws(function(){loading.call(s,null);},"native load error preserved");check(R.Start==null && R.Completed==null,"failed native load still clears transient honour state");
s=start([a]);local failure=latest("scripts/states/tactical_state","gatherBrothers")(function(victory){throw "native collect error";});
throws(function(){failure.call(s,true);},"native collector error preserved");check(R.Start==null && R.Completed==null,"failed native collector cannot leave replayable native actor references");
check(registered.len()==2 && registered[0]=="ui/mods/dynamic_character_dossier/honours.js" && registered[1]=="ui/mods/dynamic_character_dossier/honours.css","only own frontend resources are registered");
// Exercise installed ModernHooks itself: a fake q table would accept `=` on a
// new direct callback, but the native proxy correctly requires `<-`.
::Hooks.warn <- function(value){};::Hooks.error <- function(value){throw value;};::Hooks.errorAndThrow <- function(value){throw value;};
dofile("C:/path/to/reference/dossier/modern_hooks/modern_hooks/q_object.nut");
local prototype=clone ::tactical_combat_result_screen,mod={getID=function(){return "test.dcd";},getName=function(){return "DCD harness";}};
local proxy=::Hooks.__Q.Q(mod,"scripts/ui/screens/tactical/tactical_combat_result_screen",prototype);
callbacks["scripts/ui/screens/tactical/tactical_combat_result_screen"][0](proxy);
check("onDCDHonoursPresentation" in prototype && typeof prototype.onDCDHonoursPresentation=="function","installed ModernHooks installs own direct callback through a new slot");
check(!prototype.onDCDHonoursPresentation(null),"native ModernHooks callback invokes production strict guards");
prototype.onQueryCombatInformation=function(){return {Native=true};};prototype.onQueryStatistics=function(){return [];};prototype.onQueryItemList=function(id){return id;};
check(prototype.queryData().combatInformation.Native,"installed ModernHooks wrapper preserves real native queryData behavior");
// Run the installed native left-behind collector too. Its addFallen call has no
// DCDSnapshot; the existing memorial wrapper commits after the collector returns.
::inherit <- function(path,value){return value;};
::Const <- {FatalityType={None=0},FactionType={Barbarians=1},Combat={MiasmaTimeout=1,FireTimeout=1,SmokeTimeout=1}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/states/tactical_state.nut");
a=brother(101,12);s=start([a]);earn(a,"killer",5);survivors=[a];
a.isAlive <- function(){return false;};a.getDaysWithCompany <- function(){return 10;};a.getBackground <- function(){return {getID=function(){return "background.farmhand";}};};
a.getLifetimeStats <- function(){return {Kills=this.m.DCDData.Counters.kills,Battles=3};};
local deathCalls=0;a.getSkills <- function(){return {onDeath=function(fatality){deathCalls++;}};};a.die <- function(){this.Removed=true;};
manager=clone ::statistics_manager;manager.m={Fallen=[]};
::World.getTime <- function(){return {Days=9};};::World.Statistics <- manager;
::World.getPlayerRoster <- function(){return {remove=function(bro){roster.remove(roster.find(bro));},getSize=function(){return roster.len();}};};
::World.FactionManager <- {getFactionOfType=function(type){return null;}};
::Tactical.getCasualtyRoster <- function(){return {getAll=function(){return [];}};};::Tactical.getRetreatRoster <- function(){return {getAll=function(){return [];}};};
s.Tactical <- ::Tactical;s.World <- ::World;s.Math <- ::Math;s.Const <- ::Const;
local actualCollect=::tactical_state.gatherBrothers,actualFinal=finalSnapshot(a);
s.gatherBrothers <- latest("scripts/states/tactical_state","gatherBrothers")(function(victory){
    actualCollect.call(this,victory);R.observeOutcome(this,victory,{},true);D.MemorialArchive.add(archive,actualFinal);
});
s.gatherBrothers(false);
check(manager.m.Fallen.len()==1 && manager.m.Fallen[0].KilledBy=="Left to die" && deathCalls==1 && roster.len()==0 && a.Removed,"installed native collector performs exact left-behind removal and native obituary insertion");
check(R.Completed!=null && R.Completed.Entries[0].Fatal && R.Completed.Entries[0].UID==12 && R.Start==null,"production outer honours completion sees final archive committed after actual native removal");
// Native arena victories are applied by Success.start on the world contract
// update, after gatherBrothers/results. Exercise that real screen and setter.
dofile(root+"/mod/dynamic_character_dossier/core/observations.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/contracts/contract.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/contracts/contracts/arena_contract.nut");
local activeContract=null,contractCalls=0;
::World.Contracts <- {getActiveContract=function(){return activeContract;}};
::World.getPlayerRoster=function(){return {getAll=function(){return roster;}};};
manager.getFlags <- function(){return {getAsInt=function(key){return 0;}};};
::Const.ItemSlot <- {Accessory=1};::Const.Strings <- {getArticle=function(name){return "an ";}};
::new <- function(path){return {getIcon=function(){return "ui/test.png";},getName=function(){return "Arena Fighter";}};};
function arenaContract() {
    local result={m={Screens=[],ActiveScreen=null,Flags={},TempFlags={}},getType=function(){return "contract.arena";},
        getScreen=::contract.getScreen,buildText=function(text){return text;}}.setdelegate(getroottable());
    ::arena_contract.createScreens.call(result);
    local nativeSet=::contract.setScreen;
    result.setScreen <- latest("scripts/contracts/contract","setScreen")(function(screen,restart=true) {
        contractCalls++;local returned=nativeSet.call(this,screen,restart);
        // This is the existing observer's post-native roster reconciliation.
        foreach(bro in roster)D.Observations.arena(bro.m.DCDData,bro.getFlags().getAsInt("ArenaFightsWon"),10);
        return returned;
    });
    return result;
}
function arenaBrother(id,uid,wins) {
    local bro=brother(id,uid);bro.getFlags().Wins=wins;
    bro.m.DCDData.Counters.arena_victories <- wins;bro.m.DCDData.LastArenaWins <- wins;
    D.Milestones.evaluate(bro.m.DCDData,0);
    bro.Collar <- true;
    bro.getItems <- function(){return {getItemAtSlot=function(slot){return bro.Collar ? {getID=function(){return "accessory.arena_collar";}} : null;}};};
    bro.getSkills <- function(){return {add=function(skill){},removeByID=function(id){}};};
    return bro;
}
function arenaStart(brothers,contract) {
    activeContract=contract;local result=start(brothers);result.m.StrategicProperties.IsArenaMode=true;
    R.begin(result);check(R.Start.Arena!=null,"exact current arena contract weak baseline captured");return result;
}
local c=arenaContract();a=arenaBrother(101,20,4);s=arenaStart([a],c);s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);
check(R.Completed==null && R.ArenaPending!=null && a.getFlags().Wins==4,"tactical results never fabricate a future arena award");
tactical=false;c.setScreen("Success");
check(a.getFlags().Wins==5 && D.Milestones.has(a.m.DCDData,"arena_blooded"),"installed native arena Success.start increments wins before reconciliation");
check(R.ArenaPending==null && R.Completed.AwardCount==1 && R.Completed.Entries[0].MilestoneID=="arena_blooded","late native threshold creates exactly one deferred arena honour");
local arenaNotice=R.peekNotice(20);check(arenaNotice!=null && arenaNotice.MilestoneIDs.len()==1 && arenaNotice.MilestoneIDs[0]=="arena_blooded","late rank has a world Dossier fallback with exact displayed IDs");
arenaNotice.MilestoneIDs[0]="killer";check(R.peekNotice(20).MilestoneIDs[0]=="arena_blooded","notice ID list is detached");
check(R.acknowledgeNotice(20,D.CampaignEpoch,R.Completed.BattleID,["arena_blooded"]) && R.peekNotice(20)==null,"exact late notice acknowledgement consumes the arena rank once");
c.setScreen("Success",false);check(R.Completed.AwardCount==1 && R.peekNotice(20)==null,"repeated native success cannot replay honoured rank");
foreach(threshold in [25,50]) {
    c=arenaContract();a=arenaBrother(101,20+threshold,threshold-1);s=arenaStart([a],c);
    earn(a,"killer");s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);
    R.presentation({Epoch=D.CampaignEpoch,BattleID=R.Completed.BattleID,Available=true});tactical=false;
    check(R.peekNotice(a.getFlags().UID)==null,"accessible tactical honours stay quiet before late arena award");
    c.setScreen("Success");local notice=R.peekNotice(a.getFlags().UID),id=threshold==25 ? "arena_champion" : "arena_legend";
    check(notice!=null && notice.MilestoneID==id && notice.MilestoneIDs.len()==1,"late "+id+" alone is eligible even when earlier tactical button was available");
    check(R.Completed.AwardCount==2 && R.Completed.Entries.len()==2,"arena rank appends without replacing earlier tactical honours");
}
// A late rank can arrive between projecting and acknowledging an earlier notice.
c=arenaContract();a=arenaBrother(101,80,24);s=arenaStart([a],c);earn(a,"killer");s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);tactical=false;
local early=R.peekNotice(80);c.setScreen("Success");
check(R.acknowledgeNotice(80,early.Epoch,early.BattleID,early.MilestoneIDs),"earlier displayed notice may still be acknowledged after late award");
check(R.peekNotice(80).MilestoneID=="arena_champion","an old acknowledgement cannot consume the later unseen arena rank");
foreach(ids in [[],["killer"],["arena_champion","arena_champion"],["winters_bane"],[false]])
    check(!R.acknowledgeNotice(80,early.Epoch,early.BattleID,ids),"malformed/stale/unearned notice IDs fail closed");
check(R.acknowledgeNotice(80,early.Epoch,early.BattleID,["arena_champion"]) && R.peekNotice(80)==null,"each milestone in one battle is acknowledged independently");
// Exact weak contract, deployed actor, positive wins and settled campaign gates.
foreach(kind in ["wrong_contract","inactive_contract","wrong_screen","actual_screen","uid","replacement","removed","epoch","reset","loss","missing_increment","double_increment","locked"]) {
    c=arenaContract();a=arenaBrother(101,90,24);s=arenaStart([a],c);s.m.CombatResultRoster=[a];
    R.observeOutcome(s,kind!="loss",{},kind=="loss");collect.call(s,kind!="loss");tactical=false;
    if(kind=="wrong_contract")R.settleArena(arenaContract(),"Success");
    else if(kind=="wrong_screen")R.settleArena(c,"Overview");
    else {
        c.m.ActiveScreen={ID=kind=="actual_screen" ? "Failure1" : "Success"};
        if(kind=="inactive_contract")activeContract=arenaContract();
        if(kind=="uid")a.getFlags().UID++;
        if(kind=="replacement")roster=[arenaBrother(101,90,25)];
        if(kind=="removed")roster=[];
        if(kind=="epoch")D.CampaignEpoch++;
        if(kind=="reset")R.reset();
        if(kind=="locked")tactical=true;
        if(kind=="double_increment")a.getFlags().Wins=26;
        else if(kind!="missing_increment")a.getFlags().Wins=25;
        D.Observations.arena(a.m.DCDData,a.getFlags().Wins,10);
        R.settleArena(c,"Success");
    }
    check(R.Completed==null,"deferred arena honours reject "+kind);
    if(["wrong_contract","wrong_screen"].find(kind)!=null)check(R.ArenaPending!=null,"irrelevant contract/screen does not consume matching pending result");
}
// A deferred weak actor cannot keep an already removed brother alive.
c=arenaContract();a=arenaBrother(101,91,24);s=arenaStart([a],c);s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);tactical=false;
roster=[];deployed=[];s.m.CombatResultRoster=[];a=null;collectgarbage();
check(D.Characters.unwrap(R.ArenaPending.Brothers[0].Actor)==null,"only native weak actor handles survive deferred arena baseline");
R.settleArena(c,"Success");check(R.Completed==null && R.ArenaPending==null,"collected weak actor cannot fabricate a delayed arena award");
// A compatibility mod advancing the native counter before gatherBrothers must
// not cause the same arena milestone to be appended again at world settlement.
c=arenaContract();a=arenaBrother(101,92,24);s=arenaStart([a],c);a.getFlags().Wins=25;
D.Observations.arena(a.m.DCDData,25,10);s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);tactical=false;
check(R.Completed.AwardCount==1 && R.ArenaPending==null,"an arena rank already reflected in native tactical totals has no deferred baseline");
c.setScreen("Success");check(R.Completed.AwardCount==1,"an early native arena rank never appears twice");
// Explicitly attested awards still use the ordinary tactical sheet only.
c=arenaContract();a=arenaBrother(101,93,24);s=arenaStart([a],c);earn(a,"arena_champion");s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);
R.presentation({Epoch=D.CampaignEpoch,BattleID=R.Completed.BattleID,Available=true});tactical=false;c.setScreen("Success");
check(R.Completed.AwardCount==1 && R.peekNotice(93)==null,"a pre-existing tactical award is not duplicated into late fallback");
local renamed=brother(101,98);s=start([renamed]);renamed.getName=function(){return "Rudolf the Chosen";};earn(renamed,"killer");
s.m.CombatResultRoster=[renamed];R.observeOutcome(s,true,{},false);collect.call(s,true);
check(R.Completed.Entries[0].Name=="Rudolf the Chosen","native rename during combat appears under current name in honours");
// Native collar logic can update an unplaced actor too; only the captured
// tactical cohort is eligible for our description of that battle.
c=arenaContract();a=arenaBrother(101,94,24);local reserve=arenaBrother(102,95,24);s=arenaStart([a],c);
roster.push(reserve);s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);tactical=false;c.setScreen("Success");
check(reserve.getFlags().Wins==25 && R.Completed.AwardCount==1 && R.Completed.Entries[0].UID==94 && R.peekNotice(95)==null,"native collar credit never gives an undeployed reserve battle honours");
// Native WeakTableRef contract handles are not a campaign owner either.
c=arenaContract();a=arenaBrother(101,96,24);s=arenaStart([a],c);s.m.CombatResultRoster=[a];R.observeOutcome(s,true,{},false);collect.call(s,true);tactical=false;
activeContract=null;c=null;collectgarbage();check(D.Characters.unwrap(R.ArenaPending.Contract)==null,"deferred weak contract can be collected after native contract removal");
local next=brother(103,97);s=start([next]);check(R.ArenaPending==null && R.LateArena.len()==0,"next combat drops deferred arena cohort and all late notice eligibility");
print("PASS "+checks+" honours integration checks\n");
