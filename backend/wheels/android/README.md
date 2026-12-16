# Android wheelhouse

Place Android-specific `.whl` files directly in this folder (not nested in per-package subfolders). In particular, add `pydantic_core==2.41.5` wheels whose wheel tags match the exact Chaquopy Python tag and every ABI configured for the APK, e.g. `cp311-cp311-android_24_arm64_v8a` and `cp311-cp311-android_24_x86_64` for Python 3.11. The examples are illustrative only; determine the Android API/tag from the actual Chaquopy and NDK configuration.

A Windows, Linux, or macOS wheel is not an Android wheel. `backend/scripts/check_android_wheels.py` validates package version, Python major/minor tag, Android platform tag and ABI marker before Build. No native wheel is bundled in this source ZIP because its compatibility cannot be established without the actual Chaquopy/Python/ABI configuration.
