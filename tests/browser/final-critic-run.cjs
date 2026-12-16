'use strict';
const fs=require('fs'),path=require('path');
const config=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
for(const key of ['TEMP','TMP','APPDATA','LOCALAPPDATA']){const dir=path.join(config.output,key);fs.mkdirSync(dir,{recursive:true});process.env[key]=dir;}
process.env.DCD_PLAYWRIGHT_MODULE=config.playwrightModule;process.env.DCD_UI_REFERENCE=path.join(config.reference,'vanilla/ui');
process.env.DCD_UI_CATALOGUE=path.join(config.output,'catalogue.json');process.env.DCD_UI_DISPLAY_CATALOGUE=path.join(config.output,'display.json');
const {chromium}=require(config.playwrightModule);
const plan=require('./current-plan.json'),{completeness,expectedCases}=require('./plan.cjs');
const companion=config.suite==='legacy' && config.narrativeRoot;
const plannedCases=companion?expectedCases(JSON.parse(fs.readFileSync(path.join(config.output,'events.json'),'utf8'))):plan.cases;
(async()=>{let browser;const report={suite:config.suite||plan.suite,plannedCases,scope:'Final visual inventory; explicit game callback stand-ins',cases:[],runtimeErrors:[],missingAssets:[],nativeGameplayAccepted:false};
try{
 browser=await chromium.launch({executablePath:config.browser,headless:true,args:['--disable-background-networking','--disable-breakpad','--disable-crash-reporter']});
 const context=await browser.newContext({viewport:{width:1400,height:1050},serviceWorkers:'block'});
 const result=await require('../ui-harness.cjs').runDossier({browser,context,output:config.output,redesign:true});report.cases.push({name:'redesign',status:result.report.status,checks:result.checks});
 report.chronicleFit=await require('./chronicle-fit.cjs').run(result.page);
 if(report.chronicleFit.length!==plan.chronicleConfigurations)throw Error('Incomplete current Chronicle configuration evidence');
 await require('./final-critic.cjs').run(result.page,config,report);
 await require('./record_grid.cjs').checkProviderStats(result.page,report);
 await require('./badge_geometry.cjs').checkStandardRims(result.page,config,report);
 await require('./badge_geometry.cjs').checkProviderFrames(result.page,config,report);
 await require('./header-lifecycle.cjs').run(result.page,report);
 await require('./archives.cjs').runArchives(result.page,config,report,[{dossier:await result.page.evaluate(()=>dcdPreview.living)}]);
 await require('./honours.cjs').runHonours(result.page,config,report);
 await require('./story-perks.cjs').runStoryPerks(context,config,report);
 if(companion){
  await require(path.join(config.narrativeRoot,'tests/browser/events.cjs')).runEvents(context,config,report);
  await require(path.join(config.narrativeRoot,'tests/browser/echo-markers.cjs')).runEchoMarkers(context,config,report);
 }
 report.runtimeErrors.push(...result.errors);report.status=completeness(report)?'passed':'failed';
}catch(e){report.status='failed';report.error=e.stack;process.exitCode=1;}finally{if(browser)await browser.close();for(const filename of ['final-report.json','browser-report.json'])fs.writeFileSync(path.join(config.output,filename),JSON.stringify(report,null,2)+'\n');}
console.log(JSON.stringify({status:report.status,cases:report.cases.length,failures:report.cases.filter(c=>c.status!=='passed'),errors:report.runtimeErrors,error:report.error},null,2));if(report.status!=='passed')process.exitCode=1;
})();
