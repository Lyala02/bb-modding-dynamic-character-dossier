'use strict';
const fs=require('fs'),path=require('path');
const {assert,count}=require('./assertions.cjs')();
async function runHonours(page,config,report){
 const vanilla=path.join(config.reference,'vanilla/ui'),origin='http://127.0.0.1:49827';
 await page.evaluate(()=>{
  $('.character-screen').hide();
  // Interior contents are stand-ins; the actual native screen, datasource,
  // tabs, footer, buttons, animation and owned Honours integration run unchanged.
  function Panel(){this.mContainer=null;}
  Panel.prototype.register=function(parent){this.mContainer=$('<div class="browser-native-result-panel"/>').css({position:'absolute',inset:0}).appendTo(parent);};
  Panel.prototype.unregister=function(){this.mContainer.remove();};Panel.prototype.show=function(){this.mContainer.show();};Panel.prototype.hide=function(){this.mContainer.hide();};Panel.prototype.isVisible=function(){return this.mContainer.is(':visible');};
  window.TacticalCombatResultScreenLootPanel=Panel;window.TacticalCombatResultScreenStatisticsPanel=Panel;
 });
 for(const file of ['screens/tactical/modules/tactical_combat_result_screen/tactical_combat_result_screen_identifiers.js','screens/tactical/modules/tactical_combat_result_screen/tactical_combat_result_screen_datasource.js','screens/tactical/tactical_combat_result_screen.js'])await page.addScriptTag({path:path.join(vanilla,file)});
 await page.addScriptTag({path:path.join(config.root,'mod/ui/mods/dynamic_character_dossier/honours.js')});
 await page.addStyleTag({url:origin+'/ui/screens/tactical/tactical_combat_result_screen.css'});
 await page.addStyleTag({content:fs.readFileSync(path.join(config.root,'mod/ui/mods/dynamic_character_dossier/honours.css'),'utf8').replace(/coui:\/\//g,origin+'/')});
 await page.evaluate(()=>{
  window.honoursCalls=[];window.honoursSQ=SQ.call;SQ.call=function(handle,method,data,callback){honoursCalls.push({method:method,data:data});return honoursSQ(handle,method,data,callback);};
  window.honoursRoot=$('<div class="root-screen"/>').css({position:'absolute',inset:0}).appendTo('body');
  window.honoursHost=new TacticalCombatResultScreen();honoursHost.mSQHandle='honours-handle';honoursHost.register(honoursRoot);honoursHost.switchToStatisticsPanel();
  window.showHonoursFixture=function(ordinary){
   var d=dcdPreview.ds.mBrothersList[0].dossier;
   var rows=Array.from({length:128},function(_,i){var medal=d.MilestoneList[i%d.MilestoneList.length];return {Kind:i%2?'personal_best':'milestone',UID:1+i,Name:'Hermann '+Array(101).join('H'),Title:medal.Name,Text:Array(8).join('An earned record from his last battle. '),Icon:i%2?'ui/icons/kills.png':medal.Icon,MilestoneID:medal.ID,Fatal:i%3===0,Outcome:i%3===0?'non_victory':'victory',Class:medal.Class};});
   if (ordinary) { rows=rows.slice(0,3);rows.forEach(function(row,i){row.Name=['Hermann the Ashen','Rudolf','Albrecht'][i];row.Fatal=false;row.Outcome='victory';});rows[1].Title='New personal best';rows[1].Kills=8;
    Object.assign(rows[2],{MilestoneID:'provider:award',Title:'Road-Tested',Icon:'ui/icons/special.png',Tier:'Notable',IconFrame:'ui/milestones/dcd_tier/notable.png',IconInset:0}); }
   honoursHost.show({combatInformation:{result:'win',loot:true,title:ordinary?'Victory':'Battle records',subTitle:'A supplied UI fixture'},DCDHonours:{Epoch:7,BattleID:12,Day:270,Encounter:'Sunken Library',AwardCount:ordinary?2:128,Entries:rows,Truncated:!ordinary}});
   honoursHost.mContainer.velocity('finish',true);
  };
 });
 async function test(name,fn){const start=Date.now(),before=count();console.log('RUN '+name);try{await fn();report.cases.push({name,status:'passed',checks:count()-before,elapsedMs:Date.now()-start});}catch(error){report.cases.push({name,status:'failed',error:error.stack,elapsedMs:Date.now()-start});await page.screenshot({path:path.join(config.output,'failure-'+name+'.png'),fullPage:true});}}
 for(const scale of [8,10,12,14])await test('honours-native-footer-and-dense-sheet-'+scale,async()=>{
  await page.setViewportSize({width:scale>=12?1920:1280,height:scale>=12?1200:900});
  await page.evaluate(scale=>{document.documentElement.style.fontSize=scale+'px';honoursHost.switchToStatisticsPanel();showHonoursFixture();},scale);
  await page.waitForFunction(()=>!!honoursHost.mDCDHonoursButton,null,{timeout:3000});
  const geometry=await page.evaluate(()=>{var a=honoursHost.mDCDHonoursButton[0].getBoundingClientRect(),b=honoursHost.mLeaveButton[0].getBoundingClientRect();return {separate:a.right<=b.left || b.right<=a.left,label:honoursHost.mLeaveButton.text()};});assert(geometry.separate,'Honours does not overlap Continue');assert(geometry.label.includes('Continue'));
  await page.locator('.dcd-honours-button-slot .ui-control').click({timeout:5000});assert.strictEqual(await page.locator('.dcd-honour-row').count(),128);
  const state=await page.evaluate(()=>{
   var o=honoursHost,l=o.mDCDHonoursList.aciScrollBar('container')[0],viewport=l.getBoundingClientRect();
   return {scroll:l.scrollHeight>l.clientHeight,viewportWidth:viewport.width,textWidth:$('.dcd-honour-description').first()[0].getBoundingClientRect().width,overflow:$('.dcd-honour-row').toArray().some(el=>el.scrollWidth>el.clientWidth),clear:$('.dcd-honour-row').toArray().every(el=>el.getBoundingClientRect().right<=viewport.right),fatal:$('.dcd-honour-fatal').first().text()};
  });assert(state.scroll);assert(state.viewportWidth>100 && state.textWidth>state.viewportWidth/2,'Honours must provide a readable text column: '+JSON.stringify(state));assert(!state.overflow,'long honour names and descriptions wrap');assert(state.clear,'honour rows leave scrollbar clearance');assert(state.fatal.includes('Final battle')&&state.fatal.includes('No victory'));
  await page.evaluate(()=>honoursHost.mDCDHonoursList.trigger('scroll',{top:999999}));assert(await page.evaluate(()=>{var l=honoursHost.mDCDHonoursList.aciScrollBar('container')[0];return l.scrollTop+l.clientHeight>=l.scrollHeight-1;}));
  await page.locator('.tactical-combat-result-screen .ui-control').filter({hasText:/^Loot$/}).click({timeout:5000});assert(!(await page.locator('.dcd-honours-sheet').isVisible()));assert(!(await page.locator('.dcd-honours-button-slot').isVisible()));
  // The native timer/host may refresh the scrollbar while its tab is hidden.
  await page.evaluate(()=>honoursHost.mDCDHonoursList.trigger('update',true));
  await page.locator('.tactical-combat-result-screen .ui-control').filter({hasText:/^Statistics$/}).click({timeout:5000});assert(await page.locator('.dcd-honours-button-slot').isVisible());
  await page.locator('.dcd-honours-button-slot .ui-control').click({timeout:5000});await page.evaluate(()=>honoursHost.mDCDHonoursList.trigger('scroll',{top:0}));
   const visible=await page.evaluate(()=>{const list=honoursHost.mDCDHonoursList.aciScrollBar('container')[0],name=$('.dcd-honour-name').first()[0],range=document.createRange();range.selectNodeContents(name);const bounds=list.getBoundingClientRect(),r=range.getBoundingClientRect(),s=getComputedStyle(name);return {top:r.top,bottom:r.bottom,left:r.left,right:r.right,height:r.height,listTop:bounds.top,listBottom:bounds.bottom,scrollTop:list.scrollTop,color:s.color,opacity:s.opacity,visibility:s.visibility};});
   const reopened=await page.evaluate(()=>({outerWidth:honoursHost.mDCDHonoursList[0].getBoundingClientRect().width,viewportWidth:honoursHost.mDCDHonoursList.aciScrollBar('container')[0].getBoundingClientRect().width,textWidth:$('.dcd-honour-description').first()[0].getBoundingClientRect().width}));
   assert(reopened.viewportWidth>reopened.outerWidth*0.8 && reopened.textWidth>reopened.outerWidth/2,'Reopened Honours must retain a readable native viewport: '+JSON.stringify(reopened));
   assert(visible.height>0 && visible.top>=visible.listTop && visible.top<visible.listBottom,'Reopened Honours must show the first brother: '+JSON.stringify(visible));
   const complete=await page.evaluate(()=>{var list=honoursHost.mDCDHonoursList.aciScrollBar('container')[0],end=list.getBoundingClientRect().bottom;return $('.dcd-honour-row').toArray().every(row=>{var b=row.getBoundingClientRect();return b.top>=end-.5||b.bottom<=end+.5;});});assert(complete,'initial honour viewport ends between complete records');
   if(scale===10)await page.screenshot({path:path.join(config.output,'honours-dense-preview.png')});
  return 11;
 });
 await test('honours-ordinary-clean-sheet',async()=>{
  await page.setViewportSize({width:1280,height:900});
  await page.evaluate(()=>{document.documentElement.style.fontSize='10px';honoursHost.switchToStatisticsPanel();showHonoursFixture(true);});
  await page.waitForFunction(()=>!!honoursHost.mDCDHonoursButton);await page.locator('.dcd-honours-button-slot .ui-control').click();
  assert(await page.evaluate(()=>{var v=honoursHost.mDCDHonoursList.aciScrollBar('container')[0];return v.scrollHeight<=v.clientHeight+1;}),'a short honours sheet does not invent overflow');
  assert((await page.locator('.dcd-honour-supplement').innerText()).includes('8 kills'),'personal best preserves its meaningful number');
  assert(await page.evaluate(()=>{var starts=$('.dcd-honour-description').toArray().map(e=>e.getBoundingClientRect().left);return Math.max.apply(Math,starts)-Math.min.apply(Math,starts)<.5;}),'medal and personal-best names share one text column');
  assert(await page.locator('.dcd-honour-row .dcd-medal-frame').evaluate(async frame=>{
   await frame.decode();const slot=frame.closest('.dcd-honour-icon');
   const label=slot.parentNode.querySelector('.dcd-honour-description');
   return frame.src.endsWith('/notable.png')&&slot.getBoundingClientRect().width===45&&frame.getBoundingClientRect().right<label.getBoundingClientRect().left;
  }),'eligible provider medal uses the same frame at the existing Honours icon scale');
  await page.mouse.move(0,0);await page.screenshot({path:path.join(config.output,'honours-ordinary.png')});assert.equal(await page.locator('.dcd-honour-row').count(),3);return 1;
 });
 await test('honours-foreign-footer-fallback',async()=>{
  await page.evaluate(()=>{
   honoursHost.switchToStatisticsPanel();
   window.foreignHonoursControl=$('<div role="button">Foreign result control</div>').css({position:'absolute',left:'2rem',top:0,bottom:0,margin:'auto',width:'17.5rem',height:'4.3rem'}).appendTo(honoursHost.mDialogContainer.findDialogFooterContainer());showHonoursFixture();
  });
  await page.waitForTimeout(100);assert.strictEqual(await page.locator('.dcd-honours-button-slot').count(),0);
  assert(await page.evaluate(()=>honoursCalls.filter(c=>c.method==='onDCDHonoursPresentation').slice(-1)[0].data.Available===false));await page.evaluate(()=>foreignHonoursControl.remove());return 2;
 });
 await page.evaluate(()=>{honoursHost.unregister();honoursRoot.remove();$('.character-screen').show();});
 assert.strictEqual(await page.locator('.dcd-honours-sheet,.dcd-honours-button-slot').count(),0);
 report.cases.push({name:'honours-native-screen-teardown',status:'passed',checks:1});
}
module.exports={runHonours};
