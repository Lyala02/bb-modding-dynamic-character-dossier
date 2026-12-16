// Cascade contracts against extracted native CSS. This checks specificity and
// state invariants, not browser/Coherent layout, font rendering or screenshots.
const fs=require('fs'),path=require('path'),assert=require('assert');
const root=path.resolve(__dirname,'..'),native=process.env.DCD_UI_REFERENCE||'C:/path/to/reference/dossier/vanilla/ui';
const files=['controls/button.css','controls/input.css','screens/world/world_obituary_screen.css',
 'screens/character/modules/character_screen_right_panel/character_screen_right_panel_header_module.css'].map(p=>path.join(native,p));
files.push(...['dossier.css','button_sizes.css','archive_search.css','epithets.css','honours.css'].map(p=>path.join(root,'mod/ui/mods/dynamic_character_dossier',p)));
const rules=[];
for(const file of files)for(const block of fs.readFileSync(file,'utf8').replace(/\/\*[\s\S]*?\*\//g,'').matchAll(/([^{}]+)\{([^{}]*)\}/g)){
 const props={};for(const d of block[2].split(';')){const i=d.indexOf(':');if(i>=0)props[d.slice(0,i).trim()]=d.slice(i+1).trim();}
 for(const raw of block[1].split(',')){
  const selector=raw.trim();if(selector.startsWith('@'))continue;
  const ids=(selector.match(/#[\w-]+/g)||[]).length,classes=(selector.match(/\.[\w-]+|\[[^\]]+\]|:[\w-]+/g)||[]).length;
  const tags=(selector.replace(/\[[^\]]+\]|\.[\w-]+|#[\w-]+|:[\w-]+/g,'').match(/\b[a-z][\w-]*\b/gi)||[]).length;
  rules.push({selector,props,specificity:ids*10000+classes*100+tags,order:rules.length});
 }
}
function node(classes='',parent=null,tag='div'){return {classes:classes.split(/\s+/),parent,tag,attrs:{},states:[]};}
function compound(n,s){
 if(!n||s.includes('('))return false;
 const tag=/^([a-z][\w-]*)/i.exec(s);if(tag&&tag[1]!==n.tag)return false;
 for(const m of s.matchAll(/\.([\w-]+)/g))if(!n.classes.includes(m[1]))return false;
 for(const m of s.matchAll(/:([\w-]+)/g))if(!n.states.includes(m[1]))return false;
 for(const m of s.matchAll(/\[([\w-]+)(?:=['"]?([^'"\]]+)['"]?)?\]/g))if(!(m[1] in n.attrs)||m[2]&&n.attrs[m[1]]!==m[2])return false;
 return true;
}
function matches(n,selector){
 const parts=selector.replace(/\s*>\s*/g,' > ').trim().split(/\s+/);let i=parts.length-1;
 if(!compound(n,parts[i--]))return false;
 while(i>=0){if(parts[i]==='>'){n=n.parent;i--;if(!compound(n,parts[i--]))return false;}
  else{n=n.parent;while(n&&!compound(n,parts[i]))n=n.parent;if(!n)return false;i--;}}
 return true;
}
function style(n){const result={},winner={};for(const r of rules)if(matches(n,r.selector))for(const [key,value]of Object.entries(r.props)){
 const prior=winner[key];if(!prior||r.specificity>prior.specificity||r.specificity===prior.specificity&&r.order>prior.order){result[key]=value;winner[key]=r;}}
 return result;}
let checks=0;function check(v,m){assert(v,m);checks++;}
const states=['idle','hover','selected','active','disabled','disabled-focus','focus','blur'];
const textControls=[
 ['character-screen-container','dcd-panel','dcd-page-button'],
 ['character-screen-container','dcd-panel','dcd-filter'],
 ['character-screen-container','dcd-panel','dcd-note-button'],
 ['world-obituary-screen','dcd-panel','dcd-page-button'],
 ['world-obituary-screen','dcd-archive-tabs','dcd-archive-tab'],
 ['world-obituary-screen','dcd-former-panel','dcd-archive-tab'],
 ['world-obituary-screen','dcd-search-panel','dcd-archive-tab'],
 ['world-obituary-screen','dcd-search-panel','dcd-archive-tab dcd-wide-button']
];
for(const [screenClass,owner,buttonClasses] of textControls){
 const screen=node(screenClass);
 const content=screenClass==='character-screen-container'?screen:node('content',node('l-obituary-dialog-container',screen));
 const slot=node('',node(owner,content));
 const button=node('ui-control button-2 '+buttonClasses,slot),label=node('label',button,'span');
 const wide=buttonClasses.includes('dcd-wide-button');
 const textureSize=wide?'17.5rem 4.3rem':'9.8rem 4.3rem';
 const texture=wide?'button_01':'button_02';
 const expectations={idle:'default',hover:'hovered',selected:wide?'pressed':'hovered',active:'pressed',disabled:'inactive','disabled-focus':'inactive',focus:'hovered',blur:'default'};
 for(const state of states){button.states=[];button.attrs={};button.classes=button.classes.filter(c=>!c.startsWith('is-'));
  if(state==='hover'||state==='focus')button.states=[state];if(state==='selected')button.classes.push('is-selected');
  if(state==='active')button.classes.push('is-active');if(state.startsWith('disabled')){button.attrs.disabled='disabled';button.states=[state==='disabled'?'hover':'focus'];}
  const s=style(button),l=style(label);
  const context=owner+' '+buttonClasses+' '+state;
  const extension=state.startsWith('disabled')&&!wide?'.png.png':'.png';
  check(s['background-size']===textureSize&&s.width==='100%'&&s.height==='100%'&&s['background-position']==='center',context+' keeps the native sprite dimensions in its hit rectangle');
  check(l.top==='50%'&&l.left==='0'&&l.margin==='-.25rem 0 0'&&l.display==='block'&&l['line-height']==='1.8rem'&&l.transform==='translateY(-50%)'&&l['-webkit-transform']===l.transform,context+' keeps the label centred on the painted plate');
  check(s.outline==='none',context+' rejects custom focus rectangles');
  check(s['background-image'].includes(texture+'_'+expectations[state]+extension),context+' uses its native state texture');
 }
}
const obituaryContent=node('content',node('l-obituary-dialog-container',node('world-obituary-screen')));
const obituaryIcon=node('ui-control button-2 dcd-obituary-button dcd-archive-open-icon',node('dcd-obituary-slot',obituaryContent));
for(const state of states){
 obituaryIcon.states=state==='hover'||state==='focus'?[state]:[];
 obituaryIcon.attrs=state.startsWith('disabled')?{disabled:'disabled'}:{};
 check(style(obituaryIcon).background==='transparent'&&style(obituaryIcon).border==='0','obituary scroll icon stays without a text-button frame: '+state);
}
for(const popup of ['dcd-dismiss-popup','dcd-note-popup']){
 const screen=node('character-screen'),host=node('ui-control popup-dialog '+popup,screen),slot=node('dcd-note-input-slot',host),input=node('ui-control dcd-note-input',slot,'input');
 for(const state of ['idle','hover','focus','disabled']){input.states=state==='hover'||state==='focus'?[state]:[];input.attrs=state==='disabled'?{disabled:'disabled'}:{};
  const s=style(input);check(s['background-size']==='100% 100%'&&s.width==='100%'&&s.height==='100%',popup+' '+state+' input texture spans its field');
 }
}
const header=node('dcd-header',node('character-screen-container')),entry=node('dcd-entry-button ui-control button-7',header),label=node('label',entry,'span');
for(const state of states){entry.states=state==='hover'||state==='focus'?[state]:[];entry.classes=entry.classes.filter(c=>!c.startsWith('is-'));if(state==='selected')entry.classes.push('is-selected');
 check(style(label)['line-height']==='2rem'&&style(label).top==='50%'&&style(label).margin==='-.15rem 0 0','native header optical baseline stays stable: '+state);
 check(style(entry)['background-size']==='100% 100%','native header skin stays stable: '+state);
}
// Prove the extracted native state is capable of recreating the reported bug.
const nativeButton=node('ui-control button-2');nativeButton.states=['hover'];
check(style(nativeButton)['background-size']==='9.8rem 4.3rem','negative fixture preserves the native hover override outside owned hosts');
const foreignInput=node('',node('ui-control'), 'input');foreignInput.states=['focus'];
check(style(foreignInput)['background-size']==='30.0rem 4.0rem','native input rules outside owned dialogs remain untouched');
console.log('PASS '+checks+' native control cascade checks (geometry pending)');
