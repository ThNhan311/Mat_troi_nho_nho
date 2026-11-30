# FitCenter

Hệ thống quản lý phòng tập: hội viên, huấn luyện viên, gói tập, đặt lịch PT và check-in bằng khuôn mặt.

| Ứng dụng | Địa chỉ |
|---|---|
| Hội viên | http://localhost:3000 |
| Huấn luyện viên | http://localhost:3001 |
| Quản trị | http://localhost:3002 |
| Kiosk check-in | Ứng dụng Windows |

**Công nghệ:** Spring Boot (Java 21), PostgreSQL, Flutter, Python (nhận diện khuôn mặt).

## Cài đặt

**Cần có:** Windows, Git, Node.js, JDK 21, Flutter (trong `PATH`), Docker Desktop (đang chạy).
**Thêm cho kiosk:** Python 3.12, Visual Studio với *Desktop development with C++*, camera.

Lấy mã nguồn bằng `git clone` (không tải ZIP) vào **đường dẫn ngắn**, ví dụ `C:\FitCenter` (đường dẫn quá sâu làm build kiosk lỗi `FTK1011`), rồi chạy tại thư mục gốc:

```powershell
.\setup.ps1
```

```powershell
.\start.ps1
```

- `setup.ps1`: chạy lần đầu và mỗi khi code thay đổi. Dòng cuối cho biết file chứa tài khoản quản trị.
- `start.ps1`: mở backend, web và kiosk.
- Không dùng kiosk: thêm `-NoKiosk` vào cả hai lệnh.
- Windows chặn script: chạy `Set-ExecutionPolicy -Scope Process Bypass` trước.

## OTP

Mặc định **gửi qua Gmail thật**, nên cần cấu hình trước khi chạy `start.ps1`: chép `fitcenter_smtp.example.ps1` thành `fitcenter_smtp.ps1`, rồi điền Gmail và App Password vào **bản chép**. Không điền thông tin thật vào file `.example`. Mã được gửi đến bất kỳ email nào nhập trong ứng dụng, nên khi thử chỉ dùng email của bạn.

**Không dùng Gmail:** chạy bằng mail thử, chỉ nhận email `@example.invalid`:

```powershell
.\start.ps1 -TestMail
```

Bấm gửi mã trong ứng dụng, rồi xem mã bằng:

```powershell
.\start.ps1 -Otp ten@example.invalid
```

Muốn đổi loại mail khi backend đang chạy thì đóng cửa sổ backend trước.

## Dữ liệu mẫu

Chỉ dùng cho database mới. Lệnh này tự dùng mail thử, nên nếu backend đang chạy bằng Gmail thì đóng nó trước:

```powershell
.\start.ps1 -DemoData
```

Khi script dừng lại, đăng nhập trang quản trị, lưu **Chính sách đặt lịch** là 14 ngày / 2 giờ / 4 giờ / 5 lịch, rồi nhấn Enter. Xem [chi tiết](docs/DEMO_DATA.md).

## Kiosk

Đăng ký khuôn mặt tại **Quản trị → Hội viên & PT**, sau đó đứng trước camera để check-in.

## Lưu ý

- **Không xóa** `local-private/` và các thư mục `fitcenter-core-*` trong `%LOCALAPPDATA%\Temp`: chứa khóa và thông tin database.
- **Database từ bản cũ:** sao lưu và thử trên bản sao trước khi chạy ([hướng dẫn](docs/PR10_REMEDIATION.md)).
- Không đưa mật khẩu, thư mục `build` của kiosk, model hoặc dữ liệu khuôn mặt lên Git hay gửi cho người khác.
- Face Service chạy ẩn, đóng các cửa sổ không tắt được nó.

## Giới hạn

Bản demo, không dùng để vận hành thật: thanh toán là mô phỏng; kiosk không chống được ảnh giả và không điều khiển cửa (thông báo mở cửa chỉ để minh họa).

## Tài liệu

[Cài đặt chi tiết](docs/INTEGRATION_SETUP.md) · [API](docs/backend-handover/05_API_DOCUMENTATION.md) · [Face Service](docs/face/API_CONTRACT.md) · [Trạng thái dự án](docs/PROJECT_STATUS.md)
