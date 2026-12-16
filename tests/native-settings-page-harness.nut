// Exercise registration in preload order with the installed MSU page/map classes.
// No native game, campaign mutation or filesystem settings writes are performed.
local root=vargv[0],reference=vargv[1],checks=0,logs=[];
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logInfo <- function(s){logs.push(s);};::logWarning <- function(s){logs.push(s);};
::logError <- function(s){throw s;};
::MSU <- {Class={},System={},Serialization={IsLoading=false},
    requireBool=function(v){if(typeof v!="bool")throw "Expected bool";},
    requireString=function(v){if(typeof v!="string")throw "Expected string";},
    requireOneFromTypes=function(types,v){if(types.find(typeof v)==null)throw "Unexpected type";}};
foreach(file in ["classes/ordered_map","systems/system_mod_addon",
    "systems/mod_settings/settings_element","systems/mod_settings/abstract_setting",
    "systems/mod_settings/elements/string_setting","systems/mod_settings/elements/boolean_setting",
    "systems/mod_settings/elements/button_setting","systems/mod_settings/settings_page",
    "systems/mod_settings/settings_panel","systems/mod_settings/mod_settings_mod_addon"])
    dofile(reference+"/"+file+".nut");
local panel=::MSU.Class.SettingsPanel("mod_dynamic_character_dossier"),
    mod={getID=function(){return "mod_dynamic_character_dossier";}};
panel.Mod=mod;
::MSU.System.ModSettings <- {getPanel=function(id){return panel;},
    exportSettingToPersistentData=function(setting){throw "Test control attempted persistence";},
    updateSettingInJS=function(panel,id,value){}};
mod.ModSettings <- ::MSU.Class.ModSettingsModAddon(mod);
::Time <- {getRealTime=function(){return 10000;},getRealTimeF=function(){return 10.0;}};
::Math <- {rand=function(a,b){return 123;}};
::Hooks <- {registerJS=function(path){}};
::include <- function(path){}; // Registration only; guard provider is loaded below.
::World <- {Flags={},Assets={isIronman=function(){return false;}},Events={m={ActiveEvent=null}}};
::Tactical <- {State=null};
::DynamicCharacterDossier <- {Mod=mod,TestMode=true,Loading=false,CampaignEpoch=1,
    NativeBatchConfig={Session="settings-regression",Token="fixture",Identity="fixture"},
    Personalization={ready=function(){return true;}},
    TestStory={Prepare=false,Battle=false,Memorial=false,Stress=false},
    MH={hook=function(path,callback){local q={onUpdate=null,combat_dialog_module_onCancelPressed=null};callback(q);}}};
local D=::DynamicCharacterDossier;
dofile(root+"/mod/dynamic_character_dossier/integration/test_controls.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/test_world_ready.nut");
local page=mod.ModSettings.getPage("Testing"),originals=page.getAllElementsAsArray();
check(originals.len()>10,"base test routes are registered before extensions");
dofile(root+"/mod/dynamic_character_dossier/integration/native_batch.nut");
check(mod.ModSettings.getPage("Testing")==page,"batch extends the original page");
dofile(root+"/mod/dynamic_character_dossier/integration/native_story_test.nut");
check(mod.ModSettings.getPage("Testing")==page,"lesson must not replace the populated Testing page");
check(panel.getPages().len()==1,"only one Testing page is exported");
check(page.getSettings().len()==originals.len()+5,"all old and new settings remain on that page");
foreach(setting in originals)
    check(page.get(setting.getID())==setting,"pre-existing setting object and callbacks remain reachable");
local ui=page.getUIData(),visible={};
foreach(setting in ui.settings){check(!setting.hidden,"registered setting is visible in actual MSU UI data");visible[setting.id] <- true;}
foreach(id in ["TestStatus","StoryPrepare","DeedsBattle","MemorialBattle","FormerPagination","SeedChecks",
    "NativeBatchDisposable","NativeBatchStart","NativeBatchReload","NativeBatchCancel","NativeStoryLesson"])
    check(id in visible,"required native test control is exported: "+id);
foreach(setting in page.getAllElementsAsArray())check(!setting.getPersistence(),"testing controls never persist");
check(!D.NativeBatch.Acknowledged && !D.NativeBatch.Requested && !D.TestNativeStory.Lesson,"registration does not start a route");
page.get("NativeBatchStart").onPressedCallback();
check(!D.NativeBatch.Requested,"batch still requires explicit disposable acknowledgement");
page.get("NativeBatchDisposable").set(true);
page.get("NativeBatchStart").onPressedCallback();
check(D.NativeBatch.Acknowledged && D.NativeBatch.Requested,"actual exported MSU controls can queue the batch");
page.get("NativeBatchCancel").onPressedCallback();
check(!D.NativeBatch.Requested && !D.NativeBatch.Running,"actual exported stop control cancels the request");
page.get("NativeStoryLesson").onPressedCallback();
check(D.TestNativeStory.Lesson && "TestNativeStory.Lesson" in D.TestRequests,"lesson remains reachable on the shared page");
check(page.get("TestStatus").isLocked() && page.get("TestStatus").getValue()==D.TestLastStatus,
    "last-action diagnostic still updates on the exported page");
// Confirm the negative case uses native replacement semantics, not a mock that
// treats addPage as get-or-create and could conceal this exact regression.
local shadow=::MSU.Class.SettingsPanel("shadow");
shadow.addPage(::MSU.Class.SettingsPage("Testing"));local old=shadow.getPage("Testing");
shadow.addPage(::MSU.Class.SettingsPage("Testing"));
check(shadow.getPage("Testing")!=old,"installed MSU really replaces a repeated page ID");
print("PASS "+checks+" native settings page checks\n");
