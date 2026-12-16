// Deterministic callback/lifecycle supplement. Executes the installed native
// TooltipModule, its MSU router and the real DCD guard; this is not DOM geometry.
const fs = require('fs'), path = require('path'), vm = require('vm'), assert = require('assert');
const root = path.resolve(__dirname, '..');
const vanilla = process.env.DCD_UI_REFERENCE || 'C:/path/to/reference/dossier/vanilla/ui';
let checks = 0;
function check(value, message) { assert(value, message); checks++; }
function Element() { this[0] = {mounted:true}; this.visible = true; this.values = {}; this.events = []; }
Element.prototype.data = function(key, value) { if(arguments.length===1)return this.values[key];this.values[key]=value;return this; };
Element.prototype.attr = Element.prototype.data;
Element.prototype.removeData = function(key) { delete this.values[key]; return this; };
Element.prototype.is = function(value) { return typeof value==='string' ? this.visible : this===value; };
Element.prototype.isInDOM = function() { return this[0].mounted; };
Element.prototype.on = function(names, selector, data, callback) {
  if(typeof selector==='function')callback=selector;
  names.split(/\s+/).forEach(name=>this.events.push({name,data,callback}));return this;
};
Element.prototype.off = function(namespace) { this.events=this.events.filter(event=>event.name.indexOf(namespace)===-1);return this; };
Element.prototype.trigger = function(name) {
  this.events.slice().forEach(event=>{if(event.name.split('.')[0]===name)event.callback({data:event.data,type:name});});return this;
};
Element.prototype.removeClass = Element.prototype.addClass = function() { return this; };
Element.prototype.hide = function() { this.visible=false;return this; };
Element.prototype.remove = function() { this[0].mounted=false;return this; };
function Panel(elements) { Element.call(this);this.elements=elements; }
Panel.prototype=Object.create(Element.prototype);
Panel.prototype.find = function() { const elements=this.elements;return {each(callback){elements.forEach(element=>callback.call(element));return this;}}; };
Panel.prototype.empty = function() { this.elements.forEach(element=>element.remove());this.elements=[];return this; };
const pending = [], originals = {inventory:0,perks:0,close:0,unregister:0};
const jq = value=>value;
jq.fn={};jq.contains=(parent,node)=>node.mounted;jq.inArray=(value,list)=>list.indexOf(value);
function RightPanel() {}
RightPanel.prototype={registerModules(){},unregisterModules(){originals.unregister++;},switchToInventory(){originals.inventory++;return 'inventory';},switchToPerks(){originals.perks++;return 'perks';}};
function CharacterScreen() {}
CharacterScreen.prototype.hide=function(){originals.close++;};
const context={console:{log(){}},setTimeout,clearTimeout,$:jq,jQuery:jq,window:{},document:{documentElement:{}},
  CharacterScreenRightPanelModule:RightPanel,CharacterScreen,CharacterScreenDatasourceIdentifier:{Brother:{Selected:'selected',Updated:'updated'}},
  MSU:{Hooks:{}},SQ:{call(handle,method,data,callback){pending.push({handle,method,data,callback});}}};
vm.createContext(context);
vm.runInContext(fs.readFileSync(path.join(vanilla,'screens/tooltip/modules/tooltip_module.js'),'utf8'),context);
vm.runInContext(fs.readFileSync(path.dirname(vanilla)+'/../msu/ui/mods/msu/ui_hooks/tooltip_module.js','utf8'),context);
Object.keys(jq.fn).forEach(key=>Element.prototype[key]=jq.fn[key]);
const tooltip=Object.create(context.TooltipModule.prototype);
Object.assign(tooltip,{mSQHandle:'native-tooltip',mContainer:new Element(),mShowUITooltipTimer:null,mCurrentData:null,mCurrentElement:null,mIsVisible:false});
let shows=0;
tooltip.buildFromData=function(){};tooltip.setupUITooltip=function(){shows++;};
context.Screens={Tooltip:{isConnected(){return true;},getModule(){return tooltip;}}};
const source=require('./ui-source.cjs').source(root),anchor='window.DCDView = {';
assert.strictEqual(source.split(anchor).length,2,'one renderer attachment for in-memory test instrumentation');
// Expose closure helpers only in this VM. No production testing API is added.
vm.runInContext(source.replace(anchor,'window.__tooltipProbe = {bind:bindDossierTooltip,hide:hideDossierTooltips,identity:tooltipIdentity};\n'+anchor),context);
const probe=context.window.__tooltipProbe;
function fixture(kind, memorial=false) {
  const element=new Element(),panel=new Panel([element]),dossier=memorial?{UID:19,Memorial:true,MemorialUID:19,MemorialEpoch:3,PersonalDetails:{Epoch:3}}:{UID:19,PersonalDetails:{Epoch:3}};
  const brother={id:101,dossier},owner={mDCDPanel:panel,mDCDActive:true,mDCDTooltipEpoch:1,mDCDList:null,mDCDLayout:new Element(),
    mHeaderModule:{mContainer:new Element()},mDCDListener:function(){},mDCDUpdateListener:function(){},mDataSource:{mSQHandle:'character-handle',getSelectedBrother(){return owner.brother;},mEventListener:{selected:[],updated:[]}},brother};
  owner.mDataSource.mEventListener.selected.push(owner.mDCDListener);owner.mDataSource.mEventListener.updated.push(owner.mDCDUpdateListener);
  const data={contentType:'msu-generic',modId:'mod_dynamic_character_dossier',elementId:kind};
  if(kind==='Counter')data.counterId='kills';else if(kind==='Bonuses')data.statLabel='Melee Skill';else data.milestoneId='first_blood';
  if(memorial){data.memorialUID=19;data.memorialEpoch=3;}else{data.entityId=101;data.dossierUID=19;}
  probe.bind(owner,element,data);return {element,owner,data};
}
function request(fixture) { tooltip.showTooltip(fixture.element,fixture.data);const call=pending.pop();check(call.method==='onQueryMSUTooltipData','installed MSU route retained');return call; }
function respond(call) { call.callback([{id:1,type:'title',text:'Test distinction'}]); }
const actions={
  hide(f){tooltip.hideUITooltip();},hideAll(f){tooltip.hideTooltip();},refresh(f){probe.hide(f.owner,true);},filter(f){probe.hide(f.owner,true);},
  selection(f){f.owner.brother={id:102,dossier:{UID:20}};},hidden(f){f.owner.mDCDPanel.hide();},removed(f){f.element.remove();},
  inventory(f){check(RightPanel.prototype.switchToInventory.call(f.owner)==='inventory','native inventory switch delegated');},
  perks(f){check(RightPanel.prototype.switchToPerks.call(f.owner)==='perks','native perks switch delegated');},
  close(f){CharacterScreen.prototype.hide.call({mRightPanelModule:f.owner});},
  unregister(f){RightPanel.prototype.unregisterModules.call(f.owner);},
  memorialBack(f){context.window.DCDView.destroy(f.owner);},
  epoch(f){f.owner.brother.dossier.PersonalDetails.Epoch++;if(f.owner.brother.dossier.Memorial)f.owner.brother.dossier.MemorialEpoch++;},
  snapshot(f){f.owner.brother.dossier=Object.assign({},f.owner.brother.dossier);},
  handle(f){f.owner.mDataSource.mSQHandle='reconnected-character';},
  datasource(f){f.owner.mDataSource=Object.assign({},f.owner.mDataSource);}
};
for(const kind of ['Counter','Milestone','Bonuses']) {
  for(const memorial of [false,true]) {
    const f=fixture(kind,memorial),call=request(f),before=shows;respond(call);
    check(shows===before+1 && tooltip.mCurrentElement===f.element,'current '+kind+' reply renders '+(memorial?'memorial':'living'));
    for(const name of Object.keys(actions)) {
      const f=fixture(kind,memorial),call=request(f),before=shows;actions[name](f);respond(call);
      check(shows===before,'late '+kind+' reply suppressed after '+name+' '+(memorial?'memorial':'living'));
    }
    const empty=fixture(kind,memorial),emptyCall=request(empty),emptyBefore=shows;emptyCall.callback([]);
    check(shows===emptyBefore,'empty authoritative response does not create a blank '+kind+' tooltip');
    const first=fixture(kind,memorial),second=fixture(kind,memorial),old=request(first),current=request(second),replacementBefore=shows;
    respond(old);check(shows===replacementBefore,'older '+kind+' request cannot replace newer DCD request');respond(current);check(shows===replacementBefore+1,'latest '+kind+' request displays');
    const reload=fixture(kind,memorial);respond(request(reload));tooltip.reloadUITooltip();const reloading=pending.pop(),reloadBefore=shows;
    probe.hide(reload.owner,true);respond(reloading);check(shows===reloadBefore,'late '+kind+' reload suppressed after host teardown');
    const oldReload=fixture(kind,memorial);respond(request(oldReload));tooltip.reloadUITooltip();const staleReload=pending.pop();
    const replacement=fixture(kind,memorial);respond(request(replacement));const afterReplacement=shows;
    respond(staleReload);check(shows===afterReplacement && tooltip.mCurrentElement===replacement.element,'old '+kind+' reload cannot overwrite a newer tooltip target');
  }
  const dcd=fixture(kind),old=request(dcd),before=shows;
  tooltip.notifyBackendQueryTooltipData({contentType:'ui-element',elementId:'native'},()=>{shows++;});const native=pending.pop();
  check(native.method==='onQueryUIElementTooltipData','non-DCD native routing unchanged');respond(old);check(shows===before,'new native request invalidates old '+kind+' reply');
  native.callback([{id:1,type:'title',text:'Native'}]);check(shows===before+1,'non-DCD callback behavior retained');
}
check(originals.inventory>0 && originals.perks>0 && originals.close>0 && originals.unregister>0,'all original native lifecycle methods delegated');
const livingIdentity=probe.identity({UID:19,PersonalDetails:{Epoch:3}},{id:101},'Counter');
check(livingIdentity.epoch===3 && livingIdentity.entityId===101 && livingIdentity.dossierUID===19,'living tooltip payload carries bound campaign epoch');
const frozenIdentity=probe.identity({UID:19,Memorial:true,MemorialUID:19,MemorialEpoch:4,PersonalDetails:{Epoch:3}},{},'Milestone');
check(frozenIdentity.memorialEpoch===4 && !('epoch' in frozenIdentity) && !('entityId' in frozenIdentity),'frozen tooltip keeps its independent memorial epoch identity');
let unboundReplies=0;
for(const token of [undefined,'__proto__']) {
  tooltip.notifyBackendQueryTooltipData({contentType:'msu-generic',modId:'mod_dynamic_character_dossier',elementId:'Counter',dcdTooltipToken:token},()=>{unboundReplies++;});
  respond(pending.pop());
}
check(unboundReplies===2,'unbound/non-numeric tooltip tokens retain original routing without prototype lookup');
console.log('PASS '+checks+' tooltip lifecycle checks (installed native/MSU callbacks; DOM geometry and native gameplay pending)');
