// Real WeakTableRef and MSU setting implementations with delegated native
// script methods. Engine rendering/encounter execution remains a home-PC test.
local root=vargv[0],reference=vargv[1],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logInfo <- function(s){};::logWarning <- function(s){};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=3,TestStory={Prepare=false,Battle=false,Memorial=false,Stress=false}};
local roster={All=[],getAll=function(){return this.All;}};
::World <- {Flags={},State={},getPlayerRoster=function(){return roster;}};
dofile(root+"/mod/dynamic_character_dossier/integration/characters.nut");
local C=::DynamicCharacterDossier.Characters,a={Alive=true}.setdelegate({isAlive=function(){return this.Alive;},getBackground=function(){return {};}});
roster.All=[WeakTableRef(a)];
check(!("getBackground" in a) && C.active(a) && C.alive(a),"native inherited actor is admitted by exact roster identity");
foreach(value in [a,a.weakref(),WeakTableRef(a)])check(C.unwrap(value)==a && C.active(value),"all native reference forms resolve to the same owned actor");
a.Alive=false;check(!C.alive(a) && C.active(a),"dead roster member retains capture membership but cannot act");
roster.All=[];a.Alive=true;check(!C.active(WeakTableRef(a)),"removed live actor and native wrapper are refused");
local state={Locked=true,Loading=false,m={MenuStack={hasBacksteps=function(){return false;}},WorldMenuScreen={isVisible=function(){return false;},isAnimating=function(){return false;}}}};
state.setdelegate({isInputLocked=function(){return this.Locked;},isInLoadingScreen=function(){return this.Loading;}});
dofile(root+"/mod/dynamic_character_dossier/integration/test_world_ready.nut");
local D=::DynamicCharacterDossier;
check(!("isInputLocked" in state) && !D.TestWorldReady(WeakTableRef(state)),"delegated input lock blocks fixture execution");
state.Locked=false;state.Loading=true;check(!D.TestWorldReady(state.weakref()),"delegated loading guard blocks fixture execution");
state.Loading=false;check(D.TestWorldReady(state),"settled native world accepts an explicit fixture request");
::MSU <- {Class={},System={ModSettings={exportSettingToPersistentData=function(setting){throw "Test setting must never persist";},updateSettingInJS=function(panel,id,value){}}}};
::MSU.Class.SettingsElement <- class {
    ID=null;Name=null;Description=null;Data=null;
    constructor(id,name=null,description=null){this.ID=id;this.Name=name;this.Description=description;this.Data={};}
    function getPanelID(){return "Testing";}
    function getID(){return this.ID;}
    function getDescription(){return this.Description;}
};
dofile(reference+"/abstract_setting.nut");dofile(reference+"/elements/button_setting.nut");
local buttons=[];
foreach(field in ["Prepare","Battle","Memorial","Stress"]) {
    local captured=field,setting=::MSU.Class.ButtonSetting(field,null,field);
    setting.setPersistence(false);
    setting.addBeforeChangeCallback(function(){D.TestRequest("TestStory",captured,captured);});buttons.push(setting);
}
foreach(index,button in buttons) {
    button.onPressedCallback();check(D.TestStory[button.getID()],"actual MSU callback targets the captured control");
    D.TestStory[button.getID()]=false;button.onPressedCallback();check(D.TestStory[button.getID()],"one-shot control remains repeatable without a boolean reset");
    D.TestStory[button.getID()]=false;D.TestWorldReady(state);
}
buttons[1].onPressedCallback();buttons[2].onPressedCallback();
check(D.TestStory.Battle && !D.TestStory.Memorial && D.TestLastStatus.find("Refused:")==0,"a second battle route cannot overwrite the outstanding request");
D.TestStory.Battle=false;D.TestWorldReady(state);
buttons[0].onPressedCallback();buttons[1].onPressedCallback();buttons[3].onPressedCallback();
state.m.CombatProperties <- {};check(!D.TestWorldReady(state),"an existing native encounter cannot be overwritten by fixture preparation");state.m.CombatProperties=null;
::World.Flags={};D.CampaignEpoch++;
check(D.TestWorldReady(state),"changing campaign does not fabricate a modal lock");
foreach(field in ["Prepare","Battle","Memorial","Stress"])check(!D.TestStory[field],"queued old-campaign control is cancelled");
check(D.TestLastStatus.find("Cancelled:")==0 && D.TestRequests.len()==0,"cancelled request is explicit and leaves no owned queue");
// Load the actual older settings handlers/update wrappers. Stop at their native
// guard, before any disposable roster mutation can run.
local controls={},updates=[];
local control=function(id) {
    local s={ID=id,Callback=null,setPersistence=function(value){},lock=function(value){},unlock=function(){},
        set=function(...){},addBeforeChangeCallback=function(callback){this.Callback=callback;}};
    controls[id] <- s;return s;
};
D.Mod <- {ModSettings={addPage=function(id){return {
    addStringSetting=function(id,...){return control(id);},
    addBooleanSetting=function(id,...){return control(id);},
    addButtonSetting=function(id,...){return control(id);}
};}}};
D.MH <- {hook=function(path,callback){local q={onUpdate=null,combat_dialog_module_onCancelPressed=null};callback(q);if(q.onUpdate!=null)updates.push(q.onUpdate);}};
::include <- function(path){}; // Guard providers are already loaded above.
::MSU.Serialization <- {IsLoading=false};::Tactical <- {State=null};
::World.Events <- {m={ActiveEvent=null}};
::World.Flags={get=function(key){return true;}};
local menuOpen=true;
state.m.MenuStack.hasBacksteps=function(){return menuOpen;};
roster.All=[a,a,a];
dofile(root+"/mod/dynamic_character_dossier/integration/test_controls.nut");
check(updates.len()==2,"both older fixture pipelines are tested through real update wrappers");
foreach(pair in [["SeedChecks","Seed"],["MedalChecks","Medals"],["LivingChecks","Living"],["RefreshPreview","Preview"]]) {
    local id=pair[0],field=pair[1];controls[id].Callback(true);
    check(D.TestFixtures[field] && ("TestFixtures."+field) in D.TestRequests,"old setting queues exact campaign-owned fixture");
    foreach(wrapper in updates)check(wrapper(function(){return 17;}).call(state)==17,"open menu preserves native update result without fixture mutation");
    check(D.TestFixtures[field],"open menu retains its pending request");
    ::World.Flags={get=function(key){throw "Cancelled fixture must not read new campaign flags";}};D.CampaignEpoch++;
    menuOpen=false;foreach(wrapper in updates)wrapper(function(){return 17;}).call(state);
    check(!D.TestFixtures[field],"campaign replacement cancels before any fixture side effects");
    menuOpen=true;
}
D.NativeBatch <- {Running=true,Requested=false,ReloadRequested=false};
controls.SeedChecks.Callback(true);
check(!D.TestFixtures.Seed && D.TestLastStatus.find("Refused:")==0,"old fixture cannot compete with a running native batch");
delete D.NativeBatch;
controls.SeedChecks.Callback(true);controls.SeedChecks.Callback(false);
check(!D.TestFixtures.Seed,"switching the old setting off cancels its queued action");
print("PASS "+checks+" native feedback contract checks\n");
