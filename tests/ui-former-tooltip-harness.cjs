// Actual installed native/MSU tooltip callbacks against former frozen identities.
const fs=require('fs'),path=require('path'),assert=require('assert');
const original=fs.readFileSync(path.join(__dirname,'ui-tooltip-harness.cjs'),'utf8'),marker="for(const kind of ['Counter','Milestone','Bonuses']) {";
assert(original.indexOf(marker)>0,'shared tooltip adapter boundary');
const bootstrap=original.slice(0,original.indexOf(marker))+"\nreturn {context,probe,Element,Panel,tooltip,pending,request,respond,actions,getShows:()=>shows};";
const h=new Function('require','__dirname',bootstrap)(require,__dirname);
const {context:ctx,probe,Element,Panel,tooltip,pending,respond,actions}=h;
let checks=0;function check(value,label){assert(value,label);checks++;}
function fixture(kind){
  const element=new Element(),panel=new Panel([element]),dossier={UID:19,Former:true,FormerUID:19,FormerEpoch:3,Kind:'former',PersonalDetails:{Epoch:3}};
  const brother={dossier},owner={mDCDPanel:panel,mDCDActive:true,mDCDTooltipEpoch:1,mDCDList:null,mDCDLayout:new Element(),mHeaderModule:{mContainer:new Element()},brother,mDCDListener(){},mDCDUpdateListener(){}};
  owner.mDataSource={getSelectedBrother(){return owner.brother;},mEventListener:{selected:[owner.mDCDListener],updated:[owner.mDCDUpdateListener]}};
  const data=probe.identity(dossier,brother,kind);if(kind==='Counter')data.counterId='kills';else data.milestoneId='first_blood';
  probe.bind(owner,element,data);return {element,owner,data};
}
function request(f){tooltip.showTooltip(f.element,f.data);const call=pending.pop();check(call.method==='onQueryMSUTooltipData','installed MSU route for former');return call;}
for(const kind of ['Counter','Milestone']){
  let f=fixture(kind),call=request(f),before=h.getShows();respond(call);
  check(h.getShows()===before+1,'current former '+kind+' tooltip renders without native actor');
  check(f.data.formerUID===19&&f.data.formerEpoch===3&&!('entityId' in f.data)&&!('memorialUID' in f.data),'former tooltip carries only own frozen identity');
  for(const name of Object.keys(actions)){
    f=fixture(kind);call=request(f);before=h.getShows();actions[name](f);respond(call);
    check(h.getShows()===before,'late former '+kind+' suppressed after '+name);
  }
  for(const change of ['formerEpoch','uid','formerUID','kind','former','memorial']){
    f=fixture(kind);call=request(f);before=h.getShows();const d=f.owner.brother.dossier;
    if(change==='formerEpoch')d.FormerEpoch=4;
    if(change==='uid')d.UID=20;
    if(change==='formerUID')d.FormerUID=20;
    if(change==='kind')d.Kind='fallen';
    if(change==='former')d.Former=false;
    if(change==='memorial')d.Memorial=true;
    respond(call);check(h.getShows()===before,'former '+kind+' frozen identity mismatch '+change);
  }
  f=fixture(kind);call=request(f);before=h.getShows();probe.hide(f.owner,true);respond(call);
  check(h.getShows()===before,'Back unbinds former '+kind+' and cancels pending native reply');
}
console.log('PASS '+checks+' former tooltip checks (installed native/MSU routing; geometry and gameplay pending)');
