// Installed decrypted bytecode: Escape helper -> toggleMenuScreen -> MenuStack.
// Disposable engine/UI facades only; no native game process or campaign files.
local root=vargv[0],checks=0,hooks={},reference="C:/path/to/reference/dossier/vanilla/";
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logInfo <- function(value){};::logWarning <- function(value){};
::Hooks <- {registerJS=function(value){},registerCSS=function(value){}};
::inherit <- function(path,value){return value;};
foreach(file in ["scripts/states/world_state","scripts/ui/global/menu_stack","scripts/ui/screens/world/world_obituary_screen"])
    dofile(reference+file+".cnut");
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=7,MemorialEpoch=4,Characters={unwrap=function(value){return value;}},
    Personalization={ready=function(){return !::DynamicCharacterDossier.Loading;},
        integral=function(v,min=0){return ["integer","float"].find(typeof v)!=null && v>=min && v<=2147483647 && v==v.tointeger();},
        details=function(view,data){return {Epoch=::DynamicCharacterDossier.CampaignEpoch};}},
    Memorials={current=function(){return {};},view=function(uid,epoch){return uid==19 && epoch==4 ? {UID=19,Memorial=true} : null;}},
    FormerBrothers={view=function(uid,epoch){return uid==20 && epoch==7 ? {UID=20,Former=true} : null;}},
    MH={hook=function(path,callback){local q=path=="scripts/states/world_state" ? clone ::world_state : clone ::world_obituary_screen;hooks[path] <- q;callback(q);}}};
dofile(root+"/mod/dynamic_character_dossier/integration/memorial_ui.nut");
local D=::DynamicCharacterDossier,wq=hooks["scripts/states/world_state"],oq=hooks["scripts/ui/screens/world/world_obituary_screen"];
local calls=[],camera={Zoom=1.5,zoomTo=function(value,duration){}};
::World <- {State=null,Flags={},getCamera=function(){return camera;},Statistics={getFallen=function(){return [];}}};
::Tooltip <- {hide=function(){}};::Cursor <- {setCursor=function(value){}};::Const <- {UI={Cursor={Hand=1}}};
local world=null,screen=null,stack=null;
function fixture() {
    world=clone ::world_state;world.m=clone ::world_state.m;world.setdelegate(getroottable());
    screen=clone ::world_obituary_screen;screen.m=clone ::world_obituary_screen.m;screen.setdelegate(getroottable());
    stack=clone ::menu_stack;stack.m=clone ::menu_stack.m;stack.create();stack.setEnviroment(world);
    world.m.MenuStack=stack;world.m.ObituaryScreen <- screen;world.m.IsDeveloperModeEnabled=false;
    world.m.WorldMenuScreen={isAnimating=function(){return false;}};
    world.m.RelationsScreen={isAnimating=function(){return false;}};
    world.m.EventScreen={isVisible=function(){return false;},isAnimating=function(){return false;}};
    world.m.WorldScreen={hide=function(){},show=function(){}};
    world.m.CampfireScreen=null;world.setAutoPause <- function(value){};
    world.isInLoadingScreen <- function(){return false;};world.isInCharacterScreen <- function(){return false;};
    world.topbar_options_module_onObituaryButtonClicked=wq.topbar_options_module_onObituaryButtonClicked(::world_state.topbar_options_module_onObituaryButtonClicked);
    world.toggleMenuScreen=wq.toggleMenuScreen(::world_state.toggleMenuScreen);
    screen.m.JSHandle={asyncCall=function(method,data){calls.push({Method=method,Data=data});}};
    screen.m.Visible=false;screen.m.Animating=false;
    screen.convertFallenToUIData=oq.convertFallenToUIData(::world_obituary_screen.convertFallenToUIData);
    screen.onClose=oq.onClose(::world_obituary_screen.onClose);
    screen.hide=oq.hide(::world_obituary_screen.hide);
    screen.setOnClosePressedListener(function(){stack.pop();});
    ::World.State=world;calls.clear();D.Loading=false;D.CampaignEpoch=7;D.MemorialEpoch=4;
    world.topbar_options_module_onObituaryButtonClicked();screen.onScreenShown();calls.clear();
    check(stack.m.Stack.len()==1 && world.m.DCDObituaryBackstep.Backstep==stack.m.Stack.top(),"actual native obituary open records its exact single existing backstep");
}
function escape() {return world.onKeyInput({getKey=function(){return 41;},getState=function(){return 0;}});}
function selected(kind) {
    local request={uid=kind=="former" ? 20 : 19,epoch=kind=="former" ? 7 : 4,requestId=1};
    local view=kind=="former" ? oq.onDCDQueryFormer.call(screen,request) : oq.onDCDMemorialRequest.call(screen,request);
    oq.onDCDMemorialOpened.call(screen,{kind=kind,uid=request.uid,epoch=request.epoch,requestId=1,openToken=view.OpenToken});
    check(screen.m.DCDMemorialOpen,"selected "+kind+" view acknowledged before native Escape");
}
foreach(kind in ["former","fallen"]) {
    fixture();local original=stack.m.Stack.top();
    oq.onDCDArchiveSearchOpened.call(screen,{epoch=7,memorialEpoch=4,openID=1});selected(kind);
    check(escape() && calls.len()==1 && calls.top().Method=="closeDCDMemorial" && stack.m.Stack.len()==1 && stack.m.Stack.top()==original,
        "native Escape returns "+kind+" dossier to search without touching native stack");
    check(escape() && calls.len()==2 && calls.top().Method=="closeDCDArchiveSearch" && stack.m.Stack.len()==1,
        "second native Escape returns search to archive index");
    check(escape() && stack.m.Stack.len()==0 && calls.top().Method=="hide","third native Escape executes original obituary backstep");
    fixture();selected(kind);check(escape() && stack.m.Stack.len()==1 && calls.top().Method=="closeDCDMemorial","direct "+kind+" dossier consumes one native Escape");
    check(escape() && stack.m.Stack.len()==0 && calls.top().Method=="hide","direct archive second Escape preserves native exit");
}
foreach(change in ["foreign_top","foreign_locked","foreign_validator","native_validator","stack_replaced","backstep_replaced","world_replaced",
    "screen_replaced","handle_replaced","campaign","memorial_epoch","hidden","animating","loading"]) {
    fixture();oq.onDCDArchiveSearchOpened.call(screen,{epoch=7,memorialEpoch=4,openID=1});
    local popped=0,original=stack.m.Stack.top(),before=stack.m.Stack.len();
    if(change=="foreign_top")stack.push(function(){popped++;});
    if(change=="foreign_locked")stack.push(function(){popped++;},null,false);
    if(change=="foreign_validator")stack.push(function(){popped++;},function(){return false;});
    if(change=="native_validator")original.backstepValidationCallback=function(){return false;};
    if(change=="stack_replaced") {
        local replacement=clone ::menu_stack;replacement.m=clone ::menu_stack.m;replacement.create();replacement.push(function(){popped++;});world.m.MenuStack=replacement;
    }
    if(change=="backstep_replaced")stack.m.Stack[0]={backstepCallback=function(){popped++;},backstepValidationCallback=null,allowCancel=true};
    if(change=="world_replaced")::World.State={};
    if(change=="screen_replaced") {local replacement=clone screen;replacement.m=clone screen.m;world.m.ObituaryScreen=replacement;}
    if(change=="handle_replaced")screen.m.JSHandle={asyncCall=function(method,data){calls.push({Method=method,Data=data});}};
    if(change=="campaign")D.CampaignEpoch++;
    if(change=="memorial_epoch")D.MemorialEpoch++;
    if(change=="hidden")screen.m.Visible=false;
    if(change=="animating")screen.m.Animating=true;
    if(change=="loading")D.Loading=true;
    escape();
    check(calls.len()==0 || calls.top().Method!="closeDCDArchiveSearch","native Escape does not steal current/foreign ownership after "+change);
    if(change=="foreign_top") {
        check(popped==1 && stack.m.Stack.top()==original,"higher native modal pops its own original callback first");
        escape();check(calls.top().Method=="closeDCDArchiveSearch" && stack.m.Stack.top()==original,"archive child regains Back only after higher modal has closed");
    }
    if(change=="foreign_locked" || change=="foreign_validator" || change=="native_validator")
        check(popped==0 && stack.m.Stack.len()==(change=="native_validator" ? 1 : 2),"native cancel lock/validator stays authoritative for "+change);
    if(change=="stack_replaced" || change=="backstep_replaced")check(popped==1,"replacement native stack/backstep keeps original Escape callback");
}
fixture();local saved=world.m.DCDObituaryBackstep;world.topbar_options_module_onObituaryButtonClicked();
check(stack.m.Stack.len()==1 && world.m.DCDObituaryBackstep==saved,"native blocked duplicate archive open cannot overwrite owned stack identity");
fixture();oq.onDCDArchiveSearchOpened.call(screen,{epoch=7,memorialEpoch=4,openID=1});
oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=1,menuRevision=1,open=true});escape();
check(calls.top().Method=="closeDCDArchiveSearchMenu" && screen.m.DCDArchiveSearchOpen!=null && stack.m.Stack.len()==1,
    "native Escape closes owned sort menu before search or archive");
check(calls.top().Data.openID==1 && calls.top().Data.epoch==7 && calls.top().Data.memorialEpoch==4 && calls.top().Data.menuRevision==1,"native menu Back command carries exact transient search and menu identity");
escape();check(calls.top().Method=="closeDCDArchiveSearch" && stack.m.Stack.len()==1,"native Escape after menu backs only to archive index");
escape();check(stack.m.Stack.len()==0 && calls.top().Method=="hide","native final Escape retains native obituary exit after menu layers");
fixture();oq.onDCDArchiveSearchOpened.call(screen,{epoch=7,memorialEpoch=4,openID=2});
foreach(data in [{epoch=7,memorialEpoch=4,openID=1,menuRevision=1,open=true},{epoch=8,memorialEpoch=4,openID=2,menuRevision=1,open=true},
    {epoch=7,memorialEpoch=4,openID=2,menuRevision=1,open=1},{epoch=7,memorialEpoch=4,openID=2,menuRevision=1,open=true,unknown=true}]) {
    oq.onDCDArchiveSearchMenu.call(screen,data);
    check(!("MenuOpen" in screen.m.DCDArchiveSearchOpen),"stale or malformed menu owner cannot steal an archive Back level");
}
oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=2,menuRevision=1,open=true});escape();local oldMenuCommand=calls.top().Data;
oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=2,menuRevision=2,open=false});
oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=2,menuRevision=3,open=true});
oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=2,menuRevision=2,open=false});
check(screen.m.DCDArchiveSearchOpen.MenuOpen && screen.m.DCDArchiveSearchOpen.MenuRevision==3,"delayed previous close notification cannot clear a reopened menu in the same search");
foreach(revision in [null,0,-1,1.5,"4",2147483648.0,3]) {
    oq.onDCDArchiveSearchMenu.call(screen,{epoch=7,memorialEpoch=4,openID=2,menuRevision=revision,open=false});
    check(screen.m.DCDArchiveSearchOpen.MenuOpen && screen.m.DCDArchiveSearchOpen.MenuRevision==3,"malformed, overflowing and reused menu transition revision rejected");
}
escape();check(calls.top().Method=="closeDCDArchiveSearchMenu" && calls.top().Data.menuRevision==3 && oldMenuCommand.menuRevision==1,
    "native Escape captures only current reopened menu revision without mutating queued older commands");
print("PASS "+checks+" native archive navigation checks\n");
