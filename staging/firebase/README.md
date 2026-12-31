# Smart Laundry Realtime — Google Login (staging)

**Status:** versi Firebase uji coba, belum digunakan untuk transaksi pelanggan nyata. Aplikasi utama di root GitHub Pages tetap tidak berubah.

## Keputusan baru: login Google per akun

- **Owner dan karyawan masuk dengan Google**, bukan menggunakan Firebase Anonymous Authentication.
- Peran `owner` dan `staff` mengikuti **akun Google (UID + alamat email terverifikasi)**, bukan perangkat atau browser. Akun Google yang sama bisa dipakai di perangkat lain.
- Pemilik dapat mengeluarkan akun (logout); sesi dapat bertahan saat halaman ditutup sesuai Firebase Auth local persistence. Sebaiknya keluar ketika memakai komputer bersama.
- **Akun baru tidak otomatis punya izin membaca transaksi.** Harus disetujui owner sebagai staff. Hak owner pertama dimasukkan manual melalui Firebase Console.
- Data bisnis (pelanggan, pesanan, layanan, pengeluaran, pengaturan) hanya disimpan di Firebase Realtime Database; tidak ada fallback penyimpanan data transaksi permanen ke localStorage.
- **Tidak ada migrasi otomatis** dari akun Anonymous dan UID lama. UID akun Google berbeda dari UID anonim. Jangan hapus data awal sebelum akun Google owner baru dapat masuk.

## Mengaktifkan Login Google

1. Firebase Console → **Authentication → Sign-in method**.
2. Klik **Add new provider → Google**, aktifkan **Enable**, pilih email dukungan proyek yang benar, kemudian **Save**.
3. Pastikan di **Authentication → Settings → Authorized domains** terdapat `parentingtangguh-png.github.io`. Sudah ditambahkan pada penyiapan sebelumnya.
4. Buka aplikasi uji: https://parentingtangguh-png.github.io/smartlaundry/preview/firebase/ lalu klik **Masuk dengan Google**. Pada GitHub Pages yang memakai domain Firebase Hosting terpisah, **popup** dipilih untuk menghindari masalah penyimpanan pihak ketiga pada alur redirect.
5. Sebelum izin diberikan, aplikasi akan menampilkan **UID dan alamat email akun Google**.

## Bootstrap owner pertama

Melalui Firebase Console → **Realtime Database → Data**, buat data manual (menggunakan akun Google yang ingin dijadikan owner):

```json
{
  "staff": {
    "<UID_AKUN_GOOGLE_OWNER>": {
      "name": "Owner Laundry",
      "email": "email-google-owner@example.com",
      "role": "owner",
      "active": true
    }
  }
}
```

**Contoh ini menunjukkan struktur, jangan impor langsung ke root jika sudah ada data.** Tambahkan anak baru di node `staff` yang sudah ada; pertahankan node anonymous owner lama sampai login Google owner terbukti berfungsi. Email harus cocok persis dengan akun Google. Jangan menetapkan `role: "owner"` dari layar web; hanya administrator Firebase Console yang melakukan bootstrap.

## Persetujuan karyawan

1. Karyawan login memakai akun Google masing-masing.
2. Saat belum diberi izin, tekan **Minta akses kepada owner**. Permintaan menyimpan nama dan email dari akun Google ke `requests/<uid>`.
3. Owner login Google, buka **Tim & Aktivitas → Setujui akun karyawan**. Approval disimpan sebagai `staff/<uid>` dengan role `staff` serta email yang sesuai.
4. Karyawan kini dapat masuk memakai akun Google itu di perangkat apa pun, selama belum dinonaktifkan.
5. Owner bisa menonaktifkan akun staff di menu yang sama.

## Aturan keamanan dan pengujian

- File sumber: [`firebase/database.rules.json`](../../firebase/database.rules.json).
- **Aturan terbaru berbeda dari aturan anonymous yang pernah dipublikasikan ke Console.** Untuk mengaktifkan pembatasan Google-only di server, pengelola proyek harus mengganti Rules menggunakan versi terbaru lalu Publish.
- Aturan baru mensyaratkan identitas `google.com`, alamat email terverifikasi dan `staff/<uid>/email` sesuai token; akun anonim lama tidak boleh membaca transaksi.
- Pengujian offline di Firebase Emulator: `firebase/tests/security-rules.mjs`, otomatis dijalankan workflow `.github/workflows/firebase-security-emulator.yml`. Kode autentikasi juga diperiksa melalui `test_firebase_static.py`.
- **Jangan memublikasikan sebagai aplikasi produksi** sebelum Google Sign-In aktif, UID owner baru terdaftar, pengujian rules versi baru lulus, dan tes perangkat owner/karyawan berhasil.

## Batasan yang masih harus diselesaikan

- Jejak aktivitas saat ini masih dibuat oleh klien, bukan audit yang anti-manipulasi. Penghapusan/penyisipan sebagian item pembayaran dan konflik transaksi memerlukan penanganan backend yang lebih kuat.
- Koneksi internet diperlukan untuk menyimpan; aplikasi tidak menjanjikan antrian transaksi offline.
- Nama pengirim transaksi mengikuti data staff yang disetujui owner; UID akun Google dapat diaudit sebagai identitas login. Penggunaan akun bersama membuat identifikasi manusia menjadi tidak akurat.
- Backup JSON tetap dapat diunduh manual. Simpan dengan aman karena berisi data pelanggan.
- Alur login popup dapat diblokir oleh browser tertentu; jika terjadi, perlu penanganan browser/platform sebelum aktivasi produksi.

**Referensi resmi:** [Google Sign-In](https://firebase.google.com/docs/auth/web/google-signin) · [Redirect best practices](https://firebase.google.com/docs/auth/web/redirect-best-practices) · [Realtime Database Rules](https://firebase.google.com/docs/database/security).
