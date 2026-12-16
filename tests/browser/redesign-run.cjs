// Focused successor to the pre-redesign dossier layout expectations.
'use strict';
const fs=require('fs'),path=require('path');
const config=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
for(const [key,folder] of Object.entries({TEMP:'temp',TMP:'temp',APPDATA:'appdata',LOCALAPPDATA:'localappdata',XDG_CACHE_HOME:'cache',PLAYWRIGHT_BROWSERS_PATH:'browser-cache'})){
  const p=path.join(config.output,folder);fs.mkdirSync(p,{recursive:true});process.env[key]=p;
}
process.env.DCD_PLAYWRIGHT_MODULE=config.playwrightModule;process.env.DCD_UI_REFERENCE=path.join(config.reference,'vanilla/ui');
process.env.DCD_UI_CATALOGUE=path.join(config.output,'catalogue.json');process.env.DCD_UI_DISPLAY_CATALOGUE=path.join(config.output,'display.json');
const {chromium}=require(config.playwrightModule);
(async()=>{let browser;
  try{browser=await chromium.launch({headless:true,executablePath:config.browser,args:['--disable-background-networking','--disable-breakpad','--disable-crash-reporter']});
    const context=await browser.newContext({viewport:{width:1400,height:1050},serviceWorkers:'block'});
    const result=await require('../ui-harness.cjs').runDossier({browser,context,output:config.output,redesign:true,runtimeRoot:config.runtimeRoot,baseline:config.baseline});
    console.log(JSON.stringify({status:result.report.status,checks:result.checks,cases:result.report.cases,errors:result.errors},null,2));
    if(config.archiveReview){
      const archive={scope:'Native obituary host, Fallen/Former/search and frozen dossier with explicit callback stand-ins',cases:[],nativeGameplayAccepted:false};
      const baseline=[{dossier:await result.page.evaluate(()=>dcdPreview.living)}];
      await require('./archives.cjs').runArchives(result.page,config,archive,baseline);
      archive.status=archive.cases.every(c=>c.status==='passed')&&result.errors.length===0?'passed':'failed';
      archive.checks=archive.cases.reduce((n,c)=>n+(c.checks||0),0);archive.errors=result.errors;
      fs.writeFileSync(path.join(config.output,'archive-report.json'),JSON.stringify(archive,null,2)+'\n');
      console.log(JSON.stringify(archive,null,2));if(archive.status!=='passed')process.exitCode=1;
    }
    if(config.narrativeRoot){
      const paired={scope:'Current DCD redesign plus changed NE personal/company scenes and native perk coexistence; callbacks are explicit stand-ins',cases:[],runtimeErrors:[],missingAssets:[],nativeGameplayAccepted:false};
      await require(path.join(config.narrativeRoot,'tests/browser/events.cjs')).runEvents(result.page.context(),config,paired);
      await require('./story-perks.cjs').runStoryPerks(result.page.context(),config,paired);
      paired.status=paired.cases.length>0&&paired.cases.every(c=>c.status==='passed')&&paired.runtimeErrors.length===0&&(!paired.narrativeBrowserErrors||paired.narrativeBrowserErrors.length===0)?'passed':'failed';
      paired.checks=paired.cases.reduce((n,c)=>n+(c.checks||0),0);fs.writeFileSync(path.join(config.output,'paired-report.json'),JSON.stringify(paired,null,2)+'\n');
      console.log(JSON.stringify({pairedStatus:paired.status,cases:paired.cases.length,checks:paired.checks,errors:paired.runtimeErrors,failures:paired.cases.filter(c=>c.status!=='passed')},null,2));
      if(paired.status!=='passed')process.exitCode=1;
    }
  }finally{if(browser)await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
