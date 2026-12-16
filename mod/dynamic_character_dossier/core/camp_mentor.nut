// Three distinct completed students; never a repeat-lesson counter.
local D=::DynamicCharacterDossier;
D.Milestones.Catalogue.push({id="camp_mentor",name="Camp Mentor",description="Taught three different brothers a lasting lesson",
    flavor="Around his fire, hard-won knowledge becomes the company's inheritance.",family="honor",category="story",rarity="rare",
    tags=["teaching","company","experience","mentor"],icon="ui/milestones/dcd_060/camp_mentor.png",metric=null,threshold=3,
    className="Renowned Distinction",progression="teaching",rank=2});
D.Milestones.decorate(D.Milestones.Catalogue.top());
D.Distinctions.Catalogue.push({ID="camp_mentor",Name="Camp Mentor",Group="teaching",Rank=2,
    PassiveText="+4 Resolve with at least two adjacent allied brothers.",
    ActiveText="An additional +8 Resolve, +2 Melee Defence and +2 Ranged Defence with at least two adjacent allied brothers.",
    Passive=[{Stat="Bravery",Value=4,Condition="formation",Phase="general"}],
    Active=[{Stat="Bravery",Value=8,Condition="formation",Phase="general"},
        {Stat="MeleeDefense",Value=2,Condition="formation",Phase="general"},
        {Stat="RangedDefense",Value=2,Condition="formation",Phase="general"}]});
