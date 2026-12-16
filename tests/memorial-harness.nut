// Real native statistics serialization/addFallen/getObituaryInfo, actual MSU
// serde and our wrapper factories. No combat engine emulation.
local root=vargv[0],hooks={},checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(s){};::logWarning <- function(s){};::logError <- function(s){throw s;};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {Serialization={Version=100},SkillType={None=0,Injury=1,PermanentInjury=2,StatusEffect=4},FatalityType={None=0,Unconscious=1,Suicide=2,Decapitated=3,Devoured=4}};
::Const.MoraleCheckType <- {Default=0};
::Const.FatalityType.Kraken <- 5;
::inherit <- function(path,value){return value;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/player.nut");
function flags(){local f=clone ::tag_collection;f.m={};return f;}
::new <- function(path){return flags();};
dofile(root+"/tests/msu-codec-bootstrap.nut");

::DynamicCharacterDossier <- {Loading=false,TestMode=false,CampaignEpoch=0,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,fn){
    local q={getObituaryInfo=null,create=null,addFallen=null,onSerialize=null,onDeserialize=null,gatherBrothers=null,convertFallenToUIData=null,onClose=null,hide=null,onScreenHidden=null,onScreenDisconnected=null,convertEntityToUIData=null,setScreen=null,general_onUpdateNameAndTitle=null,initMap=null,onActorKilled=null,add=null,
        topbar_options_module_onObituaryButtonClicked=null,toggleMenuScreen=null};hooks[path] <- q;fn(q);
}}};
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
local rosterRead={},rosterWrite={};
class NativeMemorialRoster {
    Backing=null;__getTable=null;__setTable=null;
    constructor(backing,read,write){this.Backing=backing;this.__getTable=read;this.__setTable=write;}
    function getAll(){return this.Backing.getAll();}
    function getSize(){return this.Backing.Brothers.len();}
    function remove(actor){return this.Backing.remove(actor);}
}
::World <- {Flags=flags(),State={},Statistics=clone ::statistics_manager,getPlayerRoster=function(){return NativeMemorialRoster(roster,rosterRead,rosterWrite);},getTime=function(){return {Days=17};}};
::World.Statistics.m={Flags=flags(),Fallen=[],News=[]};::World.Statistics.setdelegate(getroottable());
::Tactical <- {State=null};
::Const.Tactical <- {CombatResult={PlayerRetreated=3,PlayerDestroyed=4}};
::Tactical.Entities <- {Result=4,getCombatResult=function(){return this.Result;}};
foreach(file in ["core/store","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/personal_records","core/presentation","core/observations","core/memorial_archive","integration/characters","integration/archive_codec","integration/compact_codec","integration/personalization","core/archive_pages","core/former_archive","integration/archive_storage","integration/memorials"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
::DynamicCharacterDossier.FormerBrothers <- {current=function(){local D=::DynamicCharacterDossier,stats=::World.Statistics;if(!("DCDFormerArchive" in stats.m))stats.m.DCDFormerArchive <- D.FormerArchive.newData();return stats.m.DCDFormerArchive;}};
local D=::DynamicCharacterDossier,A=D.MemorialArchive,S=::World.Statistics;D.Extensions.freeze();
local stats=hooks["scripts/statistics/statistics_manager"];
S.addFallen=stats.addFallen(S.addFallen);S.onSerialize=stats.onSerialize(S.onSerialize);S.onDeserialize=stats.onDeserialize(S.onDeserialize);
local obituary=hooks["scripts/entity/tactical/player"].getObituaryInfo(::player.getObituaryInfo);
function brother(id) {
    local f=flags();return {m={DCDData=null,LifetimeStats={Battles=24,Kills=67,MostPowerfulVanquishedXP=0}},id=id,name="Hermann",injuries=[],
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.m.LifetimeStats;},
        getName=function(){return this.name;},getNameOnly=function(){return this.name;},getTitle=function(){return "the Ashen";},getLevel=function(){return 6;},
        getDaysWithCompany=function(){return 12;},getBackground=function(){return {getName=function(){return "Farmhand";},getID=function(){return "background.farmhand";}};},
        getSkills=function(){local owner=this;return {getAllSkillsOfType=function(type){return owner.injuries.filter(function(i,skill){return (skill.getType() & type)!=0;});}};}
    }.setdelegate(getroottable());
}
local one=brother(10),two=brother(11);roster.Brothers=[one,two];D.Characters.ensureRoster();
local d=D.Characters.get(one),uid=d.UID,other=D.Characters.get(two).UID;
D.Store.record(d,"narrative_event",{event="red_oath",choice="swear",text="Bound himself to the Red Hand."},15);
for(local i=0;i<D.Store.HistoryLimit+12;i++) D.Store.record(d,"test_note",{text="Memory "+i},16);
check(d.History.len()==D.Store.HistoryLimit,"bounded living history");
::Tactical.State={isScenarioMode=function(){return false;}};
local attack={isType=function(type){return false;}};
check(!("DCDSnapshot" in obituary.call(one,attack,one,::Const.FatalityType.Unconscious)),"unconscious survivor cannot create memorial");
::Tactical.State.isScenarioMode=function(){return true;};
check(!("DCDSnapshot" in obituary.call(one,attack,one,::Const.FatalityType.Decapitated)),"scenario deaths never write campaign archive");
::Tactical.State.isScenarioMode=function(){return false;};
one.injuries=[{getID=function(){return "injury.eye";},getType=function(){return 3;},getNameOnly=function(){return "Missing Eye";}},
    {getID=function(){return "injury.arm";},getType=function(){return 1;},getNameOnly=function(){return "Broken Arm";}}];
local row=obituary.call(one,attack,one,::Const.FatalityType.Decapitated);
check(A.newData().Records.len()==0 && D.Memorials.current().Records.len()==0,"obituary query alone does not archive");
check(row.DCDSnapshot.Counters.battles==25 && row.DCDSnapshot.Counters.kills==67,"final fatal-battle participation and kills");
check(!D.Milestones.has(row.DCDSnapshot,"veteran"),"fatal 25th battle cannot award survived Veteran");
S.addFallen(row);
check(!("DCDSnapshot" in row) && A.contains(D.Memorials.current(),uid),"native obituary contains no actor/transient snapshot");
check(A.rowUID(D.Memorials.current(),0,row)==uid,"exact row linked independently of name");
local memorial=A.get(D.Memorials.current(),uid);
check(memorial.History.len()==D.Store.HistoryLimit && D.Store.count(memorial,"death")==1 && !D.Store.has(memorial,"red_oath","swear") && D.Store.has(d,"red_oath","swear"),"memorial keeps readable history and removes gameplay-only facts without editing living data");
check(memorial.Level==6 && memorial.Title=="the Ashen" && memorial.Death.Day==17,"final identity/level/day");
check(memorial.FinalInjuries.len()==2 && memorial.CurrentPermanentInjuries.len()==1 && memorial.FinalInjuries[0].Permanent,"final temporary/permanent injuries remain structured");
local view=D.Memorials.view(uid,D.MemorialEpoch);
check(view.Summary.find("fell on Day 17")!=null && view.Summary.find("25 battles")!=null && view.History.top().Text=="Fell in battle.","memorial summary and death prose derive from final counters");
check(memorial.Milestones.killer==null && D.Milestones.has(memorial,"killer"),"medals with unknown dates retained");
check(!A.add(D.Memorials.current(),memorial) && A.count(D.Memorials.current())==1,"exactly-once archive");
memorial.Counters.kills=999;check(A.get(D.Memorials.current(),uid).Counters.kills==67,"archive detached from API copy");
roster.Brothers.remove(0);one=null;check(A.get(D.Memorials.current(),uid).Name=="Hermann","actor removal does not erase history");
S.addFallen(obituary.call(two,attack,two,::Const.FatalityType.Decapitated));
check(A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==other && A.rowUID(D.Memorials.current(),1,S.m.Fallen[1])==uid,"identical names have independent mappings");
function save(){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);S.onSerialize(out);::MSU.System.Serialization.clearFlags();return out.getData();}
function load(data){S.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,data));}
local saved=save(),oldEpoch=D.MemorialEpoch;
load(saved);
check(D.MemorialEpoch!=oldEpoch && D.Memorials.view(uid,oldEpoch)==null,"load invalidates stale UI requests");
check(S.m.Fallen.len()==2 && A.rowUID(D.Memorials.current(),1,S.m.Fallen[1])==uid,"native statistics save/load preserves exact mapping");
check(A.get(D.Memorials.current(),uid).Counters.kills==67,"archive save/load through actual MSU and native flags");
check(rejects(function(){local bad=D.Store.copy(D.Memorials.current());bad.Links[0].Row="invalid";A.restore(bad);}),"corrupt obituary fingerprint rejected on load");
check(rejects(function(){local bad=D.Store.copy(D.Memorials.current());delete bad.Links[0].Row.Name;A.restore(bad);}),"incomplete obituary fingerprint rejected on load");
check(rejects(function(){local bad=A.newData();local s=A.get(D.Memorials.current(),uid);s.UID=0;s.MemorialUID=0;s.OriginalDossierUID=0;bad.Records["0"] <- s;A.restore(bad);}),"invalid archived identity rejected on load");
S.m.Fallen[1].KilledBy="Changed by another mod";
check(A.rowUID(D.Memorials.current(),1,S.m.Fallen[1])==null,"changed native row fails closed");
load(saved);
local legacy=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);
::statistics_manager.onSerialize.call(S,legacy); // No archive flags: a real old-format stream.
load(legacy.getData());
check(D.Memorials.current().Records.len()==0 && D.Memorials.current().Links.len()==2 && A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==null,"rollback to old save clears ghost archives and leaves old deaths alone");
load(saved);
::World.Flags.set("DCD.NextUID",0);roster.Brothers=[];local newcomer=brother(20);roster.Brothers=[newcomer];
check(D.Characters.uid(newcomer)>A.maxUID(D.Memorials.current()),"UID allocation respects removed brothers");
// Native defeat path creates a row itself and removes unconscious survivors.
local pending=brother(21);roster.Brothers=[pending];D.Characters.get(pending);local leftUID=D.Characters.uid(pending);
::Tactical.getSurvivorRoster <- function(){return {getAll=function(){return [pending];}};};
local gather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){S.addFallen({Name=pending.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Left to die",Expendable=false});roster.Brothers=[];});
gather.call({m={StrategicProperties=null},isScenarioMode=function(){return false;}},false);
local left=A.get(D.Memorials.current(),leftUID);
check(A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==leftUID && left.Counters.battles==S.m.Fallen[0].Battles
    && left.Counters.battles==24 && left.Death.BattleCredited==false,"left-behind capture survives native removal with the exact native no-increment battle total");
local leftView=D.Memorials.view(leftUID,D.MemorialEpoch),leftDetails=D.Personalization.details(leftView,leftView);
check(leftView.History.top().Text=="Was left behind after the company's defeat.","a company defeat cannot be described as a withdrawal");
// Both outcomes retain native row text and reverse prepend order for same-name actors.
local retainedOutcomeArchive=S.m.DCDArchive,retainedOutcomeRows=clone S.m.Fallen,retainedOutcomeRoster=clone roster.Brothers;
S.m.DCDArchive=A.restore(D.Store.copy(retainedOutcomeArchive));
foreach(result in [::Const.Tactical.CombatResult.PlayerDestroyed,::Const.Tactical.CombatResult.PlayerRetreated]) {
    ::Tactical.Entities.Result=result;
    local lost=[brother(71+result*2),brother(72+result*2)];roster.Brothers=clone lost;
    D.Characters.ensureRoster();local lostUIDs=[D.Characters.uid(lost[0]),D.Characters.uid(lost[1])];
    ::Tactical.getSurvivorRoster=function(){return {getAll=function(){return lost;}};};
    local collect=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){
        foreach(actor in lost)S.addFallen({Name=actor.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Left to die",Expendable=false});
        roster.Brothers=[];
    });
    collect.call({m={StrategicProperties=null},isScenarioMode=function(){return false;}},false);
    foreach(i,lostUID in lostUIDs) {
        local index=lost.len()-1-i,snapshot=A.get(D.Memorials.current(),lostUID);
        check(A.rowUID(D.Memorials.current(),index,S.m.Fallen[index])==lostUID && S.m.Fallen[index].KilledBy=="Left to die","same-name left-behind snapshots keep exact reverse native insertion order and native obituary text");
        local expected=result==::Const.Tactical.CombatResult.PlayerRetreated ? "Was left behind after the company withdrew." : "Was left behind after the company's defeat.";
        check(D.Memorials.view(lostUID,D.MemorialEpoch).History.top().Text==expected,"left-behind Chronicle follows the actual native combat outcome");
        check(A.get(A.restore(D.Store.copy(D.Memorials.current())),lostUID).Death.Cause==snapshot.Death.Cause,"the current archive schema retains the specific left-behind cause");
    }
}
S.m.DCDArchive=retainedOutcomeArchive;S.m.Fallen=retainedOutcomeRows;roster.Brothers=retainedOutcomeRoster;
::Tactical.Entities.Result=::Const.Tactical.CombatResult.PlayerDestroyed;
::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [pending];}};};
foreach(family in leftDetails.Families)if(family.ID=="battle_service")check(family.Value==24,"left-behind survived progression keeps every previously credited battle without subtracting an uncredited final battle");
local invalidCredit=D.Store.copy(left);invalidCredit.Death.BattleCredited="false";
check(rejects(function(){A.add(A.newData(),invalidCredit);}),"frozen native battle-credit metadata requires an actual boolean");
// Current compact codec primitives and corruption checks; archive growth is covered by production paged suites.
local primitives={a=null,b=true,c=false,d=-32769,e=65536,f=1.25,g="Unicode: é / : [] < >",h=[]};
local p=D.CompactCodec.unpack(D.CompactCodec.pack(primitives));
check(D.ArchivePages.same(p,primitives),"current codec2 retains primitive types and delimiters");
local malformed=D.CompactCodec.pack(primitives);malformed.Tokens++;
check(rejects(function(){D.CompactCodec.unpack(malformed);}),"current codec2 rejects corrupt metadata");
check(rejects(function(){local bad=A.get(D.Memorials.current(),uid);bad.Actor <- function(){};A.add(A.newData(),bad);}),"game references cannot enter an archive");
// Actual obituary payload/close wrappers: browser never mutates native rows.
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
dofile(root+"/mod/dynamic_character_dossier/integration/memorial_ui.nut");
local bridge=hooks["scripts/ui/screens/world/world_obituary_screen"],closed=0,js=[];
local screen={m={Visible=true,JSHandle={asyncCall=function(method,data){js.push(method);}}},isVisible=function(){return this.m.Visible;}};
local payload=bridge.convertFallenToUIData(function(){return {Fallen=S.getFallen()};}).call(screen);
check(payload.Fallen[0].DCDMemorialUID==leftUID && !("DCDMemorialUID" in S.m.Fallen[0]),"UI bridge attaches copied UID without modifying native rows");
D.Loading=true;local guardedArchive=S.m.DCDArchive,guardedEpoch=D.MemorialEpoch;S.m.DCDArchive=null;
local duringLoad=bridge.convertFallenToUIData(function(){return {Fallen=S.getFallen(),nativeMarker=true};}).call(screen);
check(duringLoad.nativeMarker && !("DCDMemorialUID" in duringLoad.Fallen[0]) && S.m.DCDArchive==null && D.MemorialEpoch==guardedEpoch,
    "obituary projection during load preserves native rows without initializing or reading the archive");
check(bridge.onDCDMemorialRequest.call(screen,{uid=uid,epoch=D.MemorialEpoch})==null,"memorial request during load remains closed");
S.m.DCDArchive=guardedArchive;D.Loading=false;
check(bridge.onDCDMemorialRequest.call(screen,{uid=uid.tofloat(),epoch=D.MemorialEpoch.tofloat()}).UID==uid,"UI numeric bridge accepts exact integral JSON numbers");
check(bridge.onDCDMemorialRequest.call(screen,{uid=uid,epoch=-1})==null && bridge.onDCDMemorialRequest.call(screen,{uid=uid+0.5,epoch=D.MemorialEpoch})==null,"stale and fractional memorial requests rejected");
bridge.onDCDMemorialOpened.call(screen,{kind="fallen",uid=uid,epoch=D.MemorialEpoch,requestId=0,openToken=screen.m.DCDPendingOpen.openToken});
local back=bridge.onClose(function(){closed++;});back.call(screen);
check(closed==0 && js.top()=="closeDCDMemorial" && !screen.m.DCDMemorialOpen,"backend Escape returns to obituary first");back.call(screen);
check(closed==1,"next Close retains native obituary exit");
::MSU.Class.CustomTooltip <- function(fn){return fn;};
D.Mod.Tooltips <- {setTooltips=function(t){this.entries <- t;}};
::Hooks.registerCSS <- function(path){};
dofile(root+"/mod/dynamic_character_dossier/integration/ui.nut");
local tooltip=D.Mod.Tooltips.entries.Milestone;
check(tooltip({memorialUID=uid,memorialEpoch=D.MemorialEpoch,milestoneId="killer"}).len()>=4,"actual MSU tooltip callback resolves archived medal");
check(tooltip({memorialUID=uid,memorialEpoch=-1,milestoneId="killer"}).len()==0,"stale memorial medal tooltip rejected");
local zero=clone view;zero.Name="Dietrich";zero.Counters=D.Store.copy(view.Counters);zero.Counters.battles=0;zero.Counters.kills=0;zero.DaysWithCompany=0;
zero.Milestones={};zero.MilestoneDetails={};zero.NotableKill=null;zero.History=[];
zero.CurrentPermanentInjuries=[];zero.PermanentInjuryIDs={};zero.FinalInjuries=[];
local zeroSummary=D.Presentation.summary(zero);
check(zeroSummary.find("No battles with the company were recorded.")!=null && zeroSummary.find("No kills were credited.")!=null
    && zeroSummary.find("never had the chance")==null && zeroSummary.find("strongest recorded opponent")==null && D.Presentation.signature(zero)=="",
    "zero-career memorial preserves zero battle and kill facts without inventing a missed chance, opponent or deed");
check(D.Presentation.describe({Type="death",Data={cause="Left to die"}})=="Was left behind after the company withdrew.","left-behind death prose");
check(D.Presentation.describe({Type="death",Data={cause="unknown",kind="other"}})=="His life ended.","unknown noncombat death does not invent combat");
check(D.Presentation.describe({Type="death",Data={cause="Beheaded by an Orc Warrior"}})=="Beheaded by an Orc Warrior.","native cause retained without fabricated precision");
// Registry mutation/repeated callback safety, with the real wrapper factory.
local changed=stats.addFallen(function(fallen){this.m.Fallen.push(fallen);});
local extra=D.Store.copy(A.get(D.Memorials.current(),uid));extra.UID=99;extra.OriginalDossierUID=99;extra.MemorialUID=99;
changed.call(S,{Name="Mutated",Time=16,TimeWithCompany=12,Kills=67,Battles=25,KilledBy="Unknown",Expendable=false,DCDSnapshot=extra});
check(A.contains(D.Memorials.current(),99) && A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==null,"unsupported insertion preserves archive but suppresses unsafe row mapping");
local repeated=D.Store.copy(extra);repeated.Counters.kills=900;S.addFallen({Name="Mutated",Time=16,TimeWithCompany=12,Kills=67,Battles=25,KilledBy="Unknown",Expendable=false,DCDSnapshot=repeated});
check(A.get(D.Memorials.current(),99).Counters.kills==67,"duplicate callback cannot overwrite final snapshot");
dofile("C:/path/to/reference/dossier/vanilla/scripts/events/event.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/memorial_events.nut");
local victim=brother(30),sibling=brother(31);roster.Brothers=[sibling,victim];
local victimUID=D.Characters.get(victim).UID,siblingUID=D.Characters.get(sibling).UID;
local event=clone ::event;event.m={ID="event.cultist_origin_sacrifice",ActiveScreen=null};event.buildText=function(t){return t;};
local change=hooks["scripts/events/event"].setScreen(::event.setScreen);
change.call(event,{Options=[],Text="Outcome",start=function(event){S.addFallen({Name=victim.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Sacrificed to Davkul",Expendable=false});roster.Brothers.remove(1);}});
check(A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==victimUID && !A.contains(D.Memorials.current(),siblingUID),"native screen boundary maps only removed UID despite identical names/totals");
check(A.get(D.Memorials.current(),victimUID).Counters.battles==24 && A.get(D.Memorials.current(),victimUID).Death.Cause=="Sacrificed to Davkul","scripted death preserves native totals without a fictitious battle");
check(D.Memorials.view(victimUID,D.MemorialEpoch).History.top().Text=="Sacrificed to Davkul.","native event cause becomes final chronicle entry");
event.m.ID="event.wild_dog_sounds";
change.call(event,{Options=[],Text="Outcome",start=function(event){S.addFallen({Name=sibling.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Went missing",Expendable=false});roster.Brothers=[];}});
check(A.get(D.Memorials.current(),siblingUID).Death.Kind=="missing" && D.Memorials.view(siblingUID,D.MemorialEpoch).Summary.find("went missing")!=null,"native unknown fate does not claim a confirmed death");
local dismissed=brother(32);roster.Brothers=[dismissed];local dismissedUID=D.Characters.get(dismissed).UID;
change.call(event,{Options=[],Text="Outcome",start=function(event){roster.Brothers=[];}});
check(!A.contains(D.Memorials.current(),dismissedUID),"removal without a new obituary row is not memorialized");
// Native callbacks may synchronously replace a campaign and return normally.
// Captured final lives must stay attached to the pre-callback campaign.
(function(){
local retainedRows=clone S.m.Fallen,retainedOwner=D.Memorials.current(),retainedLinks=clone retainedOwner.Links;
foreach(mode in ["epoch","flags","loading"]) {
    local stale=brother(40),priorFlags=::World.Flags;roster.Brothers=[stale];
    local staleUID=D.Characters.get(stale).UID,beforeCount=A.count(D.Memorials.current());
    change.call(event,{Options=[],Text="Outcome",start=function(event){
        S.addFallen({Name=stale.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Went missing",Expendable=false});roster.Brothers=[];
        if(mode=="epoch")D.CampaignEpoch++;
        else if(mode=="flags")::World.Flags=flags();
        else D.Loading=true;
    }});
    check(A.count(D.Memorials.current())==beforeCount && !A.contains(D.Memorials.current(),staleUID),"scripted death cannot cross campaign "+mode);
    ::World.Flags=priorFlags;D.Loading=false;
    local leftBehind=brother(41);roster.Brothers=[leftBehind];
    local leftBehindUID=D.Characters.get(leftBehind).UID;
    ::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [leftBehind];}};};
    local switchedGather=hooks["scripts/states/tactical_state"].gatherBrothers(function(v){
        S.addFallen({Name=leftBehind.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Left to die",Expendable=false});roster.Brothers=[];
        if(mode=="epoch")D.CampaignEpoch++;
        else if(mode=="flags")::World.Flags=flags();
        else D.Loading=true;
    });
    switchedGather.call({m={StrategicProperties=null},isScenarioMode=function(){return false;}},false);
    check(A.count(D.Memorials.current())==beforeCount && !A.contains(D.Memorials.current(),leftBehindUID),"left-behind capture cannot cross campaign "+mode);
    ::World.Flags=priorFlags;D.Loading=false;
}
local obituaryOwner=brother(42);roster.Brothers=[obituaryOwner];D.Characters.get(obituaryOwner);
local changedObituary=hooks["scripts/entity/tactical/player"].getObituaryInfo(function(skill,killer,fatality){
    local native=::player.getObituaryInfo.call(this,skill,killer,fatality);D.CampaignEpoch++;return native;
});
local nativeRow=changedObituary.call(obituaryOwner,attack,obituaryOwner,::Const.FatalityType.Decapitated);
check(nativeRow.Battles==25 && !("DCDSnapshot" in nativeRow),"obituary query preserves native row without a cross-epoch capture");
local priorOwner=D.Memorials.current(),priorCount=A.count(priorOwner),staleSnapshot=D.Store.copy(extra);
staleSnapshot.UID=1000;staleSnapshot.MemorialUID=1000;staleSnapshot.OriginalDossierUID=1000;
local switchedAdd=stats.addFallen(function(row){
    ::statistics_manager.addFallen.call(this,row);D.CampaignEpoch++;this.m.DCDArchive=A.newData(this.m.Fallen.len());
});
nativeRow.DCDSnapshot <- staleSnapshot;switchedAdd.call(S,nativeRow);
check(A.count(priorOwner)==priorCount && A.count(S.m.DCDArchive)==0 && !("DCDSnapshot" in nativeRow),"native insertion preserves its row but cannot publish to either replaced archive owner");
D.Loading=true;S.m.DCDArchive=null;
S.addFallen({Name="Native loading row",Time=16,TimeWithCompany=12,Kills=0,Battles=0,KilledBy="Unknown",Expendable=false});
check(S.m.DCDArchive==null,"native insertion during loading cannot create an owned archive");
D.Loading=false;S.m.Fallen=retainedRows;retainedOwner.Links=retainedLinks;S.m.DCDArchive=retainedOwner;
}).call(getroottable());
local previousFlags=S.m.Flags;S.m.Flags=flags();
for(local i=0;i<65536;i++)S.m.Flags.set("OverflowProbe"+i,i);
check(rejects(function(){S.onSerialize(::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData));}),"native U16 flag count cannot silently wrap on save");
::MSU.System.Serialization.clearFlags();S.m.Flags=previousFlags;
local cleanNativeFlags=previousFlags.m.len();
seterrorhandler(function(e){if(e!="native statistics save error")print("FAIL unexpected exception "+e+"\n");});
local failingStats=stats.onSerialize(function(out){throw "native statistics save error";}),caughtSave=false;
try{failingStats.call(S,::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData));}catch(e){caughtSave=e=="native statistics save error";}
check(caughtSave && S.m.Flags.m.len()==cleanNativeFlags && ::MSU.System.Serialization.EmulatorsToClear.len()==0,
    "failed native statistics save clears actual MSU staged archive flags and preserves the native exception");
// 0.4 memorial projection keeps the visible record, not live eligibility memory.
dofile(root+"/mod/dynamic_character_dossier/integration/fixture_archive.nut");
local rich=D.FixtureArchive.snapshot(800,"maximum"),projected=A.project(rich);
check(rich.Narrative.len()==127 && projected.Narrative.len()==0 && rich.History.len()==projected.History.len(),"projection clears gameplay facts without shortening the chronicle or changing the source");
check(D.Presentation.summary(rich)==D.Presentation.summary(projected),"memorial summary unchanged by projection");
foreach(index,entry in rich.History) {
    local visible=projected.History[index];
    check(entry.Type==visible.Type && entry.Day==visible.Day && D.Presentation.describe(entry)==D.Presentation.describe(visible) && D.Presentation.category(entry)==D.Presentation.category(visible),"visible chronicle entry preserved "+index);
    if("title" in entry.Data)check(entry.Data.title==visible.Data.title,"authored heading retained "+index);
}
local oldMedals=D.Milestones.list(rich),newMedals=D.Milestones.list(projected);
check(oldMedals.len()==newMedals.len() && D.FixtureArchive.equal(oldMedals,newMedals),"all medal tooltip metadata and lower ranks preserved");
check(D.FixtureArchive.equal(projected,A.project(projected)),"projection is idempotent");
local rawPacked=D.CompactCodec.pack(rich),smallPacked=D.CompactCodec.pack(projected),rawBytes=0,smallBytes=0;
foreach(chunk in rawPacked.Chunks)rawBytes+=chunk.len();foreach(chunk in smallPacked.Chunks)smallBytes+=chunk.len();
check(smallBytes<rawBytes && D.FixtureArchive.equal(projected,D.CompactCodec.unpack(smallPacked)),"compaction reduces bytes with exact native MSU round trip");
print("MEMORIAL_PROJECTION raw_bytes="+rawBytes+" projected_bytes="+smallBytes+" retained_rows="+projected.History.len()+"\n");
local authored=D.Store.newData(990,1,1,0,0,false),opts={importance="anchor",source="narrative.expansion",dedupeKey="red_oath"};
D.Store.record(authored,"narrative_event",{event="red_oath",choice="keep",text="Kept the Red Oath."},2,opts);
local authorFlags=flags();::CodecTestSerialization.flagSerialize("Dossier",authored,authorFlags);
local authorOut=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);authorFlags.onSerialize(authorOut);::MSU.System.Serialization.clearFlags();
local authorLoadedFlags=flags();authorLoadedFlags.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,authorOut.getData()),false);
local authorLoaded=D.Store.restore(::CodecTestSerialization.flagDeserialize("Dossier",null,null,authorLoadedFlags),990);
check(D.FixtureArchive.equal(authored,authorLoaded) && D.Store.record(authorLoaded,"narrative_event",{event="red_oath",choice="keep"},3,opts)==null,"author importance/ledger survives actual native flags and MSU save/load");
local rollback=D.Store.newData(990,1,1,0,0,false);
check(D.Store.record(rollback,"narrative_event",{event="red_oath",choice="keep"},2,opts)!=null,"pre-memory restored state permits the first write, with no global dedupe cache");
authorLoaded.MemorialUID <- 990;authorLoaded.OriginalDossierUID <- 990;
authorLoaded.Death <- {Day=10,Cause="Killed in battle",Kind="battle"};authorLoaded.DaysWithCompany <- 9;
D.Store.record(authorLoaded,"death",{cause="Killed in battle"},10);
local compact=A.project(authorLoaded);
check(!("AuthoredKeys" in compact) && !("Source" in compact.History[0]) && compact.History[0].Importance==2 && compact.History[0].Data.text=="Kept the Red Oath.","memorial keeps visible anchor and drops immutable-life dedupe/source bookkeeping");
check(D.FixtureArchive.equal(compact,A.project(compact)) && compact.History.top().Importance==2,"memorial projection idempotent and death remains anchored");
local nativeEpisode=brother(995);roster.Brothers=[nativeEpisode];local nativeData=D.Characters.get(nativeEpisode);nativeEpisode.m.DCDEpisode <- {Rows=[]};
D.Observations.kill(nativeData,67,68,"Sir Roland",1000,false,17,2,true,false,false,nativeEpisode.m.DCDEpisode);nativeEpisode.m.LifetimeStats.Kills=68;
D.Observations.injury(nativeData,"injury.missing_eye","Missing Eye",true,17,nativeEpisode.m.DCDEpisode);
local frozen=D.Memorials.capture(nativeEpisode,"Killed in battle",null,true);
check(nativeEpisode.m.DCDEpisode.Rows.len()==0 && frozen.History.filter(function(i,row){return row.Type=="battle_episode";}).len()==1 && frozen.History.top().Type=="death","native death snapshot flushes final journal before copying, then appends death");
dofile(root+"/mod/dynamic_character_dossier/integration/combat_context.nut");
local fatalUID=nativeData.UID,fatalContext={isScenarioMode=function(){return false;},m={DCDCombatContext={Participants={},ParticipantUIDs={},Encounter="Fatal encounter"}}};
fatalContext.m.DCDCombatContext.Participants[nativeEpisode.id] <- 63;fatalContext.m.DCDCombatContext.ParticipantUIDs[nativeEpisode.id] <- fatalUID;
::Tactical.State=fatalContext;
local fatalBest=D.Memorials.capture(nativeEpisode,"Killed in battle",null,true,25);
check(fatalBest.PersonalRecords.BestBattle.Kills==5 && fatalBest.PersonalRecords.BestBattle.Fatal
    && fatalBest.PersonalRecords.BestBattle.Outcome=="unknown" && fatalBest.PersonalRecords.BestBattle.Encounter=="Fatal encounter",
    "fatal best uses the exact deployed UID baseline and cannot claim a company result that happened after death");
local note=D.Records.mutateNote(nativeData,"add",null,"Final detached note.",0,17),finalNotes=D.Memorials.capture(nativeEpisode,"Killed in battle",null,true,25);
A.add(A.newData(),finalNotes);
check(D.Records.notes(finalNotes)[0].ID==note.NoteID && "DCDOwnedNote" in finalNotes.History.filter(function(i,row){return row.Type=="captain_note";})[0],
    "internal final snapshot preserves detached note ownership alongside its supplement after public capture strips operational fields");
local finalCopy=D.Store.copy(finalNotes);D.Records.mutateNote(nativeData,"edit",note.NoteID,"Later living edit.",note.NotesRevision,18);
check(D.Records.notes(finalCopy)[0].Text=="Final detached note.","later living edits cannot alter a detached final note snapshot");
// Compose the actual production hook order around installed native gatherBrothers,
// including its native onBeforeCombatResult battle increment and left-behind row.
::Const.Combat <- {MiasmaTimeout=0,FireTimeout=0,SmokeTimeout=0};
dofile("C:/path/to/reference/dossier/vanilla/scripts/states/tactical_state.nut");
local innerGather=hooks["scripts/states/tactical_state"].gatherBrothers;
dofile(root+"/mod/dynamic_character_dossier/integration/observers.nut");
::Const.Tactical <- {CombatResult={PlayerRetreated=3,PlayerDestroyed=4}};
::Const.AI <- {Behavior={ID={Retreat=1}}};
::isKindOf <- function(actor,kind){return kind=="player" && "getBackground" in actor;};
roster.getSize <- function(){return this.Brothers.len();};
roster.remove <- function(actor){local at=this.Brothers.find(actor);if(at!=null)this.Brothers.remove(at);};
local leftNative=brother(996),standingNative=brother(997),retreatedNative=brother(998),reserveNative=brother(999);
foreach(actor in [leftNative,standingNative,retreatedNative,reserveNative]) {
    actor.m.Alive <- true;actor.isAlive <- function(){return this.m.Alive;};
    actor.isGuest <- function(){return false;};actor.isPlayerControlled <- function(){return true;};
    actor.onCombatFinished <- function(){};actor.onBeforeCombatResult <- ::player.onBeforeCombatResult;
    actor.getAIAgent <- function(){return {getProperties=function(){return {BehaviorMult={[1]=0.0}};},setUseHeat=function(value){}};};
    actor.die <- function(){this.m.Alive=false;};
    actor.getSkills=function(){local owner=this;return {getAllSkillsOfType=function(type){return owner.injuries;},onDeath=function(fatality){}};};
}
leftNative.m.Alive=false;
roster.Brothers=[leftNative,standingNative,retreatedNative,reserveNative];D.Characters.ensureRoster();
local nativeLeftUID=D.Characters.uid(leftNative),nativeStandingUID=D.Characters.uid(standingNative);
local nativeSurvivors=[leftNative],nativeRetreats=[retreatedNative],nativeCasualties=[];
::Tactical.Entities <- {getAllInstancesAsArray=function(){return [standingNative];},getCombatResult=function(){return ::Const.Tactical.CombatResult.PlayerRetreated;}};
::Tactical.getSurvivorRoster=function(){return {getAll=function(){return nativeSurvivors;}};};
::Tactical.getRetreatRoster <- function(){return {getAll=function(){return nativeRetreats;}};};
::Tactical.getCasualtyRoster <- function(){return {getAll=function(){return nativeCasualties;},remove=function(actor){}};};
local nativeState=clone ::tactical_state;nativeState.m={StrategicProperties=null,Scenario=null,CombatResultRoster=null,DCDCombatContext={Undead=false,Deed=null,Participants={},ParticipantUIDs={},Encounter="Native defeat"}};
nativeState.setdelegate(getroottable());::Tactical.State=::WeakTableRef(nativeState);
foreach(actor in [leftNative,standingNative,retreatedNative]) {
    nativeState.m.DCDCombatContext.Participants[actor.id] <- actor.getLifetimeStats().Kills-5;
    nativeState.m.DCDCombatContext.ParticipantUIDs[actor.id] <- D.Characters.uid(actor);
}
local combinedGather=hooks["scripts/states/tactical_state"].gatherBrothers(innerGather(::tactical_state.gatherBrothers));
combinedGather.call(nativeState,false);
local nativeLeft=A.get(D.Memorials.current(),nativeLeftUID);
check(nativeLeft.Counters.battles==S.m.Fallen[0].Battles && nativeLeft.Counters.battles==24 && !nativeLeft.Death.BattleCredited,
    "composed installed native defeat hooks preserve exact left-behind obituary total and credit marker");
check(nativeLeft.PersonalRecords.BestBattle.Kills==5 && nativeLeft.PersonalRecords.BestBattle.Fatal
    && nativeLeft.PersonalRecords.BestBattle.Outcome=="unknown","composed native removal freezes the fatal personal best before the actor disappears");
check(!D.Characters.active(leftNative) && A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==nativeLeftUID,
    "native removal cannot erase or rematch a left-behind dossier by another actor's identity");
check(D.Characters.get(standingNative).Counters.battles==25 && D.Characters.get(retreatedNative).Counters.battles==25
    && D.Characters.get(standingNative).Counters.company_retreats==1 && D.Characters.get(retreatedNative).Counters.company_retreats==1,
    "installed native battle increment reaches both returning deployed brothers exactly once through the outer observer");
check(D.Records.best(D.Characters.get(standingNative)).Kills==5 && D.Records.best(D.Characters.get(standingNative)).Outcome=="withdrawal"
    && !D.Records.best(D.Characters.get(standingNative)).Fatal,"returning brother's best remains an observed withdrawal after the final company result");
check(D.Characters.get(reserveNative).Counters.battles==24 && D.Characters.get(reserveNative).Counters.observed_battles==0
    && D.Records.best(D.Characters.get(reserveNative))==null,"native reserve remains excluded from deployed credit and personal battle records");
(function(){
foreach(mode in ["statistics","state","roster","getter","archive"]) {
    local originalStats=::World.Statistics,originalState=::World.State,originalRoster=roster,originalRead=rosterRead,originalGetter=::World.getPlayerRoster,originalArchive=D.Memorials.current(),originalRows=clone S.m.Fallen,originalLinks=clone originalArchive.Links;
    local late=brother(940);roster.Brothers=[late];local lateUID=D.Characters.get(late).UID,oldCount=A.count(originalArchive);
    change.call(event,{Options=[],Text="Outcome",start=function(e){
        S.addFallen({Name=late.getName(),Time=16,TimeWithCompany=12,Kills=67,Battles=24,KilledBy="Went missing",Expendable=false});roster.Brothers=[];
        if(mode=="statistics"){local next=clone S;next.m=clone S.m;next.m.DCDArchive=A.newData(S.m.Fallen.len());::World.Statistics=next;}
        else if(mode=="state")::World.State=clone ::World.State;
        else if(mode=="roster"){roster=clone roster;rosterRead={};}
        else if(mode=="getter")::World.getPlayerRoster=function(){return NativeMemorialRoster(roster,rosterRead,rosterWrite);};
        else S.m.DCDArchive=A.newData(S.m.Fallen.len());
    }});
    check(!A.contains(D.Memorials.current(),lateUID) && A.count(originalArchive)==oldCount,"scripted native obituary cannot publish across same-epoch "+mode+" ownership replacement");
    ::World.Statistics=originalStats;::World.State=originalState;roster=originalRoster;rosterRead=originalRead;::World.getPlayerRoster=originalGetter;S.m.DCDArchive=originalArchive;S.m.Fallen=originalRows;originalArchive.Links=originalLinks;
}
}).call(getroottable());
// Saturating custom API facts cannot interrupt installed native kill XP,
// battle completion or obituary insertion. Missing new observations stay honest.
(function(){
seterrorhandler(function(error){});
dofile(root+"/mod/dynamic_character_dossier/api.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/special/stats_collector.nut");
local warnings=[],oldWarning=::logWarning;::logWarning=function(text){warnings.push(text);};
::Const.XP <- {XPForKillerPct=0.5};::Const.Faction <- {Player=1};
::Const.EntityType <- {OrcWarrior=1,OrcWarlord=2,OrcBerserker=3,Unhold=4,UnholdFrost=5,UnholdBog=6,BarbarianUnhold=7,BarbarianUnholdFrost=8,Schrat=9,Lindwurm=10};
::Math.floor <- function(value){return value.tointeger();};::Time <- {getFrame=function(){return 1;},getRound=function(){return 1;}};
local full=brother(950);full.m.LifetimeStats.MostPowerfulVanquished <- "";full.m.LifetimeStats.MostPowerfulVanquishedType <- 0;full.m.LifetimeStats.Battles=0;full.m.LifetimeStats.Kills=0;roster.Brothers=[full];local data=D.Characters.get(full),fullUID=data.UID;
for(local i=data.Counts.len();i<D.Store.FactTypeLimit;i++)::Dossier.record(full,"saturation_"+i,{text="An admitted current fact."});
local XP=0,combat={Kills=0};full.addXP <- function(value){XP+=value;};full.getCombatStats <- function(){return combat;};
full.isAlive <- function(){return true;};full.isGuest <- function(){return false;};full.isPlayerControlled <- function(){return true;};
full.onCombatFinished <- function(){};full.onBeforeCombatResult <- ::player.onBeforeCombatResult;
full.getAIAgent <- function(){return {getProperties=function(){return {BehaviorMult={[1]=0.0}};},setUseHeat=function(value){}};};
full.getSkills <- function(){return {getAllSkillsOfType=function(type){return [];},hasSkill=function(id){return false;}};};
local collector=clone ::stats_collector;collector.m=clone ::stats_collector.m;collector.setdelegate(getroottable());collector.getContainer <- function(){return {getActor=function(){return full;}};};
// The host actor delegate routes the real native collector; native player XP
// and native onBeforeCombatResult bodies execute unchanged.
full.actor <- {onActorKilled=function(target,tile,skill){collector.onTargetKilled(target,skill);}};
::Tactical.Entities.getInstancesOfFaction <- function(faction){return [full];};
local target={m={IsMiniboss=false},getXPValue=function(){return 100;},getKilledName=function(){return "The Actual Credited Foe";},getType=function(){return 0;},isPlayerControlled=function(){return false;},isAlliedWithPlayer=function(){return false;}};
local credited=hooks["scripts/entity/tactical/player"].onActorKilled(::player.onActorKilled);
credited.call(full,target,null,null);
check(full.getLifetimeStats().Kills==1 && combat.Kills==1 && XP==100,"full custom fact budget cannot interrupt actual native collector kill credit or installed player XP");
check(data.Counts.len()==D.Store.FactTypeLimit && D.Store.count(data,"first_kill")==0 && warnings.len()>0,"saturated native kill observation is logged without inventing an admitted memory");
nativeSurvivors=[];nativeRetreats=[];nativeCasualties=[];::Tactical.Entities.getAllInstancesAsArray=function(){return [full];};
nativeState.m.DCDCombatContext={Undead=false,Deed=null,Participants={},ParticipantUIDs={},Encounter="Saturated native battle"};nativeState.m.DCDCombatContext.Participants[full.id] <- 0;nativeState.m.DCDCombatContext.ParticipantUIDs[full.id] <- fullUID;
combinedGather.call(nativeState,false);
check(full.getLifetimeStats().Battles==1 && D.Store.count(data,"first_battle")==0 && data.Counts.len()==D.Store.FactTypeLimit,"saturated first-battle observation cannot prevent installed native battle completion");
local deathRow=obituary.call(full,attack,full,::Const.FatalityType.Decapitated),oldNativeRows=S.m.Fallen.len();
check(deathRow.Kills==1 && deathRow.Battles==2 && !("DCDSnapshot" in deathRow),"full custom fact budget preserves the literal installed native obituary and omits an unavailable DCD snapshot");
S.addFallen(deathRow);
check(S.m.Fallen.len()==oldNativeRows+1 && S.m.Fallen[0]==deathRow && !A.contains(D.Memorials.current(),fullUID),"unavailable dossier capture cannot block the installed native Fallen insertion or invent a frozen life");
check(D.Store.restore(D.Store.copy(data),fullUID).Extensions.Version==D.Extensions.Version,"unrecorded saturated observations leave a bounded valid current-schema actor envelope");
// Optional observer failures and mandatory native exceptions are independent.
local expected={NativeFailure=true},calls=0,throwing=hooks["scripts/entity/tactical/player"].onActorKilled(function(t,tile,skill){calls++;throw expected;}),caught=null;
try{throwing.call(full,target,null,null);}catch(error){caught=error;}
check(caught==expected && calls==1,"observer error isolation preserves an original native exception identity and one invocation");
local oldCapture=D.Memorials.capture,screenCalls=0,nativeError={ScreenFailure=true};
D.Memorials.capture=function(bro,cause,killer=null,battle=false,nativeBattles=null){throw "expected observer capacity refusal";};
try{change.call(event,{Options=[],Text="Outcome",start=function(e){screenCalls++;throw nativeError;}});}catch(error){caught=error;}
check(caught==nativeError && screenCalls==1,"failed obituary observer capture cannot swallow or repeat an actual native screen exception");
D.Memorials.capture=oldCapture;::logWarning=oldWarning;
}).call(getroottable());
// Native weak manager forwarding binds callbacks to its exact underlying table.
(function(){
local raw=::World.Statistics;::World.Statistics=::WeakTableRef(raw);
local remembered=D.FixtureArchive.snapshot(960,"maximum",2),row={Name=remembered.Name,Time=remembered.Death.Day,TimeWithCompany=remembered.DaysWithCompany,Kills=remembered.Counters.kills,Battles=remembered.Counters.battles,KilledBy=remembered.Death.Cause,Expendable=false,DCDSnapshot=remembered};
::World.Statistics.addFallen(row);
check(A.contains(D.Memorials.current(),960) && A.rowUID(D.Memorials.current(),0,S.m.Fallen[0])==960,"exact current statistics ownership accepts actual native WeakTableRef callback forwarding");
::World.Statistics=raw;
}).call(getroottable());
::World.State=null;
check(bridge.onDCDMemorialRequest.call(screen,{uid=uid,epoch=D.MemorialEpoch})==null && D.Memorials.view(uid,D.MemorialEpoch)==null,
    "closed campaign cannot reopen an archived life through a cached memorial request");
print("PASS "+checks+" memorial boundary checks\n");
