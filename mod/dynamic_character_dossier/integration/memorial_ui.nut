// Extend native row payloads only. The archive, not browser input, owns history.
::DynamicCharacterDossier.MH.hook("scripts/ui/screens/world/world_obituary_screen",function(q){
    local clearOpen=function(screen) {
        screen.m.DCDMemorialOpen <- false;screen.m.DCDPendingOpen <- null;screen.m.DCDOpenIdentity <- null;
    };
    local screenReady=function(screen) {
        try {return ::DynamicCharacterDossier.Personalization.ready() && screen.m.JSHandle!=null && screen.isVisible();}
        catch(e) {return false;}
    };
    local clearSearch=function(screen) {screen.m.DCDArchiveSearchOpen <- null;};
    local searchMatches=function(screen,data) {
        local D=::DynamicCharacterDossier,identity="DCDArchiveSearchOpen" in screen.m ? screen.m.DCDArchiveSearchOpen : null;
        return typeof identity=="table" && typeof data=="table" && screenReady(screen) && identity.Handle==screen.m.JSHandle
            && identity.epoch==D.CampaignEpoch && identity.memorialEpoch==D.MemorialEpoch
            && "epoch" in data && data.epoch==identity.epoch && "memorialEpoch" in data && data.memorialEpoch==identity.memorialEpoch
            && "openID" in data && data.openID==identity.openID;
    };
    local currentOpen=function(screen,identity) {
        local D=::DynamicCharacterDossier;
        return typeof identity=="table" && screenReady(screen) && identity.Handle==screen.m.JSHandle
            && identity.Campaign==D.CampaignEpoch && identity.epoch==(identity.kind=="former" ? D.CampaignEpoch : D.MemorialEpoch);
    };
    local matches=function(identity,data) {
        if(typeof identity!="table" || typeof data!="table")return false;
        foreach(key in ["kind","uid","epoch","requestId","openToken"])if(!(key in data) || data[key]!=identity[key])return false;
        return true;
    };
    local selectView=function(screen,view,data,kind) {
        local D=::DynamicCharacterDossier,token="DCDOpenToken" in screen.m ? screen.m.DCDOpenToken : 0;
        if(typeof token!="integer" || token<0 || token>=2147483647)throw "Archive open identity exhausted";
        screen.m.DCDOpenToken <- token+1;view.OpenToken <- token+1;
        view.RequestId <- "requestId" in data ? data.requestId.tointeger() : 0;
        screen.m.DCDPendingOpen <- {kind=kind,uid=data.uid.tointeger(),epoch=data.epoch.tointeger(),requestId=view.RequestId,
            openToken=token+1,Handle=screen.m.JSHandle,Campaign=D.CampaignEpoch};
    };
    q.convertFallenToUIData = @(__original) function() {
        local result=__original(),D=::DynamicCharacterDossier;
        if(!D.Personalization.ready()) return result;
        local a=D.Memorials.current(),rows=[];
        foreach(index,row in result.Fallen) {
            local copy=clone row,uid=D.MemorialArchive.rowUID(a,index,row);
            if(uid!=null) {copy.DCDMemorialUID <- uid;copy.DCDMemorialEpoch <- D.MemorialEpoch;}
            rows.push(copy);
        }
        result.Fallen=rows;
        result.dcdArchiveEpoch <- D.CampaignEpoch;
        result.dcdMemorialEpoch <- D.MemorialEpoch;
        return result;
    };
    q.onDCDMemorialRequest <- function(data) {
        local D=::DynamicCharacterDossier;
        if(!screenReady(this) || typeof data!="table" || !("uid" in data) || !("epoch" in data)
            || !D.Personalization.integral(data.uid,1) || !D.Personalization.integral(data.epoch)) return null;
        if("requestId" in data && !D.Personalization.integral(data.requestId,1)) return null;
        local view=D.Memorials.view(data.uid.tointeger(),data.epoch.tointeger());
        if(view!=null) {
            view.PersonalDetails <- D.Personalization.details(view,view);
            if("PersonalRecords" in view) delete view.PersonalRecords;
            selectView(this,view,data,"fallen");
        }
        return view;
    };
    q.onDCDQueryFormerPage <- function(data) {
        local D=::DynamicCharacterDossier;
        if(!screenReady(this) || typeof data!="table") return null;
        foreach(key in ["epoch","offset","limit","requestId"])
            if(!(key in data) || !D.Personalization.integral(data[key],key=="limit" || key=="requestId" ? 1 : 0)) return null;
        if(data.epoch!=D.CampaignEpoch || data.limit>50) return null;
        local a=D.FormerBrothers.current(),total=D.ArchivePages.count(a);
        return {Success=true,Epoch=D.CampaignEpoch,RequestId=data.requestId.tointeger(),Offset=data.offset.tointeger(),
            Limit=data.limit.tointeger(),Total=total,Rows=D.ArchivePages.summaries(a,data.offset.tointeger(),data.limit.tointeger())};
    };
    q.onDCDArchiveSearchOpened <- function(data) {
        local D=::DynamicCharacterDossier;
        if(!screenReady(this) || typeof data!="table")return;
        foreach(key in ["epoch","memorialEpoch","openID"])if(!(key in data) || !D.Personalization.integral(data[key],key=="openID" ? 1 : 0))return;
        if(data.epoch!=D.CampaignEpoch || data.memorialEpoch!=D.MemorialEpoch)return;
        local previous="DCDArchiveSearchLastID" in this.m ? this.m.DCDArchiveSearchLastID : 0;
        if(data.openID<=previous)return;
        this.m.DCDArchiveSearchLastID <- data.openID.tointeger();
        this.m.DCDArchiveSearchOpen <- {Handle=this.m.JSHandle,epoch=data.epoch.tointeger(),memorialEpoch=data.memorialEpoch.tointeger(),openID=data.openID.tointeger()};
    };
    q.onDCDArchiveSearchClosed <- function(data) {if(searchMatches(this,data))clearSearch(this);};
    q.onDCDArchiveSearchMenu <- function(data) {
        if(!searchMatches(this,data) || !("open" in data) || typeof data.open!="bool" || !("menuRevision" in data)
            || !::DynamicCharacterDossier.Personalization.integral(data.menuRevision,1))return;
        foreach(key,value in data)if(["epoch","memorialEpoch","openID","menuRevision","open"].find(key)==null)return;
        local identity=this.m.DCDArchiveSearchOpen,previous="MenuRevision" in identity ? identity.MenuRevision : 0;
        if(data.menuRevision<=previous)return;
        identity.MenuRevision <- data.menuRevision.tointeger();
        this.m.DCDArchiveSearchOpen.MenuOpen <- data.open;
    };
    q.onDCDQueryArchiveSearch <- function(data) {
        local D=::DynamicCharacterDossier;
        if(!screenReady(this) || typeof data!="table")return null;
        foreach(key,value in data)if(["epoch","memorialEpoch","requestId","revision","query","scope","sort","offset","limit"].find(key)==null)return null;
        foreach(key in ["epoch","memorialEpoch","requestId","revision","offset","limit"])
            if(!(key in data) || !D.Personalization.integral(data[key],key=="requestId" || key=="limit" ? 1 : 0))return null;
        if(data.epoch!=D.CampaignEpoch || data.memorialEpoch!=D.MemorialEpoch || data.limit>50
            || !("query" in data) || D.ArchiveSearch.queryText(data.query)==null || !("scope" in data) || D.ArchiveSearch.scopes.find(data.scope)==null
            || !("sort" in data) || D.ArchiveSearch.sorts.find(data.sort)==null)return null;
        local result=D.ArchiveSearch.page(D.FormerBrothers.current(),D.Memorials.current(),::World.Statistics.getFallen(),
            data.query,data.scope,data.sort,data.offset.tointeger(),data.limit.tointeger());
        result.Success <- true;result.Epoch <- D.CampaignEpoch;result.MemorialEpoch <- D.MemorialEpoch;
        result.RequestId <- data.requestId.tointeger();result.Revision <- data.revision.tointeger();return result;
    };
    q.onDCDQueryFormer <- function(data) {
        local D=::DynamicCharacterDossier;
        if(!screenReady(this) || typeof data!="table" || !("uid" in data) || !("epoch" in data)
            || !("requestId" in data) || !D.Personalization.integral(data.uid,1)
            || !D.Personalization.integral(data.epoch) || !D.Personalization.integral(data.requestId,1)) return null;
        local view=D.FormerBrothers.view(data.uid.tointeger(),data.epoch.tointeger());
        if(view!=null) {
            view.PersonalDetails <- D.Personalization.details(view,view);
            if("PersonalRecords" in view) delete view.PersonalRecords;
            selectView(this,view,data,"former");
        }
        return view;
    };
    q.onDCDMemorialOpened <- function(data) {
        if(!("DCDPendingOpen" in this.m) || this.m.DCDPendingOpen==null || typeof data!="table") return;
        local pending=this.m.DCDPendingOpen;
        if(!matches(pending,data) || !currentOpen(this,pending)) return;
        this.m.DCDMemorialOpen <- true;this.m.DCDOpenIdentity <- pending;this.m.DCDPendingOpen=null;
    };
    q.onDCDMemorialClosed <- function(data=null) {
        local identity="DCDOpenIdentity" in this.m && this.m.DCDOpenIdentity!=null ? this.m.DCDOpenIdentity
            : "DCDPendingOpen" in this.m ? this.m.DCDPendingOpen : null;
        if(matches(identity,data) && currentOpen(this,identity))clearOpen(this);
    };
    q.onClose = @(__original) function() {
        if("DCDMemorialOpen" in this.m && this.m.DCDMemorialOpen && "DCDOpenIdentity" in this.m && currentOpen(this,this.m.DCDOpenIdentity)) {
            clearOpen(this);
            this.m.JSHandle.asyncCall("closeDCDMemorial",null);
        } else if("DCDArchiveSearchOpen" in this.m && searchMatches(this,this.m.DCDArchiveSearchOpen)) {
            local identity=this.m.DCDArchiveSearchOpen;
            if("MenuOpen" in identity && identity.MenuOpen) {
                identity.MenuOpen=false;this.m.JSHandle.asyncCall("closeDCDArchiveSearchMenu",{epoch=identity.epoch,memorialEpoch=identity.memorialEpoch,
                    openID=identity.openID,menuRevision=identity.MenuRevision});
            } else {clearSearch(this);this.m.JSHandle.asyncCall("closeDCDArchiveSearch",null);}
        } else {clearOpen(this);clearSearch(this);return __original();}
    };
    q.hide = @(__original) function(animation=false) {clearOpen(this);clearSearch(this);return __original(animation);};
    q.onScreenHidden = @(__original) function() {clearOpen(this);clearSearch(this);return __original();};
    q.onScreenDisconnected = @(__original) function() {clearOpen(this);clearSearch(this);this.m.DCDArchiveSearchLastID <- 0;return __original();};
});
// Native Escape calls world_state.toggleMenuScreen, whose obituary backstep
// hides the entire screen directly. Keep that exact native stack entry intact,
// while letting a mounted DCD child consume one Back level before it is popped.
::DynamicCharacterDossier.MH.hook("scripts/states/world_state",function(q) {
    local top=function(stack) {
        try {return stack!=null && typeof stack.m.Stack=="array" && stack.m.Stack.len()>0 ? stack.m.Stack.top() : null;}
        catch(e) {return null;}
    };
    q.topbar_options_module_onObituaryButtonClicked = @(__original) function() {
        local D=::DynamicCharacterDossier,stack=this.m.MenuStack,before=top(stack),result=__original();
        local screen=this.m.ObituaryScreen,after=top(stack);
        if(before==null && after!=null && stack.m.Stack.len()==1 && this.m.MenuStack==stack && screen!=null && screen.m.JSHandle!=null)
            this.m.DCDObituaryBackstep <- {Stack=stack,Backstep=after,Screen=screen,Handle=screen.m.JSHandle,Campaign=D.CampaignEpoch};
        return result;
    };
    q.toggleMenuScreen = @(__original) function() {
        local D=::DynamicCharacterDossier,consume=false,screen=null;
        try {
            local owner="DCDObituaryBackstep" in this.m ? this.m.DCDObituaryBackstep : null;
            screen=this.m.ObituaryScreen;
            if(typeof owner=="table" && D.Personalization.ready() && D.Characters.unwrap(::World.State)==this
                && owner.Campaign==D.CampaignEpoch && this.m.MenuStack==owner.Stack && top(owner.Stack)==owner.Backstep
                && owner.Stack.isAllowingCancel() && screen==owner.Screen && screen!=null && screen.m.JSHandle==owner.Handle
                && screen.m.JSHandle!=null && screen.isVisible() && !screen.isAnimating()
                && (owner.Backstep.backstepValidationCallback==null || owner.Backstep.backstepValidationCallback())) {
                local identity="DCDOpenIdentity" in screen.m ? screen.m.DCDOpenIdentity : null;
                consume="DCDMemorialOpen" in screen.m && screen.m.DCDMemorialOpen && typeof identity=="table"
                    && identity.Handle==screen.m.JSHandle && identity.Campaign==D.CampaignEpoch
                    && identity.epoch==(identity.kind=="former" ? D.CampaignEpoch : D.MemorialEpoch);
                if(!consume) {
                    identity="DCDArchiveSearchOpen" in screen.m ? screen.m.DCDArchiveSearchOpen : null;
                    consume=typeof identity=="table" && identity.Handle==screen.m.JSHandle && identity.epoch==D.CampaignEpoch
                        && identity.memorialEpoch==D.MemorialEpoch;
                }
            }
        } catch(e) {consume=false;}
        if(consume) {screen.onClose();return true;}
        return __original();
    };
});
::Hooks.registerJS("ui/mods/dynamic_character_dossier/memorial.js");
::Hooks.registerJS("ui/mods/dynamic_character_dossier/archive_search.js");
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/archive_search.css");
