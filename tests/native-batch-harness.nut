// Controller contracts, not native gameplay acceptance. Native UI is separately
// exercised in the rendered suite. Game launches remain a home-device gate.
local root=vargv[0],checks=0,logs=[],clock=10000;
function expect(value,message){if(!value)throw "FAIL "+message;checks++;}
local flags={values={},get=function(k){return k in this.values ? this.values[k] : false;},
    set=function(k,v){this.values[k] <- v;},getAsInt=function(k){return this.get(k) ? this.get(k).tointeger() : 0;}};
local data={UID=1001,History=[],PersonalRecords={NotesRevision=0},Notes=[],Distinctions={ActiveID=null,Revision=0}};
local bro={m={PerkPoints=1},getID=function(){return 42;},getFlags=function(){return {getAsInt=function(k){return 1;}};},
    getNameOnly=function(){return "Rudolf";},getTitle=function(){return "the Remembered";},
    getLifetimeStats=function(){return {Kills=240,Battles=120};}};
local animating=false,calls=[],screen={m={JSHandle={asyncCall=function(method,payload){calls.push([method,payload]);}},JSDataSourceHandle={}},isVisible=function(){return true;},isAnimating=function(){return animating;}};
::World <- {Flags=flags,Events={m={ActiveEvent=null}},Assets={isIronman=function(){return false;}},getPlayerRoster=function(){return {getAll=function(){return [bro];}};}};
// Native integer clock is milliseconds; the F clock is seconds. Keep both so
// accidentally choosing the wrong engine API reproduces the home timeout.
::Tactical <- {State=null};::Time <- {getRealTime=function(){return clock;},getRealTimeF=function(){return clock/1000.0;}};::Math <- {rand=function(a,b){return 123;}};
::logInfo <- function(text){logs.push(text);};::logWarning <- function(text){logs.push(text);};
::UIDataHelper <- {convertEntityToUIData=function(actor,active){return {stats={meleeSkill=62,rangedSkill=42,regularDamage=21.25}};}};
local settings={},page={addBooleanSetting=function(id,value,title,text){local s={setPersistence=function(v){},addBeforeChangeCallback=function(cb){this.callback <- cb;}};settings[id] <- s;return s;},
    addButtonSetting=function(id,value,title,text){return this.addBooleanSetting(id,value,title,text);}};
::Hooks <- {registerJS=function(path){}};
::MSU <- {Serialization={IsLoading=false}};
::DynamicCharacterDossier <- {CampaignEpoch=1,Loading=false,NativeBatchConfig={Session="contract",Token="token",Identity="identity"},
    Mod={ModSettings={getPage=function(id){return page;}}},MH={hook=function(path,cb){}},
    TestStatus=function(message){logs.push(message);},TestWorldReady=function(state){return true;},
    Characters={get=function(actor){return data;},uid=function(actor){return data.UID;}},
    TestDeeds={brothers=function(){return [bro];}},
    Records={notes=function(d){return d.Notes;}},
    Personalization={ready=function(){return true;},screenReady=function(s){return s==screen;}}};
dofile(root+"/mod/dynamic_character_dossier/integration/native_batch.nut");
local D=::DynamicCharacterDossier,B=D.NativeBatch;
dofile(root+"/mod/dynamic_character_dossier/integration/test_world_ready.nut");
expect(logs[0].find("\"check\":\"boot\"")!=null,"boot is first receipt");
expect(B.quote("a\"b\\c\n")=="\"a\\\"b\\\\c \"","single-line JSON escaping");
expect(B.quote("Ж")=="\"Ж\"","UTF8 diagnostic bytes preserved");
expect(B.quote(1001)=="\"1001\"","native integer dossier UID becomes a valid diagnostic JSON string");
B.request();expect(!B.Requested,"unacknowledged request refused");
B.Acknowledged=true;B.request();expect(B.Requested && B.Epoch==1,"explicit campaign request");
expect(!D.TestRequest("TestDeeds","Battle","battle"),"other route refused while native batch queued");
B.Requested=false;D.TestDeeds.Battle <- true;D.TestRequests["TestDeeds.Battle"] <- {Target="TestDeeds",Field="Battle",Epoch=1,Flags=flags};
B.request();expect(!B.Requested,"native batch refuses already queued battle");D.TestDeeds.Battle=false;D.TestRequests.clear();B.request();
B.request();expect(B.Requested && !B.Running,"overlapping request refused");
clock+=1000;B.update({isInputLocked=function(){return true;}});
expect(B.Requested && !B.Running,"one second closing native menus must not exhaust a three-minute deadline");
D.CampaignEpoch=2;B.update({});expect(!B.Requested,"campaign change cancels queued action");
expect(logs.top().find("cancelled")!=null,"visible cancellation status");
D.CampaignEpoch=1;B.Epoch=1;B.Flags=flags;B.UID=data.UID;B.Entity=42;B.Screen=screen;
expect(B.actor()==bro,"exact UID/entity/role admission");
B.Entity=99;expect(B.actor()==null,"different entity rejected");B.Entity=42;
function armed(command,nonce) {B.Running=true;B.Pending=command;B.Nonce=nonce;B.Before=B.snapshot(bro);B.Started=clock/1000.0;B.Step=0;}
function reply(command,nonce,success=true) {return {Session="contract",Token="token",Epoch=1,UID=data.UID,Nonce=nonce,Command=command,Success=success,Detail="measured",
    NativeStats={meleeSkill="62",rangedSkill="42",regularDamage="21.25"},NativeCharacter={name=bro.getNameOnly(),title=bro.getTitle()}};}
expect(B.sameStats({regularDamage="21.25"},{regularDamage=21.25}),"fractional native stats survive integer-only JS bridge as strings");
expect(!B.sameStats({regularDamage="21"},{regularDamage=21.25}),"truncated fractional stat cannot pass exact validation");
expect(!B.sameStats({regularDamage=21.25},{regularDamage=21.25}),"unencoded numeric report is refused rather than silently truncated");
expect(!B.sameStats({regularDamage="invalid"},{regularDamage=21.25}),"malformed numeric report fails closed");
expect(!B.sameStats({regularDamage="21.25",extra="0"},{regularDamage=21.25}),"extra stat key fails exact schema validation");
expect(!B.sameStats({},{regularDamage=21.25}),"missing stat key fails exact schema validation");
armed("note-add",1);
B.reply(screen,reply("note-add",0));expect(B.Running && B.Pending=="note-add","stale nonce ignored");
local wrong=reply("note-add",1);wrong.Token="old";B.reply(screen,wrong);expect(B.Step==0,"wrong session token ignored");
B.reply(screen,reply("note-add",1));expect(!B.Running,"frontend PASS without native commit fails");
expect(calls.top()[0]=="dcdNativeBatchCancel","failure cancels further frontend actions");
armed("note-add",2);data.Notes=[{ID=1,Text=B.text()}];data.PersonalRecords.NotesRevision=1;
B.reply(screen,reply("note-add",2));expect(B.Running && B.Step==1 && B.Pending==null,"native add checked independently");
local sequence=B.Sequence;B.reply(screen,reply("note-add",2));expect(B.Sequence==sequence,"duplicate receipt cannot advance twice");
armed("note-edit",3);local copied=B.Before.Notes[0].Text;
// Snapshot adapter supplies owned values like Records.notes, not live aliases.
B.Before.Notes=[{ID=1,Text=copied}];data.Notes=[{ID=1,Text=B.text(true)}];data.PersonalRecords.NotesRevision=2;
B.reply(screen,reply("note-edit",3));expect(B.Running && B.Pending==null,"edit keeps ID and increments once");
armed("note-cancel",4);B.reply(screen,reply("note-cancel",4));expect(B.Running,"cancel leaves native revision unchanged");
armed("note-delete",5);data.Notes=[];data.PersonalRecords.NotesRevision=3;
B.reply(screen,reply("note-delete",5));expect(B.Running,"delete checked exactly once");
B.ActiveTarget="blooded";armed("distinction-select",7);data.Distinctions.ActiveID="blooded";data.Distinctions.Revision++;
B.reply(screen,reply("distinction-select",7));expect(B.Running && B.Pending==null,"actual active ID/revision verified");
armed("distinction-clear",8);data.Distinctions.ActiveID=null;data.Distinctions.Revision++;
B.reply(screen,reply("distinction-clear",8));expect(B.Running && B.Pending==null,"actual active cleared exactly once");
armed("distinction-select",11);data.Distinctions.ActiveID="blooded";data.Distinctions.Revision++;
local staleStats=reply("distinction-select",11);staleStats.NativeStats.meleeSkill="60";
B.reply(screen,staleStats);expect(!B.Running,"stored active ID alone cannot pass with stale visible native attributes");
data.Distinctions.ActiveID=null;
armed("overview",9);bro.m.PerkPoints++;
B.reply(screen,reply("overview",9));expect(!B.Running,"unrelated perk mutation fails");bro.m.PerkPoints--;
expect(logs.top().find("Perks changed during overview (expected 1, actual 2)")!=null,"mutation failure identifies the exact field, command and values");
armed("overview",6);clock=200000;B.update({});expect(!B.Running,"overall timeout stops unresponsive helper");
B.Epoch=1;B.Flags=flags;flags.set("DCD.NativeBatch.Session","contract");flags.set("DCD.NativeBatch.UID",data.UID);flags.set("DCD.NativeBatch.Revision",4);
flags.set("DCD.NativeBatch.Name",bro.getNameOnly());flags.set("DCD.NativeBatch.Title",bro.getTitle());flags.set("DCD.NativeBatch.Perks",bro.m.PerkPoints);
data.Notes=[{ID=2,Text=B.text()}];data.PersonalRecords.NotesRevision=4;B.reload();
expect(logs.top().find("Reload verification passed")!=null,"native reload proof");
B.CheckpointEpoch=1;local sameEpoch=false;try{B.reload();}catch(e){sameEpoch=true;}expect(sameEpoch,"saving alone cannot claim a reload");B.CheckpointEpoch=null;
data.PersonalRecords.NotesRevision=5;local refused=false;try{B.reload();}catch(e){refused=true;}expect(refused,"changed revision cannot pass reload");
clock=250000;armed("overview",10);B.Pending=null;animating=true;local dispatched=calls.len();
B.update({});expect(calls.len()==dispatched,"wait for actual native screen animation");
animating=false;B.update({});expect(B.Pending=="overview" && calls.len()==dispatched+1,"dispatch through exact native JS handle");
B.update({});expect(calls.len()==dispatched+1,"pending command cannot dispatch twice");
clock+=1000;B.update({});expect(B.Running && B.Pending=="overview","native UI reply gets seconds, not milliseconds");
clock+=19000;B.update({});expect(B.Running,"UI reply retains its full twenty-second window");
clock++;B.update({});expect(!B.Running && B.Pending==null,"unresponsive UI stops after twenty seconds");
expect(logs.top().find("Native UI receipt timed out: overview")!=null,"command timeout identifies the pending action");
local stoppedCalls=calls.len();clock+=50000;B.update({});expect(calls.len()==stoppedCalls,"timed-out command cannot replay itself");
local menu={isInputLocked=function(){return true;}};
B.request();local queuedAt=clock;
clock+=1000;D.Loading=true;B.update(menu);D.Loading=false;
expect(B.Requested,"native loading does not turn a one-second wait into a timeout");
clock=queuedAt+180000;B.update(menu);expect(B.Requested && !B.Running,"queued menus retain the full three-minute grace period");
clock++;B.update(menu);expect(!B.Requested && !B.Running,"queued menus expire after three actual minutes");
expect(B.actor()==bro && bro.m.PerkPoints==1 && data.Notes.len()==1,"timeout preserves the fixture identity, rewards and notes");
print("PASS native batch controller "+checks+" checks\n");
