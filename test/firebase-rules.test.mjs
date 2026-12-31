import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { get, ref, set, serverTimestamp } from 'firebase/database';

// All traffic is isolated to the local Realtime Database emulator.
// Mock identity is never sent to the real Smart Laundry project.
const projectId = 'demo-smartlaundry-rules';
const rules = readFileSync('firebase/database.rules.json', 'utf8');
const env = await initializeTestEnvironment({
  projectId,
  database: {host:'127.0.0.1',port:9000,rules}
});
const all = [
  'Cuci Setrika Reguler','Cuci Setrika Express',
  'Cuci Kering','Cuci Kering Lipat','Cuci Basah',
  'Setrika Saja','Setrika Express',
  'Cuci Sprei','Cuci Selimut','Cuci Bed Cover','Cuci Bantal',
  'Cuci Boneka','Cuci Gorden','Cuci Sepatu','Cuci Tas','Cuci Helm',
  'Cuci Karpet','Dry Clean Jas'
];
const full=['Cuci Setrika Reguler','Cuci Setrika Express'];
const iron=['Setrika Saja','Setrika Express'];
const wet=['Cuci Basah'];
const needsWash=n=>!iron.includes(n);
const needsDry=n=>!iron.includes(n)&&!wet.includes(n);
const needsIron=n=>full.includes(n)||iron.includes(n)||!all.includes(n);
function flags(names){
  return {
    workWash:names.some(needsWash),
    workDry:names.some(needsDry),
    workIron:names.some(needsIron)
  };
}
function stages(names){
  const x=flags(names), seq=['diterima'];
  if(x.workWash)seq.push('dicuci');
  if(x.workDry)seq.push('dikeringkan');
  if(x.workIron)seq.push('disetrika');
  return [...seq,'siap','selesai'];
}
const stamp='2026-12-31T14:00:00';
const actor={uid:'owner-uid',name:'Owner Test',email:'owner@smartlaundry.test'};
const owner=env.authenticatedContext(actor.uid,{
  email:actor.email,email_verified:true,
  firebase:{sign_in_provider:'google.com'}
});
const cashier=env.authenticatedContext('kasir-uid',{
  email:'kasir@smartlaundry.test',email_verified:true,
  firebase:{sign_in_provider:'google.com'}
});
const anon=env.unauthenticatedContext();
const db=owner.database();
let passed=0;
async function check(label,run){
  await run();
  passed++;
  console.log('PASS',label);
}
function makeOrder(id,names){
  return {
    id,revision:1,createdByUid:actor.uid,createdByName:actor.name,
    updatedByUid:actor.uid,updatedByName:actor.name,updatedAt:serverTimestamp(),
    customerId:'customer-1',createdAt:stamp,dueAt:'2027-01-02',
    items:names.map(name=>({serviceId:'svc-'+all.indexOf(name),name,unit:'kg',price:10000,qty:1})),
    status:'diterima',
    history:[{status:'diterima',at:stamp,byUid:actor.uid,byName:actor.name}],
    discount:0,deliveryFee:0,note:'',...flags(names)
  };
}
async function saveStatus(id,status,opts={}){
  const path='data/orders/'+id;
  const previous=(await get(ref(db,path))).val();
  const next={...previous,revision:previous.revision+1,
    updatedByUid:actor.uid,updatedByName:actor.name,updatedAt:serverTimestamp(),
    status};
  if(opts.appendHistory!==false){
    next.history=[...(previous.history||[]),{status,at:stamp,byUid:actor.uid,byName:actor.name}];
  }
  if(opts.mutate)opts.mutate(next,previous);
  return set(ref(db,path),next);
}
try {
  await env.withSecurityRulesDisabled(async ctx=>{
    await set(ref(ctx.database(),'staff'),{
      [actor.uid]:{name:actor.name,role:'owner',email:actor.email,active:true},
      'kasir-uid':{name:'Kasir Test',role:'staff',email:'kasir@smartlaundry.test',active:true},
      'inactive':{name:'Inactive Test',role:'staff',email:'inactive@smartlaundry.test',active:false}
    });
    const svc={};
    for(let i=0;i<all.length;i++)svc['svc-'+i]={name:all[i],unit:'kg',price:10000,active:true,duration:24};
    await set(ref(ctx.database(),'data/services'),svc);
    await set(ref(ctx.database(),'data/customers/customer-1'),{name:'Pelanggan Test'});
    await set(ref(ctx.database(),'data/expenses/e1'),{name:'Biaya Test',amount:100});
  });
  for(let j=0;j<all.length;j++){
    const name=all[j],id='order-'+j,seq=stages([name]);
    await check('create '+name,()=>assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,[name]))));
    for(const status of seq.slice(1)){
      await check(name+' -> '+status,()=>assertSucceeds(saveStatus(id,status)));
    }
  }
  await check('invalid iron-only -> washing',async()=>{
    const id='bad-iron';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Setrika Saja'])));
    await assertFails(saveStatus(id,'dicuci'));
  });
  await check('invalid dry-only -> ironing',async()=>{
    const id='bad-dry';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Cuci Kering'])));
    await assertFails(saveStatus(id,'disetrika'));
  });
  await check('mixed-service union',async()=>{
    const id='mixed';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Cuci Basah','Setrika Saja'])));
    for(const status of stages(['Cuci Basah','Setrika Saja']).slice(1)){
      await assertSucceeds(saveStatus(id,status));
    }
  });
  await check('reject forged workflow flags',async()=>{
    const fake=makeOrder('forged',['Setrika Saja']);
    fake.workWash=true;fake.workDry=true;
    await assertFails(set(ref(db,'data/orders/forged'),fake));
  });
  await check('status change without appended history rejected',async()=>{
    const id='no-history';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Cuci Kering'])));
    await assertFails(saveStatus(id,'dicuci',{appendHistory:false}));
  });
  await check('old history cannot be deleted',async()=>{
    const id='old-history';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Cuci Kering'])));
    await assertSucceeds(saveStatus(id,'dicuci'));
    await assertFails(saveStatus(id,'dikeringkan',{mutate:next=>{next.history.shift();}}));
  });
  await check('previous payment cannot be removed',async()=>{
    const id='paid';
    await assertSucceeds(set(ref(db,'data/orders/'+id),makeOrder(id,['Cuci Kering'])));
    const curr=(await get(ref(db,'data/orders/'+id))).val();
    curr.revision++;curr.updatedAt=serverTimestamp();
    curr.payments=[{id:'pay-1',amount:5000,method:'Tunai',at:stamp,byUid:actor.uid,byName:actor.name},
      {id:'pay-2',amount:3000,method:'Transfer',at:stamp,byUid:actor.uid,byName:actor.name}];
    await assertSucceeds(set(ref(db,'data/orders/'+id),curr));
    const after=(await get(ref(db,'data/orders/'+id))).val();
    after.revision++;after.updatedAt=serverTimestamp();
    after.payments=[after.payments[0]];
    await assertFails(set(ref(db,'data/orders/'+id),after));
  });
  await check('cashier can read orders',()=>assertSucceeds(get(ref(cashier.database(),'data/orders/order-0'))));
  await check('cashier cannot read expenses',()=>assertFails(get(ref(cashier.database(),'data/expenses'))));
  await check('unauthenticated cannot read orders',()=>assertFails(get(ref(anon.database(),'data/orders/order-0'))));
  await check('unauthenticated cannot create orders',()=>assertFails(set(ref(anon.database(),'data/orders/anonymous'),makeOrder('anonymous',['Cuci Kering']))));
  assert.equal(all.length,18);
  console.log('OK: '+passed+' Firebase RTDB emulator checks, including all 18 service workflows.');
}finally{
  await env.cleanup();
}
