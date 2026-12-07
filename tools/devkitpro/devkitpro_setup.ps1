param(
    [ValidateSet('', 'gba')]
    [string]$Target = 'gba'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$DevkitProRoot = $PSScriptRoot
$ProjectRoot = (Resolve-Path (Join-Path $DevkitProRoot '..\..')).Path

$Msys2Root = Join-Path $ProjectRoot 'tools\build-tools\msys64'
$Msys2UsrBin = Join-Path $Msys2Root 'usr\bin'
$Msys2Bash = Join-Path $Msys2UsrBin 'bash.exe'
$Msys2Pacman = Join-Path $Msys2UsrBin 'pacman.exe'
$Msys2Fstab = Join-Path $Msys2Root 'etc\fstab'
$Msys2PacmanConf = Join-Path $Msys2Root 'etc\pacman.conf'

$KeyringUrl = 'https://pkg.devkitpro.org/devkitpro-keyring.pkg.tar.zst'
$DevkitProKeyId = 'BC26F752D25B92CE272E0F44F7FD5492264BB9D0'

if (-not (Test-Path -LiteralPath $Msys2Pacman)) {
    throw "MSYS2 pacman.exe not found at '$Msys2Pacman'. Run 'setup.bat build-tools' first."
}
if (-not (Test-Path -LiteralPath $Msys2Bash)) {
    throw "MSYS2 bash.exe not found at '$Msys2Bash'. Run 'setup.bat build-tools' first."
}

New-Item -ItemType Directory -Path $DevkitProRoot -Force | Out-Null

function Convert-ToUnixPath {
    param([Parameter(Mandatory = $true)][string]$WindowsPath)
    return (($WindowsPath -replace '\\', '/') -replace '^([A-Za-z]):', { "/$($_.Groups[1].Value.ToLower())" })
}

function Ensure-OptDevkitProMount {
    param(
        [Parameter(Mandatory = $true)][string]$FstabPath,
        [Parameter(Mandatory = $true)][string]$TargetDevkitProDir
    )

    $UnixTarget = Convert-ToUnixPath -WindowsPath $TargetDevkitProDir
    $MountLine = "$UnixTarget /opt/devkitpro ntfs binary,posix=0,noacl,user 0 0"

    $FstabDir = Split-Path -Parent $FstabPath
    if (-not (Test-Path -LiteralPath $FstabDir)) {
        New-Item -ItemType Directory -Path $FstabDir -Force | Out-Null
    }

    $Existing = if (Test-Path -LiteralPath $FstabPath) { Get-Content -LiteralPath $FstabPath -Raw } else { '' }
    if ($Existing -notmatch '(?m)^\S+\s+/opt/devkitpro\s+') {
        $Prefix = if ($Existing.Length -gt 0 -and -not $Existing.EndsWith("`n")) { "`n" } else { '' }
        Set-Content -LiteralPath $FstabPath -Value ($Existing + $Prefix + $MountLine + "`n") -NoNewline
        Write-Host "[devkitpro] Mapped '$UnixTarget' -> '/opt/devkitpro' in etc/fstab." -ForegroundColor Cyan
    }
}

function Ensure-PacmanRepos {
    param([Parameter(Mandatory = $true)][string]$PacmanConfPath)

    if (-not (Test-Path -LiteralPath $PacmanConfPath)) {
        throw "pacman.conf not found at '$PacmanConfPath'."
    }

    $ConfText = Get-Content -LiteralPath $PacmanConfPath -Raw
    $Updated = $ConfText

    if ($Updated -notmatch '(?m)^\[dkp-libs\]') {
        $Updated += "`n[dkp-libs]`nServer = https://pkg.devkitpro.org/packages`n"
    }
    if ($Updated -notmatch '(?m)^\[dkp-windows\]') {
        $Updated += "`n[dkp-windows]`nServer = https://pkg.devkitpro.org/packages/windows/`$arch/`n"
    }

    if ($Updated -ne $ConfText) {
        Set-Content -LiteralPath $PacmanConfPath -Value $Updated -NoNewline
    }
}

function Invoke-Msys2 {
    param([Parameter(Mandatory = $true)][string]$BashCommand)

    $OldPath = $env:PATH
    try {
        $env:PATH = "$Msys2UsrBin;$OldPath"
        $env:MSYSTEM = 'MSYS'
        & $Msys2Bash -lc $BashCommand
        if ($LASTEXITCODE -ne 0) {
            throw "MSYS2 command failed (exit code $LASTEXITCODE): $BashCommand"
        }
    }
    finally {
        $env:PATH = $OldPath
    }
}

Ensure-OptDevkitProMount -FstabPath $Msys2Fstab -TargetDevkitProDir $DevkitProRoot
Ensure-PacmanRepos -PacmanConfPath $Msys2PacmanConf

Write-Host "[devkitpro] Installing devkitPro keyring and refreshing package databases..." -ForegroundColor Cyan
Invoke-Msys2 -BashCommand "pacman-key --recv $DevkitProKeyId --keyserver keyserver.ubuntu.com || true; pacman-key --lsign $DevkitProKeyId || true; pacman -U --noconfirm $KeyringUrl; pacman-key --populate devkitpro || true; pacman -Sy --noconfirm"

if ($Target -eq 'gba') {
    Write-Host "[devkitpro] Target 'gba' detected: installing 'gba-dev' via pacman..." -ForegroundColor Cyan
    Invoke-Msys2 -BashCommand 'pacman -S --needed --noconfirm gba-dev'
}

Write-Host "[devkitpro] Completed at '$DevkitProRoot'." -ForegroundColor Green
exit 0