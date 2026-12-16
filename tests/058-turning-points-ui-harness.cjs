// Current Chronicle rendering and retained production navigation guard contracts.
// Direct helper probes use explicit test controls; removed Overview links are
// not presented as current UI. Chromium owns actual geometry acceptance.
const assert=require('assert');
const {probe,fixture,$,document,pending}=require('./ui-fixture.cjs').create();
$.fn.offset=function(){return {top:this[0].offsetValue||0,left:0};};
let checks=0;function check(value,label){assert(value,label);checks++;}
function setup(frozen=false){
 const f=fixture(frozen);f.dossier.History=[
  {Type:'recruited',Day:1,Data:{}},
  {Type:'first_kill',Day:2,Data:{enemy:'Brigand'}},
  {Type:'narrative_event',Day:10,Text:'He made a throwing net.',BriefText:'Made a throwing net.',Data:{title:'A useful craft',text:'He made a throwing net.'}},
  {Type:'permanent_injury',Day:11,Data:{name:'Missing eye'}}];
 f.dossier.PersonalDetails.TurningPoints=[{ID:'history:2',HistoryIndex:2,Day:10,Kind:'narrative_event',Title:'A useful craft',Text:'He made a throwing net.'}];
 probe.mode(f.owner,'overview');return f;
}
function control(f,point=f.dossier.PersonalDetails.TurningPoints[0]){
 const link=$('<button/>').appendTo(f.owner.mDCDPanel),binding={Panel:f.owner.mDCDPanel,DataSource:f.ds,Handle:f.ds.mSQHandle,Dossier:f.dossier,EntityID:f.brother.id,UID:f.dossier.UID,Epoch:7};
 link.on('click.test',()=>probe.turning(f.owner,f.dossier,point,link,binding));return link;
}
let f=setup(),original=JSON.stringify(f.dossier);check(!f.owner.mDCDPanel.find('.dcd-turning-point').length&&f.owner.mDCDList===null,'current fixed Record does not recreate retired career links');
probe.mode(f.owner,'chronicle');let row=f.owner.mDCDPanel.find('[data-history-index="2"]');
check(row.text()==='Made a throwing net.'&&row[0].tooltipData.elementId==='Memory'&&row[0].tooltipData.historyIndex===2,'brief Chronicle binds the exact full retained memory');
check(f.owner.mDCDPanel.find('[data-history-index="1"]').text()==='First kill: Brigand.','native first kill keeps original opponent');
check(f.owner.mDCDPanel.find('.dcd-day').text()==='Day 11Day 10Day 2Day 1','actual dates remain grouped newest first');
f.owner.mDCDList.trigger('scroll',{top:91});probe.mode(f.owner,'overview');probe.mode(f.owner,'chronicle');check(f.owner.mDCDList.aciScrollBar('container').scrollTop()===91,'Chronicle restores scroll through fixed Record');
check(JSON.stringify(f.dossier)===original&&!pending.length,'read-only current rendering preserves full history');
f=setup();f.owner.mDCDFilters[19]='injuries';control(f).trigger('click');row=f.owner.mDCDPanel.find('[data-history-index="2"]');
check(probe.state(f.owner,f.dossier).mode==='chronicle'&&f.owner.mDCDFilters[19]==='all'&&row.hasClass('is-career-target')&&document.activeElement===row[0],'retained helper targets exact evidence and overrides unrelated filter');
check(!pending.length,'navigation helper is read-only');
f=setup(true);control(f).trigger('click');check(document.activeElement===f.owner.mDCDPanel.find('[data-history-index="2"]')[0]&&!pending.length,'frozen helper is read-only');
for(const stale of ['selection','refresh','hidden','detached','handle','datasource','epoch','uid','entity']){
 f=setup();const link=control(f);
 if(stale==='selection')f.ds.brother={id:102,dossier:Object.assign({},f.dossier,{UID:20})};
 if(stale==='refresh')f.brother.dossier=JSON.parse(JSON.stringify(f.dossier));
 if(stale==='hidden')f.owner.mDCDPanel.hide();
 if(stale==='detached')link.remove();
 if(stale==='handle')f.ds.mSQHandle='replacement';
 if(stale==='datasource')f.owner.mDataSource=Object.assign({},f.ds);
 if(stale==='epoch')f.dossier.PersonalDetails.Epoch++;
 if(stale==='uid')f.dossier.UID++;
 if(stale==='entity')f.brother.id++;
 link.trigger('click');check(probe.state(f.owner,f.ds.brother.dossier).mode!=='chronicle','stale helper cannot navigate after '+stale);
}
for(const index of [-1,999,1.5,'2',null]){f=setup();f.dossier.PersonalDetails.TurningPoints[0].HistoryIndex=index;control(f).trigger('click');check(f.owner.mDCDPage==='overview','invalid retained index remains inert '+index);}
f=setup();f.dossier.PersonalDetails.TurningPoints[0].Kind='first_kill';control(f).trigger('click');check(f.owner.mDCDPage==='overview','target kind must match retained evidence');
f=setup();f.dossier.History[2].Day=null;f.dossier.History[2].BriefText='<b>Plain memory</b>';probe.mode(f.owner,'chronicle');row=f.owner.mDCDPanel.find('[data-history-index="2"]');check(row.text()==='<b>Plain memory</b>'&&!row.find('b').length&&f.owner.mDCDPanel.find('.dcd-day').text().includes('Date unknown'),'unknown date and plain brief memory remain faithful');
f=setup();f.dossier.History=[];probe.mode(f.owner,'chronicle');check(f.owner.mDCDPanel.text().includes('No memories yet.'),'empty Chronicle is useful');
const createList=$.fn.createList;
$.fn.createList=function(){const list=createList.apply(this,arguments);list.aciScrollBar('container')[0].clientHeight=0;return list;};
for(const stale of ['none','handle','epoch','entity','uid','datasource']){
 f=setup();control(f).trigger('click');const target=f.owner.mDCDPanel.find('[data-history-index="2"]'),viewport=f.owner.mDCDList.aciScrollBar('container');target[0].offsetValue=500;
 check(!!f.owner.mDCDCareerTarget,'hidden viewport defers focus '+stale);
 if(stale==='handle')f.ds.mSQHandle='later';if(stale==='epoch')f.dossier.PersonalDetails.Epoch++;if(stale==='entity')f.brother.id++;if(stale==='uid')f.dossier.UID++;if(stale==='datasource')f.owner.mDataSource=Object.assign({},f.ds);
 viewport[0].clientHeight=200;f.owner.mDCDList.trigger('update');check(f.owner.mDCDCareerTarget===null,'deferred request consumed or cancelled '+stale);
 check(stale==='none'?viewport.scrollTop()===492&&document.activeElement===target[0]:viewport.scrollTop()===0&&document.activeElement!==target[0],'late native update respects exact original owner '+stale);
}
$.fn.createList=createList;
console.log('PASS '+checks+' turning-point UI behavior checks (current Chronicle and direct retained guard probes; geometry not claimed)');
