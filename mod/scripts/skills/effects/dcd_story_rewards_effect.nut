this.dcd_story_rewards_effect <- this.inherit("scripts/skills/skill",{
    m={},
    function create(){this.m.ID="effects.dcd_story_rewards";this.m.Type=::Const.SkillType.Special;this.m.IsHidden=true;this.m.IsRemovedAfterBattle=false;},
    function onUpdate(properties){local actor=this.getContainer().getActor(),D=::DynamicCharacterDossier,data=D.StoryRewards.actorData(actor);
        if(data==null)return;foreach(id,row in data.StoryRewards.Rewards)if(id in D.StoryRewards.Definitions && D.StoryRewards.Definitions[id].Definition.Mode=="passive")::Dossier.applyStoryReward(actor,id,properties);
    }
});
