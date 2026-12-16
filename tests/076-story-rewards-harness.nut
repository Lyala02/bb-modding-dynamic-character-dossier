local root=vargv[0],passed=0;
function check(value,label){if(!value)throw label;passed++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {};
foreach(file in ["store","milestones","extensions","narrative","story_rewards"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local D=::DynamicCharacterDossier,E=D.Extensions,S=D.StoryRewards,owner="mod_story_test",id=owner+":lesson";
local def={Name="A road lesson",Description="A small earned advantage.",Icon="ui/perks/lesson.png",IconDisabled="ui/perks/lesson_disabled.png",Mode="perk",SkillID="perk.story_lesson",Script="scripts/skills/perks/story_lesson",
    Effects=[{Stat="Bravery",Value=15,Condition="formation",Multiply=false},{Stat="DamageTotalMult",Value=1.05,Condition="always",Multiply=true}]};
check(S.register(owner,id,def)==id,"registered immutable reward");def.Name="Changed";check(S.Definitions[id].Definition.Name=="A road lesson","caller cannot mutate registered definition");
check(rejects(function(){S.register(owner,id,def);}),"duplicate reward refused");
check(rejects(function(){E.registerMetric(owner,id,{Name="collision",Description="",Maximum=10});}),"cross-registry collision refused");
foreach(tier in [-1,7,1.5,true,"1",null]){local bad=D.Store.copy(def);bad.PerkTier <- tier;check(rejects(function(){S.validateDefinition(owner,owner+":bad",bad);}),"tier must be an integer inside the existing seven rows");}
foreach(tier in [0,1,2,3,4,5,6]){local good=D.Store.copy(def);good.PerkTier <- tier;check(S.validateDefinition(owner,owner+":tier",good).PerkTier==tier,"all seven explicit native tiers validate");}
local wrongMode=D.Store.copy(def);wrongMode.Mode="skill";wrongMode.PerkTier <- 1;
check(rejects(function(){S.validateDefinition(owner,owner+":bad",wrongMode);}),"non-perk components cannot carry unused tier metadata");
foreach(change in [function(v){v.Effects[0].Stat="ActionPoints";},function(v){v.Effects[0].Value=26;},function(v){v.Effects[0].Condition="expression";},function(v){v.Effects[1].Value=2.0;},function(v){v.Script="../outside";},function(v){v.Mode="unrestricted";},function(v){v.Script=function(){};},function(v){v.Extra <- true;}]){
    local bad=D.Store.copy(S.Definitions[id].Definition);change(bad);check(rejects(function(){S.validateDefinition(owner,owner+":bad",bad);}),"unsafe reward definition rejected");
}
local a=D.Store.newData(1,10,1,0,0,false),b=D.Store.newData(2,10,1,0,0,false);
E.Frozen=true;
local outcome={Event=owner+":book",Choice=owner+":keep",Instance=owner+":book",Title="The book",Text="Kept a manuscript for study.",Participants=[],Item=""};
check(D.Narrative.record(owner,a,outcome,10),"accepted narrative proof");local proof=D.Narrative.key(outcome);
check(rejects(function(){S.grant(owner,b,id,proof,10);}),"proof from another brother cannot grant a reward");
check(S.grant(owner,a,id,proof,10) && !S.grant(owner,a,id,proof,11),"once-only opportunity keeps original date");
check(a.StoryRewards.Rewards[id].Day==10 && a.StoryRewards.Rewards[id].LearnedDay==null,"opportunity is not learned automatically");
local copy=D.Store.copy(a);copy.StoryRewards.Rewards[id].Proof="forged";check(rejects(function(){S.validate(copy);}),"forged saved reward proof refused");
copy=D.Store.copy(a);copy.StoryRewards.Rewards[id].LearnedDay=9;check(rejects(function(){S.validate(copy);}),"learning cannot predate the opportunity");
local p={Bravery=50,DamageTotalMult=1.0};S.applyEffects(S.Definitions[id].Definition,p,{formation=false});check(p.Bravery==50 && p.DamageTotalMult>1.049,"inactive conditional effect, active multiplier");
p={Bravery=50,DamageTotalMult=1.0};S.applyEffects(S.Definitions[id].Definition,p,{formation=true});check(p.Bravery==65,"formation bonus applies once");
check(S.enabled(a,id),"registered provider enables owned reward");a.StoryRewards.Rewards[id].Enabled=false;check(!S.enabled(a,id),"status disables effects without changing earned date");
a.StoryRewards.Rewards[id].Enabled=true;S.Definitions={};check(!S.enabled(a,id) && S.validate(a).Rewards[id].Day==10,"missing provider retains bounded fallback, disables benefit");
print("PASS "+passed+" road076 story reward checks\n");
