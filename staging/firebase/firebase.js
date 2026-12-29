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
    first:true,deferred:false,activity:[],requests:{},staff:{},unsubs:[],dataUnsub:null,teamUnsubs:[],notice:''};
  const cfgOK=()=>/^[A-Za-z0-9_-]{10,}$/.test(conf.projectId||'')&&/^https:\/\/.+\.firebaseio\.com\/?$|^https:\/\/.+\.firebasedatabase\.app\/?$/.test(conf.databaseURL||'')&&!!conf.apiKey&&!!conf.appId&&!!conf.authDomain;
  function screen(title,description,extra=''){
    appNode().innerHTML=`<section class="cloud-fullscreen"><div class="cloud-card"><h1>${esc(title)}</h1><p>${esc(description)}</p>${extra}</div></section>`;
  }
  function status(message,error=false){const e=statusNode();if(!e)return;e.style.display='block';e.className=error?'cloud-danger':'';e.textContent=message;
    if(state.blocked){const b=document.createElement('button');b.textContent='Muat ulang server';b.onclick=()=>{if(confirm('Perubahan yang tidak tersimpan akan dibuang. Muat ulang?'))location.reload()};e.appendChild(b)}
  }
  function safeState(raw){const result=empty();for(const type of types){result[type]=Object.values(raw[type]||{}).filter(x=>x&&!x.deleted)}result.settings=raw.settings&&!raw.settings.deleted?raw.settings:result.settings;return result}
  function rowMap(x){return new Map((x||[]).map(v=>[v.id,v]))}
  function equivalent(a,b){
    const drop=(v)=>{if(!v)return null;const c=clone(v);for(const k of ['revision','createdByUid','createdByName','updatedByUid','updatedByName','updatedAt','deleted'])delete c[k];return c};
    return JSON.stringify(drop(a))===JSON.stringify(drop(b));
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
    if((d.prior.payments||[]).length<(d.now.payments||[]).length)return 'pembayaran';
    if((d.prior.note||'')!==(d.now.note||''))return 'catatan';
  }return 'ubah'}
  function showCurrent(force=false){
    if(!state.ready||state.pending>0)return;
    if(state.modalOpen?.()&&!force){state.deferred=true;return}
    state.deferred=false;
    const newest=safeState(state.remote);
    state.base=clone(newest);state.onData?.(clone(newest),{first:state.first});state.first=false;
  }
  function openOverlay(html){overlay().innerHTML=`<div class="firebase-layer"><section class="firebase-panel" role="dialog" aria-modal="true">${html}</section></div>`}
  function closeOverlay(){overlay().innerHTML=''}
  function requestScreen(message=''){
    state.ready=false;state.blocked=false;
    const prior=state.requests[state.uid];
    screen('Perangkat menunggu persetujuan',`Aplikasi tidak memakai login email atau password. Owner harus menyetujui perangkat ini sebelum dapat melihat data laundry. ${message}`,
      `<label>ID perangkat (salin untuk owner)</label><code class="cloud-code">${esc(state.uid)}</code>`+
      (prior?`<p class="cloud-note">Permintaan atas nama <strong>${esc(prior.name)}</strong> telah dikirim. Persetujuan muncul otomatis ketika owner menyetujui.</p>`:
       `<form id="firebase-request"><label for="firebase-name">Nama karyawan / pemilik perangkat</label><input id="firebase-name" name="employee" maxlength="60" required placeholder="Contoh: Andi"><button type="submit">Ajukan akses perangkat</button><p class="cloud-error" id="firebase-error"></p></form>`)+
      `<p class="cloud-note">Identitas perangkat berasal dari Firebase Anonymous Auth. Menghapus data browser atau berpindah browser menghasilkan identitas baru dan memerlukan persetujuan ulang.</p>`);
  }
  function clearData(){if(state.dataUnsub){state.dataUnsub();state.dataUnsub=null}for(const u of state.teamUnsubs)u();state.teamUnsubs=[];state.ready=false;state.role=null;state.actorName='';state.base=null;state.remote={};state.queue=Promise.resolve();state.pending=0;state.blocked=false;}
  function attachOwner(){
    const {ref,onValue,query,limitToLast}=state.fb;
    state.teamUnsubs.push(onValue(ref(state.db,'staff'),s=>{state.staff=s.val()||{};if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca daftar staf: '+e.message,true)));
    state.teamUnsubs.push(onValue(ref(state.db,'requests'),s=>{state.requests=s.val()||{};if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca permintaan: '+e.message,true)));
    state.teamUnsubs.push(onValue(query(ref(state.db,'activity'),limitToLast(100)),s=>{state.activity=Object.values(s.val()||{}).sort((a,b)=>(b.at||0)-(a.at||0));if(overlay().querySelector('.firebase-layer'))renderOwnerOverlay()},e=>status('Gagal membaca aktivitas: '+e.message,true)));
  }
  function activate(member){
    if(state.ready&&state.member?.role===member.role&&state.member?.name===member.name)return;
    clearData();state.member=member;state.role=member.role==='owner'?'admin':'kasir';state.actorName=member.name;state.ready=true;state.first=true;
    screen('Menyiapkan data bersama','Menghubungkan transaksi dari Firebase Realtime Database ...');
    state.dataUnsub=state.fb.onValue(state.fb.ref(state.db,'data'),snapshot=>{state.remote=snapshot.val()||{};showCurrent();status('Realtime terhubung · '+state.actorName+(state.connected?'':' · koneksi terputus'),!state.connected)},e=>{state.blocked=true;status('Data tidak dapat dibaca: '+e.message,true)});
    if(member.role==='owner')attachOwner();
  }
  function memberChanged(s){const member=s.val();if(member?.active===true&&(member.role==='owner'||member.role==='staff')&&typeof member.name==='string')activate(member);else{
    if(state.ready)clearData();state.member=null;
    requestScreen(member?'Akses perangkat dicabut atau dinonaktifkan.':'');
  }}
  async function boot(onData,modalOpen){
    state.onData=onData;state.modalOpen=modalOpen;
    if(!cfgOK()){screen('Firebase belum dihubungkan','Kode realtime sudah disiapkan, tetapi proyek Firebase dan konfigurasi Web App belum terhubung. Isi firebase-config.js dan terapkan database.rules.json sebelum menguji. Situs utama tidak berubah.');return}
    screen('Menghubungkan perangkat','Memeriksa identitas perangkat secara otomatis tanpa formulir login ...');
    try{
      const base='https://www.gstatic.com/firebasejs/13.5.1/';
      const [app,auth,db]=await Promise.all([import(base+'firebase-app.js'),import(base+'firebase-auth.js'),import(base+'firebase-database.js')]);
      state.fb={...db};state.auth=auth.getAuth(app.initializeApp(conf));state.db=db.getDatabase();
      await auth.setPersistence(state.auth,auth.browserLocalPersistence);
      await state.auth.authStateReady();
      const user=state.auth.currentUser|| (await auth.signInAnonymously(state.auth)).user;
      state.uid=user.uid;
      db.onValue(db.ref(state.db,'.info/connected'),s=>{state.connected=s.val()===true;if(state.ready){status(state.connected?'Realtime terhubung · '+state.actorName:'Offline: transaksi hanya dapat dibaca. Jangan menambah catatan.',!state.connected)} });
      db.onValue(db.ref(state.db,'requests/'+state.uid),s=>{if(s.exists()){state.requests[state.uid]=s.val();if(!state.ready)requestScreen()}},()=>{});
      db.onValue(db.ref(state.db,'staff/'+state.uid),memberChanged,e=>screen('Gagal memeriksa izin',e.message));
      window.setInterval(()=>{if(state.deferred&&state.pending===0&&!state.modalOpen?.())showCurrent()},900);
    }catch(e){screen('Gagal menghubungkan Firebase',e.message+' · Periksa konfigurasi, Anonymous Authentication, domain resmi, serta koneksi internet.','<button id="firebase-retry">Coba lagi</button>')}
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
      const history=item.history||[];
      if(history.length&&(!current||history.length>(current.history||[]).length)){
        const h=history[history.length-1];if(h){h.byUid=state.uid;h.byName=member.name}
      }
      // Trace every new payment to the approved device, not just the order's latest editor.
      const previousPaymentIds=new Set((current?.payments||[]).map(p=>p.id));
      for(const p of item.payments||[]){
        if(!previousPaymentIds.has(p.id)){p.byUid=state.uid;p.byName=member.name}
      }
    }
    const auditId=state.fb.push(state.fb.ref(state.db,'activity')).key;
    const event={actorUid:state.uid,actorName:member.name,entity:kind,targetId:id,action:actionName(change),at:state.fb.serverTimestamp()};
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
      const confirmed=await state.fb.get(state.fb.ref(state.db,'data'));
      state.remote=confirmed.val()||{};
    });
    state.queue=work;
    work.then(()=>{state.pending--;if(state.pending===0){status('Tersimpan realtime · '+state.actorName);showCurrent() }},e=>{
      state.pending=Math.max(0,state.pending-1);state.blocked=true;
      status('GAGAL SIMPAN: '+e.message+'. Jangan lanjutkan transaksi; ekspor data lalu muat ulang.',true);
    });
    return work;
  }
  function renderOwnerOverlay(){
    if(state.role!=='admin')return;
    const waiting=Object.entries(state.requests).filter(([uid])=>!state.staff[uid]);
    const staff=Object.entries(state.staff);
    const rows=waiting.map(([uid,req])=>`<div class="firebase-row"><div><strong>${esc(req.name)}</strong><small>ID: ${esc(uid.slice(0,10))}…</small></div><button data-fb-action="approve" data-uid="${esc(uid)}">Setujui karyawan</button></div>`).join('')||'<p class="firebase-empty">Tidak ada perangkat baru.</p>';
    const personnel=staff.map(([uid,x])=>`<div class="firebase-row"><div><strong>${esc(x.name)}</strong> <span class="firebase-pill">${esc(x.role==='owner'?'Owner':'Karyawan')}</span><small>${x.active?'Aktif':'Nonaktif'} · ${esc(uid.slice(0,10))}…</small></div>${x.role==='staff'?`<button data-fb-action="toggle" data-uid="${esc(uid)}">${x.active?'Nonaktifkan':'Aktifkan'}</button>`:''}</div>`).join('');
    const acts=state.activity.slice(0,50).map(e=>`<div class="firebase-row"><div><strong>${esc(e.actorName||e.actorUid)}</strong> · ${esc(e.action)} ${esc(e.entity)} <strong>${esc(e.targetId)}</strong><small>${Number.isFinite(+e.at)?new Date(e.at).toLocaleString('id-ID'):'—'}</small></div></div>`).join('')||'<p class="firebase-empty">Belum ada aktivitas yang tercatat.</p>';
    openOverlay(`<div class="firebase-actions"><h2>Tim & Aktivitas Realtime</h2><button class="firebase-close" data-fb-action="close">Tutup</button></div><h3>Permintaan persetujuan (${waiting.length})</h3>${rows}<h3>Perangkat yang disetujui (${staff.length})</h3>${personnel}<h3>Aktivitas terbaru</h3>${acts}<p class="cloud-note">Jejak aktivitas menunjukkan identitas Firebase perangkat dan nama yang disetujui owner. Ini bukan verifikasi biometrik identitas manusia.</p>`);
  }
  async function approve(uid){if(state.role!=='admin'||!state.requests[uid]||state.staff[uid])return;const name=state.requests[uid].name;
    if(!confirm(`Izinkan perangkat atas nama ${name} sebagai KARYAWAN?`))return;
    await state.fb.set(state.fb.ref(state.db,'staff/'+uid),{name,role:'staff',active:true,approvedAt:state.fb.serverTimestamp()});
  }
  async function toggle(uid){const staff=state.staff[uid];if(!staff||staff.role!=='staff'||state.role!=='admin')return;
    if(!confirm(`${staff.active?'Nonaktifkan':'Aktifkan'} akses ${staff.name}?`))return;
    await state.fb.update(state.fb.ref(state.db,'staff/'+uid),{active:!staff.active});
  }
  document.addEventListener('submit',async e=>{
    if(e.target.id!=='firebase-request')return;e.preventDefault();e.stopImmediatePropagation();
    const name=String(new FormData(e.target).get('employee')||'').trim();if(name.length<2||name.length>60)return;
    e.target.querySelector('button').disabled=true;
    try{await state.fb.set(state.fb.ref(state.db,'requests/'+state.uid),{name,createdAt:state.fb.serverTimestamp()});requestScreen('Permintaan berhasil dikirim.')}catch(err){document.getElementById('firebase-error').textContent=err.message;e.target.querySelector('button').disabled=false}
  },true);
  document.addEventListener('click',async e=>{
    if(e.target.id==='firebase-retry'){location.reload();return}
    const b=e.target.closest('[data-fb-action]');if(!b)return;e.preventDefault();e.stopImmediatePropagation();
    const op=b.dataset.fbAction,uid=b.dataset.uid;
    try{if(op==='close')closeOverlay();if(op==='approve')await approve(uid);if(op==='toggle')await toggle(uid)}catch(err){alert('Gagal: '+err.message)}
  },true);
  window.BILAS_CLOUD_BRIDGE={boot,commit,get ready(){return state.ready&&state.connected},get blocked(){return state.blocked||!state.connected},get role(){return state.role},get actorName(){return state.actorName},get pending(){return state.pending},showTeam:renderOwnerOverlay,
    logout(){/* Perangkat tetap terdaftar; tanpa log-out untuk alur tanpa login. */alert('Perangkat ini menggunakan akses tanpa login. Owner dapat menonaktifkan perangkat dari menu Tim & Aktivitas.');}}
})();
