// Internal UI projection and guarded captain-note actions. No campaign epoch or
// live actor reference belongs in the persistent personal-record supplement.
local D=::DynamicCharacterDossier;
D.CampaignEpoch <- 0;
D.Personalization <- {
    integral = function(value,minimum=0) {
        return ["integer","float"].find(typeof value)!=null && value>=minimum && value<=2147483647
            && value==value.tointeger();
    },
    ready = function() {
        local D=::DynamicCharacterDossier;
        return !D.Loading && "World" in getroottable() && "Flags" in ::World && ::World.Flags!=null
            && "State" in ::World && D.Characters.unwrap(::World.State)!=null;
    },
    advanceEpoch = function() { ::DynamicCharacterDossier.CampaignEpoch++; },
    screenReady = function(screen) {
        local D=::DynamicCharacterDossier;
        try {
            if(!this.ready() || screen==null || screen.m.JSHandle==null || screen.m.JSDataSourceHandle==null || !screen.isVisible())return false;
            // Notes remain available in a living brother's tactical Chronicle.
            // Admit only the current native screen, never a hidden old handle.
            local tactical="Tactical" in getroottable() && "isActive" in ::Tactical && ::Tactical.isActive();
            local state=tactical ? ("State" in ::Tactical ? D.Characters.unwrap(::Tactical.State) : null)
                : D.Characters.unwrap(::World.State);
            return state!=null && "m" in state && "CharacterScreen" in state.m && state.m.CharacterScreen==screen;
        } catch(e) {return false;}
    },
    details = function(data,view) {
        local D=::DynamicCharacterDossier,R=D.Records,S=D.Store;
        R.validate(data);
        local result={Epoch=D.CampaignEpoch,NotesRevision="PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0,
            Notes=R.notes(data),NoteLimit=R.NoteLimit,NoteTextLimit=R.NoteTextLimit,Stats=[],Families=[]};
        if("Recruitment" in data && "Recruitment" in D)result.Recruitment <- D.Recruitment.describe(data.Recruitment);
        local frozen=("Memorial" in view && view.Memorial) || ("Former" in view && view.Former);
        if("Extensions" in D && "Extensions" in data) {
            result.ExtensionRows <- [];
            foreach(owner,provider in data.Extensions.Providers)
                foreach(row in D.Extensions.getRows(owner,data)) {
                    // The saved status records the last accepted living state.
                    // A departed brother has no current combat benefit.
                    if(frozen)row.Enabled=false;
                    result.ExtensionRows.push(row);
                }
        }
        local best=R.best(data);
        if(best!=null) result.BestBattle <- best;
        if("BuiltinQueries" in D)result.TurningPoints <- D.BuiltinQueries.turningPoints(view);
        local observed=frozen ? "Frozen recorded total; earlier unrecorded events are not reconstructed."
            : "Recorded while dossier tracking was active; earlier unrecorded events are not reconstructed.";
        local counters=view.Counters;
        local arenaValue=counters.arena_victories;
        local battleService=counters.battles;
        if(frozen && "Death" in view && view.Death.Kind=="battle"
            && (!("BattleCredited" in view.Death) || view.Death.BattleCredited)) battleService=::Math.max(0,battleService-1);
        foreach(def in [
            {ID="arena_victories",Name="Lifetime arena victories",Value=arenaValue,
                Coverage=frozen ? "Frozen native arena victories at the end of service." : "Native arena victories, including victories before detailed tracking."},
            {ID="champion_kills",Name="Recorded champion kills",Value=S.count(data,"champion_kill"),Coverage=observed},
            {ID="company_retreats",Name="Recorded company retreats",Value=counters.company_retreats,Coverage=observed},
            {ID="undead_battles",Name="Recorded undead battles",Value=counters.undead_battles,
                Coverage=observed+" The initial hostile force was predominantly undead."},
            {ID="survivals",Name="Recorded rescues",Value=data.Survivals,Coverage=observed},
            {ID="current_permanent_injuries",Name=frozen ? "Final lasting injuries" : "Current lasting injuries",
                Value="CurrentPermanentInjuries" in view ? view.CurrentPermanentInjuries.len() : 0,
                Coverage=frozen ? "Frozen permanent injuries at the end of service, including older wounds." : "Current permanent injuries, including wounds from before tracking."}
        ]) result.Stats.push(def);
        if("Extensions" in D)foreach(stat in D.Extensions.recordStats(data))result.Stats.push(stat);
        local earned={};foreach(item in view.MilestoneList) earned[item.ID] <- item;
        foreach(spec in D.Milestones.Families) {
            local value=spec.Metric=="battles" ? battleService : spec.Metric=="days" ? view.DaysWithCompany
                : spec.Metric=="teaching" ? ("Extensions" in data ? data.Extensions.Students.len() : 0)
                : D.Milestones.value(data,{metric=spec.Metric},view.DaysWithCompany);
            local family={ID=spec.ID,Name=spec.Name,Value=value,Unit=spec.Unit};
            local definitions=[];
            foreach(def in D.Milestones.Catalogue) {
                local rank=D.Milestones.progression(def);
                if(rank==null || rank.family!=family.ID) continue;
                definitions.push({Definition=def,Rank=rank.rank});
            }
            definitions.sort(function(a,b){return a.Rank<b.Rank ? -1 : a.Rank>b.Rank ? 1 : 0;});
            family.Ranks <- [];
            local highest=0;
            foreach(entry in definitions) {
                local def=entry.Definition,has=def.id in earned;
                if(frozen && !has) continue;
                family.Ranks.push({ID=def.id,Name=def.name,Icon=has ? earned[def.id].Icon : "icon" in def ? def.icon : null,Day=has ? earned[def.id].Day : null,
                    Earned=has,Threshold=::Math.max(1,def.threshold)});
                if(has && entry.Rank>highest) highest=entry.Rank;
            }
            foreach(entry in definitions) if(!frozen && entry.Rank>highest && !(entry.Definition.id in earned)) {
                family.NextID <- entry.Definition.id;break;
            }
            result.Families.push(family);
        }
        // Archives retain the plain reward ledger in their immutable snapshot,
        // while this detached UI view receives descriptive, read-only bonuses.
        // Former views may pass through Details twice before reaching the UI.
        if(frozen && "DistinctionRuntime" in D && (!("Distinctions" in view)
            || !("EffectsEnabled" in view.Distinctions)))
            view.Distinctions <- D.DistinctionRuntime.projection(data,view);
        return result;
    },
    project = function(bro) {
        local D=::DynamicCharacterDossier;
        bro=D.Characters.unwrap(bro);
        local data=D.Characters.get(bro),view=::Dossier.get(bro);
        view.CurrentUpkeep <- D.UI.currentUpkeep(bro);
        view.PersonalDetails <- this.details(data,view);
        if("DistinctionRuntime" in D)view.Distinctions <- D.DistinctionRuntime.projection(data,view,bro);
        if("EpithetRuntime" in D)view.PersonalDetails.Epithets <- D.EpithetRuntime.projection(bro);
        if("HonoursRuntime" in D) {
            local notice=D.HonoursRuntime.peekNotice(data.UID);
            if(notice!=null)view.PersonalDetails.HonoursNotice <- notice;
        }
        return view;
    },
    captureContext = function(screen) {
        local D=::DynamicCharacterDossier;
        local context={Screen=screen,Epoch=D.CampaignEpoch,Flags=::World.Flags,WorldState=::World.State,
            Statistics="Statistics" in ::World ? ::World.Statistics : null,TacticalState="State" in ::Tactical ? ::Tactical.State : null,
            JSHandle=screen.m.JSHandle,DataSourceHandle=screen.m.JSDataSourceHandle};
        context.Roster <- D.Characters.unwrap(::World.getPlayerRoster());
        context.RosterOwner <- D.Characters.rosterOwner(context.Roster);
        context.TacticalActive <- ::Tactical.isActive();
        return context;
    },
    captureReply = function(screen,bro,context=null) {
        local D=::DynamicCharacterDossier;
        if(context==null)context=this.captureContext(screen);
        local data=D.Characters.get(bro),actorFlags=bro.getFlags();
        context.Brother <- bro;context.ActorFlags <- actorFlags;
        context.UID <- actorFlags.getAsInt("DCD.UID");context.Data <- data;
        context.NotesRevision <- "PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0;
        context.DistinctionRevision <- "Distinctions" in data ? data.Distinctions.Revision : 0;
        return context;
    },
    refreshRejected = function(guard,predicate,error=null,details="") {
        local D=::DynamicCharacterDossier;
        if("TestMode" in D && D.TestMode) {
            // Diagnostics must not throw, replay an action or expose note text.
            try {
                local uid=typeof guard=="table" && "UID" in guard ? guard.UID : 0;
                local epoch=typeof guard=="table" && "Epoch" in guard ? guard.Epoch : null;
                ::logWarning("[DCD] REFRESH_GUARD predicate="+predicate+" uid="+uid
                    +" epoch="+D.CampaignEpoch+" expectedEpoch="+epoch
                    +(details=="" ? "" : " "+details)+(error==null ? "" : " exception="+error));
            } catch(loggingError) {}
        }
        return false;
    },
    replyCurrent = function(guard) {
        local D=::DynamicCharacterDossier,bro=guard.Brother,data=guard.Data,screen=guard.Screen;
        try {
            // Complete native reads before checking the captured owners again.
            // A getter may trigger a load, removal or screen transition.
            local selection=D.Characters.resolveSelection(bro.getID(),guard.UID);
            local visible=this.screenReady(screen),active=::Tactical.isActive();
            local state=D.Characters.unwrap(active ? ::Tactical.State : ::World.State),member=false;
            // Screen and combat getters can also replace the roster or change
            // the actor's UID/liveness without replacing campaign flags.
            local roster=D.Characters.unwrap(::World.getPlayerRoster()),actorFlags=bro.getFlags();
            local uid=actorFlags.getAsInt("DCD.UID");
            local members=roster.getAll(),alive=D.Characters.alive(bro);
            foreach(candidate in members)if(D.Characters.unwrap(candidate)==bro)member=true;
            // Keep the original short-circuit order and all owner/revision gates.
            if(!visible)return this.refreshRejected(guard,"screen_visible");
            if(!alive)return this.refreshRejected(guard,"actor_alive");
            if(!member)return this.refreshRejected(guard,"roster_member");
            if(selection.Brother!=bro)return this.refreshRejected(guard,selection.Ambiguous ? "selection_ambiguous" : "selected_actor");
            if(selection.Ambiguous)return this.refreshRejected(guard,"selection_ambiguous");
            if(D.Loading)return this.refreshRejected(guard,"campaign_loading");
            if(guard.Epoch!=D.CampaignEpoch)return this.refreshRejected(guard,"campaign_epoch");
            if(guard.Flags!=::World.Flags)return this.refreshRejected(guard,"world_flags_owner");
            if(guard.WorldState!=::World.State)return this.refreshRejected(guard,"world_state_owner");
            if(guard.Statistics!=("Statistics" in ::World ? ::World.Statistics : null))
                return this.refreshRejected(guard,"statistics_owner");
            local owner=D.Characters.rosterOwner(roster);
            if(!D.Characters.sameRosterOwner(guard.RosterOwner,owner))
                return this.refreshRejected(guard,"roster_owner",null,"rosterType="+(typeof roster)
                    +" capturedOwner="+(guard.RosterOwner!=null)+" currentOwner="+(owner!=null)
                    +" readSame="+(guard.RosterOwner!=null && owner!=null && guard.RosterOwner.Read==owner.Read)
                    +" writeSame="+(guard.RosterOwner!=null && owner!=null && guard.RosterOwner.Write==owner.Write));
            if(guard.TacticalActive!=active)return this.refreshRejected(guard,"tactical_active");
            if(guard.TacticalState!=("State" in ::Tactical ? ::Tactical.State : null))
                return this.refreshRejected(guard,"tactical_state_owner");
            if(state==null)return this.refreshRejected(guard,"active_state");
            if(!("m" in state) || !("CharacterScreen" in state.m) || state.m.CharacterScreen!=screen)
                return this.refreshRejected(guard,"character_screen_owner");
            if(screen.m.JSHandle!=guard.JSHandle)return this.refreshRejected(guard,"screen_handle");
            if(screen.m.JSDataSourceHandle!=guard.DataSourceHandle)return this.refreshRejected(guard,"datasource_handle");
            if(actorFlags!=guard.ActorFlags)return this.refreshRejected(guard,"actor_flags_owner");
            if(uid!=guard.UID)return this.refreshRejected(guard,"actor_uid");
            if(bro.m.DCDData!=data)return this.refreshRejected(guard,"actor_data_owner");
            if(guard.NotesRevision!=("PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0))
                return this.refreshRejected(guard,"notes_revision");
            if(guard.DistinctionRevision!=("Distinctions" in data ? data.Distinctions.Revision : 0))
                return this.refreshRejected(guard,"distinction_revision");
            return true;
        } catch(e) {return this.refreshRejected(guard,"exception",e);}
    },
    nativeReply = function(screen,bro,response,converted=null,guard=null) {
        local D=::DynamicCharacterDossier;
        if(guard==null)guard=this.captureReply(screen,bro);
        try {
            if(converted==null)converted=::UIDataHelper.convertEntityToUIData(bro,null);
        } catch(e) {::logWarning("[DCD] CHARACTER_REFRESH conversion failed: "+e);}
        local matchingNative=typeof converted=="table" && "id" in converted && converted.id==bro.getID()
            && "character" in converted && typeof converted.character=="table";
        // Native conversion can run callbacks. Publish only the same owners and
        // revisions; a committed action must never be replayed to refresh its UI.
        local failure={Success=false,Message="The company changed. Reopen the character screen."};
        if(!this.replyCurrent(guard))return failure;
        local predicate=response.Dossier.UID!=guard.UID ? "reply_uid"
            : response.Dossier.PersonalDetails.Epoch!=guard.Epoch ? "reply_epoch"
            : response.Dossier.PersonalDetails.NotesRevision!=guard.NotesRevision ? "reply_notes_revision"
            : "Distinctions" in response.Dossier && response.Dossier.Distinctions.Revision!=guard.DistinctionRevision
                ? "reply_distinction_revision" : null;
        if(predicate!=null) {
            this.refreshRejected(guard,predicate);
            return failure;
        }
        if(matchingNative)response.Brother <- converted;
        return response;
    },
    action = function(request,screen=null) {
        local D=::DynamicCharacterDossier;
        local failure=function(message){return {Success=false,Message=message};};
        if(!this.ready()) return failure("The company record is unavailable while a campaign is loading or closed.");
        local context=null;
        try {context=this.captureContext(screen);}catch(e){return failure("Captain's notes require the current visible character screen.");}
        if(!this.screenReady(screen))return failure("Captain's notes require the current visible character screen.");
        if(typeof request!="table" || !("action" in request) || typeof request.action!="string"
            || ["add","edit","delete"].find(request.action)==null) return failure("Unknown captain-note action.");
        foreach(key in ["entityId","dossierUID","epoch","revision"])
            if(!(key in request) || !this.integral(request[key],key=="dossierUID" ? 1 : 0)) return failure("The selected brother is no longer current.");
        if(request.epoch!=D.CampaignEpoch) return failure("The campaign changed. Reopen the company record before editing.");
        local selection=D.Characters.resolveSelection(request.entityId,request.dossierUID);
        if(selection.Ambiguous)return failure("The selected identity is ambiguous.");
        local bro=selection.Brother;
        if(bro==null)return failure("The selected brother is no longer in the company.");
        local noteID="noteId" in request ? request.noteId : null;
        if(request.action=="add" && noteID!=null) return failure("A new captain's note cannot reuse an existing note ID.");
        if(request.action!="add" && !this.integral(noteID,1)) return failure("Select a recorded captain's note.");
        if(noteID!=null) noteID=noteID.tointeger();
        local text="text" in request ? request.text : null;
        local guard=this.captureReply(screen,bro,context),day=D.Characters.day();
        if(guard.UID!=request.dossierUID || !this.replyCurrent(guard))return failure("The company changed. Reopen the character screen.");
        local response=D.Records.mutateNote(guard.Data,request.action,noteID,text,request.revision.tointeger(),day);
        // A CAS conflict or retained note disappearing needs a detached current
        // record for review. Neither condition may retry or rebase the draft.
        local refresh=!response.Success && "Reason" in response && ["revision_conflict","note_missing"].find(response.Reason)!=null;
        if(refresh) response.RefreshRequired <- true;
        if(response.Success || refresh) response.Dossier <- this.project(bro);
        return response;
    }
};
D.MH.hook("scripts/states/world_state",function(q) {
    q.onDeserialize = @(__original) function(input) {
        ::DynamicCharacterDossier.Personalization.advanceEpoch();
        return __original(input);
    };
});
D.MH.hook("scripts/statistics/statistics_manager",function(q) {
    q.create = @(__original) function() {
        ::DynamicCharacterDossier.Personalization.advanceEpoch();
        return __original();
    };
});
D.MH.hook("scripts/ui/screens/character/character_screen",function(q) {
    q.onDCDPersonalAction <- function(request) { return ::DynamicCharacterDossier.Personalization.action(request,this); };
    q.onDCDHonoursNotice <- function(request) {
        local D=::DynamicCharacterDossier;
        if(!("HonoursRuntime" in D) || !("DistinctionRuntime" in D) || !D.DistinctionRuntime.screenReady(this)
            || typeof request!="table" || !("milestoneIds" in request) || typeof request.milestoneIds!="array")return false;
        foreach(key in ["entityId","dossierUID","epoch","battleId"])
            if(!(key in request) || !D.Personalization.integral(request[key],key=="dossierUID" || key=="battleId" ? 1 : 0))return false;
        if(request.epoch!=D.CampaignEpoch)return false;
        foreach(bro in ::World.getPlayerRoster().getAll())
            if(D.Characters.active(bro) && bro.isAlive() && bro.getID()==request.entityId
                && bro.getFlags().getAsInt("DCD.UID")==request.dossierUID)
                return D.HonoursRuntime.acknowledgeNotice(request.dossierUID,request.epoch,request.battleId,request.milestoneIds);
        return false;
    };
    q.general_onUpdateNameAndTitle = @(__original) function(data) {
        local D=::DynamicCharacterDossier,bro=null,before=null;
        try {
            if(D.Personalization.ready() && typeof data=="array" && data.len()>0 && D.Personalization.integral(data[0])) {
                before={Epoch=D.CampaignEpoch,Flags=::World.Flags,State=::World.State,
                    WorldState=D.Characters.unwrap(::World.State),Statistics="Statistics" in ::World ? ::World.Statistics : null};
                before.Roster <- D.Characters.unwrap(::World.getPlayerRoster());
                before.RosterOwner <- D.Characters.rosterOwner(before.Roster);
                local ambiguous=false;
                foreach(candidate in before.Roster.getAll()) {
                    candidate=D.Characters.unwrap(candidate);
                    if(candidate.getID()!=data[0])continue;
                    if(bro!=null)ambiguous=true;
                    bro=candidate;
                }
                if(bro!=null && !ambiguous) {
                    before.Data <- D.Characters.get(bro);before.ActorFlags <- bro.getFlags();
                    before.UID <- before.ActorFlags.getAsInt("DCD.UID");
                    before.Name <- bro.getNameOnly();before.Title <- bro.getTitle();
                } else before=null;
            }
        } catch(e) {before=null;::logWarning("[DCD] RENAME capture failed: "+e);}
        local current=function() {
            if(before==null || !("Data" in before))return null;
            // All actor/world getters precede the final exact owner checks.
            // Preserve the native rename without observing a replaced campaign.
            local name=bro.getNameOnly(),title=bro.getTitle(),day=D.Characters.day();
            local roster=D.Characters.unwrap(::World.getPlayerRoster()),members=roster.getAll(),member=false;
            foreach(candidate in members)if(D.Characters.unwrap(candidate)==bro)member=true;
            local worldState=D.Characters.unwrap(::World.State),lastRoster=D.Characters.unwrap(::World.getPlayerRoster());
            local flags=bro.getFlags(),uid=flags.getAsInt("DCD.UID"),alive=D.Characters.alive(bro);
            if(!member || !alive || D.Loading || before.Epoch!=D.CampaignEpoch || before.Flags!=::World.Flags
                || before.State!=::World.State || before.WorldState!=worldState
                || before.Statistics!=("Statistics" in ::World ? ::World.Statistics : null)
                || !D.Characters.sameRosterOwner(before.RosterOwner,D.Characters.rosterOwner(roster))
                || !D.Characters.sameRosterOwner(before.RosterOwner,D.Characters.rosterOwner(lastRoster)) || flags!=before.ActorFlags || uid!=before.UID
                || bro.m.DCDData!=before.Data || before.Data.UID!=uid)return null;
            return {Name=name,Title=title,Day=day};
        };
        // Capturing the initial names may itself call native getters.
        try {if(current()==null)before=null;}catch(e){before=null;}
        local observe=function() {
            local now=current();
            return now!=null && D.Records.recordNameChange(before.Data,before.Name,before.Title,now.Name,now.Title,now.Day);
        };
        local result=null;
        try {result=__original(data);} catch(e) {
            // Native setters run before UI conversion. If conversion fails,
            // retain the actual committed name while preserving the native error.
            try {observe();} catch(observationError) {::logWarning("[DCD] RENAME observation failed after native error: "+observationError);}
            throw e;
        }
        try {
            local recorded=observe();
            if(typeof result=="table") {
                if(recorded) {
                    local projection=D.Personalization.project(bro);
                    if(current()!=null)result.dossier <- projection;
                    else if("dossier" in result)delete result.dossier;
                } else if(current()==null && "dossier" in result)delete result.dossier;
            }
        }
        catch(e) {::logWarning("[DCD] RENAME observation failed: "+e);}
        return result;
    };
});
