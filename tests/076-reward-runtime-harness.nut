// Public owner facade, real native point payment, and registered effect admission.
local root=vargv[0],nativePlayer=vargv[1],passed=0,roster=[],day=20,hooks={},originCalls=0;
function check(value,label){if(!value)throw label;passed++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function flags(){return {Values={},has=function(k){return k in this.Values;},get=function(k){return k in this.Values ? this.Values[k]:false;},set=function(k,v){this.Values[k] <- v;}};}
::logWarning <- function(text){};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,MH={hook=function(path,cb){
    local q={onUpdate=null,onCombatFinished=null,convertEntityToUIData=null,isPerkUnlockable=null,unlockPerk=null};cb(q);hooks[path] <- q;
}}};
local D=::DynamicCharacterDossier;
foreach(name in ["store","milestones","extensions","narrative","distinctions","apocryphal","story_rewards"])dofile(root+"/mod/dynamic_character_dossier/core/"+name+".nut");
::World <- {Flags=flags(),State={getCombatStartTime=function(){return 0;}},getPlayerRoster=function(){return {getAll=function(){return roster;}};},
    Assets={getOrigin=function(){return {onUnlockPerk=function(actor,id){originCalls++;}};}}};
::Tactical <- {isActive=function(){return false;}};
D.Personalization <- {ready=function(){return true;},advanceEpoch=function(){::DynamicCharacterDossier.CampaignEpoch++;}};
D.Characters <- {unwrap=function(v){return v;},alive=function(v){return v!=null && v.Alive;},active=function(v){return roster.find(v)!=null;},
    callable=function(v,k){return k in v && typeof v[k]=="function";},get=function(v){return v.m.DCDData;},savedUID=function(f){return f.Values.UID;},day=function(){return day;}};
D.DistinctionRuntime <- {locked=function(){return false;},Pending=false,BaseRefreshes=0,refreshConditions=function(actor){this.BaseRefreshes++;return false;},updateSkills=function(skills){skills.update();return true;},addSkill=function(skills,skill){skills.add(skill);},removeSkill=function(skills,id){skills.removeByID(id);}};
::Dossier <- {};::Hooks <- {registerJS=function(p){},registerCSS=function(p){}};
::Const <- {MoraleCheckType={Default=0},FatalityType={None=0},ItemSlot={Mainhand=0,Offhand=1},Items={ItemType={MeleeWeapon=1,OneHanded=2}},Perks={LookupMap={},Perks=[[],[],[],[],[],[],[],[],[],[],[]],findById=function(id){return id in this.LookupMap ? this.LookupMap[id]:null;}}};
::inherit <- function(path,body){return body;};dofile(nativePlayer);
::new <- function(path){return {ID=path=="scripts/skills/perks/story_lesson" ? "perk.story_lesson":path=="scripts/skills/effects/dcd_story_rewards_effect" ? "effects.dcd_story_rewards":"skill.story_fixture",getID=function(){return this.ID;}};};
dofile(root+"/mod/dynamic_character_dossier/integration/extensions.nut");dofile(root+"/mod/dynamic_character_dossier/integration/narrative.nut");dofile(root+"/mod/dynamic_character_dossier/integration/story_rewards.nut");
local R=D.ExtensionRuntime,S=D.StoryRewards,owner="mod_story_test",id=owner+":lesson",api=R.facade(owner),foreign=R.facade("foreign");
local def={Name="Road lesson",Description="A modest earned lesson.",Icon="ui/perks/lesson.png",IconDisabled="ui/perks/lesson_disabled.png",Mode="perk",SkillID="perk.story_lesson",Script="scripts/skills/perks/story_lesson",
    Effects=[{Stat="MeleeSkill",Value=5,Condition="one_hand_empty_offhand",Multiply=false}]};
check(api.hasCapability("story_rewards_v1"),"versioned public capability");api.registerStoryReward(id,def);
check(::Const.Perks.LookupMap[def.SkillID].Row==4 && ::Const.Perks.Perks[4].len()==1,"default story opportunity joins existing fifth native tier");
check(::Const.Perks.LookupMap[def.SkillID].Unlocks==0,"placement does not add a new learning prerequisite");
check(rejects(function(){api.registerStoryReward(owner+":collision",def);}),"native skill collision rejected before a second definition");
check(!(owner+":collision" in S.Definitions),"failed native registration leaves no partial reward");
local full=D.Store.copy(def);full.PerkTier <- 3;full.SkillID="perk.full_tier";
for(local i=0;i<12;i++)::Const.Perks.Perks[3].push({ID="native_mastery_"+i});
check(rejects(function(){api.registerStoryReward(owner+":full_tier",full);}),"full native mastery tier rejects a thirteenth button");
check(!(owner+":full_tier" in S.Definitions) && !(full.SkillID in ::Const.Perks.LookupMap) && S.RegisteredPerks==1 && ::Const.Perks.Perks[3].len()==12,"full tier refusal preserves both registries and native neighbours");
local explicit=D.Store.copy(def);explicit.PerkTier <- 1;explicit.SkillID="perk.explicit_tier";
api.registerStoryReward(owner+":explicit_tier",explicit);
check(::Const.Perks.LookupMap[explicit.SkillID].Row==1 && ::Const.Perks.Perks[1].len()==1 && S.Definitions[owner+":explicit_tier"].Definition.PerkTier==1,"provider chooses an existing tier with immutable detached metadata");
explicit.PerkTier=6;check(S.Definitions[owner+":explicit_tier"].Definition.PerkTier==1,"caller cannot reposition an already registered reward");
local passive=D.Store.copy(def),skill=D.Store.copy(def);
passive.Mode="passive";passive.SkillID="";passive.Script="";passive.Effects=[{Stat="Initiative",Value=2,Condition="always",Multiply=false}];
skill.Mode="skill";skill.SkillID="skill.story_fixture";skill.Script="scripts/skills/actives/story_fixture";skill.Effects=[];
api.registerStoryReward(owner+":passive",passive);api.registerStoryReward(owner+":skill",skill);
local watch=D.Store.copy(passive);watch.Effects=[{Stat="Bravery",Value=15,Condition="formation",Multiply=false}];
api.registerStoryReward(owner+":watch",watch);
local extra=R.facade("mod_other_story");
for(local i=0;i<14;i++){local candidate=D.Store.copy(def);candidate.SkillID="perk.other_story_"+i;candidate.PerkTier <- i<7 ? 5:6;extra.registerStoryReward("mod_other_story:lesson_"+i,candidate);}
local overflow=D.Store.copy(def);overflow.SkillID="perk.other_overflow";
check(S.RegisteredPerks==16 && rejects(function(){extra.registerStoryReward("mod_other_story:overflow",overflow);}),"sixteen global story perks remain the registry limit");
check(!("mod_other_story:overflow" in S.Definitions) && !(overflow.SkillID in ::Const.Perks.LookupMap),"global capacity refusal leaves no partial definition or native entry");
function actor(uid){local f=flags();f.Values.UID <- uid;local b={Alive=true,Flags=f,Main=null,Off=null,
    m={Level=2,PerkPoints=1,PerkPointsSpent=0,DCDData=::DynamicCharacterDossier.Store.newData(uid,20,1,0,0,false)},
    getFlags=function(){return this.Flags;},isAlive=function(){return this.Alive;},getPerkPoints=function(){return this.m.PerkPoints;},getPerkPointsSpent=function(){return this.m.PerkPointsSpent;},
    getItems=function(){local b=this;return {getItemAtSlot=function(slot){return slot==0 ? b.Main:b.Off;}};},getSkills=function(){return this.m.Skills;},
    Neighbor=null,isPlacedOnMap=function(){return true;},getTile=function(){local b=this;return {hasNextTile=function(i){return i==0 && b.Neighbor!=null;},getNextTile=function(i){return {IsOccupiedByActor=true,getEntity=function(){return b.Neighbor;}};}};},isAlliedWith=function(other){return true;}};
    b.m.Skills <- {Entries={},Updates=0,m={IsUpdating=false},hasSkill=function(id){return id in this.Entries;},getSkillByID=function(id){return id in this.Entries ? this.Entries[id]:null;},add=function(s){this.Entries[s.ID] <- s;},removeByID=function(id){if(id in this.Entries)delete this.Entries[id];},update=function(){this.Updates++;}};
    b.hasPerk <- ::player.hasPerk;b.unlockPerk <- hooks["scripts/entity/tactical/player"].unlockPerk(::player.unlockPerk);
    b.isPerkUnlockable <- hooks["scripts/entity/tactical/player"].isPerkUnlockable(::player.isPerkUnlockable);b.setdelegate(getroottable());return b;
}
// Actual native player.unlockPerk with declared throwing origin/getter edges.
local nativeUnlock=hooks["scripts/entity/tactical/player"].unlockPerk(::player.unlockPerk);
function learner(uid){local b=actor(uid);roster.push(b);R.tick();local h=api.capture(b);
    local o={Event=owner+":book",Choice=owner+":keep",Instance=owner+":book",Title="A book",Text="Found a book for later study.",Participants=[],Item=""};
    check(h!=null && api.recordOutcome(h,o) && api.grantStoryReward(h,id,D.Narrative.key(o)),"fresh learner has accepted owner proof/offer");return b;}
local boundary=learner(94);
foreach(pair in [[1,255],[1,2147483647],[2,254],[1,-1],[1,0.5],[0,0],[-1,0],[0.5,0]]){
    boundary.m.PerkPoints=pair[0];boundary.m.PerkPointsSpent=pair[1];local beforeOrigin=originCalls;
    check(!boundary.isPerkUnlockable(def.SkillID) && !boundary.unlockPerk(def.SkillID) && boundary.m.PerkPoints==pair[0]
        && boundary.m.PerkPointsSpent==pair[1] && originCalls==beforeOrigin && !boundary.getSkills().hasSkill(def.SkillID),"invalid/overflowing native U8 payment counters are refused before actual native unlock");
}
boundary.m.PerkPoints=1;boundary.m.PerkPointsSpent=254;
check(boundary.unlockPerk(def.SkillID) && boundary.m.PerkPoints==0 && boundary.m.PerkPointsSpent==255,"last representable native U8 payment completes without overflow");
local interrupted=learner(90),nativeFailure="supplied origin interruption",nativeOrigin=::World.Assets.getOrigin;
::World.Assets.getOrigin=function(){return {onUnlockPerk=function(b,id){originCalls++;throw nativeFailure;}};};
local error=null;try{interrupted.unlockPerk(def.SkillID);}catch(e){error=e;}
check(error==nativeFailure,"post-payment native origin exception is preserved");
check(interrupted.m.PerkPoints==0 && interrupted.m.PerkPointsSpent==1 && interrupted.getSkills().hasSkill(def.SkillID),"native interrupted unlock pays/attaches exactly once");
check(interrupted.m.DCDData.StoryRewards.Rewards[id].LearnedDay==20 && api.getOutcomes(api.capture(interrupted)).len()==2,"completed native payment still activates learning and one chronicle");
interrupted.Main={isItemType=function(mask){return true;}};local benefit={MeleeSkill=80};
check(::Dossier.applyStoryReward(interrupted,id,benefit) && benefit.MeleeSkill==85,"interrupted paid native perk applies its earned benefit");
check(!interrupted.unlockPerk(def.SkillID) && interrupted.m.PerkPointsSpent==1 && api.getOutcomes(api.capture(interrupted)).len()==2,"retry never replays native payment or learned outcome");
local stale=learner(91),staleData=stale.m.DCDData;
::World.Assets.getOrigin=function(){return {onUnlockPerk=function(b,id){D.CampaignEpoch++;b.m.DCDData=D.Store.copy(b.m.DCDData);throw nativeFailure;}};};
error=null;try{stale.unlockPerk(def.SkillID);}catch(e){error=e;}
check(error==nativeFailure && staleData.StoryRewards.Rewards[id].LearnedDay==null && stale.m.DCDData.StoryRewards.Rewards[id].LearnedDay==null,"declared campaign switch neither writes old/new learner nor masks native error");
local wrong=learner(92);wrong.unlockPerk=hooks["scripts/entity/tactical/player"].unlockPerk(function(id){this.m.PerkPoints--;this.getSkills().add(::new(def.Script));throw nativeFailure;});
error=null;try{wrong.unlockPerk(def.SkillID);}catch(e){error=e;}
check(error==nativeFailure && wrong.m.DCDData.StoryRewards.Rewards[id].LearnedDay==null,"remaining-point delta without native spent-point proof cannot activate a perk");
local blocked=learner(93);blocked.getSkills().m.IsUpdating=true;
check(!blocked.unlockPerk(def.SkillID) && blocked.m.PerkPoints==1 && blocked.m.PerkPointsSpent==0,"legitimate native update refuses payment without resetting its flag");
check(blocked.getSkills().m.IsUpdating,"native pre-existing iteration owner retained");blocked.getSkills().m.IsUpdating=false;
::World.Assets.getOrigin=nativeOrigin;originCalls=0;roster=[];
local a=actor(1),b=actor(2);roster=[a,b];check(!a.isPerkUnlockable(def.SkillID) && !a.unlockPerk(def.SkillID),"unearned perk cannot spend a point");
check(R.tick() && api.isReady(),"settled observer ready");local h=api.capture(a);
local outcome={Event=owner+":book",Choice=owner+":keep",Instance=owner+":book",Title="A book",Text="Found a book for later study.",Participants=[],Item=""};
check(api.recordOutcome(h,outcome),"accepted public narrative proof");local proof=D.Narrative.key(outcome);
check(!foreign.grantStoryReward(h,id,proof),"foreign facade cannot use another owner handle");
check(api.grantStoryReward(h,id,proof) && !api.grantStoryReward(h,id,proof),"public opportunity is once only");
check(a.isPerkUnlockable(def.SkillID) && !b.isPerkUnlockable(def.SkillID),"offer belongs to one brother");
local p={MeleeSkill=80};check(!::Dossier.applyStoryReward(a,id,p) && p.MeleeSkill==80,"offered perk grants no unlearned benefit");
a.m.PerkPoints=0;check(!a.unlockPerk(def.SkillID),"zero native points refuses learning");a.m.PerkPoints=1;
check(a.unlockPerk(def.SkillID) && a.m.PerkPoints==0 && a.m.PerkPointsSpent==1 && originCalls==1,"native payment, skill and origin callback exactly once");
check(!a.unlockPerk(def.SkillID) && originCalls==1,"duplicate learning cannot spend or notify again");
check(a.m.DCDData.StoryRewards.Rewards[id].LearnedDay==20 && api.getOutcomes(h).len()==2,"learning date and chronicle are recorded");
a.Main={isItemType=function(mask){return true;}};check(::Dossier.applyStoryReward(a,id,p) && p.MeleeSkill==85,"learned native perk applies registered conditional stat");
a.Off={};p.MeleeSkill=80;::Dossier.applyStoryReward(a,id,p);check(p.MeleeSkill==80,"offhand blocks the dueling benefit");a.Off=null;
local updates=a.getSkills().Updates;check(api.setStoryRewardEnabled(h,id,false),"owner disables reward");
check(a.getSkills().Updates==updates+1,"changing enabled status refreshes native cached properties immediately");
p.MeleeSkill=80;check(!::Dossier.applyStoryReward(a,id,p),"disabled reward gives no effect");
api.setStoryRewardEnabled(h,id,true);local detached=api.getStoryRewards(h);detached[id].Enabled=false;check(api.getStoryRewards(h)[id].Enabled,"reward read is detached");
local convert=hooks["scripts/ui/global/data_helper"].convertEntityToUIData(function(e,active){return {};});
check(convert(a,null).dcdStoryRewards[def.SkillID].Learned && convert(b,null).dcdStoryRewards.len()==0,"native UI payload exposes only own opportunities");
check(api.grantStoryReward(h,owner+":passive",proof) && api.grantStoryReward(h,owner+":skill",proof),"same accepted story can grant bounded passive and skill components");
S.synchronize(a);check(a.getSkills().hasSkill("effects.dcd_story_rewards") && a.getSkills().hasSkill(skill.SkillID),"synchronization attaches registered components");
p.Initiative <- 90;::Dossier.applyStoryReward(a,owner+":passive",p);check(p.Initiative==92,"generic passive uses the same bounded effect vocabulary");
api.setStoryRewardEnabled(h,owner+":skill",false);S.synchronize(a);check(!a.getSkills().hasSkill(skill.SkillID),"disabled component removes its own attached skill");
local hb=api.capture(b);check(api.recordOutcome(hb,outcome) && api.grantStoryReward(hb,owner+":skill",proof),"another brother earns an independent component");
check(api.grantStoryReward(hb,id,proof),"second brother earns his own learnable offer");
while(b.m.DCDData.StoryData.Outcomes.len()<D.Narrative.MaxOutcomes){local row=D.Store.copy(outcome),n=b.m.DCDData.StoryData.Outcomes.len();row.Instance=owner+":capacity_"+n;D.Narrative.record(owner,b.m.DCDData,row,20);}
check(!b.unlockPerk(def.SkillID) && b.m.PerkPoints==1,"full narrative capacity refuses learning before native payment");
b.getSkills().add(::new(skill.Script));S.synchronize(b);api.setStoryRewardEnabled(hb,owner+":skill",false);S.synchronize(b);
check(b.getSkills().hasSkill(skill.SkillID) && !b.m.DCDData.StoryRewards.Rewards[owner+":skill"].Attached,"pre-existing native skill is never owned or removed by synchronization");
::Tactical.isActive=function(){return true;};a.Neighbor=b;check(S.conditions(a).formation,"adjacent living company brother enables formation");
b.Alive=false;check(!S.conditions(a).formation,"dead neighbor cannot share a watch");b.Alive=true;
a.Neighbor={isAlive=function(){return true;},isAlliedWith=function(other){return true;}};check(!S.conditions(a).formation,"non-roster animal or outsider cannot share a watch");::Tactical.isActive=function(){return false;};
// Other-actor movement must be consumed through the shared native boundary.
api.setStoryRewardEnabled(api.capture(a),id,false);
check(api.grantStoryReward(api.capture(a),owner+":watch",proof),"conditional passive earned from the accepted story");
local cached={Bravery=50};a.getCurrentProperties <- function(){return cached;};
a.getSkills().update=function(){this.Updates++;cached={Bravery=50};::Dossier.applyStoryReward(a,owner+":watch",cached);};
::Tactical.isActive=function(){return true;};a.Neighbor=b;
check(D.DistinctionRuntime.refreshConditions(a) && cached.Bravery==65,"native consumption refreshes another brother moving adjacent");
a.Neighbor=null;check(D.DistinctionRuntime.refreshConditions(a) && cached.Bravery==50,"native consumption removes a departed neighbour before its cached Resolve is used");
a.Neighbor=b;check(D.DistinctionRuntime.refreshConditions(a) && cached.Bravery==65,"repeated arrivals never stack the conditional bonus");
updates=b.getSkills().Updates;check(!D.DistinctionRuntime.refreshConditions(b) && b.getSkills().Updates==updates,"unlearned and disabled components leave ordinary native properties untouched");
a.getSkills().m.IsUpdating=true;updates=a.getSkills().Updates;
check(!D.DistinctionRuntime.refreshConditions(a) && a.getSkills().Updates==updates,"native update reentrancy is refused");
a.getSkills().m.IsUpdating=false;::Tactical.isActive=function(){return false;};local disabled=api.setStoryRewardEnabled(api.capture(a),owner+":watch",false);::Tactical.isActive=function(){return true;};
updates=a.getSkills().Updates;check(disabled && !D.DistinctionRuntime.refreshConditions(a) && a.getSkills().Updates==updates && cached.Bravery==50,"disabled formation leaves no cached benefit or extra native update");
check(D.DistinctionRuntime.BaseRefreshes==6,"existing distinction consumption boundary is retained exactly once per call");
::Tactical.isActive=function(){return false;};
local saved=D.Store.copy(a.m.DCDData);a.m.DCDData=D.Store.copy(saved);D.CampaignEpoch++;check(!api.setStoryRewardEnabled(h,id,false),"pre-load handles cannot mutate a reloaded brother");
check(S.validate(a.m.DCDData).Rewards[id].LearnedDay==20,"same-build saved learning survives detached reload");
S.Definitions={};p.MeleeSkill=80;check(!::Dossier.applyStoryReward(a,id,p) && S.validate(a.m.DCDData).Rewards[id].Day==20,"missing provider disables benefit, retains bounded history");
print("PASS "+passed+" road076 public/native reward checks\n");
