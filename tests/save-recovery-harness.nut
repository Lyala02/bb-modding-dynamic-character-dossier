// Actual installed MSU Normal/VeryLate hook bodies inside the DCD outer guard.
// Host I/O deliberately throws; no native save, game launch or DLL is involved.
local root=vargv[0],checks=0,stage=null,thrown={Identity="original error"},calls=[];
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logInfo <- function(s){};::logWarning <- function(s){};::logError <- function(s){throw s;};
::Const <- {Serialization={Version=100}};
dofile(root+"/tests/msu-codec-bootstrap.nut");
::MSU.Serialization.IsSaving <- false;::MSU.Serialization.IsLoading <- false;
::MSU.QueueBucket <- {VeryLate=[]};
::MSU.System.Registry <- {hasMod=function(id){return false;}};
::Hooks <- {getMods=function(){return [{getID=function(){return "mod_msu";}}];}};
::World <- {getTime=function(){return {Days=1,Hours=0,Minutes=0,TimeOfDay=0,SecondsOfDay=0.0};}};
local nativeMeta=::MSU.Class.MetaDataEmulator(),out={getMetaData=function(){return nativeMeta;}},f={m={}};
f.setdelegate({set=function(k,v){this.m[k] <- v;},remove=function(k){if(k in this.m)delete this.m[k];},get=function(k){return k in this.m ? this.m[k] : null;},has=function(k){return k in this.m;}});
local prototype={
    onInitUI=function(){},getLocalCombatProperties=function(pos,ignore=false){},
    onKeyInput=function(k){},onMouseInput=function(m){},onSerialize=function(o){},onDeserialize=function(i){},
    onBeforeSerialize=function(o){calls.push("native_before_save");if(stage=="before_save")throw thrown;},
    onBeforeDeserialize=function(i){calls.push("native_before_load");if(stage=="before_load")throw thrown;},
    saveCampaign=function(file,label=null){
        calls.push("native_save");this.onBeforeSerialize(out);
        ::CodecTestSerialization.flagSerialize("RecoveryProbe",{Text="retained"},f);
        if(stage=="save")throw thrown;
        ::MSU.System.Serialization.clearFlags();
    },
    loadCampaign=function(file){
        calls.push("native_load");this.onBeforeDeserialize(out);
        ::DynamicCharacterDossier.Loading=true;
        if(stage=="load")throw thrown;
        ::DynamicCharacterDossier.Loading=false;
    }
};
function install(path,callback) {
    if(path!="scripts/states/world_state")throw "FAIL unexpected recovery hook";
    local q={};foreach(key in ["onInitUI","getLocalCombatProperties","loadCampaign","onBeforeSerialize","onBeforeDeserialize","onSerialize","onDeserialize","onKeyInput","onMouseInput","saveCampaign"])q[key] <- null;
    callback(q);
    foreach(key,factory in q) if(factory!=null) {
        if(key in prototype) prototype[key]=factory.getinfos().parameters.len()>1 ? factory(prototype[key]) : factory();
        else prototype[key] <- factory;
    }
}
::MSU.MH <- {hook=install};
dofile("C:/path/to/reference/dossier/msu/msu/hooks/states/world_state.nut");
foreach(fn in ::MSU.QueueBucket.VeryLate)fn();
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=10,MemorialEpoch=12,MH={hook=install},
    Persistence={preflightCampaign=function(){if(stage=="preflight")throw thrown;},clearPendingFlags=function(){::MSU.System.Serialization.clearFlags();}}};
dofile(root+"/mod/dynamic_character_dossier/integration/save_recovery.nut");
local D=::DynamicCharacterDossier,S=::MSU.System.Serialization,priorSave=S.SerializationMetaData,priorLoad=S.DeserializationMetaData;
function attempt(kind,step) {
    stage=step;local result=null;
    try {if(kind=="save")prototype.saveCampaign("unused",null);else prototype.loadCampaign("unused");}
    catch(e){result=e;}
    check(result==thrown,"original "+step+" exception identity survives");
    check(!::MSU.Serialization.IsSaving && !::MSU.Serialization.IsLoading && !S.IsDuringOnBeforeSerialize && !D.Loading,"markers restored after "+step);
    check(S.SerializationMetaData==priorSave && S.DeserializationMetaData==priorLoad,"prior metadata references restored after "+step);
    check(f.m.len()==0 && S.EmulatorsToClear.len()==0,"staged flags cleared after "+step);
}
local beforeCalls=calls.len();attempt("save","preflight");
check(calls.len()==beforeCalls,"invalid owned data rejected before any native I/O or MSU markers");
attempt("save","before_save");attempt("save","save");
local epoch=D.CampaignEpoch,memorialEpoch=D.MemorialEpoch;
attempt("load","before_load");attempt("load","load");
check(D.CampaignEpoch==epoch+2 && D.MemorialEpoch==memorialEpoch+2,"failed loads invalidate all browser archive identities");
stage=null;prototype.saveCampaign("unused","label");
check(!::MSU.Serialization.IsSaving && !S.IsDuringOnBeforeSerialize && S.SerializationMetaData!=nativeMeta,"normal MSU metadata emulator rebuild remains intact");
prototype.loadCampaign("unused");
check(!::MSU.Serialization.IsLoading && S.DeserializationMetaData==null && !D.Loading,"normal MSU load cleanup remains intact");
// Preserve a caller's prior nested state exactly; do not reset every flag false.
S.SerializationMetaData=priorSave;S.DeserializationMetaData=priorLoad;
::MSU.Serialization.IsSaving=true;::MSU.Serialization.IsLoading=true;S.IsDuringOnBeforeSerialize=true;D.Loading=true;
stage="save";local caught=null,nativeCallsBefore=calls.len();try{prototype.saveCampaign("unused");}catch(e){caught=e;}
check(caught=="DCD cannot save during campaign serialization" && calls.len()==nativeCallsBefore,"nested serialization refused before native I/O");
check(::MSU.Serialization.IsSaving && ::MSU.Serialization.IsLoading && S.IsDuringOnBeforeSerialize && D.Loading,"nested refusal preserves caller-owned true state");
check(S.SerializationMetaData==priorSave && S.DeserializationMetaData==priorLoad,"nested prior metadata restored without invoking methods");
print("PASS "+checks+" save recovery checks\n");
