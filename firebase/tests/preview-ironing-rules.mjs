import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {ref,set,serverTimestamp} from 'firebase/database';

// Isolated local emulator only; never connect to the production RTDB.
const env=await initializeTestEnvironment({
  projectId:'demo-smart-laundry-test',
  database:{host:'127.0.0.1',port:9000,rules:readFileSync('firebase/preview-spark.rules.json','utf8')}
});
await env.clearDatabase(); // Isolate fixtures from earlier emulator suites.
const google={email:'rina@example.com',email_verified:true,firebase:{sign_in_provider:'google.com'}};
const staff=env.authenticatedContext('staff-test',google).database();
const history=(status)=>({status,at:'2026-12-31T10:00:00',byUid:'staff-test',byName:'Rina'});
const item=(name)=>({serviceId:'svc1',name,unit:'kg',price:8000,qty:1});
const make=(id,items,status='diterima')=>({
  id,revision:1,createdByUid:'staff-test',createdByName:'Rina',
  updatedByUid:'staff-test',updatedByName:'Rina',updatedAt:1798668000000,
  customerId:'c1',createdAt:'2026-12-31T09:00:00',dueAt:'2027-01-01',
  items,status,history:[history('diterima')],discount:0,deliveryFee:0,note:''
});
const advance=(o,status)=>{
  return {...o,revision:o.revision+1,status,updatedAt:serverTimestamp(),
    history:[...o.history,history(status)]};
};
const seed=async (orders)=>env.withSecurityRulesDisabled(async ctx=>{
  await set(ref(ctx.database(),'staff/staff-test'),{name:'Rina',email:'rina@example.com',role:'staff',active:true});
  await set(ref(ctx.database(),'data/customers/c1'),{id:'c1',name:'Tes'});
  for(const o of orders)await set(ref(ctx.database(),'data/orders/'+o.id),o);
});
let passed=0;
async function expect(label,yes,request){
  await (yes?assertSucceeds(request):assertFails(request));
  console.log((yes?'ALLOW ':'DENY  ')+label);
  passed++;
}
try{
  const iron=make('iron1',[item('Setrika Saja')]);
  const express=make('iron2',[item('Setrika Express')]);
  const normal=make('normal1',[item('Cuci Setrika Reguler')]);
  const mixed=make('mixed1',[item('Setrika Saja'),item('Cuci Kering')]);
  const existing=make('legacy1',[item('Setrika Saja')],'dicuci');
  existing.history.push(history('dicuci'));
  await seed([iron,express,normal,mixed,existing]);
  await expect('Setrika Saja directly Diterima -> Disetrika',true,
    set(ref(staff,'data/orders/iron1'),advance(iron,'disetrika')));
  await expect('Setrika Express directly Diterima -> Disetrika',true,
    set(ref(staff,'data/orders/iron2'),advance(express,'disetrika')));
  await expect('Normal laundry cannot skip wash or dry',false,
    set(ref(staff,'data/orders/normal1'),advance(normal,'disetrika')));
  await expect('Mixed-service order cannot skip wash or dry',false,
    set(ref(staff,'data/orders/mixed1'),advance(mixed,'disetrika')));
  await expect('Even ironing-only cannot jump straight to Selesai',false,
    set(ref(staff,'data/orders/legacy1'),advance(existing,'selesai')));
  await expect('Legacy ironing-only from Dicuci can move directly Disetrika',true,
    set(ref(staff,'data/orders/legacy1'),advance(existing,'disetrika')));
  const ironNow={...advance(iron,'disetrika'),updatedAt:1798668000000};
  await expect('Ironing progression Disetrika -> Siap',true,
    set(ref(staff,'data/orders/iron1'),advance(ironNow,'siap')));
  console.log('PASS '+passed+' isolated Spark preview workflow checks');
}finally{await env.cleanup()}
