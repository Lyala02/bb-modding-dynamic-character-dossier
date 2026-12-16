// Current Chronicle uses concise text plus authoritative full native Memory
// hovers. Removed related-story links are not restored by the current fixtures.
const assert=require('assert');
const {probe,fixture,pending}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
for(const archived of [false,true])for(const family of ['captain',null,'']){
 const f=fixture(archived),success='He drew the Ashen Oath from the stone. The blade answered him, and its oath became his own.',failure='The Ashen Oath would not move. He left the mountain alive.';
 f.dossier.History=[
  {Type:'narrative_outcome',Day:12,Category:'events',StoryFamily:family,BriefText:'Drew the Ashen Oath.',Text:success,Data:{title:'The Ashen Oath',text:success},RelatedParticipants:[{UID:19,Role:'master',Name:'Hermann'}]},
  {Type:'narrative_outcome',Day:11,Category:'events',StoryFamily:family,RelatedHistory:[1,-1,'0',999,0],Text:failure,Data:{title:'The Ashen Oath',text:failure},RelatedParticipants:[{UID:19,Role:'recipient',Name:'Hermann'},{UID:20,Role:'witness',Name:'Hermann'},{UID:21,Role:'participant',Name:'<b>Bruno</b>'}]},
  {Type:'first_kill',Day:10,Category:'battles',Data:{enemy:'Bandit'}}];
 const before=JSON.stringify(f.dossier);probe.mode(f.owner,'chronicle');
 for(const filter of ['all','events']){
  f.owner.mDCDPanel.find('[data-filter="'+filter+'"]').trigger('click');const first=f.owner.mDCDPanel.find('[data-history-index="0"]'),second=f.owner.mDCDPanel.find('[data-history-index="1"]');
  check(f.owner.mDCDPanel.find('.dcd-entry').length===(filter==='all'?3:2),'current filter retains outcome coverage '+archived+' '+filter);
  check(first.text()==='Drew the Ashen Oath.'&&second.text()==='The Ashen Oath','current brief/fallback title presentation is readable');
  for(const row of [first,second])check(row[0].tooltipData.elementId==='Memory'&&row[0].tooltipData.historyIndex===(row===first?0:1),'exact full outcome and participants remain accessible');
  check(!second.find('b').length&&!f.owner.mDCDPanel.find('.dcd-story-link').length,'plain participants cannot inject markup or obsolete controls');
  check(f.owner.mDCDPanel.find('.dcd-day').text()===(filter==='all'?'Day 12Day 11Day 10':'Day 12Day 11'),'actual day grouping is preserved');
 }
 f.owner.mDCDPanel.find('[data-filter="battles"]').trigger('click');check(f.owner.mDCDPanel.find('.dcd-entry').length===1,'Events outcomes do not leak into Battles');
 check(JSON.stringify(f.dossier)===before&&!pending.length,'related indices, identities, roles, full outcomes and dates are read-only');
 for(const stale of ['selection','refresh','epoch','uid','handle']){
  const old=f.owner.mDCDPanel.find('[data-history-index="2"]');if(stale==='selection')f.ds.brother={id:102,dossier:{UID:20}};if(stale==='refresh')probe.render(f.owner);if(stale==='epoch')f.dossier.PersonalDetails.Epoch++;if(stale==='uid')f.dossier.UID++;if(stale==='handle')f.ds.mSQHandle='new';old.trigger('click');check(!pending.length&&!f.owner.mDCDPanel.find('.is-career-target').length,'ordinary memory cannot mutate or follow stale retired links '+stale);
 }
}
console.log('PASS '+checks+' native story link UI checks (current memory context; native tooltip lifecycle covered separately)');
