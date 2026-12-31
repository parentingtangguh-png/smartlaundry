import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertFails, assertSucceeds} from '@firebase/rules-unit-testing';
import {ref, get, set, update, serverTimestamp} from 'firebase/database';

// Runs ONLY against a local Firebase Database emulator, never a live project.
const env=await initializeTestEnvironment({
  projectId:'demo-smart-laundry-test',
  database:{host:'127.0.0.1',port:9000,rules:readFileSync('firebase/database.rules.json','utf8')}
});
let count=0;
const t=async(label,pass,promise)=>{
  await (pass?assertSucceeds(promise):assertFails(promise));
  count++;
  console.log((pass?'ALLOW':'DENY ')+' '+label);
};
const anon=env.unauthenticatedContext().database();
const google=(email)=>({email,email_verified:true,firebase:{sign_in_provider:'google.com'}});
const outsider=env.authenticatedContext('outsider-test',google('guest@example.com')).database();
const disabled=env.authenticatedContext('disabled-test',google('disabled@example.com')).database();
const staff=env.authenticatedContext('staff-test',google('rina@example.com')).database();
const owner=env.authenticatedContext('owner-test',google('owner@example.com')).database();
const anonymousOwner=env.authenticatedContext('owner-test',{firebase:{sign_in_provider:'anonymous'}}).database();
const unverifiedOwner=env.authenticatedContext('owner-test',{...google('owner@example.com'),email_verified:false}).database();
const mismatchedOwner=env.authenticatedContext('owner-test',google('other@example.com')).database();
const clock=()=>serverTimestamp();
const audit=(uid,name,id)=>({
  id,revision:1,createdByUid:uid,createdByName:name,
  updatedByUid:uid,updatedByName:name,updatedAt:clock()
});
const item=()=>({serviceId:'svc1',name:'Cuci Kering',unit:'kg',price:7000,qty:2});
const order=()=>({
  ...audit('staff-test','Rina','ord1'),
  customerId:'c1',createdAt:'2026-12-30T08:00:00',dueAt:'2027-01-01',
  items:[item()],status:'diterima',discount:0,deliveryFee:0,
  history:[{status:'diterima',at:'2026-12-30T08:00:00',byUid:'staff-test',byName:'Rina'}],
  payments:[]
});
try{
  await env.withSecurityRulesDisabled(async(ctx)=>{
    await set(ref(ctx.database(),'staff'),{
      'owner-test':{name:'Owner Laundry',email:'owner@example.com',role:'owner',active:true},
      'staff-test':{name:'Rina',email:'rina@example.com',role:'staff',active:true},
      'disabled-test':{name:'Diblokir',email:'disabled@example.com',role:'staff',active:false}
    });
    await set(ref(ctx.database(),'requests/new-staff'),{name:'Dani',email:'dani@example.com',createdAt:1798590200000});
  });
  await t('public cannot read transactions',false,get(ref(anon,'data')));
  await t('former anonymous owner cannot read transactions',false,get(ref(anonymousOwner,'data')));
  await t('unverified Google cannot read transactions',false,get(ref(unverifiedOwner,'data')));
  await t('Google account with wrong email cannot impersonate owner',false,get(ref(mismatchedOwner,'data')));
  await t('unapproved cannot read transactions',false,get(ref(outsider,'data')));
  await t('disabled member cannot read transactions',false,get(ref(disabled,'data')));
  await t('staff cannot read complete business root including expenses',false,get(ref(staff,'data')));
  await t('staff can read operational order records',true,get(ref(staff,'data/orders')));
  await t('staff can read customers',true,get(ref(staff,'data/customers')));
  await t('staff can read services and current prices',true,get(ref(staff,'data/services')));
  await t('staff can read receipt settings',true,get(ref(staff,'data/settings')));
  await t('staff cannot read owner-only expenses',false,get(ref(staff,'data/expenses')));
  await t('staff cannot read individual expense',false,get(ref(staff,'data/expenses/e1')));
  await t('owner can read shared transactions',true,get(ref(owner,'data')));
  await t('staff cannot read all staff identities',false,get(ref(staff,'staff')));
  await t('staff can read their own membership',true,get(ref(staff,'staff/staff-test')));
  await t('unapproved cannot edit owner permission',false,set(ref(outsider,'staff/owner-test'),{name:'Attacker',role:'owner',active:true}));
  await t('staff cannot promote self to owner',false,set(ref(staff,'staff/staff-test'),{name:'Rina',email:'rina@example.com',role:'owner',active:true}));
  await t('owner cannot grant another owner through web client',false,set(ref(owner,'staff/new-owner'),{name:'Other Owner',email:'other@example.com',role:'owner',active:true}));
  await t('owner can approve a staff account',true,set(ref(owner,'staff/new-staff'),{name:'Dani',email:'dani@example.com',role:'staff',active:true}));
  await t('outsider may request only own approval',true,set(ref(outsider,'requests/outsider-test'),{name:'Guest Person',email:'guest@example.com',createdAt:clock()}));
  await t('outsider cannot request access for another Google email',false,set(ref(outsider,'requests/outsider-test'),{name:'Guest Person',email:'fake@example.com',createdAt:clock()}));
  await t('outsider cannot forge other approval request',false,set(ref(outsider,'requests/not-me'),{name:'Guest Person',email:'guest@example.com',createdAt:clock()}));
  await t('outsider cannot write shared transactions',false,set(ref(outsider,'data/customers/c2'),{name:'Bad entry'}));

  const validService={...audit('owner-test','Owner Laundry','svc1'),name:'Cuci Kering',unit:'kg',price:7000,duration:24,desc:'Cuci tanpa setrika',active:true};
  await t('staff cannot define service prices',false,set(ref(staff,'data/services/svc2'),validService));
  await t('owner can define service prices',true,set(ref(owner,'data/services/svc1'),validService));
  await t('owner cannot save a negative price',false,set(ref(owner,'data/services/svc3'),{...validService,id:'svc3',price:-7000}));
  await t('staff can add valid customer',true,set(ref(staff,'data/customers/c1'),{...audit('staff-test','Rina','c1'),name:'Pelanggan Uji',phone:'',address:''}));
  await t('staff cannot add nameless customer',false,set(ref(staff,'data/customers/c2'),{...audit('staff-test','Rina','c2'),phone:'',address:''}));
  await t('staff cannot add structurally incomplete order',false,set(ref(staff,'data/orders/ord2'),audit('staff-test','Rina','ord2')));
  await t('staff cannot add order with negative discount',false,set(ref(staff,'data/orders/ord1'),{...order(),discount:-100}));
  await t('staff cannot inflate order item price',false,set(ref(staff,'data/orders/forged-price'),{...order(),id:'forged-price',items:[{...item(),price:700000}]}));
  await t('staff cannot forge a service name or unit',false,set(ref(staff,'data/orders/forged-name'),{...order(),id:'forged-name',items:[{...item(),name:'VIP palsu'}]}));
  await t('staff cannot create order already marked finished',false,set(ref(staff,'data/orders/skip-state'),{...order(),id:'skip-state',status:'selesai'}));
  await t('staff cannot directly create a complete order',false,set(ref(staff,'data/orders/ord1'),order()));
  // Seed a legitimate pre-existing server-owned order (including a historical
  // payment) for all subsequent unauthorized modification tests.
  await env.withSecurityRulesDisabled(async ctx=>{
    await set(ref(ctx.database(),'data/orders/ord1'),{
      ...order(),payments:[{id:'legacy-pay',amount:5000,method:'Tunai',
        at:'2026-12-30T08:00:30',byUid:'staff-test',byName:'Rina'}]
    });
  });
  await t('staff cannot read protected server audit',false,get(ref(staff,'secureActivity')));
  await t('owner can read protected server audit',true,get(ref(owner,'secureActivity')));
  await t('owner cannot write protected server audit',false,set(ref(owner,'secureActivity/fake'),{
    actorUid:'owner-test',actorName:'Owner Laundry',entity:'orders',action:'pembayaran',targetId:'ord1',at:clock()
  }));
  // Replicate the exact client operation: a staff member writes a fresh
  // order and audit event together via a multi-location root update.
  const rootOrder={
    ...order(),id:'BL-20261230-TCLIENT',
    items:[item(),{...item(),qty:10}],
    history:[{status:'diterima',at:'2026-12-30T22:08:00',byUid:'staff-test',byName:'Rina'}],
  };
  await t('staff root multi-path write: new order + activity is blocked',false,update(ref(staff),{
    'data/orders/BL-20261230-TCLIENT':rootOrder,
    'activity/client-order-test':{
      actorUid:'staff-test',actorName:'Rina',entity:'orders',
      targetId:'BL-20261230-TCLIENT',action:'tambah',at:clock()
    }
  }));
  await t('staff cannot reuse an old revision',false,update(ref(staff,'data/orders/ord1'),{status:'dicuci',updatedAt:clock()}));
  await t('staff cannot record negative payment',false,update(ref(staff,'data/orders/ord1'),{
    revision:2,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',
    'payments/0':{id:'pay-bad',amount:-100,method:'Tunai',at:'2026-12-30T08:01:00',byUid:'staff-test',byName:'Rina'}
  }));
  await t('staff cannot append valid-looking payment directly',false,update(ref(staff,'data/orders/ord1'),{
    revision:2,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',
    'payments/0':{id:'pay-1',amount:5000,method:'Tunai',at:'2026-12-30T08:01:00',byUid:'staff-test',byName:'Rina'}
  }));
  await t('staff cannot rewrite order discount to hide revenue',false,update(ref(staff,'data/orders/ord1'),{
    revision:3,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',discount:14000
  }));
  await t('staff cannot rewrite accepted item quantity',false,update(ref(staff,'data/orders/ord1'),{
    revision:3,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina','items/0/qty':1
  }));
  await t('staff cannot jump status directly to finished',false,update(ref(staff,'data/orders/ord1'),{
    revision:3,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',status:'selesai',
    'history/1':{status:'selesai',at:'2026-12-30T08:02:00',byUid:'staff-test',byName:'Rina'}
  }));
  await t('staff cannot spoof previous history attribution',false,update(ref(staff,'data/orders/ord1'),{
    revision:3,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina','history/0/byName':'Other Cashier'
  }));
  await t('staff cannot advance status directly',false,update(ref(staff,'data/orders/ord1'),{
    revision:3,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',status:'dicuci',
    'history/1':{status:'dicuci',at:'2026-12-30T08:02:00',byUid:'staff-test',byName:'Rina'}
  }));
  // Both roles must use Cloud Functions; the Auth token alone cannot alter
  // orders or forge an order-related audit event in Firebase RTDB.
  await t('owner cannot directly change status of staff-created order',false,update(ref(owner,'data/orders/ord1'),{
    revision:2,updatedAt:clock(),updatedByUid:'owner-test',updatedByName:'Owner Laundry',
    status:'dicuci','history/1':{status:'dicuci',at:'2026-12-30T08:02:00',byUid:'owner-test',byName:'Owner Laundry'}
  }));
  await t('staff cannot forge an owner audit event',false,set(ref(staff,'activity/forged-owner-actor'),{
    actorUid:'owner-test',actorName:'Owner Laundry',entity:'orders',targetId:'ord1',action:'status',at:clock()
  }));
  await t('owner cannot forge their own order payment audit event',false,set(ref(owner,'activity/forged-payment'),{
    actorUid:'owner-test',actorName:'Owner Laundry',entity:'orders',targetId:'ord1',action:'pembayaran',at:clock()
  }));
  await t('staff cannot delete an existing payment',false,set(ref(staff,'data/orders/ord1/payments/0'),null));
  await t('owner cannot delete or overwrite an entire existing order',false,set(ref(owner,'data/orders/ord1'),null));
  await t('owner cannot inject a paid order directly',false,set(ref(owner,'data/orders/injected'),{
    ...order(),id:'injected',updatedByUid:'owner-test',updatedByName:'Owner Laundry'
  }));
  await t('staff can still read a staff-created order',true,get(ref(staff,'data/orders/ord1')));
  await t('owner can still read the same order',true,get(ref(owner,'data/orders/ord1')));
  await t('staff cannot rewind completed stage',false,update(ref(staff,'data/orders/ord1'),{
    revision:4,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',status:'diterima',
    'history/2':{status:'diterima',at:'2026-12-30T08:03:00',byUid:'staff-test',byName:'Rina'}
  }));
  await t('staff cannot rewrite recorded payment amount',false,update(ref(staff,'data/orders/ord1'),{
    revision:4,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina','payments/0/amount':100
  }));
  await t('staff cannot remove all recorded payments',false,update(ref(staff,'data/orders/ord1'),{
    revision:4,updatedAt:clock(),updatedByUid:'staff-test',updatedByName:'Rina',payments:null
  }));
  await t('staff cannot record expenses',false,set(ref(staff,'data/expenses/e1'),{...audit('staff-test','Rina','e1'),name:'Bensin',category:'Transportasi',date:'2026-12-30',amount:20000}));
  await t('owner can record a valid expense',true,set(ref(owner,'data/expenses/e1'),{...audit('owner-test','Owner Laundry','e1'),name:'Bensin',category:'Transportasi',date:'2026-12-30',amount:20000}));
  await t('owner cannot record a negative expense',false,set(ref(owner,'data/expenses/e2'),{...audit('owner-test','Owner Laundry','e2'),name:'Bensin',category:'Transportasi',date:'2026-12-30',amount:-20000}));
  console.log('Passed '+count+' isolated RTDB security rule checks.');
}finally{await env.cleanup()}
