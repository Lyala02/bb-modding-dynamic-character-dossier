// Native admission and public history operations. No saved callbacks or actors.
local D=::DynamicCharacterDossier;
D.CompanyHistory <- {
    Pending=[],Settlement=null,Busy=false,
    function reset(){this.Pending=[];this.Settlement=null;},
    function nativeLocation(){
        local row=::DynamicCharacterDossier.Recruitment.unknown();
        try{
            local tile=::World.State.getPlayer().getTile(),region=::World.State.getTileRegion(tile);
            row.X=tile.SquareCoords.X.tointeger();row.Y=tile.SquareCoords.Y.tointeger();
            if(region!=null && typeof region.Name=="string" && region.Name.len()<=80)row.Region=region.Name;
            local T=::Const.World.TerrainType;
            foreach(pair in [["Mountains","mountains"],["Swamp","marsh"],["Forest","forest"],["LeaveForest","forest"],["Snow","snow country"],["Hills","hills"],["Plains","open country"],["Steppe","steppe"],["Desert","desert"]])
                if(pair[0] in T && tile.Type==T[pair[0]])row.Terrain=pair[1];
        }catch(e){} // Unknown location stays unknown; never guess a nearby town.
        return row;
    },
    function hired(bro){
        local D=::DynamicCharacterDossier;if(!D.Characters.active(bro))return;
        local data=D.Characters.get(bro,true);
        if("Recruitment" in data && data.Recruitment!=null)return;
        local row=this.nativeLocation();
        if(this.Settlement!=null){row.Kind="settlement";row.SettlementID=this.Settlement.ID;row.Settlement=this.Settlement.Name;}
        D.Recruitment.validate(row);data.Recruitment <- row;
        if(this.Pending.len()>=256)throw "Recruitment receipt capacity exceeded";
        this.Pending.push({Actor=bro,Flags=bro.getFlags(),Data=data,World=::World.Flags,Epoch=D.CampaignEpoch});
    },
    function nativeRecruit(bro,event,title,text){
        local D=::DynamicCharacterDossier;if(!D.Characters.active(bro))return;
        local data=D.Characters.get(bro);
        if(!("Recruitment" in data) || data.Recruitment==null || data.Recruitment.Kind!="unknown")return;
        foreach(receipt in this.Pending)if(receipt.Actor==bro && receipt.Flags==bro.getFlags() && receipt.World==::World.Flags && receipt.Epoch==D.CampaignEpoch){
            local row=D.Store.copy(data.Recruitment);row.Kind="event";row.Event=event;row.Title=title;row.Text=text;row.Owner="native";
            D.Recruitment.validate(row);data.Recruitment=row;return;
        }
    },
    function complete(owner,handle,source){
        local D=::DynamicCharacterDossier,R=D.ExtensionRuntime,bro=R.writable(owner,handle);
        if(bro==null || !R.isReady())return false;
        D.Extensions.plain(source,["Event","Title","Text"],"invalid recruitment source");
        if(typeof source.Event!="string" || source.Event.find(owner+":")!=0)throw "Recruitment event must belong to its provider";
        local data=bro.m.DCDData;
        if(!("Recruitment" in data) || data.Recruitment==null)return false;
        local row=D.Store.copy(data.Recruitment);row.Kind="event";row.Event=source.Event;row.Title=source.Title;row.Text=source.Text;row.Owner=owner;
        D.Recruitment.validate(row);
        if(data.Recruitment.Kind=="event"){
            if(!D.Recruitment.same(row,data.Recruitment))throw "Recruitment provenance is immutable";
            return true;
        }
        if(data.Recruitment.Kind!="unknown")return false;
        foreach(receipt in this.Pending)if(receipt.Actor==bro && receipt.Flags==bro.getFlags() && receipt.Data==data
            && receipt.World==::World.Flags && receipt.Epoch==D.CampaignEpoch && R.writable(owner,handle)==bro){
            data.Recruitment=row;return true;
        }
        return false;
    },
    function departurePlan(owner,handle,outcome){
        local D=::DynamicCharacterDossier,R=D.ExtensionRuntime,bro=R.writable(owner,handle);
        if(this.Busy || bro==null || !R.isReady() || !D.Characters.alive(bro))return null;
        if(bro.isGuest() || bro.getFlags().get("IsPlayerCharacter")==true || bro.getSkills().hasSkill("trait.player"))return null;
        local data=D.Characters.capture(bro,true),day=D.Characters.day();
        // Validate story admission on a detached candidate before native removal.
        if(!D.Narrative.canRecordOutcomes(owner,data,[outcome],day))return null;
        D.Narrative.record(owner,data,outcome,day);
        data.FormerUID <- data.UID;data.OriginalDossierUID <- data.UID;data.Level <- bro.getLevel();
        data.Departure <- {Day=day,Kind="native_event",Event=outcome.Event,Outcome=outcome.Choice};
        local archive=D.FormerBrothers.current(),death=D.Memorials.current();
        if(D.FormerArchive.contains(archive,data.UID) || D.MemorialArchive.contains(death,data.UID))return null;
        data=D.FormerArchive.validateSnapshot(data);
        // Exercise the actual paged admission path on a copy, including sealing.
        local probe=D.Store.copy(archive);if(!D.FormerArchive.add(probe,data))return null;
        local fallen=[];foreach(row in ::World.Statistics.getFallen())fallen.push({Object=row,Signature=D.MemorialArchive.signature(row)});
        return {Actor=bro,Flags=bro.getFlags(),Data=bro.m.DCDData,UID=data.UID,Snapshot=data,Fallen=fallen,Statistics=::World.Statistics,
            Archive=archive,Death=death,World=::World.Flags,Epoch=D.CampaignEpoch,State=D.Characters.unwrap(::World.State),
            Roster=D.Characters.rosterOwner(::World.getPlayerRoster())};
    },
    function current(plan,removed=false){
        local D=::DynamicCharacterDossier;
        return D.ExtensionRuntime.isReady() && plan.World==::World.Flags && plan.Epoch==D.CampaignEpoch
            && plan.State==D.Characters.unwrap(::World.State) && plan.Statistics==::World.Statistics
            && (removed || (plan.Flags==plan.Actor.getFlags() && plan.Data==plan.Actor.m.DCDData))
            && D.Characters.sameRosterOwner(plan.Roster,D.Characters.rosterOwner(::World.getPlayerRoster()))
            && plan.Archive==D.FormerBrothers.current() && plan.Death==D.Memorials.current();
    },
    function depart(owner,handle,outcome,operation){
        if(typeof operation!="function")throw "Departure needs one immediate native operation";
        local D=::DynamicCharacterDossier,plan=this.departurePlan(owner,handle,outcome);if(plan==null)return false;
        this.Busy=true;
        try{
            if(!this.current(plan))throw "Departure campaign changed before native operation";
            operation();
            if(!this.current(plan,true) || D.Characters.active(plan.Actor)
                || D.MemorialArchive.contains(plan.Death,plan.UID))throw "Native departure was not verified";
            local fallen=::World.Statistics.getFallen();if(fallen.len()!=plan.Fallen.len())throw "Departure changed the native obituary";
            foreach(i,row in fallen)if(row!=plan.Fallen[i].Object || !D.MemorialArchive.sameRow(row,plan.Fallen[i].Signature))throw "Departure changed the native obituary";
            if(!D.FormerArchive.add(plan.Archive,plan.Snapshot))throw "Departure archive admission failed";
            this.Busy=false;return true;
        }catch(e){this.Busy=false;throw e;}
    }
};
local runtime=D.CompanyHistory,oldFacade=D.ExtensionRuntime.facade;
D.ExtensionRuntime.facade=function(owner,version=1){
    local result=oldFacade.call(this,owner,version),cap=result.hasCapability;
    result.hasCapability=function(id){return cap(id) || ["recruitment_origin_v1","observed_departure_v1"].find(id)!=null;};
    result.completeRecruitmentSource <- function(handle,source){return runtime.complete(owner,handle,source);};
    result.canObserveDeparture <- function(handle,outcome){return runtime.departurePlan(owner,handle,outcome)!=null;};
    result.observeDeparture <- function(handle,outcome,operation){return runtime.depart(owner,handle,outcome,operation);};
    return result;
};
D.MH.hook("scripts/entity/tactical/player",function(q){
    q.onHired=@(__original) function(){local result=__original();::DynamicCharacterDossier.CompanyHistory.hired(this);return result;};
});
D.MH.hook("scripts/ui/screens/world/modules/world_town_screen/town_hire_dialog_module",function(q){
    q.onHireRosterEntry=@(__original) function(entityID){
        local H=::DynamicCharacterDossier.CompanyHistory,previous=H.Settlement;H.Settlement=null;
        foreach(town in ::World.EntityManager.getSettlements())if(town.getID()==this.m.RosterID){H.Settlement={ID=town.getID(),Name=town.getName()};break;}
        try{local result=__original(entityID);H.Settlement=previous;return result;}catch(e){H.Settlement=previous;throw e;}
    };
});
D.MH.hook("scripts/states/world_state",function(q){
    q.onUpdate=@(__original) function(){local result=__original();::DynamicCharacterDossier.CompanyHistory.Pending=[];return result;};
    q.onInit=@(__original) function(){::DynamicCharacterDossier.CompanyHistory.reset();return __original();};
    q.onDeserialize=@(__original) function(input){::DynamicCharacterDossier.CompanyHistory.reset();return __original(input);};
});
D.MH.hookTree("scripts/scenarios/world/starting_scenario",function(q){
    q.onSpawnAssets=@(__original) function(){
        local result=__original(),D=::DynamicCharacterDossier;
        // This native callback creates the company's starting assets. It is not
        // a day-one/nearest-town heuristic and never runs as save migration.
        foreach(bro in ::World.getPlayerRoster().getAll())if(D.Characters.active(bro)){
            local data=D.Characters.get(bro,true);
            if(data.Recruitment==null || data.Recruitment.Kind=="unknown"){
                local row=D.CompanyHistory.nativeLocation();row.Kind="starting_company";D.Recruitment.validate(row);data.Recruitment=row;
            }
        }
        return result;
    };
});
