// Actual installed result screen and native button/dialog/list controls, with
// deterministic DOM geometry facades. This is behavior, not Coherent acceptance.
const fs=require('fs'),path=require('path'),vm=require('vm'),assert=require('assert');
const root=path.resolve(__dirname,'..'),native=process.env.DCD_UI_REFERENCE||'C:/path/to/reference/dossier/vanilla/ui';
const reference=process.env.DCD_HONOURS_REFERENCE||path.join(native,'screens/tactical/tactical_combat_result_screen');
let checks=0,destroyed=0;function check(value,label){assert(value,label);checks++;}
function Node(tag='div'){this.tag=tag;this.classes=[];this.children=[];this.parent=null;this.attrs={};this.data={};this.styles={};this.events=[];this.text='';this.visible=true;this.top=0;this.rect=null;}
Node.prototype.getBoundingClientRect=function(){
  if(this.rect)return this.rect;
  if(this.classes.includes('footer'))return {left:0,right:1000,top:700,bottom:770};
  if(this.classes.includes('dcd-honours-button-slot'))return {left:20,right:195,top:711,bottom:754};
  if(this.classes.includes('l-button-bar'))return {left:412,right:588,top:711,bottom:754};
  if(this.classes.includes('ui-control') && this.parent)return this.parent.getBoundingClientRect();
  return {left:0,right:0,top:0,bottom:0};
};
const documentNode=new Node(),document={};
function Query(nodes){this.nodes=nodes;this.length=nodes.length;nodes.forEach((n,i)=>this[i]=n);}
function descendants(n){return n.children.reduce((all,c)=>all.concat(c,descendants(c)),[]);}
function matches(n,s){s=s.replace(/:first$/,'');if(s[0]==='.')return s.slice(1).split('.').every(c=>n.classes.includes(c));const prefix=s.match(/^div\[id\^=([^\]]+)\]$/);if(prefix)return n.tag==='div'&&typeof n.attrs.id==='string'&&n.attrs.id.startsWith(prefix[1]);return n.tag===s;}
function select(nodes,s){const all=[];s.split(',').forEach(part=>{part=part.trim();const found=nodes.filter(n=>matches(n,part));(part.endsWith(':first')?found.slice(0,1):found).forEach(n=>{if(!all.includes(n))all.push(n);});});return new Query(all);}
function $(v){if(v instanceof Query)return v;if(v instanceof Node)return new Query([v]);if(typeof v==='string'&&v[0]==='<'){const n=new Node((v.match(/^<(\w+)/)||[])[1]);for(const m of v.matchAll(/([\w-]+)=["']([^"']*)["']/g)){if(m[1]==='class')n.classes=m[2].split(' ');else n.attrs[m[1]]=m[2];}n.text=(v.match(/>([^<]*)<\//)||[])[1]||'';return new Query([n]);}return typeof v==='string'?select(descendants(documentNode),v):new Query([]);}
$.fn=Query.prototype;$.isArray=Array.isArray;$.isFunction=v=>typeof v==='function';$.proxy=(fn,owner)=>fn.bind(owner);$.contains=(p,c)=>{while(c){if(c===p)return true;c=c.parent;}return false;};
Query.prototype.each=function(fn){this.nodes.slice().forEach((n,i)=>fn.call(n,i,n));return this;};
Query.prototype.append=function(v){v=$(v);return this.each(function(){const p=this;v.nodes.forEach(n=>{if(n.parent)n.parent.children=n.parent.children.filter(c=>c!==n);n.parent=p;p.children.push(n);});});};
Query.prototype.appendTo=function(p){$(p).append(this);return this;};
Query.prototype.find=function(s){return select(this.nodes.reduce((all,n)=>all.concat(descendants(n)),[]),s);};
Query.prototype.children=function(){return new Query(this.nodes.reduce((all,n)=>all.concat(n.children),[]));};Query.prototype.parent=function(){return new Query(this.nodes.map(n=>n.parent).filter(Boolean));};
Query.prototype.before=function(v){v=$(v);return this.each(function(){if(!this.parent)return;const p=this.parent,i=p.children.indexOf(this);v.nodes.forEach((n,j)=>{n.parent=p;p.children.splice(i+j,0,n);});});};
Query.prototype.attr=function(k,v){if(arguments.length===1)return this[0]&&this[0].attrs[k];return this.each(function(){this.attrs[k]=String(v);});};
Query.prototype.removeAttr=function(k){return this.each(function(){delete this.attrs[k];});};Query.prototype.data=function(k,v){if(arguments.length===1)return this[0]&&this[0].data[k];return this.each(function(){this.data[k]=v;});};
Query.prototype.text=function(v){if(!arguments.length)return this.nodes.map(n=>n.text+n.children.map(c=>$(c).text()).join('')).join('');return this.each(function(){this.text=String(v);this.children=[];});};Query.prototype.html=Query.prototype.text;
Query.prototype.addClass=function(v){return this.each(function(){v.split(' ').forEach(c=>{if(!this.classes.includes(c))this.classes.push(c);});});};Query.prototype.removeClass=function(v){return this.each(function(){this.classes=this.classes.filter(c=>!v.split(' ').includes(c));});};Query.prototype.hasClass=function(v){return this[0]&&this[0].classes.includes(v);};
Query.prototype.on=function(names,fn){return this.each(function(){names.split(/\s+/).forEach(name=>this.events.push({name,fn}));});};
Query.prototype.off=function(name,fn){return this.each(function(){this.events=this.events.filter(e=>e.name!==name||(fn&&e.fn!==fn));});};
Query.prototype.trigger=function(name,values={}){return this.each(function(){this.events.slice().forEach(e=>{if(e.name.split('.')[0]===name)e.fn.call(this,Object.assign({target:this,preventDefault(){},stopPropagation(){}},values));});});};Query.prototype.click=function(fn){return arguments.length?this.on('click',fn):this.trigger('click');};
Query.prototype.css=function(k,v){if(typeof k==='object')return this.each(function(){Object.assign(this.styles,k);});if(arguments.length===1)return this[0]&&this[0].styles[k];return this.each(function(){this.styles[k]=v;});};
Query.prototype.is=function(s){if(s!==':visible')return this[0]&&matches(this[0],s);let n=this[0];while(n){if(!n.visible||n.classes.includes('display-none')||n.styles.visibility==='hidden')return false;n=n.parent;}return this[0]&&$.contains(documentNode,this[0]);};
Query.prototype.hide=function(){return this.each(function(){this.visible=false;});};Query.prototype.show=function(){return this.each(function(){this.visible=true;});};Query.prototype.remove=function(){return this.each(function(){if(this.parent)this.parent.children=this.parent.children.filter(c=>c!==this);this.parent=null;});};Query.prototype.empty=function(){return this.each(function(){this.children.forEach(c=>c.parent=null);this.children=[];});};
Query.prototype.height=function(){return Number(this[0]&&this[0].styles.height)||300;};
Query.prototype.outerHeight=Query.prototype.height;
Query.prototype.add=function(v){return new Query(this.nodes.concat($(v).nodes));};
Query.prototype.velocity=function(p,o){if(p!=='finish'&&o){if(o.begin)o.begin.call(this[0]);if(o.complete)o.complete.call(this[0]);}return this;};
Query.prototype.aciScrollBar=function(value){if(typeof value==='object'){this.addClass('aciScrollBar');this[0].scrollOptions=value;}else if(value==='destroy'){destroyed++;this.removeClass('aciScrollBar');}else if(value==='container')return this.find('.scroll-container:first');return this;};
Query.prototype.scrollTop=function(v){if(!arguments.length)return this[0].top;this[0].top=v;return this;};
const pending=[],timers=[];let nextTimer=0;
function Datasource(){this.loaded=[];}Datasource.prototype.addListener=function(){};Datasource.prototype.loadFromData=function(data){this.loaded.push(data);};
function Panel(){this.mContainer=$('<div/>');this.visible=false;this.shows=0;this.hides=0;}Panel.prototype.register=function(parent){this.mContainer.appendTo(parent);this.list=this.mContainer.createList(2.41,null,true);};Panel.prototype.unregister=function(){this.list.destroyList();this.mContainer.remove();};Panel.prototype.show=function(){this.visible=true;this.shows++;};Panel.prototype.hide=function(){this.visible=false;this.hides++;};Panel.prototype.isVisible=function(){return this.visible;};
const context={console:{log(){},error(){}},window:{},document,$,jQuery:$,Path:{GFX:'native://'},Constants:{SCREEN_FADE_IN_OUT_DELAY:1},
  TacticalCombatResultScreenDatasource:Datasource,TacticalCombatResultScreenLootPanel:Panel,TacticalCombatResultScreenStatisticsPanel:Panel,
  TacticalCombatResultScreenDatasourceIdentifier:{CombatInformation:{Loaded:'loaded'}},
  SQ:{call(handle,method,data){pending.push({handle,method,data});}},
  setTimeout(fn){const item={id:++nextTimer,fn,cancelled:false};timers.push(item);return item.id;},clearTimeout(id){timers.forEach(t=>{if(t.id===id)t.cancelled=true;});}};
vm.createContext(context);
for(const file of ['controls/button.js','controls/dialog.js','controls/list.js'])vm.runInContext(fs.readFileSync(path.join(native,file),'utf8'),context);
const nativeResult=path.join(reference,'result.js');vm.runInContext(fs.readFileSync(fs.existsSync(nativeResult)?nativeResult:path.join(reference,'tactical_combat_result_screen.js'),'utf8'),context);
vm.runInContext(fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/honours.js'),'utf8'),context);
function flush(includeCancelled=false){const current=timers.splice(0);current.forEach(t=>{if(includeCancelled||!t.cancelled)t.fn();});}
function fixture(){pending.length=0;const owner=new context.TacticalCombatResultScreen();owner.mSQHandle='results-handle';owner.create($(documentNode));return owner;}
function data(id=1){return {statistics:[{native:true}],stash:[],foundLoot:[],DCDHonours:{Epoch:7,BattleID:id,Day:20,Encounter:'<img onerror="bad()">',AwardCount:2,Entries:[
  {Kind:'milestone',UID:1,Name:'<b>Hermann</b>',MilestoneID:'killer',Title:"Killer's Mark",Icon:'ui/milestones/dcd/killers_mark.png',Text:'Claimed 50 kills',Outcome:'withdrawal'},
  {Kind:'milestone',UID:2,Name:'Dietrich',MilestoneID:'leviathans_bane',Title:"Leviathan's Bane",Class:'Mythical Distinction',Icon:'ui/milestones/dcd/deeds/leviathans_bane.png',Text:'Slain',Fatal:true,Outcome:'unknown'},
  {Kind:'personal_best',UID:1,Name:'Hermann',Title:'New personal best',Icon:'ui/icons/kills.png',Text:'Claimed 5 credited kills',Outcome:'victory'}],Truncated:false}};}
function acks(){return pending.filter(p=>p.method==='onDCDHonoursPresentation');}
let owner=fixture(),payload=data(),nativeLeave=owner.mLeaveButton,nativeLoot=owner.mSwitchToLootButton,nativeStatistics=owner.mSwitchToStatisticsButton,nativeList=owner.mStatisticsPanel.list;
nativeList.findListScrollContainer().scrollTop(73);owner.show(payload);flush();
check(owner.mDataSource.loaded[0]===payload&&owner.mDCDHonoursButton&&acks()[0].data.Available===true,'actual native show and datasource receive their original payload with optional safe slot');
check(owner.mLeaveButton===nativeLeave&&owner.mSwitchToLootButton===nativeLoot&&owner.mSwitchToStatisticsButton===nativeStatistics,'native button objects and handlers are preserved');
owner.mDCDHonoursButton.click();check(owner.mDCDHonoursOpen&&owner.mDCDHonoursSheet.is(':visible'),'own native Honours button opens a read-only sheet');
check(owner.mDCDHonoursSheet.find('.dcd-honour-row').length===3&&owner.mDCDHonoursSheet.find('.dcd-honour-supplement').length===1,'meaningful medals and muted supplementary PB both display');
check(owner.mDCDHonoursSheet.text().includes('<b>Hermann</b>')&&owner.mDCDHonoursSheet.find('b').length===0&&owner.mDCDHonoursSheet.find('img').length===3,'plain names and encounter cannot inject markup');
check(owner.mDCDHonoursSheet.text().includes('Withdrawal')&&owner.mDCDHonoursSheet.text().includes('Final battle')&&!owner.mDCDHonoursSheet.text().includes('Victory'),'withdrawal and fatal context remains honest');
owner.mDCDHonoursButton.click();check(!owner.mDCDHonoursOpen&&owner.mStatisticsPanel.list===nativeList&&nativeList.findListScrollContainer().scrollTop()===73,'Back restores the untouched native statistics list and scroll');
owner.mDCDHonoursButton.click();nativeLeave.click();check(owner.mLootPanel.isVisible()&&!owner.mDCDHonoursOpen&&!owner.mDCDHonoursLayout.is(':visible'),'actual native Continue opens Loot and closes own overlay');
check(!pending.some(p=>p.method==='onLeaveButtonPressed'),'Continue to Loot does not prematurely leave');nativeLeave.click();check(pending.filter(p=>p.method==='onLeaveButtonPressed').length===1,'actual native Leave calls original backend once');
nativeStatistics.click();check(owner.mDCDHonoursLayout.is(':visible')&&nativeList.findListScrollContainer().scrollTop()===73,'returning from Loot preserves original stats scroll and optional button');
owner.mSwitchToLootButton.enableButton(false);owner.mDCDHonoursButton.click();nativeLeave.click();check(pending.filter(p=>p.method==='onLeaveButtonPressed').length===2,'disabled native Loot keeps original immediate leave behavior');
const ownList=owner.mDCDHonoursList,beforeDestroy=destroyed;owner.hide();check(destroyed===beforeDestroy+1&&owner.mDCDHonoursData===null&&!$.contains(documentNode,ownList[0]),'hide destroys only own native ACI scrollbar and releases sheet');
owner.show(data(2));owner.hide();flush(true);check(owner.mDCDHonoursButton===null,'late timer cannot mount Honours after screen hide');
owner.show(data(3));flush();owner.dcdResetHonours({Epoch:7,BattleID:2});check(owner.mDCDHonoursButton!==null,'older asynchronous reset cannot clear newer result');owner.dcdResetHonours({Epoch:7,BattleID:4});check(owner.mDCDHonoursButton===null,'newer battle reset clears stale sheet');
owner.show(data(5));flush();owner.dcdResetHonours({Epoch:8,BattleID:1});check(owner.mDCDHonoursButton===null,'campaign rollback epoch invalidates prior result regardless of battle ID');
owner.destroy();check(owner.mContainer===null&&owner.mDCDHonoursData===null,'native destroy remains complete with owned cleanup');
owner=fixture();const foreign=$('<div class="foreign-footer-control"/>').appendTo(owner.mDialogContainer.findDialogFooterContainer());foreign[0].rect={left:10,right:250,top:700,bottom:760};owner.show(data());flush();
check(owner.mDCDHonoursButton===null&&acks()[0].data.Available===false&&foreign.parent().length===1,'occupied footer suppresses own button and offers fallback without moving foreign control');
owner.destroy();owner=fixture();const footer=owner.mDialogContainer.findDialogFooterContainer();footer[0].rect={left:0,right:1000,top:700,bottom:710};owner.show(data());flush();check(owner.mDCDHonoursButton===null&&!acks()[0].data.Available,'unmeasured or out-of-bounds native slot uses fallback');
owner.destroy();owner=fixture();owner.show({statistics:[],DCDHonours:{Epoch:7,BattleID:1,AwardCount:0,Entries:[]}});flush();check(owner.mDCDHonoursButton===null&&acks().length===0,'ordinary battle produces no control or backend acknowledgement');
owner.show(data(9));owner.mSQHandle=null;flush();check(owner.mDCDHonoursButton===null,'disconnect before timer cannot create an orphaned control');owner.mSQHandle='results-handle';
payload=data(10);payload.DCDHonours.Entries[0].Icon='https://malicious/image.png';payload.DCDHonours.Truncated=true;owner.show(payload);flush();owner.mDCDHonoursButton.click();check(owner.mDCDHonoursSheet.find('img').length===2&&owner.mDCDHonoursSheet.text().includes('Further distinctions were recorded'),'image path allowlist and bounded truncation text remain defensive');
for(const image of ['teacher','trade_remembered','learned_on_road']){
  payload=data(10);payload.DCDHonours.Entries[0].Icon='ui/milestones/dcd/stories/'+image+'.png';
  owner.show(payload);flush();owner.mDCDHonoursButton.click();
  check(owner.mDCDHonoursSheet.find('img')[0].attrs.src==='native://ui/milestones/dcd/stories/'+image+'.png',
    'owned story medal art is visible in battle recognition '+image);
}
for(const image of fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd_0614')).filter(name=>name.endsWith('.png'))){
  payload=data(10);payload.DCDHonours.Entries[0].Icon='ui/milestones/dcd_0614/'+image;
  owner.show(payload);flush();owner.mDCDHonoursButton.click();
  check(owner.mDCDHonoursSheet.find('img').length===3&&owner.mDCDHonoursSheet.find('img')[0].attrs.src==='native://ui/milestones/dcd_0614/'+image,
    'every current production medal is visible in battle recognition '+image);
}
for(const image of ['ui/milestones/dcd_0614/../veteran.png','ui/milestones/dcd_0614/veteran.png?x=1','ui/milestones/dcd_0614/foreign/veteran.png']){
  payload=data(10);payload.DCDHonours.Entries[0].Icon=image;
  owner.show(payload);flush();owner.mDCDHonoursButton.click();
  check(owner.mDCDHonoursSheet.find('img').length===2,'current medal paths still reject traversal/query/nesting '+image);
}
for(const image of ['ui/milestones/dcd/stories/../killers_mark.png','ui/milestones/dcd/stories/foreign/icon.png','ui/milestones/dcd/stories/teacher.png?remote=1']){
  payload=data(10);payload.DCDHonours.Entries[0].Icon=image;
  owner.show(payload);flush();owner.mDCDHonoursButton.click();
  check(owner.mDCDHonoursSheet.find('img').length===2,'story icon expansion still refuses non-flat paths '+image);
}
const detachedHonours=owner.mDCDHonoursButton;owner.show(data(11));flush();detachedHonours.click();
check(!owner.mDCDHonoursOpen,'detached Honours button cannot open a later battle sheet');
owner.mDCDHonoursButton.trigger('keydown',{which:13});check(owner.mDCDHonoursOpen,'owned native Honours button supports intentional Enter');
owner.mDCDHonoursButton.trigger('keydown',{which:32});check(!owner.mDCDHonoursOpen,'owned native Honours Back supports intentional Space');
owner.switchToLootPanel();owner.show(data(12));flush();
check(owner.mDCDHonoursButton&&!owner.mDCDHonoursLayout.is(':visible')&&acks().slice(-1)[0].data.Available===false,
  'initial Loot panel retains dossier fallback despite a measured safe but hidden Statistics slot');
owner.mDCDHonoursButton.click();check(!owner.mDCDHonoursOpen,'hidden Loot-panel Honours control cannot activate');
owner.switchToStatisticsPanel();check(acks().slice(-1)[0].data.Available===true&&owner.mDCDHonoursLayout.is(':visible'),
  'intentional return to Statistics acknowledges its newly visible recognition control');
for(const change of [d=>{d.Day=0;},d=>{d.Entries=[null];},d=>{delete d.Entries[0].UID;},d=>{d.Entries[0].Name={bad:true};},d=>{d.Entries[0].Outcome='made up';}]){
  const malformed=data(13);change(malformed.DCDHonours);owner.show(malformed);flush();
  check(owner.mDCDHonoursButton===null&&owner.mDataSource.loaded.slice(-1)[0]===malformed,'malformed owned recognition never breaks the native results show');
}
const css=fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/honours.css'),'utf8');
check(css.includes('.dcd-honours-heading { flex: 0 0 auto;')&&css.includes('.dcd-honours-body { position: relative; flex: 1 1 0; min-height: 0; }')&&!css.includes('top: 8.0rem'),
  'long encounter heading takes natural space before the owned scroll body');
check(css.includes('overflow-wrap: break-word; word-wrap: break-word;'),
  'long result names retain a legacy Coherent word-wrap fallback');
const source=fs.readFileSync(path.join(root,'mod/ui/mods/dynamic_character_dossier/honours.js'),'utf8');vm.runInNewContext(source,{TacticalCombatResultScreen:undefined});checks++;
check(!source.includes('mLeaveButton =')&&!source.includes('mSwitchToLootButton ='),'production integration never replaces native result buttons');
console.log('PASS '+checks+' honours UI checks');
