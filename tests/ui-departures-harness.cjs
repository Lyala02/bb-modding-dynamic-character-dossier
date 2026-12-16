// Actual installed native dismissal helpers; behavior only.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {ctx,probe,fixture,screen,document,pending,vm,root,vanilla,$,dismissal,type,clickOK,request,has,flushTimers,source}=require('./dismissal-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
let f=dismissal();
check(document.activeElement===f.input[0],'native appended reason input receives focus');
check(f.popup.findPopupDialog().attr('aria-modal')==='true'&&f.popup.findPopupDialog().attr('role')==='dialog','native dismissal gains dialog semantics');
check(f.popup.findPopupDialogOkButton().isEnabled(),'optional blank reason allows native confirmation');
clickOK(f);let call=request('onDCDDismissCharacter');
check(call.data.entityId===101&&call.data.dossierUID===19&&call.data.epoch===7&&call.data.reason===''&&!call.data.compensationSelected,'blank reason sends immutable owned identity and uncompensated option');
check(!!f.header.mCurrentPopupDialog&&f.ds.mDCDDismissDraft.sent&&f.ds.mIsPopupOpen&&!f.popup.findPopupDialogOkButton().isEnabled(),'confirmation keeps the owned popup locked until the backend confirms completion');
clickOK(f);check(!has('onDCDDismissCharacter'),'pending native dismissal cannot be submitted twice');
call.callback({Success:true,Committed:true});
check(!f.header.mCurrentPopupDialog&&!f.ds.mDCDDismissDraft&&!f.ds.mIsPopupOpen,'confirmed departure releases native popup lock exactly once');
check(!has('onDismissCharacter'),'owned native callback never separately fires vanilla endpoint');
f=dismissal();const nativeCharacterKey=ctx.CharacterScreenIdentifier.Entity.Character.Key,nativeNameKey=ctx.CharacterScreenIdentifier.Entity.Character.Name;
const unusuallyLongName='<b>'+('Hermann'.repeat(24))+'</b>';f.f.brother[nativeCharacterKey][nativeNameKey]=unusuallyLongName;
let longContent=f.header.createDismissDialogContent(f.popup);
check(longContent.find('.title-label').text()==='Really dismiss '+unusuallyLongName+'?' && longContent.find('.title-label').attr('title')===unusuallyLongName,'owned long dismissal caption preserves the complete name as plain text');
check(longContent.children('.label').text()==='This brother will permanently leave the company and place his current equipment in the stash.' && !longContent.children('.label').text().includes('Hermann'),'complete native-equivalent equipment warning preserves permanence and stays bounded with a modded name');
const nativeTitleKey=ctx.CharacterScreenIdentifier.Entity.Character.Title;
f.f.brother[nativeCharacterKey][nativeTitleKey]='<i>Al-Benali & the Steady</i>';longContent=f.header.createDismissDialogContent(f.popup);
check(longContent.find('.title-label').text()==='Really dismiss '+unusuallyLongName+' <i>Al-Benali & the Steady</i>?' && longContent.find('.title-label').attr('title')===unusuallyLongName+' <i>Al-Benali & the Steady</i>','native title joins the complete literal name');
check(!longContent.find('.title-label').find('b,i').length,'full native identity never becomes caption markup');
check(longContent.find('.dcd-dismiss-reason').children('.text-font-medium').text()==='Reason for dismissal (optional)','reason retains its purpose and optional status');
f.f.brother[nativeCharacterKey].dailyMoneyCost=0;longContent=f.header.createDismissDialogContent(f.popup);
check(longContent.find('.title-label').text()==='Really free '+unusuallyLongName+' <i>Al-Benali & the Steady</i>?','free-brother native dismissal semantics are retained');
for(const [text,accepted] of [['é'.repeat(60),true],['中'.repeat(40),true],['😀'.repeat(30),true],['x'.repeat(120),true],['line\nbreak',false],['bad\u0000',false],['lone\ud800',false],['  ',true]]){
  f=dismissal();type(f,text);check(f.popup.findPopupDialogOkButton().isEnabled()===accepted,'strict optional UTF8 paragraph '+JSON.stringify(text));
  clickOK(f);check(has('onDCDDismissCharacter')===accepted,'native disabled button enforces reason validation');
}
for(const oversized of ['é'.repeat(61),'中'.repeat(41),'😀'.repeat(31),'x'.repeat(121)]){
  f=dismissal();type(f,'Kept text');type(f,oversized);
  check(f.input.val()==='Kept text' && f.popup.findPopupDialogOkButton().isEnabled(),'overflow insertion retains the previous valid paragraph');
  check(f.draft.message.text()==='The reason is too long.' && !has('onDCDDismissCharacter'),'input cap explains overflow without submitting an action');
}
f=dismissal();type(f,'x'.repeat(120));f.input[0].selectionStart=40;f.input[0].selectionEnd=60;
f.input.trigger('paste',{clipboardData:{getData(){return 'é'.repeat(50);}}});
check(f.input.val()==='x'.repeat(40)+'é'.repeat(10)+'x'.repeat(60) && probe.text(f.input.val(),120).Bytes===120,'paste cap budgets selection replacement in UTF8 bytes');
f=dismissal();type(f,'Before');f.input.trigger('compositionstart');type(f,'😀'.repeat(31));
check(f.input.val()==='😀'.repeat(31) && !f.popup.findPopupDialogOkButton().isEnabled(),'IME composition stays intact and cannot be confirmed');
f.input.trigger('compositionend');check(f.input.val()==='Before','completed over-limit IME edit restores the last valid paragraph');
f=dismissal();type(f,'  Recovered — <b>front line</b>.  ');f.popup.find('.compensation-checkbox').iCheck('check');clickOK(f);call=request('onDCDDismissCharacter');
check(call.data.reason==='Recovered — <b>front line</b>.'&&call.data.compensationSelected===true,'punctuation/plain text and native compensation callback preserved');
f=dismissal();f.popup.findPopupDialogCancelButton().trigger('click');
check(!has('onDCDDismissCharacter')&&!f.ds.mDCDDismissDraft&&!f.ds.mIsPopupOpen,'native Cancel discards reason and restores popup state');
for(const transition of ['selection','dossier','epoch','handle','popup','container']){
  f=dismissal();type(f,'Old reason');
  if(transition==='selection')f.ds.mBrothersList[0]=Object.assign({},f.f.brother,{id:102});
  if(transition==='dossier')f.f.brother.dossier=Object.assign({},f.f.dossier);
  if(transition==='epoch')f.f.dossier.PersonalDetails.Epoch++;
  if(transition==='handle')f.ds.mSQHandle='reconnected';
  if(transition==='popup')f.header.mCurrentPopupDialog=null;
  if(transition==='container')f.header.mContainer=$('<div/>').appendTo($(screen));
  clickOK(f);check(!has('onDCDDismissCharacter'),'immutable popup rejects '+transition);
}
for(const key of [13,27]){
  f=dismissal();type(f,'IME reason');f.input.trigger('compositionstart').trigger('keydown',{which:key}).trigger('compositionend').trigger('keyup',{which:key});
  check(!has('onDCDDismissCharacter')&&!!f.header.mCurrentPopupDialog,'IME confirming key release does not confirm/cancel '+key);
}
f=dismissal();f.input.trigger('paste',{clipboardData:{getData(){return 'bad\nparagraph';}}});
check(f.input[0].lastEvent.prevented,'invalid paragraph paste prevented by owned field');
f=dismissal();type(f,'Failure reason');clickOK(f);call=request('onDCDDismissCharacter');call.callback({Success:false,Message:'The campaign changed.'});
check(!!f.header.mCurrentPopupDialog && f.draft.message.text()==='The campaign changed.' && f.popup.findPopupDialogCancelButton().isEnabled() && !f.popup.findPopupDialogOkButton().isEnabled(),'refusal stays readable in the native popup and permits closing without uncertain resubmission');
clickOK(f);check(!has('onDCDDismissCharacter'),'refused native operation never retries from the retained dialog');
f=dismissal();clickOK(f);call=request('onDCDDismissCharacter');f.ds.mSQHandle='other';call.callback({Success:false,Message:'stale'});
check(f.draft.message.text()==='Dismissing…','reconnected handle suppresses an old dismissal response');
const former=JSON.parse(JSON.stringify(fixture().dossier));
Object.assign(former,{Former:true,FormerUID:19,FormerEpoch:7,Kind:'former',OpenToken:1,Departure:{Kind:'dismissed',Day:45,Reason:'<script>plain & quoted</script>'},CurrentUpkeep:{DailyWage:99,DailyProvisions:9}});
const formerPanel=$('<div class="dcd-panel"/>').appendTo($(screen));let owner=ctx.window.DCDView.mount(formerPanel,former,{positions:{},filters:{}});
probe.mode(owner,'overview');
check(formerPanel.find('.dcd-heading').first().text().includes(former.Name),'former full name rendered as text');
check(formerPanel.find('.dcd-departure-reason').text()==='“<script>plain & quoted</script>”','reason is a plain quoted caption');
check(!formerPanel.find('.dcd-upkeep').length&&!former.Death,'former does not display upkeep or need fake Death');
probe.mode(owner,'details','notes');check(!formerPanel.find('.dcd-note-button').length,'frozen former notes have no editing controls');probe.open(owner,'add',null);check(!owner.mDCDNoteDialog,'programmatic note edit blocked for former');
probe.mode(owner,'details','distinctions','killer');check(!formerPanel.find('.dcd-next-rank').length,'frozen former hides future distinction even if supplied');
ctx.Constants={SCREEN_SLIDE_IN_OUT_DELAY:1};ctx.DCDView=ctx.window.DCDView;
vm.runInContext(source('controls/dialog.js'),ctx);vm.runInContext(source('screens/world/world_obituary_screen.js'),ctx);
vm.runInContext(fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/memorial.js'),'utf8'),ctx);
function obituary(rows=[]){
  $(screen).empty();pending.length=0;owner=new ctx.WorldObituaryScreen();owner.mSQHandle='archive';owner.createDIV($(screen));owner.mContainer.show();
  owner.mIsVisible=true;
  owner.loadFromData({Fallen:rows,dcdArchiveEpoch:7});pending.length=0;return owner;
}
function rows(offset,count){return Array.from({length:count},(_,i)=>({UID:1000-offset-i,Name:'Brother '+(offset+i),Title:'the Steady',Day:100,Kills:offset+i,Battles:30,Reason:'Plain <b>reason</b>'}));}
function page(call,total,override={}){return Object.assign({Success:true,Epoch:7,RequestId:call.data.requestId,Offset:call.data.offset,Limit:50,Total:total,Rows:rows(call.data.offset,Math.min(50,Math.max(0,total-call.data.offset)))},override);}
owner=obituary();owner.mDCDFormerTab.trigger('keydown',{which:13});call=request('onDCDQueryFormerPage');
check(call.data.offset===0&&call.data.limit===50&&call.data.epoch===7,'empty Fallen still opens first summary page');
check(!owner.mDCDFormerPrevious.isEnabled()&&!owner.mDCDFormerNext.isEnabled(),'pager locks while page query pending');
check(owner.mDialogContainer.findDialogSubTitle().text()==='','pending first query adds no duplicated former heading or count');
call.callback(page(call,51));check(owner.mDCDFormerList.find('.dcd-former-row').length===50&&!owner.mDCDFormerPrevious.isEnabled()&&owner.mDCDFormerNext.isEnabled(),'50 of 51 rows with accurate pager state');
check(!has('onDCDQueryFormer'),'summary page does not fetch any full record');
owner.mDCDFormerList.trigger('scroll',{top:87});const retained=owner.mDCDFormerList.find('.dcd-former-row').first()[0],opener=owner.mDCDFormerList.find('.dcd-obituary-button').first();
opener.trigger('click');call=request('onDCDQueryFormer');
check(call.data.uid===1000&&call.data.epoch===7,'selected summary alone requests full UID');
const snapshot=Object.assign({},former,{UID:1000,FormerUID:1000,RequestId:call.data.requestId});call.callback(snapshot);
check(!!owner.mDCDMemorialView&&owner.mDCDFormerList.find('.dcd-former-row').first()[0]===retained,'former view preserves selected page DOM');
const ack=request('onDCDMemorialOpened');check(ack.data.kind==='former'&&ack.data.uid===1000&&ack.data.requestId===snapshot.RequestId&&ack.data.openToken===1,'only accepted detail sends exact owned open acknowledgement');
owner.mLeaveButton.trigger('click');check(!owner.mDCDMemorialView&&document.activeElement===opener[0]&&owner.mDCDFormerList.aciScrollBar('container').scrollTop()===87,'Back restores former page, scroll and opener');
owner.mDCDFormerNext.trigger('click');call=request('onDCDQueryFormerPage');check(call.data.offset===50,'next page requests offset50');call.callback(page(call,51));
check(owner.mDCDFormerList.find('.dcd-former-row').length===1&&owner.mDCDFormerPrevious.isEnabled()&&!owner.mDCDFormerNext.isEnabled(),'final partial page and boundaries');
owner.mDCDFormerPrevious.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,51));check(owner.mDCDFormerList.aciScrollBar('container').scrollTop()===87,'page-specific scroll restored after page round trip');
const nativeRow={Name:'Native',TimeWithCompany:3,Battles:1,Kills:2,KilledBy:'Native cause',DCDMemorialUID:19,DCDMemorialEpoch:7};
owner=obituary([nativeRow]);const nativeNode=owner.mListScrollContainer.children()[0];owner.mListContainer.trigger('scroll',{top:35});owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,0));
owner.mDCDFallenTab.trigger('click');check(owner.mListScrollContainer.children()[0]===nativeNode&&owner.mListContainer.aciScrollBar('container').scrollTop()===35,'Fallen native row/index and independent scroll preserved');
for(const transition of ['tab','close','load','hide','destroy','epoch','handle','container','hidden','removed']){
  owner=obituary();owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');
  if(transition==='tab')owner.mDCDFallenTab.trigger('click');
  if(transition==='close')owner.notifyBackendCloseButtonPressed();
  if(transition==='load')owner.loadFromData({Fallen:[],dcdArchiveEpoch:8});
  if(transition==='hide')owner.hide();
  if(transition==='destroy')owner.destroyDIV();
  if(transition==='epoch')owner.mDCDArchiveEpoch=8;
  if(transition==='handle')owner.mSQHandle='new';
  if(transition==='container')owner.mContainer=$('<div/>').appendTo($(screen));
  if(transition==='hidden')owner.mContainer.hide();
  if(transition==='removed')owner.mContainer.remove();
  call.callback(page(call,51));check(!owner.mDCDFormerLoaded,'stale page suppressed after '+transition);
}
for(const wrong of [{Epoch:8},{RequestId:0},{Offset:50},{Limit:51},{Total:-1},{Rows:[rows(0,1)[0],rows(0,1)[0]]}]){
  owner=obituary();owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,51,wrong));
  check(!owner.mDCDFormerLoaded,'malformed page rejected '+JSON.stringify(wrong));
}
for(const transition of ['tab','close','load','hide','destroy','epoch','handle','container']){
  owner=obituary();owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,1));owner.openDCDFormer(1000,7);call=request('onDCDQueryFormer');
  if(transition==='tab')owner.mDCDFallenTab.trigger('click');
  if(transition==='close')owner.notifyBackendCloseButtonPressed();
  if(transition==='load')owner.loadFromData({Fallen:[],dcdArchiveEpoch:8});
  if(transition==='hide')owner.hide();
  if(transition==='destroy')owner.destroyDIV();
  if(transition==='epoch')owner.mDCDArchiveEpoch=8;
  if(transition==='handle')owner.mSQHandle='new';
  if(transition==='container')owner.mContainer=$('<div/>').appendTo($(screen));
  call.callback(Object.assign({},snapshot,{RequestId:call.data.requestId}));
  check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'stale detail never mounts/acknowledges '+transition);
}
for(const wrong of [{Former:false},{Memorial:true},{UID:19},{FormerUID:19},{FormerEpoch:8},{Kind:'fallen'},{RequestId:0},{Departure:{Kind:'death'}},{Departure:{Kind:'dismissed',Day:0}},{PersonalDetails:{Epoch:8}}]){
  owner=obituary();owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,1));owner.openDCDFormer(1000,7);call=request('onDCDQueryFormer');
  call.callback(Object.assign({},snapshot,{RequestId:call.data.requestId},wrong));
  check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'wrong former frozen identity rejected '+JSON.stringify(wrong));
}
owner=obituary();owner.openDCDFormer(1000,7);check(!has('onDCDQueryFormer'),'former detail cannot open from Fallen tab');
owner.mDCDFormerTab.trigger('click');call=request('onDCDQueryFormerPage');call.callback(page(call,1));owner.openDCDMemorial(19,7);check(!has('onDCDMemorialRequest'),'Fallen detail cannot open from Former tab');
owner=obituary();owner.loadFromData({Fallen:[]});pending.length=0;owner.mDCDFormerTab.trigger('click');
check(!has('onDCDQueryFormerPage')&&owner.mDialogContainer.findDialogSubTitle().text()===''&&owner.mDCDFormerPageLabel.text()==='Records unavailable','missing/loading epoch reports unavailable without repeating the subtitle');
check(!owner.mDCDFormerPrevious.isEnabled()&&!owner.mDCDFormerNext.isEnabled()&&owner.mDCDFormerList.find('.dcd-empty').text()==='Records unavailable.','missing/loading epoch locks page controls and explains state briefly');
owner=obituary();owner.mDCDFormerTab.trigger('click');const cancelledPage=request('onDCDQueryFormerPage');owner.hide();
check(!owner.mDCDPagePending,'hiding an archive clears its cancelled page operation');
owner.mContainer.show();owner.mIsVisible=true;pending.length=0;owner.notifyBackendOnShown();call=request('onDCDQueryFormerPage');
cancelledPage.callback(page(cancelledPage,51));check(!owner.mDCDFormerLoaded && owner.mDCDPagePending,'cancelled pre-hide reply cannot replace the new page operation');
call.callback(page(call,51));check(owner.mDCDFormerLoaded && owner.mDCDFormerNext.isEnabled(),'retained archive reopening recovers the first page without a data reload');
owner.mDCDFormerNext.trigger('click');request('onDCDQueryFormerPage');owner.hide();owner.mContainer.show();owner.mIsVisible=true;pending.length=0;owner.notifyBackendOnShown();
check(owner.mDCDFormerNext.isEnabled() && !owner.mDCDPagePending && !has('onDCDQueryFormerPage'),'reopening a loaded archive restores its cached page controls after cancelling a next-page query');
console.log('PASS '+checks+' departure UI checks (actual native dismissal/helper callbacks; geometry and gameplay pending)');
