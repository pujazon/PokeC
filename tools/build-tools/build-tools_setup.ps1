Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$VersionTag = 'v4.4.1-3'
$ArchiveName = "xpack-windows-build-tools-$($VersionTag.TrimStart('v'))-win32-x64.zip"
$Url = "https://github.com/xpack-dev-tools/windows-build-tools-xpack/releases/download/$VersionTag/$ArchiveName"

# sed binary for Windows (bin/sed.exe)
$SedUrl = 'https://github.com/mbuilov/sed-windows/releases/latest/download/sed-4.9-x64.exe'

# Portable MSYS2 base archive (x86_64)
$Msys2ArchiveName = 'msys2-base-x86_64-latest.tar.xz'
$Msys2Url = "https://github.com/msys2/msys2-installer/releases/latest/download/$Msys2ArchiveName"

$TargetDir = $PSScriptRoot
$BinDir = Join-Path $TargetDir 'bin'
$MakeExe = Join-Path $BinDir 'make.exe'
$SedExe = Join-Path $BinDir 'sed.exe'

$Msys2Root = Join-Path $TargetDir 'msys64'
$Msys2UsrBin = Join-Path $Msys2Root 'usr\bin'
$Msys2Bash = Join-Path $Msys2UsrBin 'bash.exe'
$Msys2Pacman = Join-Path $Msys2UsrBin 'pacman.exe'
$Msys2PacmanConf = Join-Path $Msys2Root 'etc\pacman.conf'

$ZipPath = Join-Path $env:TEMP $ArchiveName
$ExtractTemp = Join-Path $env:TEMP 'xpack-windows-build-tools-extract'
$Msys2ArchivePath = Join-Path $env:TEMP $Msys2ArchiveName
$Msys2ExtractTemp = Join-Path $env:TEMP 'msys2-base-extract'

function Download-File {
    param(
        [Parameter(Mandatory = $true)][string]$DownloadUrl,
        [Parameter(Mandatory = $true)][string]$DestinationFile
    )

    if (Test-Path -LiteralPath $DestinationFile) {
        Remove-Item -LiteralPath $DestinationFile -Force
    }

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $DestinationFile -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -UseBasicParsing
        if ((Test-Path -LiteralPath $DestinationFile) -and ((Get-Item -LiteralPath $DestinationFile).Length -gt 0)) {
            return
        }
    }
    catch {
        $CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (Test-Path -LiteralPath $CurlExe) {
            & $CurlExe -L --fail --silent --show-error --retry 3 --retry-delay 3 -H 'Accept: */*' -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -o $DestinationFile $DownloadUrl
            if (($LASTEXITCODE -eq 0) -and (Test-Path -LiteralPath $DestinationFile) -and ((Get-Item -LiteralPath $DestinationFile).Length -gt 0)) {
                return
            }
        }
    }

    throw "Download failed for '$DownloadUrl'."
}

function Extract-Archive {
    param(
        [Parameter(Mandatory = $true)][string]$ArchiveFile,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    if (Test-Path -LiteralPath $DestinationDir) {
        Remove-Item -LiteralPath $DestinationDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null

    $TarExe = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (Test-Path -LiteralPath $TarExe) {
        & $TarExe -xf $ArchiveFile -C $DestinationDir
        if ($LASTEXITCODE -ne 0) {
            throw "tar.exe extraction failed with exit code $LASTEXITCODE for '$ArchiveFile'."
        }
    }
    else {
        Expand-Archive -LiteralPath $ArchiveFile -DestinationPath $DestinationDir -Force
    }
}

function Invoke-Msys2Bash {
    param([Parameter(Mandatory = $true)][string]$Command)

    $OldPath = $env:PATH
    try {
        $env:PATH = "$Msys2UsrBin;$OldPath"
        $env:MSYSTEM = 'MSYS'
        & $Msys2Bash -lc $Command
        if ($LASTEXITCODE -ne 0) {
            throw "MSYS2 bash command failed (exit code $LASTEXITCODE): $Command"
        }
    }
    finally {
        $env:PATH = $OldPath
    }
}

function Configure-DevkitProReposInMsys2 {
    param([Parameter(Mandatory = $true)][string]$PacmanConfPath)

    if (-not (Test-Path -LiteralPath $PacmanConfPath)) {
        throw "pacman.conf not found at '$PacmanConfPath'."
    }

    $ConfText = Get-Content -LiteralPath $PacmanConfPath -Raw

    if ($ConfText -notmatch '(?m)^\[dkp-libs\]') {
        $ConfText += "`r`n[dkp-libs]`r`nServer = https://pkg.devkitpro.org/packages`r`n"
    }

    if ($ConfText -notmatch '(?m)^\[dkp-windows\]') {
        $ConfText += "`r`n[dkp-windows]`r`nServer = https://pkg.devkitpro.org/packages/windows/`$arch/`r`n"
    }

    Set-Content -LiteralPath $PacmanConfPath -Value $ConfText -NoNewline
}

if (-not (Test-Path -LiteralPath $MakeExe)) {
    if (Test-Path -LiteralPath $ZipPath) {
        Remove-Item -LiteralPath $ZipPath -Force
    }
    if (Test-Path -LiteralPath $ExtractTemp) {
        Remove-Item -LiteralPath $ExtractTemp -Recurse -Force
    }

    Write-Host "[build-tools] Downloading xPack Windows Build Tools ($VersionTag)..." -ForegroundColor Cyan
    Download-File -DownloadUrl $Url -DestinationFile $ZipPath

    $ZipInfo = Get-Item -LiteralPath $ZipPath
    $SizeMb = [math]::Round($ZipInfo.Length / 1MB, 2)
    if ($ZipInfo.Length -lt 1MB) {
        Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
        throw "Downloaded file is too small ($SizeMb MB). Expected a full xPack build-tools archive."
    }

    Write-Host "[build-tools] Extracting archive ($SizeMb MB)..." -ForegroundColor Cyan
    Extract-Archive -ArchiveFile $ZipPath -DestinationDir $ExtractTemp

    $RootDir = Get-ChildItem -LiteralPath $ExtractTemp -Directory | Select-Object -First 1
    if (-not $RootDir) {
        throw 'Root directory not found inside extracted build-tools archive.'
    }

    Get-ChildItem -LiteralPath $RootDir.FullName -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $TargetDir -Recurse -Force
    }

    Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $ExtractTemp -Recurse -Force -ErrorAction SilentlyContinue
}
else {
    Write-Host "[build-tools] Core build-tools already present at '$TargetDir'." -ForegroundColor Yellow
}

if (-not (Test-Path -LiteralPath $SedExe)) {
    Write-Host "[build-tools] Downloading sed.exe into '$BinDir'..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $BinDir -Force | Out-Null

    $DownloadedSed = Join-Path $env:TEMP 'sed-download.exe'
    Download-File -DownloadUrl $SedUrl -DestinationFile $DownloadedSed

    $SedInfo = Get-Item -LiteralPath $DownloadedSed
    if ($SedInfo.Length -lt 100KB) {
        Remove-Item -LiteralPath $DownloadedSed -Force -ErrorAction SilentlyContinue
        throw "Downloaded sed.exe is unexpectedly small ($($SedInfo.Length) bytes)."
    }

    Copy-Item -LiteralPath $DownloadedSed -Destination $SedExe -Force
    Remove-Item -LiteralPath $DownloadedSed -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $Msys2Pacman)) {
    if (Test-Path -LiteralPath $Msys2ArchivePath) {
        Remove-Item -LiteralPath $Msys2ArchivePath -Force
    }
    if (Test-Path -LiteralPath $Msys2ExtractTemp) {
        Remove-Item -LiteralPath $Msys2ExtractTemp -Recurse -Force
    }

    Write-Host "[build-tools] Downloading portable MSYS2 base archive..." -ForegroundColor Cyan
    Download-File -DownloadUrl $Msys2Url -DestinationFile $Msys2ArchivePath

    $MsysInfo = Get-Item -LiteralPath $Msys2ArchivePath
    $MsysSizeMb = [math]::Round($MsysInfo.Length / 1MB, 2)
    if ($MsysInfo.Length -lt 10MB) {
        Remove-Item -LiteralPath $Msys2ArchivePath -Force -ErrorAction SilentlyContinue
        throw "Downloaded MSYS2 archive is too small ($MsysSizeMb MB)."
    }

    Write-Host "[build-tools] Extracting portable MSYS2 ($MsysSizeMb MB) into '$Msys2Root'..." -ForegroundColor Cyan
    Extract-Archive -ArchiveFile $Msys2ArchivePath -DestinationDir $Msys2ExtractTemp

    New-Item -ItemType Directory -Path $Msys2Root -Force | Out-Null
    $ExtractedMsysRoot = Join-Path $Msys2ExtractTemp 'msys64'
    $SourceToCopy = if (Test-Path -LiteralPath $ExtractedMsysRoot) { $ExtractedMsysRoot } else { $Msys2ExtractTemp }

    Get-ChildItem -LiteralPath $SourceToCopy -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $Msys2Root -Recurse -Force
    }

    Remove-Item -LiteralPath $Msys2ArchivePath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $Msys2ExtractTemp -Recurse -Force -ErrorAction SilentlyContinue

    if (-not (Test-Path -LiteralPath $Msys2Bash)) {
        throw "MSYS2 extraction finished, but bash.exe was not found at '$Msys2Bash'."
    }

    Write-Host "[build-tools] Initializing MSYS2 environment (first-run setup)..." -ForegroundColor Cyan
    Invoke-Msys2Bash -Command 'exit'

    Write-Host "[build-tools] Initializing MSYS2 pacman keyring..." -ForegroundColor Cyan
    Invoke-Msys2Bash -Command 'pacman-key --init && pacman-key --populate msys2'
}
else {
    Write-Host "[build-tools] Portable MSYS2 already present at '$Msys2Root'." -ForegroundColor Yellow
}

Configure-DevkitProReposInMsys2 -PacmanConfPath $Msys2PacmanConf

if (-not (Test-Path -LiteralPath $MakeExe)) {
    throw "Extraction completed, but '$MakeExe' was not found."
}
if (-not (Test-Path -LiteralPath $SedExe)) {
    throw "Extraction completed, but '$SedExe' was not found in '$BinDir'."
}
if (-not (Test-Path -LiteralPath $Msys2Pacman)) {
    throw "Extraction completed, but '$Msys2Pacman' was not found."
}

Write-Host "[build-tools] Ready at '$TargetDir' (make.exe, sed.exe, and portable MSYS2)." -ForegroundColor Green
exit 0