// Recreated by DCD integration from a plain, frozen deployment snapshot.
// The skill is deliberately not native-serialized: ownership and the
// once-ever perk award live exclusively in the validated dossier supplement.
this.dcd_distinction_effect <- this.inherit("scripts/skills/skill", {
    m = {Snapshot=null,KillSpent=false,LastKills=0,ConditionContext=null,ConditionProperties=null,HasConditionalGeneral=false},
    function create() {
        this.m.ID="effects.dcd_distinction";
        this.m.Name="Distinctions";
        this.m.Description="";
        this.m.Icon="";
        this.m.Type=this.Const.SkillType.Special;
        this.m.Order=this.Const.SkillOrder.VeryLast;
        this.m.IsActive=false;
        this.m.IsStacking=false;
        this.m.IsHidden=true;
        this.m.IsSerialized=false;
    }
    function getTooltip() {
        local snapshot=this.m.Snapshot;
        if(snapshot==null || snapshot.ActiveID==null || !snapshot.Enabled)return [];
        local D=::DynamicCharacterDossier,def=D.Distinctions.definition(snapshot.ActiveID);
        if(def==null)return [];
        return [{id=1,type="title",text=D.UI.plainText(def.Name)},
            {id=2,type="text",icon="ui/icons/special.png",text=D.UI.statText(D.UI.benefitText(def.ID,true))}];
    }
    function configure(snapshot) {
        ::DynamicCharacterDossier.Distinctions.validateSnapshot(snapshot);
        this.m.Snapshot=::DynamicCharacterDossier.Store.copy(snapshot);
        // Reuse the single mechanical owner. Native passiveSkills queries Trait;
        // no second effect can duplicate the selected benefit.
        this.m.Type=this.Const.SkillType.Trait | this.Const.SkillType.Special;
        this.m.IsHidden=snapshot.ActiveID==null || !snapshot.Enabled;
        this.m.Icon="";this.m.Name="Distinctions";
        if(snapshot.ActiveID!=null) {
            local def=::DynamicCharacterDossier.Milestones.definition(snapshot.ActiveID);
            if(def!=null) {this.m.Icon=def.icon=="" ? "ui/icons/special.png" : def.icon;this.m.Name=def.name;}
        }
        this.m.ConditionProperties=null;
        this.m.HasConditionalGeneral=false;
        foreach(id in snapshot.MedalIDs) {
            local def=::DynamicCharacterDossier.Distinctions.definition(id),sets=[def.Passive];
            if(id==snapshot.ActiveID)sets.push(def.Active);
            foreach(effects in sets)foreach(effect in effects)
                if(effect.Phase=="general" && ["always","morale","miasma"].find(effect.Condition)==null)this.m.HasConditionalGeneral=true;
        }
        // Refreshing a DTO/settings gate must never re-arm the kill refund.
    }
    function context() {
        local actor=this.getContainer().getActor();
        local result={AdjacentAllies=0,InMelee=false,LowHealth=false,HighFatigue=false};
        result.LowHealth=actor.getHitpointsMax()>0 && actor.getHitpoints()*2<=actor.getHitpointsMax();
        result.HighFatigue=actor.getFatigueMax()>0 && actor.getFatigue()*2>=actor.getFatigueMax();
        // An unplaced world actor is not evidence of tactical isolation.
        if(!actor.isPlacedOnMap()) {result.AdjacentAllies=-1;return result;}
        local tile=actor.getTile();
        for(local i=0;i<6;i++) if(tile.hasNextTile(i)) {
            local next=tile.getNextTile(i);
            if(!next.IsOccupiedByActor) continue;
            local other=next.getEntity();
            if(!other.isAlive()) continue;
            if(actor.isAlliedWith(other)) {
                // Dogs, allied nobles and summons are not company brothers.
                if(other.getType()==this.Const.EntityType.Player && other.isPlayerControlled()) result.AdjacentAllies++;
            } else if(!other.isNonCombatant()) result.InMelee=true;
        }
        return result;
    }
    function targetContext(target) {
        local result={Orc=false,Beast=false,Undead=false,Champion=false};
        if(target==null) return result;
        local actor=this.getContainer().getActor();
        if(actor.isAlliedWith(target)) return result;
        local type=target.getType(),faction=this.Const.EntityType.getDefaultFaction(type);
        result.Orc=faction==this.Const.FactionType.Orcs;
        result.Beast=faction==this.Const.FactionType.Beasts;
        result.Undead=faction==this.Const.FactionType.Undead || faction==this.Const.FactionType.Zombies;
        result.Champion=target.m.IsMiniboss==true;
        return result;
    }
    function onUpdate(properties) {
        local context=this.m.HasConditionalGeneral ? this.context() : {};
        ::DynamicCharacterDossier.Distinctions.applyProperties(this.m.Snapshot,properties,context);
        // The candidate becomes a cache hit only after native update publishes
        // this exact properties table on the actor. A failed update never does.
        this.m.ConditionContext=::DynamicCharacterDossier.Store.copy(context);
        this.m.ConditionProperties=properties;
    }
    function onAfterUpdate(properties) {
        if(this.m.Snapshot==null || !this.m.Snapshot.Enabled) return;
        // MSU >=1.9 resets the derived FatigueCost before each update. Apply to
        // the reset cost once, allowing mastery and other multipliers to coexist.
        foreach(skill in this.getContainer().query(this.Const.SkillType.Active,true,true)) {
            local reduction=::DynamicCharacterDossier.Distinctions.fatigueReduction(this.m.Snapshot,skill.getID());
            if(reduction>0) skill.m.FatigueCost=this.Math.max(0,skill.m.FatigueCost-reduction);
        }
    }
    function onAnySkillUsed(skill,target,properties) {
        if(skill==null || !skill.isAttack()) return;
        ::DynamicCharacterDossier.Distinctions.applyTargetProperties(this.m.Snapshot,properties,this.targetContext(target));
    }
    function onBeingAttacked(attacker,skill,properties) {
        ::DynamicCharacterDossier.Distinctions.applyDefenseProperties(this.m.Snapshot,properties,this.targetContext(attacker));
    }
    function onBeforeDamageReceived(attacker,skill,hitInfo,properties) {
        ::DynamicCharacterDossier.Distinctions.applyDamageProperties(this.m.Snapshot,properties,this.targetContext(attacker));
    }
    function resetKillGuard() {
        this.m.KillSpent=false;
        this.m.LastKills=this.getContainer().getActor().getLifetimeStats().Kills;
    }
    function onAdded() {this.resetKillGuard();}
    function onTurnStart() {this.resetKillGuard();}
    function onCombatStarted() {this.resetKillGuard();}
    function onCombatFinished() {this.resetKillGuard();}
    function onTargetKilled(target,skill) {
        local actor=this.getContainer().getActor(),kills=actor.getLifetimeStats().Kills;
        local credited=typeof kills=="integer" && kills>this.m.LastKills;
        this.m.LastKills=kills;
        // VeryLast follows the native stats collector. A kill which did not
        // increase its credited lifetime total cannot grant the reward.
        local refund=::DynamicCharacterDossier.Distinctions.killFatigue(this.m.Snapshot);
        if(refund==0 || this.m.KillSpent || !credited || target==null || actor.isAlliedWith(target) || target.getXPValue()<=0) return;
        local active=this.Tactical.TurnSequenceBar.getActiveEntity();
        if(active==null || active.getID()!=actor.getID()) return;
        this.m.KillSpent=true;
        actor.setFatigue(this.Math.max(0,actor.getFatigue()-refund));
        actor.setDirty(true);
    }
});
