'use strict';
const assert=require('assert');
exports.run=async function(page){
 const originalSize=page.viewportSize(),measurements=[];
 const original=await page.evaluate(()=>JSON.parse(JSON.stringify(dcdPreview.ds.getSelectedBrother().dossier)));
 for(const [width,height,font] of [[1600,900,10],[1066,600,8],[1920,1080,17]]){
  await page.setViewportSize({width,height});
  for(const kind of ['one-memory','one-note','several-groups','dense']){
   await page.evaluate(({font,kind,original})=>{
    document.documentElement.style.fontSize=font+'px';var p=dcdPreview,d=JSON.parse(JSON.stringify(original));
    d.PersonalDetails.ExtensionRows=[];d.PersonalDetails.Recruitment='';d.PersonalDetails.Notes=[];
    d.History=Array.from({length:kind==='dense'?60:kind==='several-groups'?3:kind==='one-note'?0:1},function(_,i){return {Day:kind==='several-groups'?i+1:Math.floor(i/3)+1,Type:'recruited',Category:'events',Data:{},Text:i?'He kept watch beside the road.':'A founding member of the company.',BriefText:i?'He kept watch beside the road.':'A founding member of the company.'};});
    if(kind==='one-note')d.PersonalDetails.Notes=[{ID:1,Day:1,EditedDay:null,Text:'He kept the new boy company through the night.'}];
    p.ds.getSelectedBrother().dossier=d;p.owner.mDCDPositions={};p.owner.mDCDFilters={};p.owner.mDCDFilters[d.UID]=kind==='one-note'?'notes':'all';
    p.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');$(window).trigger('resize');p.owner.mDCDList.trigger('update',true);
   },{font,kind,original});
   await page.waitForTimeout(40);
   for(let repeat=0;repeat<3;repeat++){
    const state=await page.evaluate(()=>{
     var o=dcdPreview.owner,l=o.mDCDList;l.trigger('update',true);var v=l.aciScrollBar('container')[0],rows=l.find('.dcd-entry,.dcd-captain-note');
     l.trigger('scroll',{top:1000000});var last=rows.last()[0].getBoundingClientRect(),box=v.getBoundingClientRect();
     return {layout:l.parent().height(),client:v.clientHeight,scroll:v.scrollHeight,top:v.scrollTop,lastBottom:last.bottom,viewportBottom:box.bottom,rows:rows.length,bar:l.aciScrollBar('vertical').is(':visible')};
    });
    if(kind==='dense'){assert(state.scroll>state.client+1,'genuinely overflowing Chronicle keeps native scrolling');assert(state.top>0);assert(state.lastBottom<=state.viewportBottom+1,'the final dense memory remains reachable');assert.equal(state.rows,60);}
    else {assert(state.scroll<=state.client+1,'short Chronicle must include trailing native spacing: '+JSON.stringify({width,height,font,kind,repeat,state}));assert(!state.bar,'short content must not create a native scrollbar');}
    if(repeat===2)measurements.push({width,height,font,kind,...state});
   }
  }
 }
 await page.setViewportSize(originalSize);
 await page.evaluate(original=>{document.documentElement.style.fontSize='10px';var p=dcdPreview;p.ds.getSelectedBrother().dossier=original;p.owner.mDCDPositions={};p.owner.mDCDFilters={};p.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');},original);
 return measurements;
};
