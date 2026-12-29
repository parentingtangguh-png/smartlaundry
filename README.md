# Smart Laundry

Workspace resmi pengembangan aplikasi laundry (benchmark fungsional Smartlink, implementasi independen).

**Gate saat ini: NO-GO — PRD v2.0 81/100 (audit desain sebelumnya).** Target PRD v3.0 ≥95/100 dan semua hard gate lulus. Tidak ada klaim kelulusan sebelum evidence tersedia.

## Aturan kerja
- Baseline historis tidak ditimpa; setiap revisi memiliki ID temuan, acceptance criteria, bukti dan status.
- Repo ini adalah sumber acuan kerja; perubahan berikutnya melalui branch/PR dengan review. Tidak ada deploy otomatis, perubahan database produksi, atau secret di repo publik.
- Pisahkan Development Ready, Staging Ready, Production Ready.
- Seluruh 128 temuan awal, 10 kelompok residual, 89 layar dan seluruh operasi wajib ditelusuri; tidak boleh menutup temuan hanya karena dokumentasi bertambah.
- Gunakan data sintetis, bukan data pelanggan, token atau kredensial nyata.

Lihat `docs/v3/` untuk paket rekonstruksi dan bukti verifikasi ketika tersedia.

## Demo aplikasi web — Smart Laundry (MVP)

Kode aplikasi saat ini tersedia di [index.html](./index.html). Demo GitHub Pages direncanakan pada:

**https://parentingtangguh-png.github.io/smartlaundry/**

Deployment statis diatur oleh [workflow Pages](./.github/workflows/pages.yml) dari branch `main`. Status deployment harus dicek di tab **Actions** dan **Settings → Pages**; URL di atas bukan bukti bahwa site telah aktif.

Fitur MVP: dashboard, transaksi laundry kiloan/satuan, pelanggan, layanan dan harga, tahapan pengerjaan, pembayaran DP/pelunasan (pencatatan manual), nota cetak, tautan WhatsApp, pengeluaran, laporan, ekspor CSV, serta backup/impor JSON.

**Peringatan keamanan:** Ini **demo publik** dan **bukan aplikasi siap produksi**. Data tersimpan hanya pada `localStorage` browser pengguna, belum ada login, kontrol akses, server, enkripsi backend, dan sinkronisasi. Jangan masukkan data pelanggan asli/sensitif sampai implementasi keamanan, privasi, dan backup yang sesuai selesai. Catatan **NO-GO** pada bagian atas tidak berubah dengan adanya demo ini.

### Aktivasi GitHub Pages pertama kali

Saat pertama diterapkan pada repository baru, workflow mungkin gagal pada tahap **Configure Pages** dengan pesan `Resource not accessible by integration`. Ini berarti token workflow tidak diizinkan untuk membuat situs Pages baru; bukan kegagalan build aplikasi.

Pemilik repository perlu sekali saja:

1. Buka **Settings → Pages** pada repository.
2. Di bagian **Build and deployment**, ubah **Source** menjadi **GitHub Actions**.
3. Buka tab **Actions → Publish Smart Laundry to GitHub Pages**, lalu **Re-run all jobs** (atau jalankan workflow secara manual).
4. Pastikan job `deploy` berstatus **Success** sebelum membagikan alamat demo.

Tautan pengaturan: https://github.com/parentingtangguh-png/smartlaundry/settings/pages


### Nama aplikasi
Nama resmi dan tampilan publik adalah **Smart Laundry**. Kunci penyimpanan browser lawas `bilas-pos-v1` sengaja dipertahankan agar riwayat data lokal dan backup lama tetap kompatibel. Perubahan ini tidak mengubah status NO-GO untuk produksi.
