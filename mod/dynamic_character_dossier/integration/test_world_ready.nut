// Development actions must wait until native modal menus finish closing.
// Pausing world time alone is fine; no UI stack is changed by this guard.
::DynamicCharacterDossier.TestStatus <- function(message) {
    local D=::DynamicCharacterDossier;
    if("TestLastStatus" in D && D.TestLastStatus==message)return;
    D.TestLastStatus <- message;::logInfo("[DCD] TEST_STATUS "+message);
    if("TestStatusSetting" in D) {
        local setting=D.TestStatusSetting;
        try {
            setting.unlock();setting.set(message,true,false,false,true,false);setting.lock("Read-only diagnostic");
        }catch(e){setting.lock("Read-only diagnostic");::logWarning("[DCD] TEST_STATUS UI unavailable: "+e);}
    }
};
::DynamicCharacterDossier.TestRequests <- {};
::DynamicCharacterDossier.TestRequest <- function(target,field,name) {
    local D=::DynamicCharacterDossier;
    if("NativeBatch" in D && (D.NativeBatch.Running || D.NativeBatch.Requested || D.NativeBatch.ReloadRequested)) {
        D.TestStatus("Refused: finish or stop the native batch before requesting another test route.");return false;
    }
    if(D.Loading || !("World" in getroottable()) || !("Flags" in ::World) || ::World.Flags==null || !("CampaignEpoch" in D)) {
        D.TestStatus("Refused: open a disposable company before requesting a test.");return false;
    }
    local key=target+"."+field;
    if(field=="Battle" || field=="Memorial")foreach(existing,owner in D.TestRequests) {
        if(existing!=key && owner.Epoch==D.CampaignEpoch && owner.Flags==::World.Flags &&
            (owner.Field=="Battle" || owner.Field=="Memorial") && D[owner.Target][owner.Field]) {
            D.TestStatus("Refused: another test battle is already requested. Finish it or reload the before-test save first.");return false;
        }
    }
    D.TestRequests[key] <- {Target=target,Field=field,Epoch=D.CampaignEpoch,Flags=::World.Flags};
    D[target][field]=true;
    D.TestStatus("Requested: "+name+". Close settings and all menus; return to the world map.");return true;
};
::DynamicCharacterDossier.TestWorldReady <- function(state) {
    local D=::DynamicCharacterDossier,stale=[];
    foreach(key,owner in D.TestRequests) {
        if(owner.Epoch!=D.CampaignEpoch || owner.Flags!=::World.Flags) {
            D[owner.Target][owner.Field]=false;stale.push(key);
            D.TestStatus("Cancelled: the test request belongs to a different campaign or save.");
        }else if(!D[owner.Target][owner.Field])stale.push(key);
    }
    foreach(key in stale)delete D.TestRequests[key];
    // World.State forwards native members through WeakTableRef, but `in` does
    // not. Inspect the live backing table before checking modal readiness.
    if(typeof state=="instance" && state instanceof ::WeakTableRef) state=state.get();
    if(typeof state=="weakref")state=state.ref();
    if(state==null) return false;
    local callable=function(key) {try {return typeof state[key]=="function";}catch(e){return false;}};
    if(callable("isInputLocked") && state.isInputLocked()) return false;
    if(callable("isInLoadingScreen") && state.isInLoadingScreen()) return false;
    if("m" in state) {
        if("CombatProperties" in state.m && state.m.CombatProperties!=null)return false;
        if("MenuStack" in state.m && state.m.MenuStack!=null && state.m.MenuStack.hasBacksteps()) return false;
        if("WorldMenuScreen" in state.m && state.m.WorldMenuScreen!=null &&
            (state.m.WorldMenuScreen.isVisible() || state.m.WorldMenuScreen.isAnimating())) return false;
    }
    return true;
};
