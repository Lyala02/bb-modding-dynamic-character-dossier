// Owner-bound public admission. Revalidate after all native date/actor reads.
local D=::DynamicCharacterDossier,R=D.ExtensionRuntime;
R.narrativeWrite <- function(owner,handle,operation) {
    local actor=this.writable(owner,handle);if(actor==null)return false;
    local D=::DynamicCharacterDossier,epoch=D.CampaignEpoch,flags=::World.Flags,data=actor.m.DCDData,day=D.Characters.day();
    if(this.writable(owner,handle)!=actor || !this.isReady() || D.CampaignEpoch!=epoch
        || ::World.Flags!=flags || actor.m.DCDData!=data)return false;
    local runtime=this;
    local current=function(){return runtime.writable(owner,handle)==actor && runtime.isReady() && D.CampaignEpoch==epoch
        && ::World.Flags==flags && actor.m.DCDData==data;};
    local pinned={has=function(key){if(!current())throw "Narrative campaign changed";local value=flags.has(key);if(!current())throw "Narrative campaign changed";return value;},
        get=function(key){if(!current())throw "Narrative campaign changed";local value=flags.get(key);if(!current())throw "Narrative campaign changed";return value;},
        set=function(key,value){if(!current())throw "Narrative campaign changed";flags.set(key,value);if(!current())throw "Narrative campaign changed after native flag write";}};
    return operation(data,day,pinned);
};
local baseFacade=R.facade;
R.facade=function(owner,version=1) {
    local result=baseFacade.call(this,owner,version),runtime=this,baseCapability=result.hasCapability;
    result.hasCapability=function(id){return baseCapability(id) || ["narrative_preflight_v1","narrative_outcomes_v1","qualified_story_distinctions_v1","last_tale_opportunity_v1","archived_narrative_v1"].find(id)!=null;};
    result.registerStoryDistinction <- function(id,definition){return ::DynamicCharacterDossier.Narrative.register(owner,id,definition);};
    result.canRecordOutcomes <- function(handle,outcomes){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.Narrative.canRecordOutcomes(owner,data,outcomes,day);});};
    result.recordOutcome <- function(handle,outcome){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.Narrative.record(owner,data,outcome,day);});};
    result.awardStoryDistinction <- function(handle,id,proof){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.Narrative.award(owner,data,id,proof,day);});};
    result.getOutcomes <- function(handle){local actor=runtime.resolve(owner,handle);if(actor==null)return null;
        local rows=[];foreach(row in ::DynamicCharacterDossier.Narrative.validateSaved(actor.m.DCDData).Outcomes)if(row.Owner==owner)rows.push(::DynamicCharacterDossier.Store.copy(row));return rows;};
    result.getArchivedNarrative <- function(kind,uid){local D=::DynamicCharacterDossier,E=D.Extensions;
        if(["memorial","former"].find(kind)==null)throw "Unknown narrative archive kind";E.integer(uid,1,D.Store.Maximum,"archive UID");
        if(!runtime.isReady())return null;local flags=::World.Flags,epoch=D.CampaignEpoch;
        local archive=kind=="memorial" ? D.Memorials.current() : D.FormerBrothers.current();
        local data=D.ArchivePages.get(archive,uid);
        if(data==null || !runtime.isReady() || ::World.Flags!=flags || D.CampaignEpoch!=epoch)return null;
        local rows=[];if("StoryData" in data)foreach(row in D.Narrative.validateSaved(data).Outcomes)if(row.Owner==owner)rows.push(D.Store.copy(row));
        return {UID=uid,Kind=kind,Name=data.Name,Day=kind=="memorial" ? data.Death.Day : data.Departure.Day,Outcomes=rows};};
    result.getLastTaleOpportunity <- function(handle){local row=runtime.narrativeWrite(owner,handle,function(data,day,flags){
        local row=::DynamicCharacterDossier.LastTale.read(flags);row.Eligible <- ::DynamicCharacterDossier.LastTale.eligible(data);return row;});return typeof row=="table" ? row : null;};
    result.claimLastTale <- function(handle,instance){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.LastTale.claim(owner,data,flags,instance,day);});};
    result.finishLastTale <- function(handle,instance,result,proof){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.LastTale.finish(owner,data,flags,instance,result,proof,day);});};
    return result;
};
local baseTick=R.tick;
R.tick=function() {
    local result=baseTick.call(this),D=::DynamicCharacterDossier;
    if(!this.isReady())return result;
    local flags=::World.Flags,epoch=D.CampaignEpoch,claim=D.LastTale.read(flags);if(claim.Status!="claimed")return result;
    local present=false;foreach(actor in ::World.getPlayerRoster().getAll())
        if(D.Characters.alive(actor) && D.Characters.savedUID(actor.getFlags())==claim.UID)present=true;
    if(!present && this.isReady() && D.CampaignEpoch==epoch && ::World.Flags==flags){claim.Status="lost";D.LastTale.write(flags,claim);}
    return result;
};
