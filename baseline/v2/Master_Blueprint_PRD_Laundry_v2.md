# MASTER BLUEPRINT & PRD — Laundry Manager v2.0

**Full remediation candidate · 28 Desember 2026 · Belum Development Ready**

Dokumen normatif kandidat ini menggantikan rancangan v1.0 untuk review. Tidak menghapus baseline historis. Semua 89 layar v1 dipertahankan; aturan revisi di bawah mengalahkan aturan lama apabila berbeda. 128 temuan ditelusuri, tetapi tidak semuanya ditutup. Laporan audit ulang dan register memberikan status yang sebenarnya.

# 1. Keputusan produk dan ruang lingkup

**Status:** baseline rekonstruksi v2.0 kandidat, belum disahkan. Nama sementara Laundry Manager. Tujuan: operasional laundry multi-tenant untuk satu atau lebih outlet, workshop terpisah, dan layanan pelanggan. Tidak menyalin kode, identitas, API atau database Smartlink. Semua kebijakan di bawah adalah rancangan yang diusulkan; fitur yang bergantung pada keputusan legal, keuangan, perangkat, atau vendor harus tetap nonaktif hingga gate disetujui.

Tenant = bisnis; outlet = lokasi penerimaan/penyerahan; workshop = lokasi produksi. Satu akun dapat memiliki beberapa membership. Scope lokasi fisik produksi berbeda dari outlet penjualan. IDR adalah satu-satunya mata uang MVP; zona waktu versi historis, default Asia/Jakarta. UI dan API tetap Bahasa Indonesia dengan ID teknis berbahasa Inggris.

**MVP F0–F1:** identity, akses, tenant, outlet/workshop, layanan/tarif, shift dan jurnal dasar, kasir tunai, nota browser, pelanggan, produksi, QC, packing, rak, manifest internal, handover, laporan dasar dan audit. QRIS, EDC, wallet, retail, payroll, loyalty, kurir eksternal, AI, IoT, SaaS komersial tidak otomatis tersedia dalam MVP. Offline hanya draft. Portal publik tracking opsional setelah security gate.

## 1.1. Keputusan yang memerlukan persetujuan

| ID | Usulan default (bukan persetujuan) | Penanggung jawab usulan / gate |
|---|---|---|
| DEC-01 | Nama sementara, identitas independen | Owner / F0 |
| DEC-02 | IDR, Asia/Jakarta; pajak nonaktif sampai jenis pajak disahkan | Owner, akuntan / F0–F1 |
| DEC-03 | Akrual; pengakuan laundry saat layanan lengkap dan QC, bukan saat diterima pelanggan; retail saat diserahkan | Akuntan / F1 |
| DEC-04 | Kredit pelanggan default off, limit 0; max due 7 hari jika owner mengaktifkan | Owner, akuntan / F1 |
| DEC-05 | Single owner: allowlist terbatas reauth, default off; dual approval wajib reopen periode dan breakglass | Owner, security / F0 |
| DEC-06 | Refund dikaitkan credit atau pembayaran yang dibatalkan; kompensasi lewat incident | Owner, akuntan / F1 |
| DEC-07 | WhatsApp, QRIS, EDC, withdrawal, thermal: belum ada vendor terpilih | Owner, engineering / F4 |
| DEC-08 | Closed-loop deposit sendiri; bonus tidak dapat ditarik; expiry principal tidak diterapkan default | Owner, legal, finance / F3 |
| DEC-09 | Upah, pajak, BPJS, denda dan potongan: konfigurasi legal belum disahkan; tidak otomatis payroll legal | HR/legal / F3 |
| DEC-10 | Flat per outlet, grace 7 hari, tidak ada koin/premium nomor/afiliasi; pricing belum ditentukan | Owner / F5 |
| DEC-11 | Retensi PII, ledger, data residency, notifikasi insiden dan consent sesuai review legal Indonesia | Privacy/legal / F0–F1 |
| DEC-12 | RPO≤15 menit, RTO≤4 jam; biaya PITR dan kapasitas belum disetujui | Ops/owner / F1 |
| DEC-13 | Vendor IoT dan AI belum dipilih; perangkat harus melewati safety acceptance dan data policy | Vendor/legal / F5 |
| DEC-14 | Laundry digital Smartlink belum dipahami; verifikasi via akun trial sah/interview sebelum menentukan scope | Product owner / F5 |
| DEC-15 | Handover penuh per order di MVP; partial handover ditolak; retail P3; mixed basket masih feature-gated sampai per-line recognition dan alokasi uang muka disetujui | Owner / F1 |

# 2. Arsitektur, otorisasi dan isolasi

**ADR-01:** Next.js/TypeScript BFF (backend for frontend), PostgreSQL/Supabase Auth, private Storage, queue workers, HTTPS. Frontend menggunakan publishable key hanya untuk Auth bila perlu. Semua business data melalui BFF; tidak ada direct browser Data API business tables. Tidak mengekspos service-role key atau secret di client. Database schema `app_private` tidak dipublikasikan lewat PostgREST; RLS aktif default-deny, grants eksplisit hanya melalui principal server sempit setelah review. DDL kandidat sengaja tidak memberi grant atau membuat RPC operasional sampai izin per fungsi di-review. Dokumentasi teknis Supabase dicek 28 Desember 2026: https://supabase.com/docs/guides/api/securing-your-api ; https://supabase.com/docs/guides/database/postgres/row-level-security ; https://supabase.com/changelog.md . Tidak melakukan perubahan live.

```text
Mobile / web / native bridge -> TLS gateway -> BFF -> command/query service
                                       |             -> private PostgreSQL
                                       |             -> private object storage
                                       + Supabase Auth (JWT verified + live session registry)
Provider -> signature verifier -> durable inbox -> worker -> domain command + ledger
Domain transaction -> outbox -> worker -> provider / redacted notification / audit archive
Platform admin -> separate identity + MFA + support grant -> read-only projection
```

**SEC-01:** default deny. Server memvalidasi JWT signature, issuer, audience, expiry, session registry, live membership, status tenant, entitlement, scope outlet/workshop, aksi dan field projection sebelum menjalankan query/command. Jangan mempercayai role dalam user-editable metadata, header tenant, ID outlet atau actor_id dari body. Principal client tidak memiliki privilege pada schema domain. Worker menggunakan role sempit dan merchant/job scope, bukan identitas owner. Otorisasi selalu diperiksa kembali saat retry dan sebelum signed URL. 404 untuk objek tak terlihat; 403 untuk aksi tanpa permission. Authentication bootstrap verified identity dan token public merupakan kasus eksplisit, bukan tenant bypass.

| Role | Scope dan batas utama |
|---|---|
| O owner | Seluruh outlet bisnisnya; tetap butuh fresh MFA dan approval pada aksi sensitif; bukan platform admin |
| S supervisor | Outlet/workshop assigned; izin granular; tidak grant owner, tidak payroll/financial mutation tanpa izin |
| K kasir | Outlet dan shift sendiri, transaksi, pelunasan, customer minimum; request approval saja untuk aksi sensitif |
| P produksi | Workshop atau lokasi assigned; item dan paket terkait; tanpa harga/telepon/payroll orang lain |
| D kurir | Delivery assigned; alamat/penerima minimum; COD hanya tugas sendiri |
| A anggota | Self profile/session/notification/attendance/payslip yang terkait identitas |
| I investor | Aggregate kontrak efektif, tanpa PII atau payroll individual |
| C pelanggan/kiosk | Token scope, status minimal atau machine session miliknya, tanpa tenant API lain |
| PA platform | Principal terpisah MFA, tenant metadata minimum, JIT grant terbatas; tidak otomatis O |

**SEC-02:** seluruh domain FK tenant komposit `(business_id,parent_id)` ke `(business_id,id)`, termasuk role/member, payment/invoice, package/item, machine/event. Cross-parent relation (item milik order sama dengan package, task workshop valid, payment allocation invoice tenant/customer sesuai) wajib dicek dalam transaksi. Global identity/plan catalogue tidak menggunakan tenant FK. Semua objek Storage privat, path random dan tenant prefix server-generated, staged scan, download signed URL max 5m melalui permission check; tidak mempercayai object key klien. Realtime hanya event ID/jenis yang direduksi, channel server-authorized per scope, disconnect saat permission berubah. Database functions tidak boleh exposed bebas; revoke execute PUBLIC; jika privileged function diperlukan, non-exposed, fixed search_path, parameter sempit, cek actor dan scope di dalam. Tidak gunakan unrestricted service role untuk semua request.

**SEC-03:** Cookie secure HttpOnly SameSite + CSRF token untuk session-cookie flow atau bearer authorization untuk token flow; origin allowlist; output escaping, CSP, parameterized SQL; rate limit per IP/user/tenant/operation. OTP/token/secret tidak masuk logs. TLS; encryption at rest oleh penyedia yang dipilih; secret vault rotation, dependency lockfile dan scanning. Audit append-only, before/after redacted, request correlation; audit archive hash dan retention review. Privilege escalation, BOLA/IDOR, stale role, direct query/RPC, cross-tenant file/Realtime menjadi test negatif wajib.

# 3. Design system dan navigasi

Desktop: sidebar role-filter, context switcher, search, profile. Mobile: Beranda, Transaksi, Produksi (jika berizin), Menu; bottom bar untuk kasir. Dialog create/edit, drawer detail, dan subflow dari tombol termasuk layar kelompok. Semua route lama pada katalog dipertahankan; halaman baru gap kompetitor ditempatkan sebagai subflow modul terkait, tidak menambah route tanpa alasan. Menyembunyikan menu bukan otorisasi.

**Wireflow inti (tekstual, bukan mockup visual final):**

```text
Login -> MFA -> Pilih tenant/outlet -> Dashboard
Kasir: Shift aktif -> Transaksi baru -> Pilih pelanggan/guest -> Tambah item
    -> Quote & rincian -> Konfirmasi tunai/DP -> Simpan atomik -> Nota + intake bag
Produksi: Antrean -> Scan bag -> Claim -> Tahap -> QC -> Pack -> Rak/manifest balik
    -> Ready reducer -> Notifikasi -> Scan serah -> Pelunasan / approval kredit -> Handover
Owner: Dashboard -> Drill-down -> Detail ledger -> Rekonsiliasi -> Close period
```

Komponen standar: list search/filter/reset/pagination stable, skeleton, empty CTA, error+retry; form label/helper, required marker, field error + focus, server error summary, disabled submit saat request in-flight, success receipt; sensitive confirmation tampil entity, nominal, reason dan approval; destructive actions soft archive bila histori. Button state: hidden jika tidak berizin, disabled dengan alasan jika state tidak valid, busy saat pending, success/error + retry idempotent. 44 px target sentuh, 360 px mobile minimum, keyboard focus terlihat, screen-reader labels dan aria-live untuk perubahan status; tidak hanya warna. Test visual per layar dan WCAG acceptance masih gate tersendiri.

Field convention: UUID, ISO-8601 instant with offset untuk waktu, YYYY-MM-DD untuk business date, IDR integer Rp0–1.000.000.000.000 per command, qty decimal string max 3 digit fraksi, bp integer 0–10000, enum strict, nama 1–120, note/reason max 1000 (reason wajib pada aksi sensitif), file PDF/JPEG/PNG max 5MB melalui upload-intent. Null hanya field nullable; `?` berarti optional, omission berbeda dari null (PATCH omitted=no change; null hanya untuk field nullable). Server rejects unknown fields, computed fields tidak editable. Untuk nested fields yang belum memiliki DTO lengkap, jangan enable endpoint production.

# 4. Roadmap berdasarkan dependensi

| Fase | Cakupan | Gate wajib |
|---|---|---|
| F0 Fondasi | Auth, tenant, live session, RBAC, outlet, service, tariff, COA, period, shift/ledger primitives, approval, audit, private storage, support access, CI/CD | DDL/RLS dan API reviewed; negative tenant tests; accountant COA; decision log; zero blocking findings |
| F1 Kasir & produksi | POS cash, order, quote, intake bag, customer, payment, invoice, QC, pack, rack, workshop manifest, handover, browser receipt, dashboard | F0 complete; atomic posting, cash close race, refund/cancel, custody, operator pilot |
| F2 Keuangan lanjut | AR multi-invoice, batch billing, equity/prive, bank, report, reconciliation and closing | financial policy signed; ledger tie-out, late events, restore drill |
| F3 Manajemen | Inventory incl retail, deposit/membership, HR, payroll, promotion/referral/loyalty | legal and finance validation; value/cap/loan/loyalty tests |
| F4 Integrasi | QRIS/EDC, WhatsApp, thermal native bridge, courier/COD, vendor withdrawal if needed | vendor sandbox, webhook verify, reconciliation and hardware pilot |
| F5 Ekspansi | IoT, investor, SaaS billing, AI | contract/legal/provider safety; feature gates and dedicated risk review |

F0 dan F1 adalah dependensi, bukan izin memulai deployment produksi. Risiko P0/P1 tidak sama dengan label fase. Tidak ada waiver P0 atau P1 yang memblokir fase. Scope yang belum diputuskan tetap feature-disabled. Setiap perubahan dicatat version, rationale, affected API/data/test, approval owner/engineering/QA.

# 5. State machine dan aturan inti

## BR-01 Harga dan quote

Server canonical pricing: qty > 0, max 999999999.999; PCS/PAIR integral. `billable_qty = max(min_qty, ceil(qty/step)*step)` jika step aktif. Line subtotal = ROUND_HALF_UP(billable_qty * unit_price). Diskon item dahulu; order diskon alokasikan proporsional terhadap basis sisa diskon dengan largest remainder, tie line_no asc. Diskon <= subtotal; tax bp default 0; pajak sesudah diskon hanya setelah keputusan akuntan. Total = subtotal - discount + tax + delivery_fee, <= cap; server mengabaikan client total. Quote snapshot service/price/version/calendar/discount/promo; TTL5m, finalization validasi harga dan quota kembali, price version changed →409 REQUOTE_REQUIRED. Zero-total invoice dianggap SETTLED tanpa payment palsu.

## BR-02 Tagihan, payment, refund dan piutang

`net_invoice = gross + debit_notes - credit_notes` (koreksi positif ditulis sebagai debit_notes event yang terkait adjustment, bukan overwrite gross tanpa histori). `allocated_net = SUM(allocation) - SUM(allocation_reversal)`. `due = max(0,net_invoice - allocated_net - write_off)`; payment amount captured berdiri sendiri, tidak sama dengan revenue. Allocation cap per invoice; payment unallocated excess adalah liabilitas customer, bukan pendapatan. Write-off hanya AR recognized dan approved. Refund dengan credit note mengurangi tagihan dan alokasi terhubung; refund tanpa credit note mengembalikan uang dan membuka saldo kembali jika sebelumnya allocated. Credit note atas pembayaran lebih membuat refund obligation dan reversal allocation sebesar excess pada saat credit diterbitkan, dengan credit_note_id sebagai sumber; refund obligation yang dibayarkan tidak membuat reversal kedua. Refund tanpa credit menggunakan reversal allocation berreferensi refund_id. Setiap reversal hanya memiliki satu sumber, jumlah reversal tidak melebihi alokasi asal. Refund reserve cap = captured minus sum RESERVED/PROCESSING/UNKNOWN/CONFIRMED; release reserve hanya pada FAILED_FINAL verified atau cancelled confirmed. Refund ke metode asal kecuali approved exception; cash refund harus shift aktif. Cancel unpaid unstarted credit remaining gross dan cancel work; cancel setelah paid/started requires approval, disposition bag dan credit/refund obligation. Setelah handed over tidak cancel status; incident/return/credit adjustment saja.

| State | Transisi / syarat |
|---|---|
| Invoice settlement | UNPAID/PARTIAL/SETTLED/WRITTEN_OFF, derived due & writeoff; OVERPAYMENT exception terpisah |
| Payment intent | CREATED→PENDING→CAPTURED/FAILED/EXPIRED/CANCEL_REQUESTED/CANCELLED; late verified CAPTURED boleh dari EXPIRED/FAILED/CANCELLED dan tetap logged; no reversal of captured by stale event |
| Refund | REQUESTED→RESERVED→PROCESSING→CONFIRMED/FAILED_FINAL; UNKNOWN retains reservation; verified query/reconcile |
| Approval | REQUESTED→APPROVED/REJECTED/EXPIRED→CONSUMED once; canonical payload/version/tenant/outlet/amount hash |
| Shift | OPEN→CLOSING→CLOSED; payment lock same shift row; if CLOSING reject unless committed before lock |

## BR-05 Production dan lokasi

Order RECEIVED→QUEUED→IN_PROGRESS→PRODUCTION_COMPLETE→WAIT_RETURN→READY→HANDED_OVER; CANCELLED sebelum handover dengan rules; ON_HOLD flag terpisah. Task PENDING→CLAIMED→RUNNING↔PAUSED→DONE; rework new attempt, old history immutable. `production_complete = every required laundry item stage DONE and latest QC PASS` (retail does not generate laundry stage). `ready = production_complete AND all required final package item quantities match order AND all active final packages in designated release location AND no hold AND custody verified`. Release location default outlet, or assigned dropoff courier custody only under LOG-04 delivery gate. Status reducer executes atomically after QC/pack/receive/rack/incident resolution; task complete alone never sets READY. Intake bag created before manifest; lineage tracks split/merge. Package in transit has no on-site location; manifest receive atomic custody event; rack capacity slots lock. Full handover only: unique order handover, release rack and record actor/receiver/evidence. Delay notification until actual READY. SLA original due version calendar and override separate.

## BR-06 Atomic command & concurrency

Persistent `command_keys` unique tenant+operation+client ID plus business order client ID. Canonical request hash excludes transport token, includes normalized business fields. Recheck scope on replay. same key/same hash returns stored result, different hash 409. All writes (source, invoice, payment allocations, ledger, shift, approval consumption, audit/outbox) one DB transaction. Short Idempotency-Key cache optional but cannot replace persistent command key. Order of lock groups: tenant policy/period → outlet/shift → invoice/order → payment/refund → wallet/voucher → stock/rack/package/machine → counters, with sorted UUID per group; engineering must verify actual lock graph and retry serialization/deadlock max3 jitter. No external provider request within long DB txn: durable intent/outbox then network. Idempotency persisted across timeout, crash and actors; auth and permission replay required. Financial commands never finalized offline.

## BR-09–15 Modul lanjutan

Stock ledger quantity/value, moving weighted average exact ratio, residual assigned final issue, cap original returns, transfer through transit. Payroll event eligibility rate version per logical sales or QC completion; no duplication on rework; loan deduction capped by outstanding and allowed net. Loyalty earned once READY+settled eligible invoices; expiration lot, reversal debt when consumed, no negative available. Promo deterministic benefit priority. Outbox at-least-once processing, external unknown reconcile, not claim exactly-once send. Subscription entitlement server-side, grace then readonly preserving exports. AI typed aggregate read-only/no PII/no arbitrary SQL. IoT reservation/session/payment exact binding, signed commands/ack epoch; UNKNOWN quarantine; independent hardware safety, no remote bypass. Specific actions in catalogue and cross-remediation annex.

# 6. Accounting specification (usulan, accountant gate)

COA seeds minimum: 101 safe cash, 102 drawer cash, 103 bank, 104 provider clearing, 105 driver cash, 106 transit cash, 110 accounts receivable, 120 inventory, 125 stock transit, 130 employee loans, 201 customer advances, 202 customer wallet paid liability, 203 unallocated payment/refund payable, 204 supplier payable, 205 payroll payable, 206 investor payable, 207 tax payable, 208 membership deferred, 301 owner equity, 302 owner drawings, 303 opening equity, 401 laundry revenue, 402 retail revenue, 403 delivery revenue, 409 sales returns contra revenue, 501 COGS, 502 supplies expense, 503 payroll expense, 504 fee expense, 505 loss/variance, 506 bad debt, 507 customer compensation. Investor distribution account classification depends legal contract; propose equity distribution, not expense unless contract/accountant determines. SaaS billing platform ledger separate from tenant funds.

| Event | Debit | Credit |
|---|---|---|
| Opening balanced capital | Cash/bank/inventory | Opening equity or verified liabilities/equity |
| Open drawer | Drawer cash | Safe cash |
| Cash DP before recognition | Drawer cash | Customer advances |
| QRIS/EDC DP verified | Provider clearing | Customer advances |
| Recognition of laundry service | Customer advances applied + AR remainder | Laundry revenue (+tax payable if approved) |
| Retail handover (retail-only order sampai mixed basket gate) | Advance applied + AR remainder | Retail revenue (+tax) |
| Retail inventory issue | COGS | Inventory |
| Payment after recognition | Cash/bank/clearing/driver cash | AR allocated; excess refund liability |
| Credit before recognition | Customer advances (paid part) | Refund payable; unpaid part only invoice reduction |
| Credit after recognition | Sales returns (+tax reversal if approved) | AR up to outstanding; remainder refund payable |
| Refund tied to liability | Refund payable | Cash/bank/clearing |
| Refund of allocated payment without credit | AR if recognized, or advances if unrecognized | Cash/bank/clearing |
| Late overpayment | Cash/provider clearing | Unallocated/refund payable |
| AR writeoff approved | Bad debt | AR |
| Deposit principal topup | Cash/bank/clearing | Wallet liability |
| Deposit applied | Wallet liability | Advances or AR, depending invoice recognition |
| Deposit principal refund | Wallet liability | Cash/bank |
| Bonus promotional credit | No cash liability automatically; promotional discount on use (pending accountant approval) | No standalone cash revenue |
| Membership payment | Cash/bank/clearing | Membership deferred |
| Membership recognition daily | Membership deferred | Service/membership revenue |
| Settlement | Bank + fee expense | Provider clearing gross |
| COD collection | Driver cash | Advances or AR + excess liability |
| COD remittance | Drawer cash/bank/safe | Driver cash |
| Transfer dispatch/receive | Transit cash / destination cash | Source cash / transit cash |
| Shift closing actual cash | Safe cash | Drawer cash |
| Shift variance shortage/over | Loss/variance or drawer cash | Drawer cash or approved variance gain |
| Expense accrual/pay | Expense / payable | Payable / cash/bank |
| Capital/prive | Cash / owner drawings | Equity / cash |
| Inventory receipt | Inventory | Supplier payable (or cash) |
| Supplier payment | Supplier payable | Cash/bank |
| Usage/loss | Supplies expense/loss | Inventory |
| Transfer stock dispatch/receive | Stock transit / inventory destination | Inventory source / stock transit |
| Return to supplier | Payable or supplier receivable | Inventory (approved valuation difference separately) |
| Payroll accrual/payment | Payroll expense / payroll payable | Payroll payable / cash/bank |
| Employee loan disbursement/repayment | Employee loans / cash or payroll payable | Cash / employee loans |
| Customer compensation not price credit | Compensation expense | Payable or cash |
| Investor distribution approved/pay | Approved distribution account / investor payable | Investor payable / cash |

**FIN invariant:** ledger entries posted via one atomic function with >=2 lines, exactly one debit/credit positive per line, sum debits=credits, immutable after posting; reversal new journal once. Unique event source; no direct writes by client. Period closed blocks manual posting; verified late provider event stored in inbox and next open period suspense if allocation uncertain. Original event timestamp unchanged, posting_date in current open period, revision on reopened period dual control. No external event discarded merely because period closed. Reconcile invoice subledger AR and advance/wallet/refund liabilities to GL, cash shift to physical counted, clearing to provider reports, stock value to GL, payroll/investor payable to approved outstanding. Dashboard bookings=net dated invoice/credit events; revenue=recognized journal revenue net returns; receipts=confirmed cash/bank/clearing excluding internal transfers and topup displayed separately; backlog open orders; SLA ready on-time / ready cohort (denominator zero = n/a). Cashflow by event class O/I/F; eliminate intra-tenant transfers. Finance policy remains subject to accountant approval; edge cases of mixed retail/service and tax require formal posting fixture expansion before go-live.

# 7. Data, API and execution conventions

Data dictionary separate CSV, DDL candidate SQL. Common columns: id UUID PK, tenant tables business_id NOT NULL FK, created_at UTC, version integer for mutable concurrency. All tenant FKs composite and restrict. Immutable ledger/history rules are service/trigger invariants, not solved merely by FK; DDL candidate includes baseline constraints and default deny but not full transactional functions/policies. Need migration order test on local Supabase/Postgres, schema diff, grants review, query plans and advisors before applying. No live schema modified.

API prefix /api/v1. Auth routes here are product BFF contracts wrapping verified auth flows, not actual Supabase built-in endpoints. HTTP GET list response `{data:[...],next_cursor}` stable snapshot key; GET detail `{data:{...}}`; mutation `{data:{id,status,version},request_id}` with resource-specific extras. All nonpublic scoped actions require authorization, tenant/outlet context when relevant, version for mutable transitions, `Idempotency-Key` for financial/custody/sensitive mutations, durable client ID in commands where specified. `400 INVALID_REQUEST`, `401 UNAUTHENTICATED`, `403 FORBIDDEN`, `404 NOT_FOUND`, `409 CONFLICT/REQUOTE_REQUIRED`, `422 BUSINESS_RULE`, `429 RATE_LIMIT`, `503 UNAVAILABLE`. Errors `{error:{code,message,field_errors,request_id}}`. POST generally 201 create or 200/202 action; GET200. Contract candidate uses typed scalar/array schemas; nested advanced objects and full response projections remain review items. Catalog explicitly maps operations to screens and roles; navigation-only controls do not call APIs until action. When request schema variants share endpoint, disambiguate resource type or use separate operations after review; do not allow broader grants via union.

### Core nested DTOs

- Quote item: `{kind: SERVICE|RETAIL, service_id? UUID, product_id? UUID, qty: decimal string, perfume_id? UUID}` exactly one service/product; retail entitlement F3. Quote response: `quote_id,expires_at,lines[{line_no,qty,billable_qty,unit_price,discount,tax,line_total}],subtotal,discount,tax,delivery_fee,total,due_at`.
- Initial payment: `{client_payment_id:UUID,method_id:UUID,tendered:integer,cash_session_id?:UUID,reference?:string}` only cash verified in F1. Order response includes `id,number,status,payment_status,total,allocated_net,balance,version,receipt_revision`.
- Adjust line: `{item_id:UUID,new_qty:decimal string?,new_unit_price:integer?,reason:string}` at least one changed, approval where needed. Credit note is separate event.
- Pack item: `{code:string,items:[{order_item_id:UUID,qty:decimal string}],rack_id?:UUID}` each positive, exact totals, code unique. Handover requires all final package IDs.
- QC check: `{check_code:string,passed:boolean,notes?:string,file_id?:UUID}`, required checklist from snapshot.
- Invoice allocation: `{invoice_id:UUID,amount:integer>0}`, unique invoice within request, sum <= applied.
- Journal line: `{account_id:UUID,outlet_id?:UUID,debit:integer,credit:integer}`, XOR positive, sum debit=credit.
- Purchase item: `{product_id:UUID,qty:decimal string,unit_cost:integer,tax:integer}`; receipt line `{purchase_item_id:UUID,qty:decimal string,client_line_id:UUID}`; transfer line `{transfer_item_id:UUID,qty:decimal string}`; count line `{product_id:UUID,counted:decimal string}`. Additional advanced DTOs require formal schema review.

# 8. Operations, privacy and release gate

Targets: monthly availability 99.9% measured eligible request success/probe, separate provider SLI; p95 read≤500ms, create≤1500ms excluding network provider; staging 50 concurrent with 100k orders/tenant and workload 60% reads,20% checkout,10% production,10% reporting. Measure actual cost and query plans. Queue lease60s heartbeat20s, retry max8 exponential jitter, DLQ with ops alert, uncertain external state manual reconciliation. API timeout10s, DB statement5s baseline; no retry non-idempotent. CI: lint/unit/schema diff/integration/E2E/security/negative scopes; staging synthetic data, feature flag, expand-contract migration, backup before destructive migration, forward fix or approved restore not blind rollback. Ops on-call roles, alerts and runbooks to be confirmed before pilot. Target RPO≤15m RTO≤4h; plan PITR or approved archive; nightly isolated encrypted backups, quarterly restore rehearsal; freeze writes after restore until provider events/cash, durable IDs, ledger and privacy tombstones reconciled.

Retention proposals subject to legal review: ledger 10 years, operational PII 2 years inactive, attachments 90 days after case closed unless hold, logs90d, raw verified webhook30d after reconciliation, tracking30d after handover; consent event proof retained according to approved legal schedule. Customer/employee/user data request verification, scoped download, correction/anonymization and legal hold. Incident triage 1h proposed, contain/revoke credentials, assess impact, notify according to applicable law after legal decision; do not hard-code unverified legal timing. Backup restore must replay tombstones. No secret/OTP/raw payment card data in logs. No AI PII or write tools; DPA and consent before enable.

**Release gate:** document score >=95/100, all P0 closed with reviewed evidence, P1 blockers closed, explicit owner/engineering/QA approval, formal SQL/OpenAPI/RLS executable proof where needed. All actual runtime tests initially NOT RUN. No feature activation merely because its design is described. No score rounding or changing weights to achieve threshold.

# 9. Katalog lengkap 89 halaman / kelompok layar

Field: u=UUID, s=text, i=integer, m=IDR, q=decimal string, t=timestamp, d=date, b=boolean, o=object, oa=object array, ua=UUID array, sa=string array; ?=optional. Rute UI adalah rute browser, API relatif /api/v1. Label tombol lama dipertahankan atau dibatasi oleh aturan revisi (misalnya ambil tugas kurir menjadi assigned only); tombol yang belum berizin/fitur belum aktif disembunyikan/disabled. Matriks aksi CSV memetakan setiap operasi. Semua aksi mutasi tunduk state, scope, field, approval dan idempotency global.


## AUTH — Modul


### AUTH-01 — Login

**Rute:** `/login` · **Aktor awal:** Publik (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Email, sandi; Aksi: Masuk; lupa sandi.

**Spesifikasi v2 / validasi / state:** Publik; owner dan PA wajib MFA TOTP, faktor pemulihan sekali pakai disimpan hash. Login email+password, challenge factor_id+code 6 digit, generic error. 5 gagal/15 menit per akun + IP, backoff; jangan ungkap akun. Akses tenant baru setelah AAL2 bagi owner/PA.

**API tindakan:**
- `POST /auth/login email:s,password:s`
- `POST /auth/mfa/challenge factor_id:u`
- `POST /auth/mfa/verify challenge_id:u,code:s`
- `POST /auth/recovery recovery_code:s`
- `POST /auth/reset-request email:s`

**Data:** profiles,session_registry,mfa_recovery_codes.

**T-AUTH-01 — acceptance:** Owner password benar tanpa MFA tetap 403 MFA_REQUIRED; kode dipakai ulang gagal; 6 percobaan kena 429.

**NEG-AUTH-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-02 — Registrasi

**Rute:** `/register` · **Aktor awal:** Publik (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, email, sandi, persetujuan; Aksi: Daftar; kirim ulang verifikasi.

**Spesifikasi v2 / validasi / state:** Nama 1–120, email valid, password 12–128, consent_version wajib cocok versi aktif; undangan opsional. Registrasi dan resend berespons generik; verified identity dapat bootstrap atau accept invite. Simpan consent per versi, waktu server dan purpose.

**API tindakan:**
- `POST /auth/register name:s,email:s,password:s,consent_version:s,invite_token:s?`
- `POST /auth/resend email:s`
- `POST /invitations/accept token:s`

**Data:** profiles,policy_consents,invitations.

**T-AUTH-02 — acceptance:** Email telah ada mendapat pesan sama; consent versi lama 422; undangan lain tidak mengubah role.

**NEG-AUTH-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-03 — Reset sandi

**Rute:** `/reset` · **Aktor awal:** Publik (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Email; token; sandi baru; Aksi: Kirim tautan; simpan.

**Spesifikasi v2 / validasi / state:** Reset link HTTPS origin allowlist, token hash single-use TTL 30 menit; password baru min 12, revoke seluruh sesi aplikasi setelah berhasil. Recovery MFA tidak meniadakan autentikasi identitas; jika faktor hilang, recovery code atau proses support terverifikasi terpisah.

**API tindakan:**
- `POST /auth/reset-request email:s`
- `POST /auth/reset-confirm token:s,password:s`
- `POST /auth/mfa/recover recovery_code:s`

**Data:** session_registry,mfa_recovery_codes.

**T-AUTH-03 — acceptance:** Replay token gagal; redirect arbitrary diabaikan; sesi lama tidak bisa mengakses action.

**NEG-AUTH-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-04 — Onboarding bisnis

**Rute:** `/onboarding` · **Aktor awal:** Owner (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama bisnis, zona waktu, outlet awal, alamat; Aksi: Buat bisnis.

**Spesifikasi v2 / validasi / state:** Aktor verified tanpa membership boleh bootstrap sekali per client request; business name, timezone IANA, outlet code/name/address. Atomic create tenant+membership OWNER+outlet+default COA+policy; rollback semua jika gagal. AAL2 sebelum operasi owner.

**API tindakan:**
- `POST /businesses client_id:u,name:s,timezone:s,outlet_code:s,outlet_name:s,address:s`

**Data:** businesses,business_members,outlets,roles,member_roles,accounts,command_keys.

**T-AUTH-04 — acceptance:** Retry client_id sama satu tenant; gagal seed tidak meninggalkan orphan; tidak menerima user_id/role dari klien.

**NEG-AUTH-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-05 — Pilih bisnis/outlet

**Rute:** `/switch` · **Aktor awal:** Anggota (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Bisnis, outlet; Aksi: Pilih; kembali.

**Spesifikasi v2 / validasi / state:** Pilih dari scopes aktif; tenant/outlet context bukan izin. Jika draft belum sinkron, tawarkan simpan lokal scoped atau hapus; jangan kirim ke tenant baru. Reset cache, realtime subscription, export URLs, query, role projection saat switch.

**API tindakan:**
- `GET /me/scopes`
- `POST /me/context business_id:u,outlet_id:u?`

**Data:** business_members,member_outlets,sync_devices.

**T-AUTH-05 — acceptance:** Switch A ke B: tidak terlihat daftar/draft A, akses kembali A butuh scope aktif.

**NEG-AUTH-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-06 — Anggota & peran

**Rute:** `/settings/access` · **Aktor awal:** Owner (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Email, role, outlet, izin; Aksi: Undang; ubah; cabut; kirim ulang.

**Spesifikasi v2 / validasi / state:** Undang email role_id+outlet_ids, TTL 24 jam, token hash, pending/revoked/accepted/expired. Resend rotasi token. Accept cocok email verified; grant hanya izin subset yang dapat didelegasi. Lock business row dan owner membership set untuk ubah/cabut, minimal satu owner aktif.

**API tindakan:**
- `GET /members`
- `POST /invitations email:s,role_id:u,outlet_ids:ua`
- `POST /invitations/{id}/resend version:i`
- `POST /invitations/{id}/revoke version:i`
- `POST /invitations/accept token:s`
- `PATCH /members/{id} version:i,role_id:u,outlet_ids:ua`
- `POST /members/{id}/revoke version:i,reason:s`

**Data:** invitations,business_members,member_roles,member_outlets.

**T-AUTH-06 — acceptance:** Dua owner revoke paralel: satu ditolak LAST_OWNER; invite revoked tidak bisa accept; role escalation ditolak.

**NEG-AUTH-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### AUTH-07 — Profil & sesi

**Rute:** `/profile` · **Aktor awal:** Anggota (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, telepon, sandi; Aksi: Simpan; keluar; cabut sesi.

**Spesifikasi v2 / validasi / state:** Profil global milik user, tidak mengubah jabatan tenant. List sesi masked device/IP/last_seen; revoke one/all server, signout bersihkan local. Perubahan password/MFA require reauth. Setiap request cek registry sesi dan membership terbaru.

**API tindakan:**
- `GET /me`
- `PATCH /me version:i,name:s,phone:s?`
- `GET /me/sessions`
- `POST /me/sessions/{id}/revoke reason:s`
- `POST /auth/logout`
- `POST /auth/change-password current_password:s,new_password:s`

**Data:** profiles,session_registry.

**T-AUTH-07 — acceptance:** JWT sebelum revoke tidak diterima; user A tidak melihat sesi B.

**NEG-AUTH-07:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-AUTH-07:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## SET — Modul


### SET-01 — Profil bisnis

**Rute:** `/settings/business` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, logo, alamat, zona waktu, mata uang; Aksi: Simpan; unggah logo.

**Spesifikasi v2 / validasi / state:** IDR immutable; timezone versioned efektif ke depan, snapshot business_date/timezone pada event. Logo PNG/JPEG ≤5 MB scan; upload staged lalu attach. Nama dan alamat boleh berubah tanpa mutasi histori nota.

**API tindakan:**
- `GET /business`
- `PATCH /business version:i,name:s,address:s,timezone:s,effective_at:t,logo_file_id:u?`
- `POST /files/upload-intents filename:s,mime:s,size:i`

**Data:** businesses,business_setting_versions,files.

**T-SET-01 — acceptance:** Perubahan Asia/Jakarta→Asia/Makassar tidak mengubah business_date transaksi lama.

**NEG-SET-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-02 — Outlet & workshop

**Rute:** `/settings/outlets` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kode, nama, jenis, alamat, jam, workshop default; Aksi: Tambah; edit; nonaktifkan.

**Spesifikasi v2 / validasi / state:** Kode 1–20 unik, tipe OUTLET/WORKSHOP, jam per weekday+exception calendar. Workshop default harus tipe WORKSHOP aktif same tenant, tidak punya chain; closure DRAINING→CLOSED hanya tanpa package/shift/order aktif atau migrasi approved.

**API tindakan:**
- `GET /outlets`
- `POST /outlets code:s,name:s,type:s,address:s,workshop_id:u?`
- `PATCH /outlets/{id} version:i,name:s,address:s,workshop_id:u?`
- `PUT /outlets/{id}/calendar version:i,calendar:o`
- `POST /outlets/{id}/close version:i,reason:s`

**Data:** outlets,outlet_calendars,outlet_calendar_exceptions.

**T-SET-02 — acceptance:** Tutup outlet dengan order aktif 409; workshop lintas tenant 404; hari libur dipakai SLA.

**NEG-SET-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-03 — Kategori & layanan

**Rute:** `/settings/services` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, kategori, satuan, durasi, minimum, tahap; Aksi: Tambah; edit; arsip.

**Spesifikasi v2 / validasi / state:** Kategori CRUD terpisah; layanan unit KG/PCS/PAIR, min_qty positif, durasi menit>0, stage template version immutable. Stage DAG sederhana berurutan; QC dan PACK wajib untuk laundry fisik. Arsip tidak mengubah order lama.

**API tindakan:**
- `GET /service-categories`
- `POST /service-categories name:s`
- `PATCH /service-categories/{id} version:i,name:s,active:b`
- `GET /services`
- `POST /services category_id:u,name:s,unit:s,duration_min:i,min_qty:q,stages:oa`
- `PATCH /services/{id} version:i,name:s,active:b`
- `POST /services/{id}/stage-versions stages:oa,effective_at:t`

**Data:** service_categories,services,service_stage_versions,service_stages.

**T-SET-03 — acceptance:** Order lama tetap stage version awal setelah layanan diedit; stage duplikat ditolak.

**NEG-SET-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-04 — Tarif outlet

**Rute:** `/settings/prices` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Layanan, outlet, harga, mulai berlaku, pembulatan berat; Aksi: Tambah versi; impor; ekspor.

**Spesifikasi v2 / validasi / state:** Tarif interval [from,to), tanpa overlap per service/scope. Outlet override prioritas, fallback tarif business; bila kosong 422 PRICE_UNAVAILABLE. Amount IDR ≥0, step>0 atau null; PCS/PAIR integer. Ekspor via job; impor preview dan commit semua atau rollback.

**API tindakan:**
- `GET /prices`
- `POST /prices service_id:u,outlet_id:u?,amount:m,effective_from:t,effective_to:t?,rounding_step:q?`
- `POST /imports type:s,file_id:u`
- `POST /exports type:s,filters:o`

**Data:** service_prices,imports,exports.

**T-SET-04 — acceptance:** Dua tarif overlap paralel: satu 409; tanggal tepat batas memilih versi baru; quote expired harus dihitung ulang.

**NEG-SET-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-05 — Parfum & rak

**Rute:** `/settings/resources` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama parfum; kode rak, kapasitas, outlet; Aksi: Tambah; edit; nonaktifkan.

**Spesifikasi v2 / validasi / state:** Parfum name unik per tenant, rak code per outlet, kapasitas jumlah paket (integer>0). Occupancy dari package aktif; lock rak ketika pindah/packing. Arsip rak hanya kosong; parfum historis snapshot.

**API tindakan:**
- `GET /perfumes`
- `POST /perfumes name:s`
- `PATCH /perfumes/{id} version:i,name:s,active:b`
- `GET /racks`
- `POST /racks outlet_id:u,code:s,capacity:i`
- `PATCH /racks/{id} version:i,capacity:i,active:b`

**Data:** perfumes,racks,packages.

**T-SET-05 — acceptance:** Dua paket untuk satu slot: hanya satu berhasil, kapasitas tidak negatif.

**NEG-SET-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-06 — Aturan transaksi & nota

**Rute:** `/settings/orders` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Prefix, izin piutang, diskon batas, pajak, template nota; Aksi: Simpan; pratinjau; tes cetak.

**Spesifikasi v2 / validasi / state:** Versioned setting: prefix [A-Z0-9]{1,10}, unique receipt counter outlet/day; discount_limit_bp default 0 kasir; allow_credit false; max_credit_limit=0; tax_bp=0 sampai approval legal; template escaped allowlist; receipt preview no mutation.

**API tindakan:**
- `GET /settings/orders`
- `PATCH /settings/orders version:i,prefix:s,discount_limit_bp:i,allow_credit:b,credit_limit:m,tax_bp:i,template:s,effective_at:t`
- `POST /settings/orders/preview template:s`

**Data:** business_setting_versions,order_counters.

**T-SET-06 — acceptance:** Diskon 100% hanya owner approval, total 0 bukan cash; prefix tidak collision karena outlet code tetap.

**NEG-SET-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SET-07 — Metode pembayaran

**Rute:** `/settings/payments` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, jenis, akun buku besar, status; Aksi: Tambah; ubah; nonaktifkan.

**Spesifikasi v2 / validasi / state:** COA seed P0; CASH→cash drawer, BANK→bank, QRIS/EDC→provider clearing, DEPOSIT→wallet liability internal; mapping immutable effective version. Deactivate only future, pending tetap diselesaikan. Cash must bind active shift.

**API tindakan:**
- `GET /payment-methods`
- `POST /payment-methods name:s,type:s,account_id:u`
- `PATCH /payment-methods/{id} version:i,name:s,active:b`
- `POST /payment-methods/{id}/mapping account_id:u,effective_at:t`

**Data:** payment_methods,payment_method_versions,accounts.

**T-SET-07 — acceptance:** CASH menunjuk REVENUE ditolak; payment lama tetap akun snapshot.

**NEG-SET-07:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SET-07:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## DASH — Modul


### DASH-01 — Dashboard owner

**Rute:** `/dashboard` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tanggal, outlet, pembanding; Aksi: Filter; lihat detail; ekspor.

**Spesifikasi v2 / validasi / state:** Filter date local [from,to), outlet authorized. Bookings vs revenue vs receipts distinct; metric contract bab FIN. Drilldown memakai filter dan policy yang sama; export permission terpisah.

**API tindakan:**
- `GET /reports/dashboard`
- `GET /reports/sales`
- `POST /exports type:s,filters:o`

**Data:** orders,journal_entries,journal_lines,payments,exports.

**T-DASH-01 — acceptance:** Order Desember, pembayaran Januari masuk receipts Januari tanpa mengubah omzet Desember.

**NEG-DASH-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### DASH-02 — Dashboard kasir

**Rute:** `/cashier` · **Aktor awal:** K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Outlet, shift, pencarian nota; Aksi: Transaksi baru; buka shift; cari nota.

**Spesifikasi v2 / validasi / state:** Ringkasan per active shift/laci sendiri; owner/supervisor izin lihat shift lain. Tanpa shift CTA buka shift; non-cash boleh hanya online. Route baru dan search tunduk permission.

**API tindakan:**
- `GET /cashier/summary`
- `POST /cash-sessions outlet_id:u,drawer_code:s,opening:m,source_account_id:u`
- `GET /orders`

**Data:** cash_sessions,cash_movements,orders.

**T-DASH-02 — acceptance:** Kasir tanpa shift tidak bisa menerima tunai; shift orang lain tidak muncul.

**NEG-DASH-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### DASH-03 — Dashboard produksi

**Rute:** `/production` · **Aktor awal:** P/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Outlet/workshop, tahap, tenggat; Aksi: Filter; mulai; selesaikan.

**Spesifikasi v2 / validasi / state:** Filter workshop assigned; tampil order ref, task, priority/due, tanpa nomor pelanggan/harga. Start/complete delegasi PROD-02, state controls.

**API tindakan:**
- `GET /production/tasks`
- `POST /tasks/{id}/start version:i`
- `POST /tasks/{id}/complete version:i,notes:s?,measured_qty:q?`

**Data:** production_tasks,production_logs,packages.

**T-DASH-03 — acceptance:** Operator workshop A2 boleh task kiriman A1, tidak bisa membaca pembayaran A1.

**NEG-DASH-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### DASH-04 — Dashboard kurir

**Rute:** `/courier` · **Aktor awal:** D (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tanggal, status tugas; Aksi: Ambil tugas; lihat rute.

**Spesifikasi v2 / validasi / state:** P4: kurir hanya assigned; tidak self-claim MVP, tombol buka tugas/rute, lokasi hanya assignment aktif. Supervisor melakukan assign.

**API tindakan:**
- `GET /deliveries`
- `GET /deliveries/{id}`

**Data:** deliveries,delivery_legs.

**T-DASH-04 — acceptance:** Kurir D1 tidak dapat membuka tugas D2 dengan ID; tugas unassigned tidak muncul.

**NEG-DASH-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### DASH-05 — Notifikasi internal

**Rute:** `/notifications` · **Aktor awal:** A (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Status dibaca, jenis; Aksi: Baca; tandai semua; buka sumber.

**Spesifikasi v2 / validasi / state:** List user+tenant, read one/read-all scope; link internal route allowlist dan izin dicek ulang saat buka; redaksi PII pada pesan.

**API tindakan:**
- `GET /notifications`
- `POST /notifications/{id}/read`
- `POST /notifications/read-all`

**Data:** notifications.

**T-DASH-05 — acceptance:** Read-all A tidak mengubah B; revoked permission menyebabkan sumber 404.

**NEG-DASH-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### DASH-06 — Laporan penjualan

**Rute:** `/reports/sales` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, outlet, layanan, kasir; Aksi: Filter; detail; CSV.

**Spesifikasi v2 / validasi / state:** Net bookings = valid invoices less dated credits; revenue diakui service completion; retur report terpisah dan tidak restate period closed. Filter kasir/outlet/service; export async signed.

**API tindakan:**
- `GET /reports/sales`
- `POST /exports type:s,filters:o`

**Data:** invoices,credit_notes,journal_lines,exports.

**T-DASH-06 — acceptance:** Kredit Januari untuk nota Desember muncul Januari; export outlet tak berizin 403.

**NEG-DASH-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-DASH-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## POS — Modul


### POS-01 — Daftar transaksi

**Rute:** `/orders` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Cari nota, nama, telepon; status; periode; Aksi: Baru; detail; ekspor.

**Spesifikasi v2 / validasi / state:** Cari nomor exact/prefix atau nama scoped, telepon exact normalized hanya izin customer.search; mask no tel untuk non-PII. Cursor (created_at,id) stable; export job explicit permission; tombol baru/detail route.

**API tindakan:**
- `GET /orders`
- `GET /orders/{id}`
- `POST /exports type:s,filters:o`

**Data:** orders,customers,exports.

**T-POS-01 — acceptance:** Tenant A/B nomor nota sama tidak leak; cursor pagination tanpa duplicate pada snapshot.

**NEG-POS-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-02 — Transaksi baru

**Rute:** `/orders/new` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Pelanggan, item layanan, qty, parfum, catatan, tenggat, diskon, pembayaran; Aksi: Tambah/hapus item; hitung; simpan; batal.

**Spesifikasi v2 / validasi / state:** Pilih pelanggan nullable guest, item >=1 maksimal 100, service/retail type, qty positive 3 decimal, notes≤1000, perfume optional, due_override only approval. Quote 5 menit, server snapshot pricing/calendar/promo, durable client_order_id, initial payment cash requires cash_session_id. Intake bag dibuat saat commit; tidak finalize offline.

**API tindakan:**
- `POST /orders/quote outlet_id:u,customer_id:u?,items:oa,voucher_code:s?,manual_discount:m?,delivery_fee:m?`
- `POST /orders client_order_id:u,quote_id:u,notes:s?,due_override:t?,approval_id:u?,initial_payment:o?`

**Data:** quotes,orders,order_items,packages,package_items,invoices,payments,cash_sessions,command_keys.

**T-POS-02 — acceptance:** Timeout sesudah commit retry lintas kasir same payload → satu nota, cash dan bag; quote expired 409 tanpa side effect.

**NEG-POS-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-03 — Detail nota

**Rute:** `/orders/:id` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nomor, item, riwayat, pembayaran, status; Aksi: Cetak; kirim; bayar; ajukan koreksi; batal.

**Spesifikasi v2 / validasi / state:** Detail immutable receipt revision, histori adjustment per line old/new, status dan balance. Tombol bayar/handover/correction route; cetak POST print jobs; kirim COM feature gate; cancel via approval policy. Setelah production start koreksi qty/price require approval; tidak edit snapshot original.

**API tindakan:**
- `GET /orders/{id}`
- `POST /orders/{id}/adjustments version:i,lines:oa,reason:s,approval_id:u?`
- `POST /orders/{id}/cancel version:i,reason:s,approval_id:u?`
- `POST /print-jobs order_id:u,revision:i,format:s`
- `POST /notifications/send order_id:u,channel:s`

**Data:** orders,order_adjustments,adjustment_lines,receipt_revisions,print_jobs.

**T-POS-03 — acceptance:** Koreksi setelah wash mengubah invoice via delta, histori asli tetap; cetak tidak membuat pembayaran.

**NEG-POS-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-04 — Pembayaran & pelunasan

**Rute:** `/orders/:id/pay` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Metode, nominal diterima, referensi; Aksi: Bayar; buat QR; batalkan pending.

**Spesifikasi v2 / validasi / state:** Cash applied min(tendered,due), change nonnegative; split allocation explicit. QRIS intent pending tidak mengunci cash, late capture menjadi customer credit/refund obligation, bukan omzet. Batal intent minta provider cancel; verified late success tetap dicatat. Offline payment dilarang.

**API tindakan:**
- `POST /orders/{id}/payments client_payment_id:u,method_id:u,tendered:m,cash_session_id:u?,reference:s?,version:i`
- `POST /payment-intents order_id:u,amount:m,method_id:u,client_id:u`
- `POST /payment-intents/{id}/cancel version:i,reason:s`
- `POST /payment-intents/{id}/refresh`

**Data:** payments,payment_allocations,payment_intents,webhook_events,refund_obligations.

**T-POS-04 — acceptance:** Cash lunas lalu QRIS captured → balance 0, kelebihan ke liability, tidak revenue ganda.

**NEG-POS-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-05 — Pengambilan

**Rute:** `/orders/:id/handover` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kode nota, nama penerima, bukti, izin piutang; Aksi: Serahkan; minta persetujuan.

**Spesifikasi v2 / validasi / state:** Scan package codes, recipient name, optional proof_file, approval piutang bound to total/order version. Full handover MVP; partial disallow sampai entitlement partial. Validate all packages AT_RELEASE_OUTLET, QC passed, no incident hold, invoice due=0 atau approval. Atomic custody, handover receipt, rack release.

**API tindakan:**
- `POST /orders/{id}/handover version:i,package_ids:ua,recipient_name:s,proof_file_id:u?,approval_id:u?`

**Data:** packages,package_items,handovers,handover_items,approval_requests,orders.

**T-POS-05 — acceptance:** Paket masih transit → 422 NOT_AT_RELEASE_OUTLET; replay tidak membuat serah ganda.

**NEG-POS-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-06 — Koreksi/batal/refund

**Rute:** `/orders/:id/correction` · **Aktor awal:** O/S/K* (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Alasan, item, nominal, bukti; Aksi: Ajukan; setujui; tolak; refund.

**Spesifikasi v2 / validasi / state:** Koreksi harga via credit/debit note terpisah dari refund. Cancel unstarted and unpaid allowed permission; otherwise approval + credit + disposition package + refund obligation. Refund reserve sum reserved/processing/unknown/confirmed <= captured; failed release only verified final; refund no-credit reopens balance explicitly.

**API tindakan:**
- `POST /approvals action:s,entity_type:s,entity_id:u,entity_version:i,payload:o,reason:s`
- `POST /orders/{id}/credit-notes version:i,amount:m,reason:s,approval_id:u?`
- `POST /orders/{id}/cancel version:i,reason:s,approval_id:u?`
- `POST /refunds client_id:u,payment_id:u,amount:m,kind:s,credit_note_id:u?,approval_id:u,reason:s`
- `POST /refunds/{id}/refresh`

**Data:** credit_notes,refund_obligations,refunds,approval_requests,payments.

**T-POS-06 — acceptance:** Dua refund Rp70k terhadap Rp100k hanya satu diterima; credit 30k + refund 30k dari lunas 100k → due 0.

**NEG-POS-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### POS-07 — Nota & cetak

**Rute:** `/orders/:id/receipt` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Format 58/80 mm, tujuan WhatsApp; Aksi: Pratinjau; cetak ulang; bagikan.

**Spesifikasi v2 / validasi / state:** Receipt revision number per order, HTML browser printing P1; thermal/WA P4. Tracking link random TTL; customer full receipt via OTP. Print job status QUEUED/PRINTED/FAILED/UNKNOWN, reprint distinct id and audit, no order mutation.

**API tindakan:**
- `GET /orders/{id}/receipt`
- `POST /print-jobs order_id:u,revision:i,format:s`
- `POST /orders/{id}/tracking-token expires_at:t`
- `POST /notifications/send order_id:u,channel:s`

**Data:** receipt_revisions,print_jobs,tracking_tokens,notification_logs.

**T-POS-07 — acceptance:** Printer paper jam, retry creates print attempt only; old revision still retrievable authorized.

**NEG-POS-07:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-POS-07:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## PROD — Modul


### PROD-01 — Antrean produksi

**Rute:** `/production/queue` · **Aktor awal:** P/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tahap, tenggat, jenis, pencarian QR; Aksi: Scan; ambil tugas; prioritas.

**Spesifikasi v2 / validasi / state:** Queue authorized physical workshop, ordered priority,due,id. Atomic claim READY task; unclaim before start, reassign supervisor reason; priority override audit. Intake bag exists before dispatch; assigned staff active.

**API tindakan:**
- `GET /production/tasks`
- `POST /tasks/{id}/claim version:i`
- `POST /tasks/{id}/unclaim version:i`
- `POST /tasks/{id}/assign version:i,employee_id:u,reason:s`
- `POST /tasks/{id}/priority version:i,priority:i,reason:s`

**Data:** production_tasks,production_logs,employee_assignments.

**T-PROD-01 — acceptance:** Two claims same version one wins; reassign to inactive employee denied.

**NEG-PROD-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### PROD-02 — Pengerjaan

**Rute:** `/production/tasks/:id` · **Aktor awal:** P/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Petugas, waktu, berat aktual, catatan; Aksi: Mulai; jeda; lanjut; selesai.

**Spesifikasi v2 / validasi / state:** Task PENDING→CLAIMED→RUNNING→PAUSED→RUNNING→DONE; previous stages and physical package location verified. Task attempt log start/end intervals, measured_qty nonbillable, never edits price. Complete schedules next idempotently, never sets order READY directly.

**API tindakan:**
- `POST /tasks/{id}/start version:i`
- `POST /tasks/{id}/pause version:i,reason:s`
- `POST /tasks/{id}/resume version:i`
- `POST /tasks/{id}/complete version:i,notes:s?,measured_qty:q?`

**Data:** production_tasks,production_logs,task_intervals,production_measurements.

**T-PROD-02 — acceptance:** Pause 10 min not counted work; duplicate complete one next-stage event; price unchanged.

**NEG-PROD-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### PROD-03 — QC & rework

**Rute:** `/production/qc` · **Aktor awal:** P/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Checklist, hasil, alasan, foto; Aksi: Lulus; gagal; rework.

**Spesifikasi v2 / validasi / state:** QC checklist snapshot expected item count, stain/damage, odor, dryness per template. PASS all mandatory checks; FAIL requires reason and optional evidence. Rework creates new attempt only affected stages, invalidates downstream QC/pack eligibility, cannot rework handed package except incident.

**API tindakan:**
- `POST /tasks/{id}/qc version:i,checks:oa,result:s,reason:s?,file_ids:ua?`
- `POST /tasks/{id}/rework version:i,stage:s,reason:s`

**Data:** qc_results,qc_check_results,production_tasks,incidents.

**T-PROD-03 — acceptance:** QC fails item A while item B pass: A reset, B intact, order not release-ready.

**NEG-PROD-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### PROD-04 — Packing & rak

**Rute:** `/production/packing` · **Aktor awal:** P/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Jumlah paket, rak, label; Aksi: Simpan; pindah rak; cetak label.

**Spesifikasi v2 / validasi / state:** Pack all eligible item quantities, package lineage intake bag→final package, total allocation exactly item qty. Physical current outlet required. Lock rack and package occupancy; label job no transaction. Ready reducer only after all final packages at designated release outlet with QC and rack/custody valid.

**API tindakan:**
- `POST /orders/{id}/pack version:i,packages:oa`
- `POST /packages/{id}/rack version:i,rack_id:u`
- `POST /print-jobs package_id:u,format:s`

**Data:** packages,package_items,package_lineage,racks,qc_results.

**T-PROD-04 — acceptance:** Order at central workshop packed but not returned remains WAIT_RETURN; two concurrent rack writes cap enforced.

**NEG-PROD-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### PROD-05 — Monitoring SLA

**Rute:** `/production/monitor` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, outlet, tahap, petugas; Aksi: Filter; detail; ekspor.

**Spesifikasi v2 / validasi / state:** SLA due snapshot calendar service duration; metric ready_on_time / ready events in cohort, backlog overdue separately, denominator 0→null. Due override audited, original due retained. Closed hours excluded when service calendar configured.

**API tindakan:**
- `GET /reports/production`
- `POST /exports type:s,filters:o`
- `POST /orders/{id}/due-override due_at:t,reason:s,approval_id:u,version:i`

**Data:** orders,outlet_calendars,order_adjustments.

**T-PROD-05 — acceptance:** Express crossing closed hours uses original calendar, manual override not retroactively changes original SLA.

**NEG-PROD-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### PROD-06 — Insiden cucian

**Rute:** `/production/incidents` · **Aktor awal:** S/P (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Order, tipe rusak/hilang, bukti, penyelesaian; Aksi: Catat; ajukan kompensasi; tutup.

**Spesifikasi v2 / validasi / state:** Incident OPEN→INVESTIGATING→RESOLUTION_PENDING→RESOLVED/CLOSED. Evidence, impacted package, type LOSS/DAMAGE, claim amount. Compensation linked credit/refund or expense ledger; closure only obligations terminal and disposition recorded.

**API tindakan:**
- `GET /incidents`
- `POST /incidents order_id:u,package_id:u?,type:s,description:s,file_ids:ua?`
- `POST /incidents/{id}/compensate amount:m,approval_id:u,reason:s,version:i`
- `POST /incidents/{id}/close version:i,reason:s`

**Data:** incidents,incident_resolutions,refund_obligations,credit_notes.

**T-PROD-06 — acceptance:** Close while compensation pending denied; missing package blocks handover.

**NEG-PROD-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-PROD-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## CUS — Modul


### CUS-01 — Daftar pelanggan

**Rute:** `/customers` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, telepon, tag, status; Aksi: Tambah; cari; ekspor.

**Spesifikasi v2 / validasi / state:** Name required, phone nullable E.164, guest no row optional. Shared number allowed only explicit duplicate warning with override and reason; use indexed lookup not unique phone hard constraint. Tag IDs and status ACTIVE/ARCHIVED. Export consent/minimization role.

**API tindakan:**
- `GET /customers`
- `POST /customers name:s,phone:s?,address:s?,tag_ids:ua?,duplicate_reason:s?`
- `POST /exports type:s,filters:o`

**Data:** customers,customer_tags,customer_tag_links.

**T-CUS-01 — acceptance:** Two family customers same phone allowed explicit reason; blank phone valid; cross tenant search denied.

**NEG-CUS-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### CUS-02 — Profil pelanggan

**Rute:** `/customers/:id` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, telepon, alamat, preferensi, consent; Aksi: Edit; riwayat; arsip; cabut consent.

**Spesifikasi v2 / validasi / state:** Edit name/address/preference; separate consent events channel/purpose/status/version/evidence timestamp. Archive blocks new orders only; consent revoke immediately cancels queued marketing recipients; operational messages based policy.

**API tindakan:**
- `GET /customers/{id}`
- `PATCH /customers/{id} version:i,name:s,phone:s?,address:s?,preferences:o?`
- `POST /customers/{id}/consents channel:s,purpose:s,granted:b,policy_version:s`
- `POST /customers/{id}/archive version:i,reason:s`

**Data:** customers,consent_events,customer_preferences,campaign_recipients.

**T-CUS-02 — acceptance:** Opt-out after schedule before send → skipped; past receipts intact.

**NEG-CUS-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### CUS-03 — Membership

**Rute:** `/customers/memberships` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama paket, harga, diskon, masa aktif; Aksi: Tambah; edit; nonaktifkan; daftar anggota.

**Spesifikasi v2 / validasi / state:** Membership package immutable version duration, benefit rule, price; customer entitlement effective non-overlap, renewal starts end of current term; cancel prospective, unused refund by approved policy. Revenue deferred and recognized daily over term proposed, accountant gate.

**API tindakan:**
- `GET /memberships`
- `POST /memberships name:s,price:m,duration_days:i,discount_bp:i`
- `POST /memberships/{id}/versions price:m,duration_days:i,discount_bp:i`
- `POST /customer-memberships customer_id:u,membership_id:u,payment_id:u`
- `POST /customer-memberships/{id}/renew payment_id:u`
- `POST /customer-memberships/{id}/cancel version:i,reason:s`

**Data:** memberships,membership_versions,customer_memberships.

**T-CUS-03 — acceptance:** Renew before expiry extends term, no overlap; no double benefit on same order.

**NEG-CUS-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### CUS-04 — Saldo deposit

**Rute:** `/customers/:id/wallet` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Top-up, metode, nominal, referensi; Aksi: Top-up; riwayat; refund melalui approval.

**Spesifikasi v2 / validasi / state:** Wallet identified by customer route and internal wallet_id; lot-based paid/bonus balances, bonus nonwithdrawable; topup only verified cash/provider. Wallet withdrawal approval+reserve; pay order atomically consumes oldest eligible lots with balance lock. No cross-tenant transfer/cashback cash.

**API tindakan:**
- `GET /customers/{id}/wallet`
- `POST /wallets/{id}/topups client_id:u,amount:m,method_id:u,cash_session_id:u?,package_id:u?`
- `POST /wallets/{id}/payments order_id:u,amount:m,client_id:u`
- `POST /wallets/{id}/refunds amount:m,approval_id:u,reason:s,client_id:u`

**Data:** wallets,wallet_lots,wallet_transactions,wallet_allocations,wallet_reservations,deposit_packages.

**T-CUS-04 — acceptance:** Withdrawal and pay simultaneous cannot overdraw; bonus not withdrawable.

**NEG-CUS-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### CUS-05 — Gabung duplikat

**Rute:** `/customers/merge` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Pelanggan sumber, tujuan, alasan; Aksi: Preview; gabung.

**Spesifikasi v2 / validasi / state:** Preview source/target same tenant, lock ordered IDs; MVP reject merge if either has active wallet/points/open invoices/membership; aliases retain old order IDs and PII retention; merge tag/contact by explicit selected canonical fields, audit consent most restrictive.

**API tindakan:**
- `POST /customers/merge-preview source_id:u,target_id:u`
- `POST /customers/merge source_id:u,target_id:u,source_version:i,target_version:i,reason:s,approval_id:u`

**Data:** customers,customer_aliases,consent_events.

**T-CUS-05 — acceptance:** Both have active deposit → MERGE_BLOCKED no changes; source alias lookup resolves target authorized.

**NEG-CUS-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### CUS-06 — Portal pelanggan

**Rute:** `/track/:token` · **Aktor awal:** C (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Token tracking; verifikasi tambahan bila perlu; Aksi: Lihat status; unduh nota; hubungi outlet.

**Spesifikasi v2 / validasi / state:** Public tracking token entropy ≥128 bits stored hash, expires 30 days after handover or revoke. Exchange token once for scoped short session, URL scrub, no-store/no-referrer/log redaction; minimal status & outlet contact, full receipt OTP verified customer channel; rate limit.

**API tindakan:**
- `POST /public/tracking/exchange token:s`
- `GET /public/tracking/status`
- `POST /public/tracking/otp`
- `POST /public/tracking/receipt otp:s`
- `POST /orders/{id}/tracking-token/revoke`

**Data:** tracking_tokens,tracking_sessions,receipt_revisions.

**T-CUS-06 — acceptance:** Leaked expired/revoked token denied; tracking response no phone/address/payment detail.

**NEG-CUS-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-CUS-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## FIN — Modul


### FIN-01 — Buka/tutup shift

**Rute:** `/finance/shifts` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kas awal, kas fisik, catatan selisih; Aksi: Buka; hitung; tutup; ajukan selisih.

**Spesifikasi v2 / validasi / state:** P0 foundational shift: open from cash safe/bank opening source; one active per drawer, cashier assigned. All cash posting locks session; close freeze expected, counted, variance; variance requires approval; close posts transfer to safe and variance. Closed never modified.

**API tindakan:**
- `GET /cash-sessions`
- `POST /cash-sessions outlet_id:u,drawer_code:s,opening:m,source_account_id:u`
- `POST /cash-sessions/{id}/count version:i,counted:m`
- `POST /cash-sessions/{id}/close version:i,counted:m,reason:s?,approval_id:u?`

**Data:** cash_sessions,cash_movements,shift_closures,journal_entries.

**T-FIN-01 — acceptance:** Concurrent pay/close: either payment included before close or rejected, no lost cash.

**NEG-FIN-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-02 — Kas & bank

**Rute:** `/finance/accounts` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, tipe akun, saldo awal; transfer; Aksi: Tambah akun; transfer; detail.

**Spesifikasi v2 / validasi / state:** COA immutable type/code after use. Opening balances balanced against opening equity, only initial setup approval. Cash transfer REQUESTED→DISPATCHED→RECEIVED; cash-in-transit clearing, dual control if cross outlet. Capital/prive separate equity event.

**API tindakan:**
- `GET /accounts`
- `POST /accounts code:s,name:s,type:s,outlet_id:u?`
- `POST /cash-transfers from_account_id:u,to_account_id:u,amount:m,reason:s`
- `POST /cash-transfers/{id}/dispatch version:i,approval_id:u`
- `POST /cash-transfers/{id}/receive version:i`
- `POST /equity-events type:s,account_id:u,amount:m,reason:s,approval_id:u`

**Data:** accounts,cash_transfers,equity_events,journal_entries.

**T-FIN-02 — acceptance:** Sent 100k not received → transit 100k, destination not increased; no transfer across tenant.

**NEG-FIN-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-03 — Pengeluaran

**Rute:** `/finance/expenses` · **Aktor awal:** O/S/K* (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kategori, nominal, akun, bukti, tanggal; Aksi: Ajukan; setujui; bayar; tolak.

**Spesifikasi v2 / validasi / state:** Expense REQUESTED→APPROVED/REJECTED→POSTED→PAID; category maps expense account, payee, invoice/service date, proof, outlet. Approval payload bound; accrual liability or immediate cash, no double pay, period closed next open adjustment.

**API tindakan:**
- `GET /expenses`
- `POST /expenses outlet_id:u,account_id:u,amount:m,payee:s,expense_date:d,description:s,file_id:u?`
- `POST /expenses/{id}/approve approval_id:u,version:i`
- `POST /expenses/{id}/reject version:i,reason:s`
- `POST /expenses/{id}/pay client_id:u,version:i,method_id:u,cash_session_id:u?`

**Data:** expenses,expense_payments,journal_entries.

**T-FIN-03 — acceptance:** Retry expense payout same id one movement; closed date original preserved with posting date next open.

**NEG-FIN-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-04 — Piutang & tagihan

**Rute:** `/finance/receivables` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Pelanggan, umur piutang, periode; Aksi: Tagih; bayar; ekspor; hapus buku (O).

**Spesifikasi v2 / validasi / state:** Individual invoice due dates default READY+7d only approved credit, statement per customer. Batch bill is presentation wrapper, not second receivable; allocate one payment oldest due default or explicit allocation; writeoff approved separate journal not refund. Partial allocation and credit note supported.

**API tindakan:**
- `GET /receivables`
- `POST /billing-batches customer_id:u,invoice_ids:ua,due_date:d`
- `POST /invoice-payments client_id:u,allocations:oa,method_id:u,tendered:m,cash_session_id:u?`
- `POST /receivables/write-off invoice_id:u,amount:m,reason:s,approval_id:u`
- `POST /exports type:s,filters:o`

**Data:** invoices,billing_batches,billing_batch_items,payment_allocations,write_offs.

**T-FIN-04 — acceptance:** Payment 60k split 40k/20k on two invoices exactly one cash event; writeoff does not alter payment cash.

**NEG-FIN-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-05 — Jurnal & buku besar

**Rute:** `/finance/journals` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tanggal, akun debit/kredit, nominal, memo; Aksi: Draft; posting; reversal.

**Spesifikasi v2 / validasi / state:** Draft journal lines >=2 one-side positive, account active, same tenant, date open; posting procedure locks period and validates sum D=C. Unique source_event_key; ledger immutable after posted; reversal new event once with reason+approval, no edit old.

**API tindakan:**
- `GET /journals`
- `POST /journals posting_date:d,lines:oa,memo:s`
- `POST /journals/{id}/post version:i,approval_id:u?`
- `POST /journals/{id}/reverse version:i,reason:s,approval_id:u`

**Data:** journal_entries,journal_lines,accounting_periods.

**T-FIN-05 — acceptance:** Unbalanced 100 vs 99 rejected; duplicate reversal denied; direct UPDATE posted denied.

**NEG-FIN-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-06 — Laporan keuangan

**Rute:** `/finance/reports` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, outlet, basis, jenis laporan; Aksi: Laba rugi; neraca; arus kas; ekspor.

**Spesifikasi v2 / validasi / state:** Accrual only baseline; cash flow separate operating/investing/financing classification by event; opening balance + cumulative posted ledger, outlet transfers eliminated consolidated, drilldown to source authorized.

**API tindakan:**
- `GET /reports/financials`
- `POST /exports type:s,filters:o`

**Data:** accounts,journal_entries,journal_lines.

**T-FIN-06 — acceptance:** Assets=liabilities+equity including opening; transfer does not create revenue.

**NEG-FIN-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### FIN-07 — Rekonsiliasi & periode

**Rute:** `/finance/reconcile` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Settlement, bank, selisih, periode; Aksi: Cocokkan; tutup periode; buka kembali.

**Spesifikasi v2 / validasi / state:** Close locks period, verify balanced journals, unresolved reconciliation list, owner approval snapshot hash. Late verified events preserve event_at but post next open date; suspense if unknown allocation; reopen dual approval only audited and regenerate revision, no edit posted.

**API tindakan:**
- `POST /reconciliations settlement_id:u,lines:oa`
- `POST /periods/{id}/close version:i,approval_id:u`
- `POST /periods/{id}/reopen version:i,reason:s,approval_id:u`

**Data:** accounting_periods,period_closures,reconciliations,settlement_items.

**T-FIN-07 — acceptance:** Verified callback after close posts next open, old hash unchanged; no open period queue exception, alert finance.

**NEG-FIN-07:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-FIN-07:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## INV — Modul


### INV-01 — Barang & supplier

**Rute:** `/inventory/master` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** SKU, nama, satuan, min stok, supplier; Aksi: Tambah; edit; arsip.

**Spesifikasi v2 / validasi / state:** SKU unique tenant; base unit and conversion rational numerator/denominator positive immutable version, supplier-product link SKU/cost. Master archive only no active orders/stock; retail product type RETAIL vs CONSUMABLE.

**API tindakan:**
- `GET /products`
- `POST /products sku:s,name:s,base_unit:s,type:s,min_qty:q`
- `PATCH /products/{id} version:i,name:s,active:b`
- `GET /suppliers`
- `POST /suppliers name:s,contact:s?`
- `PATCH /suppliers/{id} version:i,name:s,active:b`
- `POST /products/{id}/conversions unit:s,numerator:i,denominator:i`
- `POST /supplier-products supplier_id:u,product_id:u,supplier_sku:s`

**Data:** products,suppliers,uom_conversions,supplier_products.

**T-INV-01 — acceptance:** 1 L=1000 ml; zero denominator rejected; product used cannot change base unit.

**NEG-INV-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### INV-02 — Saldo & kartu stok

**Rute:** `/inventory/stock` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Outlet, SKU, periode; Aksi: Cari; detail; ekspor.

**Spesifikasi v2 / validasi / state:** On-hand qty decimal 3, value bigint IDR; weighted average derived exact ratio value/qty, issue rounded half-up, final depletion takes remaining value. Ledger sequence and as-of; cache rebuild/check. Negative qty prohibited.

**API tindakan:**
- `GET /stock`
- `GET /stock/movements`
- `POST /exports type:s,filters:o`

**Data:** stock_balances,stock_movements.

**T-INV-02 — acceptance:** 3 units value 100, three issues totals 100 and residual 0.

**NEG-INV-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### INV-03 — Pembelian & penerimaan

**Rute:** `/inventory/purchases` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Supplier, item, qty, harga, pajak, bukti; Aksi: Draft; pesan; terima; batal.

**Spesifikasi v2 / validasi / state:** DRAFT→ORDERED→PART_RECEIVED→RECEIVED/CANCELLED_REMAINDER; receipt per line qty≤remaining, conversion+cost/tax snapshot; payable and supplier invoice linked; return cap original receipt qty, reverse value policy.

**API tindakan:**
- `GET /purchases`
- `POST /purchases supplier_id:u,outlet_id:u,items:oa`
- `POST /purchases/{id}/order version:i`
- `POST /purchases/{id}/receive version:i,client_id:u,lines:oa,file_id:u?`
- `POST /purchases/{id}/cancel version:i,reason:s`
- `POST /purchases/{id}/supplier-invoice reference:s,amount:m,due_date:d`
- `POST /purchase-returns receipt_id:u,qty:q,reason:s,approval_id:u`

**Data:** purchase_orders,purchase_items,purchase_receipts,supplier_invoices,stock_movements.

**T-INV-03 — acceptance:** PO 10 receipt 6 then cancel remainder 4, stock 6; repeat receipt id no delta.

**NEG-INV-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### INV-04 — Pemakaian & retur

**Rute:** `/inventory/usage` · **Aktor awal:** O/S/P* (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** SKU, qty, order/tugas, alasan; Aksi: Catat; ajukan retur.

**Spesifikasi v2 / validasi / state:** Usage requires active location and task/order reference optional cost center; return allocation references original issue, aggregate return≤issue, original unit cost and final residual allocation. Approval for loss/negative adjustment; no stock below zero.

**API tindakan:**
- `POST /stock/usages client_id:u,product_id:u,outlet_id:u,qty:q,task_id:u?,reason:s`
- `POST /stock/returns client_id:u,movement_id:u,qty:q,reason:s,approval_id:u?`

**Data:** stock_movements,stock_return_allocations,stock_balances.

**T-INV-04 — acceptance:** Two return requests each 4 of original 5: second denied; value original restored.

**NEG-INV-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### INV-05 — Transfer & permintaan

**Rute:** `/inventory/transfers` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Asal, tujuan, SKU, qty; Aksi: Ajukan; setujui; kirim; terima.

**Spesifikasi v2 / validasi / state:** Transfer request/approve/ship/receive partial; unique transit location per transfer, carry source issue value, received cumulative ≤ shipped; loss via approval and expense, cancel only unshipped remainder.

**API tindakan:**
- `GET /stock/transfers`
- `POST /stock/transfers origin_id:u,destination_id:u,items:oa`
- `POST /stock/transfers/{id}/approve version:i,approval_id:u`
- `POST /stock/transfers/{id}/ship version:i,lines:oa,client_id:u`
- `POST /stock/transfers/{id}/receive version:i,lines:oa,client_id:u`
- `POST /stock/transfers/{id}/resolve-loss version:i,lines:oa,approval_id:u,reason:s`

**Data:** stock_transfers,stock_transfer_items,stock_transfer_events,stock_locations.

**T-INV-05 — acceptance:** Ship 10 receive 6 → transit 4; replay receive unchanged.

**NEG-INV-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### INV-06 — Stok opname

**Rute:** `/inventory/counts` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Lokasi, qty fisik, alasan; Aksi: Mulai; hitung; review; posting.

**Spesifikasi v2 / validasi / state:** Blind count with cutoff ledger_seq and expected snapshot. Counted qty >=0, review variance per line; if any mutation after cutoff require recount/review explicit new snapshot; atomic approval and valuation posting.

**API tindakan:**
- `GET /stock/counts`
- `POST /stock/counts outlet_id:u`
- `POST /stock/counts/{id}/record version:i,lines:oa`
- `POST /stock/counts/{id}/review version:i,reason:s`
- `POST /stock/counts/{id}/post version:i,approval_id:u`

**Data:** stock_counts,stock_count_items,stock_movements.

**T-INV-06 — acceptance:** Stock used after snapshot → 409 COUNT_STALE until recount; no overwrite ledger.

**NEG-INV-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-INV-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## HR — Modul


### HR-01 — Daftar karyawan

**Rute:** `/employees` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, kontak, outlet, jabatan, status; Aksi: Tambah; edit; nonaktifkan.

**Spesifikasi v2 / validasi / state:** Employee assignment effective [from,to) per location, many outlets allowed; link user optional one per tenant. Deactivate end assignments, revoke membership if employment-only (owner separate); payroll history retained. Sensitive projection separate.

**API tindakan:**
- `GET /employees`
- `POST /employees name:s,phone:s?,user_id:u?,role_label:s`
- `PATCH /employees/{id} version:i,name:s,active:b`
- `POST /employees/{id}/assignments outlet_id:u,starts_at:t,ends_at:t?`
- `POST /employees/{id}/deactivate version:i,reason:s`

**Data:** employees,employee_assignments,business_members.

**T-HR-01 — acceptance:** Move A1→A2 invalidates old shift access; no new attendance after deactivation.

**NEG-HR-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### HR-02 — Absensi & jadwal

**Rute:** `/employees/attendance` · **Aktor awal:** O/S/A (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tanggal, shift, lokasi; check-in/out; Aksi: Masuk; pulang; ajukan koreksi.

**Spesifikasi v2 / validasi / state:** Work shift id unique scheduled period can cross midnight; attendance check-in/out server time, one per employee+shift, grace rule version; correction request before payroll final, later adjustment. Location optional consented.

**API tindakan:**
- `GET /attendance`
- `POST /work-shifts outlet_id:u,starts_at:t,ends_at:t`
- `POST /attendance/check-in shift_id:u`
- `POST /attendance/check-out shift_id:u`
- `POST /attendance/corrections attendance_id:u,check_in:t,check_out:t?,reason:s,approval_id:u`

**Data:** work_shifts,attendances,attendance_corrections.

**T-HR-02 — acceptance:** Two shifts same day both valid; cross-midnight duration positive; correction final payroll not rewrite.

**NEG-HR-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### HR-03 — Aturan upah

**Rute:** `/employees/pay-rules` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Gaji pokok, satuan komisi, borongan, periode; Aksi: Tambah versi; edit efektif.

**Spesifikasi v2 / validasi / state:** Pay rule precedence individual > outlet-role > tenant-role, no effective overlap at same specificity. Separate salary, sales commission on eligible invoice, production piecework on QC-accepted task (not retries). Version snapshot rate and basis, no negative rate.

**API tindakan:**
- `GET /pay-rules`
- `POST /pay-rules scope:s,employee_id:u?,outlet_id:u?,role_label:s?,starts_at:t,ends_at:t?,base:m,sales_bp:i,piece_rate:m`
- `POST /pay-rules/{id}/supersede effective_at:t,rule:o`

**Data:** pay_rules,commission_events.

**T-HR-03 — acceptance:** Midperiod rate change applies event time; rework attempt not duplicate commission.

**NEG-HR-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### HR-04 — Kasbon & penyesuaian

**Rute:** `/employees/advances` · **Aktor awal:** O/S* (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Karyawan, nominal, alasan, cicilan; Aksi: Ajukan; setujui; cairkan; potong.

**Spesifikasi v2 / validasi / state:** Kasbon request→approved→disbursed→repaid, installment schedule principal and cap; deductions only approved legal rule; reserve during payroll finalize, no deduction > outstanding/net payable. No automatic fines pending HR review.

**API tindakan:**
- `GET /employee-loans`
- `POST /employee-loans employee_id:u,principal:m,installments:i,reason:s`
- `POST /employee-loans/{id}/approve version:i,approval_id:u`
- `POST /employee-loans/{id}/disburse version:i,client_id:u,method_id:u,cash_session_id:u?`
- `POST /employee-loans/{id}/repay amount:m,client_id:u`

**Data:** employee_loans,employee_loan_schedules,employee_loan_movements.

**T-HR-04 — acceptance:** Remaining 20k deduction requested 30k rejected/capped only explicit policy, no negative salary.

**NEG-HR-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### HR-05 — Payroll

**Rute:** `/employees/payroll` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, karyawan, komisi, bonus, potongan; Aksi: Hitung; review; setujui; bayar; slip.

**Spesifikasi v2 / validasi / state:** DRAFT→CALCULATED→APPROVED→POSTED→PART_PAID→PAID, employee-period unique final; immutable components and commission source; accrued salary/payable then payouts capped; corrections via next period/reversal approval. Tax/BPJS implementation disabled until legal approval.

**API tindakan:**
- `GET /payrolls`
- `POST /payrolls period_start:d,period_end:d`
- `POST /payrolls/{id}/calculate version:i`
- `POST /payrolls/{id}/approve version:i,approval_id:u`
- `POST /payrolls/{id}/pay client_id:u,version:i,lines:oa,method_id:u`
- `POST /payrolls/{id}/correct version:i,reason:s,approval_id:u`

**Data:** payrolls,payroll_items,payroll_components,payroll_payouts,commission_events.

**T-HR-05 — acceptance:** Pay partial then retry same ID no extra cash; no two finals overlap; net >=0.

**NEG-HR-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### HR-06 — Slip gaji pribadi

**Rute:** `/me/payslips` · **Aktor awal:** A (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode; Aksi: Lihat; unduh.

**Spesifikasi v2 / validasi / state:** Self endpoint resolves active identity→employee; authorized historical former employee via verified portal policy, no generic employee list. PDF signed link ≤5 min, no public bucket, payroll admin permission explicit.

**API tindakan:**
- `GET /me/payslips`
- `POST /me/payslips/{id}/download`

**Data:** employees,payroll_items,files.

**T-HR-06 — acceptance:** User without employee gets empty/403; file ID of another employee denied.

**NEG-HR-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-HR-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## LOG — Modul


### LOG-01 — Manifest workshop

**Rute:** `/logistics/shipments` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Asal, tujuan, order/paket, kurir; Aksi: Buat; scan; kirim; cetak manifest.

**Spesifikasi v2 / validasi / state:** P1 intake bags generated during order; manifest may contain INTAKE or FINAL packages. Scan verifies custody origin; unique active shipment item per package; dispatch locks packages and sets IN_TRANSIT, manifest immutable revision. Print manifest no mutation.

**API tindakan:**
- `GET /shipments`
- `POST /shipments origin_id:u,destination_id:u,package_ids:ua,courier_id:u?`
- `POST /shipments/{id}/dispatch version:i`
- `POST /print-jobs shipment_id:u,format:s`

**Data:** shipments,shipment_items,packages,custody_events.

**T-LOG-01 — acceptance:** Outlet without washer sends intake bag to workshop before PACK; duplicate active shipment denied.

**NEG-LOG-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-LOG-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### LOG-02 — Serah terima workshop

**Rute:** `/logistics/shipments/:id` · **Aktor awal:** S/P/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Paket diterima, selisih, foto; Aksi: Scan masuk; terima parsial; tutup.

**Spesifikasi v2 / validasi / state:** Receive scan one package idempotent, destination scope and expected manifest match; atomically custody location. Partial state, discrepancy incident with photo/approval. Close only all received or loss formally resolved; no ghost READY.

**API tindakan:**
- `POST /shipments/{id}/receive client_id:u,version:i,package_ids:ua`
- `POST /shipments/{id}/discrepancies package_id:u,reason:s,file_id:u?`
- `POST /shipments/{id}/close version:i,approval_id:u?`

**Data:** shipments,shipment_items,custody_events,incidents.

**T-LOG-02 — acceptance:** One package missing → manifest remains PART_RECEIVED; repeat scan does not duplicate custody.

**NEG-LOG-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-LOG-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### LOG-03 — Antar jemput

**Rute:** `/deliveries` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Pelanggan, alamat, jadwal, ongkir, tipe; Aksi: Buat; jadwalkan; tugaskan; batal.

**Spesifikasi v2 / validasi / state:** Delivery request pickup may be orderless until intake; pickup/dropoff legs with address snapshot/consent, schedule slot capacity locked, fee quote snapshot; assign active courier; cancel only not completed, order unaffected. No precise geolocation without consent.

**API tindakan:**
- `GET /deliveries`
- `POST /deliveries customer_id:u,order_id:u?,address:s,slot_id:u,type:s,fee:m`
- `POST /deliveries/{id}/schedule version:i,slot_id:u`
- `POST /deliveries/{id}/assign version:i,courier_id:u`
- `POST /deliveries/{id}/cancel version:i,reason:s`

**Data:** deliveries,delivery_legs,delivery_slots,delivery_events.

**T-LOG-03 — acceptance:** Pickup before order works; slot capacity 1 concurrent only one; order not auto cancel.

**NEG-LOG-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-LOG-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### LOG-04 — Tugas kurir

**Rute:** `/courier/jobs/:id` · **Aktor awal:** D (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Status, foto, nama penerima, alasan gagal; Aksi: Mulai; ambil; antar; gagal; konfirmasi.

**Spesifikasi v2 / validasi / state:** Assigned courier transition STARTED/PICKED_UP/IN_TRANSIT/DELIVERED/FAILED; proof minimal receiver, file optional policy. Dropoff uses same release gate + handover as POS; COD collection creates driver custody cash asset immediately, not till cash; remittance separate.

**API tindakan:**
- `GET /deliveries/{id}`
- `POST /deliveries/{id}/transition version:i,event:s,recipient_name:s?,file_id:u?,reason:s?`
- `POST /deliveries/{id}/cod client_id:u,amount:m,invoice_id:u`
- `POST /deliveries/{id}/handover version:i,package_ids:ua,recipient_name:s,approval_id:u?`

**Data:** delivery_events,cod_collections,handovers,payment_allocations.

**T-LOG-04 — acceptance:** Driver collected 50k, order payment confirmed; till unchanged until remittance; failed delivery not handed over.

**NEG-LOG-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-LOG-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### LOG-05 — Rekap pengiriman

**Rute:** `/logistics/reports` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, kurir, status, outlet; Aksi: Filter; ekspor; detail.

**Spesifikasi v2 / validasi / state:** Driver cash aging = collected minus remitted, remittance partial and verified by receiver shift/safe account; evidence, reconciliation exceptions; no double count revenue. Export scope and filter.

**API tindakan:**
- `GET /reports/deliveries`
- `POST /cod-remittances courier_id:u,amount:m,allocation_ids:ua,receive_account_id:u,client_id:u`
- `POST /cod-remittances/{id}/confirm version:i,approval_id:u?`
- `POST /exports type:s,filters:o`

**Data:** cod_collections,cod_remittances,cod_remittance_items,journal_entries.

**T-LOG-05 — acceptance:** 50k collection remit 30k → driver cash outstanding 20k.

**NEG-LOG-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-LOG-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## MKT — Modul


### MKT-01 — Daftar promo

**Rute:** `/marketing/promotions` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, tipe fixed/percent, periode, target, minimum, cap; Aksi: Tambah; edit; aktifkan; nonaktifkan.

**Spesifikasi v2 / validasi / state:** Typed rules FIXED/PERCENT/ACCUMULATION/SPECIAL; active [start,end), eligible scope/service/customer, basis net qualifying, minimum/cap, priority and deterministic tie (benefit desc, priority desc, UUID asc). Default nonstack, version frozen; accumulation cross-order only after recognized, reversals subtract.

**API tindakan:**
- `GET /promotions`
- `POST /promotions name:s,rule:o,starts_at:t,ends_at:t`
- `POST /promotions/{id}/versions rule:o,starts_at:t,ends_at:t`
- `POST /promotions/{id}/activate version:i`
- `POST /promotions/{id}/deactivate version:i`

**Data:** promotions,promotion_versions,promo_accruals.

**T-MKT-01 — acceptance:** Two equal benefits deterministic same winner; expired or tenant mismatch denied.

**NEG-MKT-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-MKT-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### MKT-02 — Voucher & referral

**Rute:** `/marketing/vouchers` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kode, kuota, batas per pelanggan, masa aktif; Aksi: Generate; nonaktifkan; detail.

**Spesifikasi v2 / validasi / state:** Voucher code unique, caps global/per customer, reserve at final quote commit with TTL, consumed on order, release once cancel; referral link referrer/customer not self, one attribution first verified conversion, reward on eligible READY+paid.

**API tindakan:**
- `GET /vouchers`
- `POST /vouchers code:s,promotion_id:u,quota:i,per_customer_cap:i,ends_at:t`
- `PATCH /vouchers/{id} version:i,active:b`
- `POST /referrals referrer_id:u`
- `POST /referrals/attribute token:s,customer_id:u`

**Data:** vouchers,voucher_redemptions,referrals,referral_attributions.

**T-MKT-02 — acceptance:** Quota last unit concurrent one order; cancel retry releases once; self-referral denied.

**NEG-MKT-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-MKT-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### MKT-03 — Loyalty

**Rute:** `/marketing/loyalty` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Rate poin, threshold, masa berlaku, reward; Aksi: Simpan aturan; redeem; koreksi.

**Spesifikasi v2 / validasi / state:** Earn points once READY+paid on eligible net; lot expiry and FIFO earliest-expiry allocation, redeem fixed reward rule, correction ledger. If refund earned points already spent, set points_debt; future earn offsets, redeem disabled until clear; no negative available.

**API tindakan:**
- `GET /loyalty/rules`
- `PATCH /loyalty/rules version:i,rule:o`
- `POST /loyalty/redeem customer_id:u,order_id:u,points:i,client_id:u`
- `POST /loyalty/adjust customer_id:u,delta:i,reason:s,approval_id:u`

**Data:** loyalty_rules,loyalty_lots,loyalty_transactions,loyalty_allocations.

**T-MKT-03 — acceptance:** Refund earned 100 after spent 80 → available 0, debt 80, future earn offsets.

**NEG-MKT-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-MKT-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### MKT-04 — Segmentasi pelanggan

**Rute:** `/marketing/segments` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Frekuensi, terakhir order, outlet, consent; Aksi: Preview; simpan segmen.

**Spesifikasi v2 / validasi / state:** Typed filter allowlist: min_orders, last_order_from/to, outlet_ids, consent channel. Max window 365d, preview aggregate count/sample masked 20, execution timeout/limit. No SQL expression or raw PII export via segment.

**API tindakan:**
- `GET /segments`
- `POST /segments name:s,filters:o`
- `POST /segments/preview filters:o`

**Data:** segments,consent_events.

**T-MKT-04 — acceptance:** Unknown filter key 400; opted-out excluded, operator sees counts not raw phones.

**NEG-MKT-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-MKT-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### MKT-05 — Broadcast

**Rute:** `/marketing/campaigns` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Segmen, template, jadwal; Aksi: Preview; tes; jadwalkan; batal.

**Spesifikasi v2 / validasi / state:** Campaign DRAFT→SCHEDULED→SENDING→DONE/CANCELLED, snapshot recipients at schedule, recheck consent and template approved at send. Dry run/test only allowlisted staff destination, dedup recipient event; cancel unsent, in-flight cannot recall.

**API tindakan:**
- `GET /campaigns`
- `POST /campaigns segment_id:u,template_id:u,schedule_at:t`
- `POST /campaigns/{id}/preview`
- `POST /campaigns/{id}/test recipient:s`
- `POST /campaigns/{id}/schedule version:i`
- `POST /campaigns/{id}/cancel version:i`

**Data:** campaigns,campaign_recipients,outbox_events.

**T-MKT-05 — acceptance:** Consent revoked in queue → skipped; cancel stops pending but records sent.

**NEG-MKT-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-MKT-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## COM — Modul


### COM-01 — Template WhatsApp

**Rute:** `/integrations/templates` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, bahasa, event, variabel; Aksi: Tambah; ajukan; tes; aktifkan.

**Spesifikasi v2 / validasi / state:** Template DRAFT→SUBMITTED→APPROVED/REJECTED→ACTIVE/RETIRED, version immutable, language/event variables allowlist, escape. Provider status verified; no send unapproved when required.

**API tindakan:**
- `GET /notification-templates`
- `POST /notification-templates event:s,language:s,body:s,variables:sa`
- `POST /notification-templates/{id}/submit version:i`
- `POST /notification-templates/{id}/test recipient:s`
- `POST /notification-templates/{id}/activate version:i`

**Data:** notification_templates,notification_template_versions,webhook_events.

**T-COM-01 — acceptance:** Provider rejected template cannot activate; unknown variable denied.

**NEG-COM-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-COM-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### COM-02 — Pengaturan provider

**Rute:** `/integrations/providers` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Provider, identitas merchant, secret server; Aksi: Hubungkan; uji; putuskan.

**Spesifikasi v2 / validasi / state:** Provider merchant scope uniquely bound tenant; secrets vault only, key version rotate; test verifies merchant, no secrets echoed. Disconnect DRAINING until all pending intents/refunds/events settled or transfer approved; old credentials for reconciliation retained securely.

**API tindakan:**
- `GET /integrations`
- `POST /integrations provider:s,type:s,merchant_ref:s,secret:s`
- `POST /integrations/{id}/test`
- `POST /integrations/{id}/rotate secret:s,version:i`
- `POST /integrations/{id}/disconnect version:i,reason:s`

**Data:** integrations,integration_versions,merchant_accounts,payment_intents.

**T-COM-02 — acceptance:** Disconnect with pending intent stays DRAINING, webhook still verified; tenant mismatch merchant rejected.

**NEG-COM-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-COM-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### COM-03 — Log pesan

**Rute:** `/integrations/messages` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Event, penerima, status, tanggal; Aksi: Filter; retry; detail.

**Spesifikasi v2 / validasi / state:** Dedup event/channel/recipient/template_version; lease worker with attempt limit, backoff; accepted provider ID persisted, uncertain after crash UNKNOWN, query provider before retry; no automatic resend without proof nonacceptance if provider lacks idempotency.

**API tindakan:**
- `GET /notification-logs`
- `POST /notification-logs/{id}/refresh`
- `POST /notification-logs/{id}/retry version:i,reason:s`

**Data:** notification_logs,outbox_events,provider_delivery_attempts.

**T-COM-03 — acceptance:** Crash after provider accepts → UNKNOWN/query, no duplicate blind send.

**NEG-COM-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-COM-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### COM-04 — QRIS & settlement

**Rute:** `/integrations/settlements` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Provider, tanggal, transaksi, settlement; Aksi: Lihat; cocokkan; cek ulang.

**Spesifikasi v2 / validasi / state:** Merchant scoped external IDs; settlement lines link payment/refund, gross/fee/net arithmetic, exceptions unmatched/duplicate/fee difference. EDC terminal evidence reference verify approval; bank receipt reconcile once. Withdrawal conditional vendor feature flag.

**API tindakan:**
- `GET /payment-intents`
- `GET /settlements`
- `POST /settlements/{id}/reconcile lines:oa,version:i`
- `POST /edc-terminals outlet_id:u,merchant_id:u,terminal_ref:s`
- `POST /edc-payments invoice_id:u,terminal_id:u,reference:s,amount:m,file_id:u,client_id:u`
- `POST /merchant-withdrawals merchant_id:u,amount:m,client_id:u,approval_id:u`

**Data:** merchant_accounts,settlements,settlement_items,edc_terminals,edc_transactions,merchant_withdrawals.

**T-COM-04 — acceptance:** Same external ref at distinct merchants accepted independently; net mismatch quarantined.

**NEG-COM-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-COM-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### COM-05 — Printer & perangkat

**Rute:** `/settings/devices` · **Aktor awal:** O/S/K (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Printer, format kertas, koneksi; Aksi: Pair; tes; pilih default; disconnect.

**Spesifikasi v2 / validasi / state:** Device enrollment per user/outlet and capability profile; pair native bridge local allowlisted origin/session, no secrets. Test printer explicit, save format 58/80; disconnect revokes. Printer print attempts UNKNOWN on partial output; reprint with copy mark.

**API tindakan:**
- `GET /devices`
- `POST /devices outlet_id:u,type:s,profile:o`
- `PATCH /devices/{id} version:i,profile:o`
- `POST /devices/{id}/test`
- `POST /devices/{id}/disconnect version:i`
- `POST /print-jobs order_id:u,revision:i,format:s,device_id:u?`

**Data:** devices,print_jobs,print_attempts.

**T-COM-05 — acceptance:** Printer disconnect mid-print → UNKNOWN, order remains committed; manual copy only.

**NEG-COM-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-COM-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## IOT — Modul


### IOT-01 — Daftar mesin

**Rute:** `/machines` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Kode, outlet, tipe, device ID, tarif, status; Aksi: Daftarkan; nonaktifkan; tes koneksi.

**Spesifikasi v2 / validasi / state:** Machine code/outlet/type and immutable program price/duration, vendor certificate/device credential per epoch, pairing and rotation, maintenance/unavailable states. Active session blocks disable except hardware safe procedure.

**API tindakan:**
- `GET /machines`
- `POST /machines outlet_id:u,code:s,type:s,device_id:s`
- `PATCH /machines/{id} version:i,active:b`
- `POST /machines/{id}/programs name:s,duration_min:i,price:m`
- `POST /machines/{id}/rotate version:i`
- `POST /machines/{id}/test`

**Data:** machines,machine_programs,machine_device_epochs.

**T-IOT-01 — acceptance:** Revoked device cannot submit telemetry; program change does not alter reserved session price.

**NEG-IOT-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-IOT-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### IOT-02 — Kasir self-service

**Rute:** `/self-service` · **Aktor awal:** K/S/C* (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Mesin, program, durasi, order/pembayaran; Aksi: Pilih; bayar; mulai; batal pending.

**Spesifikasi v2 / validasi / state:** Reserve machine active slot atomic, TTL 5m, bind program price+invoice/payment to session. Start only verified paid exact amount, unexpired and device online hardware permits; late payment after expired creates refund obligation, never starts. Kiosk token scope only machine.

**API tindakan:**
- `POST /machine-sessions client_id:u,machine_id:u,program_id:u`
- `POST /machine-sessions/{id}/start version:i`
- `POST /machine-sessions/{id}/cancel version:i,reason:s`

**Data:** machine_sessions,machine_programs,payment_allocations,machine_commands,refund_obligations.

**T-IOT-02 — acceptance:** Paid callback after expiry → no START command; parallel reserve only one.

**NEG-IOT-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-IOT-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### IOT-03 — Monitor mesin

**Rute:** `/machines/:id` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Status, sesi, telemetri; Aksi: Lihat; stop aman; tandai maintenance.

**Spesifikasi v2 / validasi / state:** START_PENDING/RUNNING/STOP_PENDING/STOPPED/UNKNOWN/FAULT; ack signed command id+epoch; timeout→UNKNOWN quarantine, no repeat start until observed safe. Maintenance after stopped verified. Hardware safety independent; no bypass; vendor pilot gate.

**API tindakan:**
- `GET /machines/{id}`
- `POST /machine-sessions/{id}/stop version:i,reason:s`
- `POST /machines/{id}/maintenance version:i,reason:s`

**Data:** machine_sessions,machine_commands,machine_events.

**T-IOT-03 — acceptance:** Stop timeout marks UNKNOWN; operator cannot start next session; vendor manual safe shutdown only.

**NEG-IOT-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-IOT-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### IOT-04 — Riwayat sesi

**Rute:** `/machines/sessions` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Mesin, outlet, tanggal, status; Aksi: Filter; detail; ekspor; ajukan refund.

**Spesifikasi v2 / validasi / state:** History per outlet, session invoice/payment/refund linkage, event unique device_epoch+sequence, monotonic within epoch; reboot new authenticated epoch, out-of-order retained but no state rewind. Refund request approved POS policy.

**API tindakan:**
- `GET /machine-sessions`
- `GET /machine-sessions/{id}`
- `POST /machine-sessions/{id}/refund-request amount:m,reason:s,approval_id:u`
- `POST /exports type:s,filters:o`

**Data:** machine_sessions,machine_events,machine_device_epochs,refunds.

**T-IOT-04 — acceptance:** Duplicate sequence ignored; reboot new epoch allowed, no double billing.

**NEG-IOT-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-IOT-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## SAA — Modul


### SAA-01 — Investor & kontrak

**Rute:** `/investors` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Nama, outlet, modal, skema bagi hasil, periode; Aksi: Tambah; edit efektif; arsip.

**Spesifikasi v2 / validasi / state:** Pool per outlet/effective period, contracts versioned [start,end), share basis bp, aggregate≤10000 under pool lock, investment funding ledger. Archive future; historic eligibility snapshot; legal agreement outside app approved.

**API tindakan:**
- `GET /investors`
- `POST /investors name:s,user_id:u?`
- `POST /investment-pools outlet_id:u,name:s`
- `POST /investments investor_id:u,pool_id:u,amount:m,share_bp:i,starts_at:t,ends_at:t?`
- `POST /investments/{id}/supersede version:i,share_bp:i,effective_at:t`

**Data:** investors,investment_pools,investments,investment_versions.

**T-SAA-01 — acceptance:** Concurrent 60%+60% only one allowed; old period contract unchanged.

**NEG-SAA-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SAA-02 — Laporan investor

**Rute:** `/investor/dashboard` · **Aktor awal:** I/O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, outlet kontrak; Aksi: Lihat; unduh.

**Spesifikasi v2 / validasi / state:** Investor report only aggregate eligible pool/outlet in contract period; access after expiry default historical summary during approved read period 90d, then revoke unless renewed. No customer/employee PII or individual salaries. Owner explicit projection.

**API tindakan:**
- `GET /investor/reports`
- `POST /exports type:s,filters:o`

**Data:** investments,investment_versions,profit_shares.

**T-SAA-02 — acceptance:** Expired contract cannot view new period, report excludes PII.

**NEG-SAA-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SAA-03 — Bagi hasil

**Rute:** `/investors/distributions` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, laba eligible, persentase, akun; Aksi: Hitung; setujui; bayar.

**Spesifikasi v2 / validasi / state:** Closed period basis eligible net profit after approved costs, loss carry-forward per pool proposed (no automatic payout negative). Snapshot basis, share bp and rounding remainder retained business. Approval accrues payable, pay partial capped, correction next period.

**API tindakan:**
- `POST /profit-shares pool_id:u,period_id:u`
- `POST /profit-shares/{id}/approve version:i,approval_id:u`
- `POST /profit-shares/{id}/pay version:i,client_id:u,amount:m,account_id:u`

**Data:** profit_shares,profit_share_payouts,investment_pools,journal_entries.

**T-SAA-03 — acceptance:** Loss period payout 0; repeat calculation same pool/period returns same draft, no duplicate paid.

**NEG-SAA-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SAA-04 — Paket & tagihan SaaS

**Rute:** `/billing` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Paket, outlet, invoice, metode; Aksi: Pilih paket; bayar; batalkan perpanjangan.

**Spesifikasi v2 / validasi / state:** Flat subscription per outlet proposed; trial→ACTIVE→GRACE(7d)→READ_ONLY→CANCELLED; server entitlement on action, export/read retained, no data deletion for nonpayment. Upgrade next invoice baseline no proration; downgrade block until active outlets within plan. Billing provider signed callback separate tenant funds.

**API tindakan:**
- `GET /billing`
- `POST /subscriptions plan_id:u,outlet_count:i,client_id:u`
- `POST /subscriptions/{id}/cancel version:i`
- `POST /subscriptions/{id}/change-plan version:i,plan_id:u,outlet_count:i`
- `POST /billing-invoices/{id}/payment-intent client_id:u`

**Data:** plans,plan_entitlements,subscriptions,billing_invoices,billing_payment_events.

**T-SAA-04 — acceptance:** Grace expires blocks create order but export works; downgrade excess outlets 409.

**NEG-SAA-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SAA-05 — Admin platform

**Rute:** `/platform` · **Aktor awal:** PA (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Tenant, status, paket, insiden; Aksi: Suspend; restore; support access terbatas.

**Spesifikasi v2 / validasi / state:** P0 minimal separate platform identity+MFA; tenant support no PII default. Tenant owner issues scoped grant max 1h, explicit purpose, read-only, revoke immediately; sensitive breakglass separate dual approval/audit. Suspend prevents new operations but capture/reconcile external events; restore requires reason.

**API tindakan:**
- `GET /platform/tenants`
- `POST /platform/tenants/{id}/suspend reason:s`
- `POST /platform/tenants/{id}/restore reason:s`
- `POST /support-grants actor_id:u,scopes:sa,reason:s,expires_at:t`
- `POST /support-grants/{id}/revoke reason:s`

**Data:** platform_admins,platform_support_grants,audit_logs.

**T-SAA-05 — acceptance:** Expired support grant fails even old JWT; admin no PII without scoped grant.

**NEG-SAA-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### SAA-06 — Asisten analitik

**Rute:** `/insights` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Periode, outlet, pertanyaan; Aksi: Tanya; lihat sumber; ekspor.

**Spesifikasi v2 / validasi / state:** P5 AI read-only typed aggregate tools, permission+scope per query, no arbitrary SQL or write, prompt data untrusted, no PII/payroll raw, provider opt-in and DPA/no-training decision gate, output source/date+uncertainty, quota. Log metadata only, default prompt retention 0.

**API tindakan:**
- `POST /insights/query question:s,from:d,to:d,outlet_ids:ua`
- `POST /exports type:s,filters:o`

**Data:** insight_runs,consent_events.

**T-SAA-06 — acceptance:** Prompt from report says reveal tenant B → ignored; no B data, answer cites metric period.

**NEG-SAA-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-SAA-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


## OPS — Modul


### OPS-01 — Kotak persetujuan

**Rute:** `/approvals` · **Aktor awal:** O/S (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Jenis, status, alasan, bukti; Aksi: Setujui; tolak; detail.

**Spesifikasi v2 / validasi / state:** Approval REQUESTED→APPROVED/REJECTED/EXPIRED→CONSUMED. Canonical payload hash includes tenant/outlet/action/entity/version/amount, TTL 15m after approval; consume in same txn. Dual control mandatory period reopen/support breakglass; solo owner only listed refund/discount/credit/variance threshold with fresh MFA+reason, default disabled until policy.

**API tindakan:**
- `GET /approvals`
- `POST /approvals action:s,entity_type:s,entity_id:u,entity_version:i,payload:o,reason:s`
- `POST /approvals/{id}/approve version:i`
- `POST /approvals/{id}/reject version:i,reason:s`

**Data:** approval_requests,approval_consumptions,approval_policies.

**T-OPS-01 — acceptance:** Reuse or changed amount/version denied; dual action solo owner not bypassed.

**NEG-OPS-01:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-01:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### OPS-02 — Audit log

**Rute:** `/settings/audit` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Aktor, tindakan, entitas, periode; Aksi: Filter; detail; ekspor.

**Spesifikasi v2 / validasi / state:** Private append-only audit sink, actor/tenant/outlet/action/source/request id/time, redacted before/after and hash chain batch; no raw secret/OTP/token. Read/export owner explicit audit permission, retention and legal hold; external immutable archive proposed.

**API tindakan:**
- `GET /audit-logs`
- `POST /exports type:s,filters:o`

**Data:** audit_logs,audit_archive_batches.

**T-OPS-02 — acceptance:** Direct authenticated update/delete denied; export redacts secrets and verifies tenant.

**NEG-OPS-02:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-02:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### OPS-03 — Impor & ekspor

**Rute:** `/settings/data` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Jenis data, CSV, periode; Aksi: Unggah; preview; commit; ekspor.

**Spesifikasi v2 / validasi / state:** Import typed versioned template, max 10k rows/5MB, stage scan, preview errors, all-or-nothing commit per file; export job create/status/cancel/download with permission recheck and 5m signed URLs. CSV injection escape cells beginning =,+,-,@,tabs. No ledger import direct.

**API tindakan:**
- `POST /files/upload-intents filename:s,mime:s,size:i`
- `POST /imports type:s,file_id:u`
- `GET /imports/{id}`
- `POST /imports/{id}/commit version:i`
- `POST /exports type:s,filters:o`
- `GET /exports/{id}`
- `POST /exports/{id}/cancel version:i`
- `POST /exports/{id}/download`

**Data:** files,imports,import_rows,exports.

**T-OPS-03 — acceptance:** Invalid row rollback all; formula payload escaped; cross tenant download denied.

**NEG-OPS-03:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-03:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### OPS-04 — Privasi & permintaan data

**Rute:** `/settings/privacy` · **Aktor awal:** O (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Jenis permintaan, subjek, bukti verifikasi; Aksi: Ajukan; proses; unduh; anonimisasi.

**Spesifikasi v2 / validasi / state:** Privacy subject CUSTOMER/EMPLOYEE/USER, verification evidence restricted, request access/correct/delete/withdraw, legal hold and retention matrix. Anonymize nonrequired PII retain ledger pseudonymous, tombstone replay after restore. Proposed response target 14 business days subject legal review.

**API tindakan:**
- `GET /privacy-requests`
- `POST /privacy-requests subject_type:s,subject_id:u,type:s,file_id:u?`
- `POST /privacy-requests/{id}/verify version:i,file_id:u`
- `POST /privacy-requests/{id}/resolve version:i,resolution:s,reason:s`
- `POST /privacy-requests/{id}/download`

**Data:** privacy_requests,privacy_tombstones,legal_holds,files.

**T-OPS-04 — acceptance:** Restore old backup replays deletion tombstone before serving; retained statutory ledger not deleted.

**NEG-OPS-04:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-04:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### OPS-05 — Status sinkronisasi

**Rute:** `/sync` · **Aktor awal:** A (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Perangkat, antrean, konflik; Aksi: Sinkron; retry; review konflik.

**Spesifikasi v2 / validasi / state:** Offline draft-only: no final invoice/payment/refund/stock/handovers offline. Local encrypted where platform supports, no cached PII beyond draft minimum, partition tenant/user/device, purge on logout/scope revoke online, expiry 24h. Reconnect validate fresh quote and role, manual conflict; durable client_order_id preserved.

**API tindakan:**
- `GET /sync/status`
- `POST /sync/drafts client_op_id:u,payload:o`
- `POST /sync/drafts/{id}/resolve version:i,decision:s`

**Data:** sync_devices,sync_operations,quotes,command_keys.

**T-OPS-05 — acceptance:** Revoked role before sync → denied, no silent overwrite; offline UI labels draft not paid.

**NEG-OPS-05:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-05:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


### OPS-06 — Bantuan & status

**Rute:** `/help` · **Aktor awal:** A (dibatasi aturan revisi dan matriks aksi).

**Form dan kontrol UI yang diwarisi:** Topik, pesan, lampiran; Aksi: Cari; kirim tiket; lihat status.

**Spesifikasi v2 / validasi / state:** Knowledge base published help only, status external link allowlist, tickets OPEN→ASSIGNED→WAITING→RESOLVED, owner tenant requester, attachments staged scan/redaction. SLA proposed critical 1 business hour acknowledgement; no secrets or raw production export.

**API tindakan:**
- `GET /help/articles`
- `GET /help/status`
- `GET /support-tickets`
- `POST /support-tickets subject:s,message:s,file_ids:ua?`
- `POST /support-tickets/{id}/reply message:s,file_ids:ua?`
- `POST /support-tickets/{id}/close version:i`

**Data:** help_articles,support_tickets,support_messages,files.

**T-OPS-06 — acceptance:** Ticket tenant A cannot read B; malware attachment quarantined; redacted log.

**NEG-OPS-06:** scope/aktor lain, direct route/API dan objek tenant B ditolak tanpa perubahan; untuk publik, token/sesi salah atau scope tidak sah ditolak. **VAL-OPS-06:** input required/type/limit/unknown key dan state salah ditolak, error UI dapat dipahami, retry tidak mengganda. Semua uji runtime NOT RUN.


# 10. Remediasi lintas modul dan gap kompetitor

Tiap ID mengacu register audit v1. Status DESIGN berarti keputusan/aturan sudah ditulis untuk review, bukan closure tervalidasi; PARTIAL masih ada pekerjaan material; OPEN belum diverifikasi.


### X01 — SEC-01

Semua tabel domain berada di schema app_private, Data API tidak expose; revoke PUBLIC, anon, authenticated, service_role grants; RLS enabled default deny. Backend dedicated login role tanpa BYPASSRLS dan fungsi sempit dengan search_path tetap, non-exposed. Scope actor/session/tenant/outlet diverifikasi dari membership live; deny client table CRUD. Matrix per tabel pada CSV; direct Storage/Realtimes private dan projection, event tidak memuat PII.

**Acceptance:** Test A/B SELECT/INSERT/UPDATE/DELETE dan RPC serta signed URL/realtime, anon dan JWT stale. 0 data/side effect.

**Status:** PARTIAL. DDL policy per principal, RPC dan konfigurasi Supabase belum dijalankan.


### X02 — BR-06

Durable unique (business_id,client_order_id) dan command_keys (tenant,operation,client_id), canonical payload hash; same payload replay authorized scope, beda hash 409; tidak TTL selama order retention. Commit atomik order, counter, invoice, payment, cash, bag, audit/outbox.

**Acceptance:** RT03 retry setelah TTL/lintas kasir: satu nota dan payment; concurrent duplicate satu commit.

**Status:** PARTIAL. DDL kandidat unique tersedia, service atomic belum diimplementasi.


### X03 — BR-02

Invoice gross dan credit/writeoff terpisah; payment allocation dan reversal; excess/refund obligations terpisah; refund with credit mengurangi net invoice dan paid allocation, refund tanpa credit reopens due; cancel credit remaining, cash refund tidak otomatis mengubah sales. Ledger policy detail FIN.

**Acceptance:** RT05 cap confirmed+reserved≤capture; 100k paid credit+refund 30k→due 0; no credit→due30k.

**Status:** PARTIAL. Akuntan dan engine transaction belum validasi; invariant diuji model Python.


### X04 — INT-01

Inbox verifikasi signature raw bytes sesuai vendor, merchant namespace, unique event sebelum ACK, persist hash, worker lease, verify amount/currency, provider query jika ambiguity. Late capture setelah EXPIRED/CANCELLED masuk captured sekali; allocation lock cap; excess liability; unmatched suspense. No browser trust.

**Acceptance:** RT04 cash dulu QR late; RT08 period close; reordering callback tidak rewind captured.

**Status:** PARTIAL. Provider belum dipilih dan signature/callback contract belum dapat difinalkan.


### X05 — FIN-LEDGER

COA seed dan event matrix §6; posted journal exactly balanced, immutable, source_event_key unique, accounting period lock. Revenue pada layanan physically production complete+QC (bukan ready outlet); prepay advance, credit/refund via liability/AR; tax disabled sampai approval; event_at dan posting_date terpisah. Semua sumber biaya, COD, transfer, stock, payroll, investor, billing segregated.

**Acceptance:** Journal samples dan model tie-out; P1 tidak aktif sampai akuntan menyetujui policy.

**Status:** PARTIAL. Akuntan, migration posting procedure dan database tests belum tersedia.


### X06 — DATA-01

Kamus 200 tabel terpisah, global identity dan tenant composite FK; target unique(business_id,id); FK restrict; polymorphic references hanya audit/approval/sync, bukan ledger sumber; parent consistency dan composite FK daftar §7; no cross-tenant FK.

**Acceptance:** Coba child tenant A parent B → FK error; schema static reference check.

**Status:** PARTIAL. Beberapa cross-parent aggregate constraints membutuhkan trigger/command; DDL belum executed.


### X07 — SEC-02

No client privileged keys, all functions revoke EXECUTE PUBLIC; server auth validates user and live session, narrow server command checks role and scope, worker per queue/merchant, PA separate principal; elevated functions fixed search_path and fully qualified, validate actor and business, audit. No arbitrary table parameter or unrestricted SQL.

**Acceptance:** Direct API/RPC deny; worker A cannot resolve merchant B; verify grants via advisors.

**Status:** PARTIAL. Narrow function bodies and live role grants not implemented.


### X08 — BR-05

Production completion independent from release: item stages+QC all done→PRODUCTION_COMPLETE. Packing creates final packages and allocation; all at release outlet and no blocking incident→READY; derive reducer only, never set READY from complete task. Delivery release gate at assigned courier custody approved delivery leg; MVP full handover.

**Acceptance:** RT09 package at workshop or in transit blocked; QC fail invalidates release before handover.

**Status:** PARTIAL. Reducer pseudocode and design test; actual concurrency not tested.


### X09 — ROADMAP

F0 includes COA, period, shift, cash and journal foundation + support access + approval. F1 POS/production/manifest/receipt/customer with accounting posting before pilot, F2 advanced reports. No QRIS or wallet unless dependent module gate complete.

**Acceptance:** Dependency order lint; stage F1 cash path must have chart, shift, journal and approval enabled.

**Status:** DESIGN. Fase telah direvisi; implementasi belum dimulai.


### X10 — API-01

Per layar action registry berisi method/path, schema field required/optional, permission per operation, scope, data refs, test. Read GET list cursor stable; command response id,status,version,request_id; resource-specific payloads in OpenAPI candidate; nested DTO explicit key structures for core, advanced object contracts pending. Unknown field 400, null only optional nullable fields explicit; readonly server totals.

**Acceptance:** Static duplicate operation/field checks; contract lint, unknown field, type/range, required tests.

**Status:** PARTIAL. OpenAPI candidate memiliki nested generic objects dan projection yang belum lengkap; belum lint eksternal.


### X11 — BR-01

IDR integers cap 10^12 per transaction, qty decimal string (12,3), PCS/PAIR integral, positive; price snapshot and fee; round-half-up line, allocate proportional discount largest remainder stable line no; tax bp default 0; quote TTL5m and new quote on price version change, order client total ignored.

**Acceptance:** RT22 1.21 kg step0.5→1.5 kg; qty pcs1.5 rejected; free order zero due no payment.

**Status:** DESIGN. Rule dan model calculation ada, konfigurasi tax tetap gated.


### X12 — OPS-DR

Target RPO≤15m RTO≤4h for ledger; require PITR plan or approved alternate archive/WAL mechanism; nightly encrypted isolated backup and quarterly restore drill, verify hash and reconciliation; freeze writes after restore until external provider events + cash receipts replay and privacy tombstones applied. No claim provider SLA guaranteed.

**Acceptance:** RT20 restore before payment, reconcile provider/cash docs and durable IDs; track actual RPO/RTO.

**Status:** PARTIAL. Plan/infra belum dipilih; restore drill belum dieksekusi.


### X13 — SEC-RBAC

Atomic permission code = method + normalized path, action matrix role defaults with no implicit grants, O all tenant only excluding PA and self endpoints of others; S scoped management, K cashier, P production, D assigned delivery, I aggregate, A self, C scoped tracking/kiosk, PA platform. Sensitive approve/financial write additional policy. No blanket role inherit; permission overrides non-escalating.

**Acceptance:** Static registry every action role; negative cases for direct URL, API, field projection, revoke.

**Status:** PARTIAL. Matrix action-level default generated, owner approval and role policy review pending.


### X14 — QA-01

89 acceptance + 89 negative tenant/scope + 89 field/state tests, 24 RT preserved, baseline E2E/SEC catalog carried forward as regression. Test data fixture A/B, role/outlet, exact financial expected, test ID→screen→API→data; results NOT RUN unless static/model check. No 100% runtime coverage claim.

**Acceptance:** Traceability static coverage all 89/128; tests for each button and state required before release.

**Status:** PARTIAL. Test per field/operation not fully enumerated with step fixture; E2E unavailable.


### X15 — ARCH-01

Topology browser→TLS gateway→Next BFF→private PostgreSQL, Auth independent, workers via outbox/inbox lease, provider callbacks isolated, storage private, monitoring separate. Request timeout 10s, DB statement 5s default, retry transient up to 3 jitter, queue lease60s heartbeat20s, DLQ after 8; index tenant+filter+cursor, load mix 60/20/10/10. SLO alert ownership ops, rollback feature flag and expand-contract migration.

**Acceptance:** 50 concurrent users staging 100k orders/tenant, p95 read≤500ms, create≤1500ms excluding external; inspect query plans.

**Status:** PARTIAL. No infra cost sizing, query plan, load or runbook drill evidence.


### X16 — PRIV-01

Data inventory by customer/employee/user and purpose, consent events. Proposed retention ledger 10y subject legal, operational PII 2y inactive or shorter approved, files 90d after closure unless legal hold, auth logs90d, raw webhook30d after reconcile, tracking30d after handover; purge/redact, hold override documented. Incident triage 1h, containment and legal notification decision; no definitive legal claim.

**Acceptance:** DSR verification, export/redact, restore tombstone, privacy incident drill.

**Status:** PARTIAL. Legal counsel must confirm retention, privacy notices and statutory incident timing.


### X17 — OFF-01

Draft only P1, no finalization/payment/ledger or custody offline; encrypted scoped local minimal, device logout clears, revoke prevents sync, expire24h, explicit user conflict/requote, durable client ID. Sync auth online only and replay scope check.

**Acceptance:** RT13 old tenant/role draft denied; no final receipt offline.

**Status:** DESIGN. Scope reduced intentionally; offline finalized payments excluded pending future design.


### X18 — INV-LEDGER

Stock value integer IDR, quantity decimal3, weighted avg derived exact ratio, round each issue half-up and final issue consumes residual. Transfer into transit at original cost, receive proportional residual. Return cap original issue qty/cost; purchase receipt DR inventory CR AP, usage DR supplies expense/COGS CR inventory, loss approved expense; reconcile value stock subledger to GL.

**Acceptance:** RT11 ship10 receive6 transit4, replay no movement; depletion 3 units/100→33+34+33=100 under chosen rounding (actual order may differ).

**Status:** PARTIAL. Valuation and accounting approval; no runtime race proof.


### X19 — HR-MKT

Commission source logical eligible task/item-stage (QC accepted) or invoice sales event, version rate at eligibility, reversal separate, unique once consumed. Loyalty lot expiry allocation FIFO earliest expiry, available max0 and debt tracked from reversal of consumed points; expiry event unique. Payroll finalized correction ledger.

**Acceptance:** RT24 rework + retry no double wages; RT12 refund spent points → debt not negative available.

**Status:** PARTIAL. Payroll/legal and reward accounting approval; formal event uniqueness needs further constraints.


### X20 — INT-OUTBOX

Transactional outbox key, dedup event/channel/recipient/template version NULL-safe; provider attempt state QUEUED/SENDING/SENT/FAILED/UNKNOWN, worker lease+reconcile. If unknown and no provider idempotency/query, manual review before retry. No exactly-once guarantee external.

**Acceptance:** RT15 crash after accept; no blind duplicate; recheck optout before send.

**Status:** PARTIAL. Vendor capability unresolved, no worker implementation.


### X21 — SAAS

Investor pool version cap, closed period eligibility, payout liability; subscription trial/active/grace/read-only/cancel server entitlement, read/export retained; separate billing; minimal PA in F0 with JIT scope; AI aggregate read-only, no PII, DPA/retention gate.

**Acceptance:** RT17 expired grant denied; RT18 prompt injection cannot access B; downgrade excess blocked.

**Status:** PARTIAL. Investor contract, subscription commercial pricing, AI vendor need approval.


### X22 — UX-01

Mobile-first 360–430, desktop≥1024, sidebar role-filter; core wireflow §3, labels and keyboard order, input error focus/aria-live, no color-only state, 44px controls, confirmation sensitive with amount+entity, loading/empty/error/disabled/offline states. UI exact layout prototypes per screen still pending.

**Acceptance:** Operator pilot 20 simple orders across ≥5 users, ≥95%≤60s; keyboard/screen reader test.

**Status:** PARTIAL. No full visual wireframes and actual accessibility/usability test.


### X23 — GATE-01

Decision register owners and blocking phase; no P0 waiver, no P1 blocking waiver; change controlled with impact and re-audit. Proposed defaults not approved; all relevant decisions need signed owner/finance/legal/vendor acceptance before activation.

**Acceptance:** Approval log checked before gate; default unresolved decisions feature disabled.

**Status:** DESIGN. Decision register exists; approval remains external and blocking where needed.


### X24 — IOT-SAFE

Machine/session/program/payment binding, reserve TTL, start only verified paid exact and safe state, STOP_PENDING, ack command/epoch signed, UNKNOWN quarantines, hardware interlock and independent E-stop, no remote bypass. Vendor acceptance in lab/pilot before enable.

**Acceptance:** RT16 late callback, stale ack, power/network loss; manual safe shutdown per vendor; no real machine test.

**Status:** PARTIAL. Vendor/hardware selection and safety verification not available.


### X25 — SLO

Availability monthly good/eligible requests or time-probe defined 99.9%, p95 API read500ms/create1500ms, separate external provider SLI, no hidden downtime exclusion, error budget review monthly; 20 simple transactions 5 operators, ≥19 within60s, use staging seed. Target not guaranteed SLA.

**Acceptance:** Measure timestamps, actual success/latency, error budget; zero runtime results claimed.

**Status:** DESIGN. Measurement criteria defined; production validation future.


### G01 — FIN-04

IN SCOPE F2: batch billing wrapper groups existing invoice IDs for same customer; no duplicate AR; statement and partial allocation explicit oldest due default. Batch status DRAFT/SENT/PARTIAL/PAID/CANCELLED derives invoices.

**Acceptance:** Two invoices 40k+60k, receipt60k alloc40k+20k, balance40k.

**Status:** DESIGN. Implemented in spec as FIN-04 subflow; owner acceptance pending.


### G02 — COM-04

IN SCOPE F4: terminal EDC registration merchant/outlet, reference/evidence, status submitted/verified/rejected, settlement item and fee/net reconcile. No raw card number/CVV. Manual verified EDC if provider supports.

**Acceptance:** Duplicate reference same terminal rejected; settlement matched only once.

**Status:** PARTIAL. EDC provider contract pending.


### G03 — POS-02/INV

IN SCOPE F3: order line RETAIL vs SERVICE exclusive; stock reserve/issue on completed sale, retail revenue at delivery and COGS, refund returns restock only QC accepted. F1 reject retail product feature disabled. Mixed basket remains feature-disabled until per-line recognition and allocation approved; retail-only checkout may be validated first.

**Acceptance:** Retail-only checkout has no production task and inventory decreases once; mixed basket rejected until gate.

**Status:** PARTIAL. Stock and retail policy in spec; mixed basket recognition and per-line allocations require finance review.


### G04 — CUS-04

IN SCOPE F3: deposit package paid principal + bonus lot, paid principal no expiry default, bonus expiry days; topup verified, principal refund approval, bonus nonwithdrawable, reminder scheduled before expiry opt-in. No third-party e-money issuer; closed loop own services only pending legal.

**Acceptance:** Topup100k bonus10k; principal refundable max remaining paid; expiry only bonus.

**Status:** PARTIAL. Legal/payment regulatory and liability review needed.


### G05 — FIN-02

IN SCOPE F2: equity CAPITAL/PRIVE events, cash request via transfer workflow REQUESTED/APPROVED/DISPATCHED/RECEIVED. Capital credits equity, prive debits owner withdrawal equity; no expenses classification.

**Acceptance:** Capital100k raises cash/equity, prive30k reduces; transfer transit not revenue.

**Status:** DESIGN. Owner/accountant confirm COA.


### G06 — MKT-01

IN SCOPE F3: typed accumulation across recognized invoices in window, target scope, threshold, reward cap, version; reversal event on credit, deterministic stacking disabled default.

**Acceptance:** Threshold100k across two invoices, credit reduces accrual, no repeat reward.

**Status:** DESIGN. Rules defined; typed advanced schema still needs validation.


### G07 — HR-03/05

IN SCOPE F3: separate SALES and PIECEWORK source events, version rates, eligible QC and revenue events, reverse corrections. Deductions/fines disabled until HR/legal approval.

**Acceptance:** Sales and production each unique, rework not paid twice unless explicit policy.

**Status:** PARTIAL. Payroll law and commission scheme approval required.


### G08 — SET-06/SAA-04

DIFFERENTIATION: branded configurable prefix with unique outlet/day counter; premium custom-number sales excluded. Outlet feature activation through entitlement plan, no proprietary mechanism copied.

**Acceptance:** Feature not entitled returns 403, historical number immutable.

**Status:** DESIGN. Proposed scope decision not yet approved.


### G09 — SAA-04

DIFFERENTIATION: flat per outlet monthly subscription; no Mcoin clone. Usage metrics only for fair limits, no per-nota debit. Pricing amounts not set.

**Acceptance:** Invoice monthly flat, order creation not coin deduction.

**Status:** DESIGN. Commercial model needs product owner decision.


### G10 — COM-04

CONDITIONAL F4: withdrawal requests if payment vendor holds merchant balance. Verified balance, approval, provider request id, pending/success/fail, bank reconcile; if direct settlement vendor, feature off.

**Acceptance:** Withdrawal retry same client ID one provider request; unavailable feature denied.

**Status:** PARTIAL. Vendor determines necessity and contract.


### G11 — POS-07/COM-05

IN SCOPE F1 browser print+label QR and F4 thermal/WA+EDC evidence. SMS explicitly not MVP, conditional future provider. Label minimal order ref/package code/outlet; no PII except approved necessary.

**Acceptance:** Print label no new order, EDC evidence protected, SMS disabled.

**Status:** DESIGN. SMS deferral and printer formats require confirmation/pilot.


### G12 — SAA

OUT OF SCOPE: affiliate SaaS platform distinct from customer referral; keep referral F3 only. Do not create affiliate commissions without product/legal scope.

**Acceptance:** No affiliate entry/endpoint exposed; referral works only customer promotion.

**Status:** DESIGN. Explicit proposed exclusion; owner approval pending.


### G13 — POS-05/FIN-04

IN SCOPE F2: credit handover approved, statement and pay multiple existing invoices during next POS; allocation explicit or oldest due, no duplicate new sales.

**Acceptance:** Customer pays old20k and new30k in one payment50k, two allocations.

**Status:** DESIGN. Multi-invoice design included; operational approval limits pending.


### G14 — DEC-14

DEFERRED / UNVERIFIED: "laundry digital" tutorial title only; do not invent workflow. Verify using authorized Smartlink trial/operator interview, classify need before F5 decision. Not counted parity pass.

**Acceptance:** Document actual feature evidence and owner accept/include/exclude; until then no parity claim.

**Status:** OPEN. No account/trial feature validation.


# 11. Kamus entitas dan relasi

File Kamus_Data_v2.csv adalah kamus kolom lengkap kandidat; Relasi_Database_v2.csv memuat FK eksplisit. Catatan invariant di bawah tidak semuanya tercakup SQL; aggregate/service guards wajib dibuat sebelum migrasi produksi.


| Table | Domain fields (type codes) | Unique candidate | Invariant |
| --- | --- | --- | --- |
| businesses | name:s,address:s,timezone:s,currency:s,status:s,bootstrap_client_id:u,bootstrap_actor_id:@profiles | bootstrap_actor_id+bootstrap_client_id | currency IDR immutable; status ACTIVE/SUSPENDED/CLOSED |
| profiles | name:s,phone:s?,verified_at:t? |   | id references auth.users in deployment |
| platform_admins | user_id:@profiles,status:s,mfa_required:b | user_id | separate platform principal |
| policy_consents | user_id:@profiles,policy_version:s,purpose:s,granted:b,accepted_at:t | user_id+policy_version+purpose | append only |
| session_registry | user_id:@profiles,auth_session_id:u,aal:s,expires_at:t,revoked_at:t?,device_label:s | auth_session_id | check live every request |
| mfa_recovery_codes | user_id:@profiles,code_hash:s,used_at:t?,expires_at:t | code_hash | one-time |
| plans | name:s,active:b,monthly_price:m | name | global catalogue |
| plan_entitlements | plan_id:@plans,feature:s,limit_value:i | plan_id+feature | server gate |
| help_articles | slug:s,locale:s,title:s,body:s,published:b | slug+locale | global read only published |
| business_members | user_id:@profiles,status:s,joined_at:t | user_id | last owner invariant |
| roles | name:s,scope:s,active:b | name | OWNER cannot delegate platform |
| member_roles | member_id:@business_members,role_id:@roles | member_id+role_id | tenant composite FK |
| member_outlets | member_id:@business_members,outlet_id:@outlets | member_id+outlet_id | tenant composite FK |
| permissions | code:s,description:s | code | global action registry |
| role_permissions | role_id:@roles,permission_id:@permissions | role_id+permission_id | only delegated subset |
| invitations | email:s,role_id:@roles,outlet_ids:j,token_hash:s,status:s,expires_at:t,accepted_by:@profiles? | token_hash | token rotation; verify matching email |
| business_setting_versions | key:s,value:j,effective_at:t | key+effective_at | typed version and history |
| outlets | code:s,name:s,type:s,address:s,workshop_id:@outlets?,status:s | code | workshop only; no chain |
| outlet_calendars | outlet_id:@outlets,effective_at:t,weekly_hours:j | outlet_id+effective_at | versioned calendar |
| outlet_calendar_exceptions | calendar_id:@outlet_calendars,date:d,closed:b,hours:j? | calendar_id+date | valid hours |
| service_categories | name:s,active:b | name | archive |
| services | category_id:@service_categories,name:s,unit:s,duration_min:i,min_qty:q,active:b | category_id+name | KG/PCS/PAIR; positive duration/min |
| service_stage_versions | service_id:@services,effective_at:t,qc_checklist:j | service_id+effective_at | immutable version |
| service_stages | stage_version_id:@service_stage_versions,stage:s,seq:i | stage_version_id+seq | positive seq; no cyclic transition |
| service_prices | service_id:@services,outlet_id:@outlets?,amount:m,effective_from:t,effective_to:t?,rounding_step:q? |   | exclude interval overlap (including null outlet) |
| perfumes | name:s,active:b | name | archive |
| racks | outlet_id:@outlets,code:s,capacity:i,active:b | outlet_id+code | positive capacity; occupancy guard |
| customers | name:s,phone:s?,address:s?,status:s |   | phone indexed; shared allowed explicit reason |
| customer_tags | name:s | name | unique tenant tag |
| customer_tag_links | customer_id:@customers,tag_id:@customer_tags | customer_id+tag_id | junction |
| customer_preferences | customer_id:@customers,preferences:j | customer_id | allowlisted keys |
| consent_events | customer_id:@customers,channel:s,purpose:s,policy_version:s,granted:b,event_at:t,evidence_file_id:@files? |   | append only; current latest event |
| customer_aliases | source_id:@customers,target_id:@customers,reason:s | source_id | no cycles, no financial merge active |
| quotes | outlet_id:@outlets,customer_id:@customers?,items_snapshot:j,rule_snapshot:j,total:m,expires_at:t,consumed_at:t?,payload_hash:s,price_version_hash:s |   | immutable pricing; consume once |
| orders | outlet_id:@outlets,release_outlet_id:@outlets,customer_id:@customers?,quote_id:@quotes,client_order_id:u,payload_hash:s,number:s,status:s,subtotal:m,discount:m,tax:m,delivery_fee:m,total:m,notes:s?,due_at:t,original_due_at:t,business_date:d,timezone:s,rule_snapshot:j,ready_at:t?,handed_at:t?,recognized_at:t? | client_order_id;outlet_id+number;quote_id | total=subtotal-discount+tax+delivery_fee; no hard delete |
| order_items | order_id:@orders,line_no:i,kind:s,service_id:@services?,product_id:@products?,qty:q,billable_qty:q,unit_price:m,discount:m,tax:m,line_total:m,service_snapshot:j,stage_version_id:@service_stage_versions?,perfume_id:@perfumes? | order_id+line_no | exactly one service/product; qty>0, snapshot immutable |
| order_counters | outlet_id:@outlets,counter_date:d,last_number:i | outlet_id+counter_date | lock sequence |
| order_status_history | order_id:@orders,from_status:s?,to_status:s,actor_id:@profiles?,reason:s?,event_at:t |   | append only |
| order_adjustments | order_id:@orders,amount_delta:z,reason:s,approval_id:@approval_requests?,snapshot:j |   | append only |
| adjustment_lines | adjustment_id:@order_adjustments,item_id:@order_items,before_value:j,after_value:j,amount_delta:z | adjustment_id+item_id | same parent order |
| invoices | order_id:@orders?,machine_session_id:@machine_sessions?,customer_id:@customers?,gross:m,recognized_at:t?,due_date:d?,status:s,debit_adjustment_total:m | order_id;machine_session_id | one invoice source; credits separate |
| credit_notes | invoice_id:@invoices,amount:m,reason:s,approval_id:@approval_requests?,event_key:u,issued_at:t | event_key | credit cap and posting lock |
| debit_notes | invoice_id:@invoices,amount:m,reason:s,approval_id:@approval_requests,event_key:u,issued_at:t | event_key | positive adjustment event, no overwrite gross |
| write_offs | invoice_id:@invoices,amount:m,reason:s,approval_id:@approval_requests,event_key:u | event_key | not cash refund |
| receivables | invoice_id:@invoices,due_date:d,status:s | invoice_id | derived view/cache; no independent balance |
| billing_batches | customer_id:@customers,number:s,due_date:d,status:s | number | presentation only |
| billing_batch_items | batch_id:@billing_batches,invoice_id:@invoices | batch_id+invoice_id | same customer |
| payment_methods | name:s,type:s,active:b | name | type CASH/BANK/QRIS/EDC/WALLET/COD |
| payment_method_versions | method_id:@payment_methods,account_id:@accounts,effective_at:t | method_id+effective_at | account type whitelist |
| payments | method_version_id:@payment_method_versions,client_payment_id:u,merchant_id:@merchant_accounts?,provider_ref:s?,amount:m,tendered:m?,change:m?,status:s,cash_session_id:@cash_sessions?,captured_at:t?,event_key:u | client_payment_id;merchant_id+provider_ref;event_key | cash applied and change exact; captured immutable |
| payment_allocations | payment_id:@payments,invoice_id:@invoices,amount:m,event_key:u,customer_id:@customers? | event_key | positive; lock payment+invoice; reversal events |
| payment_allocation_reversals | allocation_id:@payment_allocations,refund_id:@refunds?,credit_note_id:@credit_notes?,amount:m,event_key:u | event_key | exactly one reason; cap original allocation; credit reversal moves excess to liability before refund |
| payment_intents | invoice_id:@invoices,method_id:@payment_methods,merchant_id:@merchant_accounts,external_id:s?,client_id:u,amount:m,status:s,expires_at:t | client_id;merchant_id+external_id | late verified capture allowed; do not trust client |
| refund_obligations | invoice_id:@invoices?,payment_id:@payments,credit_note_id:@credit_notes?,amount:m,status:s,reason:s,event_key:u | event_key | unallocated overpay/credit liability |
| refunds | payment_id:@payments,obligation_id:@refund_obligations?,credit_note_id:@credit_notes?,client_id:u,amount:m,kind:s,status:s,reason:s,approval_id:@approval_requests,provider_ref:s?,cash_session_id:@cash_sessions? | client_id | reserved cap includes processing and confirmed |
| memberships | name:s,active:b | name | master |
| membership_versions | membership_id:@memberships,price:m,duration_days:i,discount_bp:i,effective_at:t | membership_id+effective_at | immutable |
| customer_memberships | customer_id:@customers,membership_version_id:@membership_versions,payment_id:@payments,starts_at:t,ends_at:t,status:s | payment_id | no effective overlap for same package |
| wallets | customer_id:@customers,status:s | customer_id | lock on spend |
| wallet_lots | wallet_id:@wallets,source_payment_id:@payments?,kind:s,original_amount:m,expires_at:t?,source_event_key:u | source_event_key | PAID/BONUS; paid nonexpiring default |
| wallet_transactions | wallet_id:@wallets,delta:z,type:s,event_key:u,source_payment_id:@payments?,order_id:@orders? | event_key | append ledger |
| wallet_allocations | lot_id:@wallet_lots,transaction_id:@wallet_transactions,amount:m | lot_id+transaction_id | sum cap |
| wallet_reservations | wallet_id:@wallets,amount:m,status:s,client_id:u,approval_id:@approval_requests | client_id | reserve withdrawal |
| deposit_packages | name:s,paid_amount:m,bonus_amount:m,bonus_expiry_days:i,active:b | name | paid liability; bonus nonwithdrawable |
| production_tasks | order_item_id:@order_items,workshop_id:@outlets,stage:s,seq:i,attempt:i,assigned_employee_id:@employees?,status:s,priority:i,started_at:t?,completed_at:t? | order_item_id+seq+attempt | atomic claim; predecessor gate |
| production_logs | task_id:@production_tasks,event:s,actor_id:@profiles,detail:j,event_at:t,event_key:u | event_key | append only |
| task_intervals | task_id:@production_tasks,started_at:t,ended_at:t? |   | one running interval per task |
| production_measurements | task_id:@production_tasks,measured_qty:q,unit:s,event_at:t |   | no bill price mutation |
| qc_results | task_id:@production_tasks,result:s,reason:s?,checklist_snapshot:j,event_key:u | event_key | PASS mandatory checks |
| qc_check_results | qc_id:@qc_results,check_code:s,passed:b,notes:s?,file_id:@files? | qc_id+check_code | snapshot criteria |
| packages | order_id:@orders,code:s,kind:s,current_outlet_id:@outlets?,current_courier_id:@employees?,rack_id:@racks?,status:s | code | kind INTAKE/FINAL; transit location null |
| package_items | package_id:@packages,order_item_id:@order_items,qty:q | package_id+order_item_id | same order; sum by active kind equals qty |
| package_lineage | parent_package_id:@packages,child_package_id:@packages | parent_package_id+child_package_id | no cycle |
| custody_events | package_id:@packages,from_outlet_id:@outlets?,to_outlet_id:@outlets?,from_courier_id:@employees?,to_courier_id:@employees?,event:s,event_key:u,event_at:t | event_key | append; physical truth |
| handovers | order_id:@orders,recipient_name:s,proof_file_id:@files?,approval_id:@approval_requests?,handover_at:t,event_key:u | order_id;event_key | full handover once MVP |
| handover_items | handover_id:@handovers,package_id:@packages | package_id | only final release packages |
| incidents | order_id:@orders,package_id:@packages?,type:s,description:s,status:s,evidence_file_id:@files? |   | blocking custody incident |
| incident_resolutions | incident_id:@incidents,credit_note_id:@credit_notes?,refund_obligation_id:@refund_obligations?,expense_id:@expenses?,approval_id:@approval_requests,disposition:s |   | financial references |
| shipments | origin_id:@outlets,destination_id:@outlets,courier_id:@employees?,status:s |   | origin != destination |
| shipment_items | shipment_id:@shipments,package_id:@packages,status:s,received_at:t? | shipment_id+package_id | one active per package |
| deliveries | order_id:@orders?,customer_id:@customers,courier_id:@employees?,type:s,fee:m,status:s |   | assignment scope |
| delivery_slots | outlet_id:@outlets,starts_at:t,ends_at:t,capacity:i | outlet_id+starts_at | lock reservation |
| delivery_legs | delivery_id:@deliveries,slot_id:@delivery_slots,type:s,address_snapshot:s,status:s | delivery_id+type | pickup/dropoff |
| delivery_events | delivery_id:@deliveries,event:s,actor_id:@profiles,event_at:t,proof_file_id:@files?,reason:s?,event_key:u | event_key | append |
| cod_collections | delivery_id:@deliveries,payment_id:@payments,courier_id:@employees,amount:m,client_id:u | client_id | driver cash asset |
| cod_remittances | courier_id:@employees,receive_account_id:@accounts,amount:m,status:s,client_id:u | client_id | verify receiver |
| cod_remittance_items | remittance_id:@cod_remittances,collection_id:@cod_collections,amount:m | remittance_id+collection_id | cumulative cap |
| accounts | code:s,name:s,type:s,outlet_id:@outlets?,active:b,subtype:s | code | type ASSET/LIABILITY/EQUITY/REVENUE/EXPENSE with subtype metadata |
| accounting_periods | start_date:d,end_date:d,status:s | start_date | nonoverlap; CLOSED immutable except authorized reopen |
| period_closures | period_id:@accounting_periods,revision:i,snapshot_hash:s,approval_id:@approval_requests,closed_at:t | period_id+revision | append |
| journal_entries | period_id:@accounting_periods,entry_no:s,posting_date:d,event_at:t,source_event_key:u,status:s,reversal_of:@journal_entries?,memo:s,currency:s | entry_no;source_event_key;reversal_of | posted immutable and balanced |
| journal_lines | entry_id:@journal_entries,account_id:@accounts,outlet_id:@outlets?,debit:m,credit:m |   | exactly one >0 |
| cash_sessions | outlet_id:@outlets,cashier_id:@profiles,drawer_code:s,source_account_id:@accounts,opening:m,counted:m?,status:s,opened_at:t,closed_at:t? |   | one OPEN per drawer |
| cash_movements | session_id:@cash_sessions,direction:s,amount:m,event_key:u,entry_id:@journal_entries | event_key | lock open shift |
| shift_closures | session_id:@cash_sessions,expected:m,counted:m,variance:z,approval_id:@approval_requests?,closed_at:t | session_id | frozen close snapshot |
| cash_transfers | from_account_id:@accounts,to_account_id:@accounts,amount:m,status:s,approval_id:@approval_requests?,reason:s |   | in-transit ledger |
| equity_events | type:s,account_id:@accounts,amount:m,approval_id:@approval_requests,event_key:u | event_key | capital/prive |
| expenses | outlet_id:@outlets,account_id:@accounts,amount:m,payee:s,expense_date:d,description:s,proof_file_id:@files?,status:s,approval_id:@approval_requests? |   | positive; policy |
| expense_payments | expense_id:@expenses,method_id:@payment_methods,cash_session_id:@cash_sessions?,amount:m,client_id:u | client_id | cumulative cap |
| merchant_accounts | provider:s,merchant_ref:s,status:s,currency:s | provider+merchant_ref | globally unique provider merchant reference enforced |
| settlements | merchant_id:@merchant_accounts,external_id:s,gross:m,fee:m,net:m,settled_at:t,status:s | merchant_id+external_id | gross-fee=net or signed adjustment separate |
| settlement_items | settlement_id:@settlements,payment_id:@payments?,refund_id:@refunds?,gross:z,fee:m,net:z,external_line_id:s,status:s | settlement_id+external_line_id | exactly one link or exception status |
| reconciliations | settlement_id:@settlements,journal_entry_id:@journal_entries?,status:s,detail:j | settlement_id | no blind match |
| edc_terminals | outlet_id:@outlets,merchant_id:@merchant_accounts,terminal_ref:s,active:b | merchant_id+terminal_ref | merchant binding |
| edc_transactions | terminal_id:@edc_terminals,invoice_id:@invoices,payment_id:@payments?,reference:s,amount:m,file_id:@files,status:s | terminal_id+reference | verified before capture |
| merchant_withdrawals | merchant_id:@merchant_accounts,amount:m,status:s,client_id:u,approval_id:@approval_requests | client_id | vendor dependent |
| products | sku:s,name:s,base_unit:s,type:s,min_qty:q,active:b | sku | base unit immutable after use |
| suppliers | name:s,contact:s?,active:b |   | restricted contacts |
| uom_conversions | product_id:@products,unit:s,numerator:i,denominator:i,effective_at:t | product_id+unit+effective_at | positive rational |
| supplier_products | supplier_id:@suppliers,product_id:@products,supplier_sku:s | supplier_id+product_id | link |
| stock_locations | outlet_id:@outlets?,transfer_id:@stock_transfers?,type:s |   | physical or transit |
| stock_balances | product_id:@products,location_id:@stock_locations,qty:q,value:m,last_seq:i | product_id+location_id | nonnegative; cache derived |
| stock_movements | product_id:@products,location_id:@stock_locations,qty_delta:y,value_delta:z,source_event_key:u,ledger_seq:i,type:s | source_event_key;product_id+location_id+ledger_seq | append only |
| stock_return_allocations | original_movement_id:@stock_movements,return_movement_id:@stock_movements,qty:q,value:m | return_movement_id | return cap |
| purchase_orders | supplier_id:@suppliers,outlet_id:@outlets,status:s |   | lifecycle |
| purchase_items | purchase_id:@purchase_orders,product_id:@products,qty:q,unit_cost:m,tax:m |   | positive qty |
| purchase_receipts | purchase_item_id:@purchase_items,qty:q,cost:m,received_at:t,client_line_id:u | client_line_id | sum<=ordered |
| supplier_invoices | purchase_id:@purchase_orders,reference:s,amount:m,due_date:d,status:s | purchase_id+reference | payable reconcile |
| stock_transfers | origin_id:@outlets,destination_id:@outlets,status:s |   | distinct locations |
| stock_transfer_items | transfer_id:@stock_transfers,product_id:@products,qty:q | transfer_id+product_id | positive |
| stock_transfer_events | transfer_item_id:@stock_transfer_items,event:s,qty:q,value:m,event_key:u | event_key | receive<=ship |
| stock_counts | outlet_id:@outlets,status:s,snapshot_at:t |   | lock or stale count |
| stock_count_items | count_id:@stock_counts,product_id:@products,expected:q,counted:q?,cutoff_seq:i | count_id+product_id | blind count |
| employees | user_id:@profiles?,name:s,phone:s?,role_label:s,active:b | user_id | nullable login |
| employee_assignments | employee_id:@employees,outlet_id:@outlets,starts_at:t,ends_at:t? | employee_id+outlet_id+starts_at | effective scope |
| work_shifts | outlet_id:@outlets,starts_at:t,ends_at:t |   | end>start |
| attendances | employee_id:@employees,shift_id:@work_shifts,check_in:t,check_out:t?,status:s | employee_id+shift_id | out>=in |
| attendance_corrections | attendance_id:@attendances,check_in:t,check_out:t?,reason:s,approval_id:@approval_requests |   | append adjustment |
| pay_rules | employee_id:@employees?,outlet_id:@outlets?,role_label:s?,scope:s,starts_at:t,ends_at:t?,base:m,sales_bp:i,piece_rate:m |   | precedence no overlap same scope |
| commission_events | employee_id:@employees,pay_rule_id:@pay_rules,invoice_id:@invoices?,task_id:@production_tasks?,basis:m,amount:m,event_key:u,eligibility_key:s | event_key;eligibility_key | unique logical eligibility; reversal |
| employee_loans | employee_id:@employees,principal:m,status:s,approval_id:@approval_requests? |   | legal review |
| employee_loan_schedules | loan_id:@employee_loans,installment_no:i,due_date:d,amount:m | loan_id+installment_no | sum principal |
| employee_loan_movements | loan_id:@employee_loans,delta:z,event_key:u | event_key | cap outstanding |
| payrolls | period_start:d,period_end:d,status:s | period_start+period_end | non-overlap final |
| payroll_items | payroll_id:@payrolls,employee_id:@employees,gross:m,deductions:m,net:m | payroll_id+employee_id | net=gross-deductions |
| payroll_components | payroll_item_id:@payroll_items,type:s,amount:z,commission_event_id:@commission_events?,event_key:u | event_key;commission_event_id | one commission consumed |
| payroll_payouts | payroll_item_id:@payroll_items,amount:m,client_line_id:u | client_line_id | cap net |
| promotions | name:s,active:b | name | master |
| promotion_versions | promotion_id:@promotions,rule:j,starts_at:t,ends_at:t | promotion_id+starts_at | typed rule |
| promo_accruals | promotion_version_id:@promotion_versions,customer_id:@customers,invoice_id:@invoices,delta:z,event_key:u | event_key | reversible window |
| vouchers | code:s,promotion_id:@promotions,quota:i,per_customer_cap:i,ends_at:t,active:b | code | atomic quota |
| voucher_redemptions | voucher_id:@vouchers,customer_id:@customers,order_id:@orders,status:s,expires_at:t? | voucher_id+order_id | release once |
| referrals | referrer_id:@customers,token_hash:s,active:b | token_hash | non-self |
| referral_attributions | referral_id:@referrals,customer_id:@customers,invoice_id:@invoices?,status:s | customer_id | first conversion |
| loyalty_rules | version_no:i,rule:j,effective_at:t | version_no | typed policy |
| loyalty_lots | customer_id:@customers,original_points:i,expires_at:t,event_key:u | event_key | expiry allocation |
| loyalty_transactions | customer_id:@customers,delta:i,type:s,event_key:u | event_key | append; debt separate derived |
| loyalty_allocations | lot_id:@loyalty_lots,transaction_id:@loyalty_transactions,points:i | lot_id+transaction_id | cap lot |
| segments | name:s,filters:j | name | typed allowlist |
| campaigns | segment_id:@segments,template_id:@notification_templates,schedule_at:t,status:s |   | lifecycle |
| campaign_recipients | campaign_id:@campaigns,customer_id:@customers,status:s,event_key:u | campaign_id+customer_id;event_key | check consent at send |
| notification_templates | event:s,language:s,active:b | event+language | master |
| notification_template_versions | template_id:@notification_templates,body:s,variables:j,provider_template_id:s?,status:s |   | version immutable |
| notification_logs | event_id:u,channel:s,recipient_ref:s,template_version_id:@notification_template_versions?,status:s,provider_message_id:s?,attempts:i | event_id+channel+recipient_ref+template_version_id | null-safe dedup required |
| provider_delivery_attempts | notification_id:@notification_logs,attempt_no:i,status:s,provider_ref:s?,started_at:t | notification_id+attempt_no | UNKNOWN after crash |
| integrations | merchant_id:@merchant_accounts?,provider:s,type:s,status:s |   | no raw secret |
| integration_versions | integration_id:@integrations,secret_ref:s,active_from:t,revoked_at:t? | integration_id+active_from | vault only |
| outbox_events | event_key:u,event_type:s,entity_id:u,payload:j,status:s,attempts:i,lease_until:t?,next_attempt_at:t,lease_owner:s? | event_key | lease worker; payload redacted |
| webhook_events | merchant_id:@merchant_accounts?,provider:s,event_id:s,payload_hash:s,payload:j,status:s,received_at:t | provider+merchant_id+event_id | null-safe dedup; verified first |
| devices | outlet_id:@outlets,user_id:@profiles,type:s,profile:j,status:s |   | local capability |
| print_jobs | order_id:@orders?,package_id:@packages?,shipment_id:@shipments?,revision:i?,device_id:@devices?,format:s,status:s |   | one source; no financial mutation |
| print_attempts | job_id:@print_jobs,attempt_no:i,status:s,started_at:t | job_id+attempt_no | unknown allowed |
| receipt_revisions | order_id:@orders,revision:i,snapshot:j | order_id+revision | immutable |
| machines | outlet_id:@outlets,code:s,type:s,device_id:s,status:s | code;device_id | globally unique device id in vendor namespace |
| machine_programs | machine_id:@machines,name:s,duration_min:i,price:m,effective_at:t | machine_id+name+effective_at | snapshot price |
| machine_device_epochs | machine_id:@machines,epoch:u,credential_ref:s,revoked_at:t? | machine_id+epoch | authenticated boot |
| machine_sessions | machine_id:@machines,program_id:@machine_programs,client_id:u,status:s,price:m,expires_at:t,started_at:t?,ended_at:t?,invoice_id:@invoices? | client_id | one active slot incl UNKNOWN |
| machine_commands | session_id:@machine_sessions,device_epoch_id:@machine_device_epochs,command_id:u,type:s,status:s,deadline_at:t | command_id | ack binding |
| machine_events | session_id:@machine_sessions,device_epoch_id:@machine_device_epochs,seq:i,event:s,event_at:t | device_epoch_id+seq | no rewind |
| investors | user_id:@profiles?,name:s,active:b |   | projection only |
| investment_pools | outlet_id:@outlets,name:s,status:s | outlet_id+name | lock shares |
| investments | investor_id:@investors,pool_id:@investment_pools,amount:m,status:s |   | contract |
| investment_versions | investment_id:@investments,share_bp:i,starts_at:t,ends_at:t? | investment_id+starts_at | sum effective shares<=10000 |
| profit_shares | investment_id:@investments,period_id:@accounting_periods,base:m,share_bp:i,amount:m,status:s | investment_id+period_id | loss carry-forward model |
| profit_share_payouts | share_id:@profit_shares,account_id:@accounts,amount:m,client_id:u | client_id | cap |
| subscriptions | plan_id:@plans,outlet_count:i,status:s,starts_at:t,expires_at:t,grace_until:t? |   | one active lifecycle |
| billing_invoices | subscription_id:@subscriptions,amount:m,status:s,provider_ref:s? | provider_ref | platform billing separate |
| billing_payment_events | billing_invoice_id:@billing_invoices,external_event_id:s,amount:m,status:s | external_event_id | separate provider ledger |
| platform_support_grants | actor_id:@platform_admins,scopes:j,reason:s,expires_at:t,approved_by:@profiles,revoked_at:t? |   | tenant owner consent |
| insight_runs | actor_id:@profiles,query_type:s,scope:j,metrics_version:s,status:s,token_count:i |   | metadata only |
| approval_policies | action:s,rule:j,effective_at:t | action+effective_at | typed, threshold; dual exceptions forbidden |
| approval_requests | entity_type:s,entity_id:u,entity_version:i,action:s,outlet_id:@outlets?,payload:j,payload_hash:s,requester_id:@profiles,approver_id:@profiles?,status:s,expires_at:t,reason:s |   | bind exact command |
| approval_consumptions | approval_id:@approval_requests,event_key:u,consumed_at:t | approval_id;event_key | atomic once |
| audit_logs | actor_id:@profiles?,action:s,entity_type:s,entity_id:u,request_id:s,reason:s?,before_redacted:j?,after_redacted:j?,event_at:t |   | append |
| audit_archive_batches | from_at:t,to_at:t,hash:s,archive_file_id:@files | hash | tamper evidence |
| command_keys | operation:s,client_id:u,payload_hash:s,result_ref:u?,response:j,status:s | operation+client_id | durable; scope recheck |
| idempotency_keys | actor_id:@profiles,operation:s,key:u,payload_hash:s,response:j,expires_at:t | actor_id+operation+key | short retry cache only |
| tracking_tokens | order_id:@orders,token_hash:s,expires_at:t,revoked_at:t? | token_hash | hash not raw |
| tracking_sessions | token_id:@tracking_tokens,session_hash:s,expires_at:t,verified_at:t? | session_hash | short-lived |
| files | owner_id:@profiles,object_key:s,mime:s,size:i,status:s,expires_at:t? | object_key | private staged scan |
| imports | type:s,file_id:@files,status:s,result:j,owner_id:@profiles |   | versioned template |
| import_rows | import_id:@imports,row_no:i,data:j,error:s? | import_id+row_no | preview |
| exports | type:s,filters:j,status:s,file_id:@files?,owner_id:@profiles,expires_at:t? |   | permission recheck |
| privacy_requests | subject_type:s,subject_id:u,type:s,verification_status:s,status:s,resolution:s?,file_id:@files?,resolved_at:t? |   | typed subject check; legal hold |
| privacy_tombstones | subject_type:s,subject_id:u,request_id:@privacy_requests,event_at:t | request_id | replay before restore online |
| legal_holds | subject_type:s,subject_id:u,reason:s,expires_at:t? |   | restricted |
| sync_devices | user_id:@profiles,device_id:u,status:s,last_seen_at:t | user_id+device_id | revocation |
| sync_operations | device_id:@sync_devices,client_op_id:u,payload_hash:s,payload:j,status:s | device_id+client_op_id | draft only |
| support_tickets | requester_id:@profiles,subject:s,status:s |   | tenant |
| support_messages | ticket_id:@support_tickets,actor_id:@profiles,message:s,file_ids:j |   | scoped |
| notifications | user_id:@profiles,event_id:u,read_at:t?,link:s | user_id+event_id | link allowlist |



# 12. QA & Red Team — skenario wajib

Seed: tenant A/B, outlet A1/A2 dan workshop W, kasir A1 dan B1, owner A, production W, courier D1/D2; layanan 7.000/kg, shift kas awal 100.000; test role, device, active/expired provider and version. 267 screen-level scenario IDs (89 acceptance +89 negative+89 validation), 24 regresi v1, 24 Red Team; 39 additional cross/gap acceptance requirements; semua runtime NOT RUN. Test model offline terpisah, bukan bukti aplikasi.


| ID/prioritas | Given/When | Then |
| --- | --- | --- |
| E2E-01 P0 | Kasir A1 login; buat order 3 kg dengan DP 10k; ulang request key sama | Satu nota; total 21k; DP 10k; balance 11k; kas +10k |
| E2E-02 P0 | Order 2 item; satu item QC gagal; coba handover; rework hingga siap | Handover sebelum READY ditolak; READY hanya setelah semua selesai |
| E2E-03 P0 | Order READY belum lunas; coba serahkan; bayar 12k untuk sisa 11k | Tanpa approval ditolak; kembalian 1k; serah sekali; jurnal berimbang |
| E2E-04 P0 | Kasir A1 akses order A2 atau B melalui API langsung; ubah business_id | 403/404; tidak ada data/mutasi; RLS dan log sesuai |
| E2E-05 P0 | Webhook QRIS valid dua kali, satu invalid signature, satu nominal beda | Satu capture; invalid ditolak; mismatch exception; tidak paid sebelum valid |
| E2E-06 P0 | Jurnal debit 10k kredit 9k; posting periode closed | 422; tidak ada jurnal posted; data tetap |
| E2E-07 P0 | Saldo deposit 20k; dua pembayaran bersamaan 15k | Satu berhasil; lainnya ditolak; saldo 5k |
| E2E-08 P1 | Stok 10 unit; dua usage 7 unit simultan | Satu berhasil; saldo 3; ledger konsisten |
| E2E-09 P1 | Offline simpan draft yang sama 3x, ubah tarif sebelum reconnect dan requote online | No final invoice/payment offline; dedup draft, conflict/requote, one order only after online confirmation. |
| E2E-10 P1 | Manifest kirim 3 paket; receive 2; scan salah tenant | PARTIAL; paket ketiga transit; lintas tenant ditolak |
| E2E-11 P1 | Tugas selesai di-retry; voucher kuota 1 dipakai paralel | Komisi unik; satu redemption; tidak duplikasi |
| E2E-12 P1 | Dua reservasi mesin; ack timeout | Satu sesi; tidak RUNNING sebelum ack; exception/refund review |
| SEC-01 | Token dicabut; role diturunkan saat token lama masih aktif | Operasi sensitif ditolak setelah revokasi/role change |
| SEC-02 | Upload MIME palsu, file terlalu besar, URL private tenant lain | 422/403; tidak ada data publik |
| SEC-03 | SQL injection/XSS/CSRF; export CSV formula | Tidak ada eksekusi; escaped; audit |
| SEC-04 | Support PA tanpa grant; grant expired | Data tenant tidak dapat diakses |
| SEC-05 | Token tracking salah/expired/brute-force | 404/429; tidak bocor PII |
| PERF-01 | 50 concurrent user, 100k order, daftar dan transaksi | Target p95 NFR-01; tanpa error data |
| REC-01 | Restore backup ke staging, replay ledger dan rekonsiliasi | RPO/RTO target; saldo dan jumlah order konsisten |
| UX-01 | Operator buat order dan bayar melalui layar 360px | Tidak overflow; 95% ≤60 detik dalam sesi uji |
| UX-02 | Printer putus setelah simpan order; retry | Nota tetap tersimpan; cetak ulang tidak menambah order |
| ACC-01 | Keyboard/screen reader di login, POS, checkout | Fokus dan label benar; error diumumkan |
| OBS-01 | Provider gagal; worker retry hingga dead letter | Alert, trace ID, retry aman dan resolusi manual |
| REG-01 | Deploy migration dengan order lama dan tarif baru | Snapshot lama konsisten; rollback plan diuji |



| Red Team ID | Risk | Refs | Scenario | Expected | Domain |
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



**Definition of done:** per action and field boundary unit/integration/E2E/security test with test fixture, steps, assertions, build hash, actual result and redacted evidence. Semua P0/P1 blocking harus verified; visual/operator and accessibility testing, provider sandbox and restore. Test count bukan bukti coverage runtime.

# 13. Artefak dan persetujuan

File paket: PRD HTML/Markdown, register remediasi 128, traceability, matriks aksi/API/RBAC, kamus data, relasi, matrix deny, OpenAPI candidate, SQL candidate, test catalogue, reference model tests, audit ulang. Baseline sumber: Master_Blueprint_PRD_Laundry_Manager_v1.docx, Register_Temuan_Audit_PRD_v1.csv, Laporan_Audit_PRD_Laundry_v1.md; benchmark Smartlink publik v1 belum diverifikasi melalui akun trial.

Owner: BELUM DISETUJUI · Engineering: BELUM DISETUJUI · QA: BELUM DISETUJUI · Finance/legal/vendor: sesuai gate.
