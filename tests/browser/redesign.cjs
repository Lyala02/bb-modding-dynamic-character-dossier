'use strict';
const fs=require('fs'),path=require('path'),nativeAssert=require('assert');
let observedChecks=0;
const assert=new Proxy(nativeAssert,{apply(target,receiver,args){observedChecks++;return Reflect.apply(target,receiver,args);},get(target,key){const value=target[key];return typeof value==='function'?function(...args){observedChecks++;return value.apply(target,args);}:value;}});
async function runRedesign({page,output,errors,assets,catalogue,displayCatalogue,vanilla,baseline}) {
  page.setDefaultTimeout(5000);
  const report={scope:'Rendered native controls/fonts with explicit Squirrel callback stand-ins; no native gameplay claim',cases:[],screenshots:[]};
  const tooltipFile=path.join(output,'tooltips.json');
  if(!baseline&&!fs.existsSync(tooltipFile))throw Error('Current critic requires production tooltips.json; use tools/browser-workflow.py --suite current-critic');
  const productionTooltips=fs.existsSync(tooltipFile)?JSON.parse(fs.readFileSync(tooltipFile,'utf8')):{Milestones:{},Traits:{}};
  await page.route('coui://**',route=>{
    const uri=new URL(route.request().url()),name=uri.host+uri.pathname,base=path.dirname(vanilla),file=path.resolve(base,name);
    if(file.startsWith(base+path.sep)&&fs.existsSync(file))return route.fulfill({contentType:'image/png',body:fs.readFileSync(file)});
    errors.push('Missing tooltip asset '+name);return route.abort();
  });
  await page.addScriptTag({path:path.join(vanilla,'screens/character/modules/character_screen_left_panel/character_screen_skills_module.js')});
  await page.addStyleTag({url:'http://127.0.0.1:49827/ui/screens/character/modules/character_screen_left_panel/character_screen_skills_module.css'});
  await page.addStyleTag({url:'http://127.0.0.1:49827/ui/screens/character/modules/character_screen_right_panel/character_screen_perks_module.css'});
  await page.evaluate(async ({catalogue,productionTooltips})=>{
    var sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
    var list=JSON.parse(JSON.stringify(catalogue));list.forEach(function(m,i){m.Day=10+i;});
    for(var i=0;i<16;i++)list.push({ID:'story_'+i,Name:'A kept promise '+i,Icon:'ui/milestones/dcd_0614/trade_remembered.png',ProgressionFamily:null,Rank:0,Day:100+i,Description:'A promise kept.'});
    var d={UID:1,Name:'Hermann',Title:'the Ashen',Background:'Farmhand',Summary:'Hermann served for 268 days. He survived the Black Monolith and returned from death’s door.',
      DaysWithCompany:268,Counters:{battles:112,victories:95,retreats:17,kills:221,injuries:8},CurrentPermanentInjuries:['Missing Eye'],
      CurrentUpkeep:{DailyWage:36.16749954223633,DailyProvisions:1.375},NotableKill:{enemy:'Orc Warlord',xp:500,day:220,imported:false},
      MilestoneList:list,History:[
        {Day:268,Type:'notable_kill',Category:'battles',Data:{enemy:'Orc Warlord'},Text:'Vanquished an Orc Warlord, his strongest opponent to date.',BriefText:'Strongest kill: Orc Warlord.'},
        {Day:267,Type:'struck_down_survived',Category:'battles',Data:{},Text:'Was struck down, but lived to return to the company.',BriefText:'Struck down; survived.'},
        {Day:245,Type:'narrative_event',Category:'events',Data:{title:'A kept promise'},Text:'He brought the old message home. The widow kept the letter and sent him back to the road with bread.',BriefText:'A kept promise'},
        {Day:210,Type:'milestone',Category:'milestones',Data:{milestone:'company_relic'},Text:'Marked two hundred and fifty days with the company.',BriefText:'Company Relic earned.'},
        {Day:200,Type:'permanent_injury',Category:'injuries',Data:{name:'Missing Eye'},Text:'Lost an eye.',BriefText:'Lost an eye.'}],
      PersonalDetails:{Epoch:7,NotesRevision:0,Notes:[],NoteLimit:8,NoteTextLimit:512,
        Stats:[{ID:'arena_victories',Name:'Lifetime arena victories',Value:51,Coverage:'Native lifetime total.'},
          {ID:'champion_kills',Name:'Recorded champion kills',Value:5,Coverage:'Recorded while tracking was active.'},
          {ID:'company_retreats',Name:'Recorded company retreats',Value:0,Coverage:'Recorded while tracking was active.'},
          {ID:'undead_battles',Name:'Recorded undead battles',Value:13,Coverage:'The initial hostile force was predominantly undead.'},
          {ID:'survivals',Name:'Recorded rescues',Value:3,Coverage:'Recorded while tracking was active.'},
          {ID:'current_permanent_injuries',Name:'Current lasting injuries',Value:1,Coverage:'Includes older wounds.'}],
        BestBattle:{Kills:8,Day:223,Outcome:'victory',Fatal:false,Encounter:'Road to Kirkwall',Source:'observed'},
        Recruitment:'Hired at Kirkwall.',ExtensionRows:[{ID:'training_fixture',Owner:'training',Title:'Lessons kept',Text:'+2 Resolve',Icon:'ui/icons/bravery.png',Kind:'training',Enabled:true,Available:true,Day:150}],
        Families:[],TurningPoints:[],Epithets:{NameOnly:'Hermann',CurrentTitle:'the Ashen',CanAdopt:true,Choices:[]}},
      Distinctions:{EffectsEnabled:true,CanSelect:true,Locked:false,Revision:1,ActiveID:'company_relic',Medals:[]}};
    if (productionTooltips.Chronicle) d.History = productionTooltips.Chronicle;
    // Populate the formerly clipped section; every memory remains in Chronicle.
    d.PersonalDetails.TurningPoints = [{Title:'A lasting wound',Day:80,Kind:'permanent_injury',HistoryIndex:3}];
    d.Distinctions.Medals=list.filter(function(m){return m.PassiveText;}).map(function(m){return {ID:m.ID,Name:m.Name,Selectable:m.ID===m.FamilyPassiveID,EffectivePassive:m.ID===m.FamilyPassiveID,PassiveText:m.PassiveText,ActiveText:m.ActiveText};});
    d.PersonalDetails.Epithets.Choices=d.Distinctions.Medals.filter(function(m){return m.Selectable;}).map(function(m){return {MilestoneID:m.ID,Title:'the '+m.Name};});
    var brother={id:1,character:{name:'Hermann',title:'the Ashen',perkPoints:1},stats:{},dossier:d,activeSkills:{},passiveSkills:{body:[{id:'effects.dcd_distinction',imagePath:'ui/milestones/dcd_0614/company_relic.png'}]},statusEffects:{}};
    var ds=new CharacterScreenDatasource(false),owner=new CharacterScreenRightPanelModule(null,ds);
    ds.mBrothersList=[brother];ds.mSelectedBrotherIndex=0;ds.mSQHandle='redesign-character';
    var calls=[],baseCall=SQ.call;
    SQ.call=function(handle,method,data,callback){
      calls.push({method:method,data:data});
      if(method==='onDCDDistinctionAction'){
        var current=ds.getSelectedBrother(),next=JSON.parse(JSON.stringify(current.dossier));next.Distinctions.ActiveID=data.activeId;next.Distinctions.Revision++;
        var badge=next.MilestoneList.filter(function(m){return m.ID===data.activeId;})[0];
        var passive=badge?[{id:'effects.dcd_distinction',imagePath:badge.Icon}]:[];
        callback({Success:true,Dossier:next,Brother:{id:current.id,character:{name:'Hermann',title:'the Ashen'},passiveSkills:{body:passive},activeSkills:{},statusEffects:{}}});return;
      }
      if(method==='onQueryMSUTooltipData' && data.elementId==='Memory'){
        var memory=ds.getSelectedBrother().dossier.History[data.historyIndex];callback([{id:1,type:'title',text:memory.Data.title||'Memory'},{id:2,type:'description',text:memory.Text}]);return;
      }
      if(method==='onQueryMSUTooltipData' && data.elementId==='Milestone' && productionTooltips.Milestones[data.milestoneId]){
        callback(productionTooltips.Milestones[data.milestoneId]);return;
      }
      if(method==='onQueryStatusEffectTooltipData'){
        callback(productionTooltips.Traits[ds.getSelectedBrother().dossier.Distinctions.ActiveID]||[]);return;
      }
      return baseCall.apply(this,arguments);
    };
    owner.register($('.character-screen-container'));await sleep(300);owner.mDCDButton.trigger('click');owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');
    var traitHost=$('<div class="redesign-trait-host"/>').css({position:'absolute',left:'74rem',top:'10rem',width:'28rem',height:'9rem'}).appendTo('.character-screen-container');
    var traits=new CharacterScreenSkillsModule(null,ds);traits.register(traitHost);traits.onBrotherSelected(ds,brother);
    window.dcdPreview={owner:owner,ds:ds,living:d,traits:traits,calls:calls};
  },{catalogue,productionTooltips});
  if(baseline){
    report.milestones=await page.evaluate(()=>({words:dcdPreview.owner.mDCDPanel[0].innerText.trim().split(/\s+/).length,controls:dcdPreview.owner.mDCDPanel.find('button:visible,[role="button"]:visible,[role="tab"]:visible').not('.dcd-medal').length}));
    await page.locator('.character-screen-container').screenshot({path:path.join(output,'milestones-before.png')});
    await page.locator('[data-page="overview"]').click();await page.waitForTimeout(50);
    report.record=await page.evaluate(()=>({words:dcdPreview.owner.mDCDPanel[0].innerText.trim().split(/\s+/).length}));
    await page.locator('.character-screen-container').screenshot({path:path.join(output,'record-before.png')});
    await page.locator('[data-page="chronicle"]').click();await page.waitForTimeout(50);
    report.chronicle=await page.evaluate(()=>({words:dcdPreview.owner.mDCDPanel[0].innerText.trim().split(/\s+/).length,controls:dcdPreview.owner.mDCDPanel.find('button:visible,[role="button"]:visible,[role="tab"]:visible').not('.dcd-medal').length}));
    report.status='baseline-observed';fs.writeFileSync(path.join(output,'baseline-report.json'),JSON.stringify(report,null,2)+'\n');return {page,checks:3,errors,assets,report};
  }
  for(const scale of [8,10,12,14,17]) {
    const firstCheck=observedChecks;
    await page.evaluate(scale=>{document.documentElement.style.fontSize=scale+'px';$(window).trigger('resize');},scale);
    await page.waitForTimeout(100);
    const result=await page.evaluate(()=>{
      var p=dcdPreview.owner.mDCDPanel,grid=p.find('.dcd-medal-grid')[0],badges=p.find('[data-milestone]'),bounds=grid.parentNode.getBoundingClientRect();
      var highest={};dcdPreview.ds.getSelectedBrother().dossier.MilestoneList.forEach(function(m){var key=m.ProgressionFamily||m.ID;if(!highest[key]||m.Rank>highest[key].Rank)highest[key]=m;});
      var clipped=badges.toArray().filter(function(el){var b=el.getBoundingClientRect();return b.bottom>bounds.bottom+.5||b.right>bounds.right+.5||b.left<bounds.left-.5;});
      return {count:badges.length,expected:Object.keys(highest).length,clipped:clipped.map(function(el){return el.dataset.milestone;}),nativeLists:p.find('.ui-control.list').length,active:p.find('.is-active-medal').length,
        words:p[0].innerText.trim().split(/\s+/).length,controls:p.find('button:visible,[role="button"]:visible,[role="tab"]:visible').not('.dcd-medal').length,panels:p.find('.dcd-bonus-card,.dcd-benefit-comparison,.dcd-distinction-card').length,background:getComputedStyle(p[0]).backgroundImage,unloaded:p.find('img').toArray().filter(function(img){return !img.complete||!img.naturalWidth;}).map(function(img){return img.src;})};
    });
    assert.equal(result.count,result.expected,'highest-family badge count');assert.equal(result.count,36,'maximum built-in plus sixteen story medals');assert.deepEqual(result.clipped,[],'all badges fully visible at '+scale);
    assert.equal(result.nativeLists,0,'milestones have no scrollbar');assert.equal(result.active,1,'one selected halo');assert.equal(result.panels,0,'no total/comparison/selected-effect panels');assert.deepEqual(result.unloaded,[],'all icons decode');
    assert.equal(result.background,'none','living dossier uses its existing native character surface');
    assert(await page.locator('.dcd-selection-controls .label').evaluateAll(labels=>labels.every(e=>e.scrollWidth<=e.clientWidth+1)),'short action names fit their controls');report.cases.push({scale,checks:observedChecks-firstCheck,...result});
    report.cases.push({name:'vanilla-badge-proportions',scale,...await require('./badge_geometry.cjs').check({page,assert})});
    if(scale===10||scale===17) await page.locator('.character-screen-container').screenshot({path:path.join(output,'milestones-'+scale+'.png')});
    await page.locator('[data-page="overview"]').click();await page.waitForTimeout(80);
    const record=await require('./record_grid.cjs').checkRecord({page,assert,scale});
    if(scale===10||scale===17){await page.locator('.character-screen-container').screenshot({path:path.join(output,'record-'+scale+'.png')});report.screenshots.push('record-'+scale+'.png');}
    report.cases.push({name:'fixed-record-grid',scale,...record});
    await page.locator('[data-page="milestones"]').click();await page.waitForTimeout(60);
  }
  report.recordGeometry=await require('./record_grid.cjs').checkGeometry({page,assert});
  report.honoursNotice=await require('./honours_notice.cjs').check({page,assert});
  await page.evaluate(()=>{document.documentElement.style.fontSize='10px';$(window).trigger('resize');});await page.waitForTimeout(100);
  await page.locator('[data-milestone="arena_legend"]').click();
  await page.locator('.dcd-select-effect').click();
  const action=await page.evaluate(()=>({selected:dcdPreview.ds.getSelectedBrother().dossier.Distinctions.ActiveID,halo:dcdPreview.owner.mDCDPanel.find('.is-active-medal').attr('data-milestone'),trait:dcdPreview.traits.mPassiveSkillsRow.find('img').map(function(){return this.src;}).get(),calls:dcdPreview.calls.filter(function(c){return c.method==='onDCDDistinctionAction';}).length}));
  assert.equal(action.selected,'arena_legend');assert.equal(action.halo,'arena_legend');assert.equal(action.trait.length,1);assert(action.trait[0].endsWith('/arena_legend.png'));assert.equal(action.calls,1);
  assert.equal(await page.locator('.dcd-clear-selection .label').innerText(),'Clear active','clear action is distinguishable from the window close glyph');
  await page.locator('.dcd-clear-selection').hover();await page.waitForTimeout(160);
  assert((await page.locator('.tooltip-module').innerText()).includes('Clear active distinction'),'the clear icon has a native hover label');
  assert.equal(await page.evaluate(()=>dcdPreview.calls.filter(c=>c.method==='onQueryMSUTooltipData'&&c.data&&c.data.elementId==='ClearActiveDistinction').length),0,'constant clear tooltip uses no new Squirrel endpoint');
  await page.mouse.move(0,0);await page.waitForTimeout(180);
  await page.locator('.character-screen-container').screenshot({path:path.join(output,'milestones.png')});report.screenshots.push('milestones.png');
  await page.locator('.redesign-trait-host').screenshot({path:path.join(output,'selected-trait.png')});report.screenshots.push('selected-trait.png');
  await page.locator('[data-milestone="arena_legend"]').hover();await page.waitForTimeout(160);
  assert((await page.locator('.tooltip-module').innerText()).includes('Earlier ranks'),'milestone native hover includes earlier names');
  await page.locator('.character-screen').screenshot({path:path.join(output,'milestone-hover.png')});report.screenshots.push('milestone-hover.png');
  await page.locator('.redesign-trait-host img').hover();await page.waitForTimeout(160);
  const traitText=await page.locator('.tooltip-module').innerText();assert(traitText.includes('Legend of the Arena')&&!traitText.includes('Earlier ranks'),'trait hover is active effect only');
  await page.locator('.character-screen').screenshot({path:path.join(output,'trait-hover.png')});report.screenshots.push('trait-hover.png');
  await page.locator('[data-page="overview"]').click();await page.waitForTimeout(80);
  report.record=await page.evaluate(()=>({words:dcdPreview.owner.mDCDPanel[0].innerText.trim().split(/\s+/).length,biography:dcdPreview.owner.mDCDPanel.find('.dcd-biography').length,totals:dcdPreview.owner.mDCDPanel.find('.dcd-bonus-card').length,emptyRemembered:dcdPreview.owner.mDCDPanel.find('.dcd-turning-points').length}));
  assert.equal(report.record.biography,0);assert.equal(report.record.totals,0);assert.equal(report.record.emptyRemembered,0,'Record does not duplicate Chronicle memories below its statistical record');
  await page.locator('.character-screen-container').screenshot({path:path.join(output,'record.png')});report.screenshots.push('record.png');
  await require('./record_grid.cjs').checkVariants({page,assert});
  report.dismissal=[];
  for(const scale of [8,10,12,14,17])for(const kind of ['paid','long','free']){
    await page.evaluate(({scale,kind})=>{
      document.documentElement.style.fontSize=scale+'px';$(window).trigger('resize');
      var ds=dcdPreview.ds,c=ds.getSelectedBrother()[CharacterScreenIdentifier.Entity.Character.Key];
      var original=JSON.parse(JSON.stringify(c)),name=kind==='long'?'<b>'+new Array(25).join('Hermann')+'</b>':'Aslam';
      c[CharacterScreenIdentifier.Entity.Character.Name]=name;c[CharacterScreenIdentifier.Entity.Character.Title]=kind==='long'?'<i>Al-Benali & the Steady</i>':'Al-Benali';
      c.dailyMoneyCost=kind==='free'?0:15;c.daysWithCompany=268;
      ds.notifyBackendPopupDialogIsVisible(true);
      var popup=$('.character-screen').createPopupDialog('Dismiss',null,null,'dismiss-popup');
      var host={mDataSource:ds,mContainer:$('<div/>').appendTo('.character-screen'),mCurrentPopupDialog:popup,mPayDismissalWage:false};
      popup.addPopupDialogOkButton(function(){});
      popup.addPopupDialogCancelButton(function(dialog){host.mCurrentPopupDialog=null;dialog.destroyPopupDialog();ds.notifyBackendPopupDialogIsVisible(false);});
      popup.addPopupDialogContent(CharacterScreenLeftPanelHeaderModule.prototype.createDismissDialogContent.call(host,popup));
      window.dcdDismissPreview={popup:popup,host:host,original:original,fullName:name+' '+c[CharacterScreenIdentifier.Entity.Character.Title]};
    },{scale,kind});await page.waitForTimeout(80);
    const dialog=await page.evaluate(()=>{
      var v=dcdDismissPreview,p=v.popup,box=p.findPopupDialog()[0].getBoundingClientRect(),body=p.find('.dismiss-character-container > .label')[0].getBoundingClientRect(),pay=p.find('.retirement-package')[0].getBoundingClientRect(),reason=p.find('.dcd-dismiss-reason > .text-font-medium')[0].getBoundingClientRect(),input=p.find('.dcd-note-input')[0].getBoundingClientRect(),message=p.find('.dcd-dismiss-message')[0].getBoundingClientRect(),footer=p.findPopupDialogFooterContainer()[0].getBoundingClientRect();
      return {caption:p.find('.title-label').text(),fullName:p.find('.title-label').attr('title'),expected:v.fullName,body:p.find('.dismiss-character-container > .label').text(),payment:p.find('.retirement-package .blub').text(),reason:p.find('.dcd-dismiss-reason > .text-font-medium').text(),markup:p.find('.title-label b,.title-label i').length,
        rowsSeparate:body.bottom<=pay.top+.5&&pay.bottom<=reason.top+.5&&reason.bottom<=input.top+.5,
        bounded:input.left>=box.left&&input.right<=box.right+.5&&message.bottom<=footer.top+.5};
    });
    assert.equal(dialog.caption,(kind==='free'?'Really free ':'Really dismiss ')+dialog.expected+'?');assert.equal(dialog.fullName,dialog.expected,'native name and title remain complete');
    assert.equal(dialog.body,'This brother will permanently leave the company and place his current equipment in the stash.');
    assert(dialog.payment.includes('2680')&&dialog.payment.includes(kind==='free'?'Reparations':'Compensation'),'native amount and payment wording remain');
    assert.equal(dialog.reason,'Reason for dismissal (optional)');assert.equal(dialog.markup,0);assert(dialog.rowsSeparate,'full explanation, payment and optional reason have separate rows');assert(dialog.bounded,'long-name dismissal keeps input/message inside paper');
    if(scale===10||scale===17)await page.locator('.dcd-dismiss-popup').screenshot({path:path.join(output,'dismissal-'+kind+'-'+scale+'.png')});
    report.dismissal.push({scale,kind,checks:8,...dialog});
    await page.evaluate(()=>{var v=dcdDismissPreview;v.popup.findPopupDialogCancelButton().trigger('click');v.host.mContainer.remove();dcdPreview.ds.getSelectedBrother()[CharacterScreenIdentifier.Entity.Character.Key]=v.original;delete window.dcdDismissPreview;});
  }
  await page.evaluate(()=>{document.documentElement.style.fontSize='10px';$(window).trigger('resize');});
  await page.locator('[data-page="chronicle"]').click();await page.waitForTimeout(100);
  await require('./scroll_bug_audit.cjs').run({page,assert});
  const chronicle=await page.evaluate(()=>({texts:dcdPreview.owner.mDCDPanel.find('.dcd-entry').map(function(){return $(this).text();}).get(),tooltips:dcdPreview.owner.mDCDPanel.find('.dcd-entry[data-dcd-tooltip]').length,words:dcdPreview.owner.mDCDPanel[0].innerText.trim().split(/\s+/).length,controls:dcdPreview.owner.mDCDPanel.find('button:visible,[role="button"]:visible,[role="tab"]:visible').length}));
  assert.equal(chronicle.texts.length,9);assert(chronicle.tooltips<9,'repeating the complete row verbatim does not create a tooltip');assert(chronicle.texts.some(t=>t.includes('lived to return')),'a life event keeps its human context');assert(chronicle.texts.some(t=>t.includes('widow kept the letter')),'short authored accounts are readable without expanding a log row');
  assert.equal(await page.locator('[data-history-index="2"][data-dcd-tooltip]').count(),0,'an ordinary complete first-kill sentence has no duplicate Memory parchment');
  assert(await page.locator('.dcd-entry[data-dcd-tooltip]').evaluateAll(rows=>rows.some(e=>e.textContent.includes('widow kept the letter'))),'an authored title remains meaningful hover context even when its short account is fully visible');
  await page.locator('.character-screen-container').screenshot({path:path.join(output,'chronicle.png')});report.screenshots.push('chronicle.png');
  await page.evaluate(()=>{var d=dcdPreview.ds.getSelectedBrother().dossier;window.originalBrief=d.History[2].BriefText;d.History[2].BriefText='His first blood.';dcdPreview.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');});
  await page.locator('[data-history-index="2"]').hover();await page.waitForTimeout(120);
  const hover=await page.evaluate(()=>dcdPreview.calls.filter(function(c){return c.method==='onQueryMSUTooltipData'&&c.data.elementId==='Memory';}).length);assert(hover>0,'memory details requested by native hover');
  await page.locator('.character-screen').screenshot({path:path.join(output,'chronicle-hover.png')});report.screenshots.push('chronicle-hover.png');
  await page.evaluate(()=>{dcdPreview.ds.getSelectedBrother().dossier.History[2].BriefText=originalBrief;dcdPreview.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');});
  assert.equal(chronicle.controls,4,'three pages and one filter, without six persistent filter buttons');
  await page.locator('[data-filter-menu="toggle"]').click();await page.locator('[data-filter="events"]').click();
  assert.equal(await page.locator('.dcd-entry').count(),3,'event filter retains recruitment, training and the authored memory');
  await page.locator('[data-filter-menu="toggle"]').click();await page.locator('[data-filter="notes"]').click();
  assert.equal(await page.locator('.dcd-note-add-slot').count(),1,'notes retain their deliberate edit view');
  await page.locator('[data-page="milestones"]').click();
  report.states=await page.evaluate(()=>{
    var ds=dcdPreview.ds,owner=dcdPreview.owner,copy=JSON.parse(JSON.stringify(ds.getSelectedBrother().dossier));
    var states={},render=function(){owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');};
    ['disabled','battle','archive','empty'].forEach(function(kind){
      ds.getSelectedBrother().dossier=JSON.parse(JSON.stringify(copy));var d=ds.getSelectedBrother().dossier;
      if(kind==='disabled')d.Distinctions.EffectsEnabled=false;
      if(kind==='battle'){d.Distinctions.Locked=true;d.Distinctions.CanSelect=false;}
      if(kind==='archive'){d.Memorial=true;d.MemorialUID=1;d.MemorialEpoch=7;d.Death={Kind:'battle',Day:268};}
      if(kind==='empty'){d.MilestoneList=[];d.Distinctions.Medals=[];d.Distinctions.ActiveID=null;}
      render();var before=dcdPreview.calls.filter(function(c){return c.method==='onDCDDistinctionAction';}).length;
      owner.mDCDPanel.find('[data-milestone="deaths_companion"]').trigger('click');
      var after=dcdPreview.calls.filter(function(c){return c.method==='onDCDDistinctionAction';}).length;
      states[kind]={mutations:after-before,scrollbars:owner.mDCDPanel.find('.ui-control.list').length,badges:owner.mDCDPanel.find('[data-milestone]').length,titleActions:owner.mDCDPanel.find('.dcd-epithet-action').length};
    });
    ds.getSelectedBrother().dossier=JSON.parse(JSON.stringify(copy));var d=ds.getSelectedBrother().dossier;
    d.MilestoneList=d.MilestoneList.filter(function(m){return m.ID==='first_blood'||m.ID==='killer';});
    d.Distinctions.ActiveID='first_blood';d.Distinctions.Locked=true;d.Distinctions.CanSelect=false;d.Distinctions.PendingAfterBattle=true;
    d.Distinctions.Medals=d.Distinctions.Medals.filter(function(m){return m.ID==='first_blood'||m.ID==='killer';});
    render();states.rankup={halo:owner.mDCDPanel.find('.is-active-medal').attr('data-milestone'),badges:owner.mDCDPanel.find('[data-milestone]').length};
    ds.getSelectedBrother().dossier=JSON.parse(JSON.stringify(copy));d=ds.getSelectedBrother().dossier;
    for(var i=0;i<80;i++)d.MilestoneList.push({ID:'provider_'+i,Name:'Provider deed '+i,Icon:'ui/milestones/dcd_0614/trade_remembered.png',ProgressionFamily:null,Rank:0,Day:100+i,Description:'Remembered.'});
    render();states.providers={first:owner.mDCDPanel.find('[data-milestone]').length,pagers:owner.mDCDPanel.find('.dcd-grid-pager').length};
    owner.mDCDPanel.find('[aria-label="More milestones"]').trigger('click');states.providers.second=owner.mDCDPanel.find('[data-milestone]').length;
    states.providers.firstID=owner.mDCDPanel.find('[data-milestone]').first().attr('data-milestone');states.providers.scrollbars=owner.mDCDPanel.find('.ui-control.list').length;
    ds.getSelectedBrother().dossier=copy;render();return states;
  });
  for(const kind of ['disabled','battle','archive','empty']){assert.equal(report.states[kind].mutations,0,kind+' never mutates selection');assert.equal(report.states[kind].scrollbars,0,kind+' has no milestone scrollbar');}
  assert.equal(report.states.empty.badges,0);assert.equal(report.states.archive.titleActions,0);assert.equal(report.states.rankup.halo,'killer');assert.equal(report.states.rankup.badges,1);assert.equal(report.states.providers.first,36);assert.equal(report.states.providers.second,36);assert.equal(report.states.providers.pagers,1);assert.equal(report.states.providers.scrollbars,0);assert.equal(report.states.providers.firstID,'provider_0');
  report.actions=action;report.chronicle=chronicle;report.errors=errors;report.status=errors.length?'failed':'passed';report.checks=observedChecks;
  fs.writeFileSync(path.join(output,'redesign-report.json'),JSON.stringify(report,null,2)+'\n');assert.deepEqual(errors,[]);
  return {page,checks:report.checks,errors,assets,report};
}
module.exports={runRedesign};
