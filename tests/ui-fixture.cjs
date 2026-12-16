// Native controls with a deterministic DOM facade. Geometry belongs to browser tests.
const fs=require('fs'),path=require('path'),vm=require('vm'),assert=require('assert');
function create(options={}) {
const root=path.resolve(__dirname,'..'),vanilla=process.env.DCD_UI_REFERENCE||'C:/path/to/reference/dossier/vanilla/ui';
function Node(tag='div'){this.tag=tag;this.classes=[];this.attrs={};this.data={};this.children=[];this.parent=null;this.events=[];this.text='';this.visible=true;this.mounted=true;this.styles={};this.value='';this.clientHeight=200;this.top=0;}
// Explicit geometry stand-ins for complete-row fitting. Real geometry is checked
// by the Chromium suite; these values only permit behavioral fixture execution.
Node.prototype.getBoundingClientRect=function(){return {left:0,right:600,top:0,bottom:40};};
const documentNode=new Node(),windowNode=new Node(),screen=new Node(),document={documentElement:documentNode,activeElement:null};
screen.classes=['character-screen','character-screen-container'];screen.parent=documentNode;documentNode.children.push(screen);
function Query(nodes){this.nodes=nodes;this.length=nodes.length;nodes.forEach((n,i)=>this[i]=n);}
function descendants(node){return node.children.reduce((all,child)=>all.concat(child,descendants(child)),[]);}
function matches(node,selector){
  if(selector.indexOf(',')!==-1)return selector.split(',').some(part=>matches(node,part.trim()));
  selector=selector.replace(/:first$/,'');
  if(selector[0]==='.')return selector.slice(1).split('.').every(c=>node.classes.indexOf(c)!==-1);
  const attr=selector.match(/^\[([^=\]]+)(?:="([^"]*)")?\]$/);if(attr)return attr[2]===undefined?attr[1] in node.attrs:node.attrs[attr[1]]===attr[2];
  return node.tag===selector;
}
function select(nodes,selector){const result=[];selector.split(',').forEach(part=>{const found=nodes.filter(n=>matches(n,part));(part.endsWith(':first')?found.slice(0,1):found).forEach(n=>{if(result.indexOf(n)===-1)result.push(n);});});return new Query(result);}
function $(value){
  if(value instanceof Query)return value;
  if(value===document)return new Query([documentNode]);if(value===context.window)return new Query([windowNode]);
  if(value instanceof Node)return new Query([value]);
  if(typeof value==='string' && value[0]==='<'){
    const node=new Node((value.match(/^<(\w+)/)||[])[1]);
    Array.from(value.matchAll(/([\w-]+)=["']([^"']*)["']/g)).forEach(m=>{if(m[1]==='class')node.classes=m[2].split(' ');else node.attrs[m[1]]=m[2];});
    node.text=(value.match(/>([^<]*)<\//)||[])[1]||'';return new Query([node]);
  }
  if(typeof value==='string')return select(descendants(documentNode),value);
  return new Query([]);
}
$.fn=Query.prototype;$.isFunction=v=>typeof v==='function';$.proxy=(callback,owner)=>function(){return callback.apply(owner,arguments);};$.inArray=(value,list)=>list.indexOf(value);
$.contains=(parent,child)=>{while(child){if(child===parent)return true;child=child.parent;}return false;};
Query.prototype.each=function(callback){this.nodes.slice().forEach((n,i)=>callback.call(n,i,n));return this;};
Query.prototype.append=function(child){child=$(child);return this.each(function(){const parent=this;child.nodes.forEach(n=>{if(n.parent)n.parent.children=n.parent.children.filter(c=>c!==n);n.parent=parent;n.mounted=true;parent.children.push(n);});});};
Query.prototype.appendTo=function(parent){$(parent).append(this);return this;};
Query.prototype.find=function(selector){return select(this.nodes.reduce((all,n)=>all.concat(descendants(n)),[]),selector);};
Query.prototype.children=function(selector){const result=new Query(this.nodes.reduce((all,n)=>all.concat(n.children),[]));return selector?select(result.nodes,selector):result;};
Query.prototype.parent=function(){return new Query(this.nodes.map(n=>n.parent).filter(Boolean));};
Query.prototype.first=function(){return new Query(this.nodes.slice(0,1));};Query.prototype.last=function(){return new Query(this.nodes.slice(-1));};
Query.prototype.before=function(other){other=$(other);return this.each(function(){if(!this.parent)return;const parent=this.parent,index=parent.children.indexOf(this);other.nodes.forEach((n,i)=>{n.parent=parent;parent.children.splice(index+i,0,n);});});};
Query.prototype.closest=function(selector){let n=this[0];while(n){if(matches(n,selector))return $(n);n=n.parent;}return new Query([]);};
Query.prototype.attr=function(name,value){if(arguments.length===1)return this[0]&&this[0].attrs[name];return this.each(function(){this.attrs[name]=String(value);});};
Query.prototype.removeAttr=function(name){return this.each(function(){delete this.attrs[name];});};
Query.prototype.data=function(name,value){if(arguments.length===1)return this[0]&&this[0].data[name];return this.each(function(){this.data[name]=value;});};
Query.prototype.removeData=function(name){return this.each(function(){delete this.data[name];});};
Query.prototype.text=function(value){if(arguments.length===0)return this.nodes.map(n=>n.text+n.children.map(c=>$(c).text()).join('')).join('');return this.each(function(){this.text=String(value);this.children.forEach(c=>c.parent=null);this.children=[];});};
Query.prototype.html=Query.prototype.text;
Query.prototype.val=function(value){if(arguments.length===0)return this[0].value;return this.each(function(){this.value=value;});};
Query.prototype.addClass=function(classes){return this.each(function(){classes.split(' ').forEach(c=>{if(this.classes.indexOf(c)===-1)this.classes.push(c);});});};
Query.prototype.removeClass=function(classes){return this.each(function(){this.classes=this.classes.filter(c=>classes.split(' ').indexOf(c)===-1);});};
Query.prototype.toggleClass=function(classes,on){return on?this.addClass(classes):this.removeClass(classes);};
Query.prototype.hasClass=function(c){return this[0]&&this[0].classes.indexOf(c)!==-1;};
Query.prototype.is=function(selector){if(selector!==':visible')return matches(this[0],selector);let n=this[0];if(!n)return false;while(n){if(!n.visible)return false;n=n.parent;}return $.contains(documentNode,this[0]);};
Query.prototype.hide=function(){return this.each(function(){this.visible=false;});};Query.prototype.show=function(){return this.each(function(){this.visible=true;});};
Query.prototype.empty=function(){return this.each(function(){this.children.forEach(c=>c.parent=null);this.children=[];this.text='';});};
Query.prototype.remove=function(){return this.each(function(){if(this.parent)this.parent.children=this.parent.children.filter(c=>c!==this);this.parent=null;this.mounted=false;});};
Query.prototype.on=function(names){const args=Array.from(arguments),callback=args[args.length-1],data=args.length===4?args[2]:null;return this.each(function(){names.split(/\s+/).forEach(name=>this.events.push({name,callback,data}));});};
Query.prototype.click=function(callback){return this.on('click',callback);};
Query.prototype.off=function(name,callback){return this.each(function(){this.events=this.events.filter(e=>{
  const selected=name[0]==='.'?e.name.endsWith(name):e.name===name;
  return !selected || callback && callback!==e.callback;
});});};
Query.prototype.trigger=function(name,event={}){return this.each(function(){
  if(name==='scroll' && this.viewport && event.top!==undefined)this.viewport.top=event.top;
  const target=this,e=Object.assign({type:name,target,which:0,prevented:false,stopped:false,preventDefault(){this.prevented=true;},stopPropagation(){this.stopped=true;}},event);
  const bubbles=['click','keydown','keyup','input','change','paste','compositionstart','compositionend'].indexOf(name)!==-1;
  let current=target;while(current){current.events.slice().forEach(binding=>{if(binding.name.split('.')[0]===name){e.data=binding.data;if(binding.callback.call(current,e)===false){e.preventDefault();e.stopPropagation();}}});if(!bubbles || e.stopped)break;current=current.parent;}
  this.lastEvent=e;
});};
Query.prototype.css=function(name,value){if(typeof name==='object')return this.each(function(){Object.assign(this.styles,name);});if(arguments.length===1)return this[0].styles[name]||'14px';return this.each(function(){this.styles[name]=value;});};
Query.prototype.width=function(){return Number(this[0].styles.width)||600;};Query.prototype.height=function(){return Number(this[0].styles.height)||300;};Query.prototype.outerWidth=Query.prototype.width;
Query.prototype.focus=function(){document.activeElement=this[0];return this;};Query.prototype.blur=function(){document.activeElement=null;return this;};Query.prototype.shakeLeftRight=function(){return this;};
Query.prototype.velocity=function(properties,options){if(properties!=='finish' && options){if(options.begin)options.begin.call(this[0]);if(options.complete)options.complete.call(this[0]);}return this;};
Query.prototype.add=function(other){return new Query(this.nodes.concat($(other).nodes));};Query.prototype.scrollTop=function(value){if(arguments.length===0)return this[0].top;this[0].top=value;return this;};
Query.prototype.bindTooltip=function(data){return this.each(function(){this.tooltipData=data;});};
Query.prototype.unbindTooltip=function(){return this.each(function(){delete this.tooltipData;});};
// List measurements are deliberately fixed: behavioral assertions, never geometry.
Query.prototype.createList=function(){const list=$('<div class="ui-control list"/>').appendTo(this),viewport=$('<div class="list-content"/>').appendTo(list);list[0].viewport=viewport[0];return list;};
Query.prototype.findListScrollContainer=function(){return $(this[0].viewport);};Query.prototype.destroyList=Query.prototype.remove;
Query.prototype.aciScrollBar=function(kind){if(kind==='container')return $(this[0].viewport);if(kind==='options')return {delta:14};return this;};
const pending=[],originals={inventory:0,perks:0,close:0,unregister:0};
function RightPanel(){}RightPanel.prototype={registerModules(){},unregisterModules(){originals.unregister++;},switchToInventory(){originals.inventory++;},switchToPerks(){originals.perks++;}};
function CharacterScreen(){}CharacterScreen.prototype.hide=function(){originals.close++;};
const context={console:{log(){}},window:{},document,$,jQuery:$,Path:{GFX:'native://'},Helper:{numberWithCommas(v){return String(v);}},
  CharacterScreenRightPanelModule:RightPanel,CharacterScreen,CharacterScreenDatasourceIdentifier:{Brother:{Selected:'selected',Updated:'updated'}},
  SQ:{call(handle,method,data,callback){pending.push({handle,method,data,callback});}}};
vm.createContext(context);
for(const file of ['keys.js','controls/button.js','controls/input.js','controls/popup_dialog.js'])vm.runInContext(fs.readFileSync(path.join(vanilla,file),'utf8'),context);
const timers=[];
if(options.dismissal) {
  context.setTimeout=function(callback){timers.push(callback);return timers.length;};
  context.Asset={ICON_MONEY_SMALL:'money.png'};
  context.ErrorCode={Key:'native-error'};
  context.TooltipIdentifier={CharacterScreen:{DismissPopupDialog:{Compensation:'native-compensation'}}};
  Query.prototype.prop=function(name,value){if(arguments.length===1)return this[0]&&this[0][name];return this.each(function(){this[name]=value;});};
  Query.prototype.iCheck=function(action){if(action==='check'||action==='uncheck')this.prop('checked',action==='check').trigger(action==='check'?'ifChecked':'ifUnchecked');return this;};
  for(const file of ['screens/character/character_screen_identifiers.js','screens/character/character_screen_datasource.js','screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.js'])vm.runInContext(fs.readFileSync(path.join(vanilla,file),'utf8'),context);
}
const registration=require('./ui-source.cjs').source(root),anchor='window.DCDView = {';
const actionAnchor='return {noteText: noteText,';
assert.strictEqual(registration.split(actionAnchor).length,2);
const source=registration.replace(actionAnchor,
  'return {testSubmit:submitPersonalAction,testDistinction:submitDistinction,testEpithet:submitEpithet,noteText: noteText,');
assert.strictEqual(source.split(anchor).length,2);
vm.runInContext(source.replace(anchor,'window.__personalProbe={text:actions.noteText,open:actions.openNoteDialog,close:actions.closeNoteDialog,submit:actions.testSubmit,render:render,mode:changeMode,state:personalState,select:actions.testDistinction,openDossier:openDossier,closeDossier:closeDossier,layout:layoutDossierEntry,gap:entryGap,editable:shortcutEditable,epithet:actions.testEpithet,turning:openTurningPoint};\n'+anchor),context);
const probe=context.window.__personalProbe;
function fixture(memorial=false){
  $(screen).empty();pending.length=0;
  const first={ID:'first_blood',Name:'First Blood',Icon:'first.png',Day:null,FlavorText:'First step.',Description:'Claimed a first kill',ProgressionFamily:'kills',Rank:1},second={ID:'killer',Name:"Killer's Mark",Icon:'second.png',Day:20,FlavorText:'Later step.',Description:'Claimed 50 kills',ProgressionFamily:'kills',Rank:2};
  const dossier={UID:19,Name:'<b>Hermann & Dietrich</b>',Title:'the Ashen',Background:'Farmhand',DaysWithCompany:42,Counters:{battles:30,victories:24,retreats:6,kills:63,injuries:3},CurrentPermanentInjuries:[],MilestoneList:[first,second],DisplayMilestones:[second],History:[{Type:'narrative_event',Day:2,Data:{text:'A memory'}}],PersonalDetails:{Epoch:7,NotesRevision:2,NoteLimit:12,NoteTextLimit:240,
    Notes:[{ID:4,Day:11,EditedDay:null,Text:'Held the line.'}],BestBattle:{Kills:7,Day:12,Fatal:false,Source:'observed',Outcome:'victory'},
    Stats:[{ID:'survivals',Name:'Returned after being struck down',Value:2,Coverage:'Observed during tracking.'}],
    Families:[{ID:'kills',Name:'Kills',Value:63,Unit:'kills',Ranks:[{ID:'seasoned_killer',Name:'Reaper',Threshold:100}],NextID:'seasoned_killer'}]}};
  dossier.History.push({Type:'captain_note',Day:11,DCDOwnedNote:true,Data:{noteID:4,text:'Held the line.',title:"Captain's note"}});
  if(memorial)Object.assign(dossier,{Memorial:true,MemorialUID:19,MemorialEpoch:7,Death:{Kind:'battle',Day:45}});
  const brother={id:101,dossier,inventory:{items:['shield']},nativeMarker:'must survive'},ds={mSQHandle:'character-handle',mIsPopupOpen:false,mEventListener:{selected:[],updated:[]},
    getSelectedBrother(){return this.brother;},brother,notifications:[],notifyBackendPopupDialogIsVisible(value){this.mIsPopupOpen=value;this.notifications.push(value);}};
  const panel=$('<div class="dcd-panel"/>').appendTo($(screen)),owner={mDCDPanel:panel,mDCDActive:true,mDCDButton:null,mDCDList:null,mDCDPendingScroll:null,mDCDPositions:{},mDCDFilters:{},mDataSource:ds,mDCDLayout:$('<div/>'),mHeaderModule:{mContainer:$('<div/>')},mDCDListener:function(){}};
  probe.render(owner);return {owner,ds,brother,dossier};
}
function type(modal,text){modal.input.val(text).trigger('input');}
function save(modal){modal.element.findPopupDialogOkButton().trigger('click');return pending.pop();}
function response(f,revision=3){const d=JSON.parse(JSON.stringify(f.dossier));d.PersonalDetails.NotesRevision=revision;d.PersonalDetails.Notes.push({ID:5,Day:43,EditedDay:null,Text:'New note'});return {Success:true,Dossier:d};}
function modalFor(f,action='add'){probe.open(f.owner,action,action==='add'?null:f.dossier.PersonalDetails.Notes[0]);return f.owner.mDCDNoteDialog;}

return {context,probe,fixture,$,Node,Query,screen,document,documentNode,windowNode,pending,RightPanel,CharacterScreen,originals,
    vm,root,vanilla,timers,response,modalFor,type,save};
}
module.exports={create};
