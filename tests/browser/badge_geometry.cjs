'use strict';
const fs=require('fs'),path=require('path'),crypto=require('crypto');
exports.check=async function({page,assert}){
 const result=await page.evaluate(()=>{
  var host=$('<div class="perks-module" style="visibility:hidden;position:absolute;left:-10000px"><div class="row"><div class="l-perk-container"><img class="selection-image-layer"><img class="perk-image-layer"></div></div></div>').appendTo('.character-screen-container');
  var reference={slot:parseFloat(host.find('.l-perk-container').css('width')),art:parseFloat(host.find('.perk-image-layer').css('width')),halo:parseFloat(host.find('.selection-image-layer').css('width'))};host.remove();
  var panel=dcdPreview.owner.mDCDPanel,medals=panel.find('.dcd-medal').toArray().map(e=>{var box=e.getBoundingClientRect(),art=e.querySelector('.dcd-medal-image'),halo=e.querySelector('.dcd-medal-hover'),a=art.getBoundingClientRect(),h=halo.getBoundingClientRect();return {slot:box.width,art:a.width,standard:art.src.includes('/gfx/ui/milestones/dcd_0614/'),halo:h.width,behind:parseInt(getComputedStyle(halo).zIndex)<parseInt(getComputedStyle(art).zIndex),center:Math.abs(a.left+a.width/2-box.left-box.width/2)<.75&&Math.abs(h.left+h.width/2-box.left-box.width/2)<.75&&Math.abs(a.top+a.height/2-box.top-box.height/2)<.75&&Math.abs(h.top+h.height/2-box.top-box.height/2)<.75,fit:h.left>=box.left-.5&&h.right<=box.right+.5&&h.top>=box.top-.5&&h.bottom<=box.bottom+.5};});
  return {reference,medals};
 });
 assert(result.reference.art>0&&result.reference.halo>0,'actual vanilla perk geometry is loaded');
 for(const m of result.medals){assert(m.slot<=result.reference.slot+.5,'distinction cell is no larger than a vanilla perk');assert(m.art*(m.standard?48/56:1)<=result.reference.art+.5,'visible art uses vanilla perk scale');assert(m.halo<=result.reference.halo+.5,'active border is no larger than vanilla');assert(m.behind,'selection belongs behind the illustration');assert(m.center&&m.fit,'art and active border fit one centered cell');}
 return {reference:result.reference,medals:result.medals.length,status:'passed'};
};

exports.checkStandardRims=async function(page,config,report){
 const {assert,count}=require('./assertions.cjs')();
 const standardPath='ui/milestones/dcd_0614/';
 const bladePath='ui/traits/ne_bladebound.png';
 const apocryphalPath='ui/milestones/dcd_070/apocryphal_frame_56.png';
 const standard=fs.readdirSync(path.join(config.root,'mod/gfx',standardPath))
  .filter(name=>name.endsWith('.png')).sort().map(name=>standardPath+name);
 assert.strictEqual(standard.length,36,'full grid contains every shipped standard image');
 const bladeArt=config.narrativeRoot?fs.readFileSync(path.join(config.narrativeRoot,'mod/gfx',bladePath)):null;
 const bladeRoute='**/gfx/'+bladePath;
 // Standalone runs keep the measured 56px image/54px visible bounds without requiring NE.
 const bladeFixture='<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56"><circle cx="28" cy="28" r="27"/></svg>';
 await page.route(bladeRoute,route=>route.fulfill(bladeArt?{contentType:'image/png',body:bladeArt}:{contentType:'image/svg+xml',body:bladeFixture}));
 const priorViewport=page.viewportSize();
 await page.evaluate(()=>{window.standardRimOriginal={dossier:dcdPreview.ds.getSelectedBrother().dossier,fontSize:document.documentElement.style.fontSize};});
 const grids=[{name:'full',icons:standard},{name:'mixed',icons:[...standard.slice(0,34),bladePath,apocryphalPath]}];
 const scales=[[1024,768,8],[1280,800,10],[1600,1000,12],[1920,1080,13],[2560,1440,17]];
 for(const [width,height,scale] of scales){
  await page.setViewportSize({width,height});
  for(const grid of grids){
   await page.evaluate(({icons,scale})=>{
    document.documentElement.style.fontSize=scale+'px';
    const d=JSON.parse(JSON.stringify(standardRimOriginal.dossier));
    d.MilestoneList=icons.map((icon,index)=>({ID:'rim_'+index,Name:'Badge '+index,Icon:icon}));
    d.Distinctions.Medals=[];d.Distinctions.ActiveID='rim_0';
    dcdPreview.ds.getSelectedBrother().dossier=d;
    dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');
   },{icons:grid.icons,scale});
   const badges=page.locator('.dcd-panel .dcd-medal-grid .dcd-medal');
   const rows=await badges.evaluateAll(async buttons=>{
    const geometries=buttons.map(button=>({button,art:button.querySelector('.dcd-medal-image'),halo:button.querySelector('.dcd-medal-hover')}));
    await Promise.all(geometries.map(({art})=>art.decode()));
    const canvas=document.createElement('canvas'),context=canvas.getContext('2d',{willReadFrequently:true});
    return geometries.map(({button,art,halo})=>{
     const w=art.naturalWidth,h=art.naturalHeight;
     canvas.width=w;canvas.height=h;context.drawImage(art,0,0);
     const pixels=context.getImageData(0,0,w,h).data;
     const bounds={left:w,right:0,top:h,bottom:0};
     for(let y=0;y<h;y++)for(let x=0;x<w;x++)if(pixels[(y*w+x)*4+3]>=96){
      bounds.left=Math.min(bounds.left,x);bounds.right=Math.max(bounds.right,x+1);
      bounds.top=Math.min(bounds.top,y);bounds.bottom=Math.max(bounds.bottom,y+1);
     }
     const a=art.getBoundingClientRect(),b=button.getBoundingClientRect(),f=halo.getBoundingClientRect();
     const near=(first,second)=>Math.abs(first-second)<.25;
     return {w,h,bounds,artWidth:a.width,artHeight:a.height,slot:b.width,slotHeight:b.height,halo:f.width,haloHeight:f.height,
      visibleWidth:a.width*(bounds.right-bounds.left)/w,visibleHeight:a.height*(bounds.bottom-bounds.top)/h,
      centered:near(a.left+a.right,b.left+b.right)&&near(a.top+a.bottom,b.top+b.bottom)&&near(f.left+f.right,b.left+b.right)&&near(f.top+f.bottom,b.top+b.bottom),
      fit:a.left+a.width*bounds.left/w>=b.left-.25&&a.right-a.width*(w-bounds.right)/w<=b.right+.25&&a.top+a.height*bounds.top/h>=b.top-.25&&a.bottom-a.height*(h-bounds.bottom)/h<=b.bottom+.25,
      hit:document.elementFromPoint((b.left+b.right)/2,(b.top+b.bottom)/2)===button,
      pressed:button.getAttribute('aria-pressed'),haloVisible:getComputedStyle(halo).visibility==='visible',
      artAboveHalo:Number(getComputedStyle(art).zIndex)>Number(getComputedStyle(halo).zIndex)};
    });
   });
   assert.strictEqual(rows.length,36,grid.name+' grid renders every badge at '+scale);
   for(const [i,row] of rows.entries()){
    const standardIcon=grid.icons[i].startsWith(standardPath);
    const expectedArt=standardIcon?5.0625:4.5;
    assert(row.w===56&&row.h===56&&row.bounds.right-row.bounds.left===(standardIcon?48:54),grid.icons[i]+' has the expected source rim');
    assert([row.artWidth,row.artHeight].every(n=>Math.abs(n-expectedArt*scale)<.1),grid.icons[i]+' scales only in the standard set');
    assert([row.visibleWidth,row.visibleHeight].every(n=>Math.abs(n-4.5*scale*54/56)<.1),grid.icons[i]+' matches the wider visible rim');
    assert(row.centered&&row.fit&&row.hit&&row.artAboveHalo&&Math.abs(row.slot-5*scale)<.1&&Math.abs(row.slotHeight-5*scale)<.1&&Math.abs(row.halo-4.7*scale)<.1&&Math.abs(row.haloHeight-4.7*scale)<.1,'cell, hit area and halo keep their native dimensions');
   }
   assert(rows[0].haloVisible&&rows[0].pressed==='true'&&rows.slice(1).every(row=>row.pressed==='false'),'the selected milestone keeps its original halo and ARIA state');
  }
 }
 await page.evaluate(()=>{dcdPreview.ds.getSelectedBrother().dossier=standardRimOriginal.dossier;document.documentElement.style.fontSize=standardRimOriginal.fontSize;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');delete window.standardRimOriginal;});
 await page.setViewportSize(priorViewport);
 await page.unroute(bladeRoute);
 report.cases.push({name:'standard-milestone-rims-full-and-mixed-grid',status:'passed',checks:count(),
  standardImages:standard.length,scales:scales.map(([width,height,rem])=>({width,height,rem})),
  bladeboundSource:bladeArt?{sha256:crypto.createHash('sha256').update(bladeArt).digest('hex')}:{fixture:'56px / 54px visible rim'}});
};

exports.checkProviderFrames=async function(page,config,report){
 const {assert,count}=require('./assertions.cjs')();
 for(const tier of ['common','notable','renowned','legendary','mythical']){
  const image=tier+'.png';
  const art=fs.readFileSync(path.join(config.root,'mod/gfx/ui/milestones/dcd_tier',image));
  assert(art.equals(fs.readFileSync(path.join(config.root,'assets-source/milestones/tiers-0.6.14/native-frames',image))),'approved runtime frame is an exact copy for '+tier);
 }
 const route='**/gfx/ui/traits/ne_bladebound.png';
 const ne=config.narrativeRoot?fs.readFileSync(path.join(config.narrativeRoot,'mod/gfx/ui/traits/ne_bladebound.png')):null;
 const fixture='<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56"><circle cx="28" cy="28" r="26" fill="none" stroke="gold" stroke-width="2"/><path fill="white" d="M16 41L36 11L40 14L21 43Z"/></svg>';
 await page.route(route,r=>r.fulfill(ne?{contentType:'image/png',body:ne}:{contentType:'image/svg+xml',body:fixture}));
 const viewport=page.viewportSize();
 await page.evaluate(()=>{window.medalFrameOriginal={dossier:dcdPreview.ds.getSelectedBrother().dossier,scale:document.documentElement.style.fontSize};});
 for(const [width,height,scale] of [[1024,768,8],[1920,1080,13]]) {
  await page.setViewportSize({width,height});
  await page.evaluate(scale=>{
   document.documentElement.style.fontSize=scale+'px';
   const d=JSON.parse(JSON.stringify(medalFrameOriginal.dossier));
   d.MilestoneList=[
    {ID:'road',Name:'Road-Tested',Tier:'Notable',Class:'Notable Distinction',Description:'Claimed a credited kill before a settled battle result.',FlavorText:'His first mark is on the roll.',Day:12,Icon:'ui/icons/special.png',IconFrame:'ui/milestones/dcd_tier/notable.png',IconInset:0},
    {ID:'blade',Name:'Bladebound',Tier:'Legendary',Class:'Legendary Distinction',Description:'Bearing the Ashen Oath.',FlavorText:'One sword, one oath.',Day:28,Icon:'ui/traits/ne_bladebound.png',IconFrame:'ui/milestones/dcd_tier/legendary.png',IconInset:10},
    {ID:'legacy',Name:'Legacy provider trophy',Tier:'Notable',Icon:'ui/icons/special.png'},
    {ID:'stock',Name:'Veteran',Icon:'ui/milestones/dcd_0614/veteran.png'},
    {ID:'apocryphal',Name:'Apocryphal',Icon:'ui/milestones/dcd_070/apocryphal_frame_56.png'}];
   d.Distinctions.Medals=[];d.Distinctions.ActiveID='road';
   dcdPreview.ds.getSelectedBrother().dossier=d;
   dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');
  },scale);
  await page.mouse.move(0,0);
  const badges=page.locator('.dcd-medal-grid .dcd-medal');
  assert.strictEqual(await badges.count(),5,'framed, legacy, built-in and Apocryphal entries share the grid');
  const framed=await badges.evaluateAll(async buttons=>{
   await Promise.all(buttons.flatMap(b=>Array.from(b.querySelectorAll('img')).map(img=>img.decode().catch(()=>{throw Error('Missing or unreadable medal art: '+img.src);}))));
   return buttons.map(button=>{
    const frame=button.querySelector('.dcd-medal-frame'),icon=button.querySelector('.dcd-medal-symbol'),aperture=button.querySelector('.dcd-medal-symbol-window');
    const ring=button.querySelector('.dcd-medal-hover'),cell=button.getBoundingClientRect();
    if(!frame)return {frame:false,plain:button.querySelector('img.dcd-medal-image').src};
    const art=frame.getBoundingClientRect(),box=aperture.getBoundingClientRect(),symbol=icon.getBoundingClientRect(),style=getComputedStyle(aperture);
    const color=getComputedStyle(aperture.parentNode,'::before').backgroundColor;
    return {frame:frame.src,source:icon.src,tier:button.dataset.medalTier,art:art.width,cell:cell.width,size:frame.naturalWidth,
     scale:symbol.width/box.width,round:style.borderRadius,clip:style.overflow,color,
     centered:Math.abs(art.left+art.right-cell.left-cell.right)<.25&&Math.abs(art.top+art.bottom-cell.top-cell.bottom)<.25,
     pointer:document.elementFromPoint(cell.left+cell.width/2,cell.top+cell.height/2)===button,
     pressed:button.getAttribute('aria-pressed'),halo:getComputedStyle(ring).visibility};
   });
  });
  for(const [index,tier] of ['Notable','Legendary'].entries()) {
   const row=framed[index];
   assert(row.tier===tier&&row.frame.endsWith('/dcd_tier/'+tier.toLowerCase()+'.png')&&row.size===56,'the matching source frame loads for '+tier);
   assert(row.centered&&row.pointer&&Math.abs(row.cell-5*scale)<.1&&Math.abs(row.art-5.0625*scale)<.1,'frame keeps visual scale and original hitbox');
   assert(row.round==='50%'&&row.clip==='hidden'&&row.color==='rgb(49, 39, 29)','symbol clips inside the backed circular opening');
   assert(Math.abs(row.scale-(index===0?.72:1.25))<.01,'original symbol fits or crops by its explicitly registered inset');
   assert(row.pressed===String(index===0)&&row.halo===(index===0?'visible':'hidden'),'selection remains the native halo and ARIA state');
  }
  assert(framed.slice(2).every(row=>!row.frame&&row.plain),'legacy, stock and Apocryphal retain their complete icon');
  await page.locator('[data-milestone="blade"]').hover();
  assert(await page.locator('[data-milestone="blade"] .dcd-medal-hover').evaluate(e=>getComputedStyle(e).visibility==='visible'),'framed badge preserves native hover');
  await page.locator('[data-milestone="blade"]').focus();
  await page.keyboard.press('Enter');
  assert(await page.locator('[data-milestone="blade"]').evaluate(e=>e===document.activeElement),'framed badge remains keyboard-selectable');
  await page.mouse.move(0,0);
  await page.locator('.dcd-medal-grid').screenshot({path:path.join(config.output,'provider-frames-'+scale+'.png')});
 }
 await page.evaluate(()=>{dcdPreview.ds.getSelectedBrother().dossier=medalFrameOriginal.dossier;document.documentElement.style.fontSize=medalFrameOriginal.scale;dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');delete window.medalFrameOriginal;});
 await page.setViewportSize(viewport);
 await page.unroute(route);
 report.cases.push({name:'opt-in-provider-tier-frames-native-badge-slots',status:'passed',checks:count(),bladeboundSource:ne?crypto.createHash('sha256').update(ne).digest('hex'):'standalone crop fixture'});
};
