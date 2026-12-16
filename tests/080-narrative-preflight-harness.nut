local root=vargv[0],passed=0;
function check(value,label){if(!value)throw label;passed++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {};
foreach(name in ["store","milestones","extensions","narrative"])dofile(root+"/mod/dynamic_character_dossier/core/"+name+".nut");
local D=::DynamicCharacterDossier,N=D.Narrative,owner="mod_preflight_test";
D.Extensions.provider(owner,true);D.Extensions.Frozen=true;
local data=D.Store.newData(1,10,1,0,0,false);
function outcome(n){return {Event=owner+":event"+n,Choice=owner+":answer",Instance=owner+":rite",Title="A rite",Text="Joined an uncertain rite.",Participants=[],Item=""};}
local first=outcome(0);
check(N.canRecordOutcomes(owner,data,[first,outcome(1)],10),"two valid outcomes admitted");
check(data.StoryData.Outcomes.len()==0 && data.History.len()==0,"preflight writes neither proof nor biography");
for(local i=0;i<63;i++)N.record(owner,data,outcome(i),10);
local history=data.History.len();
check(N.canRecordOutcomes(owner,data,[first,outcome(63)],10),"duplicate plus final new slot admitted");
check(N.canRecordOutcomes(owner,data,[outcome(63),outcome(63)],10),"duplicate proposed keys use one slot");
check(!N.canRecordOutcomes(owner,data,[outcome(63),outcome(64)],10),"aggregate capacity refuses two entries for one slot");
check(data.StoryData.Outcomes.len()==63 && data.History.len()==history,"refused trial does not mutate either envelope");
N.record(owner,data,outcome(63),10);
check(N.canRecordOutcomes(owner,data,[first,first],11),"accepted duplicates still admitted at capacity");
check(!N.canRecordOutcomes(owner,data,[outcome(64)],11),"new proof refused at capacity");
check(rejects(function(){N.canRecordOutcomes(owner,data,[],10);}),"empty batch malformed");
check(rejects(function(){N.canRecordOutcomes(owner,data,[first,first,first,first,first],10);}),"batch bounded at four");
local bad=outcome(65);bad.Event="foreign:event";
check(rejects(function(){N.canRecordOutcomes(owner,data,[bad],10);}),"owner validation precedes capacity refusal");
bad=outcome(65);bad.Text=function(){};
check(rejects(function(){N.canRecordOutcomes(owner,data,[bad],10);}),"executable text rejected");
check(data.StoryData.Outcomes[0].Day==10,"queries preserve observed dates");
print("PASS "+passed+" narrative080 preflight checks\n");
