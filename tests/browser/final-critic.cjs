'use strict';
const assert=require('assert'),path=require('path');
exports.run=async function(page,config,report){
 await page.setViewportSize({width:1400,height:1050});
 await page.evaluate(()=>{
  document.documentElement.style.fontSize='10px';var o=dcdPreview.owner,d=dcdPreview.ds.getSelectedBrother().dossier;
  d.PersonalDetails.Notes=[{ID:10,Day:160,EditedDay:null,Text:'He stood beside the new boy through the night, though neither could sleep.'}];d.PersonalDetails.NoteLimit=8;d.PersonalDetails.NoteTextLimit=512;
  o.mDCDFilters[d.UID]='notes';
  window.criticSQ=SQ.call;window.criticPending=[];
  SQ.call=function(handle,method,data,callback){if(method==='onDCDPersonalAction'){criticPending.push({data,callback});return;}return criticSQ.apply(this,arguments);};
  o.mDCDPanel.find('[data-page="chronicle"]').trigger('click');o.mDCDPanel.find('[data-filter-menu="toggle"]').trigger('click');o.mDCDPanel.find('[data-filter="notes"]').trigger('click');
 });
 const p=()=>page.locator('.dcd-panel'),popup=()=>page.locator('.dcd-note-popup');
 assert.equal(await page.locator('.dcd-filter-menu:visible').count(),0,'selecting the current filter dismisses its menu');
 assert(await page.locator('[data-filter-menu="toggle"]').evaluate(e=>e===document.activeElement),'filter restores focus to the visible toggle');
 await page.locator('[data-filter-menu="toggle"]').click();await page.keyboard.press('Escape');assert.equal(await page.locator('.dcd-filter-menu:visible').count(),0);
 await page.mouse.move(0,0);await page.locator('.character-screen-container').screenshot({path:path.join(config.output,'notes-list.png')});
 await p().getByRole('button',{name:'Add note',exact:true}).click();
 await popup().locator('input').fill('A short recollection for the road.');
 await popup().screenshot({path:path.join(config.output,'note-add.png')});
 await popup().locator('.l-ok-button .ui-control').click();
 assert(await popup().locator('input').isDisabled());
 await page.evaluate(()=>criticPending.shift().callback({Success:false,Message:'The record changed. Reopen this brother and try again.'}));
 assert(!(await popup().locator('input').isDisabled()));
 await popup().screenshot({path:path.join(config.output,'note-refusal.png')});
 await popup().locator('.l-cancel-button .ui-control').click();
 await p().getByRole('button',{name:'Edit',exact:true}).click();
 assert((await popup().locator('input').inputValue()).includes('stood beside'));
 await popup().screenshot({path:path.join(config.output,'note-edit.png')});
 await popup().locator('.l-cancel-button .ui-control').click();
 await p().getByRole('button',{name:'Delete',exact:true}).click();await popup().screenshot({path:path.join(config.output,'note-delete-short.png')});await popup().locator('.l-cancel-button .ui-control').click();
 await page.evaluate(()=>{var d=dcdPreview.ds.getSelectedBrother().dossier;d.PersonalDetails.Notes[0].Text=new Array(20).join('He carried the letter home and remembered the fallen. ').slice(0,512);dcdPreview.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');});
 await p().getByRole('button',{name:'Delete',exact:true}).click();
 await popup().screenshot({path:path.join(config.output,'note-delete.png')});
 const fit=await popup().evaluate(e=>{var c=e.querySelector('.dcd-note-preview'),range=document.createRange();range.selectNodeContents(c);var r=range.getBoundingClientRect(),f=e.querySelector('.footer').getBoundingClientRect();return {fits:r.bottom<=f.top+.5,color:getComputedStyle(c).color};});assert(fit.fits,'maximum note text does not collide with footer');assert.notEqual(fit.color,'rgb(0, 0, 0)','deletion preview remains legible on brown');
 await popup().locator('.l-cancel-button .ui-control').click();
 await page.evaluate(()=>{SQ.call=criticSQ;dcdPreview.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');dcdPreview.owner.mDCDPanel.find('[data-filter-menu="toggle"]').trigger('click');});
 await page.locator('.character-screen-container').screenshot({path:path.join(config.output,'chronicle-filters.png')});
 await page.locator('[data-filter="all"]').click();
 await page.evaluate(()=>dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click'));
 report.cases.push({name:'captains-notes-add-edit-delete-refusal-and-filter',status:'passed',checks:8});
 await page.evaluate(()=>{
  var ds=dcdPreview.ds,o=dcdPreview.owner;window.criticOriginalDossier=ds.getSelectedBrother().dossier;var d=JSON.parse(JSON.stringify(criticOriginalDossier));d.MilestoneList=[];d.Distinctions.Medals=[];d.Distinctions.ActiveID=null;ds.getSelectedBrother().dossier=d;o.mDCDPanel.find('[data-page="milestones"]').trigger('click');
 });
 await page.locator('.character-screen-container').screenshot({path:path.join(config.output,'milestones-empty.png')});assert.equal(await page.locator('.dcd-medal').count(),0);
 await page.evaluate(()=>{dcdPreview.ds.getSelectedBrother().dossier=criticOriginalDossier;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');window.criticTitleSQ=SQ.call;window.criticTitlePending=[];SQ.call=function(handle,method,data,callback){if(method==='onDCDEpithetAction'){criticTitlePending.push({data,callback});return;}return criticTitleSQ.apply(this,arguments);};});
 await page.locator('.dcd-epithet-action').click();await page.mouse.move(0,0);await page.waitForTimeout(180);await page.locator('.character-screen-container').screenshot({path:path.join(config.output,'title-pending.png')});
 assert((await page.locator('.dcd-epithet-action').innerText()).includes('Adopting'),'pending title action has a visible state');
 await page.evaluate(()=>criticTitlePending.shift().callback({Success:false,Message:'The record changed. Reopen this brother and try again.'}));
 await page.mouse.move(0,0);await page.waitForTimeout(180);await page.locator('.character-screen-container').screenshot({path:path.join(config.output,'title-refusal.png')});assert((await page.locator('.dcd-panel').innerText()).includes('record changed'));
 assert(await page.locator('.dcd-epithet-status').evaluate(e=>e.closest('.dcd-milestone-actions')!==null),'title feedback stays beside its action');
 await page.evaluate(()=>{SQ.call=criticTitleSQ;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');});
 report.cases.push({name:'empty-distinctions-and-title-pending-refusal',status:'passed',checks:2});
 // Inspect, apply and clear with native keyboard controls and delayed replies.
 await page.evaluate(()=>{
  window.focusSQ=SQ.call;window.focusPending=[];
  SQ.call=function(handle,method,data,callback){if(method==='onDCDDistinctionAction'){focusPending.push({data,callback});return;}return focusSQ.apply(this,arguments);};
  window.focusOriginal=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier));
  window.focusReset=function(){var d=JSON.parse(JSON.stringify(focusOriginal));d.Distinctions.ActiveID=null;d.Distinctions.ActiveName=null;dcdPreview.ds.getSelectedBrother().dossier=d;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');var badge=dcdPreview.owner.mDCDPanel.find('.dcd-medal').filter(function(){var id=$(this).attr('data-milestone');return d.Distinctions.Medals.some(function(m){return m.ID===id&&m.Selectable!==false;});}).first();window.focusChoice=badge.attr('data-milestone');};
  window.focusReply=function(outcome){var call=focusPending.shift(),d=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier));d.Distinctions.ActiveID=call.data.activeId;d.Distinctions.Revision++;call.callback(outcome==='failure'?{Success:false,Message:'Not available yet.'}:{Success:outcome==='success',RefreshRequired:outcome==='conflict',Dossier:d});};
  focusReset();
 });
 let focusChecks=0;
 async function selectEffect(choice) {
  await page.locator('[data-milestone="'+choice+'"]').focus();await page.keyboard.press('Enter');
  assert.equal(await page.evaluate(()=>focusPending.length),0,'inspecting a badge leaves selection alone');
  await page.locator('.dcd-select-effect').focus();await page.keyboard.press('Enter');
  assert.equal(await page.evaluate(()=>focusPending.length),1,'explicit selection queues a single request');
  assert(await page.locator('.dcd-distinction-status').isVisible(),'pending choice gives visible feedback');
  focusChecks+=3;
 }
 for(const outcome of ['success','conflict','failure']){
  await page.evaluate(()=>focusReset());const choice=await page.evaluate(()=>focusChoice);assert(choice,'current visible selectable badge');focusChecks++;
  await selectEffect(choice);
  await page.evaluate(value=>focusReply(value),outcome);
  assert(await page.locator('[data-page="milestones"]').evaluate(e=>e===document.activeElement&&e.isConnected),'authoritative '+outcome+' reply restores live tab focus');focusChecks++;
  if(outcome==='success'){
   await page.locator('.dcd-clear-selection').focus();await page.keyboard.press('Enter');await page.evaluate(()=>focusReply('success'));
   assert.equal(await page.locator('.dcd-clear-selection').count(),0);assert(await page.locator('[data-page="milestones"]').evaluate(e=>e===document.activeElement&&e.isConnected));focusChecks+=2;
  }else {assert((await page.locator('.dcd-personal-notice').innerText()).length>0);focusChecks++;}
 }
 await page.evaluate(()=>focusReset());let choice=await page.evaluate(()=>focusChoice);
 await selectEffect(choice);
 await page.locator('[data-page="chronicle"]').click();await page.evaluate(()=>focusReply('success'));
 assert(await page.locator('[data-page="chronicle"]').evaluate(e=>e===document.activeElement));
 assert.equal(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Distinctions.ActiveID),choice);focusChecks+=2;
 await page.locator('[data-page="milestones"]').click();
 assert.equal(await page.locator('.dcd-medal.is-active-medal').getAttribute('data-milestone'),choice);focusChecks++;
 await page.evaluate(()=>focusReset());choice=await page.evaluate(()=>focusChoice);
 await selectEffect(choice);
 await page.evaluate(()=>{$('<input id="focus-external"/>').appendTo('.character-screen-container').focus();focusReply('success');});
 assert(await page.locator('#focus-external').evaluate(e=>e===document.activeElement));focusChecks++;
 await page.evaluate(()=>{SQ.call=focusSQ;$('#focus-external').remove();dcdPreview.ds.getSelectedBrother().dossier=focusOriginal;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');});
 report.cases.push({name:'distinction-keyboard-selection-clear-focus',status:'passed',checks:focusChecks});
 await page.evaluate(()=>{
  var d=dcdPreview.ds.getSelectedBrother().dossier;
  var m=d.MilestoneList.find(function(m){return m.ID==='blooded';});
  d.PersonalDetails.Epithets.Choices=[{MilestoneID:m.ID,Title:'the Blooded'}];
  window.titleActiveBefore=d.Distinctions.ActiveID;
  window.tabOriginalSQ=SQ.call;window.tabPending=[];
  SQ.call=function(h,m,r,c){if(m==='onDCDEpithetAction'||m==='onDCDDistinctionAction'){tabPending.push({method:m,request:r,callback:c});return;}return tabOriginalSQ.apply(this,arguments);};
 });
 await page.locator('[data-page="milestones"]').click();await page.keyboard.press('Tab');await page.keyboard.press('ArrowRight');
 assert(await page.locator('[data-page="chronicle"]').evaluate(e=>e===document.activeElement&&e.getAttribute('aria-selected')==='true'),'arrow starts from focused Record tab');
 await page.locator('[data-page="milestones"]').click();await page.locator('[data-milestone="blooded"]').click();
 assert.equal(await page.evaluate(()=>tabPending.length),0,'inspecting a different title never changes the active effect');
 const previousSize=page.viewportSize();
 const sizes=[[1024,768,8],[1280,800,10],[1600,1000,12],[1920,1080,13],[2560,1440,17]];
 for(const [width,height,scale] of sizes){
  await page.setViewportSize({width,height});
  const inset=await page.evaluate(scale=>{
   document.documentElement.style.fontSize=scale+'px';
   const panel=dcdPreview.owner.mDCDPanel[0], frame=panel.getBoundingClientRect();
   return ['.dcd-select-effect','.dcd-epithet-action'].map(selector=>{
    const control=panel.querySelector(selector),button=control.getBoundingClientRect();
    const label=control.querySelector('.label'),range=document.createRange(),style=getComputedStyle(control);
    range.selectNodeContents(label);
    const text=range.getBoundingClientRect();
    // The painted face of button_02 starts 7px in from either texture edge.
    const faceInset=Math.min(text.left-button.left,button.right-text.right)/scale-.7;
    return {width:button.width,height:button.height,inset:frame.bottom-button.bottom,
     imageSize:style.backgroundSize,outline:style.outlineStyle,textFits:label.scrollWidth<=label.clientWidth+1,faceInset,
     labelOffset:(text.top+text.bottom-button.top-button.bottom)/(2*scale)};
   });
  },scale);
  for(const button of inset){
   assert(Math.abs(button.height-4.3*scale)<.1 && Math.abs(button.width-9.8*scale)<.1 && button.inset>=3.4*scale,
    'native-size action plates clear the lower frame at '+width+'×'+height);
   assert(button.outline==='none' && button.textFits && button.faceInset>=.4 && Math.abs(button.labelOffset+.25)<.25 &&
    button.imageSize.split(' ').map(parseFloat).every((n,i)=>Math.abs(n-[button.width,button.height][i])<.1),
    'label fits and is centered on its native-size button face at '+width+'×'+height+': '+JSON.stringify(button));
  }
 }
 await page.setViewportSize(previousSize);
 await page.evaluate(()=>{ document.documentElement.style.fontSize='10px'; });
 const action=page.locator('.dcd-select-effect');
 await action.hover();
 assert((await action.evaluate(e=>getComputedStyle(e).backgroundImage)).includes('button_02_hovered.png'));
 await page.mouse.move(0,0);
 await action.focus();
 assert((await action.evaluate(e=>getComputedStyle(e).backgroundImage)).includes('button_02_hovered.png'),'keyboard uses the native hover texture');
 await page.locator('[data-page="chronicle"]').click();
 const toggle=page.locator('.dcd-filter-toggle');
 await toggle.focus();
 await page.keyboard.press('Enter');
 assert.strictEqual(await toggle.getAttribute('aria-expanded'),'true');
 const filter=page.locator('.dcd-filter.is-active');
 assert((await filter.evaluate(e=>getComputedStyle(e).backgroundImage)).includes('button_02_pressed.png'));
 assert(await toggle.evaluate(el=>{
  const label=el.querySelector('.label'),arrow=el.querySelector('.dcd-filter-arrow'),r=document.createRange();
  r.selectNodeContents(label);
  return r.getBoundingClientRect().right<=arrow.getBoundingClientRect().left;
 }),'filter label clears the native arrow');
 await page.keyboard.press('Escape');
 assert.strictEqual(await toggle.getAttribute('aria-expanded'),'false');
 await page.locator('[data-page="milestones"]').click();
 await page.locator('[data-milestone="blooded"]').click();
 await page.locator('.dcd-epithet-action').click();await page.locator('[data-page="overview"]').click();
 await page.evaluate(()=>{
  var call=tabPending.shift(),brother=dcdPreview.ds.getSelectedBrother(),next=JSON.parse(JSON.stringify(brother.dossier));
  if(call.method!=='onDCDEpithetAction')throw Error('Unexpected mutation while selecting a title');
  next.PersonalDetails.Epithets.CurrentTitle='the Blooded';next.Title='the Blooded';
  var native=JSON.parse(JSON.stringify(brother));native.character.title='the Blooded';
  call.callback({Success:true,Dossier:next,Brother:native});
 });
 assert(await page.locator('[data-page="overview"]').evaluate(e=>e===document.activeElement&&e.getAttribute('aria-selected')==='true'));
 assert.deepEqual(await page.evaluate(()=>{
  var brother=dcdPreview.ds.getSelectedBrother();return [brother.character.title,brother.dossier.Distinctions.ActiveID,window.titleActiveBefore,tabPending.length];
 }),['the Blooded',await page.evaluate(()=>titleActiveBefore),await page.evaluate(()=>titleActiveBefore),0]);
 await page.evaluate(()=>{SQ.call=tabOriginalSQ;dcdPreview.ds.getSelectedBrother().dossier=focusOriginal;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');});
 report.cases.push({name:'title-without-effect-and-page-navigation',status:'passed',checks:31});
};
