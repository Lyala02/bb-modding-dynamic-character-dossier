// Pure projection and single-effect presentation. No game process or saved data.
local root=vargv[0],checks=0,tooltips={};
function check(value,label){if(!value)throw "FAIL "+label;checks++;}
::DynamicCharacterDossier <- {Loading=false,Characters={unwrap=function(value){return value;}},
    MH={hook=function(path,callback){callback({convertEntityToUIData=null});}},
    Mod={Tooltips={setTooltips=function(value){tooltips=value;}}}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
::World <- {Flags={},State={}};
foreach(file in ["core/store","core/milestones","core/distinctions","core/camp_mentor","core/apocryphal","core/presentation","core/epithets","integration/ui"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,data=D.Store.newData(1,1,1,0,0,false);
foreach(def in D.Milestones.Catalogue)D.Milestones.award(data,def.id,1,"fixture",null,false);
local view={UID=1,MilestoneList=D.Milestones.list(data),Distinctions={EffectsEnabled=true,Locked=false,PendingAfterBattle=false,Medals=[]},PersonalDetails={Epithets={Choices=D.Epithets.choices(data,"Hermann")}},History=[]};
D.UI.tooltipView=function(request){return view;};
local rows=tooltips.Milestone({milestoneId="arena_legend"}),prior=0,stats=0;
foreach(row in rows) {
    if("text" in row)check(row.text.find("Total passive")==null,"no aggregate bonus metadata");
    if(row.id>=20) {prior++;check(row.text.find("+")==null,"earlier rank names never display superseded stats");}
    if("icon" in row && row.icon=="ui/icons/special.png")stats++;
}
check(prior==4 && stats==2,"highest Arena tooltip shows own two bonus rows and four earlier names");
check(rows.len()<=13,"bounded Arena tooltip includes one authored flavour line");
check(D.UI.statText("+4 Melee Skill and +4 Ranged Skill.").find("+4&#160;[img]")!=null,"quantity stays beside its stat symbol");
local namedStats=D.UI.statText("+4 Melee Skill and +4 Ranged Skill.");
check(namedStats.find("Melee Skill")!=null && namedStats.find("Ranged Skill")!=null,"icons do not replace useful stat names");
foreach(enemy in ["", "champion", "A champion", "an enemy champion", "the champion"])
    check(D.Presentation.describe({Type="champion_kill",Data={enemy=enemy}})=="Slew an enemy champion.","generic champion names do not repeat the noun");
check(D.Presentation.describe({Type="champion_kill",Data={enemy="Hakon the Red"}})=="Slew the champion Hakon the Red.","named champion identity remains visible");
check(D.Presentation.episodeText({champion="A champion",personalKills=8}).find("slew an enemy champion")!=null,"composed battle uses the same generic champion fallback");
local repeated=[{Type="champion_kill",Data={enemy="A champion"}},{Type="champion_kill",Data={enemy="A champion"}},{Type="champion_kill",Data={enemy="Hakon the Red"}}];
foreach(entry in repeated)D.Presentation.describe(entry);
check(repeated.len()==3 && repeated[0].Data.enemy=="A champion" && repeated[2].Data.enemy=="Hakon the Red","wording preserves separate kills and their original names");
local source=data.Milestones.len();tooltips.Milestone({milestoneId="company_relic"});check(data.Milestones.len()==source,"hover never changes achievements");
check(!D.Epithets.eligible(data,"first_bout") && D.Epithets.eligible(data,"arena_legend"),"highest-only title admission");
local memory={Type="narrative_event",Data={title="A kept promise",text="A long original account remains intact."},Text="A long original account remains intact."};
check(D.Presentation.brief(memory)==memory.Text && memory.Text=="A long original account remains intact.","brief display preserves exact original memory");
check(D.Presentation.brief({Type="first_battle",Data={imported=true}})=="Faced battle beside the company.","imported first observation is never claimed as first-ever battle");
check(D.Presentation.brief({Type="struck_down_survived",Data={}})=="Was struck down, but lived to return to the company.","survival is a life event, not an analytical label");
check(D.Presentation.brief({Type="unrecorded_permanent_injury",Data={name="Missing Eye"}}).find("Injury date unknown")!=null,"old wounds keep unknown-date provenance");
local longText="";for(local i=0;i<40;i++)longText+="A long account. ";
check(D.Presentation.brief({Type="narrative_event",Data={title="An old debt",text=longText}})=="An old debt","long authored account has an intact title, not a cut-off sentence");
check(D.Presentation.brief({Type="narrative_event",Data={text=longText}})=="A shared memory.","untitled long accounts also stay available on hover without filling the page");
local paragraph="He sent word to the labourer about the failed brace.";
local account=paragraph+"\n\n"+longText;
check(D.Presentation.brief({Type="narrative_outcome",Data={text=account}})==paragraph,
    "an untitled long memory displays its complete factual opening instead of a generic label");
check(account==paragraph+"\n\n"+longText,"reading an opening does not change the original account");
check(D.Presentation.brief({Type="vanilla_event",Data={title="The old road",text="An unfinished opening\n\n"+longText}})=="The old road",
    "an incomplete paragraph cannot become a cut-off Chronicle sentence");
::Const <- {SkillType={Trait=1,Special=2},SkillOrder={VeryLast=100}};
::inherit <- function(path,value){foreach(key in ["ID","Name","Description","Icon","Type","Order","IsActive","IsStacking","IsHidden","IsSerialized"])value.m[key] <- null;return value;};
dofile(root+"/mod/scripts/skills/effects/dcd_distinction_effect.nut");
local effect=clone ::dcd_distinction_effect;effect.m=clone ::dcd_distinction_effect.m;effect.setdelegate(getroottable());effect.create();
foreach(def in D.Distinctions.Catalogue) {
    local snapshot={Enabled=true,ActiveID=def.ID,MedalIDs=[def.ID]};effect.configure(snapshot);
    check(!effect.m.IsHidden && (effect.m.Type & ::Const.SkillType.Trait)!=0,"selected milestone is one native Trait "+def.ID);
    check(effect.m.Icon==D.Milestones.definition(def.ID).icon && effect.m.Name==def.Name,"selected art and name match "+def.ID);
    local tip=effect.getTooltip();check(tip.len()==2 && tip[1].text==D.UI.statText(D.UI.benefitText(def.ID,true)),"trait shows active effect only "+def.ID);
}
effect.configure({Enabled=true,ActiveID=null,MedalIDs=[]});check(effect.m.IsHidden && effect.getTooltip().len()==0,"clearing selection removes visible trait");
effect.configure({Enabled=false,ActiveID="arena_legend",MedalIDs=["arena_legend"]});check(effect.m.IsHidden && effect.getTooltip().len()==0,"disabled effects are not shown as an active trait");
if(vargv.len()>1 && vargv[1]=="export") {
    local exported={Milestones={},Traits={},Chronicle=[]};
    local memories=[
        {Day=1,Type="recruited",Data={},Text="Hired at Kirkwall."},
        {Day=3,Type="first_battle",Data={imported=false}},
        {Day=3,Type="first_kill",Data={enemy="a brigand raider"}},
        {Day=80,Type="permanent_injury",Data={injury="injury.missing_eye",name="Missing Eye"}},
        {Day=95,Type="milestone",Data={milestone="killer"}},
        {Day=245,Type="narrative_event",Data={title="A kept promise",text="He brought the old message home. The widow kept the letter and sent him back to the road with bread."}},
        {Day=267,Type="struck_down_survived",Data={}},
        {Day=268,Type="notable_kill",Data={enemy="an Orc Warlord"}}
    ];
    foreach(entry in memories) {
        if(!("Text" in entry))entry.Text <- D.Presentation.describe(entry);
        entry.BriefText <- D.Presentation.brief(entry);entry.Category <- D.Presentation.category(entry);
        exported.Chronicle.push(entry);
    }
    foreach(def in D.Milestones.Catalogue)exported.Milestones[def.id] <- tooltips.Milestone({milestoneId=def.id});
    foreach(def in D.Distinctions.Catalogue) {
        effect.configure({Enabled=true,ActiveID=def.ID,MedalIDs=[def.ID]});exported.Traits[def.ID] <- effect.getTooltip();
    }
    local encode=null;
    encode=function(value) {
        if(value==null)return "null";
        if(typeof value=="string") {
            local out="\"";for(local i=0;i<value.len();i++) {
                local c=value.slice(i,i+1);out+=c=="\\" ? "\\\\":c=="\"" ? "\\\"":c=="\n" ? "\\n":c=="\r" ? "\\r":c;
            }
            return out+"\"";
        }
        if(typeof value=="array") {local out="[";foreach(i,item in value)out+=(i>0?",":"")+encode(item);return out+"]";}
        if(typeof value=="table") {local out="{",n=0;foreach(key,item in value)out+=(n++>0?",":"")+encode(key)+":"+encode(item);return out+"}";}
        return value.tostring();
    };
    print(encode(exported)+"\n");
} else print("PASS "+checks+" minimal UI projection and trait checks\n");
