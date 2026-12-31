# Smart Laundry — Firebase RTDB workflow rules staging

Status: **CANDIDATE / NO DEPLOY / NO-GO UNTIL VERIFIED**. Do not publish automatically.

## Sources

- `rules-baseline-20261231.json`: snapshot of 31 December 2026 Rules supplied by project owner. Preserve unchanged as the rollback reference.
- `database.rules.json`: proposed next Rules, based on the snapshot with service-specific workflow validation.
- `../preview/firebase/app.js`: 18 service stage definitions.
- `../preview/firebase/firebase.js`: adds `workWash`, `workDry`, `workIron` to each saved order (including older orders on their next write).
- `../test/firebase-rules.test.mjs`: isolated emulator tests. Never points at the real Firebase project.

## Why there are per-order workflow flags

RTDB Security Rules cannot iterate a dynamic list of items. The candidate rules
recompute the required stages using the first **12** immutable line items. The
browser supplies flags; the database checks each flag against the services
in the immutable order before accepting status transitions. Unknown historical
service names conservatively use wash + dry + iron.

Rules enforce existing order-history and payment index preservation for the first
**20** indexed entries and require one new matching history entry when status
changes. Limits must be checked against real legacy order data before any publish;
orders outside them must be migrated through a separately reviewed plan.

## Test command (only the local emulator)

```sh
npm install --no-audit --no-fund
npm run test:logic
npm run test:rules:emulator
```

Runs under GitHub Actions in a disposable environment using Java 25, Node 22,
Firebase CLI 16.0.1, Firebase JS SDK 13.5.1 and rules-unit-testing 6.0.0.
All credentials are mocked; no deploy or connection to production is needed.

## Safe promotion sequence

1. Review and pass the emulator workflow on this branch; confirm attempts to skip
   required stages fail and all 18 valid flows pass. Also test mixed services,
   bad auth, forged flags, missing history and deletion of payment entries.
2. **Before any production changes**, back up transaction data and record the
   currently published Rules version from Firebase Console. Compare baseline
   snapshot with live Rules again to detect drift.
3. Check current production data for orders with >12 lines, >20 history entries
   or >20 payment entries. Reconcile/migrate before publishing; do not bypass
   rules just to make a legacy record pass.
4. Deploy the updated `firebase.js` bridge on GitHub Pages **while the
   workflow gate remains false**. Old Rules accept these additional flags.
5. Publish the tested `firebase/database.rules.json` via Firebase Console
   (Rules tab) or authenticated Firebase CLI **only after explicit review**.
   Keep the previous Rules available for immediate rollback.
6. On a controlled **test-only order**, verify owner/staff access, 18 service
   transitions and mixed-service stage skipping on the actual Firebase
   backend. Do not modify historical customer invoices for testing.
7. Only once the live server rules pass all checks, change the frontend
   `SMART_LAUNDRY_WORKFLOW_RULES_READY` guard to true in a **separate** PR.
   Without this final step, UI remains fail-closed for stage skips.

## Security limitations / open gates

- Existing browser-authored payments still lack server-side summation and
  durable append-only backend ledger. This workflow PR is **not** the payment
  ledger security fix and must not be represented as production-ready.
- Realtime Database Rules do not enforce an activity event on every order
  mutation or cryptographically attest payment timestamps.
- The flags are calculated from immutable item names. Revisions to the
  master service catalog do not retroactively rename existing invoice items.
- Multi-service orders are treated as the union of all stages (no stage skipped
  if any line requires it), matching the application Build 4 logic.
- A green emulator run is **not** evidence that a production Rules deployment
  occurred. The git branch and public web deployment are separate from the
  active Firebase Rules version.

**Rollback:** restore the exact previously published rules version in the
Firebase console; retain the frontend gate as false until rollback has been
confirmed. Never delete or reset live data to debug rule failures.
