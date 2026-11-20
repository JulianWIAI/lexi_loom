<#
.SYNOPSIS
    Pushes every *.db in -SourceDir to the app debug folder on an Android device.

.DESCRIPTION
    Copies all *.db files from the pipeline output folder to the app document
    directory (app_flutter/lexiloom_debug) so PackManager picks them up on the
    next flutter run (debug build only).

    Push path:
      1. adb push <file> /data/local/tmp/lexiloom_push/<file>
      2. run-as <pkg> cp /data/local/tmp/lexiloom_push/<file> app_flutter/lexiloom_debug/<file>
      3. adb shell rm /data/local/tmp/lexiloom_push/<file>

    After all files are copied, prints a size-comparison table.  Exits with
    code 1 when any file is missing on the device or has a size mismatch.

    adb resolution order:
      1. -AdbPath parameter
      2. $env:ANDROID_HOME\platform-tools\adb.exe
      3. $env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe

.PARAMETER SourceDir
    Folder containing the *.db files to push.
    Default: ..\..\data-pipeline\out\app (relative to this script's location).

.PARAMETER AdbPath
    Full path to adb.exe.  Overrides auto-detection.

.PARAMETER DeviceId
    adb device serial (from 'adb devices').  Required only when multiple
    devices are connected.

.PARAMETER Clear
    Removes lexiloom_debug on the device so the app reverts to fixture packs.

.PARAMETER WhatIf
    Prints what would be done without touching the device.

.EXAMPLE
    .\push_debug_packs.ps1
    .\push_debug_packs.ps1 -SourceDir C:\lexiloom-out
    .\push_debug_packs.ps1 -Clear
    .\push_debug_packs.ps1 -WhatIf
#>
param(
    [string]$SourceDir = "",
    [string]$AdbPath   = "",
    [string]$DeviceId  = "",
    [switch]$Clear,
    [switch]$WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# -- Constants -----------------------------------------------------------------

# applicationId from app/android/app/build.gradle.kts
$PackageId = "com.julianwiai.lexiloom"

# path_provider returns Context.getFilesDir()/app_flutter on Android.
# Under run-as the working root is /data/data/<pkg>/files/, so the sub-path
# is just app_flutter (NOT files/app_flutter which would double the prefix).
$DebugDir  = "app_flutter/lexiloom_debug"
$TmpDir    = "/data/local/tmp/lexiloom_push"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
if ($SourceDir -eq "") {
    $SourceDir = Join-Path $ScriptDir "..\..\data-pipeline\out\app"
}

# -- Resolve adb ---------------------------------------------------------------

if ($AdbPath -eq "") {
    # Try ANDROID_HOME first, then the standard SDK location.
    # Build the list imperatively — PS 5.1 does not support if-expressions
    # inside array literals.
    $Candidates = @(Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe")
    if ($env:ANDROID_HOME) {
        $Candidates = @(Join-Path $env:ANDROID_HOME "platform-tools\adb.exe") + $Candidates
    }
    foreach ($c in $Candidates) {
        if ($c -and (Test-Path $c)) { $AdbPath = $c; break }
    }
}
if ($AdbPath -eq "" -or -not (Test-Path $AdbPath)) {
    Write-Error "adb not found. Install Android SDK platform-tools or pass -AdbPath."
    exit 1
}

Write-Host "adb: $AdbPath"

# -- Device selection ----------------------------------------------------------

$DeviceArgs = if ($DeviceId) { @("-s", $DeviceId) } else { @() }

$adbOut = & $AdbPath devices
$connected = @($adbOut | Where-Object { $_ -match "^\S+\s+device$" })
if ($connected.Count -eq 0) {
    Write-Error "No Android device connected. Enable USB debugging and try again."
    exit 1
}
if (-not $DeviceId -and $connected.Count -gt 1) {
    Write-Error "Multiple devices connected. Pass -DeviceId. Devices:`n$($connected -join "`n")"
    exit 1
}

# -- Verify debug build installed on device ------------------------------------

if (-not $WhatIf) {
    $runAsTest = & $AdbPath @DeviceArgs shell "run-as $PackageId echo ok 2>&1"
    if ($runAsTest -notmatch "ok") {
        Write-Error @"
App '$PackageId' not installed as a debug build.
run-as output: $runAsTest
Install first:  flutter run  (or flutter install --debug)
"@
        exit 1
    }
}

# -- Clear mode ----------------------------------------------------------------

if ($Clear) {
    if ($WhatIf) {
        Write-Host "[WhatIf] Would remove $DebugDir on device."
        exit 0
    }
    Write-Host "Removing $DebugDir ..."
    & $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'rm -rf $DebugDir'"
    Write-Host "Done. The app will use fixture packs on next launch."
    exit 0
}

# -- Discover source files -----------------------------------------------------

try {
    $SourceDir = (Resolve-Path $SourceDir).Path
} catch {
    Write-Error "Source folder not found: $SourceDir"
    exit 1
}

$DbFiles = @(Get-ChildItem -Path $SourceDir -Filter "*.db" -File)
if ($DbFiles.Count -eq 0) {
    Write-Error "No *.db files found in $SourceDir"
    exit 1
}

Write-Host "Source: $SourceDir"
Write-Host "Files to push: $($DbFiles.Count)"
Write-Host ""

if ($WhatIf) {
    Write-Host "[WhatIf] Would push:"
    foreach ($f in $DbFiles) {
        $mb = [math]::Round($f.Length / 1MB, 1)
        Write-Host "  $($f.Name)  ($mb MB)"
    }
    Write-Host "[WhatIf] Target: run-as $PackageId -> $DebugDir"
    exit 0
}

# -- Build_id consistency check ------------------------------------------------
# Read meta.build_id from each .db via Python and refuse to push when files
# are from different pipeline runs.  Files with no build_id key are fixtures
# and are exempt from the check.  Requires Python 3 on PATH; if unavailable,
# prints a warning and skips the check rather than blocking the push.

function Get-DbBuildId {
    param([string]$DbPath)
    # Locate Python 3 on PATH.
    $py = $null
    foreach ($cmd in @("python", "python3")) {
        try {
            $ver = & $cmd --version 2>&1 | Out-String
            if ($ver -match "Python 3") { $py = $cmd; break }
        } catch { }
    }
    if ($null -eq $py) { return $null }

    # Write a one-shot script to a temp file to avoid PS quoting issues.
    $tmp = [System.IO.Path]::GetTempFileName() + ".py"
    Set-Content -Path $tmp -Encoding utf8 -Value @'
import sqlite3, sys
try:
    con = sqlite3.connect(sys.argv[1])
    row = con.execute("SELECT value FROM meta WHERE key='build_id'").fetchone()
    print(row[0] if row else "")
except Exception:
    print("")
'@
    try {
        $result = & $py $tmp $DbPath 2>&1 | Out-String
        return $result.Trim()
    } catch {
        return ""
    } finally {
        Remove-Item -Path $tmp -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "Checking build_id consistency ..."
$buildIdMap = @{}
$pythonAvailable = $true

foreach ($f in $DbFiles) {
    $bid = Get-DbBuildId -DbPath $f.FullName
    if ($null -eq $bid) { $pythonAvailable = $false; break }
    $buildIdMap[$f.Name] = $bid
}

if (-not $pythonAvailable) {
    Write-Host "  WARNING: Python 3 not found — skipping build_id check."
} else {
    # Files with an empty build_id are fixtures and are exempt from the check.
    $nonEmpty = @($buildIdMap.GetEnumerator() | Where-Object { $_.Value -ne "" })
    if ($nonEmpty.Count -eq 0) {
        Write-Host "  Skipped (no build_id in any file — fixture mode)."
    } else {
        $distinctIds = @($nonEmpty | ForEach-Object { $_.Value } | Sort-Object -Unique)
        if ($distinctIds.Count -gt 1) {
            Write-Host ""
            Write-Host "ERROR: build_id mismatch — these files are from different pipeline runs:" -ForegroundColor Red
            foreach ($name in ($buildIdMap.Keys | Sort-Object)) {
                $bid = $buildIdMap[$name]
                $display = if ($bid -eq "") { "(no build_id — fixture)" } else { $bid }
                Write-Host ("  {0,-30}  {1}" -f $name, $display)
            }
            Write-Error "Push aborted. Run the pipeline again to get a consistent set of files."
            exit 1
        } else {
            Write-Host "  build_id OK: $($distinctIds[0])"
        }
    }
}

Write-Host ""

# -- Step 1: push to device temp folder ----------------------------------------

Write-Host "Step 1/3 - copying to device /tmp ..."
& $AdbPath @DeviceArgs shell "mkdir -p $TmpDir"

foreach ($f in $DbFiles) {
    $mb = [math]::Round($f.Length / 1MB, 1)
    Write-Host "  push  $($f.Name)  ($mb MB)"
    & $AdbPath @DeviceArgs push $f.FullName "$TmpDir/$($f.Name)"
}

# -- Step 2: install into app documents folder ---------------------------------

Write-Host ""
Write-Host "Step 2/3 - installing into app documents ..."
& $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'mkdir -p $DebugDir'"

foreach ($f in $DbFiles) {
    $name = $f.Name
    & $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'cp $TmpDir/$name $DebugDir/$name && chmod 644 $DebugDir/$name'"
    & $AdbPath @DeviceArgs shell "rm -f $TmpDir/$name"
}

# Clean up tmp dir if empty.
& $AdbPath @DeviceArgs shell "rmdir $TmpDir 2>/dev/null; true"

# -- Step 3: verify sizes ------------------------------------------------------

Write-Host ""
Write-Host "Step 3/3 - verifying sizes ..."
Write-Host ""
Write-Host ("{0,-30}  {1,10}  {2,10}  {3}" -f "Name", "Source (B)", "Device (B)", "Status")
Write-Host ("{0,-30}  {1,10}  {2,10}  {3}" -f "----", "----------", "----------", "------")

$anyMismatch = $false
foreach ($f in $DbFiles) {
    $name       = $f.Name
    $sourceSize = $f.Length

    # ls -la output: 'permissions links owner group size date name'
    $lsLine = & $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'ls -la $DebugDir/$name 2>/dev/null'"
    $deviceSize = 0
    if ($lsLine -match "\s+(\d+)\s+\w{3}\s+\d+\s+\d+:\d+\s+") {
        $deviceSize = [long]$Matches[1]
    } elseif ($lsLine -match "\s+(\d+)\s+\d{4}-\d{2}-\d{2}") {
        $deviceSize = [long]$Matches[1]
    }

    $status = if ($deviceSize -eq 0) {
        $anyMismatch = $true
        "MISSING"
    } elseif ($deviceSize -eq $sourceSize) {
        "OK"
    } else {
        $anyMismatch = $true
        "MISMATCH"
    }

    Write-Host ("{0,-30}  {1,10}  {2,10}  {3}" -f $name, $sourceSize, $deviceSize, $status)
}

Write-Host ""
if ($anyMismatch) {
    Write-Error "One or more files are missing or have a size mismatch. Check adb output above."
    exit 1
}

Write-Host @"
All files verified OK. Next steps:
  flutter run
Watch logcat for:
  [LexiLoom] base_app.db  (debug): concepts=N, languages=M, X KB
  [LexiLoom] pack_en.db   (debug): lemmas=N, X KB
  [LexiLoom] firstPage: N ms  (50 headwords)
  [LexiLoom] search "ba": N ms  (20 headwords)

To return to fixture packs:
  .\push_debug_packs.ps1 -Clear
"@
