// Native classification only. Initial force composition stays on the tactical
// state, not in a dossier: deaths, reinforcements and resurrection cannot inflate it.
::DynamicCharacterDossier.CombatContext <- {
    notableOrc = function(type) {
        local E=::Const.EntityType;
        return type==E.OrcWarrior || type==E.OrcWarlord || type==E.OrcBerserker;
    },
    majorBeast = function(type) {
        local E=::Const.EntityType;
        return type==E.Unhold || type==E.UnholdFrost || type==E.UnholdBog
            || type==E.BarbarianUnhold || type==E.BarbarianUnholdFrost
            || type==E.Schrat || type==E.Lindwurm;
    },
    // Capture native attribution BEFORE the original credited-kill callback.
    // IsMiniboss may be inherited; a Lindwurm tail is not a separate beast.
    killFacts = function(target) {
        local name=target.getKilledName(),xp=target.getXPValue(),type=target.getType();
        return {
            Name=name,XP=xp,Type=type,
            Friendly=target.isPlayerControlled() || target.isAlliedWithPlayer(),
            Champion=target.m.IsMiniboss==true,Orc=this.notableOrc(type),
            Beast=this.majorBeast(type) && !::isKindOf(target,"lindwurm_tail")
        };
    },
    undead = function(type) {
        local faction=::Const.EntityType.getDefaultFaction(type);
        return faction==::Const.FactionType.Undead || faction==::Const.FactionType.Zombies;
    },
    personalBest = function(bro,state,outcome="unknown") {
        local D=::DynamicCharacterDossier;
        if(D.Loading) return null;
        bro=D.Characters.unwrap(bro);state=D.Characters.unwrap(state);
        if(state==null || state.isScenarioMode() || !D.Characters.active(bro)
            || !("DCDCombatContext" in state.m) || state.m.DCDCombatContext==null) return null;
        local context=state.m.DCDCombatContext,id=bro.getID();
        // A full initial deployed baseline is required. An absent context after
        // a tactical load is not evidence that the current tally began at zero.
        if(!("Participants" in context) || !(id in context.Participants)
            || !("ParticipantUIDs" in context) || !(id in context.ParticipantUIDs)
            || context.ParticipantUIDs[id]!=bro.getFlags().getAsInt("DCD.UID")) return null;
        local before=context.Participants[id],total=bro.getLifetimeStats().Kills;
        if(typeof before!="integer" || typeof total!="integer" || before<0 || total<before) return null;
        local result={Kills=total-before,Outcome=outcome};
        if("Encounter" in context && typeof context.Encounter=="string" && context.Encounter.len()>0
            && context.Encounter.len()<=D.Store.TextLimit) result.Encounter <- context.Encounter;
        return result;
    },
    capture = function(state) {
        local result={Hostiles=0,UndeadHostiles=0,Undead=false,Deed=null,Location="",Encounter="",Participants={},ParticipantUIDs={}};
        // LastLocation is captured before native world callbacks destroy it.
        local p=state!=null ? state.getStrategicProperties() : null;
        // The library is a scripted fight, not an IsAttackingLocation assault.
        // Its exact CombatID is set by the native Sunken Library entry event.
        if(p!=null && "CombatID" in p && p.CombatID=="SunkenLibrary") {
            result.Deed="lorebreaker";result.Location="Sunken Library";result.Encounter="Sunken Library";
        }
        if(p!=null && p.IsAttackingLocation) {
            local location=::World.State.getLastLocation();
            if(location!=null) {
                // Any actual location assault may supply readable context; only
                // the exact existing whitelist can still grant a legendary deed.
                result.Encounter=location.getName();
                // Derived native locations inherit m.TypeID. Use the native
                // accessor rather than an own-slot presence check.
                local typeID=location.getTypeID();
                local deeds={
                    ["location.kraken_cult"]="leviathans_bane",
                    ["location.black_monolith"]="the_unbroken_line",
                    ["location.tundra_elk_location"]="winters_bane"
                };
                if(typeID in deeds) {
                    result.Deed=deeds[typeID];
                    result.Location=location.getName();
                }
            }
        }
        // Native managers are WeakTableRef instances: `in` does not discover
        // forwarded methods, although calling those documented methods works.
        foreach(bro in ::Tactical.Entities.getAllInstancesAsArray())
            if(::DynamicCharacterDossier.Characters.active(bro)) {
                result.Participants[bro.getID()] <- bro.getLifetimeStats().Kills;
                result.ParticipantUIDs[bro.getID()] <- ::DynamicCharacterDossier.Characters.uid(bro);
            }
        foreach(enemy in ::Tactical.Entities.getAllHostilesAsArray()) {
            if (!enemy.isAlive() || enemy.isNonCombatant() || ::isKindOf(enemy,"lindwurm_tail")) continue;
            result.Hostiles++;
            if (this.undead(enemy.getType())) result.UndeadHostiles++;
        }
        result.Undead=result.Hostiles>0 && result.UndeadHostiles*2>result.Hostiles;
        return result;
    }
};
