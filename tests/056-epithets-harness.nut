// Production world/screen gates and the installed native rename method. Actor
// and rendering services are narrow facades, not native gameplay acceptance.
local root=vargv[0],checks=0,hooks={},day=20,tactical=false;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rows(data){local n=0;foreach(row in data.History)if(row.Type=="name_changed")n++;return n;}
::inherit <- function(path,definition){return definition;};
::Math <- {max=function(a,b){return a>b?a:b;},maxf=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={PermanentInjury=2},Items={ItemFilter={All=0}},CharacterScreen={ErrorCode={FailedToFindEntity=1}}};
::logInfo <- function(text){};::logWarning <- function(text){};
dofile("C:/path/to/reference/dossier/vanilla/scripts/ui/screens/character/character_screen.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
function flags(){return {values={},has=function(key){return key in this.values;},get=function(key){return key in this.values?this.values[key]:false;},
    getAsInt=function(key){return key in this.values?this.values[key]:0;},set=function(key,value){this.values[key] <- value;},
    increment=function(key,n){this.set(key,this.getAsInt(key)+n);}};}
local roster={Brothers=[],getAll=function(){return this.Brothers;}},bindingRead={},bindingWrite={};
class NativeRoster {
    Source=null; __getTable=null; __setTable=null;
    constructor(source,read,write){this.Source=source;this.__getTable=read;this.__setTable=write;}
    function getAll(){return this.Source.Brothers;}
}
::World <- {Flags=flags(),State={m={}},getPlayerRoster=function(){return NativeRoster(roster,bindingRead,bindingWrite);},getTime=function(){return {Days=day};}};
::Tactical <- {isActive=function(){return tactical;},getEntityByID=function(id){foreach(b in roster.Brothers)if(b.getID()==id)return b;return null;}};
::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={},MH={hook=function(path,callback){
    local q={};foreach(name in ["create","onSerialize","onDeserialize","general_onUpdateNameAndTitle","show","onUpdate","startCombat",
        "startScriptedCombat","onCombatFinished","initMap","onHired","setScreen","onTurnStart","checkMorale","buildPropertiesForUse",
        "buildPropertiesForDefense","buildPropertiesForBeingHit"])q[name] <- null;
    if(!(path in hooks))hooks[path] <- [];hooks[path].push(q);callback(q);
}}};
::Hooks <- {registerCSS=function(path){check(path=="ui/mods/dynamic_character_dossier/epithets.css","owned title styling registered");}};
foreach(file in ["core/store","core/milestones","core/distinctions","core/apocryphal","core/camp_mentor","core/personal_records","core/epithets","core/observations","core/presentation",
    "integration/characters","api","integration/personalization","integration/distinctions","integration/epithets"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier;
local additional={trade_remembered="the Craftsman",learned_on_road="the Learned",blooded="the Blooded",
    first_blood="the Bloodletter",killer="the Slayer",mark_of_flight="the Uncaught",beyond_the_last_tale="the Unwritten"};
foreach(id,title in additional)check(D.Epithets.title(id)==title,"new title matches its distinction "+id);
local allTitles=D.Store.newData(501,1,1,0,0,false),seenTitles={};
foreach(def in D.Distinctions.Catalogue){local title=D.Epithets.title(def.ID);
    check(title!=null && title.len()>0,"every built-in distinction has a title: "+def.ID);
    check(!(title in seenTitles),"built-in titles remain distinct: "+def.ID);seenTitles[title] <- true;
    allTitles.Milestones[def.ID] <- 1;
}
check(D.Epithets.choices(allTitles,"Hermann").len()==D.Distinctions.highest(allTitles).len(),"only highest earned family titles are offered");
check(!D.Epithets.eligible(allTitles,"veteran") && D.Epithets.eligible(allTitles,"battle_hardened_100"),"superseded titles cannot be adopted");
local expectedProgressions=[
    [["company_hand","the Company Hand"],["old_guard","the Old Guard"],["company_pillar","the Company Pillar"],["company_relic","the Company Relic"]],
    [["veteran","the Veteran"],["seasoned","the Seasoned"],["battle_hardened_100","the Battle-Hardened"]],
    [["first_bout","the Arena Novice"],["arena_blooded","the Arena-Blooded"],["arena_contender","the Arena Contender"],["arena_champion","the Arena Champion"],["arena_legend","the Arena Legend"]],
    [["scarred_once","the Scarred"],["war_worn","the War-Worn"],["iron_remains","the Iron Remains"]],
    [["teacher","the Teacher"],["camp_mentor","the Camp Mentor"]]
];
foreach(chain in expectedProgressions) {
    local probe=D.Store.newData(500,1,1,0,0,false),priorRank=0;
    foreach(pair in chain) {
        check(D.Epithets.title(pair[0])==pair[1],"exact progression title "+pair[0]);
        check(D.Epithets.choices(probe,"Hermann").len()==(probe.Milestones.len()>0 ? 1:0),"unearned later titles stay unavailable "+pair[0]);
        D.Milestones.award(probe,pair[0],1,"title_test",null,false);
        local reward=D.Distinctions.definition(pair[0]);check(reward.Rank>priorRank,"title order follows reward ranks "+pair[0]);priorRank=reward.Rank;
        local offered=D.Epithets.choices(probe,"Hermann"),found=false;
        foreach(choice in offered)if(choice.MilestoneID==pair[0])found=choice.Title==pair[1] && choice.Preview=="Hermann "+pair[1];
        check(found && offered.len()==1,"current highest title fully replaces earlier suggestions "+pair[0]);
    }
}
D.UI <- {currentUpkeep=function(b){return {DailyWage=12,DailyProvisions=2};}};
function brother(id){local f=flags();return {m={DCDData=null,Name="Hermann",Title="the Watchful"},id=id,alive=true,
    stats={Battles=25,Kills=100,MostPowerfulVanquishedXP=0},
    getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
    getNameOnly=function(){return this.m.Name;},getTitle=function(){return this.m.Title;},getName=function(){return this.m.Name+" "+this.m.Title;},
    setName=function(value){this.m.Name=value;},setTitle=function(value){this.m.Title=value;},isAlive=function(){return this.alive;},
    isPlayerControlled=function(){return true;},getBackground=function(){return {getName=function(){return "Farmhand";}};},
    getDaysWithCompany=function(){return 100;},getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};}
};}
local a=brother(101),b=brother(102);roster.Brothers=[a,b];D.Characters.ensureRoster();local data=D.Characters.get(a),uid=data.UID;
local converterFail=false,nativeCalls=0;
::UIDataHelper <- {convertEntityToUIData=function(entity,active){nativeCalls++;if(converterFail)throw "native converter failed";
    return {id=entity.getID(),character={name=entity.getNameOnly(),title=entity.getTitle()},nativeMarker=17};}};
local personalHook=hooks["scripts/ui/screens/character/character_screen"][0];
local screen={m={JSHandle={},JSDataSourceHandle={}},visible=true,stash=true,
    isVisible=function(){return this.visible;},isInStashMode=function(){return this.stash;},
    general_onUpdateNameAndTitle=personalHook.general_onUpdateNameAndTitle(::character_screen.general_onUpdateNameAndTitle),
    helper_convertErrorToUIData=function(code){return {error=code};}}.setdelegate(getroottable());
::World.State.m.CharacterScreen <- screen;
function request(id="seasoned_killer"){return {entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,milestoneId=id,name=a.getNameOnly(),title=a.getTitle()};}
local offered=D.EpithetRuntime.projection(a);
check(offered.CanAdopt && offered.NameOnly=="Hermann" && offered.CurrentTitle=="the Watchful","live projection has native current name/title and world availability");
check(a.getTitle()=="the Watchful" && rows(data)==0,"projection never overwrites custom titles or manufactures a rename");
local count=offered.Choices.len();offered.Choices.clear();check(D.EpithetRuntime.projection(a).Choices.len()==count,"offers are detached derived rows");
check(!D.EpithetRuntime.action(screen,request("winters_bane")).Success,"unearned mythical title is rejected");
check(!D.EpithetRuntime.action(screen,request("no_such_title")).Success,"an unknown medal is not a title suggestion");
local result=D.EpithetRuntime.action(screen,request());
check(result.Success && a.getTitle()=="the Reaper" && a.getNameOnly()=="Hermann" && nativeCalls==1,"adoption uses native rename once and preserves name");
check(result.Brother.nativeMarker==17 && result.Dossier.Title=="the Reaper","normal native UI data and refreshed internal dossier returned");
check(rows(data)==1 && data.History.top().Type=="name_changed","actual adoption records one normal name-change memory");
check(!("Epithets" in data) && !("Epithets" in ::Dossier.get(a)) && !("PersonalDetails" in ::Dossier.get(a)),"no title-unlock ledger or internal projection leaks into API/save data");
D.EpithetRuntime.action(screen,request());check(nativeCalls==2 && rows(data)==1,"already adopted title refreshes native data without another rename");
local stale=request("old_guard");a.setTitle("the Captain's Choice");
result=D.EpithetRuntime.action(screen,stale);check(!result.Success && result.RefreshRequired && a.getTitle()=="the Captain's Choice","changed custom title wins over stale acceptance");
foreach(kind in ["uid","epoch","name","title"]) {
    local r=request("old_guard");if(kind=="uid")r.dossierUID++;else if(kind=="epoch")r.epoch++;else r[kind]+=" stale";
    check(!D.EpithetRuntime.action(screen,r).Success,"stale request rejected for "+kind);
}
tactical=true;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success && !D.EpithetRuntime.projection(a).CanAdopt,"tactical state blocks titles");tactical=false;
D.DistinctionRuntime.CombatLocked=true;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"deployment lock blocks titles");D.DistinctionRuntime.CombatLocked=false;
screen.visible=false;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"hidden native screen cannot mutate titles");screen.visible=true;
screen.stash=false;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"tactical ground inventory cannot adopt titles");screen.stash=true;
local original=::World.State.m.CharacterScreen;::World.State.m.CharacterScreen={};
check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"foreign screen handle rejected");::World.State.m.CharacterScreen=original;
a.alive=false;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"fallen actor cannot adopt a title");a.alive=true;
D.Loading=true;check(!D.EpithetRuntime.action(screen,request("old_guard")).Success,"load phase blocks mutation");D.Loading=false;
converterFail=true;seterrorhandler(function(e){if(e!="native converter failed")print("FAIL unexpected exception "+e+"\n");});
result=D.EpithetRuntime.action(screen,request("old_guard"));converterFail=false;
check(result.Success && result.Title=="the Old Guard" && !("Brother" in result),"committed native title survives a failed converter without replay");
check(rows(data)==2,"failed native response still records exactly one committed title change");
local detached=result.Dossier;detached.Title="Corrupted";check(a.getTitle()=="the Old Guard","response cannot mutate native actor");
local replacement=brother(a.id);replacement.getFlags().set("DCD.UID",uid);local r=request("seasoned_killer");roster.Brothers[0]=replacement;
check(!D.EpithetRuntime.action(screen,r).Success,"replacement actor with reused numeric identity cannot overwrite a changed name/title");roster.Brothers[0]=a;
local oldTitle=a.getTitle(),oldNativeCalls=nativeCalls;roster.Brothers=[a,a,b];
check(!D.EpithetRuntime.action(screen,request("veteran")).Success && nativeCalls==oldNativeCalls && a.getTitle()==oldTitle,"ambiguous repeated roster identity cannot mutate native title");
roster.Brothers=[::WeakTableRef(a),::WeakTableRef(b)];local originalState=::World.State;::World.State=::WeakTableRef(originalState);
result=D.EpithetRuntime.action(screen,request("veteran"));
check(result.Success && a.getTitle()=="the Veteran" && nativeCalls==oldNativeCalls+1,"native weak world/roster/entity handles still use one ordinary title rename");
roster.Brothers=[a,b];::World.State=originalState;
foreach(bad in [null,false,{}, {entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,milestoneId=false,name=a.getNameOnly(),title=a.getTitle()}])
    check(!D.EpithetRuntime.action(screen,bad).Success,"malformed earned-title request fails closed");
D.DistinctionRuntime.Setting={getValue=function(){return false;}};
check(D.EpithetRuntime.projection(a).CanAdopt && D.EpithetRuntime.action(screen,request("old_guard")).Success,"disabled gameplay rewards preserve opt-in earned titles");
D.DistinctionRuntime.Setting=null;
local definitions={};foreach(row in D.Epithets.Catalogue){check(D.Milestones.definition(row[0])!=null,"title refers to an existing stable medal "+row[0]);check(!(row[0] in definitions),"title medal mapping unique "+row[0]);definitions[row[0]] <- true;}
// The roster converter may project repeatedly before the player opens Dossier.
// Exercise the actual bridge separately from the honours runtime's own suite.
local acknowledged=0;
D.HonoursRuntime <- {peekNotice=function(id){return {Epoch=D.CampaignEpoch,BattleID=5,MilestoneID="old_guard",MilestoneIDs=["old_guard"],Text="Earned Old Guard."};},
    acknowledgeNotice=function(id,epoch,battleID,ids){if(id!=uid || epoch!=D.CampaignEpoch || battleID!=5 || typeof ids!="array" || ids.len()!=1 || ids[0]!="old_guard")return false;acknowledged++;return true;}};
local first=D.Personalization.project(a),second=D.Personalization.project(a);
check(acknowledged==0 && first.PersonalDetails.HonoursNotice.BattleID==5,"repeated roster projection does not consume fallback notice");
first.PersonalDetails.HonoursNotice.Text="Changed";check(second.PersonalDetails.HonoursNotice.Text=="Earned Old Guard.","notice projection is detached");
function noticeRequest(){return {entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,battleId=5,milestoneIds=["old_guard"]};}
check(personalHook.onDCDHonoursNotice.call(screen,noticeRequest()) && acknowledged==1,"visible current screen acknowledges exact notice identity");
foreach(key in ["entityId","dossierUID","epoch","battleId"]){local n=noticeRequest();n[key]++;check(!personalHook.onDCDHonoursNotice.call(screen,n),"notice rejects stale "+key);}
foreach(ids in [null,false,[],["killer"],["old_guard","old_guard"]]) {
    local n=noticeRequest();n.milestoneIds=ids;
    check(!personalHook.onDCDHonoursNotice.call(screen,n),"notice bridge refuses a different or malformed displayed milestone set");
}
screen.visible=false;check(!personalHook.onDCDHonoursNotice.call(screen,noticeRequest()),"hidden screen cannot consume notice");screen.visible=true;
D.DistinctionRuntime.CombatLocked=true;check(!personalHook.onDCDHonoursNotice.call(screen,noticeRequest()),"unsettled combat cannot consume notice");D.DistinctionRuntime.CombatLocked=false;
check(acknowledged==1,"rejected notice acknowledgements have no effect");
local nativeRename=screen.general_onUpdateNameAndTitle,renameCalls=0;
screen.general_onUpdateNameAndTitle=function(values) {
    renameCalls++;
    local converted=nativeRename.call(this,values);
    this.m.JSDataSourceHandle={};
    return converted;
};
result=D.EpithetRuntime.action(screen,request("seasoned_killer"));
check(!result.Success && !("Brother" in result) && a.getTitle()=="the Reaper" && renameCalls==1,
    "replaced datasource refuses a preconverted reply after one committed native title; no rename replay");
screen.general_onUpdateNameAndTitle=nativeRename;
// Native World.getPlayerRoster returns a fresh facade for the same owner.
local nativeRead={},nativeWrite={},plainRosterGetter=::World.getPlayerRoster;
::World.getPlayerRoster=function(){return {__getTable=nativeRead,__setTable=nativeWrite,getAll=function(){return roster.Brothers;}};};
local beforeRows=rows(data);
result=D.EpithetRuntime.action(screen,request("old_guard"));
check(result.Success && "Brother" in result && result.Brother.character.title=="the Old Guard",
    "fresh native roster facades publish one complete title refresh without reopening the screen");
check(rows(data)==beforeRows+1,"native facade rename is observed exactly once");
local guard=D.Personalization.captureReply(screen,a),savedRead=nativeRead,savedWrite=nativeWrite;
nativeRead={};check(!D.Personalization.replyCurrent(guard),"changed native roster read owner is rejected");nativeRead=savedRead;
nativeWrite={};check(!D.Personalization.replyCurrent(guard),"changed native roster write owner is rejected");nativeWrite=savedWrite;
check(D.Personalization.replyCurrent(guard),"both restored native owners admit the current reply");
::World.getPlayerRoster=plainRosterGetter;
check(typeof ::World.getPlayerRoster()=="instance","Modern Hooks-only roster fixture is a native instance, not a legacy table facade");
check(::World.getPlayerRoster()!=::World.getPlayerRoster(),"native getter allocates a fresh instance on every call");
local nativeGuard=D.Personalization.captureReply(screen,a),weakRosterTarget=::World.getPlayerRoster();
check(D.Characters.sameRosterOwner(nativeGuard.RosterOwner,D.Characters.rosterOwner(weakRosterTarget.weakref())),
    "fresh native weak reference retains the same binding tables and getter");
local originalBindingRead=bindingRead,originalBindingWrite=bindingWrite;
bindingRead={};check(!D.Personalization.replyCurrent(nativeGuard),"changed instance read binding is rejected");bindingRead=originalBindingRead;
bindingWrite={};check(!D.Personalization.replyCurrent(nativeGuard),"changed instance write binding is rejected");bindingWrite=originalBindingWrite;
::World.getPlayerRoster=function(){return NativeRoster(roster,bindingRead,bindingWrite);};
check(!D.Personalization.replyCurrent(nativeGuard),"changed native getter rejects stale reply even with identical members and binding tables");
::World.getPlayerRoster=plainRosterGetter;
check(D.Personalization.replyCurrent(nativeGuard),"fresh native instances with unchanged bindings admit the current reply");
class UnknownRoster {function getAll(){return roster.Brothers;}}
check(D.Characters.rosterOwner(UnknownRoster())==null,"unrecognized native instance fails closed");
check(D.Characters.rosterOwner(NativeRoster(roster,{},null))==null,"malformed native binding fails closed");
local plainOwner=D.Characters.rosterOwner(roster);
check(D.Characters.sameRosterOwner(plainOwner,D.Characters.rosterOwner(roster))
    && !D.Characters.sameRosterOwner(plainOwner,D.Characters.rosterOwner({})),"plain roster tables retain exact identity checks");
local noteRevision="PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0;
local noteRequest={action="add",entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,revision=noteRevision,text="Native roster regression note."};
local noteResult=D.Personalization.action(noteRequest,screen);
check(noteResult.Success && noteResult.NotesRevision==noteRevision+1 && "Dossier" in noteResult,
    "captain note commits once and returns its current projection with a native roster");
check(!D.Personalization.action(noteRequest,screen).Success && data.PersonalRecords.NotesRevision==noteRevision+1,
    "stale native-roster note submission cannot commit a duplicate");
noteRequest.action="delete";noteRequest.noteId <- noteResult.NoteID;noteRequest.revision=noteResult.NotesRevision;
check(D.Personalization.action(noteRequest,screen).Success,"native-roster regression note can be removed through the normal guarded action");
local warnings=[],P=D.Personalization;
::logWarning=function(text){warnings.push(text);};
guard=P.captureReply(screen,a);
local badGuard=clone guard;badGuard.Epoch++;
check(!P.replyCurrent(badGuard) && warnings.len()==0,"normal packages retain silent guarded refusal");
D.TestMode=true;
check(P.replyCurrent(guard) && warnings.len()==0,"successful Test replies do not emit rejection diagnostics");
function rejected(predicate,callback,expectedUID=null) {
    if(expectedUID==null)expectedUID=uid;
    warnings.clear();
    check(!callback(),"diagnostic preserves refusal for "+predicate);
    check(warnings.len()==1 && warnings[0].find("[DCD] REFRESH_GUARD predicate="+predicate+" ")==0,
        "one named diagnostic for "+predicate);
    check(warnings[0].find(" uid="+expectedUID+" ")!=null && warnings[0].find(" expectedEpoch=")!=null,
        "diagnostic includes actor/campaign identity without player note text");
}
foreach(entry in [
    ["Epoch",guard.Epoch+1,"campaign_epoch"], ["Flags",{},"world_flags_owner"],
    ["WorldState",{},"world_state_owner"], ["Statistics",{},"statistics_owner"],
    ["RosterOwner",{Read={},Write={}},"roster_owner"], ["TacticalActive",true,"tactical_active"],
    ["TacticalState",{},"tactical_state_owner"], ["JSHandle",{},"screen_handle"],
    ["DataSourceHandle",{},"datasource_handle"], ["ActorFlags",{},"actor_flags_owner"],
    ["Data",{},"actor_data_owner"], ["NotesRevision",guard.NotesRevision+1,"notes_revision"],
    ["DistinctionRevision",guard.DistinctionRevision+1,"distinction_revision"]
]) {
    local testGuard=clone guard;testGuard[entry[0]]=entry[1];
    rejected(entry[2],function(){return P.replyCurrent(testGuard);});
}
screen.visible=false;rejected("screen_visible",function(){return P.replyCurrent(guard);});screen.visible=true;
a.alive=false;rejected("actor_alive",function(){return P.replyCurrent(guard);});a.alive=true;
roster.Brothers=[b];rejected("roster_member",function(){return P.replyCurrent(guard);});roster.Brothers=[a,b];
badGuard=clone guard;badGuard.UID++;
rejected("selected_actor",function(){return P.replyCurrent(badGuard);},badGuard.UID);
roster.Brothers=[a,a,b];rejected("selection_ambiguous",function(){return P.replyCurrent(guard);});roster.Brothers=[a,b];
D.Loading=true;rejected("screen_visible",function(){return P.replyCurrent(guard);});D.Loading=false;
seterrorhandler(function(e){if(["diagnostic roster failure","diagnostic logger failure"].find(e)==null)print("FAIL unexpected exception "+e+"\n");});
::World.getPlayerRoster=function(){throw "diagnostic roster failure";};
rejected("exception",function(){return P.replyCurrent(guard);});
check(warnings[0].find("exception=diagnostic roster failure")!=null,"caught guard exception is not silently lost in Test mode");
::World.getPlayerRoster=plainRosterGetter;
foreach(predicate in ["reply_uid","reply_epoch","reply_notes_revision","reply_distinction_revision"]) {
    local projection=P.project(a);
    if(predicate=="reply_uid")projection.UID++;
    else if(predicate=="reply_epoch")projection.PersonalDetails.Epoch++;
    else if(predicate=="reply_notes_revision")projection.PersonalDetails.NotesRevision++;
    else projection.Distinctions.Revision++;
    local response={Success=true,Dossier=projection};
    rejected(predicate,function(){return P.nativeReply(screen,a,response,{id=a.id,character={}},guard).Success;});
    check(!("Brother" in response),"rejected projection never publishes native brother data");
}
warnings.clear();D.TestMode=false;
check(!P.replyCurrent(badGuard) && warnings.len()==0,"turning Test mode off stops diagnostics");
D.TestMode=true;::logWarning=function(text){throw "diagnostic logger failure";};
check(!P.replyCurrent(badGuard),"failed logging cannot replace the guarded refusal with an exception");
D.TestMode=false;::logWarning=function(text){};
check(P.replyCurrent(guard),"diagnostic tests leave all original owners/revisions usable");
print("PASS "+checks+" earned title backend checks\n");
