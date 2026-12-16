// Optional example mod. Package this preload and the example's separate gfx/ directory together.
local owner="mod_dcd_example_career",hooks=::Hooks.register(owner,"0.1.0","Dossier Example Career");
hooks.require("mod_dynamic_character_dossier >= 0.16.1");
hooks.queue(">mod_dynamic_character_dossier",function(){
    local api=::Dossier.getExtension(owner,1),metric=owner+":road_marks",badge=owner+":road_tested",maximum=100;
    foreach(capability in ["milestone_bonuses_v1","record_metric_stats_v1","ready_campaign_v1"])
        if(!api.hasCapability(capability))throw "Dossier Example Career needs "+capability;
    api.registerMetric(metric,{Name="Road marks",Description="Credited kills carried into this example record after battle.",Maximum=maximum});
    api.registerRecordStat(metric);
    api.registerMilestone(badge,{Name="Road-Tested",Description="Claimed a credited kill before a settled battle result.",
        Flavor="His first mark is on the roll.",Icon="ui/mods/dcd_example_career/road_tested.png",Metric=metric,Threshold=1,Family=null,Rank=0});
    if(api.hasCapability("milestone_symbol_icons_v1"))api.registerMilestoneSymbol(badge,{Tier="Notable",Inset=1});
    api.registerMilestoneBonus(badge,{Passive={Bravery=1},Active={MeleeSkill=2}});
    api.subscribe("battleSettled",function(packet){
        if(packet.Version!=1 || !api.isReady())return;
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            local handle=api.capture(bro);if(handle==null)continue;
            // Read native evidence. The custom total is saved by DCD, so a
            // repeated notification or cold reload cannot turn one kill into two marks.
            local observed=::Math.min(maximum,::Dossier.getCounter(bro,"kills"));
            local previous=api.getCounter(handle,metric);
            if(previous!=null && observed>previous)api.increment(handle,metric,observed-previous);
        }
    });
});
