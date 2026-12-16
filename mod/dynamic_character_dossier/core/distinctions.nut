// Researched base-game reward budgets; see MILESTONE_BALANCE_0.5.9.md.
// Gameplay projections never mutate base stats, medal ownership, the selected
// medal or the permanent perk-award ledger.
::DynamicCharacterDossier.Distinctions <- {
    Schema = 1,
    MaxRevision = 2147483647,
    Mythics = ["arena_legend","leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"],
    Catalogue = [],
    StatLabels = {MeleeSkill="Melee Skill",RangedSkill="Ranged Skill",MeleeDefense="Melee Defence",RangedDefense="Ranged Defence",Bravery="Resolve",Stamina="Maximum Fatigue",Initiative="Initiative"},
    definition = function(id) {
        if(typeof id!="string") return null;
        foreach(def in this.Catalogue) if(def.ID==id) return def;
        local D=::DynamicCharacterDossier;
        return "Extensions" in D ? D.Extensions.activeBonusDefinition(id) : null;
    },
    validate = function(data) {
        if(!("Distinctions" in data)) return data;
        local s=data.Distinctions;
        if(typeof s!="table") throw "Invalid saved distinctions";
        foreach(key,value in s)
            if(["Schema","ActiveID","Revision","PerkAwarded","PerkMilestoneID","PerkDay"].find(key)==null) throw "Unknown saved distinction field";
        if(!("Schema" in s) || typeof s.Schema!="integer" || s.Schema!=this.Schema
            || !("ActiveID" in s) || !("Revision" in s) || typeof s.Revision!="integer" || s.Revision<0 || s.Revision>this.MaxRevision
            || !("PerkAwarded" in s) || typeof s.PerkAwarded!="bool" || !("PerkMilestoneID" in s) || !("PerkDay" in s))
            throw "Invalid saved distinctions";
        if(s.ActiveID!=null) {
            local D=::DynamicCharacterDossier,id=s.ActiveID;
            if(typeof id!="string" || !(id in data.Milestones)) throw "Unearned saved active distinction";
            if(id.find(":")!=null) {
                local earned="Extensions" in D ? D.Extensions.earnedBonus(data,id) : null;
                // The saved marker survives provider removal. It never grants a
                // live effect without a matching registered definition.
                if(earned==null || earned.Bonus.Active.len()==0) throw "Unearned saved active distinction";
            } else if(this.definition(id)==null) throw "Unearned saved active distinction";
        }
        if(s.PerkAwarded) {
            if(typeof s.PerkMilestoneID!="string" || this.Mythics.find(s.PerkMilestoneID)==null || !(s.PerkMilestoneID in data.Milestones)
                || typeof s.PerkDay!="integer" || s.PerkDay<=0) throw "Invalid saved mythical perk award";
        } else if(s.PerkMilestoneID!=null || s.PerkDay!=null) throw "Invalid unawarded mythical perk ledger";
        return data;
    },
    ensure = function(data) {
        this.validate(data);
        if(!("Distinctions" in data)) data.Distinctions <- {Schema=this.Schema,ActiveID=null,Revision=0,PerkAwarded=false,PerkMilestoneID=null,PerkDay=null};
        return data.Distinctions;
    },
    highest = function(data) {
        local groups={},result=[];
        foreach(def in this.Catalogue) if(def.ID in data.Milestones)
            if(!(def.Group in groups) || groups[def.Group].Rank<def.Rank) groups[def.Group] <- def;
        foreach(def in this.Catalogue) if(def.Group in groups && groups[def.Group].ID==def.ID) result.push(def.ID);
        local D=::DynamicCharacterDossier;
        if("Extensions" in D)foreach(id in D.Extensions.awardedBonusIDs(data))result.push(id);
        return result;
    },
    effectiveID = function(data,id) {
        local original=this.definition(id);
        if(original==null || !(id in data.Milestones)) return null;
        if("Provider" in original && !::DynamicCharacterDossier.Extensions.qualifiedBonus(data,id))return null;
        foreach(candidate in this.highest(data)) if(this.definition(candidate).Group==original.Group) return candidate;
        return null;
    },
    selectable = function(def) {return def!=null && (!("Provider" in def || "Declarative" in def) || def.Active.len()>0);},
    firstMythic = function(data) {
        local fallback=null,known=null,knownDay=null;
        foreach(id in this.Mythics) if(id in data.Milestones) {
            if(fallback==null) fallback=id;
            local day=data.Milestones[id];
            if(typeof day=="integer" && day>0 && (knownDay==null || day<knownDay)) {known=id;knownDay=day;}
        }
        return known!=null ? known : fallback;
    },
    snapshot = function(data,enabled=true) {
        this.validate(data);
        if(typeof enabled!="bool") throw "Invalid distinction effects gate";
        local active="Distinctions" in data ? data.Distinctions.ActiveID : null;
        active=this.effectiveID(data,active);
        if(!this.selectable(this.definition(active)))active=null;
        return {Enabled=enabled,ActiveID=active,MedalIDs=this.highest(data)};
    },
    validateSnapshot = function(s) {
        if(typeof s!="table" || !("Enabled" in s) || typeof s.Enabled!="bool" || !("ActiveID" in s)
            || !("MedalIDs" in s) || typeof s.MedalIDs!="array") throw "Invalid distinction battle snapshot";
        local groups={};
        foreach(id in s.MedalIDs) {
            local def=this.definition(id);
            if(def==null || def.Group in groups) throw "Invalid distinction battle medals";
            groups[def.Group] <- true;
        }
        if(s.ActiveID!=null && (typeof s.ActiveID!="string" || s.MedalIDs.find(s.ActiveID)==null)) throw "Invalid distinction battle selection";
        return s;
    },
    condition = function(name,context) {
        if(name=="always" || name=="miasma" || name=="morale") return true;
        if(name=="solo") return "AdjacentAllies" in context && context.AdjacentAllies==0;
        if(name=="formation") return "AdjacentAllies" in context && context.AdjacentAllies>=2;
        if(name=="low_health") return "LowHealth" in context && context.LowHealth==true;
        if(name=="high_fatigue") return "HighFatigue" in context && context.HighFatigue==true;
        if(name=="melee") return "InMelee" in context && context.InMelee==true;
        return name in context && context[name]==true;
    },
    totals = function(snapshot,phase,context) {
        local result={};
        if(snapshot==null || !snapshot.Enabled) return result;
        foreach(id in snapshot.MedalIDs) {
            local def=this.definition(id);
            if(def==null)continue;
            foreach(effect in def.Passive) if(effect.Phase==phase && this.condition(effect.Condition,context))
                result[effect.Stat] <- (effect.Stat in result ? result[effect.Stat] : 0)+effect.Value;
            if(id==snapshot.ActiveID) foreach(effect in def.Active) if(effect.Phase==phase && this.condition(effect.Condition,context))
                result[effect.Stat] <- (effect.Stat in result ? result[effect.Stat] : 0)+effect.Value;
        }
        return result;
    },
    apply = function(snapshot,properties,phase,context) {
        foreach(stat,value in this.totals(snapshot,phase,context)) {
            if(!(stat in properties)) continue;
            // Percentage contributions are added before multiplying once, so
            // a +5% passive and +15% selected reward produce exactly +20%.
            if(stat.find("Mult")!=null) properties[stat] *= 1.0+value/100.0;
            else if(stat=="RerollMoraleChance") properties[stat]=::Math.min(100,properties[stat]+value);
            else properties[stat] += value;
        }
    },
    applyProperties = function(snapshot,properties,context) {this.apply(snapshot,properties,"general",context);},
    applyTargetProperties = function(snapshot,properties,context) {this.apply(snapshot,properties,"attack",context);},
    applyDefenseProperties = function(snapshot,properties,context) {this.apply(snapshot,properties,"defense",context);},
    applyDamageProperties = function(snapshot,properties,context) {this.apply(snapshot,properties,"damage",context);},
    fatigueReduction = function(snapshot,id) {
        if(snapshot==null || !snapshot.Enabled || snapshot.ActiveID!="battle_hardened_100") return 0;
        return ["actives.shieldwall","actives.riposte"].find(id)!=null ? 4 : 0;
    },
    killFatigue = function(snapshot) {return snapshot!=null && snapshot.Enabled && snapshot.ActiveID=="deaths_companion" ? 8 : 0;},
    projection = function(data,enabled=true) {
        local s=this.snapshot(data,enabled),state="Distinctions" in data ? data.Distinctions : null;
        local result={Enabled=enabled,ActiveID=s.ActiveID,Revision=state!=null ? state.Revision : 0,
            PerkAwarded=state!=null && state.PerkAwarded,PerkMilestoneID=state!=null ? state.PerkMilestoneID : null,
            PerkDay=state!=null ? state.PerkDay : null,General=[],Conditional=[],Contributions=[],Medals=[]},general={};
        local displayed=clone this.Catalogue;
        foreach(id in s.MedalIDs) {
            local provider=this.definition(id);
            if(provider!=null && "Provider" in provider)displayed.push(provider);
        }
        foreach(def in displayed) if(def.ID in data.Milestones) {
            local effective=s.MedalIDs.find(def.ID)!=null;
            local family=this.definition(this.effectiveID(data,def.ID));
            local item={ID=def.ID,Name=def.Name,PassiveText=def.PassiveText,ActiveText=def.ActiveText,
                FamilyPassiveID=family.ID,FamilyPassiveName=family.Name,FamilyPassiveText=family.PassiveText,
                EffectivePassive=effective,Selectable=effective && this.selectable(def),Group=def.Group,Rank=def.Rank,Mythic=this.Mythics.find(def.ID)!=null};
            result.Medals.push(item);
            if(!effective) continue;
            result.Contributions.push({ID=def.ID,Name=def.Name,Text=def.PassiveText,Group=def.Group});
            local hasConditional=false;
            foreach(effect in def.Passive) {
                if(effect.Phase=="general" && effect.Condition=="always" && effect.Stat in this.StatLabels)
                    general[effect.Stat] <- (effect.Stat in general ? general[effect.Stat] : 0)+effect.Value;
                else hasConditional=true;
            }
            if(hasConditional) result.Conditional.push({Label=def.Name,Text=def.PassiveText});
        }
        foreach(stat in ["MeleeSkill","RangedSkill","MeleeDefense","RangedDefense","Bravery","Stamina","Initiative"])
            if(stat in general && general[stat]!=0) result.General.push({Label=this.StatLabels[stat],Value=general[stat],Text="+"+general[stat]+" "+this.StatLabels[stat]});
        return result;
    }
};

local D=::DynamicCharacterDossier.Distinctions;
local effect=function(stat,value,condition="always",phase="general") {return {Stat=stat,Value=value,Condition=condition,Phase=phase};};
// No universal Hitpoints bonus: native skill updates preserve HP percentage,
// and changing a maximum must never turn selection into a healing action.
foreach(definition in [
    {
        ID = "teacher",
        Group = "teaching",
        Rank = 1,
        PassiveText = "+2 Resolve with at least two adjacent allied brothers.",
        ActiveText = "An additional +5 Resolve with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",2,"formation")],
        Active = [effect("Bravery",5,"formation")]
    },
    {
        ID = "trade_remembered",
        Group = "crafting",
        Rank = 1,
        PassiveText = "+5 Initiative while current Fatigue is at least half Maximum Fatigue.",
        ActiveText = "+5 Maximum Fatigue.",
        Passive = [effect("Initiative",5,"high_fatigue")],
        Active = [effect("Stamina",5)]
    },
    {
        ID = "learned_on_road",
        Group = "learning",
        Rank = 1,
        PassiveText = "+5 Initiative with no adjacent allied brother.",
        ActiveText = "+3 Melee Skill and +3 Ranged Skill.",
        Passive = [effect("Initiative",5,"solo")],
        Active = [effect("MeleeSkill",3),effect("RangedSkill",3)]
    },
    {
        ID = "blooded",
        Group = "blooded",
        Rank = 1,
        PassiveText = "+1 Resolve.",
        ActiveText = "+5 Resolve.",
        Passive = [effect("Bravery",1)],
        Active = [effect("Bravery",5)]
    },
    {
        ID = "first_blood",
        Group = "kills",
        Rank = 1,
        PassiveText = "+1 Melee Skill.",
        ActiveText = "+3 Melee Skill.",
        Passive = [effect("MeleeSkill",1)],
        Active = [effect("MeleeSkill",3)]
    },
    {
        ID = "killer",
        Group = "kills",
        Rank = 2,
        PassiveText = "+2 Melee Skill and +1 Ranged Skill.",
        ActiveText = "+4 Melee Skill and +4 Ranged Skill.",
        Passive = [effect("MeleeSkill",2),effect("RangedSkill",1)],
        Active = [effect("MeleeSkill",4),effect("RangedSkill",4)]
    },
    {
        ID = "seasoned_killer",
        Group = "kills",
        Rank = 3,
        PassiveText = "+3 Melee Skill and +2 Ranged Skill.",
        ActiveText = "+5 Melee Skill and +5 Ranged Skill.",
        Passive = [effect("MeleeSkill",3),effect("RangedSkill",2)],
        Active = [effect("MeleeSkill",5),effect("RangedSkill",5)]
    },
    {
        ID = "deaths_companion",
        Group = "kills",
        Rank = 4,
        PassiveText = "+3 Melee Skill and +3 Ranged Skill.",
        ActiveText = "+5 Melee Skill and +5 Ranged Skill. Recover 8 Fatigue after the first credited hostile kill during his own turn; once per turn.",
        Passive = [effect("MeleeSkill",3),effect("RangedSkill",3)],
        Active = [effect("MeleeSkill",5),effect("RangedSkill",5)]
    },
    {
        ID = "veteran",
        Group = "battles",
        Rank = 1,
        PassiveText = "+2 Maximum Fatigue.",
        ActiveText = "+4 Melee Defence.",
        Passive = [effect("Stamina",2)],
        Active = [effect("MeleeDefense",4)]
    },
    {
        ID = "battle_hardened_100",
        Group = "battles",
        Rank = 3,
        PassiveText = "+3 Maximum Fatigue.",
        ActiveText = "+5 Melee Defence. Shieldwall and Riposte cost 4 less Fatigue, before other cost multipliers.",
        Passive = [effect("Stamina",3)],
        Active = [effect("MeleeDefense",5)]
    },
    {
        ID = "old_guard",
        Group = "days",
        Rank = 2,
        PassiveText = "+2 Resolve.",
        ActiveText = "+6 Resolve with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",2)],
        Active = [effect("Bravery",6,"formation")]
    },
    {
        ID = "company_relic",
        Group = "days",
        Rank = 4,
        PassiveText = "+3 Resolve.",
        ActiveText = "+6 Resolve and recover 4 additional Fatigue per turn with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",3)],
        Active = [effect("Bravery",6,"formation"),effect("FatigueRecoveryRate",4,"formation")]
    },
    {
        ID = "arena_blooded",
        Group = "arena",
        Rank = 2,
        PassiveText = "+1 Melee Defence with no adjacent allied brother.",
        ActiveText = "+4 Melee Skill with no adjacent allied brother.",
        Passive = [effect("MeleeDefense",1,"solo")],
        Active = [effect("MeleeSkill",4,"solo")]
    },
    {
        ID = "arena_champion",
        Group = "arena",
        Rank = 4,
        PassiveText = "+2 Melee Defence and +3 Initiative with no adjacent allied brother.",
        ActiveText = "An additional +4 Melee Defence and +8 Initiative with no adjacent allied brother.",
        Passive = [effect("MeleeDefense",2,"solo"),effect("Initiative",3,"solo")],
        Active = [effect("MeleeDefense",4,"solo"),effect("Initiative",8,"solo")]
    },
    {
        ID = "arena_legend",
        Group = "arena",
        Rank = 5,
        PassiveText = "+3 Melee Defence and +5 Initiative with no adjacent allied brother.",
        ActiveText = "An additional +7 Melee Defence and +15 Initiative with no adjacent allied brother (+10 Melee Defence and +20 Initiative total).",
        Passive = [effect("MeleeDefense",3,"solo"),effect("Initiative",5,"solo")],
        Active = [effect("MeleeDefense",7,"solo"),effect("Initiative",15,"solo")]
    },
    {
        ID = "champions_bane",
        Group = "champions",
        Rank = 1,
        PassiveText = "+2 Melee Skill and +2 Ranged Skill when attacking an enemy champion.",
        ActiveText = "An additional +6 Melee Skill and +6 Ranged Skill when attacking an enemy champion (+8 total).",
        Passive = [effect("MeleeSkill",2,"Champion","attack"),effect("RangedSkill",2,"Champion","attack")],
        Active = [effect("MeleeSkill",6,"Champion","attack"),effect("RangedSkill",6,"Champion","attack")]
    },
    {
        ID = "champion_hunter",
        Group = "champions",
        Rank = 2,
        PassiveText = "+3 Melee Skill and +3 Ranged Skill when attacking an enemy champion.",
        ActiveText = "An additional +9 Melee Skill and +9 Ranged Skill when attacking an enemy champion (+12 total).",
        Passive = [effect("MeleeSkill",3,"Champion","attack"),effect("RangedSkill",3,"Champion","attack")],
        Active = [effect("MeleeSkill",9,"Champion","attack"),effect("RangedSkill",9,"Champion","attack")]
    },
    {
        ID = "scarred_once",
        Group = "scars",
        Rank = 1,
        PassiveText = "+2 Maximum Fatigue.",
        ActiveText = "+5 Maximum Fatigue.",
        Passive = [effect("Stamina",2)],
        Active = [effect("Stamina",5)]
    },
    {
        ID = "iron_remains",
        Group = "scars",
        Rank = 3,
        PassiveText = "+3 Maximum Fatigue.",
        ActiveText = "+8 Maximum Fatigue and +4 Resolve.",
        Passive = [effect("Stamina",3)],
        Active = [effect("Stamina",8),effect("Bravery",4)]
    },
    {
        ID = "survivor",
        Group = "survivals",
        Rank = 1,
        PassiveText = "+3 Resolve while at or below half Hitpoints.",
        ActiveText = "+8 Resolve while at or below half Hitpoints.",
        Passive = [effect("Bravery",3,"low_health")],
        Active = [effect("Bravery",8,"low_health")]
    },
    {
        ID = "twice_born",
        Group = "survivals",
        Rank = 2,
        PassiveText = "+4 Resolve while at or below half Hitpoints.",
        ActiveText = "+12 Resolve and +4 Melee Defence while at or below half Hitpoints.",
        Passive = [effect("Bravery",4,"low_health")],
        Active = [effect("Bravery",12,"low_health"),effect("MeleeDefense",4,"low_health")]
    },
    {
        ID = "orcslayer",
        Group = "orcslayer",
        Rank = 1,
        PassiveText = "+7% armour damage against hostile orcs.",
        ActiveText = "An additional +18% armour damage against hostile orcs (+25% total).",
        Passive = [effect("DamageArmorMult",7,"Orc","attack")],
        Active = [effect("DamageArmorMult",18,"Orc","attack")]
    },
    {
        ID = "beast_hunter",
        Group = "beast_hunter",
        Rank = 1,
        PassiveText = "+7% Hitpoint damage against hostile beasts.",
        ActiveText = "An additional +18% Hitpoint damage against hostile beasts (+25% total).",
        Passive = [effect("DamageRegularMult",7,"Beast","attack")],
        Active = [effect("DamageRegularMult",18,"Beast","attack")]
    },
    {
        ID = "grave_walker",
        Group = "grave_walker",
        Rank = 1,
        PassiveText = "+3 Melee Defence when attacked by hostile undead.",
        ActiveText = "An additional +6 Melee Defence and +6 Ranged Defence when attacked by hostile undead.",
        Passive = [effect("MeleeDefense",3,"Undead","defense")],
        Active = [effect("MeleeDefense",6,"Undead","defense"),effect("RangedDefense",6,"Undead","defense")]
    },
    {
        ID = "mark_of_flight",
        Group = "mark_of_flight",
        Rank = 1,
        PassiveText = "+5 Initiative.",
        ActiveText = "+20 Initiative and movement costs 1 less Fatigue before cost multipliers.",
        Passive = [effect("Initiative",5)],
        Active = [effect("Initiative",20),effect("MovementFatigueCostAdditional",-1)]
    },
    {
        ID = "leviathans_bane",
        Group = "leviathans_bane",
        Rank = 1,
        PassiveText = "Receive 7% less Hitpoint and armour damage from hostile beasts.",
        ActiveText = "Receive an additional 13% less Hitpoint and armour damage from hostile beasts (20% total).",
        Passive = [effect("DamageReceivedRegularMult",-7,"Beast","damage"),effect("DamageReceivedArmorMult",-7,"Beast","damage")],
        Active = [effect("DamageReceivedRegularMult",-13,"Beast","damage"),effect("DamageReceivedArmorMult",-13,"Beast","damage")]
    },
    {
        ID = "the_unbroken_line",
        Group = "the_unbroken_line",
        Rank = 1,
        PassiveText = "+5 Resolve with at least two adjacent allied brothers.",
        ActiveText = "+7 Melee Defence and +7 Ranged Defence with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",5,"formation")],
        Active = [effect("MeleeDefense",7,"formation"),effect("RangedDefense",7,"formation")]
    },
    {
        ID = "lorebreaker",
        Group = "lorebreaker",
        Rank = 1,
        PassiveText = "+8 percentage points to the chance of rerolling a failed morale check.",
        ActiveText = "An additional +17 percentage points to failed morale rerolls (+25 total), and receive 40% less miasma damage.",
        Passive = [effect("RerollMoraleChance",8,"morale")],
        Active = [effect("RerollMoraleChance",17,"morale"),effect("DamageReceivedMiasmaMult",-40,"miasma")]
    },
    {
        ID = "company_hand", Group = "days", Rank = 1,
        PassiveText = "+1 Resolve.",
        ActiveText = "+3 Resolve with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",1)], Active = [effect("Bravery",3,"formation")]
    },
    {
        ID = "company_pillar", Group = "days", Rank = 3,
        PassiveText = "+3 Resolve.",
        ActiveText = "+6 Resolve and recover 2 additional Fatigue per turn with at least two adjacent allied brothers.",
        Passive = [effect("Bravery",3)], Active = [effect("Bravery",6,"formation"),effect("FatigueRecoveryRate",2,"formation")]
    },
    {
        ID = "seasoned", Group = "battles", Rank = 2,
        PassiveText = "+3 Maximum Fatigue.", ActiveText = "+5 Melee Defence.",
        Passive = [effect("Stamina",3)], Active = [effect("MeleeDefense",5)]
    },
    {
        ID = "first_bout", Group = "arena", Rank = 1,
        PassiveText = "+1 Melee Defence with no adjacent allied brother.",
        ActiveText = "+2 Melee Skill with no adjacent allied brother.",
        Passive = [effect("MeleeDefense",1,"solo")], Active = [effect("MeleeSkill",2,"solo")]
    },
    {
        ID = "arena_contender", Group = "arena", Rank = 3,
        PassiveText = "+2 Melee Defence and +1 Initiative with no adjacent allied brother.",
        ActiveText = "An additional +2 Melee Defence and +5 Initiative with no adjacent allied brother.",
        Passive = [effect("MeleeDefense",2,"solo"),effect("Initiative",1,"solo")],
        Active = [effect("MeleeDefense",2,"solo"),effect("Initiative",5,"solo")]
    },
    {
        ID = "war_worn", Group = "scars", Rank = 2,
        PassiveText = "+3 Maximum Fatigue.", ActiveText = "+6 Maximum Fatigue and +2 Resolve.",
        Passive = [effect("Stamina",3)], Active = [effect("Stamina",6),effect("Bravery",2)]
    },
    {
        ID = "winters_bane",
        Group = "winters_bane",
        Rank = 1,
        PassiveText = "+4 Maximum Fatigue, and +8 Initiative while current Fatigue is at least half Maximum Fatigue.",
        ActiveText = "Recover 4 additional Fatigue per turn.",
        Passive = [effect("Stamina",4),effect("Initiative",8,"high_fatigue")],
        Active = [effect("FatigueRecoveryRate",4)]
    }
]) {
    local medal=::DynamicCharacterDossier.Milestones.definition(definition.ID);
    if(medal==null) throw "Missing distinction medal";
    definition.Name <- medal.name;
    D.Catalogue.push(definition);
}
