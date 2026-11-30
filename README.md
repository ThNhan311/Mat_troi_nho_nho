# FitCenter

[Dữ liệu buổi bảo vệ: 20 PT, 50 hội viên](docs/DEMO_DATA.md) — helper dữ liệu riêng của PR12; không chạy lại trên demo đang giữ.

Quản lý phòng gym: backend Spring Boot và ba app Flutter Web. Bản demo chạy trên máy cá nhân.

| App | Thư mục | Địa chỉ |
|---|---|---|
| Hội viên | `frontend/fitcenter_member` | http://localhost:3000 |
| PT | `frontend/fitcenter_pt` | http://localhost:3001 |
| Admin | `frontend/fitcenter_ad` | http://localhost:3002 |

## Cần cài

Windows, JDK 21, Flutter, Node.js, Git, Docker Desktop (để chạy database).

## Cách chạy

Chạy trong PowerShell tại thư mục gốc. Thư mục `$private` chứa mật khẩu tự sinh: để ngoài Git và đừng xóa.

**1. Khai báo**

```powershell
$jdk = Read-Host 'Thu muc JDK21'
$private = Join-Path $env:LOCALAPPDATA ('Temp/fitcenter-core-' + [guid]::NewGuid().ToString('N'))
$runner = 'backend/scripts/core-readiness.ps1'
git fetch origin
```

**2. Tạo database, build backend, tạo tài khoản Admin**

```powershell
powershell.exe -ExecutionPolicy Bypass -File $runner -Action Provision -JavaHome $jdk -PrivateDirectory $private
$id = (Get-Content "$private/account-resource.json" -Raw | ConvertFrom-Json).containerId
powershell.exe -ExecutionPolicy Bypass -File $runner -Action Build -JavaHome $jdk -PrivateDirectory $private -ExpectedContainerId $id
powershell.exe -ExecutionPolicy Bypass -File $runner -Action PrepareDemo -JavaHome $jdk -PrivateDirectory $private -ExpectedContainerId $id
```

Email và mật khẩu Admin nằm trong `$private\demo-core\demo-fixture.properties`.

**3. Chạy backend** (cổng 18086, giữ cửa sổ này mở)

```powershell
powershell.exe -ExecutionPolicy Bypass -File $runner -Action ServeBackend -JavaHome $jdk -PrivateDirectory $private -ExpectedContainerId $id
```

**4. Build ba app** (cửa sổ khác)

```powershell
foreach ($app in 'member','pt','ad') {
  Push-Location "frontend/fitcenter_$app"
  flutter pub get
  flutter build web --no-web-resources-cdn --dart-define=API_BASE_URL=http://localhost:18086/api/v1
  Pop-Location
}
```

**5. Chạy web** (mỗi lệnh một cửa sổ)

```powershell
node frontend/serve-booking-web.mjs member
```

```powershell
node frontend/serve-booking-web.mjs pt
```

```powershell
node frontend/serve-booking-web.mjs ad
```

Mở bằng `localhost`, không dùng `127.0.0.1`.

## Mail cho demo

Dùng mail sink loopback và địa chỉ tổng hợp `@example.invalid` theo [setup](docs/INTEGRATION_SETUP.md). Không bật SMTP thật trong lượt chạy tự động. Adapter SMTP ngoài máy có cấu hình riêng qua env nhưng chưa được nghiệm thu production trong phạm vi này.

## Lưu ý

- Thanh toán là **giả lập** (FitBank và mã QR không có thật).
- Check-in khuôn mặt mặc định **tắt** và chưa chống được ảnh giả.
- Số điện thoại và giới tính PT ghi nguyên tử vào DB qua V15. File cũ chỉ là nguồn import đọc-only; không ghi file từ transaction.
- Các kiểm thử dùng resource/credential mới và cache công cụ, không phải cold install. Gặp lỗi, xem [hướng dẫn chi tiết](docs/INTEGRATION_SETUP.md).

Tài liệu khác: [trạng thái](docs/PROJECT_STATUS.md) · [quyết định](docs/DECISIONS.md) · [API](docs/backend-handover/05_API_DOCUMENTATION.md)

Current PR remediation/test setup: [PR10 guarded quickstart](docs/PR10_REMEDIATION.md). Session remains memory-only in the supported build. Real SMTP is outside this automated test scope; use the loopback synthetic mail sink.
