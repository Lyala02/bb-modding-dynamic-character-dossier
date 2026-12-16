// Real production rendering/actions with installed native controls and delayed
// SQ callbacks. Uses the established DOM adapter; does not claim geometry.
const fs=require('fs'),path=require('path'),assert=require('assert');
const {probe,fixture,$,pending,document}=require('./ui-fixture.cjs').create();
let checks=0;function check(value,label){assert(value,label);checks++;}
const copy=value=>JSON.parse(JSON.stringify(value));
function setup(frozen=false){
  const f=fixture(frozen),medal=f.dossier.MilestoneList[1];medal.ID='seasoned_killer';medal.Name='Reaper';medal.Rank=3;
  f.dossier.PersonalDetails.Epithets={NameOnly:'Hermann',CurrentTitle:'the Ashen',CanAdopt:true,
    Choices:[{MilestoneID:'seasoned_killer',Title:'the Reaper',Preview:'Hermann the Reaper'}]};
  f.brother.name='Hermann';f.brother.title='the Ashen';
  f.ds.updateBrother=function(data){Object.assign(f.brother,data);};
  probe.mode(f.owner,'milestones','seasoned_killer');return f;
}
function adopt(f){f.owner.mDCDPanel.find('.dcd-epithet-action').trigger('click');return pending.pop();}
function reply(f,patch={}){
  const d=copy(f.dossier);d.Title='the Reaper';d.PersonalDetails.Epithets.CurrentTitle='the Reaper';
  return Object.assign({Success:true,Dossier:d,Name:'Hermann',Title:'the Reaper',Brother:{id:f.brother.id,character:{name:'Hermann',title:'the Reaper'},inventory:f.brother.inventory,nativeMarker:f.brother.nativeMarker}},patch);
}
let f=setup();
check(f.owner.mDCDPanel.find('.dcd-epithet-action').attr('aria-label')==='the Reaper','selected medal exposes its earned title on hover and accessible label');
check(f.owner.mDCDPanel.find('.dcd-epithet-status').length===0,'native identity already shows current custom title without another metadata line');
check(f.brother.title==='the Ashen' && pending.length===0,'rendering never adopts a title');
const inventory=f.brother.inventory,native=f.brother.nativeMarker;
f.owner.mDCDPanel.find('.dcd-epithet-action').focus();
let call=adopt(f);check(call.method==='onDCDEpithetAction' && call.data.name==='Hermann' && call.data.title==='the Ashen' && call.data.milestoneId==='seasoned_killer','request binds earned ID and compare-and-set native name/title');
adopt(f);check(pending.length===0,'duplicate clicks cannot queue additional adoption');
call.callback(reply(f));
check(f.brother.character.title==='the Reaper' && f.brother.dossier.Title==='the Reaper','real native DTO shape refreshes actual committed name/title');
check(f.brother.inventory===inventory && f.brother.nativeMarker===native,'native DTO retains unrelated actor data');
check(!f.owner.mDCDPanel.find('.dcd-epithet-action').isEnabled(),'already-used title cannot be adopted repeatedly');
check(document.activeElement===f.owner.mDCDPanel.find('[data-page="milestones"]')[0],'reply restores keyboard focus to the live Milestones tab');
f=setup();call=adopt(f);const elsewhere=$('<button/>').appendTo($(document.documentElement));elsewhere.focus();
call.callback(reply(f));check(document.activeElement===elsewhere[0],'title reply does not steal focus from an unrelated control');

for(const kind of ['brother','epoch','handle','close']){
  f=setup();call=adopt(f);const before=f.brother.dossier;
  if(kind==='brother')f.ds.brother={id:102,dossier:copy(before)};
  if(kind==='epoch')f.dossier.PersonalDetails.Epoch++;
  if(kind==='handle')f.ds.mSQHandle='replacement-handle';
  if(kind==='close')probe.closeDossier(f.owner);
  call.callback(reply(f));check(f.brother.dossier===before && f.brother.title==='the Ashen','stale adoption reply rejected after '+kind);
}
f=setup();call=adopt(f);probe.mode(f.owner,'overview');call.callback(reply(f));
check(f.brother.dossier.Title==='the Reaper' && f.owner.mDCDPage==='overview' &&
  document.activeElement===f.owner.mDCDPanel.find('[data-page="overview"]')[0],
  'same-record page change keeps an authoritative title reply and Record focus');
f=setup();call=adopt(f);const refreshed=copy(f.dossier);refreshed.PersonalDetails.Epithets.CurrentTitle='the Watchful';refreshed.Title='the Watchful';
call.callback({Success:false,RefreshRequired:true,Dossier:refreshed,Message:'Name changed.',Brother:{id:f.brother.id,character:{name:'Hermann',title:'the Watchful'}}});
check(f.brother.dossier.Title==='the Watchful' && f.brother.character.title==='the Watchful','CAS conflict refreshes current native title without retry');
check(pending.length===0,'conflict never auto-retries the original choice');
f=setup();call=adopt(f);call.callback({Success:false,Message:'Not earned.'});
check(f.owner.mDCDPanel.find('.dcd-epithet-action').isEnabled() && f.brother.title==='the Ashen','rejected request leaves title unchanged and action usable');
f=setup();call=adopt(f);const newer=copy(f.dossier);newer.PersonalDetails.NotesRevision++;
f.brother.dossier=newer;call.callback(reply(f));check(f.brother.dossier===newer,'reply cannot overwrite newer captain notes');
f=setup(true);check(!f.owner.mDCDPanel.find('.dcd-epithet-action').length,'frozen dossiers offer no title mutation');
f=setup();f.dossier.PersonalDetails.Epithets.CanAdopt=false;probe.render(f.owner);
check(!f.owner.mDCDPanel.find('.dcd-epithet-action').isEnabled(),'combat/world gate disables title adoption');
probe.epithet(f.owner,'seasoned_killer');check(pending.length===0,'disabled action cannot bypass its backend gate via handler');
f=setup();probe.epithet(f.owner,'winters_bane');check(pending.length===0,'unoffered titles cannot be requested');
f=setup();f.dossier.PersonalDetails.Epithets.Choices[0].Title='<img src=x onerror=bad()> the Reaper';probe.render(f.owner);
check(f.owner.mDCDPanel.find('.dcd-epithet-action').attr('aria-label').includes('<img') && !f.owner.mDCDPanel.find('.dcd-epithet-action img').length,'accessible title stays literal text');
function noticeFixture(frozen=false){const f=fixture(frozen);f.dossier.PersonalDetails.HonoursNotice={Epoch:f.dossier.PersonalDetails.Epoch,BattleID:12,
  MilestoneID:f.dossier.MilestoneList[1].ID,MilestoneIDs:[f.dossier.MilestoneList[1].ID],Text:'Earned <b>Killer</b> in the last battle.'};return f;}
f=noticeFixture();probe.mode(f.owner,'milestones');call=pending.pop();
check(call.method==='onDCDHonoursNotice' && call.data.dossierUID===f.dossier.UID && call.data.battleId===12,'visible Dossier acknowledges exact transient honour');
check(f.owner.mDCDPanel.find('.dcd-honours-notice').text()==='New honours earned.' && !f.owner.mDCDPanel.find('.dcd-honours-notice b').length,'fallback notice is plain text beside current milestone actions');
delete f.dossier.PersonalDetails.HonoursNotice;probe.render(f.owner);
check(pending.length===0 && f.owner.mDCDPanel.find('.dcd-honours-notice').length,'acknowledged notice survives routine projection refresh during the same Milestones visit');
probe.mode(f.owner,'chronicle');probe.mode(f.owner,'milestones');
check(pending.length===0 && !f.owner.mDCDPanel.find('.dcd-honours-notice').length,'leaving Milestones consumes local notice display');
f=noticeFixture();probe.mode(f.owner,'milestones');pending.pop();probe.closeDossier(f.owner);
f.owner.mDCDActive=true;f.owner.mDCDPanel.show();probe.render(f.owner);
check(pending.length===0 && !f.owner.mDCDPanel.find('.dcd-honours-notice').length,'reopening Dossier cannot replay a locally acknowledged notice');
f=noticeFixture();probe.mode(f.owner,'milestones');pending.pop();const selected=f.ds.brother;
f.ds.brother={id:102,dossier:copy(f.dossier)};f.ds.brother.dossier.UID++;delete f.ds.brother.dossier.PersonalDetails.HonoursNotice;probe.render(f.owner);
f.ds.brother=selected;probe.render(f.owner);
check(pending.length===0 && !f.owner.mDCDPanel.find('.dcd-honours-notice').length,'switching brothers ends the previously acknowledged notice visit');
f=noticeFixture();f.owner.mDCDPanel.hide();probe.mode(f.owner,'milestones');check(pending.length===0,'hidden render does not acknowledge notice');
f.owner.mDCDPanel.show();probe.render(f.owner);check(pending.pop().method==='onDCDHonoursNotice','notice survives until a visible Dossier visit');
f=noticeFixture(true);probe.mode(f.owner,'milestones');check(pending.length===0 && !f.owner.mDCDPanel.find('.dcd-honours-notice').length,'archives never consume living notices');
f=noticeFixture();f.dossier.PersonalDetails.HonoursNotice.Epoch++;probe.mode(f.owner,'milestones');check(pending.length===0,'old campaign notice is ignored');
f=noticeFixture();f.dossier.PersonalDetails.HonoursNotice.MilestoneID='unearned';probe.mode(f.owner,'milestones');check(pending.length===0,'unearned notice cannot open a distinction');
f=noticeFixture();probe.mode(f.owner,'milestones');pending.pop();
const earlyNotice=copy(f.dossier.PersonalDetails.HonoursNotice),lateMedal=copy(f.dossier.MilestoneList[1]);lateMedal.ID='arena_champion';lateMedal.Name='Arena Champion';
f.dossier.MilestoneList.push(lateMedal);f.dossier.PersonalDetails.HonoursNotice.MilestoneID=lateMedal.ID;f.dossier.PersonalDetails.HonoursNotice.MilestoneIDs=[lateMedal.ID];f.dossier.PersonalDetails.HonoursNotice.Text='Earned Arena Champion after settlement.';
probe.render(f.owner);call=pending.pop();
check(call&&call.method==='onDCDHonoursNotice'&&call.data.battleId===earlyNotice.BattleID&&f.owner.mDCDPanel.find('.dcd-honours-notice').text()==='New honours earned.',
  'late arena award in the same battle produces a fresh notice after an earlier honour');
probe.render(f.owner);check(pending.length===0,'same-battle late arena notice is acknowledged only once');
f.dossier.PersonalDetails.HonoursNotice=earlyNotice;probe.render(f.owner);check(pending.length===0,'older cached notice cannot replay after later award in the same battle');
f=noticeFixture();const compound=f.dossier.PersonalDetails.HonoursNotice;compound.MilestoneIDs.push(f.dossier.MilestoneList[0].ID);
probe.mode(f.owner,'milestones');call=pending.pop();
check(JSON.stringify(call.data.milestoneIds)===JSON.stringify(compound.MilestoneIDs)&&call.data.milestoneIds!==compound.MilestoneIDs,'compound notice acknowledgement carries detached exact displayed milestone IDs');
compound.MilestoneID=compound.MilestoneIDs[1];compound.MilestoneIDs=[compound.MilestoneID];probe.render(f.owner);
check(pending.length===0,'secondary ID from an acknowledged compound notice does not replay');
for(const value of [undefined,[],['unearned'],[earlyNotice.MilestoneID,earlyNotice.MilestoneID]]){
  f=noticeFixture();f.dossier.PersonalDetails.HonoursNotice.MilestoneIDs=value;probe.mode(f.owner,'milestones');
  check(pending.length===0&&!f.owner.mDCDPanel.find('.dcd-honours-notice').length,'malformed displayed milestone IDs cannot consume recognition '+JSON.stringify(value));
}
f=noticeFixture();
const expanded=f.dossier.PersonalDetails.HonoursNotice;
for(let index=0;index<27;index++){
  const medal=copy(f.dossier.MilestoneList[1]);medal.ID='added_'+index;medal.Name='Additional deed '+index;
  f.dossier.MilestoneList.push(medal);expanded.MilestoneIDs.push(medal.ID);
}
probe.mode(f.owner,'milestones');call=pending.pop();
check(call&&call.method==='onDCDHonoursNotice'&&call.data.milestoneIds.length===28,
  'compound recognition is bounded by earned medals rather than obsolete original 26-medal catalogue');
check(JSON.stringify(call.data.milestoneIds)===JSON.stringify(expanded.MilestoneIDs),
  'expanded notice acknowledges only its exact detached displayed IDs');
console.log('PASS '+checks+' earned title UI checks (native geometry pending)');
