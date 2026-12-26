<#
.SYNOPSIS
  ModdyLauncher Native Installer & Updater (Windows PowerShell)

.DESCRIPTION
  Official URL: https://moddycraft.github.io/ModdyLauncher-Web/install.ps1
  Repository:   https://github.com/ModdyCraft/ModdyLauncher

  What this script does:
    1. Queries the GitHub Releases API for the latest Windows portable .zip
       (or .msi fallback).
    2. Checks existing installation (%LOCALAPPDATA%\Programs\ModdyLauncher or
       Program Files) and skips if already up to date.
    3. Detects if ModdyLauncher is running (Get-Process) and asks before closing.
    4. Installs to user-writable %LOCALAPPDATA%\Programs\ModdyLauncher by default
       to avoid unnecessary UAC prompts. Only requests Administrator elevation
       (explaining why and which exact path) if writing to a protected directory.
    5. Downloads to %TEMP%, extracts with Expand-Archive, swaps application files
       cleanly without touching user data (%USERPROFILE%\.ModdyLauncher), updates
       the Start Menu shortcut, and cleans up temporary files.

.EXAMPLE
  irm https://moddycraft.github.io/ModdyLauncher-Web/install.ps1 | iex
#>

[CmdletBinding()]
param(
  [string]$InstallDir = "",
  [switch]$Force,
  [switch]$Yes,
  [switch]$Help
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repo = "ModdyCraft/ModdyLauncher"
$ApiUrl = "https://api.github.com/repos/$Repo/releases/latest"
$ReleasesUrl = "https://github.com/$Repo/releases"
$VersionFileName = ".moddylauncher-version"

function Write-Info    ([string]$Msg) { Write-Host "[info] " -ForegroundColor Cyan -NoNewline; Write-Host $Msg }
function Write-Ok      ([string]$Msg) { Write-Host "[ok]   " -ForegroundColor Green -NoNewline; Write-Host $Msg }
function Write-WarnMsg ([string]$Msg) { Write-Host "[warn] " -ForegroundColor Yellow -NoNewline; Write-Host $Msg }
function Write-ErrMsg  ([string]$Msg) { Write-Host "[err]  " -ForegroundColor Red -NoNewline; Write-Host $Msg }

if ($Help) {
  Write-Host @"
ModdyLauncher Native Installer & Updater (Windows PowerShell)

Usage:
  irm https://moddycraft.github.io/ModdyLauncher-Web/install.ps1 | iex

Options (when running locally):
  -InstallDir <path>   Custom installation directory
  -Force               Reinstall even if already on the latest version
  -Yes                 Accept prompts automatically (non-interactive)
  -Help                Show this help message
"@
  exit 0
}

function Confirm-Action {
  param(
    [string]$Prompt,
    [bool]$DefaultYes = $false
  )
  if ($Yes) {
    Write-Host "$Prompt [auto: y]"
    return $true
  }
  $suffix = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
  $reply = Read-Host "$Prompt $suffix"
  if ([string]::IsNullOrWhiteSpace($reply)) { return $DefaultYes }
  return ($reply.Trim().ToLower() -in @("y", "yes", "s", "si"))
}

function Normalize-Version ([string]$Ver) {
  if ([string]::IsNullOrWhiteSpace($Ver)) { return "" }
  return ($Ver.Trim() -replace '^[vV]', '')
}

function Test-DirectoryWritable ([string]$Path) {
  $check = $Path
  while (-not (Test-Path $check) -and $check) {
    $parent = Split-Path -Parent $check
    if ($parent -eq $check) { break }
    $check = $parent
  }
  if (-not $check -or -not (Test-Path $check)) { return $false }
  $probe = Join-Path $check (".moddy_write_test_" + [Guid]::NewGuid().ToString("N"))
  try {
    New-Item -ItemType File -Path $probe -Force | Out-Null
    Remove-Item -Path $probe -Force -ErrorAction SilentlyContinue
    return $true
  } catch {
    return $false
  }
}

function Test-IsAdministrator {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ------------------------------------------------------------------------------
# 1. Latest Release & Architecture Detection
# ------------------------------------------------------------------------------
$rawArch = $env:PROCESSOR_ARCHITECTURE
switch -Wildcard ($rawArch) {
  "AMD64"  { $Arch = "x64" }
  "x86_64" { $Arch = "x64" }
  "ARM64"  { $Arch = "arm64" }
  default  {
    Write-ErrMsg "Unsupported Windows architecture: $rawArch."
    exit 1
  }
}
Write-Info "Detected platform: Windows ($Arch)"
Write-Info "Checking latest ModdyLauncher release from GitHub..."

$headers = @{
  "Accept"     = "application/vnd.github+json"
  "User-Agent" = "ModdyLauncher-Installer"
}

try {
  $release = Invoke-RestMethod -Uri $ApiUrl -Headers $headers -Method Get
} catch {
  $statusCode = $null
  if ($_.Exception.Response) { $statusCode = [int]$_.Exception.Response.StatusCode }
  if ($statusCode -in @(403, 429)) {
    Write-ErrMsg "GitHub API rate limit reached (HTTP $statusCode). Please try again later or download manually from $ReleasesUrl"
  } else {
    Write-ErrMsg "Failed to fetch release metadata from GitHub. Check your internet connection or visit $ReleasesUrl"
  }
  exit 1
}

$LatestTag = $release.tag_name
$LatestVersion = Normalize-Version $LatestTag
if (-not $LatestVersion) {
  Write-ErrMsg "Could not parse latest release version from GitHub API."
  exit 1
}

# Prefer portable .zip; fall back to .msi if no .zip is published
$asset = $release.assets | Where-Object {
  $n = $_.name.ToLower()
  $n.Contains("win") -and $n.Contains($Arch) -and $n.EndsWith(".zip")
} | Select-Object -First 1

$IsMsiFallback = $false
if (-not $asset) {
  $asset = $release.assets | Where-Object {
    $n = $_.name.ToLower()
    $n.Contains("win") -and $n.Contains($Arch) -and $n.EndsWith(".msi")
  } | Select-Object -First 1
  if ($asset) { $IsMsiFallback = $true }
}

if (-not $asset) {
  Write-ErrMsg "No Windows ($Arch) release asset found in $LatestTag. Visit $ReleasesUrl for available builds."
  exit 1
}

Write-Info "Latest release: $LatestTag ($($asset.name))"

# ------------------------------------------------------------------------------
# Existing Installation & Version Check
# ------------------------------------------------------------------------------
$DefaultUserDir = Join-Path $env:LOCALAPPDATA "Programs\ModdyLauncher"
$ProgramFilesDir = Join-Path $env:ProgramFiles "ModdyLauncher"

if ([string]::IsNullOrWhiteSpace($InstallDir)) {
  if (Test-Path $DefaultUserDir) {
    $InstallDir = $DefaultUserDir
  } elseif (Test-Path $ProgramFilesDir) {
    $InstallDir = $ProgramFilesDir
  } else {
    $InstallDir = $DefaultUserDir
  }
}

$InstalledVersion = ""
if (Test-Path $InstallDir) {
  $verFile = Join-Path $InstallDir $VersionFileName
  if (Test-Path $verFile) {
    $InstalledVersion = Normalize-Version (Get-Content -Path $verFile -Raw -ErrorAction SilentlyContinue)
  } else {
    $exeCandidate = Join-Path $InstallDir "ModdyLauncher.exe"
    if (Test-Path $exeCandidate) {
      try {
        $fvi = (Get-Item $exeCandidate).VersionInfo
        $InstalledVersion = Normalize-Version ($fvi.ProductVersion -or $fvi.FileVersion)
      } catch {}
    }
  }

  if ($InstalledVersion) {
    Write-Info "Existing installation found at $InstallDir (v$InstalledVersion)"
    if (($InstalledVersion -eq $LatestVersion) -and (-not $Force)) {
      Write-Ok "ModdyLauncher is already up to date (v$InstalledVersion). No changes needed."
      exit 0
    }
    Write-Info "Update available: v$InstalledVersion -> v$LatestVersion"
  } else {
    Write-Info "Existing installation found at $InstallDir (version unknown). Will update to v$LatestVersion."
  }
} else {
  Write-Info "ModdyLauncher will be installed to: $InstallDir"
}

# ------------------------------------------------------------------------------
# 2. Running Process Handling
# ------------------------------------------------------------------------------
$runningProcs = Get-Process -Name "ModdyLauncher" -ErrorAction SilentlyContinue
if ($runningProcs) {
  Write-WarnMsg "ModdyLauncher is currently running (PID(s): $(($runningProcs | ForEach-Object { $_.Id }) -join ', '))."
  if (Confirm-Action -Prompt "Close ModdyLauncher gracefully before updating?" -DefaultYes $false) {
    Write-Info "Requesting graceful close..."
    foreach ($p in $runningProcs) {
      try { $null = $p.CloseMainWindow() } catch {}
    }
    Start-Sleep -Seconds 3
    $stillRunning = Get-Process -Name "ModdyLauncher" -ErrorAction SilentlyContinue
    if ($stillRunning) {
      Write-WarnMsg "ModdyLauncher is still running."
      if (Confirm-Action -Prompt "Force close ModdyLauncher now?" -DefaultYes $false) {
        $stillRunning | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
      } else {
        Write-ErrMsg "Aborted. Please close ModdyLauncher manually and run the installer again."
        exit 1
      }
    }
    Write-Ok "ModdyLauncher closed."
  } else {
    Write-ErrMsg "Aborted. Please close ModdyLauncher manually and run the installer again."
    exit 1
  }
}

# ------------------------------------------------------------------------------
# 3. Fast Privilege Handling
# ------------------------------------------------------------------------------
if (-not $IsMsiFallback -and -not (Test-DirectoryWritable $InstallDir)) {
  if (-not (Test-IsAdministrator)) {
    Write-Host ""
    Write-WarnMsg "Administrator permissions (UAC) are required."
    Write-Host "  Reason: The target directory is not writable by your current user ($env:USERNAME)."
    Write-Host "  Target: $InstallDir"
    Write-Host ""
    Write-Info "Tip: To install without Administrator rights, use: $DefaultUserDir"
    if (-not (Confirm-Action -Prompt "Request Administrator permissions to modify $InstallDir?" -DefaultYes $false)) {
      Write-ErrMsg "Installation cancelled."
      exit 1
    }
    $scriptUrl = "https://moddycraft.github.io/ModdyLauncher-Web/install.ps1"
    $elevCmd = "& { `$s = Invoke-RestMethod '$scriptUrl'; & ([ScriptBlock]::Create(`$s)) -InstallDir '$InstallDir' " + $(if ($Force) { "-Force " } else { "" }) + $(if ($Yes) { "-Yes" } else { "" }) + " }"
    Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", $elevCmd)
    exit 0
  }
}

# ------------------------------------------------------------------------------
# 4. Fast Portable Replace (or .msi fallback)
# ------------------------------------------------------------------------------
$TmpDir = Join-Path $env:TEMP ("moddylauncher-install-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null

try {
  $ArchivePath = Join-Path $TmpDir $asset.name
  Write-Info "Downloading $($asset.name)..."
  $prevProgress = $ProgressPreference
  $ProgressPreference = "SilentlyContinue"
  try {
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $ArchivePath -UseBasicParsing
  } finally {
    $ProgressPreference = $prevProgress
  }

  if ($IsMsiFallback) {
    Write-Info "Launching Windows Installer (.msi)..."
    Start-Process -FilePath "msiexec.exe" -ArgumentList @("/i", "`"$ArchivePath`"") -Wait
    Write-Ok "ModdyLauncher v$LatestVersion installer finished."
    exit 0
  }

  $ExtractDir = Join-Path $TmpDir "extract"
  New-Item -ItemType Directory -Path $ExtractDir -Force | Out-Null

  Write-Info "Extracting archive..."
  Expand-Archive -Path $ArchivePath -DestinationPath $ExtractDir -Force

  $topEntries = Get-ChildItem -Path $ExtractDir
  if ($topEntries.Count -eq 1 -and $topEntries[0].PSIsContainer) {
    $PayloadSrc = $topEntries[0].FullName
  } else {
    $PayloadSrc = $ExtractDir
  }

  $ParentDir = Split-Path -Parent $InstallDir
  if (-not (Test-Path $ParentDir)) {
    New-Item -ItemType Directory -Path $ParentDir -Force | Out-Null
  }

  $StageDir = "$InstallDir.new.$PID"
  $BackupDir = "$InstallDir.bak.$PID"

  Write-Info "Installing to $InstallDir (user data in $env:USERPROFILE\.ModdyLauncher is never touched)..."
  if (Test-Path $StageDir)  { Remove-Item -Path $StageDir -Recurse -Force }
  if (Test-Path $BackupDir) { Remove-Item -Path $BackupDir -Recurse -Force }

  Copy-Item -Path $PayloadSrc -Destination $StageDir -Recurse -Force
  Set-Content -Path (Join-Path $StageDir $VersionFileName) -Value $LatestVersion -Encoding UTF8

  $hadExisting = Test-Path $InstallDir
  if ($hadExisting) {
    Move-Item -Path $InstallDir -Destination $BackupDir -Force
  }

  try {
    Move-Item -Path $StageDir -Destination $InstallDir -Force
  } catch {
    Write-ErrMsg "Failed to move new version into place. Rolling back..."
    if ($hadExisting -and (Test-Path $BackupDir)) {
      Move-Item -Path $BackupDir -Destination $InstallDir -Force -ErrorAction SilentlyContinue
    }
    throw
  }

  if (Test-Path $BackupDir) {
    Remove-Item -Path $BackupDir -Recurse -Force -ErrorAction SilentlyContinue
  }

  # Create/update user-local Start Menu shortcut (no Admin required)
  $ExePath = Join-Path $InstallDir "ModdyLauncher.exe"
  if (Test-Path $ExePath) {
    try {
      $StartMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
      $ShortcutPath = Join-Path $StartMenuDir "ModdyLauncher.lnk"
      $WshShell = New-Object -ComObject WScript.Shell
      $Shortcut = $WshShell.CreateShortcut($ShortcutPath)
      $Shortcut.TargetPath = $ExePath
      $Shortcut.WorkingDirectory = $InstallDir
      $Shortcut.Description = "ModdyLauncher — Open Source Minecraft Launcher"
      $Shortcut.Save()
      Write-Info "Start Menu shortcut updated: $ShortcutPath"
    } catch {
      Write-WarnMsg "Could not create Start Menu shortcut (non-fatal): $_"
    }
  }

  Write-Host ""
  Write-Ok "ModdyLauncher v$LatestVersion installed successfully!"
  Write-Host "  Location: $InstallDir"
  if (Test-Path $ExePath) {
    Write-Host "  Launch:   $ExePath"
  }
  Write-Host ""
} finally {
  if (Test-Path $TmpDir) {
    Remove-Item -Path $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
