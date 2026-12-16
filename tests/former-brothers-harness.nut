// Real installed dismissal/skills/transfer bodies; narrow engine and UI facades.
local root=vargv[0],checks=0,compiled=vargv.len()>1 && vargv[1]=="compiled";
seterrorhandler(function(error){}); // Expected caught native exceptions are asserted below.
function check(value,message){if(!value){print("FAIL "+message+"\n");throw "FAIL "+message;}
    checks++;}
function rejects(callback,message){local rejected=false;try{callback();}catch(e){rejected=true;}check(rejected,message);}
function same(a,b){if(typeof a!=typeof b)return false;if(typeof a=="table" || typeof a=="array"){
    if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b) || !same(v,b[k]))return false;return true;
    }
    return a==b;
}
::logInfo <- function(text){};::logWarning <- function(text){};
::Hooks <- {errorAndThrow=function(message){throw message;},error=function(message){throw message;},warn=function(message){}};
dofile("C:/path/to/reference/dossier/modern_hooks/modern_hooks/q_object.nut");
::inherit <- function(path,definition){return definition;};::createColor <- function(value){return value;};
::Math <- {max=function(a,b){return a>b?a:b;},maxf=function(a,b){return a>b?a:b;},rand=function(a,b){return a;}};
::Const <- {Serialization={Version=100},Items={ItemFilter={All=0}},ItemSlot={COUNT=1},SkillType={PermanentInjury=2,Injury=1},
    CharacterScreen={InventoryMode={Ground=0,Stash=1,BattlePreparation=2}},Tactical={Settings={SwitchItemAPCost=1,SwitchTwoHanderAPCost=1,SwitchShieldAPCost=1}}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
// Compiled mode retains the installed native source/function/local debug names.
// This is a standalone VM probe, not a launch or gameplay acceptance claim.
dofile("C:/path/to/reference/dossier/vanilla/scripts/ui/screens/character/character_screen."+(compiled?"cnut":"nut"));
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/skill_container."+(compiled?"cnut":"nut"));
dofile("C:/path/to/reference/dossier/vanilla/scripts/items/item_container.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
local unwrappedNativeDismiss=::character_screen.onDismissCharacter;
::player <- {onDeath=function(killer,skill,tile,fatality){::Effects.deaths++;return "native_death";},
    getObituaryInfo=function(skill,killer,fatality){::Effects.obituaries++;return "native_obituary";}};
local nativeClasses={};
nativeClasses["scripts/ui/screens/character/character_screen"] <- ::character_screen;
nativeClasses["scripts/skills/skill_container"] <- ::skill_container;
nativeClasses["scripts/items/item_container"] <- ::item_container;
nativeClasses["scripts/statistics/statistics_manager"] <- ::statistics_manager;
nativeClasses["scripts/entity/tactical/player"] <- ::player;
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,TestMode=false,
    MH={getID=function(){return "mod_dynamic_character_dossier";},getName=function(){return "DCD";},
        hook=function(path,callback){callback(::Hooks.__Q.Q(this,path,nativeClasses[path]));}}};
local D=::DynamicCharacterDossier;
foreach(file in ["core/store","core/personal_records","core/milestones","core/observations","core/presentation","core/memorial_archive","integration/characters","core/former_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
D.Memorials <- {current=function(){return ::World.Statistics.m.DCDArchive;}};
dofile(root+"/mod/dynamic_character_dossier/integration/former_brothers.nut");
function flags(){local f=clone ::tag_collection;f.m={};return f;}
::Effects <- {};::SkillCallback <- null;::ItemCallback <- null;::RemoveCallback <- null;::ThrowQuery <- false;::ThrowTopbar <- false;
::roster <- {Brothers=[],getAll=function(){return this.Brothers;},getSize=function(){return this.Brothers.len();},
    remove=function(bro){::Effects.removes++;if(::RemoveCallback!=null)::RemoveCallback(bro);local index=this.Brothers.find(bro);if(index!=null)this.Brothers.remove(index);}};
::Tactical <- {Active=false,Alias=null,isActive=function(){return this.Active;},getEntityByID=function(id){
    if(this.Alias!=null)return this.Alias;foreach(bro in ::roster.Brothers)if(bro.getID()==id)return bro;return null;}};
::World <- {Flags=null,State=null,Statistics=null,Assets=null,getTime=function(){return {Days=20};},getPlayerRoster=function(){return ::roster;}};
function brother(id,uid) {
    local f=flags();f.set("DCD.UID",uid);
    local skills=clone ::skill_container;skills.m={Actor=null,Skills=[],SkillsToAdd=[],BusyStack=0,IsUpdating=false,IsBusy=false};skills.update=function(){};
    local items=clone ::item_container;items.m={Actor=null,Items=[[]]};
    local bro={m={DCDData=null},id=id,days=2,Alive=true,flags=f,Skills=skills,Items=items,
        stats={Battles=3,Kills=2,MostPowerfulVanquishedXP=0},
        getID=function(){return this.id;},getFlags=function(){return this.flags;},getLifetimeStats=function(){return this.stats;},
        getName=function(){return "Hermann the Steady";},getNameOnly=function(){return "Hermann";},getTitle=function(){return "the Steady";},
        getBackground=function(){return {getName=function(){return "Farmhand";},getID=function(){return "background.farmhand";}};},
        getDaysWithCompany=function(){return this.days;},getLevel=function(){return 1;},getSkills=function(){return this.Skills;},
        getItems=function(){return this.Items;},isAlive=function(){return this.Alive;},onDeath=::player.onDeath,getObituaryInfo=::player.getObituaryInfo
    }.setdelegate(getroottable());
    local inherited={getBackground=bro.getBackground,isAlive=bro.isAlive}.setdelegate(getroottable());
    delete bro.getBackground;delete bro.isAlive;bro.setdelegate(inherited);
    skills.setdelegate(getroottable());items.setdelegate(getroottable());skills.setActor(bro);items.setActor(bro);
    skills.m.Skills.push({isGarbage=function(){return false;},isType=function(type){return false;},getType=function(){return 0;},
        onDismiss=function(){::Effects.skills++;if(::SkillCallback!=null)::SkillCallback();},onDeath=function(type){}});
    items.m.Items[0].push({isEquipped=function(){return false;}});
    items.removeFromBag=function(item){::Effects.transfers++;if(::ItemCallback!=null)::ItemCallback();this.m.Items[0].remove(0);};
    return bro;
}
function setup() {
    ::Effects={skills=0,transfers=0,removes=0,payments=0,money=100,stash=0,query=0,topbar=0,deaths=0,obituaries=0};
    ::SkillCallback=null;::ItemCallback=null;::RemoveCallback=null;::ThrowQuery=false;::ThrowTopbar=false;
    ::Tactical.Active=false;::Tactical.Alias=null;D.Loading=false;D.CampaignEpoch++;D.FormerBrothers.Context=null;
    ::World.Flags=flags();
    local manager=clone ::statistics_manager;manager.m={Flags=flags(),Fallen=[],News=[],DCDArchive=D.MemorialArchive.newData(),DCDFormerArchive=D.FormerArchive.newData()};
    manager.setdelegate(getroottable());::World.Statistics=manager;
    ::World.State={m={CharacterScreen=null},CombatStart=0,getCombatStartTime=function(){return this.CombatStart;},
        updateTopbarAssets=function(){::Effects.topbar++;if(::ThrowTopbar)throw "native topbar error";}};
    local stash={add=function(item){::Effects.stash++;return item;}};
    ::World.Assets={getStash=function(){return stash;},addMoney=function(amount){::Effects.payments++;::Effects.money+=amount;},
        getOrigin=function(){return {getID=function(){return "scenario.normal";}};}};
    local a=brother(10,100),b=brother(11,101);::roster.Brothers=[a,b];D.Characters.ensureRoster();
    local screen=clone ::character_screen;screen.m={Visible=true,JSHandle={},JSDataSourceHandle={asyncCall=function(name,data){}},InventoryMode=1};
    screen.queryData=function(){::Effects.query++;check(D.FormerArchive.count(D.FormerBrothers.current())==1,"record published before native UI conversion");if(::ThrowQuery)throw "native query error";return {};};
    screen.setdelegate(getroottable());
    ::World.State.m.CharacterScreen=screen;
    return {Actor=a,Other=b,Screen=screen,Request={entityId=10,dossierUID=100,epoch=D.CampaignEpoch,reason="A short trial ended.",compensationSelected=false}};
}
local A=D.FormerArchive,F=D.FormerBrothers,fixture=setup(),prepared=F.prepare(fixture.Screen,fixture.Request);
check(prepared.Success && F.Context==null && ::Effects.skills==0,"preparation has no native effects or pending global context");
// Native handles can return a weakref local. Squirrel dereferences that
// reference when reading the captured operation's table slot.
local nativeRosterGetter=::World.getPlayerRoster;
::World.getPlayerRoster=function(){return ::WeakTableRef(::roster);};
check(F.prepare(fixture.Screen,fixture.Request).Success,"fresh native WeakTableRef wrappers admit the same roster owner");
::World.getPlayerRoster=function(){return ::roster.weakref();};
check(F.membership(prepared.Operation)==true,"weakref getter compares the same underlying roster owner");
::World.getPlayerRoster=nativeRosterGetter;
// The real engine allocates fresh native INSTANCE facades, not tables.
local nativeReadOwner={},nativeWriteOwner={};
class NativeFormerRoster {
    __getTable=null;__setTable=null;
    constructor(read,write){this.__getTable=read;this.__setTable=write;}
    function getAll(){return ::roster.Brothers;}
    function getSize(){return ::roster.Brothers.len();}
    function remove(actor){return ::roster.remove(actor);}
}
local nativeFacade=function() {
    return NativeFormerRoster(nativeReadOwner,nativeWriteOwner);
};
::World.getPlayerRoster=function(){return nativeFacade();};
local proxyPrepared=F.prepare(fixture.Screen,fixture.Request);
check(proxyPrepared.Success && F.membership(proxyPrepared.Operation)==true,
    "fresh native facades admit the same paired read/write owner");
local originalReadOwner=nativeReadOwner,originalWriteOwner=nativeWriteOwner;
nativeReadOwner={};
check(F.membership(proxyPrepared.Operation)==null,"changed native read owner refuses even with the same actors and write owner");
nativeReadOwner=originalReadOwner;nativeWriteOwner={};
check(F.membership(proxyPrepared.Operation)==null,"changed native write owner refuses even with the same actors and read owner");
nativeWriteOwner=originalWriteOwner;
local facadeGetter=::World.getPlayerRoster;
::World.getPlayerRoster=function(){return nativeFacade();};
check(F.membership(proxyPrepared.Operation)==null,"rebound getter refuses even with unchanged shared class bindings");
::World.getPlayerRoster=facadeGetter;
::World.getPlayerRoster=function(){return {__getTable=nativeReadOwner};};
check(!F.prepare(fixture.Screen,fixture.Request).Success,"an incomplete native owner pair cannot bypass roster admission");
::World.getPlayerRoster=nativeRosterGetter;
local savedLogWarning=::logWarning,guardLogs=[];
::logWarning=function(text){guardLogs.push(text);};
D.TestMode=true;
local differentRoster={getAll=function(){return ::roster.Brothers;}};
::World.getPlayerRoster=function(){return ::WeakTableRef(differentRoster);};
check(F.membership(prepared.Operation)==null && guardLogs.len()==1 && guardLogs[0].find("predicate=roster_owner")!=null,
    "different underlying roster still refuses with the precise Test diagnostic");
D.TestMode=false;guardLogs.clear();F.membership(prepared.Operation);
check(guardLogs.len()==0,"normal-play refusal does not emit Test owner diagnostics");
::World.getPlayerRoster=nativeRosterGetter;::logWarning=savedLogWarning;
local raw={Schema=1,Records={},Links=[]},snapshot=prepared.Operation.Snapshot;
check(A.add(raw,snapshot) && !A.add(raw,snapshot) && A.count(raw)==1 && A.contains(raw,100) && A.maxUID(raw)==100,"plain fixture identity/add/get/count/max UID");
snapshot.History[0].Data.changed <- true;
check(!("changed" in A.get(raw,100).History[0].Data),"archive copy detached from staged snapshot");
local stored=A.get(raw,100),normalized=A.validateSnapshot(stored);
check(same(stored,normalized),"former normalization is idempotent");
check(!("Death" in stored) && !("MemorialUID" in stored) && !("Former" in stored) && !("FormerEpoch" in stored)
    && stored.FormerUID==stored.OriginalDossierUID && stored.FormerUID==stored.UID,"saved former shape contains identity without view/lifecycle fabrication");
check(stored.Departure.Kind=="dismissed" && stored.Departure.Day==20 && stored.Departure.Reason=="A short trial ended." && !stored.Departure.CompensationSelected,"departure records exact admitted metadata");
check(A.reason(null)==null && A.reason("")==null && A.reason("  ")==null && A.reason("\xc2\xa0\xe3\x80\x80")==null,"blank Unicode reasons are absent");
local exact="";for(local i=0;i<120;i++)exact+="a";
check(A.reason(exact)==exact && A.reason("Held a steady course.")=="Held a steady course.","reason accepts boundary and plain paragraph");
foreach(invalid in [exact+"a","line\nline","tab\ttext","\x00","\x7f","\xc0\xaf","\xed\xa0\x80","\xf4\x90\x80\x80","\xe2\x80\xa8","\xe2\x82",123,true,{}])
    rejects(function(){A.reason(invalid);},"malformed/oversized/control reasons rejected");
foreach(change in [
    function(s){s.UID=100.0;},function(s){s.FormerUID=101;},function(s){s.OriginalDossierUID=101;},
    function(s){s.Departure.Day=0;},function(s){s.Departure.Day=0.5;},function(s){s.Departure.Kind="retired";},
    function(s){s.Departure.CompensationSelected=1;},function(s){s.Departure.Reason="  ";},function(s){s.Departure.extra <- true;},
    function(s){s.Death <- {Day=20};},function(s){s.Former <- true;},function(s){s.FormerEpoch <- 1;},function(s){s.MemorialUID <- 100;},
    function(s){delete s.Name;},function(s){delete s.Title;},function(s){delete s.DaysWithCompany;},function(s){delete s.CurrentPermanentInjuries;},
    function(s){s.NotableKill={};},function(s){s.CurrentPermanentInjuries=[{}];},function(s){s.Counters.battles=1.5;},
    function(s){s.FormerProjection=2;},function(s){s.History[0].Type="death";},function(s){s.Counts.death <- 1;},
    function(s){s.MilestoneDetails["blooded"] <- {};},function(s){s.Survivals="one";}
]) {local bad=D.Store.copy(stored);change(bad);rejects(function(){A.validateSnapshot(bad);},"invalid former identity/lifecycle/UI shape rejected");}
local old=D.Store.copy(stored);delete old.FormerProjection;old.ExtraConsumerField <- {value="preserved"};old.AuthoredKeys <- {example=true};old.History[0].Source <- "consumer";
local restored=A.restore({Schema=1,Records={"100":old},Links=[]});
check(A.get(restored,100).ExtraConsumerField.value=="preserved" && !("AuthoredKeys" in A.get(restored,100)) && !("Source" in A.get(restored,100).History[0]),"restore preserves unknown plain extras and strips live identities");
rejects(function(){A.restore({Schema=1,Records={"0100":stored},Links=[]});},"noncanonical archive key rejected");
rejects(function(){A.restore({Schema=1,Records={"100":stored},Links=[null]});},"former cannot own obituary links");

foreach(paid in [false,true]) {
    fixture=setup();fixture.Request.compensationSelected=paid;
    local data=D.Characters.get(fixture.Actor);D.Records.mutateNote(data,"add",null,"A captain's memory.",0,20);
    local before=D.Store.copy(data),result=fixture.Screen.onDCDDismissCharacter(fixture.Request),archive=F.current(),s=A.get(archive,100);
    check(result.Success && result.Committed && A.count(archive)==1 && !D.Characters.active(fixture.Actor),"actual native paid/unpaid dismissal publishes once after removal");
    check(::Effects.skills==1 && ::Effects.transfers==1 && ::Effects.removes==1 && ::Effects.stash==1 && ::Effects.query==1 && ::Effects.topbar==1,"native effects delegated once");
    check(::Effects.payments==(paid?1:0) && ::Effects.money==(paid?80:100) && s.Departure.CompensationSelected==paid,"compensation selected remains native option, not inferred balance claim");
    check(::World.Statistics.getFlags().getAsInt("BrosDismissed")==1 && ::World.Statistics.getFallen().len()==0 && D.MemorialArchive.maxUID(D.Memorials.current())==0,"former does not manufacture Fallen or death archive");
    check(D.Records.notes(s)[0].Text=="A captain's memory." && s.Counters.battles==3 && s.Counters.kills==2 && D.Store.count(s,"death")==0,"canonical owned notes and native totals preserved");
    check(D.Store.count(fixture.Actor.m.DCDData,"dismissed")==0 && same(before,fixture.Actor.m.DCDData),"staged ending does not mutate actor's canonical history");
    check(F.Context==null && !fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && ::Effects.removes==1,"context cleared and duplicate request cannot repeat native effects");
    local view=F.view(100,D.CampaignEpoch);check(view.Former && view.Kind=="former" && view.FormerUID==100 && view.FormerEpoch==D.CampaignEpoch && !("Death" in view),"frozen former view identity and honest lifecycle");
    view.Departure.Reason="browser change";check(A.get(archive,100).Departure.Reason=="A short trial ended.","former view detached");
    check(F.view(100,D.CampaignEpoch-1)==null && F.view(101,D.CampaignEpoch)==null,"stale/missing former views fail closed");
}
fixture=setup();local weakStateOwner=::World.State,weakAssetOwner=::World.Assets;
::World.State=::WeakTableRef(weakStateOwner);::World.Assets=::WeakTableRef(weakAssetOwner);
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && A.count(F.current())==1 && ::Effects.topbar==1,
    "installed native world State and Assets weak references retain verified dismissal semantics");
foreach(change in [
    function(f){f.Request.epoch--;},function(f){f.Request.dossierUID=101;},function(f){f.Request.entityId=11;},
    function(f){f.Request.compensationSelected=1;},function(f){f.Request.reason="bad\nreason";},
    function(f){f.Screen.m.Visible=false;},function(f){f.Screen.m.JSHandle=null;},function(f){f.Screen.m.JSDataSourceHandle=null;},
    function(f){::Tactical.Active=true;},function(f){D.Loading=true;},function(f){::World.State=null;},
    function(f){::World.State.m.CharacterScreen={};},function(f){::World.State.CombatStart=1;},
    function(f){f.Screen.m.InventoryMode=::Const.CharacterScreen.InventoryMode.BattlePreparation;},
    function(f){::roster.Brothers=[f.Actor];},function(f){f.Actor.getFlags().set("IsPlayerCharacter",true);},
    function(f){::Tactical.Alias=f.Other;},function(f){f.Actor.Alive=false;},function(f){f.Actor.Items.setActor(f.Other);}
]) {fixture=setup();change(fixture);local result=fixture.Screen.onDCDDismissCharacter(fixture.Request);
    check(!result.Success && ::Effects.skills==0 && ::Effects.removes==0 && F.Context==null,"invalid admission has no native effects");}
foreach(key in ["entityId","dossierUID","epoch"])foreach(value in [null,true,"10",{},[],0.5,-1,1.0e+39,2147483648.0]) {
    fixture=setup();fixture.Request[key]=value;
    local result=fixture.Screen.onDCDDismissCharacter(fixture.Request);
    check(!result.Success && ::Effects.skills==0 && ::Effects.removes==0 && F.Context==null,"malformed identity option never reaches native effects");
}
fixture=setup();fixture.Other.getFlags().set("DCD.UID",100);fixture.Other.m.DCDData.UID=100;
local duplicateResult=fixture.Screen.onDCDDismissCharacter(fixture.Request);
check(!duplicateResult.Success && duplicateResult.Reason=="stale_context" && ::Effects.skills==0 && ::Effects.removes==0 && A.count(F.current())==0,
    "distinct native runtime IDs cannot admit a duplicate persistent living UID");
foreach(value in [true,"101",101.0,-1]) {
    fixture=setup();fixture.Other.getFlags().set("DCD.UID",value);
    check(!fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && ::Effects.skills==0 && ::Effects.removes==0,
        "other roster identity is checked with its typed native flag before dismissal");
}
fixture=setup();fixture.Other.getFlags().remove("DCD.UID");fixture.Other.m.DCDData=null;
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && A.count(F.current())==1 && !fixture.Other.getFlags().has("DCD.UID"),
    "healthy untracked other actor is neither rejected nor assigned a UID by immutable admission");
foreach(phase in ["skill","transfer","remove"]) {
    fixture=setup();local explode=function(...){throw "native before witness";};
    if(phase=="skill")::SkillCallback=explode;else if(phase=="transfer")::ItemCallback=explode;else ::RemoveCallback=explode;
    local error=null;try{fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){error=e;}
    check(error=="native before witness" && A.count(F.current())==0 && F.Context==null,"pre-witness native exception never guesses departure");
}
foreach(phase in ["query","topbar"]) {
    fixture=setup();::ThrowQuery=phase=="query";::ThrowTopbar=phase=="topbar";
    local error=null;try{fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){error=e;}
    check(error==(phase=="query"?"native query error":"native topbar error") && A.count(F.current())==1 && F.Context==null,"post-witness exception retains record and original error");
    check(::Effects.removes==1 && ::Effects.skills==1 && ::World.Statistics.getFlags().getAsInt("BrosDismissed")==1,"post-witness failure cannot repeat or undo native effects");
}
fixture=setup();local activeFixture=fixture;
::SkillCallback=function(){local r=activeFixture.Screen.onDCDDismissCharacter(activeFixture.Request);check(!r.Success && r.Reason=="in_progress","recursive admission rejected before native effects");};
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && ::Effects.skills==1,"outer native operation survives rejected nested endpoint");
foreach(phase in ["skill_remove","transfer_remove","skill_death","player_death","obituary","fallen","silent_fallen","silent_fallen_edit","death_archive","epoch","world","handle","wrong_items","duplicate_uid","native_recursive"]) {
    fixture=setup();activeFixture=fixture;
    fixture.Screen.queryData=function(){::Effects.query++;return {};};
    local deathReturn=null;
    if(phase=="silent_fallen_edit")::World.Statistics.addFallen({Name="Other",Time=1,TimeWithCompany=1,Kills=0,Battles=0,KilledBy="Other",Expendable=false});
    local callback=function() {
        if(phase=="skill_remove" || phase=="transfer_remove")::roster.Brothers.remove(0);
        else if(phase=="skill_death")activeFixture.Actor.Skills.onDeath(0);
        else if(phase=="player_death")deathReturn=activeFixture.Actor.onDeath(null,null,null,0);
        else if(phase=="obituary")activeFixture.Actor.getObituaryInfo(null,null,0);
        else if(phase=="fallen" || phase=="silent_fallen") {
            local row={Name="Other",Time=1,TimeWithCompany=1,Kills=0,Battles=0,KilledBy="Other",Expendable=false};
            if(phase=="fallen")::World.Statistics.addFallen(row);else ::World.Statistics.m.Fallen.push(row);
        } else if(phase=="silent_fallen_edit")::World.Statistics.m.Fallen[0].Battles++;
        else if(phase=="death_archive") {
            local dead=D.Characters.capture(activeFixture.Actor,true);dead.MemorialUID <- dead.UID;dead.OriginalDossierUID <- dead.UID;
            dead.Death <- {Day=20,Kind="other",Cause="Conflicting lifecycle"};D.MemorialArchive.add(D.Memorials.current(),dead);
        } else if(phase=="epoch")D.CampaignEpoch++;
        else if(phase=="world")::World.State=null;
        else if(phase=="handle")activeFixture.Screen.m.JSDataSourceHandle={};
        else if(phase=="wrong_items")activeFixture.Actor.Items.setActor(activeFixture.Other);
        else if(phase=="duplicate_uid") {activeFixture.Other.getFlags().set("DCD.UID",100);activeFixture.Other.m.DCDData.UID=100;}
        else if(phase=="native_recursive")activeFixture.Screen.onDismissCharacter([10,false]);
    };
    if(phase=="transfer_remove")::ItemCallback=callback;else ::SkillCallback=callback;
    local result=null;try{result=fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){}
    check(A.count(::World.Statistics.m.DCDFormerArchive)==0 && F.Context==null,"conflicting lifecycle/context/early disappearance cannot be archived as dismissal");
    if(phase=="player_death")check(deathReturn=="native_death" && ::Effects.deaths==1,"scoped player guard preserves native death callback result");
}
fixture=setup();activeFixture=fixture;
::SkillCallback=function(){local original=activeFixture.Screen.queryData;activeFixture.Screen.queryData=function(){return {};};activeFixture.Screen.loadData();activeFixture.Screen.queryData=original;};
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && ::Effects.removes==1,"nested early loadData cannot commit but native later checkpoint can");
fixture=setup();activeFixture=fixture;
::RemoveCallback=function(bro){::roster.Brothers.remove(0);throw "removed then engine error";};
local error=null;try{fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){error=e;}
check(error=="removed then engine error" && A.count(F.current())==0 && F.Context==null,"absence on catch before checkpoint does not fabricate a record");
fixture=setup();local nativeData=[10,false];fixture.Screen.queryData=function(){return {};};fixture.Screen.onDismissCharacter(nativeData);
check(A.count(F.current())==0 && ::Effects.removes==1,"unowned native dismissal never borrows a pending reason or archive scope");
fixture=setup();fixture.Screen.queryData=function(){return {};};
local ownedLoad=fixture.Screen.loadData;
fixture.Screen.loadData=function(){local result=ownedLoad.call(this);return result;};
local result=fixture.Screen.onDCDDismissCharacter(fixture.Request);
check(!result.Success && result.Reason=="unsupported_completion" && A.count(F.current())==0 && ::Effects.removes==1,"unknown intervening load caller fails closed despite matching native ancestor");
fixture=setup();fixture.Request.reason="   ";
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && !("Reason" in A.get(F.current(),100).Departure),"blank admitted reason has no saved placeholder");
fixture=setup();prepared=F.prepare(fixture.Screen,fixture.Request);local op=prepared.Operation;
local nativeFrame={func="onDismissCharacter",src="scripts/ui/screens/character/character_screen.cnut",locals={bro=op.Actor,_data=op.NativeData}};
nativeFrame.locals["this"] <- op.Screen;
check(F.nativeFrame(nativeFrame,op),"native source and exact local frame identity supported without a line number");
foreach(change in [function(f){f.func="loadData";},function(f){f.src="other/scripts/ui/screens/character/character_screen_clone.nut";},
    function(f){f.locals.bro=fixture.Other;},function(f){f.locals._data=clone op.NativeData;},function(f){f.locals["this"]=clone op.Screen;},
    function(f){delete f.locals.bro;},function(f){f.locals={};}]) {
    local frame={func=nativeFrame.func,src=nativeFrame.src,locals=clone nativeFrame.locals};change(frame);
    check(!F.nativeFrame(frame,op),"wrong source/caller/local identity fails closed");
}
F.Context=op;op.NativeEntered=true;op.NativeAdmission=false;op.Armed=true;op.SkillsReturned=true;::roster.Brothers.remove(0);
local wrongFrame={func="callback",src=nativeFrame.src,locals=nativeFrame.locals};F.witness(op.Screen,wrongFrame);F.witness(op.Screen,nativeFrame);F.Context=null;
check(A.count(op.Archive)==0 && op.Ambiguous,"ambiguous witnessed disappearance cannot be reclassified at a later entry");
fixture=setup();local originalAdd=A.add;A.add=function(archive,snapshot){throw "archive insertion error";};
error=null;try{fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){error=e;}A.add=originalAdd;
check(error=="archive insertion error" && ::Effects.removes==1 && ::Effects.skills==1 && F.Context==null && A.count(F.current())==0,"archive insertion failure reports original error after native removal without retry");

// Same helpers with the production compact page owner and native/MSU flag stream.
::logError <- function(text){throw text;};
dofile(root+"/tests/msu-codec-bootstrap.nut");
foreach(file in ["integration/archive_codec","integration/compact_codec","core/archive_pages"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local P=D.ArchivePages,pages=A.newData();check(P.isPaged(pages) && A.count(pages)==0,"new production former owner uses pages");
foreach(field in [
    function(){local text="";for(local i=0;i<17000;i++)text+="x";return text;},
    function(){local value="bottom";for(local i=0;i<31;i++)value=[value];return value;},
    function(){return 1.0e+39;}
]) {
    fixture=setup();D.Characters.get(fixture.Actor).ConsumerExtra <- field();
    local result=fixture.Screen.onDCDDismissCharacter(fixture.Request);
    check(!result.Success && result.Reason=="invalid_request" && ::Effects.skills==0 && ::Effects.removes==0 && A.count(F.current())==0,
        "unencodable detached record is rejected before native dismissal or compensation");
}
for(local i=1;i<=35;i++) {
    local record=D.Store.copy(stored);record.UID=i;record.FormerUID=i;record.OriginalDossierUID=i;record.Departure.Reason="Departure "+i;
    check(A.add(pages,record),"each former identity enters production page owner");
}
check(A.count(pages)==35 && A.maxUID(pages)==35 && pages.PageState.Pages.len()>0 && pages.Records.len()<35,"sealed pages and bounded tail preserve complete identity set");
local packed=P.pack(pages),holder=flags();::CodecTestSerialization.flagSerialize("FormerArchive",packed,holder);
local output=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);holder.onSerialize(output);::MSU.System.Serialization.clearFlags();
local loadedFlags=flags();loadedFlags.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,output.getData()));
local loaded=A.restore(::CodecTestSerialization.flagDeserialize("FormerArchive",null,null,loadedFlags));::MSU.System.Serialization.clearFlags();
check(A.count(loaded)==35 && A.maxUID(loaded)==35 && loaded.Links.len()==0,"native/MSU compact page roundtrip preserves former count/max identity without obituary links");
foreach(uid in [1,17,32,33,35])check(same(A.get(loaded,uid),A.get(pages,uid)),"selected sealed and tail former records preserve exact typed data");
local rows=P.summaries(loaded,0,50);check(rows.len()==35 && rows[0].UID==35 && rows[0].Reason=="Departure 35" && rows[0].HistoryCount==stored.History.len(),"summary directory matches complete former record");
rejects(function(){A.restore({Schema=1,Records={"100":stored},Links=[]});},"plain older wire archive is rejected");
rejects(function(){A.restore({Schema=1,Records={"100":stored},Links=[null]});},"paged former restore rejects native obituary links");
rejects(function(){A.count(P.newData("memorial",[]));},"former helpers reject another archive's page owner");
local malformedOwner={Schema=1,Records={},Links=[],PageState={OwnerVersion=99,Kind="former"}};
rejects(function(){A.count(malformedOwner);},"unrecognized live page owner cannot be mistaken for an empty raw archive");
fixture=setup();check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && P.isPaged(F.current()) && A.count(F.current())==1,"actual native dismissal publishes into production paged owner");
local full=F.view(100,D.CampaignEpoch);check(full.Former && full.Departure.Kind=="dismissed" && full.Counters.battles==3,"selected former view decodes production page data truthfully");
local poisoned=D.Store.copy(packed);local rawDirectory=D.CompactCodec.unpack(poisoned.Directory);rawDirectory.Order[0]=999;
poisoned.Directory=D.CompactCodec.pack(rawDirectory);
rejects(function(){A.restore(poisoned);},"corrupt former directory cannot fabricate or silently discard identities");
// Real Modern Hooks setters after DCD registration must retain their current
// chain, while the DCD admission permits exactly one unchanged native call.
local dcdNativeChain=::character_screen.onDismissCharacter;
::LateCalls <- [];
local installLate=function(mode,label) {
    local late=::Hooks.__Q.Q(D.MH,"scripts/ui/screens/character/character_screen",::character_screen);
    late.onDismissCharacter = @(__original) function(data) {
        ::LateCalls.push("before_"+label);
        if(mode=="omit")return "omitted";
        if(mode=="throw_before")throw "later hook before";
        if(mode=="clone")return __original(clone data);
        if(mode=="mutate_id")data[0]=11;
        if(mode=="mutate_compensation")data[1]=!data[1];
        if(mode=="epoch")::DynamicCharacterDossier.CampaignEpoch++;
        if(mode=="duplicate_uid")foreach(other in ::World.getPlayerRoster().getAll())if(other.getID()==11) {
            other.getFlags().set("DCD.UID",100);other.m.DCDData.UID=100;
        }
        if(mode=="direct_native")return unwrappedNativeDismiss.call(this,data);
        local result=__original(data);
        ::LateCalls.push("after_"+label);
        if(mode=="throw_after")throw "later hook after";
        if(mode=="double")__original(data);
        return result;
    };
};
::LateCalls=[];installLate("delegate","inner");installLate("delegate","outer");fixture=setup();
fixture.Request.compensationSelected=true;
check(fixture.Screen.onDCDDismissCharacter(fixture.Request).Success && A.count(F.current())==1 && ::Effects.skills==1 && ::Effects.payments==1,
    "later nested native wrappers delegate exactly one real compensated dismissal");
check(same(::LateCalls,["before_outer","before_inner","after_inner","after_outer"]),
    "native wrapper order installed after DCD remains intact");
::character_screen.onDismissCharacter=dcdNativeChain;
foreach(mode in ["omit","throw_before","clone","mutate_id","mutate_compensation","epoch","duplicate_uid","direct_native","throw_after","double"]) {
    ::LateCalls=[];installLate(mode,"later");fixture=setup();
    local result=null,error=null;try{result=fixture.Screen.onDCDDismissCharacter(fixture.Request);}catch(e){error=e;}
    local after=mode=="throw_after" || mode=="double";
    check(::LateCalls.len()>0 && F.Context==null && A.count(F.current())==(after?1:0) && ::Effects.removes==(after?1:0)
        && ::Effects.skills==(after?1:0) && ::Effects.payments==0,
        "later hook omission/reentry/mutation/failure cannot bypass native admission or replay effects");
    if(mode=="omit")check(result!=null && !result.Success && result.Reason=="unsupported_completion" && error==null,
        "later no-op reports unverified completion without inventing a departure");
    else if(mode=="throw_before" || mode=="throw_after")check(error==(mode=="throw_before"?"later hook before":"later hook after"),
        "later hook error propagates unchanged while completed archive remains durable");
    else check(error!=null,"cloned/changed/bypassed/double native entry fails explicitly");
    ::character_screen.onDismissCharacter=dcdNativeChain;
}
fixture=setup();::World.getPlayerRoster=function(){return ::WeakTableRef(::roster);};
local weakCompleted=fixture.Screen.onDCDDismissCharacter(fixture.Request);
check(weakCompleted.Success && weakCompleted.Committed && ::Effects.removes==1 && ::Effects.skills==1 && ::Effects.transfers==1
    && A.count(F.current())==1,"fresh roster wrappers preserve one actual native dismissal and witnessed archive publication");
::World.getPlayerRoster=nativeRosterGetter;
fixture=setup();::World.getPlayerRoster=function(){return nativeFacade();};
local proxyCompleted=fixture.Screen.onDCDDismissCharacter(fixture.Request);
check(proxyCompleted.Success && proxyCompleted.Committed && ::Effects.removes==1 && ::Effects.skills==1 && ::Effects.transfers==1
    && A.count(F.current())==1,"fresh paired native facades preserve one dismissal and one witnessed archive publication");
::World.getPlayerRoster=nativeRosterGetter;
if(compiled)print("PASS compiled dismissal metadata "+checks+" checks\n");
else print("PASS former brothers "+checks+" checks\n");
