::DynamicCharacterDossier.Characters <- {
    // Native topbar datasource sends currentTime.Days directly as `day`.
    day = function() { return ::World.getTime().Days; },
    unwrap = function(bro) {
        if(typeof bro == "instance" && bro instanceof ::WeakTableRef) bro=bro.get();
        return typeof bro == "weakref" ? bro.ref() : bro;
    },
    rosterOwner = function(roster) {
        roster=this.unwrap(roster);
        local native=typeof roster=="instance";
        if(!native && typeof roster!="table")return null;
        // Native instances are fresh facades, not roster identities. Their
        // binding tables are shared templates; also retain the player getter.
        // Campaign and exact actor membership checks remain with each caller.
        if("__getTable" in roster || "__setTable" in roster) {
            if(!("__getTable" in roster) || !("__setTable" in roster)
                || typeof roster.__getTable!="table" || typeof roster.__setTable!="table")return null;
            if(native && !this.callable(::World,"getPlayerRoster"))return null;
            return {Read=roster.__getTable,Write=roster.__setTable,Getter=native ? ::World.getPlayerRoster : null};
        }
        if(native)return null;
        return {Read=roster,Write=roster,Getter=null};
    },
    sameRosterOwner = function(a,b) {
        return a!=null && b!=null && "Getter" in a && "Getter" in b
            && a.Read==b.Read && a.Write==b.Write && a.Getter==b.Getter;
    },
    callable = function(owner,key) {
        // Native scripts inherit through table delegates. `in` only tests own
        // slots and WeakTableRef does not forward it; member lookup does.
        try {return owner!=null && typeof owner[key]=="function";} catch(e) {return false;}
    },
    alive = function(bro) {
        bro=this.unwrap(bro);
        try {return this.callable(bro,"isAlive") && bro.isAlive();} catch(e) {return false;}
    },
    active = function(bro) {
        bro=this.unwrap(bro);
        if (bro == null || !this.callable(bro,"getBackground") || !("Flags" in ::World) || ::World.Flags == null || !("State" in ::World) || this.unwrap(::World.State) == null) return false;
        // Runtime IDs may be reused after removal or rollback. Membership belongs
        // to this exact native actor, including native weak-reference wrappers.
        foreach(b in ::World.getPlayerRoster().getAll()) if (this.unwrap(b) == bro) return true;
        return false;
    },
    resolveSelection = function(entityID, dossierUID) {
        local brother = null;
        foreach(candidate in ::World.getPlayerRoster().getAll()) {
            candidate = this.unwrap(candidate);
            if(candidate == null || candidate.getID() != entityID
                || candidate.getFlags().getAsInt("DCD.UID") != dossierUID) continue;
            if(brother != null) return {Brother=null, Ambiguous=true};
            brother = candidate;
        }
        if(brother == null || !this.alive(brother)
            || this.unwrap(::Tactical.getEntityByID(entityID.tointeger())) != brother)
            return {Brother=null, Ambiguous=false};
        return {Brother=brother, Ambiguous=false};
    },
    savedUID = function(flags,key="DCD.UID",allocator=false) {
        if(!flags.has(key)) return 0;
        local value=flags.get(key);
        if(typeof value!="integer" || value<(allocator ? 0 : 1) || value>2147483647) throw "Invalid saved dossier identity";
        return value;
    },
    validateCached = function(bro,uid) {
        if (!("DCDData" in bro.m) || bro.m.DCDData == null) return;
        if(uid==0) throw "Live dossier is missing its actor UID";
        local data=bro.m.DCDData;
        if(typeof data!="table" || !("UID" in data) || typeof data.UID!="integer" || data.UID!=uid
            || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=::DynamicCharacterDossier.Store.Schema)
            throw "Live dossier schema or identity does not match its actor";
    },
    uid = function(bro) {
        bro=this.unwrap(bro);
        local flags=bro.getFlags();
        this.savedUID(::World.Flags,"DCD.NextUID",true);
        this.savedUID(flags);
        if (!flags.has("DCD.UID")) {
            if("Memorials" in ::DynamicCharacterDossier) {
                local maximum=::DynamicCharacterDossier.MemorialArchive.maxUID(::DynamicCharacterDossier.Memorials.current());
                if(maximum>::World.Flags.getAsInt("DCD.NextUID")) ::World.Flags.set("DCD.NextUID",maximum);
            }
            if("FormerBrothers" in ::DynamicCharacterDossier) {
                local maximum=::DynamicCharacterDossier.FormerArchive.maxUID(::DynamicCharacterDossier.FormerBrothers.current());
                if(maximum>::World.Flags.getAsInt("DCD.NextUID")) ::World.Flags.set("DCD.NextUID",maximum);
            }
            // Loaded IDs may predate the world allocator; seed it before a new allocation.
            foreach(other in ::World.getPlayerRoster().getAll()) {
                local existing=this.savedUID(this.unwrap(other).getFlags());
                if (existing>::World.Flags.getAsInt("DCD.NextUID")) ::World.Flags.set("DCD.NextUID",existing);
            }
            if(::World.Flags.getAsInt("DCD.NextUID")>=2147483647) throw "Dossier identity namespace is exhausted";
            ::World.Flags.increment("DCD.NextUID", 1);
            flags.set("DCD.UID", ::World.Flags.getAsInt("DCD.NextUID"));
        }
        local id=flags.getAsInt("DCD.UID");
        if (id > ::World.Flags.getAsInt("DCD.NextUID")) ::World.Flags.set("DCD.NextUID", id);
        return id;
    },
    get = function(bro, recruited=false) {
        bro=this.unwrap(bro);
        if (!this.active(bro)) throw "Dossier API requires an active company brother";
        this.validateCached(bro,this.savedUID(bro.getFlags()));
        local id=this.uid(bro); // Reconcile loaded actors even when their data is already restored.
        if (!("DCDData" in bro.m) || bro.m.DCDData == null) {
            local stats=bro.getLifetimeStats();
            local joined=recruited ? this.day() : ::Math.max(1, this.day() - bro.getDaysWithCompany());
            bro.m.DCDData <- ::DynamicCharacterDossier.Store.newData(id,this.day(),joined,stats.Battles,stats.Kills,!recruited);
            ::DynamicCharacterDossier.Store.record(bro.m.DCDData,recruited ? "recruited" : "tracking_started",{},recruited ? joined : this.day());
            if (stats.MostPowerfulVanquishedXP>0) bro.m.DCDData.NotableKill={enemy=stats.MostPowerfulVanquished,xp=stats.MostPowerfulVanquishedXP,day=null,imported=true};
            foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.PermanentInjury)) {
                ::DynamicCharacterDossier.Store.record(bro.m.DCDData,"existing_permanent_injury",{injury=skill.getID(),name=skill.getNameOnly()},this.day());
                bro.m.DCDData.PermanentInjuryIDs[skill.getID()] <- true;
            }
            ::logInfo("[DCD] CHARACTER uid=" + bro.m.DCDData.UID + " imported=" + !recruited);
        }
        // Native totals remain authoritative, including kills outside our observer.
        local priorMilestones=bro.m.DCDData.Milestones.len();
        bro.m.DCDData.Counters.battles=bro.getLifetimeStats().Battles;
        bro.m.DCDData.Counters.kills=bro.getLifetimeStats().Kills;
        local nativeArena=bro.getFlags().getAsInt("ArenaFightsWon");
        if (!("LastArenaWins" in bro.m.DCDData)) {
            bro.m.DCDData.Counters.arena_victories <- nativeArena;
            bro.m.DCDData.LastArenaWins <- nativeArena;
        } else ::DynamicCharacterDossier.Observations.arena(bro.m.DCDData,nativeArena,this.day());
        // Native totals can qualify without an observed award date.
        ::DynamicCharacterDossier.Milestones.evaluate(bro.m.DCDData,0);
        local served=::Math.max(0,bro.getDaysWithCompany());
        if (!("LastServedDays" in bro.m.DCDData)) {
            ::DynamicCharacterDossier.Milestones.evaluate(bro.m.DCDData,served);
            bro.m.DCDData.LastServedDays <- served;
        } else {
            ::DynamicCharacterDossier.Milestones.evaluate(bro.m.DCDData,served,this.day(),"observed");
            bro.m.DCDData.LastServedDays=served;
        }
        if (recruited && ::DynamicCharacterDossier.Store.count(bro.m.DCDData,"recruited")==0) {
            bro.m.DCDData.JoinedDay=this.day(); bro.m.DCDData.Imported=false;
            ::DynamicCharacterDossier.Store.record(bro.m.DCDData,"recruited",{},this.day());
        }
        // Reads may recognize a previously unobserved native/service threshold.
        // Queue reconciliation, without granting gameplay rewards in projection.
        if(bro.m.DCDData.Milestones.len()!=priorMilestones && "DistinctionRuntime" in ::DynamicCharacterDossier)
            ::DynamicCharacterDossier.DistinctionRuntime.Pending=true;
        return bro.m.DCDData;
    },
    ensureRoster = function() {
        // Validate the complete settled roster before importing/reconciling any
        // actor. Death capture can transiently overlap a native removal callback;
        // campaign load/save boundaries must have disjoint durable identities.
        local D=::DynamicCharacterDossier,seen={};
        this.savedUID(::World.Flags,"DCD.NextUID",true);
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=this.unwrap(bro);
            local uid=this.savedUID(bro.getFlags());
            this.validateCached(bro,uid);
            if(uid==0)continue;
            if(uid in seen || ("Memorials" in D && D.MemorialArchive.contains(D.Memorials.current(),uid))
                || ("FormerBrothers" in D && D.FormerArchive.contains(D.FormerBrothers.current(),uid)))
                throw "Living and archived dossier identities must be unique";
            seen[uid] <- true;
        }
        foreach(bro in ::World.getPlayerRoster().getAll()) this.get(bro);
    },
    logRoster = function(phase) {
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            local d=this.get(bro), c=d.Counters;
            ::logInfo("[DCD] SNAPSHOT phase="+phase+" uid="+d.UID+" name="+bro.getName()+" joined="+d.JoinedDay+" tracking="+d.TrackingDay
                +" battles="+c.battles+" kills="+c.kills+" victories="+c.victories+" retreats="+c.retreats+" injuries="+c.injuries+" permanent="+c.permanent_injuries
                +" history="+d.History.len()+" first_kill="+(d.FirstKill==null?"none":d.FirstKill.enemy));
            // These are state enumerations, not new story entries. Keep normal
            // autosave logs concise as campaign facts and milestones accumulate.
            if (::DynamicCharacterDossier.TestMode) {
                foreach(event,choices in d.Narrative) foreach(choice in choices)
                    ::logInfo("[DCD] FACT phase="+phase+" uid="+d.UID+" event="+event+" choice="+choice);
                foreach(id,detail in d.MilestoneDetails)
                    ::logInfo("[DCD] MILESTONE phase="+phase+" uid="+d.UID+" id="+id+" day="+detail.day+" source="+detail.source);
            }
        }
    },
    capture = function(bro,internalRecords=false) {
        bro=this.unwrap(bro);
        local d=::DynamicCharacterDossier.Store.copy(this.get(bro));
        // Internal editable records are not part of the frozen API1 snapshot.
        if(!internalRecords) {
            if("PersonalRecords" in d) delete d.PersonalRecords;
            if("Distinctions" in d) delete d.Distinctions;
            if("VanillaMemories" in d) delete d.VanillaMemories;
            if("Extensions" in d) delete d.Extensions;
            if("StoryRewards" in d) delete d.StoryRewards;
            foreach(entry in d.History) if("DCDOwnedNote" in entry) {
                delete entry.DCDOwnedNote;
                if("noteID" in entry.Data) delete entry.Data.noteID;
            }
        }
        d.Name <- bro.getNameOnly(); d.Title <- bro.getTitle(); d.Background <- bro.getBackground().getName();
        d.DaysWithCompany <- ::Math.max(0,bro.getDaysWithCompany());
        d.CurrentPermanentInjuries <- [];
        foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.PermanentInjury)) d.CurrentPermanentInjuries.push(skill.getNameOnly());
        return d;
    },
    snapshot = function(bro) {
        return ::DynamicCharacterDossier.Presentation.prepare(this.capture(bro));
    }
};
