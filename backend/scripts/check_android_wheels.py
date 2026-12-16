from __future__ import annotations

import argparse
import sys
import zipfile
from pathlib import Path

ABI_MARKERS = {
    "arm64-v8a": ("arm64_v8a", "aarch64"),
    "armeabi-v7a": ("armeabi_v7a", "armv7"),
    "x86": ("android_x86", "_x86.whl"),
    "x86_64": ("x86_64",),
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Check the native Pydantic Core Android wheelhouse.")
    parser.add_argument("--wheelhouse", type=Path, required=True)
    parser.add_argument("--python", required=True, help="Chaquopy Python major.minor, e.g. 3.11")
    parser.add_argument("--abis", required=True, help="Comma-separated Android ABIs")
    parser.add_argument("--pydantic-core", default="2.50.5")
    args = parser.parse_args()

    major_minor = args.python.split(".")
    if len(major_minor) != 2 or not all(part.isdigit() for part in major_minor):
        print("--python must be MAJOR.MINOR (for example 3.11)")
        return 2
    cp_tag = f"cp{major_minor[0]}{major_minor[1]}"
    wheelhouse = args.wheelhouse.resolve()
    if not wheelhouse.is_dir():
        print(f"Android wheelhouse does not exist: {wheelhouse}")
        return 3

    wheels = list(wheelhouse.glob(f"pydantic_core-{args.pydantic_core}-*.whl"))
    if not wheels:
        print(f"Missing pydantic_core=={args.pydantic_core} Android wheel in {wheelhouse}")
        return 4

    metadata = []
    for wheel in wheels:
        try:
            with zipfile.ZipFile(wheel) as archive:
                wheel_files = [name for name in archive.namelist() if name.endswith(".dist-info/WHEEL")]
                tags = []
                for name in wheel_files:
                    for line in archive.read(name).decode("utf-8", "replace").splitlines():
                        if line.startswith("Tag:"):
                            tags.append(line.partition(":")[2].strip())
                metadata.append((wheel, tags))
        except (OSError, zipfile.BadZipFile) as exc:
            print(f"Unreadable wheel {wheel.name}: {exc}")

    requested_abis = [item.strip() for item in args.abis.split(",") if item.strip()]
    missing = []
    for abi in requested_abis:
        markers = ABI_MARKERS.get(abi)
        if not markers:
            missing.append(f"unsupported ABI name {abi}")
            continue
        matches = []
        for wheel, tags in metadata:
            combined = " ".join(tags) + " " + wheel.name
            has_android = "android" in combined
            has_python = cp_tag in combined or "abi3" in combined
            has_arch = any(marker in combined for marker in markers)
            if has_android and has_python and has_arch:
                matches.append(wheel.name)
        if not matches:
            missing.append(f"{abi}: no Android wheel tagged for {cp_tag}")
        else:
            print(f"OK  {abi}: {matches[0]}")

    if missing:
        print("\nWheel validation failed:")
        for item in missing:
            print(f" - {item}")
        print("A Windows/Linux wheel is not a substitute for an Android wheel.")
        return 5
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
