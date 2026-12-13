# ???????????????? ShubkaBrowser-Setup-x64.exe: ???????????????????? + payload zip.
#   powershell -ExecutionPolicy Bypass -File installer\win\package.ps1

param(
  [string]$SetupExe = "",
  [string]$Payload = "",
  [string]$Output = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

if (-not $SetupExe) { $SetupExe = Join-Path $root 'build\installer\Release\setup.exe' }
if (-not $Payload)  { $Payload  = Join-Path $root 'dist\ShubkaBrowser-windows.zip' }
if (-not $Output)   { $Output   = Join-Path $root 'dist\ShubkaBrowser-Setup-x64.exe' }

if (-not (Test-Path $SetupExe)) { throw "???? ???????????? setup.exe: $SetupExe" }
if (-not (Test-Path $Payload))  { throw "???? ???????????? payload zip: $Payload" }

Copy-Item $SetupExe $Output -Force

# Embed the administrator manifest (UAC prompt) before appending the payload.
$mt = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Directory |
  Sort-Object Name -Descending |
  ForEach-Object { Join-Path $_.FullName 'x64\mt.exe' } |
  Where-Object { Test-Path $_ } |
  Select-Object -First 1
if (-not $mt) { throw 'mt.exe not found in Windows SDK' }
$manifest = Join-Path $PSScriptRoot 'installer.manifest'
& $mt -nologo -manifest $manifest "-outputresource:$Output;#1"
if ($LASTEXITCODE -ne 0) { throw "Failed to embed manifest (mt exit $LASTEXITCODE)" }

$offset = (Get-Item $Output).Length

$target = [System.IO.File]::Open($Output, 'Append', 'Write')
$source = [System.IO.File]::OpenRead($Payload)
try {
  $source.CopyTo($target)
  $size = $source.Length
} finally {
  $source.Dispose()
  $target.Dispose()
}

$footer = New-Object System.IO.MemoryStream
$writer = New-Object System.IO.BinaryWriter($footer)
try {
  $writer.Write([System.Text.Encoding]::ASCII.GetBytes('SHBKPAY1'))
  $writer.Write([uint64]$offset)
  $writer.Write([uint64]$size)
} finally {
  $writer.Flush()
}

$bytes = $footer.ToArray()
$append = [System.IO.File]::Open($Output, 'Append', 'Write')
try { $append.Write($bytes, 0, $bytes.Length) } finally { $append.Dispose() }

$total = [math]::Round((Get-Item $Output).Length / 1GB, 2)
Write-Host "????????????: $Output ($total ????)"


