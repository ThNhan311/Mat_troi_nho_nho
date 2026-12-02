# Khoi dong toan bo he thong FitCenter (Database + Backend + 3 Web trong Docker, Face Service + Kiosk tren Windows).
#
#   .\run.ps1            chay tat ca (tu cai/build neu thieu)
#   .\run.ps1 -Build     build lai image Docker truoc khi chay
#   .\run.ps1 -NoBrowser khong tu mo trinh duyet
#   .\run.ps1 -Down      dung Docker Compose
[CmdletBinding()]
param(
    [switch]$Build,
    [switch]$NoBrowser,
    [switch]$Down
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$localDir = Join-Path $repo 'local-private'
New-Item -ItemType Directory -Force -Path $localDir | Out-Null

function Test-Port($port) { [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) }

if ($Down) {
    docker compose -f (Join-Path $repo 'docker-compose.yml') down
    return
}

# 1. Kiem tra Docker Desktop
docker info *> $null
if ($LASTEXITCODE) { throw 'Docker Desktop chua chay. Hay mo Docker Desktop roi chay lai .\run.ps1.' }

# 2. Nap cau hinh Gmail SMTP (neu co fitcenter_smtp.ps1)
$smtpFile = Join-Path $repo 'fitcenter_smtp.ps1'
if (Test-Path -LiteralPath $smtpFile) {
    . $smtpFile
    if ($env:FITCENTER_SMTP_USER -and $env:FITCENTER_SMTP_APP_PASSWORD) {
        $env:FITCENTER_MAIL_SMTP_ENABLED = 'true'
    }
}

# 3. Nap hoac tao token Kiosk & Face
$demoDir = Join-Path $localDir 'kiosk-demo'
$demoTokenFile = Join-Path $demoDir 'core_token.ps1'
$kioskConfigPath = Join-Path $localDir 'kiosk-config.ps1'
$useLegacyDemoKiosk = Test-Path -LiteralPath $demoTokenFile

if ($useLegacyDemoKiosk) {
    . $demoTokenFile
    $env:FITCENTER_KIOSK_TOKEN = $coreKioskToken
} else {
    if (-not (Test-Path -LiteralPath $kioskConfigPath)) {
        function New-RandBytes {
            $bytes = New-Object byte[] 32
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
            , $bytes
        }
        function New-HexToken { [BitConverter]::ToString((New-RandBytes)).Replace('-', '').ToLowerInvariant() }
        $galleryKey = [Convert]::ToBase64String((New-RandBytes)).Replace('+', '-').Replace('/', '_')
        @"
@{
    GalleryKey     = '$galleryKey'
    FaceKioskToken = '$(New-HexToken)'
    FaceAdminToken = '$(New-HexToken)'
    CoreKioskToken = '$(New-HexToken)'
}
"@ | Set-Content -LiteralPath $kioskConfigPath -Encoding ASCII
    }
    $kioskConfig = & $kioskConfigPath
    $env:FITCENTER_KIOSK_TOKEN = $kioskConfig.CoreKioskToken
}
$env:FITCENTER_KIOSK_ENABLED = 'true'

# 4. Bat Docker Compose (Postgres + Backend + api-proxy + 3 Web)
Write-Host '== Khoi dong Docker (Database, Backend, 3 Web)...' -ForegroundColor Cyan
$composeFile = Join-Path $repo 'docker-compose.yml'
$composeArgs = @('compose', '-f', $composeFile, 'up', '-d')
if ($Build) { $composeArgs += '--build' }
& docker @composeArgs
if ($LASTEXITCODE) { throw 'docker compose up that bai.' }

Write-Host '== Cho Backend san sang (cong 18086)...' -ForegroundColor Cyan
$backendUp = $false
for ($i = 0; $i -lt 90; $i++) {
    if (Test-Port 18086) {
        try {
            Invoke-WebRequest -Uri 'http://127.0.0.1:18086/api/v1/auth/login' -Method Post -ContentType 'application/json' -Body '{}' -UseBasicParsing -TimeoutSec 2 *> $null
            $backendUp = $true
            break
        } catch {
            if ($_.Exception.Response) { $backendUp = $true; break }
        }
    }
    Start-Sleep 1
}
if (-not $backendUp) { throw 'Backend trong Docker khong len duoc. Xem log bang: docker compose logs backend' }

# 5. Bat Face Service (cong 8750) tren Windows
$python = Join-Path $repo 'face\.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    Write-Host '== Cai dat moi truong Python cho Face Service...' -ForegroundColor Cyan
    if (Get-Command py -ErrorAction SilentlyContinue) { & py -3.12 -m venv (Join-Path $repo 'face\.venv') }
    else { & python -m venv (Join-Path $repo 'face\.venv') }
    if ($LASTEXITCODE) { throw 'Khong tao duoc Python venv (can Python 3.12).' }
    & $python -m pip install -q -r (Join-Path $repo 'face\requirements.txt')
    if ($LASTEXITCODE) { throw 'Cai thu vien Face Service that bai.' }
}

if (-not (Test-Port 8750)) {
    Write-Host '== Khoi dong Face Service (cong 8750)...' -ForegroundColor Cyan
    $env:PYTHONDONTWRITEBYTECODE = '1'
    try {
        if ($useLegacyDemoKiosk -and (Test-Path -LiteralPath (Join-Path $demoDir 'gallery-linked.enc'))) {
            . (Join-Path $repo 'face\data\demo_env.ps1')
            $service = Start-Process $python -ArgumentList '-m', 'face.service', '--gallery', "`"$demoDir\gallery-linked.enc`"" `
                -WorkingDirectory (Join-Path $demoDir 'face-src') -WindowStyle Hidden -PassThru `
                -RedirectStandardOutput (Join-Path $demoDir 'face_out.txt') `
                -RedirectStandardError (Join-Path $demoDir 'face_err.txt')
        } else {
            $env:FITCENTER_GALLERY_KEY = $kioskConfig.GalleryKey
            $env:FITCENTER_KIOSK_TOKEN = $kioskConfig.FaceKioskToken
            $env:FITCENTER_ADMIN_TOKEN = $kioskConfig.FaceAdminToken
            $gallery = Join-Path $localDir 'face-gallery.enc'
            $service = Start-Process $python -ArgumentList '-m', 'face.service', '--gallery', "`"$gallery`"" `
                -WorkingDirectory $repo -WindowStyle Hidden -PassThru `
                -RedirectStandardOutput (Join-Path $localDir 'face-service.out.log') `
                -RedirectStandardError (Join-Path $localDir 'face-service.err.log')
        }
    } finally {
        foreach ($n in 'FITCENTER_GALLERY_KEY', 'FITCENTER_KIOSK_TOKEN', 'FITCENTER_ADMIN_TOKEN', 'PYTHONDONTWRITEBYTECODE') {
            [Environment]::SetEnvironmentVariable($n, $null, 'Process')
        }
    }
    $faceUp = $false
    for ($i = 0; $i -lt 120 -and -not $faceUp -and -not $service.HasExited; $i++) {
        Start-Sleep 1
        try { Invoke-RestMethod http://127.0.0.1:8750/v1/health -TimeoutSec 2 | Out-Null; $faceUp = $true } catch { }
    }
    if (-not $faceUp) { throw 'Face Service khong len duoc. Kiem tra log trong local-private.' }
}

# 6. Build (neu chua co) va mo Kiosk
$exe = Join-Path $repo 'frontend\fitcenter_kiosk\build\windows\x64\runner\Release\fitcenter_kiosk.exe'
if (-not (Test-Path -LiteralPath $exe)) {
    Write-Host '== Build ung dung Kiosk Windows...' -ForegroundColor Cyan
    if ($useLegacyDemoKiosk) { throw 'Khong tim thay fitcenter_kiosk.exe.' }
    $flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
    if (-not $flutter) { throw 'Khong tim thay flutter trong PATH de build Kiosk.' }
    $definesFile = Join-Path $localDir 'kiosk-defines.tmp.json'
    Push-Location (Join-Path $repo 'frontend\fitcenter_kiosk')
    try {
        $json = @{
            FACE_KIOSK_TOKEN = $kioskConfig.FaceKioskToken
            FACE_ADMIN_TOKEN = $kioskConfig.FaceAdminToken
            CORE_KIOSK_TOKEN = $kioskConfig.CoreKioskToken
            CORE_API_URL     = 'http://127.0.0.1:18086/api/v1'
        } | ConvertTo-Json
        [IO.File]::WriteAllText($definesFile, $json, [Text.UTF8Encoding]::new($false))
        & $flutter build windows --release "--dart-define-from-file=$definesFile"
        if ($LASTEXITCODE) { throw 'Build Kiosk that bai.' }
    } finally {
        Remove-Item -LiteralPath $definesFile -Force -ErrorAction SilentlyContinue
        Pop-Location
    }
}

Write-Host '== Mo cua so Kiosk...' -ForegroundColor Cyan
$running = Get-Process fitcenter_kiosk -ErrorAction SilentlyContinue | Select-Object -First 1
if ($running) {
    $null = (New-Object -ComObject WScript.Shell).AppActivate($running.Id)
} else {
    Start-Process -FilePath $exe -WorkingDirectory (Split-Path -Parent $exe)
}

# 7. Mo 3 trang web
Write-Host "`nHe thong FITCENTER da san sang:" -ForegroundColor Green
Write-Host '  Member : http://localhost:3000'
Write-Host '  PT     : http://localhost:3001'
Write-Host '  Admin  : http://localhost:3002'
Write-Host '  Backend: http://localhost:18086'
Write-Host '  Face   : http://127.0.0.1:8750'
if (-not $NoBrowser) {
    Start-Process 'http://localhost:3000'
    Start-Process 'http://localhost:3001'
    Start-Process 'http://localhost:3002'
}
