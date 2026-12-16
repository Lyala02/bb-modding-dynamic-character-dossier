// Production tooltip handlers with bounded plain view/native-identity facades.
local root=vargv[0],checks=0,definitions=null;
function check(value,label){if(!value)throw "FAIL "+label;checks++;}
function contains(rows,text){foreach(row in rows)if("text" in row && row.text.find(text)!=null)return true;return false;}
local actor={getID=function(){return 101;},getFlags=function(){return {getAsInt=function(key){return 1;}};}};
::World <- {Flags={},State={},getPlayerRoster=function(){return {getAll=function(){return [actor];}};}};
local view={Summary="Service.",NotableKill={enemy="<Orc> & Warlord",day=null},CurrentPermanentInjuries=["Missing Eye"],
    PersonalDetails={Stats=[{ID="arena_victories",Name="Lifetime arena victories",Value=0,Coverage="Native lifetime count."},
        {ID="undead_battles",Name="Recorded undead battles",Value=7,Coverage="Recorded; initially mostly undead."}],
        BestBattle={Kills=8,Day=12,Outcome="victory",Fatal=false,Encounter="<img> & a battle"},Recruitment="Hired at <Kirkwall>.",
        ExtensionRows=[{ID="training_lesson",Title="A lesson",Text="+2 Resolve",Day=15,Enabled=false,Available=false}]}};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=7,Characters={unwrap=function(value){return value;}},
    Personalization={project=function(bro){return view;}},
    FormerBrothers={view=function(uid,epoch){return uid==2 && epoch==7 ? view:null;}},
    Memorials={view=function(uid,epoch){return uid==3 && epoch==7 ? view:null;}},
    Mod={Tooltips={setTooltips=function(value){definitions=value;}}},
    MH={hook=function(path,callback){callback({convertEntityToUIData=null});}}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
dofile(root+"/mod/dynamic_character_dossier/integration/ui.nut");
function request(id){return {detailId=id,entityId=101,dossierUID=1,epoch=7};}
local tip=definitions.RecordDetail;
check(contains(tip(request("stat:arena_victories")),"0"),"known zero displayed");
view.PersonalDetails.Stats[0].Value=null;
check(contains(tip(request("stat:arena_victories")),"Not recorded"),"unknown is not zero");
view.PersonalDetails.Stats[0].Value=51;
check(contains(tip(request("stat:arena_victories")),"51"),"hover resolves current projected value");
check(contains(tip(request("stat:undead_battles")),"initially mostly undead"),"stat coverage remains authoritative");
local rows=tip(request("best_battle"));
check(contains(rows,"8 credited kills")&&contains(rows,"Day 12")&&contains(rows,"Victory"),"best numeric date and outcome preserved");
check(contains(rows,"&lt;img&gt; &amp; a battle"),"encounter markup literal");
view.PersonalDetails.BestBattle.Day=null;view.PersonalDetails.BestBattle.Outcome="unknown";view.PersonalDetails.BestBattle.Fatal=true;
rows=tip(request("best_battle"));check(contains(rows,"Date unknown")&&contains(rows,"Outcome unknown · Final battle"),"unknown final outcome is not inferred victory");
check(contains(tip(request("strongest_opponent")),"&lt;Orc&gt; &amp; Warlord")&&contains(tip(request("strongest_opponent")),"date unknown"),"notable opponent exact and literal");
check(contains(tip(request("lasting_injuries")),"Missing Eye"),"injury names retained");
view.PersonalDetails.Stats.push({ID="current_permanent_injuries",Name="Current lasting injuries",Value=1,Coverage="Current native wounds."});
check(contains(tip(request("stat:current_permanent_injuries")),"1") && contains(tip(request("stat:current_permanent_injuries")),"Missing Eye"),"the wound statistic retains named injuries on hover");
check(contains(tip(request("recruitment")),"&lt;Kirkwall&gt;"),"recruitment literal");
rows=tip(request("extension:training_lesson"));check(contains(rows,"+2 Resolve")&&contains(rows,"Benefit inactive")&&contains(rows,"Provider unavailable"),"extension scope remains truthful");
foreach(id in ["stat:missing","extension:missing","invented"])check(tip(request(id)).len()==0,"unavailable detail refused");
foreach(input in [null,{}, {detailId=1},{detailId="stat:arena_victories",entityId=999,dossierUID=1,epoch=7},
    {detailId="stat:arena_victories",entityId=101,dossierUID=999,epoch=7},
    {detailId="stat:arena_victories",entityId=101,dossierUID=1,epoch=6}])check(tip(input).len()==0,"malformed/stale owner refused");
::DynamicCharacterDossier.Loading=true;check(tip(request("best_battle")).len()==0,"loading hover refused");::DynamicCharacterDossier.Loading=false;
view.Former <- true;check(contains(tip({detailId="lasting_injuries",formerUID=2,formerEpoch=7}),"Final lasting injuries"),"frozen injury scope preserved");
check(tip({detailId="best_battle",formerUID=2,formerEpoch=6}).len()==0,"stale frozen epoch refused");
check(tip({detailId="best_battle",formerUID=2,formerEpoch=7,memorialUID=3,memorialEpoch=7}).len()==0,"mixed archive identities refused");
delete view.PersonalDetails.BestBattle;check(contains(tip({detailId="best_battle",memorialUID=3,memorialEpoch=7}),"Not recorded"),"absent frozen best remains unknown");
print("PASS Record tooltip assertions="+checks+"\n");
