// Browser acceptance only: native game services are explicit stand-ins.
'use strict';
const fs=require('fs'),path=require('path');
const {expectedCases,completeness}=require('./plan.cjs');
const config=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
const root=fs.realpathSync(path.resolve(__dirname,'../..'));
const output=fs.realpathSync(config.output);
const outputRoot=fs.realpathSync(path.join(root,'artifacts/browser-tests'));
if(fs.realpathSync(config.root)!==root || !output.startsWith(outputRoot+path.sep))throw Error('Invalid repository/output');
// Direct invocation has the same contained profiles/caches as the workflow.
for(const [key,suffix] of Object.entries({TEMP:'temp',TMP:'temp',TMPDIR:'temp',APPDATA:'appdata/roaming',LOCALAPPDATA:'appdata/local',XDG_CACHE_HOME:'cache',PLAYWRIGHT_BROWSERS_PATH:'browser-cache'})){
 const folder=path.join(output,suffix);fs.mkdirSync(folder,{recursive:true});process.env[key]=folder;
}
process.env.DCD_PLAYWRIGHT_MODULE=config.playwrightModule;
process.env.DCD_UI_REFERENCE=path.join(config.reference,'vanilla/ui');
process.env.DCD_UI_CATALOGUE=path.join(output,'catalogue.json');
process.env.DCD_UI_DISPLAY_CATALOGUE=path.join(output,'display.json');
const {chromium}=require(config.playwrightModule);
const events=config.narrativeRoot?JSON.parse(fs.readFileSync(path.join(output,'events.json'),'utf8')):[];
const report={status:'failed',scope:'Rendered browser acceptance; Squirrel bridge stand-ins; native game acceptance pending',plannedCases:expectedCases(events),cases:[],runtimeErrors:[],missingAssets:[],nativeGameplayAccepted:false};
async function main(){
 let browser,context,result;
 try{
  // A fresh matching Chromium process is required; no pre-existing user browser.
  browser=await chromium.launch({headless:true,...(config.browser?{executablePath:config.browser}:{}),args:['--disable-background-networking','--disable-breakpad','--disable-crash-reporter']});
  report.browserVersion=browser.version();
  context=await browser.newContext({viewport:{width:1200,height:800},serviceWorkers:'block'});
  context.on('page',page=>{
   page.on('pageerror',e=>report.runtimeErrors.push(e.stack || e.message));
   page.on('console',m=>{if(m.type()==='error')report.runtimeErrors.push(m.text());});
  });
  // Page routes fulfill every permitted response locally. Anything not claimed
  // by them is an error and is aborted before reaching the network.
  await context.route('**/*',route=>{
   const url=new URL(route.request().url());
   // Native BBCode generates coui:// image URLs. Supply those pixels from the
   // extracted game files without changing the native parser or allowing I/O.
   if(url.protocol==='coui:'){
    const name=decodeURIComponent(url.host+url.pathname).replace(/^data\//,'');
    const base=path.resolve(config.reference,'vanilla'),file=path.resolve(base,name);
    if(/^gfx\/ui\/icons\/[a-z0-9_]+\.png$/.test(name) && file.startsWith(base+path.sep) && fs.existsSync(file) && fs.statSync(file).isFile())
     return route.fulfill({contentType:'image/png',body:fs.readFileSync(file)});
    report.missingAssets.push(name);
   }
   report.runtimeErrors.push('Unserved request: '+route.request().url());return route.abort();
  });
  await context.tracing.start({screenshots:true,snapshots:true,sources:true});
  const started=Date.now();
  try{
   result=await require('../ui-harness.cjs').runDossier({browser,context,output});
   report.cases.push({name:'native-assets-dossier-five-scale-regression',status:'passed',checks:result.checks,elapsedMs:Date.now()-started});
  }catch(error){report.cases.push({name:'native-assets-dossier-five-scale-regression',status:'failed',error:error.stack,elapsedMs:Date.now()-started});}
  if(result){
   try{await require('./extended.cjs').runExtended(result.page,config,report);}
   catch(error){report.runtimeErrors.push('DCD extended suite setup/teardown: '+error.stack);}
   report.missingAssets.push(...result.errors.filter(x=>x.startsWith('Missing local asset:')));
   report.runtimeErrors.push(...result.errors.filter(x=>!x.startsWith('Missing local asset:')));
  }
  if(config.narrativeRoot){
   try{await require(path.join(config.narrativeRoot,'tests/browser/events.cjs')).runEvents(context,config,report);}
   catch(error){report.runtimeErrors.push('NE suite setup/teardown: '+error.stack);}
   try{await require(path.join(config.narrativeRoot,'tests/browser/echo-markers.cjs')).runEchoMarkers(context,config,report);}
   catch(error){report.runtimeErrors.push('NE echo marker suite setup/teardown: '+error.stack);}
  }
  try{await require('./story-perks.cjs').runStoryPerks(context,config,report);}
  catch(error){report.runtimeErrors.push('Native story perk suite setup/teardown: '+error.stack);}
  report.status=completeness(report)?'passed':'failed';
 }catch(error){report.error=error.stack;report.status=browser?'failed':'blocked';}
 finally{
  if(context){
   try{await context.tracing.stop({path:path.join(output,'trace.zip')});}catch(error){report.traceError=String(error);report.status='failed';}
   try{await context.close();}catch(error){report.closeError=String(error);report.status='failed';}
  }
  if(browser)try{await browser.close();}catch(error){report.browserCloseError=String(error);report.status='failed';}
  if(report.status==='passed' && !completeness(report))report.status='failed';
  report.completedAtUTC=new Date().toISOString();
  fs.writeFileSync(path.join(output,'browser-report.json'),JSON.stringify(report,null,2)+'\n');
  console.log(JSON.stringify({status:report.status,cases:report.cases.length,checks:report.cases.reduce((n,c)=>n+(c.checks||0),0),failures:report.cases.filter(c=>c.status!=='passed'),runtimeErrors:report.runtimeErrors,missingAssets:report.missingAssets,error:report.error},null,2));
  process.exitCode=report.status==='passed'?0:1;
 }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
