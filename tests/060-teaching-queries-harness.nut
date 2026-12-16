// Thin canonical teaching queries: no native callbacks or Chronicle scanning.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){if(typeof a!=typeof b)return false;if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
return a==b;}
::DynamicCharacterDossier <- {};
foreach(file in ["store","vanilla_memories","milestones","extensions","distinctions","camp_mentor","builtin_queries"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,E=D.Extensions,V=D.VanillaMemories,M=D.Milestones,Q=D.BuiltinQueries;
E.freeze();function life(uid){return ::DynamicCharacterDossier.Store.newData(uid,1,1,0,0,false);}
local teacher=life(1),student=life(2),fresh=S.copy(teacher),query=Q.eligibility(teacher,"teacher"),progress=Q.progress(teacher,0,"teaching");
check(!query.Eligible && query.Value==0 && query.Required==1 && !query.Observed,"fresh Teacher is unearned with zero known observations");
check(progress.MilestoneID=="teacher" && progress.Value==0 && progress.Required==1 && progress.Remaining==1 && progress.NextID=="teacher","teaching family begins with the one-student Teacher threshold");
query=Q.eligibility(teacher,"camp_mentor");progress=Q.progress(teacher,0,"camp_mentor");
check(!query.Eligible && query.Value==0 && query.Required==3 && !query.Observed,"fresh Camp Mentor eligibility has the distinct-student threshold of three");
check(progress.Value==0 && progress.Required==3 && progress.Remaining==3 && progress.NextID=="camp_mentor","unearned Camp Mentor exposes bounded useful progress");
check(same(teacher,fresh),"thin fresh queries initialize no supplement and change no actor data");
E.recordTeaching(teacher,student,7,"native:event.swordmaster_teaches");query=Q.eligibility(teacher,"teacher");
check(query.Eligible && query.Value==1 && query.Day==7 && query.Observed && query.Source=="native:event.swordmaster_teaches","verified expanded native Teacher award exposes its actual observed day and source");
check(query.TrackingDay==1 && query.Data.studentUID==student.UID,"canonical count has actor tracking boundary and typed participant context");
query.Data.studentUID=999;check(Q.eligibility(teacher,"teacher").Data.studentUID==2,"teacher eligibility context remains detached");
query=Q.eligibility(student,"learned_on_road");progress=Q.progress(student,0,"learned_on_road");
check(query.Eligible && query.Value==1 && query.Day==7 && query.Observed,"expanded native learner uses its canonical completed-lesson attestation without requiring a pilot role count");
check(progress.Earned && progress.Value==1 && progress.Required==1 && progress.Observed && progress.Data.teacherUID==1,"canonical native learner progress is a truthful observed earned fact");
progress=Q.progress(teacher,0,"teaching");
check(progress.MilestoneID=="camp_mentor" && !progress.Earned && progress.Value==1 && progress.Required==3 && progress.Remaining==2,"after Teacher the family advances to Camp Mentor using distinct student count");
local before=S.copy(teacher);E.recordTeaching(teacher,student,8,"ne:completed_lesson");
check(teacher.Extensions.Students.len()==1 && Q.progress(teacher,0,"camp_mentor").Value==1 && same(teacher,before),"repeat lesson to the same UID cannot inflate canonical progress or replace first award detail");
local second=life(3),third=life(4);E.recordTeaching(teacher,second,9,"ne:completed_lesson");
query=Q.eligibility(second,"learned_on_road");
check(query.Observed && query.Value==1 && query.Source=="ne:completed_lesson" && query.Day==9,"verified NE learner attestation is observed without flattening provider provenance");
progress=Q.progress(teacher,0,"teaching");check(progress.Value==2 && progress.Remaining==1 && !progress.Earned,"two actual distinct students remain one short of Camp Mentor");
E.recordTeaching(teacher,third,11,"ne:completed_lesson");query=Q.eligibility(teacher,"camp_mentor");progress=Q.progress(teacher,0,"teaching");
check(query.Eligible && query.Value==3 && query.Required==3 && query.Observed && query.Day==11 && query.Source=="ne:completed_lesson","third distinct verified NE/native student earns observed canonical Camp Mentor at the actual completion day");
check(progress.MilestoneID=="camp_mentor" && progress.Earned && progress.Value==3 && progress.Required==3 && progress.Remaining==0 && progress.NextID==null,"completed teaching family stays on its highest earned rank without another invented stage");
check(Q.eligibility(teacher,"teacher").Value==3 && Q.progress(teacher,0,"teacher").Value==3,"Teacher direct queries use the same current distinct canonical count");
local fourth=life(5);E.recordTeaching(teacher,fourth,12,"ne:completed_lesson");
check(Q.eligibility(teacher,"camp_mentor").Value==3 && Q.eligibility(fourth,"learned_on_road").Value==1,"saturated mentor count stays at three while another actual learner can qualify");
// Missing current NE registry does not erase accepted native-family observations.
check(!E.available("ne") && Q.eligibility(second,"learned_on_road").Observed && Q.eligibility(teacher,"camp_mentor").Observed,"accepted namespaced teaching remains readable when its current provider is absent");
// Explicit medals remain earned without inventing counted lessons or dates.
foreach(id in ["teacher","learned_on_road","camp_mentor"]) {
    local explicit=life(50+checks);M.award(explicit,id,15);E.ensure(explicit);query=Q.eligibility(explicit,id);progress=Q.progress(explicit,0,id);
    check(query.Eligible && query.Value==null && query.Day==15 && !query.Observed && query.Source=="explicit","explicit "+id+" award remains earned with unknown lesson count");
    check(progress.Earned && progress.Value==null && progress.Remaining==0 && !progress.Observed,"explicit "+id+" progress does not infer a successful lesson");
}
local imported=life(90);M.award(imported,"teacher",null,"imported");query=Q.eligibility(imported,"teacher");
check(query.Eligible && query.Value==null && query.Day==null && !query.Observed,"unknown imported award date remains unknown");
local fakeSource=life(91);M.award(fakeSource,"teacher",15,"ne:label_only");E.ensure(fakeSource);query=Q.eligibility(fakeSource,"teacher");
check(query.Eligible && query.Value==null && !query.Observed,"namespaced label without actual typed participant facts cannot claim verified observation");
// A present current empty ledger never reconstructs distinct students from
// older-looking story aggregates. Missing canonical envelopes are rejected.
local pilot=life(92);for(local n=0;n<4;n++)V.accept(pilot,"apprentice:teacher",16+n,{event="apprentice",outcome="A",role="teacher",peer="93",consequence="Gained real skill",text="A native pilot lesson",title="Lesson",category="events"});
check(Q.eligibility(pilot,"teacher").Value==null && Q.progress(pilot,0,"camp_mentor").Value==0,"empty canonical distinct ledger does not rebuild four story aggregates into inferred students");
local missing=S.copy(pilot);delete missing.Extensions;
check(rejects(function(){Q.eligibility(missing,"teacher");}) && rejects(function(){Q.progress(missing,0,"camp_mentor");}),"missing current canonical teaching envelope is rejected rather than read through a compatibility path");
V.register("generic_story","teacher",["A"]);V.accept(teacher,"generic_story:teacher",20,{event="generic_story",outcome="A:outcome:choice1",role="teacher",peer="2",consequence="No actual learning",text="A declined proposal",title="Proposal",family="generic_story"});
check(Q.eligibility(teacher,"teacher").Value==3 && Q.progress(teacher,0,"teaching").Value==3,"generic Teacher participation cannot inflate canonical native/NE qualification");
local saved=S.copy(teacher);teacher=S.copy(fresh);check(Q.progress(teacher,0,"camp_mentor").Value==0 && !Q.eligibility(teacher,"camp_mentor").Eligible,"plain saved rollback restores unearned canonical progress");teacher=saved;
local history=teacher.History;teacher.History=function(){throw "Chronicle must not be inspected by thin queries";};
check(Q.eligibility(teacher,"camp_mentor").Value==3 && Q.progress(teacher,0,"teaching").Value==3,"thin teaching reads do not inspect or copy Chronicle history");teacher.History=history;
local malformed=S.copy(teacher);malformed.Extensions.Students["1"] <- true;
check(rejects(function(){Q.eligibility(malformed,"teacher");}),"damaged self-student canonical ledger fails admission instead of displaying invented progress");
check(rejects(function(){Q.eligibility(teacher,"unknown");}) && rejects(function(){Q.progress(teacher,0,"unknown");}),"unknown builtin queries still reject explicitly");
print("PASS teaching queries060 "+checks+" checks\n");
