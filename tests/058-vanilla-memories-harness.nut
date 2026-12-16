// Actual installed native fire/setScreen/choice callbacks plus narrow engine
// facades. This proves observation semantics offline, not native gameplay.
local root=vargv[0],reference=vargv.len()>1 ? vargv[1] : root+"/artifacts/reference/vanilla059";
local checks=0,day=20,enabled=true,tactical=false,warnings=[],hooks={},nextID=1,unexpectedVmErrors=0;
seterrorhandler(function(error){if(error!="native item failure"){unexpectedVmErrors++;print("FAIL unexpected VM error: "+error+"\n");}});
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
::Math <- {max=function(a,b){return a>b?a:b;},rand=function(a,b){return a;}};
::Const <- {DLC={Unhold=true,Paladins=true},Strings={getArticle=function(name){return "a ";}},SkillType={PermanentInjury=2},UI={Color={PositiveEventValue="green"}},MoodState={Neutral=0},MoodStateIcon=["mood"],MoodStateEvent=[" is content."]};
::logInfo <- function(text){};::logWarning <- function(text){warnings.push(text);};
::Time <- {getVirtualTimeF=function(){return day*86400.0;}};
local stash={Items=[],getItems=function(){return this.Items;},add=function(item){this.Items.push(item);}};
local roster={Brothers=[],getAll=function(){return this.Brothers;},add=function(bro){this.Brothers.push(bro);}};
function flags(){return {values={},has=function(k){return k in this.values;},get=function(k){return k in this.values?this.values[k]:false;},getAsInt=function(k){return k in this.values?this.values[k]:0;},set=function(k,v){this.values[k]<-v;},increment=function(k,n){this.set(k,this.getAsInt(k)+n);},add=function(k){this.set(k,true);}};}
function brother(name="Otto",background="background.apprentice") {
    local f=flags(),properties={MeleeSkill=50,MeleeDefense=5,Bravery=40,Initiative=90,Stamina=100,Hitpoints=50},skills={Items=[],getAllSkillsOfType=function(type){return [];},getSkillByID=function(id){foreach(skill in this.Items)if(skill.id==id)return skill;return null;},add=function(skill){this.Items.push(skill);},update=function(){}},bg={m={RawDescription=""},getID=function(){return background;},getName=function(){return "Apprentice";},buildDescription=function(force){}};
    return {m={DCDData=null},id=nextID++,alive=true,hp=50,stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},getHitpoints=function(){return this.hp;},addLightInjury=function(){this.hp-=5;},
        getName=function(){return name;},getNameOnly=function(){return name;},getTitle=function(){return "";},getID=function(){return this.id;},getFlags=function(){return f;},getBaseProperties=function(){return properties;},getSkills=function(){return skills;},getBackground=function(){return bg;},getLifetimeStats=function(){return this.stats;},getDaysWithCompany=function(){return 0;},getImagePath=function(){return "portrait";},isAlive=function(){return this.alive;},getMoodState=function(){return 0;},improveMood=function(n,text){},worsenMood=function(n,text){},setStartValuesEx=function(values){},onHired=function(){::DynamicCharacterDossier.Characters.get(this,true);}};
}
local temporary={Brothers=[],create=function(path){local b=brother("New Apprentice");this.Brothers.push(b);return b;},clear=function(){this.Brothers=[];}};
::World <- {Statistics={m={}},Flags=flags(),State={m={}},getTime=function(){return {Days=day,SecondsPerDay=86400};},getPlayerRoster=function(){return roster;},getTemporaryRoster=function(){return temporary;},Assets={getStash=function(){return stash;},getOrigin=function(){return {getID=function(){return "scenario.paladins";}};}}};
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
::new <- function(path){if(path.find("new_trained_effect")!=null)return {id="effects.trained",m={Duration=1,XPGainMult=1.0,Icon=""},getIcon=function(){return "trained";},getName=function(){return "Trained";}};
    local id=path.find("holy_water")!=null ? "weapon.holy_water" : path.find("throwing_net")!=null ? "tool.throwing_net" : "weapon.wooden_stick";
    return {getID=function(){return id;},getName=function(){return id=="tool.throwing_net" ? "Throwing Net" : id=="weapon.holy_water" ? "Flask of Blessed Water" : "Wooden Stick";},getIcon=function(){return "item";}};};
function nativeEvent(id) {
    local def=null;foreach(candidate in D.VanillaCatalogue)if(candidate.ID==id)def=candidate;
    dofile(reference+"/"+def.Path+".nut");
    local parts=split(def.Path,"/"),className=parts.top(),event=getroottable()[className],q=hooks[def.Path];
    event.buildText=function(text){return text;};event.create=q.create(event.create);event.fire=q.fire(event.fire);event.create();return event;
}
local teacher=brother("Konrad","background.swordmaster"),student=brother("Otto");roster.Brothers=[teacher,student];
local beforeStats=S.copy(student.getBaseProperties()),lesson=nativeEvent("apprentice");lesson.m.Teacher=teacher;lesson.m.Apprentice=student;lesson.fire();
check(student.getBaseProperties().MeleeSkill>beforeStats.MeleeSkill && ::Dossier.hasMilestone(student,"learned_on_road"),"actual native apprentice benefit precedes earned learning medal");
check(::Dossier.hasMilestone(teacher,"teacher") && D.VanillaMemories.roleCount(D.Characters.get(teacher),"teacher")==1,"actual teacher receives one lesson attestation");
check(::Dossier.has(student,"dcd.vanilla.apprentice","A:learner") && ::Dossier.getEligibility(student,"learned_on_road").Observed,"namespaced successful outcome and known observed date");
local recordCount=D.Characters.get(student).History.len();lesson.setScreen(lesson.getScreen("A"));
check(D.VanillaMemories.roleCount(D.Characters.get(student),"learner")==1 && D.Characters.get(student).History.len()==recordCount,"repeated native screen never duplicates saved observation");
local query=::Dossier.getEligibility(teacher,"teacher");query.Data.event="tampered";check(::Dossier.getEligibility(teacher,"teacher").Data.event=="apprentice","thin query context detached");
check(::Dossier.APIVersion==1 && ::Dossier.hasCapability("builtin_eligibility_v1") && !::Dossier.hasCapability("future_registry"),"additive API1 capability boundary");
local brawler=brother("Bruno","background.brawler"),pupil=brother("Wilhelm");roster.Brothers.push(brawler);roster.Brothers.push(pupil);
local brawl=nativeEvent("brawler");brawl.m.Brawler=brawler;brawl.m.Student=pupil;brawl.fire();
check(pupil.getFlags().has("brawler_teaches") && !::Dossier.hasMilestone(pupil,"learned_on_road"),"pre-choice participation flag earns nothing");
brawl.processInput(1);check(::Dossier.hasMilestone(pupil,"learned_on_road") && ::Dossier.has(pupil,"dcd.vanilla.brawler","C:learner"),"selected hitpoint lesson is attributed after native outcome");
brawl.setScreen(brawl.getScreen("B"));check(D.VanillaMemories.roleCount(D.Characters.get(pupil),"learner")==1,"a different reentered lesson screen cannot become another incident");
foreach(option in [0,2]) {
    local s=brother("Brawler Pupil"),t=brother("Brawler Teacher","background.brawler");roster.Brothers.push(s);roster.Brothers.push(t);
    local e=nativeEvent("brawler");e.m.Student=s;e.m.Brawler=t;e.fire();e.processInput(option);
    check(::Dossier.hasMilestone(t,"teacher") && ::Dossier.hasMilestone(s,"learned_on_road"),"other real brawler choice successfully observed");
}
foreach(bg in ["background.retired_soldier","background.sellsword","background.hedge_knight"]) {
    local s=brother("Apprentice"),t=brother("Master",bg);roster.Brothers.push(s);roster.Brothers.push(t);
    local e=nativeEvent("apprentice");e.m.Apprentice=s;e.m.Teacher=t;e.fire();
    check(::Dossier.hasMilestone(t,"teacher") && ::Dossier.hasMilestone(s,"learned_on_road"),"real apprentice variant observed");
}
foreach(id in ["anatomist","oathtaker"]) {
    local s=brother("New Student"),t=brother("Tutor");roster.Brothers.push(s);roster.Brothers.push(t);
    local e=nativeEvent(id),def=null;foreach(x in D.VanillaCatalogue)if(x.ID==id)def=x;e.m[def.Learner]=s;e.m[def.Teacher]=t;e.fire();
    check(::Dossier.hasMilestone(s,"learned_on_road") && ::Dossier.getEligibility(t,"teacher").Data.event==id,"actual gated DLC teaching variant observed");
}
local crafts=[];
foreach(id in ["net","holy_water","find"]) {
    local bro=brother("Craftsman");roster.Brothers.push(bro);local e=nativeEvent(id),def=null;foreach(x in D.VanillaCatalogue)if(x.ID==id)def=x;e.m[def.Actor]=bro;e.fire();crafts.push(bro);
    check("VanillaMemories" in D.Characters.get(bro),"actual item addition earns saved consequence");
    check(::Dossier.hasMilestone(bro,"trade_remembered")==(id!="find"),"finding is not a craft and earns no crafting medal");
    local rows=D.Characters.get(bro).History.len(),keys=D.Characters.get(bro).AuthoredKeys.len();
    for(local n=0;n<100;n++){day++;e.fire();}
    local d=D.Characters.get(bro);check(d.History.len()==rows && d.AuthoredKeys.len()==keys && d.VanillaMemories.Outcomes.len()==1,"repeated items aggregate with bounded rows and no permanent keys");
}
local recruit=nativeEvent("recruit"),oldSize=roster.Brothers.len();recruit.fire();local adopted=recruit.m.Dude;recruit.processInput(0);
check(roster.Brothers.len()==oldSize+1 && ::Dossier.has(adopted,"dcd.vanilla.recruit","accepted:recruit"),"actual accepted recruitment verifies exact active actor");
local rejected=nativeEvent("recruit");rejected.fire();local declined=rejected.m.Dude;rejected.processInput(1);
check(!D.Characters.active(declined) && !("DCDData" in declined.m && declined.m.DCDData!=null),"same terminal value on decline creates no dossier or memory");
local disabledBro=brother("Disabled Craftsman");roster.Brothers.push(disabledBro);local disabledEvent=nativeEvent("net");disabledEvent.m.Ratcatcher=disabledBro;enabled=false;disabledEvent.fire();enabled=true;disabledEvent.setScreen(disabledEvent.getScreen("A"));
check(!("VanillaMemories" in D.Characters.get(disabledBro)),"enable does not replay an outcome displayed while disabled");
disabledEvent.fire();check(::Dossier.hasMilestone(disabledBro,"trade_remembered"),"new incident after enable may qualify normally");
local switched=brother("Setting Changed");roster.Brothers.push(switched);local switchedEvent=nativeEvent("net");switchedEvent.m.Ratcatcher=switched;
local actualAdd=stash.add;stash.add=function(item){actualAdd.call(this,item);enabled=false;};switchedEvent.fire();stash.add=actualAdd;enabled=true;
switchedEvent.setScreen(switchedEvent.getScreen("A"));check(!("VanillaMemories" in D.Characters.get(switched)),"setting switched off during native outcome suppresses record and later replay");
local settingsFailure=brother("Unavailable Setting");roster.Brothers.push(settingsFailure);local settingsEvent=nativeEvent("net");settingsEvent.m.Ratcatcher=settingsFailure;
local settingGetter=D.VanillaRuntime.Setting.getValue,itemsBefore=stash.Items.len();D.VanillaRuntime.Setting.getValue=function(){throw "setting read failure";};settingsEvent.fire();D.VanillaRuntime.Setting.getValue=settingGetter;
check(stash.Items.len()==itemsBefore+1 && !("VanillaMemories" in D.Characters.get(settingsFailure)),"observer setting read failure never prevents native item addition");
local postFailure=brother("Post-read Failure");roster.Brothers.push(postFailure);local postEvent=nativeEvent("net");postEvent.m.Ratcatcher=postFailure;
stash.add=function(item){actualAdd.call(this,item);D.VanillaRuntime.Setting.getValue=function(){throw "setting read failure";};};postEvent.fire();stash.add=actualAdd;D.VanillaRuntime.Setting.getValue=settingGetter;
check(!("VanillaMemories" in D.Characters.get(postFailure)),"observer post-read failure leaves successful native effects intact without a partial saved fact");
local recursive=brother("Reentrant Craft");roster.Brothers.push(recursive);local recursiveEvent=nativeEvent("net");recursiveEvent.m.Ratcatcher=recursive;local entered=false;
stash.add=function(item){actualAdd.call(this,item);if(!entered){entered=true;recursiveEvent.fire();}};recursiveEvent.fire();stash.add=actualAdd;
check(D.VanillaMemories.roleCount(D.Characters.get(recursive),"crafter")==1,"reentrant new occurrence commits its own verified outcome and rejects stale outer capture");
check(!("VanillaMemories" in D.Characters.capture(recursive)) && "VanillaMemories" in D.Characters.capture(recursive,true),"public actor capture hides private role ledger while internal freezing can project it");
local atomicTeacher=brother("Atomic Tutor","background.swordmaster"),atomicStudent=brother("Atomic Student");roster.Brothers.push(atomicTeacher);roster.Brothers.push(atomicStudent);
local atomicEvent=nativeEvent("apprentice");atomicEvent.m.Teacher=atomicTeacher;atomicEvent.m.Apprentice=atomicStudent;
local studentUID=D.Characters.uid(atomicStudent),validateSaved=S.validateSaved,nativeSkill=atomicStudent.getBaseProperties().MeleeSkill;
S.validateSaved=function(data,uid){if(uid==studentUID)throw "rejected second participant";return validateSaved.call(this,data,uid);};atomicEvent.fire();S.validateSaved=validateSaved;
check(atomicStudent.getBaseProperties().MeleeSkill>nativeSkill,"second participant validation failure never rolls back native training");
check(!("VanillaMemories" in D.Characters.get(atomicTeacher)) && !("VanillaMemories" in D.Characters.get(atomicStudent)) && !::Dossier.hasMilestone(atomicTeacher,"teacher"),"paired observer commit rejects both staged memories when either participant fails validation");
local nativeAdd=stash.add,failedBro=brother("Failed Craft");roster.Brothers.push(failedBro);local failure=nativeEvent("net");failure.m.Ratcatcher=failedBro;
stash.add=function(item){};failure.fire();check(!("VanillaMemories" in D.Characters.get(failedBro)),"silent rejected item addition creates no success fact");
stash.add=function(item){throw "native item failure";};check(rejects(function(){failure.fire();}),"native callback exception is preserved");
check(!("VanillaMemories" in D.Characters.get(failedBro)),"native failure creates no successful record");stash.add=nativeAdd;
local oldGate=::Const.DLC.Unhold;::Const.DLC.Unhold=false;local gated=brother("No DLC");roster.Brothers.push(gated);local gateEvent=nativeEvent("holy_water");gateEvent.m.Monk=gated;gateEvent.fire();check(!("VanillaMemories" in D.Characters.get(gated)),"DLC gate suppresses observer even when a fixture forces native event");::Const.DLC.Unhold=oldGate;
local stale=brother("Stale Campaign");roster.Brothers.push(stale);local staleEvent=nativeEvent("net");staleEvent.m.Ratcatcher=stale;
stash.add=function(item){nativeAdd.call(this,item);D.CampaignEpoch++;};staleEvent.fire();check(!("VanillaMemories" in D.Characters.get(stale)),"campaign epoch change rejects stale post-native observation");stash.add=nativeAdd;
local ledger=D.Characters.get(crafts[0]),saved=S.copy(ledger);day++;local extra=nativeEvent("net");extra.m.Ratcatcher=crafts[0];extra.fire();
check(D.Characters.get(crafts[0]).VanillaMemories.Outcomes["net:crafter"].Count==saved.VanillaMemories.Outcomes["net:crafter"].Count+1,"later genuine incident increments aggregate");
crafts[0].m.DCDData=S.restore(S.copy(saved),saved.UID);D.CampaignEpoch++;
check(same(D.Characters.get(crafts[0]).VanillaMemories,saved.VanillaMemories),"rollback restores saved aggregate without external ledger");
local malformed=S.copy(saved);malformed.VanillaMemories.Outcomes["net:crafter"].Count=-1;check(rejects(function(){S.restore(malformed,saved.UID);}),"damaged optional supplement fails closed");
local observed=S.newData(900,1,1,0,0,false);D.Observations.kill(observed,0,1,"Bandit",50,false,3);check(D.BuiltinQueries.eligibility(observed,"first_lifetime_kill").Day==3,"first lifetime kill retains actual native-credit observation date");
local legacy=S.newData(901,5,1,25,7,true);D.Milestones.evaluate(legacy,0);check(D.BuiltinQueries.eligibility(legacy,"veteran").Eligible && !D.BuiltinQueries.eligibility(legacy,"veteran").Observed,"imported veteran qualifies without inventing observed date");
check(!D.BuiltinQueries.eligibility(legacy,"first_lifetime_kill").Eligible && D.BuiltinQueries.progress(legacy,10,"leviathans_bane")==null,"old kills and hidden deed do not become observed first or progress spoiler");
local frozenView=D.Presentation.prepare(D.Characters.capture(crafts[0])),points=D.BuiltinQueries.turningPoints(frozenView);check(points.len()<=5 && points[0].Kind=="vanilla_event" && points[0].HistoryIndex<frozenView.History.len(),"turning point links exact retained copied Chronicle row");points[0].Text="edited";check(frozenView.History[points[0].HistoryIndex].Text!="edited","turning point DTO is detached");
local rewards=S.newData(902,1,1,0,0,false);foreach(id in ["teacher","trade_remembered","learned_on_road"])D.Milestones.award(rewards,id,1);
local projection=D.Distinctions.projection(rewards,true);check(projection.General.len()==0 && D.Distinctions.firstMythic(rewards)==null,"new medals preserve universal passive and Mythic budgets");
local snap=D.Distinctions.snapshot(rewards,true),props={Bravery=40,Initiative=90,Stamina=100,MeleeSkill=50,RangedSkill=40};
D.Distinctions.applyProperties(snap,props,{AdjacentAllies=2,HighFatigue=true});check(props.Bravery==42 && props.Initiative==95 && props.Stamina==100,"conditional passives do not change their fatigue threshold denominator");
rewards.Distinctions <- {Schema=1,ActiveID="trade_remembered",Revision=1,PerkAwarded=false,PerkMilestoneID=null,PerkDay=null};
for(local n=0;n<50;n++){local p={Stamina=100,Initiative=90};D.Distinctions.applyProperties(D.Distinctions.snapshot(rewards,true),p,{HighFatigue=true,AdjacentAllies=1});check(p.Stamina==105 && p.Initiative==95,"fresh native property recomputation remains stable");}
local allRewards=S.newData(903,1,1,0,0,false);foreach(def in D.Milestones.Catalogue)D.Milestones.award(allRewards,def.id,1,"fixture",null,false);
local allSnapshot=D.Distinctions.snapshot(allRewards,true),formation={Bravery=40,Initiative=90,Stamina=100,MeleeSkill=50,RangedSkill=40,MeleeDefense=5};
D.Distinctions.applyProperties(allSnapshot,formation,{AdjacentAllies=2,LowHealth=true,HighFatigue=true});
check(formation.Bravery==57 && formation.Initiative==108 && formation.Stamina==110,"complete passives preserve universal twenty-five while Camp Mentor replaces Teacher with four formation Resolve");
local solo={Bravery=40,Initiative=90,MeleeDefense=5};D.Distinctions.applyProperties(allSnapshot,solo,{AdjacentAllies=0,LowHealth=true,HighFatigue=true});
check(solo.Bravery==48 && solo.Initiative==118 && solo.MeleeDefense==8,"solo teaching condition excludes formation while stacking the learning and highest Arena Initiative passives");
local allState=D.Distinctions.ensure(allRewards);allState.ActiveID="teacher";local selectedProps={Bravery=40,Stamina=100,MeleeSkill=50,RangedSkill=40,MeleeDefense=5,RangedDefense=4};
D.Distinctions.applyProperties(D.Distinctions.snapshot(allRewards,true),selectedProps,{AdjacentAllies=2,LowHealth=false,HighFatigue=false});
check(selectedProps.Bravery==61 && selectedProps.Stamina==110 && selectedProps.MeleeSkill==53 && selectedProps.MeleeDefense==7 && selectedProps.RangedDefense==6,"saved Teacher selection resolves to the highest Camp Mentor formation active without double-counting lower teaching rewards");
allState.ActiveID="trade_remembered";selectedProps={Bravery=40,Stamina=100,MeleeSkill=50,RangedSkill=40};D.Distinctions.applyProperties(D.Distinctions.snapshot(allRewards,true),selectedProps,{AdjacentAllies=1,LowHealth=false,HighFatigue=false});
check(selectedProps.Bravery==44 && selectedProps.Stamina==115 && selectedProps.MeleeSkill==53,"selected craft uses one stable active slot without teaching or learning actives");
allState.ActiveID="learned_on_road";selectedProps={Bravery=40,Stamina=100,MeleeSkill=50,RangedSkill=40};D.Distinctions.applyProperties(D.Distinctions.snapshot(allRewards,true),selectedProps,{AdjacentAllies=1,LowHealth=false,HighFatigue=false});
check(selectedProps.Bravery==44 && selectedProps.Stamina==110 && selectedProps.MeleeSkill==56 && selectedProps.RangedSkill==46,"selected learning benefit remains bounded and excludes other active rewards");
::Const.Serialization <- {Version=100};dofile(root+"/tests/msu-codec-bootstrap.nut");dofile(root+"/mod/dynamic_character_dossier/integration/archive_codec.nut");dofile(root+"/mod/dynamic_character_dossier/integration/compact_codec.nut");
local encoded=D.CompactCodec.pack(saved),decoded=D.CompactCodec.unpack(encoded);check(same(decoded,saved),"actual installed MSU codec round-trips the bounded supplement losslessly");
check(S.restore(decoded,saved.UID).VanillaMemories.Outcomes["net:crafter"].Count==101,"restored persisted aggregate has exact accepted total");
check(unexpectedVmErrors==0,"no unexpected native-wrapper VM errors");
print("PASS vanilla memories "+checks+" checks\n");
