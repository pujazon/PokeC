Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$DevkitProRoot = $PSScriptRoot
$ProjectRoot = Split-Path -Parent (Split-Path -Parent $DevkitProRoot)

$RulesDir = Join-Path $DevkitProRoot 'rules'
$CrtsDir = Join-Path $DevkitProRoot 'crtls'
$NewlibSrcDir = Join-Path $DevkitProRoot 'newlib-src'
$NewlibBuildDir = Join-Path $DevkitProRoot 'newlib-build'

$ArmBinDir = Join-Path $ProjectRoot 'tools\arm-none-eabi\bin'
$MakeExe = Join-Path $ProjectRoot 'tools\build-tools\bin\make.exe'

$RulesZipUrl = 'https://github.com/devkitPro/devkitarm-rules/archive/refs/heads/master.zip'
$CrtsZipUrl = 'https://github.com/devkitPro/devkitarm-crtls/archive/refs/heads/master.zip'
$NewlibZipUrl = 'https://github.com/devkitPro/newlib/archive/refs/heads/devkitPro.zip'

$TempRoot = Join-Path $env:TEMP 'pokec-devkitpro-setup'

function Download-Archive {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$OutFile
    )

    if (Test-Path -LiteralPath $OutFile) {
        Remove-Item -LiteralPath $OutFile -Force
    }

    $CurlExe = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path -LiteralPath $CurlExe) {
        & $CurlExe -L --fail --show-error --retry 3 --retry-delay 3 -A 'Mozilla/5.0' -o $OutFile $Url
        if ($LASTEXITCODE -ne 0) {
            throw "curl.exe failed downloading '$Url' (exit code $LASTEXITCODE)."
        }
    }
    else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UserAgent 'Mozilla/5.0' -UseBasicParsing
    }
}

function Extract-Zip {
    param(
        [Parameter(Mandatory = $true)][string]$ZipFile,
        [Parameter(Mandatory = $true)][string]$DestDir
    )

    if (Test-Path -LiteralPath $DestDir) {
        Remove-Item -LiteralPath $DestDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null

    $TarExe = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (Test-Path -LiteralPath $TarExe) {
        & $TarExe -xf $ZipFile -C $DestDir
        if ($LASTEXITCODE -ne 0) {
            throw "tar.exe failed extracting '$ZipFile' (exit code $LASTEXITCODE)."
        }
    }
    else {
        Expand-Archive -LiteralPath $ZipFile -DestinationPath $DestDir -Force
    }

    $SubDir = Get-ChildItem -LiteralPath $DestDir -Directory | Select-Object -First 1
    if (-not $SubDir) {
        throw "Extracted folder not found for '$ZipFile'."
    }
    return $SubDir.FullName
}

function Find-PosixShell {
    $LocalSh = Join-Path (Split-Path -Parent $MakeExe) 'sh.exe'
    $Candidates = @(
        $LocalSh,
        'C:\Program Files\Git\bin\sh.exe',
        'C:\Program Files\Git\usr\bin\sh.exe',
        'C:\msys64\usr\bin\sh.exe'
    )

    foreach ($Candidate in $Candidates) {
        if (Test-Path -LiteralPath $Candidate) {
            return $Candidate
        }
    }

    $Cmd = Get-Command 'sh.exe' -ErrorAction SilentlyContinue
    if ($Cmd) {
        return $Cmd.Source
    }

    return $null
}

if (-not (Test-Path -LiteralPath $MakeExe)) {
    throw "make.exe not found at '$MakeExe'. Run build-tools setup first."
}

if (-not (Test-Path -LiteralPath (Join-Path $ArmBinDir 'arm-none-eabi-gcc.exe'))) {
    throw "arm-none-eabi toolchain not found at '$ArmBinDir'. Run arm-none-eabi setup first."
}

if (Test-Path -LiteralPath $TempRoot) {
    Remove-Item -LiteralPath $TempRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

try {
    # 1. devkitarm-rules
    Write-Host "[devkitpro] Downloading devkitarm-rules..." -ForegroundColor Cyan
    $RulesZip = Join-Path $TempRoot 'devkitarm-rules.zip'
    Download-Archive -Url $RulesZipUrl -OutFile $RulesZip
    $RulesExtracted = Extract-Zip -ZipFile $RulesZip -DestDir (Join-Path $TempRoot 'rules_ext')

    if (Test-Path -LiteralPath $RulesDir) { Remove-Item -LiteralPath $RulesDir -Recurse -Force }
    New-Item -ItemType Directory -Path $RulesDir -Force | Out-Null
    Get-ChildItem -LiteralPath $RulesExtracted -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $RulesDir -Recurse -Force
    }

    # 2. devkitarm-crtls
    Write-Host "[devkitpro] Downloading devkitarm-crtls..." -ForegroundColor Cyan
    $CrtsZip = Join-Path $TempRoot 'devkitarm-crtls.zip'
    Download-Archive -Url $CrtsZipUrl -OutFile $CrtsZip
    $CrtsExtracted = Extract-Zip -ZipFile $CrtsZip -DestDir (Join-Path $TempRoot 'crtls_ext')

    if (Test-Path -LiteralPath $CrtsDir) { Remove-Item -LiteralPath $CrtsDir -Recurse -Force }
    New-Item -ItemType Directory -Path $CrtsDir -Force | Out-Null
    Get-ChildItem -LiteralPath $CrtsExtracted -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $CrtsDir -Recurse -Force
    }

    # 3. Download devkitpro-newlib y compilar con make + arm-none-eabi
    Write-Host "[devkitpro] Downloading devkitpro-newlib..." -ForegroundColor Cyan
    $NewlibZip = Join-Path $TempRoot 'devkitpro-newlib.zip'
    Download-Archive -Url $NewlibZipUrl -OutFile $NewlibZip
    $NewlibExtracted = Extract-Zip -ZipFile $NewlibZip -DestDir (Join-Path $TempRoot 'newlib_ext')

    if (Test-Path -LiteralPath $NewlibSrcDir) { Remove-Item -LiteralPath $NewlibSrcDir -Recurse -Force }
    New-Item -ItemType Directory -Path $NewlibSrcDir -Force | Out-Null
    Get-ChildItem -LiteralPath $NewlibExtracted -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $NewlibSrcDir -Recurse -Force
    }

    $ShExe = Find-PosixShell
    if (-not $ShExe) {
        throw "No POSIX shell (sh.exe) found (e.g. Git for Windows or MSYS2). Cannot run newlib configure on Windows."
    }

    if (Test-Path -LiteralPath $NewlibBuildDir) { Remove-Item -LiteralPath $NewlibBuildDir -Recurse -Force }
    New-Item -ItemType Directory -Path $NewlibBuildDir -Force | Out-Null

    $OldPath = $env:PATH
    $OldCcTarget = $env:CC_FOR_TARGET
    $OldArTarget = $env:AR_FOR_TARGET
    $OldRanlibTarget = $env:RANLIB_FOR_TARGET
    $OldAsTarget = $env:AS_FOR_TARGET
    $OldLdTarget = $env:LD_FOR_TARGET

    try {
        $BuildToolsBin = Split-Path -Parent $MakeExe
        $NewlibTmpDir = Join-Path $NewlibBuildDir 'tmp'
        New-Item -ItemType Directory -Path $NewlibTmpDir -Force | Out-Null
        $NewlibTmpPosix = ($NewlibTmpDir -replace '\\', '/')

        $OldTmpDir = $env:TMPDIR
        $env:TMPDIR = $NewlibTmpPosix
        $env:PATH = "$ArmBinDir;$BuildToolsBin;$env:PATH"
        $env:CC_FOR_TARGET = 'arm-none-eabi-gcc'
        $env:AR_FOR_TARGET = 'arm-none-eabi-ar'
        $env:RANLIB_FOR_TARGET = 'arm-none-eabi-ranlib'
        $env:AS_FOR_TARGET = 'arm-none-eabi-as'
        $env:LD_FOR_TARGET = 'arm-none-eabi-ld'

        $SrcPosix = ($NewlibSrcDir -replace '\\', '/')
        Write-Host "[devkitpro] Configuring newlib..." -ForegroundColor Cyan
        Push-Location -LiteralPath $NewlibBuildDir
        try {
            & $ShExe "$SrcPosix/configure" --build=x86_64-w64-mingw32 --target=arm-none-eabi --disable-newlib-supplied-syscalls
            if ($LASTEXITCODE -ne 0) {
                throw "newlib configure failed (exit code $LASTEXITCODE)."
            }

            Write-Host "[devkitpro] Building newlib with make..." -ForegroundColor Cyan
            & $MakeExe
            if ($LASTEXITCODE -ne 0) {
                throw "newlib make failed (exit code $LASTEXITCODE)."
            }
        }
        finally {
            Pop-Location
        }
    }
    finally {
        $env:PATH = $OldPath
        $env:CC_FOR_TARGET = $OldCcTarget
        $env:AR_FOR_TARGET = $OldArTarget
        $env:RANLIB_FOR_TARGET = $OldRanlibTarget
        $env:AS_FOR_TARGET = $OldAsTarget
        $env:LD_FOR_TARGET = $OldLdTarget
    }

    Write-Host "[devkitpro] Ready at '$DevkitProRoot'." -ForegroundColor Green
    exit 0
}
finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}