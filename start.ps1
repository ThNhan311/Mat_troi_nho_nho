# Mo du an: backend, mail thu, 3 web va kiosk. Chay .\setup.ps1 truoc.
#
#   .\start.ps1              mo tat ca
#   .\start.ps1 -NoKiosk     khong mo kiosk
#   .\start.ps1 -TestMail    dung mail thu thay cho Gmail that (mac dinh: Gmail, can fitcenter_smtp.ps1)
#   .\start.ps1 -DemoData    mo du an roi nap 20 PT, 50 hoi vien mau (docs\DEMO_DATA.md)
#   .\start.ps1 -Otp a@example.invalid    xem ma OTP trong mail thu
[CmdletBinding()]
param(
    [switch]$NoKiosk,
    [switch]$TestMail,
    [switch]$NoBrowser,
    [switch]$DemoData,
    [string]$Otp,
    # Hai tuy chon duoi do script tu goi: cua so backend va nut mo kiosk ben Admin.
    [switch]$BackendOnly,
    [switch]$KioskOnly
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$localDir = Join-Path $repo 'local-private'
$settingsPath = Join-Path $localDir 'settings.json'
if (-not (Test-Path -LiteralPath $settingsPath)) { throw 'Chua cai dat. Chay .\setup.ps1 truoc.' }
$settings = Get-Content -Raw -LiteralPath $settingsPath | ConvertFrom-Json
$kiosk = $settings.Kiosk -and -not $NoKiosk
# Mac dinh gui OTP qua Gmail that. Du lieu mau dung dia chi @example.invalid nen can mail thu.
$useTestMail = [bool]($TestMail -or $DemoData)
# Ghi lai backend dang chay dung loai mail nao.
$mailModeFile = Join-Path $localDir 'backend-mail.txt'

function Test-Port($port) { [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) }
function Wait-Port($port, $seconds) {
    for ($i = 0; $i -lt $seconds; $i++) {
        if (Test-Port $port) { return $true }
        Start-Sleep 1
    }
    $false
}
function Get-KioskConfig { & (Join-Path $localDir 'kiosk-config.ps1') }

function Open-Kiosk {
    $exe = Join-Path $repo 'frontend\fitcenter_kiosk\build\windows\x64\runner\Release\fitcenter_kiosk.exe'
    $python = Join-Path $repo 'face\.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $exe) -or -not (Test-Path -LiteralPath $python)) { throw 'Chua co kiosk. Chay .\setup.ps1.' }
    if (-not (Test-Port 8750)) {
        $config = Get-KioskConfig
        $names = 'FITCENTER_GALLERY_KEY', 'FITCENTER_KIOSK_TOKEN', 'FITCENTER_ADMIN_TOKEN', 'PYTHONDONTWRITEBYTECODE'
        try {
            $env:FITCENTER_GALLERY_KEY = $config.GalleryKey
            $env:FITCENTER_KIOSK_TOKEN = $config.FaceKioskToken
            $env:FITCENTER_ADMIN_TOKEN = $config.FaceAdminToken
            $env:PYTHONDONTWRITEBYTECODE = '1'
            $gallery = Join-Path $localDir 'face-gallery.enc'
            $service = Start-Process $python -ArgumentList '-m', 'face.service', '--gallery', "`"$gallery`"" `
                -WorkingDirectory $repo -WindowStyle Hidden -PassThru `
                -RedirectStandardOutput (Join-Path $localDir 'face-service.out.log') `
                -RedirectStandardError (Join-Path $localDir 'face-service.err.log')
        } finally {
            foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
        }
        # Lan dau InsightFace tai model nen co the lau.
        $up = $false
        for ($i = 0; $i -lt 300 -and -not $up -and -not $service.HasExited; $i++) {
            Start-Sleep 1
            try { Invoke-RestMethod http://127.0.0.1:8750/v1/health -TimeoutSec 2 | Out-Null; $up = $true } catch { }
        }
        if (-not $up) { throw "Face Service khong len duoc. Xem $localDir\face-service.err.log" }
    }
    # Dang mo roi thi chi dua cua so len truoc.
    $running = Get-Process fitcenter_kiosk -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($running) { $null = (New-Object -ComObject WScript.Shell).AppActivate($running.Id) }
    else { Start-Process -FilePath $exe -WorkingDirectory (Split-Path -Parent $exe) }
}

if ($KioskOnly) { Open-Kiosk; return }

$manifest = if ($settings.PrivateDirectory) { Join-Path $settings.PrivateDirectory 'account-resource.json' }
if (-not $manifest -or -not (Test-Path -LiteralPath $manifest)) { throw 'Chua co database. Chay .\setup.ps1 (khong dung -AppsOnly).' }

if ($BackendOnly) {
    $id = (Get-Content -Raw -LiteralPath $manifest | ConvertFrom-Json).containerId
    docker --context desktop-linux start $id | Out-Null
    if ($LASTEXITCODE) { throw 'Khong bat duoc database. Docker Desktop da chay chua?' }
    if ($kiosk) {
        # Backend mo kiosk bang mot file khong nhan tham so, nen tao file goi lai script nay.
        $launcher = Join-Path $localDir 'open-kiosk.ps1'
        "& '$($PSCommandPath.Replace("'", "''"))' -KioskOnly" | Set-Content -LiteralPath $launcher -Encoding UTF8
        $env:FITCENTER_KIOSK_ENABLED = 'true'
        $env:FITCENTER_KIOSK_TOKEN = (Get-KioskConfig).CoreKioskToken
        $env:FITCENTER_KIOSK_LAUNCHER = $launcher
    }
    if (-not $useTestMail) {
        . (Join-Path $repo 'fitcenter_smtp.ps1')
        $env:FITCENTER_MAIL_SMTP_ENABLED = 'true'
    }
    $(if ($useTestMail) { 'test' } else { 'real' }) | Set-Content -LiteralPath $mailModeFile -Encoding ASCII
    # Mot so may Windows khong mo duoc socket noi bo cua Java trong thu muc Temp.
    if (-not $env:JDK_JAVA_OPTIONS) {
        $socketDir = Join-Path $env:PUBLIC 'fitcenter-sock'
        New-Item -ItemType Directory -Force -Path $socketDir | Out-Null
        $env:JDK_JAVA_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$socketDir"
    }
    & (Join-Path $repo 'backend\scripts\core-readiness.ps1') -Action ServeBackend -JavaHome $settings.JavaHome `
        -PrivateDirectory $settings.PrivateDirectory -ExpectedContainerId $id
    return
}

$demo = Join-Path $settings.PrivateDirectory 'demo-core'

if ($Otp) {
    # Chi hien ra man hinh khi duoc hoi, khong ghi log. Mail thu chi nhan dia chi @example.invalid.
    $keyFile = Join-Path $demo 'mail-control.key'
    if (-not (Test-Port 11036) -or -not (Test-Path -LiteralPath $keyFile)) { throw 'Mail thu chua chay. Dong backend roi mo du an bang .\start.ps1 -TestMail.' }
    $headers = @{ 'X-Test-Mail-Key' = (Get-Content -Raw -LiteralPath $keyFile).Trim() }
    $body = @{ email = $Otp.Trim().ToLowerInvariant() } | ConvertTo-Json
    $latest = $null
    # Moi lan lay ra mot ma, cu truoc; lay het de con ma moi nhat.
    for ($i = 0; $i -lt 20; $i++) {
        try { $latest = (Invoke-RestMethod http://127.0.0.1:11036/take -Method Post -Headers $headers -ContentType 'application/json' -Body $body -TimeoutSec 5).otp }
        catch {
            $status = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode }
            if ($status -eq 404) { break }
            throw "Khong hoi duoc mail thu: $($_.Exception.Message)"
        }
    }
    if ($latest) { Write-Host "Ma OTP moi nhat cua ${Otp}: $latest (moi ma chi xem duoc mot lan)" -ForegroundColor Green }
    else { Write-Host "Chua co ma moi cho $Otp. Bam gui ma trong app roi chay lai lenh nay." -ForegroundColor Yellow }
    return
}

# Kiem tra file mail truoc khi mo backend. Khong in gia tri, va khong de lai trong moi truong.
function Test-SmtpSettings {
    $file = Join-Path $repo 'fitcenter_smtp.ps1'
    if (-not (Test-Path -LiteralPath $file)) { return $false }
    $names = 'FITCENTER_SMTP_USER', 'FITCENTER_SMTP_APP_PASSWORD', 'FITCENTER_SMTP_ALLOWED_RECIPIENTS'
    $before = @{}
    foreach ($name in $names) { $before[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
    try {
        foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
        . $file
        [bool]($env:FITCENTER_SMTP_USER -and $env:FITCENTER_SMTP_APP_PASSWORD)
    } finally {
        foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $before[$name], 'Process') }
    }
}

if (Test-Port 18086) {
    $running = if (Test-Path -LiteralPath $mailModeFile) { (Get-Content -Raw -LiteralPath $mailModeFile).Trim() }
    if ($useTestMail -and $running -ne 'test') { throw 'Backend dang chay khong dung mail thu. Dong cua so backend roi chay lai.' }
    $useTestMail = $running -eq 'test'
    Write-Host 'Cong 18086 da co backend dang chay: giu nguyen (khong doi cau hinh cua no).' -ForegroundColor Yellow
} else {
    if (-not $useTestMail -and -not (Test-SmtpSettings)) {
        throw 'Chua cau hinh Gmail. Chep fitcenter_smtp.example.ps1 thanh fitcenter_smtp.ps1 roi dien Gmail va App Password; hoac chay .\start.ps1 -TestMail.'
    }
    Write-Host 'Mo backend (cua so rieng, giu mo)...'
    $arguments = @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-BackendOnly')
    if ($NoKiosk) { $arguments += '-NoKiosk' }
    if ($useTestMail) { $arguments += '-TestMail' }
    Start-Process powershell.exe -ArgumentList $arguments
    if (-not (Wait-Port 18086 240)) { throw 'Backend chua len. Xem loi trong cua so backend.' }
}

if ($useTestMail -and -not (Test-Port 11035)) {
    Write-Host 'Mo mail thu (chi nhan dia chi @example.invalid; xem ma: .\start.ps1 -Otp <email>)...'
    Start-Process node -ArgumentList "`"$repo\frontend\account-integration-mail-sink.mjs`"", "`"$demo`"" -WorkingDirectory $repo -WindowStyle Minimized
}

$ports = [ordered]@{ member = 3000; pt = 3001; ad = 3002 }
foreach ($role in $ports.Keys) {
    if (-not (Test-Port $ports[$role])) {
        Start-Process node -ArgumentList "`"$repo\frontend\serve-booking-web.mjs`"", $role -WorkingDirectory $repo -WindowStyle Minimized
        if (-not (Wait-Port $ports[$role] 30)) { throw "Web $role khong len. Da build chua? Chay .\setup.ps1 -AppsOnly" }
    } else {
        Write-Host "Cong $($ports[$role]) dang duoc dung: giu nguyen." -ForegroundColor Yellow
    }
    Write-Host "Web ${role}: http://localhost:$($ports[$role])"
    if (-not $NoBrowser) { Start-Process "http://localhost:$($ports[$role])" }
}

if ($kiosk) {
    Write-Host 'Mo kiosk...'
    Open-Kiosk
}

if ($DemoData) {
    if (-not (Wait-Port 11036 30)) { throw 'Mail thu chua len, chua nap du lieu.' }
    Write-Host "`nNap du lieu mau (20 PT, 50 hoi vien)." -ForegroundColor Cyan
    Write-Host "1. Dang nhap web Admin http://localhost:3002 (email, mat khau: $demo\demo-fixture.properties)"
    Write-Host '2. Mo "Chinh sach dat lich", nhap: dat truoc toi da 14 ngay, bao truoc 2 gio, han huy 4 gio, toi da 5 lich. Luu lai.'
    # Cong cu nap co y khong tu sua chinh sach, nen nguoi van hanh phai tu dat.
    $null = Read-Host '3. Luu xong thi nhan Enter'
    $demoId = (Get-Content -Raw -LiteralPath (Join-Path $demo 'account-resource.json') | ConvertFrom-Json).containerId
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'backend\scripts\Seed-DemoData.ps1') -DemoDirectory $demo -ExpectedContainerId $demoId
    if ($LASTEXITCODE) {
        throw 'Nap du lieu chua xong. Neu do chua luu chinh sach thi luu roi chay lai .\start.ps1 -DemoData. Neu bao du lieu do dang, xem docs\DEMO_DATA.md; khong xoa file trang thai.'
    }
    Write-Host "Xong. Tai khoan va mat khau mau: $demo\presentation-data\accounts.private.txt" -ForegroundColor Green
}
