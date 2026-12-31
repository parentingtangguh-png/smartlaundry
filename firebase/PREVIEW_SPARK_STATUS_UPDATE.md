# Audit alur kerja 18 layanan Smart Laundry — Firebase Spark

**Tanggal: 31 Desember 2026.** Seluruh alur sudah disesuaikan dalam kode preview Firebase dan backend kandidat. Firebase **Spark Free** tetap dipakai, tanpa Cloudflare atau Blaze sebagai syarat untuk membaca pesanan. **Aktivasi lompatan status di preview memerlukan pembaruan Firebase Rules oleh Owner; jangan menyatakan sudah live sebelum itu.**

## Matriks alur

Kode status teknis yang sudah ada tetap dipakai: `diterima, dicuci, dikeringkan, disetrika, siap, selesai`. Urutan logis disesuaikan dengan jenis layanan:

| Layanan | Tahap pekerjaan sebelum Siap Diambil |
|---|---|
| Cuci Setrika Reguler, Cuci Setrika Express | Dicuci → Dikeringkan → Disetrika |
| Cuci Kering, Cuci Kering Lipat | Dicuci → Dikeringkan |
| Cuci Basah | Dicuci saja (hasil basah) |
| Setrika Saja, Setrika Express | Disetrika saja |
| Cuci Sprei, Cuci Selimut, Cuci Bed Cover, Cuci Bantal | Dicuci → Dikeringkan |
| Cuci Boneka, Cuci Sepatu, Cuci Tas, Cuci Helm | Dibersihkan → Dikeringkan |
| Cuci Gorden, Cuci Karpet | Dicuci → Dikeringkan |
| Dry Clean Jas | Dry Clean → Finishing |

Semua proses berawal pada **Diterima**, kemudian berakhir pada **Siap Diambil → Selesai**. Lipat/rapikan tanpa proses setrika tidak ditulis sebagai `disetrika`. Untuk jasa pembersihan dan dry clean, nama status **di tampilan pesanan** dijelaskan sebagai “Dibersihkan”, “Dry Clean”, atau “Finishing”; status internal RTDB tetap `dicuci/dikeringkan` agar kompatibel dengan data dan laporan sebelumnya.

**Pesanan campuran**: aplikasi dan backend kandidat menghitung gabungan tahap yang dibutuhkan setiap jenis layanan dalam satu pesanan (contoh Cuci Basah + Setrika Saja → Dicuci → Disetrika). Namun **RTDB Rules Spark kandidat membolehkan lompatan khusus hanya untuk satu jenis layanan**: aturan RTDB tidak dapat memverifikasi penggabungan daftar layanan arbitrer secara andal. Karena itu preview akan menolak lompatan pada pesanan campuran sampai backend berwenang diaktifkan; lebih aman daripada mencatat proses yang salah. Pesanan campuran yang menjalani seluruh tahap normal tetap dapat berjalan.

**Layanan historis yang namanya tidak dikenali** kembali ke seluruh tahap standar tanpa menebak aktivitasnya. Untuk pesanan lama yang terlanjur berada di tahap tak sesuai, tombol berikutnya melanjutkan ke tahap logis berikut yang belum dilalui, dan tidak menghapus riwayat lama.

## Status aktif versus kandidat

- Kode HTML/JS preview yang baru *menampilkan alur logis*, tetapi `window.SMART_LAUNDRY_WORKFLOW_RULES_READY = false` pada `preview/firebase/firebase-config.js` **menolak lompatan status** sampai aturan ditinjau dan diterapkan. Ini mencegah kehilangan perubahan saat Firebase menolak penulisan.
- Aturan khusus telah disiapkan dalam [preview-spark.rules.json](preview-spark.rules.json). Berbeda dengan [database.rules.json](database.rules.json) yang disiapkan untuk backend server-only, file Spark preview masih mengizinkan perubahan pesanan dari browser yang memenuhi Rules. **Jangan pernah menimpa satu file aturan dengan file lain tanpa review dan backup.**
- Sebelum mengaktifkan flag preview, Owner harus **mencadangkan Rules Firebase live**, membandingkan dengan kandidat Spark, menambahkan hanya ekspresi perubahan status yang telah lulus emulator, menerapkannya, kemudian menguji satu order contoh untuk setiap kategori dari akun Karyawan dan Owner. Jangan menyentuh data pembayaran atau hak akses `staff`.
- Pengujian keamanan kandidat: 61 skenario server-only di `firebase/tests/security-rules.mjs`, 50 skenario akses Spark preview di `firebase/tests/preview-security-rules.mjs`, dan tes alur khusus di `firebase/tests/preview-ironing-rules.mjs` (nama berkas lama, cakupannya sekarang seluruh kelompok layanan). Tes domain/frontend semua 18 jenis ada di `test_iron_status.cjs`.

## Batasan keamanan

Ini adalah pembetulan *alur kerja*, **bukan pengaktifan audit keuangan anti-manipulasi**. Riwayat pembayaran versi preview masih ditulis oleh browser sesuai Security Rules yang live. Jangan gunakan preview untuk transaksi pelanggan nyata sebelum ketentuan keamanan finansial diputuskan dan diuji.

Aplikasi POS utama di root GitHub Pages tidak berubah; Firebase tetap Spark.
