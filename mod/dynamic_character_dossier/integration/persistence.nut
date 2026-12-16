local D=::DynamicCharacterDossier;
D.Persistence <- {
    RewardAnchor="DCD.MythicPerkAwarded",
    preflightCampaign = function() {
        local D=::DynamicCharacterDossier;
        // C++ can log an onSerialize exception and return after touching disk.
        // Use the same owned-data checks before native file I/O begins.
        D.Characters.ensureRoster();
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=D.Characters.unwrap(bro);
            local flags=bro.getFlags(),data=D.Characters.get(bro);
            this.validateLiving(data,flags.get("DCD.UID"));
            this.validateRewardAnchor(flags,data);
        }
        local memorial=D.Memorials.current(),former=D.FormerBrothers.current();
        D.ArchiveStorage.verifyDistinct(memorial,former);
        D.ArchiveStorage.pack(memorial,"memorial");
        D.ArchiveStorage.pack(former,"former");
    },
    validateLiving = function(data,uid) {
        local D=::DynamicCharacterDossier;
        D.Store.validateSaved(data,uid);
        // Archived projections legitimately omit these live tracking fields.
        // Every living envelope has owned them since the first actor schema.
        foreach(key in ["JoinedDay","TrackingDay","Imported","LastCompletedBattles","AuthoredKeys","FirstKill","NotableKill"])
            if(!(key in data))throw "Saved living dossier is missing its tracking field "+key;
        if(data.NotableKill!=null && !("xp" in data.NotableKill))throw "Saved living dossier is missing its kill strength";
        if("Records" in D)D.Records.validate(data);
        if("Distinctions" in D)D.Distinctions.validate(data);
        return data;
    },
    validateRewardAnchor = function(flags,data) {
        if(!flags.has(this.RewardAnchor))return false;
        local anchor=flags.get(this.RewardAnchor);
        if(typeof anchor!="bool" || !anchor)throw "Invalid native mythical perk reward anchor";
        if(data==null || !("Distinctions" in data) || !("PerkAwarded" in data.Distinctions)
            || data.Distinctions.PerkAwarded!=true)throw "Mythical perk reward anchor is missing its saved ledger";
        ::DynamicCharacterDossier.Distinctions.validate(data);
        return true;
    },
    clearPendingFlags = function() {
        // Installed MSU clears staged serialization flags after a successful
        // world save. An exception bypasses that tail and needs the same cleanup.
        try {
            if("MSU" in getroottable() && "System" in ::MSU && "Serialization" in ::MSU.System)
                ::MSU.System.Serialization.clearFlags();
        } catch(e) {::logWarning("[DCD] SAVE staged-flag cleanup failed: "+e);}
    }
};
D.MH.hook("scripts/entity/tactical/player", function(q) {
    q.onHired = @(__original) function() {
        __original();
        if (::DynamicCharacterDossier.Characters.active(this)) ::DynamicCharacterDossier.Characters.get(this,true);
    };
    q.onSerialize = @(__original) function(out) {
        local D=::DynamicCharacterDossier;
        try {
            if (D.Characters.active(this)) {
                local data=D.Characters.get(this),flags=this.getFlags();
                D.Persistence.validateLiving(data,flags.get("DCD.UID"));
                D.Persistence.validateRewardAnchor(flags,data);
                D.Mod.Serialization.flagSerialize("Dossier",data,flags);
                if("m" in flags && flags.m.len()>65535) throw "Character dossier exceeds native flag capacity; refusing a truncated save";
                if(D.TestMode && "m" in flags) {
                    local facts=0;foreach(choices in data.Narrative)facts+=choices.len();
                    ::logInfo("[DCD] GROWTH uid="+data.UID+" history="+data.History.len()+" cap="+D.Store.HistoryLimit+" facts="+facts+" medals="+data.Milestones.len()+" native_flags="+flags.m.len());
                }
            }
            __original(out);
        } catch(e) {D.Persistence.clearPendingFlags();throw e;}
    };
    q.onDeserialize = @(__original) function(input) {
        local D=::DynamicCharacterDossier;
        this.m.DCDData <- null;
        this.m.DCDEpisode <- null;
        this.m.DCDUIPayloadLogged <- false;
        local priorLoading=D.Loading;
        D.Loading=true;
        try { __original(input); } catch(e) { D.Loading=priorLoading; throw e; }
        D.Loading=priorLoading;
        local flags=this.getFlags();
        local restored=D.ArchiveStorage.deserializeFlags("Dossier",flags);
        if(restored!=null && !flags.has("DCD.UID")) throw "Saved dossier is missing its character UID";
        if (flags.has("DCD.UID")) {
            if(typeof flags.get("DCD.UID")!="integer" || flags.get("DCD.UID")<=0) throw "Invalid saved dossier UID";
            local data=restored;
            if (data != null) {
                if(typeof data!="table" || !("UID" in data) || typeof data.UID!="integer" || data.UID!=flags.get("DCD.UID")
                    || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=D.Store.Schema)
                    throw "Invalid saved dossier schema or identity";
                D.Persistence.validateLiving(data,flags.get("DCD.UID"));
                local validated=D.Store.restore(data,flags.getAsInt("DCD.UID"));
                D.Persistence.validateRewardAnchor(flags,validated);
                this.m.DCDData = validated;
                ::logInfo("[DCD] RESTORED uid=" + data.UID + " history=" + data.History.len() + " battles=" + data.Counters.battles + " kills=" + data.Counters.kills);
            }
            else {
                D.Persistence.validateRewardAnchor(flags,null);
                throw "Saved dossier is missing its history envelope; start a new campaign";
            }
        }
        else D.Persistence.validateRewardAnchor(flags,null);
    };
});
D.MH.hook("scripts/states/world_state", function(q) {
    q.onSerialize = @(__original) function(out) {
        try {
            ::DynamicCharacterDossier.Characters.ensureRoster(); // Allocate IDs before world flags are written.
            __original(out);
            ::DynamicCharacterDossier.Characters.logRoster("SAVE");
            ::logInfo("[DCD] SAVED active=" + ::World.getPlayerRoster().getSize());
        } catch(e) {::DynamicCharacterDossier.Persistence.clearPendingFlags();throw e;}
    };
    q.onDeserialize = @(__original) function(input) {
        local D=::DynamicCharacterDossier;
        local priorLoading=D.Loading;
        D.Loading=true;
        try { __original(input); } catch(e) { D.Loading=priorLoading; throw e; }
        D.Loading=priorLoading;
        if("TestMemorial" in D) D.TestMemorial.validateArchive();
        D.Characters.ensureRoster();
        D.Characters.logRoster("LOAD");
        ::logInfo("[DCD] LOADED active=" + ::World.getPlayerRoster().getSize());
    };
});
