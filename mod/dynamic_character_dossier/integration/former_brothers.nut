// One UI-confirmed native operation. Actor absence by itself never proves dismissal.
local D=::DynamicCharacterDossier;
D.FormerBrothers <- {
    Context=null,
    current=function() {
        local manager=::World.Statistics;
        if(!("DCDFormerArchive" in manager.m) || manager.m.DCDFormerArchive==null) manager.m.DCDFormerArchive <- ::DynamicCharacterDossier.FormerArchive.newData();
        return manager.m.DCDFormerArchive;
    },
    ready=function() {
        local D=::DynamicCharacterDossier;
        return !D.Loading && "CampaignEpoch" in D && "World" in getroottable() && "Flags" in ::World && ::World.Flags!=null
            && "State" in ::World && D.Characters.unwrap(::World.State)!=null && "Statistics" in ::World && ::World.Statistics!=null;
    },
    view=function(uid,epoch) {
        local D=::DynamicCharacterDossier;
        if(!this.ready() || epoch!=D.CampaignEpoch) return null;
        local s=D.FormerArchive.get(this.current(),uid);
        if(s==null || epoch!=D.CampaignEpoch) return null;
        s.Former <- true;s.FormerEpoch <- epoch;s.Kind <- "former";
        local view=D.Presentation.prepare(s);
        if("Personalization" in D) view.PersonalDetails <- D.Personalization.details(s,view);
        return view;
    },
    integral=function(value,minimum=0) {
        return ["integer","float"].find(typeof value)!=null && value>=minimum && value<=2147483647 && value==value.tointeger();
    },
    failure=function(message,reason) { return {Success=false,Committed=false,Message=message,Reason=reason}; },
    rejected=function(op,predicate,error=null) {
        // Test packages opt in to diagnostics. Keep owner details out of the
        // player's refusal text; no record or native side effect is changed.
        local D=::DynamicCharacterDossier;
        if("TestMode" in D && D.TestMode) ::logWarning("[DCD] DISMISS_GUARD predicate="+predicate
            +" uid="+(op==null?0:op.UID)+" epoch="+D.CampaignEpoch
            +(op==null?"":" expectedEpoch="+op.Epoch+" roster="+op.Roster+" state="+op.State)
            +(error==null?"":" exception="+error));
        return false;
    },
    screenReady=function(screen) {
        local D=::DynamicCharacterDossier;
        try {
            local state=D.Characters.unwrap(::World.State);
            return this.ready() && state!=null && "m" in state && "CharacterScreen" in state.m
                && state.m.CharacterScreen==screen && state.getCombatStartTime()==0 && !::Tactical.isActive()
                && screen!=null && screen.m.JSHandle!=null && screen.m.JSDataSourceHandle!=null
                && screen.isVisible() && screen.getInventoryMode()==::Const.CharacterScreen.InventoryMode.Stash;
        }catch(error){return false;}
    },
    identities=function(roster,archive,death) {
        local D=::DynamicCharacterDossier,seen={};
        try {
            local members=roster.getAll();if(typeof members!="array")return false;
            foreach(bro in members) {
                bro=D.Characters.unwrap(bro);if(bro==null)return false;
                local uid=D.Characters.savedUID(bro.getFlags());
                D.Characters.validateCached(bro,uid);
                // A new untracked actor may be healthy; do not allocate/repair
                // its identity while admitting somebody else's departure.
                if(uid==0)continue;
                local key=uid.tostring();
                if(key in seen || D.FormerArchive.contains(archive,uid) || D.MemorialArchive.contains(death,uid))return false;
                seen[key] <- true;
            }
            return true;
        } catch(e) {return false;}
    },
    // Invalid campaign/owners is unknown, rather than an absent actor.
    rosterOwner=function(roster) {
        // Share the native-instance owner admission already used by live UI
        // refreshes, including the stable getter alongside binding tables.
        return ::DynamicCharacterDossier.Characters.rosterOwner(roster);
    },
    membership=function(op) {
        local D=::DynamicCharacterDossier;
        try {
            if(!this.ready()){this.rejected(op,"campaign_ready");return null;}
            if(D.CampaignEpoch!=op.Epoch){this.rejected(op,"campaign_epoch");return null;}
            if(::World.Flags!=op.Flags){this.rejected(op,"flags_owner");return null;}
            if(D.Characters.unwrap(::World.State)!=op.State){this.rejected(op,"state_owner");return null;}
            if(::World.Statistics!=op.Statistics){this.rejected(op,"statistics_owner");return null;}
            local roster=D.Characters.unwrap(::World.getPlayerRoster()),owner=this.rosterOwner(roster);
            if(!D.Characters.sameRosterOwner(owner,op.RosterOwner)){this.rejected(op,"roster_owner");return null;}
            local all=roster.getAll();if(typeof all!="array"){this.rejected(op,"roster_members");return null;}
            foreach(bro in all) if(D.Characters.unwrap(bro)==op.Actor)return true;
            return false;
        } catch(e) {this.rejected(op,"membership_exception",e);return null;}
    },
    consistent=function(op) {
        local D=::DynamicCharacterDossier;
        try {
            if(this.membership(op)==null)return false;
            if(op.Screen.m.JSHandle!=op.Handle || op.Screen.m.JSDataSourceHandle!=op.DataHandle || op.Handle==null || op.DataHandle==null)
                return this.rejected(op,"screen_handles");
            if(!this.screenReady(op.Screen))return this.rejected(op,"active_stash_screen");
            if(op.Actor.getFlags().getAsInt("DCD.UID")!=op.UID)return this.rejected(op,"actor_uid");
            if(op.Actor.getItems()!=op.Items)return this.rejected(op,"item_container_owner");
            if(op.Actor.getSkills()!=op.Skills)return this.rejected(op,"skill_container_owner");
            if(D.Characters.unwrap(op.Items.getActor())!=op.Actor)return this.rejected(op,"item_actor_owner");
            if(D.Characters.unwrap(op.Skills.getActor())!=op.Actor)return this.rejected(op,"skill_actor_owner");
            if(op.Statistics.m.DCDFormerArchive!=op.Archive)return this.rejected(op,"former_archive_owner");
            if(D.Memorials.current()!=op.DeathArchive)return this.rejected(op,"memorial_archive_owner");
            if(!this.identities(op.Roster,op.Archive,op.DeathArchive))return this.rejected(op,"company_identities");
            return true;
        } catch(e) {return this.rejected(op,"consistency_exception",e);}
    },
    sameFallen=function(op) {
        try {
            local rows=op.Statistics.getFallen();
            if(typeof rows!="array" || rows.len()!=op.Fallen.len())return this.rejected(op,"fallen_count");
            foreach(i,row in rows) if(row!=op.Fallen[i].Object || !::DynamicCharacterDossier.MemorialArchive.sameRow(row,op.Fallen[i].Signature))
                return this.rejected(op,"fallen_row_"+i);
            return !::DynamicCharacterDossier.MemorialArchive.contains(op.DeathArchive,op.UID) || this.rejected(op,"already_fallen");
        } catch(e) {return this.rejected(op,"fallen_exception",e);}
    },
    nativeFrame=function(frame,op) {
        if(typeof frame!="table" || !("func" in frame) || frame.func!="onDismissCharacter" || !("src" in frame) || typeof frame.src!="string"
            || !("locals" in frame) || typeof frame.locals!="table")return false;
        local src="";foreach(piece in split(frame.src,"\\"))src+=(src.len()>0?"/":"")+piece;
        local suffix="scripts/ui/screens/character/character_screen",valid=false;
        foreach(ext in [".nut",".cnut"]) {
            local expected=suffix+ext;
            if(src.len()>=expected.len() && src.slice(src.len()-expected.len())==expected
                && (src.len()==expected.len() || src[src.len()-expected.len()-1]==47))valid=true;
        }
        local l=frame.locals;
        return valid && "this" in l && l["this"]==op.Screen && "bro" in l && l.bro==op.Actor
            && "_data" in l && l._data==op.NativeData && l._data.len()==2 && l._data[0]==op.ActorID && l._data[1]==op.Compensation;
    },
    ambiguous=function(reason) {
        if(this.Context!=null) {this.Context.Ambiguous=true;this.Context.Reason=reason;}
    },
    prepare=function(screen,request) {
        local D=::DynamicCharacterDossier;
        if(this.Context!=null)return this.failure("A dismissal is already in progress.","in_progress");
        if(!this.ready() || typeof request!="table")return this.failure("The dismissal is no longer current.","stale_context");
        foreach(key in ["entityId","dossierUID","epoch"])if(!(key in request) || !this.integral(request[key],key=="dossierUID"?1:0))
            return this.failure("The selected brother is no longer current.","stale_context");
        if(request.epoch.tointeger()!=D.CampaignEpoch || !("compensationSelected" in request) || typeof request.compensationSelected!="bool")
            return this.failure("The dismissal is no longer current.","stale_context");
        local reason=null,op=null;
        try {
            reason=D.FormerArchive.reason("reason" in request ? request.reason : null);
            if(!this.screenReady(screen))
                return this.failure("Dismissal requires the active world character screen.","screen_unavailable");
            local roster=D.Characters.unwrap(::World.getPlayerRoster()),rosterOwner=this.rosterOwner(roster);
            if(rosterOwner==null)return this.failure("The company roster is no longer current.","stale_context");
            local all=roster.getAll(),bro=null;
            if(typeof all!="array" || all.len()<2)return this.failure("The last brother cannot be dismissed.","last_brother");
            foreach(candidate in all) {
                candidate=D.Characters.unwrap(candidate);
                if(candidate!=null && candidate.getID()==request.entityId.tointeger() && candidate.getFlags().getAsInt("DCD.UID")==request.dossierUID.tointeger()) {
                    if(bro!=null)return this.failure("The selected identity is ambiguous.","stale_context");
                    bro=candidate;
                }
            }
            if(bro==null || D.Characters.unwrap(::Tactical.getEntityByID(request.entityId.tointeger()))!=bro
                || bro.getFlags().get("IsPlayerCharacter") || !D.Characters.alive(bro))
                return this.failure("The selected brother cannot be dismissed.","stale_context");
            local archive=this.current(),death=D.Memorials.current(),uid=request.dossierUID.tointeger();
            if(D.FormerArchive.contains(archive,uid) || D.MemorialArchive.contains(death,uid))
                return this.failure("This departure identity is already frozen.","already_archived");
            if(!this.identities(roster,archive,death))return this.failure("The company identities are no longer current.","stale_context");
            local snapshot=D.Characters.capture(bro,true);
            snapshot.FormerUID <- uid;snapshot.OriginalDossierUID <- uid;snapshot.Level <- bro.getLevel();
            snapshot.Departure <- {Day=D.Characters.day(),Kind="dismissed",CompensationSelected=request.compensationSelected};
            if(reason!=null)snapshot.Departure.Reason <- reason;
            D.Store.record(snapshot,"dismissed",{compensationSelected=request.compensationSelected},snapshot.Departure.Day,{importance="anchor"});
            snapshot=D.FormerArchive.validateSnapshot(snapshot);
            // Removal cannot be undone if the frozen record later exceeds the
            // complete-token/depth/native-scalar bounds of its page owner.
            if("ArchivePages" in D)D.ArchivePages.validateSnapshot(snapshot);
            local fallen=[];foreach(row in ::World.Statistics.getFallen())fallen.push({Object=row,Signature=D.MemorialArchive.signature(row)});
            op={Screen=screen,Handle=screen.m.JSHandle,DataHandle=screen.m.JSDataSourceHandle,Actor=bro,ActorID=bro.getID(),UID=uid,
                Epoch=D.CampaignEpoch,Flags=::World.Flags,State=D.Characters.unwrap(::World.State),Statistics=::World.Statistics,Roster=roster,RosterOwner=rosterOwner,
                Items=bro.getItems(),Skills=bro.getSkills(),Archive=archive,DeathArchive=death,Fallen=fallen,Snapshot=snapshot,
                Compensation=request.compensationSelected,NativeData=[bro.getID(),request.compensationSelected],SkillsDepth=0,TransferDepth=0,
                NativeAdmission=true,NativeEntered=false,SkillsReturned=false,Armed=false,Committed=false,Ambiguous=false,Reason=null};
            if(!this.consistent(op) || this.membership(op)!=true || !this.sameFallen(op))return this.failure("The dismissal changed while preparing it.","stale_context");
        } catch(e) {this.rejected(op,"preparation_exception",e);return this.failure("Dismissal could not be started. Review the selected brother and try again.","invalid_request");}
        return {Success=true,Operation=op};
    },
    dismiss=function(screen,request,nativeDismiss) {
        local prepared=this.prepare(screen,request);if(!prepared.Success)return prepared;
        local op=prepared.Operation;this.Context=op;
        try {nativeDismiss.call(screen,op.NativeData);} catch(e) {this.Context=null;throw e;}
        this.Context=null;
        if(op.Committed)return {Success=true,Committed=true};
        ::logWarning("[DCD] DISMISS_UNVERIFIED uid="+op.UID+" reason="+(op.Reason==null?"no_native_witness":op.Reason));
        return this.failure("Dismissal history could not be verified. Check the company roster before another action.","unsupported_completion");
    },
    witness=function(screen,frame) {
        local op=this.Context,D=::DynamicCharacterDossier;
        if(op==null || screen!=op.Screen || op.Committed || !op.NativeEntered || !op.Armed || op.SkillsDepth!=0 || op.TransferDepth!=0)return;
        if(op.Ambiguous || !this.consistent(op) || this.membership(op)!=false || !this.sameFallen(op) || !this.nativeFrame(frame,op)) {
            this.ambiguous("ambiguous_removal_witness");return;
        }
        // Commit before UI conversion; downstream native errors cannot erase it.
        try {
            if(!D.FormerArchive.add(op.Archive,op.Snapshot))throw "Duplicate former identity at witnessed removal";
            op.Committed=true;
            ::logInfo("[DCD] FORMER uid="+op.UID+" day="+op.Snapshot.Departure.Day);
        } catch(e) {::logWarning("[DCD] DISMISS_ARCHIVE_FAILED uid="+op.UID+" error="+e);throw e;}
    }
};
D.MH.hook("scripts/ui/screens/character/character_screen",function(q) {
    // Resolve the current chain at invocation so wrappers registered after DCD
    // retain their native behavior. Our own wrapper admits its exact data once.
    q.onDCDDismissCharacter <- function(request) {return ::DynamicCharacterDossier.FormerBrothers.dismiss(this,request,this.onDismissCharacter);};
    q.onDismissCharacter = @(__original) function(data) {
        local F=::DynamicCharacterDossier.FormerBrothers;
        if(F.Context!=null) {
            local op=F.Context;
            if(this!=op.Screen || !op.NativeAdmission || op.NativeEntered || typeof data!="array" || data!=op.NativeData || data.len()!=2
                || typeof data[0]!="integer" || data[0]!=op.ActorID || typeof data[1]!="bool" || data[1]!=op.Compensation
                || !F.consistent(op) || F.membership(op)!=true || !F.sameFallen(op)) {
                F.ambiguous("recursive_or_changed_native_dismissal");throw "Dismissal native entry is no longer current";
            }
            op.NativeAdmission=false;op.NativeEntered=true;
        }
        return __original(data);
    };
    q.loadData = @(__original) function() {
        ::DynamicCharacterDossier.FormerBrothers.witness(this,getstackinfos(2));
        return __original();
    };
});
D.MH.hook("scripts/skills/skill_container",function(q) {
    q.onDismiss = @(__original) function() {
        local F=::DynamicCharacterDossier.FormerBrothers,op=F.Context,owned=op!=null && this==op.Skills;
        if(!owned)return __original();
        if(!op.NativeEntered){F.ambiguous("native_chain_bypassed");throw "Dismissal native chain was bypassed";}
        op.SkillsDepth++;local frame=getstackinfos(2);
        local result=null;
        try {
            result=__original();
        } catch(e) {op.SkillsDepth--;F.ambiguous("skills_dismissal_exception");throw e;}
        op.SkillsDepth--;
        if(!op.Ambiguous && op.SkillsDepth==0 && F.consistent(op) && F.membership(op)==true && F.sameFallen(op) && F.nativeFrame(frame,op))op.SkillsReturned=true;
        else F.ambiguous("skills_dismissal_changed_context");
        return result;
    };
    q.onDeath = @(__original) function(fatality) {
        local F=::DynamicCharacterDossier.FormerBrothers;
        if(F.Context!=null && this==F.Context.Skills)F.ambiguous("skills_death_callback");
        return __original(fatality);
    };
});
D.MH.hook("scripts/items/item_container",function(q) {
    q.transferToStash = @(__original) function(stash) {
        local F=::DynamicCharacterDossier.FormerBrothers,op=F.Context,owned=op!=null && this==op.Items;
        if(!owned)return __original(stash);
        op.TransferDepth++;local frame=getstackinfos(2);
        local result=null;
        try {
            result=__original(stash);
        } catch(e) {op.TransferDepth--;F.ambiguous("item_transfer_exception");throw e;}
        op.TransferDepth--;
        if(!op.Ambiguous && op.SkillsReturned && op.TransferDepth==0 && op.SkillsDepth==0 && F.consistent(op) && F.membership(op)==true
            && F.sameFallen(op) && F.nativeFrame(frame,op) && stash==::World.Assets.getStash())op.Armed=true;
        else F.ambiguous("item_transfer_changed_context");
        return result;
    };
});
D.MH.hook("scripts/entity/tactical/player",function(q) {
    q.onDeath = @(__original) function(killer,skill,tile,fatality) {
        local F=::DynamicCharacterDossier.FormerBrothers;
        if(F.Context!=null && this==F.Context.Actor)F.ambiguous("player_death_callback");
        return __original(killer,skill,tile,fatality);
    };
    q.getObituaryInfo = @(__original) function(skill,killer,fatality) {
        local F=::DynamicCharacterDossier.FormerBrothers;
        if(F.Context!=null && this==F.Context.Actor)F.ambiguous("obituary_callback");
        return __original(skill,killer,fatality);
    };
});
D.MH.hook("scripts/statistics/statistics_manager",function(q) {
    q.addFallen = @(__original) function(fallen) {
        local F=::DynamicCharacterDossier.FormerBrothers;
        if(F.Context!=null)F.ambiguous("native_fallen_changed");
        return __original(fallen);
    };
});
