# Smart Laundry

Workspace resmi pengembangan aplikasi laundry (benchmark fungsional Smartlink, implementasi independen).

**Gate saat ini: NO-GO — PRD v2.0 81/100 (audit desain sebelumnya).** Target PRD v3.0 ≥95/100 dan semua hard gate lulus. Tidak ada klaim kelulusan sebelum evidence tersedia.

## Aturan kerja
- Baseline historis tidak ditimpa; setiap revisi memiliki ID temuan, acceptance criteria, bukti dan status.
- Repo ini adalah sumber acuan kerja. Push ke `main` menerbitkan GitHub Pages; Firebase Realtime Database rules tidak ikut berubah otomatis. Tidak ada secret di repo publik.
- Pisahkan Development Ready, Staging Ready, Production Ready.
- Seluruh 128 temuan awal, 10 kelompok residual, 89 layar dan seluruh operasi wajib ditelusuri; tidak boleh menutup temuan hanya karena dokumentasi bertambah.
- Gunakan data sintetis, bukan data pelanggan, token atau kredensial nyata.

Lihat `docs/v3/` untuk paket rekonstruksi dan bukti verifikasi ketika tersedia.

## Aplikasi web — Smart Laundry Realtime

Halaman utama [index.html](./index.html) memuat aplikasi Firebase Realtime Database. Buka aplikasi GitHub Pages:

**https://parentingtangguh-png.github.io/smartlaundry/**

Pengguna harus masuk memakai akun Google yang sudah terdaftar pada `staff/{uid}` dan berstatus aktif. Owner menyetujui permintaan karyawan melalui menu **Tim & Aktivitas**. Perubahan transaksi, daftar staf, koneksi, dan status simpan dipantau realtime dari Firebase.

Runtime Firebase, login, dan aturan alur kerja berada di `preview/firebase/`; halaman direktori itu tetap bisa dibuka sebagai entri alternatif. Demo lokal terdahulu dipertahankan di [local-demo.html](./local-demo.html) dan hanya menyimpan data di browser tersebut.

Deployment statis diatur oleh [workflow Pages](./.github/workflows/pages.yml) dari branch `main`. Firebase Realtime Database tetap menjadi sumber data bersama; jangan menaruh private key atau service account di repo publik. Catatan **NO-GO** pada bagian atas tetap berlaku sampai seluruh gerbang kesiapan produksi ditinjau dan lulus.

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
