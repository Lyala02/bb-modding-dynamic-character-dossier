// Actual public API/runtime: accepted delivery pauses without losing listeners,
// while unknown owners invalidate queued facts. No native game is launched.
local root=vargv[0],checks=0,roster=[],combat=false,mode="",armed=false,seen=[],controls=[],warnings=[],acceptedQueue=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logWarning <- function(value){warnings.push(value);};::logInfo <- function(value){};
::DynamicCharacterDossier <- {CampaignEpoch=1,Loading=false,MH={hook=function(path,callback){local q={onUpdate=null,onCombatFinished=null};callback(q);}}};
local D=::DynamicCharacterDossier;
foreach(file in ["store","milestones","distinctions","camp_mentor","extensions"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local S=D.Store;
::World <- {Flags={},State={getCombatStartTime=function(){return combat?1:0;}},getTime=function(){return {Days=7};},getPlayerRoster=function(){return {getAll=function(){return roster;}};}};
::Tactical <- {isActive=function(){return combat;}};
D.Personalization <- {ready=function(){return !::DynamicCharacterDossier.Loading;},advanceEpoch=function(){::DynamicCharacterDossier.CampaignEpoch++;}};
D.Characters <- {unwrap=function(value){return value;},active=function(actor){return roster.find(actor)!=null;},alive=function(actor){return actor.Alive;},
    get=function(actor){return actor.m.DCDData;},savedUID=function(flags){return flags.UID;},day=function(){return 7;},uid=function(actor){return actor.m.DCDData.UID;},
    callable=function(value,key){return key in value && typeof value[key]=="function";}};
dofile(root+"/mod/dynamic_character_dossier/integration/extensions.nut");dofile(root+"/mod/dynamic_character_dossier/api.nut");
local R=D.ExtensionRuntime,E=D.Extensions,ext=::Dossier.getExtension("observer",1);
ext.registerMetric("observer:work",{Name="Work",Description="",Maximum=10});
function actor(uid){return {m={DCDData=S.newData(uid,7,1,0,0,false)},Flags={UID=uid},Alive=true,getFlags=function(){return this.Flags;}};}
local a=actor(1);roster=[a];
ext.subscribe("campaignReady",function(packet){controls.push(packet.Event);});
ext.subscribe("campaignReset",function(packet){controls.push(packet.Event);});
ext.subscribe("factAccepted",function(packet){
    seen.push("first:"+packet.Type);
    check(packet.Version==1,"resumed fact notifications retain the public versioned packet");
    if(!armed)return;
    armed=false;
    if(mode=="combat")combat=true;
    else if(mode=="loading")D.Loading=true;
    else if(mode=="replace_data")a.m.DCDData=S.copy(a.m.DCDData);
    else if(mode=="replace_flags")a.Flags={UID=a.m.DCDData.UID};
    else if(mode=="epoch")D.Personalization.advanceEpoch();
    else if(mode=="world")::World.Flags={};
    else if(mode=="adopt") {
        local before=a.m.DCDData,after=S.copy(before);S.record(after,"recognized_commit",{},7);a.m.DCDData=after;
        check(R.adoptCommitted(a,before,after),"a genuine current internal native commit preserves admitted delivery authority");combat=true;
    }
    else if(mode=="capacity") {
        acceptedQueue=0;
        for(local i=0;i<257;i++)if(R.enqueue("factAccepted",{UID=1,Kind="memory",Type="queued"+i,Count=1,Amount=1}))acceptedQueue++;
        check(!R.tick(),"callback-created packets cannot recursively dispatch");combat=true;
    }
});
ext.subscribe("factAccepted",function(packet){seen.push("second:"+packet.Type);});
check(R.tick() && controls.len()==1 && controls[0]=="campaignReady" && ext.isReady(),"actual public readiness precedes fact publication");
function memories(prefix){foreach(suffix in ["a","b","c"])check(::Dossier.record(a,prefix+suffix,{}),"the public API commits a real durable memory");}
function exactPairs(prefix){foreach(suffix in ["a","b","c"]) {
    local first=0,second=0;foreach(value in seen){if(value=="first:"+prefix+suffix)first++;if(value=="second:"+prefix+suffix)second++;}
    check(first==1 && second==1,"paused notification reaches each listener exactly once");
}}
foreach(pause in ["combat","loading"]) {
    seen=[];mode=pause;armed=true;memories(pause+"_");
    check(!R.tick() && seen.len()==1 && !ext.isReady(),"callback-started "+pause+" pauses remaining current listeners");
    check(!R.tick() && seen.len()==1,"unsettled updates cannot consume deferred delivery");
    combat=false;D.Loading=false;
    check(R.tick() && seen.len()==6 && ext.isReady(),"the next settled tick resumes the remaining current listeners");exactPairs(pause+"_");
    local count=seen.len();R.tick();check(seen.len()==count,"completed deferred facts never replay");
}
foreach(replacement in ["replace_data","replace_flags"]) {
    seen=[];mode=replacement;armed=true;memories(replacement+"_");
    check(R.tick() && seen.len()==1,"unknown "+replacement+" invalidates the remaining accepted old-owner envelopes");
    R.tick();check(seen.len()==1,"the new actor owner establishes a quiet baseline without replay");
}
foreach(reset in ["epoch","world"]) {
    seen=[];mode=reset;armed=true;memories(reset+"_");local readyBefore=controls.len();
    check(R.tick() && seen.len()==1 && !ext.isReady(),"callback owner reset cannot deliver stale accepted packets");
    check(R.tick() && ext.isReady() && seen.len()==1 && controls.len()==readyBefore+2
        && controls[readyBefore]=="campaignReset" && controls[readyBefore+1]=="campaignReady","reset publishes current readiness and quietly baselines loaded history");
    R.tick();check(seen.len()==1,"reset history remains quiet after readiness");
}
seen=[];mode="adopt";armed=true;memories("adopt_");
check(!R.tick() && seen.len()==1,"recognized native commit followed by combat pauses admitted current facts");
combat=false;check(R.tick() && seen.len()==6,"recognized native commit retains remaining exact-owner listener delivery");exactPairs("adopt_");
check(R.tick() && seen.len()==8 && seen[6]=="first:recognized_commit" && seen[7]=="second:recognized_commit","the accepted replacement's genuinely new memory publishes once after the older batch");
R.tick();check(seen.len()==8,"recognized commit and admitted facts do not replay");
seen=[];mode="capacity";armed=true;memories("capacity_");
check(!R.tick() && seen.len()==1 && acceptedQueue==253,"in-flight envelopes reserve capacity against callback-created packets at the exact 256 bound");
combat=false;check(R.tick() && seen.len()==512,"all 256 admitted envelopes deliver their two listeners after bounded deferral");exactPairs("capacity_");
R.tick();check(seen.len()==512,"capacity pressure neither invents accepted facts nor replays drained notifications");
check(warnings.len()==1,"one bounded pressure warning reports deferred admission without exception loss");
seen=[];mode="";local reads=0,originalFlags=a.getFlags;
a.getFlags=function(){reads++;if(reads==9)::World.Flags={};return this.Flags;};
check(::Dossier.record(a,"late_owner_boundary",{}),"the current actor accepts a genuine memory before the publication getter boundary");
check(R.tick() && seen.len()==0 && !ext.isReady(),"the final delivery getter cannot replace the world owner and admit a stale listener callback");
a.getFlags=originalFlags;R.tick();check(ext.isReady() && seen.len()==0,"the replacement world baselines that already saved memory without historical replay");
seen=[];mode="";armed=false;local settledReads=0,combatGetter=::World.State.getCombatStartTime;
check(R.enqueue("factAccepted",{UID=1,Kind="memory",Type="last_settled_owner",Count=1,Amount=1}),"a current bounded notification is admitted before the final settled getter");
::World.State.getCombatStartTime=function(){settledReads++;if(settledReads==3)::World.Flags={};return 0;};
R.dispatch();::World.State.getCombatStartTime=combatGetter;
check(settledReads==3 && seen.len()==0,"the final settled getter cannot replace the world owner and admit a stale listener");
R.tick();check(ext.isReady() && seen.len()==0,"the late settled owner replacement resets readiness and quietly drops stale delivery");
print("PASS extension delivery audit "+checks+" checks\n");
