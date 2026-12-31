// Browser-free regression of the Smart Laundry order-detail modal contract.
// Ensures a failed/offline write can never trap the employee behind the overlay.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
let source=fs.readFileSync('staging/firebase/app.js','utf8');
const anchor='\nif(cloud){cloud.boot(';
assert.equal(source.split(anchor).length,2);
source=source.replace(anchor,
  '\nwindow.__modalTest={showModal,handleClick,getModal:()=>modal,getOrder:()=>db.orders[0]};'+anchor);
const nodes={};
const node=id=>nodes[id]||(nodes[id]={innerHTML:'',scrollTop:0,textContent:'',classList:{add(){},remove(){}},style:{}});
const modalScroll=node('modal-content');
const hooks={};
const cloud={ready:true,blocked:false,pending:0,role:'kasir',actorName:'Karyawan Uji',
  boot(onData,modalOpen){hooks.onData=onData;hooks.modalOpen=modalOpen},
  commit(){throw Error('a second click must not write while pending')},
  showTeam(){},logout(){return Promise.resolve()}};
const document={
  getElementById:node,
  querySelector:selector=>selector==='#modal-root .modal-content'?modalScroll:null,
  querySelectorAll:()=>[],
  addEventListener(type,listener){hooks[type]=listener}
};
const context={window:{BILAS_CLOUD_BRIDGE:cloud},document,console,Date,Intl,FormData,URL,
  setTimeout(){return 1},clearTimeout(){},confirm:()=>true};
vm.runInNewContext(source,context,{filename:'staging/firebase/app.js'});
const app=context.window.__modalTest;
const order={id:'BL-TEST-MODAL',customerId:'c1',createdAt:'2026-12-30T22:08:00',
  dueAt:'2027-01-01',items:[{serviceId:'s1',name:'Cuci Setrika',unit:'kg',qty:5,price:8000}],
  discount:0,deliveryFee:0,note:'',status:'diterima',
  history:[{status:'diterima',at:'2026-12-30T22:08:00'}],payments:[]};
const data={orders:[order],customers:[{id:'c1',name:'Pelanggan Uji',phone:'081234567890',address:''}],
  services:[{id:'s1',name:'Cuci Setrika',unit:'kg',price:8000,active:true}],expenses:[],
  settings:{name:'Smart Laundry'}};
hooks.onData(data,{first:true});
const click=(action,targetExtras={})=>{
  const el={dataset:{action,...targetExtras},closest:()=>el};
  app.handleClick({target:el});
};
app.showModal('detail',{id:order.id});
assert.equal(hooks.modalOpen(),false,'read-only order details allow realtime refresh');
assert.match(node('modal-root').innerHTML,/Detail Pesanan/);
cloud.pending=1;
app.showModal('detail',{id:order.id});
assert.match(node('modal-root').innerHTML,/Menyimpan status/,'status button disabled during pending write');
assert.match(node('modal-root').innerHTML,/disabled aria-disabled="true"/);
click('next-status',{id:order.id});
assert.equal(app.getOrder().status,'diterima','rapid repeat click cannot skip a status');
cloud.blocked=true;cloud.ready=false;
click('close-modal');
assert.equal(app.getModal(),null,'close button works even when Firebase is blocked or offline');
assert.equal(node('modal-root').innerHTML,'','overlay is removed immediately');
app.showModal('detail',{id:order.id});
const backdrop={dataset:{action:'modal-backdrop'},closest:()=>backdrop};
app.handleClick({target:backdrop});
assert.equal(app.getModal(),null,'backdrop works even when Firebase is blocked or offline');
cloud.blocked=false;cloud.ready=true;cloud.pending=0;
app.showModal('detail',{id:order.id});
modalScroll.scrollTop=120;
hooks.onData({...data,orders:[{...order,status:'dicuci',history:[...order.history,
  {status:'dicuci',at:'2026-12-30T22:09:00'}]}]},{first:false});
assert.equal(app.getModal().kind,'detail','realtime refresh preserves order detail window');
assert.equal(app.getOrder().status,'dicuci','realtime updates replace stale optimistic status');
assert.equal(modalScroll.scrollTop,120,'open detail retains scroll position');
assert.match(node('modal-root').innerHTML,/Ke Dikeringkan/,'action is re-enabled with correct next status after server confirmation');
assert.equal(node('modal-root').innerHTML.includes('disabled aria-disabled="true"'),false);
app.showModal('payment',{id:order.id});
assert.equal(hooks.modalOpen(),true,'editable payment form still defers remote rendering');
console.log('PASS modal close when offline, pending status double-click guard, realtime detail refresh and scroll preservation');
