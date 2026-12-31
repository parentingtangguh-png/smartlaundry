'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const app=fs.readFileSync('preview/firebase/app.js','utf8');
const bridge=fs.readFileSync('preview/firebase/firebase.js','utf8');

const a=app.indexOf('const WORKFLOW_BY_SERVICE=');
const b=app.indexOf('const statusBadge=',a);
assert(a>0&&b>a,'App workflow mapping not found');
const appCtx={
 statuses:['diterima','dicuci','dikeringkan','disetrika','siap','selesai'],
 statusName:{diterima:'Diterima',dicuci:'Dicuci',dikeringkan:'Dikeringkan',disetrika:'Disetrika',siap:'Siap diambil',selesai:'Selesai'}
};
vm.runInNewContext(app.slice(a,b)+'\nthis.workStagesForTest=workStagesFor;this.workflowNames=Object.keys(WORKFLOW_BY_SERVICE);',appCtx);

const c=bridge.indexOf('const KNOWN_WORKFLOW_NAMES=');
const d=bridge.indexOf('function makePatch(change)',c);
assert(c>0&&d>c,'Firebase bridge flags mapping not found');
const bridgeCtx={values:x=>Array.isArray(x)?x:Object.values(x||{})};
vm.runInNewContext(bridge.slice(c,d)+'\nthis.orderWorkFlagsTest=orderWorkFlags;',bridgeCtx);

const all=Array.from(appCtx.workflowNames);
assert.equal(all.length,18);
let checked=0;
function compare(names){
  const o={items:names.map(name=>({name})),status:'diterima'};
  const real=Array.from(appCtx.workStagesForTest(o));
  const mask=bridgeCtx.orderWorkFlagsTest(o.items);
  const expected=['diterima',
    ...(mask.workWash?['dicuci']:[]),
    ...(mask.workDry?['dikeringkan']:[]),
    ...(mask.workIron?['disetrika']:[]),
    'siap','selesai'];
  assert.deepEqual(expected,real,'Workflow flag mismatch: '+names.join(' + '));
  checked++;
}
for(let i=0;i<all.length;i++){
  compare([all[i]]);
  for(let j=i+1;j<all.length;j++){
    compare([all[i],all[j]]);
    for(let k=j+1;k<all.length;k++)compare([all[i],all[j],all[k]]);
  }
}
compare(['Layanan Lama Nonpreset']);
compare(['Setrika Saja','Layanan Lama Nonpreset']);
console.log('PASS '+checked+' cross-layer workflow flag cases (18 singles, 153 pairs, 816 triples, legacy).');
