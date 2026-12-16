// 0.7.5: actual installed native screen effects plus narrow engine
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
::World <- {Statistics={m={DCDFormerArchive=null},getFallen=function(){return [];}},Flags=flags(),State={m={}},getTime=function(){return {Days=day,SecondsPerDay=86400};},getPlayerRoster=function(){return roster;},getTemporaryRoster=function(){return temporary;},Assets={addAmmo=function(n){},getName=function(){return "Test Company";},getStash=function(){return stash;},getOrigin=function(){return {getID=function(){return "scenario.paladins";}};}}};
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

::World.Assets.addMoney <- function(amount){};
::Const.Injury.Jousting <- ["injury.fixture"];
local oldNew=::new;
::new=function(path){
    if(path.find("/items/")!=null){local parts=split(path,"/"),name=parts.top(),id=name=="wolf_item" ? "accessory.warwolf":"weapon."+name;
        return {m={Name=name},getID=function(){return id;},getName=function(){return this.m.Name;},getIcon=function(){return "fixture.png";}};}
    return oldNew(path);
};
function effectScreen(e,id){
    foreach(screen in e.m.Screens)if(screen.ID==id){screen.start(e);return;}
    throw "Missing native screen "+id;
}
function countMemory(bro,id){local data=D.Characters.get(bro);return "VanillaMemories" in data && id in data.VanillaMemories.Outcomes ? data.VanillaMemories.Outcomes[id].Count:0;}
function prep(id){local def=definition(id),e=nativeEvent(id),bros=participants(e,def);D.VanillaRuntime.begin(e);
    check(e.m.ID==def.EventID && e.m.Screens.len()==def.Screens.len(),"exact native event and full screen shape: "+id);
    return e;}
check(D.VanillaCatalogue.len()==145,"current inventory has 145 curated events");
// Native group rewards: only actual permanent recipients.
local e=prep("oathtakers_all_oaths_complete"),bro=::World.getPlayerRoster().getAll()[0],bystander=brother("Absent");
effectScreen(e,"A");check(bro.getBaseProperties().Bravery==41 && countMemory(bro,"oathtakers_all_oaths_complete:participant")==1,"actual native +1 Resolve remembered");
check(bystander.m.DCDData==null,"nonparticipant not credited");
e=prep("player_is_rich");bro=::World.getPlayerRoster().getAll()[0];local slave=brother("Slave","background.slave"),captain=brother("Captain");captain.getFlags().set("IsPlayerCharacter",true);
::World.getPlayerRoster().getAll().extend([slave,captain]);effectScreen(e,"B");
check(bro.getBaseProperties().DailyWage==14 && countMemory(bro,"player_is_rich:participant")==1,"actual native four-crown raise remembered");
check(slave.getBaseProperties().DailyWage==10 && snapshotCount(slave)==0 && snapshotCount(captain)==0,"native wage exclusions stay uncredited");
e=prep("player_is_rich");bro=::World.getPlayerRoster().getAll()[0];bro.getBackground().isExcluded <- function(id){return false;};effectScreen(e,"C");
check(bro.getSkills().hasSkill("trait.greedy") && countMemory(bro,"player_is_rich:participant")==1,"actual new Greedy trait remembered");
e=prep("player_is_rich");bro=::World.getPlayerRoster().getAll()[0];bro.getSkills().add(::new("scripts/skills/traits/greedy_trait"));effectScreen(e,"C");
check(snapshotCount(bro)==0,"already Greedy mood-only refusal not recorded");
e=prep("more_men");bro=::World.getPlayerRoster().getAll()[0];effectScreen(e,"A");effectScreen(e,"B");check(snapshotCount(bro)==0,"ordinary recruitment request and refusal not recorded");
effectScreen(e,"G");check(bro.getBaseProperties().DailyWage==13 && countMemory(bro,"more_men:participant")==1,"actual native three-crown raise remembered");
// Native item creation, with exact item IDs and exact named craftsman/tamer.
foreach(screenID in ["B","C"]){e=prep("bowyer_crafts_masterwork");bro=e.m.Bowyer;local other=brother("Bystander");::World.getPlayerRoster().getAll().push(other);
    effectScreen(e,screenID);local key="bowyer_crafts_masterwork:bowyer";
    check(countMemory(bro,key)==1 && snapshotCount(other)==0,"only native bowyer receives actual crafted-bow memory: "+screenID);
    local text=D.Characters.get(bro).VanillaMemories.Outcomes[key].Data.text;
    check(text.find(screenID=="B" ? "masterwork bow":"wonky")!=null,"authored success/failure prose matches actual item");
    effectScreen(e,screenID);check(countMemory(bro,key)==1,"duplicate callback never duplicates DCD memory");
}
e=prep("bowyer_crafts_masterwork");bro=e.m.Bowyer;effectScreen(e,"A");effectScreen(e,"D");check(snapshotCount(bro)==0,"bowyer refused proposal has no fabricated creation memory");
e=prep("houndmaster_tames_wolf");bro=e.m.Houndmaster;effectScreen(e,"A");check(countMemory(bro,"houndmaster_tames_wolf:houndmaster")==1,"actual native warwolf creation remembered");
// Joust: only resolved personal outcomes; captain's bet is never a personal win.
foreach(screenID in ["WinNobet","WinBet","LoseNobet","LoseBet"]){e=prep("jousting_tournament");bro=e.m.Jouster;e.m.Bet=500;
    bro.addInjury=function(pool){local injury={getID=function(){return "injury.fixture";},getType=function(){return ::Const.SkillType.Injury;},getName=function(){return "a fractured rib";},getNameOnly=function(){return "a fractured rib";},getIcon=function(){return "injury";}};this.getSkills().add(injury);return injury;};
    effectScreen(e,screenID);local key="jousting_tournament:jouster";
    check(countMemory(bro,key)==1,"actual resolved native joust remembered: "+screenID);
    local text=D.Characters.get(bro).VanillaMemories.Outcomes[key].Data.text;
    check(text.find(screenID.find("Win")==0 ? "won the jousting":"fractured rib")!=null,"personal result and injury prose verified");
}
e=prep("jousting_tournament");bro=e.m.Jouster;foreach(id in ["A","E","P","Win","Lose","D","H","I"])effectScreen(e,id);check(snapshotCount(bro)==0,"invitation, anticipation, captain-only payment and refusal are uncredited");
// A wrong new item cannot authorize the declared wolf/bow outcome.
e=prep("houndmaster_tames_wolf");bro=e.m.Houndmaster;local def=definition("houndmaster_tames_wolf"),screen=e.m.Screens[0];
D.VanillaRuntime.runNative(def,"A",null,e,function(event){::World.Assets.getStash().add(::new("scripts/items/weapons/wonky_bow"));},screen);
check(snapshotCount(bro)==0,"unrelated item delta rejected");
check(warnings.len()==0,"all six native observer paths completed without warnings");
check(unexpectedVmErrors==0,"no unexpected wrapper errors");
print("PASS vanilla075 "+checks+" checks\n");
