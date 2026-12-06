Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$VersionTag = 'v12.2.1-1.2'
$ArchiveName = "xpack-arm-none-eabi-gcc-$($VersionTag.TrimStart('v'))-win32-x64.zip"
$Url = "https://github.com/xpack-dev-tools/arm-none-eabi-gcc-xpack/releases/download/$VersionTag/$ArchiveName"

$TargetDir = $PSScriptRoot
$GccExe = Join-Path $TargetDir 'bin\arm-none-eabi-gcc.exe'

$ZipPath = Join-Path $env:TEMP $ArchiveName
$ExtractTemp = Join-Path $env:TEMP 'xpack-arm-none-eabi-extract'

if (Test-Path -LiteralPath $GccExe) {
    Write-Host "[arm-none-eabi] Already installed at '$TargetDir'. Skipping." -ForegroundColor Yellow
    exit 0
}

if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}
if (Test-Path -LiteralPath $ExtractTemp) {
    Remove-Item -LiteralPath $ExtractTemp -Recurse -Force
}

Write-Host "[arm-none-eabi] Downloading xPack ($VersionTag)..." -ForegroundColor Cyan

$CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
if (Test-Path -LiteralPath $CurlExe) {
    & $CurlExe -L --fail --show-error --retry 3 --retry-delay 3 -A 'Mozilla/5.0' -o $ZipPath $Url
    if ($LASTEXITCODE -ne 0) {
        throw "curl.exe failed with exit code $LASTEXITCODE."
    }
}
else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $Url -OutFile $ZipPath -UserAgent 'Mozilla/5.0' -UseBasicParsing
}

if (-not (Test-Path -LiteralPath $ZipPath)) {
    throw "Download failed: '$ZipPath' was not created."
}

$ZipInfo = Get-Item -LiteralPath $ZipPath
$SizeMb = [math]::Round($ZipInfo.Length / 1MB, 2)
if ($ZipInfo.Length -lt 100MB) {
    Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
    throw "Downloaded file is too small ($SizeMb MB). Expected a full xPack archive."
}

Write-Host "[arm-none-eabi] Extracting archive ($SizeMb MB)..." -ForegroundColor Cyan
New-Item -ItemType Directory -Path $ExtractTemp -Force | Out-Null

$TarExe = Join-Path $env:SystemRoot 'System32\tar.exe'
if (Test-Path -LiteralPath $TarExe) {
    & $TarExe -xf $ZipPath -C $ExtractTemp
    if ($LASTEXITCODE -ne 0) {
        throw "tar.exe extraction failed with exit code $LASTEXITCODE."
    }
}
else {
    Expand-Archive -LiteralPath $ZipPath -DestinationPath $ExtractTemp -Force
}

$RootDir = Get-ChildItem -LiteralPath $ExtractTemp -Directory | Select-Object -First 1
if (-not $RootDir) {
    throw 'Root directory not found inside extracted xPack archive.'
}

Get-ChildItem -LiteralPath $RootDir.FullName -Force | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $TargetDir -Recurse -Force
}

Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $ExtractTemp -Recurse -Force -ErrorAction SilentlyContinue

if (-not (Test-Path -LiteralPath $GccExe)) {
    throw "Extraction completed, but '$GccExe' was not found."
}

Write-Host "[arm-none-eabi] Ready at '$TargetDir'." -ForegroundColor Green
exit 0