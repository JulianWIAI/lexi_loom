<#
.SYNOPSIS
    Pushes real pipeline packs to the debug folder on an Android device.

.DESCRIPTION
    Copies base_app.db and pack_en/de/es.db from the pipeline output folder
    to the app's lexiloom_debug documents subfolder so PackManager picks them
    up on the next flutter run (debug build only).

    PackManager refuses to load pack_*.db files without a matching base_app.db
    to prevent silent data corruption from concept ID mismatches.

.PARAMETER SourceDir
    Folder containing base_app.db, pack_en.db, pack_de.db, pack_es.db.
    Default: ..\data-pipeline\out\app (relative to this script's location).

.PARAMETER DeviceId
    adb device serial (from 'adb devices'). Required only when multiple
    devices are connected.

.PARAMETER Clear
    Removes the debug folder so the app reverts to built-in fixture packs.

.EXAMPLE
    .\push_debug_packs.ps1
    .\push_debug_packs.ps1 -SourceDir C:\lexiloom-out
    .\push_debug_packs.ps1 -Clear
#>
param(
    [string]$SourceDir = "",
    [string]$DeviceId  = "",
    [switch]$Clear
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# -- Constants -----------------------------------------------------------------

# applicationId from app/android/app/build.gradle.kts
$PackageId = "com.julianwiai.lexiloom"
# path_provider returns Context.getFilesDir()/app_flutter on Android;
# under run-as the working root is /data/data/<pkg>/, so the path is files/app_flutter.
$AppDocsDir = "files/app_flutter"
$DebugDir   = "$AppDocsDir/lexiloom_debug"
$TmpDir     = "/data/local/tmp/lexiloom_debug_push"

$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Definition
if ($SourceDir -eq "") {
    $SourceDir = Join-Path $ScriptDir "..\..\data-pipeline\out\app"
}

# -- Find adb ------------------------------------------------------------------

$AdbPath = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $AdbPath)) {
    Write-Error "adb not found at '$AdbPath'. Install Android SDK platform-tools."
    exit 1
}

# -- Device selection ----------------------------------------------------------

$DeviceArgs = if ($DeviceId) { @("-s", $DeviceId) } else { @() }

$adbOutput = & $AdbPath devices
$connectedDevices = $adbOutput | Where-Object { $_ -match "^\S+\s+device$" }
if ($null -eq $connectedDevices -or @($connectedDevices).Count -eq 0) {
    Write-Error "No Android device connected. Enable USB debugging and try again."
    exit 1
}
if (-not $DeviceId -and @($connectedDevices).Count -gt 1) {
    Write-Error "Multiple devices connected. Specify -DeviceId. Devices:`n$($connectedDevices -join "`n")"
    exit 1
}

# -- Verify debug build installed ----------------------------------------------

$runAsTest = & $AdbPath @DeviceArgs shell "run-as $PackageId echo ok 2>&1"
if ($runAsTest -notmatch "ok") {
    Write-Error @"
App '$PackageId' is not installed as a debug build on the connected device.
run-as output: $runAsTest
Install a debug APK first:  flutter run  (or flutter install --debug).
"@
    exit 1
}

# -- Clear mode ----------------------------------------------------------------

if ($Clear) {
    Write-Host "Removing debug folder '$DebugDir'..."
    & $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'rm -rf $DebugDir'"
    Write-Host "Done. The app will use fixture packs on next launch."
    exit 0
}

# -- Validate source files -----------------------------------------------------

$Files = @("base_app.db", "pack_en.db", "pack_de.db", "pack_es.db")
try {
    $SourceDir = (Resolve-Path $SourceDir).Path
} catch {
    Write-Error "Source folder not found: $SourceDir"
    exit 1
}
foreach ($f in $Files) {
    if (-not (Test-Path (Join-Path $SourceDir $f))) {
        Write-Error "File not found: $(Join-Path $SourceDir $f)"
        exit 1
    }
}

# -- Push to device ------------------------------------------------------------

Write-Host "Source: $SourceDir"
Write-Host ""
Write-Host "Step 1/3 - copying files to device temp folder..."
& $AdbPath @DeviceArgs shell "mkdir -p $TmpDir"
foreach ($f in $Files) {
    $sizeMb = [math]::Round((Get-Item (Join-Path $SourceDir $f)).Length / 1MB, 1)
    Write-Host "  push  $f  ($sizeMb MB)"
    & $AdbPath @DeviceArgs push (Join-Path $SourceDir $f) "$TmpDir/$f"
}

Write-Host ""
Write-Host "Step 2/3 - installing into app documents folder..."
& $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'mkdir -p $DebugDir'"
foreach ($f in $Files) {
    & $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'cp $TmpDir/$f $DebugDir/$f && chmod 644 $DebugDir/$f'"
}
& $AdbPath @DeviceArgs shell "rm -rf $TmpDir"

Write-Host ""
Write-Host "Step 3/3 - verifying (sizes in bytes):"
& $AdbPath @DeviceArgs shell "run-as $PackageId sh -c 'ls -la $DebugDir'"

Write-Host @"

Done. Next steps:
  flutter run
Watch logcat for:
  [LexiLoom] base_app.db (debug): concepts=N, languages=M, X KB
  [LexiLoom] pack_en.db  (debug): lemmas=N, X KB
  [LexiLoom] firstPage: N ms  (50 headwords)
  [LexiLoom] search "ba": N ms  (20 headwords)

To return to fixture packs:
  .\push_debug_packs.ps1 -Clear
"@
