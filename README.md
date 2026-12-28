# SmartLaundry

Workspace resmi pengembangan aplikasi laundry (benchmark fungsional Smartlink, implementasi independen).

**Gate saat ini: NO-GO — PRD v2.0 81/100 (audit desain sebelumnya).** Target PRD v3.0 ≥95/100 dan semua hard gate lulus. Tidak ada klaim kelulusan sebelum evidence tersedia.

## Aturan kerja
- Baseline historis tidak ditimpa; setiap revisi memiliki ID temuan, acceptance criteria, bukti dan status.
- Repo ini adalah sumber acuan kerja; perubahan berikutnya melalui branch/PR dengan review. Tidak ada deploy otomatis, perubahan database produksi, atau secret di repo publik.
- Pisahkan Development Ready, Staging Ready, Production Ready.
- Seluruh 128 temuan awal, 10 kelompok residual, 89 layar dan seluruh operasi wajib ditelusuri; tidak boleh menutup temuan hanya karena dokumentasi bertambah.
- Gunakan data sintetis, bukan data pelanggan, token atau kredensial nyata.

Lihat `docs/v3/` untuk paket rekonstruksi dan bukti verifikasi ketika tersedia.