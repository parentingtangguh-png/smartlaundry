'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const core=require('./functions/ledger-core.cjs');
const source=fs.readFileSync('staging/firebase/app.js','utf8');
const a=source.indexOf('const WORKFLOW_BY_SERVICE=');
const b=source.indexOf('const statusBadge=',a);
assert.ok(a>=0&&b>a,'Workflow policy missing from staging app');
const sandbox={statuses:['diterima','dicuci','dikeringkan','disetrika','siap','selesai'],
  statusName:{diterima:'Diterima',dicuci:'Dicuci',dikeringkan:'Dikeringkan',disetrika:'Disetrika',siap:'Siap diambil',selesai:'Selesai'}};
vm.runInNewContext(source.slice(a,b)+
  '\nthis.policy={WORKFLOW_BY_SERVICE,workStagesFor,nextStatusFor,statusLabelForOrder};',sandbox);
const ui=sandbox.policy;
const names={
 'Cuci Setrika Reguler':'diterima,dicuci,dikeringkan,disetrika,siap,selesai',
 'Cuci Setrika Express':'diterima,dicuci,dikeringkan,disetrika,siap,selesai',
 'Cuci Kering':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Kering Lipat':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Basah':'diterima,dicuci,siap,selesai',
 'Setrika Saja':'diterima,disetrika,siap,selesai',
 'Setrika Express':'diterima,disetrika,siap,selesai',
 'Cuci Sprei':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Selimut':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Bed Cover':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Bantal':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Boneka':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Gorden':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Sepatu':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Tas':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Helm':'diterima,dicuci,dikeringkan,siap,selesai',
 'Cuci Karpet':'diterima,dicuci,dikeringkan,siap,selesai',
 'Dry Clean Jas':'diterima,dicuci,dikeringkan,siap,selesai'
};
const invoice=(name,status='diterima')=>({status,items:[{name}]});
const actor={uid:'staff-test',name:'Rina',role:'staff'};
const now=1798710000000;
assert.equal(Object.keys(names).length,18,'All 18 services must have explicit rules');
const presets=JSON.parse(source.match(/const SERVICE_PRESETS=(\[[^;]*\]);/)[1]);
assert.deepEqual(presets.map(p=>p.name).sort(),Object.keys(names).sort(),
 'Preset list changed without updating status policy');
for (const [name,stages] of Object.entries(names)){
 const order=invoice(name),list=stages.split(',');
 assert.equal(ui.workStagesFor(order).join(','),stages,'Client workflow for '+name);
 assert.equal(core.workStagesFor(order).join(','),stages,'Server workflow for '+name);
 assert.equal(ui.nextStatusFor(order),list[1], 'Client next status for '+name);
 assert.equal(core.nextOrderStatus(order),list[1], 'Server next status for '+name);
 let backend={...order,id:'invoice-'+name.replaceAll(' ','-'),revision:1,history:[{status:'diterima'}]};
 for(let i=1;i<list.length;i++){
   const updated=core.advanceOrderStatus(backend,
     {actionId:'action-'+String(i).padStart(2,'0')+'-'+name.replaceAll(' ','-'),expectedStatus:backend.status},
      actor,now+i*1000);
   assert.equal(updated.status,list[i],name+': status '+i);
   assert.equal(updated.history.length,backend.history.length+1,'no phantom intermediate stages');
   backend=updated;
 }
 assert.equal(ui.nextStatusFor(backend),null);
}
const mixed=[
 {items:[{name:'Setrika Saja'},{name:'Cuci Basah'}],want:'diterima,dicuci,disetrika,siap,selesai'},
 {items:[{name:'Cuci Kering'},{name:'Setrika Saja'}],want:'diterima,dicuci,dikeringkan,disetrika,siap,selesai'},
 {items:[{name:'Cuci Kering'},{name:'Cuci Basah'}],want:'diterima,dicuci,dikeringkan,siap,selesai'},
 {items:[{name:'Cuci Sepatu'},{name:'Cuci Tas'}],want:'diterima,dicuci,dikeringkan,siap,selesai'},
 {items:[{name:'Layanan Lama Tidak Dikenal'}],want:'diterima,dicuci,dikeringkan,disetrika,siap,selesai'}
];
for(const item of mixed){
 const order={...item,status:'diterima'};
 assert.equal(ui.workStagesFor(order).join(','),item.want,'Mixed UI stages');
 assert.equal(core.workStagesFor(order).join(','),item.want,'Mixed backend stages');
}
assert.equal(ui.statusLabelForOrder(invoice('Dry Clean Jas'),'dicuci'),'Dry Clean');
assert.equal(ui.statusLabelForOrder(invoice('Dry Clean Jas'),'dikeringkan'),'Finishing');
assert.equal(ui.statusLabelForOrder(invoice('Cuci Sepatu'),'dicuci'),'Dibersihkan');
assert.equal(ui.nextStatusFor(invoice('Setrika Saja','dicuci')),'disetrika');
assert.equal(ui.nextStatusFor(invoice('Setrika Saja','dikeringkan')),'disetrika');
assert.equal(ui.nextStatusFor(invoice('Cuci Basah','dikeringkan')),'siap');
assert.equal(ui.nextStatusFor(invoice('Cuci Kering','disetrika')),'siap');
console.log('PASS 18 preset service workflows, 5 mixed/unknown policies, historical statuses and server/client parity');
