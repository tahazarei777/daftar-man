# Android / Chaquopy Integration Templates

These files are integration examples, not a complete Android application. The original Android project was not part of the files available in the workspace.

Before merging:

1. Inspect the existing `settings.gradle`, root/app Gradle files, Manifest, package ID, Activity, WebView setup, Chaquopy version, Python runtime version, minSdk, targetSdk and ABI filters.
2. Keep the existing Android wrapper and merge only the required runtime / bridge code. Do not replace the real Activity blindly with `DaftarManActivity.kt`.
3. Set Kotlin `package` statements and source file locations to the real selected package namespace. The `ir.daftar.man` Kotlin package declaration in these examples is provisional and not verified against the old Trade Milad application; change the package statement and folder path to the confirmed new application namespace.
4. Set an explicitly approved unique `applicationId` in the root `app.config.json`; the field is intentionally blank pending inspection.
5. Merge `chaquopy.gradle.snippet` into the app module after checking the plugin version and Android Gradle Plugin compatibility. Do not copy its sample Python 3.11 setting blindly.
6. Apply only the relevant Manifest attributes and permission to the existing manifest.
7. Place correctly tagged Android wheels in `backend/wheels/android/`. Check all ABIs and the exact Chaquopy Python version before building.
8. Confirm the bundled WebView assets are loaded from `file:///android_asset/www/index.html` or adapt the Activity template to the app's current asset path.

The runtime starts Uvicorn on `127.0.0.1` with a dynamically allocated port and local token. The Kotlin bridge exposes the chosen API URL/token only to the locally bundled WebView. The database is rooted in `Context.filesDir`.

No Android build or device test has been performed with these templates in this workspace.
