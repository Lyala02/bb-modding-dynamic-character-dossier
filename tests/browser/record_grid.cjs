'use strict';
exports.checkRecord=async function({page,assert,scale}){
 const result=await page.evaluate(()=>{
  var p=dcdPreview.owner.mDCDPanel,v=p.find('.dcd-overview')[0].getBoundingClientRect();
  var cells=p.find('.dcd-record-stat').toArray().map(e=>{var b=e.getBoundingClientRect(),l=e.querySelector('.dcd-record-stat-label').getBoundingClientRect(),x=e.querySelector('.dcd-counter').getBoundingClientRect();return {text:e.textContent,left:b.left,right:b.right,top:b.top,bottom:b.bottom,width:b.width,height:b.height,labelRight:l.right,valueTop:x.top,labelBottom:l.bottom};});
  return {cells,labels:p.find('.dcd-record-stat-label').map(function(){return $(this).text();}).get(),stats:p.find('[data-personal-stat]').length,headline:p.find('[data-counter]').length,
   zero:p.find('[data-personal-stat="company_retreats"] .dcd-counter-value').text(),days:p.find('[data-counter="days"]').text(),best:p.find('[data-record="best_battle"] .dcd-counter-value').text(),strongest:p.find('[data-record="strongest_opponent"] .dcd-counter-value').text(),
   nativeLists:p.find('.ui-control.list').length,listOwner:dcdPreview.owner.mDCDList!==null,prose:p.find('.dcd-record-details,.dcd-upkeep').length,
   fit:cells.every(e=>e.left>=v.left-.5&&e.right<=v.right+.5&&e.top>=v.top-.5&&e.bottom<=v.bottom+.5)};
 });
 assert.equal(result.stats,6,'all six additional career statistics remain visible');assert.equal(result.headline,8,'six career counters and both living requirements retained');
 assert.equal(result.cells.length,16,'twelve counters, two current requirements and two best records');
 assert.deepEqual(result.labels,['Battles','Victories','Retreats and defeats','Kills','Injuries','Days served','Arena wins','Champions','Company retreats','Undead battles','Rescues','Lasting wounds','Daily wage','Provisions','Best battle','Strongest foe']);
 assert.equal(result.zero,'0');assert.equal(result.days,'268');assert.equal(result.best,'8 kills');assert.equal(result.strongest,'Orc Warlord');
 assert.equal(result.nativeLists,0,'Record never creates a native scrollbar');assert(!result.listOwner,'Record owns no hidden list');assert.equal(result.prose,0,'no separate upkeep strip or prose footer');
 assert(result.fit,'every Record cell fits at '+scale+': '+JSON.stringify(result.cells));
 result.cells.forEach((cell,i)=>{assert(Math.abs(cell.left-result.cells[i%4].left)<=1,'wage, provisions and best records share the four statistical columns');assert(Math.abs(cell.width-result.cells[0].width)<=1,'uniform cell widths');assert(cell.labelRight<=cell.right+1,'small title fits its column');assert(cell.valueTop>=cell.labelBottom-.5,'titles and values stay separate');});
 return result;
};
exports.checkVariants=async function({page,assert}){
 const result=await page.evaluate(()=>{
  var ds=dcdPreview.ds,o=dcdPreview.owner,original=ds.getSelectedBrother().dossier,d=JSON.parse(JSON.stringify(original)),out={};ds.getSelectedBrother().dossier=d;
  d.PersonalDetails.Stats[0].Value=null;d.PersonalDetails.BestBattle={Kills:0,Day:null,Outcome:'unknown',Fatal:true,Encounter:'<img> an unknown battle',Source:'observed'};d.CurrentUpkeep={DailyWage:0,DailyProvisions:0};
  d.NotableKill={enemy:'<img> '+new Array(25).join('Warlord '),day:null};o.mDCDPanel.find('[data-page="overview"]').trigger('click');
  out.unknown={value:o.mDCDPanel.find('[data-personal-stat="arena_victories"] .dcd-counter-value').text(),best:o.mDCDPanel.find('[data-record="best_battle"] .dcd-counter-value').text(),wage:o.mDCDPanel.find('[data-counter="daily_wage"]').text(),enemy:o.mDCDPanel.find('[data-record="strongest_opponent"] .dcd-counter-value').text(),markup:o.mDCDPanel.find('[data-record="strongest_opponent"] .dcd-counter-value img').length,overflow:o.mDCDPanel.find('.dcd-record-grid')[0].scrollWidth>o.mDCDPanel.find('.dcd-record-grid')[0].clientWidth+1};
  d.Memorial=true;d.MemorialUID=d.UID;d.MemorialEpoch=7;d.Death={Kind:'battle',Day:268};o.mDCDPanel.find('[data-page="overview"]').trigger('click');
  out.frozen={cells:o.mDCDPanel.find('.dcd-record-stat').length,upkeep:o.mDCDPanel.find('.dcd-current-requirement').length,lists:o.mDCDPanel.find('.ui-control.list').length};
  o.mDCDPanel.find('[data-page="chronicle"]').trigger('click');out.context={training:o.mDCDPanel.find('[data-record-context="extension:training_fixture"]').text(),recruited:o.mDCDPanel.text().indexOf('Joined')!==-1||o.mDCDPanel.text().indexOf('Hired')!==-1,nativeLists:o.mDCDPanel.find('.ui-control.list').length};
  ds.getSelectedBrother().dossier=original;o.mDCDPanel.find('[data-page="overview"]').trigger('click');return out;
 });
 assert.equal(result.unknown.value,'—','unknown is not a known zero');assert.equal(result.unknown.best,'0 kills','zero best-battle kills remain a statistic');assert.equal(result.unknown.wage,'0/day');assert(result.unknown.enemy.startsWith('<img> '));assert.equal(result.unknown.markup,0,'opponent names stay literal');assert(!result.unknown.overflow,'long names ellipsize inside the cell with full hover context');
 assert.equal(result.frozen.cells,14);assert.equal(result.frozen.upkeep,0,'frozen records cannot invent current expenses');assert.equal(result.frozen.lists,0);
 assert(result.context.training==='Kept the lessons of his training.'&&!result.context.training.includes('+2'),'training reads as a life memory; exact provider effect stays in its RecordDetail hover');assert(result.context.recruited,'recruitment stays with the life history');assert.equal(result.context.nativeLists,1,'Chronicle retains its native scroll widget');
};
exports.checkGeometry=async function({page,assert}){
 const original=page.viewportSize(),results=[];
 for(const [width,height,font] of [[1066,600,8],[1280,720,10],[1600,900,10],[1920,1080,17]]){
  await page.setViewportSize({width,height});await page.evaluate(font=>{document.documentElement.style.fontSize=font+'px';$(window).trigger('resize');dcdPreview.owner.mDCDPanel.find('[data-page="overview"]').trigger('click');},font);await page.waitForTimeout(100);
  const measured=await page.evaluate(()=>{var p=dcdPreview.owner.mDCDPanel,box=p.find('.dcd-overview')[0].getBoundingClientRect(),cells=p.find('.dcd-record-stat').toArray();return {cells:cells.length,lists:p.find('.ui-control.list').length,fit:cells.every(e=>{var r=e.getBoundingClientRect();return r.left>=box.left-1&&r.right<=box.right+1&&r.top>=box.top-1&&r.bottom<=box.bottom+1;}),titles:cells.every(e=>{var l=e.querySelector('.dcd-record-stat-label');return l.scrollWidth<=l.clientWidth+1;}),overflow:p.find('.dcd-overview')[0].scrollHeight>p.find('.dcd-overview')[0].clientHeight+1};});
  assert.equal(measured.cells,16);assert.equal(measured.lists,0);assert(measured.fit,'all four Record rows fit '+JSON.stringify({width,height,font,measured}));assert(measured.titles,'all short titles fit their columns');assert(!measured.overflow,'Record has no hidden vertical overflow');results.push({width,height,font,...measured});
 }
 await page.setViewportSize(original);await page.evaluate(()=>{document.documentElement.style.fontSize='10px';$(window).trigger('resize');dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');});return results;
};

exports.checkProviderStats=async function(page,report){
 const {assert,count}=require('./assertions.cjs')();
 const previousSize=page.viewportSize();
 await page.evaluate(()=>{
  const brother=dcdPreview.ds.getSelectedBrother();
  window.providerStatOriginal={dossier:brother.dossier,font:document.documentElement.style.fontSize};
  brother.dossier=JSON.parse(JSON.stringify(brother.dossier));
  for(let i=0;i<16;i++){
   const owner='provider_'+Math.floor(i/2);
   brother.dossier.PersonalDetails.Stats.push({ID:owner+':marks_'+i,Provider:owner,
    Name:i===0?'<img> An intentionally long but plain provider-supplied record label':'Road marks '+i,Value:i===15?2147483647:i,Coverage:'This addon owns the observed count.'});
  }
 });
 for(const [width,height,rem] of [[1024,768,8],[1280,800,10],[1920,1080,17]]){
  await page.setViewportSize({width,height});
  await page.evaluate(rem=>{document.documentElement.style.fontSize=rem+'px';dcdPreview.owner.mDCDPanel.find('[data-page="overview"]').trigger('click');},rem);
  const geometry=await page.evaluate(()=>{
   const owner=dcdPreview.owner,panel=owner.mDCDPanel,view=owner.mDCDList.aciScrollBar('container')[0];
   const builtIn=panel.find('.dcd-record-grid').first().find('.dcd-record-stat');
   const extra=panel.find('.dcd-provider-records .dcd-record-stat'),first=extra.first(),last=extra.last();
   const boxes=extra.toArray().map(e=>e.getBoundingClientRect());
   const viewport=view.getBoundingClientRect();
   return {builtin:builtIn.length,extra:extra.length,nativeLists:panel.find('.ui-control.list').length,
    plain:first.find('.dcd-record-stat-label').text(),markup:first.find('.dcd-record-stat-label img').length,
    labelOverflow:first.find('.dcd-record-stat-label').css('text-overflow'),lastValue:last.find('.dcd-counter-value').text(),
    bounds:boxes.every(box=>box.left>=viewport.left-1&&box.right<=viewport.right+1),scroll:view.scrollHeight>view.clientHeight};
  });
  assert.equal(geometry.builtin,16,'all original counters, upkeep and records keep their own grid');
  assert.equal(geometry.extra,16,'all registered provider values have a reachable cell');
  assert.equal(geometry.nativeLists,1,'provider records use one native list');
  assert(geometry.plain.startsWith('<img>')&&geometry.markup===0&&geometry.labelOverflow==='ellipsis','long provider labels render as bounded plain text');
  assert.equal(geometry.lastValue.replace(/[^\d]/g,''),'2147483647','native signed maximum stays readable');
  assert(geometry.bounds,'provider columns and scrollbar gutter fit their viewport');
  await page.evaluate(()=>dcdPreview.owner.mDCDList.trigger('scroll',{top:999999}));
  assert(await page.evaluate(()=>{
   const view=dcdPreview.owner.mDCDList.aciScrollBar('container')[0],r=view.getBoundingClientRect();
   const last=document.querySelector('[data-personal-stat="provider_7:marks_15"]').getBoundingClientRect();
   return last.top>=r.top-1&&last.bottom<=r.bottom+1;
  }),'last provider stat can be brought fully into view');
 }
 await page.evaluate(()=>{dcdPreview.ds.getSelectedBrother().dossier=providerStatOriginal.dossier;document.documentElement.style.fontSize=providerStatOriginal.font;delete window.providerStatOriginal;dcdPreview.owner.mDCDPanel.find('[data-page="overview"]').trigger('click');});
 await page.setViewportSize(previousSize);
 assert.equal(await page.locator('.dcd-panel .dcd-provider-records,.dcd-panel .ui-control.list').count(),0,'ordinary Record still has no provider section or scrollbar');
 report.cases.push({name:'provider-record-stats-visible-and-bounded',status:'passed',checks:count()});
};
