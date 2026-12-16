// Native living-target boundary and fail-closed owned aggregate restoration.
// Real internal actor reads remain available during a native death callback.
local root=vargv[0],checks=0,unexpected=0;
seterrorhandler(function(e){unexpected++;print("FAIL unexpected VM error: "+e+"\n");});
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table" || typeof a=="array") {
        if(a.len()!=b.len())return false;
        foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;
        return true;
    }
    return a==b;
}
::logInfo <- function(s){};::logWarning <- function(s){};
::Math <- {max=function(a,b){return a>b?a:b;}};::Const <- {SkillType={PermanentInjury=2}};
::DynamicCharacterDossier <- {Loading=false};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
function flags(){return {values={},has=function(k){return k in this.values;},get=function(k){return k in this.values?this.values[k]:false;},getAsInt=function(k){return k in this.values?this.values[k]:0;},set=function(k,v){this.values[k]<-v;},increment=function(k,v){this.set(k,this.getAsInt(k)+v);}};}
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
::World <- {Flags=flags(),State={},getPlayerRoster=function(){return roster;},getTime=function(){return {Days=10};}};
function brother(id){
    local f=flags();
    local actor={m={DCDData=null},alive=false,id=id,stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},
        getID=function(){return this.id;},getFlags=function(){return f;},
        getLifetimeStats=function(){return this.stats;},getDaysWithCompany=function(){return 0;},
        getNameOnly=function(){return "Company actor";},getName=function(){return this.getNameOnly();},getTitle=function(){return "";},
        getBackground=function(){return {getName=function(){return "Farmhand";}};},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};}};
    // Resolve a function inherited through a delegate, rather than only an own slot.
    return actor.setdelegate({isAlive=function(){return this.alive;}});
}
foreach(file in ["core/store","core/vanilla_memories","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/observations","core/presentation","core/builtin_queries","integration/characters","api"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,C=D.Characters,a=brother(1);D.Extensions.freeze();roster.Brothers=[a];
local calls=[
    function(actor){::Dossier.get(actor);},function(actor){::Dossier.record(actor,"narrative_event",{event="dead",choice="write"});},
    function(actor){::Dossier.increment(actor,"retreats",1);},function(actor){::Dossier.has(actor,"dead");},
    function(actor){::Dossier.count(actor,"narrative_event");},function(actor){::Dossier.getCounter(actor,"retreats");},
    function(actor){::Dossier.hasMilestone(actor,"teacher");},function(actor){::Dossier.getMilestones(actor);},
    function(actor){::Dossier.getHighestMilestoneInFamily(actor,"teaching");},function(actor){::Dossier.addMilestone(actor,"teacher");},
    function(actor){::Dossier.getEligibility(actor,"teacher");},function(actor){::Dossier.getProgress(actor,"teacher");}
];
check(!("isAlive" in a) && !a.isAlive() && C.active(a),"dead actor is still an exact native roster member with inherited alive method");
foreach(call in calls) {
    check(rejects(function(){call(a);}),"every public actor method rejects a dead roster actor");
    check(a.m.DCDData==null && !a.getFlags().has("DCD.UID"),"rejected dead target is never initialized or reconciled");
}
local internal=C.get(a),before=S.copy(internal);
check(internal.UID==1 && C.capture(a,true).UID==1,"death-time internal dossier and obituary capture remain available");
foreach(call in calls) {
    check(rejects(function(){call(::WeakTableRef(a));}),"native weak reference does not authorize a dead roster actor");
    check(same(before,internal),"dead public calls do not change previously initialized facts or medal state");
}
a.alive=true;
check(::Dossier.record(::WeakTableRef(a),"narrative_event",{event="living",choice="write"}) && ::Dossier.has(a,"living"),"living exact actor and its native weak reference retain API1 writes and reads");
check(::Dossier.getEligibility(a,"teacher").Value==0 && ::Dossier.getProgress(a,"teacher").Value==0,"living thin queries retain their copied zero-coverage semantics");
roster.Brothers=[];check(rejects(function(){::Dossier.get(a);}),"living detached actor is still rejected by the original exact-roster boundary");
function fields(event,role,outcome="A"){return {event=event,outcome=outcome,role=role,peer="Peer",consequence="Gained +1 Resolve.",text="A lesson.",title="Lesson",category="events"};}
foreach(pair in [["teacher","apprentice","anatomist"],["learner","apprentice","anatomist"],["crafter","net","holy_water"]]) {
    local data=S.newData(9,1,1,0,0,false),role=pair[0],first=pair[1]+":"+role,second=pair[2]+":"+role;
    D.VanillaMemories.accept(data,first,2,fields(pair[1],role));
    D.VanillaMemories.accept(data,second,2,fields(pair[2],role));
    data.VanillaMemories.Outcomes[first].Count=S.Maximum-1;
    local restored=S.restore(S.copy(data),9);
    check(D.VanillaMemories.roleCount(restored,role)==S.Maximum,"maximum aggregate remains a valid readable saved role");
    local exhaustedBefore=S.copy(restored);
    check(rejects(function(){D.VanillaMemories.accept(restored,second,3,fields(pair[2],role));}),"exhausted aggregate rejects a later real outcome");
    check(same(exhaustedBefore,restored),"exhausted outcome rejection preserves the entire dossier");
    data.VanillaMemories.Outcomes[first].Count=S.Maximum;
    local invalidBefore=S.copy(data);
    check(rejects(function(){S.restore(data,9);}),"restore rejects individually valid rows whose combined role overflows");
    check(same(invalidBefore,data),"invalid aggregate restore cannot mutate the supplied save candidate");
}
local independent=S.newData(10,1,1,0,0,false);
foreach(pair in [["apprentice","teacher"],["net","crafter"],["anatomist","learner"]]) {
    local key=pair[0]+":"+pair[1];D.VanillaMemories.accept(independent,key,2,fields(pair[0],pair[1]));
    independent.VanillaMemories.Outcomes[key].Count=S.Maximum;
}
local restoredIndependent=S.restore(S.copy(independent),10);
foreach(role in ["teacher","crafter","learner"])check(D.VanillaMemories.roleCount(restoredIndependent,role)==S.Maximum,"separate roles retain independent maximum aggregates");
check(!("VanillaMemories" in S.restore(S.newData(11,1,1,0,0,false),11)),"new current dossiers without observed native events need no optional native memory ledger");
// Exercise the actual living public API against the current fact-type bound.
(function(){
local actor=brother(99);actor.alive=true;roster.Brothers=[actor];local current=C.get(actor);
for(local i=current.Counts.len();i<S.FactTypeLimit;i++)check(::Dossier.record(actor,"public_audit_"+i,{text="A current fact."}),"public record admits each distinct type within the shared saved budget");
local before=S.copy(current);
check(rejects(function(){::Dossier.record(actor,"narrative_event",{event="over_budget",choice="write"},{source="audit.public",dedupeKey="unadmitted"});}),"actual public API rejects the first over-budget fact type");
check(same(before,current),"rejected public fact leaves current narrative, counts, dedupe keys and retained history unchanged");
check(::Dossier.record(actor,"public_audit_1",{}) && current.Counts.public_audit_1==2 && current.Counts.len()==S.FactTypeLimit,"actual public API retains an existing type update at full capacity");
check(S.restore(S.copy(current),current.UID).Extensions.Version==D.Extensions.Version,"accepted full-budget public writes retain the actual current Extensions envelope");
}).call(getroottable());
check(unexpected==0,"all expected boundary rejections were handled locally");
print("PASS "+checks+" audit058 backend boundary checks\n");
