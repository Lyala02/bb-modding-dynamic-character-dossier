// Real installed native button/input/dialog helpers with production archive UI.
// The shared behavioral DOM adapter does not establish native/browser geometry.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {context:ctx,fixture,document,screen,pending,vm,root,vanilla,$}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
function plain(value){return JSON.parse(JSON.stringify(value));}
const template=plain(fixture().dossier);
ctx.Constants={SCREEN_SLIDE_IN_OUT_DELAY:1};ctx.DCDView=ctx.window.DCDView;
for(const file of ['controls/dialog.js','screens/world/world_obituary_screen.js'])vm.runInContext(fs.readFileSync(path.join(vanilla,file),'utf8'),ctx);
for(const file of ['memorial.js','archive_search.js'])vm.runInContext(fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier',file),'utf8'),ctx);
function request(method){const at=pending.findIndex(call=>call.method===method);assert(at!==-1,'expected '+method);return pending.splice(at,1)[0];}
function has(method){return pending.some(call=>call.method===method);}
function owner(nativeRows=[]){
  $(screen).empty();pending.length=0;const o=new ctx.WorldObituaryScreen();o.mSQHandle='archive';o.createDIV($(screen));o.mContainer.show();o.mIsVisible=true;
  o.loadFromData({Fallen:nativeRows,dcdArchiveEpoch:7,dcdMemorialEpoch:4});pending.length=0;return o;
}
function rows(offset,count){return Array.from({length:count},(_,i)=>({Kind:(offset+i)%2?'fallen':'former',UID:1000+offset+i,HasDossier:true,NativeIndex:null,
  Name:'Brother '+(offset+i),Title:'the Remembered',Day:100-i,Kills:i,Battles:20,Reason:'<b>plain reason</b>',Level:3,ServiceDays:i,ServiceSource:'dossier'}));}
function response(call,total=51,changes={}){return Object.assign({Success:true,Epoch:7,MemorialEpoch:4,RequestId:call.data.requestId,Revision:call.data.revision,
  Query:call.data.query,Scope:call.data.scope,Sort:call.data.sort,Offset:call.data.offset,Limit:50,Total:total,
  Rows:rows(call.data.offset,Math.min(50,Math.max(0,total-call.data.offset))).map(row=>Object.assign(row,{Kind:call.data.scope==='all'?row.Kind:call.data.scope}))},changes);}
function open(o,total=51){o.openDCDArchiveSearch();const call=request('onDCDQueryArchiveSearch');call.callback(response(call,total));pending.length=0;return o;}
function type(o,value){o.mDCDSearchInput.val(value).trigger('input');}
function submit(o){o.mDCDSearchSubmit.trigger('click');return request('onDCDQueryArchiveSearch');}
const native={Name:'Original native',TimeWithCompany:4,Battles:3,Kills:2,KilledBy:'Orc',DCDMemorialUID:19,DCDMemorialEpoch:4};
let o=owner([native]),nativeNode=o.mListScrollContainer.children()[0],nativeNodes=o.mListScrollContainer.children().nodes.slice();
check(o.mDCDSearchEntry.isEnabled()&&!o.mDCDSearchActive,'entry enabled only with ready archive epochs');
open(o);check(o.mDCDSearchActive&&o.mDCDSearchPanel.is(':visible')&&!o.mDCDTabs.is(':visible')&&o.mLeaveButton.find('.label').text()==='Back','one owned search view shares native footer');
check(o.mDCDSearchList.find('.dcd-search-row').length===50&&o.mDCDSearchNext.isEnabled()&&!o.mDCDSearchPrevious.isEnabled(),'first page exact50 global matches');
check(nativeNodes.length===o.mListScrollContainer.children().length&&o.mListScrollContainer.children()[0]===nativeNode,'native Fallen row order and identity remain mounted');
check(!o.mDCDSearchList.find('.dcd-search-reason').length&&o.mDCDSearchList.find('.dcd-archive-name').first().attr('data-dcd-archive-tip')==='true'&&o.mDCDSearchList.find('b').length===0,'reason belongs to native hover without visible row prose or parsed markup');
o.mDCDSearchList.aciScrollBar('container').scrollTop(91);o.mDCDSearchNext.trigger('click');let call=request('onDCDQueryArchiveSearch');
check(call.data.offset===50&&!o.mDCDSearchNext.isEnabled(),'pending page disables navigation');call.callback(response(call));
check(o.mDCDSearchOffset===50&&o.mDCDSearchList.find('.dcd-search-row').length===1&&o.mDCDSearchPrevious.isEnabled()&&!o.mDCDSearchNext.isEnabled(),'last page exact1 match');
o.mDCDSearchPrevious.trigger('click');call=request('onDCDQueryArchiveSearch');call.callback(response(call));check(o.mDCDSearchList.aciScrollBar('container').scrollTop()===91,'previous page restores own scroll');
o.mDCDSearchList.aciScrollBar('container').scrollTop(113);o.closeDCDArchiveSearch();
check(!o.mDCDSearchActive&&o.mDCDTabs.is(':visible')&&o.mLeaveButton.find('.label').text()==='Close'&&document.activeElement===o.mDCDSearchEntry[0],'Back restores native view/footer/focus');
o.openDCDArchiveSearch();check(!has('onDCDQueryArchiveSearch')&&o.mDCDSearchList.aciScrollBar('container').scrollTop()===113,'same-window return preserves loaded results and scroll');

o=owner();o.openDCDArchiveSearch();const old=request('onDCDQueryArchiveSearch');type(o,'  remembered  ');call=submit(o);
old.callback(response(old));check(o.mDCDSearchPending&&!o.mDCDSearchLoaded,'obsolete query does not clear newer pending state');
check(call.data.query==='remembered'&&call.data.revision>old.data.revision,'explicit Search sends normalized text and new revision');call.callback(response(call));
check(o.mDCDSearchLoaded&&o.mDCDSearchQuery==='remembered','latest matching response accepted');
const staleButton=o.mDCDSearchList.find('.dcd-obituary-button').first();type(o,'new query');staleButton.trigger('click');
check(!has('onDCDQueryFormer')&&!has('onDCDMemorialRequest'),'draft edits prevent stale result actions');call=submit(o);call.callback(response(call));staleButton.trigger('click');
check(!has('onDCDQueryFormer')&&!has('onDCDMemorialRequest'),'removed result callbacks cannot select new rows');
o.mDCDSearchScopeButtons.former.trigger('click');call=request('onDCDQueryArchiveSearch');
check(call.data.scope==='former'&&call.data.offset===0&&o.mDCDSearchScopeButtons.former.attr('aria-pressed')==='true','scope restarts global pagination');call.callback(response(call));
o.mDCDSearchSortButton.trigger('click');check(o.mDCDSearchMenu.is(':visible'),'sort opens owned menu');
o.mDCDSearchMenu.find('.dcd-archive-tab').nodes[4]&&$(o.mDCDSearchMenu.find('.dcd-archive-tab').nodes[4]).trigger('click');call=request('onDCDQueryArchiveSearch');
check(call.data.sort==='service'&&o.mDCDSearchSortButton.find('.label').text()==='Sort: Service'&&!o.mDCDSearchMenu.is(':visible'),'service sort submits explicit known choice');call.callback(response(call));

for(const [value,valid] of [['x'.repeat(120),true],['x'.repeat(121),false],['é'.repeat(60),true],['é'.repeat(61),false],['中'.repeat(40),true],['中'.repeat(41),false],['😀'.repeat(30),true],['😀'.repeat(31),false],['bad\nline',false],['\ud800',false],['',true]]){
  o=open(owner());type(o,value);check(o.mDCDSearchSubmit.isEnabled()===valid,'UTF8 query validation '+JSON.stringify(value));
  o.mDCDSearchSubmit.trigger('click');check(has('onDCDQueryArchiveSearch')===valid,'disabled native Search cannot submit '+JSON.stringify(value));
}
o=open(owner());type(o,'Enter');o.mDCDSearchInput.trigger('keydown',{which:13}).trigger('keyup',{which:13});
check(pending.filter(x=>x.method==='onDCDQueryArchiveSearch').length===1,'Enter searches exactly once through owned input');
o=open(owner());type(o,'IME');o.mDCDSearchInput.trigger('compositionstart').trigger('keydown',{which:13,isComposing:true}).trigger('compositionend').trigger('keyup',{which:13});
check(!has('onDCDQueryArchiveSearch')&&o.mDCDSearchActive,'composition confirmation never searches or closes');
o.mDCDSearchInput.trigger('keydown',{which:13}).trigger('keyup',{which:13});check(has('onDCDQueryArchiveSearch'),'next intentional Enter after IME can search');
for(const code of [13,27]){
  o=open(owner());type(o,'Native composition flag');
  o.mDCDSearchInput.trigger('keydown',{which:code,originalEvent:{isComposing:true}}).trigger('keyup',{which:code});
  check(!has('onDCDQueryArchiveSearch')&&o.mDCDSearchActive,'native originalEvent composition blocks search/back '+code);
}
o=open(owner());type(o,'Mouse-confirmed IME');o.mDCDSearchInput.trigger('compositionstart').trigger('compositionend');o.mDCDSearchInput.trigger('keydown',{which:13}).trigger('keyup',{which:13});
check(has('onDCDQueryArchiveSearch'),'IME without a held Enter does not swallow first intentional search');
o=open(owner());type(o,'Unsubmitted draft');o.closeDCDArchiveSearch();pending.length=0;o.openDCDArchiveSearch();
check(!has('onDCDQueryArchiveSearch')&&o.mDCDSearchInput.getInputText()==='Unsubmitted draft'&&!o.mDCDSearchLoaded,'resuming a draft does not apply an older query behind the input');
check(!o.mDCDSearchList.find('.dcd-obituary-button').length&&!o.mDCDSearchNext.isEnabled()&&!o.mDCDSearchPrevious.isEnabled(),'draft results and pagers unavailable until admitted search');
const draftCalls=pending.length;o.mDCDSearchNext.trigger('click');o.requestDCDArchiveSearch(50);check(pending.length===draftCalls,'unsubmitted draft cannot fetch an earlier applied page');
o=open(owner());o.mDCDSearchInput.val('bad\nquery');o.mDCDSearchScopeButtons.former.trigger('click');
check(!has('onDCDQueryArchiveSearch')&&!o.mDCDSearchLoaded&&!o.mDCDSearchList.find('.dcd-search-row').length,'invalid scope change never presents stale rows as the new scope');
o=open(owner());o.mDCDSearchInput.val('bad\nquery');o.mDCDSearchSortButton.trigger('click');$(o.mDCDSearchMenu.find('.dcd-archive-tab').nodes[4]).trigger('click');
check(!has('onDCDQueryArchiveSearch')&&!o.mDCDSearchLoaded&&!o.mDCDSearchList.find('.dcd-search-row').length,'invalid sort change never presents stale rows as the new ordering');

for(const changed of ['epoch','memorial','handle','container','tab','close','hide','destroy','draft']){
  o=owner();o.openDCDArchiveSearch();call=request('onDCDQueryArchiveSearch');
  if(changed==='epoch')o.mDCDArchiveEpoch++;
  if(changed==='memorial')o.mDCDSearchMemorialEpoch++;
  if(changed==='handle')o.mSQHandle='replacement';
  if(changed==='container')o.mContainer=$('<div/>').appendTo($(screen));
  if(changed==='tab')o.selectDCDArchiveTab('fallen');
  if(changed==='close')o.closeDCDArchiveSearch();
  if(changed==='hide')o.hide();
  if(changed==='destroy')o.destroyDIV();
  if(changed==='draft')type(o,'Changed');
  call.callback(response(call));check(!o.mDCDSearchLoaded,'late response rejected after '+changed);
}
for(const changes of [{Epoch:8},{MemorialEpoch:5},{RequestId:999},{Revision:999},{Query:'wrong'},{Scope:'former'},{Sort:'kills'},{Offset:50},{Limit:51},{Total:2},
  {Rows:[Object.assign(rows(0,1)[0],{UID:0})]},{Rows:[Object.assign(rows(0,1)[0],{ServiceDays:-1})]},
  {Rows:[rows(0,1)[0],rows(0,1)[0]],Total:2}]){
  o=owner();o.openDCDArchiveSearch();call=request('onDCDQueryArchiveSearch');call.callback(response(call,51,changes));
  check(!o.mDCDSearchLoaded&&!o.mDCDSearchPending&&!o.mDCDSearchNext.isEnabled(),'malformed reply fails without actionable rows '+JSON.stringify(changes));
}
o=owner();o.openDCDArchiveSearch();call=request('onDCDQueryArchiveSearch');const legacy={Kind:'fallen',UID:null,NativeIndex:0,HasDossier:false,Name:'Old <b>brother</b>',Title:'',Day:4,Reason:'unknown',Kills:1,Battles:2,Level:null,ServiceDays:1,ServiceSource:'native_obituary'};
call.callback(response(call,1,{Rows:[legacy]}));check(!o.mDCDSearchList.find('.dcd-search-unrecorded').length&&!o.mDCDSearchList.find('.dcd-obituary-button').length,'legacy native row has no invented dossier action or repeated warning');

o=open(owner());const scroll=o.mDCDSearchList.aciScrollBar('container');scroll.scrollTop(177);o.mDCDSearchList.find('.dcd-obituary-button').first().trigger('click');call=request('onDCDQueryFormer');
const frozen=Object.assign(plain(template),{UID:1000,Former:true,FormerUID:1000,FormerEpoch:7,Kind:'former',RequestId:call.data.requestId,OpenToken:51,Departure:{Day:100,Kind:'dismissed'}});
call.callback(frozen);check(o.mDCDMemorialView&&o.mDCDSearchActive&&!o.mDCDSearchPanel.is(':visible'),'search opens existing guarded frozen dossier without changing native tab');
check(o.mLeaveButton[0].events.filter(e=>e.name==='keydown.dcd-search').length===0,'frozen dossier owns one keyboard Back handler');
o.mLeaveButton.trigger('keydown',{which:13});check(!o.mDCDMemorialView&&o.mDCDSearchActive&&o.mDCDSearchPanel.is(':visible')&&scroll.scrollTop()===177,'one keyboard Back returns only one level to search with scroll');
check(o.mLeaveButton.find('.label').text()==='Back'&&o.mLeaveButton[0].events.filter(e=>e.name==='keydown.dcd-search').length===1,'search Back label and sole keyboard handler restored');
o.mLeaveButton.trigger('keydown',{which:13});check(!o.mDCDSearchActive&&o.mLeaveButton.find('.label').text()==='Close','second keyboard Back returns to archive without double closing');
o=open(owner());o.mDCDSearchList.find('.dcd-obituary-button').nodes[1]&&$(o.mDCDSearchList.find('.dcd-obituary-button').nodes[1]).trigger('click');call=request('onDCDMemorialRequest');
const fallen=Object.assign(plain(template),{UID:1001,Memorial:true,MemorialUID:1001,MemorialEpoch:4,RequestId:call.data.requestId,OpenToken:52,Death:{Day:100,Kind:'battle',Cause:'Orc'}});
call.callback(fallen);check(!!o.mDCDMemorialView&&o.mDCDTab==='fallen','global search opens exact Fallen UID and memorial epoch');o.closeDCDMemorial();
check(o.mDCDSearchActive&&o.mDCDSearchPanel.is(':visible'),'Fallen Back returns to shared search view');
o=open(owner());o.openDCDFormer(1000,7);call=request('onDCDQueryFormer');type(o,'New');call.callback(Object.assign(plain(frozen),{RequestId:call.data.requestId}));
check(!o.mDCDMemorialView&&!has('onDCDMemorialOpened'),'editing search invalidates earlier selected dossier response');
o=open(owner());o.mDCDSearchInput.trigger('keydown',{which:27});check(!o.mDCDSearchActive,'Escape in plain search backs to archive');
o=open(owner());o.mDCDSearchSortButton.trigger('click');o.mDCDSearchPanel.trigger('keydown',{which:27});check(o.mDCDSearchActive&&!o.mDCDSearchMenu.is(':visible'),'Escape closes sort menu before search');
let menuCalls=pending.filter(x=>x.method==='onDCDArchiveSearchMenu');
check(menuCalls.length===2&&menuCalls[0].data.open===true&&menuCalls[1].data.open===false&&menuCalls[0].data.openID===o.mDCDSearchOpenID&&menuCalls[1].data.menuRevision>menuCalls[0].data.menuRevision,
  'sort menu publishes bounded exact native Back ownership while opening and closing');
o=open(owner());o.mDCDSearchSortButton.trigger('click');o.mDCDSearchInput.trigger('keydown',{which:27}).trigger('keyup',{which:27});
check(o.mDCDSearchActive&&!o.mDCDSearchMenu.is(':visible')&&document.activeElement===o.mDCDSearchSortButton[0],'Escape from query input closes open menu before its search view');
o.mDCDSearchSortButton.trigger('click');
o.closeDCDArchiveSearchMenu({epoch:8,memorialEpoch:4,openID:o.mDCDSearchOpenID,menuRevision:o.mDCDSearchMenuRevision});
o.closeDCDArchiveSearchMenu({epoch:7,memorialEpoch:5,openID:o.mDCDSearchOpenID,menuRevision:o.mDCDSearchMenuRevision});
o.closeDCDArchiveSearchMenu({epoch:7,memorialEpoch:4,openID:o.mDCDSearchOpenID-1,menuRevision:o.mDCDSearchMenuRevision});
check(o.mDCDSearchMenu.is(':visible'),'late native menu Back cannot close a newer campaign or search instance');
o.closeDCDArchiveSearchMenu({epoch:7,memorialEpoch:4,openID:o.mDCDSearchOpenID,menuRevision:o.mDCDSearchMenuRevision});
check(o.mDCDSearchActive&&!o.mDCDSearchMenu.is(':visible')&&document.activeElement===o.mDCDSearchSortButton[0],'exact native Back closes only its menu and returns focus to owned sort control');
o=open(owner());o.mDCDSearchSortButton.trigger('click');
const oldMenuClose={epoch:7,memorialEpoch:4,openID:o.mDCDSearchOpenID,menuRevision:o.mDCDSearchMenuRevision};
o.mDCDSearchSortButton.trigger('click').trigger('click');const newerMenuRevision=o.mDCDSearchMenuRevision;
o.closeDCDArchiveSearchMenu(oldMenuClose);
check(o.mDCDSearchMenu.is(':visible')&&o.mDCDSearchMenuRevision===newerMenuRevision&&newerMenuRevision>oldMenuClose.menuRevision,'delayed native Escape cannot close a reopened sort menu within the same search instance');
for(const revision of [undefined,0,-1,1.5,2147483648,newerMenuRevision-1])o.closeDCDArchiveSearchMenu(Object.assign({},oldMenuClose,{menuRevision:revision}));
check(o.mDCDSearchMenu.is(':visible'),'missing, malformed, overflowing and older menu revision commands do not close current menu');
o.closeDCDArchiveSearchMenu(Object.assign({},oldMenuClose,{menuRevision:newerMenuRevision}));
check(o.mDCDSearchActive&&!o.mDCDSearchMenu.is(':visible'),'current reopened menu retains its own intentional native Back');
o.mDCDSearchMenuRevision=2147483647;o.mDCDSearchSortButton.trigger('click');
check(!o.mDCDSearchMenu.is(':visible')&&o.mDCDSearchMenuRevision===2147483647,'menu transition revision cannot overflow the native signed integer bound');
o.closeDCDArchiveSearch();o.openDCDArchiveSearch();o.mDCDSearchSortButton.trigger('click');
check(o.mDCDSearchMenu.is(':visible')&&o.mDCDSearchMenuRevision===1&&o.mDCDSearchOpenID>oldMenuClose.openID,'new search instance safely restarts its independent bounded menu revision');
o=open(owner());type(o,'Old campaign');o.loadFromData({Fallen:[],dcdArchiveEpoch:8,dcdMemorialEpoch:5});
check(!o.mDCDSearchActive&&!o.mDCDSearchLoaded&&o.mDCDSearchInput.getInputText()===''&&o.mDCDSearchScope==='all'&&o.mDCDSearchSort==='recent','campaign load discards query, filters and loaded results');
o=owner();o.mDCDSearchMemorialEpoch=null;const before=pending.length;o.openDCDArchiveSearch();check(pending.length===before&&!o.mDCDSearchActive,'missing archive epoch prevents querying');
o=open(owner());const removedInput=o.mDCDSearchInput,removedButton=o.mDCDSearchList.find('.dcd-obituary-button').first();o.destroyDIV();pending.length=0;
removedInput.trigger('input').trigger('compositionstart').trigger('compositionend').trigger('keydown',{which:13});removedButton.trigger('click');
check(!has('onDCDQueryArchiveSearch')&&!has('onDCDQueryFormer')&&!o.mDCDSearchLoaded&&o.mDCDSearchInput===null,'destroy releases UI references and stale input/results cannot act');

const css=fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/archive_search.css'),'utf8');
function searchRule(name){
  const found=css.match(new RegExp('\\.world-obituary-screen \\.'+name+'\\s*\\{([^}]*)\\}'));
  assert(found,'search layout rule '+name);
  return found[1];
}
function length(rule,property){
  const found=rule.match(new RegExp('(?:^|;)\\s*'+property+':\\s*(\\d*\\.?\\d+)rem\\s*;'));
  assert(found,'explicit rem budget for '+property+' in '+rule);
  return Number(found[1]);
}
const query=searchRule('dcd-search-query-row'),options=searchRule('dcd-search-options');
const list=searchRule('dcd-search-list-layout'),pager=searchRule('dcd-search-pager');
for(const name of ['dcd-search-panel','dcd-search-list-layout','dcd-search-pager'])check(searchRule(name).includes('position: absolute;'),'search host retains native anchoring '+name);
check(length(query,'top')+length(query,'height')<length(options,'top'),'query row leaves clearance above search options');
check(length(options,'top')+length(options,'height')<length(list,'top'),'options leave clearance above results');
check(length(list,'bottom')>length(pager,'bottom')+length(pager,'height'),'results remain clear of the pager');
check(length(pager,'height')===4.3,'pager fits the native height of its buttons');
for(const expected of ['-webkit-box-sizing: border-box;','text-overflow: ellipsis;'])check(css.includes(expected),'preventive source budget '+expected);
check(!/\.l-row|\.table-header|\.l-leave-button|\.l-button-bar/.test(css),'search CSS never shifts native rows or footer');
console.log('PASS '+checks+' archive search UI checks');
