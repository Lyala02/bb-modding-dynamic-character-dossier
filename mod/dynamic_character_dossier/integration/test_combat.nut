// Included by Test controls only. Boost derived properties, never saved base stats.
local D=::DynamicCharacterDossier;
D.TestCombat <- {
    Enabled=false,
    Requested=false,
    Pending=false,
    request=function(value) {
        this.Requested=value;
        this.Pending=this.Requested!=this.Enabled;
    },
    apply=function(p) {
        foreach(field in ["MeleeSkill","RangedSkill","MeleeDefense","RangedDefense","Bravery"])
            p[field]=::Math.max(p[field],300);
        p.Stamina=::Math.max(p.Stamina,500);
        p.DamageTotalMult=::Math.max(p.DamageTotalMult,20.0);
        p.DamageReceivedTotalMult=0.0;
    },
    refresh=function() {
        local D=::DynamicCharacterDossier;
        if(!this.Pending || D.Loading || ::MSU.Serialization.IsLoading) return false;
        if("State" in ::Tactical && ::Tactical.State!=null) return false;
        if(::World.State==null || ::World.Events.m.ActiveEvent!=null) return false;
        this.Enabled=this.Requested;
        this.Pending=false;
        foreach(bro in ::World.getPlayerRoster().getAll()) bro.getSkills().update();
        ::logInfo("[DCD] TEST_COMBAT enabled="+this.Enabled+" derived_properties_only=true");
        return true;
    }
};
D.MH.hook("scripts/entity/tactical/player",function(q) {
    q.setCurrentProperties = @(__original) function(properties) {
        local D=::DynamicCharacterDossier;
        if(D.TestCombat.Enabled && !D.Loading && !::MSU.Serialization.IsLoading && D.Characters.active(this))
            D.TestCombat.apply(properties);
        return __original(properties);
    };
});
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function() {
        local result=__original();
        ::DynamicCharacterDossier.TestCombat.refresh();
        return result;
    };
});
