# PR10 — chạy lại kiểm thử và contract đã sửa

Đợt review30/11, source commit **6da44690ede5ba6b6fc53384e77c63429ed94a93**. [Evidence/suite selection](backend-handover/evidence/PR10_REMEDIATION_20261130.md), [source blobs và kết quả](backend-handover/evidence/PR10_REMEDIATION_RESULTS.json), [disposition cả5PR](backend-handover/evidence/PR_BATCH_20261130.md). Đây là Web Core/local test; không DB chung, mail thật hoặc admission thật.

## Source chuẩn và tương thích

- Hồ sơ User/Profile/audit/PT phone/gender cùng transaction DB. `trainer_details` authoritative khi row đã có; file `.fitcenter/trainer-phones.properties`/`trainer-genders.properties` cũ chỉ được đọc để import cả hai trường ở lần ghi đầu, cùng transaction. Không xóa/di chuyển/ghi đè file cũ; giá trị không hợp lệ cần đối soát trước import. Dừng writer cũ trước rollout, không chạy hai phiên bản ghi hai nguồn. DB thiếu V15 trả503 khi ghi PT details; không fallback ghi file.
- V15 ở `database/profile-rehearsal`, additive (trainer_details/kiosk_trainer_visits/kiosk_scan_requests). Fresh Core dùng V1–V6,V8–V13,V15. Runtime SQL SHA256 V15 `5e29edbe3ede8c96ae4acbbad7cd1f845e16938cd1817f2b0df1867b5e3426a8`, Flyway checksum1486407411. Git text blob dùng LF; `.gitattributes` pin checkout CRLF đúng bytes đã test. Đã kiểm export sạch và JAR13SQL, không V7/V14/callback. V1–V13 không đổi.
- Upgrade13→15 chỉ kiểm trên dữ liệu tổng hợp riêng, giữ exact rows/periods/receipt/snapshots/activation. `targetUpgradeVerified=false`; không tự áp lên DB/demo hiện hữu. V7 cũ vẫn quarantine; [DB01 upgrade](DB01_UPGRADE.md) không bị thay bằng V15.

## Contract nhạy cảm

| Đường | Contract |
|---|---|
| PATCH admin/accounts/{users.id} | ADMIN ACTIVE; email chỉ đổi khi pending activation; invalidate challenge cũ.204 sau commit. Hai trường PT không còn ghi file. |
| DELETE admin/accounts/{users.id} | Chỉ xóa account chưa có FK history;409 giữ nguyên Membership/payment/Booking/Attendance. Avatar/legacy kiosk cleanup sau commit không phải DB transaction; lỗi cần đối chiếu lại, không báo giả204. |
| PUT admin/membership-plans/{id} | ACTIVE ADMIN/ACTIVE plan; input như create; không sửa snapshot kỳ đã trả tiền.200 DTO. |
| DELETE admin/membership-plans/{id} | Khóa plan; đã dùng→INACTIVE/ARCHIVED, chưa dùng→DELETED.200 JSON result, không204. |
| POST kiosk/members/{profileId}/scan | Local test credential/loopback; profile UUID, không users.id. Optional X-Request-Id UUID, giữ một ID/capture; khác payload409 ERR_CHECKIN_REQUEST_REUSED.200 Card với membershipValid false khi bị từ chối. no-store và headers checkedAt/replayed/attendanceCreated/UNVERIFIED_KIOSK. |
| POST profile/password | Member/PT ACTIVE; currentPassword/newPassword;8codepoints–72UTF8bytes;200 CHANGED. CAS hash cũ chống đè reset. Sai current400, giới hạn thử429. |
| auth/password-reset request-otp→verify-otp→password | Member/PT ACTIVE, OTP5phút,5lần thử, resend60giây/5lần giờ, grant5phút/một lần; BCrypt/digest, không plaintext log. State/rate limit trong một process, restart cần xin lại; chưa multi-instance/production recovery. |
| Avatar me/booked-member | Principal ownership, PT chỉ đọc Member đã booking với mình. Upload JPEG/PNG≤5MB/6000px, decode/reencode JPEG loại metadata, UUID path, atomic replace; không client filename. |

Kiosk quyết định/insert cùng transaction: technical request advisory lock → Member → Membership; PT khóa profile. Re-read User/status/paid coverage và Clock sau chờ. Dedupe30phút vẫn kiểm điều kiện; replay không cấp quyền mới từ request đã bị từ chối. F01 dùng cùng MemberAccessPolicy. Kiosk là UNVERIFIED_KIOSK, không F02 attestation/PAD hoặc quyền mở cửa thật. Kiosk/Face mặc định tắt; native kiosk chưa nghiệm thu, Web build không kèm service token.

## Môi trường test riêng PR10

Windows/Docker Desktop Linux/JDK21 đầy đủ/Node/Flutter3.50.1. Chọn thư mục private mới ngoài Git, không copy authority cũ. Ports15451/18096/11045/11046/3010–3012 phải trống; không stop workload khác để lấy port.

```powershell
$jdk = Read-Host 'Complete JDK21 directory'
$private = Join-Path $env:LOCALAPPDATA ('Temp/fitcenter-pr10-' + [guid]::NewGuid().ToString('N'))
$runner = 'backend/scripts/pr10-rehearsal.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner -Action Provision -PrivateDirectory $private -JavaHome $jdk
$id = (Get-Content -Raw "$private/pr10-resource.json" | ConvertFrom-Json).containerId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner -Action Build -PrivateDirectory $private -JavaHome $jdk -ExpectedContainerId $id
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner -Action Test -PrivateDirectory $private -JavaHome $jdk -ExpectedContainerId $id
```

Focused: thêm `-Tests 'Pr10PostgresHttpTest,Pr10MigrationPostgresTest,TrainerLegacyFaultPostgresTest'`. Maven default/full discovery trong runner chỉ bật RUN_PR10_POSTGRES_TESTS; các profile DB lịch sử bị skip phải báo rõ, không gọi full DB regression. Khác port/profile/resource với operator demo.

Cho UI: `-Action PrepareDemo` trên empty DB mới (Admin-only, không ghi đè authority); chạy `-Action Serve -Database Empty` ở terminal riêng. Mail sink:

```powershell
$env:FITCENTER_TEST_SMTP_PORT='11045'
$env:FITCENTER_TEST_MAIL_PORT='11046'
node frontend/account-integration-mail-sink.mjs $private
```

Build Member/PT/Admin bằng `--dart-define=API_BASE_URL=http://127.0.0.1:18096/api/v1 --no-web-resources-cdn`. Không KEEP_SESSION_ON_RELOAD; token chỉ memory. `FITCENTER_WEB_PORT=3010/3011/3012` trong process từng static server `serve-booking-web.mjs member/pt/ad`; CORS đúng3origin đó. Không đổi config máy chung. Native Windows plugin build có thể cần Developer Mode; lượt này chỉ Web, đặt env `FLUTTER_WINDOWS=false` trong process kiểm để không đổi settings máy.

`verify-pr10-integration.mjs PRIVATE_DIRECTORY PLAYWRIGHT_INDEX_PATH` dùng PGPASSWORD app role được giải mã từ private DPAPI trong env, không command line/log. Nó có journal INTENT/ACK, từ chối replay write chưa rõ; form validation/400 phải đối chiếu DB trước retry. `verify-pr12-seed-compat.mjs PRIVATE_DIRECTORY SEED_MODULE_PATH PINNED_SHA256` gọi helper PR12 qua API/mail sink, scope mới. Không chạy lại seed trên operator demo.

Dừng đúng process đã tự khởi động trước `SealCleanup`, rồi `Cleanup` theo ledger UUID/hash và `Stop` container; giữ volume. Runner PR10 không tự scan/xóa DB khác. Current portable [core-readiness](../backend/scripts/core-readiness.ps1) cũng đã kiểm Provision/Build/PrepareDemo/Serve/smoke/Cleanup/Stop với V15. Harness UI PR8 dùng selector cũ phải pin commit lịch sử; không lấy ảnh/kết quả cũ làm evidence PR10.


Dependency candidate **e3373eb36516ca224a73b851272e3fb3bcb08daf** normally merges dataset head0ca348d into PR10; only README/status conflicts resolved, preserving both contents and attribution. Core/Flutter608blobs unchanged from6da4469, PR12 three executable blobs unchanged from0ca348d: **611combined source blobs** verified. Combined Node32guard+15data tests pass, reported as their existing groups, not new extra totals. No main merge; intended order PR12 then PR10.
