// Actual frozen-life validator and save logging with narrow host adapters.
// No engine, copied serializer implementation or gameplay acceptance claim.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/presentation","core/memorial_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,A=D.MemorialArchive,S=D.Store;
function life() {
    local d=S.newData(91,3,1,0,0,false);
    d.MemorialUID <- 91;d.OriginalDossierUID <- 91;
    d.Name <- "Hermann";d.Title <- "the Steady";d.Background <- "Farmhand";
    d.Level <- 3;d.DaysWithCompany <- 3;d.CurrentPermanentInjuries <- [];
    d.Death <- {Day=4,Kind="other",Cause="His life ended."};
    D.Milestones.award(d,"blooded",3,"observed",{enemy="Brigand Thug"},false);
    S.record(d,"death",{cause=d.Death.Cause,kind="other"},4);
    return A.project(d);
}
local original=life(),valid=A.validateView(S.copy(original));
check(D.Presentation.prepare(S.copy(valid)).MilestoneList.len()==1,"accepted frozen details can be presented immediately");
check(S.copy(valid).MilestoneDetails.blooded.Data.enemy=="Brigand Thug","valid scalar medal context is preserved");
function mutate(fn,message) {local d=life();fn(d);check(rejects(function(){A.validateView(d);}),message);}
foreach(value in [null,5,"detail",[],true]) {
    local saved=value;mutate(function(d){d.MilestoneDetails.blooded=saved;},"non-table medal detail fails during full validation");
}
foreach(field in ["day","source","Data"]) {
    local key=field;mutate(function(d){delete d.MilestoneDetails.blooded[key];},"missing consumed medal field fails during full validation");
}
foreach(value in [0,-1,1.0,"3",true,{}]) {
    local saved=value;mutate(function(d){d.MilestoneDetails.blooded.day=saved;},"medal detail day requires a positive integer or unknown null");
}
foreach(value in [null,5,true,{},[]]) {
    local saved=value;mutate(function(d){d.MilestoneDetails.blooded.source=saved;},"medal detail source requires a string");
}
foreach(value in [null,5,"data",[],{enemy={Name="nested"}}]) {
    local saved=value;mutate(function(d){d.MilestoneDetails.blooded.Data=saved;},"medal context requires the existing flat scalar envelope");
}
mutate(function(d){d.MilestoneDetails.blooded.Data={a=1,b=2,c=3,d=4,e=5,f=6,g=7,h=8,i=9};},"medal context obeys existing eight-field capacity");
mutate(function(d){local text="";for(local i=0;i<257;i++)text+="x";d.MilestoneDetails.blooded.Data.enemy=text;},"medal context obeys existing text capacity");
mutate(function(d){d.MilestoneDetails[7] <- {day=null,source="legacy",Data={}};},"medal detail identity requires a string");
foreach(value in [-1,1.0,"2",true,null,{}]) {
    local saved=value;mutate(function(d){d.Survivals=saved;},"present rescue count requires a nonnegative integer");
}
foreach(value in [0,-1,1.0,"1",true,null]) {
    local saved=value;mutate(function(d){d.JoinedDay=saved;},"joined day requires an established positive integer");
}
mutate(function(d){delete d.JoinedDay;},"schema-one life keeps recruitment day");
mutate(function(d){d.JoinedDay=5;},"death cannot precede recruitment");
local sameDay=life();sameDay.JoinedDay=4;check(A.validateView(sameDay).JoinedDay==4,"same-day recruitment and death remains valid");
local unknown=life();unknown.Milestones.blooded=null;unknown.MilestoneDetails.blooded.day=null;
check(A.validateView(unknown).MilestoneDetails.blooded.day==null,"unknown legacy medal dates remain accepted");
local legacy=life();delete legacy.MemorialProjection;delete legacy.MilestoneDetails;delete legacy.Survivals;
check(rejects(function(){A.validateView(legacy);}),"incomplete older frozen life is rejected");
local absent=life();delete absent.Survivals;
check(rejects(function(){A.validateView(absent);}),"current frozen life requires its rescue total");
local zero=life();zero.Survivals=0;check(A.validateView(zero).Survivals==0,"zero rescue total remains valid");
local extra=life();extra.Unknown <- {Array=[null,7,true,"é"],Float=1.25};
extra.MilestoneDetails.future_medal <- {day=null,source="consumer",Data={text="Future context"},Extra={Retained=true}};
local retained=A.validateView(extra);
check(retained.Unknown.Array[3]=="é" && retained.Unknown.Float==1.25,"unknown plain snapshot fields remain intact");
check(retained.MilestoneDetails.future_medal.Extra.Retained,"valid unknown medal details retain extensions");

// Save diagnostics must measure both owners even when neither mutable tail
// contains a decoded record. Only host packing and summary lookup are adapted.
local hooks={},logs=[],summaryCalls=[],nativeWrites=0;
::logInfo <- function(message){logs.push(message);};::logWarning <- function(message){};
D.Loading <- false;D.TestMode <- true;
D.MH <- {hook=function(path,callback){local q={create=null,addFallen=null,onSerialize=null,onDeserialize=null,getObituaryInfo=null,gatherBrothers=null};hooks[path] <- q;callback(q);}};
local memorial={Paged=true,Total=51,RowHistory=2,Records={},Links=[]},former={Paged=true,Total=70,RowHistory=3,Records={},Links=[]};
D.ArchivePages <- {
    isPaged=function(owner){return "Paged" in owner && owner.Paged;},
    count=function(owner){return owner.Total;},
    summaries=function(owner,offset,limit){
        check(limit==50,"each archive diagnostics request respects summary capacity");summaryCalls.push({Owner=owner,Offset=offset});
        local rows=[];for(local at=offset;at<owner.Total && rows.len()<limit;at++)rows.push({HistoryCount=owner.RowHistory});return rows;
    }
};
D.FormerArchive <- {count=function(owner){return owner.Total;}};
D.FormerBrothers <- {current=function(){return former;}};
D.ArchiveStorage <- {
    verifyDistinct=function(first,second){},
    pack=function(owner,kind){return kind=="memorial"
        ? {Codec=2,Chunks=["mmm","m"],Directory={Chunks=["md"]},Links={Chunks=["ml"]}}
        : {Codec=2,Chunks=["f"],Directory={Chunks=["fd","fdd"]},Links={Chunks=["fl"]}};}
};
D.Mod <- {Serialization={flagSerialize=function(id,packed,flags){}}};
::World <- {Statistics={m={DCDArchive=memorial},getFallen=function(){return [];}}};
dofile(root+"/mod/dynamic_character_dossier/integration/memorials.nut");
local flags={m={}},host={getFlags=function(){return flags;}};
hooks["scripts/statistics/statistics_manager"].onSerialize(function(out){nativeWrites++;}).call(host,null);
check(nativeWrites==1,"dual-owner diagnostics preserve one native serialization call");
check(summaryCalls.len()==4 && summaryCalls[0].Owner==memorial && summaryCalls[0].Offset==0 && summaryCalls[1].Offset==50
    && summaryCalls[2].Owner==former && summaryCalls[2].Offset==0 && summaryCalls[3].Offset==50,"both sealed owners are counted in bounded batches");
local message=logs.top();
check(message.find("records=51 former=70")!=null,"diagnostics retain independent owner counts");
check(message.find("chunks=8 packed_bytes=16 memorial_bytes=8 former_bytes=8")!=null,"wire totals include both page, directory and link chunks");
check(message.find("history_total=312 memorial_history=102 former_history=210")!=null,"history totals include every record in both owners");
print("PASS "+checks+" memorial validation checks\n");
