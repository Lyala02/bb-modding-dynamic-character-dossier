// Process-only handles, subscriptions and settled notifications. Saved actor
// facts remain exclusively in core/extensions; no callback or token is saved.
local D=::DynamicCharacterDossier;
local handles={},handleOrder=[],nextToken=0,subscriptions={},listeners={},packets=[],baselines={},commitWitnesses={},dispatchBatch=[],dispatchReserved=0;
local contextEpoch=D.CampaignEpoch,contextFlags=null,seenContext=false,readyEpoch=null,dispatching=false,battlePending=false,queueSaturated=false;
D.ExtensionRuntime <- {
    ExtensionVersion=1,MaxHandles=256,MaxPackets=256,MaxCallbacks=8,MaxBaselineFacts=D.Store.FactTypeLimit,MaxCommitWitnesses=256,
    Events=["campaignReady","campaignReset","battleSettled","departure","factAccepted","milestoneEarned"],
    ready=function() {
        try{return !::DynamicCharacterDossier.Loading && ::DynamicCharacterDossier.Personalization.ready();}catch(e){return false;}
    },
    settled=function() {
        local D=::DynamicCharacterDossier;
        if(!this.ready())return false;
        try {
            if("Tactical" in getroottable() && "isActive" in ::Tactical && ::Tactical.isActive())return false;
            if("DistinctionRuntime" in D && D.DistinctionRuntime.locked())return false;
            local state=D.Characters.unwrap(::World.State);
            return !D.Characters.callable(state,"getCombatStartTime") || state.getCombatStartTime()==0;
        }catch(e){return false;}
    },
    day=function() {try {return this.ready() ? ::DynamicCharacterDossier.Characters.day() : null;}catch(e){return null;}},
    warn=function(message) {try {::logWarning("[DCD] EXTENSION "+message);}catch(e){}},
    purgeHandles=function() {
        local kept=[];
        foreach(token in clone handleOrder)if(token in handles) {
            local bound=handles[token];
            if(this.resolve(bound.Owner,{UID=bound.UID,Epoch=bound.Epoch,Token=token})==null) {if(token in handles)delete handles[token];}
            else if(token in handles)kept.push(token);
        }
        handleOrder=kept;
    },
    capture=function(owner,actor) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.owner(owner);
        if(!this.ready())return null;
        try {
            actor=D.Characters.unwrap(actor);
            if(!D.Characters.active(actor) || !D.Characters.alive(actor))return null;
            local epoch=D.CampaignEpoch,worldFlags=::World.Flags,actorFlags=actor.getFlags(),data=D.Characters.get(actor);
            if(!this.ready() || epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || actorFlags!=actor.getFlags()
                || !D.Characters.active(actor) || !D.Characters.alive(actor) || actor.m.DCDData!=data
                || data.UID!=D.Characters.savedUID(actorFlags))return null;
            // Native membership, liveness and UID reads above may run hooks.
            // Compare actor flags again after those reads, before exposing any
            // bound authority; the plain context/data checks then finish it.
            if(actor.getFlags()!=actorFlags)return null;
            if(epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || actor.m.DCDData!=data)return null;
            if(seenContext && (contextEpoch!=epoch || contextFlags!=worldFlags))this.reset("owner");
            if(epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || actor.m.DCDData!=data)return null;
            foreach(token,bound in handles)if(bound.Owner==owner && bound.Actor==actor && bound.UID==data.UID
                && bound.Epoch==epoch && bound.WorldFlags==worldFlags && bound.ActorFlags==actorFlags && bound.Data==data)
                return {UID=data.UID,Epoch=epoch,Token=token};
            this.purgeHandles();
            if(!D.Characters.alive(actor) || epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || actor.m.DCDData!=data || actor.getFlags()!=actorFlags)return null;
            if(epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || actor.m.DCDData!=data)return null;
            if(nextToken>=D.Store.Maximum)throw "Extension actor token namespace is exhausted";
            nextToken++;
            if(handleOrder.len()>=this.MaxHandles) {delete handles[handleOrder[0]];handleOrder.remove(0);}
            handles[nextToken] <- {Owner=owner,Actor=actor,UID=data.UID,Epoch=epoch,WorldFlags=worldFlags,ActorFlags=actorFlags,Data=data};
            handleOrder.push(nextToken);return {UID=data.UID,Epoch=epoch,Token=nextToken};
        }catch(e){this.warn("capture rejected: "+e);return null;}
    },
    resolve=function(owner,handle) {
        if(!this.ready() || typeof handle!="table" || handle.getdelegate()!=null || handle.len()!=3
            || !("UID" in handle) || typeof handle.UID!="integer" || !("Epoch" in handle) || typeof handle.Epoch!="integer"
            || !("Token" in handle) || typeof handle.Token!="integer" || !(handle.Token in handles))return null;
        local bound=handles[handle.Token],D=::DynamicCharacterDossier;
        if(bound.Owner!=owner || bound.UID!=handle.UID || bound.Epoch!=handle.Epoch || bound.Epoch!=D.CampaignEpoch
            || bound.WorldFlags!=::World.Flags)return null;
        try {
            local actor=D.Characters.unwrap(bound.Actor);
            if(!D.Characters.active(actor) || !D.Characters.alive(actor) || actor.getFlags()!=bound.ActorFlags
                || D.Characters.savedUID(bound.ActorFlags)!=bound.UID || !D.Characters.active(actor)
                || !("DCDData" in actor.m) || actor.m.DCDData!=bound.Data || bound.Data.UID!=bound.UID)return null;
            // The last roster read can run native hooks after the earlier flag
            // check. Re-read flags only after every membership/liveness/UID
            // admission, then finish with direct campaign/data comparisons.
            if(!D.Characters.alive(actor) || actor.getFlags()!=bound.ActorFlags)return null;
            if(D.Loading || bound.Epoch!=D.CampaignEpoch || bound.WorldFlags!=::World.Flags || actor.m.DCDData!=bound.Data)return null;
            return actor;
        }catch(e){return null;}
    },
    isReady=function() {
        local D=::DynamicCharacterDossier;
        return this.settled() && D.Extensions.Frozen && readyEpoch==D.CampaignEpoch
            && contextEpoch==D.CampaignEpoch && contextFlags==::World.Flags;
    },
    writable=function(owner,handle) {
        local D=::DynamicCharacterDossier;
        // Capture/thin reads may prepare a consumer before readiness, but an
        // accepted public write needs an established current observer baseline.
        if(!this.isReady())return null;
        local actor=this.resolve(owner,handle);
        return this.isReady() ? actor : null;
    },
    deliveryCurrent=function(envelope) {
        local D=::DynamicCharacterDossier;
        // Statistics construction advances the epoch before the native world
        // owner exists. Drop ownerless resets; the first settled tick publishes
        // reset/readiness for the actual owner. Never interrupt native create.
        if(!("World" in getroottable()) || ::World==null || !("Flags" in ::World) || ::World.Flags==null)return false;
        if(envelope.Epoch!=D.CampaignEpoch || envelope.Flags!=::World.Flags)return false;
        if(envelope.Authority==null)return true;
        try {
            local bound=envelope.Authority,actor=D.Characters.unwrap(bound.Actor);
            if(actor==null || actor.getFlags()!=bound.ActorFlags || actor.m.DCDData!=bound.Data
                || bound.Data.UID!=bound.UID || D.Characters.savedUID(bound.ActorFlags)!=bound.UID)return false;
            // Finish native flag reads before comparing the plain world owner:
            // a getter can cross an epoch/load boundary during publication.
            if(actor.getFlags()!=bound.ActorFlags || actor.m.DCDData!=bound.Data)return false;
            return envelope.Epoch==D.CampaignEpoch && envelope.Flags==::World.Flags;
        }catch(e){return false;}
    },
    enqueue=function(event,fields=null,authority=null) {
        local D=::DynamicCharacterDossier;
        if(this.Events.find(event)==null)throw "Unknown extension notification event";
        if(fields==null)fields={};D.Store.validateFields(fields);
        foreach(key,value in fields)if(["Version","Event","Epoch","Day"].find(key)!=null)throw "Reserved extension notification field";
        local epoch=D.CampaignEpoch,flags="World" in getroottable() && "Flags" in ::World ? ::World.Flags : null;
        local packet={Version=1,Event=event,Epoch=epoch,Day=this.day()};
        if(epoch!=D.CampaignEpoch || ("World" in getroottable() && "Flags" in ::World && flags!=::World.Flags))return false;
        foreach(key,value in fields)packet[key] <- value;
        // Preserve admitted observations. Before readiness, reserve its one
        // control slot so a bounded backlog cannot omit campaignReady.
        local capacity=this.MaxPackets-(readyEpoch!=epoch && event!="campaignReady" && event!="campaignReset" ? 1 : 0);
        if(packets.len()+dispatchReserved>=capacity) {
            if(!queueSaturated)this.warn("notification capacity reached; remaining current observations deferred");
            queueSaturated=true;return false;
        }
        local envelope={Epoch=epoch,Flags=flags,Packet=packet,Authority=authority,NextListener=0};
        if(!this.deliveryCurrent(envelope))return false;
        packets.push(envelope);return true;
    },
    reset=function(reason="epoch") {
        handles={};handleOrder=[];baselines={};commitWitnesses={};packets=[];dispatchBatch=[];dispatchReserved=0;battlePending=false;readyEpoch=null;queueSaturated=false;
        contextEpoch=::DynamicCharacterDossier.CampaignEpoch;
        contextFlags="World" in getroottable() && "Flags" in ::World ? ::World.Flags : null;seenContext=true;
        // Token allocation and startup registration never rewind on rollback.
        this.enqueue("campaignReset",{Reason=reason});return true;
    },
    subscribe=function(owner,event,callback) {
        local E=::DynamicCharacterDossier.Extensions;E.startup();E.owner(owner);
        if(typeof event!="string" || this.Events.find(event)==null || typeof callback!="function")throw "Invalid extension subscription";
        if(!E.available(owner))E.provider(owner,true);
        if(!(owner in subscriptions))subscriptions[owner] <- [];
        if(subscriptions[owner].len()>=this.MaxCallbacks)throw "Extension provider callback limit reached";
        foreach(existing in subscriptions[owner])if(existing.Event==event && existing.Callback==callback)throw "Duplicate extension subscription";
        subscriptions[owner].push({Event=event,Callback=callback});
        if(!(event in listeners))listeners[event] <- [];
        listeners[event].push({Owner=owner,Callback=callback});return true;
    },
    deferDelivery=function(pending,start) {
        local deferred=[];
        for(local i=start;i<pending.len();i++)if(this.deliveryCurrent(pending[i]))deferred.push(pending[i]);
        deferred.extend(packets);packets=deferred;
        dispatchReserved=0;dispatchBatch=[];dispatching=false;
        if(packets.len()>this.MaxPackets)throw "Extension deferred notification capacity exceeded";
        return false;
    },
    dispatch=function() {
        if(dispatching || !::DynamicCharacterDossier.Extensions.Frozen || readyEpoch!=::DynamicCharacterDossier.CampaignEpoch || !this.settled())return false;
        dispatching=true;local pending=packets;packets=[];queueSaturated=false;dispatchBatch=pending;dispatchReserved=pending.len();
        try {
            foreach(index,envelope in pending) {
                if(!this.deliveryCurrent(envelope)) {if(dispatchReserved>0)dispatchReserved--;continue;}
                if(!this.settled())return this.deferDelivery(pending,index);
                local routes=envelope.Packet.Event in listeners ? listeners[envelope.Packet.Event] : [];
                for(local i=envelope.NextListener;i<routes.len();i++) {
                    if(!this.settled())return this.deferDelivery(pending,index);
                    // The settled native getter can replace the world owner.
                    // Re-admit this exact envelope after that last native read.
                    if(!this.deliveryCurrent(envelope))break;
                    local listener=routes[i];
                    // Advance before calling: a pause after this listener must
                    // resume the remaining listeners without repeating it.
                    envelope.NextListener=i+1;
                    try {listener.Callback(::DynamicCharacterDossier.Store.copy(envelope.Packet));}
                    catch(e){this.warn("callback failed owner="+listener.Owner+" event="+envelope.Packet.Event+": "+e);}
                }
                if(dispatchReserved>0)dispatchReserved--;
            }
        }catch(e){dispatching=false;dispatchReserved=0;dispatchBatch=[];throw e;}
        dispatching=false;dispatchReserved=0;dispatchBatch=[];return true;
    },
    snapshot=function(data) {
        local D=::DynamicCharacterDossier,S=D.Store;
        if(data.Counts.len()>this.MaxBaselineFacts || data.Milestones.len()>this.MaxBaselineFacts)throw "Extension notification baseline exceeds bounded fact capacity";
        local result={Identity=data,Counts=S.copy(data.Counts),Milestones=S.copy(data.Milestones),Metrics={}};
        D.Extensions.validateSaved(data);
        if("Extensions" in data)foreach(owner,state in data.Extensions.Providers)foreach(id,value in state.Metrics)
            result.Metrics[id] <- {Owner=owner,Value=value};
        return result;
    },
    adoptCommitted=function(actor,before,after) {
        local D=::DynamicCharacterDossier;
        if(!this.settled())return false;
        try {
            if(seenContext && (contextEpoch!=D.CampaignEpoch || contextFlags!=::World.Flags))this.reset("owner");
            if(!seenContext) {contextEpoch=D.CampaignEpoch;contextFlags=::World.Flags;seenContext=true;}
            local epoch=D.CampaignEpoch,worldFlags=::World.Flags;
            actor=D.Characters.unwrap(actor);
            if(actor==null || typeof before!="table" || typeof after!="table" || !("UID" in before) || !("UID" in after)
                || before.UID!=after.UID || !D.Characters.active(actor) || !D.Characters.alive(actor) || actor.m.DCDData!=after)return false;
            local key=after.UID.tostring(),flags=actor.getFlags(),baseline=null;
            if(key in baselines)baseline=baselines[key];
            else if(key in commitWitnesses)baseline=commitWitnesses[key];
            if(baseline!=null && (baseline.Identity!=before || baseline.ActorIdentity!=actor || baseline.ActorFlags!=flags))return false;
            if(D.Characters.savedUID(flags)!=after.UID)return false;
            D.Store.validateSaved(after,after.UID);D.Extensions.validateSaved(after);
            local first=null;
            if(baseline==null) {
                if(commitWitnesses.len()>=this.MaxCommitWitnesses)throw "Extension native commit witness capacity reached";
                D.Store.validateSaved(before,before.UID);
                first=this.snapshot(before);
                // The before object can contain a long life. Retain only its
                // bounded fact projections and the exact accepted after owner.
                first.Identity=after;first.ActorIdentity <- actor;first.ActorFlags <- flags;
                first.Epoch <- epoch;first.WorldFlags <- worldFlags;
            }
            if(!this.settled() || !D.Characters.active(actor) || !D.Characters.alive(actor)
                || actor.getFlags()!=flags || D.Characters.savedUID(flags)!=after.UID || actor.getFlags()!=flags)return false;
            if(epoch!=D.CampaignEpoch || worldFlags!=::World.Flags || contextEpoch!=epoch || contextFlags!=worldFlags || actor.m.DCDData!=after)return false;
            // Explicit internal native commit recognition preserves prior facts
            // for the next diff. Old handles still point to before and fail.
            if(first!=null)commitWitnesses[key] <- first;
            else baseline.Identity=after;
            foreach(batch in [packets,dispatchBatch])foreach(envelope in batch)if(envelope.Epoch==epoch && envelope.Flags==worldFlags
                && envelope.Authority!=null && envelope.Authority.Actor==actor && envelope.Authority.ActorFlags==flags
                && envelope.Authority.Data==before && envelope.Authority.UID==after.UID)envelope.Authority.Data=after;
            return true;
        }catch(e){this.warn("committed native baseline rejected: "+e);return false;}
    },
    changes=function(uid,data,prior,current) {
        local authority={Actor=current.ActorIdentity,ActorFlags=current.ActorFlags,Data=data,UID=uid};
        foreach(type,count in current.Counts) {
            local previous=type in prior.Counts ? prior.Counts[type] : 0;
            if(count>previous) {
                if(!this.enqueue("factAccepted",{UID=uid,Kind="memory",Type=type,Count=count,Amount=count-previous},authority))return false;
                prior.Counts[type] <- count;
            }
        }
        foreach(id,row in current.Metrics) {
            local previous=id in prior.Metrics ? prior.Metrics[id].Value : 0;
            if(row.Value>previous) {
                if(!this.enqueue("factAccepted",{UID=uid,Kind="metric",ID=id,Value=row.Value,Amount=row.Value-previous,Source=row.Owner},authority))return false;
                prior.Metrics[id] <- {Owner=row.Owner,Value=row.Value};
            }
        }
        foreach(id,day in current.Milestones)if(!(id in prior.Milestones)) {
            local detail=id in data.MilestoneDetails ? data.MilestoneDetails[id] : null;
            if(!this.enqueue("milestoneEarned",{UID=uid,ID=id,AwardDay=day,Observed=day!=null,Source=detail!=null ? detail.source : "unknown"},authority))return false;
            prior.Milestones[id] <- day;
        }
        return true;
    },
    // Settled campaign and world-flag fence shared by the roster walk and the
    // publication check. recordTeaching's epoch, flag and DCDData test is a
    // different predicate and stays at that call site.
    sameNotificationOwner=function(D,epoch,flags) {
        return this.settled() && epoch==D.CampaignEpoch && flags==::World.Flags;
    },
    observeRoster=function(D) {
        local current={},observations=[],roster=::World.getPlayerRoster().getAll(),epoch=D.CampaignEpoch,flags=::World.Flags;
        if(roster.len()>this.MaxHandles)throw "Extension roster exceeds bounded live capacity";
        foreach(member in roster) {
            local actor=D.Characters.unwrap(member);
            if(actor==null || !D.Characters.active(actor))continue;
            // A dead actor still in the native roster has not departed yet.
            local data=D.Characters.alive(actor) ? D.Characters.get(actor) : "DCDData" in actor.m ? actor.m.DCDData : null;
            if(data==null)continue;
            local uid=data.UID,key=uid.tostring();if(key in current)throw "Ambiguous extension roster identity";
            local snapshot=this.snapshot(data);snapshot.ActorIdentity <- actor;snapshot.ActorFlags <- actor.getFlags();current[key] <- snapshot;
            observations.push({Actor=actor,Data=data,Flags=actor.getFlags(),UID=uid});
        }
        foreach(observation in observations)if(!D.Characters.active(observation.Actor) || observation.Actor.m.DCDData!=observation.Data
            || observation.Actor.getFlags()!=observation.Flags || D.Characters.savedUID(observation.Flags)!=observation.UID)
            throw "Extension roster identity changed during observation";
        if(!this.sameNotificationOwner(D,epoch,flags))throw "Extension notification owner changed during observation";
        return {Current=current,Epoch=epoch,Flags=flags};
    },
    enqueueRoster=function(D,initial,observed) {
        local current=observed.Current,epoch=observed.Epoch,flags=observed.Flags;
        // Ready is the first publication for a new settled epoch. A native
        // reward may have completed before this first baseline; its internal
        // commit witness contributes only the accepted current delta.
        if(initial && !this.enqueue("campaignReady",{}))throw "Extension readiness control slot is unavailable";
        local nextBaselines={};
        // Departure/lifecycle admission precedes fact deltas. At most the256
        // previously observed actors can depart in this single bounded pass.
        if(!initial)foreach(key,prior in baselines)if(!(key in current)) {
            if(!this.enqueue("departure",{UID=key.tointeger(),Reason="left_roster"}))nextBaselines[key] <- prior;
        }
        if(battlePending && this.enqueue("battleSettled",{}))battlePending=false;
        foreach(key,snapshot in current) {
            local data=snapshot.Identity,prior=null;
            if(key in commitWitnesses) {
                local witness=commitWitnesses[key];
                if(witness.Epoch==epoch && witness.WorldFlags==flags && witness.Identity==data
                    && witness.ActorIdentity==snapshot.ActorIdentity && witness.ActorFlags==snapshot.ActorFlags)prior=witness;
            }
            else if(!initial)prior=key in baselines ? baselines[key] : {Identity=data,Counts={},Milestones={},Metrics={}};
            // Unexpected data replacement is a new baseline, never a replay of
            // the replaced object's observed or rolled-back facts.
            if(prior!=null && prior.Identity==data) {
                // Advance only admitted fact markers. Unpublished current
                // deltas resume next tick, without copying any history.
                this.changes(data.UID,data,prior,snapshot);
                prior.ActorIdentity <- snapshot.ActorIdentity;prior.ActorFlags <- snapshot.ActorFlags;
                nextBaselines[key] <- prior;
            }
            else nextBaselines[key] <- snapshot;
        }
        if(!this.sameNotificationOwner(D,epoch,flags))throw "Extension notification owner changed before publication";
        baselines=nextBaselines;commitWitnesses={};
        if(initial)readyEpoch=D.CampaignEpoch;
        return this.dispatch();
    },
    tick=function() {
        local D=::DynamicCharacterDossier;
        if(dispatching || !this.settled())return false;
        if(seenContext && (contextEpoch!=D.CampaignEpoch || contextFlags!=::World.Flags))this.reset("owner");
        contextEpoch=D.CampaignEpoch;contextFlags=::World.Flags;seenContext=true;
        D.Extensions.freeze();
        local initial=readyEpoch!=D.CampaignEpoch;
        // Callback-created observations from the previous batch drain first;
        // each settled tick dispatches at most one bounded batch.
        if(!initial && packets.len()>0)return this.dispatch();
        return this.enqueueRoster(D,initial,this.observeRoster(D));
    },
    increment=function(owner,handle,id,amount=1) {
        local actor=this.writable(owner,handle);if(actor==null)return false;
        local D=::DynamicCharacterDossier,day=D.Characters.day();
        if(this.writable(owner,handle)!=actor)return false;
        local result=D.Extensions.increment(owner,actor.m.DCDData,id,amount,day);
        if(result.Awards.len()>0 && "DistinctionRuntime" in D)D.DistinctionRuntime.Pending=true;
        return D.Store.copy(result);
    },
    setPresentation=function(owner,handle,id,row) {
        local actor=this.writable(owner,handle);if(actor==null)return false;
        local D=::DynamicCharacterDossier;
        D.Extensions.plain(row,["Title","Text","Icon","Day","Enabled"],"invalid presentation input");
        local day=D.Characters.day();
        local state=D.Extensions.state(owner,actor.m.DCDData),statusOnly=false;
        if(state!=null && id in state.Presentations) {
            local saved=state.Presentations[id];
            statusOnly=saved.Title==row.Title && saved.Text==row.Text && saved.Icon==row.Icon && saved.Day==row.Day;
        }
        if(!statusOnly && row.Day!=day)throw "New presentation content must use the current observed campaign day";
        if(this.writable(owner,handle)!=actor)return false;
        return D.Extensions.setPresentation(owner,actor.m.DCDData,id,row);
    },
    recordTeaching=function(owner,teacherHandle,studentHandle,options) {
        local D=::DynamicCharacterDossier,E=D.Extensions;
        E.plain(options,["source"],"invalid completed lesson options");E.id(owner,options.source);
        E.requireRuntime(owner);
        local teacher=this.writable(owner,teacherHandle),student=this.writable(owner,studentHandle);
        if(teacher==null || student==null)return false;
        // The second admission may call native membership methods. Recheck both
        // exact handles immediately before staging the two-participant commit.
        local day=D.Characters.day();
        if(this.writable(owner,teacherHandle)!=teacher || this.writable(owner,studentHandle)!=student)return false;
        // Student admission may invoke a native roster hook that changes the
        // already-checked teacher. Compare both pinned flag/data owners after
        // all native participant reads before the pure atomic transaction.
        local teacherBound=handles[teacherHandle.Token],studentBound=handles[studentHandle.Token];
        if(!D.Characters.alive(teacher) || !D.Characters.alive(student)
            || teacher.getFlags()!=teacherBound.ActorFlags || student.getFlags()!=studentBound.ActorFlags)return false;
        // Those final native flag reads can themselves enter combat/loading.
        // Require settled readiness again before the plain owner comparison.
        if(!this.isReady())return false;
        if(D.Loading || teacherBound.Epoch!=D.CampaignEpoch || studentBound.Epoch!=D.CampaignEpoch
            || teacherBound.WorldFlags!=::World.Flags || studentBound.WorldFlags!=::World.Flags
            || teacher.m.DCDData!=teacherBound.Data || student.m.DCDData!=studentBound.Data)return false;
        local result=E.recordTeaching(teacher.m.DCDData,student.m.DCDData,day,options.source);
        if(result.Changed && "DistinctionRuntime" in D)D.DistinctionRuntime.Pending=true;
        return result.Changed;
    },
    getArchive=function(kind,page=0,pageSize=25) {
        local D=::DynamicCharacterDossier,E=D.Extensions;
        if(typeof kind!="string" || ["memorial","former"].find(kind)==null)throw "Unknown extension archive kind";
        E.integer(page,0,D.Store.Maximum,"archive page");E.integer(pageSize,1,50,"archive page size");
        if(page>D.Store.Maximum/pageSize)throw "Extension archive offset exceeds native range";
        if(!this.ready())return null;
        local archive=kind=="memorial" ? D.Memorials.current() : D.FormerBrothers.current(),count=D.ArchivePages.count(archive);
        return {Kind=kind,Page=page,PageSize=pageSize,Count=count,Rows=D.Store.copy(D.ArchivePages.summaries(archive,page*pageSize,pageSize))};
    },
    facade=function(owner,version=1) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.owner(owner);
        if(typeof version!="integer" || version!=this.ExtensionVersion)throw "Unsupported dossier extension version";
        local runtime=this;
        // Owner is captured privately. Rewriting facade.Owner cannot change its
        // namespace or gain another provider's current actor token.
        return {
            ExtensionVersion=1,Owner=owner,
            hasCapability=function(id){return typeof id=="string" && ["namespaced_extensions_v1","safe_actor_handles_v1","lifecycle_notifications_v1","read_archive_summaries_v1","presentation_rows_v1","teaching_v1","ready_campaign_v1","milestone_bonuses_v1","record_metric_stats_v1","milestone_symbol_icons_v1"].find(id)!=null;},
            isReady=function(){return runtime.isReady();},
            capture=function(actor){return runtime.capture(owner,actor);},resolve=function(handle){return runtime.resolve(owner,handle);},
            registerMetric=function(id,definition){return ::DynamicCharacterDossier.Extensions.registerMetric(owner,id,definition);},
            registerFamily=function(id,definition){return ::DynamicCharacterDossier.Extensions.registerFamily(owner,id,definition);},
            registerMilestone=function(id,definition){return ::DynamicCharacterDossier.Extensions.registerMilestone(owner,id,definition);},
            registerMilestoneSymbol=function(id,options){return ::DynamicCharacterDossier.Extensions.registerMilestoneSymbol(owner,id,options);},
            registerMilestoneBonus=function(id,bonus){return ::DynamicCharacterDossier.Extensions.registerMilestoneBonus(owner,id,bonus);},
            registerRecordStat=function(id){return ::DynamicCharacterDossier.Extensions.registerRecordStat(owner,id);},
            registerPresentation=function(id,kind){return ::DynamicCharacterDossier.Extensions.registerPresentation(owner,id,kind);},
            subscribe=function(event,callback){return runtime.subscribe(owner,event,callback);},
            getCounter=function(handle,id){local actor=runtime.resolve(owner,handle);return actor==null ? null : ::DynamicCharacterDossier.Extensions.getCounter(owner,actor.m.DCDData,id);},
            getProgress=function(handle,id){local actor=runtime.resolve(owner,handle);return actor==null ? null : ::DynamicCharacterDossier.Extensions.getProgress(owner,actor.m.DCDData,id);},
            getFacts=function(handle){local actor=runtime.resolve(owner,handle);return actor==null ? null : ::DynamicCharacterDossier.Extensions.getFacts(owner,actor.m.DCDData);},
            increment=function(handle,id,amount=1){return runtime.increment(owner,handle,id,amount);},
            setPresentation=function(handle,id,row){return runtime.setPresentation(owner,handle,id,row);},
            recordTeaching=function(teacher,student,options){return runtime.recordTeaching(owner,teacher,student,options);},
            getArchive=function(kind,page=0,pageSize=25){return runtime.getArchive(kind,page,pageSize);}
        };
    }
};
local originalAdvanceEpoch=D.Personalization.advanceEpoch;
D.Personalization.advanceEpoch=function() {
    local result=originalAdvanceEpoch.call(this);::DynamicCharacterDossier.ExtensionRuntime.reset("epoch");return result;
};
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function() {
        local result=__original();
        try {::DynamicCharacterDossier.ExtensionRuntime.tick();}catch(e){::DynamicCharacterDossier.ExtensionRuntime.warn("settled update rejected: "+e);}
        return result;
    };
    q.onCombatFinished = @(__original) function() {
        local result=__original();
        if(::DynamicCharacterDossier.ExtensionRuntime.ready())battlePending=true;
        return result;
    };
});
