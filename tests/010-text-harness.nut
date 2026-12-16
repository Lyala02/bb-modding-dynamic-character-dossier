// Factual prose for actual earned milestones and observed career boundaries.
// Uses the production catalogue/presentation without changing saved facts.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::DynamicCharacterDossier <- {};
foreach(file in ["store","milestones","distinctions","camp_mentor","apocryphal","presentation"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones,P=D.Presentation;
function career(uid){
    local row=::DynamicCharacterDossier.Store.newData(uid,1,1,0,0,false);
    row.Name <- "Alrik";row.DaysWithCompany <- 20;row.CurrentPermanentInjuries <- [];
    return row;
}
local ordinary=career(1),ordinarySummary=P.summary(ordinary);
check(ordinarySummary.find("Kraken")==null && ordinarySummary.find("chronicler")==null,
    "ordinary career has no exceptional deed or authored ending");
local earned=career(2);
M.award(earned,"beyond_the_last_tale",15,"fixture",{},false);
earned.Death <- {Day=21,Kind="battle"};
local fallen=P.summary(earned);
check(fallen.find("fell on Day 21")!=null && fallen.find("rejected the ending written by the nameless chronicler")!=null,
    "Fallen summary retains actual death and the earned chronicler deed");
check(fallen.find("He did not")==null && M.definition("beyond_the_last_tale").flavor.find("He did not")==null,
    "earned Apocryphal prose never claims posthumous survival");
local unknown=career(3);unknown.Death <- {Day=21,Kind="missing"};
check(P.summary(unknown).find("went missing on Day 21")!=null && P.summary(unknown).find("chronicler")==null,
    "missing brother remains missing without an unearned story deed");
local departed=career(4);departed.Departure <- {Day=21,Kind="dismissed"};
check(P.summary(departed).find("was dismissed on Day 21")!=null && P.summary(departed).find("fell on")==null,
    "dismissal summary remains distinct from death");
foreach(kind in ["existing_permanent_injury","unrecorded_permanent_injury"]){
    S.record(departed,kind,{name="Missing Eye",injury="injury.missing_eye"},20);
    local entry=departed.History.top(),text=P.describe(entry);
    check(text.find("Missing Eye")!=null && text.find("Injury date unknown")!=null && entry.Day==20,
        "old injury is explicitly undated while its observation date is preserved: "+kind);
}
check(departed.CurrentPermanentInjuries.len()==0 && departed.History.len()==2,
    "old-wound prose does not manufacture a current injury or erase history after recovery");
check(P.describe({Type="first_observed_kill",Data={enemy="Bandit Raider"}}).find("recorded in this chronicle")!=null,
    "first observed kill is distinguished from a lifetime first kill");
check(P.describe({Type="first_kill",Data={enemy="Bandit Raider"}}).find("Claimed his first kill")!=null,
    "genuine lifetime first kill retains its stronger claim");
local arena=P.describe({Type="milestone",Data={milestone="first_bout"}});
check(arena.find("first arena fight")!=null && arena.find("1th")==null,
    "first arena milestone uses an ordinary first-victory sentence");
local tale=P.describe({Type="milestone",Data={milestone="beyond_the_last_tale"}});
check(tale.find("..") == null,"authored milestone punctuation is not doubled");
check(M.definition("blooded").flavor.find("did not break")==null,
    "survival medal flavor does not claim unobserved morale behavior");
local archived=career(5);M.award(archived,"company_relic",19,"fixture",{},false);
archived.Departure <- {Day=21,Kind="dismissed"};
check(P.signature(archived).find("He served the company")!=null,
    "service signature is factual in a completed career");
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="array" || typeof a=="table") {
        if(a.len()!=b.len())return false;
        foreach(k,v in a)if(!(k in b) || !same(v,b[k]))return false;
        return true;
    }
    return a==b;
}
local recorded=career(6);recorded.Name="Wolfram the Renamed";recorded.Counters.battles=31;recorded.Counters.kills=19;
recorded.Recruitment={Kind="settlement",Settlement="Dornheim"};recorded.CurrentPermanentInjuries=["Missing Eye"];
recorded.PermanentInjuryIDs["injury.missing_eye"] <- true;recorded.PermanentInjuryIDs["injury.missing_finger"] <- true;
recorded.Imported=true;recorded.TrackingDay=45;
local before=S.copy(recorded),summary=P.summary(recorded);
check(summary.find("Wolfram the Renamed")!=null && summary.find("joined at Dornheim")!=null && summary.find("31 battles and claimed 19 kills")!=null,
    "populated living summary uses current name, observed recruitment and actual totals");
check(summary.find("He bears 1 lasting injury")!=null && summary.find("Earlier lasting wounds")!=null
    && summary.find("Totals include earlier service; detailed records begin on Day 45")!=null,
    "summary separates current wounds, historical wounds and imported coverage");
check(same(before,recorded) && P.summary(recorded)==summary,"repeated summary inspection cannot initialize or change stored facts");
foreach(kind in ["battle","missing"]) {
    local fallen=S.copy(recorded);fallen.Death <- {Day=65,Kind=kind};
    local words=P.summary(fallen);
    check(words.find(kind=="missing" ? "went missing on Day 65":"fell on Day 65")!=null
        && words.find("He bore 1 lasting injury at the last recorded inspection")!=null && words.find("departure")==null,
        "Fallen summary never calls death/missing a departure or claims injuries healed afterward: "+kind);
}
local event=career(7);event.Recruitment={Kind="event",Title="The Fallen Gallery"};
check(P.summary(event).find("joined during The Fallen Gallery")!=null,"event recruitment is an observed source, not a profession biography");
event.Recruitment={Kind="starting_company"};check(P.summary(event).find("founding member")!=null,"actual starting-company source supports founding wording");
event.Recruitment=null;check(P.summary(event).find("founding member")==null && P.summary(event).find("joined at")==null,
    "missing recruitment source never invents a town or founding history");
event.Departure <- {Kind="left",Day=21};
check(P.summary(event).find("left the company on Day 21")!=null && P.summary(event).find("No battles with the company were recorded")!=null,
    "Former career with no observed battle does not invent a failed first chance");
foreach(status in ["living","fallen","former"])foreach(kills in [0,1,7]) {
    local partial=career(8);partial.Counters.kills=kills;
    if(status=="fallen")partial.Death <- {Day=21,Kind="battle"};
    if(status=="former")partial.Departure <- {Day=21,Kind="left"};
    local snapshot=S.copy(partial),words=P.summary(partial),closed=status!="living";
    check(words.find(closed ? "No battles with the company were recorded.":"No battles with the company have been recorded.")!=null
        && words.find("first battle")==null && words.find("strongest recorded opponent")==null && P.signature(partial)=="",
        "zero-battle summary records no invented battle, opponent or deed: "+status+"/"+kills);
    check(words.find(kills==0 ? (closed ? "No kills were credited.":"No kills have been credited."):
        (closed ? "He claimed ":"He has claimed ")+kills+(kills==1 ? " kill.":" kills."))!=null,
        "zero-battle summary retains the actual independent kill total and tense: "+status+"/"+kills);
    check(same(snapshot,partial),"zero-battle summary inspection never changes the recorded career: "+status+"/"+kills);
}
print("PASS "+checks+" factual presentation checks\n");
