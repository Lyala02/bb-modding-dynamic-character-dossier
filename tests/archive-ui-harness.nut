// Actual UI bridge and frozen Details projection with a scalar paged owner.
// No game/UI launch: verifies query, acknowledgement and native Close ownership.
local root=vargv[0],hooks={},checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
::logInfo <- function(value){};::logWarning <- function(value){};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Hooks <- {registerJS=function(value){},registerCSS=function(value){}};
::World <- {Flags={},State={},Statistics={}};
::DynamicCharacterDossier <- {Loading=false,MH={hook=function(path,fn){
    local q={create=null,onDeserialize=null,general_onUpdateNameAndTitle=null,convertFallenToUIData=null,onClose=null,hide=null,onScreenHidden=null,onScreenDisconnected=null,
        topbar_options_module_onObituaryButtonClicked=null,toggleMenuScreen=null};
    hooks[path] <- q;fn(q);
}},Characters={unwrap=function(value){return value;}}};
foreach(file in ["core/store","core/milestones","core/personal_records","core/archive_pages","integration/personalization"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier;
D.CampaignEpoch=7;D.MemorialEpoch <- 4;
local a=D.ArchivePages.newData("former");
for(local uid=1;uid<=51;uid++) {
    a.PageState.Order.push(uid);
    a.PageState.Index[uid.tostring()] <- {Summary={UID=uid,Name="Brother",Title="the Steady",Level=3,Day=uid,Kills=5,Battles=6,Reason="",HistoryCount=0}};
}
local frozen=D.Store.newData(51,2,1,9,10,false);
frozen.Name <- "Brother";frozen.Title <- "the Steady";frozen.DaysWithCompany <- 42;
frozen.MilestoneList <- [];frozen.CurrentPermanentInjuries <- [];
frozen.Former <- true;frozen.FormerUID <- 51;frozen.FormerEpoch <- 7;frozen.Kind <- "former";
frozen.Departure <- {Kind="dismissed",Day=52,Reason="A plain reason"};
check(D.Records.mutateNote(frozen,"add",null,"Frozen captain note",0,5).Success,"owned note fixture");
local viewCalls=0;
D.FormerBrothers <- {current=function(){return a;},view=function(uid,epoch){
    viewCalls++;return uid==51 && epoch==D.CampaignEpoch ? D.Store.copy(frozen) : null;
}};
D.MemorialArchive <- {rowUID=function(archive,index,row){return index==0 ? 50 : null;}};
D.Memorials <- {current=function(){return {};},view=function(uid,epoch){
    if(uid!=50 || epoch!=D.MemorialEpoch)return null;
    local view=D.Store.copy(frozen);delete view.Former;delete view.FormerUID;delete view.FormerEpoch;delete view.Kind;delete view.Departure;
    view.UID=50;view.Memorial <- true;view.MemorialUID <- 50;view.MemorialEpoch <- epoch;view.Death <- {Kind="battle",Day=52};
    return view;
}};
dofile(root+"/mod/dynamic_character_dossier/integration/memorial_ui.nut");
local q=hooks["scripts/ui/screens/world/world_obituary_screen"],nativeClosed=0,calls=[],hidden=null;
local screen={m={Visible=true,JSHandle={asyncCall=function(method,data){calls.push(method);}}},isVisible=function(){return this.m.Visible;}};
local close=q.onClose(function(){nativeClosed++;}),hide=q.hide(function(animation=false){hidden=animation;});
local ack=function(data){if(!("openToken" in data) && "DCDPendingOpen" in screen.m && screen.m.DCDPendingOpen!=null)data.openToken <- screen.m.DCDPendingOpen.openToken;q.onDCDMemorialOpened.call(screen,data);};
local closeView=function(){local identity="DCDOpenIdentity" in screen.m && screen.m.DCDOpenIdentity!=null ? screen.m.DCDOpenIdentity : "DCDPendingOpen" in screen.m ? screen.m.DCDPendingOpen : null;if(identity!=null)q.onDCDMemorialClosed.call(screen,{kind=identity.kind,uid=identity.uid,epoch=identity.epoch,requestId=identity.requestId,openToken=identity.openToken});};
local nativeRows=[{Name="Native",KilledBy="Native cause"},{Name="Legacy",KilledBy="Unknown"}];
local converted=q.convertFallenToUIData(function(){return {Fallen=nativeRows};}).call(screen);
check(converted.dcdArchiveEpoch==7 && converted.Fallen[0].DCDMemorialUID==50 && converted.Fallen[0].DCDMemorialEpoch==4,"native projection exposes distinct archive/memorial epochs");
check(!("DCDMemorialUID" in nativeRows[0]) && !("DCDMemorialUID" in converted.Fallen[1]),"native Fallen rows remain unchanged and unsupported mapping omitted");
local pageRequest={epoch=7,offset=0,limit=50,requestId=1};
local page=q.onDCDQueryFormerPage.call(screen,pageRequest);
check(page.Success && page.Rows.len()==50 && page.Total==51 && page.Rows[0].UID==51 && page.Rows.top().UID==2,"real summary projection paginates newest-first 50 of51");
check(page.RequestId==1 && page.Epoch==7 && page.Offset==0 && page.Limit==50 && viewCalls==0,"summary envelope echoes immutable request without decoding selected record");
page.Rows[0].Name="Browser edit";
check(a.PageState.Index["51"].Summary.Name=="Brother","summary payload detached from archive index");
page=q.onDCDQueryFormerPage.call(screen,{epoch=7,offset=50,limit=50,requestId=2});
check(page.Rows.len()==1 && page.Rows[0].UID==1 && page.Total==51,"last partial summary page");
page=q.onDCDQueryFormerPage.call(screen,{epoch=7,offset=100,limit=50,requestId=3});
check(page.Rows.len()==0 && page.Total==51,"outdated offset returns truthful total and empty page");
foreach(wrong in [
    {epoch=8,offset=0,limit=50,requestId=1},{epoch=7,offset=-1,limit=50,requestId=1},
    {epoch=7,offset=0.5,limit=50,requestId=1},{epoch=7,offset=0,limit=51,requestId=1},
    {epoch=7,offset=0,limit=0,requestId=1},{epoch=7,offset=0,limit=50,requestId=0},
    {epoch=7,offset=0,limit=50},{epoch="7",offset=0,limit=50,requestId=1}
])check(q.onDCDQueryFormerPage.call(screen,wrong)==null,"invalid page scalar envelope rejected");
local details=q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=12});
check(details.Former && details.FormerUID==51 && details.FormerEpoch==7 && details.RequestId==12 && !("PersonalRecords" in details),"selected former projection strips private supplement and carries frozen identity");
check(details.PersonalDetails.Notes.len()==1 && details.PersonalDetails.Notes[0].Text=="Frozen captain note","frozen details retain readable captain notes");
foreach(family in details.PersonalDetails.Families)
    check(!("NextID" in family) && family.Ranks.len()==0,"frozen former families expose no future/unearned progress");
check(!("DCDMemorialOpen" in screen.m) || !screen.m.DCDMemorialOpen,"query alone does not intercept native Close");
close.call(screen);check(nativeClosed==1 && screen.m.DCDPendingOpen==null && calls.len()==0,"native Close cancels pending query before browser acknowledgement");
ack({kind="former",uid=51,epoch=7,requestId=12});
check(!("DCDMemorialOpen" in screen.m) || !screen.m.DCDMemorialOpen,"late acknowledgement cannot reopen after Close");
foreach(wrong in [
    {kind="fallen",uid=51,epoch=7,requestId=13},{kind="former",uid=50,epoch=7,requestId=13},
    {kind="former",uid=51,epoch=8,requestId=13},{kind="former",uid=51,epoch=7,requestId=12}
]) {
    q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=13});
    ack(wrong);
    check(!("DCDMemorialOpen" in screen.m) || !screen.m.DCDMemorialOpen,"mismatched open acknowledgement cannot intercept Close");
}
ack({kind="former",uid=51,epoch=7,requestId=13});
check(screen.m.DCDMemorialOpen && screen.m.DCDPendingOpen==null,"accepted acknowledgement owns one Back level");
close.call(screen);check(nativeClosed==1 && calls.top()=="closeDCDMemorial" && !screen.m.DCDMemorialOpen,"first backend Escape returns to accepted former view index");
close.call(screen);check(nativeClosed==2,"second backend Escape delegates native archive exit");
q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=14});hide.call(screen,true);
ack({kind="former",uid=51,epoch=7,requestId=14});
check(hidden==true && !screen.m.DCDMemorialOpen && screen.m.DCDPendingOpen==null,"native hide preserves argument and cancels late acknowledgement");
q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=15});D.CampaignEpoch=8;
ack({kind="former",uid=51,epoch=7,requestId=15});
check(!screen.m.DCDMemorialOpen,"campaign epoch change rejects pending open acknowledgement");
D.CampaignEpoch=7;
local memorial=q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4,requestId=16});
check(memorial.Memorial && memorial.RequestId==16 && screen.m.DCDPendingOpen.kind=="fallen","Fallen query retains independent pending identity and echoes request ID");
ack({kind="fallen",uid=50,epoch=4,requestId=16});
check(screen.m.DCDMemorialOpen,"Fallen accepted acknowledgement still owns Back");
closeView();
foreach(id in [-1,0,1.5,"1"])check(q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4,requestId=id})==null,"invalid optional Fallen request ID rejected");
check(q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4})!=null && screen.m.DCDPendingOpen.requestId==0,"legacy internal Fallen query retains request0 compatibility");
closeView();
local archiveHandle=screen.m.JSHandle;
q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=17});
screen.m.JSHandle={asyncCall=function(method,data){calls.push("new_"+method);}};
ack({kind="former",uid=51,epoch=7,requestId=17});
check(!screen.m.DCDMemorialOpen,"acknowledgement from replaced native handle cannot claim Back");
screen.m.JSHandle=archiveHandle;
screen.m.Visible=false;
check(q.onDCDQueryFormerPage.call(screen,pageRequest)==null && q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=18})==null
    && q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4,requestId=18})==null,"hidden native screen rejects archive query and selection");
ack({kind="former",uid=51,epoch=7,requestId=17});
check(!screen.m.DCDMemorialOpen,"hidden native screen cannot acknowledge a previously selected record");
local hiddenResult=q.onScreenHidden(function(){return "native hidden";}).call(screen);
screen.m.Visible=true;
ack({kind="former",uid=51,epoch=7,requestId=17});
check(hiddenResult=="native hidden" && screen.m.DCDPendingOpen==null && !screen.m.DCDMemorialOpen,
    "native hidden notification cancels selection across reopening and preserves original result");
q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=19});
ack({kind="former",uid=51,epoch=7,requestId=19});
screen.m.JSHandle={asyncCall=function(method,data){calls.push("new_"+method);}};
local beforeClose=calls.len(),nativeResult=q.onClose(function(){nativeClosed++;return "native close";}).call(screen);
check(nativeResult=="native close" && calls.len()==beforeClose && !screen.m.DCDMemorialOpen && screen.m.DCDOpenIdentity==null,
    "obsolete mounted handle delegates native Close without sending Back into replacement UI");
screen.m.JSHandle=archiveHandle;
q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4,requestId=20});
D.CampaignEpoch=8;
ack({kind="fallen",uid=50,epoch=4,requestId=20});
check(!screen.m.DCDMemorialOpen,"Fallen open acknowledgement also guards campaign epoch independently of archive epoch");
D.CampaignEpoch=7;
q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=21});
ack({kind="former",uid=51,epoch=7,requestId=21});
local disconnected=q.onScreenDisconnected(function(){return "native disconnect";}).call(screen);
check(disconnected=="native disconnect" && !screen.m.DCDMemorialOpen && screen.m.DCDOpenIdentity==null && screen.m.DCDPendingOpen==null,
    "native disconnect clears accepted Back ownership and preserves callback result");
local oldReply=q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=1});
local oldIdentity={kind="former",uid=51,epoch=7,requestId=1,openToken=oldReply.OpenToken};
ack(oldIdentity);hide.call(screen,false);
local newReply=q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=1});
local newIdentity={kind="former",uid=51,epoch=7,requestId=1,openToken=newReply.OpenToken};
check(newReply.OpenToken>oldReply.OpenToken,"backend open tokens survive hiding and distinguish reused browser request IDs");
q.onDCDMemorialOpened.call(screen,{kind="former",uid=51,epoch=7,requestId=1});
check(!screen.m.DCDMemorialOpen,"missing open token cannot claim a pending current view");
ack(oldIdentity);check(!screen.m.DCDMemorialOpen,"old mounted acknowledgement cannot borrow a reused request ID");
ack(newIdentity);check(screen.m.DCDMemorialOpen,"current open token accepts the actual mounted view");
q.onDCDMemorialClosed.call(screen,oldIdentity);
check(screen.m.DCDMemorialOpen && screen.m.DCDOpenIdentity.openToken==newReply.OpenToken,
    "late obsolete close notification cannot clear new mounted Back ownership");
q.onDCDMemorialClosed.call(screen);
q.onDCDMemorialClosed.call(screen,{kind="former",uid=51,epoch=7,requestId=1});
check(screen.m.DCDMemorialOpen,"missing legacy close identity cannot clear a mounted current view");
foreach(key in ["kind","uid","epoch","requestId","openToken"]) {
    local wrong=clone newIdentity;wrong[key]=key=="kind"?"fallen":-1;
    q.onDCDMemorialClosed.call(screen,wrong);
    check(screen.m.DCDMemorialOpen,"mismatched typed close field cannot release current mounted view");
}
q.onDCDMemorialClosed.call(screen,newIdentity);
check(!screen.m.DCDMemorialOpen && screen.m.DCDOpenIdentity==null,"matching typed close releases only current mounted identity");
D.Loading=true;
check(q.onDCDQueryFormerPage.call(screen,pageRequest)==null && q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=1})==null && q.onDCDMemorialRequest.call(screen,{uid=50,epoch=4})==null,"loading suppresses every archive request");
ack({kind="fallen",uid=50,epoch=4,requestId=0});check(!screen.m.DCDMemorialOpen,"loading cannot acknowledge pending frozen view");
D.Loading=false;::World.State=null;
check(q.onDCDQueryFormerPage.call(screen,pageRequest)==null && q.onDCDQueryFormer.call(screen,{uid=51,epoch=7,requestId=1})==null,"closed campaign suppresses former archive access");
print("PASS "+checks+" archive UI bridge checks\n");
