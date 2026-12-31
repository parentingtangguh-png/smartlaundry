/* Smart Laundry Realtime — staging only. Firebase SDK 13.5.1 pinned. */
(()=>{'use strict';
  const conf=window.BILAS_FIREBASE_CONFIG||{};
  const appNode=()=>document.getElementById('app');
  const statusNode=()=>document.getElementById('cloud-status');
  const overlay=()=>document.getElementById('firebase-overlay');
  const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const clone=x=>JSON.parse(JSON.stringify(x));
  const empty=()=>({version:1,settings:{name:'Smart Laundry',address:'',phone:'',footer:'Terima kasih!'},customers:[],services:[],orders:[],expenses:[]});
  const types=['orders','customers','services','expenses'];
  const state={ready:false,connected:false,stopped:false,blocked:false,role:null,actorName:'',uid:'',pending:0,
    fb:null,auth:null,db:null,member:null,remote:{},base:null,queue:Promise.resolve(),onData:null,modalOpen:null,
    first:true,deferred:false,activity:[],requests:{},staff:{},unsubs:[],dataUnsub:null,teamUnsubs:[],identityUnsubs:[],authAPI:null,currentUser:null,notice:''};
  const cfgOK=()=>/^[A-Za-z0-9_-]{10,}$/.test(conf.projectId||'')&&/^https:\/\/.+\.firebaseio\.com\/?$|^https:\/\/.+\.firebasedatabase\.app\/?$/.test(conf.databaseURL||'')&&!!conf.apiKey&&!!conf.appId&&!!conf.authDomain;
  function screen(title,description,extra=''){
    appNode().innerHTML=`<section class="cloud-fullscreen"><div class="cloud-card"><h1>${esc(title)}</h1><p>${esc(description)}</p>${extra}</div></section>`;
  }
  function status(message,error=false){const e=statusNode();if(!e)return;e.style.display='block';e.className=error?'cloud-danger':'';e.textContent=message;
    if(state.blocked){const backup=document.createElement('button');backup.type='button';backup.setAttribute('data-action','export-backup');backup.textContent='Unduh data belum tersimpan';e.appendChild(backup);
      const b=document.createElement('button');b.textContent='Muat ulang (setelah cadangan)';b.onclick=()=>{if(confirm('Perubahan yang tidak tersimpan akan dibuang. Muat ulang?'))location.reload()};e.appendChild(b)}
  }
  function safeState(raw){const result=empty();for(const type of types){result[type]=Object.values(raw[type]||{}).filter(x=>x&&!x.deleted)}
    // RTDB can return numerically keyed lists as objects after reload.
    result.orders=result.orders.map(o=>({...o,items:values(o.items),history:values(o.history),payments:values(o.payments)}));
    result.settings=raw.settings&&!raw.settings.deleted?raw.settings:result.settings;return result}
  function rowMap(x){return new Map((x||[]).map(v=>[v.id,v]))}
  const values=x=>Array.isArray(x)?x:Object.values(x||{});
  function equivalent(a,b){
    // RTDB reorders object properties, represents numeric-key lists as either
    // arrays or objects, and omits empty lists. Compare the business values
    // canonically while retaining field-level conflict detection.
    const canonical=v=>{
      if(Array.isArray(v))return v.map(canonical);
      if(v&&typeof v==='object')return Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])]));
      return v;
    };
    const business=v=>{
      if(!v)return null;
      const c=clone(v);
      for(const k of ['revision','createdByUid','createdByName','updatedByUid','updatedByName','updatedAt','deleted'])delete c[k];
      if('items' in c||'history' in c||'payments' in c){
        c.items=values(c.items);
        c.history=values(c.history).map(entry=>{const e=clone(entry);delete e.byUid;delete e.byName;return e});
        c.payments=values(c.payments).map(entry=>{const e=clone(entry);delete e.byUid;delete e.byName;return e});
      }
      return canonical(c);
    };
    return JSON.stringify(business(a))===JSON.stringify(business(b));
  }
  function differences(prev,next){
    const out=[];
    for(const kind of types){const a=rowMap(prev[kind]),b=rowMap(next[kind]);for(const id of new Set([...a.keys(),...b.keys()])){
      const prior=a.get(id)||null,now=b.get(id)||null;if(!equivalent(prior,now))out.push({kind,id,prior,now});
    }}
    if(!equivalent(prev.settings,next.settings))out.push({kind:'settings',id:'settings',prior:prev.settings,now:next.settings});
    return out;
  }
  function actionName(d){if(!d.now)return 'hapus';if(!d.prior)return 'tambah';if(d.kind==='orders'){
    if(d.prior.status!==d.now.status)return 'status';
    if(values(d.prior.payments).length<values(d.now.payments).length)return 'pembayaran';
    if((d.prior.note||'')!==(d.now.note||''))return 'catatan';
  }return 'ubah'}
  // Audit details are written together with the payment in one RTDB update.
  // Legacy activity records have no amount and must not be guessed or backfilled.
  function paymentAuditDetail(change){
    if(change.kind!=='orders'||!change.now)return null;
    const previous=new Set(values(change.prior?.payments).map(p=>p.id));
    const additions=values(change.now.payments).filter(p=>!previous.has(p.id));
    if(additions.length!==1)return null;
    const payment=additions[0];
    if(!Number.isSafeInteger(payment.amount)||payment.amount<=0||
       !['Tunai','Transfer','QRIS (manual)'].includes(payment.method))return null;
    return {paymentId:payment.id,amount:payment.amount,method:payment.method};
  }
  // Legacy payments were written before activity records included amount/method.
  // For Owner's display only, find a unique payment in the saved invoice using
  // the actor UID and a nearby timestamp. Never call this a trusted audit fact.
  function legacyPaymentFromOrder(event){
    if(event.entity!=='orders'||event.action!=='pembayaran'||!event.actorUid||
       !Number.isFinite(+event.at))return null;
    const order=state.remote?.orders?.[event.targetId];
    if(!order)return null;
    const candidates=values(order.payments).filter(payment=>{
      if(payment.byUid!==event.actorUid||!Number.isSafeInteger(payment.amount)||
         payment.amount<=0||typeof payment.at!=='string')return false;
      const date=payment.at.trim();
      const at=Date.parse(/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$/.test(date)?date+'+07:00':date);
      return Number.isFinite(at)&&Math.abs(at-Number(event.at))<=15000;
    });
    return candidates.length===1?{amount:candidates[0].amount,method:candidates[0].method}:null;
  }
  function activityPaymentText(event){
    if(event.entity!=='orders'||!['pembayaran','tambah'].includes(event.action))return '';
    const detail=event.detail||{};
    const verified=Number.isSafeInteger(detail.amount)&&detail.amount>0;
    const older=!verified?legacyPaymentFromOrder(event):null;
    const payment=verified?detail:older;
    if(!payment){
      return event.action==='pembayaran'?
        '<small>Nominal tidak tersedia pada catatan aktivitas lama; periksa detail pesanan.</small>':'';
    }
    const title=event.action==='tambah'?'DP awal':'Pembayaran';
    return '<small>'+title+': <strong>Rp'+payment.amount.toLocaleString('id-ID')+
      '</strong> · Metode: '+esc(payment.method||'—')+
      (older?' · <em>Dari data pesanan (audit lama)</em>':'')+'</small>';
  }
  function showCurrent(force=false){
    if(!state.ready||state.pending>0)return;
    if(state.modalOpen?.()&&!force){state.deferred=true;return}
    state.deferred=false;
    const newest=safeState(state.remote);
    state.base=clone(newest);state.onData?.(clone(newest),{first:state.first});state.first=false;
  }
  function openOverlay(html){overlay().innerHTML=`<div class="firebase-layer"><section class="firebase-panel" role="dialog" aria-modal="true">${html}</section></div>`}
  function closeOverlay(){overlay().innerHTML=''}
  function loginScreen(message=''){
    state.ready=false;
    screen('Masuk ke Smart Laundry','Owner dan karyawan menggunakan akun Google masing-masing. Satu akun dapat dipakai di beberapa perangkat tanpa pendaftaran browser berulang.',
      `<div class="firebase-row" style="margin:16px 0"><button type="button" data-fb-action="google-login">Masuk dengan Google</button></div><p class="cloud-note">Akses transaksi hanya diberikan setelah akun Google disetujui owner. ${esc(message)}</p>`);
  }
  function requestScreen(message=''){
    state.ready=false;state.blocked=false;
    const prior=state.requests[state.uid];
    const user=state.currentUser;
    const name=String(user?.displayName||user?.email?.split('@')[0]||'Pengguna Google').slice(0,60);
    screen('Akun Google menunggu persetujuan',`Akun ${user?.email||''} sudah masuk, tetapi belum memiliki akses Smart Laundry. ${message}`,
      `<p class="cloud-note">Nama akun: <strong>${esc(name)}</strong></p><label>UID akun Google (untuk owner pertama)</label><code class="cloud-code">${esc(state.uid)}</code><button type="button" data-fb-action="copy-google-uid">Salin UID akun Google</button>`+
      (prior?`<p class="cloud-note">Permintaan atas nama ${esc(prior.name)} sudah dikirim. Owner dapat menyetujuinya dari menu Tim & Aktivitas.</p>`:
       '<button type="button" data-fb-action="request-google">Minta akses kepada owner</button>')+
      '<p class="cloud-note">Untuk owner pertama: setelah login Google, daftarkan UID akun ini dengan role <strong>owner</strong> melalui Firebase Console (bukan dari aplikasi).</p><button type="button" data-fb-action="google-logout">Keluar dari akun Google</button>');
  }
  function clearData(){if(state.dataUnsub){state.dataUnsub();state.dataUnsub=null}for(const u of state.teamUnsubs)u();state.teamUnsubs=[];state.ready=false;state.role=null;state.actorName='';state.base=null;state.remote={};state.queue=Promise.resolve();state.pending=0;state.blocked=false;}
  function attachOwner(){
    const {ref,onValue,query,limitToLast}=state.fb;
    state.teamUnsubs.push(onValue(ref(state.db,'staff'),s=>{state.staff=s.val()||{};if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca daftar staf: '+e.message,true)));
    state.teamUnsubs.push(onValue(ref(state.db,'requests'),s=>{state.requests=s.val()||{};if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca permintaan: '+e.message,true)));
    state.teamUnsubs.push(onValue(query(ref(state.db,'activity'),limitToLast(100)),s=>{state.activity=Object.values(s.val()||{}).sort((a,b)=>(b.at||0)-(a.at||0));if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca aktivitas: '+e.message,true)));
  }
  function activate(member){
    if(state.ready&&state.member?.role===member.role&&state.member?.name===member.name&&state.member?.email===member.email)return;
    clearData();state.member=member;state.role=member.role==='owner'?'admin':'kasir';state.actorName=member.name;state.ready=true;state.first=true;
    screen('Menyiapkan data bersama','Menghubungkan transaksi dari Firebase Realtime Database ...');
    // Owner reads all business records. Staff listens only to operational data;
    // a member must not read expense records through Firebase APIs.
    const dataPaths=member.role==='owner'?['data']:['data/orders','data/customers','data/services','data/settings'];
    const initial=new Set(dataPaths);
    const subscriptions=dataPaths.map(path=>state.fb.onValue(state.fb.ref(state.db,path),snapshot=>{
      if(path==='data')state.remote=snapshot.val()||{};
      else state.remote[path.slice('data/'.length)]=snapshot.val()||{};
      initial.delete(path);
      if(initial.size===0)showCurrent();
    },e=>{state.blocked=true;state.notice='Akses baca ditolak untuk '+path+': '+e.message;status('Data tidak dapat dibaca: '+e.message,true)}));
    state.dataUnsub=()=>subscriptions.forEach(unsubscribe=>unsubscribe());
    if(member.role==='owner')attachOwner();
  }
  function memberChanged(s){const member=s.val();if(member?.active===true&&(member.role==='owner'||member.role==='staff')&&typeof member.name==='string'&&member.email===state.currentUser?.email)activate(member);else{
    if(state.ready)clearData();state.member=null;
    requestScreen(member?'Akun Google ini tidak memiliki akses atau telah dinonaktifkan.':'');
  }}
  function clearIdentity(){
    for(const unsubscribe of state.identityUnsubs)unsubscribe();
    state.identityUnsubs=[];
    clearData();closeOverlay();
    state.currentUser=null;state.uid='';state.requests={};state.staff={};state.member=null;
  }
  function signedInGoogle(user){
    return !!user&&!user.isAnonymous&&user.emailVerified===true&&user.providerData?.some(p=>p.providerId==='google.com');
  }
  function attachIdentity(user){
    clearIdentity();
    if(!signedInGoogle(user)){
      if(user){state.authAPI.signOut(state.auth).catch(e=>loginScreen(e.message))}
      loginScreen();
      return;
    }
    state.currentUser=user;state.uid=user.uid;
    screen('Memeriksa akun Google','Memeriksa apakah akun ini telah disetujui oleh owner ...');
    state.identityUnsubs.push(state.fb.onValue(state.fb.ref(state.db,'requests/'+state.uid),snap=>{
      if(snap.exists())state.requests[state.uid]=snap.val();else delete state.requests[state.uid];
      if(!state.ready)requestScreen();
    },()=>{}));
    state.identityUnsubs.push(state.fb.onValue(state.fb.ref(state.db,'staff/'+state.uid),memberChanged,
      e=>screen('Gagal memeriksa izin akun',e.message)));
  }
  async function boot(onData,modalOpen){
    state.onData=onData;state.modalOpen=modalOpen;
    if(!cfgOK()){screen('Firebase belum dihubungkan','Kode realtime belum memiliki konfigurasi Firebase lengkap. Hubungi owner.');return}
    screen('Menghubungkan Google','Menyiapkan login akun Google Smart Laundry ...');
    try{
      const base='https://www.gstatic.com/firebasejs/13.5.1/';
      const [app,auth,db]=await Promise.all([import(base+'firebase-app.js'),import(base+'firebase-auth.js'),import(base+'firebase-database.js')]);
      state.fb={...db};state.authAPI=auth;state.auth=auth.getAuth(app.initializeApp(conf));state.db=db.getDatabase();
      await auth.setPersistence(state.auth,auth.browserLocalPersistence);
      db.onValue(db.ref(state.db,'.info/connected'),snap=>{
        state.connected=snap.val()===true;
        if(state.ready)status(state.connected?'Realtime terhubung · '+state.actorName:'Offline: transaksi diblokir sampai tersambung.',!state.connected)
      });
      auth.onAuthStateChanged(state.auth,user=>attachIdentity(user),e=>screen('Gagal membaca akun Google',e.message));
      window.setInterval(()=>{if(state.deferred&&state.pending===0&&!state.modalOpen?.())showCurrent()},900);
    }catch(e){screen('Gagal menghubungkan Google',e.message+' · Periksa Google Sign-In, authorized domain, dan koneksi internet.','<button id="firebase-retry">Coba lagi</button>')}
  }
  function makePatch(change){
    const {kind,id,prior,now}=change;
    const current=kind==='settings'?state.remote.settings:state.remote[kind]?.[id];
    if(prior){if(!current||current.deleted||!equivalent(prior,current))throw Error(`Data ${kind} ${id} berubah di perangkat lain. Muat ulang sebelum mengedit.`)}
    else if(current&&!current.deleted)throw Error(`Data ${kind} ${id} sudah dibuat di perangkat lain.`);
    const item=clone(now||prior||{}),member=state.member;
    if(kind!=='settings')item.id=id;
    if(!now)item.deleted=true;
    item.revision=(current?.revision||0)+1;
    item.createdByUid=current?.createdByUid||state.uid;
    item.createdByName=current?.createdByName||member.name;
    item.updatedByUid=state.uid;item.updatedByName=member.name;
    item.updatedAt=state.fb.serverTimestamp();
    if(kind==='orders'&&now){
      const names=values(item.items).map(x=>String(x.name||'').trim());
      const ironOnly=new Set(['Setrika Saja','Setrika Saja Reguler','Setrika Express','Setrika Saja Express']);
      const washOnly=new Set(['Cuci Basah','Cuci Basah Reguler','Cuci Basah Express']);
      const known=new Set(['Cuci Setrika Reguler','Cuci Setrika Express','Cuci Kering','Cuci Kering Lipat','Cuci Basah','Cuci Basah Reguler','Cuci Basah Express','Setrika Saja','Setrika Saja Reguler','Setrika Express','Setrika Saja Express','Cuci Kering Reguler','Cuci Kering Express','Cuci Kering Lipat Reguler','Cuci Kering Lipat Express','Cuci Sprei','Cuci Sprei Reguler','Cuci Sprei Express','Cuci Selimut','Cuci Selimut Reguler','Cuci Selimut Express','Cuci Bed Cover','Cuci Bed Cover Reguler','Cuci Bed Cover Express','Cuci Bantal','Cuci Bantal Reguler','Cuci Bantal Express','Cuci Boneka','Cuci Boneka Reguler','Cuci Boneka Express','Cuci Gorden','Cuci Gorden Reguler','Cuci Gorden Express','Cuci Sepatu','Cuci Sepatu Reguler','Cuci Sepatu Express','Cuci Tas','Cuci Tas Reguler','Cuci Tas Express','Cuci Helm','Cuci Helm Reguler','Cuci Helm Express','Cuci Karpet','Cuci Karpet Reguler','Cuci Karpet Express','Dry Clean Jas','Dry Clean Jas Reguler','Dry Clean Jas Express']);
      item.workWash=names.some(n=>!ironOnly.has(n));
      item.workDry=names.some(n=>!ironOnly.has(n)&&!washOnly.has(n));
      item.workIron=names.some(n=>['Cuci Setrika','Cuci Setrika Reguler','Cuci Setrika Express','Setrika Saja','Setrika Saja Reguler','Setrika Express','Setrika Saja Express'].includes(n)||!known.has(n));
      // Never overwrite the authoritative actor attribution on existing
      // history/payments with the older, unenriched modal snapshot.
      const existingHistory=values(current?.history);
      const submittedHistory=values(item.history);
      if(submittedHistory.length<existingHistory.length)throw Error('Riwayat status pesanan tidak boleh dihapus.');
      for(let i=0;i<existingHistory.length;i++){
        if(submittedHistory[i]?.status!==existingHistory[i]?.status||submittedHistory[i]?.at!==existingHistory[i]?.at)
          throw Error('Riwayat status telah berubah. Periksa pesanan terbaru.');
      }
      item.history=[...clone(existingHistory),...submittedHistory.slice(existingHistory.length)];
      for(let i=existingHistory.length;i<item.history.length;i++){
        item.history[i].byUid=state.uid;
        item.history[i].byName=member.name;
      }
      const existingPayments=values(current?.payments);
      const submittedPayments=values(item.payments);
      const originalPayments=new Map(existingPayments.map(p=>[p.id,p]));
      for(const saved of existingPayments){
        if(!submittedPayments.some(p=>p.id===saved.id))throw Error('Riwayat pembayaran tidak boleh dihapus.');
      }
      item.payments=submittedPayments.map(p=>originalPayments.has(p.id)?clone(originalPayments.get(p.id)):{
        ...p,byUid:state.uid,byName:member.name
      });
    }
    const auditId=state.fb.push(state.fb.ref(state.db,'activity')).key;
    const event={actorUid:state.uid,actorName:member.name,entity:kind,targetId:id,action:actionName(change),at:state.fb.serverTimestamp()};
    const paymentDetail=paymentAuditDetail(change);
    if(paymentDetail)event.detail=paymentDetail;
    return {[`data/${kind}${kind==='settings'?'':'/'+id}`]:item,[`activity/${auditId}`]:event};
  }
  function commit(snapshot){
    if(!state.ready||state.blocked||!state.connected)return Promise.reject(Error('Belum tersambung atau perubahan diblokir.'));
    const input=clone(snapshot),before=clone(state.base||empty());
    const list=differences(before,input);if(!list.length)return Promise.resolve();
    state.base=input; // Snapshot optimistis: perubahan berikutnya dihitung relatif terhadap tindakan sebelumnya.
    // Serialize per perangkat. Setiap operasi memeriksa revisi server untuk menghindari menimpa perubahan orang lain.
    state.pending++;status('Menyimpan '+list.length+' perubahan ...');
    const work=state.queue.catch(()=>{}).then(async()=>{
      if(state.blocked||!state.connected)throw Error('Koneksi terputus sebelum transaksi disimpan.');
      const updates={};for(const ch of list)Object.assign(updates,makePatch(ch));
      await state.fb.update(state.fb.ref(state.db),updates);
      if(state.member.role==='owner'){
        const confirmed=await state.fb.get(state.fb.ref(state.db,'data'));
        state.remote=confirmed.val()||{};
      }else{
        const entries=await Promise.all(['orders','customers','services','settings'].map(async kind=>{
          const snap=await state.fb.get(state.fb.ref(state.db,'data/'+kind));
          return [kind,snap.val()||{}];
        }));
        state.remote=Object.fromEntries(entries);
      }
    });
    state.queue=work;
    work.then(()=>{state.pending--;if(state.pending===0){state.base=clone(safeState(state.remote));state.notice='';status('Tersimpan realtime · '+state.actorName);showCurrent() }},e=>{
      state.pending=Math.max(0,state.pending-1);state.blocked=true;state.notice=e.message;
      status('GAGAL SIMPAN: '+e.message+'. Jangan lanjutkan transaksi; ekspor data lalu muat ulang.',true);
    });
    return work;
  }
  function renderOwnerOverlay(){
    if(state.role!=='admin')return;
    const waiting=Object.entries(state.requests).filter(([uid])=>!state.staff[uid]);
    const staff=Object.entries(state.staff);
    const rows=waiting.map(([uid,req])=>`<div class="firebase-row"><div><strong>${esc(req.name)}</strong><small>${esc(req.email||uid)}</small></div><button data-fb-action="approve" data-uid="${esc(uid)}">Setujui akun karyawan</button></div>`).join('')||'<p class="firebase-empty">Tidak ada permintaan akses baru.</p>';
    const personnel=staff.map(([uid,x])=>`<div class="firebase-row"><div><strong>${esc(x.name)}</strong> <span class="firebase-pill">${esc(x.role==='owner'?'Owner':'Karyawan')}</span><small>${x.active?'Aktif':'Nonaktif'} · ${esc(x.email||uid)}</small></div>${x.role==='staff'?`<button data-fb-action="toggle" data-uid="${esc(uid)}">${x.active?'Nonaktifkan':'Aktifkan'}</button>`:''}</div>`).join('');
    const acts=state.activity.slice(0,50).map(e=>`<div class="firebase-row firebase-activity-row"><div class="firebase-activity-content"><div class="firebase-activity-heading"><strong>${esc(e.actorName||e.actorUid)}</strong><span>${esc(e.action)} · ${esc(e.entity)}</span></div><div class="firebase-activity-target">${esc(e.targetId)}</div>${activityPaymentText(e)}<small class="firebase-activity-time">${Number.isFinite(+e.at)?new Date(e.at).toLocaleString('id-ID'):'—'}</small></div></div>`).join('')||'<p class="firebase-empty">Belum ada aktivitas yang tercatat.</p>';
    openOverlay(`<div class="firebase-actions"><h2>Tim & Aktivitas Realtime</h2><button class="firebase-close" data-fb-action="close">Tutup</button></div><h3>Permintaan persetujuan (${waiting.length})</h3>${rows}<h3>Akun yang disetujui (${staff.length})</h3>${personnel}<h3>Aktivitas terbaru</h3>${acts}<p class="cloud-note">Jejak aktivitas terkait UID akun Google yang masuk dan nama yang disetujui owner. Untuk keperluan audit yang kuat tetap diperlukan pencatatan backend.</p>`);
  }
  async function approve(uid){if(state.role!=='admin'||!state.requests[uid]||state.staff[uid])return;const name=state.requests[uid].name;
    const email=state.requests[uid].email;
    if(!email||!confirm(`Setujui akun Google ${email} sebagai KARYAWAN?`))return;
    await state.fb.set(state.fb.ref(state.db,'staff/'+uid),{name,email,role:'staff',active:true,approvedAt:state.fb.serverTimestamp()});
  }
  async function toggle(uid){const staff=state.staff[uid];if(!staff||staff.role!=='staff'||state.role!=='admin')return;
    if(!confirm(`${staff.active?'Nonaktifkan':'Aktifkan'} akses ${staff.name}?`))return;
    await state.fb.update(state.fb.ref(state.db,'staff/'+uid),{active:!staff.active});
  }
  document.addEventListener('click',async e=>{
    if(e.target.id==='firebase-retry'){location.reload();return}
    const b=e.target.closest('[data-fb-action]');if(!b)return;e.preventDefault();e.stopImmediatePropagation();
    const op=b.dataset.fbAction,uid=b.dataset.uid;
    try{
      if(op==='google-login'){
        if(!state.authAPI||!state.auth)throw Error('Firebase Auth belum siap.');
        const provider=new state.authAPI.GoogleAuthProvider();
        provider.setCustomParameters({prompt:'select_account'});
        await state.authAPI.signInWithPopup(state.auth,provider);
      }
      if(op==='google-logout'){await state.authAPI.signOut(state.auth)}
      if(op==='copy-google-uid'){
        if(!state.uid)throw Error('UID Google belum tersedia.');
        await navigator.clipboard.writeText(state.uid);
        alert('UID akun Google tersalin. Daftarkan UID ini di Firebase Console sebagai owner pertama.');
      }
      if(op==='request-google'){
        const user=state.currentUser;
        if(!signedInGoogle(user))throw Error('Masuk dengan akun Google terlebih dahulu.');
        const name=String(user.displayName||user.email.split('@')[0]).trim().slice(0,60);
        if(name.length<2)throw Error('Nama akun Google terlalu pendek.');
        await state.fb.set(state.fb.ref(state.db,'requests/'+user.uid),{name,email:user.email,createdAt:state.fb.serverTimestamp()});
        requestScreen('Permintaan berhasil dikirim.');
      }
      if(op==='close')closeOverlay();
      if(op==='approve')await approve(uid);
      if(op==='toggle')await toggle(uid);
    }catch(err){alert('Gagal: '+err.message+' · Pastikan Google Sign-In diaktifkan pada Firebase Console dan domain aplikasi diizinkan.')}
  },true);
  window.BILAS_CLOUD_BRIDGE={boot,commit,get ready(){return state.ready&&state.connected},get blocked(){return state.blocked||!state.connected},get role(){return state.role},get actorName(){return state.actorName},get pending(){return state.pending},get failureReason(){return state.notice||''},showTeam:renderOwnerOverlay,
    logout(){return state.authAPI?.signOut(state.auth);}}
})();
