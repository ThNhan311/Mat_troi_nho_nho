# Dữ liệu sẵn cho buổi bảo vệ FitCenter

Chạy một lần trước buổi báo cáo để có **20 PT và 50 hội viên đăng nhập được**, gói tập, lịch rảnh và lịch đặt. Tên hiển thị là 70 họ tên khác nhau giữa hai nhóm, không gắn nhãn DEMO; dữ liệu vẫn là tổng hợp, dùng email `@example.invalid` và ngày tính theo lúc chạy. Công cụ gọi các API hiện có; không sửa UI, Java nghiệp vụ, migration hoặc Flyway history.

Ba tên gói hiển thị là **Khởi động 30 ngày**, **Đồng hành 90 ngày**, **Bền bỉ 180 ngày**, không kèm nhãn DEMO hoặc mã scope. Danh mục, kỳ đã thanh toán và giao dịch của bộ dữ liệu mới dùng cùng tên gói. Giá/thời lượng và cách định danh bằng UUID không đổi.

## Dữ liệu được tạo

| Nội dung | Số lượng / trạng thái |
|---|---|
| PT | 20 tài khoản ACTIVE, kích hoạt qua OTP và đặt mật khẩu |
| Hội viên | 50 tài khoản ACTIVE, kích hoạt qua OTP và đặt mật khẩu |
| Gói tập | 3 gói: 30 / 90 / 180 ngày, giá 300.000 / 750.000 / 1.200.000 đồng |
| Membership ban đầu | 50 ACTIVE; mỗi lần có payment COUNTER SUCCESS, chứng từ và paid period tương ứng |
| Giờ rảnh PT | 120 khung 90 phút: mỗi PT có 09:00–10:30 và 16:00–17:30 trong 3 ngày |
| Booking | 30 CONFIRMED, 10 CANCELLED; giữ lịch sử hủy, 90 slot còn AVAILABLE |
| Gia hạn mô phỏng | 5 SUCCESS, 2 PENDING, 1 FAILED, 1 CANCELLED |
| Kỳ đã thanh toán | 55: 50 kỳ ban đầu và 5 kỳ kế tiếp |

Khi tạo lịch, script đọc Booking Policy hiện hành và chọn ngày đủ thời gian báo trước, hủy lịch và giới hạn đặt trước. Script không tự sửa policy. Đây là dữ liệu để trình diễn sản phẩm; việc nạp dữ liệu không thay thế PCL hoặc bằng chứng kiểm thử giao diện.

## Chuẩn bị một scope Core demo riêng

Làm theo [setup Core](INTEGRATION_SETUP.md): Provision → Build → PrepareDemo → ServeBackend. Có thể dùng một scope demo đã xác minh còn hoạt động, nhưng nên chuẩn bị scope mới dành riêng cho buổi bảo vệ. Không chạy lại PrepareDemo hoặc đổi `current-run.json` khi backend đang dùng scope đó.

Giữ backend profile `core-demo` tại `127.0.0.1:18086`, PostgreSQL riêng đã guard tại `127.0.0.1:15441`, và mail sink loopback cùng `$demo`:

```powershell
# Terminal riêng, sau khi scope demo đã được chuẩn bị.
node frontend/account-integration-mail-sink.mjs $demo
```

Đăng nhập Admin bằng thông tin trong `demo-fixture.properties` của chính scope đó. Nếu đang dùng helper alias thì dùng thông tin Admin đã được cập nhật bởi helper. Trên web Admin, cấu hình Booking Policy trước khi nạp; bộ giá trị phù hợp:

| Tham số | Giá trị |
|---|---:|
| maxAdvanceDays | 14 |
| minNoticeHours | 2 |
| cancelDeadlineHours | 4 |
| maxFutureBookings | 5 |

Nếu policy có sẵn không đủ cửa sổ cho ba ngày, công cụ dừng trước khi tạo dữ liệu. Người vận hành quyết định cấu hình policy; công cụ không thay các giới hạn toàn hệ thống.

## Nạp dữ liệu

Tại repo root, đặt `$demo` và `$id` theo resource authority của máy và scope hiện tại. `$demo` nằm ngoài Git và thư mục đồng bộ, dưới `$env:LOCALAPPDATA\Temp`; `$id` là full container ID trong `account-resource.json` của scope.

```powershell
$id = (Get-Content "$demo/account-resource.json" -Raw | ConvertFrom-Json).containerId
& ./backend/scripts/Seed-DemoData.ps1 -DemoDirectory $demo -ExpectedContainerId $id
```

Helper kiểm container/image/volume/loopback/run, app role không đặc quyền, Admin UUID và exact history V1–V6,V8–V13. Không chạy DDL hoặc Flyway. Credential database chỉ được đọc từ DPAPI vào process để kiểm tra identity bằng SQL chỉ đọc; dữ liệu nghiệp vụ đi qua API.

Script tạo mật khẩu chung ngẫu nhiên cho 70 tài khoản **khi chạy**, không có mật khẩu cố định trong Git. Sau khi hoàn tất, mở file private:

```powershell
Get-Content "$demo/presentation-data/accounts.private.txt"
```

File này chứa email, mật khẩu và ngày buổi tập đầu tiên; không commit, tải lên GitHub hoặc đặt trong thư mục web. Không đổi email sang `@example.test` trước bước OTP vì mail sink hiện nhận `@example.invalid`. Các tài khoản được đánh số, ví dụ `pt01.<scope>@example.invalid`, `member01.<scope>@example.invalid`.

Giao diện web sử dụng cùng backend như [hướng dẫn Core](INTEGRATION_SETUP.md). Chọn đúng ngày trong file bàn giao khi xem lịch PT. Các mốc giờ ở bảng trên là giờ Việt Nam; dữ liệu API/ledger lưu ISO UTC.

## Các tài khoản nên chọn khi báo cáo

- **Member 01 / PT 01:** lịch đã xác nhận; có cả kỳ CURRENT và NEXT để trình bày gia hạn sớm.
- **Member 31 / PT 01:** lịch CANCELLED và slot được mở lại, dùng minh họa giữ lịch sử hủy.
- **Member 41:** tài khoản/gói ACTIVE, chưa có lịch, dùng thao tác đặt mới trực tiếp.
- **Member 06–07:** giao dịch gia hạn PENDING, dùng để Admin mô phỏng kết quả khi demo.
- **Member 08 / 09:** giao dịch gia hạn FAILED / CANCELLED để giải thích chưa cộng kỳ.

Không tạo hồ sơ Face giả hoặc Attendance được ghi như nhận diện thật. Phương án sản phẩm vẫn là check-in Face; các gate Face của `core-demo` giữ nguyên. Bộ dữ liệu này phục vụ luồng tài khoản, gói tập, thanh toán mô phỏng và Booking.

## Chạy lại và xử lý gián đoạn

Mỗi scope có một ledger `presentation-data/seed-state.private.json` và khóa tiến trình. Sau khi COMPLETE, chạy cùng lệnh chỉ đăng nhập/đọc lại đúng UUID, không tạo thêm dữ liệu. Nếu sau đó bạn thao tác demo làm đổi Booking/payment, việc kiểm tra lại có thể báo khác ledger; dữ liệu không bị tự sửa về trạng thái cũ.

Nếu bị ngắt khi RUNNING hoặc có bước INTENT chưa ACKNOWLEDGED, script từ chối tự gửi lại các lệnh ghi. Đối chiếu email dự kiến từ scope, UUID và nhãn bước trong ledger với API/database đã xác minh. Không xóa ledger/khóa rồi chạy lại như thể chưa có dữ liệu. Với buổi báo cáo mới, cách đơn giản là chuẩn bị scope mới và giữ nguyên scope cũ. Script không cung cấp reset, xóa tài khoản hoặc cleanup hàng loạt.

Không dùng cleanup của harness Core để xóa bộ dữ liệu này: đó là registry khác. Dừng đúng process của scope và giữ volume theo hướng dẫn setup. Khi chuẩn bị buổi bảo vệ cách xa ngày nạp, tạo scope mới để giờ rảnh còn trong tương lai và phù hợp Booking Policy; không sửa Clock hệ thống hoặc sửa ngày trực tiếp trong database.

## Kiểm tra công cụ

```powershell
node --test backend/scripts/seed-demo-data.test.mjs
node backend/scripts/core-demo-inventory.mjs
```

Node tests kiểm lịch qua tháng/năm/ngày nhuận, policy không phù hợp, xung đột email, bảo toàn dữ liệu ngoài seed, không ghi lặp khi chạy lại, dừng sau kết quả ghi chưa rõ và phát hiện dữ liệu readback thay đổi. Đây là test điều phối với API giả lập. Kết quả chạy với backend/PostgreSQL thật được ghi riêng trong [evidence](backend-handover/evidence/DEMO_DATA.md).


## Compatibility after PR10 review

The guard reads the tracked fresh-demo inventory. It accepts only V1-V6,V8-V13, or that exact sequence plus the reviewed additive V15 profile/kiosk migration with its pinned path/SHA256. It still rejects V7, V14, unknown migrations and unpinned extensions. This does not migrate an existing demo or enable kiosk/Face. The standard helper remains on its guarded Account resource/port15441; PR10's separate port15451 is used only by its compatibility harness.

[Current review and fresh-resource API compatibility](backend-handover/evidence/PR12_REMEDIATION_20261130.md). No application business source is imported into this data PR.
