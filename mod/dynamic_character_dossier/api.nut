// API v1. Callers receive copies and never access actor-owned internal state.
// Native death callbacks still need Characters.get/capture before roster removal.
// Reject dead public targets before those internal reads can reconcile any facts.
local livingActor=function(bro) {
    if("Loading" in ::DynamicCharacterDossier && ::DynamicCharacterDossier.Loading)
        throw "Dossier API is unavailable while the campaign is loading";
    local actor=::DynamicCharacterDossier.Characters.unwrap(bro),isAlive=null;
    // Resolve inherited native members as well as own slots. Narrow offline
    // facades may omit isAlive; real native company actors provide it.
    if(actor!=null)try{isAlive=actor.isAlive;}catch(e){}
    if(typeof isAlive=="function" && !isAlive.call(actor))throw "Dossier API requires a living company brother";
    return actor;
};
::Dossier <- {
    APIVersion = 1,
    getExtension = function(owner,version=1) { return ::DynamicCharacterDossier.ExtensionRuntime.facade(owner,version); },
    hasCapability = function(id) {
        if(id=="native_batch_observer_v1") {
            local D=::DynamicCharacterDossier;
            return "TestMode" in D && D.TestMode && "NativeBatchConfig" in D && D.NativeBatchConfig.Enabled && "NativeBatch" in D;
        }
        return typeof id=="string" && ["builtin_eligibility_v1","builtin_progress_v1","vanilla_memories_v1","extension_interface_v1"].find(id)!=null;
    },
    reportTestObservation = function(check,status,detail) {
        if(!this.hasCapability("native_batch_observer_v1"))return false;
        if(typeof check!="string" || typeof status!="string" || typeof detail!="string")throw "Invalid native test observation";
        ::DynamicCharacterDossier.NativeBatch.receipt(check,status,detail);
        return true;
    },
    getEligibility = function(bro,id) {
        local D=::DynamicCharacterDossier;
        return D.BuiltinQueries.eligibility(D.Characters.get(livingActor(bro)),id);
    },
    getProgress = function(bro,id) {
        local D=::DynamicCharacterDossier,actor=livingActor(bro);
        return D.BuiltinQueries.progress(D.Characters.get(actor),::Math.max(0,actor.getDaysWithCompany()),id);
    },
    get = function(bro) { return ::DynamicCharacterDossier.Characters.snapshot(livingActor(bro)); },
    record = function(bro, type, data, options=null) {
        local D=::DynamicCharacterDossier;
        bro=livingActor(bro);
        local written=D.Store.record(D.Characters.get(bro),type,data,D.Characters.day(),options)!=null;
        if(written) ::logInfo("[DCD] RECORD uid=" + D.Characters.uid(bro) + " type=" + type);
        return written;
    },
    increment = function(bro, metric, amount=1) {
        if (metric=="kills" || metric=="battles" || metric=="arena_victories") throw "Kills, battles and arena wins are native authoritative totals";
        return ::DynamicCharacterDossier.Store.increment(::DynamicCharacterDossier.Characters.get(livingActor(bro)),metric,amount);
    },
    has = function(bro, event, choice=null) { return ::DynamicCharacterDossier.Store.has(::DynamicCharacterDossier.Characters.get(livingActor(bro)),event,choice); },
    count = function(bro, type) { return ::DynamicCharacterDossier.Store.count(::DynamicCharacterDossier.Characters.get(livingActor(bro)),type); },
    getCounter = function(bro,metric) {
        local c=::DynamicCharacterDossier.Characters.get(livingActor(bro)).Counters;
        if (!(metric in c)) throw "Unknown dossier counter";
        return c[metric];
    },
    hasMilestone = function(bro,id) { return ::DynamicCharacterDossier.Milestones.has(::DynamicCharacterDossier.Characters.get(livingActor(bro)),id); },
    getMilestones = function(bro) { return ::DynamicCharacterDossier.Milestones.list(::DynamicCharacterDossier.Characters.get(livingActor(bro))); },
    getHighestMilestoneInFamily = function(bro,family) {
        local result=null;
        foreach(m in this.getMilestones(bro)) if(m.ProgressionFamily==family && (result==null || m.Rank>result.Rank)) result=m;
        return result;
    },
    addMilestone = function(bro,id,data=null) {
        local D=::DynamicCharacterDossier;
        local definition=D.Milestones.definition(id);
        if(id=="beyond_the_last_tale")throw "Beyond the Last Tale requires DCD story-opportunity authority";
        if(definition!=null && "extensionOwner" in definition)
            throw "Extension milestones require their owner's qualified extension progress";
        local awarded=D.Milestones.award(D.Characters.get(livingActor(bro)),id,D.Characters.day(),"explicit",data);
        // External attestations may arrive after today's settled roster tick.
        // A future world boundary applies rewards; this API never grants them.
        if(awarded && "DistinctionRuntime" in D)D.DistinctionRuntime.Pending=true;
        return awarded;
    }
};
