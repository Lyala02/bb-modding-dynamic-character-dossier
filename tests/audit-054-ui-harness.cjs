// Adversarial supplement using installed native helpers and the actual iCheck
// plugin. The shared behavioral DOM adapter does not measure browser geometry.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {ctx,probe,fixture,screen,document,pending,vm,root,vanilla,$,dismissal,type,clickOK,request,has,flushTimers}=require('./dismissal-fixture.cjs').create();
const proto=$.fn,originalIs=proto.is,originalDollar=$;
function compound(node,selector){
  const match=selector.match(/^(\w+)\[([^=]+)="([^"]*)"\]$/);
  return !!match&&node.tag===match[1]&&node.attrs[match[2]]===match[3];
}
proto.is=function(selector){
  if(selector.indexOf('[')!==-1)return this.nodes.some(node=>selector.split(',').some(part=>compound(node,part.trim())));
  return originalIs.call(this,selector);
};
proto.wrap=function(html){return this.each(function(){const node=$(this),wrapper=$(html);node.before(wrapper);wrapper.append(node);});};
function nativeDollar(value){
  if(typeof value==='string'&&/^\w+\[/.test(value)){
    const tag=value.slice(0,value.indexOf('['));
    return new proto.constructor($(document).find(tag).nodes.filter(node=>compound(node,value)));
  }
  const result=originalDollar(value);
  if(typeof value==='string'&&value[0]==='<')result.each(function(){
    for(const key of ['type','id','name'])if(key in this.attrs)this[key]=this.attrs[key];
  });
  return result;
}
Object.assign(nativeDollar,$);
nativeDollar.extend=function(target,...sources){return Object.assign(target,...sources);};
ctx.$=ctx.jQuery=ctx.window.jQuery=nativeDollar;ctx.navigator={userAgent:'Windows desktop'};
const plugin=path.join(vanilla,'extern/iCheck/icheck.min.js');
assert(fs.existsSync(plugin),'prepare the installed native iCheck reference');
vm.runInContext(fs.readFileSync(plugin,'utf8'),ctx);
let checks=0,failures=[];
function check(value,label){checks++;if(!value)failures.push(label);}
function plain(value){return JSON.parse(JSON.stringify(value));}
function ownedCalls(method){return pending.filter(call=>call.method===method);}

let f=dismissal();
let compensation=f.popup.find('.compensation-checkbox'),toggles=0;
compensation.on('ifToggled.audit',()=>toggles++);
check(compensation[0].events.some(event=>event.name==='keydown.i'),'actual installed iCheck owns keyboard events');
compensation.trigger('keydown',{which:32,keyCode:32});
check(compensation.prop('checked')===true&&f.header.mPayDismissalWage===true&&toggles===1,'Space selects native compensation exactly once');
compensation.trigger('keyup',{which:32,keyCode:32});
check(compensation.prop('checked')===true&&toggles===1,'Space release does not toggle again');
clickOK(f);let call=request('onDCDDismissCharacter');
check(call.data.compensationSelected===true,'native keyboard compensation reaches the owned request');
f=dismissal();compensation=f.popup.find('.compensation-checkbox');
compensation.trigger('keydown',{which:32,keyCode:32}).trigger('keyup',{which:32,keyCode:32})
  .trigger('keydown',{which:32,keyCode:32}).trigger('keyup',{which:32,keyCode:32});
check(compensation.prop('checked')===false&&!f.header.mPayDismissalWage,'two intentional presses deselect native compensation');
f=dismissal();f.popup.find('.compensation-checkbox').iCheck('check');
check(f.popup.find('.compensation-checkbox').prop('checked')===true&&f.header.mPayDismissalWage===true,'native iCheck method still drives compensation callbacks');
f=dismissal();document.activeElement=screen;f.popup.trigger('keydown',{which:9,keyCode:9,shiftKey:true});
check(document.activeElement===f.popup.findPopupDialogCancelButton()[0],'Shift Tab from outside the dialog starts at Cancel');
f=dismissal(true);f.popup.findPopupDialogCancelButton().trigger('click');flushTimers();
check(!f.header.mCurrentPopupDialog&&!f.ds.mDCDDismissDraft&&!has('onDCDDismissCharacter'),'deferred autofocus cannot revive cancelled native popup');
for(const key of [13,27]){
  f=dismissal();type(f,'Composed reason');
  f.input.trigger('compositionstart').trigger('keydown',{which:key,keyCode:key}).trigger('compositionend').trigger('keyup',{which:key,keyCode:key});
  check(!has('onDCDDismissCharacter')&&!!f.header.mCurrentPopupDialog,'IME key release keeps dismissal alive '+key);
}
for(const [value,valid] of [['я'.repeat(60),true],['я'.repeat(60)+'a',false],['😀'.repeat(30),true],['😀'.repeat(30)+'a',false],['\u2003\u00a0',true],['bad\u2029paragraph',false]]){
  f=dismissal();type(f,value);clickOK(f);
  const capped=Buffer.byteLength(value,'utf8')>120;
  if(capped)check(f.input.val()==='' && has('onDCDDismissCharacter') && request('onDCDDismissCharacter').data.reason==='',
    'native iCheck rejects an overflowing edit and preserves the previous valid reason '+JSON.stringify(value));
  else check(has('onDCDDismissCharacter')===valid,'native iCheck popup preserves UTF8/paragraph guard '+JSON.stringify(value));
}
for(const transition of ['reset','disconnect','screenhide','headerdestroy']){
  f=dismissal(true);const heldInput=f.input,heldPopup=f.popup;
  if(transition==='reset')f.ds.reset();
  if(transition==='disconnect')f.ds.onDisconnection();
  if(transition==='screenhide')ctx.CharacterScreen.prototype.hide.call({mDataSource:f.ds});
  if(transition==='headerdestroy'){
    for(const name of ['mPortraitContainer','mNameContainer','mLevelContainer','mXPProgressbar'])f.header[name]=$('<div/>');
    ctx.CharacterScreenLeftPanelHeaderModule.prototype.destroyDIV.call(f.header);
  }
  heldInput.trigger('input').trigger('keyup',{which:13,keyCode:13});flushTimers();
  check(!f.ds.mDCDDismissDraft&&!f.ds.mDCDDismissOperation&&!f.ds.mIsPopupOpen&&!f.header.mCurrentPopupDialog&&!heldPopup.is(':visible')&&!has('onDCDDismissCharacter'),
    'native '+transition+' releases owned popup/lock and stale input or autofocus cannot submit');
}
f=dismissal();clickOK(f);call=request('onDCDDismissCharacter');f.ds.mSQHandle='replacement';call.callback({Success:false,Message:'obsolete'});
check(!f.ds.mDCDDismissOperation&&!f.header.mContainer.find('.dcd-dismiss-notice').length,'discarded late dismissal response releases its retained operation');
f=dismissal();clickOK(f);call=request('onDCDDismissCharacter');f.ds.reset();call.callback({Success:false,Message:'obsolete'});
check(!f.ds.mDCDDismissOperation&&!f.header.mContainer.find('.dcd-dismiss-notice').length,'native reset cancels an already sent operation without a stale notice');

ctx.Constants={SCREEN_SLIDE_IN_OUT_DELAY:1};ctx.DCDView=ctx.window.DCDView;
for(const file of ['controls/dialog.js','screens/world/world_obituary_screen.js'])vm.runInContext(fs.readFileSync(path.join(vanilla,file),'utf8'),ctx);
vm.runInContext(fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/memorial.js'),'utf8'),ctx);
let owner;
function obituary(nativeRows=[]){
  $(screen).empty();pending.length=0;owner=new ctx.WorldObituaryScreen();owner.mSQHandle='archive';owner.createDIV($(screen));owner.mContainer.show();
  owner.mIsVisible=true;
  owner.loadFromData({Fallen:nativeRows,dcdArchiveEpoch:7});pending.length=0;return owner;
}
function rows(offset,count){return Array.from({length:count},(_,index)=>({UID:1000+offset+index,Name:'Brother '+(offset+index),Title:'the Steady',Day:100,Kills:index,Battles:30,Reason:'Plain reason'}));}
function page(call,total,overrides={}){return Object.assign({Success:true,Epoch:7,RequestId:call.data.requestId,Offset:call.data.offset,Limit:50,Total:total,
  Rows:rows(call.data.offset,Math.min(50,Math.max(0,total-call.data.offset)))},overrides);}
// fixture() clears the shared screen. Preserve its detached snapshot once.
const template=plain(fixture().dossier);
function formerSnapshot(call,token=1){return Object.assign(plain(template),{UID:call.data.uid,FormerUID:call.data.uid,Former:true,FormerEpoch:7,Kind:'former',
  OpenToken:token,RequestId:call.data.requestId,Departure:{Kind:'dismissed',Day:100}});}
function loadFormer(total=51){owner=obituary();owner.selectDCDArchiveTab('former');call=request('onDCDQueryFormerPage');call.callback(page(call,total));return owner;}
owner=loadFormer();owner.requestDCDFormerPage(50);const latePage=request('onDCDQueryFormerPage');owner.openDCDFormer(1000,7);
check(!has('onDCDQueryFormer'),'old page Dossier cannot open while a summary page is pending');
if(has('onDCDQueryFormer')){call=request('onDCDQueryFormer');call.callback(formerSnapshot(call));}
latePage.callback(page(latePage,51));
check(!owner.mDCDMemorialView,'page completion cannot expose the index over a mounted frozen dossier');
owner=loadFormer();owner.openDCDFormer(1000,7);const lateDetail=request('onDCDQueryFormer');owner.requestDCDFormerPage(50);call=request('onDCDQueryFormerPage');
lateDetail.callback(formerSnapshot(lateDetail));
check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'changing page cancels an earlier selected-record request');call.callback(page(call,51));
owner=loadFormer(1);owner.openDCDFormer(1000,7);call=request('onDCDQueryFormer');call.callback(formerSnapshot(call,91));
const ack=request('onDCDMemorialOpened');
check(ack.data.openToken===91&&owner.mDCDOpenIdentity&&owner.mDCDOpenIdentity.payload.openToken===91,'mounted identity acknowledges the exact owned open token');
pending.length=0;owner.requestDCDFormerPage(0);
check(!has('onDCDQueryFormerPage')&&!!owner.mDCDMemorialView,'mounted frozen dossier cannot start hidden paging');
owner.closeDCDMemorial();const closing=ownedCalls('onDCDMemorialClosed');
check(closing.length===1&&closing[0].data&&closing[0].data.openToken===91&&closing[0].data.kind==='former'&&!owner.mDCDOpenIdentity,'Back closes only its captured mounted identity');
pending.length=0;owner.closeDCDMemorial();check(!has('onDCDMemorialClosed'),'unmounted/pending cleanup emits no unowned close');
owner=loadFormer(1);owner.openDCDFormer(1000,7);call=request('onDCDQueryFormer');call.callback(formerSnapshot(call,92));pending.length=0;owner.mSQHandle='replacement';owner.closeDCDMemorial();
check(!has('onDCDMemorialClosed'),'obsolete mounted handle cannot close a replacement native connection');
owner=loadFormer(1);owner.openDCDFormer(1000,7);call=request('onDCDQueryFormer');const missingToken=formerSnapshot(call);delete missingToken.OpenToken;call.callback(missingToken);
check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'selected dossier without an owned open token does not mount');

const nativeRow={Name:'Native',TimeWithCompany:3,Battles:1,Kills:2,KilledBy:'Native cause',DCDMemorialUID:19,DCDMemorialEpoch:3};
owner=obituary([nativeRow]);owner.openDCDMemorial(19,3);call=request('onDCDMemorialRequest');owner.mDCDArchiveEpoch=8;
const fallen=Object.assign(plain(template),{Memorial:true,MemorialUID:19,MemorialEpoch:3,Death:{Kind:'event',Day:100},RequestId:call.data.requestId,OpenToken:93});call.callback(fallen);
check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'Fallen reply cannot mount after campaign epoch changed with the same MemorialEpoch');
owner=obituary([nativeRow]);owner.openDCDMemorial(19,3);call=request('onDCDMemorialRequest');const wrongCampaign=Object.assign(plain(fallen),{RequestId:call.data.requestId});wrongCampaign.PersonalDetails.Epoch=8;call.callback(wrongCampaign);
check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'Fallen DTO personal epoch must match the current campaign');
owner=obituary([nativeRow]);owner.openDCDMemorial(19,3);call=request('onDCDMemorialRequest');call.callback(Object.assign(plain(fallen),{RequestId:call.data.requestId+1}));
check(!owner.mDCDMemorialView&&!has('onDCDMemorialOpened'),'Fallen request echo must identify the exact selected reply');
owner=obituary([nativeRow]);owner.mIsVisible=false;owner.openDCDMemorial(19,3);owner.selectDCDArchiveTab('former');
check(!has('onDCDMemorialRequest')&&!has('onDCDQueryFormerPage'),'visible animation container cannot query before native screen is shown');
owner.mIsVisible=true;owner.notifyBackendOnShown();
check(pending.length===2&&pending[0].method==='onScreenShown'&&pending[1].method==='onDCDQueryFormerPage','deferred Former page follows the original native shown notification');
call=request('onDCDQueryFormerPage');call.callback(page(call,1));
check(owner.mDCDFormerLoaded&&owner.mDCDFormerList.find('.dcd-former-row').length===1,'Former selection during slide-in becomes available after native shown');
owner=loadFormer(1);owner.hide();pending.length=0;owner.mIsVisible=true;owner.mContainer.show();owner.openDCDFormer(1000,7);owner.requestDCDFormerPage(0);
check(!has('onDCDQueryFormer')&&!has('onDCDQueryFormerPage'),'hide-in-progress blocks new queries even while native visibility is still true');
owner=loadFormer(1);const list=owner.mDCDFormerList,epoch=owner.mDCDArchiveEpoch;owner.loadFromData(null);
check(owner.mDCDArchiveEpoch===epoch&&owner.mDCDFormerLoaded&&owner.mDCDFormerList===list&&list.find('.dcd-former-row').length===1,'native null load remains a no-op instead of invalidating Former history');
owner=loadFormer(0);check(!owner.mDCDFormerPrevious.isEnabled()&&!owner.mDCDFormerNext.isEnabled()&&owner.mDCDFormerPageLabel.text()===''&&owner.mDCDFormerPanel.text().includes('No former brothers.'),'empty archive has no page navigation');
owner=loadFormer(0);owner.requestDCDFormerPage(50);call=request('onDCDQueryFormerPage');call.callback(page(call,0));
check(owner.mDCDFormerOffset===0&&!owner.mDCDFormerPrevious.isEnabled(),'empty page normalizes an obsolete positive offset');
owner=loadFormer(2147483647);check(owner.mDCDFormerNext.isEnabled()&&owner.mDCDFormerList.find('.dcd-former-row').length===50,'maximum bounded total still requests only fifty summaries');
for(const corrupt of [null,{Success:false},{Total:1},{Rows:[{UID:0}],Total:1}]){
  owner=loadFormer();const staleRow=owner.mDCDFormerList.find('.dcd-obituary-button').first();
  owner.requestDCDFormerPage(50);call=request('onDCDQueryFormerPage');
  check(!staleRow.isEnabled(),'pending Former pagination disables existing row actions');
  call.callback(corrupt===null?null:Object.assign(page(call,51),corrupt));
  check(!owner.mDCDFormerLoaded&&owner.mDCDFormerTotal===0&&owner.mDCDFormerOffset===0&&owner.mDCDFormerList.find('.dcd-former-row').length===0,
    'failed Former page clears stale actionable results '+JSON.stringify(corrupt));
  check(!owner.mDCDFormerPrevious.isEnabled()&&!owner.mDCDFormerNext.isEnabled(),'failed Former page disables both page controls');
  pending.length=0;staleRow.trigger('click');owner.openDCDFormer(1000,7);
  check(!has('onDCDQueryFormer'),'failed/removed Former rows cannot select records');
  owner.selectDCDArchiveTab('fallen');owner.selectDCDArchiveTab('former');call=request('onDCDQueryFormerPage');call.callback(page(call,1));
  check(owner.mDCDFormerLoaded&&owner.mDCDFormerList.find('.dcd-former-row').length===1,'tab retry recovers an admitted Former page');
}
owner=loadFormer();const detachedFormer=owner.mDCDFormerList.find('.dcd-obituary-button').first();
owner.requestDCDFormerPage(50);call=request('onDCDQueryFormerPage');call.callback(page(call,51));pending.length=0;detachedFormer.trigger('click');
check(!has('onDCDQueryFormer'),'detached Former row from prior admitted page cannot act on a later page');
owner=loadFormer(1);owner.destroyDIV();
check(!owner.mDCDFormerPrevious&&!owner.mDCDFormerNext&&!owner.mDCDFormerTab&&!owner.mDCDFallenTab&&!owner.mDCDOpenIdentity,'destroy releases owned archive controls and mounted identity');

if(failures.length){console.error(failures.map(value=>'FAIL '+value).join('\n'));throw new Error(failures.length+' adversarial UI regressions');}
console.log('PASS '+checks+' adversarial UI checks (installed iCheck/native helpers; compiled gameplay and geometry pending)');
