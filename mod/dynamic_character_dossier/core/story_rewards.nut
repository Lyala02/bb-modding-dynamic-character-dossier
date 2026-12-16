// Registered one-tier rewards. Event selection and unusual mechanics stay with
// the provider; this module owns validation, proof and the small effect vocabulary.
::DynamicCharacterDossier.StoryRewards <- {
    Definitions={}, Maximum=16,
    Stats=["Hitpoints","Bravery","Stamina","Initiative","MeleeSkill","RangedSkill","MeleeDefense","RangedDefense","FatigueRecoveryRate"],
    Multipliers=["DamageTotalMult","ThresholdToInflictInjuryMult"],
    Conditions=["always","formation","one_hand_empty_offhand"],
    function newData(){return {Version=1,Rewards={}};},
    function validateDefinition(owner,id,def){
        local E=::DynamicCharacterDossier.Extensions;E.id(owner,id);
        local keys=["Name","Description","Icon","IconDisabled","Mode","SkillID","Script","Effects"];
        if(typeof def=="table" && "PerkTier" in def)keys.push("PerkTier");
        E.plain(def,keys,"invalid story reward definition");
        E.text(def.Name,80,"reward name");E.text(def.Description,240,"reward description");E.icon(def.Icon);E.icon(def.IconDisabled);
        if(["perk","passive","skill"].find(def.Mode)==null)E.fail("unknown story reward mode");
        E.text(def.SkillID,64,"reward skill ID",def.Mode=="passive");E.text(def.Script,160,"reward script",def.Mode=="passive");
        if(def.Mode!="passive" && (def.Script.find("scripts/skills/")!=0 || def.Script.find("..")!=null || def.Script.find("\\")!=null || def.Script.find(":")!=null))E.fail("invalid reward skill script");
        if(def.Mode=="perk" && def.SkillID.find("perk.")!=0)E.fail("learnable reward must be a perk");
        if("PerkTier" in def){if(def.Mode!="perk")E.fail("only a learnable perk has a tier");E.integer(def.PerkTier,0,6,"story perk tier");}
        if(typeof def.Effects!="array" || def.Effects.len()>4)E.fail("too many reward effects");
        foreach(effect in def.Effects){
            E.plain(effect,["Stat","Value","Condition","Multiply"],"invalid reward effect");
            if(typeof effect.Multiply!="bool" || this.Conditions.find(effect.Condition)==null)E.fail("invalid reward effect condition");
            if(effect.Multiply){
                if(this.Multipliers.find(effect.Stat)==null || (typeof effect.Value!="float" && typeof effect.Value!="integer") || !(effect.Value>=0.5 && effect.Value<=1.5))E.fail("invalid reward multiplier");
            }else{if(this.Stats.find(effect.Stat)==null)E.fail("unknown reward stat");E.integer(effect.Value,-25,25,"reward stat value");}
        }
        return def;
    },
    function register(owner,id,def){
        local D=::DynamicCharacterDossier,E=D.Extensions;E.startup();this.validateDefinition(owner,id,def);E.duplicate(owner,id);
        if(id in this.Definitions)E.fail("reward already registered");
        local count=0;foreach(key,row in this.Definitions){if(row.Owner==owner)count++;if(def.Mode!="passive" && row.Definition.SkillID==def.SkillID)E.fail("reward skill ID collision");}
        if(count>=this.Maximum)E.fail("story reward registry full");
        E.provider(owner,true);this.Definitions[id] <- {Owner=owner,Definition=D.Store.copy(def)};return id;
    },
    function validate(data){
        local D=::DynamicCharacterDossier,E=D.Extensions;
        if(!("StoryRewards" in data))E.fail("missing story reward envelope; start a new campaign");
        local s=data.StoryRewards;E.plain(s,["Version","Rewards"],"invalid story reward envelope");
        if(typeof s.Version!="integer" || s.Version!=1 || typeof s.Rewards!="table" || s.Rewards.getdelegate()!=null || s.Rewards.len()>this.Maximum)E.fail("invalid story reward capacity");
        foreach(id,row in s.Rewards){
            E.plain(row,["Owner","Day","Proof","Definition","Enabled","LearnedDay","Attached"],"invalid saved story reward");
            E.owner(row.Owner);E.day(row.Day);E.day(row.LearnedDay);this.validateDefinition(row.Owner,id,row.Definition);
            E.text(row.Proof,194,"reward proof");if(typeof row.Enabled!="bool" || typeof row.Attached!="bool")E.fail("invalid reward enabled/attachment state");
            if(row.LearnedDay!=null && (row.Definition.Mode!="perk" || row.LearnedDay<row.Day))E.fail("invalid learned reward day");
            if(row.Attached && row.Definition.Mode!="skill")E.fail("only a registered skill reward owns an attachment");
            local found=false;foreach(outcome in D.Narrative.validateSaved(data).Outcomes)
                if(outcome.Owner==row.Owner && D.Narrative.key(outcome.Outcome)==row.Proof && outcome.Day<=row.Day)found=true;
            if(!found)E.fail("reward lacks accepted owner narrative proof");
        }
        return s;
    },
    function grant(owner,data,id,proof,day){
        local D=::DynamicCharacterDossier,E=D.Extensions;E.requireRuntime(owner);E.id(owner,id);E.day(day);E.text(proof,194,"reward proof");
        if(!(id in this.Definitions) || this.Definitions[id].Owner!=owner)E.fail("story reward not registered");
        local s=this.validate(data);if(id in s.Rewards)return false;
        local accepted=false;foreach(row in D.Narrative.validateSaved(data).Outcomes)if(row.Owner==owner && D.Narrative.key(row.Outcome)==proof && row.Day<=day)accepted=true;
        if(!accepted)E.fail("reward requires an accepted owner outcome");
        if(s.Rewards.len()>=this.Maximum)E.fail("story reward storage full");
        s.Rewards[id] <- {Owner=owner,Day=day,Proof=proof,Definition=D.Store.copy(this.Definitions[id].Definition),Enabled=true,LearnedDay=null,Attached=false};return true;
    },
    function enabled(data,id){
        return id in this.Definitions && "StoryRewards" in data && id in data.StoryRewards.Rewards
            && data.StoryRewards.Rewards[id].Owner==this.Definitions[id].Owner && data.StoryRewards.Rewards[id].Enabled;
    },
    function applyEffects(def,properties,conditions){
        foreach(effect in def.Effects)if(effect.Condition=="always" || (effect.Condition in conditions && conditions[effect.Condition])){
            if(effect.Multiply)properties[effect.Stat]*=effect.Value;else properties[effect.Stat]+=effect.Value;
        }
    },
    function forSkill(id){foreach(key,row in this.Definitions)if(row.Definition.Mode!="passive" && row.Definition.SkillID==id)return key;return null;}
};
