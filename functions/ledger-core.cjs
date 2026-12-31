'use strict';
// Server-only Smart Laundry domain. Never trust client prices, actor names,
// paid totals, status transitions, or timestamps.
const STATUS=['diterima','dicuci','dikeringkan','disetrika','siap','selesai'];
const METHODS=['Tunai','Transfer','QRIS (manual)'];
// Explicit work steps for every built-in service. Unknown historical names
// retain the full workflow; mixed invoices require the union of all steps.
const WORKFLOW_BY_SERVICE={
  'Cuci Setrika Reguler':'washDryIron','Cuci Setrika Express':'washDryIron',
  'Cuci Kering':'washDry','Cuci Kering Lipat':'washDry',
  'Cuci Basah':'washOnly',
  'Setrika Saja':'ironOnly','Setrika Express':'ironOnly',
  'Cuci Sprei':'washDry','Cuci Selimut':'washDry','Cuci Bed Cover':'washDry',
  'Cuci Bantal':'washDry','Cuci Boneka':'cleanDry','Cuci Gorden':'washDry',
  'Cuci Sepatu':'cleanDry','Cuci Tas':'cleanDry','Cuci Helm':'cleanDry',
  'Cuci Karpet':'washDry','Dry Clean Jas':'dryClean'
};
const STAGES_BY_WORKFLOW={
  washDryIron:['dicuci','dikeringkan','disetrika'],
  washDry:['dicuci','dikeringkan'],
  washOnly:['dicuci'],
  ironOnly:['disetrika'],
  cleanDry:['dicuci','dikeringkan'],
  dryClean:['dicuci','dikeringkan']
};
const workStagesFor=o=>{
  const items=Array.isArray(o?.items)?o.items:Object.values(o?.items||{});
  if(!items.length)return [...STATUS];
  const needed=new Set(items.flatMap(item=>STAGES_BY_WORKFLOW[WORKFLOW_BY_SERVICE[String(item.name||'').trim()]||'washDryIron']));
  return ['diterima',...['dicuci','dikeringkan','disetrika'].filter(stage=>needed.has(stage)),'siap','selesai'];
};
const isIroningOnlyOrder=o=>workStagesFor(o).join(',')==='diterima,disetrika,siap,selesai';
const nextOrderStatus=o=>{
  const from=STATUS.indexOf(o.status);
  if(from<0||from===STATUS.length-1)return null;
  return workStagesFor(o).find(stage=>STATUS.indexOf(stage)>from)||null;
};
class DomainError extends Error {
  constructor(code,message){super(message);this.code=code;this.name='DomainError'}
}
const reject=(message,code='invalid-argument')=>{throw new DomainError(code,message)};
const validId=(id)=>typeof id==='string'&&/^[A-Za-z0-9_-]{8,120}$/.test(id);
const requiredId=(id,label)=>{if(!validId(id))reject(label+' tidak valid.');return id};
const amount=(n,name,max=1000000000)=>{
  if(!Number.isSafeInteger(n)||n<0||n>max)reject(name+' harus bilangan bulat yang valid.');
  return n;
};
const values=(v)=>Array.isArray(v)?v:Object.values(v||{});
const total=(order)=>{
  if(!Number.isSafeInteger(order.discount)||order.discount<0||
     !Number.isSafeInteger(order.deliveryFee)||order.deliveryFee<0)
    reject('Nilai keuangan pesanan historis tidak valid.','failed-precondition');
  const subtotal=values(order.items).reduce((sum,it)=>{
    if(!Number.isSafeInteger(it.price)||it.price<=0||!Number.isFinite(it.qty)||it.qty<=0)
      reject('Rincian harga historis tidak valid.','failed-precondition');
    return sum+Math.round(it.price*it.qty);
  },0);
  const value=subtotal-order.discount+order.deliveryFee;
  if(!Number.isSafeInteger(value)||value<0||value>1000000000)
    reject('Total pesanan tidak valid.','failed-precondition');
  return value;
};
const paid=(order)=>{
  const value=values(order.payments).reduce((sum,p)=>{
    if(!Number.isSafeInteger(p.amount)||p.amount<=0)
      reject('Riwayat pembayaran lama tidak valid.','failed-precondition');
    return sum+p.amount;
  },0);
  if(!Number.isSafeInteger(value)||value<0)reject('Akumulasi pembayaran tidak valid.','failed-precondition');
  return value;
};
const copy=v=>JSON.parse(JSON.stringify(v));
// POS dashboard groups by the YYYY-MM-DD prefix in the laundry's WIB timezone.
const jakartaStamp=ms=>new Date(ms+7*60*60*1000).toISOString().slice(0,19)+'+07:00';
const ensureActor=(actor)=>{
  if(!actor||!validId(actor.uid)||typeof actor.name!=='string'||!actor.name.trim()||
     !['owner','staff'].includes(actor.role))reject('Akun Google tidak memiliki izin aktif.','permission-denied');
};
const audit=(orderId,actionId,action,actor,at,detail)=>({
  id:actionId,entity:'orders',targetId:orderId,action,
  actorUid:actor.uid,actorName:actor.name,at,detail
});
const eventEntry=(order,event)=>{
  order.auditEvents=order.auditEvents||{};
  order.auditEvents[event.id]=event;
  order.updatedByUid=event.actorUid;
  order.updatedByName=event.actorName;
  order.updatedAt=event.at;
};
function sameAction(order,actionId,action,uid){
  const prev=order?.auditEvents?.[actionId];
  if(!prev)return false;
  if(prev.action!==action||prev.actorUid!==uid)
    reject('ID permintaan sudah dipakai untuk tindakan lain.','already-exists');
  return true;
}
function createOrder(current,input,actor,services,customerExists,at){
  ensureActor(actor);
  const id=requiredId(input.orderId,'Nomor pesanan'),actionId=requiredId(input.actionId,'ID tindakan');
  if(current){
    if(sameAction(current,actionId,'tambah',actor.uid))return current;
    reject('Nomor pesanan sudah terpakai.','already-exists');
  }
  if(typeof input.customerId!=='string'||!validId(input.customerId)||!customerExists)
    reject('Pelanggan tidak tersedia.');
  if(typeof input.dueAt!=='string'||!/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(input.dueAt)||
    !Number.isFinite(Date.parse(input.dueAt+'T12:00:00Z')))reject('Tanggal selesai tidak valid.');
  if(!Array.isArray(input.items)||input.items.length<1||input.items.length>40)
    reject('Pesanan harus mempunyai 1–40 layanan.');
  const items=input.items.map(it=>{
    if(!it||!validId(it.serviceId))reject('ID layanan tidak valid.');
    const service=services[it.serviceId];
    if(!service||service.active!==true||!Number.isSafeInteger(service.price)||service.price<=0||
       typeof service.name!=='string'||typeof service.unit!=='string')reject('Layanan/harga sudah berubah. Muat ulang.');
    if(typeof it.qty!=='number'||!Number.isFinite(it.qty)||it.qty<=0||it.qty>10000||
       Math.round(it.qty*1000)!==it.qty*1000)reject('Jumlah cucian harus positif dengan maksimal tiga desimal.');
    return {serviceId:it.serviceId,name:service.name,unit:service.unit,price:service.price,qty:it.qty};
  });
  const discount=amount(input.discount,'Diskon');
  const deliveryFee=amount(input.deliveryFee,'Ongkos antar');
  const subtotal=items.reduce((n,it)=>n+Math.round(it.price*it.qty),0);
  if(discount>subtotal)reject('Diskon melebihi subtotal.');
  if(subtotal-discount+deliveryFee>1000000000)reject('Total pesanan terlalu besar.');
  if(typeof input.note!=='string'||input.note.length>1000)reject('Catatan terlalu panjang.');
  const createdAt=jakartaStamp(at);
  const order={id,customerId:input.customerId,createdAt,dueAt:input.dueAt,items,
    discount,deliveryFee,note:input.note,status:'diterima',revision:1,
    createdByUid:actor.uid,createdByName:actor.name,history:[{status:'diterima',at:createdAt,byUid:actor.uid,byName:actor.name}],
    payments:[]};
  const initialPaid=amount(input.initialPaid,'Pembayaran awal');
  if(initialPaid>0){
    const paymentId=requiredId(input.initialPaymentId,'ID pembayaran awal');
    if(paymentId===actionId)reject('ID pembayaran dan pembuatan harus berbeda.');
    if(!METHODS.includes(input.method))reject('Metode pembayaran tidak dikenali.');
    if(initialPaid>total(order))reject('Pembayaran melebihi tagihan.');
    order.payments.push({id:paymentId,amount:initialPaid,method:input.method,
      at:createdAt,byUid:actor.uid,byName:actor.name});
  }
  eventEntry(order,audit(id,actionId,'tambah',actor,at,{status:'diterima',initialPaid}));
  if(initialPaid>0){
    eventEntry(order,audit(id,input.initialPaymentId,'pembayaran',actor,at,
      {paymentId:input.initialPaymentId,amount:initialPaid,method:input.method,initial:true}));
  }
  return order;
}
function advanceOrderStatus(current,input,actor,at){
  ensureActor(actor);
  if(!current||current.deleted)reject('Pesanan tidak ditemukan.','not-found');
  const actionId=requiredId(input.actionId,'ID tindakan');
  if(sameAction(current,actionId,'status',actor.uid))return current;
  const status=nextOrderStatus(current);
  if(!status)reject('Status pesanan tidak dapat dilanjutkan.','failed-precondition');
  if(input.expectedStatus!==current.status)reject('Status telah berubah di perangkat lain.','failed-precondition');
  const order=copy(current),stamp=jakartaStamp(at);
  order.status=status;
  order.history=values(order.history).concat([{id:actionId,status,at:stamp,byUid:actor.uid,byName:actor.name}]);
  order.revision=current.revision+1;
  eventEntry(order,audit(order.id,actionId,'status',actor,at,{from:current.status,to:status}));
  return order;
}
function recordPayment(current,input,actor,at){
  ensureActor(actor);
  if(!current||current.deleted)reject('Pesanan tidak ditemukan.','not-found');
  const paymentId=requiredId(input.paymentId,'ID pembayaran');
  if(!METHODS.includes(input.method))reject('Metode pembayaran tidak dikenali.');
  const sum=amount(input.amount,'Nominal pembayaran');
  if(sum===0)reject('Pembayaran harus lebih dari nol.');
  const existing=values(current.payments).find(p=>p.id===paymentId);
  if(existing){
    // Do not silently certify a legacy client-written payment as a backend
    // payment by accepting an idempotency retry for a missing server audit.
    if(existing.amount===sum&&existing.method===input.method&&existing.byUid===actor.uid&&
       current.auditEvents?.[paymentId]?.action==='pembayaran'&&
       current.auditEvents[paymentId].actorUid===actor.uid)return current;
    reject('ID pembayaran sudah digunakan atau berasal dari catatan lama.','already-exists');
  }
  const actionId=paymentId;
  if(current.auditEvents?.[actionId])reject('ID pembayaran bertabrakan dengan riwayat.','already-exists');
  if(sum>total(current)-paid(current))reject('Nominal melebihi sisa tagihan.','failed-precondition');
  const order=copy(current);
  order.payments=values(order.payments).concat([{id:paymentId,amount:sum,method:input.method,
    at:jakartaStamp(at),byUid:actor.uid,byName:actor.name}]);
  order.revision=current.revision+1;
  eventEntry(order,audit(order.id,actionId,'pembayaran',actor,at,{paymentId,amount:sum,method:input.method}));
  return order;
}
module.exports={STATUS,METHODS,DomainError,validId,total,paid,isIroningOnlyOrder,nextOrderStatus,workStagesFor,WORKFLOW_BY_SERVICE,STAGES_BY_WORKFLOW,createOrder,advanceOrderStatus,recordPayment};
