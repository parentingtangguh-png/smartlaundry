// Regression: after a new order is saved, Firebase adds byUid/byName
// to the server copy while the Detail modal retains the optimistic draft.
// Updating its status without closing the modal must not block saving.
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
let src=fs.readFileSync('staging/firebase/firebase.js','utf8');
const anchor='  window.BILAS_CLOUD_BRIDGE=';
assert.equal(src.split(anchor).length,2);
src=src.replace(anchor,'  window.__firebaseTest={state,equivalent,makePatch,safeState};\n'+anchor);
const sandbox={window:{BILAS_FIREBASE_CONFIG:{}},document:{addEventListener(){}},console};
vm.runInNewContext(src,sandbox,{filename:'staging/firebase/firebase.js'});
const {state,equivalent,makePatch,safeState}=sandbox.window.__firebaseTest;
const normalized=safeState({orders:{a:{id:'a',history:{0:{status:'diterima'}},payments:{0:{id:'p1',amount:1000}},items:{0:{name:'Cuci'}}}}});
assert.ok(Array.isArray(normalized.orders[0].history),'history converts from RTDB key-object to array');
assert.ok(Array.isArray(normalized.orders[0].payments),'payments converts from RTDB key-object to array');
assert.ok(Array.isArray(normalized.orders[0].items),'order items converts from RTDB key-object to array');
assert.equal(normalized.orders[0].payments[0].amount,1000);
const timestamp=()=>({'.sv':'timestamp'});
state.fb={serverTimestamp:timestamp,ref:(_,path)=>path,push:()=>({key:'event-1'})};
state.db={};state.uid='staff-uid';state.member={name:'Karyawan Uji',role:'staff',active:true};
const createdAt='2026-12-30T22:08:00';
const entry={status:'diterima',at:createdAt};
const optimistic={id:'BL-TEST',customerId:'c1',createdAt,dueAt:'2027-01-01',
  status:'diterima',items:[{serviceId:'s1',name:'Cuci Reguler',unit:'kg',qty:1,price:8000}],
  discount:0,deliveryFee:0,history:[entry],payments:[]};
const confirmed={...optimistic,revision:1,createdByUid:'staff-uid',createdByName:'Karyawan Uji',
  updatedByUid:'staff-uid',updatedByName:'Karyawan Uji',updatedAt:1798590000000,
  history:[{...entry,byUid:'staff-uid',byName:'Karyawan Uji'}]};
// Firebase's actual snapshot representation can omit empty payment lists,
 // reorder business-field keys, and return lists as numeric-key maps.
confirmed.items={'0':{qty:1,unit:'kg',price:8000,name:'Cuci Reguler',serviceId:'s1'}};
confirmed.history={'0':{...entry,byUid:'staff-uid',byName:'Karyawan Uji'}};
delete confirmed.payments;
const serverOrder=Object.fromEntries(Object.entries(confirmed).reverse());
state.remote={orders:{'BL-TEST':serverOrder}};
assert.equal(equivalent(optimistic,serverOrder),true,'server snapshot must match local draft despite empty-list omission and reordered keys');
assert.equal(equivalent({...optimistic,status:'dicuci'},serverOrder),false,'genuine concurrent status updates must still conflict');
assert.equal(equivalent({...optimistic,discount:5000},serverOrder),false,'genuine concurrent discount changes must still conflict');
assert.equal(equivalent({...optimistic,items:[{...optimistic.items[0],qty:2}]},serverOrder),false,'genuine concurrent quantity edits must still conflict');
assert.equal(equivalent({...optimistic,payments:[{id:'p9',amount:500,method:'Tunai',at:createdAt}]},serverOrder),false,'genuine recorded payments must still conflict');
const moved={...optimistic,status:'dicuci',history:[entry,{status:'dicuci',at:'2026-12-30T22:09:00'}]};
const patch=makePatch({kind:'orders',id:'BL-TEST',prior:optimistic,now:moved});
assert.equal(patch['data/orders/BL-TEST'].revision,2);
assert.equal(patch['data/orders/BL-TEST'].history[0].byName,'Karyawan Uji');
assert.equal(patch['data/orders/BL-TEST'].history[1].byName,'Karyawan Uji');
assert.equal(patch['activity/event-1'].action,'status');
assert.equal(patch['data/orders/BL-TEST'].history[0].byName,'Karyawan Uji');
// Payment history also gets enriched on the server; subsequent updates
// must preserve immutable actor information.
state.remote.orders['BL-TEST']={...confirmed,status:'dicuci',revision:2,
  history:patch['data/orders/BL-TEST'].history,
  payments:[{id:'p1',amount:1000,method:'Tunai',at:createdAt,byUid:'staff-uid',byName:'Karyawan Uji'}]};
const before={...moved,payments:[{id:'p1',amount:1000,method:'Tunai',at:createdAt}]};
const after={...before,payments:[...before.payments,{id:'p2',amount:1000,method:'Tunai',at:createdAt}]};
assert.equal(equivalent(before,state.remote.orders['BL-TEST']),true);
const payPatch=makePatch({kind:'orders',id:'BL-TEST',prior:before,now:after});
assert.equal(payPatch['data/orders/BL-TEST'].payments[0].byUid,'staff-uid');
assert.equal(payPatch['data/orders/BL-TEST'].payments[1].byUid,'staff-uid');
console.log('PASS status after RTDB empty-array omission, key reordering, history actor enrichment; real concurrent changes remain conflicts');
