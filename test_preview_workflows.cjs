'use strict';
// Offline build guard for the published Firebase preview. No live Firebase access.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const app=fs.readFileSync('preview/firebase/app.js','utf8');
const bridge=fs.readFileSync('preview/firebase/firebase.js','utf8');
const conf=fs.readFileSync('preview/firebase/firebase-config.js','utf8');
const html=fs.readFileSync('preview/firebase/index.html','utf8');
const main=fs.readFileSync('index.html','utf8');
const start=app.indexOf('const WORKFLOW_BY_SERVICE=');
const end=app.indexOf('const statusBadge=',start);
assert.ok(start>0&&end>start,'Service policy is missing');
const ctx={statuses:['diterima','dicuci','dikeringkan','disetrika','dipacking','siap','selesai'],
 statusName:{diterima:'Diterima',dicuci:'Dicuci',dikeringkan:'Dikeringkan',disetrika:'Disetrika',dipacking:'Dipacking',siap:'Siap diambil',selesai:'Selesai'}};
vm.runInNewContext(app.slice(start,end)+
  '\nthis.check={WORKFLOW_BY_SERVICE,workStagesFor,nextStatusFor,statusLabelForOrder};',ctx);
const {WORKFLOW_BY_SERVICE,workStagesFor,nextStatusFor,statusLabelForOrder}=ctx.check;
const presetSource=app.match(/const SERVICE_PRESETS=(\[[^;]*\]);/)[1];
const presetContext={};
vm.runInNewContext(`this.presets=${presetSource};`,presetContext);
const presets=presetContext.presets;
assert.equal(presets.length,16);
const groups={
 washDryIron:['Cuci Setrika Reguler','Cuci Setrika Express'],
 washDry:['Cuci Kering','Cuci Kering Lipat','Cuci Sprei','Cuci Selimut','Cuci Bed Cover','Cuci Bantal','Cuci Gorden','Cuci Karpet'],
 washOnly:['Cuci Basah'],
 ironOnly:['Setrika Saja','Setrika Express'],
 cleanDry:['Cuci Boneka','Cuci Sepatu','Cuci Tas','Cuci Helm'],
 dryClean:['Dry Clean Jas']
};
const work={washDryIron:'diterima,dicuci,dikeringkan,disetrika,dipacking,siap,selesai',
washDry:'diterima,dicuci,dikeringkan,dipacking,siap,selesai',
washOnly:'diterima,dicuci,dipacking,siap,selesai',
ironOnly:'diterima,disetrika,dipacking,siap,selesai',
cleanDry:'diterima,dicuci,dikeringkan,dipacking,siap,selesai',
dryClean:'diterima,dicuci,dikeringkan,dipacking,siap,selesai'};
const order=(name,status='diterima')=>({status,items:[{name}]});
for(const preset of presets){
 const group=WORKFLOW_BY_SERVICE[preset.name];
 assert.ok(group,`${preset.name} must have a service workflow`);
}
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
  'diterima,dicuci,disetrika,dipacking,siap,selesai');
assert.equal(statusLabelForOrder(order('Dry Clean Jas'),'dicuci'),'Dry Clean');
assert.equal(statusLabelForOrder(order('Dry Clean Jas'),'dikeringkan'),'Finishing');
assert.equal(statusLabelForOrder(order('Cuci Sepatu'),'dicuci'),'Dibersihkan');
assert.equal(nextStatusFor(order('Setrika Saja','dicuci')),'disetrika');
assert.equal(nextStatusFor(order('Cuci Kering','disetrika')),'dipacking');
assert.match(app,/data-key="speed"/);
assert.match(app,/name=\"\$\{speed\}Price\"/,'owner service editor must configure each speed price');
assert.match(app,/name=\"\$\{speed\}Duration\"/,'owner service editor must configure each speed duration');
assert.match(app,/Layanan Reguler dan Express berhasil disimpan/);
assert.match(app,/Status kedua pilihan kecepatan diperbarui/);
for(const asset of ['styles.css','firebase.css','firebase-config.js','firebase.js','app.js'])
 assert.ok(main.includes(`preview/firebase/${asset}`),`main route must load Firebase ${asset}`);
assert.match(main,/noindex,nofollow/);
assert.match(main,/SMART_LAUNDRY_REALTIME_ENTRY = true/);
assert.doesNotMatch(main,/localStorage/);
assert.match(conf,/SMART_LAUNDRY_WORKFLOW_RULES_READY = false/);
assert.match(bridge,/firebase-activity-row/);
assert.match(html,/SMART LAUNDRY REALTIME/);
console.log('PASS Firebase main route, 16 service types, paired owner speed pricing, order speeds, workflows, activity and safe rules guard');
