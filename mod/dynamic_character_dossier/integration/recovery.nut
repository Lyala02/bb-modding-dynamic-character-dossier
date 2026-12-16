// Observe one native medicine; never own or replace its physical effects.
local D=::DynamicCharacterDossier;
D.Recovery <- {
    function body(bro){local out={Old=bro.getSkills().hasSkill("trait.old"),Injuries={}};
        foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.PermanentInjury))out.Injuries[skill.getID()] <- skill.getNameOnly();return out;},
    function describe(before,after){local names=[];
        foreach(id,name in before.Injuries)if(!(id in after.Injuries))names.push(name);
        names.sort();local old=before.Old && !after.Old;if(names.len()==0 && !old)return null;
        local text="Drank from the strange Water Skin. ";
        if(names.len()>0){text+="His lasting wounds healed";if(names.len()==1 && names[0].len()<80)text+=": "+names[0];text+=".";}
        if(old)text+=(names.len()>0 ? " ":"")+"Old age loosened its grip.";
        return text;
    }
};
D.MH.hook("scripts/items/special/fountain_of_youth_item",function(q){
    q.onUse=@(__original) function(bro,item=null){local D=::DynamicCharacterDossier,before=null,data=null,epoch=D.CampaignEpoch,flags=null;
        if(!D.Loading && D.Characters.active(bro)){data=D.Characters.get(bro);flags=::World.Flags;before=D.Recovery.body(bro);}
        local result=__original(bro,item);
        if(result && before!=null && !D.Loading && D.CampaignEpoch==epoch && ::World.Flags==flags && D.Characters.active(bro) && bro.m.DCDData==data){
            local text=D.Recovery.describe(before,D.Recovery.body(bro));
            if(text!=null)D.Store.record(data,"bodily_recovery",{text=text,category="injuries"},D.Characters.day(),{importance="anchor"});
        }
        return result;
    };
});
