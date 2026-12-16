[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectRoot,
    [switch]$DryRun,
    [int]$MaxFileMB = 8
)

$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Ok([string]$Message) { Write-Host "[FIXED] $Message" -ForegroundColor Green }
function Write-Warn([string]$Message) { Write-Host "[SKIP] $Message" -ForegroundColor Yellow }

$ProjectRoot = [System.IO.Path]::GetFullPath($ProjectRoot)
if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw "ProjectRoot does not exist: $ProjectRoot"
}

# Only source/config/documentation text formats are inspected. Binary artifacts,
# databases, APKs, keys, caches, build output and dependency folders are excluded.
$TextExtensions = @(
    '.vue','.js','.mjs','.cjs','.ts','.tsx','.jsx','.css','.scss','.sass',
    '.html','.htm','.json','.jsonc','.xml','.svg','.java','.kt','.kts',
    '.gradle','.properties','.py','.ps1','.psm1','.psd1','.bat','.cmd',
    '.sh','.md','.txt','.yml','.yaml','.toml','.ini','.cfg','.conf',
    '.sql','.lock','.gitignore','.gitattributes','.editorconfig'
)
$SpecialNames = @('Dockerfile','Makefile','Procfile','.env.example','.gitignore','.gitattributes','.editorconfig')
$ExcludedDirs = @(
    '.git','.venv','venv','node_modules','.gradle','.idea','.vscode',
    '__pycache__','dist','build','release','target','caches','sdk',
    'android-tools','.trade-build','.trade-android-build','.daftar-diagnostics',
    '.pytest_cache','.mypy_cache','.ruff_cache'
)
$ExcludedExtensions = @(
    '.apk','.aab','.aar','.jar','.class','.dex','.so','.dll','.exe','.pyd',
    '.pyc','.whl','.zip','.7z','.rar','.png','.jpg','.jpeg','.gif','.webp',
    '.ico','.pdf','.sqlite','.sqlite3','.db','.keystore','.jks','.pem','.p12',
    '.pfx','.woff','.woff2','.ttf','.otf','.mp3','.mp4','.wav','.webm'
)

$Utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf8Bom = New-Object System.Text.UTF8Encoding($true)
$Utf16LE = [System.Text.Encoding]::Unicode
$Utf16BE = [System.Text.Encoding]::BigEndianUnicode
try { [System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance) } catch { }

try { $Cp1252 = [System.Text.Encoding]::GetEncoding(1252, [System.Text.EncoderFallback]::ExceptionFallback, [System.Text.DecoderFallback]::ExceptionFallback) }
catch { $Cp1252 = $null }
$Latin1 = [System.Text.Encoding]::GetEncoding(28591)

function Get-PersianCount([string]$Value) {
    return [regex]::Matches($Value, '[\u0600-\u06FF]').Count
}

function Get-MojibakeCount([string]$Value) {
    $count = [regex]::Matches($Value, '[ÃÂØÙÛÐ]').Count
    $count += 3 * [regex]::Matches($Value, 'â€|ðŸ|ï»¿|Ãƒ|Ã‚').Count
    $count += [regex]::Matches($Value, '\uFFFD').Count * 5
    return $count
}

function Get-TextEncoding([byte[]]$Bytes) {
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
        return [pscustomobject]@{ Encoding = $Utf8Strict; Bom = 'UTF8'; Offset = 3 }
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        return [pscustomobject]@{ Encoding = $Utf16LE; Bom = 'UTF16LE'; Offset = 2 }
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
        return [pscustomobject]@{ Encoding = $Utf16BE; Bom = 'UTF16BE'; Offset = 2 }
    }
    try {
        [void]$Utf8Strict.GetString($Bytes)
        return [pscustomobject]@{ Encoding = $Utf8Strict; Bom = 'None'; Offset = 0 }
    }
    catch {
        return $null
    }
}

function Try-DecodeMojibake([string]$Value, [System.Text.Encoding]$Encoding) {
    try {
        $raw = $Encoding.GetBytes($Value)
        return $Utf8Strict.GetString($raw)
    }
    catch {
        return $null
    }
}

function Repair-Mojibake([string]$Original) {
    $current = $Original
    $changed = $false
    $passes = 0

    for ($i = 0; $i -lt 3; $i++) {
        $beforeMarkers = Get-MojibakeCount $current
        if ($beforeMarkers -lt 1) { break }
        $beforePersian = Get-PersianCount $current

        $candidates = @()
        if ($null -ne $Cp1252) {
            $candidate1252 = Try-DecodeMojibake $current $Cp1252
            if ($null -ne $candidate1252) { $candidates += $candidate1252 }
        }
        $candidateLatin1 = Try-DecodeMojibake $current $Latin1
        if ($null -ne $candidateLatin1) { $candidates += $candidateLatin1 }

        $best = $null
        $bestScore = [double]::PositiveInfinity
        foreach ($candidate in $candidates) {
            if ($candidate -eq $current -or $candidate.IndexOf([char]0) -ge 0) { continue }
            $afterMarkers = Get-MojibakeCount $candidate
            $afterPersian = Get-PersianCount $candidate
            # Conservative acceptance: suspicious markers must decrease, and
            # Persian/Arabic script must increase or the marker count must drop.
            if ($afterMarkers -lt $beforeMarkers -and ($afterPersian -gt $beforePersian -or $afterMarkers -le ($beforeMarkers - 1))) {
                $score = ($afterMarkers * 10) - $afterPersian
                if ($score -lt $bestScore) { $best = $candidate; $bestScore = $score }
            }
        }

        if ($null -eq $best) { break }
        $current = $best
        $changed = $true
        $passes++
    }

    return [pscustomobject]@{ Text = $current; Changed = $changed; Passes = $passes }
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$DiagnosticsRoot = Join-Path $ProjectRoot '.daftar-diagnostics'
$BackupRoot = Join-Path $DiagnosticsRoot "utf8-repair-backup-$timestamp"
$ReportPath = Join-Path $DiagnosticsRoot "UTF8-Mojibake-Repair-$timestamp.txt"
if (-not $DryRun) {
    New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null
}
New-Item -ItemType Directory -Path $DiagnosticsRoot -Force | Out-Null

Write-Host "=== DaftarMan UTF-8 / Persian mojibake repair ===" -ForegroundColor Cyan
Write-Host "Project: $ProjectRoot"
Write-Host "Mode: $(if ($DryRun) { 'DRY RUN - no files changed' } else { 'APPLY - backups created before each edit' })"
if (-not $DryRun) { Write-Host "Backup: $BackupRoot" }

$scanned = 0
$changedFiles = 0
$skippedEncoding = 0
$errors = 0
$report = [System.Collections.Generic.List[string]]::new()
$report.Add('DaftarMan UTF-8 / Persian Mojibake Repair')
$report.Add("Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
$report.Add("ProjectRoot: $ProjectRoot")
$report.Add("Mode: $(if ($DryRun) { 'DRY RUN' } else { 'APPLY' })")
$report.Add('')

$stack = [System.Collections.Generic.Stack[string]]::new()
$stack.Push($ProjectRoot)

while ($stack.Count -gt 0) {
    $directory = $stack.Pop()
    try { $entries = Get-ChildItem -LiteralPath $directory -Force -ErrorAction Stop }
    catch { $errors++; $report.Add("ERROR directory: $directory :: $($_.Exception.Message)"); continue }

    foreach ($entry in $entries) {
        if ($entry.PSIsContainer) {
            if ($ExcludedDirs -contains $entry.Name) { continue }
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $stack.Push($entry.FullName)
            continue
        }

        $extension = $entry.Extension.ToLowerInvariant()
        $isText = ($TextExtensions -contains $extension) -or ($SpecialNames -contains $entry.Name)
        if (-not $isText -or ($ExcludedExtensions -contains $extension)) { continue }
        if ($entry.Length -gt ($MaxFileMB * 1MB)) { Write-Warn "large file skipped: $($entry.FullName)"; continue }

        $scanned++
        try {
            $bytes = [System.IO.File]::ReadAllBytes($entry.FullName)
            if ($bytes -contains 0) { Write-Warn "binary-like file skipped: $($entry.FullName)"; continue }
            $encodingInfo = Get-TextEncoding $bytes
            if ($null -eq $encodingInfo) {
                $skippedEncoding++
                Write-Warn "not valid UTF-8 (left unchanged): $($entry.FullName)"
                $report.Add("SKIP NON-UTF8: $($entry.FullName)")
                continue
            }

            $text = $encodingInfo.Encoding.GetString($bytes, $encodingInfo.Offset, $bytes.Length - $encodingInfo.Offset)
            $repair = Repair-Mojibake $text

            if (-not $repair.Changed) { continue }

            $relative = $entry.FullName.Substring($ProjectRoot.Length).TrimStart([char]'\',[char]'/')
            $backupPath = Join-Path $BackupRoot $relative
            $backupParent = Split-Path -Parent $backupPath
            New-Item -ItemType Directory -Path $backupParent -Force | Out-Null

            if (-not $DryRun) {
                [System.IO.File]::Copy($entry.FullName, $backupPath, $true)
                # Normalize modified source/text files to UTF-8. Preserve UTF-8 BOM
                # when present; convert BOM-marked UTF-16 to UTF-8 without BOM.
                $outEncoding = if ($encodingInfo.Bom -eq 'UTF8') { $Utf8Bom } else { $Utf8NoBom }
                [System.IO.File]::WriteAllText($entry.FullName, $repair.Text, $outEncoding)
                # Verify bytes can be decoded as UTF-8 after write.
                $verifyBytes = [System.IO.File]::ReadAllBytes($entry.FullName)
                $verifyInfo = Get-TextEncoding $verifyBytes
                if ($null -eq $verifyInfo) { throw "Post-write UTF-8 verification failed: $($entry.FullName)" }
                $verifyText = $verifyInfo.Encoding.GetString($verifyBytes, $verifyInfo.Offset, $verifyBytes.Length - $verifyInfo.Offset)
                if ($verifyText -ne $repair.Text) { throw "Post-write content verification failed: $($entry.FullName)" }
            }

            $changedFiles++
            $msg = "$(if ($DryRun) {'WOULD FIX'} else {'FIXED'}): $relative (passes=$($repair.Passes), PersianChars=$((Get-PersianCount $text))->$((Get-PersianCount $repair.Text)))"
            Write-Ok $msg
            $report.Add($msg)
        }
        catch {
            $errors++
            Write-Warn "error processing $($entry.FullName): $($_.Exception.Message)"
            $report.Add("ERROR: $($entry.FullName) :: $($_.Exception.Message)")
        }
    }
}

$report.Add('')
$report.Add("Scanned text files: $scanned")
$report.Add("Repaired files: $changedFiles")
$report.Add("Skipped non-UTF8 files: $skippedEncoding")
$report.Add("Errors: $errors")
$report.Add("BackupRoot: $(if ($DryRun) {'(dry run - no backup)'} else {$BackupRoot})")

[System.IO.File]::WriteAllLines($ReportPath, $report, $Utf8Bom)

Write-Host "`n========== SUMMARY ==========" -ForegroundColor Cyan
Write-Host "Scanned: $scanned"
Write-Host "$(if ($DryRun) {'Would repair'} else {'Repaired'}): $changedFiles" -ForegroundColor Green
Write-Host "Skipped non-UTF8: $skippedEncoding" -ForegroundColor Yellow
Write-Host "Errors: $errors" -ForegroundColor $(if ($errors) {'Red'} else {'Green'})
Write-Host "Report: $ReportPath"
if (-not $DryRun) { Write-Host "Backups: $BackupRoot" }

if ($errors -gt 0) { exit 2 }
if ($skippedEncoding -gt 0) {
    Write-Warning 'Some files were not valid UTF-8 and were intentionally left unchanged. Review the report before converting them.'
}
exit 0
