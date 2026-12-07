Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$MgbaDir = $PSScriptRoot
$ProjectRoot = (Resolve-Path (Join-Path $MgbaDir '..\..')).Path
$Msys2UsrBin = Join-Path $ProjectRoot 'tools\build-tools\msys64\usr\bin'

$TempRoot = Join-Path $env:TEMP 'pokec-mgba-setup'
$ExtractDir = Join-Path $TempRoot 'extracted'
$LatestReleaseApi = 'https://api.github.com/repos/mgba-emu/mgba/releases/latest'
$AllReleasesApi = 'https://api.github.com/repos/mgba-emu/mgba/releases?per_page=10'

New-Item -ItemType Directory -Path $MgbaDir -Force | Out-Null

function Download-File {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$OutFile
    )

    if (Test-Path -LiteralPath $OutFile) {
        Remove-Item -LiteralPath $OutFile -Force
    }

    $CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path -LiteralPath $CurlExe) {
        & $CurlExe -L --fail --silent --show-error --retry 3 --retry-delay 3 -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -H 'Accept: */*' -o $OutFile $Url 2>$null
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutFile) -and ((Get-Item -LiteralPath $OutFile).Length -gt 0)) {
            return
        }
    }

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $Url -OutFile $OutFile -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -UseBasicParsing
    if (-not (Test-Path -LiteralPath $OutFile) -or ((Get-Item -LiteralPath $OutFile).Length -eq 0)) {
        throw "Empty file downloaded from '$Url'."
    }
}

function Select-WindowsAsset {
    param([Parameter(Mandatory = $true)]$Assets)

    if (-not $Assets) { return $null }

    $Candidates = @($Assets | Where-Object {
        $_.name -match '\.(zip|7z)$' -and $_.name -match 'win|w64|w32'
    })

    if ($Candidates.Count -eq 0) {
        $Candidates = @($Assets | Where-Object { $_.name -match '\.(zip|7z)$' })
    }

    $Win64Zip = $Candidates | Where-Object { $_.name -match '\.zip$' -and $_.name -match '64|w64' } | Select-Object -First 1
    if ($Win64Zip) { return $Win64Zip }

    $AnyZip = $Candidates | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1
    if ($AnyZip) { return $AnyZip }

    $Win64Any = $Candidates | Where-Object { $_.name -match '64|w64' } | Select-Object -First 1
    if ($Win64Any) { return $Win64Any }

    return ($Candidates | Select-Object -First 1)
}

function Resolve-MgbaWindowsAsset {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $Headers = @{
        'User-Agent' = 'PokeC-Setup-Script'
        'Accept'     = 'application/vnd.github+json'
    }

    try {
        $Latest = Invoke-RestMethod -Uri $LatestReleaseApi -Headers $Headers -UseBasicParsing
        $Asset = Select-WindowsAsset -Assets $Latest.assets
        if ($Asset -and $Asset.browser_download_url) {
            return @{
                Name = [string]$Asset.name
                Url  = [string]$Asset.browser_download_url
            }
        }
    }
    catch {
        Write-Warning "[mgba] Could not read /releases/latest ($($_.Exception.Message)); checking recent releases."
    }

    $Releases = Invoke-RestMethod -Uri $AllReleasesApi -Headers $Headers -UseBasicParsing
    foreach ($Rel in @($Releases)) {
        $Asset = Select-WindowsAsset -Assets $Rel.assets
        if ($Asset -and $Asset.browser_download_url) {
            return @{
                Name = [string]$Asset.name
                Url  = [string]$Asset.browser_download_url
            }
        }
    }

    throw 'No Windows .zip or .7z release asset found on mgba-emu/mgba.'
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
        & $TarExe -xf $ArchiveFile -C $DestinationDir 2>$null
        if ($LASTEXITCODE -eq 0) {
            return
        }
    }

    $SevenZipMsys = Join-Path $Msys2UsrBin '7z.exe'
    if (Test-Path -LiteralPath $SevenZipMsys) {
        & $SevenZipMsys x "-o$DestinationDir" -y $ArchiveFile | Out-Null
        if ($LASTEXITCODE -eq 0) {
            return
        }
    }

    if ($ArchiveFile -match '\.zip$') {
        Expand-Archive -LiteralPath $ArchiveFile -DestinationPath $DestinationDir -Force
        return
    }

    throw "Could not extract '$ArchiveFile' (tar.exe failed and 7z.exe was not found)."
}

if (Test-Path -LiteralPath $TempRoot) {
    Remove-Item -LiteralPath $TempRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

try {
    Write-Host '[mgba] Resolving Windows mGBA release asset...' -ForegroundColor Cyan
    $AssetInfo = Resolve-MgbaWindowsAsset
    $ArchivePath = Join-Path $TempRoot $AssetInfo.Name

    Write-Host "[mgba] Downloading $($AssetInfo.Name) from $($AssetInfo.Url)..." -ForegroundColor Cyan
    Download-File -Url $AssetInfo.Url -OutFile $ArchivePath

    $ArchiveInfo = Get-Item -LiteralPath $ArchivePath
    if ($ArchiveInfo.Length -lt 100KB) {
        throw "Downloaded mGBA archive is unexpectedly small ($($ArchiveInfo.Length) bytes)."
    }

    Write-Host "[mgba] Extracting $($AssetInfo.Name)..." -ForegroundColor Cyan
    Extract-Archive -ArchiveFile $ArchivePath -DestinationDir $ExtractDir

    $Dirs = @(Get-ChildItem -LiteralPath $ExtractDir -Directory)
    $Files = @(Get-ChildItem -LiteralPath $ExtractDir -File)
    $SourceRoot = if ($Dirs.Count -eq 1 -and $Files.Count -eq 0) { $Dirs[0].FullName } else { $ExtractDir }

    Get-ChildItem -LiteralPath $SourceRoot -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $MgbaDir -Recurse -Force
    }

    $MgbaExe = Get-ChildItem -Path $MgbaDir -Filter 'mGBA*.exe' -File -Recurse | Select-Object -First 1
    if (-not $MgbaExe) {
        throw "mGBA executable was not found in '$MgbaDir' after extraction."
    }

    Write-Host "[mgba] Portable mGBA ready at '$MgbaDir' ($($MgbaExe.FullName))." -ForegroundColor Green
    exit 0
}
finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}