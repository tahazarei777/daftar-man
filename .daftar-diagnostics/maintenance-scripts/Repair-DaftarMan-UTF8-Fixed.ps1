[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectRoot,
    [switch]$Apply,
    [int]$MaxFileMB = 8
)

# Windows PowerShell 5.1 compatible. Default mode is read-only; pass -Apply to write.
$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) {
    Write-Host ('[INFO] ' + $Message) -ForegroundColor Cyan
}
function Write-Ok([string]$Message) {
    Write-Host ('[FIXED] ' + $Message) -ForegroundColor Green
}
function Write-Warn([string]$Message) {
    Write-Host ('[SKIP] ' + $Message) -ForegroundColor Yellow
}

$ProjectRoot = [System.IO.Path]::GetFullPath($ProjectRoot)
if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw ('ProjectRoot does not exist: ' + $ProjectRoot)
}

$textExtensions = @(
    '.vue', '.js', '.mjs', '.cjs', '.ts', '.tsx', '.jsx', '.css', '.scss', '.sass',
    '.html', '.htm', '.json', '.jsonc', '.xml', '.svg', '.java', '.kt', '.kts',
    '.gradle', '.properties', '.py', '.ps1', '.psm1', '.psd1', '.bat', '.cmd',
    '.sh', '.md', '.txt', '.yml', '.yaml', '.toml', '.ini', '.cfg', '.conf',
    '.sql', '.lock'
)
$specialNames = @('Dockerfile', 'Makefile', 'Procfile', '.env.example', '.gitignore', '.gitattributes', '.editorconfig')
$excludedDirs = @(
    '.git', '.venv', 'venv', 'node_modules', '.gradle', '.idea', '.vscode',
    '__pycache__', 'dist', 'build', 'release', 'target', 'caches', 'sdk',
    'android-tools', '.trade-build', '.trade-android-build', '.daftar-diagnostics',
    '.pytest_cache', '.mypy_cache', '.ruff_cache'
)
$excludedExtensions = @(
    '.apk', '.aab', '.aar', '.jar', '.class', '.dex', '.so', '.dll', '.exe', '.pyd',
    '.pyc', '.whl', '.zip', '.7z', '.rar', '.png', '.jpg', '.jpeg', '.gif', '.webp',
    '.ico', '.pdf', '.sqlite', '.sqlite3', '.db', '.keystore', '.jks', '.pem', '.p12',
    '.pfx', '.woff', '.woff2', '.ttf', '.otf', '.mp3', '.mp4', '.wav', '.webm'
)

$utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf16LE = [System.Text.Encoding]::Unicode
$utf16BE = [System.Text.Encoding]::BigEndianUnicode

try {
    [System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance)
} catch {
    # Windows PowerShell 5.1 on .NET Framework may not expose this provider.
}

$cp1252 = $null
try {
    $cp1252 = [System.Text.Encoding]::GetEncoding(
        1252,
        [System.Text.EncoderFallback]::ExceptionFallback,
        [System.Text.DecoderFallback]::ExceptionFallback
    )
} catch {
    $cp1252 = $null
}
$latin1 = [System.Text.Encoding]::GetEncoding(28591)

function Get-PersianCount([string]$Value) {
    $count = 0
    foreach ($character in $Value.ToCharArray()) {
        $code = [int]$character
        if (($code -ge 0x0600 -and $code -le 0x06FF) -or
            ($code -ge 0x0750 -and $code -le 0x077F) -or
            ($code -ge 0x08A0 -and $code -le 0x08FF)) {
            $count++
        }
    }
    return $count
}

function Get-MojibakeCount([string]$Value) {
    $count = 0
    $markerCodes = @(0x00C3, 0x00C2, 0x00D8, 0x00D9, 0x00DB, 0x00D0, 0x00E2, 0x00F0, 0x00EF)
    foreach ($character in $Value.ToCharArray()) {
        $code = [int]$character
        if ($markerCodes -contains $code) {
            $count++
        }
        if ($code -eq 0xFFFD) {
            $count += 5
        }
    }
    return $count
}

function Get-TextEncodingInfo([byte[]]$Bytes) {
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
        return [pscustomobject]@{ Encoding = $utf8Strict; Bom = 'UTF8'; Offset = 3 }
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        return [pscustomobject]@{ Encoding = $utf16LE; Bom = 'UTF16LE'; Offset = 2 }
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
        return [pscustomobject]@{ Encoding = $utf16BE; Bom = 'UTF16BE'; Offset = 2 }
    }
    try {
        [void]$utf8Strict.GetString($Bytes)
        return [pscustomobject]@{ Encoding = $utf8Strict; Bom = 'None'; Offset = 0 }
    } catch {
        return $null
    }
}

function Try-DecodeMojibake([string]$Value, [System.Text.Encoding]$Encoding) {
    try {
        $rawBytes = $Encoding.GetBytes($Value)
        return $utf8Strict.GetString($rawBytes)
    } catch {
        return $null
    }
}

function Repair-Mojibake([string]$Original) {
    $current = $Original
    $changed = $false
    $passes = 0

    for ($pass = 0; $pass -lt 3; $pass++) {
        $beforeMarkers = Get-MojibakeCount $current
        if ($beforeMarkers -lt 1) { break }
        $beforePersian = Get-PersianCount $current

        $candidates = New-Object System.Collections.Generic.List[string]
        if ($null -ne $cp1252) {
            $candidate1252 = Try-DecodeMojibake $current $cp1252
            if ($null -ne $candidate1252) { $candidates.Add($candidate1252) }
        }
        $candidateLatin1 = Try-DecodeMojibake $current $latin1
        if ($null -ne $candidateLatin1) { $candidates.Add($candidateLatin1) }

        $best = $null
        $bestScore = [double]::PositiveInfinity
        foreach ($candidate in $candidates) {
            if ($candidate -eq $current) { continue }
            if ($candidate.IndexOf([char]0) -ge 0) { continue }
            $afterMarkers = Get-MojibakeCount $candidate
            $afterPersian = Get-PersianCount $candidate

            # Only accept a conversion when mojibake markers decrease and
            # Persian/Arabic characters increase. This avoids speculative edits.
            if ($afterMarkers -lt $beforeMarkers -and $afterPersian -gt $beforePersian) {
                $score = ($afterMarkers * 10) - $afterPersian
                if ($score -lt $bestScore) {
                    $best = $candidate
                    $bestScore = $score
                }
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
$diagnosticsRoot = Join-Path $ProjectRoot '.daftar-diagnostics'
$backupRoot = Join-Path $diagnosticsRoot ('utf8-repair-backup-' + $timestamp)
$reportPath = Join-Path $diagnosticsRoot ('UTF8-Mojibake-Repair-' + $timestamp + '.txt')
New-Item -ItemType Directory -Path $diagnosticsRoot -Force | Out-Null
if ($Apply) {
    New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
}

Write-Host '=== DaftarMan UTF-8 / Persian mojibake repair ===' -ForegroundColor Cyan
Write-Host ('Project: ' + $ProjectRoot)
if ($Apply) {
    Write-Host 'Mode: APPLY - backups created before each edit' -ForegroundColor Yellow
    Write-Host ('Backup: ' + $backupRoot)
} else {
    Write-Host 'Mode: DRY RUN - no files will be changed' -ForegroundColor Green
    Write-Host 'To apply reviewed repairs, rerun with -Apply.'
}

$scanned = 0
$changedFiles = 0
$skippedEncoding = 0
$errors = 0
$report = New-Object System.Collections.Generic.List[string]
$report.Add('DaftarMan UTF-8 / Persian Mojibake Repair')
$report.Add(('Date: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
$report.Add(('ProjectRoot: ' + $ProjectRoot))
$report.Add(('Mode: ' + $(if ($Apply) { 'APPLY' } else { 'DRY RUN' })))
$report.Add('')

$stack = New-Object 'System.Collections.Generic.Stack[string]'
$stack.Push($ProjectRoot)

while ($stack.Count -gt 0) {
    $directory = $stack.Pop()
    try {
        $entries = Get-ChildItem -LiteralPath $directory -Force -ErrorAction Stop
    } catch {
        $errors++
        $report.Add(('ERROR directory: ' + $directory + ' :: ' + $_.Exception.Message))
        continue
    }

    foreach ($entry in $entries) {
        if ($entry.PSIsContainer) {
            if ($excludedDirs -contains $entry.Name) { continue }
            if (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            $stack.Push($entry.FullName)
            continue
        }

        $extension = $entry.Extension.ToLowerInvariant()
        $isText = ($textExtensions -contains $extension) -or ($specialNames -contains $entry.Name)
        if (-not $isText) { continue }
        if ($excludedExtensions -contains $extension) { continue }
        if ($entry.Length -gt ($MaxFileMB * 1MB)) {
            Write-Warn ('large file skipped: ' + $entry.FullName)
            continue
        }

        $scanned++
        try {
            $bytes = [System.IO.File]::ReadAllBytes($entry.FullName)
            if ($bytes -contains 0) {
                Write-Warn ('binary-like file skipped: ' + $entry.FullName)
                continue
            }

            $encodingInfo = Get-TextEncodingInfo $bytes
            if ($null -eq $encodingInfo) {
                $skippedEncoding++
                Write-Warn ('not valid UTF-8 (left unchanged): ' + $entry.FullName)
                $report.Add(('SKIP NON-UTF8: ' + $entry.FullName))
                continue
            }

            $text = $encodingInfo.Encoding.GetString(
                $bytes,
                $encodingInfo.Offset,
                $bytes.Length - $encodingInfo.Offset
            )
            $repair = Repair-Mojibake $text
            if (-not $repair.Changed) { continue }

            $relative = $entry.FullName.Substring($ProjectRoot.Length).TrimStart([char]'\', [char]'/')
            if ($Apply) {
                $backupPath = Join-Path $backupRoot $relative
                $backupParent = Split-Path -Parent $backupPath
                New-Item -ItemType Directory -Path $backupParent -Force | Out-Null
                [System.IO.File]::Copy($entry.FullName, $backupPath, $true)

                # Preserve an existing UTF-8 BOM; otherwise write clean UTF-8 without BOM.
                $outputEncoding = $utf8NoBom
                if ($encodingInfo.Bom -eq 'UTF8') { $outputEncoding = $utf8Bom }
                [System.IO.File]::WriteAllText($entry.FullName, $repair.Text, $outputEncoding)

                $verifyBytes = [System.IO.File]::ReadAllBytes($entry.FullName)
                $verifyInfo = Get-TextEncodingInfo $verifyBytes
                if ($null -eq $verifyInfo) { throw 'Post-write UTF-8 verification failed.' }
                $verifyText = $verifyInfo.Encoding.GetString(
                    $verifyBytes,
                    $verifyInfo.Offset,
                    $verifyBytes.Length - $verifyInfo.Offset
                )
                if ($verifyText -ne $repair.Text) { throw 'Post-write content verification failed.' }
            }

            $changedFiles++
            $beforePersian = Get-PersianCount $text
            $afterPersian = Get-PersianCount $repair.Text
            if ($Apply) {
                $message = 'FIXED: ' + $relative + ' (passes=' + $repair.Passes + ', PersianChars=' + $beforePersian + '->' + $afterPersian + ')'
                Write-Ok $message
            } else {
                $message = 'WOULD FIX: ' + $relative + ' (passes=' + $repair.Passes + ', PersianChars=' + $beforePersian + '->' + $afterPersian + ')'
                Write-Info $message
            }
            $report.Add($message)
        } catch {
            $errors++
            Write-Warn ('error processing ' + $entry.FullName + ': ' + $_.Exception.Message)
            $report.Add(('ERROR: ' + $entry.FullName + ' :: ' + $_.Exception.Message))
        }
    }
}

$report.Add('')
$report.Add(('Scanned text files: ' + $scanned))
$report.Add(('Repaired files: ' + $changedFiles))
$report.Add(('Skipped non-UTF8 files: ' + $skippedEncoding))
$report.Add(('Errors: ' + $errors))
if ($Apply) {
    $report.Add(('BackupRoot: ' + $backupRoot))
} else {
    $report.Add('BackupRoot: (dry run - no backup)')
}
[System.IO.File]::WriteAllLines($reportPath, $report, $utf8Bom)

Write-Host ''
Write-Host '========== SUMMARY ==========' -ForegroundColor Cyan
Write-Host ('Scanned: ' + $scanned)
if ($Apply) {
    Write-Host ('Repaired: ' + $changedFiles) -ForegroundColor Green
} else {
    Write-Host ('Would repair: ' + $changedFiles) -ForegroundColor Green
}
Write-Host ('Skipped non-UTF8: ' + $skippedEncoding) -ForegroundColor Yellow
Write-Host ('Errors: ' + $errors)
Write-Host ('Report: ' + $reportPath)
if ($Apply) { Write-Host ('Backups: ' + $backupRoot) }

if ($errors -gt 0) { exit 2 }
if ($skippedEncoding -gt 0) {
    Write-Warning 'Some files were not valid UTF-8 and were intentionally left unchanged. Review the report before converting them.'
}
exit 0
