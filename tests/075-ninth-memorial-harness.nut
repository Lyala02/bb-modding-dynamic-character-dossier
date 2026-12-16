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

local people=[],uids=[],cause={isType=function(mask){return (mask & ::Const.SkillType.StatusEffect)!=0;},getKilledString=function(){return "Sacrificed at the Court of Nine";}};
for(local i=0;i<9;i++){local bro=brother(100+i);roster.Brothers.push(bro);people.push(bro);}
D.Characters.ensureRoster();
foreach(bro in people){uids.push(D.Characters.uid(bro));D.Store.record(D.Characters.get(bro),"narrative_event",{event="event.ne_ninth_court",choice="Accepted",text="Took a named place after the captain accepted the sacrifice. The offering was committed."},17);}
for(local i=0;i<8;i++){
    local bro=people[i],row=obituary.call(bro,cause,bro,::Const.FatalityType.None);
    check("DCDSnapshot" in row,"actual native obituary hook attaches noncombat Chronicle");
    check(row.DCDSnapshot.Counters.battles==24 && row.DCDSnapshot.Counters.kills==67 && row.DCDSnapshot.Death.Kind=="other" && row.DCDSnapshot.Death.Day==17,"actual DCD capture keeps noncombat totals/date");
    row.Battles=bro.getLifetimeStats().Battles;S.addFallen(row);roster.Brothers.remove(roster.Brothers.find(bro));
    check(!("DCDSnapshot" in row) && A.contains(D.Memorials.current(),uids[i]),"native insertion strips opaque transport and owns exact archived life");
}
check(S.getFallen().len()==8 && A.count(D.Memorials.current())==8 && roster.Brothers.len()==1,"eight actual native Fallen rows, eight archives, one survivor");
for(local i=0;i<8;i++){
    local row=S.getFallen()[i],uid=uids[7-i],life=A.get(D.Memorials.current(),uid),view=D.Memorials.view(uid,D.MemorialEpoch);
    check(A.rowUID(D.Memorials.current(),i,row)==uid,"eight identical names bind by native row/UID, not by name");
    check(row.Battles==24 && row.Kills==67 && row.Time==17 && row.KilledBy=="Sacrificed at the Court of Nine","native row exact noncombat counters, date, cause");
    check(life.Counters.battles==24 && life.Death.Kind=="other" && view!=null && view.History.len()>0,"each actual Fallen Inspect callback resolves truthful history");
}
local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);S.onSerialize(out);::MSU.System.Serialization.clearFlags();
local saved=out.getData();S.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,saved));
check(S.getFallen().len()==8 && A.count(D.Memorials.current())==8,"eight noncombat lives survive actual native/MSU serialization");
for(local i=0;i<8;i++)check(A.rowUID(D.Memorials.current(),i,S.getFallen()[i])==uids[7-i],"same-build load keeps every exact native memorial link");
print("PASS "+checks+" ninth075 native memorial checks\n");
