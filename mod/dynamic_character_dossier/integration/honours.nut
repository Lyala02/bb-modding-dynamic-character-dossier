// Transient state for one battle only. No flags, actor supplements or archive
// pages are added by recognition; actual awards remain owned by their observers.
local D=::DynamicCharacterDossier;
D.HonoursRuntime <- {
    Serial=0,Start=null,Completed=null,ArenaPending=null,LateArena={},Fallback=true,Seen={},
    reset=function() {
        this.Start=null;this.Completed=null;this.ArenaPending=null;this.LateArena={};this.Fallback=true;this.Seen={};
        if(this.Serial<2147483647)this.Serial++;
        // Clear an already mounted sheet too; asynchronous older resets cannot
        // invalidate a later battle because the frontend compares both IDs.
        try {
            local D=::DynamicCharacterDossier,state=::Tactical.State;
            if(state!=null && "TacticalCombatResultScreen" in state.m && state.m.TacticalCombatResultScreen!=null
                && state.m.TacticalCombatResultScreen.m.JSHandle!=null)
                state.m.TacticalCombatResultScreen.m.JSHandle.asyncCall("dcdResetHonours",{Epoch=D.CampaignEpoch,BattleID=this.Serial});
        } catch(e) { /* No mounted result screen is normal outside combat. */ }
    },
    begin=function(state) {
        local D=::DynamicCharacterDossier;
        this.reset();
        if(D.Loading || state==null || state.isScenarioMode() || this.Serial>=2147483647)return;
        try {
            local context="DCDCombatContext" in state.m ? state.m.DCDCombatContext : null;
            if(context==null || !("Participants" in context) || !("ParticipantUIDs" in context))return;
            local cohort=[],seen={};
            foreach(bro in ::Tactical.Entities.getAllInstancesAsArray()) {
                bro=D.Characters.unwrap(bro);
                if(!D.Characters.active(bro))continue;
                local id=bro.getID(),uid=bro.getFlags().getAsInt("DCD.UID");
                if(!(id in context.Participants) || !(id in context.ParticipantUIDs) || context.ParticipantUIDs[id]!=uid
                    || uid<1 || uid in seen || cohort.len()>=D.Honours.MaximumBrothers)throw "Inconsistent or excessive honours deployment";
                local data=D.Characters.get(bro);
                if(data.UID!=uid || data.Counters.kills!=context.Participants[id])throw "Honours baseline differs from native deployment";
                seen[uid] <- true;
                cohort.push({Actor=bro,ActorID=id,UID=uid,Before=D.Honours.snapshot(data),Name=bro.getName()});
            }
            local arena=null;
            if(state.m.StrategicProperties!=null && state.m.StrategicProperties.IsArenaMode) {
                try {
                    local contract=D.Characters.unwrap(::World.Contracts.getActiveContract());
                    if(contract!=null && contract.getType()=="contract.arena") {
                        arena=::WeakTableRef(contract);
                        foreach(entry in cohort)entry.ArenaWins <- entry.Actor.getFlags().getAsInt("ArenaFightsWon");
                    }
                } catch(e) {arena=null;::logWarning("[DCD] Arena honours baseline skipped: "+e);}
            }
            this.Start={State=state,Epoch=D.CampaignEpoch,BattleID=this.Serial,Cohort=cohort,Final={},Arena=arena,
                Encounter="Encounter" in context ? context.Encounter : "",Finished=false};
        } catch(e) {this.Start=null;::logWarning("[DCD] Honours deployment skipped: "+e);}
    },
    prepareFallen=function(fallen) {
        local D=::DynamicCharacterDossier,start=this.Start;
        if(D.Loading || start==null || start.Finished || start.Epoch!=D.CampaignEpoch || D.Characters.unwrap(::Tactical.State)!=start.State || typeof fallen!="table"
            || !("DCDSnapshot" in fallen) || typeof fallen.DCDSnapshot!="table")return null;
        try {
            local snapshot=fallen.DCDSnapshot;
            if(!("UID" in snapshot) || !("OriginalDossierUID" in snapshot) || snapshot.UID!=snapshot.OriginalDossierUID
                || !("Death" in snapshot) || snapshot.Death.Kind!="battle"
                || D.MemorialArchive.contains(D.Memorials.current(),snapshot.UID))return null;
            foreach(entry in start.Cohort)if(entry.UID==snapshot.UID && entry.Actor!=null
                && entry.Actor.getID()==entry.ActorID && entry.Actor.getFlags().getAsInt("DCD.UID")==entry.UID)
                return {Start=start,Entry=entry};
        } catch(e) {::logWarning("[DCD] Final honours baseline skipped: "+e);}
        return null;
    },
    acceptFallen=function(candidate) {
        local D=::DynamicCharacterDossier;
        if(candidate==null || this.Start!=candidate.Start || this.Start.Epoch!=D.CampaignEpoch || D.Loading)return;
        try {
            local uid=candidate.Entry.UID,final=D.MemorialArchive.get(D.Memorials.current(),uid);
            if(final==null || final.UID!=uid || final.OriginalDossierUID!=uid || final.Death.Kind!="battle")return;
            this.Start.Final[uid] <- final;
            candidate.Entry.Actor=null;
        } catch(e) {::logWarning("[DCD] Committed final honours skipped: "+e);}
    },
    prepareLeftBehind=function(state,victory) {
        local D=::DynamicCharacterDossier,start=this.Start,pending=[];
        if(D.Loading || start==null || start.State!=state || start.Epoch!=D.CampaignEpoch || start.Finished
            || victory || state.isScenarioMode() || (state.m.StrategicProperties!=null && state.m.StrategicProperties.IsArenaMode))return pending;
        try {
            foreach(bro in ::Tactical.getSurvivorRoster().getAll()) {
                bro=D.Characters.unwrap(bro);
                if(!D.Characters.active(bro))continue;
                foreach(entry in start.Cohort)if(entry.Actor==bro && entry.Actor!=null
                    && bro.getID()==entry.ActorID && bro.getFlags().getAsInt("DCD.UID")==entry.UID
                    && !D.MemorialArchive.contains(D.Memorials.current(),entry.UID))
                    pending.push({Start=start,Entry=entry});
            }
        } catch(e) {::logWarning("[DCD] Left-behind honours baseline skipped: "+e);return [];}
        return pending;
    },
    observeOutcome=function(state,victory,retreats,companyRetreated) {
        local D=::DynamicCharacterDossier,start=this.Start;
        if(D.Loading || start==null || start.State!=state || start.Epoch!=D.CampaignEpoch || start.Finished)return;
        start.Outcome <- {Victory=victory,Retreats=clone retreats,CompanyRetreated=companyRetreated};
    },
    finish=function(state,victory,retreats,companyRetreated) {
        local D=::DynamicCharacterDossier,start=this.Start;
        if(D.Loading || start==null || start.State!=state || start.Epoch!=D.CampaignEpoch || start.Finished || state.isScenarioMode())return;
        start.Finished=true;
        try {
            local comparisons=[],live={},arena=[];
            foreach(bro in state.m.CombatResultRoster) {
                bro=D.Characters.unwrap(bro);
                if(D.Characters.active(bro))live[bro.getID()] <- bro;
            }
            foreach(entry in start.Cohort) {
                local bro=entry.Actor;
                local after=null,fatal=false,outcome="unknown";
                if(entry.UID in start.Final) {after=start.Final[entry.UID];fatal=true;}
                else if(bro!=null && entry.ActorID in live && live[entry.ActorID]==bro
                    && bro.getID()==entry.ActorID && bro.getFlags().getAsInt("DCD.UID")==entry.UID) {
                    after=bro.m.DCDData;
                    outcome=entry.ActorID in retreats || companyRetreated ? "withdrawal" : victory ? "victory" : "non_victory";
                } else continue;
                if(after==null || after.UID!=entry.UID)continue;
                local name=entry.Name;
                if(!fatal)name=bro.getName();
                else if("Name" in after && typeof after.Name=="string")
                    name=after.Name+("Title" in after && typeof after.Title=="string" && after.Title.len()>0 ? " "+after.Title : "");
                comparisons.push(D.Honours.compare(entry.Before,after,name,outcome,fatal));
                if(!fatal && start.Arena!=null && victory && !companyRetreated && !(entry.ActorID in retreats)
                    && "ArenaWins" in entry && this.integral(entry.ArenaWins)
                    && bro.getFlags().getAsInt("ArenaFightsWon")==entry.ArenaWins)
                    arena.push({Actor=::WeakTableRef(bro),ActorID=entry.ActorID,UID=entry.UID,Before=entry.Before,Wins=entry.ArenaWins});
            }
            this.Completed=D.Honours.assemble(comparisons,start.Epoch,start.BattleID,D.Characters.day(),start.Encounter,
                companyRetreated ? "withdrawal" : victory ? "victory" : "non_victory");
            // Regular arena Success.start advances native wins on a later world
            // contract update, after the tactical results have already closed.
            // Retain only bounded weak actor handles and detached plain data.
            if(arena.len()>0)this.ArenaPending={Epoch=start.Epoch,BattleID=start.BattleID,Contract=start.Arena,
                Brothers=arena,Day=D.Characters.day(),Encounter=start.Encounter};
            // The presentation payload is plain. Release all deployment actors
            // immediately after comparison, including removed/dead brothers.
            this.Start=null;
        } catch(e) {this.Start=null;this.Completed=null;this.ArenaPending=null;::logWarning("[DCD] Battle honours skipped: "+e);}
    },
    settleArena=function(contract,screen) {
        local D=::DynamicCharacterDossier,pending=this.ArenaPending;
        if(D.Loading || pending==null || pending.Epoch!=D.CampaignEpoch || pending.BattleID!=this.Serial)return;
        if(D.Characters.unwrap(pending.Contract)!=contract || contract.getType()!="contract.arena")return;
        local id=typeof screen=="string" ? screen : typeof screen=="table" && "ID" in screen ? screen.ID : null;
        if(id!="Success")return;
        // A matching native success is consumed once, even if a mod leaves its
        // win counter unchanged. A later unrelated update cannot fill the gap.
        this.ArenaPending=null;
        try {
            if(D.Characters.unwrap(::World.Contracts.getActiveContract())!=contract || !this.settled()
                || !("ActiveScreen" in contract.m) || typeof contract.m.ActiveScreen!="table"
                || !("ID" in contract.m.ActiveScreen) || contract.m.ActiveScreen.ID!="Success")return;
            local comparisons=[];
            foreach(entry in pending.Brothers) {
                local bro=D.Characters.unwrap(entry.Actor);
                if(!D.Characters.active(bro) || !bro.isAlive() || bro.getID()!=entry.ActorID
                    || bro.getFlags().getAsInt("DCD.UID")!=entry.UID
                    || entry.Wins>=2147483647 || bro.getFlags().getAsInt("ArenaFightsWon")!=entry.Wins+1)continue;
                local data=bro.m.DCDData;
                if(data==null || data.UID!=entry.UID)continue;
                local comparison=D.Honours.compare(entry.Before,data,bro.getName(),"victory"),awards=[];
                foreach(row in comparison.Awards) {
                    local metadata=D.Honours.metadata(D.Milestones.definition(row.MilestoneID));
                    if(metadata.Family!="arena")continue;
                    local prior=false;
                    if(this.Completed!=null)foreach(existing in this.Completed.Entries)
                        if(existing.UID==row.UID && existing.Kind=="milestone" && existing.MilestoneID==row.MilestoneID) {prior=true;break;}
                    if(!prior)awards.push(row);
                }
                if(awards.len()>0)comparisons.push({Awards=awards,Bests=[]});
            }
            local late=D.Honours.assemble(comparisons,pending.Epoch,pending.BattleID,pending.Day,pending.Encounter,"victory");
            if(late==null)return;
            // Late arena honours get their own fallback eligibility. Already
            // accessible/acknowledged tactical honours never become replayable.
            foreach(row in late.Entries)this.LateArena[row.UID] <- row;
            if(this.Completed==null)this.Completed=late;
            else {
                this.Completed.AwardCount+=late.AwardCount;
                foreach(row in late.Entries) {
                    if(this.Completed.Entries.len()<D.Honours.MaximumEntries)this.Completed.Entries.push(row);
                    else this.Completed.Truncated=true;
                }
            }
        } catch(e) {::logWarning("[DCD] Settled arena honours skipped: "+e);}
    },
    view=function() {
        local D=::DynamicCharacterDossier;
        return D.Loading || this.Completed==null || this.Completed.Epoch!=D.CampaignEpoch ? null : D.Store.copy(this.Completed);
    },
    integral=function(value,minimum=0) {
        return ["integer","float"].find(typeof value)!=null && value>=minimum && value<=2147483647 && value==value.tointeger();
    },
    presentation=function(request) {
        local D=::DynamicCharacterDossier,completed=this.Completed;
        if(D.Loading || completed==null || typeof request!="table" || !("Epoch" in request) || !("BattleID" in request)
            || !("Available" in request) || typeof request.Available!="bool" || !this.integral(request.Epoch) || !this.integral(request.BattleID,1)
            || request.Epoch!=D.CampaignEpoch || request.Epoch!=completed.Epoch || request.BattleID!=completed.BattleID)return false;
        this.Fallback=!request.Available;return true;
    },
    settled=function() {
        local D=::DynamicCharacterDossier;
        return !D.Loading && "Personalization" in D && D.Personalization.ready()
            && (!("DistinctionRuntime" in D) || !D.DistinctionRuntime.locked());
    },
    noticeRows=function(uid) {
        local D=::DynamicCharacterDossier,completed=this.Completed;
        if(!this.integral(uid,1) || !this.settled() || completed==null || completed.Epoch!=D.CampaignEpoch)return [];
        local rows=[],included={},seen=uid in this.Seen ? this.Seen[uid] : {};
        if(this.Fallback)foreach(row in completed.Entries)if(row.UID==uid && row.Kind=="milestone" && !(row.MilestoneID in seen)) {
            rows.push(row);included[row.MilestoneID] <- true;
        }
        if(uid in this.LateArena) {
            local row=this.LateArena[uid];
            if(!(row.MilestoneID in included) && !(row.MilestoneID in seen))rows.push(row);
        }
        return rows;
    },
    peekNotice=function(uid) {
        local completed=this.Completed,rows=this.noticeRows(uid);
        if(rows.len()==0)return null;
        local selected=rows[0],count=rows.len(),ids=[];
        foreach(row in rows)ids.push(row.MilestoneID);
        return {Epoch=completed.Epoch,BattleID=completed.BattleID,MilestoneID=selected.MilestoneID,MilestoneIDs=ids,
            Text="Earned "+selected.Title+" in the last battle."+(count>1 ? " "+(count-1)+" further distinction"+(count==2 ? " was" : "s were")+" recorded." : "")};
    },
    acknowledgeNotice=function(uid,epoch,battleID,ids=null) {
        if(!this.integral(epoch) || !this.integral(battleID,1) || this.Completed==null || epoch!=this.Completed.Epoch
            || battleID!=this.Completed.BattleID)return false;
        local rows=this.noticeRows(uid),eligible={},selected={};
        if(rows.len()==0)return false;
        foreach(row in rows)eligible[row.MilestoneID] <- true;
        if(ids==null) {ids=[];foreach(row in rows)ids.push(row.MilestoneID);}
        if(typeof ids!="array" || ids.len()<1 || ids.len()> ::DynamicCharacterDossier.Milestones.Catalogue.len())return false;
        foreach(id in ids) {
            if(typeof id!="string" || !(id in eligible) || id in selected)return false;
            selected[id] <- true;
        }
        uid=uid.tointeger();
        if(!(uid in this.Seen))this.Seen[uid] <- {};
        foreach(id in ids)this.Seen[uid][id] <- true;
        return true;
    }
};
D.MH.hook("scripts/ui/screens/tactical/tactical_combat_result_screen",function(q) {
    q.queryData = @(__original) function() {
        local result=__original(),view=::DynamicCharacterDossier.HonoursRuntime.view();
        if(typeof result=="table" && view!=null)result.DCDHonours <- view;
        return result;
    };
    q.onDCDHonoursPresentation <- function(request) {return ::DynamicCharacterDossier.HonoursRuntime.presentation(request);};
});
D.MH.hook("scripts/statistics/statistics_manager",function(q) {
    q.addFallen = @(__original) function(fallen) {
        local R=::DynamicCharacterDossier.HonoursRuntime,candidate=R.prepareFallen(fallen);
        local result=__original(fallen);
        R.acceptFallen(candidate);return result;
    };
});
D.MH.hook("scripts/states/tactical_state",function(q) {
    q.gatherBrothers = @(__original) function(victory) {
        local R=::DynamicCharacterDossier.HonoursRuntime,pending=R.prepareLeftBehind(this,victory),result=null;
        try {result=__original(victory);}catch(e){R.Start=null;R.Completed=null;R.ArenaPending=null;throw e;}
        // This hook is registered after memorials: left-behind snapshots have
        // now been committed, and the removed native objects need no reads.
        foreach(candidate in pending)R.acceptFallen(candidate);
        if(R.Start!=null && "Outcome" in R.Start) {
            local outcome=R.Start.Outcome;
            R.finish(this,outcome.Victory,outcome.Retreats,outcome.CompanyRetreated);
        }
        return result;
    };
});
D.MH.hook("scripts/contracts/contract",function(q) {
    q.setScreen = @(__original) function(screen,restart=true) {
        local result=__original(screen,restart);
        ::DynamicCharacterDossier.HonoursRuntime.settleArena(this,screen);return result;
    };
});
foreach(path in ["scripts/states/world_state","scripts/states/tactical_state"])D.MH.hook(path,function(q) {
    q.onDeserialize = @(__original) function(input) {::DynamicCharacterDossier.HonoursRuntime.reset();return __original(input);};
});
D.MH.hook("scripts/states/world_state",function(q) {
    q.onInit = @(__original) function() {
        // Campaign creation and fresh world initialization cannot retain a prior
        // tactical sheet. Returning from combat uses onCombatFinished instead.
        ::DynamicCharacterDossier.HonoursRuntime.reset();return __original();
    };
});
::Hooks.registerJS("ui/mods/dynamic_character_dossier/honours.js");
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/honours.css");
