# Laporan Audit Master Blueprint & PRD Laundry Manager v1.0
**28 Desember 2026 · Audit desain menyeluruh · Baseline: v1.0 · Status: NO-GO untuk implementasi produksi**
## 1. Ringkasan eksekutif
Audit membaca seluruh body DOCX (216 paragraf tingkat dokumen, 39 tabel, 15 modul, 89 layar/kelompok layar, 15 aturan bisnis, 9 NFR, 89 acceptance test layar dan 24 test sistem/integrasi). Tidak ada sampling layar. Hash SHA-256 baseline: `af4027a8a6fd5e0b2fc77e697a8e352c7eed31eb45de24063e3479692185a7b6`. Baseline tidak diubah.
**Skor penilaian ahli berbobot: 59.70/100.** Bukan skor otomatis atau hasil uji aplikasi. Register berisi 128 catatan terbuka: 89 catatan per layar, 25 catatan lintas modul, 14 gap benchmark; 29 P0, 87 P1, 12 P2. Catatan lintas modul dapat tumpang tindih dengan layar; angka bukan jumlah bug unik. Red team memiliki 24 skenario desain, terpisah dari register. P0 adalah risiko kritis bila fitur diimplementasikan tanpa perbaikan, bukan eksploitasi aktual. P1 adalah kekurangan material; P2 adalah kekurangan detail/keputusan. Prioritas risiko P0/P1/P2 berbeda dengan label fase P0–P5.
Kekuatan: domain laundry cukup luas; status pembayaran independen; snapshot tarif; konsep ledger, RLS, audit, idempotency, approval, outbox dan test seed sudah ada. Kekurangan utama: spesifikasi tidak executable, dependency P0/P1 belum jelas, cash/payment/refund/READY dan custody belum tertutup, dan gap parity. Tidak disarankan memulai migration produksi atau fitur finansial berdasarkan v1.0 saja; prototype non-produksi boleh dilakukan untuk validasi.
Batas: audit tekstual semua bagian/tabel, bukan audit visual halaman 1:1, bukan pentest, bukan review source code/SQL aktual, bukan eksekusi UAT. Benchmark hanya situs resmi dan indeks tutorial publik, bukan pengujian trial atau menonton seluruh video. Kebijakan pajak, ketenagakerjaan, privasi dan provider harus disahkan pihak terkait. Semua test berstatus NOT RUN; semua finding OPEN. Tidak ada perubahan GitHub/Supabase.
## 2. Scorecard berbobot
| Kategori | Bobot | Skor | Kontribusi | Alasan |
| --- | --- | --- | --- | --- |
| Kelengkapan fitur dan spesifikasi | 15 | 65 | 9.75 | 89 layar tercatat, tetapi field/action detail belum lengkap. |
| Business logic dan workflow | 15 | 60 | 9.00 | 15 BR; status, refund, handover dan late event belum deterministik. |
| Database dan integritas data | 15 | 55 | 8.25 | ERD/kamus ada; DDL, FK lengkap dan event invariants belum ada. |
| Keamanan dan hak akses | 15 | 62 | 9.30 | RLS/RBAC/secret/audit disebut; matriks operasi/grant belum formal. |
| UI/UX dan navigasi | 10 | 65 | 6.50 | Rute dan formulir ada; wireframe, component state dan usability belum lengkap. |
| API dan arsitektur | 10 | 52 | 5.20 | Kontrak inti tersedia; OpenAPI, DTO, error/action detail belum lengkap. |
| Testing dan edge case | 10 | 63 | 6.30 | 113 ID acceptance/test; belum eksekusi dan tidak seluruh kombinasi tercakup. |
| Integrasi dan skalabilitas | 5 | 60 | 3.00 | Outbox/provider/NFR ada; vendor, settlement dan failure recovery belum final. |
| Kesiapan implementasi | 5 | 48 | 2.40 | Keputusan terbuka dan dependensi fase; release gate belum dapat dibuktikan. |
| TOTAL | 100 |  | 59.70 | NO-GO |

Rubrik: 0 tidak tersedia; 25 hanya nama/konsep; 50 parsial dan perlu keputusan material; 75 detail cukup dengan gap; 100 lengkap, konsisten, teruji secara dokumenter. Nilai antar jangkar adalah penilaian reviewer. Skor 50–69 = belum layak; P0 terbuka selalu memblokir modul meskipun skor tinggi. Skor ulang setelah remediasi dan bukti review.
## 3. Audit 25 aspek
| Aspek | Status desain | Temuan terkait | Kesimpulan |
| --- | --- | --- | --- |
| Completeness | Parsial | X10/X14 | Semua 89 layar ada tetapi belum seluruh aksi/field dan test ditetapkan. |
| Competitor parity | Gap | G01–G14 | Fitur publik terpetakan; parity internal tidak terverifikasi. |
| Functional requirements | Parsial | L-POS-02, L-LOG-01 | Form dan API belum selaras; intake package belum ada. |
| Non-functional requirements | Parsial | X12/X15/X25 | SLO, RPO/RTO dan load test target belum evidence. |
| Business process | Risiko kritis | X08/X09 | Custody, shift, handover dan dependency. |
| Business logic | Risiko kritis | X03/X05 | Refund, recognition, write-off dan late event. |
| UI/UX | Parsial | X22 | Wireframe dan uji operator belum tersedia. |
| Navigation | Parsial | X13, L-DASH-04 | Role, phase, deep link dan scope. |
| Component & action | Parsial | X10, L-POS-04 | Aksi batal pending tidak ada kontrak. |
| Form & validation | Parsial | X10/X11 | Required/default/range/per-action belum formal. |
| Database schema | Risiko kritis | X02/X06 | Kolom dan constraints belum lengkap. |
| Database relationship | Risiko kritis | X06/X08 | FK komposit dan package_items belum formal. |
| API contract | Risiko kritis | X02/X04/X10 | OpenAPI/DTO dan late-event belum tersedia. |
| System architecture | Parsial | X07/X15 | Principal, schema, queue dan deployment. |
| Authentication | Risiko kritis | L-AUTH-04/06 | Bootstrap dan concurrency owner terakhir. |
| Authorization | Risiko kritis | X01/X13 | Permission per action/field dan role khusus. |
| Multi-tenancy | Risiko kritis | X01/X06/X07 | RLS lintas semua surface belum executable. |
| Security & privacy | Risiko kritis | L-SAA-05/X16 | Support grant, DSR dan recovery. |
| Financial integrity | Risiko kritis | X03/X05/X09 | Ledger mapping dan payment allocation. |
| Integration | Risiko kritis | X04/X20/X24 | Provider failure, IoT safety. |
| Edge case | Parsial | RT01–RT24 | Skenario tambahan diperlukan. |
| Offline & concurrency | Risiko kritis | X02/X17, L-FIN-01 | Retry, stale role, close vs collect. |
| Testing & QA | Parsial | X14 | 113 ID bukan bukti lulus. |
| Deployment & scalability | Parsial | X12/X15/X25 | Infra, disaster recovery dan SLO. |
| Requirements traceability | Parsial | X10/X14 | RTM hanya level layar; aksi/field belum full. |

## 4. Inventaris pemeriksaan seluruh bagian/tabel
| Lokasi baseline | Objek diperiksa | Jejak temuan |
| --- | --- | --- |
| T1–2; §01 | Baseline, scope, aktor, sasaran | X23/X25, L-AUTH-04 |
| T3–4; §02–03 | Navigasi dan komponen/form/error | X10/X13/X22 |
| T5–19 | Seluruh 15 tabel layar, 89 baris | L-AUTH-01 sampai L-OPS-06; bagian 5 |
| T20; §04 | Arsitektur, domain, worker, storage, transaction sequence | X01/X07/X15 |
| T21; §05 | RBAC, RLS, auth, audit | X01/X07/X13/X16 |
| T22; §06 | ERD, konvensi FK dan data type | X06/X11 |
| T23; §07 | Identity, master, orders | X02/X06/X11; L-AUTH-06, L-SET-02 |
| T24; §08 | Payments, wallet, production, delivery, approval | X03/X04/X08; L-OPS-01 |
| T25; §09 | Finance, stock | X05/X09/X18; L-FIN-01–07, L-INV-01–06 |
| T26; §10 | HR, marketing, notification, IoT | X19/X20/X24 |
| T27; §11 | Investor, SaaS, audit, sync, privacy | X16/X17/X21; L-SAA-05 |
| T28; §12 | Shared API/errors/idempotency | X02/X10 |
| T29; §13 | Order/payment endpoints dan contoh | X02/X03/X04/X09 |
| T30; §14 | Operasional/ledger endpoints | X08/X17/X24; L-FIN-07 |
| T31; §15 | BR-01–04, contoh kalkulasi | X03/X11; RT22 |
| T32; §16 | State machine, BR-05/06 | X08; L-POS-04/05, L-IOT-03 |
| T33; §17 | BR-07/08, jurnal dan rekonsiliasi | X05/X09; RT04/07/08 |
| T34; §18 | BR-09–15 | X17–X21/X24; RT11–16/24 |
| T35; §19 | 9 NFR, pemulihan | X12/X15/X16/X22/X25 |
| T36; §20 | 12 E2E tests | Bagian 8 |
| T37; §21 | 12 system tests dan release gate | Bagian 8, X14/X23 |
| T38; §22 | Roadmap, dependencies, pilot | X09/X23 |
| T39; §23 | Keputusan, sumber, persetujuan | X23; G01–G14 |

## 5. Audit per layar — 89/89 (RTM tingkat layar)
Setiap entri mengikat bukti asli (ID, rute, akses, action/API, acceptance test) ke catatan desain dan remediasi/tes tambahan. Bukan spesifikasi per-field final; v2 harus memecah sampai field, tombol, permission, DTO, tabel dan test ID unik.
### AUTH
**L-AUTH-01 · P1 · Tabel 5** — AUTH-01 / Login / /login / Publik

- Bukti: Email, sandi / Aksi: Masuk; lupa sandi; Email valid; rate limit; pesan generik / API: Auth signIn; T-AUTH-01 / Login benar; sandi salah tidak membuka sesi.
- Temuan: Login belum menyatakan MFA owner/PA pada layar atau API login.
- Remediasi dan uji tambahan: Definisikan challenge MFA, recovery codes, rate per IP/akun; uji login owner tanpa faktor kedua dan lockout.

**L-AUTH-02 · P1 · Tabel 5** — AUTH-02 / Registrasi / /register / Publik

- Bukti: Nama, email, sandi, persetujuan / Aksi: Daftar; kirim ulang verifikasi; Email unik; verifikasi sebelum onboarding / API: Auth signUp; T-AUTH-02 / Email belum verifikasi ditolak.
- Temuan: Registrasi email unik dan verifikasi, tetapi tidak ada status consent/version atau jalur registrasi melalui undangan.
- Remediasi dan uji tambahan: Simpan versi kebijakan dan bukti consent; uji email sudah terdaftar tanpa enumerasi serta link undangan.

**L-AUTH-03 · P1 · Tabel 5** — AUTH-03 / Reset sandi / /reset / Publik

- Bukti: Email; token; sandi baru / Aksi: Kirim tautan; simpan; Token sekali pakai, kedaluwarsa / API: Auth reset/update; T-AUTH-03 / Token kedaluwarsa ditolak.
- Temuan: Token reset disebut sekali pakai; revokasi sesi lama, MFA recovery, redirect allowlist tidak ditentukan.
- Remediasi dan uji tambahan: Tetapkan lifecycle recovery dan revoke sesi; uji token terpakai dan redirect eksternal.

**L-AUTH-04 · P0 · Tabel 5** — AUTH-04 / Onboarding bisnis / /onboarding / Owner

- Bukti: Nama bisnis, zona waktu, outlet awal, alamat / Aksi: Buat bisnis; Satu transaksi membuat tenant, owner, outlet / API: POST /businesses; T-AUTH-04 / Gagal outlet → seluruh pembuatan rollback.
- Temuan: Akses Owner sebelum tenant/role owner terbentuk; bootstrap tenant belum punya mekanisme otorisasi.
- Remediasi dan uji tambahan: Izinkan identitas verified tanpa tenant melalui RPC bootstrap terbatas, buat membership/role/akun awal atomik; uji retry dan rollback.

**L-AUTH-05 · P1 · Tabel 5** — AUTH-05 / Pilih bisnis/outlet / /switch / Anggota

- Bukti: Bisnis, outlet / Aksi: Pilih; kembali; Keanggotaan aktif dan outlet diizinkan / API: GET /me/scopes; T-AUTH-05 / Outlet tenant lain tidak muncul.
- Temuan: GET /me/scopes tidak menetapkan perpindahan konteks, cache, draft offline.
- Remediasi dan uji tambahan: Reset query cache dan scope; pisahkan antrean per tenant/outlet; uji switch saat draft belum sinkron.

**L-AUTH-06 · P0 · Tabel 5** — AUTH-06 / Anggota & peran / /settings/access / Owner

- Bukti: Email, role, outlet, izin / Aksi: Undang; ubah; cabut; kirim ulang; Owner terakhir tidak boleh dicabut; token undangan kedaluwarsa / API: GET/POST /members; PATCH /members/:id; T-AUTH-06 / Kasir tidak dapat mengangkat diri jadi owner.
- Temuan: Undang/cabut/kirim ulang hanya GET/POST/PATCH members; belum ada tabel undangan/token/acceptance; aturan owner terakhir tidak atomik.
- Remediasi dan uji tambahan: Spesifikasikan invite, accept, revoke dan transaksi lock membership; uji dua owner menghapus satu sama lain, role escalation.

**L-AUTH-07 · P1 · Tabel 5** — AUTH-07 / Profil & sesi / /profile / Anggota

- Bukti: Nama, telepon, sandi / Aksi: Simpan; keluar; cabut sesi; Perubahan sensitif reautentikasi / API: GET/PATCH /me; Auth signOut; T-AUTH-07 / Sesi dicabut ditolak operasi sensitif.
- Temuan: Cabut sesi tidak memiliki kontrak API dan lifecycle device; profil user global berbeda dari role tenant.
- Remediasi dan uji tambahan: Daftar dan revoke sesi server; uji role berubah dengan JWT lama serta logout perangkat lain.

### SET
**L-SET-01 · P1 · Tabel 6** — SET-01 / Profil bisnis / /settings/business / O

- Bukti: Nama, logo, alamat, zona waktu, mata uang / Aksi: Simpan; unggah logo; IDR default; logo MIME dan ukuran dibatasi / API: GET/PATCH /business; T-SET-01 / Logo berbahaya ditolak.
- Temuan: Form mata uang dapat diubah, domain uang hanya bigint IDR; perubahan timezone memengaruhi laporan historis.
- Remediasi dan uji tambahan: Kunci mata uang IDR MVP; versi zona waktu efektif; uji perubahan zona setelah posting.

**L-SET-02 · P1 · Tabel 6** — SET-02 / Outlet & workshop / /settings/outlets / O

- Bukti: Kode, nama, jenis, alamat, jam, workshop default / Aksi: Tambah; edit; nonaktifkan; Kode unik per bisnis; pesanan aktif tidak dihapus / API: GET/POST /outlets; PATCH /outlets/:id; T-SET-02 / Outlet nonaktif tidak menerima order.
- Temuan: Jam outlet pada form tidak ada di kamus data; tidak ada pembatasan siklus workshop dan proses penutupan.
- Remediasi dan uji tambahan: Tambahkan kalender dan closure workflow, validasi tipe/tenant workshop, uji order aktif saat outlet ditutup.

**L-SET-03 · P1 · Tabel 6** — SET-03 / Kategori & layanan / /settings/services / O/S

- Bukti: Nama, kategori, satuan, durasi, minimum, tahap / Aksi: Tambah; edit; arsip; Satuan kg/pcs/pasang; tahap unik berurutan / API: GET/POST /services; PATCH /services/:id; T-SET-03 / Layanan lama tetap muncul pada nota historis.
- Temuan: Kategori dicantumkan tanpa API kategori; service_stages berubah tanpa snapshot tahap dan QC rule.
- Remediasi dan uji tambahan: CRUD kategori dan versioned stage template; uji order lama tetap memakai tahap lama.

**L-SET-04 · P1 · Tabel 6** — SET-04 / Tarif outlet / /settings/prices / O/S

- Bukti: Layanan, outlet, harga, mulai berlaku, pembulatan berat / Aksi: Tambah versi; impor; ekspor; Harga ≥0; interval tidak tumpang tindih / API: GET/POST /prices; POST /prices/import; T-SET-04 / Tarif baru tidak mengubah nota lama.
- Temuan: Aturan interval tarif disebut, tetapi belum ada constraint efektif dan aturan fallback, ekspor tidak spesifik.
- Remediasi dan uji tambahan: Exclusion constraint periode, prioritas outlet, currency/rounding; uji dua tarif overlap, tarif belum tersedia.

**L-SET-05 · P1 · Tabel 6** — SET-05 / Parfum & rak / /settings/resources / O/S

- Bukti: Nama parfum; kode rak, kapasitas, outlet / Aksi: Tambah; edit; nonaktifkan; Kode rak unik per outlet; tidak hapus rak terisi / API: GET/POST /perfumes; GET/POST /racks; PATCH /resources/:id; T-SET-05 / Rak berisi pesanan tidak dapat dinonaktifkan.
- Temuan: PATCH /resources/:id ambigu antara parfum dan rak; kapasitas tanpa satuan.
- Remediasi dan uji tambahan: Endpoint terpisah, definisi slot paket dan lock kapasitas; uji rak terakhir dengan dua packing.

**L-SET-06 · P1 · Tabel 6** — SET-06 / Aturan transaksi & nota / /settings/orders / O

- Bukti: Prefix, izin piutang, diskon batas, pajak, template nota / Aksi: Simpan; pratinjau; tes cetak; Nilai persen 0–100; versi aturan dicatat / API: GET/PATCH /settings/orders; T-SET-06 / Diskon melampaui batas meminta approval.
- Temuan: Prefix, pajak, template dan izin piutang belum punya schema key dan default; persentase tidak cukup.
- Remediasi dan uji tambahan: Versioned settings schema, approval threshold, template aman; uji prefix collision, diskon 100%, pajak.

**L-SET-07 · P0 · Tabel 6** — SET-07 / Metode pembayaran / /settings/payments / O

- Bukti: Nama, jenis, akun buku besar, status / Aksi: Tambah; ubah; nonaktifkan; Akun aktif, metode terpakai tidak dihapus / API: GET/POST /payment-methods; PATCH /payment-methods/:id; T-SET-07 / Metode nonaktif tidak bisa dipilih.
- Temuan: Metode dan akun bebas dipetakan tanpa tipe akun yang kompatibel; P0 membutuhkan chart of accounts sebelum FIN P2.
- Remediasi dan uji tambahan: Seed chart minimal P0, whitelist jenis akun, kunci versi mapping; uji metode cash menunjuk akun pendapatan.

### DASH
**L-DASH-01 · P1 · Tabel 7** — DASH-01 / Dashboard owner / /dashboard / O/S

- Bukti: Tanggal, outlet, pembanding / Aksi: Filter; lihat detail; ekspor; Hanya outlet terotorisasi; tanggal lokal / API: GET /reports/dashboard; T-DASH-01 / Omzet tidak tercampur penerimaan kas.
- Temuan: Omzet/penerimaan dipisah tetapi definisi periode, retur lintas tanggal, timezone dan drill-down belum formal.
- Remediasi dan uji tambahan: Definisikan metric catalog dan date dimension; uji order Desember dibayar Januari.

**L-DASH-02 · P1 · Tabel 7** — DASH-02 / Dashboard kasir / /cashier / K

- Bukti: Outlet, shift, pencarian nota / Aksi: Transaksi baru; buka shift; cari nota; Shift wajib terbuka untuk pembayaran tunai / API: GET /cashier/summary; T-DASH-02 / Tombol tunai terkunci tanpa shift.
- Temuan: Buka shift diperlukan P1, FIN-01 P2; ringkasan kasir belum punya kontrak shift aktif.
- Remediasi dan uji tambahan: Majukan subset shift; saring kasir/laci dan outlet; uji shift kasir lain atau tanpa shift.

**L-DASH-03 · P1 · Tabel 7** — DASH-03 / Dashboard produksi / /production / P/S

- Bukti: Outlet/workshop, tahap, tenggat / Aksi: Filter; mulai; selesaikan; Tugas hanya dari lingkup akses / API: GET /production/tasks; T-DASH-03 / Tugas terlambat ditandai sesuai due_at.
- Temuan: Aksi mulai/selesaikan ditulis tetapi API GET saja; scope workshop berbeda dari outlet asal.
- Remediasi dan uji tambahan: Hubungkan task action dan izin workshop/lokasi; uji operator workshop mengakses order asal A2 secara terbatas.

**L-DASH-04 · P2 · Tabel 7** — DASH-04 / Dashboard kurir / /courier / D

- Bukti: Tanggal, status tugas / Aksi: Ambil tugas; lihat rute; Kurir hanya tugas ditugaskan / API: GET /deliveries?mine=true; T-DASH-04 / Tidak melihat alamat tugas kurir lain.
- Temuan: Ambil tugas vs hanya tugas assigned; prioritas P1 padahal delivery P4.
- Remediasi dan uji tambahan: Tentukan assign/self-claim serta fase; uji klaim dua kurir dan route hanya yang ditugaskan.

**L-DASH-05 · P2 · Tabel 7** — DASH-05 / Notifikasi internal / /notifications / A

- Bukti: Status dibaca, jenis / Aksi: Baca; tandai semua; buka sumber; Tautan sumber tetap memeriksa izin / API: GET /notifications; POST /notifications/read; T-DASH-05 / Notifikasi tenant lain tidak terbuka.
- Temuan: Tandai semua baca tidak membatasi scope dan link dalam notifikasi belum disanitasi.
- Remediasi dan uji tambahan: Read-all per user/tenant, link internal allowlist; uji notifikasi entitas yang izin aksesnya dicabut.

**L-DASH-06 · P1 · Tabel 7** — DASH-06 / Laporan penjualan / /reports/sales / O/S

- Bukti: Periode, outlet, layanan, kasir / Aksi: Filter; detail; CSV; Exclude batal; nilai retur terpisah / API: GET /reports/sales; GET /reports/export; T-DASH-06 / Total sesuai order valid dan retur.
- Temuan: CSV generic /reports/export dan retur terpisah tanpa formula/otorisasi per jenis laporan.
- Remediasi dan uji tambahan: Definisikan export job, net sales dan cut-off; uji retur periode berikut dan export outlet lain.

### POS
**L-POS-01 · P1 · Tabel 8** — POS-01 / Daftar transaksi / /orders / O/S/K

- Bukti: Cari nota, nama, telepon; status; periode / Aksi: Baru; detail; ekspor; Paginasi dan filter outlet / API: GET /orders; T-POS-01 / Cari nomor nota tidak membocorkan tenant.
- Temuan: Cari telepon/nota dan ekspor tanpa masking, search scope/cursor stabil atau izin export khusus.
- Remediasi dan uji tambahan: Field-level projection, stable cursor, export permission; uji pencarian sama di dua tenant.

**L-POS-02 · P0 · Tabel 8** — POS-02 / Transaksi baru / /orders/new / O/S/K

- Bukti: Pelanggan, item layanan, qty, parfum, catatan, tenggat, diskon, pembayaran / Aksi: Tambah/hapus item; hitung; simpan; batal; Qty >0; harga server; batas diskon; minimal satu item / API: POST /orders/quote; POST /orders; T-POS-02 / 3 kg × 7.000 = 21.000; klik ganda satu nota.
- Temuan: Form tenggat, catatan, parfum dan pembayaran tidak seluruhnya dipetakan; client_order_id/quote_id tidak ada di tabel orders.
- Remediasi dan uji tambahan: Tambahkan durable client ID, quote snapshot/expiry dan initial cash_session_id; uji retry lintas kasir dan harga berubah.

**L-POS-03 · P1 · Tabel 8** — POS-03 / Detail nota / /orders/:id / O/S/K

- Bukti: Nomor, item, riwayat, pembayaran, status / Aksi: Cetak; kirim; bayar; ajukan koreksi; batal; Nota tersimpan read-only; koreksi versi dengan alasan / API: GET /orders/:id; POST /orders/:id/adjustments; T-POS-03 / Tarif master berubah, detail lama tetap.
- Temuan: Aksi batal/cetak/kirim/bayar tidak semua ditautkan endpoint, koreksi item hanya delta dan snapshot.
- Remediasi dan uji tambahan: Spesifikasikan adjustment line, version, before/after, tombol state; uji koreksi setelah produksi mulai.

**L-POS-04 · P0 · Tabel 8** — POS-04 / Pembayaran & pelunasan / /orders/:id/pay / O/S/K

- Bukti: Metode, nominal diterima, referensi / Aksi: Bayar; buat QR; batalkan pending; Tunai kembalian dihitung; non-tunai ≤ sisa; QR terverifikasi / API: POST /orders/:id/payments; POST /payment-intents; T-POS-04 / DP 10.000 → sisa 11.000.
- Temuan: Batal pending tidak ada endpoint; intent bersaing dengan tunai/refund, status tidak menangani late capture.
- Remediasi dan uji tambahan: Model intent reserve atau exception, cancellation/query provider, allocation lock; uji QRIS terlambat setelah lunas tunai.

**L-POS-05 · P0 · Tabel 8** — POS-05 / Pengambilan / /orders/:id/handover / O/S/K

- Bukti: Kode nota, nama penerima, bukti, izin piutang / Aksi: Serahkan; minta persetujuan; READY; lunas atau approval piutang; sekali serah / API: POST /orders/:id/handover; T-POS-05 / Belum lunas tanpa izin ditolak.
- Temuan: READY dan lunas cukup menurut kontrak, tetapi READY bisa di workshop; tidak ada handover/penerima/bukti persisten.
- Remediasi dan uji tambahan: Validasi paket berada di outlet serah, catat handover atomik dan approval hash; uji paket masih transit.

**L-POS-06 · P0 · Tabel 8** — POS-06 / Koreksi/batal/refund / /orders/:id/correction / O/S/K*

- Bukti: Alasan, item, nominal, bukti / Aksi: Ajukan; setujui; tolak; refund; Approval terpisah; tidak hard delete; refund ≤ pembayaran bersih / API: POST /approvals; POST /orders/:id/cancel; POST /refunds; T-POS-06 / Batal berbayar memerlukan resolusi refund.
- Temuan: Refund cap berdasarkan payment belum mencakup pending/reserved; kredit, cancel dan refund berbeda lifecycle.
- Remediasi dan uji tambahan: Reserve refundable amount termasuk PROCESSING, credit note dan payable refund; uji dua refund paralel dan gagal provider.

**L-POS-07 · P1 · Tabel 8** — POS-07 / Nota & cetak / /orders/:id/receipt / O/S/K

- Bukti: Format 58/80 mm, tujuan WhatsApp / Aksi: Pratinjau; cetak ulang; bagikan; Cetak ulang tidak membuat order; token tracking acak / API: GET /orders/:id/receipt; POST /notifications/send; T-POS-07 / Printer gagal, order tetap tersimpan.
- Temuan: Receipt tracking token, format printer, kirim WA disebut P1 sedangkan COM P4; nomor versi dan hasil cetak belum ada.
- Remediasi dan uji tambahan: Pisahkan receipt print browser MVP, WA nanti; receipt revision, print attempts; uji cetak ulang tanpa mutasi finansial.

### PROD
**L-PROD-01 · P1 · Tabel 9** — PROD-01 / Antrean produksi / /production/queue / P/S

- Bukti: Tahap, tenggat, jenis, pencarian QR / Aksi: Scan; ambil tugas; prioritas; Tidak lompat tahap tanpa otorisasi / API: GET /production/tasks; POST /tasks/:id/claim; T-PROD-01 / Dua petugas claim bersamaan hanya satu berhasil.
- Temuan: Claim ada, tetapi unclaim/reassign, prioritas, hak akses workshop belum kontrak.
- Remediasi dan uji tambahan: Task assignment/priority dengan audit; uji petugas pindah shift dan dua claim.

**L-PROD-02 · P1 · Tabel 9** — PROD-02 / Pengerjaan / /production/tasks/:id / P/S

- Bukti: Petugas, waktu, berat aktual, catatan / Aksi: Mulai; jeda; lanjut; selesai; Versi tugas; tahap sebelumnya selesai / API: POST /tasks/:id/start; POST /tasks/:id/pause; POST /tasks/:id/complete; POST /tasks/:id/resume; T-PROD-02 / Selesaikan dua kali tidak menggandakan upah.
- Temuan: Start/pause/resume/complete tanpa durasi, pause log, alasan reassign dan measured_qty tidak terpetakan.
- Remediasi dan uji tambahan: Catat attempt dan waktu efektif; qty hanya measurement, koreksi harga terpisah; uji pause/resume dan replay.

**L-PROD-03 · P1 · Tabel 9** — PROD-03 / QC & rework / /production/qc / P/S

- Bukti: Checklist, hasil, alasan, foto / Aksi: Lulus; gagal; rework; Gagal wajib alasan; tahap ulang tercatat / API: POST /tasks/:id/qc; T-PROD-03 / QC gagal tidak READY.
- Temuan: QC checklist, foto, alasan dan rework belum ada tabel detail atau kontrak rework.
- Remediasi dan uji tambahan: QC result/checklist snapshot, evidence, DAG reset; uji QC gagal setelah item lain selesai.

**L-PROD-04 · P0 · Tabel 9** — PROD-04 / Packing & rak / /production/packing / P/S

- Bukti: Jumlah paket, rak, label / Aksi: Simpan; pindah rak; cetak label; Rak satu outlet; kapasitas; semua item lulus QC / API: POST /orders/:id/pack; POST /orders/:id/rack; T-PROD-04 / Semua item selesai → READY.
- Temuan: PACK dan task DONE keduanya dapat menjadikan READY; paket tidak berelasi ke item, kode/kapasitas tanpa pembagian.
- Remediasi dan uji tambahan: Tentukan satu transition READY, package_items + alokasi qty dan lock; uji satu item tidak terpacking.

**L-PROD-05 · P2 · Tabel 9** — PROD-05 / Monitoring SLA / /production/monitor / O/S

- Bukti: Periode, outlet, tahap, petugas / Aksi: Filter; detail; ekspor; ETA terpisah dari waktu aktual / API: GET /reports/production; T-PROD-05 / Pesanan overdue terlihat.
- Temuan: SLA overdue tidak mendefinisikan kalender hari libur, pause, due override atau denominator.
- Remediasi dan uji tambahan: Metric SLA dan kalender versioned; uji express lintas hari tutup.

**L-PROD-06 · P1 · Tabel 9** — PROD-06 / Insiden cucian / /production/incidents / S/P

- Bukti: Order, tipe rusak/hilang, bukti, penyelesaian / Aksi: Catat; ajukan kompensasi; tutup; Penyelesaian finansial via approval / API: GET/POST /incidents; PATCH /incidents/:id; T-PROD-06 / Kompensasi tidak mengubah order diam-diam.
- Temuan: Insiden tidak punya resolusi/kompensasi/approval linkage; close sebelum refund mungkin terjadi.
- Remediasi dan uji tambahan: Incident state dan compensation ledger reference; uji close saat kompensasi pending.

### CUS
**L-CUS-01 · P1 · Tabel 10** — CUS-01 / Daftar pelanggan / /customers / O/S/K

- Bukti: Nama, telepon, tag, status / Aksi: Tambah; cari; ekspor; Telepon dinormalisasi E.164; ekspor terbatas / API: GET/POST /customers; T-CUS-01 / Nomor sama tenant sama terdeteksi.
- Temuan: Telepon optional pada schema tetapi form dan unique duplicate handling belum jelas; tag/status belum tabel.
- Remediasi dan uji tambahan: Aturan guest/null/shared number, tags dan permission export; uji dua pelanggan nomor keluarga sama.

**L-CUS-02 · P1 · Tabel 10** — CUS-02 / Profil pelanggan / /customers/:id / O/S/K

- Bukti: Nama, telepon, alamat, preferensi, consent / Aksi: Edit; riwayat; arsip; cabut consent; Minimasi data; arsip tidak menghapus nota / API: GET/PATCH /customers/:id; T-CUS-02 / Consent dicabut → marketing berhenti.
- Temuan: Preferensi, consent dan arsip tanpa histori consent channel/purpose atau pengaruh pada notifikasi queued.
- Remediasi dan uji tambahan: Consent events, preference schema; uji opt-out setelah broadcast dijadwalkan.

**L-CUS-03 · P1 · Tabel 10** — CUS-03 / Membership / /customers/memberships / O/S

- Bukti: Nama paket, harga, diskon, masa aktif / Aksi: Tambah; edit; nonaktifkan; daftar anggota; Masa aktif dan aturan snapshot / API: GET/POST /memberships; POST /customer-memberships; T-CUS-03 / Diskon kedaluwarsa tidak berlaku.
- Temuan: Tidak ada API perpanjang/batal/edit, aturan membership overlap dan pengakuan pendapatan paket.
- Remediasi dan uji tambahan: Membership lifecycle, rule version, billing ledger; uji renewal saat aktif.

**L-CUS-04 · P0 · Tabel 10** — CUS-04 / Saldo deposit / /customers/:id/wallet / O/S/K

- Bukti: Top-up, metode, nominal, referensi / Aksi: Top-up; riwayat; refund melalui approval; Saldo ledger tidak negatif; pembayaran valid / API: GET /wallets/:id; POST /wallets/:id/topups; POST /wallets/:id/refunds; T-CUS-04 / Top-up 100k, bayar 20k → 80k.
- Temuan: Endpoint wallet:id tak jelas vs customer:id; refund/top-up belum kontrak dan pembayaran order dari wallet tidak eksplisit.
- Remediasi dan uji tambahan: Wallet API atomik, balance projection, refund reserve, ledger linkage; uji withdrawal bersamaan pembayaran.

**L-CUS-05 · P0 · Tabel 10** — CUS-05 / Gabung duplikat / /customers/merge / O

- Bukti: Pelanggan sumber, tujuan, alasan / Aksi: Preview; gabung; Satu tenant; ledger tidak hilang; audit / API: POST /customers/merge; T-CUS-05 / Gabung lintas tenant ditolak.
- Temuan: Merge wallet/loyalty/invoice menyebut tidak hilang tanpa aturan survivorship, lock dan histori PII.
- Remediasi dan uji tambahan: Alias pelanggan, larang merge saldo aktif sampai prosedur aman, atomic merge; uji duplikat dengan deposit keduanya.

**L-CUS-06 · P1 · Tabel 10** — CUS-06 / Portal pelanggan / /track/:token / C

- Bukti: Token tracking; verifikasi tambahan bila perlu / Aksi: Lihat status; unduh nota; hubungi outlet; Token acak/hash, expiry, rate limit; tanpa data internal / API: GET /public/tracking/:token; T-CUS-06 / Token ditebak tidak membuka data pelanggan.
- Temuan: Token publik acak/hash ada, tetapi token di URL berpotensi masuk log/referrer; unduh nota belum minimasi PII.
- Remediasi dan uji tambahan: No-store/no-referrer, redaksi log, expiry/revoke, token rotation dan OTP untuk nota penuh; uji leaked link.

### FIN
**L-FIN-01 · P0 · Tabel 11** — FIN-01 / Buka/tutup shift / /finance/shifts / O/S/K

- Bukti: Kas awal, kas fisik, catatan selisih / Aksi: Buka; hitung; tutup; ajukan selisih; Satu shift aktif per laci; selisih perlu alasan / API: GET/POST /cash-sessions; POST /cash-sessions/:id/close; T-FIN-01 / Kas awal 100k + 50k − 10k = 140k.
- Temuan: Open/close tanpa tabel opening source/variance approval/reconciliation; concurrent pay vs close belum eksplisit.
- Remediasi dan uji tambahan: Lock shift untuk semua cash events, close snapshot, counted dan approval selisih; uji payment simultan close.

**L-FIN-02 · P1 · Tabel 11** — FIN-02 / Kas & bank / /finance/accounts / O/S

- Bukti: Nama, tipe akun, saldo awal; transfer / Aksi: Tambah akun; transfer; detail; Transfer dua sisi berimbang; tidak antar tenant / API: GET/POST /accounts; POST /cash-transfers; T-FIN-02 / Transfer tidak menambah total kas.
- Temuan: Saldo awal dan transfer disebut tanpa transfer entity, posting lawan akun atau status cash-in-transit.
- Remediasi dan uji tambahan: Cash transfer dan opening journal, dual approval jika beda outlet; uji transfer belum diterima.

**L-FIN-03 · P1 · Tabel 11** — FIN-03 / Pengeluaran / /finance/expenses / O/S/K*

- Bukti: Kategori, nominal, akun, bukti, tanggal / Aksi: Ajukan; setujui; bayar; tolak; Nominal positif; approval sesuai batas / API: GET/POST /expenses; POST /expenses/:id/pay; T-FIN-03 / Pengeluaran ditolak tidak terposting.
- Temuan: Approve/tolak via approval umum tapi belum bind request; kategori/tanggal/payee belum seluruhnya di schema.
- Remediasi dan uji tambahan: Expense lifecycle, approval binding dan akun lawan; uji pay dua kali atau tanggal closed.

**L-FIN-04 · P0 · Tabel 11** — FIN-04 / Piutang & tagihan / /finance/receivables / O/S/K

- Bukti: Pelanggan, umur piutang, periode / Aksi: Tagih; bayar; ekspor; hapus buku (O); Tidak pelunasan ganda; hapus buku pakai jurnal / API: GET /receivables; POST /receivables/write-off; T-FIN-04 / Aging 31 hari masuk bucket 31–60.
- Temuan: Tidak ada due date policy, invoice massal, allocation payment lintas nota; write-off tidak punya histori terpisah.
- Remediasi dan uji tambahan: Receivable schedule/allocations, credit/write-off event, statement; uji satu pembayaran untuk beberapa nota.

**L-FIN-05 · P0 · Tabel 11** — FIN-05 / Jurnal & buku besar / /finance/journals / O/S

- Bukti: Tanggal, akun debit/kredit, nominal, memo / Aksi: Draft; posting; reversal; Debit=kredit; periode terkunci; immutable setelah posting / API: GET/POST /journals; POST /journals/:id/post; POST /journals/:id/reverse; T-FIN-05 / Jurnal tidak seimbang ditolak.
- Temuan: Jurnal unik business/source/event tetapi kolom event tidak tercantum; posting atomic/balanced/immutable belum DDL.
- Remediasi dan uji tambahan: Event key eksplisit, deferred constraint atau RPC dan permission; uji reversal ganda dan posting tidak balance.

**L-FIN-06 · P1 · Tabel 11** — FIN-06 / Laporan keuangan / /finance/reports / O/S

- Bukti: Periode, outlet, basis, jenis laporan / Aksi: Laba rugi; neraca; arus kas; ekspor; Basis akrual; konsolidasi eliminasi transfer internal / API: GET /reports/financials; T-FIN-06 / Aset = liabilitas + ekuitas.
- Temuan: Basis pilihan vs akrual default; cash flow classification, opening balances dan konsolidasi belum formal.
- Remediasi dan uji tambahan: Metric COA mapping dan accounting policy; uji neraca opening+movement, outlet transfer.

**L-FIN-07 · P0 · Tabel 11** — FIN-07 / Rekonsiliasi & periode / /finance/reconcile / O

- Bukti: Settlement, bank, selisih, periode / Aksi: Cocokkan; tutup periode; buka kembali; Pembukaan kembali alasan + audit; tidak ubah periode tertutup / API: POST /reconciliations; POST /periods/:id/close; POST /periods/:id/reopen; T-FIN-07 / Posting ke periode tertutup ditolak.
- Temuan: Periode closed menolak posting, tetapi callback eksternal terlambat tidak punya suspense/next open period; reopen risk.
- Remediasi dan uji tambahan: Immutable close snapshot, late-event policy dan dual approval reopen; uji settlement lewat tengah malam closing.

### INV
**L-INV-01 · P1 · Tabel 12** — INV-01 / Barang & supplier / /inventory/master / O/S

- Bukti: SKU, nama, satuan, min stok, supplier / Aksi: Tambah; edit; arsip; SKU unik; konversi satuan positif / API: GET/POST /products; GET/POST /suppliers; PATCH /products/:id; PATCH /suppliers/:id; T-INV-01 / SKU duplikat ditolak.
- Temuan: Konversi satuan disebut tetapi tabel konversi tidak ada; SKU scope dan supplier product mapping belum formal.
- Remediasi dan uji tambahan: UOM conversion versions, supplier-product link; uji liter ke ml dan kemasan.

**L-INV-02 · P1 · Tabel 12** — INV-02 / Saldo & kartu stok / /inventory/stock / O/S

- Bukti: Outlet, SKU, periode / Aksi: Cari; detail; ekspor; Saldo dari ledger, bukan edit langsung / API: GET /stock; GET /stock/movements; T-INV-02 / Saldo awal + masuk − keluar sesuai.
- Temuan: Saldo ledger/cache belum definisi as-of, negative adjustment dan unit/cost precision.
- Remediasi dan uji tambahan: Qty/value reconciliation, cache rebuild, bigint value dengan decimal unit cost; uji rounding berulang.

**L-INV-03 · P1 · Tabel 12** — INV-03 / Pembelian & penerimaan / /inventory/purchases / O/S

- Bukti: Supplier, item, qty, harga, pajak, bukti / Aksi: Draft; pesan; terima; batal; Penerimaan parsial ≤ pesanan; biaya snapshot / API: GET/POST /purchases; POST /purchases/:id/receive; POST /purchases/:id/cancel; T-INV-03 / Terima 5 dari 10 → sisa 5.
- Temuan: Purchase draft/pesan/terima tanpa endpoint pesan, pajak, invoice pemasok/utang dan retur belum lengkap.
- Remediasi dan uji tambahan: Purchase state, receipt line, payable dan tax rule; uji partial receipt dan cancel sisa.

**L-INV-04 · P1 · Tabel 12** — INV-04 / Pemakaian & retur / /inventory/usage / O/S/P*

- Bukti: SKU, qty, order/tugas, alasan / Aksi: Catat; ajukan retur; Stok tidak negatif; retur rujuk mutasi asli / API: POST /stock/usages; POST /stock/returns; T-INV-04 / Pemakaian melebihi stok ditolak.
- Temuan: Retur rujuk mutasi asli tetapi cap dan biaya asli vs rata-rata baru tidak ditentukan.
- Remediasi dan uji tambahan: Return allocation/quantity cap, valuation policy; uji dua retur satu penggunaan.

**L-INV-05 · P1 · Tabel 12** — INV-05 / Transfer & permintaan / /inventory/transfers / O/S

- Bukti: Asal, tujuan, SKU, qty / Aksi: Ajukan; setujui; kirim; terima; Asal ≠ tujuan; stok in-transit; tidak double receive / API: GET/POST /stock/transfers; POST /stock/transfers/:id/{approve|ship|receive}; T-INV-05 / Kirim 10 → transit 10 → tujuan +10.
- Temuan: In-transit disebut tetapi tidak ada lokasi transit atau shipment receipt quantities/status detail.
- Remediasi dan uji tambahan: Transit inventory location/transfer events, partial receive/cancel/loss; uji 10 kirim 6 terima.

**L-INV-06 · P1 · Tabel 12** — INV-06 / Stok opname / /inventory/counts / O/S

- Bukti: Lokasi, qty fisik, alasan / Aksi: Mulai; hitung; review; posting; Snapshot; deteksi mutasi saat hitung; approval / API: GET/POST /stock/counts; POST /stock/counts/:id/post; T-INV-06 / Selisih −2 menghasilkan mutasi −2.
- Temuan: Snapshot_at saja belum cukup mendeteksi mutasi selama count; count blind dan approval variance belum detail.
- Remediasi dan uji tambahan: Ledger cutoff sequence, lock/recount, audit; uji usage saat opname.

### HR
**L-HR-01 · P1 · Tabel 13** — HR-01 / Daftar karyawan / /employees / O/S

- Bukti: Nama, kontak, outlet, jabatan, status / Aksi: Tambah; edit; nonaktifkan; Data gaji hanya izin payroll; tidak hapus riwayat / API: GET/POST /employees; PATCH /employees/:id; T-HR-01 / Karyawan nonaktif tidak dapat absen baru.
- Temuan: Karyawan satu outlet pada tabel, multi-outlet/riwayat assignment dan pemutusan akses user belum diatur.
- Remediasi dan uji tambahan: Employee assignments effective-dated, revoke membership sesuai kebijakan; uji pindah outlet.

**L-HR-02 · P1 · Tabel 13** — HR-02 / Absensi & jadwal / /employees/attendance / O/S/A

- Bukti: Tanggal, shift, lokasi; check-in/out / Aksi: Masuk; pulang; ajukan koreksi; Satu absensi per shift; waktu server; lokasi opsional / API: GET /attendance; POST /attendance/check-in; POST /attendance/check-out; POST /attendance/corrections; T-HR-02 / Check-in ganda ditolak.
- Temuan: Unique employee/shift tetapi hanya shift_date; jadwal dan shift lintas tengah malam tidak ada tabel.
- Remediasi dan uji tambahan: Work shifts/schedule, attendance correction workflow; uji dua shift satu tanggal.

**L-HR-03 · P1 · Tabel 13** — HR-03 / Aturan upah / /employees/pay-rules / O

- Bukti: Gaji pokok, satuan komisi, borongan, periode / Aksi: Tambah versi; edit efektif; Rate nonnegatif; versi efektif; akses terbatas / API: GET/POST /pay-rules; T-HR-03 / Perubahan rate tidak mengubah payroll final.
- Temuan: Effective rates tanpa prioritas aturan individu vs jabatan; API edit efektif tidak rinci.
- Remediasi dan uji tambahan: Rate precedence, scope dan version snapshot; uji rate berubah tengah periode.

**L-HR-04 · P1 · Tabel 13** — HR-04 / Kasbon & penyesuaian / /employees/advances / O/S*

- Bukti: Karyawan, nominal, alasan, cicilan / Aksi: Ajukan; setujui; cairkan; potong; Potongan mengikuti kebijakan dan hukum; tidak gaji negatif / API: GET/POST /employee-loans; POST /employee-loans/:id/disburse; T-HR-04 / Kasbon tidak dikurangi dua kali.
- Temuan: Cicilan/potong/approval tidak memiliki schedule dan alokasi pinjaman; hukum belum ditetapkan.
- Remediasi dan uji tambahan: Loan schedule/repayment caps dan policy HR; uji potong lebih dari sisa.

**L-HR-05 · P1 · Tabel 13** — HR-05 / Payroll / /employees/payroll / O

- Bukti: Periode, karyawan, komisi, bonus, potongan / Aksi: Hitung; review; setujui; bayar; slip; Satu payroll final per orang/periode; koreksi via reversal / API: GET/POST /payrolls; POST /payrolls/:id/{approve|pay}; T-HR-05 / Tugas selesai 2 × rate 5k → komisi 10k.
- Temuan: Approve/pay tanpa kontrak payout parsial, accrual/payable dan payroll correction.
- Remediasi dan uji tambahan: Payroll state dan payout ledger, legal tax/BPJS policy; uji retry pembayaran dan reversal.

**L-HR-06 · P1 · Tabel 13** — HR-06 / Slip gaji pribadi / /me/payslips / A

- Bukti: Periode / Aksi: Lihat; unduh; Hanya pemilik slip atau payroll admin / API: GET /me/payslips; T-HR-06 / Kasir A tidak dapat unduh slip B.
- Temuan: Role A mencakup semua staf; pemetaan user-employee dan signed PDF slip belum ditentukan.
- Remediasi dan uji tambahan: Self projection, expiring URL dan payroll admin scope; uji user tanpa employee.

### LOG
**L-LOG-01 · P1 · Tabel 14** — LOG-01 / Manifest workshop / /logistics/shipments / O/S/K

- Bukti: Asal, tujuan, order/paket, kurir / Aksi: Buat; scan; kirim; cetak manifest; Paket hanya satu pengiriman aktif; lokasi sah / API: GET/POST /shipments; POST /shipments/:id/dispatch; T-LOG-01 / Paket tidak dapat masuk dua manifest aktif.
- Temuan: Manifest membutuhkan paket, tetapi paket dibuat saat PACK akhir; penerimaan awal tidak menghasilkan bag/tag.
- Remediasi dan uji tambahan: Buat intake bag/container dan package lineage; uji outlet tanpa workshop mengirim cucian belum diproses.

**L-LOG-02 · P1 · Tabel 14** — LOG-02 / Serah terima workshop / /logistics/shipments/:id / S/P/K

- Bukti: Paket diterima, selisih, foto / Aksi: Scan masuk; terima parsial; tutup; Selisih perlu alasan; penerimaan idempotent / API: POST /shipments/:id/receive; POST /shipments/:id/close; T-LOG-02 / Paket kurang tercatat sebagai exception.
- Temuan: Tutup manifest saat kurang barang belum kebijakan; paket status dan lokasi atomik belum kontrak.
- Remediasi dan uji tambahan: Receive partial dan discrepancy, close gate dan custody log; uji paket hilang serta scan ulang.

**L-LOG-03 · P1 · Tabel 14** — LOG-03 / Antar jemput / /deliveries / O/S/K

- Bukti: Pelanggan, alamat, jadwal, ongkir, tipe / Aksi: Buat; jadwalkan; tugaskan; batal; Persetujuan alamat; slot valid; ongkir snapshot / API: GET/POST /deliveries; POST /deliveries/:id/assign; POST /deliveries/:id/cancel; T-LOG-03 / Alamat wajib untuk antar jemput.
- Temuan: Slot/jadwal, geocoding, fee snapshot, pickup/dropoff linkage dan orderless pickup belum lengkap.
- Remediasi dan uji tambahan: Delivery legs, slot capacity, address consent dan fee quote; uji pickup sebelum order ada.

**L-LOG-04 · P0 · Tabel 14** — LOG-04 / Tugas kurir / /courier/jobs/:id / D

- Bukti: Status, foto, nama penerima, alasan gagal / Aksi: Mulai; ambil; antar; gagal; konfirmasi; Kurir assigned; status berurutan; bukti minimal / API: POST /deliveries/:id/transition; T-LOG-04 / Kurir lain tidak bisa menyelesaikan.
- Temuan: COD dan handover ditugaskan belum kontrak pembayaran, kas kurir, bukti dan setoran.
- Remediasi dan uji tambahan: Pisahkan collection vs remittance, handover gate dan receipt, ledger custody; uji kurir menerima uang tetapi belum setor.

**L-LOG-05 · P1 · Tabel 14** — LOG-05 / Rekap pengiriman / /logistics/reports / O/S

- Bukti: Periode, kurir, status, outlet / Aksi: Filter; ekspor; detail; Ongkir dan pembayaran COD terpisah / API: GET /reports/deliveries; T-LOG-05 / COD terkonfirmasi masuk kas sekali.
- Temuan: Rekap COD diklaim masuk kas sekali tetapi tidak ada reconciliation entity/aging driver cash.
- Remediasi dan uji tambahan: COD receivable/driver cash report dan remittance reconciliation; uji setoran sebagian.

### MKT
**L-MKT-01 · P1 · Tabel 15** — MKT-01 / Daftar promo / /marketing/promotions / O/S

- Bukti: Nama, tipe fixed/percent, periode, target, minimum, cap / Aksi: Tambah; edit; aktifkan; nonaktifkan; Batas diskon; periode valid; prioritas eksplisit / API: GET/POST /promotions; PATCH /promotions/:id; T-MKT-01 / Promo expired ditolak.
- Temuan: Rule jsonb tanpa typed schema, eligibility, priority, stacking atau time boundary formal.
- Remediasi dan uji tambahan: Promotion evaluator dan deterministic tie-break, version; uji dua promo benefit sama.

**L-MKT-02 · P1 · Tabel 15** — MKT-02 / Voucher & referral / /marketing/vouchers / O/S

- Bukti: Kode, kuota, batas per pelanggan, masa aktif / Aksi: Generate; nonaktifkan; detail; Kode unik; reservasi atomik saat checkout / API: GET/POST /vouchers; PATCH /vouchers/:id; T-MKT-02 / Kuota terakhir hanya satu transaksi menang.
- Temuan: Referral digabung voucher tanpa referrer/link, reservation expiry dan release lifecycle.
- Remediasi dan uji tambahan: Referral attribution/anti-self referral, redemption state; uji cancel melepas kuota sekali.

**L-MKT-03 · P1 · Tabel 15** — MKT-03 / Loyalty / /marketing/loyalty / O/S

- Bukti: Rate poin, threshold, masa berlaku, reward / Aksi: Simpan aturan; redeem; koreksi; Poin tidak negatif; accrual saat READY+lunas / API: GET/PATCH /loyalty/rules; POST /loyalty/redeem; T-MKT-03 / Refund mengoreksi poin terkait.
- Temuan: Expiry lot disebut tanpa allocation/lot table; redemption reward dan correction tidak formal.
- Remediasi dan uji tambahan: Loyalty lots/consumption, deterministic expiry, ledger; uji refund poin sudah terpakai.

**L-MKT-04 · P2 · Tabel 15** — MKT-04 / Segmentasi pelanggan / /marketing/segments / O/S

- Bukti: Frekuensi, terakhir order, outlet, consent / Aksi: Preview; simpan segmen; Hanya pelanggan opt-in untuk broadcast / API: GET/POST /segments; T-MKT-04 / Opt-out tidak masuk daftar kirim.
- Temuan: Filter jsonb belum allowlist/query limit; preview segmen mungkin membuka PII.
- Remediasi dan uji tambahan: Typed filters, consent scope, minimization; uji filter besar dan opt-out.

**L-MKT-05 · P1 · Tabel 15** — MKT-05 / Broadcast / /marketing/campaigns / O/S

- Bukti: Segmen, template, jadwal / Aksi: Preview; tes; jadwalkan; batal; Template diizinkan; dedup, opt-out, rate limit / API: GET/POST /campaigns; POST /campaigns/:id/cancel; T-MKT-05 / Retry tidak menggandakan pesan.
- Temuan: Campaign schedule/preview/test belum kontrak send jobs/recipient snapshot, cancel in-flight.
- Remediasi dan uji tambahan: Recipient jobs/dedup dan consent saat send, state cancel; uji revoke consent saat queued.

### COM
**L-COM-01 · P1 · Tabel 16** — COM-01 / Template WhatsApp / /integrations/templates / O/S

- Bukti: Nama, bahasa, event, variabel / Aksi: Tambah; ajukan; tes; aktifkan; Hanya template approved untuk kondisi provider yang mewajibkan / API: GET/POST /notification-templates; POST /notification-templates/:id/test; T-COM-01 / Variabel tidak dikenal ditolak.
- Temuan: Ajukan/aktifkan template hanya GET/POST/test; template version dan provider approval webhook tidak formal.
- Remediasi dan uji tambahan: Template state/approve sync, allowlisted variables; uji template ditolak provider.

**L-COM-02 · P1 · Tabel 16** — COM-02 / Pengaturan provider / /integrations/providers / O

- Bukti: Provider, identitas merchant, secret server / Aksi: Hubungkan; uji; putuskan; Secret terenkripsi; jangan tampil ulang / API: GET/POST /integrations; POST /integrations/:id/test; DELETE /integrations/:id; T-COM-02 / Secret tidak muncul pada respons API.
- Temuan: Putus provider dapat menghilangkan akses pending intent/refund; rotation dan merchant scope belum jelas.
- Remediasi dan uji tambahan: Versioned credentials, drain pending, verify merchant; uji disconnect saat pembayaran berjalan.

**L-COM-03 · P1 · Tabel 16** — COM-03 / Log pesan / /integrations/messages / O/S

- Bukti: Event, penerima, status, tanggal / Aksi: Filter; retry; detail; Retry terbatas; dedup key; redaksi PII / API: GET /notification-logs; POST /notification-logs/:id/retry; T-COM-03 / Event READY dua kali → satu pesan.
- Temuan: Dedup berdasarkan event/channel/recipient belum semua kolom tersedia di notification_logs.
- Remediasi dan uji tambahan: Recipient reference, template version, provider message ID, lease; uji worker crash setelah send.

**L-COM-04 · P0 · Tabel 16** — COM-04 / QRIS & settlement / /integrations/settlements / O/S

- Bukti: Provider, tanggal, transaksi, settlement / Aksi: Lihat; cocokkan; cek ulang; Webhook signed; nominal/currency cocok; event unik / API: GET /payment-intents; GET /settlements; POST /settlements/:id/reconcile; T-COM-04 / Webhook duplikat satu posting.
- Temuan: Settlement gross/fee/net tanpa line allocation; external ID merchant scope belum formal.
- Remediasi dan uji tambahan: Merchant-scoped payment/settlement items, reconcile mismatch; uji dua merchant external_id sama.

**L-COM-05 · P2 · Tabel 16** — COM-05 / Printer & perangkat / /settings/devices / O/S/K

- Bukti: Printer, format kertas, koneksi / Aksi: Pair; tes; pilih default; disconnect; Permission perangkat; gagal cetak tidak rollback order / API: GET/PATCH /devices (profil); native bridge lokal; T-COM-05 / Printer offline → retry cetak.
- Temuan: GET/PATCH /devices ambigu ID; pairing/print local protocol dan permissions belum vendor spec.
- Remediasi dan uji tambahan: Device CRUD dan local bridge allowlist, receipt job; uji printer putus setelah sebagian nota.

### IOT
**L-IOT-01 · P1 · Tabel 17** — IOT-01 / Daftar mesin / /machines / O/S

- Bukti: Kode, outlet, tipe, device ID, tarif, status / Aksi: Daftarkan; nonaktifkan; tes koneksi; Device ID unik; kredensial per perangkat / API: GET/POST /machines; PATCH /machines/:id; T-IOT-01 / Mesin tenant lain tidak terlihat.
- Temuan: Machine tarif/program tidak muncul di schema; pairing, credential rotation dan maintenance belum lengkap.
- Remediasi dan uji tambahan: Machine program prices, enrollment/rotation, operational states; uji perangkat revoked.

**L-IOT-02 · P0 · Tabel 17** — IOT-02 / Kasir self-service / /self-service / K/S/C*

- Bukti: Mesin, program, durasi, order/pembayaran / Aksi: Pilih; bayar; mulai; batal pending; Mesin tersedia; pembayaran terverifikasi; reservasi TTL / API: POST /machine-sessions; POST /machine-sessions/:id/start; T-IOT-02 / Dua reservasi hanya satu berhasil.
- Temuan: Order/pembayaran dan session reserve belum terikat; expiry vs late payment/start dapat menyalakan sesi salah.
- Remediasi dan uji tambahan: Atomik reservation, exact paid session, expiry/refund policy; uji payment after reserve expired.

**L-IOT-03 · P0 · Tabel 17** — IOT-03 / Monitor mesin / /machines/:id / O/S

- Bukti: Status, sesi, telemetri / Aksi: Lihat; stop aman; tandai maintenance; Perintah signed; ack; timeout; tidak override safety hardware / API: GET /machines/:id; POST /machine-sessions/:id/stop; T-IOT-03 / Timeout start tidak dianggap sukses.
- Temuan: Stop/maintenance tidak ada state STOP_PENDING atau ack timeout untuk stop; safety vendor belum divalidasi.
- Remediasi dan uji tambahan: Vendor safety acceptance, safe stop state, unknown/offline quarantine; uji ack terlambat dan mesin tetap berjalan.

**L-IOT-04 · P1 · Tabel 17** — IOT-04 / Riwayat sesi / /machines/sessions / O/S

- Bukti: Mesin, outlet, tanggal, status / Aksi: Filter; detail; ekspor; ajukan refund; Event unik dan sequence; status akhir valid / API: GET /machine-sessions; POST /machine-sessions/:id/refund-request; T-IOT-04 / Duplicate telemetry tidak menggandakan tagihan.
- Temuan: Refund-request tanpa linkage payment dan machine session final cost; telemetry sequence reset belum jelas.
- Remediasi dan uji tambahan: Session billing linkage dan event epoch, refund workflow; uji reboot/duplicate event.

### SAA
**L-SAA-01 · P1 · Tabel 18** — SAA-01 / Investor & kontrak / /investors / O

- Bukti: Nama, outlet, modal, skema bagi hasil, periode / Aksi: Tambah; edit efektif; arsip; Persentase valid; kontrak versioned / API: GET/POST /investors; POST /investments; T-SAA-01 / Investor hanya outlet kontrak.
- Temuan: Contract versioning dan share pool ≤100 tanpa pool entity/overlap locking.
- Remediasi dan uji tambahan: Contract versions, investment pool dan effective constraints; uji dua kontrak simultan.

**L-SAA-02 · P1 · Tabel 18** — SAA-02 / Laporan investor / /investor/dashboard / I/O

- Bukti: Periode, outlet kontrak / Aksi: Lihat; unduh; Data agregat tanpa PII dan payroll detail / API: GET /investor/reports; T-SAA-02 / Investor A tidak melihat kontrak B.
- Temuan: Investor role agregat belum field-level projection, akses setelah kontrak berakhir dan period eligibility.
- Remediasi dan uji tambahan: Contract-scoped report DTO, expiry dan redaksi; uji kontrak A expired.

**L-SAA-03 · P1 · Tabel 18** — SAA-03 / Bagi hasil / /investors/distributions / O

- Bukti: Periode, laba eligible, persentase, akun / Aksi: Hitung; setujui; bayar; Periode ditutup; basis kontrak; tidak duplikasi / API: POST /profit-shares; POST /profit-shares/:id/pay; T-SAA-03 / Re-run tidak membuat distribusi ganda.
- Temuan: Share base, loss/carry-forward, payment account dan approval tidak formal.
- Remediasi dan uji tambahan: Closed-period profit basis, adjustment/payout ledger; uji rugi dan distribusi diulang.

**L-SAA-04 · P1 · Tabel 18** — SAA-04 / Paket & tagihan SaaS / /billing / O

- Bukti: Paket, outlet, invoice, metode / Aksi: Pilih paket; bayar; batalkan perpanjangan; Entitlement server; grace period; tidak hapus data / API: GET /billing; POST /subscriptions; POST /subscriptions/:id/cancel; T-SAA-04 / Expired → read-only sesuai kebijakan.
- Temuan: Entitlement grace/read-only belum keputusan; billing invoice/provider callbacks dan upgrade proration belum kontrak.
- Remediasi dan uji tambahan: Subscription lifecycle, server feature gates, access/export after expiry; uji downgrade dengan outlet berlebih.

**L-SAA-05 · P0 · Tabel 18** — SAA-05 / Admin platform / /platform / PA

- Bukti: Tenant, status, paket, insiden / Aksi: Suspend; restore; support access terbatas; MFA; justifikasi; audit; tanpa akses PII default / API: GET /platform/tenants; POST /platform/tenants/:id/{suspend|restore}; T-SAA-05 / Admin support tidak bebas baca order.
- Temuan: Support grant table ada, tetapi tidak ada issue/revoke endpoint atau tenant consent/expiry enforcement; PA P5 padahal operasi P0.
- Remediasi dan uji tambahan: P0 minimal restricted ops, separate admin auth/MFA, just-in-time grant; uji expired grant dan direct API.

**L-SAA-06 · P1 · Tabel 18** — SAA-06 / Asisten analitik / /insights / O

- Bukti: Periode, outlet, pertanyaan / Aksi: Tanya; lihat sumber; ekspor; Query hanya agregat berizin; tanpa tindakan finansial otomatis / API: POST /insights/query; T-SAA-06 / Prompt meminta data tenant lain ditolak.
- Temuan: AI aggregate-only, tetapi query whitelist, retention, provider data policy, prompt injection dan output provenance belum rinci.
- Remediasi dan uji tambahan: Read-only typed tools, tenant-scoped aggregates, budget/retention; uji injection dari data laporan.

### OPS
**L-OPS-01 · P0 · Tabel 19** — OPS-01 / Kotak persetujuan / /approvals / O/S

- Bukti: Jenis, status, alasan, bukti / Aksi: Setujui; tolak; detail; Tidak self-approve untuk tindakan berisiko; expiry / API: GET/POST /approvals; POST /approvals/:id/{approve|reject}; T-OPS-01 / Approval kadaluwarsa tidak dapat dieksekusi.
- Temuan: No self-approve berisiko bertabrakan bisnis satu owner; approval hash tanpa payload storage/scope/revision dan atomic consumption detail.
- Remediasi dan uji tambahan: Policy single-owner untuk aksi tertentu dengan reauth, dual control lainnya, bind version/amount/scope; uji approval reuse dan stale.

**L-OPS-02 · P1 · Tabel 19** — OPS-02 / Audit log / /settings/audit / O

- Bukti: Aktor, tindakan, entitas, periode / Aksi: Filter; detail; ekspor; Append-only; redaksi secret; scope tenant / API: GET /audit-logs; T-OPS-02 / Edit langsung audit ditolak.
- Temuan: Append-only disebut tetapi grant, retention, tamper evidence dan akses export belum matriks.
- Remediasi dan uji tambahan: Private audit sink, restricted append, redaction/retention; uji update/delete via Data API.

**L-OPS-03 · P1 · Tabel 19** — OPS-03 / Impor & ekspor / /settings/data / O

- Bukti: Jenis data, CSV, periode / Aksi: Unggah; preview; commit; ekspor; Validasi semua baris; anti CSV injection; limit / API: POST /imports; POST /imports/:id/commit; GET /exports; T-OPS-03 / Baris invalid → tidak ada perubahan.
- Temuan: GET /exports hanya membaca; tidak ada create/download/cancel job dan CSV schema/version/limit.
- Remediasi dan uji tambahan: Import/export job contract, row mapping, signed URLs dan reauth; uji file tenant lain dan formula CSV.

**L-OPS-04 · P1 · Tabel 19** — OPS-04 / Privasi & permintaan data / /settings/privacy / O

- Bukti: Jenis permintaan, subjek, bukti verifikasi / Aksi: Ajukan; proses; unduh; anonimisasi; Verifikasi pemohon; legal retention; audit / API: GET/POST /privacy-requests; POST /privacy-requests/:id/resolve; T-OPS-04 / Anonimisasi tidak merusak jurnal.
- Temuan: Privacy request hanya customer, belum employee/user; bukti verifikasi, SLA dan legal hold belum ditentukan.
- Remediasi dan uji tambahan: Subject types, purpose/retention matrix, verification/delete workflow; uji restore tidak menghidupkan PII terhapus.

**L-OPS-05 · P1 · Tabel 19** — OPS-05 / Status sinkronisasi / /sync / A

- Bukti: Perangkat, antrean, konflik / Aksi: Sinkron; retry; review konflik; Idempotency; versi; no silent overwrite / API: POST /sync/batch; GET /sync/status; T-OPS-05 / Retry offline hanya satu order.
- Temuan: P0/P2 status sync vs P4 finalize offline; pending cache tenant/device, key TTL dan conflict resolution belum detail.
- Remediasi dan uji tambahan: Draft-only MVP, encrypted local scope/purge, durable op ID dan manual resolution; uji role revoked sebelum sync.

**L-OPS-06 · P2 · Tabel 19** — OPS-06 / Bantuan & status / /help / A

- Bukti: Topik, pesan, lampiran / Aksi: Cari; kirim tiket; lihat status; Lampiran aman; tidak sertakan secret / API: GET/POST /support-tickets; T-OPS-06 / Akses tiket tenant lain ditolak.
- Temuan: Pencarian bantuan/status tanpa endpoint konten/status; support ticket attachments dan SLA/ownership belum detail.
- Remediasi dan uji tambahan: Knowledge base/status links, ticket lifecycle dan attachment policy; uji tenant boundary dan redaksi.

## 6. Temuan lintas modul — 25 catatan
### X01 · P0 · T20–21, §05, T28
RLS disebut tetapi belum ada daftar grant/policy per tabel, operasi, role, kolom, storage, Realtime dan RPC. Hak write langsung dapat melewati business logic jika diberikan.

**Remediasi:** Default-deny; pisahkan schema private dan API; revoke mutasi ledger langsung; policy per operasi + projection kolom; uji anon/authenticated/service worker dan query langsung.

PIC usulan: Security/backend. Gate: fase P0. Status OPEN.

### X02 · P0 · T23, T29, T28, BR-06
Idempotency per actor/operation/key dan TTL tidak cukup untuk satu client_order_id permanen lintas actor/device; orders tidak memiliki kolom client_order_id. Key yang kedaluwarsa dapat menghasilkan order kedua.

**Remediasi:** Unique business/client_order_id yang persisten, request hash dan response replay; scope check ulang; uji setelah TTL, ganti actor, timeout setelah commit.

PIC usulan: Backend. Gate: fase P1. Status OPEN.

### X03 · P0 · T24, T29, BR-02/04, T33
Refund mengurangi paid_net sehingga tanpa kredit order membuat saldo naik; status cancelled tidak punya formula nilai tagihan nol. Write-off dan overpayment belum dipisah sebagai obligation.

**Remediasi:** Model invoice/credit note, allocation, refund obligation, write-off events dan state terpisah; rekonsiliasi total bersih; uji cancel DP, refund parsial, overpay.

PIC usulan: Finance/backend. Gate: fase P1. Status OPEN.

### X04 · P0 · T24, T29, T33, E2E-05
Intent EXPIRED/FAILED tidak memiliki transisi late verified capture; belum model inbox processing durable, provider merchant ID, payment allocation atau reconciliation unmatched.

**Remediasi:** Durable webhook inbox sebelum ACK, signature sesuai vendor, merchant-scoped IDs, requery, exact-once ledger, suspense/refund; uji callback out of order.

PIC usulan: Payments/backend. Gate: fase P4. Status OPEN.

### X05 · P0 · T25, T33, BR-07/08
Jurnal contoh ada namun event READY/full prepayment, pembatalan sebelum READY, pajak, ongkir, late events dan pengeluaran accrual belum matriks lengkap. Sumber event unik tidak terdefinisi seluruh kolomnya.

**Remediasi:** Matriks event→akun debit/kredit/status/date/reversal untuk setiap event; double-entry invariants dan subledger tie-out. Akuntan menyetujui recognition; uji deposit/QRIS/cancel.

PIC usulan: Finance. Gate: fase P1. Status OPEN.

### X06 · P0 · T22–27
Composite FK secara prinsip ada tetapi relasi role_permissions→role, machine_event→session, profit_share→investment, customer→wallet dan referensi polimorfik belum spesifikasi kolom/constraint lengkap; beberapa kardinalitas T22 tidak sama dengan kamus.

**Remediasi:** DDL per tabel, unique tenant target, FK dan parent-scope derivation, check/cascade; tabel domain linkage atau typed source events; uji FK silang tenant.

PIC usulan: Data/backend. Gate: fase P0. Status OPEN.

### X07 · P0 · T20, T21, T27, §05
Server-only privileged key dan private functions disebut, tetapi siapa memanggil RPC lintas schema, security invoker/definer, JWT actor propagation, service worker least privilege belum kontrak.

**Remediasi:** Pisahkan principal user, worker, platform; revoke EXECUTE PUBLIC, schema allowlist, auth.uid dan actor check; uji bypass API melalui direct RPC.

PIC usulan: Security/backend. Gate: fase P0. Status OPEN.

### X08 · P0 · T8–9, T24, T32, BR-05
Status READY punya dua pemicu (complete dan pack); keberadaan paket, custody/physical arrival dan pembagian item belum invariant.

**Remediasi:** Pisahkan production_complete, ready_for_pickup, custody location, release event; READY hanya satu reducer atomik; uji QC fail/transfer/partial handover.

PIC usulan: Product/backend. Gate: fase P1. Status OPEN.

### X09 · P0 · T11, T21, T25, T29–30, T38
P1 sudah terima tunai tetapi FIN-01 P2, SET-07 P0 butuh accounts; /orders initial_payment tak punya cash_session_id eksplisit.

**Remediasi:** Promosikan chart/shift/cash movement/ledger subset dan approval ke P0/P1; fase berdasarkan dependensi per fitur; uji P1 tanpa modul P2.

PIC usulan: Engineering. Gate: fase P0. Status OPEN.

### X10 · P1 · §03, T5–19, T28–30
89 layar punya form/actions, tetapi field rules global mengatakan seluruh ID/nominal wajib padahal customer_id optional, opsional per aksi belum definisi. Tidak semua tombol mempunyai endpoint.

**Remediasi:** Per field required/null/default/type/format/range/editable; aksi→method→DTO→response→permission→test; OpenAPI lint dan UI schema.

PIC usulan: Product/API. Gate: fase P0. Status OPEN.

### X11 · P1 · T22–27, BR-01
orders tidak mencantumkan ongkir, notes, created client reference, payment/quote snapshot; tariff rounding/min qty snapshot tidak eksplisit per line.

**Remediasi:** Lengkapi data dictionary dan calculation policy; decimal rounding exact, overflow cap, qty pcs integer; test 0 qty, zero total, diskon 100%, tarif expiry.

PIC usulan: Data/product. Gate: fase P1. Status OPEN.

### X12 · P1 · T35, T37, T38
RPO 24 jam dapat kehilangan satu hari transaksi; belum mekanisme replay provider/tunai, point-in-time, backup isolation dan restore consent.

**Remediasi:** Tetapkan RPO berdasarkan risiko bisnis; PITR jika tersedia, backup terenkripsi, disaster recovery drill dan reconciling cash after recovery.

PIC usulan: Ops/finance. Gate: fase P1. Status OPEN.

### X13 · P1 · T21, T5–19
Permission matrix menggabung read/post/create dan hanya 6 role; owner pada matrix production.update ✓ tetapi layar PROD-01–04 P/S, owner tidak eksplisit. A, C, PA dan role khusus tidak memiliki action matrix.

**Remediasi:** Atomic permissions per aksi, default-deny, inheritance/constraints, role overrides; generate navigation and tests dari policy registry.

PIC usulan: Security/product. Gate: fase P0. Status OPEN.

### X14 · P1 · T5–19, T36–37
Acceptance satu baris tiap layar; generik loading/error/tenant belum diuraikan sebagai kasus individual; 113 adalah jumlah ID bukan coverage penuh.

**Remediasi:** Traceability per tombol/field/API/table/permission; test fixtures, step/assertions, negative/boundary/concurrent/recovery tests; CI gates.

PIC usulan: QA. Gate: fase P0. Status OPEN.

### X15 · P1 · T20, T35
Belum ada diagram deployment, queue lease, timeout, alert ownership, cost/capacity model, indexed query plan; target 50 concurrency belum load mix.

**Remediasi:** ADR, deployment topology, retries/lease, circuit breaker, SLO error budget, capacity test, on-call runbook dan rollback.

PIC usulan: Engineering/ops. Gate: fase P0. Status OPEN.

### X16 · P1 · T19, T27, NFR-04, §23
Retensi belum ditetapkan per jenis data dan subjek; customer-only privacy request, audit/restore deletion dan incident notification policy belum final.

**Remediasi:** Data inventory, retention/legal hold, DSR user/customer/employee, breach response, backup tombstone; review hukum sebelum go-live.

PIC usulan: Privacy/legal. Gate: fase P1. Status OPEN.

### X17 · P1 · BR-13, T27, T30
Draft lokal scope/cache encryption/logout dan server conflict remediation belum rinci. Idempotency dan sync op expiry tidak selaras.

**Remediasi:** Draft only MVP; isolate cache per tenant/user/device, revoke access/purge, conflict resolution manual, no payment final offline.

PIC usulan: Frontend/security. Gate: fase P1. Status OPEN.

### X18 · P1 · BR-09, T25
Moving weighted average tanpa cost precision, rounding residual, stock valuation/COGS/AP posting dan stock transit model; returns/reversals tidak ditentukan.

**Remediasi:** Define value ledger, precision, cost snapshots, stock/accounting reconciliation, receiving/return/adjustment matrix.

PIC usulan: Inventory/finance. Gate: fase P3. Status OPEN.

### X19 · P1 · BR-10/11, T26
Komisi per task vs rework attempt, expiry lot dan refund points tidak punya durable eligibility/consumption event design.

**Remediasi:** Separate eligible task event keys, payroll adjustments, loyalty lots/allocations, period snapshot; tests retries and reversals.

PIC usulan: HR/marketing. Gate: fase P3. Status OPEN.

### X20 · P1 · BR-12, T26
Outbox transactional tetapi dedup recipient/version tidak tersedia di kolom; send crash setelah provider accept belum recovery contract.

**Remediasi:** Outbox lease, provider message idempotency jika tersedia, reconcile unknown, manual retry guarded; avoid claiming exactly-once external send.

PIC usulan: Integrations. Gate: fase P4. Status OPEN.

### X21 · P1 · BR-14, T27
Investor pool dan SaaS entitlement belum state/policy, platform support grant belum lifecycle. AI privacy tidak formal.

**Remediasi:** Contracts/effective pool, billing state and entitlements, minimal admin support P0, AI DPA/retention and aggregate tool policy.

PIC usulan: Product/legal. Gate: fase P5. Status OPEN.

### X22 · P1 · T3, §03, T5–19, NFR-09
Belum wireframe, mobile task flow, control state table, keyboard/error focus atau screen reader test detail per page.

**Remediasi:** Prototype alur inti, design system responsive, component states, usability test actual operator; WCAG acceptance checklist.

PIC usulan: Design/QA. Gate: fase P1. Status OPEN.

### X23 · P1 · §23, T38
Keputusan penting belum disetujui (accounting, provider, discount, piutang, refund, privacy). DoD menyatakan no P0/P1 tetapi juga pengecualian tanpa batas.

**Remediasi:** Decision log owner/date/gate; tidak boleh waive P0; P1 blocking modul tidak boleh waive tanpa remediation validated.

PIC usulan: Product owner. Gate: fase P0. Status OPEN.

### X24 · P1 · T24, T29, BR-15, T32
IoT perlu program/session/payment binding, safety interlock dan vendor acceptance; tidak ada stop pending/recovery state.

**Remediasi:** Hardware fail-safe independent, certified vendor integration, no remote bypass, pilot safety and emergency manual shutdown.

PIC usulan: IoT/vendor. Gate: fase P5. Status OPEN.

### X25 · P2 · §01, T35, T37
Target 95% ≤60 detik dan 99,9% belum sampling operator, interval ukur, SLI dan pengecualian downtime provider.

**Remediasi:** Define dataset, sample operator tasks, success metric and uptime measurement; load tests on chosen infra.

PIC usulan: QA/ops. Gate: fase P1. Status OPEN.

### Checklist database dan business logic yang harus diselesaikan
Semua tabel T23–27 dibaca. Inventaris berikut adalah kekurangan data/constraint berdasarkan grup, bukan DDL final. Tidak ada klaim migrasi sudah diuji.
| Kelompok | Koreksi data/constraint yang dibutuhkan |
| --- | --- |
| Identitas & settings | Invitation, MFA recovery/revocation, role permission junction kedua FK, member scope, calendar, outlet closure, config versions. |
| Order & pricing | Durable client_order_id, quotes, ongkir/notes, line snapshots, item type, adjustment lines, order version and number policy. |
| Pembayaran | Merchant scope, intent lifecycle, payment allocation, refund reserve and liability, write-off events, receipts, settlement lines and unmatched inbox. |
| Produksi & logistik | Task attempt/assignment, QC result, package_items, intake bags, custody events, handovers, delivery legs and COD remittance. |
| Finance | Source event key, journal date policy, immutable posting, opening balance, closing snapshot, transfer and reconciliation, chart mapping and subledger. |
| Stok | UOM conversion, valuation precision, transfer receipt and transit, purchase/AP/return lifecycle, count cutoff. |
| HR & marketing | Shift schedule, employee assignment history, pay source events, loan schedule, loyalty lots, voucher reservation, campaign recipients. |
| Integrasi & IoT | Recipient/template version and provider message ID, worker leases, merchant credential versions, machine programs/price, command ack and session payment binding. |
| SaaS & OPS | Contract pool, entitlements, support grants, privacy subjects, export jobs, sync retention, audit grants and data deletion ledger. |

Audit BR-01–15: BR-01 harga/rounding (X11); BR-02 saldo (X03); BR-03 contoh kalkulasi aritmetika benar tetapi refund perlu credit policy; BR-04 pembatalan (X03); BR-05 READY/custody (X08); BR-06 lock/idempotency (X02/X09); BR-07 recognition (X05); BR-08 shift/closing (X05/X09); BR-09 stock (X18); BR-10 payroll dan BR-11 loyalty (X19); BR-12 messaging (X20); BR-13 offline (X17); BR-14 investor/SaaS (X21); BR-15 IoT (X24).
## 7. Gap analysis Smartlink — 14 catatan
Basis: situs resmi menyatakan dukungan pembayaran beragam, tagihan gabungan, pengambilan dengan piutang, payroll, promosi, inventori, multi-outlet, IoT. Indeks tutorial menunjukkan subfitur lebih detail. Status berikut adalah gap spesifikasi, bukan klaim Smartlink internal; beberapa gap merupakan pilihan produk, tidak harus ditiru.
| ID | Risiko | Fitur | Gap baseline | Remediasi/keputusan | Sumber |
| --- | --- | --- | --- | --- | --- |
| G01 | P1 | Faktur massal | FIN-04 hanya tagih/piutang; tidak ada batch invoice, invoice_items, allocation dan status. | Desain tagihan gabungan dan alokasi pembayaran; bukan sekadar ekspor. | Fitur resmi + tutorial owner |
| G02 | P1 | EDC | COM-04 hanya QRIS/settlement generik; tidak ada terminal EDC, bukti/approval dan settlement batch EDC. | Tambahkan terminal, transaksi referensi, evidence dan rekonsiliasi. | Fitur resmi + tutorial owner/kasir |
| G03 | P1 | Produk retail | BR-09 menunda barang retail; POS hanya service_id. | Order line bertipe layanan/barang, stok dan COGS; putuskan fase. | Tutorial owner |
| G04 | P1 | Paket deposit/e-payment | CUS-04 wallet generik; paket nominal, bonus, expiry dan pengingat belum dirinci. | Definisikan paket dan lot, maturity/expiry/refund, liability dan policy. | Tutorial owner/kasir |
| G05 | P1 | Setoran modal, prive, dana outlet, permintaan kas | FIN-02 transfer dan FIN-05 jurnal generik tidak menjelaskan workflow khusus. | Buat subflow modal/prive/fund request dengan akun lawan dan approval. | Tutorial owner |
| G06 | P1 | Promo akumulasi dan khusus | MKT-01 fixed/percent, target/minimum/cap; akumulasi lintas nota belum konkret. | Rule typed, accrual window, eligible basis, cap, reversal. | Tutorial owner |
| G07 | P1 | Komisi sales dan upah borongan | HR-03/05 komisi task saja; basis penjualan vs produksi belum model terpisah. | Eligibility source sales/production, version rate, reversal; review legal potongan/denda. | Tutorial owner/kasir |
| G08 | P2 | Nomor nota premium dan fitur aktivasi | SET-06 prefix dan SAA-04 subscription generik; aktivasi outlet/fitur belum lifecycle. | Pilih branding/entitlement model independen; premium nomor opsional. | Tutorial owner |
| G09 | P2 | Mcoin dan pricing per pemakaian | SAA-04 subscription flat adalah perbedaan produk yang disengaja, tidak otomatis cacat. | Owner tentukan flat, usage-based, atau hybrid; jangan meniru identitas koin. | Harga resmi + tutorial owner |
| G10 | P1 | Withdrawal merchant | COM-04 settlement saja; withdrawal merchant belum workflow. | Jika model provider memerlukan, merchant balance, withdraw requests dan reconciliation; jika tidak, dokumentasikan out-of-scope. | Tutorial owner |
| G11 | P2 | SMS/label/riwayat bukti | POS-07 WA dan thermal, PROD-04 label; SMS alternatif dan history bukti EDC belum jelas. | Tentukan channel dan label format, event audit; verifikasi kebutuhan melalui trial. | Play Store + tutorial kasir |
| G12 | P2 | Afiliasi platform | Tidak ada di scope produk; bukan referral voucher pelanggan. | Putuskan apakah perlu affiliate SaaS; tidak wajib parity operasional. | Tutorial kasir |
| G13 | P1 | Pengambilan tanpa pelunasan dan bayar pada transaksi berikut | POS-05 memiliki approval piutang; belum alokasi lintas nota pada POS berikutnya. | Customer account statement dan multi-invoice allocation; uji pembayaran sebagian lintas nota. | Fitur resmi + tutorial kasir |
| G14 | P2 | Laundry digital | Judul tutorial ada tetapi detail layanan tidak diperiksa. | Validasi via trial; jangan menebak workflow atau status fitur. | Tutorial kasir |

Coverage yang sudah terpetakan secara konseptual: kasir reguler POS, outlet/workshop SET/LOG, pelanggan CUS, akses AUTH, payroll HR, inventori INV, promo MKT, WhatsApp/QRIS COM, keuangan FIN, investor SAA, self-service IoT. Tidak dihitung persentase parity karena tidak memiliki inventaris internal Smartlink lengkap.
## 8. Audit pengujian — 113 ID baseline
89 acceptance test layar diperiksa pada bagian 5; berikut 24 test integrasi/sistem sisanya. Seluruhnya NOT RUN. Setiap tambahan perlu diberi test ID, seed, step, actual/expected, assertion database/API, cleanup dan hasil eksekusi.
| Test baseline | Kekurangan / tambahan yang diperlukan | Status |
| --- | --- | --- |
| E2E-01 | Tambah rollback antara payment dan order; durable client ID setelah TTL, shift ID dan jurnal uang muka. | NOT RUN |
| E2E-02 | Tambah paket di workshop belum kembali, attempt QC dan relasi package_items. | NOT RUN |
| E2E-03 | Tambah expired/reused approval, handover concurrent, bayar saat shift closing. | NOT RUN |
| E2E-04 | Perlu matrix CRUD per tabel, role, outlet, Storage, Realtime, RPC dan background worker. | NOT RUN |
| E2E-05 | Tambah late capture, out-of-order, merchant mismatch, durable inbox, refund/cancel race. | NOT RUN |
| E2E-06 | Pisahkan dua skenario: unbalanced dan closed period; late external event dan reopen. | NOT RUN |
| E2E-07 | Tambah refund wallet/top-up reversal, retry dari device berbeda dan ledger reconciliation. | NOT RUN |
| E2E-08 | Tambah precision, negative qty, transit, opname concurrency dan value ledger. | NOT RUN |
| E2E-09 | Tambah revoked role, TTL, offline draft-only P1 dan reprice decision. | NOT RUN |
| E2E-10 | Tambah receive berulang, loss resolution, manifest close gate dan custody history. | NOT RUN |
| E2E-11 | Pisahkan HR dan voucher; tambah rate snapshot, cancel/rework, voucher reserve release. | NOT RUN |
| E2E-12 | Tambah start ack terlambat, stop timeout, reserve expiry/payment binding dan safety interlock vendor. | NOT RUN |
| SEC-01 | Uji role revoke pada RLS, read non-sensitive, realtime, cache, storage dan refresh token. | NOT RUN |
| SEC-02 | Tambah signed URL expiry, SVG/active content, scan quarantine, content disposition. | NOT RUN |
| SEC-03 | Pisahkan injection/XSS/CSRF/CSV menjadi test ID individual, include negative permission. | NOT RUN |
| SEC-04 | Tambah grant issuance/revoke, tenant consent, PA MFA, audit trail. | NOT RUN |
| SEC-05 | Tambah token replay/referrer, redaction, revoked/expired dan minimal DTO. | NOT RUN |
| PERF-01 | Definisikan mix read/write, warm/cold cache, durations, data cardinality, p95 per route dan error budget. | NOT RUN |
| REC-01 | Tambah actual data gap, backup isolation, reconcile provider and cash, restore privacy deletion. | NOT RUN |
| UX-01 | Definisikan jumlah dan pengalaman operator, task scenario, start/stop metric, error rate. | NOT RUN |
| UX-02 | Tambah partial print, retry/copy label tanpa order baru, bridge permissions. | NOT RUN |
| ACC-01 | Tambah focus trap, keyboard-only flow, contrast, error announcement per screen. | NOT RUN |
| OBS-01 | Tambah worker crash after remote success, DLQ replay, alert owner and resolution timestamp. | NOT RUN |
| REG-01 | Tambah old client/new API compatibility, data migration reconciliation, recovery/forward fix. | NOT RUN |

## 9. Red Team Audit — 24 skenario desain
Analisis penyalahgunaan/kegagalan hipotetis pada sistem kita sendiri; belum pernah dijalankan terhadap aplikasi atau server. Expected outcome adalah acceptance gate, bukan hasil PASS.
| ID | Risiko | Trace | Skenario | Expected outcome / invariant | Domain |
| --- | --- | --- | --- | --- | --- |
| RT01 | P0 | X01/X07 | Kasir A mengakses order B via API, Data API, RPC, Storage, Realtime. | Semua deny; tidak ada payload/metadata/side effect. Uji SELECT/INSERT/UPDATE/DELETE dan signed URL. | Isolasi tenant |
| RT02 | P0 | AUTH-06/X13 | Dua owner serentak mencabut role masing-masing; kasir mencoba grant owner. | Owner aktif minimal satu; role escalation deny; audit immutable. | RBAC |
| RT03 | P0 | POS-02/X02 | Commit order sukses, respons timeout; retry setelah TTL atau dari kasir lain. | Satu order, nomor, jurnal dan payment; reauth scope sebelum replay. | Idempotency |
| RT04 | P0 | POS-04/X04 | QRIS pending, tunai melunasi, lalu callback capture QRIS tiba. | Satu alokasi yang sah; excess liability/reconcile/refund; tidak salah saldo atau pendapatan. | Pembayaran |
| RT05 | P0 | POS-06/X03 | Dua refund bersamaan atas payment 100k, masing-masing 80k. | Satu reservasi 80k; yang lain reject/limit; confirmed+reserved ≤100k. | Refund |
| RT06 | P0 | CUS-04 | Dua kasir membayar dari saldo 20k masing-masing 15k. | Satu berhasil; saldo 5k; ledger satu event. | Wallet |
| RT07 | P0 | FIN-01/X09 | Kasir collect cash saat supervisor menutup laci. | Lock yang sama; payment masuk sebelum close atau ditolak; expected drawer benar. | Shift |
| RT08 | P0 | FIN-07/X05 | Callback valid tiba setelah periode akuntansi ditutup. | Event durable; posting mengikuti kebijakan late event, tidak mengubah periode tertutup. | Closing |
| RT09 | P0 | POS-05/X08 | Cucian selesai QC di workshop, tetapi paket belum kembali ke outlet; kasir hendak handover. | Tidak bisa serah sampai custody tervalidasi; tidak release rak salah. | Produksi |
| RT10 | P0 | OPS-01 | Approval 10k digunakan untuk refund 100k atau digunakan ulang setelah edit order. | Hash dan version mismatch deny; one-time consume dalam transaksi. | Approval |
| RT11 | P1 | INV-05/X18 | Kirim 10, terima 6, scan ulang 6, paket hilang 4. | Terima hanya 6; transit 4 sampai exception; nilai stok berimbang. | Stok |
| RT12 | P1 | MKT-02/03 | Voucher kuota 1 dipakai bersamaan; refund poin yang sudah dibelanjakan. | Satu redemption; reversal mengikuti policy dan exception, tidak saldo negatif. | Promo |
| RT13 | P1 | OPS-05/X17 | Perangkat offline, role dicabut, user berganti tenant, draft lama disinkronkan. | Deny finalisasi role lama; isolasi/purge data lokal; conflict tidak overwrite. | Offline |
| RT14 | P1 | CUS-06 | Link tracking bocor melalui log/referrer; token sudah revoke. | Token expired/revoked ditolak; log redacted, PII minimal. | Privasi |
| RT15 | P1 | COM-03/X20 | Worker crash setelah provider menerima pesan, sebelum status disimpan. | Reconcile provider ID/idempotency atau status UNKNOWN; retry aman, tidak klaim exactly-once tanpa dukungan. | Notifikasi |
| RT16 | P0 | IOT-02/03 | Reservasi kedaluwarsa sebelum pembayaran tiba; ack start terlambat atau perangkat offline. | Tidak start mesin sesi salah; reconcile/refund; fail-safe hardware tetap berlaku. | IoT |
| RT17 | P0 | SAA-05 | Admin support mencoba akses tanpa grant atau grant expired. | Deny, audit, revoke segera; PII tidak terbuka secara default. | Platform |
| RT18 | P1 | SAA-06 | Pertanyaan analitik atau teks data meminta informasi tenant lain. | Tools read-only scoped; tidak ada PII lintas tenant; sumber agregat valid. | AI |
| RT19 | P1 | OPS-03 | Impor CSV salah satu baris invalid, ekspor formula berbahaya dan URL file tenant lain. | Rollback impor, escape ekspor, URL akses ditolak. | File |
| RT20 | P1 | X12 | DB dipulihkan dari backup sebelum pembayaran terakhir. | Reconcile provider event dan kas fisik; tidak menduplikasi nota; gap RPO dilaporkan. | Recovery |
| RT21 | P1 | LOG-04 | Kurir menerima COD namun belum menyetor; pelanggan klaim sudah lunas. | Catat collection customer dan kas dalam penguasaan kurir, setoran terpisah; tidak double revenue. | COD |
| RT22 | P1 | X11 | Harga 0, diskon 100%, qty pecahan pcs, rounding 1,21 ke 0,5, perubahan tarif selama quote. | Aturan deterministik; invalid qty ditolak; harga mismatch conflict; nol total status jelas. | Pricing |
| RT23 | P1 | CUS-05 | Gabungkan dua pelanggan dengan saldo aktif, consent berbeda, invoice historis. | Tidak ada ledger hilang; consent paling restriktif sampai diverifikasi; audit/alias. | Merge |
| RT24 | P1 | HR-03/05 | Rework task dan retry payroll setelah rate berubah. | Rate snapshot; komisi tidak ganda; payout idempotent dan koreksi via ledger. | Payroll |

## 10. Remediation plan dan release gate
| Gate | Pekerjaan wajib | Bukti kelulusan |
| --- | --- | --- |
| A — baseline v2 sebelum coding produksi | Selesaikan X10/X13/X23; scope, keputusan open, role/action matrix, workflow, field schema, RTM; prioritas berdasarkan dependency. | PO/engineering/QA sign-off; gap benchmark diputuskan include/defer/out. |
| B — fondasi sebelum migration produksi | X01/X06/X07/X09; DDL/migration, policy matrix, role/tenant bootstrap, chart akun, shift dasar, audit & approval. | CI migration, FK dan RLS allow/deny tests pada staging; no P0 terbuka untuk fondasi. |
| C — kasir pilot | X02/X03/X05/X08/X11/X12/X14/X17; formal OpenAPI, payment/refund/ledger state, production/custody, backup/restore. | Concurrency, timeout, rollback, reconciliation, UI operator test; pilot tunai tanpa provider sampai gate D. |
| D — modul lanjut | Stok, HR, membership, promo, workshop, kurir; X18/X19/X21; setiap gap diputuskan. | Ledger stock/wallet/payroll dan approval test; legal/accounting sign-off sesuai modul. |
| E — integrasi | X04/X20/X24; vendor sandbox, webhook, EDC/QRIS, WA, printer, IoT safety, offline. | Provider reconciliation, late event, dead letter, hardware safety dan failure recovery; tidak ada P0/P1 blocking. |
| F — produksi dan audit ulang | X12/X15/X16/X22/X25; SLO, security, DR, privacy, accessibility, runbook, feature flag. | Skor dokumentasi ≥95, semua P0 ditutup, P1 blocker ditutup, actual tests PASS dan evidence tersimpan; go/no-go tertulis. |

PIC usulan: PO memutuskan scope/aturan bisnis, engineering lead/DBA DDL dan API, security lead threat model/RLS, akuntan chart/recognition/refund, QA traceability dan test, ops restore/on-call, vendor hardware/payment, legal/HR/privacy kebijakan. Ini peran usulan, bukan penugasan orang yang telah disetujui.
## 11. Referensi eksternal dan batas verifikasi
- [Fitur publik Smartlink](https://www.smartlink.id/fitur)
- [Indeks tutorial SmartOwner; judul saja](https://linktr.ee/TutorialVideoSmartowner)
- [Indeks tutorial Smartlink kasir; judul saja](https://linktr.ee/smartlinktutor)
- [Monetisasi publik](https://www.smartlink.id/biaya)
- [Deskripsi aplikasi kasir](https://play.google.com/store/apps/details?id=com.sinadme.kasirsinadme)
- [RLS dan policy test](https://supabase.com/docs/guides/database/postgres/row-level-security)
- [Grant, API surface dan schema](https://supabase.com/docs/guides/api/securing-your-api)
- [Privileged function dan EXECUTE](https://supabase.com/docs/guides/database/functions)
- [Field-level access](https://supabase.com/docs/guides/database/postgres/column-level-security)
- [BOLA dan object authorization](https://api-security.owasp.org/editions/2023/en/0xa1-broken-object-level-authorization/)
- [Property-level authorization](https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization/)

**Kesimpulan:** v1.0 dipertahankan sebagai baseline. Jangan menyebut PRD v2 development-ready sebelum perbaikan, formal specification, dan audit ulang. Laporan ini tidak mengubah PRD asli.
