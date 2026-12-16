// Current production UI: native controls, explicit DOM stand-ins and delayed
// bridge callbacks. Browser evidence separately establishes rendered geometry.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {context,probe,fixture,$,Node,screen,document,documentNode,windowNode,pending,RightPanel}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
const copy=value=>JSON.parse(JSON.stringify(value));
function gameplay(f,patch={}){
  f.dossier.Distinctions=Object.assign({EffectsEnabled:true,CanSelect:true,Locked:false,Revision:3,ActiveID:null,ActiveName:null,
    General:[{Label:'Resolve',Value:2,Text:'+2 Resolve'}],Conditional:[{Label:'Orcs',Text:'+5% armour damage against orcs'}],
    Medals:[{ID:'first_blood',Name:'First Blood',PassiveText:'+1 Resolve',ActiveText:'+5 Resolve',Selectable:false},
      {ID:'killer',Name:"Killer's Mark",PassiveText:'+2 Resolve',ActiveText:'A personal combat benefit.',Selectable:true}],
    PerkAwarded:true,PerkMilestoneID:'killer',PerkDay:40},patch);
  f.dossier.CurrentUpkeep={DailyWage:17,DailyProvisions:2};
  f.dossier.NotableKill={enemy:'Sir Roland'};
  f.dossier.PersonalDetails.Stats=[['arena_victories','Arena victories',5],['champion_kills','Champions',2],['company_retreats','Company retreats',3],['undead_battles','Undead battles',4],['survivals','Rescues',2],['current_permanent_injuries','Lasting wounds',1]].map(x=>({ID:x[0],Name:x[1],Value:x[2]}));
  probe.render(f.owner);return f;
}
function nav(f,page){f.owner.mDCDPanel.find('[data-page="'+page+'"]').trigger('click');}
function filter(f,id){f.owner.mDCDPanel.find('[data-filter="'+id+'"]').trigger('click');}
function reply(f,activeId,revision=4){const d=copy(f.brother.dossier);d.Distinctions.ActiveID=activeId;d.Distinctions.ActiveName=activeId?"Killer's Mark":null;d.Distinctions.Revision=revision;return {Success:true,Dossier:d};}
function medal(f){return f.owner.mDCDPanel.find('[data-milestone="killer"]');}
function selectEffect(f,keyboard=false){
  medal(f).trigger('click');
  const action=f.owner.mDCDPanel.find('.dcd-select-effect');
  if(keyboard)action.focus().trigger('keydown',{which:13});
  else action.trigger('click');
}
let f=gameplay(fixture());
check(f.owner.mDCDPage==='milestones'&&f.owner.mDCDPanel.find('[data-page="milestones"]').attr('aria-selected')==='true','initial Milestones selection is explicit');
check(f.owner.mDCDPanel.find('.dcd-medal').length===1&&medal(f)[0].tooltipData.milestoneId==='killer','highest earned rank has an authoritative native rules tooltip');
check(f.owner.mDCDList===null,'Milestones fits without a scrolling list');
nav(f,'overview');
check(f.owner.mDCDPanel.find('.dcd-record-stat').length===16&&f.owner.mDCDPanel.find('.dcd-counter').length===16,'Record retains all twelve statistics, current wage/provisions and both best records');
for(const id of ['battles','victories','retreats','kills','injuries','days','daily_wage','daily_provisions'])check(f.owner.mDCDPanel.find('[data-counter="'+id+'"]').length===1,'visible native counter '+id);
for(const stat of f.dossier.PersonalDetails.Stats)check(f.owner.mDCDPanel.find('[data-personal-stat="'+stat.ID+'"]').find('.dcd-counter-value').text()===String(stat.Value),'visible supplemental statistic '+stat.ID);
check(f.owner.mDCDPanel.find('[data-record="best_battle"]').text().includes('7 kills')&&f.owner.mDCDPanel.find('[data-record="strongest_opponent"]').text().includes('Sir Roland'),'both best records remain visible');
check(f.owner.mDCDPanel.find('[data-record="best_battle"]')[0].tooltipData.detailId==='best_battle'&&f.owner.mDCDList===null,'fixed Record retains full context on authoritative hover');
check(!f.owner.mDCDPanel.find('.dcd-active-card').length&&!f.owner.mDCDPanel.find('.dcd-bonus-total').length,'Record follows accepted compact presentation');
check(f.owner.mDCDPanel.find('.dcd-page-button').data('group')===undefined,'internal navigation stays outside native tab groups');
nav(f,'chronicle');check(f.owner.mDCDPanel.find('.dcd-filter').length===6&&!!f.owner.mDCDList,'Chronicle owns history filters and native scrolling');
check(f.owner.mDCDPanel.find('.dcd-captain-note').text().includes('Held the line.'),'All timeline includes dated captain notes');
f.owner.mDCDList.trigger('scroll',{top:127});filter(f,'events');f.owner.mDCDList.trigger('scroll',{top:48});nav(f,'overview');nav(f,'chronicle');
check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===48&&f.owner.mDCDFilters[19]==='events','Chronicle restores its per-filter position');
filter(f,'all');check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===127,'All timeline retains a distinct position');
filter(f,'notes');check(f.owner.mDCDPanel.find('.dcd-note-add-slot').length===1,'Notes exposes captain actions');
f.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('keydown',{which:37});check(f.owner.mDCDPage==='overview'&&document.activeElement.attrs['data-page']==='overview','arrow navigation follows current Milestones Record Chronicle order');
nav(f,'chronicle');const second=copy(f.dossier);second.UID=20;f.ds.brother={id:102,dossier:second};probe.render(f.owner);check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===0,'another brother never borrows saved scroll');
f.ds.brother=f.brother;probe.render(f.owner);check(f.owner.mDCDFilters[19]==='notes','original brother keeps filter');
f=gameplay(fixture());const inventory=f.brother.inventory;medal(f).trigger('click');
check(!pending.length,'medal inspection sends no mutation');
selectEffect(f);let call=pending.pop();
check(call&&call.method==='onDCDDistinctionAction'&&JSON.stringify(call.data)===JSON.stringify({entityId:101,dossierUID:19,epoch:7,revision:3,activeId:'killer'}),'explicit effect selection submits exact guarded endpoint identity');
selectEffect(f);check(pending.length===0,'pending selection cannot duplicate');
call.callback(reply(f,'killer'));check(f.brother.inventory===inventory&&f.brother.nativeMarker==='must survive'&&medal(f).attr('aria-pressed')==='true','authoritative selection refresh preserves actor and marks active badge');
f.owner.mDCDPanel.find('.dcd-clear-selection').trigger('click');call=pending.pop();check(call.data.activeId===null,'clear submits explicit null');call.callback(reply(f,null,5));check(f.brother.dossier.Distinctions.PerkAwarded&&f.brother.dossier.Distinctions.PerkDay===40,'clear neither removes nor regrants permanent perk');
f=gameplay(fixture());probe.select(f.owner,'first_blood');check(!pending.length&&!f.owner.mDCDPanel.find('[data-milestone="first_blood"]').length,'replaced family rank has no separate action and cannot be selected');
for(const patch of [{Locked:true},{CanSelect:false},{EffectsEnabled:false}]){f=gameplay(fixture(),patch);selectEffect(f);check(!pending.length,'gated effect sends no mutation '+JSON.stringify(patch));check(f.owner.mDCDPanel.find('.dcd-distinction-status').text().length>10,'gate is explained');}
for(const former of [false,true]){
 f=gameplay(fixture(true),{EffectsEnabled:false,CanSelect:false,Locked:true,ActiveID:'killer'});if(former)Object.assign(f.dossier,{Memorial:false,Former:true,FormerUID:19,FormerEpoch:7,Departure:{Kind:'dismissed',Day:45}});probe.render(f.owner);
 medal(f).trigger('click');probe.select(f.owner,null);check(!pending.length&&!f.owner.mDCDPanel.find('.dcd-clear-selection').length,'archive badges expose no mutation '+former);
 nav(f,'chronicle');filter(f,'notes');check(!f.owner.mDCDPanel.find('.dcd-note-actions').length&&!f.owner.mDCDPanel.find('.dcd-note-add-slot').length,'archive notes are read-only '+former);
}
const transitions={selection(f){f.ds.brother={id:102,dossier:{UID:20}};},epoch(f){f.dossier.PersonalDetails.Epoch++;},handle(f){f.ds.mSQHandle='replacement';},hide(f){f.owner.mDCDPanel.hide();},remove(f){f.owner.mDCDPanel.remove();},nativeTab(f){RightPanel.prototype.switchToInventory.call(f.owner);},newer(f){f.dossier.Distinctions.Revision=9;},newerNotes(f){f.dossier.PersonalDetails.NotesRevision=9;}};
for(const success of [true,false])for(const name of Object.keys(transitions)){f=gameplay(fixture());selectEffect(f);call=pending.pop();const before=f.brother.dossier,result=reply(f,'killer');result.Success=success;if(!success)result.RefreshRequired=true;transitions[name](f);call.callback(result);check(f.brother.dossier===before,'stale '+success+' reply rejected after '+name);}
for(const page of ['overview','chronicle']){
 f=gameplay(fixture());selectEffect(f);call=pending.pop();nav(f,page);
 call.callback(reply(f,'killer'));
 check(f.brother.dossier.Distinctions.ActiveID==='killer' && f.owner.mDCDPage===page &&
   document.activeElement===f.owner.mDCDPanel.find('[data-page="'+page+'"]')[0],
   'same-brother reply updates the effect while keeping focus on '+page);
}
for(const patch of [{UID:999},{Memorial:true},{Distinctions:null},{PersonalDetails:null}]){f=gameplay(fixture());selectEffect(f);call=pending.pop();const before=f.brother.dossier,result=reply(f,'killer');Object.assign(result.Dossier,patch);call.callback(result);check(f.brother.dossier===before,'invalid authoritative reply rejected '+JSON.stringify(patch));}
for(const outcome of ['success','conflict','failure']){f=gameplay(fixture());selectEffect(f,true);call=pending.pop();const result=outcome==='failure'?{Success:false,Message:'Try again.'}:reply(f,outcome==='success'?'killer':null);if(outcome==='conflict'){result.Success=false;result.RefreshRequired=true;}call.callback(result);check(document.activeElement===f.owner.mDCDPanel.find('[data-page="milestones"]')[0]&&$.contains(documentNode,document.activeElement),'reply restores live focus '+outcome);if(outcome!=='success')check(f.owner.mDCDPanel.find('.dcd-personal-notice').text().length>0&&!pending.length,'refusal shows notice without automatic retry '+outcome);}
f=gameplay(fixture(),{ActiveID:'killer'});f.owner.mDCDPanel.find('.dcd-clear-selection').focus().trigger('keydown',{which:13});call=pending.pop();call.callback(reply(f,null));check(document.activeElement===f.owner.mDCDPanel.find('[data-page="milestones"]')[0],'Clear restores focus after removing itself');
f=gameplay(fixture());selectEffect(f);call=pending.pop();const externalFocus=$('<input/>').appendTo($(screen)).focus();call.callback(reply(f,'killer'));check(document.activeElement===externalFocus[0],'reply preserves external focus');externalFocus.remove();
// Rectangle decision fixtures: none of the native or foreign controls are moved.
check(probe.gap(699,[[160,334],[330,504],[644,689]],128,4)===508,'vanilla trailing gap fits full Dossier');
check(probe.gap(699,[[0,100],[155,300],[355,500],[555,699]],128,4)===null && probe.gap(699,[[0,100],[155,300],[355,500],[555,699]],43,4)===504,'crowded header chooses a genuinely free compact gap');
check(probe.gap(699,[[0,699]],43,4)===null,'fully occupied header requires shortcut/adapter rather than overlapping');
const nativeFind=$.fn.find;
const nativeClosest=$.fn.closest;
$.fn.closest=function(selector){
  if(selector===".l-button, .ui-control, button, [role='button']"){
    let node=this[0];while(node){if(node.classes.includes('l-button') || node.classes.includes('ui-control') || node.tag==='button' || node.attrs.role==='button')return $(node);node=node.parent;}return new ($('<div/>').constructor)([]);
  }
  return nativeClosest.call(this,selector);
};
$.fn.find=function(selector){
  if(selector==='.buttons-container.is-middle .l-button'){
    return new ($('<div/>').constructor)(this.find('.buttons-container .l-button').nodes.filter(node=>node.parent.classes.includes('is-middle')));
  }
  if(selector==='.buttons-container .l-button'){
    const found=[];this.nodes.forEach(node=>{function visit(n){n.children.forEach(child=>{if(child.classes.includes('l-button') && child.parent && child.parent.classes.includes('buttons-container'))found.push(child);visit(child);});}visit(node);});
    return new ($('<div/>').constructor)(found);
  }
  return nativeFind.call(this,selector);
};
function rectangle(element,left,width,top=8){element[0].getBoundingClientRect=()=>({left,right:left+width,top,bottom:top+43});return element;}
function headerFixture(intervals,kinds=null){
  const f=fixture();f.owner.mDCDPanel.remove();f.owner.mContainer=$(screen);
  const header=rectangle($('<div class="right-panel-header-module"/>').appendTo($(screen)),0,699,0);
  const middle=rectangle($('<div class="buttons-container is-middle"/>').appendTo(header),160,2000);
  const native=[];intervals.forEach((interval,index)=>{
    const kind=kinds&&kinds[index],parent=kind==='close'?$('<div class="buttons-container is-right"/>').appendTo(header):middle;
    const slot=rectangle($('<div class="l-button"/>').appendTo(parent),interval[0],interval[1]-interval[0]);
    if(kind)slot.addClass('is-'+kind);
    if(kind==='inventory'||kind==='perks')slot[0].getBoundingClientRect=()=>{
      const left=header.hasClass('dcd-native-tab-row')?(kind==='inventory'?75:245):interval[0];
      return {left,right:left+interval[1]-interval[0],top:8,bottom:51};
    };
    const button=$('<div class="native-peer is-selected"/>').appendTo(slot);native.push({slot,button,index});
  });
  f.owner.mHeaderModule.mContainer=header;f.ds.addListener=function(name,callback){this.mEventListener[name].push(callback);};
  f.ds.isSelectedBrother=brother=>brother===f.ds.brother;f.owner.mInventoryModule={hide(){this.hidden=true;}};f.owner.mPerksModule={hide(){this.hidden=true;}};
  f.owner.mProfessionsModule={hide(){this.hidden=true;}};
  documentNode.styles['font-size']='10px';RightPanel.prototype.registerModules.call(f.owner);return Object.assign(f,{header,native});
}
f=headerFixture([[160,334],[330,504],[644,689]],['inventory','perks','close']);
check(f.header.hasClass('dcd-native-tab-row')&&!f.owner.mDCDLayout.hasClass('is-compact')&&f.owner.mDCDLayout[0].styles.width==='174px','measured vanilla row keeps all three labels at native width');RightPanel.prototype.unregisterModules.call(f.owner);
f=headerFixture([[71,245],[239,413],[409,583],[644,689]],['inventory','perks','professions','close']);
check(!f.header.hasClass('dcd-native-tab-row')&&f.owner.mDCDLayout.hasClass('is-compact'),'Legends source tab coordinates preserve Professions and use the compact owned entry');RightPanel.prototype.unregisterModules.call(f.owner);
f=headerFixture([[110,284],[290,464],[644,689]],['inventory','perks','close']);
check(!f.header.hasClass('dcd-native-tab-row'),'a third-party two-tab geometry is not mistaken for vanilla');RightPanel.prototype.unregisterModules.call(f.owner);
f=headerFixture([[160,334],[330,504],[644,689]]);check(f.owner.mDCDLayout.is(':visible') && f.owner.mDCDLayout.hasClass('is-compact') && f.owner.mDCDLayout[0].styles.left==='508px','foreign header without a native-width gap uses the compact adapter instead of shrinking the Dossier label');
const coordinates=f.native.map(n=>copy(n.slot[0].getBoundingClientRect()));f.owner.mDCDButton.trigger('click');
check(f.owner.mDCDActive && f.owner.mProfessionsModule.hidden && f.native.every(n=>!n.button.hasClass('is-selected')),'opening Dossier coordinates known extra panel and peer selection');
check(JSON.stringify(coordinates)===JSON.stringify(f.native.map(n=>n.slot[0].getBoundingClientRect())),'native and foreign header coordinates are preserved');
let foreignClicks=0;f.native[0].button.on('click.foreign',()=>foreignClicks++).trigger('click');
check(foreignClicks===1 && !f.owner.mDCDActive,'foreign native callback survives and closes our pane');
for(const custom of ['<button/>','<div role="button"/>','<div class="ui-control"/>']){
  f.owner.mDCDButton.trigger('click');const control=$(custom).appendTo(f.header),label=$('<span/>').appendTo(control);let customClicks=0;control.on('click.custom',()=>customClicks++);label.trigger('click');
  check(customClicks===1 && !f.owner.mDCDActive,'custom header control without native wrapper closes only our pane '+custom);control.remove();
}
const foreignHeaderClick=()=>{};f.header.on('click.dcd-entry',foreignHeaderClick);const ownedHeaderClick=f.owner.mDCDHeaderClick;RightPanel.prototype.unregisterModules.call(f.owner);
check(f.header[0].events.some(e=>e.callback===foreignHeaderClick) && !f.header[0].events.some(e=>e.callback===ownedHeaderClick),'teardown preserves foreign header callbacks in the same namespace');f.header.off('click.dcd-entry',foreignHeaderClick);
f=headerFixture([[0,100],[155,300],[355,500],[555,699]]);check(f.owner.mDCDLayout.hasClass('is-compact') && f.owner.mDCDButton.attr('aria-label').includes('Dossier'),'compact native scroll entry has an accessible name');RightPanel.prototype.unregisterModules.call(f.owner);
f=headerFixture([[0,699]]);check(!f.owner.mDCDLayout.is(':visible') && f.owner.mDCDHeaderFallback,'fully occupied header has no overlapping entry');
$(document).trigger('keydown',{which:68,altKey:true});check(f.owner.mDCDActive && documentNode.lastEvent.prevented,'Alt+D opens Dossier when header has no safe slot');
check(document.activeElement===f.owner.mDCDPanel.find('[data-page="milestones"]')[0],'shortcut transfers focus from the hidden native pane into the current Dossier page');
for(const tag of ['input','textarea','select']){
  probe.closeDossier(f.owner);const field=$('<'+tag+'/>').appendTo($(screen));field.trigger('keydown',{which:68,altKey:true});
  check(!f.owner.mDCDActive && !field[0].lastEvent.prevented,'shortcut ignores '+tag+' editing');field.remove();
}
probe.closeDossier(f.owner);const editable=$('<div contenteditable="true"/>').appendTo($(screen)),editableChild=$('<span/>').appendTo(editable);
editableChild.trigger('keydown',{which:68,altKey:true});check(!f.owner.mDCDActive && !editableChild[0].lastEvent.prevented,'shortcut ignores nested contenteditable text');editable.remove();
for(const patch of [{ctrlKey:true},{shiftKey:true},{metaKey:true},{originalEvent:{isComposing:true}},{originalEvent:{repeat:true}}]){
  $(document).trigger('keydown',Object.assign({which:68,altKey:true},patch));check(!f.owner.mDCDActive && !documentNode.lastEvent.prevented,'shortcut preserves modifier/composition conflicts '+JSON.stringify(patch));
}
f.ds.mIsPopupOpen=true;$(document).trigger('keydown',{which:68,altKey:true});check(!f.owner.mDCDActive,'shortcut ignores native modal lock');f.ds.mIsPopupOpen=false;
const popup=$('<div class="popup-dialog"/>').appendTo($(screen));$(document).trigger('keydown',{which:68,altKey:true});check(!f.owner.mDCDActive,'shortcut ignores an independently mounted popup');popup.remove();
$(screen).hide();$(document).trigger('keydown',{which:68,altKey:true});check(!f.owner.mDCDActive,'shortcut only operates while character screen is visible');$(screen).show();
const foreignKey=()=>{};$(document).on('keydown.dcd-entry',foreignKey);RightPanel.prototype.unregisterModules.call(f.owner);
check(documentNode.events.some(e=>e.callback===foreignKey) && !documentNode.events.some(e=>e.callback===f.owner.mDCDShortcut),'teardown removes only its owned shortcut callback');
check(!windowNode.events.some(e=>e.name==='resize.dcd-entry'),'teardown removes owned resize callback');$(document).off('keydown.dcd-entry',foreignKey);
console.log('PASS '+checks+' 0.5.5 UI checks (installed native helpers; synthetic gap decisions; browser geometry and gameplay pending)');
