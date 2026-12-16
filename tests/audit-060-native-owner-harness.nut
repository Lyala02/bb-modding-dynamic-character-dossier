// Actual installed native fire/setScreen/choice callbacks plus narrow engine
// facades. This proves observation semantics offline, not native gameplay.
local root=vargv[0],reference=vargv.len()>1 ? vargv[1] : root+"/artifacts/reference/vanilla059";
local checks=0,day=20,enabled=true,tactical=false,warnings=[],hooks={},nextID=1,unexpectedVmErrors=0;
seterrorhandler(function(error){if(error!="native item failure" && error!="deliberate native failure"){unexpectedVmErrors++;print("FAIL unexpected VM error: "+error+"\n");}});
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){
        if(a.len()!=b.len())return false;
        foreach(k,v in a){if(!(k in b)||!same(v,b[k]))return false;}
        return true;
    }
    if(typeof a=="array"){
        if(a.len()!=b.len())return false;
        foreach(i,v in a){if(!same(v,b[i]))return false;}
        return true;
    }
    return a==b;
}
::Math <- {max=function(a,b){return a>b?a:b;},min=function(a,b){return a<b?a:b;},rand=function(a,b){return a;}};
::Const <- {FatalityType={None=0},Injury={Accident=["injury.accident"],Flagellation=["injury.flagellation"]},DLC={Unhold=true,Paladins=true,Wildmen=true,Desert=true},Strings={getArticle=function(name){return "a ";}},SkillType={PermanentInjury=2,Trait=4,Background=8,Injury=16},UI={Color={PositiveEventValue="green",NegativeEventValue="red"}},MoodState={Neutral=0},MoodStateIcon=["mood"],MoodStateEvent=[" is content."]};
::logError <- function(text){throw text;};::logInfo <- function(text){};::logWarning <- function(text){warnings.push(text);};
::Time <- {getVirtualTimeF=function(){return day*86400.0;}};
local stash={Items=[],getItems=function(){return this.Items;},add=function(item){this.Items.push(item);}};
local roster={Brothers=[],getAll=function(){return this.Brothers;},getSize=function(){return this.Brothers.len();},add=function(bro){this.Brothers.push(bro);},remove=function(bro){local i=this.Brothers.find(bro);if(i!=null)this.Brothers.remove(i);}};
function flags(){return {values={},has=function(k){return k in this.values;},get=function(k){return k in this.values?this.values[k]:false;},getAsInt=function(k){return k in this.values?this.values[k]:0;},set=function(k,v){this.values[k]<-v;},increment=function(k,n){this.set(k,this.getAsInt(k)+n);},add=function(k){this.set(k,true);}};}
function brother(name="Otto",background="background.apprentice") {
    local f=flags(),properties={MeleeSkill=50,MeleeDefense=5,RangedSkill=40,RangedDefense=5,Bravery=40,Initiative=90,Stamina=100,Hitpoints=50,DailyWage=10},skills={Items=[],getAllSkillsOfType=function(type){local result=[];foreach(skill in this.Items)if((skill.getType() & type)!=0)result.push(skill);return result;},getSkillByID=function(id){foreach(skill in this.Items)if(skill.getID()==id)return skill;return null;},add=function(skill){this.Items.push(skill);},removeByID=function(id){for(local i=this.Items.len()-1;i>=0;i--)if(this.Items[i].getID()==id)this.Items.remove(i);},remove=function(skill){local i=this.Items.find(skill);if(i!=null)this.Items.remove(i);},hasSkill=function(id){return this.getSkillByID(id)!=null;},onDeath=function(type){},update=function(){}},bg={m={RawDescription=""},getID=function(){return background;},getName=function(){return "Apprentice";},buildDescription=function(force){}};
    return {m={DCDData=null},id=nextID++,alive=true,hp=50,stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},addInjury=function(injury){return {getID=function(){return "injury.fixture";},getIcon=function(){return "injury";},getName=function(){return "Fixture Injury";},getNameOnly=function(){return "Fixture Injury";}};},updateLevel=function(){},addXP=function(n,a=false,b=false){},getLevel=function(){return 5;},setHitpoints=function(n){this.hp=n;},getHitpointsMax=function(){return properties.Hitpoints;},getHitpoints=function(){return this.hp;},getDailyCost=function(){return properties.DailyWage;},getHireTime=function(){return 0;},getItems=function(){return {transferToStash=function(stash){},unequip=function(item){},getItemAtSlot=function(slot){return null;}};},addLightInjury=function(){this.hp-=5;},
        getName=function(){return name;},getNameOnly=function(){return name;},getTitle=function(){return "";},getID=function(){return this.id;},getFlags=function(){return f;},getBaseProperties=function(){return properties;},getSkills=function(){return skills;},getBackground=function(){foreach(skill in skills.Items)if(skill.getID().find("background.")==0)return skill;return bg;},getLifetimeStats=function(){return this.stats;},getDaysWithCompany=function(){return 0;},getImagePath=function(){return "portrait";},isAlive=function(){return this.alive;},getMoodState=function(){return 0;},improveMood=function(n,text){},worsenMood=function(n,text){},setStartValuesEx=function(values){},onHired=function(){::DynamicCharacterDossier.Characters.get(this,true);}};
}
local temporary={Brothers=[],getAll=function(){return this.Brothers;},create=function(path){local b=brother("New Apprentice");this.Brothers.push(b);return b;},clear=function(){this.Brothers=[];}};
::World <- {Statistics={m={DCDFormerArchive=null},getFallen=function(){return [];}},Flags=flags(),State={m={}},getTime=function(){return {Days=day,SecondsPerDay=86400};},getPlayerRoster=function(){return {__getTable=roster,__setTable=roster,getAll=function(){return roster.getAll();},getSize=function(){return roster.getSize();},add=function(bro){return roster.add(bro);},remove=function(bro){return roster.remove(bro);}};},getTemporaryRoster=function(){return temporary;},Assets={addAmmo=function(n){},getName=function(){return "Test Company";},getStash=function(){return stash;},getOrigin=function(){return {getID=function(){return "scenario.paladins";}};}}};
::Tactical <- {isActive=function(){return tactical;}};
::WeakTableRef <- class {function get(){return null;}};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,Mod={ModSettings={addPage=function(id,title){check(id=="VanillaMemories" && title=="Life events","current settings page identity and display name");return {addBooleanSetting=function(id,value,title,text){check(value,"native memories default enabled");return {getValue=function(){return enabled;}};}};}}},MH={hook=function(path,callback){local q={create=null,fire=null};callback(q);hooks[path]<-q;}}};
foreach(file in ["core/store","core/vanilla_memories","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/observations","core/presentation","integration/characters","core/builtin_queries","api"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store;
D.Personalization <- {ready=function(){return !::DynamicCharacterDossier.Loading;}};
D.DistinctionRuntime <- {Pending=false};D.Extensions.freeze();
dofile(root+"/mod/dynamic_character_dossier/integration/vanilla_memories_catalogue.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/vanilla_memories.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/events/event.nut");
::inherit <- function(path,definition){local result=clone ::event;result.m=clone ::event.m;result.m.Screens=[];foreach(k,v in definition)if(k=="m")foreach(key,value in v)result.m[key]<-value;else result[k]<-v;return result.setdelegate(getroottable());};

::new <- function(path){
    local parts=split(path,"/"),name=parts.top(),id=path.find("/backgrounds/")!=null ? "background."+name.slice(0,name.len()-11) : path.find("/traits/")!=null ? "trait."+name.slice(0,name.len()-6) : "effects."+name;
    local type=path.find("/backgrounds/")!=null ? 8 : path.find("/traits/")!=null ? 4 : 0;
    return {id=id,m={Duration=1,XPGainMult=1.0,Icon="",RawDescription=""},getID=function(){return id;},getType=function(){return type;},getIcon=function(){return "skill";},getName=function(){return name;},getNameOnly=function(){return name;},buildDescription=function(force){}};
};
foreach(file in ["core/memorial_archive","core/former_archive"])dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
D.FormerBrothers <- {current=function(){if(::World.Statistics.m.DCDFormerArchive==null)::World.Statistics.m.DCDFormerArchive=::DynamicCharacterDossier.FormerArchive.newData();return ::World.Statistics.m.DCDFormerArchive;}};
D.Memorials <- {current=function(){return {Schema=1,Records={},Links=[]};}};
function definition(id){foreach(candidate in D.VanillaCatalogue)if(candidate.ID==id)return candidate;throw "Unknown fixture definition";}
function nativeEvent(id,wrap=true) {
    local def=definition(id);dofile(reference+"/"+def.Path+".nut");
    local parts=split(def.Path,"/"),event=getroottable()[parts.top()];event.buildText=function(text){return text;};
    event.create();if(wrap)D.VanillaRuntime.attach(event,def);event.fire=hooks[def.Path].fire(event.fire);return event;
}
function participants(e,def,active=true) {
    local result=[];roster.Brothers=[];temporary.Brothers=[];
    foreach(field in def.Fields){local bro=brother(field);e.m[field]<-bro;result.push(bro);if(active)roster.Brothers.push(bro);else temporary.Brothers.push(bro);}
    if(roster.Brothers.len()==0)roster.Brothers.push(brother("Group Member"));
    return result;
}
function snapshotCount(bro){local data=D.Characters.get(bro);return "VanillaMemories" in data ? data.VanillaMemories.Outcomes.len() : 0;}
local adapters=0,stages=0;
foreach(def in D.VanillaCatalogue)if(def.Adapter==2 && !("Reviewed075" in def)) {
    ::Const.DLC.Unhold=def.Gate!="without_unhold";local e=nativeEvent(def.ID,false),bros=participants(e,def),target=bros[0],calls=0;
    check(e.m.ID==def.EventID && e.m.Screens.len()==def.Screens.len(),"exact native event/screens match declarative coverage: "+def.ID+" actual="+e.m.ID+" screens="+e.m.Screens.len()+" expected="+def.Screens.len());
    // Verify every registered native stage through the same observer boundary;
    // synthetic effects isolate observer contracts from unrelated engine APIs.
    foreach(screen in e.m.Screens) {
        local field=def.RoleScreens[screen.ID].len()>0 ? def.RoleScreens[screen.ID][0] : null;
        if(field==null && !def.ObserveGroup) {
            local count=snapshotCount(target),called=false;D.VanillaRuntime.begin(e);
            local result=D.VanillaRuntime.runNative(def,screen.ID,null,e,function(event){called=true;return "native-empty";},screen);
            check(called && result=="native-empty" && snapshotCount(target)==count,"native screen without a declared participant records nobody");stages++;continue;
        }
        target=field!=null ? e.m[field] : roster.Brothers[0];
        local original=function(event){calls++;target.getBaseProperties().Bravery+=2;return "native-return";};
        D.VanillaRuntime.begin(e);local before=target.getBaseProperties().Bravery;
        local result=D.VanillaRuntime.runNative(def,screen.ID,null,e,original,screen);
        check(result=="native-return" && target.getBaseProperties().Bravery==before+2,"native result/effect runs once unchanged");
        local data=D.Characters.get(target),key=def.ID+":"+(field==null ? "participant" : field.tolower());
        check("VanillaMemories" in data && key in data.VanillaMemories.Outcomes,"every selected native role/stage records a witnessed consequence: "+def.ID+" "+screen.ID+" warnings="+(warnings.len()?warnings.top():""));
        check(data.VanillaMemories.Outcomes[key].Data.outcome.find(screen.ID+":")==0,"exact observed native stage saved");
        local total=data.VanillaMemories.Outcomes[key].Count;
        D.VanillaRuntime.runNative(def,screen.ID,null,e,original,screen);
        check(D.Characters.get(target).VanillaMemories.Outcomes[key].Count==total,"reentered stage never duplicates observer facts");
        stages++;
    }
    check(calls>0,"native callback reentry behavior remains native");adapters++;
}
check(adapters==131 && stages>200,"expanded catalogue exercised without arbitrary content quota");
// Actual installed effect bodies for lasting development, teaching and chains.
foreach(id in ["aging_swordmaster","aging_swordmaster_paycut","squire_vs_hedge_knight","swordmaster_teaches","butcher_gives_pointers","flagellants_wounds_heal","farmer_old_tricks","cripple_pep_talk","miner_fresh_air","archery_stunt","disowned_noble_reminisces","monk_vs_monk","strength_contest","cow_tipping","shooting_contest","anatomist_reflects_on_nobles","anatomist_reflects_on_webknechts","anatomist_confronts_healer","anatomist_vs_splinter","killer_on_the_run_reminisces","eunuch_vs_insecure","fat_guy_gets_fit","dastard_loses_trait","ailing_recovers","glutton_gets_fat","spartan_should_eat_more","lose_fear_beasts","lose_fear_greenskins","lose_fear_undead","hate_greenskins","hate_undead","fear_beasts","fear_greenskins","fear_undead","gain_addiction","lose_addiction","oldguard_becomes_drunkard","disowned_noble_vs_deserter","oathtaker_happy_with_company"]) {
    local def=definition(id),e=nativeEvent(id),bros=participants(e,def);
    foreach(bro in bros)foreach(trait in ["insecure","fat","dastard","ailing","spartan","fear_beasts","fear_greenskins","fear_undead","addict"])bro.getSkills().add(::new("scripts/skills/traits/"+trait+"_trait"));
    foreach(bro in bros) {
        if(id=="anatomist_reflects_on_webknechts" || id=="fear_beasts")bro.getSkills().removeByID("trait.fear_beasts");
        if(id=="fear_greenskins")bro.getSkills().removeByID("trait.fear_greenskins");
        if(id=="fear_undead")bro.getSkills().removeByID("trait.fear_undead");
        if(id=="glutton_gets_fat")bro.getSkills().removeByID("trait.fat");
        if(id=="gain_addiction")bro.getSkills().removeByID("trait.addict");
    }
    // Native screen A is a proposal in some events; terminal effect screens are
    // checked independently with the actual original native function.
    local sampleScreens={aging_swordmaster="D",aging_swordmaster_paycut="A",squire_vs_hedge_knight="A",swordmaster_teaches="A",butcher_gives_pointers="A",flagellants_wounds_heal="A",farmer_old_tricks="A",cripple_pep_talk="A",miner_fresh_air="A",archery_stunt="C",disowned_noble_reminisces="B",monk_vs_monk="C",strength_contest="A",cow_tipping="Strong",shooting_contest="B",anatomist_reflects_on_nobles="A",anatomist_reflects_on_webknechts="A",anatomist_confronts_healer="E",anatomist_vs_splinter="A",killer_on_the_run_reminisces="A",eunuch_vs_insecure="A",fat_guy_gets_fit="A",dastard_loses_trait="A",ailing_recovers="A",glutton_gets_fat="A",spartan_should_eat_more="E",lose_fear_beasts="A",lose_fear_greenskins="A",lose_fear_undead="A",hate_greenskins="A",hate_undead="A",fear_beasts="A",fear_greenskins="A",fear_undead="A",gain_addiction="A",lose_addiction="A",oldguard_becomes_drunkard="A",disowned_noble_vs_deserter="A",oathtaker_happy_with_company="A"};
    local effectScreens=[sampleScreens[id]];
    foreach(screenID in effectScreens){D.VanillaRuntime.begin(e);e.setScreen(e.getScreen(screenID));}
    local found=false;foreach(bro in bros)if(snapshotCount(bro)>0)found=true;
    check(found,"actual native permanent effect observed: "+id);
}
local e=nativeEvent("education"),def=definition("education"),bros=participants(e,def);bros[0].getSkills().add(::new("scripts/skills/traits/dumb_trait"));e.fire();
check(snapshotCount(bros[0])==0,"native education proposal is not an earned outcome");local lowRand=::Math.rand;::Math.rand=function(a,b){return b;};e.processInput(0);::Math.rand=lowRand;
check(!bros[0].getSkills().hasSkill("trait.dumb") && snapshotCount(bros[0])>0,"actual successful native education choice removes Dumb then records");
e=nativeEvent("education");bros=participants(e,def);e.fire();e.processInput(1);check(snapshotCount(bros[0])==1,"explicit native refusal recorded honestly without fabricated stat change");
// A generic role named Teacher must not inflate the verified lesson count,
// even after an actual pilot lesson has already earned the teaching medal.
local verifiedTeacher=brother("Verified Tutor","background.swordmaster"),verifiedPupil=brother("Verified Pupil");roster.Brothers=[verifiedTeacher,verifiedPupil];
local pilot=nativeEvent("apprentice");pilot.m.Teacher=verifiedTeacher;pilot.m.Apprentice=verifiedPupil;pilot.fire();
check(::Dossier.getEligibility(verifiedTeacher,"teacher").Value==1,"actual pilot teaching establishes one verified lesson");
local generic=nativeEvent("swordmaster_teaches"),genericDef=definition("swordmaster_teaches");generic.m.Teacher=verifiedTeacher;generic.m.Student=verifiedPupil;D.VanillaRuntime.begin(generic);
D.VanillaRuntime.runNative(genericDef,"A",0,generic,function(event){return 0;},generic.getScreen("A").Options[0]);
local verifiedData=D.Characters.get(verifiedTeacher);
check("swordmaster_teaches:teacher" in verifiedData.VanillaMemories.Outcomes,"generic terminal participation is retained as an honest native story");
check(D.VanillaMemories.roleCount(verifiedData,"teacher")==1 && ::Dossier.getEligibility(verifiedTeacher,"teacher").Value==1 && ::Dossier.getProgress(verifiedTeacher,"teacher").Value==1,"generic Teacher refusal cannot inflate earned teaching eligibility or progress");
local noChange=nativeEvent("squire_vs_hedge_knight"),current=participants(noChange,definition("squire_vs_hedge_knight"))[0];
D.VanillaRuntime.begin(noChange);local noop=function(event){return "A";};D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,noop,{});check(snapshotCount(current)==0,"unchanged nonterminal callback creates no story");
D.VanillaRuntime.begin(noChange);enabled=false;D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,function(event){current.getBaseProperties().Bravery+=2;return 0;},{});enabled=true;
D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,noop,{});check(snapshotCount(current)==0,"re-enable does not replay disabled native stage");
D.VanillaRuntime.begin(noChange);check(rejects(function(){D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,function(event){throw "deliberate native failure";},{});}),"native exception preserved");check(snapshotCount(current)==0,"interrupted native callback yields no successful story");
D.VanillaRuntime.begin(noChange);D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,function(event){current.getBaseProperties().Bravery+=2;D.CampaignEpoch++;return 0;},{});check(snapshotCount(current)==0,"epoch replacement rejects stale native observer commit");
D.VanillaRuntime.begin(noChange);local previousState=::World.State;
D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,function(event){current.getBaseProperties().Bravery+=2;::World.State={m={}};return 0;},{});
::World.State=previousState;check(snapshotCount(current)==0,"replacement native world state rejects an older campaign reply");
D.VanillaRuntime.begin(noChange);local previousStatistics=::World.Statistics;
D.VanillaRuntime.runNative(definition("squire_vs_hedge_knight"),"A",null,noChange,function(event){current.getBaseProperties().Bravery+=2;::World.Statistics={m={DCDFormerArchive=null},getFallen=function(){return [];}};return 0;},{});
::World.Statistics=previousStatistics;check(snapshotCount(current)==0,"replacement native statistics owner rejects older archive transaction");
// One actual native occurrence contains a preparation flag and TWO distinct
// lasting reward stages. Each stage must be kept once, including after the
// earlier flag was already accepted; the final unchanged button adds nothing.
local act=nativeEvent("juggler_tempts_fate"),actBros=participants(act,definition("juggler_tempts_fate")),juggler=actBros[0];
local realLow=::Math.rand;::Math.rand=function(a,b){return a;};
act.fire();act.processInput(0);act.processInput(0);act.processInput(0);::Math.rand=realLow;
local actData=D.Characters.get(juggler),actRow=actData.VanillaMemories.Outcomes["juggler_tempts_fate:juggler"];
check(juggler.getBaseProperties().Bravery==43 && juggler.getBaseProperties().MeleeSkill==51 && juggler.getBaseProperties().RangedDefense==7,"actual native multi-stage consequences remain exact");
check(actRow.Count==3 && actRow.Data.outcome.find("E:")==0,"same-occurrence flag and both permanent native stages recorded once");
act.processInput(0);check(D.Characters.get(juggler).VanillaMemories.Outcomes["juggler_tempts_fate:juggler"].Count==3,"unchanged final native choice does not duplicate an accepted stage");
// Recruit entity ID differs from its newly allocated DCD UID. Admission uses
// the allocated post-native UID consistently across subsequent callbacks.
local recruitDef=definition("deserter_in_forest"),joinEvent=nativeEvent("deserter_in_forest",false),newRecruit=brother("New Native Recruit");
roster.Brothers=[];temporary.Brothers=[newRecruit];joinEvent.m.Dude=newRecruit;D.VanillaRuntime.begin(joinEvent);
D.VanillaRuntime.runNative(recruitDef,"B",null,joinEvent,function(event){roster.add(newRecruit);newRecruit.onHired();return 0;},{});
local newData=D.Characters.get(newRecruit);check(newRecruit.getID()!=newData.UID && newData.VanillaMemories.Outcomes["deserter_in_forest:dude"].Count==1,"new native recruit has exact current allocated UID");
D.VanillaRuntime.runNative(recruitDef,"B",0,joinEvent,function(event){return 0;},{});
check(D.Characters.get(newRecruit).VanillaMemories.Outcomes["deserter_in_forest:dude"].Count==1,"entity-to-UID transition cannot duplicate recruitment");
// Actual native crisis helper departure runs through exact roster removal.
local leave=nativeEvent("greenskins_slayer_leaves"),leaving=participants(leave,definition("greenskins_slayer_leaves"))[0],leaveUID=D.Characters.uid(leaving);
leave.fire();leave.processInput(0);
local departure=D.FormerArchive.get(D.FormerBrothers.current(),leaveUID);
check(!D.Characters.active(leaving) && departure!=null && departure.Departure.Kind=="native_event", "actual native departure freezes exact former UID");
check(departure.Departure.Event=="event.crisis.greenskins_slayer_leaves" && !("CompensationSelected" in departure.Departure)
    && !("Death" in departure) && !("dismissed" in departure.Counts),"native departure is neither captain dismissal nor invented death");
check(D.Presentation.prepare(D.Store.copy(departure)).Summary.find("left the company")!=null,"native departure player prose is honest");
// Real chain metadata plus exact same-build rollback and detached preservation.
local linked=brother("Linked Brother");roster.Brothers=[linked];local data=D.Characters.get(linked);
foreach(pair in [["kings_guard_1","C"],["kings_guard_2","A"]]) {
    local d=definition(pair[0]),fields={event=d.ID,outcome=pair[1]+":"+d.Stage,role="dude",peer="",consequence="Witnessed native consequence.",text="Witnessed native consequence.",title=d.Title,family=d.Family};
    D.VanillaMemories.accept(data,d.ID+":dude",day,fields);day++;
}
local saved=S.copy(data),view=D.Presentation.prepare(D.Characters.capture(linked,true)),related=0;
foreach(entry in view.History)if("RelatedHistory" in entry){check(entry.RelatedHistory.len()==1,"linked stages point to exact retained other row");related++;}
check(related==2 && !("RelatedHistory" in data.History.top()),"linked presentation remains detached and participant-specific");
local frozen=D.MemorialArchive.project(S.copy(view));check(frozen.History.top().Data.family=="kings_guard","detached archive retains linked native family context");
D.VanillaMemories.accept(data,"kings_guard_2:dude",day,{event="kings_guard_2",outcome="A:recovered",role="dude",peer="",consequence="Later.",text="Later.",title="Later",family="kings_guard"});
linked.m.DCDData=S.restore(S.copy(saved),saved.UID);check(same(linked.m.DCDData.VanillaMemories,saved.VanillaMemories),"rollback restores exact saved aggregate and stage context");
// Bounded high-turnover-like actor history, no external keys or growing replay IDs.
local heavy=S.newData(9999,1,1,0,0,false),roles=0;
foreach(key,d in D.VanillaMemories.Definitions){local event=d.Event,def=definition(event),fields={event=event,outcome=def.Screens[0]+":"+def.Stage,role=d.Role,peer="",consequence="Measured.",text="Measured.",title=def.Title,family=def.Family};D.VanillaMemories.accept(heavy,key,100+roles,fields);roles++;}
check(heavy.VanillaMemories.Outcomes.len()==128 && heavy.History.len()<=256 && heavy.AuthoredKeys.len()==0 && heavy.Narrative.len()==0,"expanded storage obeys bounded128 ledger/256 history/no native permanent replay keys");
// Narrow actual-event native Test shortcut: default off, explicit acknowledge,
// no Ironman, no automatic replay, and no direct success-record injection.
D.TestMode <- false;D.NativeBatch <- {Acknowledged=false,receipt=function(a,b,c){}};
D.TestWorldReady <- function(state){return true;};D.TestStatus <- function(text){};
::World.Assets.isIronman <- function(){return false;};
dofile(root+"/mod/dynamic_character_dossier/integration/native_story_test.nut");
check(rejects(function(){D.TestNativeStory.run();}),"normal mode refuses native story fixture");
D.TestMode=true;check(rejects(function(){D.TestNativeStory.run();}),"unacknowledged Test mode refuses native story fixture");
D.NativeBatch.Acknowledged=true;
local fixture=[brother("Rudolf"),brother("Bruno"),brother("Dietrich")];roster.Brothers=fixture;
D.TestDeeds <- {brothers=function(){return fixture;}};
::World.Flags.set("DCD.Test.StoryPrepared",true);
local actualLesson=nativeEvent("swordmaster_teaches"),managerCalls=0;
::World.Events <- {m={ActiveEvent=null},canFireEvent=function(){return true;},getEvent=function(id){return actualLesson;},fire=function(id,update=true){check(id=="event.swordmaster_teaches" && update==false,"only exact native fixture event bypasses scoring");managerCalls++;actualLesson.fire();return true;}};
check(D.TestNativeStory.run() && managerCalls==1 && fixture[2].getFlags().has("taughtBySwordmaster"),"fixture runs installed native effect and records observed consequence");
check(rejects(function(){D.TestNativeStory.run();}) && managerCalls==1,"completed or interrupted native fixture attempt cannot replay");
::World.Flags.set("DCD.Test.NativeStoryAttempted",false);fixture[1].alive=false;
check(rejects(function(){D.TestNativeStory.run();}) && managerCalls==1,"dead native fixture teacher is rejected even while still in roster");fixture[1].alive=true;
delete fixture[2].getFlags().values.taughtBySwordmaster;
local frozenTeacher=D.Characters.capture(fixture[1],true);frozenTeacher.Level <- 5;frozenTeacher.FormerUID <- frozenTeacher.UID;frozenTeacher.OriginalDossierUID <- frozenTeacher.UID;
frozenTeacher.Departure <- {Day=day,Kind="dismissed",CompensationSelected=false};D.FormerArchive.add(D.FormerBrothers.current(),frozenTeacher);
check(rejects(function(){D.TestNativeStory.run();}) && managerCalls==1,"archived native fixture UID is rejected without replay");
foreach(changeBoundary in ["day","roster","state","stash","enabled","tactical","loading"]) {
    local e=nativeEvent("swordmaster_teaches"),def=definition("swordmaster_teaches"),bros=participants(e,def),teacher=e.m.Teacher,pupil=e.m.Student;
    local teacherPrior=S.copy(D.Characters.get(teacher)),prior=S.copy(D.Characters.get(pupil)),oldDay=day,oldRoster=roster,oldState=::World.State,oldStash=stash,oldEnabled=enabled,oldTactical=tactical,oldLoading=D.Loading;
    local armed=false,reads=0,pinned=pupil.getFlags(),oldGetFlags=pupil.getFlags,oldCommit=D.VanillaRuntime.commitReady;
    pupil.getFlags=function(){if(armed && ++reads==2){
        if(changeBoundary=="day")day++;
        else if(changeBoundary=="roster")roster=clone roster;
        else if(changeBoundary=="state")::World.State=clone ::World.State;
        else if(changeBoundary=="stash")stash=clone stash;
        else if(changeBoundary=="enabled")enabled=false;
        else if(changeBoundary=="tactical")tactical=true;
        else if(changeBoundary=="loading")D.Loading=true;
    }
    return pinned;};
    D.VanillaRuntime.commitReady=function(before,staged,event,occurrence){armed=true;return oldCommit.call(this,before,staged,event,occurrence);};
    e.fire();D.VanillaRuntime.commitReady=oldCommit;pupil.getFlags=oldGetFlags;
    check(reads==2,"late "+changeBoundary+" boundary is reached during final native participant admission");
    check(pupil.getBaseProperties().MeleeDefense==6,"actual native lesson reward survives rejected late "+changeBoundary+" owner");
    check(same(prior,pupil.m.DCDData) && same(teacherPrior,teacher.m.DCDData),"late "+changeBoundary+" boundary cannot publish a partial native story or canonical lesson");
    day=oldDay;roster=oldRoster;::World.State=oldState;stash=oldStash;enabled=oldEnabled;tactical=oldTactical;D.Loading=oldLoading;
}
check(unexpectedVmErrors==0,"no unexpected native-wrapper VM errors");
print("PASS native owner060 "+checks+" checks; adapters="+adapters+" stages="+stages+"\n");
