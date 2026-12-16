// Authored example consumed through actual owner facade, never DCD internals.
local root=vargv[0],checks=0,hooks={},day=7,roster=[];
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logWarning <- function(message){};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,MH={hook=function(path,callback){local q={onUpdate=null,onCombatFinished=null};hooks[path] <- q;callback(q);}}};
local D=::DynamicCharacterDossier;
foreach(file in ["store","milestones","distinctions","camp_mentor"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
dofile(root+"/mod/dynamic_character_dossier/core/extensions.nut");
::World <- {Flags={},State={getCombatStartTime=function(){return 0;}},getTime=function(){return {Days=day};},getPlayerRoster=function(){return {getAll=function(){return roster;}};}};
::Tactical <- {isActive=function(){return false;}};
D.Personalization <- {ready=function(){return true;},advanceEpoch=function(){::DynamicCharacterDossier.CampaignEpoch++;}};
D.Characters <- {unwrap=function(value){return value;},alive=function(actor){return actor!=null && actor.Alive;},active=function(actor){return roster.find(actor)!=null;},
    callable=function(value,key){return key in value && typeof value[key]=="function";},savedUID=function(flags){return flags.UID;},get=function(actor){return actor.m.DCDData;},day=function(){return ::World.getTime().Days;}};
dofile(root+"/mod/dynamic_character_dossier/integration/extensions.nut");
local S=D.Store,E=D.Extensions,R=D.ExtensionRuntime;
::Dossier <- {getExtension=function(owner,version){return ::DynamicCharacterDossier.ExtensionRuntime.facade(owner,version);}};
local example=dofile(root+"/examples/extensions/safe_provider.nut",true);
check(E.Providers.len()==1 && E.Providers.example_provider.Metrics.len()==1 && E.Providers.example_provider.Milestones.len()==1 && E.Providers.example_provider.Presentations.len()==1,"the public-only example registers bounded semantic definitions at startup");
local flags={UID=1},actor={m={DCDData=S.newData(1,7,1,0,0,false)},Alive=true,getFlags=function(){return flags;}};roster=[actor];
local early=example.begin(actor);
check(early!=null && !example.acceptObservedLesson(early) && !example.publishTraining(early,7) && actor.m.DCDData.Extensions.Providers.len()==0,
    "public-only example waits for exact campaign readiness before any consequential metric/row mutation");
R.tick();local handle=example.begin(actor);
check(handle!=null && !example.hasReceipt(1),"readiness and capture do not fabricate a consumer effect receipt");
for(local i=0;i<3;i++)check(example.acceptObservedLesson(handle),"a genuine completed lesson increments the namespaced bounded metric");
check(!example.hasReceipt(1),"a committed metric does not synchronously execute the consumer callback");
R.tick();check(example.hasReceipt(1) && "example_provider:scholar" in actor.m.DCDData.Milestones,"Version1 settled callback acknowledges an actually earned foreign milestone");
local saved=example.ledgerSnapshot();saved.ByUID["1"].ScholarReceipt=false;
check(example.hasReceipt(1),"consumer snapshots are detached from the callback-owned effect ledger");
saved=example.ledgerSnapshot();
check(!example.reconcile(actor),"rescoring an earned milestone cannot repeat its terminal consumer receipt");
check(example.publishTraining(handle,7) && E.getRows("example_provider",actor.m.DCDData)[0].Day==7,"typed row publication passes through the same current public handle and observed day");
check(rejects(function(){example.restoreLedger({Version=2,ByUID={}});}) && rejects(function(){example.restoreLedger({Version=1,ByUID={["01"]={ScholarReceipt=true}}});}),"the example consumer owns explicit current-format ledger validation without migration");
D.Personalization.advanceEpoch();
check(!example.acceptObservedLesson(handle) && !example.publishTraining(handle,7),"old process handles cannot mutate a loaded or newly allocated campaign");
early=example.begin(actor);check(early!=null && !example.acceptObservedLesson(early) && !example.publishTraining(early,7),
    "a current readable handle after reset still waits for the new readiness baseline");
example.restoreLedger({Version=1,ByUID={}});R.tick();
check(!example.hasReceipt(1) && example.reconcile(actor),"current provider progress can repair a missing acknowledgment without relying on historical notification replay");
example.restoreLedger(saved);saved.ByUID.clear();
check(example.hasReceipt(1) && !example.reconcile(actor),"consumer load copies its own terminal marker, preventing receipt replay after caller mutation");
roster=[];R.tick();
check(!example.acceptObservedLesson(handle),"departed actors cannot keep editable example handles");
check(actor.m.DCDData.Counters.kills==0 && actor.m.DCDData.Counters.battles==0 && !("Distinctions" in actor.m.DCDData),"foreign example facts and acknowledgment ledger confer no native gameplay reward authority");
print("PASS extension examples "+checks+" checks\n");
