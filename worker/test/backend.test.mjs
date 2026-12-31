import {test} from 'node:test';
import assert from 'node:assert/strict';
import {webcrypto} from 'node:crypto';
import {handle} from '../src/index.mjs';
import {resetCachesForTest} from '../src/security.mjs';
globalThis.crypto||=webcrypto;
const textEncoder=new TextEncoder();
const base64url=bytes=>Buffer.from(bytes).toString('base64url');
const jwkKeys=await crypto.subtle.generateKey({name:'RSASSA-PKCS1-v1_5',modulusLength:2048,
  publicExponent:new Uint8Array([1,0,1]),hash:'SHA-256'},true,['sign','verify']);
const pub=await crypto.subtle.exportKey('jwk',jwkKeys.publicKey);
pub.kid='test-google-public';pub.alg='RS256';
const keyBytes=new Uint8Array(await crypto.subtle.exportKey('pkcs8',jwkKeys.privateKey));
const privateKey='-----BEGIN PRIVATE KEY-----\n'+Buffer.from(keyBytes).toString('base64').match(/.{1,64}/g).join('\n')+'\n-----END PRIVATE KEY-----';
const env={ALLOWED_ORIGIN:'https://parentingtangguh-png.github.io',
  FIREBASE_PROJECT_ID:'smartlaundry-5c0cd',
  FIREBASE_DATABASE_URL:'https://smartlaundry-5c0cd-default-rtdb.asia-southeast1.firebasedatabase.app',
  SMART_LAUNDRY_SERVICE_ACCOUNT_JSON:JSON.stringify({
    project_id:'smartlaundry-5c0cd',client_email:'server@smartlaundry-5c0cd.iam.gserviceaccount.com',
    private_key:privateKey})
};
const now=Math.floor(Date.now()/1000);
async function signed(uid,email,role='google.com'){
  const head=base64url(Buffer.from(JSON.stringify({alg:'RS256',kid:pub.kid})));
  const claims=base64url(Buffer.from(JSON.stringify({
    aud:'smartlaundry-5c0cd',iss:'https://securetoken.google.com/smartlaundry-5c0cd',
    sub:uid,email,email_verified:true,iat:now-60,exp:now+3600,
    firebase:{sign_in_provider:role}
  })));
  const data=head+'.'+claims;
  const sig=await crypto.subtle.sign('RSASSA-PKCS1-v1_5',jwkKeys.privateKey,textEncoder.encode(data));
  return data+'.'+base64url(new Uint8Array(sig));
}
const staffToken=await signed('staff-test','staff@example.com');
const ownerToken=await signed('owner-test','owner@example.com');
const data=new Map([
  ['staff/staff-test',{name:'pemdes ngaso',email:'staff@example.com',role:'staff',active:true}],
  ['staff/owner-test',{name:'Ida Ismayani',email:'owner@example.com',role:'owner',active:true}],
  ['data/customers/cust12345',{id:'cust12345',name:'Pelanggan Tes'}],
  ['data/services',{svc12345:{id:'svc12345',name:'Cuci Setrika',price:8000,unit:'kg',active:true}}]
]);
const versions=new Map(),requestLog=[];
const makeJSON=(obj,status=200,headers={})=>new Response(JSON.stringify(obj),{status,headers});
async function fakeFetch(url,init={}){
  if(url.includes('jwk/securetoken'))return makeJSON({keys:[pub]});
  if(url.includes('oauth2.googleapis.com/token'))return makeJSON({access_token:'test-admin',expires_in:3600});
  const path=new URL(url).pathname.slice(1).replace(/\.json$/,'');
  if(!url.startsWith(env.FIREBASE_DATABASE_URL))throw Error('Unexpected endpoint: '+url);
  if(init.headers?.Authorization!=='Bearer test-admin')throw Error('Missing server access token');
  requestLog.push({method:init.method,path,ifMatch:init.headers?.['If-Match']});
  if(init.method==='GET'){
    const present=data.has(path);
    return makeJSON(present?data.get(path):null,200,
      init.headers?.['X-Firebase-ETag']?{'ETag':present?'"'+(versions.get(path)||1)+'"':'null_etag'}:{});
  }
  if(init.method==='PUT'){
    const etag=data.has(path)?'"'+(versions.get(path)||1)+'"':'null_etag';
    if(init.headers?.['If-Match']!==etag)return makeJSON({error:'etag conflict'},412);
    data.set(path,JSON.parse(init.body));
    versions.set(path,(versions.get(path)||1)+1);
    return makeJSON(data.get(path));
  }
  throw Error('Unsupported method '+init.method);
}
async function send(action,data,token=staffToken,origin=env.ALLOWED_ORIGIN){
  const response=await handle(new Request('https://smartlaundry-secure.example.workers.dev/',{
    method:'POST',headers:{'Content-Type':'application/json','Origin':origin,
      'Authorization':'Bearer '+token},body:JSON.stringify({action,data})
  }),env,fakeFetch);
  return {status:response.status,body:await response.json()};
}
const orderId='BL-TEST12345678';
const draft={orderId,actionId:'create-order-1',customerId:'cust12345',
  dueAt:'2027-01-01',items:[{serviceId:'svc12345',qty:5,price:1,name:'Palsu'}],
  discount:0,deliveryFee:0,note:'',initialPaid:0};
test('Spark Worker: authenticated invoice, immutable audit, server price, owner handoff, payments and retries',async()=>{
  resetCachesForTest();
  const created=await send('createOrder',draft);
  assert.equal(created.status,200,JSON.stringify(created.body));
  assert.equal(created.body.data.total,40000);
  const orderPath='data/orders/'+orderId;
  assert.equal(data.get(orderPath).createdByName,'pemdes ngaso');
  assert.equal(data.get(orderPath).items[0].price,8000);
  assert.equal(data.get(orderPath).auditEvents['create-order-1'].actorUid,'staff-test');
  assert.equal(data.get('secureActivity/order_'+orderId+'_create-order-1').actorName,'pemdes ngaso');
  const retry=await send('createOrder',draft);
  assert.equal(retry.status,200);
  assert.equal(data.get(orderPath).revision,1);
  const advanced=await send('advanceOrderStatus',
    {orderId,actionId:'status-owner-1',expectedStatus:'diterima'},ownerToken);
  assert.equal(advanced.status,200);
  assert.equal(data.get(orderPath).history[1].byName,'Ida Ismayani');
  assert.equal(data.get(orderPath).history[1].byUid,'owner-test');
  const x=await send('recordPayment',{orderId,paymentId:'pay-staff-1',amount:30000,method:'Tunai'});
  assert.equal(x.status,200,JSON.stringify(x.body));
  assert.equal(x.body.data.remaining,10000);
  const duplicate=await send('recordPayment',{orderId,paymentId:'pay-staff-1',amount:30000,method:'Tunai'});
  assert.equal(duplicate.status,200);
  assert.equal(duplicate.body.data.remaining,10000);
  const over=await send('recordPayment',{orderId,paymentId:'pay-owner-bad',amount:30000,method:'Tunai'},ownerToken);
  assert.equal(over.status,409);
  assert.equal(data.get(orderPath).payments.length,1);
  const rest=await send('recordPayment',{orderId,paymentId:'pay-owner-ok',amount:10000,method:'Transfer'},ownerToken);
  assert.equal(rest.status,200,JSON.stringify(rest.body));
  assert.equal(rest.body.data.paid,40000);
  assert.equal(data.get(orderPath).payments[0].byUid,'staff-test');
  assert.equal(data.get(orderPath).payments[1].byUid,'owner-test');
  assert.equal(data.get(orderPath).auditEvents['pay-owner-ok'].actorUid,'owner-test');
  assert.equal(data.get('secureActivity/order_'+orderId+'_pay-owner-ok').actorName,'Ida Ismayani');
  assert.equal(data.get('secureActivity/order_'+orderId+'_pay-owner-ok').detail.amount,10000);
  assert.equal(data.get('secureActivity/order_'+orderId+'_pay-owner-ok').detail.method,'Transfer');
  const changed=await send('recordPayment',{orderId,paymentId:'pay-owner-ok',amount:9999,method:'Transfer'},ownerToken);
  assert.equal(changed.status,409);
  const replay=await send('advanceOrderStatus',
    {orderId,actionId:'status-owner-1',expectedStatus:'diterima'},ownerToken);
  assert.equal(replay.status,200);
  assert.equal(data.get(orderPath).revision,4);
  assert.ok(requestLog.some(x=>x.method==='PUT'&&x.ifMatch), 'RTDB CAS must use ETags');
});
test('Spark Worker: forged identities and origin rejected before data write',async()=>{
  const badOrigin=await send('recordPayment',{orderId,paymentId:'pay-hack',amount:1,method:'Tunai'},
    staffToken,'https://attacker.example');
  assert.equal(badOrigin.status,403);
  const badProvider=await send('recordPayment',{orderId,paymentId:'pay-hack',amount:1,method:'Tunai'},
    await signed('staff-test','staff@example.com','password'));
  assert.equal(badProvider.status,503);
  const badSignature=staffToken.slice(0,-2)+'gg';
  const forged=await send('recordPayment',{orderId,paymentId:'pay-hack',amount:1,method:'Tunai'},badSignature);
  assert.equal(forged.status,503);
  assert.equal(data.get('data/orders/'+orderId).payments.length,2);
});
console.log('Cloudflare Workers Free backend regression tests registered.');
