// Pure extension ownership/capacity/transaction contracts. No native game host.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
    if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
    return a==b;
}
::DynamicCharacterDossier <- {};
foreach(file in ["store","milestones","distinctions","camp_mentor"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
dofile(root+"/mod/dynamic_character_dossier/core/extensions.nut");
local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones,E=D.Extensions;
local baseCatalogue=S.copy(M.Catalogue);
function reset(){local D=::DynamicCharacterDossier;D.Extensions.Frozen=false;D.Extensions.Providers={};D.Milestones.Catalogue=D.Store.copy(baseCatalogue);}
function life(uid=1){return ::DynamicCharacterDossier.Store.newData(uid,1,1,0,0,false);}
function metric(maximum=100){return {Name="Lessons",Description="Verified supplied facts",Maximum=maximum};}
function medal(metric="ne:lessons",family="ne:school",rank=1,threshold=3){return {Name="Road Scholar",Description="Completed three lessons",Flavor="His hands remember.",Icon="ui/milestones/ne/road_scholar.png",Metric=metric,Threshold=threshold,Family=family,Rank=rank};}
function register(){local E=::DynamicCharacterDossier.Extensions;E.registerMetric("ne","ne:lessons",metric());E.registerFamily("ne","ne:school",{Name="School"});E.registerMilestone("ne","ne:scholar",medal());E.registerPresentation("ne","ne:training","training");}
function row(){return {Title="Shield Drill",Text="Knock Back costs 3 less Fatigue.",Icon="ui/skills/active_04.png",Day=7,Enabled=true};}
function broken(data,mutate){local copy=::DynamicCharacterDossier.Store.copy(data);mutate(copy);return copy;}
local empty=life(),before=S.copy(empty);
check(empty.Extensions.Version==1 && empty.Extensions.Providers.len()==0 && empty.Extensions.Students.len()==0,"actual current Store.newData creates its required current extension envelope");
local missingCurrent=S.copy(empty);delete missingCurrent.Extensions;
check(rejects(function(){S.restore(missingCurrent,missingCurrent.UID);}),"actual Store restore rejects a missing earlier-format extension envelope without migration");
check(E.getCounter("ne",empty,"ne:lessons")==0 && same(empty,before),"thin counter read neither initializes nor changes a plain current dossier");
check(E.getProgress("ne",empty,"ne:scholar")==null && E.getFacts("ne",empty).Metrics.len()==0 && E.getRows("ne",empty).len()==0,"unregistered or absent extension reads are bounded empty projections");
foreach(owner in ["",1,"NE","1ne","ne-ui","dcd","native","core","mod_dynamic_character_dossier"])
    check(rejects(function(){E.registerMetric(owner,"ne:lessons",metric());}),"malformed or reserved provider owner rejects");
foreach(id in ["lessons","other:lessons","ne:","ne:Bad","ne:..bad","ne:bad.","ne:a/b","ne:script()"])
    check(rejects(function(){E.registerMetric("ne",id,metric());}),"semantic ID is owner-bound lower-case bounded data");
check(E.Providers.len()==0,"failed first registrations allocate no provider");
foreach(id in E.NativeMetrics)
    check(rejects(function(){E.registerMetric("ne","ne:"+id,metric());}),"native credited metric names are protected");
foreach(def in [{Name="Lessons",Description="x",Maximum=0},{Name="Lessons",Description="x",Maximum=1.0},{Name="Lessons",Description="x",Maximum=-1},{Name="Lessons",Description=function(){},Maximum=10},{Name="Lessons",Description="x",Maximum=10,GrantPerk=true},{Name="Lessons",Maximum=10}])
    check(rejects(function(){E.registerMetric("ne","ne:lessons",def);}),"metric registrations admit only the bounded flat declared definition");
local inherited=metric();inherited.setdelegate({Forbidden=function(){}});
check(rejects(function(){E.registerMetric("ne","ne:lessons",inherited);}),"delegated definitions cannot smuggle inherited closures");
local supplied=metric();E.registerMetric("ne","ne:lessons",supplied);supplied.Maximum=1;supplied.Name="Changed";
check(E.Providers.ne.Metrics["ne:lessons"].Maximum==100 && E.Providers.ne.Metrics["ne:lessons"].Name=="Lessons","registered metric definition is detached from caller aliases");
check(rejects(function(){E.registerFamily("ne","ne:lessons",{Name="School"});}),"all provider semantic types share one collision namespace");
E.registerFamily("ne","ne:school",{Name="School"});
foreach(rank in [0.0,false]) {
    local def=medal("ne:lessons",null,0);def.Rank=rank;local old=S.copy(M.Catalogue);
    check(rejects(function(){E.registerMilestone("ne","ne:noninteger_rank",def);}) && same(M.Catalogue,old),"standalone rank zero must be an integer and rejected definitions cannot alter the catalogue");
}
foreach(mutate in [function(d){d.Metric="other:lessons";},function(d){d.Metric="ne:unknown";},function(d){d.Family="ne:unknown";},function(d){d.Rank=0;},function(d){d.Rank=17;},function(d){d.Threshold=101;},function(d){d.Icon="https://bad.test/x.png";},function(d){d.Icon="ui/../bad.png";},function(d){d.Description="bad\nscript";},function(d){d.Bonus <- {MeleeSkill=100};}]) {
    local def=medal();mutate(def);local old=S.copy(M.Catalogue);
    check(rejects(function(){E.registerMilestone("ne","ne:bad_medal",def);}) && same(M.Catalogue,old),"invalid milestone definition does not alter native catalogue");
}
supplied=medal();E.registerMilestone("ne","ne:scholar",supplied);supplied.Name="Changed";
check(M.definition("ne:scholar").metric==null && M.definition("ne:scholar").name=="Road Scholar","extension milestone is canonical and never indexes native counters");
check(rejects(function(){E.registerMilestone("ne","ne:duplicate_rank",medal());}),"a family rank can be registered only once");
check(rejects(function(){E.registerMilestone("ne","ne:lower_threshold",medal("ne:lessons","ne:school",2,2));}),"later family ranks cannot lower their qualification threshold");
E.registerMilestone("ne","ne:scholar_two",medal("ne:lessons","ne:school",2,5));
check(E.Providers.ne.Milestones.len()==2,"validated family progression may register higher ranks");
check(rejects(function(){E.registerPresentation("ne","ne:training","javascript");}),"arbitrary consumer UI code is not a presentation kind");
E.registerPresentation("ne","ne:training","training");
check(rejects(function(){E.increment("ne",empty,"ne:lessons",1,2);}),"mutations require a settled frozen registry");
E.freeze();check(E.freeze() && E.Frozen,"freeze is idempotent and remains a process registry fence");
foreach(fn in [function(){E.registerMetric("ne","ne:other",metric());},function(){E.registerFamily("ne","ne:other",{Name="x"});},function(){E.registerMilestone("ne","ne:other",medal());},function(){E.registerPresentation("ne","ne:other","text");}])
    check(rejects(fn),"every late registration rejects after the first settled campaign");
local data=life(),native=S.copy(data.Counters),result=E.increment("ne",data,"ne:lessons",2,3);
check(result.Value==2 && result.Awards.len()==0 && same(data.Counters,native),"provider increments do not write native credited counters");
check(!("ne:scholar" in data.Milestones) && E.getProgress("ne",data,"ne:scholar").Remaining==1,"threshold progress is an honest thin count read");
result=E.increment("ne",data,"ne:lessons",1,4);
check(result.Awards.len()==1 && result.Awards[0]=="ne:scholar" && data.Milestones["ne:scholar"]==4 && data.MilestoneDetails["ne:scholar"].source=="ne","crossing the threshold records a canonical owned milestone with actual date and author");
check(data.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"].Name=="Road Scholar" && data.History.len()==1 && data.History[0].Type=="milestone","owned milestone stores detached readable definition and bounded Chronicle evidence");
result=E.increment("ne",data,"ne:lessons",2,5);
check(result.Awards.len()==1 && result.Awards[0]=="ne:scholar_two" && data.Milestones["ne:scholar"]==4 && data.History.len()==2,"later progress awards only the newly met rank");
before=S.copy(data);result=E.increment("ne",data,"ne:lessons",0,6);
check(!result.Changed && result.Awards.len()==0 && same(data,before),"zero increment is an actual no-op without replays or save initialization");
foreach(amount in [-1,1.0,true,2147483647])
    check(rejects(function(){E.increment("ne",data,"ne:lessons",amount,7);}) && same(data,before),"malformed or overflowing metric delta preserves exact saved bytes");
check(rejects(function(){E.increment("other",data,"ne:lessons",1,7);}) && same(data,before),"foreign owner cannot increment another provider metric");
check(rejects(function(){E.increment("ne",data,"ne:unknown",1,7);}) && same(data,before),"undefined metric cannot allocate an unbounded saved key");
check(rejects(function(){E.increment("ne",data,"ne:lessons",1,0);}) && same(data,before),"invalid observation day rejects before mutation");
local full=life(2);full.Counts.milestone <- S.Maximum;before=S.copy(full);
check(rejects(function(){E.increment("ne",full,"ne:lessons",3,7);}) && same(full,before),"canonical Chronicle admission failure rolls back the metric and every ownership change");
local detached=E.getFacts("ne",data);detached.Metrics["ne:lessons"]=0;detached.Milestones[0].Name="Forged";
check(E.getCounter("ne",data,"ne:lessons")==5 && E.getFacts("ne",data).Milestones[0].Name=="Road Scholar","facts projections have no aliases into owned counts or definitions");
local input=row();E.setPresentation("ne",data,"ne:training",input);input.Text="Forged";
local rows=E.getRows("ne",data);check(rows.len()==1 && rows[0].Kind=="training" && rows[0].Text=="Knock Back costs 3 less Fatigue." && rows[0].Enabled,"one typed training row keeps readable benefit and exact supplied date");
rows[0].Enabled=false;rows[0].Text="Mutated";
check(E.getRows("ne",data)[0].Enabled && E.getRows("ne",data)[0].Text!="Mutated","presentation reads are detached");
before=S.copy(data);
foreach(mutate in [function(r){r.Kind <- "javascript";},function(r){r.Day=-1;},function(r){r.Enabled=1;},function(r){r.Text=function(){};},function(r){r.Icon="ui/../../bad.png";}]) {
    local bad=row();mutate(bad);
    check(rejects(function(){E.setPresentation("ne",data,"ne:training",bad);}) && same(data,before),"typed presentation preflight is atomic for invalid caller input");
}
foreach(mutate in [function(d){d.Extensions.Version=2;},function(d){d.Extensions.Providers.ne.Callback <- function(){};},function(d){d.Extensions.Providers.ne.Metrics["ne:lessons"]=-1;},function(d){d.Extensions.Providers.ne.Metrics["ne:lessons"]=101;},function(d){d.Extensions.Providers.ne.Metrics["ne:lessons"]=1.0;},function(d){delete d.Extensions.Providers.ne.Metrics["ne:lessons"];},function(d){d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"].Threshold=6;},function(d){d.Extensions.Providers.ne.Presentations["ne:training"].Kind="javascript";},function(d){d.Extensions.Students["0"] <- true;},function(d){d.Extensions.Students["01"] <- true;},function(d){d.Extensions.Students["4294967296"] <- true;},function(d){d.Extensions.Students["1"] <- true;},function(d){d.Extensions.Students["2"] <- false;}]) {
    local bad=broken(data,mutate);check(rejects(function(){E.validateSaved(bad);}),"owned saved supplement rejects malformed versions, metrics, fallbacks, rows and student identities");
    check(rejects(function(){S.restore(bad,bad.UID);}),"actual integrated Store restore rejects the same malformed extension owner before publishing current data");
}
local registry=E.Providers,registeredCatalogue=S.copy(M.Catalogue);E.Providers={};before=S.copy(data);
foreach(mutate in [function(d){d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar_two"].Rank=1;},function(d){d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar_two"].Rank=1;d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"].Rank=2;}]) {
    local bad=broken(data,mutate);
    check(rejects(function(){S.restore(bad,bad.UID);}),"saved fallback families cannot duplicate a rank or invert earned progression thresholds when the provider is absent");
}
foreach(mutate in [function(d){delete d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"];},function(d){delete d.Extensions.Providers.ne;},function(d){d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"].Family=null;d.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar"].Rank=0.0;},function(d){d.MilestoneDetails["ne:scholar"].source="other";},function(d){d.MilestoneDetails["ne:scholar"].Data.metric="ne:other";},function(d){d.MilestoneDetails["ne:scholar"].Data.value=3.0;},function(d){d.MilestoneDetails["ne:scholar"].Data.value=2;},function(d){d.MilestoneDetails["ne:scholar"].Data.value=6;}]) {
    local bad=broken(data,mutate),badBefore=S.copy(bad);
    check(rejects(function(){S.restore(bad,bad.UID);}) && same(bad,badBefore),"an absent provider cannot admit an owned trophy with missing fallback or inconsistent threshold evidence, and rejection never rewrites input");
}
for(local index=M.Catalogue.len()-1;index>=0;index--)if("extensionOwner" in M.Catalogue[index])M.Catalogue.remove(index);
check(E.validateSaved(data)==data && E.getCounter("ne",data,"ne:lessons")==5 && !E.getFacts("ne",data).Available,"missing provider retains readable plain facts and exact counter");
check(!E.getProgress("ne",data,"ne:scholar").Available && E.getProgress("ne",data,"ne:scholar").Earned,"saved fallback keeps the owned milestone readable without live authority");
check(!E.getRows("ne",data)[0].Enabled && !E.getRows("ne",data)[0].Available && E.getRows("ne",data)[0].Icon=="" && E.getFacts("ne",data).Milestones[0].Icon=="" && same(data,before),"missing-provider presentation is inactive with a neutral icon without rewriting saved earned state");
check(rejects(function(){E.increment("ne",data,"ne:lessons",1,9);}) && same(data,before),"missing provider cannot mutate stored counts or re-award milestones");
local fallbackList=M.list(data),highestFallback=M.displayList(fallbackList);
check(fallbackList.len()==2 && highestFallback.len()==1 && highestFallback[0].ID=="ne:scholar_two","actual native milestone listing retains absent-provider fallback ranks with highest-only display");
check(highestFallback[0].Name=="Road Scholar" && highestFallback[0].Day==5 && highestFallback[0].Source=="ne" && highestFallback[0].Icon=="" && !highestFallback[0].ProviderAvailable,"missing-provider milestone DTO preserves truthful saved name/date/source and a neutral asset-free badge");
highestFallback[0].Name="mutated";highestFallback[0].Data.fake <- true;
check(same(data,before) && M.displayList(M.list(data))[0].Name=="Road Scholar","fallback milestone DTO data is detached from the saved owner and its definitions");
check(D.Distinctions.projection(data).Medals.len()==0 && D.Distinctions.firstMythic(data)==null,"descriptive foreign fallbacks confer no native distinction gameplay or mythical entitlement");
E.Providers=registry;M.Catalogue=registeredCatalogue;
check(E.getRows("ne",data)[0].Enabled && same(data,before),"restoring the registered provider exposes the saved row without a reward replay");
S.validateSaved(data,data.UID);E.validateSaved(data);
check(same(S.restore(S.copy(data),data.UID),data) && E.Frozen,"current save round-trip is exact and does not reopen registration");
local restored=S.copy(data);restored.Extensions.Providers.ne.Metrics["ne:lessons"]=3;delete restored.Milestones["ne:scholar_two"];delete restored.MilestoneDetails["ne:scholar_two"];delete restored.Extensions.Providers.ne.MilestoneFallbacks["ne:scholar_two"];
check(E.getCounter("ne",restored,"ne:lessons")==3 && !E.getProgress("ne",restored,"ne:scholar_two").Earned && data.Milestones["ne:scholar_two"]==5,"campaign rollback follows only the restored plain actor state");
reset();for(local i=0;i<8;i++)E.registerMetric("provider"+i,"provider"+i+":work",metric());
check(rejects(function(){E.registerMetric("provider8","provider8:work",metric());}) && E.Providers.len()==8,"provider registry has a hard eight-owner cap");
reset();for(local i=0;i<16;i++)E.registerMetric("ne","ne:work"+i,metric());
check(rejects(function(){E.registerMetric("ne","ne:work16",metric());}) && E.Providers.ne.Metrics.len()==16,"metric registry has a hard sixteen-definition cap");
for(local i=0;i<8;i++)E.registerFamily("ne","ne:family"+i,{Name="Family"});
check(rejects(function(){E.registerFamily("ne","ne:family8",{Name="Family"});}) && E.Providers.ne.Families.len()==8,"family registry has a hard eight-definition cap");
for(local i=0;i<16;i++)E.registerMilestone("ne","ne:medal"+i,medal("ne:work0",null,0,i+1));
check(rejects(function(){E.registerMilestone("ne","ne:medal16",medal("ne:work0",null,0,17));}) && E.Providers.ne.Milestones.len()==16,"milestone registry has a hard sixteen-definition cap");
for(local i=0;i<4;i++)E.registerPresentation("ne","ne:row"+i,i%2==0 ? "training" : "text");
check(rejects(function(){E.registerPresentation("ne","ne:row4","text");}) && E.Providers.ne.Presentations.len()==4,"presentation registry has a hard four-row cap");
E.freeze();local bounded=life(8);
for(local i=0;i<4;i++)E.setPresentation("ne",bounded,"ne:row"+i,row());
check(E.getRows("ne",bounded).len()==4,"four typed rows fill rather than grow a presentation section");
for(local i=0;i<16;i++)E.increment("ne",bounded,"ne:work"+i,1,10);
check(bounded.Extensions.Providers.ne.Metrics.len()==16,"all sixteen metric slots remain bounded in actor state");
E.increment("ne",bounded,"ne:work0",15,11);
check(bounded.Extensions.Providers.ne.MilestoneFallbacks.len()==16 && bounded.Milestones.len()==16,"all sixteen canonical awards retain exactly sixteen fallback definitions");
reset();register();E.freeze();
local teacher=life(20),student=life(21),teacherBefore=S.copy(teacher),studentBefore=S.copy(student);
check(rejects(function(){E.recordTeaching(teacher,teacher,12);}) && same(teacher,teacherBefore),"self teaching cannot create medals or student identity");
check(rejects(function(){E.recordTeaching(teacher,student,0);}) && same(teacher,teacherBefore) && same(student,studentBefore),"invalid lesson metadata leaves both participants unchanged");
result=E.recordTeaching(teacher,student,12);
check(result.Count==1 && result.TeacherAwarded && result.StudentAwarded && !result.MentorAwarded && teacher.Milestones.teacher==12 && student.Milestones.learned_on_road==12,"one completed lesson records teacher and learner medals together");
teacherBefore=S.copy(teacher);studentBefore=S.copy(student);result=E.recordTeaching(teacher,student,13);
check(!result.Changed && result.Count==1 && same(teacher,teacherBefore) && same(student,studentBefore),"repeat instruction of one student cannot inflate distinct-student progress or replay rewards");
E.recordTeaching(teacher,life(22),14);result=E.recordTeaching(teacher,life(23),15);
check(result.Count==3 && result.MentorAwarded && teacher.Milestones.camp_mentor==15 && teacher.Extensions.Students.len()==3,"third distinct learner earns Camp Mentor once with actual lesson date");
teacherBefore=S.copy(teacher);result=E.recordTeaching(teacher,life(24),16);
check(result.Count==3 && !result.MentorAwarded && teacher.Extensions.Students.len()==3 && teacher.Milestones.camp_mentor==15 && same(teacher,teacherBefore),"later learners saturate the bounded three-identity ledger and do not change teacher rewards");
local atomicTeacher=life(30),atomicStudent=life(31);atomicTeacher.Extensions <- {Version=1,Providers={},Students={["32"]=true,["33"]=true}};
teacherBefore=S.copy(atomicTeacher);studentBefore=S.copy(atomicStudent);local nativeAward=M.award;
M.award=function(data,id,day=null,source="explicit",fields=null,chronicle=true){if(id=="camp_mentor")throw "expected interrupted third lesson";return nativeAward.call(this,data,id,day,source,fields,chronicle);};
check(rejects(function(){E.recordTeaching(atomicTeacher,atomicStudent,17);}) && same(atomicTeacher,teacherBefore) && same(atomicStudent,studentBefore),"interrupted final award commits neither teacher nor learner staged state");
M.award=nativeAward;result=E.recordTeaching(atomicTeacher,atomicStudent,17);
check(result.MentorAwarded && atomicTeacher.Extensions.Students.len()==3 && "learned_on_road" in atomicStudent.Milestones,"the interrupted genuine completed lesson remains safely retryable");
check(teacher.History.len()==0 && teacher.Counts.len()==0 && same(teacher.Counters,life().Counters),"teaching attestations add no duplicate Chronicle rows, native counters, gameplay stats or perks");
print("PASS extensions "+checks+" checks\n");
