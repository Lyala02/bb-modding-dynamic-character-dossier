const assert=require('assert');
const {probe,fixture,pending}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
function setup(frozen=false){
  const f=fixture(frozen);f.dossier.PersonalDetails.ExtensionRows=[
    {ID:'ne:training',Kind:'training',Title:'<b>Shield Drill</b>',Text:'<img src=x> Knock Back costs 3 less Fatigue.',Day:7,Enabled:true,Available:true}
  ];probe.mode(f.owner,'chronicle');return f;
}
let f=setup(),row=f.owner.mDCDPanel.find('[data-record-context="extension:ne:training"]');
check(row.length===1&&row.text()==='Kept the lessons of his training.','provider training has current brief Chronicle context');
check(row[0].tooltipData.elementId==='RecordDetail'&&row[0].tooltipData.detailId==='extension:ne:training','full provider title/rules resolve through authoritative native hover');
check(!row.find('b').length&&!row.find('img').length&&pending.length===0,'provider strings cannot inject markup or commands');
check(f.owner.mDCDPanel.find('.dcd-day').text().includes('Day 7'),'award date remains visible');
for(const frozen of [false,true])for(const available of [false,true]){
 f=setup(frozen);const source=f.dossier.PersonalDetails.ExtensionRows[0];source.Available=available;source.Enabled=available;const before=JSON.stringify(f.dossier);probe.render(f.owner);
 row=f.owner.mDCDPanel.find('[data-record-context="extension:ne:training"]');
 check(row.text()==='Kept the lessons of his training.'&&row[0].tooltipData.detailId==='extension:ne:training','historical training remains readable with full context '+frozen+' '+available);
 check(JSON.stringify(f.dossier)===before&&!pending.length,'render preserves accepted provider facts and cannot activate training '+frozen+' '+available);
 if(frozen){f.dossier.Memorial=false;f.dossier.Former=true;f.dossier.FormerUID=f.dossier.UID;f.dossier.FormerEpoch=7;f.dossier.Departure={Day:7,Kind:'dismissed'};probe.render(f.owner);check(f.owner.mDCDPanel.find('[data-record-context="extension:ne:training"]').length===1,'Former retains same full historical context');}
}
f=setup();f.dossier.PersonalDetails.ExtensionRows[0].Day=null;probe.render(f.owner);check(f.owner.mDCDPanel.find('.dcd-day').text().includes('Date unknown'),'unknown provider date remains unknown');
for(const frozen of [false,true]){
  f=fixture(frozen);const medal=f.dossier.MilestoneList[1];medal.Icon='';medal.ProviderAvailable=false;
  probe.mode(f.owner,'milestones',medal.ID);check(f.owner.mDCDPanel.find('[data-milestone="'+medal.ID+'"]').attr('aria-label')===medal.Name,'missing provider medal has a text fallback '+frozen);
  check(f.owner.mDCDPanel.find('[data-milestone="'+medal.ID+'"]').find('.dcd-medal-image').find('img').length===0,'missing provider medal never requests blank or absent artwork '+frozen);
  check(f.owner.mDCDPanel.find('[data-milestone="'+medal.ID+'"]').find('.dcd-medal-image').attr('src')===undefined,'missing provider fallback is text, not a broken image '+frozen);
}
console.log('PASS '+checks+' extension UI checks');
