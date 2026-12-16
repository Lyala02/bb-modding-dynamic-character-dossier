// Built-in milestone authoring. Empty tables keep the shipped rules. See docs/MILESTONES.md.
local additions={
    // steady_hand={Name="Steady Hand",Description="Served in two battles",Flavor="He held his ground.",
    //     Icon="ui/icons/special.png",Metric="battles",Threshold=2,Bonus={Passive={Bravery=1},Active={MeleeSkill=2}}}
};
local overrides={
    // veteran={Threshold=30,Description="Survived 30 battles"},
    // old_guard={Passive=[{Stat="Bravery",Value=3,Condition="always",Phase="general"}],PassiveText="+3 Resolve."}
};
::DynamicCharacterDossier.Milestones.addBuiltins(additions);
::DynamicCharacterDossier.Milestones.configureBuiltins(overrides);
