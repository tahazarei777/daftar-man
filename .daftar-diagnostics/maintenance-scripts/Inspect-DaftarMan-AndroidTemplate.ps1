[CmdletBinding()]
param(
    [string]$TemplateRoot = 'I:\siedar\back-end\trade-milad',
    [string]$ProjectRoot = 'I:\siedar\DaftarMan_Backend_Android_Build'
)
$ErrorActionPreference = 'Continue'
$AndroidRoot = Join-Path $TemplateRoot 'android'
$OutDir = Join-Path $ProjectRoot '.daftar-diagnostics'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$Report = Join-Path $OutDir 'DaftarMan-Android-Template-Inspection.txt'
"DAFTARMAN ANDROID TEMPLATE INSPECTION (READ ONLY)" | Set-Content -LiteralPath $Report -Encoding UTF8
"Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Add-Content $Report
"TemplateRoot: $TemplateRoot" | Add-Content $Report
"AndroidRoot: $AndroidRoot" | Add-Content $Report
"ProjectRoot: $ProjectRoot" | Add-Content $Report

function Add-Section([string]$Title) {
    "`r`n================ $Title ================`r`n" | Add-Content -LiteralPath $Report -Encoding UTF8
}
function Add-File([string]$Path) {
    Add-Section "FILE: $Path"
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        Get-Content -LiteralPath $Path -Raw -ErrorAction Continue | Add-Content -LiteralPath $Report -Encoding UTF8
    } else {
        '[MISSING]' | Add-Content -LiteralPath $Report -Encoding UTF8
    }
}

Add-Section 'CORE GRADLE AND ANDROID FILES'
$Core = @(
    (Join-Path $AndroidRoot 'settings.gradle'),
    (Join-Path $AndroidRoot 'settings.gradle.kts'),
    (Join-Path $AndroidRoot 'build.gradle'),
    (Join-Path $AndroidRoot 'build.gradle.kts'),
    (Join-Path $AndroidRoot 'app\build.gradle'),
    (Join-Path $AndroidRoot 'app\build.gradle.kts'),
    (Join-Path $AndroidRoot 'app\src\main\AndroidManifest.xml'),
    (Join-Path $AndroidRoot 'gradle.properties'),
    (Join-Path $AndroidRoot 'gradle\wrapper\gradle-wrapper.properties'),
    (Join-Path $AndroidRoot 'gradle\libs.versions.toml')
)
foreach ($f in $Core) { Add-File $f }

Add-Section 'ANDROID SOURCE TREE (PATHS ONLY)'
if (Test-Path $AndroidRoot) {
    Get-ChildItem -LiteralPath $AndroidRoot -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '[\\/](build|\.gradle|\.idea)[\\/]' } |
        Where-Object { $_.Extension -in @('.kt','.java','.py','.xml','.gradle','.kts','.properties') -or $_.Name -match 'proguard|rules' } |
        Select-Object -ExpandProperty FullName |
        Add-Content -LiteralPath $Report -Encoding UTF8
} else { '[ANDROID ROOT MISSING]' | Add-Content $Report }

Add-Section 'PYTHON SOURCE DIRECTORIES'
$PythonDirs = @(
    (Join-Path $AndroidRoot 'app\src\main\python'),
    (Join-Path $AndroidRoot 'app\src\main\assets'),
    (Join-Path $AndroidRoot 'app\src\main\assets\python')
)
foreach ($d in $PythonDirs) {
    "Directory: $d ; Exists: $(Test-Path -LiteralPath $d)" | Add-Content $Report
    if (Test-Path -LiteralPath $d) {
        Get-ChildItem -LiteralPath $d -Recurse -File -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty FullName |
            Add-Content -LiteralPath $Report -Encoding UTF8
    }
}

Add-Section 'JAVA / KOTLIN FILE CONTENTS'
if (Test-Path $AndroidRoot) {
    $NativeFiles = Get-ChildItem -LiteralPath $AndroidRoot -Recurse -File -Include *.kt,*.java -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '[\\/](build|\.gradle)[\\/]' }
    foreach ($f in $NativeFiles) { Add-File $f.FullName }
}

Add-Section 'LEGACY BUILD SCRIPT: RELEVANT LINES WITH CONTEXT'
$BuildScript = Join-Path $TemplateRoot 'Build-Trade-Android.ps1'
if (Test-Path -LiteralPath $BuildScript) {
    Select-String -LiteralPath $BuildScript -Pattern 'chaquopy|python|gradle|sdk|android|rust|cargo|vendor|wheel|abi|apk|assemble|source|applicationId|namespace|JAVA_HOME|ANDROID_HOME|TRADE_ANDROID' -Context 2,2 |
        ForEach-Object { $_.ToString() } |
        Add-Content -LiteralPath $Report -Encoding UTF8
} else { "Missing: $BuildScript" | Add-Content $Report }

Add-Section 'PROJECT-SIDE ANDROID CONFIG CANDIDATES'
if (Test-Path $ProjectRoot) {
    Get-ChildItem -LiteralPath $ProjectRoot -Force -ErrorAction SilentlyContinue |
        Select-Object Mode,Name,FullName |
        Format-Table -AutoSize | Out-String |
        Add-Content -LiteralPath $Report -Encoding UTF8
}

Add-Section 'END OF READ-ONLY REPORT'
"Report saved: $Report"
Write-Host "Android template inspection complete (read-only)." -ForegroundColor Green
Write-Host "Report: $Report" -ForegroundColor Cyan
Write-Host "Please send the full report text; no project files were modified." -ForegroundColor Yellow
