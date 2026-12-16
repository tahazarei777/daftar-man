[CmdletBinding()]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$InfrastructureRoot = 'I:\siedar\back-end\trade-milad\.trade-build'
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot)
$InfrastructureRoot = [IO.Path]::GetFullPath($InfrastructureRoot)
$SourceWheels = Join-Path $InfrastructureRoot 'android-tools\..\..\.trade-android-build\wheels'
# The wheel cache belongs to the old project root, not to .trade-build.
$TemplateProjectRoot = Split-Path -Parent $InfrastructureRoot
$SourceWheels = Join-Path $TemplateProjectRoot '.trade-android-build\wheels'
$TargetBuild = Join-Path $ProjectRoot '.trade-android-build'
$TargetWheels = Join-Path $TargetBuild 'wheels'
$Requirements = Join-Path $ProjectRoot 'backend\requirements-android.txt'

function Assert-File([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "$Label not found: $Path"
    }
}

Write-Host '=== DaftarMan Android wheel staging ===' -ForegroundColor Cyan
Write-Host "Project:       $ProjectRoot"
Write-Host "Infrastructure:$InfrastructureRoot"
Write-Host "Source wheels: $SourceWheels"
Write-Host "Target wheels: $TargetWheels"

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw "ProjectRoot does not exist: $ProjectRoot"
}
if (-not (Test-Path -LiteralPath $SourceWheels -PathType Container)) {
    throw "Existing Trade Milad wheel cache not found: $SourceWheels"
}
Assert-File $Requirements 'DaftarMan Android requirements'

$requiredWheels = @(
    'fastapi-0.165.2-py3-none-any.whl',
    'piccolo-1.40.0-py3-none-any.whl',
    'uvicorn-0.56.0-py3-none-any.whl',
    'pydantic-2.14.4-py3-none-any.whl',
    'pydantic_core-2.50.5-cp313-cp313-android_24_arm64_v8a.whl',
    'pydantic_core-2.50.5-cp313-cp313-android_24_x86_64.whl',
    'h11-0.16.0-py3-none-any.whl',
    'aiosqlite-0.22.1-py3-none-any.whl',
    'certifi-2026.11.20-py3-none-any.whl'
)

foreach ($name in $requiredWheels) {
    Assert-File (Join-Path $SourceWheels $name) "Required wheel $name"
}

New-Item -ItemType Directory -Force -Path $TargetWheels | Out-Null
$wheelFiles = Get-ChildItem -LiteralPath $SourceWheels -Filter '*.whl' -File
foreach ($wheel in $wheelFiles) {
    Copy-Item -LiteralPath $wheel.FullName -Destination (Join-Path $TargetWheels $wheel.Name) -Force
}
Write-Host "Copied $($wheelFiles.Count) wheel files to DaftarMan's private build cache." -ForegroundColor Green

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = "$Requirements.bak-$stamp"
Copy-Item -LiteralPath $Requirements -Destination $backup
Write-Host "Requirements backup: $backup" -ForegroundColor Yellow

$manifest = @'
# Android/Chaquopy runtime dependencies.
# Pinned to the verified offline wheel set staged in .trade-android-build/wheels.
# Chaquopy Python: 3.13; minSdk: 24; ABI: arm64-v8a (x86_64 wheel retained for optional emulator builds).
fastapi==0.165.2
piccolo[sqlite]==1.40.0
uvicorn==0.56.0
pydantic==2.14.4
pydantic-core==2.50.5
h11==0.16.0
aiosqlite==0.22.1
certifi==2026.11.20
'@
Set-Content -LiteralPath $Requirements -Value $manifest -Encoding utf8

$python = Join-Path $ProjectRoot 'backend\.venv\Scripts\python.exe'
Assert-File $python 'DaftarMan Python virtual environment'

$verifyCode = @'
import sys
from pathlib import Path
from zipfile import ZipFile

wheel_dir = Path(sys.argv[1])
expected = {
    "fastapi": "0.165.2",
    "piccolo": "1.40.0",
    "uvicorn": "0.56.0",
    "pydantic": "2.14.4",
    "pydantic_core": "2.50.5",
    "h11": "0.16.0",
    "aiosqlite": "0.22.1",
    "certifi": "2026.11.20",
}
found = {}
for wheel in wheel_dir.glob("*.whl"):
    with ZipFile(wheel) as zf:
        names = [n for n in zf.namelist() if n.endswith(".dist-info/METADATA")]
        if not names:
            continue
        metadata = zf.read(names[0]).decode("utf-8", "replace")
        fields = {}
        for line in metadata.splitlines():
            if line.startswith(("Name:", "Version:")):
                k, v = line.split(":", 1)
                fields[k] = v.strip()
        name = fields.get("Name", "").replace("-", "_").lower()
        if name in expected:
            found.setdefault(name, set()).add(fields.get("Version"))

failed = False
for name, version in expected.items():
    versions = found.get(name, set())
    ok = version in versions
    print(("PASS" if ok else "FAIL") + f" {name}=={version}; found={sorted(versions)}")
    failed |= not ok

for abi in ("arm64_v8a", "x86_64"):
    matches = list(wheel_dir.glob(f"pydantic_core-2.50.5-cp313-cp313-android_24_{abi}.whl"))
    ok = len(matches) == 1
    print(("PASS" if ok else "FAIL") + f" pydantic-core Android ABI {abi}")
    failed |= not ok

pydantic_wheels = list(wheel_dir.glob("pydantic-2.14.4-*.whl"))
if pydantic_wheels:
    with ZipFile(pydantic_wheels[0]) as zf:
        meta = next(n for n in zf.namelist() if n.endswith(".dist-info/METADATA"))
        lines = zf.read(meta).decode("utf-8", "replace").splitlines()
    core = [line for line in lines if line.lower().startswith("requires-dist:") and "pydantic-core" in line.lower()]
    print("Pydantic core dependency:", core)
    if not any("==2.50.5" in line for line in core):
        failed = True

sys.exit(1 if failed else 0)
'@

Write-Host "`n=== Verifying staged wheel metadata ===" -ForegroundColor Cyan
$verifyCode | & $python - $TargetWheels
if ($LASTEXITCODE -ne 0) {
    throw 'Wheel metadata verification failed. Android build must not be started.'
}

Write-Host "`nPASS: requirements-android.txt aligned with the verified wheel set." -ForegroundColor Green
Write-Host 'PASS: existing Trade Milad wheel cache was copied, not modified.' -ForegroundColor Green
Write-Host 'NEXT: integrate the existing Android template, then run a Gradle Chaquopy dependency/build check.' -ForegroundColor Cyan
