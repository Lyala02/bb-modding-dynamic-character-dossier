// The native perk callbacks still spend the native point, add the native skill,
// update properties and notify the origin. Admission is specific to earned offers.
local D=::DynamicCharacterDossier,R=D.ExtensionRuntime,S=D.StoryRewards;
S.RegisteredPerks <- 0;
local baseFacade=R.facade;
R.facade=function(owner,version=1){
    local result=baseFacade.call(this,owner,version),runtime=this,capability=result.hasCapability;
    result.hasCapability=function(id){return capability(id) || id=="story_rewards_v1";};
    result.registerStoryReward <- function(id,definition){
        local D=::DynamicCharacterDossier;
        D.StoryRewards.validateDefinition(owner,id,definition);
        if(definition.Mode=="perk" && (definition.SkillID in ::Const.Perks.LookupMap || D.StoryRewards.RegisteredPerks>=16))throw "Story perk registry is full or collides with a native perk";
        // Placement is independent of earning/learning admission. Twelve full-size
        // buttons fit the native panel, including its already full mastery row.
        local tier=definition.Mode=="perk" && "PerkTier" in definition ? definition.PerkTier:4;
        if(definition.Mode=="perk" && (tier>=::Const.Perks.Perks.len() || typeof ::Const.Perks.Perks[tier]!="array"
            || ::Const.Perks.Perks[tier].len()>=12))throw "Story perk tier has no free native slot";
        D.StoryRewards.register(owner,id,definition);
        if(definition.Mode=="perk"){
            D.StoryRewards.RegisteredPerks++;
            local row={ID=definition.SkillID,Script=definition.Script,Name=definition.Name,Tooltip=definition.Description,
                Icon=definition.Icon,IconDisabled=definition.IconDisabled,Row=tier,Unlocks=0,StoryReward=id};
            ::Const.Perks.LookupMap[definition.SkillID] <- row;::Const.Perks.Perks[tier].push(row);
        }
        return id;
    };
    result.grantStoryReward <- function(handle,id,proof){return runtime.narrativeWrite(owner,handle,function(data,day,flags){return ::DynamicCharacterDossier.StoryRewards.grant(owner,data,id,proof,day);});};
    result.getStoryRewards <- function(handle){local actor=runtime.resolve(owner,handle);if(actor==null)return null;local rows={};
        foreach(id,row in ::DynamicCharacterDossier.StoryRewards.validate(actor.m.DCDData).Rewards)if(row.Owner==owner)rows[id] <- ::DynamicCharacterDossier.Store.copy(row);return rows;};
    result.setStoryRewardEnabled <- function(handle,id,enabled){
        if(typeof enabled!="bool")throw "Story reward status must be bool";
        local actor=runtime.writable(owner,handle);if(actor==null)return false;
        local skills=actor.getSkills();if(skills.m.IsUpdating)return false;
        local changed=runtime.narrativeWrite(owner,handle,function(data,day,flags){local rows=::DynamicCharacterDossier.StoryRewards.validate(data).Rewards;
            if(skills.m.IsUpdating)return false;
            if(!(id in rows) || rows[id].Owner!=owner)return false;rows[id].Enabled=enabled;return true;});
        if(changed){actor=runtime.resolve(owner,handle);if(actor!=null){
            ::DynamicCharacterDossier.StoryRewards.synchronize(actor);
            if(runtime.resolve(owner,handle)==actor){
                skills=actor.getSkills();skills.m.DCDStoryRefreshPending <- true;
                if(::DynamicCharacterDossier.DistinctionRuntime.updateSkills(skills) && runtime.resolve(owner,handle)==actor)
                    skills.m.DCDStoryRefreshPending=false;
            }
        }}
        return changed;
    };
    return result;
};
S.actorData <- function(actor){
    if(::DynamicCharacterDossier.Loading || actor==null || !actor.isAlive() || !::DynamicCharacterDossier.Characters.active(actor) || !("DCDData" in actor.m) || actor.m.DCDData==null)return null;
    return actor.m.DCDData;
};
// Native point counters serialize as U8. Spending preserves their lifetime
// sum, so admit only a representable positive payment before native mutation.
S.canPayNative <- function(points,spent){return typeof points=="integer" && typeof spent=="integer"
    && points>0 && points<=255 && spent>=0 && spent<255 && points<=255-spent;};
S.canLearn <- function(actor,id){
    local key=this.forSkill(id),data=this.actorData(actor);if(key==null || data==null)return false;
    return ::DynamicCharacterDossier.ExtensionRuntime.isReady() && this.enabled(data,key) && this.Definitions[key].Definition.Mode=="perk"
        && data.StoryRewards.Rewards[key].LearnedDay==null && !actor.getSkills().hasSkill(id) && this.canPayNative(actor.getPerkPoints(),actor.getPerkPointsSpent())
        && ::DynamicCharacterDossier.Narrative.validateSaved(data).Outcomes.len()<::DynamicCharacterDossier.Narrative.MaxOutcomes;
};
S.conditions <- function(actor){
    local formation=false;if(::Tactical.isActive() && actor.isPlacedOnMap())for(local i=0;i<6;i++){
        local tile=actor.getTile();if(!tile.hasNextTile(i))continue;local next=tile.getNextTile(i);
        if(next.IsOccupiedByActor){local ally=next.getEntity();if(ally!=actor && ally.isAlive() && ally.isAlliedWith(actor) && ::DynamicCharacterDossier.Characters.active(ally))formation=true;}
    }
    local item=actor.getItems().getItemAtSlot(::Const.ItemSlot.Mainhand),off=actor.getItems().getItemAtSlot(::Const.ItemSlot.Offhand);
    return {formation=formation,one_hand_empty_offhand=item!=null && item.isItemType(::Const.Items.ItemType.MeleeWeapon) && item.isItemType(::Const.Items.ItemType.OneHanded) && off==null};
};
::Dossier.applyStoryReward <- function(actor,id,properties){
    local D=::DynamicCharacterDossier,S=D.StoryRewards,data=S.actorData(actor),epoch=D.CampaignEpoch,flags=::World.Flags;if(data==null || !S.enabled(data,id))return false;
    local def=S.Definitions[id].Definition,row=data.StoryRewards.Rewards[id];
    if(def.Mode=="perk" && (row.LearnedDay==null || !actor.getSkills().hasSkill(def.SkillID)))return false;
    local conditions=S.conditions(actor);
    if(D.CampaignEpoch!=epoch || ::World.Flags!=flags || S.actorData(actor)!=data || !S.enabled(data,id))return false;
    S.applyEffects(def,properties,conditions);return true;
};
S.synchronize <- function(actor){
    local data=this.actorData(actor),epoch=::DynamicCharacterDossier.CampaignEpoch,flags=::World.Flags;if(data==null)return;
    local D=::DynamicCharacterDossier,skills=actor.getSkills(),skillOwner=skills.m;if(skillOwner.IsUpdating)return;
    local current=function(){local observed=::DynamicCharacterDossier.StoryRewards.actorData(actor);
        local observedSkills=actor.getSkills();return observed==data && observedSkills==skills && skills.m==skillOwner
            && ::DynamicCharacterDossier.CampaignEpoch==epoch && ::World.Flags==flags;
    };
    local settle=function(){
        if(!current() || !D.DistinctionRuntime.updateSkills(skills) || !current())return false;
        skills.m.DCDStoryRefreshPending <- false;return true;
    };
    // A native add/remove may publish its physical change before throwing.
    // Retry derived properties later, never the already completed insertion.
    if("DCDStoryRefreshPending" in skills.m && skills.m.DCDStoryRefreshPending && !settle())return;
    local passive=false;foreach(id,row in data.StoryRewards.Rewards){
        if(!current())return;
        local enabled=this.enabled(data,id),def=enabled ? this.Definitions[id].Definition:row.Definition;
        if(def.Mode=="passive" && enabled)passive=true;
        else if(def.Mode=="skill"){
            if(enabled && !skills.hasSkill(def.SkillID)){
                local skill=::new(def.Script);if(!current())return;
                skills.m.DCDStoryRefreshPending <- true;
                try {D.DistinctionRuntime.addSkill(skills,skill);}catch(error){
                    // Only this exact newly constructed native skill proves our
                    // ownership after an interrupted onAdded/update callback.
                    try {local attached=D.Characters.unwrap(skills.getSkillByID(def.SkillID));
                        if(current() && attached==D.Characters.unwrap(skill))row.Attached=true;
                    }catch(proofError){}
                    throw error;
                }
                if(!current())return;
                local attached=D.Characters.unwrap(skills.getSkillByID(def.SkillID));
                if(!current())return;if(attached==D.Characters.unwrap(skill))row.Attached=true;
                if(!settle())return;
            }
            else if(!enabled && row.Attached){
                if(!current())return;skills.m.DCDStoryRefreshPending <- true;
                try {D.DistinctionRuntime.removeSkill(skills,def.SkillID);}catch(error){
                    try {local attached=skills.getSkillByID(def.SkillID);if(current() && attached==null)row.Attached=false;}catch(proofError){}
                    throw error;
                }
                if(!current())return;row.Attached=false;if(!settle())return;
            }
        }
    }
    if(passive && current() && !skills.hasSkill("effects.dcd_story_rewards")){
        local skill=::new("scripts/skills/effects/dcd_story_rewards_effect");if(!current())return;
        skills.m.DCDStoryRefreshPending <- true;D.DistinctionRuntime.addSkill(skills,skill);settle();
    }
};
local baseTick=R.tick;
R.tick=function(){local result=baseTick.call(this);if(this.isReady())foreach(actor in ::World.getPlayerRoster().getAll())::DynamicCharacterDossier.StoryRewards.synchronize(actor);return result;};
D.MH.hook("scripts/ui/global/data_helper",function(q){
    q.convertEntityToUIData = @(__original) function(entity,activeEntity){local result=__original(entity,activeEntity),S=::DynamicCharacterDossier.StoryRewards,data=S.actorData(entity),offers={};
        if(data!=null)foreach(id,row in data.StoryRewards.Rewards)if(id in S.Definitions && S.Definitions[id].Definition.Mode=="perk"){
            local def=S.Definitions[id].Definition;offers[def.SkillID] <- {Enabled=S.enabled(data,id),Learned=row.LearnedDay!=null};
        }
        result.dcdStoryRewards <- offers;return result;
    };
});
::Hooks.registerJS("ui/mods/dynamic_character_dossier/story_perks.js");
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/story_perks.css");
D.MH.hook("scripts/entity/tactical/player",function(q){
    q.isPerkUnlockable = @(__original) function(id){local S=::DynamicCharacterDossier.StoryRewards;return S.forSkill(id)==null ? __original(id):S.canLearn(this,id);};
    q.unlockPerk = @(__original) function(id){
        local D=::DynamicCharacterDossier,S=D.StoryRewards,key=S.forSkill(id);
        if(key==null)return __original(id);
        if(!S.canLearn(this,id) || !D.ExtensionRuntime.isReady())return false;
        local owner=S.Definitions[key].Owner,handle=D.ExtensionRuntime.capture(owner,this),data=this.m.DCDData;
        local skills=this.getSkills(),skillOwner=skills.m;
        if(skillOwner.IsUpdating)return false;
        local points=this.getPerkPoints(),spent=this.getPerkPointsSpent(),day=D.Characters.day();
        local row=data.StoryRewards.Rewards[key],outcome={Event=key,Choice=owner+":learn",Instance=key,Title=S.Definitions[key].Definition.Name,
            Text="Put the lessons of "+S.Definitions[key].Definition.Name+" into practice.",Participants=[],Item=""};
        local learner=this,current=function(){local observed=learner.getSkills();
            return D.ExtensionRuntime.resolve(owner,handle)==learner && learner.m.DCDData==data
                && data.StoryRewards.Rewards[key]==row && row.LearnedDay==null && observed==skills && skills.m==skillOwner;};
        if(handle==null || !S.canPayNative(points,spent) || !current() || !D.Narrative.canRecordOutcomes(owner,data,[outcome],day) || !current())return false;
        local result=null,nativeFailed=false,nativeError=null;
        try {result=__original(id);}catch(error){
            nativeFailed=true;nativeError=error;
            if(skills.m==skillOwner)skills.m.IsUpdating=false;
        }
        try {
            // Native origin/onAdded callbacks can throw after payment and skill
            // insertion. Reconcile only that exact current learner/payment;
            // never replay the native call or refund its completed mutation.
            local attached=this.getSkills()==skills && skills.hasSkill(id),remaining=this.getPerkPoints(),paid=this.getPerkPointsSpent();
            if((!nativeFailed && !result) || !attached || remaining!=points-1 || paid!=spent+1)
                throw "Native story perk payment did not complete";
            if(!current())throw "Story learner changed during payment";
            row.LearnedDay=day;
            if(!D.Narrative.record(owner,data,outcome,day))throw "Story learning chronicle was not recorded";
            skills.m.DCDStoryRefreshPending <- true;
            if(D.DistinctionRuntime.updateSkills(skills) && D.ExtensionRuntime.resolve(owner,handle)==this && this.m.DCDData==data)
                skills.m.DCDStoryRefreshPending=false;
        }catch(error){
            if(nativeFailed){::logWarning("[DCD] Interrupted story perk reconciliation: "+error);throw nativeError;}
            throw error;
        }
        if(nativeFailed)throw nativeError;
        return result;
    };
});

// Reuse DCD's native consumption boundaries. Only actors with an earned,
// enabled conditional component need an extra property refresh.
S.refreshConditions <- function(actor){
    local D=::DynamicCharacterDossier,data=this.actorData(actor);if(data==null)return false;
    local skills=actor.getSkills();if(skills.m.IsUpdating)return false;
    foreach(id,row in data.StoryRewards.Rewards)if(this.enabled(data,id)){
        local def=this.Definitions[id].Definition;
        if(def.Mode=="perk" && row.LearnedDay==null)continue;
        foreach(effect in def.Effects)if(effect.Condition!="always")return D.DistinctionRuntime.updateSkills(skills);
    }
    return false;
};
local priorConditionRefresh=D.DistinctionRuntime.refreshConditions;
D.DistinctionRuntime.refreshConditions=function(actor){
    local refreshed=priorConditionRefresh.call(this,actor);
    return ::DynamicCharacterDossier.StoryRewards.refreshConditions(actor) || refreshed;
};
