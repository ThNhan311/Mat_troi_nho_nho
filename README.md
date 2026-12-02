# FitCenter

Hệ thống quản lý phòng tập: hội viên, huấn luyện viên, gói tập, đặt lịch PT và check-in bằng khuôn mặt.

| Ứng dụng | Địa chỉ |
|---|---|
| Hội viên | http://localhost:3000 |
| Huấn luyện viên | http://localhost:3001 |
| Quản trị | http://localhost:3002 |
| Backend API | http://localhost:18086 |
| Kiosk check-in | Ứng dụng Windows (`fitcenter_kiosk.exe`) |

**Công nghệ:** Spring Boot (Java 21), PostgreSQL 17, Flutter, Python (nhận diện khuôn mặt), Docker Compose.

## Yêu cầu

- **Docker Desktop** (đang chạy) — chạy PostgreSQL, Backend và 3 trang web (không cần cài JDK 21).
- **Cho Kiosk check-in (chạy trên Windows để dùng webcam):** Python 3.12, Flutter (trong `PATH`), Visual Studio (*Desktop development with C++*, để build lần đầu nếu chưa có `fitcenter_kiosk.exe`), camera.

## Cách chạy

Lấy mã nguồn bằng `git clone` vào **đường dẫn**, mở **Docker Desktop**, rồi chạy tại thư mục gốc:

```powershell
.\run.ps1
```

Script `run.ps1` sẽ tự động thực hiện toàn bộ:
1. Bật **Docker Compose** (`postgres`, `backend`, `api-proxy`, `web`) — lần đầu tự nạp sẵn dữ liệu mẫu từ `docker/seed/` (51 hội viên, 20 PT, 72 ảnh avatar).
2. Cài môi trường Python & bật ngầm **Face Service** (`127.0.0.1:8750`).
3. Build (nếu chưa có) và mở cửa sổ **Kiosk** (`fitcenter_kiosk.exe`).
4. Mở 3 trang web trên trình duyệt.

### Các tùy chọn khác

```powershell
.\run.ps1 -Build       # Build lại Docker image sau khi sửa code backend/web rồi chạy
.\run.ps1 -NoBrowser   # Chạy hệ thống nhưng không tự mở tab trình duyệt
.\run.ps1 -Down        # Dừng các container Docker (giữ nguyên dữ liệu DB)
```

- Nếu Windows chặn chạy script PowerShell, chạy lệnh này trước:
  ```powershell
  Set-ExecutionPolicy -Scope Process Bypass
  ```

## Gửi mã OTP qua Gmail

Nếu muốn gửi OTP qua Gmail thật: chép `fitcenter_smtp.example.ps1` thành `fitcenter_smtp.ps1`, rồi điền Gmail và App Password 16 ký tự vào **bản chép** (tệp `fitcenter_smtp.ps1` đã được `.gitignore` bỏ qua, không điền mật khẩu vào `.example`). `run.ps1` sẽ tự đọc tệp này khi khởi động Docker.

## Kiosk

Đăng ký khuôn mặt tại **Quản trị → Hội viên & PT**, sau đó đứng trước camera trên cửa sổ Kiosk để check-in.

## Lưu ý

- **Không xóa** `docker/seed/`: chứa bản dump khởi tạo database (`01-init.sql`) và thư mục ảnh avatar/thông tin PT (`fitcenter-home/`).
- **Không xóa** `local-private/`: chứa token kết nối Kiosk và dữ liệu khuôn mặt cục bộ.
- Không đưa mật khẩu (`fitcenter_smtp.ps1`), thư mục `build` của Kiosk, hoặc `local-private/` lên Git.
- Face Service chạy ẩn ở cổng `8750`, đóng cửa sổ Kiosk không tắt tiến trình này.

## Tài liệu

[Cài đặt chi tiết](docs/INTEGRATION_SETUP.md) · [API](docs/backend-handover/05_API_DOCUMENTATION.md) · [Face Service](docs/face/API_CONTRACT.md) · [Trạng thái dự án](docs/PROJECT_STATUS.md)
