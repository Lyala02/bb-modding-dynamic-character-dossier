// Personal actions using native controls and a deterministic DOM facade.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {context,probe,fixture,$,Node,screen,document,documentNode,windowNode,pending,RightPanel,CharacterScreen,originals,vm,root,vanilla,response,modalFor,type,save}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
check(probe.text('  Good, brave — and loyal.  ',240).Text==='Good, brave — and loyal.','punctuation and trimming accepted');
for(const text of ['', '  ', 'line\nbreak','line\rbreak','bad\tcontrol','bad\u007fcontrol','bad\u0085control','bad\u2028line','bad\u2029line','lone\ud800','lone\udc00'])check(!!probe.text(text,240).Error,'invalid paragraph rejected '+JSON.stringify(text));
check(probe.text('é'.repeat(120),240).Bytes===240 && !!probe.text('é'.repeat(121),240).Error,'two-byte exact boundary');
check(probe.text('中'.repeat(80),240).Bytes===240 && !!probe.text('中'.repeat(81),240).Error,'three-byte exact boundary');
check(probe.text('🛡'.repeat(60),240).Bytes===240 && !!probe.text('🛡'.repeat(61),240).Error,'surrogate-pair exact boundary');
check(probe.text('<img onerror="bad()"> [b]plain[/b] & loyal',240).Text.indexOf('<img')===0,'markup remains an ordinary plain-text string');
function notes(f){probe.mode(f.owner,'chronicle');f.owner.mDCDFilters[f.dossier.UID]='notes';probe.render(f.owner);}
let f=fixture();check(f.owner.mDCDPage==='milestones'&&f.owner.mDCDPanel.find('.dcd-page-button').length===3,'Milestones has three direct pages');
check(f.owner.mDCDList===null&&f.owner.mDCDPanel.find('.dcd-medal').length===1,'highest earned family badge fits without scrolling');
check(f.dossier.MilestoneList.length===2&&f.owner.mDCDPanel.find('[data-milestone="killer"]')[0].tooltipData.milestoneId==='killer','earlier earned facts remain and current badge binds authoritative native rules');
probe.mode(f.owner,'chronicle');f.owner.mDCDList.trigger('scroll',{top:91});probe.mode(f.owner,'milestones');
f.owner.mDCDPanel.find('[data-distinction-choice="killer"]').trigger('click');
check(probe.state(f.owner,f.dossier).milestone==='killer'&&f.owner.mDCDList===null&&f.owner.mDCDPanel.find('.dcd-milestone-actions').length===1,'current badge drives one stable action area');
probe.mode(f.owner,'chronicle');check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===91,'Chronicle keeps its saved position through fixed-page visits');
probe.mode(f.owner,'milestones');f.owner.mDCDPanel.find('[data-milestone="killer"]').trigger('keydown',{which:13});check(probe.state(f.owner,f.dossier).milestone==='killer','Enter inspects the current badge');
probe.mode(f.owner,'overview');check(f.owner.mDCDPanel.find('[data-record="best_battle"]').text().includes('7 kills')&&f.owner.mDCDPanel.find('[data-personal-stat="survivals"]').text().includes('2'),'Record retains persistent best and additional statistics');
check(f.owner.mDCDPanel.find('[data-record="best_battle"]')[0].tooltipData.detailId==='best_battle'&&f.owner.mDCDPanel.find('[data-personal-stat="survivals"]')[0].tooltipData.detailId==='stat:survivals','full dates/outcomes and rescue meaning remain authoritative hover requests');
f.dossier.PersonalDetails.BestBattle.Source='legacy_history';probe.render(f.owner);check(f.owner.mDCDPanel.text().indexOf('tracking')===-1&&f.owner.mDCDList===null,'fixed Record keeps visible statistics without developer coverage copy');
notes(f);check(f.owner.mDCDPanel.find('.dcd-captain-note').length===1,'dated Captain notes are visible on Chronicle');
let modal=modalFor(f);check(modal && f.ds.mIsPopupOpen && f.ds.notifications[0]===true,'native modal lock engaged');
check(modal.element.find('.dcd-note-brother').text().indexOf('<b>Hermann')===0 && modal.element.find('b').length===0,'native modal user name rendered as text');
check(!modal.input[0].events.some(e=>e.name==='keydown.input' || e.name==='keyup.input') && modal.input[0].events.some(e=>e.name==='keyup.dcd-note'),'only own native editing handlers replaced');
modal.input.trigger('keydown',{which:190});check(!modal.input[0].lastEvent.prevented,'period key is accepted');
type(modal,"Steady, loyal; don't forget him.");check(modal.element.findPopupDialogOkButton().isEnabled(),'ordinary punctuation enables native Save');
modal.input.focus();modal.element.trigger('keydown',{which:9});check(document.activeElement===modal.element.findPopupDialogOkButton()[0],'Tab stays within native note modal');modal.element.trigger('keydown',{which:9,shiftKey:true});check(document.activeElement===modal.input[0],'Shift Tab returns to note input');
modal.input.trigger('paste',{originalEvent:{clipboardData:{getData(){return 'two\nlines';}}}});check(modal.input[0].lastEvent.prevented && modal.message.text().indexOf('single paragraph')!==-1,'multiline paste rejected without replacing draft');
modal.input.trigger('paste',{originalEvent:{clipboardData:{getData(){return 'é, & 🛡';}}}});check(!modal.input[0].lastEvent.prevented,'valid Unicode paste accepted');
type(modal,'中'.repeat(81));check(!modal.element.findPopupDialogOkButton().isEnabled(),'Unicode byte limit disables Save');
type(modal,'Held the line.');modal.input.focus().trigger('compositionstart');modal.input.trigger('keyup',{which:13});check(pending.length===0 && document.activeElement===modal.input[0] && !modal.element.findPopupDialogOkButton().isEnabled(),'IME composition Enter cannot submit or blur field');modal.input.trigger('compositionend');
modal.input.trigger('keyup',{which:13});let call=pending.pop();check(call && call.method==='onDCDPersonalAction' && call.handle==='character-handle','scoped native input Enter invokes agreed bridge');
check(JSON.stringify(call.data)===JSON.stringify({action:'add',entityId:101,dossierUID:19,epoch:7,revision:2,text:'Held the line.'}),'request identity and CAS captured at dialog open');
check(!modal.element.findPopupDialogCancelButton().isEnabled(),'Save confirmation cannot be cancelled after submission');
check(document.activeElement===modal.element.findPopupDialog()[0],'pending save keeps focus in modal after disabling its input');modal.element.trigger('keydown',{which:9});check(modal.element[0].lastEvent.prevented && document.activeElement===modal.element.findPopupDialog()[0],'pending Tab cannot reach controls beneath modal');
probe.submit(f.owner,modal);check(pending.length===0,'duplicate Save prevented while awaiting native callback');
const inventory=f.brother.inventory;call.callback(response(f));check(f.brother.inventory===inventory && f.brother.nativeMarker==='must survive' && f.brother.dossier.PersonalDetails.NotesRevision===3,'successful callback updates only additive dossier projection');
check(!f.owner.mDCDNoteDialog && !f.ds.mIsPopupOpen && $('.popup-dialog').length===0,'successful native dialog cleanup');
f=fixture();modal=modalFor(f,'edit');check(modal.input.getInputText()==='Held the line.','native edit field explicitly prefilled');type(modal,'Brave <b>brother</b>.');call=save(modal);check(call.data.action==='edit' && call.data.noteId===4 && call.data.text==='Brave <b>brother</b>.','edit pins stable noteID and plain text');call.callback({Success:false,Message:'Note changed; reopen it.'});check(!modal.pending && modal.message.text()==='Note changed; reopen it.' && modal.input.attr('disabled')===undefined,'backend rejection preserves editable draft');
modal.element.findPopupDialogCancelButton().trigger('click');check(!f.owner.mDCDNoteDialog && !f.ds.mIsPopupOpen,'native Cancel discards uncommitted draft');
f=fixture();modal=modalFor(f,'delete');check(modal.input===null && modal.element.find('.dcd-note-preview').text()==='Held the line.','delete has explicit native confirmation and full note preview');call=save(modal);check(call.data.action==='delete' && call.data.noteId===4 && !('text' in call.data),'delete mutation carries no replacement text');call.callback(response(f));
f=fixture();modal=modalFor(f);type(modal,'An unsaved memory');$(document).trigger('keyup',{which:27});check(!f.owner.mDCDNoteDialog && pending.length===0,'native Escape discards draft without mutation');
f=fixture();f.ds.mIsPopupOpen=true;modalFor(f);check(!f.owner.mDCDNoteDialog,'existing native modal prevents overlapping helper namespaces');
f=fixture();f.dossier.PersonalDetails.Notes=Array.from({length:12},(_,i)=>({ID:i+1,Day:1,Text:'Note',EditedDay:null}));modalFor(f);check(!f.owner.mDCDNoteDialog,'retained note limit blocks add');
for(const action of ['add','edit','delete']){f=fixture(true);modalFor(f,action);check(!f.owner.mDCDNoteDialog && pending.length===0,'memorial rejects '+action);}
f=fixture(true);notes(f);check(f.owner.mDCDPanel.find('.dcd-note-actions').length===0 && f.owner.mDCDPanel.find('.dcd-note-add-slot').length===0 && f.owner.mDCDPanel.text().indexOf('Held the line.')!==-1,'frozen memorial notes have no mutation controls');context.window.DCDView.destroy(f.owner);check(f.owner.mDCDPanel.children().length===0,'shared memorial host tears down');
f=fixture(true);f.dossier.PersonalDetails.Stats.push({ID:'arena',Name:'Arena victories',Value:null,Coverage:'Earlier tally not recorded.'});delete f.dossier.PersonalDetails.Families[0].NextID;
probe.mode(f.owner,'overview');check(f.owner.mDCDPanel.find('[data-personal-stat="arena"]').find('.dcd-counter-value').text()==='—','legacy memorial missing arena value remains unknown');
probe.mode(f.owner,'milestones','killer');check(f.owner.mDCDPanel.text().indexOf('All distinctions')===-1 && f.owner.mDCDPanel.find('.dcd-next-rank').length===0,'frozen incomplete family reveals no future rank and no false completion');
f=fixture();f.dossier.PersonalDetails.Families[0].Value=null;probe.mode(f.owner,'milestones','killer');check(!f.owner.mDCDPanel.find('.dcd-next-rank').length&&f.dossier.PersonalDetails.Families[0].Value===null,'unknown live progress not rendered as zero');
f=fixture();f.dossier.PersonalDetails.BestBattle={Kills:8,Day:null,Fatal:true,Source:'legacy_history',Outcome:'unknown',Encounter:'<img> an old battle'};probe.mode(f.owner,'overview');
check(f.owner.mDCDPanel.find('[data-record="best_battle"]').text().includes('8 kills')&&f.owner.mDCDPanel.find('[data-record="best_battle"]')[0].tooltipData.detailId==='best_battle'&&f.dossier.PersonalDetails.BestBattle.Day===null&&f.dossier.PersonalDetails.BestBattle.Fatal===true&&f.dossier.PersonalDetails.BestBattle.Outcome==='unknown','fatal legacy record remains plain and dates/outcome explicit');
f=fixture();probe.mode(f.owner,'milestones');f.owner.mDCDPanel.find('[data-milestone="killer"]').trigger('keydown',{which:32});check(probe.state(f.owner,f.dossier).mode==='milestones' && probe.state(f.owner,f.dossier).milestone==='killer','Space selects a medal without navigation');
f.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('keydown',{which:13});f.owner.mDCDPanel.find('[data-filter="notes"]').trigger('keydown',{which:13});f.owner.mDCDPanel.find('.dcd-note-add-slot').children('.dcd-note-button').trigger('keydown',{which:13});check(!!f.owner.mDCDNoteDialog,'native Add note reachable with keyboard');probe.close(f.owner);
f=fixture();modal=modalFor(f);type(modal,'[b]literal[/b] <img> & brave');call=save(modal);call.callback({Success:true});check(f.brother.dossier===f.dossier && modal.message.text().indexOf('could not be saved')!==-1,'success without authoritative dossier does not replace actor');probe.close(f.owner);
f=fixture();modal=modalFor(f);type(modal,'Another note');call=save(modal);const wrong=response(f);wrong.Dossier.UID=999;call.callback(wrong);check(f.brother.dossier===f.dossier && !f.owner.mDCDNoteDialog,'wrong UID response fails closed');
f=fixture();modal=modalFor(f);type(modal,'Another note');call=save(modal);const wrongEpoch=response(f);wrongEpoch.Dossier.PersonalDetails.Epoch=8;call.callback(wrongEpoch);check(f.brother.dossier===f.dossier && !f.owner.mDCDNoteDialog,'wrong epoch response fails closed');
f=fixture();modal=modalFor(f,'edit');call=save(modal);const unchanged=JSON.parse(JSON.stringify(f.dossier));call.callback({Success:true,Message:'No changes to save.',Dossier:unchanged});check(!f.owner.mDCDNoteDialog && !f.ds.mIsPopupOpen && f.brother.dossier===unchanged,'valid no-op edit closes confirmation without incrementing revision');
const transitions={
  inventory(f){RightPanel.prototype.switchToInventory.call(f.owner);},perks(f){RightPanel.prototype.switchToPerks.call(f.owner);},
  screenhide(f){CharacterScreen.prototype.hide.call({mRightPanelModule:f.owner});},unregister(f){RightPanel.prototype.unregisterModules.call(f.owner);},
  render(f){probe.render(f.owner);},selection(f){f.ds.brother={id:102,dossier:{UID:20,PersonalDetails:{Epoch:7,NotesRevision:2}}};},
  epoch(f){f.dossier.PersonalDetails.Epoch++;},hidden(f){f.owner.mDCDPanel.hide();},removed(f){f.owner.mDCDPanel.remove();},
  handle(f){f.ds.mSQHandle='new-character';},newerRevision(f){f.dossier.PersonalDetails.NotesRevision=9;}
};
for(const success of [true,false])for(const action of ['add','edit','delete'])for(const name of Object.keys(transitions)){
  f=fixture();modal=modalFor(f,action);if(modal.input)type(modal,'Remember this.');call=save(modal);const old=f.brother.dossier,reply=response(f);reply.Success=success;if(!success)reply.RefreshRequired=true;transitions[name](f);call.callback(reply);
  check(f.brother.dossier===old,'late '+(success?'success':'conflict')+' '+action+' reply ignored after '+name);
  probe.close(f.owner);
}
f=fixture();modal=modalFor(f);type(modal,'Earlier draft');call=save(modal);const oldCall=call;probe.close(f.owner);modal=modalFor(f);type(modal,'Newer draft');oldCall.callback(response(f));check(f.owner.mDCDNoteDialog===modal && modal.input.getInputText()==='Newer draft' && f.brother.dossier.PersonalDetails.NotesRevision===2,'old modal callback cannot close/overwrite newer editor');probe.close(f.owner);
f=fixture();modal=modalFor(f,'edit');type(modal,'Stale proposed text');call=save(modal);const conflict=response(f,5);conflict.Success=false;conflict.RefreshRequired=true;conflict.Message='Changed elsewhere.';const savedInventory=f.brother.inventory;call.callback(conflict);
check(!f.owner.mDCDNoteDialog && !f.ds.mIsPopupOpen && f.brother.dossier===conflict.Dossier && f.brother.inventory===savedInventory,'valid CAS conflict refreshes only current dossier and closes stale draft');
check(probe.state(f.owner,f.brother.dossier).section==='notes' && f.owner.mDCDPanel.find('.dcd-personal-notice').text()==='Notes changed. Review the latest notes before editing again.' && pending.length===0,'CAS recovery presents latest notes without rebasing or resubmitting');
check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===0 && document.activeElement.attrs['data-filter']==='notes','recovery notice stays visible at top and keyboard focus remains within dossier');
probe.open(f.owner,'edit',f.brother.dossier.PersonalDetails.Notes[0]);check(f.owner.mDCDNoteDialog.revision===5 && f.owner.mDCDPanel.find('.dcd-personal-notice').length===0,'reviewed fresh edit captures new CAS revision and clears notice');probe.close(f.owner);
f=fixture();modal=modalFor(f,'edit');type(modal,'Lost retained note');call=save(modal);const noteGone=JSON.parse(JSON.stringify(f.dossier));noteGone.PersonalDetails.Notes=[];call.callback({Success:false,RefreshRequired:true,Dossier:noteGone,Message:'Note no longer retained.'});
check(!f.owner.mDCDNoteDialog && f.brother.dossier===noteGone && f.owner.mDCDPanel.find('.dcd-captain-note').length===0 && f.owner.mDCDPanel.find('.dcd-personal-notice').length===1,'equal-revision trimmed note recovery refreshes notes without resubmitting');
f=fixture();modal=modalFor(f,'edit');type(modal,'Ordinary failure');call=save(modal);const arbitrary=response(f,5);arbitrary.Success=false;call.callback(arbitrary);check(f.brother.dossier===f.dossier && f.owner.mDCDNoteDialog===modal,'arbitrary failure DTO cannot refresh without explicit recovery marker');probe.close(f.owner);
for(const name of Object.keys(transitions)){
  f=fixture();modal=modalFor(f,'delete');call=save(modal);const gone=JSON.parse(JSON.stringify(f.dossier));gone.PersonalDetails.Notes=[];transitions[name](f);call.callback({Success:false,RefreshRequired:true,Dossier:gone});check(f.brother.dossier===f.dossier,'late equal-revision note-gone recovery ignored after '+name);probe.close(f.owner);
}
f=fixture();f.owner.mDCDFilters[19]='events';f.owner.mDCDPositions['living:19:chronicle:events']=127;notes(f);f.dossier.PersonalDetails.Epoch=8;probe.render(f.owner);check(probe.state(f.owner,f.dossier).mode==='milestones' && f.owner.mDCDFilters[19]===undefined && f.owner.mDCDPositions['living:19:chronicle:events']===undefined,'new campaign epoch resets stale page/filter/scroll selection');
check(originals.inventory && originals.perks && originals.close && originals.unregister,'native lifecycle delegates preserved');
// A real IME confirms its text before releasing Enter. The release must not
// become the separate confirmation that writes a Captain's note.
f=fixture();modal=modalFor(f);type(modal,'守った');modal.input.focus().trigger('compositionstart').trigger('keydown',{which:13});modal.input.trigger('compositionend').trigger('keyup',{which:13});
check(pending.length===0 && !modal.pending && document.activeElement===modal.input[0],'compositionend before confirming Enter keyup preserves unsaved draft');
modal.input.trigger('keydown',{which:13}).trigger('keyup',{which:13});call=pending.pop();check(call && call.method==='onDCDPersonalAction','fresh Enter after IME confirmation can submit');probe.close(f.owner);
f=fixture();modal=modalFor(f);type(modal,'Composed text');modal.input.trigger('keyup',{which:13,originalEvent:{isComposing:true}});check(pending.length===0,'native isComposing flag blocks Enter even without compositionstart notification');probe.close(f.owner);
for(const code of [13,27]){
  f=fixture();modal=modalFor(f);type(modal,'An IME draft');modal.input.trigger('compositionstart').trigger('keydown',{which:229}).trigger('compositionend').trigger('keyup',{which:code});
  check(f.owner.mDCDNoteDialog===modal && pending.length===0 && modal.input[0].lastEvent.stopped,'legacy IME keycode 229 blocks confirming '+code+' release before native document handlers');
  if(code===27){modal.input.trigger('keydown',{which:27}).trigger('keyup',{which:27});check(!f.owner.mDCDNoteDialog,'fresh Escape after IME cancellation closes draft through native popup handler');}else probe.close(f.owner);
}
f=fixture();modal=modalFor(f);modal.input.trigger('compositionstart');$(document).trigger('keyup',{which:27});check(f.owner.mDCDNoteDialog===modal,'native document Escape cannot discard a composing draft');probe.close(f.owner);
f=fixture();modal=modalFor(f,'delete');check(document.activeElement===modal.element.findPopupDialogCancelButton()[0],'delete confirmation initially focuses its Cancel control');
check(modal.element.findPopupDialog().attr('role')==='dialog' && modal.element.findPopupDialog().attr('aria-modal')==='true','native note popup exposes a named modal dialog');probe.close(f.owner);
f=fixture();probe.mode(f.owner,'chronicle');const eventFilter=f.owner.mDCDPanel.find('[data-filter="events"]');eventFilter.focus().trigger('keydown',{which:13});check(document.activeElement===f.owner.mDCDPanel.find('[data-filter-menu="toggle"]')[0],'keyboard chronicle filter retains focus after replacing list and controls');
check(f.owner.mDCDPanel.find('[data-filter="events"]').attr('aria-pressed')==='true' && f.owner.mDCDPanel.find('[data-filter="all"]').attr('aria-pressed')==='false','chronicle filter selection is exposed to assistive technology');
f=fixture();modal=modalFor(f);check(modal.element.findPopupDialogOkButton().attr('aria-disabled')==='true' && modal.element.findPopupDialogOkButton().attr('tabindex')==='-1','invalid Save is announced disabled and excluded from keyboard traversal');
modal.input.focus().trigger('keydown',{which:9});check(document.activeElement===modal.element.findPopupDialogCancelButton()[0],'actual input Tab bubbles to native popup trap and skips invalid Save');
modal.element.findPopupDialogCancelButton().trigger('keydown',{which:9,shiftKey:true});check(document.activeElement===modal.input[0],'invalid-dialog Shift Tab returns to draft');
type(modal,'Ready');check(modal.element.findPopupDialogOkButton().attr('aria-disabled')==='false' && modal.element.findPopupDialogOkButton().attr('tabindex')==='0','valid Save restores its announced and keyboard enabled state');
call=save(modal);check(modal.element.findPopupDialogCancelButton().attr('aria-disabled')==='true' && modal.element.findPopupDialogCancelButton().attr('tabindex')==='-1','pending Save excludes disabled Cancel from keyboard traversal');
call.callback({Success:false,Message:'Try again'});check(modal.element.findPopupDialogCancelButton().attr('aria-disabled')==='false' && document.activeElement===modal.input[0],'failed Save restores editable focus and enabled Cancel');probe.close(f.owner);
for(let i=0;i<20;i++){f=fixture();modal=modalFor(f);probe.close(f.owner);}
check(!documentNode.events.some(e=>e.name.endsWith('.popup-dialog')) && !windowNode.events.some(e=>e.name.endsWith('.popup-dialog')),'repeated native popup teardown leaves no document or window helper callbacks');
// Exercise actual native datasource notifications: updateBrother notifies every
// registered listener even when the updated actor is not the selected brother.
context.ErrorCode={Key:'error'};context.console.error=function(){};
vm.runInContext(fs.readFileSync(path.join(vanilla,'screens/character/character_screen_identifiers.js'),'utf8'),context);
vm.runInContext(fs.readFileSync(path.join(vanilla,'screens/character/character_screen_datasource.js'),'utf8'),context);
f=fixture();f.owner.mDCDPanel.remove();const nativeDS=new context.CharacterScreenDatasource(false),other={id:102,dossier:{UID:20}};
nativeDS.mBrothersList=[f.brother,other];nativeDS.mSelectedBrotherIndex=0;nativeDS.mSQHandle='character-handle';f.ds=nativeDS;f.owner.mDataSource=nativeDS;
f.owner.mContainer=$(screen);f.owner.mHeaderModule.mContainer=$('<div/>').appendTo($(screen));$('<div class="buttons-container is-middle"/>').appendTo(f.owner.mHeaderModule.mContainer);
f.owner.mInventoryModule=f.owner.mPerksModule={hide(){}};RightPanel.prototype.registerModules.call(f.owner);
check(f.owner.mDCDButton.attr('role')==='button' && f.owner.mDCDButton.attr('tabindex')==='0','native Dossier tab is keyboard reachable');
f.owner.mDCDButton.trigger('keydown',{which:13});modal=modalFor(f);type(modal,'Keep this draft');const draftList=f.owner.mDCDList;
check(f.owner.mDCDButton.attr('aria-pressed')==='true','active Dossier pseudo-tab exposes its selected state');
nativeDS.switchToNextBrother();nativeDS.switchToPreviousBrother();check(nativeDS.getSelectedBrother()===f.brother,'real native selection cycling remains locked while note popup is open');
nativeDS.updateBrother({id:102,dossier:{UID:20},nativeMarker:'another actor'});
check(f.owner.mDCDNoteDialog===modal && f.owner.mDCDList===draftList && modal.input.getInputText()==='Keep this draft','unrelated native brother update preserves current note draft and list');
call=save(modal);nativeDS.updateBrother({id:102,dossier:{UID:20},nativeMarker:'another refresh'});call.callback(response(f));
check(!f.owner.mDCDNoteDialog && nativeDS.getSelectedBrother().dossier.PersonalDetails.NotesRevision===3,'unrelated native update cannot discard a confirmed Save reply');
modal=modalFor(f);nativeDS.updateBrother(Object.assign({},nativeDS.getSelectedBrother()));check(!f.owner.mDCDNoteDialog,'selected native brother refresh closes outdated note editor');
const selectedChannel=context.CharacterScreenDatasourceIdentifier.Brother.Selected,updatedChannel=context.CharacterScreenDatasourceIdentifier.Brother.Updated;
const foreign=function(){};nativeDS.addListener(selectedChannel,foreign);nativeDS.addListener(updatedChannel,foreign);RightPanel.prototype.unregisterModules.call(f.owner);
check(nativeDS.mEventListener[selectedChannel].length===1 && nativeDS.mEventListener[updatedChannel].length===1 && nativeDS.mEventListener[updatedChannel][0]===foreign,'teardown removes only both owned native datasource listeners');
// Native obituary methods and dialog/button helpers retain their DOM rows;
// delayed bridge replies run against the same renderer used by living dossiers.
context.Constants={SCREEN_SLIDE_IN_OUT_DELAY:1};context.DCDView=context.window.DCDView;
vm.runInContext(fs.readFileSync(path.join(vanilla,'controls/dialog.js'),'utf8'),context);
vm.runInContext(fs.readFileSync(path.join(vanilla,'screens/world/world_obituary_screen.js'),'utf8'),context);
vm.runInContext(fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/memorial.js'),'utf8'),context);
const memorialSnapshot=fixture(true).dossier;
function obituaryFixture(){
  $(screen).empty();pending.length=0;const owner=new context.WorldObituaryScreen();owner.mSQHandle='obituary-handle';owner.createDIV($(screen));owner.mContainer.show();
  owner.mIsVisible=true;
  const rows=[{Name:'Hermann',TimeWithCompany:42,Battles:30,Kills:63,KilledBy:'Fell in battle',DCDMemorialUID:19,DCDMemorialEpoch:7},{Name:'Legacy',TimeWithCompany:1,Battles:0,Kills:0,KilledBy:'Unknown'}];
  owner.loadFromData({Fallen:rows,dcdArchiveEpoch:7});pending.length=0;return {owner,rows};
}
function memorialReply(call,patch={}){return Object.assign({},memorialSnapshot,{RequestId:call.data.requestId,OpenToken:call.data.requestId},patch);}
let obituary=obituaryFixture(),opener=obituary.owner.mListScrollContainer.find('.dcd-obituary-button');
check(opener.length===1 && opener.attr('tabindex')==='0' && opener.attr('aria-label')==='Dossier for Hermann','only archived native obituary rows gain a labelled keyboard control');
obituary.owner.mListContainer.trigger('scroll',{top:91});const preservedRow=obituary.owner.mListScrollContainer.children()[0];opener.focus().trigger('keydown',{which:32});call=pending.pop();call.callback(memorialReply(call));
check(obituary.owner.mDCDMemorialView && document.activeElement===obituary.owner.mDCDMemorialPanel.find('.dcd-page-button').first()[0],'keyboard obituary opener transfers focus into accepted memorial');
check(obituary.owner.mDCDMemorialPanel.find('.dcd-distinction-action').length===0 && obituary.owner.mDCDMemorialPanel.find('.dcd-note-add-slot').length===0 && obituary.owner.mListScrollContainer.children()[0]===preservedRow,'frozen memorial retains exact native rows without mutation controls');
obituary.owner.mLeaveButton.focus().trigger('keydown',{which:13});
check(!obituary.owner.mDCDMemorialView && document.activeElement===opener[0] && obituary.owner.mListContainer.aciScrollBar('container').scrollTop()===91,'keyboard Back restores obituary opener and saved scroll');
check(obituary.owner.mLeaveButton.attr('tabindex')===undefined && !obituary.owner.mLeaveButton[0].events.some(e=>e.name==='keydown.dcd-memorial'),'Back removes only its temporary keyboard behavior');
for(const transition of ['close','load','hide','destroy','handle','container','hidden','removed']){
  obituary=obituaryFixture();obituary.owner.openDCDMemorial(19,7);call=pending.pop();
  if(transition==='close')obituary.owner.notifyBackendCloseButtonPressed();
  if(transition==='load')obituary.owner.loadFromData({Fallen:obituary.rows,dcdArchiveEpoch:7});
  if(transition==='hide')obituary.owner.hide();
  if(transition==='destroy')obituary.owner.destroyDIV();
  if(transition==='handle')obituary.owner.mSQHandle='reconnected-obituary';
  if(transition==='container')obituary.owner.mContainer=$('<div/>').appendTo($(screen));
  if(transition==='hidden')obituary.owner.mContainer.hide();
  if(transition==='removed')obituary.owner.mContainer.remove();
  call.callback(memorialReply(call));check(!obituary.owner.mDCDMemorialView,'late native obituary reply suppressed after '+transition);
}
for(const wrong of [{Memorial:false},{UID:20},{MemorialUID:20},{MemorialEpoch:8},{OpenToken:0},{RequestId:0}]){
  obituary=obituaryFixture();obituary.owner.openDCDMemorial(19,7);call=pending.pop();call.callback(memorialReply(call,wrong));check(!obituary.owner.mDCDMemorialView,'invalid frozen identity rejected '+JSON.stringify(wrong));
}
obituary=obituaryFixture();obituary.owner.openDCDMemorial(19,7);const previous=pending.pop();obituary.owner.openDCDMemorial(19,7);call=pending.pop();previous.callback(memorialReply(previous));check(!obituary.owner.mDCDMemorialView,'superseded native memorial request cannot mount');call.callback(memorialReply(call));check(!!obituary.owner.mDCDMemorialView,'latest native memorial request mounts');obituary.owner.closeDCDMemorial();
obituary=obituaryFixture();obituary.owner.openDCDMemorial(19,7);call=pending.pop();call.callback(memorialReply(call));
obituary.owner.mDCDMemorialPanel.find('[data-page="chronicle"]').trigger('click');obituary.owner.closeDCDMemorial();
obituary.owner.openDCDMemorial(19,7);call=pending.pop();call.callback(memorialReply(call));
check(obituary.owner.mDCDMemorialView.mDCDPage==='chronicle' && document.activeElement===obituary.owner.mDCDMemorialPanel.find('[data-page="chronicle"]')[0],'reopening a frozen Chronicle focuses its restored selected page');obituary.owner.closeDCDMemorial();
// Current selection exposes native authoritative rules on each highest-family
// badge. Frozen inspection and render refreshes must preserve every reward fact.
for(const archived of [false,true]){
 f=fixture(archived);f.dossier.Distinctions={ActiveID:'killer',EffectsEnabled:!archived,CanSelect:!archived,Locked:archived,Revision:4,
   Medals:[{ID:'killer',Selectable:true,PassiveText:'+2 Resolve.',ActiveText:'+6 Resolve with two adjacent brothers.',FamilyPassiveID:'killer'}],General:[{Value:2}],Conditional:[]};
 const before=JSON.stringify(f.dossier);for(let i=0;i<3;i++)probe.render(f.owner);
 const badge=f.owner.mDCDPanel.find('[data-milestone="killer"]');
 check(badge.attr('aria-pressed')==='true'&&badge[0].tooltipData.elementId==='Milestone'&&badge[0].tooltipData.milestoneId==='killer','current selected family binds full native rules '+archived);
 check(!f.owner.mDCDPanel.find('.dcd-benefit-comparison').length&&!f.owner.mDCDPanel.find('.dcd-next-rank').length,'accepted compact view uses authoritative tooltip rules '+archived);
 check(JSON.stringify(f.dossier)===before&&pending.length===0,'refresh does not alter fixed passives, selected conditions, point entitlement or saved facts '+archived);
 if(archived){badge.trigger('click');check(!pending.length&&!f.owner.mDCDPanel.find('.dcd-clear-selection').length,'frozen inspection cannot activate or refund');}
 else {check(f.owner.mDCDPanel.find('.dcd-clear-selection').length===1,'living selection retains explicit Clear action');f.dossier.Distinctions.EffectsEnabled=false;probe.render(f.owner);check(!f.owner.mDCDPanel.find('.dcd-clear-selection').isEnabled()&&pending.length===0,'disabled effects preserve reference and refuse mutation');}
}
console.log('PASS '+checks+' personalization UI checks (installed native helpers and delayed callbacks; browser geometry and native gameplay pending)');
