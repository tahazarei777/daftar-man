[CmdletBinding()]
param(
    [string]$Gradle = '',
    [string]$InfrastructureRoot = '',
    [switch]$JavaOnly,
    [switch]$CheckHost,
    [switch]$Verify,
    [switch]$WaitForRust,
    [switch]$Emulator,
    [switch]$Vendor,
    [switch]$LocalDebugSigning,
    [int]$RustTimeoutSeconds = 600,
    [int]$EmulatorTimeoutSeconds = 240
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Write-Info([string]$Message) { Write-Host "[DaftarMan] $Message" -ForegroundColor Cyan }
function Write-Warn([string]$Message) { Write-Host "[DaftarMan] $Message" -ForegroundColor Yellow }
function Stop-Build([string]$Message, [int]$Code = 1) {
    Write-Error "[DaftarMan] $Message"
    exit $Code
}
function Invoke-Checked([string]$File, [string[]]$Arguments, [string]$Description) {
    Write-Info $Description
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { Stop-Build "$Description failed (exit $LASTEXITCODE)." $LASTEXITCODE }
}
function Get-CommandPath([string]$Name) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}
function Resolve-InfrastructureRoot([string[]]$Candidates) {
    foreach ($candidate in $Candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        $expanded = [Environment]::ExpandEnvironmentVariables($candidate.Trim().Trim('"'))
        if (-not (Test-Path -LiteralPath $expanded)) { continue }
        $path = (Resolve-Path -LiteralPath $expanded).Path
        if (Test-Path -LiteralPath (Join-Path $path 'android-tools')) { return $path }
        if (Test-Path -LiteralPath (Join-Path $path '.trade-build\android-tools')) { return (Join-Path $path '.trade-build') }
        if ((Split-Path -Leaf $path) -eq '.trade-build') { return $path }
    }
    return $null
}
function Find-RustToolchain {
    $choices = @((Join-Path $script:Tools 'rust-direct'), (Join-Path $script:Tools 'rust-fallback'))
    foreach ($choice in $choices) {
        if (-not (Test-Path -LiteralPath $choice)) { continue }
        $rustc = Get-ChildItem -LiteralPath $choice -Filter 'rustc.exe' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($rustc) {
            $bin = $rustc.Directory.FullName
            $cargo = Join-Path $bin 'cargo.exe'
            if (Test-Path -LiteralPath $cargo) { return @{ Bin = $bin; Rustc = $rustc.FullName; Cargo = $cargo } }
        }
    }
    $rustcPath = Get-CommandPath 'rustc.exe'
    $cargoPath = Get-CommandPath 'cargo.exe'
    if ($rustcPath -and $cargoPath) { return @{ Bin = (Split-Path -Parent $rustcPath); Rustc = $rustcPath; Cargo = $cargoPath } }
    return $null
}
function Get-AndroidTool([string]$Name) {
    $root = Join-Path $script:Sdk 'build-tools'
    if (-not (Test-Path -LiteralPath $root)) { return $null }
    $dirs = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        Sort-Object { try { [version]$_.Name } catch { [version]'0.0' } } -Descending
    foreach ($dir in $dirs) {
        $candidate = Join-Path $dir.FullName $Name
        if (Test-Path -LiteralPath $candidate) { return $candidate }
        if (Test-Path -LiteralPath ($candidate + '.exe')) { return ($candidate + '.exe') }
        if (Test-Path -LiteralPath ($candidate + '.bat')) { return ($candidate + '.bat') }
    }
    return $null
}
function Set-BuildEnvironment {
    $env:ANDROID_HOME = $script:Sdk
    $env:ANDROID_SDK_ROOT = $script:Sdk
    $env:ANDROID_USER_HOME = Join-Path $script:OfflineState 'android-user'
    $env:ANDROID_AVD_HOME = Join-Path $script:Project '.trade-android-build\avd'
    $env:GRADLE_USER_HOME = Join-Path (Split-Path -Parent $script:TradeBuildRoot) '.trade-android-build\gradle'
    $env:TRADE_ANDROID_BUILD_PYTHON = $script:Python
    $env:TRADE_ANDROID_GOOGLE_MAVEN = 'https://maven.aliyun.com/repository/google'
    $env:UV_CACHE_DIR = Join-Path $script:Project '.trade-android-build\uv'
    $env:CARGO_HOME = Join-Path $script:Tools 'cargo'
    $env:RUSTUP_HOME = Join-Path $script:Tools 'rustup'
    $env:TEMP = Join-Path $script:OfflineState 'temp'
    $env:TMP = $env:TEMP
    $env:CARGO_NET_OFFLINE = 'true'
    $env:PIP_NO_CACHE_DIR = '1'
    $env:PYTHONDONTWRITEBYTECODE = '1'
    foreach ($directory in @($env:ANDROID_USER_HOME, $env:ANDROID_AVD_HOME, $env:GRADLE_USER_HOME, $env:UV_CACHE_DIR, $env:TEMP, $env:CARGO_HOME, $env:RUSTUP_HOME)) {
        if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    }
    $env:PATH = (Join-Path $env:CARGO_HOME 'bin') + ';' + $env:PATH
    if ($script:Rust) { $env:PATH = $script:Rust.Bin + ';' + $env:PATH }
    $env:PYTHONPATH = Join-Path $script:Project 'backend'
}
function Get-HostReport {
    Write-Info 'Host / virtualization check'
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $computer = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($cpu) { Write-Host ("CPU: {0}; cores={1}; logical={2}" -f $cpu.Name, $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors) }
    if ($computer) { Write-Host ("RAM: {0:N1} GB; HypervisorPresent={1}" -f ($computer.TotalPhysicalMemory / 1GB), $computer.HypervisorPresent) }
    if ($script:Sdk) {
        $adbPath = Join-Path $script:Sdk 'platform-tools\adb.exe'
        if (Test-Path $adbPath) { Write-Host "ADB: $adbPath"; & $adbPath devices -l } else { Write-Warn 'adb.exe is missing from selected SDK.' }
        $emulatorPath = Join-Path $script:Sdk 'emulator\emulator.exe'
        if (Test-Path $emulatorPath) {
            Write-Host "Emulator: $emulatorPath"
            & $emulatorPath -accel-check 2>&1 | ForEach-Object { Write-Host $_ }
            & $emulatorPath -list-avds
        } else { Write-Warn 'Android Emulator executable is missing.' }
    } else { Write-Warn 'Android SDK was not located; ADB/Emulator checks were skipped.' }
    if ($computer) { Write-Host ("HypervisorPresent={0}" -f $computer.HypervisorPresent) }
    if (Get-Command Get-WindowsOptionalFeature -ErrorAction SilentlyContinue) {
        foreach ($feature in @('Microsoft-Hyper-V-All','VirtualMachinePlatform','HypervisorPlatform')) {
            $state = Get-WindowsOptionalFeature -Online -FeatureName $feature -ErrorAction SilentlyContinue
            if ($state) { Write-Host ("{0}: {1}" -f $feature, $state.State) }
        }
    }
    $rust = Find-RustToolchain
    if ($rust) { Write-Host "Rust: $($rust.Rustc)"; Write-Host "Cargo: $($rust.Cargo)" } else { Write-Warn 'Rust/Cargo toolchain not found.' }
}
function Get-ApkMetadata([string]$ApkPath) {
    if ([string]::IsNullOrWhiteSpace([string]$script:Config.applicationId)) {
        Stop-Build 'Set app.config.json applicationId only after inspecting the real Android project and choosing a new, unique package ID. APK verification will not guess or accept the previous Trade Milad ID.'
    }
    if (-not (Test-Path -LiteralPath $ApkPath)) { Stop-Build "APK not found: $ApkPath" }
    $aapt = Get-AndroidTool 'aapt.exe'
    $apksigner = Get-AndroidTool 'apksigner.bat'
    $zipalign = Get-AndroidTool 'zipalign.exe'
    foreach ($pair in @(@{Name='aapt';Path=$aapt},@{Name='apksigner';Path=$apksigner},@{Name='zipalign';Path=$zipalign})) {
        if (-not $pair.Path) { Stop-Build "Required Android Build Tool is missing: $($pair.Name)" }
    }
    # aapt emits UTF-8. Decode redirected native output explicitly instead of
    # relying on the active Windows console code page (which corrupts Persian labels).
    $aaptInfo = New-Object System.Diagnostics.ProcessStartInfo
    $aaptInfo.FileName = $aapt
    $aaptInfo.Arguments = 'dump badging "' + $ApkPath.Replace('"', '\"') + '"'
    $aaptInfo.UseShellExecute = $false
    $aaptInfo.CreateNoWindow = $true
    $aaptInfo.RedirectStandardOutput = $true
    $aaptInfo.RedirectStandardError = $true
    $aaptInfo.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $aaptInfo.StandardErrorEncoding = [System.Text.UTF8Encoding]::new($false)
    $aaptProcess = New-Object System.Diagnostics.Process
    $aaptProcess.StartInfo = $aaptInfo
    [void]$aaptProcess.Start()
    $aaptOutput = $aaptProcess.StandardOutput.ReadToEnd()
    $aaptError = $aaptProcess.StandardError.ReadToEnd()
    $aaptProcess.WaitForExit()
    if ($aaptProcess.ExitCode -ne 0) { Stop-Build "aapt dump badging failed: $aaptError" }
    $text = $aaptOutput
    $package = [regex]::Match($text, "package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'")
    $label = [regex]::Match($text, "application-label:'([^']*)'")
    $activity = [regex]::Match($text, "launchable-activity: name='([^']+)'")
    $minSdk = [regex]::Match($text, "sdkVersion:'([^']+)'")
    $targetSdk = [regex]::Match($text, "targetSdkVersion:'([^']+)'")
    if (-not $package.Success) { Stop-Build 'Package ID could not be read from APK.' }
    if ($package.Groups[1].Value -ne $script:Config.applicationId) { Stop-Build "Package ID mismatch: expected '$($script:Config.applicationId)', actual '$($package.Groups[1].Value)'" }
    if (-not $activity.Success) { Stop-Build 'APK has no launchable Activity.' }
    if ($label.Success -and $label.Groups[1].Value -ne $script:Config.applicationLabel) { Write-Warn "APK label is '$($label.Groups[1].Value)', configured label is '$($script:Config.applicationLabel)'." }
    & $apksigner verify --verbose $ApkPath
    if ($LASTEXITCODE -ne 0) { Stop-Build 'APK signature verification failed.' }
    & $zipalign -c -P 16 4 $ApkPath
    if ($LASTEXITCODE -ne 0) { Stop-Build 'APK alignment verification failed.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($ApkPath)
    try {
        $abis = @($archive.Entries | ForEach-Object { if ($_.FullName -match '^lib/([^/]+)/[^/]+\.so$') { $Matches[1] } } | Sort-Object -Unique)
    } finally { $archive.Dispose() }
    return [pscustomobject]@{
        Path = $ApkPath
        Package = $package.Groups[1].Value
        Label = if ($label.Success) { $label.Groups[1].Value } else { '' }
        MinSdk = if ($minSdk.Success) { $minSdk.Groups[1].Value } else { 'unknown' }
        TargetSdk = if ($targetSdk.Success) { $targetSdk.Groups[1].Value } else { 'unknown' }
        Activity = $activity.Groups[1].Value
        ABIs = ($abis -join ', ')
        SHA256 = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash
    }
}

# Resolve project and config separately from the external Android infrastructure.
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$script:Project = $ProjectRoot
$configPath = Join-Path $ProjectRoot 'app.config.json'
if (-not (Test-Path -LiteralPath $configPath)) { Stop-Build "app.config.json not found: $configPath" }
$script:Config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$script:Android = Join-Path $ProjectRoot $script:Config.androidProject
$script:Backend = Join-Path $ProjectRoot 'backend'
$script:Python = Join-Path $script:Backend '.venv\Scripts\python.exe'

$candidates = @(
    $InfrastructureRoot,
    $env:DAFTAR_INFRASTRUCTURE_ROOT,
    $env:DAFTAR_TRADE_BUILD_ROOT,
    [string]$script:Config.infrastructureRoot,
    [string]$script:Config.referenceBuildRoot,
    'I:\siedar\back-end\trade-milad\.trade-build',
    'I:\siedar\back-end\trade-milad',
    (Join-Path $ProjectRoot '.trade-build')
)
$script:TradeBuildRoot = Resolve-InfrastructureRoot $candidates
if (-not $script:TradeBuildRoot) {
    $script:TradeBuildRoot = Join-Path $ProjectRoot '.trade-build'
    Write-Warn 'No external InfrastructureRoot was found. Using the project-local .trade-build path for checks only.'
}
$script:Tools = Join-Path $script:TradeBuildRoot 'android-tools'
$script:OfflineState = Join-Path $script:TradeBuildRoot 'android-offline'
$script:Sdk = Join-Path $script:Tools 'sdk'
$defaultGradle = Join-Path $script:Tools 'gradle-8.11.1\bin\gradle.bat'
if (-not $Gradle) { $Gradle = $defaultGradle }

if ($CheckHost) {
    Get-HostReport
    if (-not ($JavaOnly -or $Verify -or $WaitForRust -or $Vendor -or $Emulator)) { exit 0 }
}

$script:Rust = Find-RustToolchain
if ($WaitForRust) {
    $deadline = (Get-Date).AddSeconds([Math]::Max(1, $RustTimeoutSeconds))
    while (-not $script:Rust -and (Get-Date) -lt $deadline) {
        Write-Info 'Waiting for the local Rust/Cargo toolchain...'
        Start-Sleep -Seconds 5
        $script:Rust = Find-RustToolchain
    }
    if (-not $script:Rust) { Stop-Build "Rust/Cargo was not ready after $RustTimeoutSeconds seconds." }
    Write-Info "Rust ready: $($script:Rust.Rustc)"
    if (-not ($JavaOnly -or $Verify -or $Vendor -or $Emulator)) { exit 0 }
}

# Verify only inspects an already-built APK and does not require Gradle or Python.
if ($Verify -and -not ($JavaOnly -or $Vendor -or $Emulator)) {
    if (-not (Test-Path -LiteralPath $script:Sdk)) { Stop-Build "Android SDK not found under InfrastructureRoot: $script:Sdk" }
    $apkPath = Join-Path $ProjectRoot 'release\DaftarMan.apk'
    $metadata = Get-ApkMetadata $apkPath
    $metadata | Format-List | Out-Host
    $metadata | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path (Split-Path -Parent $apkPath) 'DaftarMan.verify.json') -Encoding UTF8
    exit 0
}

if (-not (Test-Path -LiteralPath $script:Sdk)) { Stop-Build "Android SDK not found: $script:Sdk. Set -InfrastructureRoot to the existing .trade-build folder or project root. Nothing was downloaded or replaced." }
if (-not (Test-Path -LiteralPath $Gradle)) { Stop-Build "Local Gradle not found: $Gradle. Specify -Gradle or point -InfrastructureRoot to the old Gradle 8.11.1 folder." }
if (-not $env:JAVA_HOME -or -not (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    Stop-Build 'JAVA_HOME must point to the existing JDK. This script never installs or changes Java.'
}
Set-BuildEnvironment

$settingsFile = Join-Path $script:Android 'settings.gradle'
$appGradleFile = Join-Path $script:Android 'app\build.gradle'
$manifestFile = Join-Path $script:Android 'app\src\main\AndroidManifest.xml'
if (-not (Test-Path $settingsFile) -or -not (Test-Path $appGradleFile) -or -not (Test-Path $manifestFile)) {
    Stop-Build "The original Android Gradle project was not found at '$($script:Android)'. This package intentionally does not generate or replace Android project files. Restore your real Android project to this location before Build."
}
$appGradleText = Get-Content -LiteralPath $appGradleFile -Raw

if ($JavaOnly) {
    $tasks = @(':app:compileReleaseJavaWithJavac')
    if ($appGradleText -match 'kotlin-android|org\.jetbrains\.kotlin\.android') { $tasks += ':app:compileReleaseKotlin' }
    Invoke-Checked $Gradle (@('-p', $script:Android) + $tasks + @('--offline','--no-daemon','-Pandroid.builder.sdkDownload=false')) 'Compile Java/Kotlin release sources'
    exit 0
}

if ([string]::IsNullOrWhiteSpace([string]$script:Config.applicationId)) {
    Stop-Build 'Set app.config.json applicationId only after inspecting the real Android project and choosing a new, unique package ID. No package ID is guessed by this package.'
}
if ([string]$script:Config.applicationId -notmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$') {
    Stop-Build "Invalid Android applicationId '$($script:Config.applicationId)'. Use at least two dot-separated Java-style package segments."
}
$gradleIdMatch = [regex]::Match($appGradleText, 'applicationId\s*(?:=)?\s*["'']([^"'']+)["'']')
if (-not $gradleIdMatch.Success) { Stop-Build 'Could not extract applicationId from android/app/build.gradle; make the ID explicit before Build.' }
if ($gradleIdMatch.Groups[1].Value -ne [string]$script:Config.applicationId) {
    Stop-Build "app.config.json applicationId '$($script:Config.applicationId)' does not match android/app/build.gradle '$($gradleIdMatch.Groups[1].Value)'."
}

if (-not (Test-Path -LiteralPath $script:Python)) { Stop-Build "Python virtual environment missing: $script:Python. Create it using Chaquopy's exact Python major.minor." }
if ($appGradleText -notmatch 'com\.chaquo\.python') { Stop-Build 'The existing Android app module does not apply the Chaquopy plugin. It will not be added automatically.' }
if ($appGradleText -notmatch 'requirements-android\.txt') { Stop-Build 'The existing Chaquopy pip block must install backend/requirements-android.txt; see android-integration/chaquopy.gradle.snippet.' }

$pythonText = & $script:Python --version 2>&1
if ($LASTEXITCODE -ne 0) { Stop-Build 'Could not read the Python virtual environment version.' }
$pythonMatch = [regex]::Match(($pythonText -join ' '), '(\d+\.\d+)')
$chaquopyMatch = [regex]::Match($appGradleText, '(?s)chaquopy\s*\{.*?version\s*=\s*["''](\d+\.\d+)["'']')
if (-not $pythonMatch.Success -or -not $chaquopyMatch.Success) { Stop-Build 'Could not determine explicit Python version from backend/.venv and the Chaquopy block in app/build.gradle.' }
if ($pythonMatch.Groups[1].Value -ne $chaquopyMatch.Groups[1].Value) {
    Stop-Build "Python major.minor mismatch: backend venv $($pythonMatch.Groups[1].Value), Chaquopy $($chaquopyMatch.Groups[1].Value). These versions must match exactly."
}

$wheelhouse = Join-Path $ProjectRoot $script:Config.androidWheelhouse
$androidRequirementsPath = Join-Path $script:Backend 'requirements-android.txt'
$androidRequirementsText = Get-Content -LiteralPath $androidRequirementsPath -Raw
$coreVersionMatch = [regex]::Match($androidRequirementsText, '(?im)^\s*pydantic[-_]core\s*==\s*([^\s;#]+)')
if (-not $coreVersionMatch.Success) { Stop-Build 'Could not read the pinned pydantic-core version from requirements-android.txt.' }
$script:PydanticCoreVersion = $coreVersionMatch.Groups[1].Value
$wheelCheck = Join-Path $script:Backend 'scripts\check_android_wheels.py'
$abiList = @($script:Config.androidAbis)
if ($Vendor) {
    Write-Info 'Checking the native Android wheelhouse and available local Rust/Cargo tools.'
    Invoke-Checked $script:Python @($wheelCheck, '--wheelhouse', $wheelhouse, '--python', $pythonMatch.Groups[1].Value, '--abis', ($abiList -join ','), '--pydantic-core', $script:PydanticCoreVersion) 'Validate pydantic-core Android wheels'
    Write-Info 'The required Android wheels are already present. No old Trade Milad script was executed automatically.'
    exit 0
}

if ($LocalDebugSigning) {
    Write-Warn 'Using the Android debug key. This APK is for local/device testing only and must not be published.'
} else {
    $signingVariables = @(
        'DAFTAR_RELEASE_STORE_FILE',
        'DAFTAR_RELEASE_STORE_PASSWORD',
        'DAFTAR_RELEASE_KEY_ALIAS',
        'DAFTAR_RELEASE_KEY_PASSWORD'
    )
    $missingSigning = @($signingVariables | Where-Object { [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($_)) })
    if ($missingSigning.Count -gt 0) {
        Stop-Build ("Release signing is not configured. Set: " + ($missingSigning -join ', ') + ". For a local-only APK, explicitly pass -LocalDebugSigning.")
    }
    if (-not [System.IO.Path]::IsPathRooted($env:DAFTAR_RELEASE_STORE_FILE)) {
        Stop-Build 'DAFTAR_RELEASE_STORE_FILE must be an absolute path.'
    }
    if (-not (Test-Path -LiteralPath $env:DAFTAR_RELEASE_STORE_FILE -PathType Leaf)) {
        Stop-Build "Release keystore not found: $env:DAFTAR_RELEASE_STORE_FILE"
    }
}

Invoke-Checked $script:Python @((Join-Path $script:Backend 'scripts\validate_backend.py')) 'Validate FastAPI / Pydantic / Piccolo / SQLite imports'
Invoke-Checked $script:Python @($wheelCheck, '--wheelhouse', $wheelhouse, '--python', $pythonMatch.Groups[1].Value, '--abis', ($abiList -join ','), '--pydantic-core', $script:PydanticCoreVersion) 'Validate native pydantic-core Android wheels'

$pythonSource = Split-Path -Parent (Join-Path $script:Android ([string]$script:Config.chaquopyPythonSource))
Invoke-Checked $script:Python @((Join-Path $script:Backend 'scripts\stage_android.py'), '--project-root', $ProjectRoot, '--android-python', $pythonSource) 'Stage current Python source into Chaquopy sourceSet'

$npm = Get-CommandPath 'npm.cmd'
if (-not $npm) { Stop-Build 'npm.cmd is not available on PATH.' }
if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot 'node_modules'))) { Stop-Build 'node_modules is missing. Run npm install in the project using an available package cache / network before Build.' }
Push-Location $ProjectRoot
$previousViteUseApi = $env:VITE_USE_API
$env:VITE_USE_API = 'true'
try { Invoke-Checked $npm @('run','build:android') 'Build Vue WebView assets with the local API enabled' }
finally {
    if ($null -eq $previousViteUseApi) { Remove-Item Env:VITE_USE_API -ErrorAction SilentlyContinue }
    else { $env:VITE_USE_API = $previousViteUseApi }
    Pop-Location
}
$assetTarget = Join-Path $script:Android 'app\src\main\assets\www'
New-Item -ItemType Directory -Path $assetTarget -Force | Out-Null
if (Test-Path (Join-Path $assetTarget 'index.html')) { Remove-Item -LiteralPath $assetTarget -Recurse -Force }
New-Item -ItemType Directory -Path $assetTarget -Force | Out-Null
Copy-Item -Path (Join-Path $ProjectRoot 'dist\*') -Destination $assetTarget -Recurse -Force

$gradleArgs = @('-p', $script:Android, ':app:assembleRelease', '--offline', '--no-daemon', '-Pandroid.builder.sdkDownload=false')
if ($LocalDebugSigning) { $gradleArgs += '-PdaftarLocalDebugSigning=true' }
Invoke-Checked $Gradle $gradleArgs 'Assemble DaftarMan Release APK (offline)'
$apkRoot = Join-Path $script:Android 'app\build\outputs\apk'
$apkCandidates = Get-ChildItem -Path $apkRoot -Filter '*.apk' -File -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
if (-not $apkCandidates) { Stop-Build "Gradle completed but no APK was found under $apkRoot." }
$releaseDir = Join-Path $ProjectRoot 'release'
New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
$finalApk = Join-Path $releaseDir 'DaftarMan.apk'
Copy-Item -LiteralPath $apkCandidates[0].FullName -Destination $finalApk -Force
Write-Info "APK created: $finalApk"

$metadata = Get-ApkMetadata $finalApk
$metadata | Format-List | Out-Host
$metadata | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $releaseDir 'DaftarMan.verify.json') -Encoding UTF8

if ($Emulator) {
    $adb = Join-Path $script:Sdk 'platform-tools\adb.exe'
    $emulatorExe = Join-Path $script:Sdk 'emulator\emulator.exe'
    if (-not (Test-Path $adb) -or -not (Test-Path $emulatorExe)) { Stop-Build 'ADB or Android Emulator executable not found in the selected SDK.' }
    $deviceLines = @(& $adb devices | Select-String '^emulator-\d+\s+device$')
    $startedByScript = $false
    $serial = $null
    if ($deviceLines.Count -gt 0) {
        $serial = (($deviceLines[0].ToString() -split '\s+')[0])
        Write-Info "Using running emulator $serial; it will not be stopped by this script."
    } else {
        $avds = @(& $emulatorExe -list-avds)
        if (-not $avds) { Stop-Build 'No AVD found. Create an AVD with an ABI present in the APK before using -Emulator.' }
        $avd = $avds[0].Trim()
        Write-Info "Starting AVD $avd"
        Start-Process -FilePath $emulatorExe -ArgumentList @('-avd', $avd, '-no-snapshot-load') -WindowStyle Hidden | Out-Null
        $startedByScript = $true
        $deadline = (Get-Date).AddSeconds($EmulatorTimeoutSeconds)
        do {
            Start-Sleep -Seconds 3
            $visible = @(& $adb devices | Select-String '^emulator-\d+\s+device$')
            if ($visible.Count -gt 0) { $serial = (($visible[0].ToString() -split '\s+')[0]) }
        } while (-not $serial -and (Get-Date) -lt $deadline)
        if (-not $serial) { Stop-Build 'Emulator did not become visible to ADB before timeout.' }
        $bootDeadline = (Get-Date).AddSeconds($EmulatorTimeoutSeconds)
        do { Start-Sleep -Seconds 2; $boot = (& $adb -s $serial shell getprop sys.boot_completed 2>$null | Out-String).Trim() } while ($boot -ne '1' -and (Get-Date) -lt $bootDeadline)
        if ($boot -ne '1') { Stop-Build 'Emulator boot timed out.' }
    }
    try {
        $deviceAbi = (& $adb -s $serial shell getprop ro.product.cpu.abi | Out-String).Trim()
        if ($metadata.ABIs -and ($metadata.ABIs -notmatch [regex]::Escape($deviceAbi))) { Stop-Build "APK ABIs '$($metadata.ABIs)' do not include emulator ABI '$deviceAbi'." }
        Invoke-Checked $adb @('-s',$serial,'install','-r',$finalApk) 'Install DaftarMan on emulator'
        Invoke-Checked $adb @('-s',$serial,'shell','am','force-stop',$metadata.Package) 'Stop old DaftarMan instance'
        Invoke-Checked $adb @('-s',$serial,'shell','monkey','-p',$metadata.Package,'1') 'Launch DaftarMan'
        Start-Sleep -Seconds 8
        & $adb -s $serial shell screencap -p /sdcard/daftar-man-screen.png
        Invoke-Checked $adb @('-s',$serial,'pull','/sdcard/daftar-man-screen.png',(Join-Path $releaseDir 'DaftarMan-emulator.png')) 'Save emulator screenshot'
        & $adb -s $serial shell uiautomator dump /sdcard/daftar-man-ui.xml
        Invoke-Checked $adb @('-s',$serial,'pull','/sdcard/daftar-man-ui.xml',(Join-Path $releaseDir 'DaftarMan-ui.xml')) 'Save UIAutomator dump'
        & $adb -s $serial logcat -d -t 1500 | Set-Content -LiteralPath (Join-Path $releaseDir 'DaftarMan-logcat.txt') -Encoding UTF8
        Write-Info "Emulator artifacts saved to $releaseDir"
    } finally {
        if ($startedByScript) {
            Write-Info 'Stopping only the emulator started by this script.'
            & $adb -s $serial emu kill | Out-Null
        }
    }
}

Write-Info 'Build and requested verification steps completed.'
exit 0

