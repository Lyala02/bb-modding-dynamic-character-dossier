// Gameplay state is reconciled at settled world boundaries. UI projections and
// serialization never grant perk points or change the selected distinction.
local D=::DynamicCharacterDossier;
D.DistinctionRuntime <- {
    SkillID="effects.dcd_distinction", SkillScript="scripts/skills/effects/dcd_distinction_effect",
    Setting=null, CombatLocked=false, Pending=true, LastDay=null,
    enabled=function() {return this.Setting==null || this.Setting.getValue();},
    ready=function() {return ::DynamicCharacterDossier.Personalization.ready();},
    tactical=function() {return "Tactical" in getroottable() && "isActive" in ::Tactical && ::Tactical.isActive();},
    locked=function() {return this.CombatLocked || this.tactical();},
    resetCampaign=function() {
        // Quitting a battle to the menu does not call world onCombatFinished.
        // A new statistics owner must never inherit that abandoned battle lock.
        // Its roster is not established yet: reset transient state only.
        this.CombatLocked=false;this.Pending=true;this.LastDay=null;
    },
    sameSnapshot=function(a,b) {
        if(a==null || b==null || a.Enabled!=b.Enabled || a.ActiveID!=b.ActiveID || a.MedalIDs.len()!=b.MedalIDs.len())return false;
        foreach(i,id in a.MedalIDs)if(id!=b.MedalIDs[i])return false;
        return true;
    },
    updatingGuard=function(skills) {
        local hasFlag="m" in skills && "IsUpdating" in skills.m,prior=hasFlag ? skills.m.IsUpdating : null;
        return {HasFlag=hasFlag,Prior=prior};
    },
    restoreUpdating=function(skills,guard,owner) {
        if(guard.HasFlag && skills.m==owner)skills.m.IsUpdating=guard.Prior;
    },
    updateSkills=function(skills) {
        local guard=this.updatingGuard(skills);
        if(guard.HasFlag && guard.Prior)return false;
        local D=::DynamicCharacterDossier,owner=guard.HasFlag ? skills.m:null;
        local epoch="CampaignEpoch" in D ? D.CampaignEpoch:null,flags="World" in getroottable() && "Flags" in ::World ? ::World.Flags:null;
        local owned=function(){return !D.Loading && (epoch==null || D.CampaignEpoch==epoch) && (flags==null || ::World.Flags==flags)
            && (!guard.HasFlag || skills.m==owner);};
        // Native facades may expose inherited methods through member lookup
        // without reporting them as own slots through `in`.
        local getActor=null,getSkill=null;try {getActor=skills.getActor;getSkill=skills.getSkillByID;}catch(lookupError){}
        local dodge=typeof getActor=="function" && typeof getSkill=="function" && getSkill.call(skills,"effects.dodge")!=null;
        local actor=dodge ? D.Characters.unwrap(getActor.call(skills)):null;
        local initiative=actor!=null ? actor.getInitiative():null;
        local current=function(){
            if(!owned())return false;
            if(actor==null)return true;
            local observed=D.Characters.unwrap(getActor.call(skills));return owned() && observed==actor;
        };
        try {
            if(!current())throw "Distinction properties changed campaigns during update";
            skills.update();
            // Native Dodge reads the actor's previously published Initiative in
            // onAfterUpdate. First settle any DCD maximum-Fatigue threshold,
            // then let Dodge consume that publication: at most two extra passes.
            for(local pass=0;dodge && actor!=null && pass<2;pass++) {
                if(!current())throw "Distinction properties changed campaigns during update";
                local observed=actor.getInitiative();if(!current())throw "Distinction properties changed campaigns during update";
                if(observed==initiative)break;
                initiative=observed;skills.update();
            }
            if(!current())throw "Distinction properties changed campaigns during update";
        } catch(e) {
            // Native update has no exception finalizer for its iteration flag.
            // Restore only the state from before this DCD-requested update.
            this.restoreUpdating(skills,guard,owner);
            throw e;
        }
        return true;
    },
    addSkill=function(skills,skill) {
        local guard=this.updatingGuard(skills),owner=guard.HasFlag ? skills.m:null;
        try {skills.add(skill);} catch(e) {
            this.restoreUpdating(skills,guard,owner);
            throw e;
        }
    },
    removeSkill=function(skills,id) {
        local guard=this.updatingGuard(skills),owner=guard.HasFlag ? skills.m:null;
        try {skills.removeByID(id);} catch(e) {
            this.restoreUpdating(skills,guard,owner);
            throw e;
        }
    },
    refreshConditions=function(actor) {
        local D=::DynamicCharacterDossier;actor=D.Characters.unwrap(actor);
        if(D.Loading || actor==null || !actor.isAlive() || ("DCDConditionRefreshing" in actor.m && actor.m.DCDConditionRefreshing))return false;
        local skills=actor.getSkills();
        if(skills.m.IsUpdating)return false;
        local effect=skills.getSkillByID(this.SkillID);
        if(effect==null || effect.m.Snapshot==null || !effect.m.Snapshot.Enabled || !effect.m.HasConditionalGeneral)return false;
        local context=effect.context(),same=effect.m.ConditionContext!=null;
        foreach(key,value in context)if(!same || !(key in effect.m.ConditionContext) || effect.m.ConditionContext[key]!=value){same=false;break;}
        if(same && effect.m.ConditionProperties==actor.getCurrentProperties())return false;
        // Other actors moving can change isolation/formation without updating
        // this actor. Refresh only when our observed condition context changes,
        // before native recovery or a native properties clone consumes it.
        actor.m.DCDConditionRefreshing <- true;
        try {this.updateSkills(skills);} catch(e) {actor.m.DCDConditionRefreshing=false;throw e;}
        actor.m.DCDConditionRefreshing=false;return true;
    },
    configure=function(bro,snapshot) {
        local D=::DynamicCharacterDossier,skills=bro.getSkills(),skill=skills.getSkillByID(this.SkillID),created=skill==null;
        if("m" in skills && "IsUpdating" in skills.m && skills.m.IsUpdating)throw "Cannot configure distinctions during a native skills update";
        if(created) {
            // Native add can insert the effect before its own update fails.
            // A recreated, unconfigured effect cannot inherit a prior cache hit.
            bro.m.DCDDistinctionConfigured <- null;
            skill=::new(this.SkillScript);this.addSkill(skills,skill);
        }
        if(created || !("DCDDistinctionConfigured" in bro.m) || !this.sameSnapshot(bro.m.DCDDistinctionConfigured,snapshot)) {
            skill.configure(snapshot);
            if(!this.updateSkills(skills))throw "Cannot configure distinctions during a native skills update";
            // A newly earned maximum-Fatigue passive can change the threshold
            // which this first update observed through the old current table.
            // One cached native refresh converges on the published maximum.
            if("m" in skill && "HasConditionalGeneral" in skill.m && skill.m.HasConditionalGeneral)this.refreshConditions(bro);
            // Cache only a successfully applied derived-stat update. A failed
            // world reconciliation must remain retryable on the next boundary.
            bro.m.DCDDistinctionConfigured <- D.Store.copy(snapshot);
        }
        if(snapshot.MedalIDs.find("beyond_the_last_tale")!=null && !skills.hasSkill("actives.dcd_unwritten_blow"))
            this.addSkill(skills,::new("scripts/skills/actives/dcd_unwritten_blow"));
    },
    upgrade=function(data) {
        local R=::DynamicCharacterDossier.Distinctions;
        R.validate(data);
        if(!("Distinctions" in data) || data.Distinctions.ActiveID==null)return false;
        local active=R.snapshot(data,true).ActiveID;
        if(active==data.Distinctions.ActiveID)return false;
        if(data.Distinctions.Revision>=2147483647)throw "Distinction selection revision is exhausted";
        data.Distinctions.ActiveID=active;data.Distinctions.Revision++;
        return true;
    },
    grant=function(bro,data) {
        local D=::DynamicCharacterDossier,R=D.Distinctions,flags=bro.getFlags();
        R.validate(data);
        D.Persistence.validateRewardAnchor(flags,data);
        if(!this.enabled() || this.locked() || !this.ready() || !D.Characters.active(bro)
            || !D.Characters.alive(bro) || ("Distinctions" in data && data.Distinctions.PerkAwarded))return false;
        local mythic=R.firstMythic(data);if(mythic==null)return false;
        local points=bro.getPerkPoints(),spent=bro.getPerkPointsSpent();
        // Both native fields serialize as U8. Keep the lifetime sum within that
        // range so spending this reward cannot overflow PerkPointsSpent later.
        if(typeof points!="integer" || typeof spent!="integer" || points<0 || spent<0 || points>255 || spent>255)
            throw "Invalid native perk-point counters";
        if(points+spent>=255)return false;
        local trial=D.Store.copy(data),ledger=R.ensure(trial);
        ledger.PerkAwarded=true;ledger.PerkMilestoneID=mythic;ledger.PerkDay=D.Characters.day();
        R.validate(trial);
        // The native setter and the plain ledger commit share a synchronous
        // stack. Saving/rolling back restores both native points and this ledger.
        try {
            bro.setPerkPoints(points+1);
            flags.set(D.Persistence.RewardAnchor,true);
        } catch(e) {
            // The independent native tag detects a missing/replaced whole
            // dossier envelope; it is never enough to reconstruct its history.
            local anchorError=null,pointError=null;
            try {if(flags.has(D.Persistence.RewardAnchor))flags.remove(D.Persistence.RewardAnchor);} catch(rollbackError) {anchorError=rollbackError;}
            try {bro.setPerkPoints(points);} catch(rollbackError) {pointError=rollbackError;}
            if(anchorError!=null || pointError!=null)throw "Perk reward rollback failed: anchor="+anchorError+" points="+pointError;
            throw e;
        }
        data.Distinctions <- ledger;
        ::logInfo("[DCD] MYTHIC_PERK uid="+data.UID+" milestone="+mythic+" day="+ledger.PerkDay);
        return true;
    },
    reconcile=function(bro,grantReward=true) {
        local D=::DynamicCharacterDossier;
        bro=D.Characters.unwrap(bro);
        if(!this.ready() || this.locked() || !D.Characters.active(bro))return false;
        local data=D.Characters.get(bro);
        local flags=bro.getFlags(),anchor=D.Persistence.validateRewardAnchor(flags,data);
        // Accepted early ledgers without the independent native marker can be
        // anchored at settlement. Do not invent a ledger or another perk point.
        if(!anchor && "Distinctions" in data && data.Distinctions.PerkAwarded)
            flags.set(D.Persistence.RewardAnchor,true);
        this.upgrade(data);
        local awarded=grantReward && this.grant(bro,data);
        this.configure(bro,D.Distinctions.snapshot(data,this.enabled()));
        return awarded;
    },
    reconcileRoster=function() {
        local D=::DynamicCharacterDossier;
        if(!this.ready() || this.locked())return false;
        D.Characters.ensureRoster();
        foreach(bro in ::World.getPlayerRoster().getAll())this.reconcile(bro);
        this.Pending=false;this.LastDay=D.Characters.day();return true;
    },
    beginBattle=function() {
        local D=::DynamicCharacterDossier;
        if(D.Loading || !this.ready() || this.CombatLocked)return;
        D.Characters.ensureRoster();
        local prepared=[];
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=D.Characters.unwrap(bro);
            // Capture all eligible IDs even when effects are disabled. Turning
            // the setting on cannot admit medals earned during this battle.
            local snapshot=D.Distinctions.snapshot(D.Characters.get(bro),true);
            snapshot.Enabled=this.enabled();prepared.push({Actor=bro,Snapshot=snapshot});
        }
        this.CombatLocked=true;
        try {
            foreach(entry in prepared) {
                entry.Actor.m.DCDDistinctionSnapshot <- D.Store.copy(entry.Snapshot);
                this.configure(entry.Actor,entry.Snapshot);
            }
        } catch(e) {
            // A derived-stat update can fail before native deployment begins.
            // Remove every partial snapshot and force a settled refresh; the
            // failed start must not leave the company permanently combat-locked.
            foreach(entry in prepared) {
                if("DCDDistinctionSnapshot" in entry.Actor.m)delete entry.Actor.m.DCDDistinctionSnapshot;
                entry.Actor.m.DCDDistinctionConfigured <- null;
            }
            this.CombatLocked=false;this.Pending=true;
            throw e;
        }
    },
    clearBattle=function() {
        this.CombatLocked=false;this.Pending=true;
        if(!this.ready())return;
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=::DynamicCharacterDossier.Characters.unwrap(bro);
            if("DCDDistinctionSnapshot" in bro.m)delete bro.m.DCDDistinctionSnapshot;
        }
    },
    settingsChanged=function() {
        this.Pending=true;
        if(!this.ready())return;
        if(!this.locked()) {this.reconcileRoster();return;}
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=::DynamicCharacterDossier.Characters.unwrap(bro);
            if(!("DCDDistinctionSnapshot" in bro.m))continue;
            // Disabling is immediate, but enabling any effects again waits for
            // the next settled world boundary. The battle gate only closes.
            if(!this.enabled())bro.m.DCDDistinctionSnapshot.Enabled=false;
            local snapshot=::DynamicCharacterDossier.Store.copy(bro.m.DCDDistinctionSnapshot);
            snapshot.Enabled=snapshot.Enabled && this.enabled();
            this.configure(bro,snapshot);
        }
    },
    projection=function(data,view,bro=null) {
        local D=::DynamicCharacterDossier,frozen=("Memorial" in view && view.Memorial) || ("Former" in view && view.Former);
        local result=D.Distinctions.projection(data,this.enabled());
        result.EffectsEnabled <- !frozen && this.enabled();result.CanSelect <- !frozen && this.ready() && !this.locked() && this.enabled();
        result.Locked <- frozen || this.locked();result.ActiveName <- null;
        result.PendingAfterBattle <- false;
        // A fatal battle may earn a higher kill rank without ever applying it.
        // Frozen Last selected reports the stored selection, never an automatic
        // effective-family upgrade which only belongs to a settled living actor.
        if(frozen)result.ActiveID="Distinctions" in data ? data.Distinctions.ActiveID : null;
        if(bro!=null && this.locked() && "DCDDistinctionSnapshot" in bro.m) {
            local snapshot=bro.m.DCDDistinctionSnapshot,trial=D.Store.copy(data);
            result.EffectsEnabled=snapshot.Enabled && this.enabled();
            if(this.enabled() && !snapshot.Enabled)result.PendingAfterBattle=true;
            trial.Milestones={};foreach(id in snapshot.MedalIDs)trial.Milestones[id] <- data.Milestones[id];
            if("Distinctions" in trial)trial.Distinctions.ActiveID=snapshot.ActiveID;
            local deployed=D.Distinctions.projection(trial,snapshot.Enabled && this.enabled());
            result.General=deployed.General;result.Conditional=deployed.Conditional;
            if("Contributions" in deployed)result.Contributions=deployed.Contributions;
            result.ActiveID=deployed.ActiveID;
            foreach(medal in result.Medals) {
                // The comparison describes the same deployed family passive
                // as the live battle snapshot, including a pending rank-up.
                medal.FamilyPassiveID=null;medal.FamilyPassiveName="Pending";
                medal.FamilyPassiveText="No passive from this family is active until the battle ends.";
                foreach(contribution in deployed.Contributions)if(contribution.Group==medal.Group) {
                    medal.FamilyPassiveID=contribution.ID;medal.FamilyPassiveName=contribution.Name;
                    medal.FamilyPassiveText=contribution.Text;break;
                }
                medal.EffectivePassive=snapshot.MedalIDs.find(medal.ID)!=null;
                if(medal.EffectivePassive)continue;
                foreach(id in D.Distinctions.highest(data))if(id==medal.ID)result.PendingAfterBattle=true;
            }
        }
        foreach(medal in result.Medals)if(medal.ID==result.ActiveID)result.ActiveName=medal.Name;
        return result;
    },
    screenReady=function(screen) {
        local D=::DynamicCharacterDossier;
        try {
            local state=D.Characters.unwrap(::World.State);
            return this.ready() && !this.locked() && screen.m.JSHandle!=null && screen.m.JSDataSourceHandle!=null
                && screen.isVisible() && screen.isInStashMode() && "m" in state && "CharacterScreen" in state.m
                && state.m.CharacterScreen==screen;
        } catch(e) {return false;}
    },
    rollbackSelection=function(bro,data,previous,distinctions) {
        if(previous==null)delete data.Distinctions;else data.Distinctions=previous;
        bro.m.DCDDistinctionConfigured <- null;
        try {this.configure(bro,distinctions.snapshot(data,this.enabled()));} catch(rollbackError) {
            throw "Distinction selection rollback failed: "+rollbackError;
        }
    },
    action=function(screen,request) {
        local D=::DynamicCharacterDossier,P=D.Personalization;
        local fail=function(message){return {Success=false,Message=message};};
        if(!this.screenReady(screen))return fail("Distinctions can only be selected on the active world character screen.");
        if(!this.enabled())return fail("Distinction effects are disabled in mod settings.");
        if(typeof request!="table" || !("activeId" in request)
            || (request.activeId!=null && typeof request.activeId!="string"))return fail("Select an earned distinction.");
        foreach(key in ["entityId","dossierUID","epoch","revision"])
            if(!(key in request) || !P.integral(request[key],key=="dossierUID" ? 1 : 0))return fail("The selected brother is no longer current.");
        if(request.epoch!=D.CampaignEpoch)return fail("The campaign changed. Reopen the dossier before selecting a distinction.");
        local selection=D.Characters.resolveSelection(request.entityId,request.dossierUID);
        if(selection.Ambiguous)return fail("The selected identity is ambiguous.");
        local bro=selection.Brother;
        if(bro==null)return fail("The selected brother is no longer in the company.");
        local data=D.Characters.get(bro),R=D.Distinctions;
        R.validate(data);
        local skills=bro.getSkills();
        if("m" in skills && "IsUpdating" in skills.m && skills.m.IsUpdating)return fail("The brother's attributes are updating. Try again after they settle.");
        local revision="Distinctions" in data ? data.Distinctions.Revision : 0;
        if(request.revision!=revision)return P.nativeReply(screen,bro,{Success=false,Message="The selection changed. Review the current distinction before trying again.",
            RefreshRequired=true,Dossier=P.project(bro)});
        local trial=D.Store.copy(data),ledger=R.ensure(trial);
        if(request.activeId!=null) {
            local earned=false;foreach(medal in R.projection(data,true).Medals)if(medal.ID==request.activeId && medal.Selectable)earned=true;
            if(!earned)return fail("Choose the highest earned distinction.");
        }
        ledger.ActiveID=request.activeId;
        if(request.activeId!=null)ledger.ActiveID=R.snapshot(trial,true).ActiveID;
        if(ledger.ActiveID==("Distinctions" in data ? data.Distinctions.ActiveID : null))
            return P.nativeReply(screen,bro,{Success=true,Message="No changes to save.",Dossier=P.project(bro)});
        if(revision>=2147483647)return fail("The selection revision is exhausted.");
        ledger.Revision=revision+1;R.validate(trial);
        local previous="Distinctions" in data ? D.Store.copy(data.Distinctions) : null;
        data.Distinctions <- ledger;
        try {this.configure(bro,R.snapshot(data,true));} catch(e) {
            this.rollbackSelection(bro,data,previous,R);
            throw e;
        }
        return P.nativeReply(screen,bro,{Success=true,Message=ledger.ActiveID==null ? "Active distinction cleared." : "Active distinction selected.",Dossier=P.project(bro)});
    }
};

local runtime=D.DistinctionRuntime;
if("ModSettings" in D.Mod) {
    local page=D.Mod.ModSettings.addPage("Distinctions");
    runtime.Setting=page.addBooleanSetting("EnableDistinctionEffects",true,"Enable distinction effects",
        "Earned medal passives and one selected active distinction affect living brothers. The first earned Mythical distinction grants one ordinary perk point per brother. Disabling effects stops bonuses and future rewards; an already granted perk point remains and cannot be refunded. Newly enabled effects apply after an ongoing battle.");
    runtime.Setting.addAfterChangeCallback(function(oldValue){::DynamicCharacterDossier.DistinctionRuntime.settingsChanged();});
}
D.MH.hook("scripts/ui/screens/character/character_screen",function(q) {
    q.onDCDDistinctionAction <- function(request) {return ::DynamicCharacterDossier.DistinctionRuntime.action(this,request);};
    q.show = @(__original) function() {
        local R=::DynamicCharacterDossier.DistinctionRuntime;
        if(R.ready() && !R.locked() && this.isInStashMode())R.reconcileRoster();
        return __original();
    };
});
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function() {
        local result=__original(),D=::DynamicCharacterDossier,R=D.DistinctionRuntime;
        if(R.ready() && !R.locked() && (R.Pending || R.LastDay!=D.Characters.day()))R.reconcileRoster();
        return result;
    };
    q.startCombat = @(__original) function(pos) {
        local R=::DynamicCharacterDossier.DistinctionRuntime;
        if(R.ready() && !R.locked())R.reconcileRoster();
        R.beginBattle();local result=null;
        try {result=__original(pos);} catch(e) {if(!R.tactical())R.clearBattle();throw e;}
        if(result==false && !R.tactical())R.clearBattle();
        return result;
    };
    q.startScriptedCombat = @(__original) function(properties=null,isPlayerInitiated=true,isCombatantsVisible=true,allowFormationPicking=true) {
        // Native scripted combat is called twice: first with properties to
        // display the dialog, then with null to autosave and deploy. Cancelling
        // the first phase must never create a distinction battle lock.
        if(properties!=null)return __original(properties,isPlayerInitiated,isCombatantsVisible,allowFormationPicking);
        local R=::DynamicCharacterDossier.DistinctionRuntime;
        if(R.ready() && !R.locked())R.reconcileRoster();
        R.beginBattle();local result=null;
        try {result=__original(properties,isPlayerInitiated,isCombatantsVisible,allowFormationPicking);}
        catch(e) {if(!R.tactical())R.clearBattle();throw e;}
        if(result==false && !R.tactical())R.clearBattle();
        return result;
    };
    q.onCombatFinished = @(__original) function() {
        local result=__original(),R=::DynamicCharacterDossier.DistinctionRuntime;
        R.clearBattle();R.reconcileRoster();return result;
    };
    q.onDeserialize = @(__original) function(input) {
        local R=::DynamicCharacterDossier.DistinctionRuntime;
        R.resetCampaign();
        local result=__original(input);
        // The first settled world update attaches effects and grants imported
        // earned mythics; deserialization itself remains reward-free.
        R.clearBattle();return result;
    };
});
D.MH.hook("scripts/statistics/statistics_manager",function(q) {
    q.create = @(__original) function() {
        ::DynamicCharacterDossier.DistinctionRuntime.resetCampaign();
        return __original();
    };
});
D.MH.hook("scripts/states/tactical_state",function(q) {
    q.initMap = @(__original) function() {
        if(!this.isScenarioMode())::DynamicCharacterDossier.DistinctionRuntime.beginBattle();
        return __original();
    };
});
D.MH.hook("scripts/entity/tactical/player",function(q) {
    q.onHired = @(__original) function() {
        local result=__original();::DynamicCharacterDossier.DistinctionRuntime.Pending=true;return result;
    };
    q.onDeserialize = @(__original) function(input) {
        this.m.DCDDistinctionConfigured <- null;
        if("DCDDistinctionSnapshot" in this.m)delete this.m.DCDDistinctionSnapshot;
        return __original(input);
    };
});
D.MH.hook("scripts/entity/tactical/actor",function(q) {
    q.onTurnStart = @(__original) function() {
        ::DynamicCharacterDossier.DistinctionRuntime.refreshConditions(this);
        return __original();
    };
    q.checkMorale = @(__original) function(change,difficulty,type=this.Const.MoraleCheckType.Default,showIconBeforeMoraleIcon="",noNewLine=false) {
        ::DynamicCharacterDossier.DistinctionRuntime.refreshConditions(this);
        return __original(change,difficulty,type,showIconBeforeMoraleIcon,noNewLine);
    };
});
D.MH.hook("scripts/skills/skill_container",function(q) {
    q.buildPropertiesForUse = @(__original) function(caller,target) {
        ::DynamicCharacterDossier.DistinctionRuntime.refreshConditions(this.getActor());
        return __original(caller,target);
    };
    q.buildPropertiesForDefense = @(__original) function(attacker,skill) {
        ::DynamicCharacterDossier.DistinctionRuntime.refreshConditions(this.getActor());
        return __original(attacker,skill);
    };
    q.buildPropertiesForBeingHit = @(__original) function(attacker,skill,hitInfo) {
        ::DynamicCharacterDossier.DistinctionRuntime.refreshConditions(this.getActor());
        return __original(attacker,skill,hitInfo);
    };
});
D.MH.hook("scripts/contracts/contract",function(q) {
    q.setScreen = @(__original) function(screen,restart=true) {
        local result=__original(screen,restart),R=::DynamicCharacterDossier.DistinctionRuntime;
        if(this.getType()=="contract.arena" && R.ready() && !R.locked())R.reconcileRoster();
        return result;
    };
});
