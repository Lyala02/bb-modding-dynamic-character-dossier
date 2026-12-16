'use strict';
const fs=require('fs'),path=require('path');
const {assert,count}=require('./assertions.cjs')();
async function runExtended(page,config,report){
 const baseline=await page.evaluate(()=>JSON.parse(JSON.stringify(dcdPreview.ds.mBrothersList)));
 async function reset(){
  await page.setViewportSize({width:1280,height:900});
  await page.evaluate(brothers=>{
   document.documentElement.style.fontSize='10px';
   $('#route1-native-name').remove();
   var p=dcdPreview,owner=p.owner;$('.popup-dialog').each(function(){$(this).destroyPopupDialog();});
   p.ds.mIsPopupOpen=false;p.ds.mBrothersList=JSON.parse(JSON.stringify(brothers));p.ds.mSelectedBrotherIndex=0;
   owner.mDCDDistinctionOperation=null;owner.mDCDEpithetOperation=null;
   owner.mDCDModes={};owner.mDCDPositions={};owner.mDCDFilters={};owner.mDCDPage='overview';
   owner.mDCDButton.trigger('click');p.ds.updateBrother(p.ds.getSelectedBrother());owner.mDCDList.trigger('scroll',{top:0});
   window.pendingActions=[];window.observedActions=[];
   if(!window.originalBrowserSQ)window.originalBrowserSQ=SQ.call;
   SQ.call=function(handle,method,data,callback){
    observedActions.push({handle:handle,method:method,data:data});
    if(['onDCDPersonalAction','onDCDEpithetAction','onDCDDistinctionAction','onDCDDismissCharacter'].indexOf(method)!==-1){pendingActions.push({handle:handle,method:method,data:data,callback:callback});return;}
    return originalBrowserSQ(handle,method,data,callback);
   };
   $(window).trigger('resize');
  },baseline);
  await page.waitForTimeout(350);
 }
 async function test(name,fn){
  console.log('RUN '+name);
  const started=Date.now(),before=count();try{await reset();await fn();report.cases.push({name,status:'passed',checks:count()-before,elapsedMs:Date.now()-started});console.log('PASS '+name);}
  catch(error){report.cases.push({name,status:'failed',error:error.stack,elapsedMs:Date.now()-started});await page.screenshot({path:path.join(config.output,'failure-'+name+'.png'),fullPage:true});}
 }
 const panel=()=>page.locator('.character-screen-container .dcd-panel');
 const click=async selector=>{await panel().locator(selector).click({timeout:5000});};
 const named=async name=>{await panel().getByRole('button',{name,exact:true}).click({timeout:5000});};
 for(const scale of [8,10,12,14])await test('recruitment081-readable-escaped-context-'+scale,async()=>{
  if(scale===14)await page.setViewportSize({width:3840,height:2160});
  const text='Joined during A Chorus Without a Patron in <b>Falkenland</b>. He sang for his supper.';
  await page.evaluate(({scale,text})=>{
   document.documentElement.style.fontSize=scale+'px';
   const p=dcdPreview,d=p.ds.getSelectedBrother().dossier;
   d.PersonalDetails.Recruitment=text;p.ds.updateBrother(p.ds.getSelectedBrother());$(window).trigger('resize');
  },{scale,text});
  await click('[data-page="overview"]');
  assert.strictEqual(await panel().locator('.dcd-recruitment').innerText(),text);
  assert.strictEqual(await panel().locator('.dcd-recruitment b').count(),0,'historical source is escaped');
  assert.strictEqual(await panel().locator('.dcd-recruitment').count(),1,'one readable origin record');
  await panel().locator('.dcd-recruitment').scrollIntoViewIfNeeded();
  assert(await panel().locator('.dcd-recruitment').isVisible());
  const size=await panel().locator('.dcd-recruitment').evaluate(el=>({width:el.clientWidth,scroll:el.scrollWidth}));
  assert(size.scroll<=size.width+1,'source wraps inside its record');
  await page.screenshot({path:path.join(config.output,'recruitment081-'+scale+'.png')});
 });
 await test('narrative-outcomes-readable-chronicle-events',async()=>{
  const success='He drew the Ashen Oath from the stone. The blade answered him, and its oath became his own.';
  const failure='The Ashen Oath would not move. He left the mountain alive, but the thought of his unworthiness never left him.';
  await page.evaluate(({success,failure})=>{
   const p=dcdPreview,d=p.ds.getSelectedBrother().dossier;
   d.History=[
    {Type:'narrative_outcome',Day:12,Category:'events',Data:{category:'events',title:'The Ashen Oath',text:success},RelatedParticipants:[{UID:d.UID,Role:'master',Name:d.Name}]},
    {Type:'narrative_outcome',Day:11,Category:'events',Data:{category:'events',title:'The Ashen Oath',text:failure},RelatedParticipants:[{UID:d.UID,Role:'recipient',Name:d.Name},{UID:d.UID+1,Role:'witness',Name:'<b>Bruno</b>'}]},
    {Type:'first_kill',Day:10,Category:'battles',Data:{enemy:'Bandit'}}
   ];
   window.narrativeChronicleBefore=JSON.stringify(d.History);p.ds.updateBrother(p.ds.getSelectedBrother());
  },{success,failure});
  await click('[data-page="chronicle"]');
  for(const filter of ['all','events']){
   await click('[data-filter="'+filter+'"]');
   assert.strictEqual(await panel().locator('.dcd-entry').count(),filter==='all'?3:2,'narrative outcomes reach '+filter);
   assert.strictEqual(await panel().locator('[data-history-index="0"]').innerText(),success,'owner-only success has no role metadata');
   assert.strictEqual((await panel().locator('[data-history-index="1"]').innerText()).replace(/\n/g,''),failure+'Also involved: <b>Bruno</b>','failure is readable with another participant named plainly');
   assert.strictEqual(await panel().locator('.dcd-story-related').count(),1);
   assert.strictEqual(await panel().locator('.dcd-story-related b').count(),0,'participant markup stays escaped');
   assert.deepStrictEqual(await panel().locator('.dcd-day').allTextContents(),filter==='all'?['Day 12','Day 11','Day 10']:['Day 12','Day 11']);
  }
  await click('[data-filter="battles"]');assert.strictEqual(await panel().locator('.dcd-entry').count(),1);
  assert(await page.evaluate(()=>JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier.History)===narrativeChronicleBefore),'display never mutates outcome provenance');
 });
 await test('restoration090-current-and-lifetime-history',async()=>{
  const recovery='Drank from the strange Water Skin. His lasting wounds were restored: Missing Eye.';
  await page.evaluate(recovery=>{
   const p=dcdPreview,d=p.ds.getSelectedBrother().dossier;
   d.CurrentPermanentInjuries=[];
   d.History=[{Type:'bodily_recovery',Day:150,Category:'injuries',Data:{text:recovery}},
     {Type:'permanent_injury',Day:20,Category:'injuries',Data:{name:'Missing Eye'}}];
   window.recovery090Before=JSON.stringify(d.History);p.ds.updateBrother(p.ds.getSelectedBrother());
  },recovery);
  await click('[data-page="chronicle"]');await click('[data-filter="injuries"]');
  assert.strictEqual(await panel().locator('.dcd-entry').count(),2,'recovery retains the original injury');
  assert((await panel().locator('.dcd-entry').first().innerText()).includes(recovery));
  assert.deepStrictEqual(await panel().locator('.dcd-day').allTextContents(),['Day 150','Day 20']);
  assert(await page.evaluate(()=>JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier.History)===recovery090Before));
 });
 for(const scale of [8,10,12,14])await test('route1-native-refresh-notes-navigation-'+scale,async()=>{
  if(scale===14)await page.setViewportSize({width:3840,height:2160});
  await page.addScriptTag({path:path.join(config.reference,'vanilla/ui/screens/character/modules/character_screen_left_panel/character_screen_stats_module.js')});
  await page.evaluate(scale=>{
   document.documentElement.style.fontSize=scale+'px';
   const p=dcdPreview,b=p.ds.getSelectedBrother(),d=b.dossier;
   d.PersonalDetails.Notes=[{ID:3,Day:1,EditedDay:null,Text:'First note.'},{ID:4,Day:1,EditedDay:1,Text:'Second note edited.'}];
   d.History=d.History.filter(e=>!e.DCDOwnedNote);
   d.PersonalDetails.Notes.forEach(n=>d.History.push({Type:'captain_note',DCDOwnedNote:true,Day:n.Day,Data:{noteID:n.ID,text:n.Text,title:"Captain's note"}}));
   d.PersonalDetails.Epithets={CanAdopt:true,NameOnly:'Hermann',CurrentTitle:d.Title,Choices:[{MilestoneID:'seasoned_killer',Title:'the Reaper',Preview:'Hermann the Reaper'}]};
   b.character.name='Hermann';b.character.title=d.Title;b.stats.meleeSkill=60;b.stats.rangeSkill=40;
   const header=window.route1Header=Object.create(CharacterScreenLeftPanelHeaderModule.prototype);
   header.mDataSource=p.ds;header.mNameContainer=$('<div id="route1-native-name"><div class="label"/></div>').css({position:'absolute',left:'0',top:'0'}).appendTo($('.character-screen'));
   header.mDismissButton=$('<div/>');header.setPortraitImage=header.setLevel=header.setXP=function(){};
   p.ds.addListener(CharacterScreenDatasourceIdentifier.Brother.Updated,function(ds,data){header.onBrotherUpdated(ds,data);});
   window.route1Stats={mDataSource:p.ds,setProgressbarValues:function(stats){window.route1DisplayedStats=JSON.parse(JSON.stringify(stats));}};
   p.ds.addListener(CharacterScreenDatasourceIdentifier.Brother.Updated,function(ds,data){CharacterScreenStatsModule.prototype.onBrotherUpdated.call(route1Stats,ds,data);});
   p.ds.updateBrother(b);$(window).trigger('resize');
  },scale);
  await click('[data-page="chronicle"]');await click('[data-filter="all"]');
  assert.strictEqual(await panel().locator('.dcd-captain-note').count(),2,'two owned notes render once each in All');
  assert.strictEqual(await panel().locator('.dcd-note-actions').count(),2,'the original note rows have inline edit/delete');
  await click('[data-filter="events"]');
  assert.strictEqual(await panel().locator('.dcd-captain-note').count(),0,'owned notes are excluded from Events');
  await click('[data-filter="notes"]');
  assert.strictEqual(await panel().locator('.dcd-captain-note').count(),2,'Notes contains both owned notes');
  await click('[data-filter="all"]');
  await page.screenshot({path:path.join(config.output,'route1-notes-'+scale+'.png')});
  await click('[data-page="overview"]');
  assert.strictEqual(await panel().locator('.dcd-counter[tabindex]').count(),0,'read-only counters do not enter the button tab order');
  await click('[data-page="milestones"]');
  const families=await panel().locator('[data-medal-family]').evaluateAll(nodes=>nodes.map(node=>{
   const rows=Array.from(node.querySelectorAll('[data-earned-medal]'));
   return rows.map(row=>({id:row.getAttribute('data-earned-medal'),inspect:row.querySelectorAll('[data-distinction-choice]').length,activate:Array.from(row.querySelectorAll('[role="button"]')).filter(b=>b.textContent.trim()==='Activate').length}));
  }));
  assert(families.length>0,'earned ranks are grouped by progression');
  for(const family of families){assert(family.every(row=>row.inspect===1),'every earned rank is directly selectable');assert(family.every(row=>row.activate===0),'rows contain no repeated action buttons');}
  assert.strictEqual(await panel().getByRole('button',{name:'Inspect',exact:true}).count(),0,'Inspect buttons have been removed');
  const sizing=await panel().locator('.dcd-milestone-actions').evaluate(el=>({height:el.getBoundingClientRect().height,width:el.clientWidth,scroll:el.scrollWidth,
   listHeight:document.querySelector('.character-screen-container .dcd-chronicle').getBoundingClientRect().height,
   cells:Array.from(el.querySelectorAll('.dcd-benefit-column')).map(c=>({width:c.clientWidth,scroll:c.scrollWidth}))}));
  assert(sizing.height<=25*scale+1 && sizing.listHeight>=6*scale,'comparison remains bounded beside a usable sequence viewport');
  assert(sizing.scroll<=sizing.width+1 && sizing.cells.every(c=>c.scroll<=c.width+1),'comparison wraps conditions without horizontal overflow');
  await page.screenshot({path:path.join(config.output,'route1-chooser-'+scale+'.png')});
  await page.evaluate(()=>dcdPreview.owner.mDCDList.trigger('scroll',{top:40}));
  await panel().locator('[data-distinction-choice="seasoned_killer"]').scrollIntoViewIfNeeded();
  const before=await page.evaluate(()=>dcdPreview.owner.mDCDList.aciScrollBar('container').scrollTop());
  await click('[data-distinction-choice="seasoned_killer"]');
  assert.strictEqual(await panel().locator('.dcd-inspector-art').count(),0,'selection never opens an inspector');
  assert.strictEqual(await page.evaluate(()=>dcdPreview.owner.mDCDList.aciScrollBar('container').scrollTop()),before,'selection preserves list scroll');
  const compared=await page.evaluate(()=>{const d=dcdPreview.ds.getSelectedBrother().dossier,m=d.Distinctions.Medals.find(m=>m.ID==='seasoned_killer');
   return {extra:m.ActiveText,passive:'Family passive · '+m.FamilyPassiveName+': '+m.FamilyPassiveText,active:d.Distinctions.ActiveID,
    calls:observedActions.filter(a=>a.method==='onDCDDistinctionAction').length};});
  assert.strictEqual(await panel().locator('[data-benefit="highlighted"] .dcd-benefit-selected').getAttribute('aria-label'),compared.extra,'highlight uses actual selected definition');
  assert.strictEqual(await panel().locator('[data-benefit="highlighted"] .dcd-benefit-passive').getAttribute('aria-label'),compared.passive,'highest family passive stays fixed');
  assert.strictEqual(compared.active,'killer','inspection does not change selected distinction');
  assert.strictEqual(compared.calls,0,'inspection sends no selection or reward action');
  await page.mouse.move(1150,30);await page.waitForTimeout(250);
  await page.screenshot({path:path.join(config.output,'careers012-comparison-'+scale+'.png')});
  await named('Activate');
  const titleSize=await panel().locator('.dcd-epithet-action').evaluate(el=>({width:el.getBoundingClientRect().width,height:el.getBoundingClientRect().height}));
   assert(Math.abs(titleSize.width-9.8*scale)<1 && Math.abs(titleSize.height-3.6*scale)<1,'title action fits the native short button plate');
  await page.evaluate(()=>{const call=pendingActions.shift(),b=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother())),d=b.dossier;d.Distinctions.ActiveID='seasoned_killer';d.Distinctions.Revision++;b.stats.meleeSkill=62;b.stats.rangeSkill=42;call.callback({Success:true,Dossier:d,Brother:b});});
  assert.strictEqual(await page.evaluate(()=>route1DisplayedStats.meleeSkill),62,'native stats listener receives updated melee skill');
  assert.strictEqual(await page.evaluate(()=>route1DisplayedStats.rangeSkill),42,'native stats listener receives updated ranged skill');
  await panel().locator('.dcd-epithet-action').click({timeout:5000});
  await page.evaluate(()=>{const call=pendingActions.shift(),b=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother())),d=b.dossier;d.Title='the Reaper';d.PersonalDetails.Epithets.CurrentTitle=d.Title;b.character.title=d.Title;call.callback({Success:true,Dossier:d,Brother:b});});
  assert((await page.locator('#route1-native-name').innerText()).includes('the Reaper'),'installed native header listener renders the adopted title immediately');
  await page.screenshot({path:path.join(config.output,'route1-repair-'+scale+'.png')});
  await page.evaluate(()=>route1Header.mNameContainer.remove());
 });
 for(const scale of [8,10,12,14])await test('native-stat-icons-all-surfaces-'+scale,async()=>{
  await page.evaluate(scale=>{
   document.documentElement.style.fontSize=scale+'px';
   var p=dcdPreview,d=p.ds.getSelectedBrother().dossier,fx=d.Distinctions;
   var labels=['Melee Skill','Ranged Skill','Melee Defence','Ranged Defence','Maximum Fatigue','Initiative','Resolve','Hitpoints'];
   fx.General=labels.map(function(label){return {Label:label,Value:3,Text:'+3 '+label};});
   fx.PerkAwarded=true;fx.PerkMilestoneID='seasoned_killer';fx.PerkDay=270;
    fx.Medals[0].PassiveText='Receive 3% less Hitpoint and armour damage from hostile beasts.';
   fx.Medals[0].ActiveText='Recover 3 additional Fatigue; Shieldwall costs 3 less Fatigue.';
   d.PersonalDetails.TurningPoints=[{ID:'history:0',HistoryIndex:0,Day:270,Kind:'vanilla_event',Title:'A lesson',Text:'Gained +2 Melee Skill and +1 Resolve.'}];
   d.History.push({Type:'vanilla_event',Day:270,Data:{category:'events',text:'Gained +2 Melee Skill and +1 Resolve.'}});
   p.ds.updateBrother(p.ds.getSelectedBrother());$(window).trigger('resize');
  },scale);
  await click('[data-page="overview"]');
  const rows=panel().locator('.dcd-bonus-total');assert.strictEqual(await rows.count(),8);
   await rows.locator('img').evaluateAll(async images=>Promise.all(images.map(img=>img.decode())));
  const icons=['melee_skill','ranged_skill','melee_defense','ranged_defense','fatigue','initiative','bravery','health'];
  for(let i=0;i<icons.length;i++){
   const row=rows.nth(i),img=row.locator('img');assert.strictEqual(await img.count(),1);
   assert((await img.getAttribute('src')).endsWith('/ui/icons/'+icons[i]+'.png'));
   assert((await row.getAttribute('aria-label')).startsWith('+3 '));assert.strictEqual((await row.innerText()).trim(),'+3');
   const geometry=await img.evaluate(el=>{var r=el.getBoundingClientRect(),p=el.parentNode.getBoundingClientRect();return {ready:el.complete&&el.naturalWidth>0,inside:r.top>=p.top-1&&r.bottom<=p.bottom+1,width:r.width,height:r.height};});
   assert(geometry.ready && geometry.inside && geometry.width>0 && geometry.height>0,'native stat icon decodes and fits its row');
  }
  assert.strictEqual(await panel().locator('.dcd-perk-award img').count(),1,'mythical award shows one native perk icon');
  await page.evaluate(()=>{var p=dcdPreview,d=p.ds.getSelectedBrother().dossier;d.Distinctions.Conditional=[{Label:'Beast Hunter',Text:d.Distinctions.Medals[0].PassiveText}];d.Distinctions.ActiveID=d.Distinctions.Medals[0].ID;p.ds.updateBrother(p.ds.getSelectedBrother());});
  assert.strictEqual(await panel().locator('.dcd-conditional-bonus').first().locator('.dcd-stat-icon').count(),2,'conditional damage descriptions use both native damage icons');
  const first=await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Distinctions.Medals[0].ID);
  const fatigue=panel().locator('img.dcd-stat-icon[src$="/fatigue.png"]');
  assert((await fatigue.count())>=2,'active recovery and fatigue cost show native icons');
  await page.screenshot({path:path.join(config.output,'native-stat-icons-details-'+scale+'.png')});
  await click('[data-page="overview"]');assert.strictEqual(await panel().locator('.dcd-turning-point-text img').count(),2);
  await click('[data-page="chronicle"]');await click('[data-filter="all"]');
  assert.strictEqual(await panel().locator('.dcd-entry[aria-label] img').count(),2,'native lesson Chronicle uses icons without changing saved text');
  // Render native BBCode through the actual tooltip parser/module. The Squirrel
  // projection harness independently checks the formatter's escaping and paths.
  await page.evaluate(()=>{nativeTooltip.mCurrentData={modId:'mod_dynamic_character_dossier'};nativeTooltip.buildFromData([{id:1,type:'title',text:'Native stat rendering'},
   {id:2,type:'text',text:'+3 [img]gfx/ui/icons/melee_skill.png[/img] and +1 [img]gfx/ui/icons/bravery.png[/img].'},
   {id:3,type:'text',text:'+1 [img]gfx/ui/icons/perks.png[/img].'},
   {id:4,type:'text',icon:'ui/icons/bravery.png',text:'Vanilla row icon reference'}],false,'ui');
   nativeTooltip.setupUITooltip(dcdPreview.owner.mDCDButton,nativeTooltip.mCurrentData);});
  const native=page.locator('.tooltip-module');
  assert.strictEqual(await native.locator('img[src$="/melee_skill.png"]').count(),1);
  assert.strictEqual(await native.locator('.text img[src$="/bravery.png"]').count(),1);
  assert.strictEqual(await native.locator('img[src$="/perks.png"]').count(),1);
   await native.locator('img').evaluateAll(async images=>Promise.all(images.map(img=>img.decode())));
  assert(await native.locator('img').evaluateAll(images=>images.every(img=>img.complete && img.naturalWidth>0)),
   'native BBCode icons load real game pixels');
  assert(await native.isVisible(),'native stat tooltip is visible before measuring its icons');
  assert(await native.evaluate(el=>{var reference=el.querySelector('.label img').getBoundingClientRect();return reference.height>0 && Array.from(el.querySelectorAll('.text img')).every(img=>Math.abs(img.getBoundingClientRect().height-reference.height)<.1);}),
   'DCD inline stat icons match the installed vanilla trait-tooltip row icon height');
  await page.screenshot({path:path.join(config.output,'native-milestone-stat-tooltip-'+scale+'.png')});
  await page.evaluate(()=>{nativeTooltip.mCurrentData={modId:'another_mod'};nativeTooltip.buildFromData([{id:1,type:'title',text:'Native tooltip'},
   {id:2,type:'text',icon:'ui/icons/bravery.png',text:'Native icon'}],false,'ui');});
  assert(!(await native.evaluate(el=>el.classList.contains('dcd-stat-tooltip'))),'DCD icon styling is removed for other native/mod tooltips');
  await page.evaluate(()=>{nativeTooltip.hideUITooltip();nativeTooltip.mCurrentData=null;});
 });
 await test('native-header-pointer-buttons-and-shortcut',async()=>{
  await page.locator('.is-perks .ui-control').click({timeout:5000});
  assert(!(await panel().isVisible()));assert(await page.evaluate(()=>dcdPreview.owner.mPerksModule.container.is(':visible')));
  await page.locator('.is-inventory .ui-control').click({timeout:5000});
  assert(!(await panel().isVisible()));assert(await page.evaluate(()=>dcdPreview.owner.mInventoryModule.container.is(':visible')));
  await page.keyboard.press('Alt+d');assert(await panel().isVisible());
  await click('[data-page="chronicle"]');await click('[data-filter="notes"]');await named('Add note');
  const popup=page.locator('.dcd-note-popup'),input=popup.locator('input');await input.fill('Keyboard shortcut isolation.');
  await page.keyboard.press('Alt+d');assert(await popup.isVisible());assert.strictEqual(await input.inputValue(),'Keyboard shortcut isolation.');
  await popup.locator('.l-cancel-button .ui-control').click({timeout:5000});assert.strictEqual(await popup.count(),0);
  const before=await page.evaluate(()=>observedActions.filter(c=>c.method==='onCloseButtonClicked').length);
  await page.locator('.is-close .ui-control').click({timeout:5000});
  assert.strictEqual(await page.evaluate(()=>observedActions.filter(c=>c.method==='onCloseButtonClicked').length),before+1);
 });
 await test('dossier-pointer-navigation-and-native-tooltip',async()=>{
  await click('[data-page="chronicle"]');assert(await page.evaluate(()=>dcdPreview.owner.mDCDPage==='chronicle'));
  await click('[data-filter="injuries"]');assert.strictEqual(await panel().locator('.dcd-entry').count(),1);
  await click('[data-page="overview"]');
  await panel().locator('[data-counter="kills"]').hover();
  await page.waitForFunction(()=>nativeTooltip.mIsVisible,null,{timeout:3000});
  assert(await page.evaluate(()=>nativeTooltip.mContainer.text().includes('Kills') && nativeTooltip.mContainer.text().includes('12,345')));
  await page.screenshot({path:path.join(config.output,'dossier-counter-tooltip.png')});
  await page.mouse.move(0,0);return 4;
 });
 await test('dossier-real-button-states',async()=>{
  await click('[data-page="milestones"]');
  await click('[data-distinction-choice="seasoned_killer"]');
  let checks=0;
   for(const selector of ['.dcd-entry-button','[data-page="overview"]','[data-page="milestones"]','[data-page="chronicle"]','.dcd-distinction-action']){
    const button=page.locator('.character-screen-container '+selector).first(),read=()=>button.evaluate(el=>{const b=el.getBoundingClientRect(),l=el.querySelector('.label').getBoundingClientRect(),s=getComputedStyle(el);return {b:{left:b.left,top:b.top,width:b.width,height:b.height},l:{left:l.left,top:l.top,right:l.right,bottom:l.bottom},outline:s.outlineStyle,bg:s.backgroundImage};});
    const normal=await read();
    if(selector!=='.dcd-entry-button'){
     assert.strictEqual(normal.b.width,selector==='.dcd-wide-button'?175:98,'native plate width fits the action text');
     assert.strictEqual(normal.b.height,36,'owned actions keep the native plate height');
     assert(normal.bg.includes(selector==='.dcd-wide-button'?'button_01_':'button_02_'),'short and wide actions use their matching native artwork');
    }
   const slot=await button.evaluate(el=>{const p=el.parentNode,s=getComputedStyle(p);return {width:p.clientWidth-parseFloat(s.paddingLeft)-parseFloat(s.paddingRight),height:p.clientHeight-parseFloat(s.paddingTop)-parseFloat(s.paddingBottom)};});
   assert(Math.abs(normal.b.width-slot.width)<1 && Math.abs(normal.b.height-slot.height)<1,'control fills the owned slot');checks++;
   for(const state of ['hover','focus','active','disabled']){
    if(state==='hover')await button.hover();else if(state==='focus')await button.focus();else await button.evaluate((el,state)=>{if(state==='active')$(el).addClass('is-active');else $(el).enableButton(false);},state);
    const next=await read();assert.deepStrictEqual(next.b,normal.b,'button state preserves geometry');checks++;
    assert(next.l.left>=next.b.left-.5 && next.l.right<=next.b.left+next.b.width+.5 && next.l.top>=next.b.top-.5 && next.l.bottom<=next.b.top+next.b.height+.5,'native label stays inside owned control');checks++;
    assert(next.outline==='none','no injected yellow outline');checks++;
    if(state==='disabled' && selector!=='.dcd-entry-button'){assert(next.bg.includes('button_01_inactive.png'));checks++;}
   }
   await button.evaluate(el=>$(el).enableButton(true).removeClass('is-active'));await page.mouse.move(0,0);
  }
  return checks;
 });
  await test('negative-probe-stretched-button-width',async()=>{
   const id=await page.addStyleTag({content:'.character-screen-container .dcd-panel .ui-control.button-2 {width:19rem!important}'});
  const detected=await panel().locator('[data-page="overview"]').evaluate(el=>Math.abs(el.getBoundingClientRect().width-el.parentNode.getBoundingClientRect().width)>1);
  await id.evaluate(el=>el.remove());assert(detected,'geometry detector must reject the original fixed-width failure');return 1;
 });
 await test('negative-probe-disconnected-pointer-handler',async()=>{
  await panel().locator('[data-page="chronicle"]').evaluate(el=>$(el).off('click'));
  await click('[data-page="chronicle"]');
  assert(await page.evaluate(()=>dcdPreview.owner.mDCDPage!=='chronicle'),'pointer-state assertion detects a removed click handler');
  // Restore through the production teardown/re-register path, never a fake handler.
  await page.evaluate(()=>{const p=dcdPreview;p.owner.unregister();p.owner.register($('.character-screen-container'));p.owner.mDCDButton.trigger('click');});return 1;
 });
 await test('captain-note-pointer-save-refusal-retry',async()=>{
  await click('[data-page="chronicle"]');await click('[data-filter="notes"]');await named('Add note');
  const popup=page.locator('.dcd-note-popup'),input=popup.locator('input');await input.fill('Held the line <b>bravely</b>.');
  const buttons=await popup.evaluate(el=>{var a=el.querySelector('.l-cancel-button .ui-control').getBoundingClientRect(),b=el.querySelector('.l-ok-button .ui-control').getBoundingClientRect();return {right:a.right,left:b.left};});
  assert(buttons.right<buttons.left,'native note popup buttons retain a visible gap');
  await popup.locator('.l-ok-button .ui-control').click({timeout:5000});
  const queued=await page.evaluate(()=>pendingActions.map(p=>({method:p.method,data:p.data})));assert.strictEqual(queued.length,1);assert.strictEqual(queued[0].method,'onDCDPersonalAction');assert.strictEqual(queued[0].data.dossierUID,baseline[0].dossier.UID);
  assert(await input.isDisabled());
  await page.evaluate(()=>pendingActions.shift().callback({Success:false,Message:'Fixture refusal: record unchanged.'}));
  assert(await popup.innerText().then(t=>t.includes('Fixture refusal')));assert(!(await input.isDisabled()));
  await popup.locator('.l-ok-button .ui-control').click({timeout:5000});
  await page.evaluate(()=>{var call=pendingActions.shift(),d=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier));d.PersonalDetails.NotesRevision++;d.PersonalDetails.Notes.push({ID:2,Day:270,EditedDay:null,Text:call.data.text});call.callback({Success:true,Dossier:d});});
  assert.strictEqual(await popup.count(),0);assert.strictEqual(await panel().locator('.dcd-captain-note').count(),2);assert.strictEqual(await panel().locator('.dcd-note-text b').count(),0);return 10;
 });
 await test('captain-note-stale-selection-reply',async()=>{
  await click('[data-page="chronicle"]');await click('[data-filter="notes"]');await named('Add note');
  await page.locator('.dcd-note-popup input').fill('A stale reply must not change another brother.');
  await page.locator('.dcd-note-popup .l-ok-button .ui-control').click({timeout:5000});
  await page.evaluate(()=>{var call=pendingActions.shift(),response=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier));response.PersonalDetails.NotesRevision++;response.PersonalDetails.Notes.push({ID:2,Day:270,Text:call.data.text});dcdPreview.ds.setSelectedBrotherIndex(1);call.callback({Success:true,Dossier:response});});
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.UID),baseline[1].dossier.UID);
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.PersonalDetails.Notes.length),1);
  assert.strictEqual(await page.locator('.popup-dialog').count(),0);return 3;
 });
 await test('earned-chooser-selection-and-title-pointer',async()=>{
  await page.evaluate(()=>{var p=dcdPreview,d=p.ds.getSelectedBrother().dossier;d.PersonalDetails.Epithets={CanAdopt:true,NameOnly:'Hermann',CurrentTitle:d.Title,Choices:[{MilestoneID:'seasoned_killer',Title:'the Reaper',Preview:'Hermann the Reaper'}]};p.ds.updateBrother(p.ds.getSelectedBrother());});
  await click('[data-page="milestones"]');
  assert.strictEqual(await panel().locator('[data-distinction-choice]').count(),baseline[0].dossier.MilestoneList.length);
  await click('[data-distinction-choice="seasoned_killer"]');
  await panel().locator('.dcd-epithet-action').click({timeout:5000});
  assert.strictEqual(await page.evaluate(()=>pendingActions[0].method),'onDCDEpithetAction');
  await page.evaluate(()=>{var call=pendingActions.shift(),b=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother())),d=b.dossier;d.Title='the Reaper';d.PersonalDetails.Epithets.CurrentTitle=d.Title;b.character.name='Hermann';b.character.title=d.Title;call.callback({Success:true,Dossier:d,Brother:b});});
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Title),'the Reaper');
  const select=panel().getByRole('button',{name:'Activate',exact:true});await select.click({timeout:5000});
  assert.strictEqual(await page.evaluate(()=>pendingActions[0].data.activeId),'seasoned_killer');
  await page.evaluate(()=>{var call=pendingActions.shift(),b=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother())),d=b.dossier;d.Distinctions.ActiveID='seasoned_killer';d.Distinctions.ActiveName='Reaper';d.Distinctions.Revision++;b.stats.meleeSkill=62;b.stats.rangeSkill=42;call.callback({Success:true,Dossier:d,Brother:b});});
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Distinctions.ActiveID),'seasoned_killer');return 5;
 });
  await test('ninth-and-vanilla075-readable-chronicle-events',async()=>{
   const texts=[
    'Fulfilled every oath of Young Anselm with the company. The accomplishment strengthened his Resolve by 1.',
    "Shared in the company's growing fortune: his daily wage permanently rose by 4 crowns.",
    'Agreed to carry the burden of a smaller company for higher pay. His daily wage permanently rose by 3 crowns.',
    'Made a masterwork bow for the company, marked with his own name. Years at the bowyer\'s bench had found their answer.',
    "Tamed a wild wolf and brought it into the company's care. The beast stayed when he called.",
    'Entered the lists and won the jousting tournament. For a day, the stands shouted his name.'
   ];
   const ritual='Returned alone from the Court of Nine as The Ninth. Eight companions died there; their training and talents remain within him.';
   await page.evaluate(({texts,ritual})=>{
    const p=dcdPreview,d=p.ds.getSelectedBrother().dossier;
    d.History=texts.map((text,i)=>({Type:'vanilla_event',Day:100+i,Category:'events',Data:{text,consequence:text,title:'A remembered turning point'}}));
    d.History.push({Type:'narrative_outcome',Day:110,Category:'events',Data:{text:ritual,title:'The Ninth Seat'},RelatedParticipants:Array.from({length:8},(_,i)=>({UID:d.UID+10+i,Role:'sacrifice',Name:'Companion '+(i+1)}))});
    window.ninthChronicleBefore=JSON.stringify(d.History);p.ds.updateBrother(p.ds.getSelectedBrother());
   },{texts,ritual});
   await click('[data-page="chronicle"]');await click('[data-filter="events"]');
   for(const text of texts)assert((await panel().innerText()).includes(text),'authored native memory remains readable');
   assert((await panel().innerText()).includes(ritual));
   for(let i=1;i<=8;i++)assert((await panel().innerText()).includes('Companion '+i),'all eight named peers are displayed');
   assert(!(await panel().innerText()).includes('Captain chose option'),'no test/choice metadata in new prose');
   assert.strictEqual(await page.evaluate(()=>JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier.History)),await page.evaluate(()=>ninthChronicleBefore),'UI does not edit memories');
   return 17;
  });
  await test('unwritten-blow-art-and-earned-title',async()=>{
  await page.evaluate(()=>{
   var p=dcdPreview,d=p.ds.getSelectedBrother().dossier,id='beyond_the_last_tale';
   if(d.MilestoneList.filter(function(row){return row.ID===id;}).length!==1 || d.Distinctions.Medals.filter(function(row){return row.ID===id;}).length!==1)
    throw Error('Expected exactly one real Apocryphal fixture award');
   d.PersonalDetails.Epithets={CanAdopt:true,NameOnly:'Hermann',CurrentTitle:d.Title,Choices:[{MilestoneID:id,Title:'the Unwritten',Preview:'Hermann the Unwritten'}]};
   p.ds.updateBrother(p.ds.getSelectedBrother());
  });
  await click('[data-page="milestones"]');await click('[data-distinction-choice="beyond_the_last_tale"]');
  assert.strictEqual(await panel().locator('.dcd-epithet-preview').innerText(),'Title: the Unwritten');
  await panel().locator('.dcd-epithet-action').click({timeout:5000});
  assert.strictEqual(await page.evaluate(()=>pendingActions[0].method),'onDCDEpithetAction');
  assert.strictEqual(await page.evaluate(()=>pendingActions[0].data.milestoneId),'beyond_the_last_tale');
  await page.evaluate(()=>{var call=pendingActions.shift(),b=JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother())),d=b.dossier;
   d.Title='the Unwritten';d.PersonalDetails.Epithets.CurrentTitle=d.Title;b.character.title=d.Title;call.callback({Success:true,Dossier:d,Brother:b});
   $('<div id="unwritten-icon-preview"><img width="56" height="56" alt="Unwritten Blow" src="http://127.0.0.1:49827/gfx/ui/skills/dcd_unwritten_blow.png"><img width="56" height="56" alt="Unwritten Blow disabled" src="http://127.0.0.1:49827/gfx/ui/skills/dcd_unwritten_blow_disabled.png"></div>').appendTo(document.body);
  });
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Title),'the Unwritten');
  for(const image of await page.locator('#unwritten-icon-preview img').all()){
   await image.evaluate(img=>img.decode());assert.deepStrictEqual(await image.evaluate(img=>[img.naturalWidth,img.naturalHeight]),[56,56]);
   assert((await image.getAttribute('src')).includes('dcd_unwritten_blow'));
  }
  await page.screenshot({path:path.join(config.output,'unwritten-blow-title-art.png')});
  await page.evaluate(()=>$('#unwritten-icon-preview').remove());
 });
 const nativeHeader=fs.readFileSync(path.join(config.reference,'vanilla/ui/screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.js'),'utf8');
 const start=nativeHeader.indexOf('self.mPayDismissalWage = false;'),tail='self.mCurrentPopupDialog.addPopupDialogContent(self.createDismissDialogContent(self.mCurrentPopupDialog));',end=nativeHeader.indexOf(tail,start);
 assert(start!==-1 && end!==-1,'native dismissal callback boundaries');
 await test('dismissal-native-pointer-asynchronous-confirmation',async()=>{
  await page.evaluate(source=>{
   const ds=dcdPreview.ds,bro=ds.getSelectedBrother(),key=CharacterScreenIdentifier.Entity.Character.Key;
   bro[key][CharacterScreenIdentifier.Entity.Character.Name]='Hermann';bro[key].dailyMoneyCost=10;bro[key].daysWithCompany=42;
   const host=window.dismissalBrowserHost={mDataSource:ds,mContainer:$('<div/>').appendTo($('.character-screen')),mCurrentPopupDialog:null,createDismissDialogContent:CharacterScreenLeftPanelHeaderModule.prototype.createDismissDialogContent};
   new Function('self','return function(){'+source+'};')(host)();
  },nativeHeader.slice(start,end+tail.length));
  const popup=page.locator('.dcd-dismiss-popup'),input=popup.locator('input.dcd-note-input');await input.fill('Dismissed for breaking his oath.');
  const buttons=await popup.evaluate(el=>{var a=el.querySelector('.l-cancel-button .ui-control').getBoundingClientRect(),b=el.querySelector('.l-ok-button .ui-control').getBoundingClientRect();return {right:a.right,left:b.left};});
  assert(buttons.right<buttons.left,'native dismissal popup buttons retain a visible gap');
  const centers=await popup.evaluate(el=>{const row=el.querySelector('.retirement-package').getBoundingClientRect(),check=el.querySelector('.icheckbox_flat-orange').getBoundingClientRect();return {row:(row.top+row.bottom)/2,check:(check.top+check.bottom)/2};});
  await page.screenshot({path:path.join(config.output,'route1-dismissal-compensation.png')});
  assert(Math.abs(centers.row-centers.check)<1,'actual iCheck wrapper is vertically centred in the compensation row');
  await popup.locator('.l-ok-button .ui-control').click({timeout:5000});
  assert.strictEqual(await page.evaluate(()=>pendingActions.filter(c=>c.method==='onDCDDismissCharacter').length),1);
  assert(await popup.isVisible());assert(await input.isDisabled());
  await page.evaluate(()=>pendingActions.shift().callback({Success:false,Message:'Fixture refusal: no departure committed.'}));
  assert(await popup.innerText().then(t=>t.includes('no departure committed')));
  await popup.locator('.l-cancel-button .ui-control').click({timeout:5000});assert.strictEqual(await popup.count(),0);
  await page.evaluate(()=>dismissalBrowserHost.mContainer.remove());return 5;
 });
 await test('foreign-header-tab-geometry-and-callback',async()=>{
  await page.evaluate(()=>{
   const p=dcdPreview,h=p.owner.mHeaderModule.mContainer;
   window.foreignHeaderCalls=0;
   window.foreignHeader=$('<div class="l-button is-professions"/>').css({left:'34rem',width:'17.4rem',height:'4.3rem'}).appendTo(h.find('.buttons-container.is-middle'));
   foreignHeader.createTabTextButton('Professions',function(){foreignHeaderCalls++;},null,'tab-button',7);
   p.owner.mProfessionsModule={container:$('<div/>').appendTo(p.owner.mContainer),hide:function(){this.container.hide();}};
   $(window).trigger('resize');
  });
  await page.waitForTimeout(350);
  const state=await page.evaluate(()=>{var o=dcdPreview.owner,h=o.mHeaderModule.mContainer[0].getBoundingClientRect(),r=o.mDCDLayout[0].getBoundingClientRect();return {reflow:o.mHeaderModule.mContainer.hasClass('dcd-native-tab-row'),fallback:o.mDCDHeaderFallback,overlap:o.mHeaderModule.mContainer.find('.buttons-container .l-button').toArray().some(el=>{var t=el.getBoundingClientRect();return r.left<t.right && r.right>t.left && r.top<t.bottom && r.bottom>t.top;}),inventory:o.mHeaderModule.mSwitchToInventoryButton.parent()[0].getBoundingClientRect().left-h.left};});
  assert(!state.reflow);assert(Math.abs(state.inventory-160)<.5);assert(state.fallback || !state.overlap);
  await page.locator('.is-professions .ui-control').click({timeout:5000});assert.strictEqual(await page.evaluate(()=>foreignHeaderCalls),1);assert(!(await panel().isVisible()));
  await page.evaluate(()=>{foreignHeader.remove();dcdPreview.owner.mProfessionsModule.container.remove();delete dcdPreview.owner.mProfessionsModule;$(window).trigger('resize');});return 5;
 });
 await test('crowded-header-shortcut-and-restoration',async()=>{
  try{
   await page.evaluate(()=>{
    const h=dcdPreview.owner.mHeaderModule.mContainer;
    window.crowdedHeader=$('<button type="button"/>').text('Foreign controls').css({position:'absolute',left:0,top:0,width:'100%',height:'5rem'}).appendTo(h);
    $(window).trigger('resize');
   });
   await page.waitForTimeout(350);
   assert(await page.evaluate(()=>dcdPreview.owner.mDCDHeaderFallback && !dcdPreview.owner.mDCDLayout.is(':visible')),
    'a fully occupied header hides the entry without covering foreign controls');
   await page.evaluate(()=>dcdPreview.owner.switchToPerks());
   await page.keyboard.press('Alt+d');assert(await panel().isVisible(),'shortcut opens Dossier when the entry cannot fit');
  }finally{await page.evaluate(()=>{if(window.crowdedHeader)crowdedHeader.remove();$(window).trigger('resize');});}
  await page.waitForTimeout(350);
  assert(await page.evaluate(()=>!dcdPreview.owner.mDCDHeaderFallback && dcdPreview.owner.mDCDLayout.is(':visible') && !dcdPreview.owner.mDCDLayout.hasClass('is-compact')),
   'removing the obstruction restores the full entry');
  await page.locator('.is-perks .ui-control').click();assert(!(await panel().isVisible()));
  await page.locator('.dcd-entry-button').click();assert(await panel().isVisible(),'restored entry retains its native pointer handler');
 });
 await test('native-panel-reregistration-and-stale-action',async()=>{
  await click('[data-page="milestones"]');await click('[data-distinction-choice="seasoned_killer"]');await named('Activate');
  const initial=await page.evaluate(()=>{
   const p=dcdPreview,call=pendingActions.shift();
   window.oldPanelReply=call;window.oldPanelDossier=JSON.parse(JSON.stringify(p.ds.getSelectedBrother().dossier));
   return {active:oldPanelDossier.Distinctions.ActiveID,
    selected:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Selected].length,
    updated:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Updated].length};
  });
  assert(await page.evaluate(()=>oldPanelReply && oldPanelReply.method==='onDCDDistinctionAction'));
  for(let i=0;i<5;i++){
   const state=await page.evaluate(()=>{
    const p=dcdPreview;p.owner.unregister();
    const removed={entries:$('.dcd-entry-slot').length,panels:$('.dcd-panel').length,
     selected:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Selected].length,
     updated:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Updated].length};
    p.owner.register($('.character-screen-container'));p.owner.mDCDButton.trigger('click');
    return {removed,entries:$('.dcd-entry-slot').length,panels:$('.dcd-panel').length,
     selected:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Selected].length,
     updated:p.ds.mEventListener[CharacterScreenDatasourceIdentifier.Brother.Updated].length};
   });
   assert.deepStrictEqual(state.removed,{entries:0,panels:0,selected:initial.selected-1,updated:initial.updated-1});
   assert.deepStrictEqual({entries:state.entries,panels:state.panels,selected:state.selected,updated:state.updated},
    {entries:1,panels:1,selected:initial.selected,updated:initial.updated});
  }
  await page.evaluate(()=>{oldPanelDossier.Distinctions.ActiveID='seasoned_killer';oldPanelDossier.Distinctions.Revision++;oldPanelReply.callback({Success:true,Dossier:oldPanelDossier});});
  assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().dossier.Distinctions.ActiveID),initial.active,
   'a reply from a destroyed panel cannot change the new view');
  await page.waitForTimeout(350);await page.locator('.is-inventory .ui-control').click();assert(!(await panel().isVisible()));
  await page.keyboard.press('Alt+d');assert(await panel().isVisible());
 });
 await test('dossier-three-tabs-and-ranked-sequences',async()=>{
  assert.strictEqual(await panel().locator('[data-page]').count(),3);
  assert.strictEqual(await panel().locator('[data-milestone]').count(),0,'Overview has no duplicated medal list');
  assert(!(await panel().innerText()).includes('COMPANY RECORD'),'removed heading does not return');
  await click('[data-page="milestones"]');
  assert.strictEqual(await panel().locator('[data-medal-family]').count(),8,'all eight canonical chains are visible');
  for(const [family,ids] of [['scars',['scarred_once','war_worn','iron_remains']],['survivals',['survivor','twice_born']],['champions',['champions_bane','champion_hunter']]]){
   assert.deepStrictEqual(await panel().locator('[data-medal-family="'+family+'"] [data-milestone]').evaluateAll(nodes=>nodes.map(n=>n.getAttribute('data-milestone'))),ids,'previously missing chain '+family);
  }
  assert.strictEqual(await panel().locator('.dcd-filter').count(),0,'no hidden secondary navigation');
  assert.strictEqual(await panel().getByRole('button',{name:'Inspect',exact:true}).count(),0);
  assert.strictEqual(await panel().locator('[data-milestone]').count(),baseline[0].dossier.MilestoneList.length,'no owned medal is lost');
  await click('[data-page="chronicle"]');assert.strictEqual(await panel().locator('[data-filter="milestones"]').innerText(),'Awards');
  await click('[data-filter="all"]');
  assert(!(await panel().locator('.dcd-captain-note').innerText()).includes("Captain's note · Day"),'All uses its existing day group rather than a duplicate note date');
 });
 await test('dossier-action-strip-selection-and-superseded-title',async()=>{
  await page.evaluate(()=>{
   const p=dcdPreview,d=p.ds.getSelectedBrother().dossier;
   d.Distinctions.Medals.find(m=>m.ID==='scarred_once').Selectable=false;
   d.PersonalDetails.Epithets={CanAdopt:true,CurrentTitle:d.Title,Choices:[{MilestoneID:'scarred_once',Title:'the Scarred'}]};
   p.ds.updateBrother(p.ds.getSelectedBrother());
  });
  await click('[data-page="milestones"]');
  const medal=panel().locator('[data-milestone="scarred_once"]');await medal.scrollIntoViewIfNeeded();
  const before=await page.evaluate(()=>({list:dcdPreview.owner.mDCDList[0],top:dcdPreview.owner.mDCDList.aciScrollBar('container').scrollTop()}));
  await medal.click();
  assert.strictEqual(await page.evaluate(()=>dcdPreview.owner.mDCDList.aciScrollBar('container').scrollTop()),before.top);
  assert.strictEqual(await medal.getAttribute('aria-pressed'),'true');
  assert.strictEqual(await panel().locator('.dcd-milestone-actions').count(),1);
  assert.strictEqual(await panel().getByRole('button',{name:'Activate',exact:true}).getAttribute('aria-disabled'),'true','earlier rank cannot activate');
  assert.strictEqual(await panel().locator('.dcd-epithet-action').getAttribute('aria-disabled'),'false','earned title remains available');
  await panel().locator('.dcd-epithet-action').click();assert.strictEqual(await page.evaluate(()=>pendingActions[0].data.milestoneId),'scarred_once');
  await page.evaluate(()=>pendingActions.shift().callback({Success:false,Message:'Fixture refusal'}));
  await medal.focus();await page.waitForFunction(()=>nativeTooltip.mIsVisible);
  assert(await page.evaluate(()=>nativeTooltip.mCurrentData.milestoneId==='scarred_once'),'native keyboard-focus tooltip uses the selected medal');
  await click('[data-page="chronicle"]');assert(!(await page.evaluate(()=>nativeTooltip.mIsVisible)),'page change cancels tooltip');
 });
 await require('./archives.cjs').runArchives(page,config,report,baseline);
 await require('./honours.cjs').runHonours(page,config,report);
 await require('./native_batch.cjs').runNativeBatch(page,config,report,baseline);
}
module.exports={runExtended};
