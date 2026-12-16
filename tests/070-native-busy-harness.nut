// Load the installed MSU helper itself; never ship framework source in this test.
local root=vargv[0],reference=vargv[1],passed=0,msu=null,hooks={};
function check(ok,detail){if(!ok)throw detail;passed++;}
function query(){local q={m={}};q.setdelegate({_set=function(key,value){this[key] <- value;}});return q;}
::Hooks <- {SQClass={ModVersion=function(value){return 1;}},getMod=function(id){return {getVersion=function(){return 2;}};}};
::MSU <- {MH={hook=function(path,callback){local q=query();callback(q);msu=q;}}};
dofile(reference+"/msu/hooks/skills/skill_container.nut");
::DynamicCharacterDossier <- {CampaignEpoch=1,MH={hook=function(path,callback){local q=query();callback(q);hooks[path] <- q;}}};
dofile(root+"/mod/dynamic_character_dossier/integration/unwritten_blow.nut");
local actor={getID=function(){return 1;},isAlive=function(){return true;}};
local container={m={Actor=actor,BusyStack=1,IsUpdating=false,IsBusy=false,Skills=[]},getActor=function(){return this.m.Actor;},update=function(){}};
container.callSkillsFunction <- msu.callSkillsFunction;
container.callSkillsFunction("onAnySkillExecuted");
check(container.m.BusyStack==0,"installed MSU post-action helper reproduces the pending-counter reset");
container.m.BusyStack=1;container.callSkillsFunction=hooks["scripts/skills/skill_container"].callSkillsFunction(msu.callSkillsFunction);
container.callSkillsFunction("onAnySkillExecuted");check(container.m.BusyStack==1,"post-action adapter retains pending native flail callback");
container.m.BusyStack--;check(container.m.BusyStack==0,"native completion balances the retained flail counter exactly");
foreach(name in ["onBeforeAnySkillExecuted","onGetHitFactors","onGetHitFactorsAsTarget","onQueryTooltip","onQueryTileTooltip","onAffordablePreview","onBeforeTargetHit","onTargetHit","onTargetMissed","onMissed","onTargetKilled","onOtherActorDeath","onDamageReceived","onAfterDamageReceived"]){
    container.m.BusyStack=2;container.callSkillsFunction(name);check(container.m.BusyStack==2,"notification retains pending native work: "+name);}
container.onTargetMissed <- msu.onTargetMissed();container.m.BusyStack=1;container.onTargetMissed(null,null);container.onTargetMissed(null,null);
check(container.m.BusyStack==1,"actual installed MSU target-miss dispatch cannot reset the native cascade reservation");
container.m.BusyStack--;check(container.m.BusyStack==0,"the real final cascade completion balances after two native miss notifications");
container.m.BusyStack=2;container.callSkillsFunction("onTurnEnd");check(container.m.BusyStack==0,"true native lifecycle transition still clears old pending work");
local extra={isGarbage=function(){return false;},onAnySkillExecuted=function(){container.m.BusyStack++;}};container.m.Skills=[extra];container.m.BusyStack=1;
container.callSkillsFunction("onAnySkillExecuted");check(container.m.BusyStack==2,"new native work scheduled by a notification retains its own counter alongside the previous work");
extra.onAnySkillExecuted=function(){::DynamicCharacterDossier.CampaignEpoch++;};container.m.BusyStack=1;container.callSkillsFunction("onAnySkillExecuted");
check(container.m.BusyStack==0,"campaign reset cannot restore an old world's native busy counter");
container.m.Skills=[];container.m.BusyStack=1;
container.callSkillsFunction=hooks["scripts/skills/skill_container"].callSkillsFunction(function(name,args=null,update=true,aliveOnly=false){this.m.BusyStack++;});
container.callSkillsFunction("onAnySkillExecuted");check(container.m.BusyStack==2,"a helper without a reset cannot double-count old pending work");
container.m.BusyStack=1;container.callSkillsFunction=hooks["scripts/skills/skill_container"].callSkillsFunction(function(name,args=null,update=true,aliveOnly=false){throw "injected notification failure";});
try{container.callSkillsFunction("onAnySkillExecuted");}catch(error){}
check(container.m.BusyStack==1,"notification exception retains old pending native callbacks");
print("PASS "+passed+" native busy070\n");
