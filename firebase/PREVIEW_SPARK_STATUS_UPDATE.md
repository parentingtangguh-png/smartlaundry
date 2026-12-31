# Aktivasi alur Setrika Saja di Firebase Spark (preview saja)

## Status saat ini

- UI Aktivitas sudah menampilkan pelaku, tindakan, kode pesanan, nominal/metode jika ada, dan waktu pada baris terpisah.
- Kode aplikasi sudah menyiapkan alur **Diterima → Disetrika → Siap Diambil → Selesai** untuk pesanan **tepat satu layanan** bernama `Setrika Saja` atau `Setrika Express`. Layanan campuran, Cuci Setrika dan layanan lain tetap melalui tahap normal.
- **Penting:** Browser preview masih membatasi lompatan status ini melalui `SMART_LAUNDRY_IRONING_RULES_READY = false` agar tidak terjadi gagal-simpan sebelum Firebase Rules mengizinkan transisi baru.
- Firebase tetap paket **Spark gratis**, tanpa Cloud Functions atau Cloudflare.

## Perubahan Rules yang dibutuhkan oleh Owner

1. Pada Firebase Console → Realtime Database → **Rules**, simpan salinan JSON Rules yang benar-benar aktif sebelum melakukan perubahan. Jangan menghapus `staff`, `orders`, atau database.
2. Pada ekspresi `rules.data.orders.$id[".validate"]`, cari aturan transisi `dikeringkan` ke `disetrika`. Tambahkan **hanya** kondisi izin di bawah sebagai bagian dari rangkaian `||` yang sudah ada:

```text
|| (
  (data.child('status').val() === 'diterima' || data.child('status').val() === 'dicuci')
  && newData.child('status').val() === 'disetrika'
  && data.child('items').hasChild('0')
  && !data.child('items').hasChild('1')
  && (
    data.child('items').child('0').child('name').val() === 'Setrika Saja'
    || data.child('items').child('0').child('name').val() === 'Setrika Express'
  )
)
```

3. Aturan ini mengizinkan lompatan hanya untuk pesanan satu baris layanan setrika, bukan Cuci Setrika Reguler atau pesanan campuran. Rules harus tetap mewajibkan UID karyawan aktif, revision, riwayat status dan rekam pembayaran yang tidak berubah. **Jangan** mengganti Rules backend-only (`.write:false` untuk pesanan) dengan Rules lama yang mengizinkan browser menulis.
4. Contoh file Rules Spark lengkap untuk **referensi dan pengujian**, bukan untuk langsung menimpa Rules Anda tanpa pengecekan: [preview-spark.rules.json](preview-spark.rules.json). File ini disusun dari snapshot versi preview yang mengizinkan klien menulis pesanan. Jangan pakai file itu untuk mengganti aturan yang sudah lebih ketat.
5. Setelah menyimpan dan mempublikasikan Rules yang benar, minta pembaruan fitur `SMART_LAUNDRY_IRONING_RULES_READY` ke `true` pada `preview/firebase/firebase-config.js`. Uji satu pesanan percobaan dengan layanan Setrika Saja, lalu pastikan riwayat hanya menampilkan **Diterima → Disetrika**, tanpa status cuci/kering palsu.

## Pengujian otomatis

- `firebase/tests/preview-security-rules.mjs` menguji regresi 50 kontrol akses lama.
- `firebase/tests/preview-ironing-rules.mjs` menguji transisi yang boleh/tidak boleh.
- `test_iron_status.cjs` menguji frontend dan validasi domain backend.
- CI: `.github/workflows/firebase-security-emulator.yml` dan `firebase-staging-checks.yml`.

**Batasan:** Rules Spark dan audit klien belum setara audit pembayaran backend yang tidak dapat dimanipulasi. Tidak ada data transaksi yang diubah atau dihapus dalam pekerjaan ini.
