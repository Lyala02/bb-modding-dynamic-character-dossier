'use strict';
const assert=require('assert');
const {expectedCases,completeness}=require('./plan.cjs');
const planned=expectedCases([{id:'event.ne_fixture'}]);
assert.strictEqual(planned.length,require("./current-plan.json").cases.length+6);
const base={plannedCases:planned,cases:planned.map(name=>({name,status:'passed',checks:1})),runtimeErrors:[],missingAssets:[]};
assert(completeness(base));
for(const mutate of [r=>r.cases.pop(),r=>r.cases.push(r.cases[0]),r=>r.cases[0].status='failed',r=>r.cases[0].checks=0,r=>r.runtimeErrors.push('error'),r=>r.missingAssets.push('image')]){
 const report=JSON.parse(JSON.stringify(base));mutate(report);assert(!completeness(report));
}
assert.throws(()=>expectedCases([{id:'event.x'},{id:'event.x'}]));
const counted=require('./assertions.cjs')();
counted.assert(true);counted.assert.strictEqual(1,1);counted.assert.deepStrictEqual([1],[1]);
assert.strictEqual(counted.count(),3);
console.log('PASS 10 browser completeness/counting contracts');
