# Chuan bi du an: database, kiosk, build. Chay lan dau, va chay lai khi code thay doi.
# Database da co thi dung lai, khong tao de. Cau hinh may duoc nho trong local-private\.
#
#   .\setup.ps1                 lam tat ca
#   .\setup.ps1 -NoKiosk        chi backend va 3 web
#   .\setup.ps1 -AppsOnly       chi build lai app, khong dung den database va backend
[CmdletBinding()]
param(
    [string]$JavaHome,
    [string]$Flutter,
    # Thu muc chua mat khau database, nam trong %LOCALAPPDATA%\Temp. Mac dinh tu tao.
    [string]$PrivateDirectory,
    # Python 3.12 (python.exe). Mac dinh dung "py -3.12".
    [string]$Python,
    [switch]$NoKiosk,
    [switch]$AppsOnly
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$localDir = Join-Path $repo 'local-private'
$settingsPath = Join-Path $localDir 'settings.json'
$kioskConfigPath = Join-Path $localDir 'kiosk-config.ps1'
New-Item -ItemType Directory -Force -Path $localDir | Out-Null

$saved = $null
if (Test-Path -LiteralPath $settingsPath) { $saved = Get-Content -Raw -LiteralPath $settingsPath | ConvertFrom-Json }
if (-not $JavaHome -and $saved) { $JavaHome = $saved.JavaHome }
if (-not $Flutter -and $saved) { $Flutter = $saved.Flutter }
if (-not $PrivateDirectory -and $saved) { $PrivateDirectory = $saved.PrivateDirectory }
$kiosk = -not $NoKiosk

function Save-Settings {
    $json = @{ JavaHome = $JavaHome; Flutter = $Flutter; PrivateDirectory = $PrivateDirectory; Kiosk = $kiosk } | ConvertTo-Json
    [IO.File]::WriteAllText($settingsPath, $json, (New-Object Text.UTF8Encoding($false)))
}
function Write-Step($text) { Write-Host "`n== $text" -ForegroundColor Cyan }

function Test-Jdk21($path) {
    if (-not $path -or -not (Test-Path -LiteralPath (Join-Path $path 'bin\java.exe'))) { return $false }
    $previous = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $version = & (Join-Path $path 'bin\java.exe') -version 2>&1 | Out-String
    $ErrorActionPreference = $previous
    $version -match 'version "21\.'
}

if (-not $Flutter) {
    $found = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $found) { throw 'Khong tim thay flutter trong PATH. Chay lai voi -Flutter <duong dan flutter.bat>.' }
    $Flutter = $found.Source
}

# ---- Database va backend ----
if (-not $AppsOnly) {
    if (-not (Test-Jdk21 $JavaHome)) {
        $candidates = @($env:JAVA_HOME) + @(Get-ChildItem "$env:ProgramFiles\Eclipse Adoptium\jdk-21*" -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName)
        $JavaHome = $candidates | Where-Object { Test-Jdk21 $_ } | Select-Object -First 1
        if (-not $JavaHome) { throw 'Can JDK 21. Chay lai voi -JavaHome <thu muc JDK 21>.' }
    }
    if (-not $PrivateDirectory) {
        $PrivateDirectory = Join-Path $env:LOCALAPPDATA ('Temp\fitcenter-core-' + [guid]::NewGuid().ToString('N'))
    }
    # Dau \ o cuoi (JAVA_HOME hay co) lam hong dau nhay khi truyen sang script khac.
    $JavaHome = $JavaHome.TrimEnd('\')
    $PrivateDirectory = $PrivateDirectory.TrimEnd('\')
    $runner = Join-Path $repo 'backend\scripts\core-readiness.ps1'
    $manifest = Join-Path $PrivateDirectory 'account-resource.json'

    function Invoke-Readiness($action, $containerId) {
        $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner, '-Action', $action,
            '-JavaHome', $JavaHome, '-PrivateDirectory', $PrivateDirectory)
        if ($containerId) { $arguments += @('-ExpectedContainerId', $containerId) }
        & powershell.exe @arguments
        if ($LASTEXITCODE) { throw "Buoc $action that bai. Xem thong bao phia tren va cac file log trong $PrivateDirectory" }
    }

    git -C $repo fetch -q origin
    if ($LASTEXITCODE) { Write-Host 'Khong fetch duoc tu GitHub; dung ref dang co.' -ForegroundColor Yellow }

    if (-not (Test-Path -LiteralPath $manifest)) {
        if (Get-NetTCPConnection -State Listen -LocalPort 15437, 15441 -ErrorAction SilentlyContinue) {
            throw 'Cong 15437 hoac 15441 dang duoc dung (co database FitCenter khac dang chay?). Hay dung no truoc.'
        }
        Write-Step 'Tao database moi'
        Invoke-Readiness 'Provision'
    }
    # Luu ngay de chay lai khong tao them database.
    Save-Settings

    Write-Step 'Bat database va build backend'
    $id = (Get-Content -Raw -LiteralPath $manifest | ConvertFrom-Json).containerId
    $baselineId = (Get-Content -Raw -LiteralPath (Join-Path $PrivateDirectory 'baseline\baseline-resource.json') | ConvertFrom-Json).containerId
    docker --context desktop-linux start $baselineId $id | Out-Null
    if ($LASTEXITCODE) { throw 'Khong bat duoc database. Docker Desktop da chay chua?' }
    Invoke-Readiness 'Build' $id

    if (-not (Test-Path -LiteralPath (Join-Path $PrivateDirectory 'demo-core'))) {
        Write-Step 'Tao tai khoan Admin'
        Invoke-Readiness 'PrepareDemo' $id
    }
}

# ---- Kiosk: thu vien Python va ma bi mat rieng cua may ----
if ($kiosk) {
    Write-Step 'Chuan bi kiosk'
    $venvPython = Join-Path $repo 'face\.venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $venvPython)) {
        if ($Python) { & $Python -m venv (Join-Path $repo 'face\.venv') } else { & py -3.12 -m venv (Join-Path $repo 'face\.venv') }
        if ($LASTEXITCODE) { throw 'Khong tao duoc moi truong Python 3.12.' }
    }
    & $venvPython -m pip install -q -r (Join-Path $repo 'face\requirements.txt')
    if ($LASTEXITCODE) { throw 'Cai thu vien Face Service that bai.' }

    # Khong bao gio ghi de: mat GalleryKey thi khong mo duoc du lieu khuon mat da dang ky.
    if (-not (Test-Path -LiteralPath $kioskConfigPath)) {
        function New-Bytes {
            $bytes = New-Object byte[] 32
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
            , $bytes
        }
        function New-Token { [BitConverter]::ToString((New-Bytes)).Replace('-', '').ToLowerInvariant() }
        # Khoa Fernet: 32 byte, base64 dang URL.
        $galleryKey = [Convert]::ToBase64String((New-Bytes)).Replace('+', '-').Replace('/', '_')
        @"
# Bi mat cua rieng may nay. Thu muc local-private duoc git bo qua. Khong gui cho ai.
@{
    GalleryKey     = '$galleryKey'
    FaceKioskToken = '$(New-Token)'
    FaceAdminToken = '$(New-Token)'
    CoreKioskToken = '$(New-Token)'
}
"@ | Set-Content -LiteralPath $kioskConfigPath -Encoding ASCII
    }
}

# ---- Build app ----
foreach ($app in 'member', 'pt', 'ad') {
    Write-Step "Build web $app"
    Push-Location (Join-Path $repo "frontend\fitcenter_$app")
    try {
        $defines = @('--dart-define=API_BASE_URL=http://localhost:18086/api/v1', '--dart-define=KEEP_SESSION_ON_RELOAD=true')
        if ($app -eq 'ad' -and $kiosk) { $defines += '--dart-define=FACE_KIOSK=true' }
        & $Flutter build web --no-web-resources-cdn @defines
        if ($LASTEXITCODE) { throw "Build web $app that bai." }
    } finally { Pop-Location }
}

if ($kiosk) {
    Write-Step 'Build kiosk (file build chua ma ket noi: khong gui cho ai)'
    $config = & $kioskConfigPath
    # Ma bi mat truyen qua file tam de khong hien tren dong lenh.
    $definesFile = Join-Path $localDir 'kiosk-defines.tmp.json'
    Push-Location (Join-Path $repo 'frontend\fitcenter_kiosk')
    try {
        $json = @{
            FACE_KIOSK_TOKEN = $config.FaceKioskToken
            FACE_ADMIN_TOKEN = $config.FaceAdminToken
            CORE_KIOSK_TOKEN = $config.CoreKioskToken
            CORE_API_URL     = 'http://127.0.0.1:18086/api/v1'
        } | ConvertTo-Json
        [IO.File]::WriteAllText($definesFile, $json, (New-Object Text.UTF8Encoding($false)))
        & $Flutter build windows --release "--dart-define-from-file=$definesFile"
        if ($LASTEXITCODE) { throw 'Build kiosk that bai.' }
    } finally {
        Remove-Item -LiteralPath $definesFile -Force -ErrorAction SilentlyContinue
        Pop-Location
    }
}

Save-Settings
Write-Host "`nXong. Mo du an bang: .\start.ps1" -ForegroundColor Green
if (-not $AppsOnly) { Write-Host "Email va mat khau Admin: $PrivateDirectory\demo-core\demo-fixture.properties" }
