# Smart Laundry Realtime — staging (Firebase)

**Status: STAGING ONLY — belum tersambung ke proyek Firebase dan tidak live.**

**Keputusan penyimpanan:** Firebase Realtime Database adalah sumber kebenaran tunggal untuk pelanggan, layanan, transaksi, pembayaran, pengeluaran, dan pengaturan. Tidak ada lagi fallback penyimpanan data bisnis ke browser pada staging. Bila Firebase tidak siap, transaksi diblokir dan halaman menampilkan petunjuk koneksi. Firebase Anonymous Auth dapat menyimpan sesi perangkat di browser, tetapi itu **bukan penyimpanan data transaksi**. Backup JSON hanya diunduh atas tindakan owner, bukan disimpan otomatis di browser.

**Data lokal versi sebelumnya tidak diunggah otomatis** untuk menghindari duplikasi dan terungkapnya data yang mungkin tidak sengaja. Impor massal dinonaktifkan sampai tersedia proses migrasi manual yang dapat diaudit dan diuji.

UI transaksi Smart Laundry di `app.js` disambungkan melalui `firebase.js` ke Firebase Realtime Database dengan SDK modular JavaScript **13.5.1** yang dipatok, sehingga owner & karyawan melihat data yang sama seketika di beberapa perangkat. Tidak ada login email atau password untuk pengguna: Firebase Auth membuat **identitas anonim perangkat secara otomatis**. Setiap perangkat wajib **disetujui owner terlebih dahulu**.

## Prasyarat Firebase

1. Buat proyek Firebase baru khusus Smart Laundry; jangan gunakan proyek lain tanpa izin pemilik. Perhatikan batas paket/gratis dan biaya penggunaan.
2. Daftarkan **Web App**. Catat `apiKey`, `authDomain`, `databaseURL`, `projectId`, `appId`. Data konfigurasi web bukan kunci rahasia, tetapi **jangan masukkan private key, token admin, credential service account** ke GitHub.
3. Aktifkan **Authentication → Sign-in method → Anonymous**.
4. Buat **Realtime Database** (region Asia tenggara bila tersedia), pilih aturan terkunci saat pembuatan. Tempel isi [`firebase/database.rules.json`](../../firebase/database.rules.json) ke **Realtime Database → Rules** lalu Publish. Jangan gunakan test mode publik.
5. Tambahkan domain GitHub Pages `parentingtangguh-png.github.io` sebagai domain yang diizinkan di **Authentication → Settings → Authorized domains**. Untuk uji di localhost, tambahkan `localhost` secara eksplisit apabila tidak tersedia.
6. Isi lima nilai konfigurasi Web App pada `firebase-config.js` sebelum menjalankan versi staging. Jangan mengira Project ID saja cukup. `databaseURL` harus disalin persis dari Realtime Database. Jalankan melalui HTTPS atau `http://localhost`, bukan `file://`. Situs GitHub Pages live di root (`main`) tetap tidak diubah oleh branch ini.

## Aktivasi perangkat owner pertama kali

1. Buka staging melalui host HTTPS / localhost, aktifkan identitas anonim otomatis. Perangkat owner akan menampilkan **ID perangkat** (`auth.uid`).
2. Buka Firebase Console → Realtime Database → Data. Buat node `staff/<OWNER_UID>` secara **manual melalui Firebase Console** (console menggunakan izin admin) dengan nilai:

   ```json
   { "name": "Owner Laundry", "role": "owner", "active": true }
   ```

3. Kembali ke perangkat owner; tampilan dashboard akan muncul otomatis setelah membership terlihat di database.
4. Owner membuat beberapa layanan melalui menu **Layanan & Harga**. Data cloud baru sengaja **kosong**, tidak memakai data demo pelanggan sebagai data nyata.

## Perangkat karyawan

1. Karyawan membuka situs staging pada HP-nya. Identitas anonim dibuat otomatis tanpa form login.
2. Masukkan nama pada **Ajukan akses perangkat**. Karyawan belum bisa melihat pelanggan atau pesanan sampai owner menyetujui.
3. Di perangkat owner pilih **Tim & Aktivitas** → **Setujui karyawan**. Perangkat akan memperoleh role `staff` dan data laundry muncul otomatis, tanpa refresh/login manual.
4. Owner dapat menonaktifkan perangkat lewat menu yang sama; akses database diblokir berdasarkan security rules.
5. Jika browser direset/dihapus data situsnya, UID anonim berubah dan memerlukan persetujuan ulang.

## Pelacakan catatan dan sinkronisasi

- Setiap pelanggan, pesanan, pembayaran, dan perubahan status menyimpan `createdByUid`, `createdByName`, `updatedByUid`, `updatedByName`, `updatedAt`, dan `revision` (dibatasi rules); riwayat status mencantumkan nama pencatat.
- Owner membuka menu **Tim & Aktivitas** untuk melihat aktivitas terbaru (hingga 100 aktivitas terakhir yang diambil; di overlay ditampilkan 50) dan menyetujui perangkat baru.
- `onValue` mendengarkan perubahan data Realtime Database sehingga dashboard berubah di perangkat lain. Perubahan disimpan dengan `update()` multi-path atomik untuk data+aktivitas.
- Revisi per-entitas dan pengecekan snapshot memblokir penimpaan jika dua perangkat mengubah entitas yang sama secara bersamaan. Jika ada konflik, aplikasi menghentikan perubahan, memberikan pesan jelas, dan meminta refresh.
- **Tidak menjanjikan offline sync**: saat offline aplikasi bersifat baca-saja. Koneksi internet diperlukan saat mencatat transaksi dan sinkronisasi. Ekspor JSON dari UI tetap bisa dilakukan sebagai cadangan.

## Pengujian aturan Firebase (emulator lokal)

- Aturan di `firebase/database.rules.json` diperketat: memvalidasi kolom utama transaksi, angka dan tarif positif, nilai pembayaran historis tidak boleh diganti, serta membatasi pemberian role owner dari klien.
- Sebanyak **30 pemeriksaan** izin akses dan struktur data telah **lulus** pada Firebase Realtime Database Emulator menggunakan project tiruan `demo-smart-laundry-test`. Tidak ada akses ke database produksi saat pengujian.
- Pengujian dapat diulang lewat workflow `.github/workflows/firebase-security-emulator.yml` dan kode `firebase/tests/security-rules.mjs`.
- **File aturan terbaru berbeda dari draf awal yang sempat disalin ke Firebase Console.** Sebelum uji coba, ganti seluruh isi editor Rules dengan versi terbaru dari GitHub lalu Publish.
- Kelulusan emulator **bukan** jaminan keamanan produksi. Tidak semua manipulasi pembayaran/riwayat dapat dicegah sepenuhnya tanpa backend tepercaya, misalnya percobaan penghapusan sebagian pembayaran dan penyisipan pembayaran pengganti. Jangan masukkan transaksi pelanggan nyata sebelum uji integrasi perangkat serta evaluasi audit pembayaran selesai.

## Batasan keamanan yang wajib diketahui

- **Tidak memakai login harian bukan berarti tanpa autentikasi**: Firebase Anonymous Authentication tetap diperlukan di belakang layar. Persetujuan perangkat dan security rules mencegah akses publik bebas.
- Nama karyawan dibuktikan sebatas **identitas perangkat yang di-approve owner**, bukan jaminan orang yang memegang HP. Jika perangkat dipakai bergantian, owner tidak dapat mengetahui identitas manusia secara pasti. Untuk akuntabilitas lebih kuat tambahkan PIN staf / verifikasi per shift.
- Aktivitas klien belum merupakan *tamper-proof audit log*. Untuk audit operasional yang lebih kuat diperlukan backend tepercaya/Cloud Functions untuk menghasilkan event transaksi dari sisi server.
- Validasi skema bisnis masih perlu diperketat, terutama pembatalan, koreksi pembayaran, dan pembatasan nilai. Jangan gunakan data pelanggan nyata sebelum uji keamanan serta pengujian lintas perangkat lulus.
- Satu proyek Firebase diperlukan (belum ada yang terhubung). **Jangan merge ke `main` sebelum backend aktif, security rules terpasang, dan pengujian integrasi berhasil.**

## Checklist penerimaan sebelum live

- [ ] Firebase project dibuat dan region/biaya disetujui.
- [ ] Anonymous Authentication + Realtime Database aktif, konfigurasi dan security rules terpasang.
- [ ] Owner awal berhasil di-bootstrap; karyawan belum disetujui tidak bisa membaca `/data`.
- [ ] Karyawan baru mendapat akses hanya setelah owner menyetujui.
- [ ] Pemisahan hak: karyawan tidak dapat mengubah layanan, pengeluaran, atau pengaturan lewat direct SDK request.
- [ ] Membuat pesanan di HP A langsung muncul di HP owner B.
- [ ] Uji dua perangkat mengubah pesanan sama; revisi lama harus ditolak, tidak ada data hilang.
- [ ] Bukti pencatat (UID, nama, waktu) terlihat owner dan timestamp server tervalidasi.
- [ ] Uji pencabutan perangkat, putus internet, dan pencadangan.
- [ ] Tinjauan keamanan + persetujuan eksplisit sebelum penggabungan `main`.

**Rujukan resmi:**
- [Firebase Authentication anonim](https://firebase.google.com/docs/auth/web/anonymous-auth)
- [Firebase Realtime Database web](https://firebase.google.com/docs/database/web/read-and-write)
- [Database Security Rules](https://firebase.google.com/docs/database/security)
- [SDK modular CDN](https://firebase.google.com/docs/web/alt-setup)
