// Real installed native jQuery, tab helpers, header, datasource and right panel.
// Inventory/perk contents are tiny stand-ins; their native switching API is retained.
const fs = require('fs'), path = require('path'), assert = require('assert');
const {execFileSync} = require('child_process');
const {chromium} = require(process.env.DCD_PLAYWRIGHT_MODULE || 'playwright');
const root = path.resolve(__dirname, '..');
const vanilla = process.env.DCD_UI_REFERENCE;
if (!vanilla) throw new Error('DCD_UI_REFERENCE is required; use tools/browser-workflow.py');
const panelDir = path.join(vanilla, 'screens/character/modules/character_screen_right_panel');
const reference = path.dirname(vanilla);
const historyLimit=Number(fs.readFileSync(path.join(root,'mod/dynamic_character_dossier/core/store.nut'),'utf8').match(/HistoryLimit = (\d+)/)[1]);
const localOrigin = 'http://127.0.0.1:49827';
const mime = {'.css':'text/css','.png':'image/png','.ttf':'font/ttf','.js':'text/javascript'};
const nativeCSS = file => localOrigin + '/ui/' + file;
const catalogue=JSON.parse(process.env.DCD_UI_CATALOGUE ? fs.readFileSync(process.env.DCD_UI_CATALOGUE,'utf8') : execFileSync(process.env.DCD_SQ_EXE || 'sq',[path.join(root,'tests/ui-catalogue.nut'),root],{encoding:'utf8'}));
const displayCatalogue=JSON.parse(process.env.DCD_UI_DISPLAY_CATALOGUE ? fs.readFileSync(process.env.DCD_UI_DISPLAY_CATALOGUE,'utf8') : execFileSync(process.env.DCD_SQ_EXE || 'sq',[path.join(root,'tests/ui-catalogue.nut'),root,'display'],{encoding:'utf8'}));
async function runDossier(config = {}) {
  const runtimeRoot=config.runtimeRoot || root;
  const browser = config.browser || await chromium.launch({headless:true, ...(process.env.DCD_BROWSER_EXE ? {executablePath:process.env.DCD_BROWSER_EXE}: {})});
  const output = config.output || process.env.DCD_UI_OUTPUT || path.join(root,'artifacts/ui');
  fs.mkdirSync(output,{recursive:true});
  try {
    const page = config.context ? await config.context.newPage() : await browser.newPage({viewport:{width:1400,height:1050}});
    await page.setViewportSize({width:1400,height:1050});
    const errors=[]; page.on('pageerror',e=>errors.push(e.message));
    const assets = new Set();
    // Loopback-looking requests never reach a server or the network: each response
    // is fulfilled from the installed game's locally extracted reference files.
    await page.route(localOrigin + '/**', async route => {
      const name = decodeURIComponent(new URL(route.request().url()).pathname).replace(/^\/+/, '').replace(/^data\//, '');
      if (name === '__harness') return route.fulfill({contentType:'text/html',body:'<style>html{font-size:10px}body{margin:18px;background:#211c15}.character-screen-container{width:69.9rem;height:51.6rem;position:relative}</style><div class="character-screen" style="position:relative;width:100%;height:760px"><div class="character-screen-container"></div></div>'});
      const assetRoot=(/^gfx\/ui\/milestones\/(?:dcd|dcd_060|dcd_0614|dcd_070|dcd_tier)\//.test(name)||/^gfx\/ui\/skills\/dcd_unwritten_blow(?:_disabled)?\.png$/.test(name))?path.join(root,'mod'):reference;
      const file = path.resolve(assetRoot, name);
      if (!file.startsWith(path.resolve(assetRoot) + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) { errors.push('Missing local asset: '+name); return route.fulfill({status:404,body:'No local reference: '+name}); }
      assets.add(name);
      let body = fs.readFileSync(file);
      if (path.extname(file) === '.css') body = body.toString().replace(/coui:\/\/(?:data\/)?/g,localOrigin+'/').replace(/@import\s+url\([^)]*H:[^)]*\);/g,'');
      return route.fulfill({contentType:mime[path.extname(file)] || 'application/octet-stream',body});
    });
    await page.goto(localOrigin + '/__harness');
    await page.evaluate(cap=>window.dcdHistoryLimit=cap,historyLimit);
    await page.addStyleTag({url:nativeCSS('globals.css')});
    await page.addStyleTag({url:nativeCSS('colors.css')});
    await page.addStyleTag({url:nativeCSS('controls.css')});
    await page.addStyleTag({url:nativeCSS('fonts.css')});
    await page.addScriptTag({path:path.join(vanilla,'extern/jquery-2.1.4.min.js')});
    await page.addScriptTag({path:path.join(vanilla,'helper.js')});
    await page.addScriptTag({path:path.join(vanilla,'keys.js')});
    await page.addStyleTag({url:nativeCSS('extern/jquery-aciScrollBar/css/aciScrollBar.desk.css')});
    await page.addStyleTag({url:nativeCSS('controls/list.css')});
    await page.addScriptTag({path:path.join(vanilla,'extern/jquery-aciScrollBar/js/jquery.mousewheel.js')});
    await page.addScriptTag({path:path.join(vanilla,'extern/jquery-aciScrollBar/js/jquery.aciScrollBar.js')});
    await page.addScriptTag({path:path.join(vanilla,'controls/list.js')});
    await page.addScriptTag({path:path.join(vanilla,'controls/button.js')});
    await page.addScriptTag({path:path.join(vanilla,'extern/iCheck/icheck.min.js')});
    await page.addStyleTag({url:nativeCSS('extern/iCheck/skins/flat/orange.css')});
    for(const name of ['input','popup_dialog']) {
      await page.addScriptTag({path:path.join(vanilla,'controls',name+'.js')});
      await page.addStyleTag({url:nativeCSS('controls/'+name+'.css')});
    }
    await page.addScriptTag({path:path.join(vanilla,'extern/xbbcode/xbbcode.js')});
    await page.addScriptTag({path:path.join(vanilla,'extern/velocity.min.js')});
    await page.addScriptTag({path:path.join(vanilla,'screens/tooltip/modules/tooltip_module.js')});
    await page.addStyleTag({url:nativeCSS('screens/tooltip/modules/tooltip_module.css')});
    await page.addScriptTag({path:path.join(vanilla,'screens/character/character_screen_identifiers.js')});
    await page.evaluate(() => {
      window.ErrorCode={Key:'error'}; window.Path={GFX:'http://127.0.0.1:49827/gfx/'}; window.Asset={BUTTON_QUIT:'ui/skin/icon_cross.png'};
      window.TooltipIdentifier={CharacterScreen:{RightPanelHeaderModule:{InventoryButton:'a',PerksButton:'b',CloseButton:'c'}}};
      window.TooltipIdentifier.CharacterScreen.DismissPopupDialog={Compensation:'native-compensation'};
      window.Asset.ICON_MONEY_SMALL='ui/tooltips/money.png';
      window.MSU={Hooks:{}};window.Constants={SCREEN_FADE_IN_OUT_DELAY:1};window.tooltipCalls=[];
      // Native game renders tooltips on a separate upper screen layer.
      var tooltipLayer=$('<div/>').css({position:'absolute',inset:0,zIndex:20000,pointerEvents:'none'}).appendTo('body');
      window.nativeTooltip=new TooltipModule();nativeTooltip.register(tooltipLayer);nativeTooltip.onConnection('native-tooltip');nativeTooltip.setDelay(20);
      window.Screens={Tooltip:{isConnected:function(){return true;},getModule:function(){return nativeTooltip;}}};
      window.SQ={call:function(handle,method,data,callback){
        tooltipCalls.push({handle:handle,method:method,data:data});
        if(typeof callback!=='function')return;
        if(method==='onDCDMemorialRequest'){callback(window.memorialFixtures[data.uid] || null);return;}
        var preview=window.dcdPreview, brother=preview && preview.ds.getSelectedBrother(), dossier=brother && brother.dossier;
        if(data.memorialUID)dossier=window.memorialFixtures[data.memorialUID];
        var valid=data.memorialUID ? dossier && data.memorialEpoch===dossier.MemorialEpoch : dossier && data.entityId===brother.id && data.dossierUID===dossier.UID;
        if(data.elementId==='Counter') {
          var counterNames={battles:'Battles',victories:'Victories',retreats:'Retreats and defeats',kills:'Kills',injuries:'Injuries',days:'Days with the company',daily_wage:'Current daily wage',daily_provisions:'Current daily provisions'};
          var name=valid && counterNames[data.counterId],value,unit='';
          if(name) {
            if(data.counterId==='days')value=dossier.DaysWithCompany;
            else if(data.counterId==='daily_wage' || data.counterId==='daily_provisions') {
              if(!dossier.Memorial && dossier.CurrentUpkeep) {
                value=dossier.CurrentUpkeep[data.counterId==='daily_wage'?'DailyWage':'DailyProvisions'];
                unit=data.counterId==='daily_wage'?' crowns per day':' provisions per day';
              }
            }else value=dossier.Counters[data.counterId];
          }
          callback(value===undefined?[]:[{id:1,type:'title',text:name},{id:2,type:'text',text:Helper.numberWithCommas(value)+unit}]);return;
        }
        var milestone=valid && dossier.MilestoneList.filter(function(m){return m.ID===data.milestoneId;})[0];
        var rows=milestone?[{id:1,type:'title',text:milestone.Name},{id:2,type:'description',text:milestone.FlavorText},{id:3,type:'text',text:milestone.Description}]:[];
        if(milestone)rows.push({id:4,type:'text',text:milestone.Day!==null?'Earned on Day '+milestone.Day+'.':'Earned before detailed dossier records began.'});
        if(milestone && milestone.Class)rows.push({id:6,type:'text',text:milestone.Class});
        if(milestone && milestone.ProgressionFamily) {
          var prior=dossier.MilestoneList.filter(function(m){return m.ProgressionFamily===milestone.ProgressionFamily && m.Rank<milestone.Rank;}).map(function(m){return m.Name;});
          if(prior.length)rows.push({id:7,type:'text',text:'Earlier distinctions: '+prior.join(', ')+'.'});
        }
        if(milestone && ['champions_bane','orcslayer','beast_hunter'].indexOf(milestone.ID)!==-1 && milestone.Data && typeof milestone.Data.enemy==='string' && milestone.Data.enemy.length) {
          // The Squirrel boundary harness tests the real callback. This bridge
          // stand-in supplies its plain-text response to the real native UI.
          var enemy=milestone.Data.enemy.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/\[/g,'&#91;').replace(/\]/g,'&#93;');
          rows.push({id:5,type:'text',text:'Defeated '+enemy+'.'});
        }
        callback(rows);
      }};
      function Content(){this.container=null;}
      Content.prototype.register=function(parent){this.container=$('<div class="native-content"/>').appendTo(parent);};
      Content.prototype.unregister=function(){this.container.remove();};
      Content.prototype.show=function(){this.container.show();}; Content.prototype.hide=function(){this.container.hide();};
      window.CharacterScreenInventoryListModule=Content; window.CharacterScreenPerksModule=Content;
    });
    await page.addScriptTag({path:path.join(reference,'..','msu/ui/mods/msu/ui_hooks/tooltip_module.js')});
    for(const file of ['character_screen_datasource.js']) await page.addScriptTag({path:path.join(vanilla,'screens/character',file)});
    await page.addScriptTag({path:path.join(vanilla,'screens/character/character_screen.js')});
    await page.addScriptTag({path:path.join(vanilla,'screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.js')});
    for(const file of ['character_screen_right_panel_header_module.js','character_screen_right_panel_module.js']) await page.addScriptTag({path:path.join(panelDir,file)});
    for (const file of require('./ui-source.cjs').files)
      await page.addScriptTag({path:path.join(runtimeRoot,'mod/ui/mods/dynamic_character_dossier',file)});
    // Opt-in native helper uses the same sparse native roster as the game.
    await page.addScriptTag({path:path.join(root,'mod/ui/mods/dynamic_character_dossier/native_batch.js')});
    await page.addStyleTag({url:nativeCSS('controls/button.css')});
    for(const file of ['character_screen_right_panel_header_module.css','character_screen_right_panel_module.css']) await page.addStyleTag({url:nativeCSS('screens/character/modules/character_screen_right_panel/'+file)});
    await page.addStyleTag({url:nativeCSS('screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.css')});
    await page.addStyleTag({content:fs.readFileSync(path.join(runtimeRoot,'mod/ui/mods/dynamic_character_dossier/dossier.css'),'utf8').replace(/coui:\/\//g,localOrigin+'/')});
    await page.addStyleTag({content:fs.readFileSync(path.join(runtimeRoot,'mod/ui/mods/dynamic_character_dossier/epithets.css'),'utf8').replace(/coui:\/\//g,localOrigin+'/')});
    await page.addStyleTag({content:fs.readFileSync(path.join(runtimeRoot,'mod/ui/mods/dynamic_character_dossier/button_sizes.css'),'utf8').replace(/coui:\/\//g,localOrigin+'/')});
    await page.evaluate(async () => {await document.fonts.load('16px "FreeUniversal-Regular"');await document.fonts.load('22px "Cinzel-Bold"');});
    if (config.redesign) return await require('./browser/redesign.cjs').runRedesign({page,output,errors,assets,catalogue,displayCatalogue,vanilla,baseline:config.baseline});
    const medalFiles=fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd')).filter(name=>name.endsWith('.png')).map(name=>name.slice(0,-4)).sort();
    assert.strictEqual(medalFiles.length,15,'complete mapped medal art set');
    const tierFiles=fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd_0614')).filter(name=>name.endsWith('.png')).map(name=>name.slice(0,-4)).sort();
    assert.strictEqual(tierFiles.length,36,'all distinctions have derived tier artwork');
    assert.deepStrictEqual(catalogue.filter(m=>m.ID!=='beyond_the_last_tale').map(m=>path.basename(m.Icon,'.png')).sort(),tierFiles,'existing catalogue maps all 36 unchanged framed medals');
    const secret=catalogue.filter(m=>m.ID==='beyond_the_last_tale');
    assert.strictEqual(secret.length,1,'earned Apocryphal fixture supplied once');
    assert.strictEqual(secret[0].Tier,'Apocryphal');
    assert(fs.existsSync(path.join(root,'mod/gfx',secret[0].Icon)),'new earned medal has its own production export');
    for(const medal of catalogue) assert.strictEqual(medal.Class,medal.Tier+' Distinction','classification matches the approved frame tier '+medal.ID);
    const deedFiles=fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd/deeds')).filter(name=>name.endsWith('.png')).map(name=>name.slice(0,-4)).sort();
    assert.strictEqual(deedFiles.length,11,'all original deed centre sources are retained');
    const storyFiles=fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd/stories')).filter(name=>name.endsWith('.png')).map(name=>name.slice(0,-4)).sort();
    assert.strictEqual(storyFiles.length,3,'complete pending-review story medal art set');
    assert.strictEqual(catalogue.filter(m=>['teacher','trade_remembered','learned_on_road'].includes(m.ID)).length,3,'three story distinctions retain their definitions');
    const teachingFiles=fs.readdirSync(path.join(root,'mod/gfx/ui/milestones/dcd_060')).filter(name=>name.endsWith('.png')).map(name=>name.slice(0,-4)).sort();
    assert.deepStrictEqual(teachingFiles,['camp_mentor'],'new teaching art has one complete native medal');
    assert.deepStrictEqual(teachingFiles,['camp_mentor'],'original Camp Mentor centre remains available');
    const result = await page.evaluate(async ({catalogue,displayCatalogue}) => {
      var checks=0;function check(value,label){if(!value)throw Error(label);checks++;}
      function rect(element){return element.getBoundingClientRect();}
      function separate(a,b){return a.bottom<=b.top+.5 || b.bottom<=a.top+.5 || a.right<=b.left+.5 || b.right<=a.left+.5;}
      function sleep(ms){return new Promise(function(resolve){setTimeout(resolve,ms);});}
      var history=[];for(var i=0;i<dcdHistoryLimit;i++)history.push({Type:'narrative_event',Day:i+1,Category:'events',Data:{text:i===0?'<img onerror="window.bad=true">':'History entry '+i}});
      history[history.length-1]={Type:'battle_episode',Day:dcdHistoryLimit,Category:'battles',Categories:['battles','injuries'],Text:'Claimed eight kills and lost an eye.',Data:{}};
      history[1]={Type:'captain_note',Day:11,DCDOwnedNote:true,Data:{noteID:1,text:'Held the line <b>bravely</b>.',title:"Captain's note"}};
      var milestones=catalogue.map(function(def,index){var copy=JSON.parse(JSON.stringify(def));copy.Day=index%2?20+index:null;copy.Data={};return copy;});
      var display=displayCatalogue.map(function(def){return milestones.filter(function(m){return m.ID===def.ID;})[0];});
      var details={Epoch:7,NotesRevision:2,NoteLimit:12,NoteTextLimit:240,Notes:[{ID:1,Day:11,EditedDay:null,Text:'Held the line <b>bravely</b>.'}],
        TurningPoints:[{ID:'history:'+ (history.length-1),HistoryIndex:history.length-1,Day:dcdHistoryLimit,Kind:'battle_episode',Title:'A wound carried home',Text:new Array(6).join('Was struck down and lived to return to the company. ')},
          {ID:'history:3',HistoryIndex:3,Day:null,Kind:'narrative_event',Title:new Array(81).join('H'),Text:'<b>A plain-text career memory.</b>'}],
        BestBattle:{Kills:8,Day:256,Outcome:'victory',Fatal:false,Source:'observed'},
        Stats:[{ID:'survivals',Name:'Returned after being struck down',Value:2,Coverage:'Recorded during tracking.'},{ID:'champions',Name:'Champions defeated',Value:4,Coverage:'Recorded during tracking.'}],Families:[],
        ExtensionRows:[{ID:'ne:shield_drill',Kind:'training',Title:'Shield Drill',Text:'<b>Knock Back</b> costs 3 less Fatigue before native modifiers.',Day:27,Enabled:true,Available:true},
          {ID:'ne:bow_routine',Kind:'training',Title:new Array(6).join('Bow Routine '),Text:new Array(7).join('Aimed Shot costs 2 less Fatigue. '),Day:28,Enabled:false,Available:false}]};
      var effects={EffectsEnabled:true,CanSelect:true,Locked:false,Revision:1,ActiveID:'killer',ActiveName:"Killer's Mark",
        General:[{Label:'Resolve',Value:2,Text:'+2 Resolve'},{Label:'Fatigue',Value:1,Text:'+1 Maximum Fatigue'}],
        Conditional:[{Label:'Orcs',Text:'+5% armour damage against orcs'}],PerkAwarded:true,PerkMilestoneID:'leviathans_bane',PerkDay:211,
        Medals:milestones.map(function(m){return {ID:m.ID,Name:m.Name,PassiveText:m.PassiveText,ActiveText:m.ActiveText,
          FamilyPassiveID:m.FamilyPassiveID,FamilyPassiveName:m.FamilyPassiveName,FamilyPassiveText:m.FamilyPassiveText,EffectivePassive:true,Selectable:true};})};
      function brother(id){return {id:id,character:{perkPoints:1,name:id===1?'Hermann':'Albrecht',title:'the Ashen'},stats:{meleeSkill:60,rangeSkill:40},dossier:{UID:id,Name:id===1?'Hermann':'Albrecht',Title:'the Ashen',Background:'Background: Adventurous Noble of the Northern Marches',
        Summary:'Hermann has served for 268 days and fought in 112 battles. His strongest opponent was an Orc Warlord. He bears lasting injuries and the marks of several legendary battles.',
        DaysWithCompany:268,Counters:{battles:10475,victories:10025,retreats:4567,kills:12345,injuries:1734},
        CurrentUpkeep:{DailyWage:id===1?36.16749954223633:0,DailyProvisions:id===1?2:1},CurrentPermanentInjuries:['Missing Eye','Missing Finger','Old Wound','Missing Ear','Broken Leg'],
        MilestoneList:JSON.parse(JSON.stringify(milestones)),DisplayMilestones:JSON.parse(JSON.stringify(display)),History:JSON.parse(JSON.stringify(history)),
        PersonalDetails:JSON.parse(JSON.stringify(details)),Distinctions:JSON.parse(JSON.stringify(effects))}};}
      var ds=new CharacterScreenDatasource(false),owner=new CharacterScreenRightPanelModule(null,ds);
      ds.mBrothersList=[brother(1),brother(2)];ds.mSelectedBrotherIndex=0;ds.mSQHandle='character-handle';
      owner.register($('.character-screen-container'));await sleep(400);owner.mDCDButton.trigger('click');
      window.dcdPreview={ds:ds,owner:owner,living:ds.getSelectedBrother().dossier};
      var batchHost=Object.create(CharacterScreen.prototype);
      batchHost.mRightPanelModule=owner;batchHost.mDataSource=ds;batchHost.mSQHandle='batch-host';
      var originalList=ds.mBrothersList;
      ds.mBrothersList=[null,originalList[0],null,originalList[1],null];ds.mSelectedBrotherIndex=3;
      batchHost.dcdNativeBatchStep({Session:'browser-contract',Token:'fixture',UID:1,Entity:1,Epoch:7,Nonce:1,Command:'overview'});
      await sleep(250);
      var batchReply=tooltipCalls.filter(function(c){return c.method==='onDCDNativeBatchReport';}).pop();
      check(batchReply && batchReply.data.Success===true,'actual native UI batch ignores vacant roster slots and reaches Overview');
      check(ds.mSelectedBrotherIndex===1 && ds.getSelectedBrother().dossier.UID===1,'native batch selects the exact fixture at its sparse roster position');
      batchHost.dcdNativeBatchStep({Session:'browser-contract',Token:'fixture',UID:2,Entity:1,Epoch:7,Nonce:2,Command:'overview'});
      batchReply=tooltipCalls.filter(function(c){return c.method==='onDCDNativeBatchReport';}).pop();
      check(batchReply && batchReply.data.Success===false && ds.mSelectedBrotherIndex===1,'vacant slots never relax the exact fixture UID/entity guard');
      ds.mBrothersList.push(originalList[0]);
      batchHost.dcdNativeBatchStep({Session:'browser-contract',Token:'fixture',UID:1,Entity:1,Epoch:7,Nonce:3,Command:'overview'});
      batchReply=tooltipCalls.filter(function(c){return c.method==='onDCDNativeBatchReport';}).pop();
      check(batchReply && batchReply.data.Success===false && batchReply.data.Detail.indexOf('Ambiguous fixture')>=0,'duplicate native fixture identity fails without an extra action');
      ds.mBrothersList=originalList;ds.mSelectedBrotherIndex=0;
      function page(name){owner.mDCDPanel.find('[data-page="'+name+'"]').trigger('click');}
      function filter(name){owner.mDCDPanel.find('[data-filter="'+name+'"]').trigger('click');}
      function viewport(){return owner.mDCDList.aciScrollBar('container')[0];}
      function pageGeometry(kind,scale){
        var panel=rect(owner.mDCDPanel[0]),nav=rect(owner.mDCDPanel.find('.dcd-page-nav')[0]),shell=rect(owner.mDCDPanel.find('.dcd-chronicle-shell')[0]);
        var layout=rect(owner.mDCDPanel.find('.dcd-chronicle')[0]),bar=rect(owner.mDCDList.aciScrollBar('vertical')[0]);
        check(nav.bottom<=shell.top+.5 && shell.bottom<=panel.bottom && shell.height>=28*scale,'full '+kind+' page stays below independent navigation and has substantial usable height at '+scale);
        check(layout.bottom<=shell.bottom+.5 && bar.top>=layout.top-.5 && bar.bottom<=layout.bottom+.5,'native scrollbar belongs to '+kind+' page at '+scale);
        check(viewport().clientHeight>20*scale,'native '+kind+' list retains a large viewport at '+scale);
      }
      for(var scale of [8,10,12,14,17]){
        document.documentElement.style.fontSize=scale+'px';$('.character-screen-container').css({width:'69.9rem',height:'51.6rem'});
        $(window).trigger('resize');await sleep(350);page('overview');owner.mDCDList.trigger('update',true);await sleep(25);
        await Promise.all(owner.mDCDPanel.find('img').toArray().map(function(image){return image.decode();}));
        pageGeometry('Overview',scale);
        check(owner.mDCDPanel.find('.dcd-summary').closest('.list-content').length===1 || $.contains(owner.mDCDList.findListScrollContainer()[0],owner.mDCDPanel.find('.dcd-summary')[0]),'Overview summary scrolls with its content at '+scale);
        check(owner.mDCDPanel.find('.dcd-upkeep .dcd-counter').length===2 && owner.mDCDPanel.find('.dcd-counters .dcd-counter').length===6,'six career and two living upkeep counters at '+scale);
        check(owner.mDCDPanel.find('[data-counter="daily_wage"]').text()==='36.17/day' && owner.mDCDPanel.find('[data-counter="daily_wage"]').attr('aria-label').includes('36.16749954223633'),'F32 daily wage remains readable with precise accessible value at '+scale);
        var intro=rect(owner.mDCDPanel.find('.dcd-introduction')[0]),career=rect(owner.mDCDPanel.find('.dcd-career')[0]);
        check(separate(intro,career) && career.left>=intro.right-.5,'background and career do not overlap at '+scale);
        var totals=rect(owner.mDCDPanel.find('.dcd-counters')[0]),upkeep=rect(owner.mDCDPanel.find('.dcd-upkeep')[0]);
        check(totals.right<=upkeep.left+.5 && upkeep.right<=career.right+.5,'career and daily-upkeep blocks do not overlap at '+scale);
        check(owner.mDCDPanel.find('.dcd-detail').text().includes('Broken Leg'),'Overview shows every lasting injury at '+scale);
        var recordCells=owner.mDCDPanel.find('.dcd-personal-stat').toArray().map(rect);
        check(recordCells.length===2 && Math.abs(recordCells[0].top-recordCells[1].top)<.5 && recordCells[0].right<=recordCells[1].left+.5,'paired personal records include padding inside their half-width columns at '+scale);
        var training=owner.mDCDPanel.find('.dcd-extension-row');
        check(training.length===2 && training.first().text().includes('Training · Shield Drill') && training.first().find('b').length===0,'typed Training rows render literal provider text at '+scale);
        check(training.last().text().includes('Day 28 · benefit inactive'),'missing or disabled provider preserves the Training date at '+scale);
        check(training.toArray().every(function(row){return row.scrollWidth<=row.clientWidth;}) && rect(training[0]).bottom<=rect(training[1]).top+.5,'long Training text wraps without overlap at '+scale);
        check(owner.mDCDPanel.find('.dcd-medal').length===0 && owner.mDCDPanel.find('.dcd-page-button').length===3,'Overview has no duplicate medal strip and all three pages are directly accessible at '+scale);
        page('milestones');owner.mDCDList.trigger('update',true);await sleep(25);
        await Promise.all(owner.mDCDPanel.find('img').toArray().map(function(image){return image.decode();}));
        check(owner.mDCDPanel.find('.dcd-medal').length===milestones.length,'Milestones retains every earned rank at '+scale);
        owner.mDCDPanel.find('.dcd-medal').each(function(){
          var slot=rect(this),image=rect($(this).find('.dcd-medal-image')[0]),halo=rect($(this).find('.dcd-medal-hover')[0]);
          function centered(a,b){return Math.abs((a.left+a.right-b.left-b.right)/2)<.2 && Math.abs((a.top+a.bottom-b.top-b.bottom)/2)<.2;}
          check(Math.abs(slot.width-4.2*scale)<.2 && Math.abs(image.width-4.5*scale)<.2 && Math.abs(halo.width-4.1*scale)<.2 && centered(image,slot) && centered(halo,slot),'approved medal and native halo keep intrinsic layout '+$(this).attr('data-milestone')+' at '+scale);
          check($(this).find('.dcd-medal-image')[0].naturalWidth===56 && $(this).find('.dcd-medal-image')[0].naturalHeight===56,'approved 56px artwork resolves '+$(this).attr('data-milestone'));
        });
        page('overview');owner.mDCDList.trigger('update',true);
        check(viewport().scrollHeight>viewport().clientHeight,'dense Overview scrolls rather than shrinking Chronicle at '+scale);
        var career=owner.mDCDPanel.find('.dcd-turning-points')[0];
        check(!!career && career.scrollWidth<=career.clientWidth && owner.mDCDPanel.find('.dcd-turning-point').length===2,'long turning-point captions and unknown dates fit the Overview at '+scale);
        owner.mDCDPanel.find('.dcd-turning-point').first().trigger('click');owner.mDCDList.trigger('update',true);
        var target=owner.mDCDPanel.find('.dcd-entry.is-career-target')[0],targetBox=target&&rect(target),targetViewport=rect(viewport());
        check(owner.mDCDPage==='chronicle' && target && $(target).attr('data-history-index')===String(history.length-1) && targetBox.top>=targetViewport.top-.5 && targetBox.top<targetViewport.bottom,'turning point opens its retained Chronicle evidence inside the native viewport at '+scale);
        page('overview');owner.mDCDList.trigger('update',true);
        owner.mDCDList.trigger('scroll',{top:99999});check(viewport().scrollTop+viewport().clientHeight>=viewport().scrollHeight-1,'last Overview record is reachable at '+scale);
        owner.mDCDList.trigger('scroll',{top:73});page('chronicle');owner.mDCDList.trigger('update',true);pageGeometry('Chronicle',scale);
        check(owner.mDCDPanel.find('.dcd-summary').length===0 && owner.mDCDPanel.find('.dcd-medal').length===0 && owner.mDCDPanel.find('.dcd-filter').length===6,'Chronicle has no repeated summary or medal overhead at '+scale);
        check(owner.mDCDPanel.find('.dcd-entry').length===dcdHistoryLimit-1 && owner.mDCDPanel.find('.dcd-captain-note').length===1 && owner.mDCDPanel.find('.dcd-entry img,.dcd-note-text b').length===0 && !window.bad,'bounded retained history contains each owned note exactly once as plain text at '+scale);
        owner.mDCDList.trigger('scroll',{top:200});ds.updateBrother(ds.getSelectedBrother());check(viewport().scrollTop===200,'selected actor refresh preserves Chronicle position at '+scale);
        for(var delta of [-1,-120,-1200,1,120,1200]){
          owner.mDCDList.trigger('scroll',{top:200});owner.mDCDList.trigger('mousewheel',[delta]);var offset=viewport().scrollTop-200;
          check(Math.abs(offset)>0 && Math.abs(offset)<=scale*2.8+.5 && (delta<0?offset>0:offset<0),'native wheel magnitude '+delta+' remains controlled at '+scale);
        }
        owner.mDCDList.trigger('scroll',{top:200});owner.mDCDList.trigger('mousewheel',[{delta:-10,timed:0}]);check(viewport().scrollTop===340,'native deliberate page movement preserved at '+scale);
        owner.mDCDList.trigger('scroll',{top:112});filter('injuries');check(owner.mDCDPanel.find('.dcd-entry').length===1,'multi-category battle memory appears in Injuries at '+scale);
        filter('battles');check(owner.mDCDPanel.find('.dcd-entry').length===1,'same memory appears once in Battles at '+scale);
        filter('all');check(viewport().scrollTop===112,'All filter has its own scroll position at '+scale);
        $('.character-screen-container').hide();ds.updateBrother(ds.getSelectedBrother());$('.character-screen-container').show();owner.mDCDList.trigger('update',true);
        check(viewport().scrollTop===112,'hidden native refresh restores Chronicle scroll when shown at '+scale);
        page('overview');check(viewport().scrollTop===73,'Overview retains independent page position at '+scale);
        page('milestones');
        var individual=owner.mDCDPanel.find('.dcd-individual-milestones'),individualCards=individual.children('.dcd-distinction-choice').toArray().map(rect);
        check(individualCards.length>5 && individualCards.every(function(c,index){return Math.abs(c.width-8.4*scale)<.5 && (!index || Math.abs(c.top-individualCards[index-1].top)>.5 || Math.abs(c.left-individualCards[index-1].right-.35*scale)<.5);}),
          'individual milestones use the same compact card widths and small gaps as grouped ranks at '+scale);
        check(individualCards.filter(function(c){return Math.abs(c.top-individualCards[0].top)<.5;}).length>5,
          'individual milestones fill the available row instead of stopping at five at '+scale);
        owner.mDCDPanel.find('.dcd-distinction-family .dcd-distinction-family-ranks').each(function(){
          var group=rect(this),cards=$(this).children('.dcd-distinction-choice').toArray().map(rect);
          check(cards.length>0 && cards.length<=5 && cards.every(function(c){return Math.abs(c.top-cards[0].top)<.5 && c.left>=group.left-.5 && c.right<=group.right+.5;}),'each progression stays in one compact row at '+scale);
          check(cards.every(function(c,index){return c.width<=9.2*scale+.5 && (!index || Math.abs(c.left-cards[index-1].right-.35*scale)<.5);}),'grouped ranks use compact widths and a small consistent gap at '+scale);
          $(this).find('.dcd-distinction-choice-words').each(function(){check(this.scrollWidth<=this.clientWidth,'progression labels wrap inside compact cards at '+scale);});
          $(this).find('.ui-control').each(function(){var button=rect(this),card=rect($(this).closest('.dcd-distinction-choice')[0]);check(button.left>=card.left-.5 && button.right<=card.right+.5 && Math.abs(button.height-3.6*scale)<.5,'native Inspect/Activate buttons keep their plate height inside the progression card at '+scale);});
        });
        var live=ds.getSelectedBrother().dossier,keptMilestones=live.MilestoneList;
        var sample=JSON.parse(JSON.stringify(keptMilestones.filter(function(m){return m.ProgressionFamily==='kills';}).pop()));
        sample.ID='layout_fixture_fifth';sample.Rank=5;sample.Name='Fifth stage layout fixture';
        live.MilestoneList=keptMilestones.concat([sample]);ds.updateBrother(ds.getSelectedBrother());
        var five=owner.mDCDPanel.find('[data-medal-family="kills"] .dcd-distinction-choice').toArray().map(rect);
        check(five.length===5 && five.every(function(c){return Math.abs(c.top-five[0].top)<.5;}),'five progression stages fit on one row without changing native button plates at '+scale+'; rectangles='+JSON.stringify(five.map(function(c){return [c.left,c.top,c.width];})));
        live.MilestoneList=keptMilestones;ds.updateBrother(ds.getSelectedBrother());
        var keptList=owner.mDCDList[0],keptTop=viewport().scrollTop;
        owner.mDCDPanel.find('.dcd-medal').first().trigger('click');
        check(owner.mDCDList[0]===keptList && viewport().scrollTop===keptTop && owner.mDCDPanel.find('.dcd-filter').length===0,'medal selection keeps the list, scroll and direct-page navigation at '+scale);
        var actionBar=rect(owner.mDCDPanel.find('.dcd-milestone-actions')[0]),listBox=rect(owner.mDCDPanel.find('.dcd-chronicle')[0]);
        check(listBox.bottom<=actionBar.top+.5 && actionBar.bottom<=rect(owner.mDCDPanel[0]).bottom,'shared action strip stays outside the scrolled sequence viewport at '+scale);
        page('overview');check(viewport().scrollTop===73,'Overview retains independent position after milestone selection at '+scale);
        page('chronicle');filter('notes');check(owner.mDCDPanel.find('.dcd-note-add-slot').length===1,'Captain notes stay on Chronicle at '+scale);
        owner.mDCDPanel.find('.dcd-note-add-slot .dcd-note-button').trigger('click');
        var modal=owner.mDCDNoteDialog;check(!!modal && ds.mIsPopupOpen,'native Captain note popup locks selection at '+scale);
        var popup=rect(modal.element.findPopupDialog()[0]),field=rect(modal.input[0]);check(field.left>=popup.left && field.right<=popup.right && field.top>=popup.top && field.bottom<=popup.bottom,'native note input fits popup at '+scale);
        modal.element.findPopupDialogCancelButton().trigger('click');check(!owner.mDCDNoteDialog && !ds.mIsPopupOpen,'native note Cancel releases modal lock at '+scale);
        // Exercise the actual native dismissal content and iCheck CSS; only the
        // module host is a stand-in. Long caption must not move appended fields.
        var character=ds.getSelectedBrother()[CharacterScreenIdentifier.Entity.Character.Key];
        character[CharacterScreenIdentifier.Entity.Character.Name]='<b>'+new Array(181).join('H')+'</b>';character.dailyMoneyCost=10;
        character.daysWithCompany=268;ds.notifyBackendPopupDialogIsVisible(true);
        var dismissHost={mDataSource:ds,mContainer:$('<div/>').appendTo($('.character-screen')),mPayDismissalWage:false};
        var dismissPopup=dismissHost.mCurrentPopupDialog=$('.character-screen').createPopupDialog('Dismiss',null,null,'dismiss-popup');
        dismissPopup.addPopupDialogOkButton(function(){});
        dismissPopup.addPopupDialogCancelButton(function(dialog){dismissHost.mCurrentPopupDialog=null;dialog.destroyPopupDialog();ds.notifyBackendPopupDialogIsVisible(false);});
        dismissPopup.addPopupDialogContent(CharacterScreenLeftPanelHeaderModule.prototype.createDismissDialogContent.call(dismissHost,dismissPopup));await sleep(25);
        var dismissPaper=rect(dismissPopup.findPopupDialog()[0]),dismissInput=rect(dismissPopup.find('.dcd-note-input')[0]);
        var retirement=rect(dismissPopup.find('.retirement-package')[0]),reasonCaption=rect(dismissPopup.find('.dcd-dismiss-reason > .text-font-medium')[0]);
        var dismissMessage=rect(dismissPopup.find('.dcd-dismiss-message')[0]),dismissFooter=rect(dismissPopup.findPopupDialogFooterContainer()[0]);
        check(dismissPopup.find('.title-label').text().includes('<b>') && dismissPopup.find('.title-label b').length===0,'modded dismissal name stays plain even after native HTML construction at '+scale);
        check(retirement.bottom<=reasonCaption.top+.5 && dismissInput.top>=reasonCaption.bottom-.5,'compensation, reason caption and input stay in separate native dismissal rows at '+scale);
        check(dismissInput.left>=dismissPaper.left && dismissInput.right<=dismissPaper.right && dismissMessage.bottom<=dismissFooter.top+.5,'appended dismissal input/message remain inside paper and above footer at '+scale);
        dismissPopup.findPopupDialogCancelButton().trigger('click');dismissHost.mContainer.remove();
        check(!ds.mIsPopupOpen && $('.popup-dialog').length===0,'native dismissal Cancel clears the added form at '+scale);
        var entry=rect(owner.mDCDLayout[0]),nativeButtons=owner.mHeaderModule.mContainer.find('.buttons-container .l-button').toArray().map(rect);
        var stash=rect(owner.mHeaderModule.mSwitchToInventoryButton.parent()[0]),perks=rect(owner.mHeaderModule.mSwitchToPerksButton.parent()[0]),header=rect(owner.mHeaderModule.mContainer[0]);
        check(owner.mDCDLayout.is(':visible') && nativeButtons.every(function(button){return separate(entry,button) || button.left===perks.left && entry.left>=perks.right-.4*scale-.5; }),'own header shares only the native Perks transparent skin gutter at '+scale);
        check(Math.abs(entry.left-perks.left-(perks.left-stash.left))<.5,'Dossier repeats the native Stash/Perks spacing at '+scale);
        check(owner.mHeaderModule.mContainer.hasClass('dcd-native-tab-row') && Math.abs(stash.left-header.left-7.5*scale)<.5 && Math.abs(perks.left-header.left-24.5*scale)<.5,'guarded vanilla two-tab row uses the accepted 0.5.1-style positions at '+scale);
      }
      document.documentElement.style.fontSize='10px';$(window).trigger('resize');await sleep(350);page('overview');
      var selected=CharacterScreenDatasourceIdentifier.Brother.Selected,updated=CharacterScreenDatasourceIdentifier.Brother.Updated;
      var listeners=ds.mEventListener[selected].length;ds.setSelectedBrotherIndex(1);check(owner.mDCDPage==='overview' && owner.mDCDPanel.find('[data-counter="daily_wage"]').text()==='0/day','new brother retains page and supports zero daily wage');
      page('chronicle');ds.setSelectedBrotherIndex(0);check(owner.mDCDPage==='chronicle','page choice is retained for direct comparison across brothers');
      owner.mHeaderModule.mSwitchToPerksButton.trigger('click');check(!owner.mDCDPanel.is(':visible') && owner.mPerksModule.container.is(':visible'),'native Perks switching is preserved');
      owner.mDCDButton.trigger('click');owner.mHeaderModule.mSwitchToInventoryButton.trigger('click');check(!owner.mDCDPanel.is(':visible') && owner.mInventoryModule.container.is(':visible'),'native Stash switching is preserved');
      // Synthetic extra registered panel exercises coordination without claiming
      // Legends release compatibility; a native integration test is still needed.
      owner.mProfessionsModule={container:$('<div class="test-professions"/>').appendTo(owner.mContainer),hide:function(){this.container.hide();}};
      owner.mDCDButton.trigger('click');check(!owner.mProfessionsModule.container.is(':visible'),'known additional Professions panel is hidden on opening Dossier');
      var extra=$('<div class="l-button test-extra"/>').css({left:'34rem'}).appendTo(owner.mHeaderModule.mContainer.find('.buttons-container.is-middle'));
      var callback=0;extra.createTabTextButton('Extra',function(){callback++;owner.mProfessionsModule.container.show();},null,'tab-button',7).trigger('click');
      check(callback===1 && !owner.mDCDPanel.is(':visible') && owner.mProfessionsModule.container.is(':visible'),'extra header callback remains native and closes Dossier');extra.remove();owner.mProfessionsModule.container.remove();delete owner.mProfessionsModule;
      owner.mDCDButton.trigger('click');page('overview');await Promise.all(owner.mDCDPanel.find('img').toArray().map(function(image){return image.decode();}));
      // Inspect approved decoded silhouettes in addition to CSS sizing.
      owner.mDCDPanel.find('.dcd-medal-image').each(function(){
        var canvas=document.createElement('canvas');canvas.width=56;canvas.height=56;var ctx=canvas.getContext('2d');ctx.drawImage(this,0,0);var pixels=ctx.getImageData(0,0,56,56).data;
        var left=56,top=56,right=0,bottom=0;for(var y=0;y<56;y++)for(var x=0;x<56;x++)if(pixels[(y*56+x)*4+3]>=8){left=Math.min(left,x);top=Math.min(top,y);right=Math.max(right,x+1);bottom=Math.max(bottom,y+1);}
        // The approved Lanczos outputs retain faint rim ringing: measured
        // alpha>=8 bounds are 48..50px, including Champions' Bane and Veteran.
        var diameter=Math.max(right-left,bottom-top);check(diameter>=48 && diameter<=50 && Math.abs((left+right)/2-28)<=.5 && Math.abs((top+bottom)/2-28)<=.5,'approved medal silhouette stays normalized '+this.src);
      });
      owner.unregister();check(ds.mEventListener[selected].length===listeners-1 && $('.dcd-entry-slot').length===0 && $('.dcd-panel').length===0,'owned listeners and UI teardown leave native modules clean');
      owner.register($('.character-screen-container'));await sleep(400);owner.mDCDButton.trigger('click');check($('.dcd-entry-slot').length===1,'reopening never duplicates owned entry');
      // Dense archived records share both full pages and remain read-only.
      var frozen=JSON.parse(JSON.stringify(ds.getSelectedBrother().dossier));Object.assign(frozen,{Memorial:true,MemorialUID:1,MemorialEpoch:7,Death:{Day:270,Kind:'battle'}});
      frozen.Name=new Array(161).join('H');
      delete frozen.CurrentUpkeep;frozen.Distinctions.CanSelect=false;frozen.Distinctions.Locked=true;frozen.Distinctions.EffectsEnabled=false;
      var archive=$('<div class="world-obituary-screen"/>').css({position:'relative',width:'96rem',height:'72rem'}).appendTo('body');
      var panel=$('<div class="dcd-panel dcd-memorial-panel"/>').appendTo(archive),saved={positions:{},filters:{},modes:{}};
      var view=DCDView.mount(panel,frozen,saved);check(panel.find('.dcd-distinction-action').length===0 && panel.find('.dcd-upkeep').length===0 && panel.text().includes('Last selected distinction'),'frozen Overview has historical selection without live mutations or upkeep');
      check(panel.find('.dcd-extension-row').length===2 && panel.find('.dcd-extension-row').toArray().every(function(row){return $(row).text().includes('benefit inactive');}),'all frozen Training rows are inactive even for a present provider');
      check(frozen.PersonalDetails.ExtensionRows[0].Enabled,'native frozen render does not rewrite saved accepted Training status');
      var frozenName=panel.find('.dcd-fallen .dcd-heading')[0];check(frozenName.scrollWidth<=frozenName.clientWidth && rect(frozenName).height>20,'long unbroken archived name wraps within its owned heading');
      panel.find('[data-page="chronicle"]').trigger('click');check(panel.find('.dcd-summary').length===0 && panel.find('.dcd-entry').length===dcdHistoryLimit-1 && panel.find('.dcd-captain-note').length===1,'archived Chronicle has each retained history row once and no summary overhead');
      panel.find('[data-filter="notes"]').trigger('click');check(panel.find('.dcd-note-actions').length===0 && panel.find('.dcd-note-add-slot').length===0 && panel.find('.dcd-note-text b').length===0,'archived captain notes are plain and read-only');
      DCDView.destroy(view);check(panel.children().length===0 && saved.page==='chronicle','archive teardown preserves chosen page for next record');archive.remove();
      owner.mDCDPanel.find('[data-page="overview"]').trigger('click');owner.mDCDList.trigger('scroll',{top:0});
      return checks;
    },{catalogue,displayCatalogue}).catch(async error=>{
      const broken=await page.evaluate(()=>Array.from(document.images).filter(img=>!img.complete || !img.naturalWidth).map(img=>({src:img.src,classes:img.className})));
      fs.writeFileSync(path.join(output,'dossier-failure-details.json'),JSON.stringify({errors,broken},null,2)+'\n');
      await page.screenshot({path:path.join(output,'dossier-failure.png'),fullPage:true});throw error;
    });
    await page.locator('.character-screen-container').screenshot({path:path.join(output,'dossier-overview-preview.png')});
    await page.evaluate(()=>{dcdPreview.owner.mDCDPanel.find('[data-page="chronicle"]').trigger('click');dcdPreview.owner.mDCDPanel.find('[data-filter="all"]').trigger('click');dcdPreview.owner.mDCDList.trigger('scroll',{top:0});});
    await page.locator('.character-screen-container').screenshot({path:path.join(output,'dossier-chronicle-preview.png')});
    assert.deepStrictEqual(errors,[]);
    console.log('PASS '+result+' frontend checks (installed native fonts, controls, two-page dossier and frozen archives; native gameplay pending)');
    return {page, checks:result, errors, assets};
  } finally {if (!config.browser) await browser.close();}
}
module.exports = {runDossier};
if (require.main === module) runDossier().catch(error=>{console.error(error);process.exitCode=1;});
