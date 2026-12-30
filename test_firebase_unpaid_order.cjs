// Regression: Firebase Realtime Database omits properties whose value is an empty array.
// A new, unpaid order therefore arrives without "payments". Detail and payment entry
// must still work. This test runs in Node, with a mock UI and no Firebase credentials.
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const listeners=new Map(),nodes=new Map();
const node=id=>{
  if(!nodes.has(id))nodes.set(id,{innerHTML:'',style:{},className:''});
  return nodes.get(id);
};
const order={
  id:'BL-TEST-UNPAID',customerId:'c1',createdAt:'2026-12-30T10:00:00',
  dueAt:'2027-01-01',status:'selesai',
  items:[{name:'Cuci Setrika Reguler',unit:'kg',price:12000,qty:8}],
  history:[{status:'selesai',at:'2026-12-30T12:00:00'}],
  discount:0,deliveryFee:0,createdByName:'Ida Ismayani',updatedByName:'Ida Ismayani'
  // Intentionally no payments. RTDB strips [] on writes.
};
let saved=null;
const bridge={
  ready:true,blocked:false,role:'admin',actorName:'Ida Ismayani',pending:0,
  boot(onData){onData({
    version:1,settings:{name:'Smart Laundry',footer:'Terima kasih!'},
    customers:[{id:'c1',name:'Teguh Riyono',phone:'',address:''}],
    services:[],orders:[order],expenses:[]
  },{first:true});},
  commit(snapshot){saved=snapshot;return Promise.resolve();}
};
const document={
  getElementById:node,
  addEventListener(type,callback){listeners.set(type,callback);},
  querySelectorAll(){return [];}
};
const sandbox={
  window:{BILAS_CLOUD_BRIDGE:bridge,scrollTo(){}},
  document,
  FormData:class{
    constructor(form){this.fields=form.fields||{};}
    get(key){return this.fields[key]??null;}
  },
  console,
  setTimeout(){return 1;},clearTimeout(){},
};
const source=fs.readFileSync('staging/firebase/app.js','utf8');
vm.runInNewContext(source,sandbox,{filename:'staging/firebase/app.js'});
function click(action,id,page){
  const target={dataset:{action,id,page},closest(){return this;}};
  const fn=listeners.get('click');
  assert.equal(typeof fn,'function','click handler registered');
  fn({target});
}
click('navigate',undefined,'orders');
assert.match(node('app').innerHTML,/BL-TEST-UNPAID/);
click('order-detail','BL-TEST-UNPAID');
assert.match(node('modal-root').innerHTML,/Detail Pesanan/);
assert.match(node('modal-root').innerHTML,/Belum ada pembayaran\./);
assert.match(node('modal-root').innerHTML,/Rp 96.000/);
click('add-payment','BL-TEST-UNPAID');
assert.match(node('modal-root').innerHTML,/Catat Pembayaran/);
const submit=listeners.get('submit');
assert.equal(typeof submit,'function','submit handler registered');
submit({
  target:{id:'payment-form',fields:{amount:'10000',method:'Tunai'}},
  preventDefault(){}
});
assert.ok(saved,'payment sent to Firebase bridge');
assert.equal(saved.orders[0].payments.length,1);
assert.equal(saved.orders[0].payments[0].amount,10000);
assert.equal(saved.orders[0].payments[0].byName,'Ida Ismayani');
assert.match(node('modal-root').innerHTML,/oleh Ida Ismayani/);
assert.match(node('modal-root').innerHTML,/Rp 10.000/);
assert.match(node('modal-root').innerHTML,/Rp 86.000/);
console.log('PASS unpaid-order detail + payment entry: Firebase omitted payments array');
