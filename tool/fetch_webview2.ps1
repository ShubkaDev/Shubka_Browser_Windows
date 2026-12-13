# Закладка встроенного браузерного движка (Chromium / WebView2 Fixed Version)
# в windows\webview2. Движок копируется рядом с .exe при сборке, поэтому
# приложение не зависит от установленного в системе WebView2.
#
#   powershell -ExecutionPolicy Bypass -File tool\fetch_webview2.ps1
#   powershell -ExecutionPolicy Bypass -File tool\fetch_webview2.ps1 -Force

param(
  [switch]$Force,
  [string]$CabUrl = 'https://msedge.sf.dl.delivery.mp.microsoft.com/filestreamingservice/files/23187849-6448-4ddb-a795-f73e2e5381e5/Microsoft.WebView2.FixedVersionRuntime.159.0.4402.55.x64.cab',
  [string]$Version = '159.0.4402.55'
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$runtimeDir = Join-Path $projectRoot 'windows\webview2'
$runtimeExe = Join-Path $runtimeDir 'msedgewebview2.exe'
$versionFile = Join-Path $runtimeDir 'version.txt'

if ((Test-Path $runtimeExe) -and -not $Force) {
  $current = if (Test-Path $versionFile) { (Get-Content $versionFile -Raw).Trim() } else { 'unknown' }
  if ($current -eq $Version) {
    Write-Host "Движок уже на месте: WebView2 $current"
    return
  }
}

$cabPath = Join-Path $env:TEMP "Microsoft.WebView2.FixedVersionRuntime.$Version.x64.cab"
$extractDir = Join-Path $env:TEMP "WebView2Runtime-$Version"

if (-not (Test-Path $cabPath)) {
  Write-Host "Скачиваю WebView2 Fixed Version $Version (~420 МБ)..."
  & curl.exe -L --retry 3 --progress-bar -o $cabPath $CabUrl
  if ($LASTEXITCODE -ne 0) { throw "Не удалось скачать движок (curl exit $LASTEXITCODE)" }
}

if (Test-Path $extractDir) { Remove-Item $extractDir -Recurse -Force }
New-Item -ItemType Directory -Path $extractDir | Out-Null

Write-Host 'Распаковываю...'
& expand.exe -F:* $cabPath $extractDir | Out-Null
if ($LASTEXITCODE -ne 0) { throw "expand завершился с кодом $LASTEXITCODE" }

$source = Get-ChildItem $extractDir -Directory |
  Where-Object { Test-Path (Join-Path $_.FullName 'msedgewebview2.exe') } |
  Select-Object -First 1
if (-not $source) { throw 'В архиве не найден msedgewebview2.exe' }

if (Test-Path $runtimeDir) { Remove-Item $runtimeDir -Recurse -Force }
New-Item -ItemType Directory -Path $runtimeDir | Out-Null
Copy-Item (Join-Path $source.FullName '*') $runtimeDir -Recurse -Force
Set-Content -Path $versionFile -Value $Version -NoNewline -Encoding ASCII

$size = [math]::Round((Get-ChildItem $runtimeDir -Recurse -File | Measure-Object Length -Sum).Sum / 1GB, 2)
Write-Host "Готово: windows\webview2 ($size ГБ, версия $Version)"
