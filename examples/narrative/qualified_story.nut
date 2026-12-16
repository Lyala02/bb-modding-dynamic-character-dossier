// Load during consumer startup. Invoke completed only from your checked native
// completion callback; this example never fabricates progress on campaignReady.
local owner="story_example",facade=::Dossier.getExtension(owner,1);
foreach(capability in ["narrative_outcomes_v1","qualified_story_distinctions_v1"])
    if(!facade.hasCapability(capability))throw "Story example requires DCD 0.7 narrative facilities";
facade.registerStoryDistinction(owner+":witness",{Name="The Witness",Description="Witnessed a completed authored story.",Flavor="A factual account.",
    Icon="ui/icons/special.png",Tier="Notable",Hidden=true,Title="",Benefit="Descriptive recognition; no DCD gameplay reward."});
::StoryExample <- {
    completed=function(actor) {
        local handle=facade.capture(actor);if(handle==null || !facade.isReady())return false;
        local outcome={Event=owner+":finale",Choice=owner+":completed",Instance=owner+":one_story",Title="The Witness",
            Text="He witnessed the story's actual conclusion.",Participants=[{UID=handle.UID,Role="witness",Name=actor.getNameOnly()}],Item=""};
        if(!facade.recordOutcome(handle,outcome))return false;
        return facade.awardStoryDistinction(handle,owner+":witness",outcome.Instance+"|"+outcome.Event+"|"+outcome.Choice);
    }
};
