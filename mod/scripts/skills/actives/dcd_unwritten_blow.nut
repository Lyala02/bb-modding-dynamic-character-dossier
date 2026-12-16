this.dcd_unwritten_blow <- this.inherit("scripts/skills/skill", {
    m={Armed=false,Spent=false},
    function create(){this.m.ID="actives.dcd_unwritten_blow";this.m.Name="The Unwritten Blow";
        this.m.Description="Arm the next direct single-target weapon strike this turn. It hits with certainty and bypasses armour, retaining normal damage and target protections. The attack costs 15 additional Fatigue. Once per battle.";
        this.m.Icon="ui/skills/dcd_unwritten_blow.png";this.m.IconDisabled="ui/skills/dcd_unwritten_blow_disabled.png";this.m.Overlay="";
        this.m.Type=this.Const.SkillType.Active;this.m.Order=this.Const.SkillOrder.NonTargeted;
        this.m.IsActive=true;this.m.IsTargeted=false;this.m.ActionPointCost=0;this.m.FatigueCost=0;this.m.IsSerialized=false;},
    function selected(){local effect=this.getContainer().getSkillByID("effects.dcd_distinction");
        return effect!=null && effect.m.Snapshot!=null && effect.m.Snapshot.Enabled && effect.m.Snapshot.ActiveID=="beyond_the_last_tale";},
    function isHidden(){return !this.selected();},
    function isUsable(){return this.selected() && !this.m.Spent && !this.m.Armed && this.skill.isUsable();},
    function getTooltip(){return this.getDefaultUtilityTooltip();},
    function onUse(user,tile){this.m.Armed=true;user.setDirty(true);return true;},
    function onTurnEnd(){this.m.Armed=false;},
    function onTurnStart(){this.m.Armed=false;},
    function onCombatStarted(){this.m.Armed=false;this.m.Spent=false;},
    function onCombatFinished(){this.m.Armed=false;this.m.Spent=false;}
});
