'use strict';
exports.check=async function({page,assert}){
 const cases=[];
 for(const scale of [8,10,12,14,17]){
  await page.evaluate(scale=>{document.documentElement.style.fontSize=scale+'px';$(window).trigger('resize');},scale);
  const result=await page.evaluate(scale=>{
   var o=dcdPreview.owner,ds=dcdPreview.ds,original=ds.getSelectedBrother().dossier,d=JSON.parse(JSON.stringify(original)),out={};
   d.UID=9000+scale;d.PersonalDetails.Epoch=700+scale;d.Distinctions.EffectsEnabled=false;
   var id=d.MilestoneList[0].ID;
   d.PersonalDetails.HonoursNotice={Epoch:d.PersonalDetails.Epoch,BattleID:500,MilestoneID:id,MilestoneIDs:[id],Text:'Earned a distinction in the last battle.'};
   ds.getSelectedBrother().dossier=d;
   var acknowledgements=()=>dcdPreview.calls.filter(c=>c.method==='onDCDHonoursNotice'&&c.data.dossierUID===d.UID),render=mode=>o.mDCDPanel.find('[data-page="'+mode+'"]').trigger('click');
   render('overview');out.record={calls:acknowledgements().length,cells:o.mDCDPanel.find('.dcd-record-stat').length,notices:o.mDCDPanel.find('.dcd-honours-notice').length};
   render('milestones');out.first={calls:acknowledgements().length,text:o.mDCDPanel.find('.dcd-honours-notice').text(),payload:acknowledgements()[0].data};
   var panel=o.mDCDPanel[0].getBoundingClientRect(),dock=o.mDCDPanel.find('.dcd-milestone-actions')[0],dockBox=dock.getBoundingClientRect();
   out.fit={badges:o.mDCDPanel.find('[data-milestone]').length,lists:o.mDCDPanel.find('.ui-control.list').length,
    badgesFit:o.mDCDPanel.find('[data-milestone]').toArray().every(e=>{var b=e.getBoundingClientRect();return b.top>=panel.top-.5&&b.bottom<=dockBox.top+.5;}),
    noticeFit:o.mDCDPanel.find('.dcd-honours-notice')[0].getBoundingClientRect().bottom<=dockBox.bottom+.5,
    dockHeight:dockBox.height,dockContent:dock.scrollHeight,dockOverflow:dock.scrollHeight>dock.clientHeight+1};
   delete d.PersonalDetails.HonoursNotice;render('milestones');out.refresh={calls:acknowledgements().length,notices:o.mDCDPanel.find('.dcd-honours-notice').length};
   render('overview');render('milestones');out.left={calls:acknowledgements().length,notices:o.mDCDPanel.find('.dcd-honours-notice').length};
   d.PersonalDetails.HonoursNotice={Epoch:d.PersonalDetails.Epoch-1,BattleID:501,MilestoneID:id,MilestoneIDs:[id],Text:'Stale notice.'};render('milestones');out.stale=acknowledgements().length;
   d.PersonalDetails.HonoursNotice.Epoch=d.PersonalDetails.Epoch;d.PersonalDetails.HonoursNotice.MilestoneIDs=[id,id];render('milestones');out.invalid=acknowledgements().length;
   d.PersonalDetails.HonoursNotice.MilestoneIDs=[id];d.Memorial=true;d.MemorialUID=d.UID;d.MemorialEpoch=d.PersonalDetails.Epoch;render('milestones');out.frozen=acknowledgements().length;
   ds.getSelectedBrother().dossier=original;render('milestones');return out;
  },scale);
  assert.equal(result.record.calls,0,'Record does not consume an unseen honour');assert.equal(result.record.cells,16);assert.equal(result.record.notices,0,'Record stays statistical');
  assert.equal(result.first.calls,1,'visible earned honours acknowledge once');assert.equal(result.first.text,'New honours earned.');
  assert.equal(result.first.payload.epoch,700+scale);assert.equal(result.first.payload.battleId,500);assert.equal(result.first.payload.milestoneIds.length,1);
  assert.equal(result.fit.badges,36);assert.equal(result.fit.lists,0);assert(result.fit.badgesFit,'all medals fit with an earned notice');assert(result.fit.noticeFit,'earned notice fits its dock: '+JSON.stringify(result.fit));assert(!result.fit.dockOverflow,'notice and disabled-effects message cannot clip at '+scale+': '+JSON.stringify(result.fit));
  assert.equal(result.refresh.calls,1);assert.equal(result.refresh.notices,1,'same-visit notice survives a native projection refresh');
  assert.equal(result.left.calls,1);assert.equal(result.left.notices,0,'leaving consumes the local notice');assert.equal(result.stale,1);assert.equal(result.invalid,1);assert.equal(result.frozen,1,'archives never acknowledge living honours');
  cases.push({scale,...result});
 }
 await page.evaluate(()=>{document.documentElement.style.fontSize='10px';$(window).trigger('resize');dcdPreview.owner.mDCDPanel.find('[data-page="milestones"]').trigger('click');});return cases;
};
