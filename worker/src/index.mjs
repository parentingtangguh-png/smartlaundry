// Smart Laundry — Spark-compatible backend hosted on Cloudflare Workers Free.
// Firebase RTDB remains on Spark. No Firebase Cloud Functions or Blaze billing.
import ledger from '../../functions/ledger-core.cjs';
import {verifyIdToken,serviceAccessToken} from './security.mjs';

const actionFns={
  createOrder:ledger.createOrder,
  advanceOrderStatus:ledger.advanceOrderStatus,
  recordPayment:ledger.recordPayment
};
const err=(code,message)=>Object.assign(new Error(message),{code});
const dataReply=(data,code=200,origin='')=>new Response(JSON.stringify(data),{
  status:code,headers:{
    'Content-Type':'application/json; charset=utf-8',
    'Cache-Control':'no-store','X-Content-Type-Options':'nosniff',
    'Access-Control-Allow-Origin':origin,
    'Access-Control-Allow-Headers':'Authorization, Content-Type',
    'Access-Control-Allow-Methods':'POST, OPTIONS, GET','Vary':'Origin'
  }
});
function urlOf(env,path){
  const base=String(env.FIREBASE_DATABASE_URL||'');
  if(!/^https:\/\/[a-z0-9.-]+\.firebasedatabase\.app$/.test(base))
    throw err('unavailable','Database server belum dikonfigurasi.');
  return base+'/'+path+'.json';
}
async function dbGet(env,fetcher,token,path,etag=false){
  const response=await fetcher(urlOf(env,path),{method:'GET',headers:{
    'Authorization':'Bearer '+token,
    ...(etag?{'X-Firebase-ETag':'true'}:{})
  }});
  if(!response.ok)throw err('unavailable','Database Firebase tidak dapat dibaca.');
  const value=await response.json();
  const currentEtag=etag?response.headers.get('ETag'):null;
  if(etag&&!currentEtag)throw err('unavailable','Database tidak mengembalikan ETag untuk transaksi aman.');
  return {value,etag:currentEtag};
}
async function dbCompareAndSet(env,fetcher,token,path,etag,value){
  const response=await fetcher(urlOf(env,path),{method:'PUT',
    headers:{'Authorization':'Bearer '+token,'Content-Type':'application/json',
      'If-Match':etag},body:JSON.stringify(value)});
  if(response.status===412)return false;
  if(!response.ok)throw err('unavailable','Database menolak penyimpanan.');
  return true;
}
async function auditProjection(env,fetcher,token,order,ids){
  for(const id of ids){
    const e=order.auditEvents?.[id];
    if(!e||e.actorUid==null)throw err('internal','Riwayat audit utama tidak ditemukan.');
    const path='secureActivity/order_'+order.id+'_'+id;
    const item={actorUid:e.actorUid,actorName:e.actorName,entity:'orders',
      targetId:order.id,action:e.action,at:e.at};
    const created=await dbCompareAndSet(env,fetcher,token,path,'null_etag',item);
    if(!created){
      const prior=(await dbGet(env,fetcher,token,path)).value;
      if(JSON.stringify(prior)!==JSON.stringify(item))
        throw err('internal','ID audit sudah digunakan untuk data berbeda.');
    }
  }
}
async function authorize(env,fetcher,header){
  const match=/^Bearer ([A-Za-z0-9_.-]+)$/.exec(header||'');
  if(!match)throw err('unauthenticated','Token akun Google tidak ditemukan.');
  const project=env.FIREBASE_PROJECT_ID;
  if(project!=='smartlaundry-5c0cd')throw err('unavailable','Project Firebase tidak sesuai.');
  let verified;
  try{verified=await verifyIdToken(match[1],project,fetcher);}
  catch{throw err('unauthenticated','Identitas Google tidak sah atau sesi sudah kedaluwarsa.');}
  const token=await serviceAccessToken(env.SMART_LAUNDRY_SERVICE_ACCOUNT_JSON,fetcher);
  const person=(await dbGet(env,fetcher,token,'staff/'+verified.uid)).value;
  if(!person||person.active!==true||!['owner','staff'].includes(person.role)||
      person.email!==verified.email||typeof person.name!=='string'||!person.name.trim())
    throw err('permission-denied','Akun tidak aktif atau belum disetujui Owner.');
  return {token,actor:{uid:verified.uid,name:person.name,role:person.role}};
}
async function processOperation(env,fetcher,action,payload,token,actor){
  const orderId=payload?.orderId;
  if(!ledger.validId(orderId))throw err('invalid-argument','Nomor pesanan tidak valid.');
  let services={},customerExists=false;
  if(action==='createOrder'){
    if(!ledger.validId(payload.customerId))throw err('invalid-argument','ID pelanggan tidak valid.');
    const [customer,catalog]=await Promise.all([
      dbGet(env,fetcher,token,'data/customers/'+payload.customerId),
      dbGet(env,fetcher,token,'data/services')
    ]);
    customerExists=Boolean(customer.value&&!customer.value.deleted);
    services=catalog.value||{};
  }
  const ids=action==='createOrder'?
    [payload.actionId,...(payload.initialPaid>0?[payload.initialPaymentId]:[])]:
    [action==='recordPayment'?payload.paymentId:payload.actionId];
  let order=null;
  const record='data/orders/'+orderId;
  // ETag compare-and-set is the RTDB REST equivalent of a server transaction:
  // competing cashiers cannot both commit against the same invoice revision.
  for(let tries=0;tries<6;tries++){
    const {value:old,etag}=await dbGet(env,fetcher,token,record,true);
    const now=Date.now();
    const candidate=action==='createOrder'
      ?ledger.createOrder(old,payload,actor,services,customerExists,now)
      :action==='advanceOrderStatus'
        ?ledger.advanceOrderStatus(old,payload,actor,now)
        :ledger.recordPayment(old,payload,actor,now);
    if(candidate===old){order=old;break;}
    if(await dbCompareAndSet(env,fetcher,token,record,etag,candidate)){
      order=candidate;break;
    }
  }
  if(!order)throw err('aborted','Ada transaksi bersamaan. Ulangi dengan ID permintaan yang sama.');
  await auditProjection(env,fetcher,token,order,ids);
  return {id:order.id,revision:order.revision,status:order.status,
    total:ledger.total(order),paid:ledger.paid(order),
    remaining:ledger.total(order)-ledger.paid(order)};
}
export async function handle(request,env,fetcher=fetch){
  const allowed=env.ALLOWED_ORIGIN||'https://parentingtangguh-png.github.io';
  const origin=request.headers.get('Origin');
  if(origin!==allowed)return dataReply({error:'Origin tidak diizinkan.'},403,'');
  if(request.method==='OPTIONS')return new Response(null,{status:204,headers:{
    'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Headers':'Authorization, Content-Type',
    'Access-Control-Allow-Methods':'POST, OPTIONS, GET','Access-Control-Max-Age':'600','Vary':'Origin'
  }});
  if(request.method==='GET'&&new URL(request.url).pathname==='/health')
    return dataReply({ok:true,mode:'Spark + Workers Free'},200,origin);
  if(request.method!=='POST')return dataReply({error:'Metode tidak didukung.'},405,origin);
  try{
    if(!request.headers.get('content-type')?.toLowerCase().startsWith('application/json'))
      throw err('invalid-argument','Gunakan JSON.');
    const bodyText=await request.text();
    if(bodyText.length>32768)throw err('invalid-argument','Ukuran permintaan terlalu besar.');
    let body;
    try{body=JSON.parse(bodyText)}catch{throw err('invalid-argument','JSON tidak valid.')}
    if(!body||!actionFns[body.action]||!body.data||typeof body.data!=='object'||
      Array.isArray(body.data))throw err('invalid-argument','Perintah tidak dikenal.');
    const {actor,token}=await authorize(env,fetcher,request.headers.get('Authorization'));
    const result=await processOperation(env,fetcher,body.action,body.data,token,actor);
    return dataReply({data:result},200,origin);
  }catch(e){
    const code=e?.code||'unavailable';
    const status={
      'invalid-argument':400,'unauthenticated':401,'permission-denied':403,
      'not-found':404,'already-exists':409,'failed-precondition':409,
      'aborted':409,'unavailable':503,'internal':500
    }[code]||503;
    if(status>=500)console.error('Smart Laundry backend error:',code,String(e.message).slice(0,200));
    return dataReply({error:status>=500?'Server belum dapat memproses transaksi. Coba lagi dengan ID sama.':e.message,code},status,origin);
  }
}
export default {fetch(request,env){return handle(request,env,fetch);}};
