# bloodtls one-line installer for Windows (PowerShell)
# Usage:
#   irm https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.ps1 | iex
#   $env:BLOODTLS_UNINSTALL="1"; irm https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.ps1 | iex
[CmdletBinding()]
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'

$Repo = if ($env:BLOODTLS_REPO) { $env:BLOODTLS_REPO } else { 'doganaydindev/bloodtls' }
$InstallRoot = if ($env:BLOODTLS_INSTALL_DIR) { $env:BLOODTLS_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA 'bloodtls' }
$BinDir = Join-Path $InstallRoot 'bin'
$StartMenuShortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'bloodtls.lnk'

if ($Uninstall -or $env:BLOODTLS_UNINSTALL -eq '1') {
    Write-Host 'Removing bloodtls...'
    if (Test-Path $StartMenuShortcut) { Remove-Item -Force $StartMenuShortcut }
    if (Test-Path $InstallRoot) { Remove-Item -Recurse -Force $InstallRoot }
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($userPath) {
        $parts = $userPath.Split(';') | Where-Object { $_ -and ($_ -ne $BinDir) }
        [Environment]::SetEnvironmentVariable('Path', ($parts -join ';'), 'User')
    }
    Write-Host 'bloodtls removed.'
    return
}

$Arch = switch ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture) {
    'X64'   { 'x86_64' }
    'Arm64' { 'aarch64' }
    default { throw "Unsupported architecture: $([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture)" }
}

$Version = $env:BLOODTLS_VERSION
if (-not $Version) {
    if ($env:BLOODTLS_BASE_URL) {
        try {
            $Version = (Invoke-RestMethod -Uri "$($env:BLOODTLS_BASE_URL.TrimEnd('/'))/latest.txt").Trim()
        } catch {}
    }
    if (-not $Version) {
        $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{ 'User-Agent' = 'bloodtls-installer' }
        $Version = $rel.tag_name
    }
}
$Version = $Version.TrimStart('v')
if (-not $Version) { throw 'Could not determine latest bloodtls version. Set $env:BLOODTLS_VERSION and retry.' }

$Asset = "bloodtls-v$Version-windows-$Arch.zip"
$BaseUrl = if ($env:BLOODTLS_BASE_URL) { $env:BLOODTLS_BASE_URL.TrimEnd('/') } else { "https://github.com/$Repo/releases/download/v$Version" }

$TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("bloodtls-install-" + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $TmpDir | Out-Null

try {
    Write-Host "Getting bloodtls $Version (windows-$Arch)..."
    $ZipPath = Join-Path $TmpDir $Asset
    $SumsPath = Join-Path $TmpDir 'checksums.txt'
    Invoke-WebRequest -Uri "$BaseUrl/$Asset" -OutFile $ZipPath
    Invoke-WebRequest -Uri "$BaseUrl/checksums.txt" -OutFile $SumsPath

    $Expected = $null
    foreach ($line in Get-Content $SumsPath) {
        $parts = $line.Trim() -split '\s+'
        if ($parts.Length -ge 2 -and ($parts[1] -eq $Asset -or $parts[1] -eq "*$Asset")) {
            $Expected = $parts[0].ToLowerInvariant()
            break
        }
    }
    if (-not $Expected) { throw "No checksum entry found for $Asset in checksums.txt" }
    $Actual = (Get-FileHash -Path $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Actual -ne $Expected) { throw "SHA-256 mismatch for $Asset (expected $Expected, got $Actual)" }
    Write-Host 'Verified SHA-256.'

    $ExtractDir = Join-Path $TmpDir 'extract'
    Expand-Archive -Path $ZipPath -DestinationPath $ExtractDir -Force
    $Nested = Join-Path $ExtractDir "bloodtls-v$Version-windows-$Arch"
    $Root = if (Test-Path $Nested) { $Nested } else { $ExtractDir }

    New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
    Copy-Item -Force (Join-Path $Root 'bloodtls.exe') (Join-Path $BinDir 'bloodtls.exe')
    $GuiSrc = Join-Path $Root 'bloodtls-gui.exe'
    if (Test-Path $GuiSrc) {
        $GuiDst = Join-Path $BinDir 'bloodtls-gui.exe'
        Copy-Item -Force $GuiSrc $GuiDst
        $ws = New-Object -ComObject WScript.Shell
        $sc = $ws.CreateShortcut($StartMenuShortcut)
        $sc.TargetPath = $GuiDst
        $sc.WorkingDirectory = $BinDir
        $IconSrc = Join-Path $Root 'assets\icons\bloodtls.ico'
        if (Test-Path $IconSrc) {
            $IconDst = Join-Path $InstallRoot 'bloodtls.ico'
            Copy-Item -Force $IconSrc $IconDst
            $sc.IconLocation = $IconDst
        }
        $sc.Save()
    }

    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath -or ($userPath.Split(';') -notcontains $BinDir)) {
        $newPath = if ($userPath) { "$userPath;$BinDir" } else { $BinDir }
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        $env:Path = "$env:Path;$BinDir"
        Write-Host "Added $BinDir to your user PATH (restart your terminal to use 'bloodtls')."
    }

    Write-Host "bloodtls $Version is installed in $BinDir."
} finally {
    Remove-Item -Recurse -Force $TmpDir -ErrorAction SilentlyContinue
}

