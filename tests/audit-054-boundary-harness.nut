// Real native flags/WeakTableRef and production identity/import boundaries.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(error){return true;}}
::logInfo <- function(message){};::logWarning <- function(message){};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={PermanentInjury=2}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
function flags(){local f=clone ::tag_collection;f.m={};return f;}
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/observations","integration/characters"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,C=D.Characters;
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
::World <- {Flags=flags(),State={},getPlayerRoster=function(){return roster;},getTime=function(){return {Days=6};}};
function brother(uid=null) {
    local f=flags();if(uid!=null)f.set("DCD.UID",uid);
    return {m={DCDData=null},getFlags=function(){return f;},getBackground=function(){return {};},
        getLifetimeStats=function(){return {Battles=0,Kills=0,MostPowerfulVanquishedXP=0};},getDaysWithCompany=function(){return 1;},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};}};
}
local a=brother(),b=brother();roster.Brothers=[a,b];C.ensureRoster();
check(a.m.DCDData.UID==1 && b.m.DCDData.UID==2 && ::World.Flags.get("DCD.NextUID")==2,"absent legacy allocator and actors import with unique positive integers");
foreach(value in [-1,1.0,true,"1",null]) {
    ::World.Flags=flags();::World.Flags.set("DCD.NextUID",value);local fresh=brother();roster.Brothers=[fresh];
    check(rejects(function(){C.uid(fresh);}) && !fresh.getFlags().has("DCD.UID"),"invalid allocator cannot assign an actor UID");
    check(::World.Flags.get("DCD.NextUID")==value,"invalid allocator remains untouched after refusal");
}
foreach(value in [0,-1,1.0,true,"1"]) {
    ::World.Flags=flags();local bad=brother(value),fresh=brother();roster.Brothers=[fresh,bad];
    check(rejects(function(){C.ensureRoster();}) && fresh.m.DCDData==null && !fresh.getFlags().has("DCD.UID"),"malformed loaded actor identity rejects the whole roster before import");
}
::World.Flags=flags();a=brother(9);b=brother(9);roster.Brothers=[a,b];
check(rejects(function(){C.ensureRoster();}) && a.m.DCDData==null && b.m.DCDData==null,"duplicate living UID rejects both actors before reconciliation");
local fallenUIDs={},formerUIDs={};
D.Memorials <- {current=function(){return fallenUIDs;}};D.MemorialArchive <- {contains=function(owner,uid){return uid in owner;},maxUID=function(owner){local result=0;foreach(uid,value in owner)if(uid>result)result=uid;return result;}};
D.FormerBrothers <- {current=function(){return formerUIDs;}};D.FormerArchive <- D.MemorialArchive;
foreach(kind in ["fallen","former"]) {
    a=brother(9);roster.Brothers=[a];fallenUIDs.clear();formerUIDs.clear();(kind=="fallen" ? fallenUIDs : formerUIDs)[9] <- true;
    check(rejects(function(){C.ensureRoster();}) && a.m.DCDData==null,"living identity cannot collide with settled "+kind+" archive");
}
fallenUIDs.clear();formerUIDs.clear();formerUIDs[99] <- true;a=brother();roster.Brothers=[::WeakTableRef(a)];::World.Flags=flags();C.ensureRoster();
check(a.m.DCDData.UID==100 && ::World.Flags.get("DCD.NextUID")==100,"valid weak roster import seeds above both archives without changing captured lives");
local exact=a.m.DCDData;
foreach(pair in [["UID",100.0],["UID",101],["Schema",1.0],["Schema",2]]) {
    a.m.DCDData=D.Store.copy(exact);a.m.DCDData[pair[0]]=pair[1];
    check(rejects(function(){C.get(a);}),"live cached identity/schema cannot bypass strict restore checks");
}
a.m.DCDData=exact;a.getFlags().remove("DCD.UID");local before=::World.Flags.get("DCD.NextUID");
check(rejects(function(){C.get(a);}) && !a.getFlags().has("DCD.UID") && ::World.Flags.get("DCD.NextUID")==before,"missing live flag cannot allocate a new identity over an existing dossier");
a.m.DCDData=null;C.ensureRoster();check(a.m.DCDData.UID==101,"true absent dossier still imports normally after a fresh identity allocation");
foreach(pair in [["UID",100.0],["UID",101],["Schema",1.0],["Schema",2]]) {
    ::World.Flags=flags();local fresh=brother(),bad=brother(100);bad.m.DCDData=D.Store.copy(exact);bad.m.DCDData[pair[0]]=pair[1];
    roster.Brothers=[::WeakTableRef(fresh),::WeakTableRef(bad)];
    check(rejects(function(){C.ensureRoster();}) && fresh.m.DCDData==null && !fresh.getFlags().has("DCD.UID")
        && !::World.Flags.has("DCD.NextUID"),"later malformed cache rejects before importing an earlier fresh actor");
}
::World.Flags=flags();local fresh=brother(),bad=brother();bad.m.DCDData=D.Store.copy(exact);roster.Brothers=[fresh,bad];
check(rejects(function(){C.ensureRoster();}) && fresh.m.DCDData==null && !fresh.getFlags().has("DCD.UID")
    && !::World.Flags.has("DCD.NextUID"),"later missing cache flag rejects before any new allocation");
print("PASS "+checks+" audit boundary checks\n");
