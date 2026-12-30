'use strict';
// Smart Laundry: server-authoritative writes. Do not expose service credentials.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {initializeApp}=require('firebase-admin/app');
const {getDatabase}=require('firebase-admin/database');
const core=require('./ledger-core.cjs');

const PROJECT='smartlaundry-5c0cd';
const DB_URL='https://smartlaundry-5c0cd-default-rtdb.asia-southeast1.firebasedatabase.app';
const envProject=process.env.GCLOUD_PROJECT||process.env.GCP_PROJECT;
if(envProject&&envProject!==PROJECT&&!process.env.FIREBASE_DATABASE_EMULATOR_HOST)
  throw Error('Wrong Firebase project: refusing to deploy outside Smart Laundry');
initializeApp({databaseURL:DB_URL});
const db=getDatabase();
const options={region:'asia-southeast1',maxInstances:10,timeoutSeconds:30};
const fail=(e)=>{
  if(e instanceof HttpsError)throw e;
  if(e instanceof core.DomainError)throw new HttpsError(e.code,e.message);
  console.error('Smart Laundry backend operation failed',e);
  throw new HttpsError('internal','Transaksi tidak dapat diproses. Coba kembali dengan ID tindakan yang sama.');
};
const requireActor=async(request)=>{
  const auth=request.auth,token=auth?.token;
  if(!auth||!token?.email||token.email_verified!==true||token.firebase?.sign_in_provider!=='google.com')
    throw new HttpsError('unauthenticated','Masuk memakai akun Google terverifikasi.');
  const snap=await db.ref('staff/'+auth.uid).get();
  const member=snap.val();
  if(!member||member.active!==true||!['owner','staff'].includes(member.role)||
     member.email!==token.email||typeof member.name!=='string')
    throw new HttpsError('permission-denied','Akun Google belum diizinkan atau telah dinonaktifkan.');
  return {uid:auth.uid,name:member.name,role:member.role};
};
const requirePayload=(request)=>{
  if(!request.data||typeof request.data!=='object'||Array.isArray(request.data))
    throw new HttpsError('invalid-argument','Isi permintaan tidak valid.');
  return request.data;
};
// The committed order embeds the authoritative audit event in the SAME RTDB
// transaction. Top-level activity is only an idempotent UI projection; an
// interrupted projection can be repaired on retry with the same operation ID.
async function mirrorActivity(order,ids){
  for(const id of ids){
    const event=order.auditEvents?.[id];
    if(!event)throw Error('Audit record missing after transaction.');
    const key='order_'+order.id+'_'+id;
    const record={actorUid:event.actorUid,actorName:event.actorName,entity:'orders',
      targetId:order.id,action:event.action,at:event.at};
    await db.ref('secureActivity/'+key).transaction(v=>v===null?record:undefined,undefined,false);
  }
}
async function transact(id,operation,ids){
  const ref=db.ref('data/orders/'+id);
  // Prime RTDB's local cache: the initial transaction callback may otherwise
  // receive null for an existing order and abort a valid status/payment write.
  await ref.get();
  let fault=null;
  const result=await ref.transaction(current=>{
    try{
      fault=null;
      return operation(current);
    }catch(error){
      fault=error;
      return undefined;
    }
  },undefined,false);
  if(!result.committed){
    if(fault)throw fault;
    throw new HttpsError('aborted','Transaksi dibatalkan. Muat ulang status pesanan.');
  }
  const value=result.snapshot.val();
  await mirrorActivity(value,ids);
  return {id:value.id,revision:value.revision,status:value.status,total:core.total(value),
    paid:core.paid(value),remaining:core.total(value)-core.paid(value)};
}
exports.createOrder=onCall(options,async request=>{
  try{
    const input=requirePayload(request),actor=await requireActor(request);
    const id=core.validId(input.orderId)?input.orderId:null;
    if(!id)throw new HttpsError('invalid-argument','Nomor pesanan tidak valid.');
    if(!core.validId(input.customerId))throw new HttpsError('invalid-argument','ID pelanggan tidak valid.');
    const [customer,services]=await Promise.all([
      db.ref('data/customers/'+String(input.customerId||'')).get(),
      db.ref('data/services').get()
    ]);
    const timestamp=Date.now();
    const ids=[input.actionId];
    if(input.initialPaid>0)ids.push(input.initialPaymentId);
    return await transact(id,old=>core.createOrder(old,input,actor,services.val()||{},
      customer.exists()&&!customer.child('deleted').val(),timestamp),ids);
  }catch(e){return fail(e)}
});
exports.advanceOrderStatus=onCall(options,async request=>{
  try{
    const input=requirePayload(request),actor=await requireActor(request);
    if(!core.validId(input.orderId))throw new HttpsError('invalid-argument','Nomor pesanan tidak valid.');
    const timestamp=Date.now();
    return await transact(input.orderId,old=>core.advanceOrderStatus(old,input,actor,timestamp),
      [input.actionId]);
  }catch(e){return fail(e)}
});
exports.recordPayment=onCall(options,async request=>{
  try{
    const input=requirePayload(request),actor=await requireActor(request);
    if(!core.validId(input.orderId))throw new HttpsError('invalid-argument','Nomor pesanan tidak valid.');
    const timestamp=Date.now();
    return await transact(input.orderId,old=>core.recordPayment(old,input,actor,timestamp),
      [input.paymentId]);
  }catch(e){return fail(e)}
});
