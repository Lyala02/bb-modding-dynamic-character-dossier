// Production directory/search and UI bridge. No game launch or full query decode.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(v){};::logWarning <- function(v){};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages","core/archive_search"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,P=D.ArchivePages,A=D.ArchiveSearch,former=P.newData("former"),memorial=P.newData("memorial");
function snapshot(uid,day,service,name="Brother") {
    local d=::DynamicCharacterDossier.Store.newData(uid,1,1,uid,uid,false);
    d.Name <- name;d.Title <- "the Remembered";d.Level <- 3;d.DaysWithCompany <- service;d.Departure <- {Day=day,Reason="Trial ended"};return d;
}
for(local uid=1;uid<=55;uid++)P.add(former,snapshot(uid,uid+5,uid%10,"Brother "+uid));
local zero=snapshot(100,80,0,"Same Name");delete zero.Departure;zero.Death <- {Day=80,Cause="Orc cleaver"};P.add(memorial,zero);
local orphan=snapshot(101,70,30,"Same Name");delete orphan.Departure;orphan.Death <- {Day=70,Cause="Lost"};P.add(memorial,orphan);
local unknown=snapshot(102,60,4,"Unknown veteran");delete unknown.Level;delete unknown.Counters.kills;delete unknown.Counters.battles;delete unknown.Departure;unknown.Death <- {Cause="Unknown"};P.add(memorial,unknown);
local native=[{Name="Same Name",Time=80,TimeWithCompany=1,Kills=100,Battles=100,KilledBy="Orc cleaver",Expendable=false},
    {Name="Old <b>Veteran</b>",Time=4,TimeWithCompany=12,Kills=2,Battles=9,KilledBy="Old cause",Expendable=false}];
memorial.Links=[{UID=100,Row=D.MemorialArchive.signature(native[0])},null];
local nativeBefore=D.Store.copy(native),formerPacked=P.pack(former),memorialPacked=P.pack(memorial);
check(P.isPaged(former) && former.PageState.ServiceDays["1"]==1 && memorial.PageState.ServiceDays["100"]==0,"derived service includes exact zero");
delete former.PageState.ServiceDays;
check(P.isPaged(former) && A.service(former,1)==null,"older runtime owner without service map remains valid and unknown");
check(P.same(formerPacked,P.pack(former)),"runtime service map cannot alter serialized bytes");
former=P.restore(formerPacked,"former",function(d){return d;});
check(A.service(former,1)==1 && P.same(formerPacked,P.pack(former)),"existing validation pass restores service with exact unchanged wire");
local gets=0,pages=0,originalGet=P.get,originalPage=P.page;
P.get=function(a,uid){gets++;throw "Search decoded dossier";};P.page=function(a,index){pages++;throw "Search decoded page";};
local all=A.page(former,memorial,native,"","all","recent");
check(all.Total==59 && all.Rows.len()==50 && all.Rows[0].UID==100,"global search includes all directories and untracked native Fallen before pagination");
local tail=A.page(former,memorial,native,"","all","recent",50);
check(tail.Total==59 && tail.Rows.len()==9 && tail.Rows[8].Day==null,"unknown dates sort last without zero coercion");
check(gets==0 && pages==0 && former.PageState.Cache.len()==0 && memorial.PageState.Cache.len()==0,"queries never touch full snapshots or page cache");
check(P.same(native,nativeBefore) && P.same(formerPacked,P.pack(former)) && P.same(memorialPacked,P.pack(memorial)),"search leaves native order and saved archives unchanged");
check(A.page(former,memorial,native,"  TRIAL ENDED  ","all","name").Total==55,"literal case-insensitive reasons and trimming");
check(A.page(former,memorial,native,"the remembered","former","name").Total==55,"final title search");
check(A.page(former,memorial,native,"orc cleaver","fallen","kills").Total==1,"recorded death cause search");
local names=[{Name="Émile",Time=5},{Name="Борис",Time=4},{Name="Straße",Time=3},
    {Name="ΟΣ",KilledBy="ΜΆΧΗ",Time=2},{Name="林",Time=1},{Name="𐐀ntan",Time=0}];
foreach(query in ["émile","борис","STRASSE","ος","μάχη","林","𐐨ntan"])
    check(A.page(former,memorial,names,query,"fallen","name").Total==1,"case-folded archive match "+query);
check(A.caseFold("İ")=="i̇" && A.caseFold("ﬀ")=="ff","default Unicode case folding preserves expanded mappings");
local same=A.page(former,memorial,native,"same name","all","name");
check(same.Total==2 && same.Rows[0].UID==100 && same.Rows[1].UID==101,"duplicate names are separate stable identities; linked row not duplicated");
local old=A.page(former,memorial,native,"<b>","fallen","service");
check(old.Total==1 && old.Rows[0].UID==null && !old.Rows[0].HasDossier && old.Rows[0].NativeIndex==1 && old.Rows[0].ServiceSource=="native_obituary","plain-text legacy record keeps exact native identity and no invented dossier");
check(old.Rows[0].Day==5 && native[1].Time==4,"legacy raw native day is converted only in the search projection");
check(A.nativeDay({Time=0})==1 && A.nativeDay({Time=2147483646})==2147483647,"native first day and bounded last day display correctly");
foreach(value in [null,-1,1.0,"1",2147483647])check(A.nativeDay({Time=value})==null,"invalid or overflowing native day remains unknown");
local sameDayFormer=P.newData("former"),sameDayMemorial=P.newData("memorial");
P.add(sameDayFormer,snapshot(200,6,0,"Same-day former"));
local sameDayNative=[{Name="Same-day fallen",Time=5},{Name="Earlier fallen",Time=4}],sameDayBefore=D.Store.copy(sameDayNative);
local daySort=A.page(sameDayFormer,sameDayMemorial,sameDayNative,"","all","recent");
check(daySort.Rows[0].Name=="Same-day fallen" && daySort.Rows[0].Day==6 && daySort.Rows[1].UID==200 && daySort.Rows[1].Day==6 && daySort.Rows[2].Day==5,
    "tracked and raw native records on the same displayed day share recent-sort ties");
check(P.same(sameDayNative,sameDayBefore) && daySort.Rows[0].NativeIndex==0,"day conversion preserves native rows and exact original indices");
local service=A.page(former,memorial,native,"same name","all","service");
check(service.Rows[0].ServiceDays==30 && service.Rows[1].ServiceDays==0,"recorded exact dossier service, not departure minus joined day or native minimum1");
local level=A.page(former,memorial,native,"","fallen","level");
check(level.Rows[0].Level==3 && level.Rows[2].Level==null && level.Rows[3].Level==null,"missing legacy level sorts last");
check(A.page(former,memorial,native,"not present","all","name").Total==0 && A.page(former,memorial,native,"","all","recent",999).Rows.len()==0,"empty and out-of-range pages are safe");
foreach(sort in A.sorts)check(P.same(A.page(former,memorial,native,"","all",sort),A.page(former,memorial,native,"","all",sort)),"stable tie order "+sort);
foreach(query in ["bad\nline","bad\tline",format("%c",0),"\xc0\xaf","\xed\xa0\x80"])check(A.queryText(query)==null,"malformed/control query rejected");
local long="";for(local i=0;i<121;i++)long+="x";check(A.queryText(long)==null && A.queryText("")=="","query byte bound and empty allowed");
foreach(args in [["bad","recent",0,50],["all","bad",0,50],["all","recent",-1,50],["all","recent",0,51],["all","recent",0,0]])
    check(rejects(function(){A.page(former,memorial,native,"",args[0],args[1],args[2],args[3]);}),"query argument bounds");
P.get=originalGet;P.page=originalPage;

local hooks={},calls=[],nativeClosed=0;
D.CampaignEpoch <- 7;D.MemorialEpoch <- 4;
D.Personalization <- {ready=function(){return true;},integral=function(v,min=0){return (typeof v=="integer" || typeof v=="float") && v>=min && v<=2147483647 && v.tointeger()==v;}};
D.MH <- {hook=function(path,fn){local q={convertFallenToUIData=null,onClose=null,hide=null,onScreenHidden=null,onScreenDisconnected=null,
    topbar_options_module_onObituaryButtonClicked=null,toggleMenuScreen=null};hooks[path] <- q;fn(q);}};
D.FormerBrothers <- {current=function(){return former;}};D.Memorials <- {current=function(){return memorial;}};
::World <- {Statistics={getFallen=function(){return native;}}};
::Hooks <- {registerJS=function(v){},registerCSS=function(v){}};
dofile(root+"/mod/dynamic_character_dossier/integration/memorial_ui.nut");
local q=hooks["scripts/ui/screens/world/world_obituary_screen"],screen={m={JSHandle={asyncCall=function(method,data){calls.push(method);}},Visible=true},isVisible=function(){return this.m.Visible;}};
local request={epoch=7,memorialEpoch=4,requestId=1,revision=0,query="",scope="all",sort="recent",offset=0,limit=50};
local result=q.onDCDQueryArchiveSearch.call(screen,request);
check(result.Success && result.Total==59 && result.Epoch==7 && result.MemorialEpoch==4 && result.RequestId==1 && result.Revision==0,"guarded native bridge echoes full query identity");
foreach(change in [function(r){r.epoch++;},function(r){r.memorialEpoch++;},function(r){r.requestId=0;},function(r){r.limit=51;},function(r){r.query="bad\nline";},function(r){r.Unknown <- true;}]) {
    local bad=D.Store.copy(request);change(bad);check(q.onDCDQueryArchiveSearch.call(screen,bad)==null,"bridge rejects stale/malformed request");
}
screen.m.Visible=false;check(q.onDCDQueryArchiveSearch.call(screen,request)==null,"hidden screen cannot query");screen.m.Visible=true;
local onClose=q.onClose(function(){nativeClosed++;}),identity={epoch=7,memorialEpoch=4,openID=1};
q.onDCDArchiveSearchOpened.call(screen,identity);onClose.call(screen);
check(nativeClosed==0 && calls.len()==1 && calls[0]=="closeDCDArchiveSearch","native Close backs from owned search");
onClose.call(screen);check(nativeClosed==1,"second native Close retains normal archive close");
q.onDCDArchiveSearchOpened.call(screen,{epoch=7,memorialEpoch=4,openID=2});q.onDCDArchiveSearchClosed.call(screen,identity);
check(screen.m.DCDArchiveSearchOpen!=null,"stale search close cannot close a newer owned view");
q.onDCDArchiveSearchClosed.call(screen,{epoch=7,memorialEpoch=4,openID=2});check(screen.m.DCDArchiveSearchOpen==null,"exact search close clears ownership");
print("PASS "+checks+" archive search checks\n");
