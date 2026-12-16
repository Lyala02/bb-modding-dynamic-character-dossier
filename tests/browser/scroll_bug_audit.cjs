'use strict';
exports.run=async function({page,assert}){
 const original=page.viewportSize();
 for(const [width,height,font] of [[1280,720,10],[1066,600,8],[1920,1080,17],[1400,1050,10]]){
  await page.setViewportSize({width,height});
  await page.evaluate(font=>{document.documentElement.style.fontSize=font+'px';$(window).trigger('resize');dcdPreview.owner.mDCDList.trigger('update',true);},font);
  await page.waitForTimeout(80);
  for(let i=0;i<5;i++){
   const state=await page.evaluate(()=>{var l=dcdPreview.owner.mDCDList,v=l.aciScrollBar('container');l.trigger('scroll',{top:1000000});l.trigger('update',true);var row=l.find('.dcd-entry').last()[0].getBoundingClientRect(),box=v[0].getBoundingClientRect();return {top:v.scrollTop(),bottom:row.bottom,edge:box.bottom,items:l.find('.dcd-entry').length};});
   assert.equal(state.items,9,'repeated native updates retain every memory');
   assert(state.bottom<=state.edge+1,'last memory remains reachable after native scroll/update: '+JSON.stringify(state));
  }
 }
 await page.evaluate(()=>{var l=dcdPreview.owner.mDCDList;l.trigger('scroll',{top:1000000});window.auditSavedTop=l.aciScrollBar('container').scrollTop();});
 await page.locator('[data-page="milestones"]').click();await page.locator('[data-page="chronicle"]').click();await page.waitForTimeout(100);
 assert(await page.evaluate(()=>Math.abs(dcdPreview.owner.mDCDList.aciScrollBar('container').scrollTop()-auditSavedTop)<=1),'returning to Chronicle restores its native scroll position');
 await page.setViewportSize(original);await page.evaluate(()=>{document.documentElement.style.fontSize='10px';$(window).trigger('resize');dcdPreview.owner.mDCDList.trigger('update',true);dcdPreview.owner.mDCDList.trigger('scroll',{top:0});});
};
