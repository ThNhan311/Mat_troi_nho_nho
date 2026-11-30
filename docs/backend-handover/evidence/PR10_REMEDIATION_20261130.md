# PR10 remediation — 30/11/2026

Source commit **6da44690ede5ba6b6fc53384e77c63429ed94a93**, input4d4a35a0f23a8e511f9b2e5227ca79d093e275ef; main1e6a8310a208bc5aac9fdc300af78830cda3ae02. Tests ran in that uncommitted repair worktree, then unchanged executable was committed. [Source Git blobs/raw working hashes, suites, SQL](PR10_REMEDIATION_RESULTS.json), [contract/rerun](../../PR10_REMEDIATION.md). Docs-only follow-up commits do not require rerunning unchanged executable.

## Findings closed

1. Reproduced old gender-file/phone-failure and deferred-commit failure with real PostgreSQL: DB rolled back, legacy files+memory remained changed. Frozen old implementation stays only in test source. New DB-backed details rollback both fields/name/audit; injected second-write/deferred-commit failures, retry and concurrent full-pair updates pass. Legacy file bytes remain read-only; no filesystem transaction claim.
2. Kiosk snapshot gap replaced by one transaction and shared F01 entitlement policy. HTTP/PG tests change account/status/paid period while request demonstrably waits in pg_stat_activity. Decision Clock after wait crosses inclusive Vietnam expiry correctly. Concurrent scans create one attendance, exact30minute boundary works, replay rechecks, different-profile ID conflict409; injected ledger failure rolls attendance back. PT visits/request IDs now DB rows. No liveness/admission claim.
3. Password change compare-and-set prevents stale change overwriting committed reset. Real HTTP/PG lock race returns409; new hash retained.
4. Current fresh cleanup knows V15 PK/FK dependency order and plan audit ownership. Pin correct SQL checkout bytes; no edits to published V1–V13. No new unique plan name or business state.

## Tests actually run

| Group | Result | Limits |
|---|---|---|
| Maven final discovery | **503passed,0failed/errors,288skipped;60XML suites** |28 PostgreSQL tests are inside503, not added.288 opt-in historical-profile cases not selected. Not a full all-profile DB regression. |
| New real PostgreSQL |24 HTTP/writer/race tests +2 migration +2 legacy fault reproductions |Synthetic private DB pair only. Focused executions are subsets. |
| Flutter Member/PT/Admin/kiosk |116/76/165/20passed,0failed/skipped |Analyze4apps pass with nonfatal infos; Web builds4apps pass. Native/camera not run. |
| Python Face existing tests |101passed |Service protocol/Core client/generated capture/evaluation tooling; no accuracy/model inference/camera/PAD. |
| Node resource guard |32passed |Exact ID/context/image/namespace/role resource boundaries; no status fabrication. |
| PR12 Node |15passed |Original13 retained +2 pinning tests; separate data PR. |
| UI/HTTP/DB |PASS,10 final-attempt UI assertions,8 final-attempt HTTP checks,3 DB checks |Resumed exact journal: earlier acknowledged creations not replayed or counted again. Lifecycle actions were HTTP; original UI login3roles/plan creation/PT edit/M04/reload/simulator readback were clicked. No claim every action was clicked. |
| PR12 real compatibility |COMPLETE;1206HTTP requests incl logins/readbacks |70accounts/50Membership/120slots/40Booking/9renewals/55periods; COMPLETE replay read-only, policy unchanged. Requests are not tests. |
| Current portable Core |Provision/Build/PrepareDemo/Serve/smoke/Cleanup/Stop pass |Fresh new credentials/resources,8smoke checks and12cleanup checks. Cache used, not cold install. |

Migration tests: fresh13SQL exact1–6,8–13,15; synthetic older13→15 retains all captured rows including periods/COUNTER receipt/snapshot/activation/attendance. No V7/V14/callback, out-of-order/history edits/clean/repair. V15 runtime SHA2565e29edbe3ede8c96ae4acbbad7cd1f845e16938cd1817f2b0df1867b5e3426a8, checksum1486407411; clean index export matches JAR bytes. `targetUpgradeVerified=false` for real/shared old targets.

Failures corrected during this task: fixture assumed nonexistent payment currency/providerRef, missing JWT/profile guard setup, old local JDK lacked javajpeg, old SDK lacked tracked Flutter workspace files, offline package misses/native symlink requirement, outdated UI selectors/keyboard input, simulator harness amount sent as string. Restored separate official JDK21.0.13.1+2 with checksum; separate complete pinned Flutter3.50.1 SDK/cache, no SDK constraint downgrade/bulk dependency upgrade. Two SDK-required PT/kiosk transitive lock updates included. Production clock unchanged; controlled Clock only test bean.

## Sensitive scope review

- Auth/JWT role comes from current DB ACTIVE user; disabled/deleted tokens rejected. Pending creation cannot log in. Session epoch drops old responses/modal after logout; supported build memory-only, no blind write replay.
- Account delete with payment/Membership history409; unused account deleted. FK also preserves Booking/Attendance. Kiosk visit/request rows use restricting FKs. Post-commit avatar/legacy registry cleanup is explicitly outside DB transaction.
- Plan update/delete tested with audit rollback and real concurrent counter sale: either sale succeeds and plan archives, or deletion wins and sale404 without half Membership/payment. Paid snapshots stay fixed, price0 supported.
- Password OTP limits/expiry/one-use and suspended/pending role checks tested. Reset state and guessing counters are process-local, not multi-node/production recovery; existing JWT revocation semantics are unchanged. Real SMTP delivery not tested/enabled.
- Avatar ownership/RBAC and invalid-image HTTP tested; byte/side caps, re-encode strips metadata, UUID path prevents traversal, atomic rename. No upload-supplied path or publicly served private directory.
- Original UI/theme/navigation preserved. Responsive UI smoke1024×900, browser timezone America/Los_Angeles; no claim desktop/native camera validation. Unavailable backend/Face never becomes successful kiosk admission. Six screenshots are synthetic operational states, no credential/OTP screen.

Images: [Admin plan](pr10-remediation/admin-plan-created.png), [Admin PT account](pr10-remediation/admin-real-accounts.png), [Member Membership](pr10-remediation/member-membership.png), [PT Home](pr10-remediation/pt-original-home.png), [after renewal](pr10-remediation/member-after-renewal.png), [Admin simulator](pr10-remediation/admin-simulator-history.png).

## Cleanup/publication limits

Exact UUID/hash ledger1689rows across10scopes, cleanup twice; outside-ledger row retained, volumes kept. Stopped only owned backend/mail/Web processes and3test containers (PR10 + portable pair); notification_service_app/food_booking_db remained running. No old operator demo reseed, no real email/shared DB, no Face/model/cache overwrite. No dataset/embeddings/weights/private logs/credentials staged. Heuristic secret scan and link/source checks are not CI or a proof of absence of every secret.

GitHub still BLOCKED pending protected-main conditions. Connector has repo push/admin projection but403 reading protection; gh authorized config unavailable, browser tool access timed out. Cannot determine exact approval/rules from current authorized interfaces. Do not bypass or merge as admin while blocked. No after-merge-main smoke because no merge occurred; candidate fresh-resource evidence above is separate.


Dependency candidate **e3373eb36516ca224a73b851272e3fb3bcb08daf** normally merges dataset head0ca348d into PR10; only README/status conflicts resolved, preserving both contents and attribution. Core/Flutter608blobs unchanged from6da4469, PR12 three executable blobs unchanged from0ca348d: **611combined source blobs** verified. Combined Node32guard+15data tests pass, reported as their existing groups, not new extra totals. No main merge; intended order PR12 then PR10.

Clean detached checkout85e3f037678a72f26999306bf1a59c5b2378fa15:611source blobs match, SQL inventory passes, Node32guard/15data groups pass; 1053non-code Markdown relative links resolve. No SDK/build/credential/manifest copied. Old workspace HEADs089b5e2/f0cb793 remain unchanged with Face/cache/research untracked preserved.
