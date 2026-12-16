local root=vargv[0],passed=0;
function check(value,message){if(!value)throw message;passed++;}
function rejects(fn){try{fn();}catch(e){return true;}return false;}
::DynamicCharacterDossier <- {};
foreach(file in ["store","milestones","extensions","narrative","distinctions","apocryphal"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
dofile(root+"/mod/dynamic_character_dossier/core/presentation.nut");
local D=::DynamicCharacterDossier,N=D.Narrative,E=D.Extensions,S=D.Store,owner="mod_narrative_expansion_stage1";
D.DistinctionRuntime <- {Pending=false};
local id=owner+":ashen_master",def={Name="The Ashen Oath",Description="Awakened a sword.",Flavor="One hand.",
    Icon="ui/icons/special.png",Tier="Legendary",Hidden=true,Title="the Bladebound",Benefit="NE-owned sword reward."};
N.register(owner,id,def);def.Name="Caller mutation";E.Frozen=true;
local a=S.newData(1,12,1,0,0,false),b=S.newData(2,12,1,0,0,false);
local outcome={Event=owner+":trial",Choice=owner+":success",Instance=owner+":ashen_oath",Title="The Ashen Oath",Text="He awakened the sword.",
    Participants=[{UID=1,Role="master",Name="Alrik"},{UID=2,Role="witness",Name="Bruno"}],Item="ne_ashen_oath"};
check(N.record(owner,a,outcome,12),"new narrative accepted");
local visible=S.copy(a);visible.Name <- "Alrik";visible.DaysWithCompany <- 0;visible.CurrentPermanentInjuries <- [];
D.Presentation.decorate(visible);
check(visible.History.top().Type=="narrative_outcome" && visible.History.top().Category=="events"
    && visible.History.top().Text==outcome.Text && visible.History.top().Day==12,"accepted outcome projects as dated readable Chronicle Event");
check(visible.History.top().RelatedParticipants[0].UID==1 && visible.History.top().RelatedParticipants[0].Role=="master",
    "participant UID and role remain structured presentation provenance");
check(!N.record(owner,a,outcome,13) && a.StoryData.Outcomes[0].Day==12,"duplicate keeps original date");
outcome.Participants[0].Name="Changed";check(a.StoryData.Outcomes[0].Outcome.Participants[0].Name=="Alrik","detached provenance");
local proof=N.key(outcome);
local premature=S.copy(a);
check(rejects(function(){N.award(owner,premature,id,proof,11);}) && premature.StoryData.Awards.len()==0,
    "a distinction cannot predate its qualifying story");
check(rejects(function(){N.award(owner,b,id,proof,12);}),"unqualified other brother rejected");
check(N.award(owner,a,id,proof,12) && !N.award(owner,a,id,proof,13),"qualified one-off story award");
check(N.list(a)[0].Name=="The Ashen Oath" && N.list(a)[0].Tier=="Legendary","canonical detached definition");
E.Providers={};check(!N.list(a)[0].ProviderAvailable && N.list(a)[0].Day==12,"provider removal retains description/date");
E.Providers[owner] <- {Metrics={},Milestones={},Families={},Presentations={}};
local forged=S.copy(a);forged.StoryData.Awards[id].Proof="fabricated";
check(rejects(function(){N.validateSaved(forged);}),"corrupt qualification rejected");
forged=S.copy(a);forged.StoryData.Awards[id].Day=11;
check(rejects(function(){N.validateSaved(forged);}),"saved distinction cannot predate its qualifying story");
local bad=S.copy(outcome);bad.Participants[0].Role="arbitrary";
check(rejects(function(){N.record(owner,a,bad,12);}),"unknown role rejected");
bad=S.copy(outcome);bad.Event="foreign:trial";
check(rejects(function(){N.record(owner,a,bad,12);}),"foreign namespace rejected");
bad=S.copy(outcome);bad.Participants.push(S.copy(bad.Participants[0]));
check(rejects(function(){N.record(owner,a,bad,12);}),"duplicate participants rejected");
local flags={Values={},has=function(key){return key in this.Values;},get=function(key){return this.Values[key];},set=function(key,value){this.Values[key] <- value;}};
foreach(index,key in D.LastTale.Required){D.Milestones.award(a,key,12);check(D.LastTale.eligible(a)==(index==3),"all four deeds required");}
D.Milestones.award(b,"arena_legend",12);check(!D.LastTale.eligible(b),"Arena Legend not substituted");
check(D.LastTale.claim(owner,a,flags,owner+":last_tale",12),"single recipient claim");
check(!D.LastTale.claim(owner,b,flags,owner+":last_tale",12),"second recipient refused");
check(!D.LastTale.finish(owner,b,flags,owner+":last_tale","success",proof,13),"wrong finale recipient refused");
check(rejects(function(){D.LastTale.finish("foreign",a,flags,owner+":last_tale","success",proof,13);}),"unsupported provider refused");
local finale=S.copy(outcome);finale.Instance=owner+":last_tale";finale.Event=owner+":finale";
check(N.record(owner,a,finale,13),"finale provenance accepted");
check(D.LastTale.finish(owner,a,flags,finale.Instance,"success",N.key(finale),13),"qualified finale grants built-in reward");
check(!D.LastTale.finish(owner,a,flags,finale.Instance,"success",N.key(finale),14),"duplicate finale refused");
local snapshot=D.Distinctions.snapshot(a,true),properties={MeleeSkill=0,RangedSkill=0,Bravery=0};
// Isolate the new passive from the independently earned four boss rewards.
snapshot.MedalIDs=["beyond_the_last_tale"];D.Distinctions.applyProperties(snapshot,properties,{});
check(properties.MeleeSkill==5 && properties.RangedSkill==5 && properties.Bravery==10,"approved passive numbers");
check(D.Distinctions.Mythics.find("beyond_the_last_tale")==null,"no extra Mythical perk entitlement");
S.validateSaved(a,1);check(S.restore(S.copy(a),1).StoryData.Outcomes.len()==2,"same-build roundtrip retains outcomes");
local invalidVersion=S.copy(a);invalidVersion.StoryData.Version=1.0;
check(rejects(function(){N.validateSaved(invalidVersion);}),"saved envelope version requires an integer");
for(local i=2;i<N.MaxOutcomes;i++){local row=S.copy(outcome);row.Event=owner+":event"+i;N.record(owner,a,row,14);}
local overflow=S.copy(outcome);overflow.Event=owner+":overflow";
check(rejects(function(){N.record(owner,a,overflow,14);}) && a.StoryData.Outcomes.len()==64,"bounded outcomes refuse loss");
print("PASS "+passed+" narrative070\n");
