// Regression for the backend-only bridge. Direct RTDB writes to orders are forbidden.
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
let src=fs.readFileSync('staging/firebase/firebase.js','utf8');
const anchor='  window.BILAS_CLOUD_BRIDGE=';
assert.equal(src.split(anchor).length,2);
src=src.replace(anchor,'  window.__bridgeTest={state,equivalent,makePatch,applyOrderChange,safeState};\n'+anchor);
const sandbox={window:{BILAS_FIREBASE_CONFIG:{}},document:{addEventListener(){}},console};
vm.runInNewContext(src,sandbox,{filename:'staging/firebase/firebase.js'});
const {state,equivalent,makePatch,applyOrderChange,safeState}=sandbox.window.__bridgeTest;
const normalized=safeState({orders:{a:{id:'a',history:{0:{status:'diterima'}},payments:{0:{id:'pay1',amount:1000}},items:{0:{name:'Cuci'}}}}});
assert.ok(Array.isArray(normalized.orders[0].history));
assert.ok(Array.isArray(normalized.orders[0].payments));
assert.ok(Array.isArray(normalized.orders[0].items));
assert.equal(normalized.orders[0].payments[0].amount,1000);
const log=[],response={data:{revision:1}};
for(const name of ['createOrder','advanceOrderStatus','recordPayment']){
  state.callables=state.callables||{};
  state.callables[name]=async payload=>{log.push({name,payload});return response};
}
const stamp='2026-12-30T22:08:00';
const first={id:'BL-TEST1234',customerId:'cust12345',createdAt:stamp,dueAt:'2027-01-01',
  status:'diterima',items:[{serviceId:'svc12345',name:'Cuci Setrika',price:8000,unit:'kg',qty:5}],
  discount:0,deliveryFee:0,note:'',history:[{status:'diterima',at:stamp}],payments:[]};
const enriched={...first,revision:1,updatedByUid:'staff-test',updatedByName:'pemdes ngaso',
  history:{0:{...first.history[0],byUid:'staff-test',byName:'pemdes ngaso'}},items:{0:{...first.items[0]}},
  payments:null};
assert.equal(equivalent(first,enriched),true,'server enrichment and missing empty payments do not cause false conflict');
assert.equal(equivalent({...first,discount:500},enriched),false,'real business change is detected');
assert.throws(()=>makePatch({kind:'orders',id:first.id,prior:first,now:enriched}),/backend/);
(async()=>{
  await applyOrderChange({kind:'orders',id:first.id,prior:null,now:first});
  assert.equal(log[0].name,'createOrder');
  assert.equal(log[0].payload.actionId,first.id);
  assert.equal(log[0].payload.items[0].serviceId,'svc12345');
  assert.equal(log[0].payload.items[0].price,undefined,'client must not submit a trusted price');
  assert.equal(log[0].payload.actorUid,undefined,'client must not select the actor');
  const next={...first,status:'dicuci',history:[...first.history,{id:'status-1234',status:'dicuci',at:'2026-12-30T22:09:00'}]};
  await applyOrderChange({kind:'orders',id:first.id,prior:first,now:next});
  assert.equal(log[1].name,'advanceOrderStatus');
  assert.equal(log[1].payload.actionId,'status-1234');
  assert.equal(log[1].payload.expectedStatus,'diterima');
  const paid={...next,payments:[{id:'payment-1234',amount:10000,method:'Tunai',at:stamp,byName:'Spoofed'}]};
  await applyOrderChange({kind:'orders',id:first.id,prior:next,now:paid});
  assert.equal(log[2].name,'recordPayment');
  assert.equal(log[2].payload.amount,10000);
  assert.equal(log[2].payload.paymentId,'payment-1234');
  assert.equal(log[2].payload.byName,undefined,'client cannot tell backend to credit a different actor');
  await assert.rejects(()=>applyOrderChange({kind:'orders',id:first.id,prior:first,now:null}),/backend/);
  await assert.rejects(()=>applyOrderChange({kind:'orders',id:first.id,prior:first,now:{...first,note:'changed'}}),/tidak valid/);
  console.log('PASS backend-only order mutations, stable status/payment IDs and actor/price isolation');
})().catch(e=>{console.error(e);process.exitCode=1});
