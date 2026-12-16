// Empower one committed direct strike. Normal native hit/damage callbacks remain.
local D=::DynamicCharacterDossier;
D.UnwrittenBlow <- {
    // Precisely the native single-target weapon contract; AoE/shield-only skills
    // and attacks without an equipped weapon are excluded before commitment.
    eligible=function(skill) {
        return skill!=null && skill.isAttack() && !skill.isAOE() && skill.m.IsWeaponSkill
            && skill.getID()!="actives.split_shield" && skill.m.Item!=null && !skill.m.Item.isNull();
    },
    charge=function(skill){if(skill.getContainer()==null)return null;return skill.getContainer().getSkillByID("actives.dcd_unwritten_blow");},
    armed=function(skill){local charge=this.charge(skill);return charge!=null && charge.selected() && charge.m.Armed && !charge.m.Spent && this.eligible(skill);},
    nativeProperties=function(skill,callback){
        if(skill==null || !skill.m.DCDFirstUnwritten)return callback();
        local prior=skill.m.DCDNativeHitchance;skill.m.DCDNativeHitchance <- true;
        try{local result=callback();skill.m.DCDNativeHitchance <- prior;return result;}
        catch(error){skill.m.DCDNativeHitchance <- prior;throw error;}
    }
};
D.MH.hook("scripts/skills/skill",function(q) {
    q.m.DCDDirectUse <- false;q.m.DCDFirstUnwritten <- false;q.m.DCDNativeHitchance <- false;q.m.DCDCommittedStrike <- null;q.m.DCDInUse <- false;
    q.getFatigueCost = @(__original) function(){local cost=__original();return cost+(::DynamicCharacterDossier.UnwrittenBlow.armed(this) ? 15 : 0);};
    q.use = @(__original) function(tile,forFree=false) {
        local actor=this.getContainer().getActor(),active=::Tactical.TurnSequenceBar.getActiveEntity(),prior=this.m.DCDDirectUse;
        // Native child m tables delegate to the skill defaults. New-slot writes
        // keep transient state on this skill and visible to property admission.
        this.m.DCDDirectUse <- !forFree && active!=null && active.getID()==actor.getID();
        local committed=this.m.DCDCommittedStrike,inUse=this.m.DCDInUse,target=tile==null ? null : tile.getEntity();this.m.DCDInUse <- true;
        // Aimed Shot and other native attacks schedule their first strike after
        // use() returns. Keep only its bounded actor/target IDs until that strike.
        if(this.m.DCDDirectUse && ::DynamicCharacterDossier.UnwrittenBlow.armed(this)
            && target!=null && target.isAlive() && target.isAttackable())
            this.m.DCDCommittedStrike <- {Actor=actor.getID(),Target=target.getID(),Round=::Time.getRound()};
        try{local result=__original(tile,forFree);this.m.DCDDirectUse <- prior;this.m.DCDInUse <- inUse;
            if(!result)this.m.DCDCommittedStrike <- committed;return result;}
        catch(e){this.m.DCDDirectUse <- prior;this.m.DCDInUse <- inUse;this.m.DCDCommittedStrike <- committed;throw e;}
    };
    q.attackEntity = @(__original) function(user,target,allowDiversion=true) {
        local U=::DynamicCharacterDossier.UnwrittenBlow,pending=this.m.DCDCommittedStrike,active=::Tactical.TurnSequenceBar.getActiveEntity();
        local delayed=!this.m.DCDInUse && pending!=null && pending.Round==::Time.getRound() && user!=null && target!=null && pending.Actor==user.getID() && pending.Target==target.getID()
            && active!=null && active.getID()==user.getID();
        local empower=(this.m.DCDDirectUse || delayed) && U.armed(this)
            && target!=null && target.isAlive() && target.isAttackable(),prior=this.m.DCDFirstUnwritten;
        if(this.m.DCDDirectUse || delayed)this.m.DCDCommittedStrike <- null;
        this.m.DCDFirstUnwritten <- empower;
        if(empower){local charge=U.charge(this);charge.m.Armed=false;charge.m.Spent=true;}
        try{local result=__original(user,target,allowDiversion);this.m.DCDFirstUnwritten <- prior;return result;}
        catch(e){this.m.DCDFirstUnwritten <- prior;throw e;}
    };
    q.isUsingHitchance = @(__original) function(){return this.m.DCDFirstUnwritten && !this.m.DCDNativeHitchance ? false : __original();};
    q.getHitchance = @(__original) function(target){if(target!=null && target.isAttackable() && ::DynamicCharacterDossier.UnwrittenBlow.armed(this))return 100;return __original(target);};
});
D.MH.hook("scripts/skills/skill_container",function(q) {
    q.callSkillsFunction = @(__original) function(name,args=null,update=true,aliveOnly=false) {
        // MSU's notification helper zeroes BusyStack. Preserve pending native
        // flail/projectile work across notifications, retaining lifecycle resets.
        local notifications=["onBeforeAnySkillExecuted","onAnySkillExecuted","onGetHitFactors","onGetHitFactorsAsTarget","onQueryTooltip","onQueryTileTooltip","onAffordablePreview", "onBeforeTargetHit","onTargetHit","onTargetMissed","onMissed","onTargetKilled","onOtherActorDeath","onDamageReceived","onAfterDamageReceived"];
        if(notifications.find(name)==null || this.m.BusyStack<=0)return __original(name,args,update,aliveOnly);
        local state=this.m,actor=this.getActor(),id=actor.getID(),epoch=::DynamicCharacterDossier.CampaignEpoch,prior=state.BusyStack;
        local container=this,restore=function(){if(container.m==state && ::DynamicCharacterDossier.CampaignEpoch==epoch
            && container.getActor().getID()==id && actor.isAlive())state.BusyStack+=prior;};
        // Isolate the old pending work from any new work the helper's callbacks
        // schedule, even if a later framework stops resetting the counter.
        state.BusyStack=0;
        try{local result=__original(name,args,update,aliveOnly);restore();return result;}
        catch(error){restore();throw error;}
    };
    q.buildPropertiesForUse = @(__original) function(skill,target) {
        // Native perks inspect the attack classification while building stats.
        // Certainty is applied to the native hit roll, preserving these perks.
        local p=::DynamicCharacterDossier.UnwrittenBlow.nativeProperties(skill,function(){return __original(skill,target);}.bindenv(this));
        if(skill!=null && "DCDFirstUnwritten" in skill.m && skill.m.DCDFirstUnwritten) {
            p.DamageDirectMult=1.0;p.DamageDirectAdd=1.0-skill.m.DirectDamageMult;
            p.DamageDirectMeleeAdd=0.0;p.DamageDirectRangedAdd=0.0;p.DamageArmorMult=0.0;
        }
        return p;
    };
    q.buildPropertiesForDefense = @(__original) function(attacker,skill){return ::DynamicCharacterDossier.UnwrittenBlow.nativeProperties(skill,function(){return __original(attacker,skill);}.bindenv(this));};
});
D.MH.hook("scripts/entity/tactical/actor",function(q){
    // Nimble and other native damage protections distinguish weapon attacks
    // from effects which don't roll hitchance. Retain that classification here.
    q.onDamageReceived = @(__original) function(attacker,skill,hitInfo){
        return ::DynamicCharacterDossier.UnwrittenBlow.nativeProperties(skill,function(){return __original(attacker,skill,hitInfo);}.bindenv(this));
    };
});
