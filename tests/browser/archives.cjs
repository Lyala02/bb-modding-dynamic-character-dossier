'use strict';
const path=require('path');
const {assert,count}=require('./assertions.cjs')();
async function runArchives(page,config,report,baseline){
 const vanilla=path.join(config.reference,'vanilla/ui'),origin='http://127.0.0.1:49827';
 await page.evaluate(()=>{window.TooltipIdentifier.WorldScreen={Obituary:{ColumnName:'n',ColumnTime:'t',ColumnBattles:'b',ColumnKills:'k',ColumnKilledBy:'d'}};Constants.SCREEN_SLIDE_IN_OUT_DELAY=1;$('.character-screen').hide();});
 for(const file of ['controls/dialog','controls/image','screens/world/world_obituary_screen'])await page.addScriptTag({path:path.join(vanilla,file+'.js')});
 for(const file of ['controls/dialog','screens/world/world_obituary_screen'])await page.addStyleTag({url:origin+'/ui/'+file+'.css'});
 for(const file of ['memorial.js','archive_search.js'])await page.addScriptTag({path:path.join(config.root,'mod/ui/mods/dynamic_character_dossier',file)});
 const fs=require('fs');await page.addStyleTag({content:fs.readFileSync(path.join(config.root,'mod/ui/mods/dynamic_character_dossier/archive_search.css'),'utf8').replace(/coui:\/\//g,origin+'/')});
 await page.evaluate(baseline=>{
  window.archiveOriginalSQ=SQ.call;
  window.archiveFixtureRows=Array.from({length:52},function(_,i){return {UID:100+i,Name:i===0?'Hermann'+Array(161).join('H'):'Former '+(i+1),Title:'the Eyeless',Day:270+i,Battles:112,Kills:221,Reason:i===0?'[b]Kept <his> word[/b].':'Dismissed for breaking his oath.'};});
  window.archiveSavedRows=archiveFixtureRows.slice();
  window.archiveReplyQueue=[];window.holdArchiveReplies=false;window.archiveCalls=[];
  window.makeArchiveSnapshot=function(uid,kind,data){
   var d=JSON.parse(JSON.stringify(baseline[0].dossier));d.UID=uid;d.Name='Hermann';d.Title='the Eyeless';d.Kind=kind;d.RequestId=data.requestId;d.OpenToken=1;delete d.CurrentUpkeep;
   d.MilestoneList.unshift({ID:'archive_road',Name:'Road-Tested',Tier:'Notable',Class:'Notable Distinction',Description:'Claimed a credited kill before a settled battle result.',FlavorText:'His first mark is on the roll.',Day:12,Icon:'ui/icons/special.png',IconFrame:'ui/milestones/dcd_tier/notable.png',IconInset:0});
   d.Distinctions.CanSelect=false;d.Distinctions.Locked=true;d.Distinctions.EffectsEnabled=false;
   if(kind==='former'){d.Former=true;d.FormerUID=uid;d.FormerEpoch=7;d.Departure={Kind:'dismissed',Day:270+Math.max(0,uid-100),Reason:'Breaking his oath.'};}else{d.Memorial=true;d.MemorialUID=uid;d.MemorialEpoch=7;d.Death={Day:270,Kind:'battle'};}
   return d;
  };
  SQ.call=function(handle,method,data,callback){
   archiveCalls.push({method:method,data:data});
   if(typeof callback!=='function')return;
   var response;
   if(method==='onDCDQueryFormerPage')response={Success:true,Epoch:data.epoch,RequestId:data.requestId,Offset:data.offset,Limit:50,Total:archiveFixtureRows.length,Rows:archiveFixtureRows.slice(data.offset,data.offset+50)};
   else if(method==='onDCDQueryFormer'||method==='onDCDMemorialRequest')response=makeArchiveSnapshot(data.uid,method==='onDCDQueryFormer'?'former':'fallen',data);
   else if(method==='onDCDQueryArchiveSearch'){
    var rows=archiveFixtureRows.map(row=>Object.assign({},row,{Kind:'former',HasDossier:true,NativeIndex:null,ServiceDays:5,Level:12,ServiceSource:'dossier'}));
    if(data.scope==='fallen')rows=[];
    if(data.query)rows=rows.filter(row=>(row.Name+' '+row.Title+' '+row.Reason).toLowerCase().indexOf(data.query.toLowerCase())!==-1);
    response={Success:true,Epoch:data.epoch,MemorialEpoch:data.memorialEpoch,RequestId:data.requestId,Revision:data.revision,Query:data.query,Scope:data.scope,Sort:data.sort,Offset:data.offset,Limit:50,Total:rows.length,Rows:rows.slice(data.offset,data.offset+50)};
   }else return archiveOriginalSQ(handle,method,data,callback);
   if(holdArchiveReplies)archiveReplyQueue.push(function(){callback(response);});else callback(response);
  };
  window.archiveHostRoot=$('<div class="root-screen browser-archive-root"/>').css({position:'absolute',left:0,top:0,width:'100%',height:'100%'}).appendTo('body');
  window.archiveHost=new WorldObituaryScreen();archiveHost.mSQHandle='archive-handle';archiveHost.register(archiveHostRoot);
  window.showArchiveFixture=function(){archiveHost.show({Fallen:[{Name:'Rudolf'+Array(161).join('R'),TimeWithCompany:12,Battles:4,Kills:3,KilledBy:'An orc'+Array(121).join('c'),DCDMemorialUID:999,DCDMemorialEpoch:7}],dcdArchiveEpoch:7,dcdMemorialEpoch:7});archiveHost.mContainer.velocity('finish',true);};
  showArchiveFixture();
 },baseline);
 await page.waitForFunction(()=>archiveHost.mIsVisible);
 async function test(name,fn){const start=Date.now(),before=count();try{await fn();report.cases.push({name,status:'passed',checks:count()-before,elapsedMs:Date.now()-start});}catch(error){report.cases.push({name,status:'failed',error:error.stack,elapsedMs:Date.now()-start});await page.screenshot({path:path.join(config.output,'failure-'+name+'.png'),fullPage:true});await page.evaluate(()=>{holdArchiveReplies=false;archiveReplyQueue=[];archiveHost.closeDCDArchiveSearch(false);archiveHost.closeDCDMemorial(false);});}}
 for(const scale of [8,10,12,14,17])await test('archive-rendered-pagination-search-controls-'+scale,async()=>{
  await page.setViewportSize({width:scale>=17?2560:scale>=12?1920:scale===10?1280:1024,height:scale>=17?1440:scale>=12?1080:scale===10?800:768});
  await page.evaluate(scale=>{document.documentElement.style.fontSize=scale+'px';showArchiveFixture();},scale);
  const dismissed=page.getByRole('tab',{name:'Former',exact:true});
  assert(await dismissed.locator('.label').evaluate(el=>el.scrollWidth<=el.clientWidth+1),'Former label fits the compact native tab');
  assert(await page.locator('.dcd-archive-tab-slot,.dcd-search-entry-slot').evaluateAll((slots,scale)=>slots.every(slot=>{
   const style=getComputedStyle(slot.firstElementChild),box=slot.getBoundingClientRect();
   return Math.abs(box.height-4.3*scale)<.1 && Math.abs(box.width-9.8*scale)<.1 &&
    style.outlineStyle==='none' && style.backgroundSize.split(' ').map(parseFloat).every((n,i)=>Math.abs(n-[box.width,box.height][i])<.1);
  }),scale),'archive tabs and Search display native pixel proportions without an extra outline');
  const fallen=await page.evaluate(()=>{var row=archiveHost.mListScrollContainer.children().first();return {name:row.find('.name')[0].getBoundingClientRect().right,time:row.find('.time')[0].getBoundingClientRect().left,cause:row.find('.killed-by')[0].getBoundingClientRect().right,button:row.find('.dcd-obituary-button')[0].getBoundingClientRect().left,label:row.find('.dcd-obituary-button .label').length};});
  assert(fallen.name<=fallen.time,'long Fallen name stays in the native name column');assert(fallen.cause<=fallen.button,'long cause leaves the scroll glyph visible');assert.strictEqual(fallen.label,0,'Fallen access has no repeated Dossier text button');
  assert(fallen.time-fallen.name>=scale,'ellipsized Fallen names retain a clear gap before Days');
  assert(await page.evaluate(()=>{var row=archiveHost.mListScrollContainer.children().first(),head=archiveHost.mContainer.find('.table-header'),pairs=[['.name','.table-header-name'],['.time','.table-header-time'],['.battles','.table-header-battles'],['.kills','.table-header-kills'],['.killed-by','.table-header-killed-by']];return pairs.every(pair=>Math.abs(row.find(pair[0])[0].getBoundingClientRect().left-head.find(pair[1])[0].getBoundingClientRect().left)<1.5);}), 'Fallen facts align to their inset native headers');
  await page.screenshot({path:path.join(config.output,'obituary-fallen-'+scale+'.png')});
  await page.locator('.dcd-obituary-slot .dcd-obituary-button').click();
  assert(await page.locator('.dcd-memorial-panel').isVisible());
  assert.strictEqual(await page.locator('.dcd-memorial-panel').evaluate(el=>getComputedStyle(el).backgroundImage),'none','frozen dossier uses the existing brown obituary surface');
  assert((await page.locator('.dcd-archive-title').innerText()).includes('Hermann'),'every archived page has its brother identity in the native header');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-fallen:visible').count(),0,'archive identity is shown once');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-selected-name,.dcd-memorial-panel .dcd-distinction-status').count(),0,'frozen medals have no redundant selection footer');
  const standardImage=page.locator('.dcd-memorial-panel .dcd-medal-grid .dcd-medal-image[src*="/gfx/ui/milestones/dcd_0614/"]').first();
  assert(await standardImage.evaluate((art,scale)=>{
   const badge=art.closest('.dcd-medal'),imageBox=art.getBoundingClientRect(),badgeBox=badge.getBoundingClientRect();
   return Math.abs(imageBox.width-5.0625*scale)<.1&&Math.abs(badgeBox.width-5*scale)<.1&&getComputedStyle(art).pointerEvents==='none';
  },scale),'frozen dossiers use the same visible standard rim without changing the badge hit area');
  assert(await page.locator('.dcd-memorial-panel [data-milestone="archive_road"] .dcd-medal-frame').evaluate(async frame=>{
   await frame.decode();return frame.naturalWidth===56&&frame.closest('button').getAttribute('aria-pressed')==='false';
  }),'frozen medal retains provider presentation without an active effect');
  await page.screenshot({path:path.join(config.output,'obituary-dossier-'+scale+'.png')});
  await page.locator('.world-obituary-screen .l-leave-button .ui-control').click();
  await dismissed.click({timeout:5000});
  assert.strictEqual(await page.locator('.dcd-former-row').count(),50);
  const previous=page.locator('.dcd-former-pager').getByRole('button',{name:'Previous',exact:true});
  assert((await previous.evaluate(el=>getComputedStyle(el).backgroundImage)).includes('button_02_inactive.png.png'),'disabled pagination uses the true compact inactive texture');
  assert.strictEqual(await page.locator('.dcd-former-row .dcd-archive-day').first().textContent(),'Left company\u00a0·\u00a0Day 270','Former row date describes the departure without inventing its subtype');
  assert(await page.locator('.dcd-former-row .dcd-archive-facts').evaluateAll(rows=>rows.every(row=>row.querySelector('.dcd-archive-day').getBoundingClientRect().right<=row.querySelector('.dcd-archive-stat').getBoundingClientRect().left+.5)),'event context leaves both counter fields separated');
  const geometry=await page.evaluate(()=>{
   function r(el){var b=el.getBoundingClientRect();return {left:b.left,right:b.right,top:b.top,bottom:b.bottom,width:b.width,height:b.height};}
   var o=archiveHost;return {panel:r(o.mDCDFormerPanel[0]),list:r(o.mDCDFormerList.aciScrollBar('container')[0]),pager:r(o.mDCDFormerNext[0].parentNode.parentNode),row:$('.dcd-former-row').toArray().map(el=>({row:r(el),words:r($(el).find('.dcd-former-words')[0]),button:r($(el).find('.dcd-obituary-button')[0]),icon:r($(el).find('.dcd-obituary-button > img')[0]),overflow:$(el).find('.dcd-former-words')[0].scrollWidth>$(el).find('.dcd-former-words')[0].clientWidth}))};
  });
  assert(geometry.list.bottom<=geometry.pager.top+.5,'archive list stays above pager');
  for(const row of geometry.row){assert(!row.overflow,'unbroken archive names truncate inside the owned column');assert(row.words.right<=row.button.left+.5,'archive text and scroll glyph do not overlap');assert(row.icon.top>=row.button.top-.5 && row.icon.bottom<=row.button.bottom+.5,'scroll glyph stays within its native control');assert(row.button.right<=geometry.list.right-2*scale,'record controls retain native scrollbar gutter');}
  assert.strictEqual(await page.locator('.dcd-former-reason,.dcd-former-heading,.dcd-former-open .label').count(),0,'Former default has no prose, duplicate heading or repeated Dossier words');
  await page.screenshot({path:path.join(config.output,'obituary-former-'+scale+'.png')});
  await page.locator('.dcd-former-row .dcd-archive-name').first().hover();await page.waitForTimeout(120);
  assert((await page.locator('.tooltip-module').innerText()).includes('[b]Kept <his> word[/b].'),'complete recorded reason is native hover text with markup kept literal');
  await page.locator('.dcd-former-pager').getByRole('button',{name:'Next',exact:true}).click({timeout:5000});assert.strictEqual(await page.locator('.dcd-former-row').count(),2);
  await page.locator('.dcd-former-row .dcd-obituary-button').first().click({timeout:5000});assert(await page.locator('.dcd-memorial-panel').isVisible());assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-upkeep,.dcd-memorial-panel .dcd-epithet-action,.dcd-memorial-panel .dcd-distinction-action').count(),0);
  assert.strictEqual(await page.locator('.dcd-memorial-panel [data-milestone="archive_road"] .dcd-medal-frame').count(),1,'Former archive uses the framed medal in the same grid');
  await page.locator('.dcd-memorial-panel [data-page="overview"]').click();
  assert.strictEqual(await page.locator('.dcd-memorial-panel [data-counter]').count(),6,'frozen Record has six headline counters');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .ui-control.list').count(),0,'frozen Record has no scrolling widget');
  assert(await page.locator('.dcd-memorial-panel .dcd-record-stat').evaluateAll(cells=>{var box=document.querySelector('.dcd-memorial-panel .dcd-overview').getBoundingClientRect();return cells.every(e=>e.getBoundingClientRect().bottom<=box.bottom+1);}), 'all frozen statistics fit');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-summary .dcd-fallen:visible,.dcd-memorial-panel .dcd-bonus-card,.dcd-memorial-panel .dcd-active-card').count(),0,'Record has no duplicate identity, totals or selected-effect card');
  await page.screenshot({path:path.join(config.output,'obituary-record-'+scale+'.png')});
  await page.locator('.dcd-memorial-panel [data-page="chronicle"]').click();
  assert(await page.evaluate(()=>archiveCalls.filter(c=>c.method==='onDCDQueryFormer').length>0),'frozen history belongs to a queried archive owner');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-entry').count(),baseline[0].dossier.History.length+(baseline[0].dossier.PersonalDetails.ExtensionRows||[]).length,'frozen Chronicle retains every factual record and provider lesson');
  assert.strictEqual(await page.locator('.dcd-memorial-panel .dcd-note-action-slot,.dcd-memorial-panel .dcd-note-add-slot').count(),0,'frozen Chronicle cannot edit notes');
  await page.screenshot({path:path.join(config.output,'obituary-chronicle-'+scale+'.png')});
  await page.locator('.world-obituary-screen .l-leave-button .ui-control').click({timeout:5000});assert.strictEqual(await page.locator('.dcd-former-row').count(),2);
  await page.locator('.dcd-search-entry-slot .ui-control').click({timeout:5000});assert.strictEqual(await page.locator('.dcd-search-row').count(),50);
  assert(await page.locator('.dcd-search-sort-slot .ui-control').evaluate((el,scale)=>{
   const box=el.getBoundingClientRect(),style=getComputedStyle(el),[w,h]=style.backgroundSize.split(' ').map(parseFloat);
   return Math.abs(box.width-17.5*scale)<.1 && Math.abs(box.height-4.3*scale)<.1 &&
    Math.abs(w-box.width)<.1 && Math.abs(h-box.height)<.1 && style.backgroundImage.includes('button_01_');
  },scale),'Search sort uses the full-width native plate');
  assert.strictEqual(await page.locator('.dcd-search-heading,.dcd-search-reason,.dcd-search-help,.dcd-search-open .label').count(),0,'search default has no repeated headings, instructions or row prose');
  await page.screenshot({path:path.join(config.output,'obituary-search-'+scale+'.png')});
  const input=page.locator('input.dcd-search-input');const initial=await input.boundingBox();await input.hover();const hover=await input.boundingBox();await input.focus();const focus=await input.boundingBox();assert.deepStrictEqual(hover,initial);assert.deepStrictEqual(focus,initial);
  const searchGeometry=await page.evaluate(()=>{var o=archiveHost,i=o.mDCDSearchInput[0].getBoundingClientRect(),s=o.mDCDSearchSubmit[0].getBoundingClientRect();return {right:i.right,left:s.left};});assert(searchGeometry.right<=searchGeometry.left+.5,'search input cannot overlap Search control');
  await input.fill('No such brother');await page.locator('.dcd-search-submit-slot .ui-control').click({timeout:5000});assert.strictEqual(await page.locator('.dcd-search-row').count(),0);assert(await page.locator('.dcd-search-empty').innerText().then(t=>t.includes('No matching')));
  await page.locator('.world-obituary-screen .l-leave-button .ui-control').click({timeout:5000});assert(await page.locator('.dcd-former-panel').isVisible());
  return 14+geometry.row.length*4;
 });
 await test('archive-event-context-preserves-truth-and-statistics',async()=>{
  const facts=await page.evaluate(()=>{
   var host=$('<div/>');
   [{Kind:'fallen',Day:9,Battles:0,Kills:64},{Kind:'former',Day:5,Battles:37,Kills:0},{Day:100,Battles:30,Kills:2},{Kind:'fallen',Day:null,Battles:null,Kills:0}].forEach(row=>archiveHost.renderDCDArchiveFacts(host,row));
   var result=host.children().toArray().map(el=>({day:$(el).find('.dcd-archive-day').text(),stats:$(el).find('.dcd-archive-stat > span').toArray().map(stat=>stat.textContent)}));
   archiveHost.clearDCDArchiveTips(host);return result;
  });
  assert.deepStrictEqual(facts.map(row=>row.day),['Fallen\u00a0·\u00a0Day 9','Left company\u00a0·\u00a0Day 5','Left company\u00a0·\u00a0Day 100','Fallen\u00a0·\u00a0Day —'],'Fallen, mixed Former and directory-only Former keep truthful context and unknown dates');
  assert.deepStrictEqual(facts.map(row=>row.stats),[['0','64'],['37','0'],['30','2'],['—','0']],'event labels preserve exact known-zero and unknown statistics');
  assert.strictEqual(await page.locator('input.dcd-search-input').getAttribute('placeholder'),'Name, title or reason','placeholder describes the actual multi-field search');
 });
 await test('archive-long-header-and-reason-hover',async()=>{
  await page.evaluate(()=>{showArchiveFixture();archiveHost.selectDCDArchiveTab('former');window.archiveSnapshotNormal=makeArchiveSnapshot;window.makeArchiveSnapshot=function(uid,kind,data){var d=archiveSnapshotNormal(uid,kind,data);d.Name=archiveFixtureRows[0].Name;if(d.Departure)d.Departure.Reason='A complete plain reason.';return d;};});
  await page.locator('.dcd-former-row .dcd-obituary-button').first().click();
  const header=await page.locator('.dcd-archive-title').evaluate(el=>{var a=el.getBoundingClientRect(),p=el.parentNode.getBoundingClientRect();return {left:a.left,right:a.right,hostLeft:p.left,hostRight:p.right,overflow:el.scrollWidth>el.clientWidth};});
  assert(header.left>=header.hostLeft&&header.right<=header.hostRight,'unbroken archived name remains inside the native header');assert(header.overflow,'oversize fixture is deliberately ellipsized');
  await page.locator('.dcd-archive-title').hover();await page.waitForTimeout(120);
  const tip=await page.locator('.tooltip-module').innerText();assert(tip.includes('A complete plain reason.')&&tip.includes('HermannHHHH'),'native header hover retains full archived name and dismissal reason');
  await page.locator('.world-obituary-screen .l-leave-button .ui-control').click();
  await page.evaluate(()=>{makeArchiveSnapshot=archiveSnapshotNormal;});
 });
 await test('archive-hover-ownership-and-missing-data',async()=>{
  await page.evaluate(()=>{showArchiveFixture();archiveHost.selectDCDArchiveTab('former');});
  await page.locator('.dcd-former-row .dcd-archive-name').first().hover();await page.waitForTimeout(120);
  assert(await page.locator('.tooltip-module').isVisible());
  await page.evaluate(()=>archiveHost.requestDCDFormerPage(50));
  assert(!(await page.locator('.tooltip-module').isVisible()),'page replacement releases the removed row tooltip');
  await page.evaluate(()=>{archiveHost.selectDCDArchiveTab('fallen');holdArchiveReplies=true;archiveHost.openDCDMemorial(999,7,null);archiveHost.selectDCDArchiveTab('former');archiveReplyQueue.shift()();holdArchiveReplies=false;});
  assert.strictEqual(await page.locator('.dcd-memorial-panel').count(),0,'late selected Fallen reply cannot replace a Former list');
  await page.evaluate(()=>{archiveHost.openDCDArchiveSearch();holdArchiveReplies=true;archiveHost.requestDCDArchiveSearch(0);archiveHost.closeDCDArchiveSearch(false);archiveReplyQueue.shift()();holdArchiveReplies=false;});
  assert(!(await page.locator('.dcd-search-panel').isVisible()),'closed search ignores a pending row response');
  await page.evaluate(()=>{archiveFixtureRows=[];archiveHost.mDCDFormerLoaded=false;archiveHost.requestDCDFormerPage(0);});
  assert.strictEqual(await page.locator('.dcd-former-panel .dcd-empty').innerText(),'No former brothers.');
  await page.evaluate(()=>{archiveHost.openDCDArchiveSearch();archiveHost.applyDCDArchiveSearch();});
  assert.strictEqual(await page.locator('.dcd-search-empty').innerText(),'No matching records.');
 });
 await test('archive-out-of-order-and-after-close-replies',async()=>{
  await page.evaluate(()=>{archiveFixtureRows=archiveSavedRows.slice();showArchiveFixture();archiveHost.selectDCDArchiveTab('former');holdArchiveReplies=true;archiveHost.requestDCDFormerPage(0);archiveHost.requestDCDFormerPage(50);archiveReplyQueue.pop()();archiveReplyQueue.shift()();});
  assert.strictEqual(await page.evaluate(()=>archiveHost.mDCDFormerOffset),50);assert.strictEqual(await page.locator('.dcd-former-row').count(),2);
  await page.evaluate(()=>{archiveHost.requestDCDFormerPage(0);archiveHost.selectDCDArchiveTab('fallen');archiveReplyQueue.shift()();holdArchiveReplies=false;});
  assert.strictEqual(await page.evaluate(()=>archiveHost.mDCDTab),'fallen');assert(!(await page.locator('.dcd-former-panel').isVisible()));return 4;
 });
 await test('archive-search-hover-does-not-outlive-owner',async()=>{
  await page.evaluate(()=>archiveHost.openDCDArchiveSearch());
  await page.locator('.dcd-search-row .dcd-archive-name').first().hover();await page.waitForTimeout(120);
  assert(await page.locator('.tooltip-module').isVisible());
  await page.evaluate(()=>archiveHost.closeDCDArchiveSearch(false));
  assert(!(await page.locator('.tooltip-module').isVisible()),'Back hides the cached search row tooltip');
  await page.evaluate(()=>archiveHost.openDCDArchiveSearch());
  await page.locator('.dcd-search-row .dcd-archive-name').first().hover();await page.waitForTimeout(120);
  await page.evaluate(()=>{archiveHost.unregister();window.archiveUnregistered=true;});
  assert(!(await page.locator('.tooltip-module').isVisible()),'destroy clears the search row tooltip before removing its list');
 });
 await page.evaluate(()=>{if(!window.archiveUnregistered)archiveHost.unregister();archiveHostRoot.remove();SQ.call=archiveOriginalSQ;$('.character-screen').show();});
}
module.exports={runArchives};
