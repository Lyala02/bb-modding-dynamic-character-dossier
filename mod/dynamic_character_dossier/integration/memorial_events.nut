// These six audited vanilla events write literal obituary rows, then remove one
// victim without getObituaryInfo. Their victim's career is unchanged in start().
// One shared screen boundary covers them; no individual event is replaced.
::DynamicCharacterDossier.MH.hook("scripts/events/event",function(q){
    q.setScreen = @(__original) function(screen) {
        local D=::DynamicCharacterDossier;
        if(screen==null || D.Loading || ["event.cultist_finale","event.cultist_origin_finale","event.cultist_origin_sacrifice","event.wild_dog_sounds","event.hedgeknight_vs_hedgeknight","event.killer_vs_others"].find(this.m.ID)==null)
            return __original(screen);
        local epoch=D.CampaignEpoch,flags=::World.Flags,statistics=::World.Statistics,
            roster=::World.getPlayerRoster(),rosterOwner=D.Characters.rosterOwner(roster),state=D.Characters.unwrap(::World.State),archive=null,before=null,candidates={};
        local current=function(){return !D.Loading && D.CampaignEpoch==epoch && ::World.Flags==flags
            && ::World.Statistics==statistics && D.Characters.sameRosterOwner(rosterOwner,D.Characters.rosterOwner(::World.getPlayerRoster()))
            && D.Characters.unwrap(::World.State)==state && statistics.m.DCDArchive==archive;};
        try {
            archive=D.Memorials.current();before=clone statistics.getFallen();
            foreach(member in roster.getAll()) {
                local bro=D.Characters.unwrap(member),id=bro.getID();
                if(id in candidates)throw "Ambiguous native obituary actor identity";
                local snapshot=D.Memorials.capture(bro,"unknown");
                candidates[id] <- {Actor=bro,Name=bro.getName(),Snapshot=snapshot,Flags=bro.getFlags(),Data=bro.m.DCDData};
            }
        }catch(error){::logWarning("[DCD] MEMORIAL_EVENT capture rejected: "+error);return __original(screen);}
        if(!current())return __original(screen);
        local result=__original(screen),removed=[];
        try {
            if(!current())return result;
            foreach(member in roster.getAll()) {
                local bro=D.Characters.unwrap(member),id=bro.getID();
                if(id in candidates && candidates[id].Actor==bro)delete candidates[id];
            }
            foreach(candidate in candidates) removed.push(candidate);
            local rows=statistics.getFallen();
            if(removed.len()!=1 || rows.len()!=before.len()+1) return result;
            foreach(i,row in before) if(rows[i+1]!=row) return result;
            local candidate=removed[0],snapshot=candidate.Snapshot,row=rows[0];
            if(D.MemorialArchive.rowUID(archive,0,row)!=null || candidate.Actor.getFlags()!=candidate.Flags
                || candidate.Actor.m.DCDData!=candidate.Data || D.Characters.savedUID(candidate.Flags)!=snapshot.UID)return result;
            // UID comes from the only removed actor. Names/totals are merely guards,
            // never a search or choice between same-named brothers.
            if(row.Name!=candidate.Name || row.Kills!=snapshot.Counters.kills || row.Battles!=snapshot.Counters.battles) {
                ::logWarning("[DCD] MEMORIAL_EVENT changed victim state; no uncertain association");return result;
            }
            snapshot.Death.Cause=row.KilledBy;snapshot.Death.Day=row.Time;
            snapshot.Death.Kind=row.KilledBy=="Went missing" ? "missing" : "other";
            local entry=snapshot.History.top();entry.Day=snapshot.Death.Day;entry.Data.cause=row.KilledBy;entry.Data.kind=snapshot.Death.Kind;
            // Exact native victim and literal obituary have now both been proven.
            // Record this native disposition before detaching; never call a live API
            // with the removed actor or treat sacrifice as a captain's dismissal.
            try {
                if("VanillaRuntime" in D && D.VanillaRuntime.ready())foreach(def in D.VanillaCatalogue)
                    if(def.Adapter==2 && def.EventID==this.m.ID && D.VanillaRuntime.gate(def)) {
                        local role=null;
                        foreach(field in def.Fields)if(field in this.m && D.Characters.unwrap(this.m[field])==candidate.Actor)role=field.tolower();
                        if(role==null)continue;
                        local choice="DCDVanillaOccurrence" in this.m && this.m.DCDVanillaOccurrence.Choice!=null ? this.m.DCDVanillaOccurrence.Choice.Index : null;
                        local fields=D.VanillaRuntime.nativeFields(def,screen.ID,choice,{Actor=candidate.Actor,Role=role},
                            {Actors=[]},"Native outcome: "+row.KilledBy+".");
                        D.VanillaMemories.accept(snapshot,def.ID+":"+role,snapshot.Death.Day,fields);
                        // Keep the completed life ending after its final story.
                        if(snapshot.History.len()>1 && snapshot.History.top().Type=="vanilla_event") {
                            local memory=snapshot.History.pop();snapshot.History.insert(snapshot.History.len()-1,memory);
                        }
                    }
        }catch(error){::logWarning("[DCD] VANILLA memorial story not recorded: "+error);}
        if(!current())return result;
        D.MemorialArchive.add(archive,snapshot);D.MemorialArchive.link(archive,0,row,snapshot.UID);
        ::logInfo("[DCD] MEMORIAL_EVENT uid="+snapshot.UID+" event="+this.m.ID+" cause="+row.KilledBy);
        }catch(error){::logWarning("[DCD] MEMORIAL_EVENT outcome not recorded: "+error);}
        return result;
    };
});
