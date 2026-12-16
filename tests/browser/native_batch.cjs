'use strict';
const path=require('path');
const {assert,count}=require('./assertions.cjs')();
async function runNativeBatch(page,config,report,baseline){
 await page.addScriptTag({path:path.join(config.root,'mod/ui/mods/dynamic_character_dossier/native_batch.js')});
 async function setup(){
  await page.setViewportSize({width:1280,height:900});
  await page.evaluate(brothers=>{
   document.documentElement.style.fontSize='10px';
   const p=dcdPreview,o=p.owner;
   $('.popup-dialog').each(function(){$(this).destroyPopupDialog();});
   p.ds.mIsPopupOpen=false;p.ds.mBrothersList=JSON.parse(JSON.stringify(brothers));p.ds.mSelectedBrotherIndex=0;
   p.ds.mBrothersList[0].dossier.PersonalDetails.Notes=[];p.ds.mBrothersList[0].dossier.PersonalDetails.NotesRevision=0;
   p.ds.mBrothersList[0].dossier.Distinctions.ActiveID=null;
   p.ds.mBrothersList[0].stats.regularDamage=21.25;
   p.ds.mBrothersList[0].dossier.PersonalDetails.Epithets={CanAdopt:true,NameOnly:'Hermann',CurrentTitle:'the Ashen',Choices:[{MilestoneID:'seasoned_killer',Title:'the Reaper',Preview:'Hermann the Reaper'}]};
   // Native formation/reserve arrays include empty slots between real brothers.
   p.ds.mBrothersList=p.ds.mBrothersList.reduce((slots,brother)=>slots.concat([brother,null]),[null]);p.ds.mSelectedBrotherIndex=1;
   o.mDCDModes={};o.mDCDPositions={};o.mDCDFilters={};o.mDCDPage='overview';o.mDCDButton.trigger('click');p.ds.updateBrother(p.ds.getSelectedBrother());
   window.nativeBatchReplies=[];window.nativeBatchActions=[];
   window.nativeBatchRoot={mSQHandle:'screen-handle',mDataSource:p.ds,mRightPanelModule:o};
   SQ.call=function(handle,method,data,callback){
    if(method==='onDCDNativeBatchReport'){nativeBatchReplies.push(data);return;}
    if(method==='onDCDPersonalAction'){
     nativeBatchActions.push(data);
     const b=p.ds.getSelectedBrother(),d=JSON.parse(JSON.stringify(b.dossier)),details=d.PersonalDetails;
     if(data.action==='add')details.Notes.push({ID:details.NotesRevision+1,Day:1,EditedDay:null,Text:data.text});
     if(data.action==='edit'){const note=details.Notes.find(n=>n.ID===data.noteId);note.Text=data.text;note.EditedDay=1;}
     if(data.action==='delete')details.Notes=details.Notes.filter(n=>n.ID!==data.noteId);
     details.NotesRevision++;callback({Success:true,Dossier:d});return;
    }
    if(method==='onDCDDistinctionAction'){
     const b=JSON.parse(JSON.stringify(p.ds.getSelectedBrother())),d=b.dossier;
     d.Distinctions.ActiveID=data.activeId;d.Distinctions.Revision++;
     b.character.name='Hermann';b.character.title=d.PersonalDetails.Epithets.CurrentTitle;
     b.stats.meleeSkill=data.activeId ? 62 : 60;b.stats.rangeSkill=data.activeId ? 42 : 40;
     callback({Success:true,Dossier:d,Brother:b});return;
    }
    if(method==='onDCDEpithetAction'){
     const b=JSON.parse(JSON.stringify(p.ds.getSelectedBrother())),d=b.dossier;
     const title=d.PersonalDetails.Epithets.Choices.find(c=>c.MilestoneID===data.milestoneId).Title;
     d.Title=title;d.PersonalDetails.Epithets.CurrentTitle=title;
     b.character.name='Hermann';b.character.title=title;callback({Success:true,Dossier:d,Brother:b});return;
    }
    return originalBrowserSQ(handle,method,data,callback);
   };
   $(window).trigger('resize');
  },baseline);
  await page.waitForTimeout(350);
 }
 async function test(name,fn){
  console.log('RUN '+name);const before=count(),started=Date.now();
  try{await setup();await fn();report.cases.push({name,status:'passed',checks:count()-before,elapsedMs:Date.now()-started});console.log('PASS '+name);}
  catch(error){report.cases.push({name,status:'failed',error:error.stack,elapsedMs:Date.now()-started});await page.screenshot({path:path.join(config.output,'failure-'+name+'.png'),fullPage:true});}
 }
 await test('native-batch-real-ui-driver-sequence',async()=>{
  const commands=['overview','chronicle','note-add','note-edit','note-cancel','note-delete','distinction-select','distinction-clear','title-adopt','native-tabs','save-checkpoint'];
  for(let i=0;i<commands.length;i++){
   await page.evaluate(({command,nonce})=>{
    const d=dcdPreview.ds.getSelectedBrother().dossier;
    CharacterScreen.prototype.dcdNativeBatchStep.call(nativeBatchRoot,{Session:'browser-contract',Token:'token',Epoch:d.PersonalDetails.Epoch,UID:d.UID,Entity:dcdPreview.ds.getSelectedBrother().id,Nonce:nonce,Command:command,Text:command==='note-edit'?'Edited native driver note.':'Native driver checkpoint.',ActiveTarget:'seasoned_killer',TitleMilestone:'seasoned_killer',TitleTarget:'the Reaper'});
   },{command:commands[i],nonce:i+1});
   await page.waitForFunction(n=>nativeBatchReplies.length===n,i+1,{timeout:20000});
   const reply=await page.evaluate(()=>nativeBatchReplies[nativeBatchReplies.length-1]);
   assert.strictEqual(reply.Success,true,commands[i]+': '+reply.Detail);assert.strictEqual(reply.Command,commands[i]);assert.strictEqual(reply.Nonce,i+1);
   assert.strictEqual(reply.NativeStats.regularDamage,'21.25','fractional native stat is encoded losslessly for SQ');
   assert.strictEqual(await page.evaluate(()=>dcdPreview.ds.getSelectedBrother().stats.regularDamage),21.25,'reporting does not mutate native datasource stats');
  }
  const state=await page.evaluate(()=>({notes:dcdPreview.ds.getSelectedBrother().dossier.PersonalDetails.Notes,revision:dcdPreview.ds.getSelectedBrother().dossier.PersonalDetails.NotesRevision,actions:nativeBatchActions.map(x=>x.action)}));
  assert.strictEqual(state.notes.length,1);assert.strictEqual(state.notes[0].Text,'Native driver checkpoint.');
  assert.strictEqual(state.revision,4);assert.deepStrictEqual(state.actions,['add','edit','delete','add']);
 });
 await test('native-batch-cancellation-and-wrong-identity',async()=>{
  await page.evaluate(()=>{
   const d=dcdPreview.ds.getSelectedBrother().dossier;
   CharacterScreen.prototype.dcdNativeBatchStep.call(nativeBatchRoot,{Session:'s',Token:'t',Epoch:d.PersonalDetails.Epoch,UID:'absent',Entity:99,Nonce:1,Command:'note-add',Text:'Refuse'});
  });
  assert.strictEqual(await page.evaluate(()=>nativeBatchReplies[0].Success),false);
  await page.evaluate(()=>{
   const d=dcdPreview.ds.getSelectedBrother().dossier;
   CharacterScreen.prototype.dcdNativeBatchStep.call(nativeBatchRoot,{Session:'s',Token:'t',Epoch:d.PersonalDetails.Epoch,UID:d.UID,Entity:1,Nonce:2,Command:'note-add',Text:'Cancelled'});
   CharacterScreen.prototype.dcdNativeBatchCancel.call(nativeBatchRoot,{Session:'s',Token:'t',UID:d.UID,Epoch:d.PersonalDetails.Epoch,Nonce:1});
  });
  assert.strictEqual(await page.locator('.popup-dialog').count(),1,'stale cancel cannot close current modal');
  await page.evaluate(()=>{
   const d=dcdPreview.ds.getSelectedBrother().dossier;
   CharacterScreen.prototype.dcdNativeBatchCancel.call(nativeBatchRoot,{Session:'s',Token:'t',UID:d.UID,Epoch:d.PersonalDetails.Epoch,Nonce:2});
  });
  await page.waitForFunction(()=>nativeBatchReplies.length===2,null,{timeout:5000});
  assert.strictEqual(await page.evaluate(()=>nativeBatchReplies[1].Success),false);
  await page.waitForFunction(()=>document.querySelectorAll('.popup-dialog').length===0,null,{timeout:5000});
  assert.strictEqual(await page.evaluate(()=>nativeBatchActions.length),0);
  assert.strictEqual(await page.locator('.popup-dialog').count(),0);
 });
}
module.exports={runNativeBatch};
