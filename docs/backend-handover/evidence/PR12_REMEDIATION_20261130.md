# PR12 remediation - 30/11/2026

Base PR HEAD d7d744b436f9636a2dd6fa2220ba65afdedb39f0; main1e6a8310a208bc5aac9fdc300af78830cda3ae02. Appended helper/docs changes only; no Java/Flutter/SQL/business logic imported from PR10. Existing review/status files in this worktree remain outside this commit.

- Original 13 Node tests rerun and passed. After explicit V15 inventory compatibility tests: **15 passed, 0 failed/cancelled/skipped**. No automatic acceptance of SQL discovered on disk.
- Frozen inventory passes on current PR12 (12 migrations). Forward compatibility accepts only the reviewed exact V15 path/SHA256 in the tracked inventory after PR10; old V1?V13 bytes remain unchanged.
- Wrapper trims the encrypted DPAPI file's outer newline before decoding, without printing credentials or overwriting authority.
- Real API/PostgreSQL/mail-sink compatibility against repaired PR10 executable ran on a **new owned test resource**, loopback15451/backend18096/SMTP11045; no operator demo data/credentials copied or reseeded. Seed source SHA256 `95f7cf1acb00bc2db4a09d3b4f5677f4668c68740e3720eda66e51fd1918218c`.
- Result: 20 PT, 50 Members, 3 plans, 50 counter Memberships,120 slots,30 CONFIRMED/10 CANCELLED bookings,9 renewal transactions,55 paid periods. All 70 accounts created/activated through real API/mail sink. 1206 HTTP requests include login/readback; **they are not 1206 tests**.
- COMPLETE replay performed reads/login only. Exact DB counts for payment/booking/paid-period rows unchanged; policy preserved. FAILED/CANCELLED did not add paid periods. New private ledger records exact owned UUIDs; cleanup is handled by the PR10 test resource's sealed UUID/hash ledger, not the operator/demo runner.

Commands: `node --test backend/scripts/seed-demo-data.test.mjs`; `node backend/scripts/core-demo-inventory.mjs`; PR10 `frontend/verify-pr12-seed-compat.mjs PRIVATE_DIRECTORY SEED_MODULE_PATH PINNED_SHA256` after its guarded setup. Authentication/data journals/raw logs stay private. No real email/payment, model/camera, full Backend or CI-pass claim.

GitHub main is protected. At review, required-status-check projection is off/empty and reviews are empty; merge state is BLOCKED. Classic protection/review requirements API is403 for the connector, gh has no available authorized setup, browser inspection could not obtain tool access. Do not infer approval count, bypass protections or merge as admin while blocked. Final published HEAD/condition must be reread before merge.
