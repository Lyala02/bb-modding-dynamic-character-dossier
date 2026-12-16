local root=vargv[0],passed=0;
function check(v,label){if(!v)throw label;passed++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {CampaignEpoch=1,MH={function hook(path,callback){},function hookTree(path,callback){}}};
foreach(name in ["store","recruitment","milestones","extensions","narrative","memorial_archive","former_archive"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+name+".nut");
local D=::DynamicCharacterDossier,owner="mod_history_test";
D.Extensions.provider(owner,true);D.Extensions.Frozen=true;
local members=[],roster={function getAll(){return members;}},world={},state={};
::World <- {Flags=world,State=state,Statistics={function getFallen(){return [];}},function getPlayerRoster(){return roster;}};
local former=D.FormerArchive.newData(),dead=D.MemorialArchive.newData();
D.FormerBrothers <- {function current(){return former;}};D.Memorials <- {function current(){return dead;}};
D.Characters <- {
    function unwrap(b){return b;},function day(){return 40;},function alive(b){return b.Alive;},function active(b){return members.find(b)!=null;},
    function get(b,recruited=false){return b.m.DCDData;},function rosterOwner(r){return r;},function sameRosterOwner(a,b){return a==b;},
    function capture(b,internal=true){return ::DynamicCharacterDossier.Store.copy(b.m.DCDData);}
};
D.ExtensionRuntime <- {
    function writable(o,h){return o==h.Owner && h.Epoch==::DynamicCharacterDossier.CampaignEpoch && members.find(h.Actor)!=null ? h.Actor:null;},
    function isReady(){return true;},function facade(o,v){return {function hasCapability(id){return false;}};}
};
function actor(uid){local data=D.Store.newData(uid,40,40,0,0,false);data.Name <- "Hans";data.Title <- "";data.Background <- "Farmhand";
    data.DaysWithCompany <- 0;data.CurrentPermanentInjuries <- [];
    return {m={DCDData=data},Alive=true,Flags={function get(k){return false;}},function getFlags(){return this.Flags;},function getLevel(){return 1;},function isGuest(){return false;},
        function getSkills(){return {function hasSkill(id){return false;}};}};}
function handle(b){return {Owner=owner,Epoch=D.CampaignEpoch,Actor=b};}
function outcome(id){return {Event=owner+":pay",Choice=owner+":refused",Instance=owner+":walkout"+id,Title="The pay dispute",Text="Left after the captain refused the company's wage demand.",Participants=[],Item=""};}
dofile(root+"/mod/dynamic_character_dossier/integration/company_history.nut");
local H=D.CompanyHistory,R=D.Recruitment,b=actor(1);members.push(b);local h=handle(b),api=D.ExtensionRuntime.facade(owner,1);
check(api.hasCapability("recruitment_origin_v1") && api.hasCapability("observed_departure_v1"),"capabilities exposed");
check(!api.completeRecruitmentSource(h,{Event=owner+":rescue",Title="A roadside rescue",Text="Rescued by the company."}),"unobserved origin cannot be invented");
H.hired(b);check(b.m.DCDData.Recruitment.Kind=="unknown","observed unknown source");
local source={Event=owner+":rescue",Title="A roadside rescue",Text="Rescued by the company."};
check(api.completeRecruitmentSource(h,source),"observed source accepted");check(api.completeRecruitmentSource(h,source),"same source idempotent");
source.Text="A different beginning.";check(rejects(function(){api.completeRecruitmentSource(h,source);}),"conflicting source immutable");
check(R.describe(b.m.DCDData.Recruitment).find("roadside rescue")!=null,"readable authored history");
local copied=D.Store.copy(b.m.DCDData.Recruitment);copied.Region="New place";check(b.m.DCDData.Recruitment.Region=="","copy detached");
copied.Kind="settlement";check(rejects(function(){R.validate(copied);}),"town requires witnessed identity");
copied=R.unknown();copied.X=-1;check(rejects(function(){R.validate(copied);}),"invalid coordinate rejected");
copied=R.unknown();copied.Text=function(){};check(rejects(function(){R.validate(copied);}),"executable source rejected");
local second=actor(2);members.push(second);H.hired(second);H.Pending=[];
check(!api.completeRecruitmentSource(handle(second),{Event=owner+":late",Title="Late",Text="Too late."}),"closed receipt cannot be filled later");
local third=actor(3);members.push(third);H.Settlement={ID=100,Name="Falkenstein"};H.hired(third);H.Settlement=null;
check(third.m.DCDData.Recruitment.Settlement=="Falkenstein","exact settlement snapshot");
check(!api.completeRecruitmentSource(handle(third),{Event=owner+":late",Title="Late",Text="No."}),"town source cannot be overwritten by provider");
local before=D.Store.copy(b.m.DCDData);
check(api.canObserveDeparture(h,outcome(1)),"departure preflight admitted");
check(D.FormerArchive.count(former)==0 && b.m.DCDData.StoryData.Outcomes.len()==0,"preflight is read only");
check(rejects(function(){api.observeDeparture(h,outcome(1),function(){});}),"no removal does not archive");
check(D.FormerArchive.count(former)==0,"failed observation absent from archive");
check(api.observeDeparture(h,outcome(1),function(){members.remove(members.find(b));}),"real exact actor removal archived");
local saved=D.FormerArchive.get(former,1);
check(saved.Departure.Kind=="native_event" && saved.StoryData.Outcomes.len()==1,"departure reason and memory preserved");
check(saved.Recruitment.Text==before.Recruitment.Text,"recruitment preserved in Former archive");
check(!("Level" in before) && saved.Level==1,"native capture without a projected level uses the actual living brother level for departure");
check(!api.canObserveDeparture(h,outcome(1)),"departed handle cannot write twice");
check(api.observeDeparture(handle(second),outcome(2),function(){members.remove(members.find(second));}),"second departure independently witnessed");
check(D.FormerArchive.count(former)==2,"both departures retained");
local fourth=actor(4);members.push(fourth);local stale=handle(fourth);D.CampaignEpoch++;
check(!api.canObserveDeparture(stale,outcome(4)),"stale epoch refused");
local plain=R.unknown();plain.setdelegate({Bogus=true});check(rejects(function(){R.validate(plain);}),"delegated recruitment object refused");
plain=R.unknown();plain.Text="Two\nparagraphs";check(rejects(function(){R.validate(plain);}),"control characters refused");
plain=R.unknown();plain.Region="Falkenland";plain.Kind="starting_company";check(R.describe(plain)=="A founding member of the company.","founding provenance never guessed from day or nearest town");
::Const <- {World={TerrainType={Plains=1}}};
::World.State.getPlayer <- function(){return {function getTile(){return {Coords={X=50.0,Y=-9.0},SquareCoords={X=50.0,Y=16.0},Type=1};}};};
::World.State.getTileRegion <- function(tile){return {Name="Falkenland"};};
local location=H.nativeLocation();check(location.X==50 && location.Y==16 && typeof location.X=="integer" && typeof location.Y=="integer","negative native axial coordinates use positive square-grid integer snapshot values");
check(location.Region=="Falkenland" && location.Terrain=="open country" && R.validate(location)==location,"observed region and terrain remain truthful after native coordinate conversion");
print("PASS "+passed+" company history081 checks\n");
