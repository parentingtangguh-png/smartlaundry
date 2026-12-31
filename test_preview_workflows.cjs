'use strict';
// Offline build guard for the published Firebase preview. No live Firebase access.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const app=fs.readFileSync('preview/firebase/app.js','utf8');
const bridge=fs.readFileSync('preview/firebase/firebase.js','utf8');
const conf=fs.readFileSync('preview/firebase/firebase-config.js','utf8');
const html=fs.readFileSync('preview/firebase/index.html','utf8');
const start=app.indexOf('const WORKFLOW_BY_SERVICE=');
const end=app.indexOf('const statusBadge=',start);
assert.ok(start>0&&end>start,'Service policy is missing');
const ctx={statuses:['diterima','dicuci','dikeringkan','disetrika','siap','selesai'],
 statusName:{diterima:'Diterima',dicuci:'Dicuci',dikeringkan:'Dikeringkan',disetrika:'Disetrika',siap:'Siap diambil',selesai:'Selesai'}};
vm.runInNewContext(app.slice(start,end)+
  '\nthis.check={WORKFLOW_BY_SERVICE,workStagesFor,nextStatusFor,statusLabelForOrder};',ctx);
const {WORKFLOW_BY_SERVICE,workStagesFor,nextStatusFor,statusLabelForOrder}=ctx.check;
const presets=JSON.parse(app.match(/const SERVICE_PRESETS=(\[[^;]*\]);/)[1]);
assert.equal(presets.length,18);
assert.deepEqual(Object.keys(WORKFLOW_BY_SERVICE).sort(),presets.map(x=>x.name).sort());
const groups={
 washDryIron:['Cuci Setrika Reguler','Cuci Setrika Express'],
 washDry:['Cuci Kering','Cuci Kering Lipat','Cuci Sprei','Cuci Selimut','Cuci Bed Cover','Cuci Bantal','Cuci Gorden','Cuci Karpet'],
 washOnly:['Cuci Basah'],
 ironOnly:['Setrika Saja','Setrika Express'],
 cleanDry:['Cuci Boneka','Cuci Sepatu','Cuci Tas','Cuci Helm'],
 dryClean:['Dry Clean Jas']
};
const work={washDryIron:'diterima,dicuci,dikeringkan,disetrika,siap,selesai',
washDry:'diterima,dicuci,dikeringkan,siap,selesai',
washOnly:'diterima,dicuci,siap,selesai',
ironOnly:'diterima,disetrika,siap,selesai',
cleanDry:'diterima,dicuci,dikeringkan,siap,selesai',
dryClean:'diterima,dicuci,dikeringkan,siap,selesai'};
const order=(name,status='diterima')=>({status,items:[{name}]});
for(const [group,names] of Object.entries(groups)){
 for(const name of names){
  const stages=workStagesFor(order(name)).join(',');
  assert.equal(stages,work[group],name+' must follow logical steps');
  assert.equal(nextStatusFor(order(name)),work[group].split(',')[1],name+' next stage');
  assert.equal(WORKFLOW_BY_SERVICE[name],group);
 }
}
assert.equal(nextStatusFor({status:'diterima',items:[{name:'Cuci Basah'},{name:'Setrika Saja'}]}),'dicuci');
assert.equal(workStagesFor({items:[{name:'Cuci Basah'},{name:'Setrika Saja'}]}).join(','),
  'diterima,dicuci,disetrika,siap,selesai');
assert.equal(statusLabelForOrder(order('Dry Clean Jas'),'dicuci'),'Dry Clean');
assert.equal(statusLabelForOrder(order('Dry Clean Jas'),'dikeringkan'),'Finishing');
assert.equal(statusLabelForOrder(order('Cuci Sepatu'),'dicuci'),'Dibersihkan');
assert.equal(nextStatusFor(order('Setrika Saja','dicuci')),'disetrika');
assert.equal(nextStatusFor(order('Cuci Kering','disetrika')),'siap');
assert.match(app,/SMART_LAUNDRY_WORKFLOW_RULES_READY!==true/);
assert.match(conf,/SMART_LAUNDRY_WORKFLOW_RULES_READY = false/);
assert.match(bridge,/firebase-activity-row/);
assert.match(html,/Build 31\.12\.2026/);
console.log('PASS all 18 published service workflows, mixed services, display labels and safe Firebase guard');
