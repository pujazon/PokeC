Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$VersionTag = 'v4.4.1-3'
$ArchiveName = "xpack-windows-build-tools-$($VersionTag.TrimStart('v'))-win32-x64.zip"
$Url = "https://github.com/xpack-dev-tools/windows-build-tools-xpack/releases/download/$VersionTag/$ArchiveName"

# EzWinPorts sed binary zip for Windows (contains bin/sed.exe and required runtime DLLs)
$SedUrl = 'https://downloads.sourceforge.net/project/ezwinports/sed-4.2.2-3-w32-bin.zip'

$TargetDir = $PSScriptRoot
$BinDir = Join-Path $TargetDir 'bin'
$MakeExe = Join-Path $BinDir 'make.exe'
$SedExe = Join-Path $BinDir 'sed.exe'

$ZipPath = Join-Path $env:TEMP $ArchiveName
$ExtractTemp = Join-Path $env:TEMP 'xpack-windows-build-tools-extract'
$SedZipPath = Join-Path $env:TEMP 'sed-w32-bin.zip'
$SedExtractTemp = Join-Path $env:TEMP 'sed-w32-extract'

function Download-File {
    param(
        [Parameter(Mandatory = $true)][string]$DownloadUrl,
        [Parameter(Mandatory = $true)][string]$DestinationFile
    )

    if (Test-Path -LiteralPath $DestinationFile) {
        Remove-Item -LiteralPath $DestinationFile -Force
    }

    $CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path -LiteralPath $CurlExe) {
        & $CurlExe -L --fail --show-error --retry 3 --retry-delay 3 -A 'Mozilla/5.0' -o $DestinationFile $DownloadUrl
        if ($LASTEXITCODE -ne 0) {
            throw "curl.exe failed with exit code $LASTEXITCODE downloading '$DownloadUrl'."
        }
    }
    else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $DestinationFile -UserAgent 'Mozilla/5.0' -UseBasicParsing
    }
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

if (-not (Test-Path -LiteralPath $MakeExe)) {
    if (Test-Path -LiteralPath $ZipPath) {
        Remove-Item -LiteralPath $ZipPath -Force
    }
    if (Test-Path -LiteralPath $ExtractTemp) {
        Remove-Item -LiteralPath $ExtractTemp -Recurse -Force
    }

    Write-Host "[build-tools] Downloading xPack Windows Build Tools ($VersionTag)..." -ForegroundColor Cyan
    Download-File -DownloadUrl $Url -DestinationFile $ZipPath

    if (-not (Test-Path -LiteralPath $ZipPath)) {
        throw "Download failed: '$ZipPath' was not created."
    }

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
    Download-File -DownloadUrl $SedUrl -DestinationFile $SedZipPath
    Extract-Archive -ArchiveFile $SedZipPath -DestinationDir $SedExtractTemp

    New-Item -ItemType Directory -Path $BinDir -Force | Out-Null
    $SedBinSource = Join-Path $SedExtractTemp 'bin'
    if (Test-Path -LiteralPath $SedBinSource) {
        Get-ChildItem -LiteralPath $SedBinSource -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $BinDir -Recurse -Force
        }
    }
    else {
        $FoundSed = Get-ChildItem -Path $SedExtractTemp -Filter 'sed.exe' -Recurse -File | Select-Object -First 1
        if (-not $FoundSed) {
            throw 'sed.exe not found inside downloaded sed archive.'
        }
        Copy-Item -LiteralPath $FoundSed.FullName -Destination $SedExe -Force
    }

    Remove-Item -LiteralPath $SedZipPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $SedExtractTemp -Recurse -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $MakeExe)) {
    throw "Extraction completed, but '$MakeExe' was not found."
}
if (-not (Test-Path -LiteralPath $SedExe)) {
    throw "Extraction completed, but '$SedExe' was not found in '$BinDir'."
}

Write-Host "[build-tools] Ready at '$TargetDir' (including sed.exe)." -ForegroundColor Green
exit 0