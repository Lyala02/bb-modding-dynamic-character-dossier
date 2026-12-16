// Actual installed Modern Hooks graph sorts the real DCD preload declaration.
// Source references stay private; no game start or copied library implementation.
local root=vargv[0],checks=0,jobs=[],calls=[];
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::Math <- {max=function(a,b){return a>b?a:b;}};
::Hooks <- {errorAndThrow=function(message){throw message;}};
local reference="C:/path/to/reference/dossier/modern_hooks/modern_hooks/";
dofile(reference+"enums.nut");dofile(reference+"queue/queued_function.nut");dofile(reference+"queue/mod_hooks_queue_graph.nut");
function mod(id) {
    return {ID=id,Jobs=[],getID=function(){return this.ID;},getQueuedFunctions=function(){return this.Jobs;},
        require=function(value){},queue=function(order,fn,bucket=null) {
            local q=::Hooks.QueuedFunction(this,fn,[order],bucket);this.Jobs.push(q);jobs.push(q);
        }};
}
local msu=mod("mod_msu"),dcd=mod("mod_dynamic_character_dossier");
::Hooks.register <- function(id,version,name){check(id==dcd.ID && version==::DynamicCharacterDossier.Version,"real preload registers new version");return dcd;};
::include <- function(path){calls.push(path);};
dofile(root+"/mod/scripts/!mods_preload/mod_dynamic_character_dossier.nut");
check(jobs.len()==2,"exact ordinary initialization plus outer recovery queue");
local guard=jobs[1];
check(jobs[0].getBucket()==::Hooks.QueueBucket.Normal,"ordinary hooks stay in supported Normal bucket");
check(guard.getBucket()==::Hooks.QueueBucket.VeryLate,"recovery shares MSU VeryLate bucket without reserved Last");
::MSU <- {Class={Mod=function(id,version,name){check(id==::DynamicCharacterDossier.ID && version==::DynamicCharacterDossier.Version,"MSU registration equals declared identity/version");return {};}}};
::Dossier <- {APIVersion=1};::DynamicCharacterDossier.Store <- {Schema=1};::logInfo <- function(value){};
jobs[0].getFunction().call(getroottable());
function includeIndex(path){return calls.find("dynamic_character_dossier/"+path);}
check(includeIndex("core/honours")>includeIndex("core/personal_records") && includeIndex("core/honours")>includeIndex("core/milestones"),"honours core reads established records/catalogue");
check(includeIndex("core/archive_search")>includeIndex("core/archive_pages") && includeIndex("core/archive_search")<includeIndex("integration/memorial_ui"),"search core exists before archive bridge registration");
check(includeIndex("integration/honours")>includeIndex("integration/memorials") && includeIndex("integration/honours")>includeIndex("integration/observers"),"honours final wrapper registers outside both archival and combat observers");
check(includeIndex("integration/epithets")>includeIndex("integration/personalization") && includeIndex("integration/epithets")>includeIndex("integration/distinctions"),"title integration sees normal rename and world guards");
local consumer=false;foreach(path in calls)if(path.find("narrative_expansion")!=null)consumer=true;
check(!consumer,"Dossier initializer never includes consumer modules");
check(includeIndex("integration/test_controls")==null && includeIndex("integration/self_test")==null,
    "normal preload excludes legacy fixture settings and self-tests");
calls=[];::DynamicCharacterDossier.TestMode=true;::DynamicCharacterDossier.NativeBatchConfig <- {Enabled=false};jobs[0].getFunction().call(getroottable());
check(includeIndex("integration/test_controls")!=null && includeIndex("integration/self_test")!=null,
    "explicit test builds retain their development controls");
::DynamicCharacterDossier.TestMode=false;
local installed=::Hooks.QueuedFunction(msu,function(){calls.push("installed_msu_very_late");},null,::Hooks.QueueBucket.VeryLate);
msu.Jobs.push(installed);
foreach(input in [[guard,installed],[installed,guard]]) {
    local sorted=::Hooks.ModHooksQueueGraph(input).getSorted();
    check(sorted[0]==installed && sorted[1]==guard,"installed dependency graph wraps MSU first regardless registration order");
    calls=[];foreach(job in sorted)job.getFunction().call(getroottable());
    check(calls.len()==2 && calls[0]=="installed_msu_very_late" && calls[1]=="dynamic_character_dossier/integration/save_recovery","real preload recovery module executes after installed MSU wrapper registration");
}
print("PASS "+checks+" save queue checks\n");
