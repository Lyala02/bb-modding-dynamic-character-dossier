local root=vargv[0],passed=0,roster=[],day=20,getHook=null;
function check(value,message){if(!value)throw message;passed++;}
function rejects(fn){try{fn();}catch(e){return true;}return false;}
::logWarning <- function(text){};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,MH={hook=function(path,cb){cb({onUpdate=null,onCombatFinished=null});}}};
local D=::DynamicCharacterDossier;
foreach(file in ["store","milestones","extensions","narrative","distinctions","apocryphal"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
function flags(){return {Values={},has=function(key){if(getHook!=null)getHook();return key in this.Values;},get=function(key){if(getHook!=null)getHook();return key in this.Values ? this.Values[key] : false;},set=function(key,value){this.Values[key] <- value;}};}
function actor(uid){local f=flags();f.Values.UID <- uid;return {m={DCDData=::DynamicCharacterDossier.Store.newData(uid,20,1,0,0,false)},Flags=f,Alive=true,getFlags=function(){return this.Flags;}};}
::World <- {Flags=flags(),State={getCombatStartTime=function(){return 0;}},getPlayerRoster=function(){return {getAll=function(){return roster;}};}};
::Tactical <- {isActive=function(){return false;}};
D.Personalization <- {ready=function(){return true;},advanceEpoch=function(){::DynamicCharacterDossier.CampaignEpoch++;}};
D.Characters <- {unwrap=function(v){return v;},alive=function(v){return v!=null && v.Alive;},active=function(v){return roster.find(v)!=null;},
    callable=function(v,key){return key in v && typeof v[key]=="function";},get=function(v){return v.m.DCDData;},savedUID=function(f){return f.Values.UID;},day=function(){return day;}};
D.DistinctionRuntime <- {locked=function(){return false;},Pending=false};
dofile(root+"/mod/dynamic_character_dossier/integration/extensions.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/narrative.nut");
local R=D.ExtensionRuntime,owner=D.LastTale.Provider,api=R.facade(owner),a=actor(1),b=actor(2);roster=[a,b];
local id=owner+":ashen_master";
api.registerStoryDistinction(id,{Name="The Ashen Oath",Description="A qualified story.",Flavor="",Icon="",Tier="Legendary",Hidden=true,Title="the Bladebound",Benefit="NE-owned benefit."});
local handle=api.capture(a),outcome={Event=owner+":finale",Choice=owner+":reject",Instance=owner+":last_tale",Title="Beyond the Last Tale",Text="He rejected the written ending.",Participants=[{UID=1,Name="Alrik",Role="recipient"}],Item=""};
check(api.hasCapability("narrative_outcomes_v1") && api.hasCapability("qualified_story_distinctions_v1"),"new facade capabilities negotiated");
check(api.getLastTaleOpportunity(handle)==null && !api.recordOutcome(handle,outcome),"pre-readiness reads/writes denied");
check(R.tick() && api.isReady(),"actual observer freezes registration and admits narrative API");
check(api.canRecordOutcomes(handle,[outcome]) && api.getOutcomes(handle).len()==0,"public preflight is admitted without publishing a record");
check(api.recordOutcome(handle,outcome),"ready owner-bound outcome admitted");
check(api.getOutcomes(handle)[0].Day==20,"observed day admitted once");
local detached=api.getOutcomes(handle);detached[0].Outcome.Text="Mutation";
check(api.getOutcomes(handle)[0].Outcome.Text==outcome.Text,"public return detached");
local proof=D.Narrative.key(outcome);
check(api.awardStoryDistinction(handle,id,proof),"facade descriptive award uses its own accepted proof");
local foreign=R.facade("foreign");check(!foreign.recordOutcome(handle,outcome) && !foreign.canRecordOutcomes(handle,[outcome]),"cross-provider handle denied");
foreach(key in D.LastTale.Required)D.Milestones.award(a.m.DCDData,key,20);
check(api.getLastTaleOpportunity(handle).Eligible && api.claimLastTale(handle,outcome.Instance),"same-brother four-deed claim bound");
check(!api.claimLastTale(api.capture(b),outcome.Instance),"second recipient denied");
local epoch=D.CampaignEpoch,flagsBefore=::World.Flags;
getHook=function(){getHook=null;::DynamicCharacterDossier.CampaignEpoch++;};
check(rejects(function(){api.finishLastTale(handle,outcome.Instance,"success",proof);}),"epoch change inside native campaign flag getter rejects finale");
check(!("beyond_the_last_tale" in a.m.DCDData.Milestones),"stale native getter grants no reward");
D.CampaignEpoch=epoch;getHook=null;
check(api.finishLastTale(handle,outcome.Instance,"success",proof),"fresh unchanged prepared recipient can complete");
check(!api.finishLastTale(handle,outcome.Instance,"success",proof),"finale cannot replay");
local archived={Name="Alrik",Death={Day=21},Departure={Day=22},StoryData=D.Store.copy(a.m.DCDData.StoryData)};
D.Memorials <- {current=function(){return {};}};D.FormerBrothers <- {current=function(){return {};}};
D.ArchivePages <- {get=function(archive,uid){return uid==1 ? archived : null;}};
local frozen=api.getArchivedNarrative("memorial",1);
check(frozen.Name=="Alrik" && frozen.Day==21 && frozen.Outcomes.len()==1,"read-only death history uses exact UID/date");
frozen.Outcomes[0].Outcome.Text="changed";
check(api.getArchivedNarrative("former",1).Outcomes[0].Outcome.Text==outcome.Text,"departed narrative read is detached");
check(api.getArchivedNarrative("memorial",99)==null && rejects(function(){api.getArchivedNarrative("other",1);}),"unknown archive UID/kind cannot recover an actor");
D.CampaignEpoch++;check(!api.recordOutcome(handle,outcome) && !api.canRecordOutcomes(handle,[outcome]) && api.getOutcomes(handle)==null,"load epoch invalidates captured narrative handles");
print("PASS "+passed+" narrative runtime070\n");
