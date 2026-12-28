# Audit Ulang — Laundry Manager PRD v2.0

**28 Desember 2026 · Hasil review desain mandiri · NO-GO terhadap standar 95/100**

Objek: Master_Blueprint_PRD_Laundry_v2.html/.md dan artefak teknis dalam paket ini. Baseline: v1.0, 128 temuan, audit awal 59,7/100. Audit ulang mencakup seluruh register 128 dan 89 layar; bukan sampling. Nilai ini adalah penilaian reviewer dokumen, bukan skor penetration test atau sertifikasi. Pengembang dan reviewer adalah asisten yang sama; review independen tetap dibutuhkan.

**Skor v2.0: 81.0/100** · kenaikan 21.3 poin · selisih ke target 14.0 poin.

Tidak ada penutupan temuan final yang diklaim. 19 catatan memiliki rancangan/keputusan eksplisit menunggu validasi; 108 diremediasi sebagian (detail atau evidence tersisa); 1 terbuka karena benchmark tidak terverifikasi (G14). Semua 29 P0 dan 87 P1 lama masih berstatus OPEN FOR FINAL GATE, bukan berarti 29/87 risiko belum pernah ditangani secara desain. Catatan temuan bisa saling beririsan.

## 1. Pemeriksaan yang benar-benar dilakukan


| Pemeriksaan | Hasil | Batas |
| --- | --- | --- |
| Register audit | 128/128 ID identik | Cakupan bukan closure |
| Katalog layar | 89/89 ID identik | Kelompok layar, bukan inventaris visual penuh |
| Referensi tabel di katalog aksi | 201 definisi; semua target tersedia | Tidak membuktikan FK dapat dieksekusi |
| Kamus data | 1781 entri kolom; 517 FK entries | Kandidat, constraint agregat belum |
| API | 339 operasi unik, 374 baris action mapping | 4 provider nested DTO belum, response sebagian besar provisional |
| Request schema | 243 syntax checked Draft202012Validator | Bukan full OpenAPI validation atau server contract test |
| Katalog QA | 354 ID unik, 24 red team | Seluruh test aplikasi NOT RUN |
| Reference model | 18/18 PASS (Hasil_Uji_Model.txt) | Model Python dan 1 JSON Schema check; bukan database race/runtime |
| SQL | File kandidat 201 tabel dengan FK, check, RLS default deny dan indeks | Tidak dieksekusi; tidak untuk production |
| Original | SHA-256 tercatat; file v1 tidak diubah | Tidak ada perubahan GitHub/Supabase |


## 2. Iterasi remediasi dan pemeriksaan ulang

**Putaran 1 — rekonstruksi:** semua 89 layar diuraikan kembali, 25 temuan lintas modul dan 14 gap diberi solusi atau keputusan eksplisit; data model dan action register dibuat. Pemeriksaan statis awal menunjukkan referensi tersedia tetapi menemukan nested DTO generik dan kebutuhan perincian reversal.

**Putaran 2 — koreksi:** tambahkan debit note tersendiri dan reversal alokasi yang terhubung credit note atau refund (tepat satu sumber); credit reclassifies excess tanpa reversal kedua saat refund dibayar. Perketat UNKNOWN refund reservation, approval entity_type, dan status posted journal. Tambahkan custody kurir dan cegah lokasi ganda. Mixed basket ditahan sampai per-line recognition disetujui. 19 kelompok nested DTO internal diubah menjadi schema typed; empat provider event sengaja tetap provisional.

**Putaran 3 — verifikasi ulang:** jalankan pengecekan ID, FK refs, operationId, JSON Schema request, test IDs, lalu ulang 18 reference model checks; semua pemeriksaan yang dijalankan lulus. Tidak menjalankan runtime tests yang tidak mungkin dibuktikan dari dokumen. Hasil akhir masih NO-GO.

## 3. Scorecard berbobot (rubrik sama seperti v1)

Jangkar: 0 tidak ada, 25 nama/konsep, 50 parsial, 75 detail cukup dengan gap, 100 lengkap/konsisten dengan bukti review. Nilai di antara jangkar merupakan estimasi reviewer, bukan angka otomatis. Bobot tidak diubah untuk mengejar target.


| Kategori | Bobot | v1 | v2 | Kontribusi v2 | Bukti / kekurangan |
| --- | --- | --- | --- | --- | --- |
| Kelengkapan fitur & spesifikasi | 15% | 65 | 90 | 13.50 | 89/89 layar, 128/128 ID, scope gap eksplisit; G14 belum diverifikasi; label tombol–aksi belum seluruhnya bijektif. |
| Business logic & workflow | 15% | 60 | 85 | 12.75 | Harga, payment/credit/refund, custody, ledger, stock, state rules; 18 reference tests pass; approval finance dan mixed basket belum final. |
| Database & integritas | 15% | 55 | 80 | 12.00 | 201 tabel, 1.781 kolom, 517 FK entries; DDL candidate/checks/indexes; aggregate caps, exclusion, journal immutability, transactional functions dan DB execution belum tersedia. |
| Keamanan & hak akses | 15% | 62 | 78 | 11.70 | Default deny, RLS enabled/forced, action role proposals, Storage/Realtime policy; operational grants/RLS/RPC dan field projections belum teruji. |
| UI/UX & navigasi | 10% | 65 | 75 | 7.50 | Seluruh route v1, control states, text wireflow, mobile/accessibility; belum visual per layar, flow pilot dan WCAG evidence. |
| API & arsitektur | 10% | 52 | 83 | 8.30 | 339 operasi unik, 243 request schemas syntax-checked, 19 internal nested DTO groups added; provider DTO 4 provisional, response projek sebagian besar belum frozen; OpenAPI full lint belum. |
| Testing & edge cases | 10% | 63 | 85 | 8.50 | 354 scenario IDs termasuk 24 RT, traceable; 18 reference tests executed; no per-action exhaustive fixtures or runtime E2E/security evidence. |
| Integrasi & skalabilitas | 5% | 60 | 70 | 3.50 | Outbox/inbox, late events, retries, DR/SLO, device safety; provider sandbox, hardware, capacity/cost dan load/restore evidence belum. |
| Kesiapan implementasi | 5% | 48 | 65 | 3.25 | Fase berdasarkan dependensi dan gate jelas; approval owner/finance/legal/vendor belum, SQL/API/RLS belum verified executable. |
| TOTAL | 100% | 59.7 | 81.0 | 81.00 | Target ≥95 belum tercapai |


## 4. Audit ulang 25 aspek — seluruh aspek


| Aspek | Perbaikan tersedia | Bukti ID | Gap tersisa |
| --- | --- | --- | --- |
| Completeness | Meningkat; 89 layar lengkap pada level kelompok | X10/G14 | Button label↔operation mapping eksplisit per komponen; scope decision. |
| Competitor parity | 14 gap keputusan/solusi; satu unknown | G01–G14 | Verifikasi Smartlink trial sah, owner signoff. |
| Functional requirements | Aturan per layar dan acceptance | L-* | Freeze UX/detail state per subflow. |
| Non-functional | SLO, workload, DR targets | X12/X15/X25 | Cost/load/restore evidence. |
| Business process | Custody, manifest dan shift dependency diperbaiki | X08/X09 | Operator validation. |
| Business logic | Rules invoice/credit/refund, pricing, inventory, payroll | X03/X05/X11/X18/X19 | Accounting signoff, transactional proofs. |
| UI/UX | Text wireflows + shared state | X22 | Wireframes semua layar dan usability. |
| Navigation | 89 rute, role-filter menus | X13/X22 | Navigation graph dan component mapping visual. |
| Component/action | 374 action rows; 339 operations | X10 | Explicit one-to-one UI controls incl local/dialog actions. |
| Form/validation | 243 request schemas, typed nested internal | X10/X11 | All conditional required/enum/max and response field schema freeze. |
| Database schema | 201 candidate tables | X06 | DDL execution, exclusions, constraints, migration order. |
| Database relationship | 517 FK entries, composite tenant | X06 | Cross-parent aggregate checks, trigger/command validation. |
| API contract | 339 operations; typed inputs | X10 | Full OpenAPI lint, response DTOs, provider adapters, per-action permission. |
| Architecture | BFF private data, workers, queue/DR | X07/X15 | Actual infra and roles/queue config. |
| Authentication | MFA, invite, reset, session registry | L-AUTH-* | Auth integration and recovery tests. |
| Authorization | Atomic action proposals; approval rules | X13 | Actual per-action grant and field restrictions reviewed. |
| Multi-tenancy | Composite FK and deny direct client | X01/X06 | Negative DB/API/Storage/Realtime tests. |
| Security/privacy | Data minimization, retention, JIT support | X01/X07/X16 | Legal policy, security tests and operational RPC. |
| Financial integrity | Invoice and ledger separated; event matrix | X03/X05 | Accountant approval, posted ledger immutability and reconciliation tests. |
| Integration | Inbox/outbox, EDC, settlement, IoT | X04/X20/X24 | Provider sandbox, signature adapters, hardware acceptance. |
| Edge case | 24 RT + scenario catalogue | RT01–RT24 | Executable state and adversarial fixtures. |
| Offline/concurrency | Draft only, durable command ID/locks | X02/X17 | DB concurrency, device purge/revoke tests. |
| Testing/QA | 354 scenarios, 18 reference checks | X14 | Per-action/field fixtures and runtime results. |
| Deployment/scalability | F0–F5 gates, CI/CD, SLO/backup | X12/X15 | Actual staging, migrations and drill. |
| Traceability | 89 screens and all 128 findings mapped | X14 | Button-field-to-test and full API response/data lineage evidence. |


## 5. Red Team Audit — hasil ulang seluruh 24 skenario

Kategori MODEL berarti sebagian invariant diuji di reference model Python secara sekuensial, bukan serangan nyata atau concurrency test. DESIGN berarti kontrol dan acceptance telah ditetapkan tetapi belum dieksekusi. Semua skenario tetap NOT RUN pada aplikasi.


| ID | Risk | Skenario | Kontrol/expected | Bukti saat ini | Status runtime |
| --- | --- | --- | --- | --- | --- |
| RT01 | P0 | Kasir A mengakses order B via API, Data API, RPC, Storage, Realtime. | Semua deny; tidak ada payload/metadata/side effect. Uji SELECT/INSERT/UPDATE/DELETE dan signed URL. | DESIGN ONLY: X01/X07 | NOT RUN |
| RT02 | P0 | Dua owner serentak mencabut role masing-masing; kasir mencoba grant owner. | Owner aktif minimal satu; role escalation deny; audit immutable. | DESIGN ONLY: AUTH-06/X13 | NOT RUN |
| RT03 | P0 | Commit order sukses, respons timeout; retry setelah TTL atau dari kasir lain. | Satu order, nomor, jurnal dan payment; reauth scope sebelum replay. | MODEL PARTIAL: test_idempotency_and_scope | NOT RUN |
| RT04 | P0 | QRIS pending, tunai melunasi, lalu callback capture QRIS tiba. | Satu alokasi yang sah; excess liability/reconcile/refund; tidak salah saldo atau pendapatan. | MODEL PARTIAL: test_late_capture | NOT RUN |
| RT05 | P0 | Dua refund bersamaan atas payment 100k, masing-masing 80k. | Satu reservasi 80k; yang lain reject/limit; confirmed+reserved ≤100k. | MODEL PARTIAL: test_refund_cap_unknown_reserved | NOT RUN |
| RT06 | P0 | Dua kasir membayar dari saldo 20k masing-masing 15k. | Satu berhasil; saldo 5k; ledger satu event. | MODEL PARTIAL: test_wallet_sequential_cap_model | NOT RUN |
| RT07 | P0 | Kasir collect cash saat supervisor menutup laci. | Lock yang sama; payment masuk sebelum close atau ditolak; expected drawer benar. | MODEL PARTIAL: test_shift_cash_formula (bukan lock) | NOT RUN |
| RT08 | P0 | Callback valid tiba setelah periode akuntansi ditutup. | Event durable; posting mengikuti kebijakan late event, tidak mengubah periode tertutup. | DESIGN ONLY: FIN-07/X05 | NOT RUN |
| RT09 | P0 | Cucian selesai QC di workshop, tetapi paket belum kembali ke outlet; kasir hendak handover. | Tidak bisa serah sampai custody tervalidasi; tidak release rak salah. | MODEL PARTIAL: test_custody_gate | NOT RUN |
| RT10 | P0 | Approval 10k digunakan untuk refund 100k atau digunakan ulang setelah edit order. | Hash dan version mismatch deny; one-time consume dalam transaksi. | MODEL PARTIAL: test_approval_binding | NOT RUN |
| RT11 | P1 | Kirim 10, terima 6, scan ulang 6, paket hilang 4. | Terima hanya 6; transit 4 sampai exception; nilai stok berimbang. | MODEL PARTIAL: test_transit_and_cod + test_weighted_stock_residual | NOT RUN |
| RT12 | P1 | Voucher kuota 1 dipakai bersamaan; refund poin yang sudah dibelanjakan. | Satu redemption; reversal mengikuti policy dan exception, tidak saldo negatif. | DESIGN ONLY: MKT-02/03 | NOT RUN |
| RT13 | P1 | Perangkat offline, role dicabut, user berganti tenant, draft lama disinkronkan. | Deny finalisasi role lama; isolasi/purge data lokal; conflict tidak overwrite. | DESIGN ONLY: OPS-05/X17 | NOT RUN |
| RT14 | P1 | Link tracking bocor melalui log/referrer; token sudah revoke. | Token expired/revoked ditolak; log redacted, PII minimal. | DESIGN ONLY: CUS-06 | NOT RUN |
| RT15 | P1 | Worker crash setelah provider menerima pesan, sebelum status disimpan. | Reconcile provider ID/idempotency atau status UNKNOWN; retry aman, tidak klaim exactly-once tanpa dukungan. | DESIGN ONLY: COM-03/X20 | NOT RUN |
| RT16 | P0 | Reservasi kedaluwarsa sebelum pembayaran tiba; ack start terlambat atau perangkat offline. | Tidak start mesin sesi salah; reconcile/refund; fail-safe hardware tetap berlaku. | MODEL PARTIAL: test_iot_expired_gate | NOT RUN |
| RT17 | P0 | Admin support mencoba akses tanpa grant atau grant expired. | Deny, audit, revoke segera; PII tidak terbuka secara default. | DESIGN ONLY: SAA-05 | NOT RUN |
| RT18 | P1 | Pertanyaan analitik atau teks data meminta informasi tenant lain. | Tools read-only scoped; tidak ada PII lintas tenant; sumber agregat valid. | DESIGN ONLY: SAA-06 | NOT RUN |
| RT19 | P1 | Impor CSV salah satu baris invalid, ekspor formula berbahaya dan URL file tenant lain. | Rollback impor, escape ekspor, URL akses ditolak. | DESIGN ONLY: OPS-03 | NOT RUN |
| RT20 | P1 | DB dipulihkan dari backup sebelum pembayaran terakhir. | Reconcile provider event dan kas fisik; tidak menduplikasi nota; gap RPO dilaporkan. | DESIGN ONLY: X12 | NOT RUN |
| RT21 | P1 | Kurir menerima COD namun belum menyetor; pelanggan klaim sudah lunas. | Catat collection customer dan kas dalam penguasaan kurir, setoran terpisah; tidak double revenue. | MODEL PARTIAL: test_transit_and_cod | NOT RUN |
| RT22 | P1 | Harga 0, diskon 100%, qty pecahan pcs, rounding 1,21 ke 0,5, perubahan tarif selama quote. | Aturan deterministik; invalid qty ditolak; harga mismatch conflict; nol total status jelas. | MODEL PARTIAL: test_weight_rounding + test_piece_fraction_rejected + test_zero_total + test_quote_schema | NOT RUN |
| RT23 | P1 | Gabungkan dua pelanggan dengan saldo aktif, consent berbeda, invoice historis. | Tidak ada ledger hilang; consent paling restriktif sampai diverifikasi; audit/alias. | DESIGN ONLY: CUS-05 | NOT RUN |
| RT24 | P1 | Rework task dan retry payroll setelah rate berubah. | Rate snapshot; komisi tidak ganda; payout idempotent dan koreksi via ledger. | DESIGN ONLY: HR-03/05 | NOT RUN |


## 6. Temuan tersisa dan temuan baru saat rekonstruksi

Daftar berikut melengkapi register 128, tidak dihitung ulang sebagai 128 bug baru. Prioritas adalah risiko jika dijadikan spesifikasi final sekarang.


| ID | Risk | Gap | PIC usulan | Gate | Closure evidence |
| --- | --- | --- | --- | --- | --- |
| V2-01 | P0 | Operational SQL belum ada command procedures, balance/immutability trigger, caps, exclusion, migrations tested | Data/engineering | F0 | DDL verified in local Supabase/Postgres + race/negative tests; journal posting atomic, immutable, balanced. |
| V2-02 | P0 | Default-deny RLS belum disertai operational principal/RPC policies; aplikasi akan tidak bisa mengakses data sebelum grant benar | Security/backend | F0 | Live scope policies per principal, role tests A/B, Storage and Realtime, Supabase advisors. |
| V2-03 | P0 | API response DTO/projection belum formal untuk sebagian besar operasi; x-role proposals bukan actual enforcement | API/security | F0/F1 | Freeze exact schemas, provider callback adapters, per-action authorization and OpenAPI linter/contract tests. |
| V2-04 | P0 | Accounting policy belum disetujui; mixed service/retail line recognition belum complete | Accountant/owner | F1/F3 | Finance signed recognition, event fixture matrix, reconciliation and tax rules; mixed feature stays disabled. |
| V2-05 | P0 | Provider/hardware evidence unavailable; QRIS/EDC/IoT signature/ack contracts cannot be certified | Vendor/engineering | F4/F5 | Vendor selected, sandbox tests, hardware fail-safe acceptance; features disabled before approval. |
| V2-06 | P1 | UI button mapping is by action/endpoint, not every control ID and exact visual layout | Design/QA | F0/F1 | Component registry and wireframes 89 screens/subflows; operator review and keyboard/accessibility. |
| V2-07 | P1 | Test catalogue scenario level, not full Given/When/Then fixtures and actual execution | QA | F0–F5 | Test per action/field/permission and runtime E2E; evidence reviewed. |
| V2-08 | P1 | RPO, load, cost and DR assumptions not measured | Ops/owner | F1 | Select staging/plan, load and recovery drills, measure RPO/RTO and cost. |
| V2-09 | P1 | 15 proposed decision records awaiting approval, legal/privacy/payroll policies | Product/legal | By phase | Signed decision log; scope and legal acceptance per relevant phase. |
| V2-10 | P2 | G14 Smartlink laundry digital unverified; parity not certified | Product owner | F5 | Authorized trial/interview and documented include/exclude decision. |


## 7. Remediation acceptance dan target 95

Tidak cukup mengubah nilai reviewer atau jumlah halaman. Agar target dicapai, selesaikan V2-01–10 sesuai gate; lakukan independent product/security/finance review. Untuk dokumen: bekukan DTO response semua 339 operasi, audit komponen/tombol per layar dan conditional fields, formal state transitions dan DB/RLS/permission contracts, serta traceability tingkat aksi. Untuk fase produksi: jalankan migration/DB constraints dan seluruh test relevan di staging; vendor/legal/accounting approval sebelum fitur yang bergantung padanya diaktifkan. Tidak ada waiver P0. P1 yang menghambat modul tidak boleh diabaikan. Ulang skor dengan bobot yang sama dan evidence baru.

**Keputusan akhir:** 81,0/100, belum memenuhi ≥95/100. Kandidat v2.0 layak untuk review dan prototype terisolasi, bukan untuk implementasi produksi atau financial go-live. Tidak ada basis untuk menyatakan 95/100 sekarang.

## 8. Jejak sumber

SHA-256 baseline DOCX: `af4027a8a6fd5e0b2fc77e697a8e352c7eed31eb45de24063e3479692185a7b6`. Register 128 asli dan laporan audit v1 dibaca langsung. Rujukan teknis: https://supabase.com/docs/guides/api/securing-your-api ; https://supabase.com/docs/guides/database/postgres/row-level-security ; https://supabase.com/changelog.md . Benchmark publik Smartlink dari audit sebelumnya; tidak login/akses private.
