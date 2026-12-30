'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const core=require('../ledger-core.cjs');
const owner={uid:'owner-test',name:'Ida Ismayani',role:'owner'};
const staff={uid:'staff-test',name:'pemdes ngaso',role:'staff'};
const services={svc12345:{name:'Cuci Setrika Reguler',unit:'kg',price:8000,active:true}};
const base={orderId:'BL-20261231-TEST1234',customerId:'cust12345',dueAt:'2027-01-01',
  items:[{serviceId:'svc12345',qty:5}],discount:0,deliveryFee:0,note:'',
  initialPaid:0,actionId:'create-123456'};
const start=1798671912458;
const make=(input={})=>core.createOrder(null,{...base,...input},staff,services,true,start);
test('backend calculates authoritative price and discards client price or actor names',()=>{
  const x=make({items:[{serviceId:'svc12345',qty:5,name:'Palsu',price:1,unit:'kg',byName:'Palsu'}]});
  assert.equal(core.total(x),40000);
  assert.equal(x.items[0].price,8000);
  assert.equal(x.createdByName,'pemdes ngaso');
  assert.equal(x.auditEvents['create-123456'].actorUid,'staff-test');
  assert.deepEqual(x.payments,[]);
});
test('initial payment creates atomic invoice, receipt and two backend audit entries',()=>{
  const x=make({initialPaid:10000,method:'Tunai',initialPaymentId:'payinitial1'});
  assert.equal(x.payments[0].amount,10000);
  assert.equal(x.payments[0].byUid,'staff-test');
  assert.equal(core.paid(x),10000);
  assert.equal(x.revision,1);
  assert.equal(x.auditEvents.payinitial1.action,'pembayaran');
  assert.equal(x.auditEvents['create-123456'].action,'tambah');
});
test('owner can finish staff order, retaining every previous actor',()=>{
  const v=make();
  const w=core.advanceOrderStatus(v,{actionId:'status-12345',expectedStatus:'diterima'},owner,start+1000);
  assert.equal(w.status,'dicuci');
  assert.equal(w.history[0].byUid,'staff-test');
  assert.equal(w.history[1].byUid,'owner-test');
  assert.equal(w.updatedByUid,'owner-test');
  assert.equal(w.auditEvents['status-12345'].actorUid,'owner-test');
  assert.equal(v.status,'diterima');
});
test('payment is atomic, idempotent, and cannot exceed remaining balance',()=>{
  const v=make(),first=core.recordPayment(v,{paymentId:'payment-12345',method:'Tunai',amount:10000},staff,start+2000);
  assert.equal(core.paid(first),10000);
  assert.equal(core.recordPayment(first,{paymentId:'payment-12345',method:'Tunai',amount:10000},staff,start+3000),first);
  assert.throws(()=>core.recordPayment(first,{paymentId:'payment-12345',method:'Tunai',amount:1},staff,start+4000),/sudah digunakan/);
  assert.throws(()=>core.recordPayment(first,{paymentId:'payment-99999',method:'Tunai',amount:30001},owner,start+4000),/melebihi sisa/);
  const last=core.recordPayment(first,{paymentId:'payment-98765',method:'Transfer',amount:30000},owner,start+5000);
  assert.equal(core.paid(last),40000);
  assert.equal(core.total(last)-core.paid(last),0);
  assert.equal(last.payments[0].byUid,'staff-test');
  assert.equal(last.payments[1].byUid,'owner-test');
  assert.equal(last.auditEvents['payment-98765'].actorUid,'owner-test');
  assert.throws(()=>core.recordPayment(last,{paymentId:'payment-extra',method:'Tunai',amount:1},owner,start+6000),/melebihi sisa/);
  assert.equal(first.payments.length,1,'older payment data remains immutable');
});
test('two concurrent cashiers cannot apply two payments beyond a shared balance',()=>{
  const initial=make();
  const candidateA=core.recordPayment(initial,{paymentId:'payment-a123',method:'Tunai',amount:30000},staff,start+1000);
  // Reevaluate second transaction against latest committed state (RTDB transaction behavior).
  assert.throws(()=>core.recordPayment(candidateA,{paymentId:'payment-b123',method:'Tunai',amount:30000},owner,start+2000),/melebihi sisa/);
});
test('status rejects stale client and duplicate retry does not skip steps',()=>{
  const a=make();
  const b=core.advanceOrderStatus(a,{actionId:'step-123456',expectedStatus:'diterima'},staff,start+1000);
  const retry=core.advanceOrderStatus(b,{actionId:'step-123456',expectedStatus:'diterima'},staff,start+2000);
  assert.equal(retry.revision,b.revision);
  assert.equal(retry.history.length,2);
  assert.throws(()=>core.advanceOrderStatus(b,{actionId:'step-222222',expectedStatus:'diterima'},owner,start+3000),/telah berubah/);
});
test('invalid amount, method, service, discount, quantity and forged identity are rejected',()=>{
  const a=make();
  for(const sum of [-1,0,1.5,9999999999999]){
    assert.throws(()=>core.recordPayment(a,{paymentId:'payment-12345',method:'Tunai',amount:sum},staff,start),core.DomainError);
  }
  assert.throws(()=>core.recordPayment(a,{paymentId:'payment-12345',method:'Made Up',amount:1000},staff,start),/Metode/);
  assert.throws(()=>make({items:[{serviceId:'svc12345',qty:0}]}),/Jumlah/);
  assert.throws(()=>make({items:[{serviceId:'svc12345',qty:5,price:3}],discount:41000}),/Diskon/);
  assert.throws(()=>make({items:[{serviceId:'missing-id',qty:1}]}),/Layanan/);
  assert.throws(()=>core.recordPayment(a,{paymentId:'payment-12345',method:'Tunai',amount:1000},
    {uid:'fake',name:'Ida Ismayani',role:'owner'},start),core.DomainError);
});
console.log('Backend payment and order security suite registered.');
