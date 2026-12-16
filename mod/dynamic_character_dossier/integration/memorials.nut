local D=::DynamicCharacterDossier;
local ownerContext=function(){local D=::DynamicCharacterDossier;return {Epoch=D.CampaignEpoch,Flags=::World.Flags,
    State=D.Characters.unwrap(::World.State),Statistics=::World.Statistics,RosterOwner=D.Characters.rosterOwner(::World.getPlayerRoster())};};
local currentOwner=function(owner){local D=::DynamicCharacterDossier;return !D.Loading && D.CampaignEpoch==owner.Epoch
    && ::World.Flags==owner.Flags && ::World.Statistics==owner.Statistics
    && D.Characters.sameRosterOwner(owner.RosterOwner,D.Characters.rosterOwner(::World.getPlayerRoster()))
    && D.Characters.unwrap(::World.State)==owner.State;};
D.MemorialEpoch <- 0;
D.Memorials <- {
    current = function() {
        local manager=::World.Statistics;
        if(!("DCDArchive" in manager.m) || manager.m.DCDArchive==null) {
            local D=::DynamicCharacterDossier;
            manager.m.DCDArchive <- "ArchiveStorage" in D ? D.ArchiveStorage.newMemorial(manager.getFallen().len()) : D.MemorialArchive.newData(manager.getFallen().len());
            ::DynamicCharacterDossier.MemorialEpoch++;
        }
        return manager.m.DCDArchive;
    },
    capture = function(bro,cause,killer=null,battle=false,nativeBattles=null) {
        local D=::DynamicCharacterDossier;
        bro=D.Characters.unwrap(bro);
        local data=D.Characters.get(bro),day=D.Characters.day();
        if(battle && "Records" in D && "CombatContext" in D) {
            local state="State" in ::Tactical ? ::Tactical.State : null,best=D.CombatContext.personalBest(bro,state);
            if(best!=null) D.Records.considerBest(data,best.Kills,day,true,best);
        }
        D.Observations.finishEpisode(data,"DCDEpisode" in bro.m ? bro.m.DCDEpisode : null);
        local s=D.Characters.capture(bro,true);
        // Public captures omit internal records; a final detached life explicitly
        // retains them for read-only notes and personal-best presentation.
        s.MemorialUID <- s.UID;s.OriginalDossierUID <- s.UID;s.Level <- bro.getLevel();
        s.Death <- {Day=day,Cause=cause,Kind=battle ? "battle" : "other"};
        if(killer!=null && killer.getID()!=bro.getID()) {s.Death.Enemy <- killer.getKilledName();s.Death.EnemyType <- killer.getType();}
        s.FinalInjuries <- [];
        foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.Injury))
            s.FinalInjuries.push({ID=skill.getID(),Name=skill.getNameOnly(),Permanent=(skill.getType() & ::Const.SkillType.PermanentInjury)!=0});
        // Vanilla increments survivors only; obituary adds one for a fatal battle.
        // Count participation without falsely awarding a survival distinction.
        if(battle) {
            // Ordinary native fatal rows add participation; left-behind rows
            // explicitly retain the prior native total. Keep both exact.
            local total=nativeBattles==null ? s.Counters.battles+1 : nativeBattles;
            s.Death.BattleCredited <- total>s.Counters.battles;
            s.Counters.battles=total;
            s.LastCompletedBattles=s.Counters.battles;
            s.Counters.observed_battles++;
            if(s.Counters.observed_battles==1) D.Store.record(s,"first_battle",{category="battles",imported=s.Imported},day);
        }
        if(D.Store.count(s,"death")==0) {
            local context={category=battle ? "battles" : "events",cause=cause,kind=s.Death.Kind};
            if("Enemy" in s.Death) {context.enemy <- s.Death.Enemy;context.enemyType <- s.Death.EnemyType;}
            D.Store.record(s,"death",context,day);
        }
        return s;
    },
    view = function(uid,epoch) {
        local D=::DynamicCharacterDossier;
        if(epoch!=D.MemorialEpoch || D.Loading || !("World" in getroottable()) || !("Flags" in ::World) || ::World.Flags==null
            || !("State" in ::World) || D.Characters.unwrap(::World.State)==null) return null;
        local archive=this.current();
        if(epoch!=D.MemorialEpoch) return null;
        local s=D.MemorialArchive.get(archive,uid);
        if(s==null) return null;
        s.Memorial <- true;s.MemorialEpoch <- epoch;
        return D.Presentation.prepare(s);
    }
};
D.MH.hook("scripts/entity/tactical/player",function(q){
    q.getObituaryInfo = @(__original) function(skill,killer,fatality) {
        local D=::DynamicCharacterDossier,owner=D.Loading ? null : ownerContext();
        local result=__original(skill,killer,fatality);
        try {
            local state="State" in ::Tactical ? D.Characters.unwrap(::Tactical.State) : null,tactical=state!=null;
            if(owner!=null && currentOwner(owner) && !(tactical && state.isScenarioMode()) && D.Characters.active(this) && fatality!=::Const.FatalityType.Unconscious) {
                local battle=tactical;
                local snapshot=D.Memorials.capture(this,result.KilledBy,killer,battle,result.Battles);
                if(currentOwner(owner))result.DCDSnapshot <- snapshot;
            }
        }catch(error){::logWarning("[DCD] OBITUARY capture rejected: "+error);}
        return result;
    };
});
D.MH.hook("scripts/statistics/statistics_manager",function(q){
    q.create = @(__original) function() {
        __original();local D=::DynamicCharacterDossier;
        this.m.DCDArchive <- "ArchiveStorage" in D ? D.ArchiveStorage.newMemorial() : D.MemorialArchive.newData();
        if("FormerArchive" in D) this.m.DCDFormerArchive <- D.FormerArchive.newData();
        D.MemorialEpoch++;
    };
    q.addFallen = @(__original) function(fallen) {
        local D=::DynamicCharacterDossier;
        if(D.Loading) {
            if("DCDSnapshot" in fallen)delete fallen.DCDSnapshot;
            return __original(fallen);
        }
        local owner=ownerContext(),a=null,before=null,snapshot="DCDSnapshot" in fallen ? fallen.DCDSnapshot : null;
        if(snapshot!=null)delete fallen.DCDSnapshot;
        try {
            a=D.Memorials.current();before=this.m.Fallen.len();

        }catch(error){::logWarning("[DCD] OBITUARY insertion capture rejected: "+error);return __original(fallen);}
        local result=__original(fallen);
        try {
            if(!currentOwner(owner) || D.Characters.unwrap(this)!=D.Characters.unwrap(owner.Statistics)
                || this.m.DCDArchive!=a)return result;
            // Preserve history even if another mod changes native row insertion.
            local added=false;
            if(snapshot!=null)try {added=D.MemorialArchive.add(a,snapshot);}
                catch(error){snapshot=null;::logWarning("[DCD] OBITUARY snapshot rejected: "+error);}
            // Native addFallen prepends this exact object. Fail closed on replacement.
            if(this.m.Fallen.len()!=before+1 || this.m.Fallen[0]!=fallen || a.Links.len()!=before) {
                a.Links=array(this.m.Fallen.len(),null);
                ::logWarning("[DCD] OBITUARY_LINK unsupported native row mutation; buttons suppressed");
                return result;
            }
            a.Links.insert(0,null);
            if(snapshot!=null) {
                D.MemorialArchive.link(a,0,fallen,snapshot.UID);
                ::logInfo("[DCD] MEMORIAL uid="+snapshot.UID+" created="+added+" battles="+snapshot.Counters.battles+" kills="+snapshot.Counters.kills+" history="+snapshot.History.len());
            }
        }catch(error){::logWarning("[DCD] OBITUARY insertion not recorded: "+error);}
        return result;
    };
    q.onSerialize = @(__original) function(out) {
        local D=::DynamicCharacterDossier,a=D.Memorials.current();
        try {
            local packed=D.ArchiveStorage.pack(a,"memorial");
            D.Mod.Serialization.flagSerialize("MemorialArchive",packed,this.getFlags());
            local former=null;
            if("ArchiveStorage" in D) {
                local archive=D.FormerBrothers.current();
                D.ArchiveStorage.verifyDistinct(a,archive);
                former=D.ArchiveStorage.pack(archive,"former");
                D.Mod.Serialization.flagSerialize("FormerArchive",former,this.getFlags());
            }
            if(this.getFlags().m.len()>65535) throw "Dossier archives exceed the native flag count; refusing a truncated save";
            if(D.TestMode) {
                local metrics=function(owner,wire) {
                    local total={Bytes=0,Chunks=0,History=0};
                    foreach(chunk in wire.Chunks){total.Bytes+=chunk.len();total.Chunks++;}
                    if("ArchivePages" in D && D.ArchivePages.isPaged(owner)) {
                        for(local offset=0;offset<D.ArchivePages.count(owner);offset+=50)
                            foreach(summary in D.ArchivePages.summaries(owner,offset,50)) total.History+=summary.HistoryCount;
                        foreach(part in [wire.Directory,wire.Links]) foreach(chunk in part.Chunks){total.Bytes+=chunk.len();total.Chunks++;}
                    } else foreach(record in owner.Records)total.History+=record.History.len();
                    return total;
                };
                local memorialMetrics=metrics(a,packed),formerMetrics={Bytes=0,Chunks=0,History=0};
                local formerCount=former==null ? 0 : D.FormerArchive.count(D.FormerBrothers.current());
                if(former!=null) formerMetrics=metrics(D.FormerBrothers.current(),former);
                ::logInfo("[DCD] ARCHIVE_SAVE codec="+packed.Codec+" records="+D.MemorialArchive.count(a)+" former="+formerCount
                    +" chunks="+(memorialMetrics.Chunks+formerMetrics.Chunks)+" packed_bytes="+(memorialMetrics.Bytes+formerMetrics.Bytes)
                    +" memorial_bytes="+memorialMetrics.Bytes+" former_bytes="+formerMetrics.Bytes+" flags="+this.getFlags().m.len()
                    +" history_total="+(memorialMetrics.History+formerMetrics.History)+" memorial_history="+memorialMetrics.History+" former_history="+formerMetrics.History
                    +" per_brother_cap="+D.Store.HistoryLimit);
            }
            __original(out);
        } catch(e) {
            if("Persistence" in D) D.Persistence.clearPendingFlags();
            else try {
                if("MSU" in getroottable() && "System" in ::MSU && "Serialization" in ::MSU.System) ::MSU.System.Serialization.clearFlags();
            } catch(cleanupError) {::logWarning("[DCD] SAVE staged-flag cleanup failed: "+cleanupError);}
            throw e;
        }
    };
    q.onDeserialize = @(__original) function(input) {
        local D=::DynamicCharacterDossier;
        this.m.DCDArchive <- "ArchiveStorage" in D ? D.ArchiveStorage.newMemorial() : D.MemorialArchive.newData();D.MemorialEpoch++;
        if("FormerArchive" in D) this.m.DCDFormerArchive <- D.FormerArchive.newData();
        __original(input);
        local packed=D.ArchiveStorage.deserializeFlags("MemorialArchive",this.getFlags());
        local loaded=D.ArchiveStorage.loadMemorial(packed,this.m.Fallen);
        {
            local formerPacked=D.ArchiveStorage.deserializeFlags("FormerArchive",this.getFlags());
            local loadedFormer=D.ArchiveStorage.loadFormer(formerPacked);
            D.ArchiveStorage.verifyDistinct(loaded,loadedFormer);
            // Publish both owners only after complete validation, including
            // the shared UID namespace. A corrupt second archive cannot expose
            // a partially accepted first archive to the UI.
            this.m.DCDFormerArchive=loadedFormer;
        }
        this.m.DCDArchive=loaded;
        if(this.m.DCDArchive.Links.len()!=this.m.Fallen.len()) {
            this.m.DCDArchive.Links=array(this.m.Fallen.len(),null);
            ::logWarning("[DCD] OBITUARY_LINK saved row count mismatch; buttons suppressed");
        }
        ::logInfo("[DCD] MEMORIAL_LOAD records="+D.MemorialArchive.count(this.m.DCDArchive)+" obituary="+this.m.Fallen.len()
            +("FormerArchive" in D ? " former="+D.FormerArchive.count(this.m.DCDFormerArchive) : ""));
    };
});
// Native defeat/retreat leaves unconscious brothers behind without calling
// getObituaryInfo. Capture plain data before removal, then bind by the native
// insertion order and exact object/count checks, never by display name.
D.MH.hook("scripts/states/tactical_state",function(q){
    q.gatherBrothers = @(__original) function(victory) {
        local D=::DynamicCharacterDossier;
        if(D.Loading || this.isScenarioMode() || victory || (this.m.StrategicProperties!=null && this.m.StrategicProperties.IsArenaMode)) return __original(victory);
        local owner=ownerContext(),archive=null,old=null,pending=[];
        try {
            archive=D.Memorials.current();
            old=clone owner.Statistics.getFallen();
            local cause=::Tactical.Entities.getCombatResult()==::Const.Tactical.CombatResult.PlayerRetreated ? "Left to die" : "Left behind after defeat";
            foreach(bro in ::Tactical.getSurvivorRoster().getAll()) if(D.Characters.active(bro))
                pending.push(D.Memorials.capture(bro,cause,null,true,bro.getLifetimeStats().Battles));
        }catch(error){::logWarning("[DCD] LEFT_BEHIND capture rejected: "+error);return __original(victory);}
        local result=__original(victory);
        try {
            if(!currentOwner(owner) || owner.Statistics.m.DCDArchive!=archive)return result;
            if(pending.len()==0) return result;
            local rows=owner.Statistics.getFallen(),a=archive, valid=rows.len()==old.len()+pending.len();
            if(valid) foreach(i,row in old) if(rows[i+pending.len()]!=row) valid=false;
            foreach(i,snapshot in pending) {
                D.MemorialArchive.add(a,snapshot);
                if(valid) D.MemorialArchive.link(a,pending.len()-1-i,rows[pending.len()-1-i],snapshot.UID);
                ::logInfo("[DCD] MEMORIAL uid="+snapshot.UID+" cause=left_behind linked="+valid);
            }
            if(!valid) ::logWarning("[DCD] OBITUARY_LINK unexpected defeat rows; no name-based matching attempted");
        }catch(error){::logWarning("[DCD] LEFT_BEHIND outcome not recorded: "+error);}
        return result;
    };
});
