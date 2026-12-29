# Bilas POS Cloud — staging (belum live)

UI diperoleh dari demo Bilas POS di root repo, dengan tambahan login email/password Supabase, peran admin/kasir, dan penyimpanan snapshot online dengan pemeriksaan nomor revisi. Pengembangan dilakukan di branch terpisah agar demo live tidak berubah.

## Penyiapan yang masih diperlukan

1. Buat **proyek Supabase khusus laundry**, jangan memakai database FLAF, SIP SMA, sip-mandiri, atau smk-platform.
2. Tinjau dan jalankan `supabase/schema.sql` di proyek baru, lalu `supabase/bootstrap.example.sql` (tanpa data pelanggan nyata).
3. Buat akun admin/kasir di Supabase Authentication. Tambah ke `laundry_staff` melalui SQL Editor, jangan melalui signup publik.
4. Isi `staging/cloud/cloud-config.js` dengan Project URL dan **publishable key**, bukan service_role/secret key. Pastikan redirect Site URL/Auth benar.
5. Uji login salah, user nonstaf, pembatasan peran, transaksi di dua browser, update versi bersamaan, dan denial RLS. Jalankan security advisors sebelum merge atau deploy.

## Batasan dan keamanan

**Jangan gunakan data pelanggan asli sebelum audit selesai.** Penyimpanan saat ini masih satu snapshot JSONB per outlet (bukan database transaksi ter-normalisasi), dan sinkronisasi menggunakan polling 15 detik + optimistic concurrency, bukan realtime lengkap. Saat konflik atau gagal menyimpan, aplikasi memblokir operasi dan menampilkan tombol reload; cadangan JSON lokal dapat diekspor untuk pemulihan.

Belum ada ledger pembayaran immutable, audit log server, validasi total transaksi di server, penanganan konflik tingkat record, mekanisme pemulihan data yang teruji, pengujian RLS lintas pengguna, dan hardening autentikasi. README root yang menandai status NO-GO tetap berlaku. Ini fondasi MVP untuk diuji, **bukan produksi siap pakai**.
