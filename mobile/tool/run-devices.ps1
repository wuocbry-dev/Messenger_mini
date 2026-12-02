<#
.SYNOPSIS
  Chạy app trên mọi máy Android đang cắm (emulator + điện thoại thật) cùng lúc,
  cùng trỏ tới backend trên máy tính qua adb reverse.

.DESCRIPTION
  1. Tìm adb (PATH, ANDROID_HOME / ANDROID_SDK_ROOT, hoặc SDK của Flutter).
  2. Với mỗi thiết bị ở trạng thái "device" trong `adb devices`:
     adb -s <serial> reverse tcp:<Port> tcp:<Port>
     (emulator cũng dùng được adb reverse, nên mọi máy dùng chung một URL).
  3. flutter run -d all --dart-define=API_URL=http://localhost:<Port>
     (Flutter build riêng cho ABI của từng máy).

.EXAMPLE
  .\tool\run-devices.ps1
  .\tool\run-devices.ps1 -Port 8081
  .\tool\run-devices.ps1 -ReverseOnly      # chỉ chạy adb reverse, không flutter run
  .\tool\run-devices.ps1 -- --release      # tham số thêm cho flutter run
#>
param(
    [int]$Port = 8080,
    [switch]$ReverseOnly,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

$ErrorActionPreference = 'Stop'

function Find-Adb {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $roots = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))
    try {
        $sdk = (flutter config --machine | ConvertFrom-Json).'android-sdk'
        if ($sdk) { $roots += $sdk }
    } catch { }
    foreach ($root in $roots) {
        if (-not $root) { continue }
        $candidate = Join-Path $root 'platform-tools\adb.exe'
        if (Test-Path $candidate) { return $candidate }
    }
    throw 'Không tìm thấy adb. Cài Android SDK Platform-Tools hoặc thêm platform-tools vào PATH.'
}

$adb = Find-Adb
Write-Host "adb: $adb"

$lines = & $adb devices | Select-Object -Skip 1 | Where-Object { $_.Trim() -ne '' }
$ready = @()
foreach ($line in $lines) {
    $parts = $line -split '\s+'
    $serial = $parts[0]
    $state = $parts[1]
    switch ($state) {
        'device' { $ready += $serial }
        'unauthorized' { Write-Warning "$serial chưa cho phép gỡ lỗi: mở khóa máy và bấm 'Cho phép' trong hộp thoại USB debugging." }
        default { Write-Warning "$serial đang ở trạng thái '$state', bỏ qua." }
    }
}

if ($ready.Count -eq 0) {
    Write-Warning 'Không có máy nào sẵn sàng. Cắm điện thoại (bật USB debugging) hoặc mở emulator rồi chạy lại.'
    Write-Warning 'Máy LG: nếu không thấy máy, kéo thanh thông báo và chọn chế độ USB "Chỉ sạc".'
    exit 1
}

foreach ($serial in $ready) {
    & $adb -s $serial reverse "tcp:$Port" "tcp:$Port" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "adb reverse thất bại trên $serial." }
    $model = (& $adb -s $serial shell getprop ro.product.model).Trim()
    $sdk = (& $adb -s $serial shell getprop ro.build.version.sdk).Trim()
    Write-Host "OK  $serial ($model, API $sdk): localhost:$Port -> máy tính:$Port"
}

if ($ReverseOnly) { exit 0 }

Set-Location (Join-Path $PSScriptRoot '..')
$runArgs = @('run', '-d', 'all', "--dart-define=API_URL=http://localhost:$Port") + @($FlutterArgs | Where-Object { $_ -ne '--' })
Write-Host "flutter $($runArgs -join ' ')"
& flutter @runArgs
exit $LASTEXITCODE
