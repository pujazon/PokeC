Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoZipUrl = 'https://github.com/devkitPro/libgba/archive/refs/heads/master.zip'
$LibGbaRoot = $PSScriptRoot
$PatchFile = Join-Path $LibGbaRoot 'libgba-makefile.patch'
$SrcDir = Join-Path $LibGbaRoot 'src'
$OutLibDir = Join-Path $LibGbaRoot 'lib'
$OutIncDir = Join-Path $LibGbaRoot 'include'
$OutLib = Join-Path $OutLibDir 'libgba.a'

$ProjectRoot = (Resolve-Path (Join-Path $LibGbaRoot '..\..')).Path
$ArmBin = Join-Path $ProjectRoot 'tools\arm-none-eabi\bin'
$MakeBin = Join-Path $ProjectRoot 'tools\build-tools\bin'
$MakeExe = Join-Path $MakeBin 'make.exe'

$ZipPath = Join-Path $env:TEMP 'devkitpro-libgba-master.zip'
$ExtractTemp = Join-Path $env:TEMP 'devkitpro-libgba-extract'

if (-not (Test-Path -LiteralPath (Join-Path $ArmBin 'arm-none-eabi-gcc.exe'))) {
    throw "arm-none-eabi toolchain not found at '$ArmBin'. Run 'setup arm-none-eabi' first."
}
if (-not (Test-Path -LiteralPath $MakeExe)) {
    throw "make.exe not found at '$MakeExe'. Run 'setup build-tools' first."
}
if (-not (Test-Path -LiteralPath $PatchFile)) {
    throw "Patch file not found at '$PatchFile'."
}

if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
if (Test-Path -LiteralPath $ExtractTemp) { Remove-Item -LiteralPath $ExtractTemp -Recurse -Force }
if (Test-Path -LiteralPath $SrcDir) { Remove-Item -LiteralPath $SrcDir -Recurse -Force }

Write-Host "[libgba] Downloading devkitPro/libgba..." -ForegroundColor Cyan
$CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
if (Test-Path -LiteralPath $CurlExe) {
    & $CurlExe -L --fail --show-error --retry 3 --retry-delay 3 -A 'Mozilla/5.0' -o $ZipPath $RepoZipUrl
    if ($LASTEXITCODE -ne 0) {
        throw "curl.exe failed with exit code $LASTEXITCODE."
    }
}
else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $RepoZipUrl -OutFile $ZipPath -UserAgent 'Mozilla/5.0' -UseBasicParsing
}

Write-Host "[libgba] Extracting source into '$SrcDir'..." -ForegroundColor Cyan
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

$ExtractedRepo = Get-ChildItem -LiteralPath $ExtractTemp -Directory | Select-Object -First 1
if (-not $ExtractedRepo) {
    throw 'Extracted libgba repository folder not found.'
}

New-Item -ItemType Directory -Path $SrcDir -Force | Out-Null
Get-ChildItem -LiteralPath $ExtractedRepo.FullName -Force | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $SrcDir -Recurse -Force
}

Write-Host "[libgba] Applying Makefile patch..." -ForegroundColor Cyan
$RelSrcForGit = 'lib/libgba/src'
$RelPatchForGit = 'lib/libgba/libgba-makefile.patch'
Push-Location -LiteralPath $ProjectRoot
try {
    & git apply --directory=$RelSrcForGit --ignore-whitespace --whitespace=fix $RelPatchForGit
    if ($LASTEXITCODE -ne 0) {
        throw "git apply failed (exit code $LASTEXITCODE)."
    }
}
finally {
    Pop-Location
}

Write-Host "[libgba] Building libgba with patched Makefile..." -ForegroundColor Cyan
$DevkitProInc = Join-Path $ProjectRoot 'tools\devkitpro\include'
$env:C_INCLUDE_PATH = if ($env:C_INCLUDE_PATH) { "$DevkitProInc;$env:C_INCLUDE_PATH" } else { $DevkitProInc }
$env:PATH = "$MakeBin;$ArmBin;$env:PATH"
Push-Location -LiteralPath $SrcDir
try {
    & $MakeExe
    if ($LASTEXITCODE -ne 0) {
        throw "make failed while building libgba (exit code $LASTEXITCODE)."
    }
}
finally {
    Pop-Location
}

New-Item -ItemType Directory -Path $OutLibDir -Force | Out-Null
New-Item -ItemType Directory -Path $OutIncDir -Force | Out-Null

$BuiltLib = Get-ChildItem -Path $SrcDir -Filter 'libgba.a' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if ($BuiltLib) {
    Copy-Item -LiteralPath $BuiltLib.FullName -Destination $OutLib -Force
}
if (Test-Path -LiteralPath (Join-Path $SrcDir 'include')) {
    Copy-Item -Path (Join-Path $SrcDir 'include\*') -Destination $OutIncDir -Recurse -Force
}

Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $ExtractTemp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "[libgba] Ready at '$LibGbaRoot'." -ForegroundColor Green
exit 0