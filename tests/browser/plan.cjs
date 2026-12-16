'use strict';
function expectedCases(events){
 const names=require('./current-plan.json').cases.slice();
 for(const event of events || [])for(const scale of [8,10,12,14])names.push('ne-event-'+event.id.replace(/[^a-zA-Z0-9_-]/g,'-')+'-'+scale);
 if(events && events.length)names.push('ne-echo-markers-top-layer-and-lifecycle','ne-ninth-icons-at-native-size');
 if(new Set(names).size!==names.length)throw Error('Duplicate browser case identities');
 return names;
}
function completeness(report){
 const actual=report.cases.map(c=>c.name);
 return report.plannedCases.length>0 && new Set(actual).size===actual.length &&
  report.plannedCases.every(name=>actual.includes(name)) && actual.every(name=>report.plannedCases.includes(name)) &&
  report.cases.every(c=>c.status==='passed' && Number.isInteger(c.checks) && c.checks>0) &&
  report.runtimeErrors.length===0 && report.missingAssets.length===0;
}
module.exports={expectedCases,completeness};
