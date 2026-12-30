# Smart Laundry — backend pembayaran dengan Firebase Spark + Cloudflare Workers Free

**Status: kode tersedia dan lolos uji mock/emulator; belum dideploy.** Firebase tetap pada paket **Spark / Rp0**. Tidak perlu membuka billing Firebase maupun memakai Cloud Functions. Worker memakai **Cloudflare Workers Free**, layanan pihak ketiga gratis dengan kuota tersendiri.

## Mengapa Worker?

Firebase **Cloud Functions memerlukan Blaze**, jadi prototipe di `functions/index.js` **tidak dipakai**. Untuk menjamin nominal pembayaran dan jejak status yang dibuat oleh kode server, diperlukan proses backend di luar browser. Worker gratis menangani tiga operasi yang sudah dikembangkan: `createOrder`, `advanceOrderStatus`, dan `recordPayment`.

Server memverifikasi tanda tangan ID token Google terhadap kunci publik Google, mencocokkan UID dan email dengan `staff/{uid}`, membaca harga dari database, menghitung sisa di server, lalu mengubah order dengan Firebase REST **ETag + If-Match (compare-and-set)**. Jika ada dua kasir sekaligus, operasi yang stale akan dihitung ulang sebelum commit; pembayaran melebihi saldo ditolak. Audit utama tersimpan bersama order dalam perubahan atomik (`auditEvents`), sementara `secureActivity` merupakan salinan idempoten untuk daftar Owner.

**Kunci layanan Firebase berada HANYA di Cloudflare Secrets**, tidak di GitHub, situs statis, browser, atau percakapan ChatGPT. Server Worker memiliki akses tingkat admin, sehingga Cloudflare account harus dilindungi dengan MFA dan hak akses seminimal mungkin. Data pelanggan serta ID token akan melewati server Cloudflare; pertimbangkan aspek privasi dan perjanjian layanan.

## Apa yang telah disiapkan

- `worker/src/index.mjs`: HTTP backend, CORS khusus domain Smart Laundry, UID Google, ETag atomic CAS, audit.
- `worker/src/security.mjs`: verifikasi tanda tangan Firebase ID token Google dan pembuatan token akses OAuth2 untuk RTDB dari secret.
- `functions/ledger-core.cjs`: aturan bisnis murni di server yang digunakan Worker.
- `staging/firebase/firebase.js`: memakai API Worker untuk pesanan/status/pembayaran; **menolak transaksi jika alamat Worker belum dikonfigurasi**.
- `firebase/database.rules.json`: kandidat rules yang melarang browser mengedit pesanan dan `secureActivity`.
- `worker/test/backend.test.mjs`: uji tanpa Firebase asli/secret. `firebase/tests/security-rules.mjs`: pemeriksaan hak akses di Emulator.
- `firebase.json` sengaja **tidak memuat target Cloud Functions**, agar tidak ada instruksi deployment Blaze.

## Setup hanya setelah Anda membuat akun Cloudflare gratis

1. Buat akun **Cloudflare Free**, aktifkan MFA, dan buka **Workers & Pages**. Pastikan pilihan paket tetap Free, **jangan** memilih Workers Paid.
2. Pada komputer sendiri dengan Node.js dan Git terpasang, checkout branch `feature/firebase-realtime`, lalu:
   ```bash
   cd worker
   npm install
   npx wrangler login
   npx wrangler secret put SMART_LAUNDRY_SERVICE_ACCOUNT_JSON
   npx wrangler deploy
   ```
   *Langkah secret:* Firebase Console → Project settings → Service accounts → Generate new private key, simpan **di komputer pribadi**, lalu berikan isi berkas JSON **hanya** pada prompt Wrangler lokal. Jangan unggah kunci ke chat/GitHub/email. Setelah selesai, hapus salinan tak diperlukan secara aman. Kebijakan organisasi Google mungkin melarang pembuatan kunci baru; jangan melemahkan aturan organisasi untuk mengakalinya.
3. Catat alamat `https://...workers.dev` yang diberikan Cloudflare. **Boleh berikan hanya URL publik ini**, tanpa token atau private key. URL akan dimasukkan ke `window.SMART_LAUNDRY_BACKEND_URL` pada file `staging/firebase/firebase-config.js`. Browser Owner dan Karyawan tetap memakai Firebase Google Auth yang sama.
4. Verifikasi keamanan Worker dalam lingkungan percobaan menggunakan akun Firebase yang disetujui. Aktifkan rules baru **secara serentak** dengan publikasi kode klien yang sudah diarahkan ke Worker saat periode pemeliharaan. Jika Rules baru dipasang sebelum Worker siap, aplikasi preview lama akan gagal menulis.
5. Setelah semua uji, backup & restore serta rekonsiliasi kas, baru pertimbangkan promosi aplikasi utama. **Jangan** gunakan data pelanggan nyata sebelum GO.

## Pengujian

```bash
node --test worker/test/backend.test.mjs
npm --prefix functions test
python3 test_firebase_static.py
# Emulator rules: mengikuti workflow .github/workflows/firebase-security-emulator.yml
```

## Batasan yang harus dipahami

- **Tidak ada biaya Firebase Blaze.** Cloudflare Workers Free memiliki kuota **100.000 request/hari dan 10 ms waktu CPU/permintaan** (dapat berubah); saat kuota habis, permintaan akan gagal, bukan menaikkan paket secara otomatis. Worker belum diuji pada latensi/cpu Cloudflare asli, sehingga belum dijamin memenuhi batas 10 ms pada semua jaringan. [Cloudflare Workers pricing](https://www.cloudflare.com/plans/developer-platform-pricing/).
- Jika Workers Free dihentikan, mencapai limit, secret kedaluwarsa atau jaringan putus, transaksi akan gagal tertutup. Harus tersedia SOP manual dan backup.
- Tidak ada jaminan pembayaran tunai/Transfer/QRIS benar-benar diterima secara fisik: operator terautentikasi masih bisa memasukkan pembayaran palsu. Diperlukan rekonsiliasi.
- Pembayaran/aktivitas sebelum cutover berstatus catatan lama, bukan audit tepercaya yang otomatis tervalidasi.
- Tidak ada akses Cloudflare pada konektor saat ini; **backend belum bisa di-deploy dari chat**. Pemilik mengerjakan pengaturan akun Cloudflare dan secret; kode GitHub dapat saya lanjutkan.
- Bila Anda **tidak ingin memakai penyedia backend pihak ketiga**, opsi hanya Firebase Spark adalah Rules client-side dengan perlindungan lebih terbatas; saya tidak akan menyebutnya audit anti-manipulasi sepenuhnya.

**Keputusan rilis: NO-GO** sampai Worker benar-benar live, rules live cocok, dan uji pembayaran dua akun lulus.
