'use strict';
const fs=require('fs'),path=require('path');
const {assert,count}=require('./assertions.cjs')();
async function runStoryPerks(context,config,report){
 const page=await context.newPage(),origin='http://127.0.0.1:49831',errors=[];
 page.setDefaultTimeout(5000);
 await page.route('**/*',route=>{
  const url=new URL(route.request().url());if(url.origin!==origin){errors.push(url.href);return route.abort();}
  const name=decodeURIComponent(url.pathname).replace(/^\/+/, '').replace(/^data\//,'');
  if(name==='__harness')return route.fulfill({contentType:'text/html',body:'<style>html{font-size:10px}body{margin:10px;background:#211c15}.character-screen{position:relative;height:75rem}.character-screen-container{position:relative;width:70rem;height:51.6rem}</style><div class="character-screen"><div class="character-screen-container"></div></div>'});
  const base=/^gfx\/ui\/perks\/ne_/.test(name)?path.join(config.narrativeRoot||'', 'mod'):path.join(config.reference,'vanilla'),file=path.resolve(base,name);
  if(!file.startsWith(path.resolve(base)+path.sep)||!fs.existsSync(file)){errors.push('Missing perk asset: '+name);return route.fulfill({status:404,body:'Missing asset'});}
  let body=fs.readFileSync(file);if(/\.(js|css)$/.test(file))body=body.toString().replace(/coui:\/\/(?:data\/)?/g,origin+'/').replace(/@import\s+url\([^)]*H:[^)]*\);/g,'');
  return route.fulfill({body,contentType:{'.js':'text/javascript','.css':'text/css','.png':'image/png','.ttf':'font/ttf'}[path.extname(file)]||'application/octet-stream'});
 });
 await page.goto(origin+'/__harness');
 for(const file of ['globals.css','colors.css','controls.css','fonts.css','controls/button.css','controls/popup_dialog.css','screens/character/modules/character_screen_right_panel/character_screen_perks_module.css'])await page.addStyleTag({url:origin+'/ui/'+file});
 for(const file of ['extern/jquery-2.1.4.min.js','helper.js','keys.js','controls/button.js','controls/popup_dialog.js','extern/xbbcode/xbbcode.js','extern/velocity.min.js','screens/tooltip/modules/tooltip_module.js','screens/character/character_screen_identifiers.js','screens/character/character_screen_datasource.js','screens/character/modules/character_screen_right_panel/character_screen_perks_module.js'])await page.addScriptTag({url:origin+'/ui/'+file});
 await page.addStyleTag({path:path.join(config.root,'mod/ui/mods/dynamic_character_dossier/story_perks.css')});
 await page.addScriptTag({path:path.join(config.root,'mod/ui/mods/dynamic_character_dossier/story_perks.js')});
 const rewards=config.narrativeRoot?JSON.parse(fs.readFileSync(path.join(config.narrativeRoot,'content/rewards.json'),'utf8')).rewards:[];
 const native=JSON.parse(fs.readFileSync(path.join(config.output,'native-perks.json'),'utf8'));
 await page.evaluate(({origin,rewards,native})=>{
  window.Path={GFX:origin+'/gfx/'};window.Asset={PERK_SELECTION_FRAME:'ui/perks/selection_frame.png',BUTTON_QUIT:'ui/skin/icon_cross.png'};window.Constants={SCREEN_FADE_IN_OUT_DELAY:1};
  window.SQ={call:function(){}};window.perkTooltip=new TooltipModule();perkTooltip.register($('<div/>').appendTo('body'));perkTooltip.onConnection('perk-tooltip');
  window.Screens={Tooltip:{isConnected:function(){return true;},getModule:function(){return perkTooltip;}}};
  window.perkBridge={Selected:null,Calls:[],Popup:false,addListener:function(){},getSelectedBrother:function(){return this.Selected;},getBrotherPerkPoints:function(b){return b.points;},getBrotherPerkPointsSpent:function(b){return b.spent;},isInStashMode:function(){return true;},notifyBackendPopupDialogIsVisible:function(v){this.Popup=v;},
   unlockPerk:function(unused,id){this.Calls.push(id);if(this.Selected.points<=0)throw Error('Fixture payment without a point');this.Selected.points--;this.Selected.spent++;this.Selected.perks.push(id);this.Selected.dcdStoryRewards[id].Learned=true;window.perkModule.loadPerkTreesWithBrotherData(this.Selected);}};
  window.perkModule=new CharacterScreenPerksModule({},perkBridge);perkModule.register($('.character-screen-container'));perkModule.show();
  window.nativePerkIDs=native.map(row=>row.map(p=>p.ID));window.nativePerkCounts=native.map(row=>row.length);
  var rows=native,fixtureTiers=[0,1,2,4,5,6];window.storyIDs=[];
  for(var i=0;i<16;i++){var actual=rewards[i],key=actual?actual.key:'fixture_'+i,tier=actual?(actual.perk_tier===undefined?4:actual.perk_tier):(i<4?4:fixtureTiers[i%fixtureTiers.length]);
   if(rows[tier].length>=12)throw Error('Browser fixture exceeds full-size native row capacity');
   var perk={ID:'perk.ne_'+key,StoryReward:'mod_story_test:'+key,Name:actual?actual.name:'Provider lesson '+i,Tooltip:actual?actual.description:'A small earned lesson.',Row:tier,Unlocks:0,Icon:actual?'ui/perks/ne_'+key+'.png':'ui/perks/perk_33.png',IconDisabled:actual?'ui/perks/ne_'+key+'_disabled.png':'ui/perks/perk_33_sw.png'};rows[tier].push(perk);storyIDs.push(perk.ID);}
  perkModule.onPerkTreeLoaded(perkBridge,rows);window.selectPerkBrother=function(offers,points){perkBridge.Selected={id:1,points:points,spent:0,perks:[],dcdStoryRewards:offers};perkModule.loadPerkTreesWithBrotherData(perkBridge.Selected);};
 },{origin,rewards,native});
 for(const scale of [8,10,12,14]){
  const name='native-story-perks-ordinary-point-dialog-'+scale,started=Date.now(),before=count();
  try{
   await page.setViewportSize({width:scale===8?1024:scale===10?1280:scale===12?1600:1920,height:scale===8?768:scale===10?800:scale===12?1000:1080});
   const baseline=await page.evaluate(scale=>{document.documentElement.style.fontSize=scale+'px';selectPerkBrother({},1);perkBridge.Calls=[];
    return {height:perkModule.mContainer[0].scrollHeight,rows:perkModule.mPerkRows.filter(r=>r.is(':visible')).length};},scale);
   assert.strictEqual(baseline.rows,7,'native seven visible tiers');
   assert(await page.evaluate(()=>perkModule.mPerkTree.every((row,i)=>JSON.stringify(row.filter(p=>!p.StoryReward).map(p=>p.ID))===JSON.stringify(nativePerkIDs[i]))),'all native perks retain their row and order');
   await page.evaluate(()=>{var offers={};storyIDs.slice(0,4).forEach(id=>offers[id]={Enabled:true,Learned:false});selectPerkBrother(offers,1);});
   assert.strictEqual(await page.locator('.dcd-story-perk:visible').count(),4,'all four current provider offers fit together');
   assert.strictEqual(await page.evaluate(()=>perkModule.mContainer[0].scrollHeight),baseline.height,'all four offers add no vertical extent');
   assert(await page.evaluate(()=>perkModule.mPerkRows[4].hasClass('is-locked') && !perkModule.mPerkRows[4].hasClass('is-unlocked')),'offered story perk does not unlock its mixed vanilla row');
   assert(await page.evaluate(()=>{var row=perkModule.mPerkTree[4],native=row.find(p=>!p.StoryReward),story=row.find(p=>p.StoryReward&&p.Container.is(':visible'));return !perkModule.isPerkUnlockable(native)&&(!story||(perkModule.isPerkUnlockable(story)&&getComputedStyle(story.Container[0]).opacity==='1'&&getComputedStyle(native.Container[0]).opacity==='0.33'));}),'earned story admission and brightness do not change vanilla sibling admission or dimming');
   await page.evaluate(()=>{var offers={};storyIDs.forEach(id=>offers[id]={Enabled:true,Learned:false});selectPerkBrother(offers,1);});
   assert.strictEqual(await page.evaluate(()=>perkModule.mPerkRows.filter(r=>r.is(':visible')).length),7,'sixteen offered perks add no rows');
   assert.strictEqual(await page.evaluate(()=>perkModule.mContainer[0].scrollHeight),baseline.height,'offers do not increase vertical extent');
   assert(await page.evaluate(()=>getComputedStyle(perkModule.mContainer[0]).overflowY==='hidden' && perkModule.mLeftColumn[0].style.minHeight===''),'native panel keeps its original height and no vertical scrollbar');
   const geometry=await page.evaluate(()=>{var host=perkModule.mContainer[0].getBoundingClientRect();return perkModule.mPerkTree.flat().filter(p=>p.Container.is(':visible')).map(p=>{var a=p.Container[0].getBoundingClientRect();return {row:p.Row,left:a.left,right:a.right,top:a.top,bottom:a.bottom,width:a.width,height:a.height,hostLeft:host.left,hostRight:host.right,hostTop:host.top,hostBottom:host.bottom};});});
   for(const g of geometry){assert(g.row<7,'every button belongs to an existing row');assert(g.left>=g.hostLeft-1&&g.right<=g.hostRight+1,'every native and story button fits horizontally');assert(g.top>=g.hostTop-1&&g.bottom<=g.hostBottom+1,'every native and story button is visible without vertical scrolling');assert(Math.abs(g.width-5*scale)<1&&Math.abs(g.height-5*scale)<1,'buttons keep native size');}
   assert(await page.evaluate(()=>perkModule.mPerkTree.slice(0,7).every(row=>{var shown=row.filter(p=>p.Container.is(':visible'));return shown.every((p,j)=>j===0||Math.abs(p.Container[0].getBoundingClientRect().left-shown[j-1].Container[0].getBoundingClientRect().right)<1);})), 'hidden offers leave no blank slots');
   assert(await page.evaluate(()=>!perkModule.isPerkUnlockable(perkModule.mPerkTree[4].find(p=>!p.StoryReward))),'native row prerequisites stay unchanged');
   await page.evaluate(async()=>{await Promise.all(Array.from(document.querySelectorAll('.perks-module img')).map(img=>img.decode()));});
   await page.screenshot({path:path.join(config.output,'story-perks-'+scale+'.png')});
   const target=await page.evaluate(()=>storyIDs[storyIDs.length-1]);
   // Focus the same native perk container; Enter follows its original click/dialog.
   await page.evaluate(target=>{perkModule.mPerkTree.flat().find(p=>p.ID===target).Container[0].focus();},target);
   await page.keyboard.press('Enter');assert(await page.evaluate(()=>perkBridge.Popup));assert.strictEqual(await page.locator('.unlock-perk-popup').count(),1);assert.strictEqual(await page.evaluate(()=>perkBridge.Calls.length),0,'opening the native dialog does not spend');
   assert((await page.locator('.unlock-perk-popup').innerText()).includes('Costs 1 perk point.'),'earned story confirmation states the native point cost');
   if(scale===10)await page.locator('.unlock-perk-popup').screenshot({path:path.join(config.output,'story-perk-confirmation.png')});
   await page.keyboard.press('Enter');await page.keyboard.press('Space');assert.strictEqual(await page.locator('.unlock-perk-popup').count(),1,'held or repeated keys cannot stack native confirmations');assert.strictEqual(await page.evaluate(()=>perkBridge.Calls.length),0);
   await page.locator('.unlock-perk-popup .l-cancel-button .ui-control').click();assert.strictEqual(await page.evaluate(()=>perkBridge.Calls.length),0);assert(!(await page.evaluate(()=>perkBridge.Popup)));
   await page.evaluate(target=>{perkModule.mPerkTree.flat().find(p=>p.ID===target).Container[0].focus();},target);await page.keyboard.press('Space');await page.locator('.unlock-perk-popup .l-ok-button .ui-control').click();
   assert.strictEqual(await page.evaluate(()=>perkBridge.Calls.length),1);assert.strictEqual(await page.evaluate(()=>perkBridge.Selected.points),0);assert(!(await page.evaluate(target=>perkModule.isPerkUnlockable(perkModule.mPerkTree.flat().find(p=>p.ID===target)),target)));
   await page.evaluate(target=>perkModule.mPerkTree.flat().find(p=>p.ID===target).Container.trigger('click'),target);assert.strictEqual(await page.locator('.unlock-perk-popup').count(),0,'learned perk cannot reopen a purchase');
   await page.evaluate(()=>{var offers={};offers[storyIDs[0]]={Enabled:false,Learned:false};selectPerkBrother(offers,1);});
   assert(!(await page.evaluate(()=>perkModule.isPerkUnlockable(perkModule.mPerkTree.flat().find(p=>p.ID===storyIDs[0])))),'disabled offer cannot be bought');assert.strictEqual(await page.locator('.dcd-story-perk:visible').count(),1,'another brother sees only his own offer');
   assert(await page.evaluate(()=>perkModule.mPerkTree.flat().filter(p=>p.StoryReward&&p.ID!==storyIDs[0]).every(p=>p.Container.attr('tabindex')==='-1')),'unoffered choices are not keyboard targets');
   await page.evaluate(()=>selectPerkBrother({},1));assert.strictEqual(await page.locator('.dcd-story-perk:visible').count(),0);assert.strictEqual(await page.evaluate(()=>perkModule.mContainer[0].scrollHeight),baseline.height);
   report.cases.push({name,status:'passed',checks:count()-before,elapsedMs:Date.now()-started});
  }catch(error){report.cases.push({name,status:'failed',checks:count()-before,error:error.stack});}
 }
 report.runtimeErrors.push(...errors);await page.close();
}
module.exports={runStoryPerks};
