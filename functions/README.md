> **PENTING: RENCANA CLOUD FUNCTIONS INI DIARSIPKAN / TIDAK DIPAKAI.** Pemilik Smart Laundry memilih Firebase **Spark gratis** pada 31 Desember 2026. Jangan menjalankan perintah deploy di bawah atau mengaktifkan Blaze. Implementasi yang disiapkan untuk Spark memakai **Cloudflare Workers Free**: lihat [worker/README.md](../worker/README.md). Domain bisnis di `ledger-core.cjs` dipakai bersama, tetapi `functions/index.js` bukan target deployment. Database live dan preview lama belum dimigrasikan.

# Smart Laundry — backend pembayaran dan audit pesanan (kandidat, belum live)

**Status:** siap diuji di emulator / cabang `feature/firebase-realtime`, **BELUM dideploy** ke proyek Firebase. Aplikasi utama di root GitHub Pages tidak berubah. Jangan menyalin aturan baru ke Firebase Console sebelum Cloud Functions tersedia.

## Arsitektur keamanan

- Semua **createOrder**, **advanceOrderStatus**, **recordPayment** diproses oleh **Firebase Cloud Functions generasi 2**, regional `asia-southeast1`, menggunakan Firebase Authentication Google. Backend membaca `staff/{auth.uid}` dari database, memeriksa akun aktif, email terverifikasi dan peran `owner|staff`. Nama/UID dari permintaan browser selalu **diabaikan**.
- Backend membaca tarif layanan saat menciptakan pesanan. Client hanya mengirim `serviceId` dan `qty`; nominal/tagihan dihitung ulang di server. Diskon, ongkos antar, kuantitas, metode dan pembayaran divalidasi.
- Semua modifikasi pesanan menggunakan **Realtime Database transaction pada `data/orders/{id}`**. Setiap perubahan di dalam satu transaksi juga mencatat peristiwa di `auditEvents/{actionId}`, yang tidak dapat dihapus atau diubah oleh browser.
- `payments` adalah catatan pembayaran append-only yang dikendalikan backend; identitas penerima dan waktu berasal dari backend. Sisa tagihan dihitung ulang dari data order dan seluruh pembayaran, termasuk transaksi historis yang sudah ada.
- Permintaan pembayaran memiliki `paymentId` stabil untuk **idempotency**. Permintaan ulang dengan ID/nominal/metode/pelaku yang sama tidak menggandakan pembayaran; permintaan dengan nominal berbeda ditolak.
- Setelah order tersimpan atomik, backend memproyeksikan audit ke `secureActivity/` (hanya backend boleh menulis) untuk daftar aktivitas Owner. Bila proses proyeksi terputus, ID yang sama bisa dicoba ulang; **`auditEvents` dalam order adalah catatan utama**, bukan proyeksi.
- Firebase Rules kandidat menetapkan `data/orders/$id/.write=false`, `secureActivity/.write=false` dan melarang browser membuat aktivitas baru dengan `entity=orders`. Hak baca Owner/Karyawan tetap terpisah. Log lain dalam `activity` tetap *legacy/client-supplied* dan ditandai berbeda pada UI.

## Batasan penting

1. **Belum aktif untuk pengguna nyata.** Kode di GitHub dan emulator tidak mengubah keamanan database live sebelum Functions dideploy, aturan dipublikasikan, serta halaman preview dipindahkan ke kode baru.
2. Catatan pembayaran *sebelum migrasi* merupakan baseline historis: validasi backend melindungi transaksi berikutnya tetapi tidak membuktikan kebenaran nominal lama. Audit historis tidak boleh diberi label Audit Server.
3. Metode `Transfer` dan `QRIS (manual)` adalah **pencatatan manual**, bukan verifikasi pembayaran terhadap bank/payment gateway. Operator yang sah masih bisa mengaku menerima uang yang tidak benar-benar diterima; perlu rekonsiliasi kas/rekening, pembatalan/penyesuaian melalui prosedur backend khusus, dan kebijakan bisnis.
4. Admin SDK/backend memiliki hak tinggi; kendalikan akses IAM dan credential, aktifkan App Check, serta monitor penagihan dan error. Jangan mengunggah kunci service account ke GitHub.
5. Belum ada end-to-end test pada Firebase live untuk Functions + Rules; backup/restore, penanganan pesanan yang gagal parsial, dan rekonsiliasi audit saat gangguan masih wajib sebelum GO produksi.

## Urutan aktivasi aman (jangan dilompati)

1. Tetapkan **jendela pemeliharaan**; hentikan sementara percobaan transaksi. Unduh backup RTDB ke lokasi privat, bukan GitHub. Verifikasi backup berisi `staff`, `data`, `activity`.
2. **Persyaratan biaya:** Cloud Functions mengharuskan paket **Blaze**; pengelola proyek yang memiliki izin billing perlu mengaktifkannya dengan persetujuan biaya dan memasang budget alert. Lihat [Firebase pricing FAQ](https://firebase.google.com/docs/functions/faq-and-troubleshooting).
3. Dari lingkungan pengembang terautentikasi Firebase CLI pada branch `feature/firebase-realtime`, jalankan `npm --prefix functions ci` **setelah membuat dan menyimpan lockfile** (atau `npm install --prefix functions` untuk setup awal), kemudian `firebase deploy --only functions --project smartlaundry-5c0cd`. Pastikan tiga callable berstatus aktif dan log/error bersih. **Jangan menjalankan `firebase deploy --only database` terlebih dahulu.**
4. Setelah Functions berhasil: publikasikan **persis** berkas `firebase/database.rules.json` di Firebase Console → Realtime Database → Rules; aturan ini mengunci order dari browser. Pastikan bukan file rules lama.
5. Publikasikan `staging/firebase/app.js` dan `staging/firebase/firebase.js` versi kandidat ke `preview/firebase/` di GitHub main **setelah aturan dan Functions siap**. Jangan gabungkan PR #2/ubah aplikasi utama.
6. Hard-refresh Owner/Karyawan; uji satu pesanan baru tanpa DP, satu dengan DP, pembayaran sebagian/lunas, dua kasir membayar hampir bersamaan, percobaan retry, perubahan status. Periksa `auditEvents` di order, `secureActivity`, dan kecocokan total/sisa. Gunakan Firebase Rules Playground/emulator untuk percobaan tulis langsung yang harus ditolak.
7. Jika gagal sebelum Rules diaktifkan, rollback cukup batalkan deployment kandidat; bila Rules sudah aktif, **jangan membuka kembali izin order browser** sebagai jalan pintas. Perbaiki backend atau kembalikan konfigurasi rilis dengan evaluasi keamanan, sambil hentikan transaksi.

## Uji lokal tanpa database asli

```bash
npm --prefix functions test
python3 test_firebase_static.py
node test_firebase_unpaid_order.cjs
node test_firebase_optimistic.cjs
node test_firebase_modal.cjs
# Database emulator terisolasi memakai project demo:
npx firebase emulators:exec --only database --project demo-smart-laundry-test \
  --config firebase/emulator-config.json "node firebase/tests/security-rules.mjs"
```

Tidak ada kunci service account di repositori. CI menggunakan emulator `demo-smart-laundry-test`, bukan database live.
