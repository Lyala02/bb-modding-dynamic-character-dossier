// DCD owns this reward even when its narrative provider is absent.
local D=::DynamicCharacterDossier,M=D.Milestones;
M.Tiers.beyond_the_last_tale <- "Apocryphal";
M.Catalogue.push({id="beyond_the_last_tale",name="Beyond the Last Tale",description="Rejected the ending written by the nameless chronicler.",
    flavor="He faced the ending written for him and refused it.",family="honor",category="story",rarity="apocryphal",tags=["story"],
    icon="ui/milestones/dcd_070/beyond_the_last_tale_56.png",metric=null,threshold=0,hidden=true,className="Apocryphal Distinction",tier="Apocryphal"});
D.Distinctions.Catalogue.push({ID="beyond_the_last_tale",Name="Beyond the Last Tale",Group="beyond_the_last_tale",Rank=1,
    PassiveText="+5 Melee Skill, +5 Ranged Skill and +10 Resolve.",
    ActiveText="The Unwritten Blow: once per battle, arm a single-target weapon strike to hit with certainty and bypass armour. Normal attack costs +15 Fatigue.",
    Passive=[{Stat="MeleeSkill",Value=5,Condition="always",Phase="general"},{Stat="RangedSkill",Value=5,Condition="always",Phase="general"},
        {Stat="Bravery",Value=10,Condition="always",Phase="general"}],Active=[]});
D.LastTale <- {
    Required=["leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"],
    Provider="mod_narrative_expansion_stage1",Prefix="DCD.LastTale.",
    eligible=function(data){foreach(id in this.Required)if(!(id in data.Milestones))return false;return true;},
    read=function(flags) {
        if(!flags.has(this.Prefix+"Claim"))return {Status="available",UID=null,Instance=null,Day=null,Awarded=false};
        local raw=flags.get(this.Prefix+"Claim"),E=::DynamicCharacterDossier.Extensions;
        E.text(raw,160,"Last Tale claim");local parts=::split(raw,"|");
        if(parts.len()!=6 || parts[0]!="1" || ["0","1"].find(parts[5])==null)throw "Invalid Last Tale claim framing";
        foreach(index in [1,3]) {if(parts[index].len()==0 || parts[index].len()>10)throw "Invalid Last Tale number";
            foreach(ch in parts[index])if(ch<48 || ch>57)throw "Invalid Last Tale number";}
        local row={UID=parts[1].tointeger(),Instance=parts[2],Day=parts[3].tointeger(),Status=parts[4],Awarded=parts[5]=="1"};
        if(row.UID.tostring()!=parts[1] || row.Day.tostring()!=parts[3])throw "Noncanonical Last Tale number";
        E.integer(row.UID,1,2147483647,"Last Tale recipient");
        E.id(this.Provider,row.Instance);E.integer(row.Day,1,2147483647,"Last Tale claim day");
        if(["claimed","success","failure","abandoned","lost"].find(row.Status)==null || typeof row.Awarded!="bool"
            || (row.Awarded && row.Status!="success"))throw "Invalid Last Tale claim";
        return row;
    },
    write=function(flags,row){flags.set(this.Prefix+"Claim","1|"+row.UID+"|"+row.Instance+"|"+row.Day+"|"+row.Status+"|"+(row.Awarded ? "1" : "0"));},
    claim=function(owner,data,flags,instance,day) {
        if(owner!=this.Provider)throw "Unsupported Last Tale provider";
        ::DynamicCharacterDossier.Extensions.id(owner,instance);
        if(this.read(flags).Status!="available" || !this.eligible(data))return false;
        ::DynamicCharacterDossier.Extensions.integer(day,1,2147483647,"Last Tale claim day");
        // One bounded native scalar publishes the whole campaign claim.
        this.write(flags,{UID=data.UID,Instance=instance,Day=day,Status="claimed",Awarded=false});return true;
    },
    finish=function(owner,data,flags,instance,result,proof,day) {
        if(owner!=this.Provider)throw "Unsupported Last Tale provider";
        if(["success","failure","abandoned"].find(result)==null)throw "Invalid Last Tale finale";
        local row=this.read(flags),D=::DynamicCharacterDossier;
        if(row.Status!="claimed" || row.UID!=data.UID || row.Instance!=instance)return false;
        local accepted=false;foreach(outcome in D.Narrative.validateSaved(data).Outcomes)
            if(outcome.Owner==owner && outcome.Outcome.Instance==instance && D.Narrative.key(outcome.Outcome)==proof)accepted=true;
        if(!accepted)throw "Last Tale finale requires accepted recipient provenance";
        if(result=="success") {
            if(!this.eligible(data))return false;
            if(!D.Milestones.award(data,"beyond_the_last_tale",day,owner,{instance=instance}))return false;
            D.DistinctionRuntime.Pending=true;row.Awarded=true;
        }
        row.Status=result;this.write(flags,row);return true;
    }
};
