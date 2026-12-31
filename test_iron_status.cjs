'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const core=require('./functions/ledger-core.cjs');
for(const file of ['staging/firebase/app.js']){
  const src=fs.readFileSync(file,'utf8');
  const a=src.indexOf('const isIroningOnlyOrder='), b=src.indexOf('const statusBadge=',a);
  assert.ok(a>=0&&b>a,'missing workflow helper');
  const sandbox={statuses:['diterima','dicuci','dikeringkan','disetrika','siap','selesai']};
  vm.runInNewContext(src.slice(a,b)+'\nthis.expose={nextStatusFor,isIroningOnlyOrder};',sandbox);
  const next=sandbox.expose.nextStatusFor;
  const invoice=(name,status='diterima')=>({status,items:[{name}]});
  assert.equal(next(invoice('Setrika Saja')),'disetrika');
  assert.equal(next(invoice('Setrika Express')),'disetrika');
  assert.equal(next(invoice('Setrika Saja','disetrika')),'siap');
  assert.equal(next(invoice('Setrika Saja','siap')),'selesai');
  assert.equal(next(invoice('Setrika Saja','selesai')),null);
  assert.equal(next(invoice('Setrika Saja','dicuci')),'disetrika');
  assert.equal(next(invoice('Setrika Saja','dikeringkan')),'disetrika');
  assert.equal(next(invoice('Cuci Setrika Reguler')),'dicuci');
  assert.equal(next({status:'diterima',items:[{name:'Setrika Saja'},{name:'Cuci Kering'}]}),'dicuci');
  assert.equal(next(invoice('Cuci Kering','dicuci')),'dikeringkan');
  console.log('PASS frontend ironing-only workflow and normal/mixed services');
}
const actor={uid:'staff-test',name:'Rina',role:'staff'};
const make=name=>({id:'test-invoice',status:'diterima',revision:1,
  items:[{name,price:8000,qty:1}],history:[{status:'diterima',at:'2026-12-31T08:00:00'}]});
const now=1798710000000;
const iron=core.advanceOrderStatus(make('Setrika Saja'),
  {actionId:'status-iron-001',expectedStatus:'diterima'},actor,now);
assert.equal(iron.status,'disetrika');
assert.equal(iron.history.length,2);
assert.equal(iron.history[1].status,'disetrika');
const ironReady=core.advanceOrderStatus(iron,
  {actionId:'status-iron-002',expectedStatus:'disetrika'},actor,now+1000);
assert.equal(ironReady.status,'siap');
const other=core.advanceOrderStatus(make('Cuci Setrika Reguler'),
  {actionId:'status-wash-001',expectedStatus:'diterima'},actor,now);
assert.equal(other.status,'dicuci');
assert.equal(core.nextOrderStatus({...make('Setrika Saja'),status:'dicuci'}),'disetrika');
console.log('PASS backend validates skip and writes only actual status history');
