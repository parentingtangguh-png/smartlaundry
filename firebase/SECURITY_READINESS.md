# Audit keamanan & kesiapan rilis Smart Laundry Realtime

Tanggal review: 30 Desember 2026  
Lingkup: Firebase Realtime Database, Firebase Google Authentication, POS uji pada `/preview/firebase/`, dan jalur deployment GitHub Pages.  
**Keputusan: NO-GO untuk transaksi pelanggan nyata; versi uji tetap boleh dipakai dengan data uji.**

## Keputusan arsitektur 31 Desember 2026 — **Spark gratis, tanpa Blaze**

Pemilik memilih **tetap di paket Firebase Spark Free**. Cloud Functions **dibatalkan sebagai target deployment** karena membutuhkan Blaze. Jalur alternatif di cabang `feature/firebase-realtime` sekarang memakai **Cloudflare Workers Free**, backend pihak ketiga gratis yang menangani validasi pembayaran dan pencatatan audit server melalui Firebase RTDB REST dengan transaksi ETag/If-Match. Google ID token diverifikasi terhadap kunci publik Google, akun diverifikasi pada `staff/{uid}`, sedangkan kredensial layanan **hanya boleh disimpan sebagai secret Cloudflare**. Client staging menggunakan URL Worker; tanpa URL transaksi **fail-closed**.

**Belum dideploy atau diuji langsung**: Worker memerlukan akun Cloudflare gratis, secret Firebase yang dikelola pemilik, pengujian live dan cutover RTDB Rules terkoordinasi. Versi preview lama dan root aplikasi utama tidak berubah. Prosedur & batas kuota: [worker/README.md](../worker/README.md). Catatan lama bukan audit server. **NO-GO tetap berlaku** sampai semua tes live dan backup tuntas.

## Pembaruan 31 Desember 2026 — backend kandidat telah dibuat, **belum aktif**

- Di cabang pengembangan sekarang ada `functions/index.js` (Cloud Functions v2), `functions/ledger-core.cjs` (validasi pembayaran/status) dan `functions/test/ledger.test.cjs` (uji fraud/retry/idempotency).
- Backend memproses **pembuatan pesanan, perubahan status, dan pencatatan pembayaran** memakai transaksi pada satu node pesanan. Harga/total/sisa dihitung dari data di server; actor UID/nama dicek berdasarkan Firebase Auth Google dan `staff/`. Riwayat permanen disimpan di `data/orders/{id}/auditEvents`, serta proyeksi audit baru di `secureActivity`.
- Rules kandidat `data/orders/$id/.write=false` menolak **semua** penulisan order dari browser, sedangkan `secureActivity/.write=false` menolak pemalsuan audit. Log lama di `activity` diberi penanda **Catatan Lama**, berbeda dengan **Audit Server**.
- `staging/firebase/firebase.js` kini memakai `httpsCallable` untuk pesanan, status dan pembayaran. Versi preview di cabang main **belum diubah** karena backend belum dipasang di Firebase, sehingga pengguna uji tidak terkunci secara prematur.
- **PENTING: fitur baru belum melindungi database live.** Sebelum menyebut P0 selesai wajib deploy Cloud Functions (Blaze), publikasikan Rules baru, ganti preview dalam jendela pemeliharaan, uji end-to-end dua akun, dan pastikan backup. Prosedur dan batasan lengkap: [functions/README.md](../functions/README.md).
- Pembayaran lama tetap data historis, bukan otomatis menjadi ledger terverifikasi. Transfer/QRIS tetap manual dan memerlukan rekonsiliasi eksternal.

## Bukti yang sudah diverifikasi

- Dari uji pengguna: Google Owner dan Karyawan terpisah berhasil login; 2 akun aktif; 0 permintaan akses; sinkronisasi order, status, DP, dan jejak aktivitas antarbrowser berjalan.
- Firebase Rules lokal diuji menggunakan **Firebase Realtime Database Emulator dan ID proyek demo**, bukan data produksi. Contoh hasil 50 skenario allow/deny: [workflow run 52784965513](https://github.com/parentingtangguh-png/smartlaundry/actions/runs/52784965513).
- Static/JavaScript smoke test: [workflow run 52785028575](https://github.com/parentingtangguh-png/smartlaundry/actions/runs/52785028575).
- Berkas rules yang sedang direview: [firebase/database.rules.json](database.rules.json). **Tidak ada bukti bahwa revisi aturan terakhir telah dipublikasikan ke Firebase Console produksi.** Kode yang ada di GitHub bukan bukti penerapan rules server.
- Penerapan aturan Google Auth saja tidak berarti akun tanpa izin dapat membaca transaksi; rules harus dipublikasikan di server.

## Perbaikan pada cabang pengembangan

1. Aturan akses baca dibuat lebih ketat: owner membaca `data` lengkap; karyawan hanya `orders`, `customers`, `services`, dan `settings` (untuk nota). `expenses` hanya bisa dibaca/ditulis owner. Menu tersembunyi tidak dipakai sebagai pengganti aturan server.
2. Order baru wajib menggunakan harga, nama, unit, dan layanan aktif sesuai data layanan di Firebase; harga/kuantitas item, pelanggan, diskon, ongkos kirim, tanggal dan catatan tidak boleh diubah setelah order tersimpan.
3. Status laundry divalidasi berurutan; perubahan mundur dan loncatan status diuji ditolak.
4. Identitas pada entri riwayat yang sudah ada tidak bisa diubah melalui update biasa; pengujian negatif mencakup revisi lama, nominal pembayaran negatif dan perubahan nominal pembayaran tercatat.
5. Pembacaan data karyawan di aplikasi dipecah per jalur agar kompatibel dengan aturan minimal, termasuk setelah penyimpanan; objek yang mewakili array Firebase dinormalisasi agar detail pesanan dan riwayat pembayaran stabil.
6. CI keamanan emulator dipersiapkan untuk dijalankan pada pull request sebelum promosi ke aplikasi utama.

## Risiko yang belum tuntas (harus diselesaikan sebelum GO)

### P0 — integritas pembayaran dan audit

- **Masih ada batasan dari skema order saat ini:** order merupakan satu objek besar yang dapat diperbarui klien. Validasi anak Firebase tidak dievaluasi pada penghapusan anak; aturan tidak dapat menghitung total pembayaran arbitrer melalui operasi `sum`. Penghapusan sebagian entri pembayaran/riwayat atau manipulasi agregat oleh klien yang disusupi belum dijamin mustahil. Pembayaran yang ditampilkan benar di UI bukan bukti integritas server.
- Jejak `activity` ditulis klien. Penyerang dengan akun valid masih dapat membuat event baru yang mengaku telah melakukan aksi, tanpa membuktikan perubahan pada order yang bersangkutan. Ini bukan audit forensik yang tahan manipulasi.
- Rencana perbaikan: pindahkan pencatatan pembayaran ke ledger append-only dengan aturan create-only dan validasi agregat/rekonsiliasi melalui backend tepercaya (Cloud Functions/Cloud Run atau layanan server lain); catat event audit pada backend yang sama. Uji pembaruan bersamaan, retry, dan idempotency.

### P0 — rules produksi belum diverifikasi

- Setelah file rules diuji lokal, pengelola Firebase harus mempublikasikan revisinya lewat tab Rules dan melakukan uji ulang terhadap akun owner/karyawan aktif; tanpa itu pemisahan baca pengeluaran belum terjamin berlaku di server.
- Verifikasi aturan server dengan Rules Playground dan uji integrasi nyata menggunakan dua akun. Hindari mengganti ke rules `true` untuk debugging.

### P1 — operasional dan privasi

- Belum ada jadwal ekspor dan uji pemulihan backup Firebase; perlu enkripsi dan penyimpanan privat terpisah dari GitHub.
- Belum ada batas penyimpanan data pelanggan, prosedur perubahan/hapus data, atau proses pemulihan owner apabila akun Google utama hilang.
- App Check belum dinyatakan diaktifkan/teruji. Ini perlindungan tambahan dari penyalahgunaan API, **bukan** pengganti Authentication dan Rules.
- Tidak ada antrian transaksi offline; aplikasi memblokir penulisan jika koneksi tidak tersedia. Uji transisi offline, logout mendadak, pembatalan transaksi dan sesi pada perangkat bersama.
- Belum ada uji performa dan beban untuk pertumbuhan transaksi (penggunaan `onValue` secara penuh membutuhkan evaluasi pagination dan query/index).

## Checklist GO/NO-GO

- [x] Login Google dan peran owner/karyawan pada data uji.
- [x] Sinkronisasi order/status/pembayaran pada dua browser selama uji manual.
- [x] Skenario akses negatif dipastikan lulus di Emulator lokal (50 skenario).
- [x] Cabang preview diperbarui untuk pembacaan data terpisah dan array Firebase.
- [ ] **Aturan terbaru diterapkan ke Firebase Console; dicocokkan dengan berkas sumber; akses ditest ulang.**
- [ ] **Ledger pembayaran dan audit yang kuat terhadap manipulasi dari klien dibangun dan diuji.**
- [ ] Backup dipulihkan dari salinan uji, bukan hanya berhasil diekspor.
- [ ] Pengujian konflik dua kasir, login Google berkali-kali, offline, pembatalan dan double-submit.
- [ ] Kebijakan data pelanggan, akun owner cadangan, dan pengamanan akses di perangkat bersama.
- [ ] Uji end-to-end pada versi kandidat yang sama dengan yang akan dirilis.
- [ ] Persetujuan rilis dan rollback plan; baru kemudian gabungkan PR dan ubah root GitHub Pages.

## Urutan rilis aman

1. **Jangan gunakan data pelanggan nyata di preview.** Pastikan data percobaan dibackup privat.
2. Terapkan/validasi rules server terbaru ketika tidak sedang melakukan transaksi; uji owner dan karyawan ulang di preview.
3. Perbaiki arsitektur ledger transaksi/audit dan lakukan pengujian terisolasi. Jangan mengandalkan pembatasan tombol UI.
4. Lengkapi backup/restore dan checklist P1. Pastikan migrasi dari aplikasi root berbasis localStorage tidak kehilangan data lokal yang diperlukan.
5. Setelah semua gerbang GO terpenuhi dan diverifikasi, gabungkan PR secara terkontrol. Jangan mengganti aplikasi utama lebih dahulu.

Sumber resmi: [Firebase RTDB Rules](https://firebase.google.com/docs/database/security) · [Rules API](https://firebase.google.com/docs/reference/security/database) · [Emulator](https://firebase.google.com/docs/rules/emulator-setup).
