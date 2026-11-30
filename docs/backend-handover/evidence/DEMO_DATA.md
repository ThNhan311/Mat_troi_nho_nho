# Kiểm chứng dữ liệu buổi bảo vệ ngày 29/11/2026

## Bản thay thế PR11 và tên gói ngày 30/11/2026

Theo yêu cầu tiếp theo, đã bỏ nhãn DEMO/mã scope khỏi cả ba tên gói: Khởi động 30 ngày, Đồng hành 90 ngày, Bền bỉ 180 ngày. Bản nguồn thay thế gom đầy đủ bộ seed và sửa tên PT/Member/gói trong nhánh `codex/demo-data-clean-display-names` từ main `1e6a831`, không nhập UI/backend của PR10 vào PR dữ liệu. Người dùng yêu cầu bỏ PR11 cũ; PR11 chỉ đóng sau khi PR mới đã tạo thành công, không xóa lịch sử đóng góp.

Kiểm tra mới: **13 Node tests passed, 0 failed/skipped**, frozen SQL inventory đạt. Hai regression bổ sung kiểm tên gói không có nhãn/scope nhưng giá/thời lượng giữ nguyên và phát hiện nhãn cũ còn nằm trong snapshot kỳ trả tiền. Verify COMPLETE kiểm thêm fullName của tài khoản và planName trả về trong paid periods/payment, không chỉ kiểm UUID/status.

Sửa dữ liệu đang chạy: đổi danh mục thôi chưa đủ vì Membership/read/history dùng snapshot. Đã tạo checkpoint private và dùng một transaction REPEATABLE_READ trên đúng DB fixture có authority/container/role/history đã xác minh. Khóa đúng các bảng bị tác động, kiểm UUID/nguồn tên cũ trước khi đổi. Chỉ sửa name/updated_at của 3 plan và trường tên gói trong 55 paid periods, 9 quotes, 50 initial activation response snapshots, 7 renewal event response snapshots. Snapshot count + hash trên cả 28 bảng được chuẩn hóa bỏ qua đúng các trường tên được phép sửa; các trường còn lại, audit lịch sử và Flyway giữ nguyên. Giá, currency, duration, ngày hiệu lực, amount/status, UUID/FK, provider/receipt, idempotency/fingerprint không đổi. Đây là sửa nhãn của dữ liệu tổng hợp đã seed để trình diễn, không triển khai chức năng sửa lịch sử tài chính hoặc thay quy tắc snapshot thật.

Đã đồng bộ private seed ledger theo đúng tên gói mới; chạy lại helper ở chế độ COMPLETE với backend tích hợp kiểm đủ 20 PT, 50 Member, 50 Membership, 120 slot, 30 Booking CONFIRMED/10 CANCELLED, 9 renewal payments và 55 paid periods. Tên profile/plan/period/payment đều được đọc lại. Không nạp lại dữ liệu, build lại Java/Flutter hoặc reset database trong lượt này; full Backend/GUI/Face không được chạy lại.

SHA256 nguồn cuối của bản thay thế:

- `backend/scripts/seed-demo-data.mjs`: `ed6e4c9521020371d41681334751f42419ad286ff22a4325daf6bde4c3306059`
- `backend/scripts/seed-demo-data.test.mjs`: `a8dd6dad104145084b0bd39c0276363d1506efc6611808bf9b97b98d0cc74f46`

Các phần còn lại bên dưới là lịch sử của những lượt kiểm chứng trước; không cộng số test hoặc gọi lượt seed 29/11 là vừa nạp trong ngày 30/11.

## Cập nhật tên hiển thị ngày 30/11/2026

Generator trước dùng chung công thức sinh tên cho PT/Member nên trùng tên tự nhiên giữa hai vai trò. Đã thay bằng hai danh sách, tổng cộng 70 họ tên khác nhau; loại tên người dùng không muốn và bỏ nhãn DEMO khỏi tên hiển thị. Email tổng hợp, UUID và private registry vẫn xác định fixture; dữ liệu không trở thành dữ liệu người thật chỉ vì bỏ nhãn.

Kiểm tra mới: **11 Node tests passed, 0 failed/skipped**. Bổ sung regression kiểm tên tự nhiên duy nhất trên cả hai vai trò, không chứa tiền tố DEMO, không có tên bị loại, và giữ tên ổn định khi đổi scope email.

Đã cập nhật 20 PT + 50 Member trong scope local đang chạy bằng `PATCH /api/v1/admin/accounts/{userId}` của bản tích hợp PR10; không đưa API cập nhật này thành dependency của generator PR11. Hai lượt sửa theo yêu cầu kế tiếp nhau (tách tên rồi bỏ nhãn) đều kiểm đúng User/profile UUID và email trước khi PATCH, có checkpoint private. Mỗi lượt đối chiếu cả 28 bảng: chỉ bỏ qua full_name/updated_at của đúng profile được sửa và đúng 70 audit mới của Admin cho 70 tài khoản đó. Hash các trường/bảng còn lại giữ nguyên; audit lịch sử giữ nguyên. Ledger và hai file bàn giao private đã đồng bộ tên. Không reset/nạp lại dữ liệu hoặc thay credential/lịch/gói.

SHA256 nguồn sau cập nhật tên:

- `backend/scripts/seed-demo-data.mjs`: `63ca5e787441ef9fd26699cb4b5061cf88bfd5472e775d3a91e269ecbd4b6e1e`
- `backend/scripts/seed-demo-data.test.mjs`: `f2db88fe4edda34fbd403d0d41287bc9b3d91ddd91a00dbc60fee5ffe756b595`

Các số liệu và bảng SHA256 trong phần dưới là **lượt lịch sử 29/11 trước khi sửa tên**; không gọi đó là kết quả nạp mới của ngày 30/11. Thay đổi lần này không cần build lại Java/Flutter hoặc khởi động lại backend; giao diện đọc tên mới khi tải lại dữ liệu.

Base main: `1e6a8310a208bc5aac9fdc300af78830cda3ae02`. Nhánh `codex/demo-seed-20pt-50members`; [hướng dẫn nạp](../../DEMO_DATA.md). Đây là evidence mới cho helper seed, không tái sử dụng số test toàn hệ thống từ các lượt Core trước.

## Phạm vi và nguồn

Thay đổi gồm script Node điều phối API, wrapper PowerShell nạp credential process từ DPAPI, test Node và tài liệu. Không sửa Java nghiệp vụ/Flutter/SQL migration. Làm ở worktree riêng để không đưa các sửa đổi UI chưa commit tại checkout manual demo vào PR.

PostgreSQL 17.12 trên Docker Desktop Linux, container/image/named volume/loopback/role được kiểm bằng authority có sẵn cùng máy. Lượt seed tạo cặp database nonce mới riêng trong tài nguyên đã xác minh; không thay database demo cũ hoặc manifest của demo cũ. Chạy backend `core-demo` và mail sink loopback riêng cho scope test. Backend dùng JAR/classes và dependency cache local đã có; runner đối chiếu SQL trong JAR với migration nguồn trước startup. Không build mới Java/Flutter hoặc gọi đây là cold install.

Exact history: V1–V6,V8–V13; không V7/V14/callback legacy. Chỉ Admin được seed bằng helper Core hiện có; người vận hành test cấu hình policy 14/2/4/5 trên DB mới. Mọi plan, Member/PT, kích hoạt OTP/password, Membership quầy, slot, Booking/hủy và renewal được tạo qua API thật. Mật khẩu ngẫu nhiên, OTP, JWT, key mail, DPAPI, fixture authority và raw logs chỉ ở private Temp, không trong evidence hoặc Git.

## Kết quả mới

| Kiểm tra | Kết quả |
|---|---|
| Node tests của helper | 10 passed, 0 failed/cancelled/skipped |
| Frozen migration inventory | Đạt V1–V6,V8–V13; không sửa manifest/checksum |
| PowerShell syntax | Parser không có lỗi; wrapper chạy thật trên PowerShell 7 |
| Nạp API trên scope cuối | COMPLETE, 519 write intents được ACKNOWLEDGED |
| Login/readback | Cả 70 tài khoản mới ACTIVE, login được, đúng user/profile UUID và role |
| Membership/readback | 50 ACTIVE, 50 COUNTER SUCCESS và 50 chứng từ initial activation |
| Lịch PT/readback | 120 slot; 30 BOOKED, 90 AVAILABLE |
| Booking hai vai trò | 30 CONFIRMED và 10 CANCELLED được Member/PT đọc lại đúng UUID/status |
| Gia hạn | 5 SUCCESS, 2 PENDING, 1 FAILED, 1 CANCELLED |
| Paid coverage | 55 periods; Member 01–05 có CURRENT/NEXT; các Member còn lại có một CURRENT |
| Rerun sau COMPLETE | Chỉ login/đọc; fingerprint toàn bộ 28 bảng không đổi |

Readback SQL độc lập sau lượt seed: 71 users gồm Admin + 20 PT + 50 Member, 50 Membership, 59 payment transactions, 55 paid periods, 50 initial activation records, 120 slot, 40 Booking. Face profiles và Attendance đều 0. Snapshot trước/sau rerun tính count + hash toàn bộ nội dung mỗi bảng (27 bảng nghiệp vụ + Flyway), không chỉ đếm dòng. Kết thúc kiểm chứng rerun: `2026-11-29T12:28:09Z` (19:28 giờ Việt Nam).

Lịch của lượt test được tính khi chạy: 01–03/12/2026, 09:00/16:00 giờ Việt Nam, mỗi buổi 90 phút. Đây là mẫu của lượt kiểm chứng; script không hardcode các ngày này. Chuẩn bị scope mới gần buổi báo cáo để lịch luôn còn trong tương lai.

## Lỗi đã phát hiện và sửa

Lượt tích hợp đầu dừng ở bước khởi tạo gia hạn do thiếu `/memberships/{id}` trong đường dẫn. Ledger giữ trạng thái RUNNING/INTENT; script không tự replay. Đã đối chiếu controller, sửa route thành `POST /memberships/{id}/renewals`, cập nhật test điều phối và chạy lại toàn bộ seed trên cặp database nonce mới. Số liệu trong bảng là lượt cuối thành công; không cộng lượt dở dang vào lượt cuối. Scope test đầu được giữ để đối soát, không reset/xóa dữ liệu.

## Giới hạn

Đây là kiểm chứng điều phối/API/PostgreSQL, không phải test UI mới, full Backend regression hoặc nghiệm thu Face/camera/PAD. Tên và email tổng hợp đều gắn nhãn; simulator không thanh toán tiền thật. Core Face gates giữ nguyên off. Không chứng minh upgrade database cũ (`targetUpgradeVerified=false`). Rerun sau khi người dùng đã thao tác demo có thể phát hiện dữ liệu khác ledger và dừng; công cụ không sửa ngược thao tác của người dùng.

Không dùng cleanup của harness Core cho registry seed này. Process test dừng theo PID/thời điểm khởi động và command line; database/schema/volume được giữ lại. Không stop container đang được các scope khác sử dụng.

## SHA256 nguồn đã kiểm chứng

| File | SHA256 |
|---|---|
| `backend/scripts/seed-demo-data.mjs` | `a911982b28c38f075674ce23724c9a13bece7d7ca1ad97f9e2fad01de63ceaa8` |
| `backend/scripts/seed-demo-data.test.mjs` | `3c168b1b8f582f27f97012c73840f715e27800f7e72f47abf6e708432e034c37` |
| `backend/scripts/Seed-DemoData.ps1` | `1d84402ea5a1edc00dc4448abc23cded729179cb2904b256d582bcef5fca7300` |

Commands chính: `node --test backend/scripts/seed-demo-data.test.mjs`, `node backend/scripts/core-demo-inventory.mjs`, sau đó `Seed-DemoData.ps1` trên scope test riêng và cùng lệnh lần hai để readback. Credential và private scope lấy từ authority của phiên; không đưa command kèm giá trị bí mật vào Git. Không tuyên bố CI pass từ những kiểm tra local này.
