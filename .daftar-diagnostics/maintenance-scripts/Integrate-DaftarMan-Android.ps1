[CmdletBinding()]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$TemplateRoot = 'I:\siedar\back-end\trade-milad',
    [string]$ApplicationId = 'ir.daftar.man'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Write-Info([string]$Message) { Write-Host "[DaftarMan Android] $Message" -ForegroundColor Cyan }
function Write-Ok([string]$Message) { Write-Host "[PASS] $Message" -ForegroundColor Green }
function Stop-Now([string]$Message) { throw "[DaftarMan Android] $Message" }
function Save-Backup([string]$Path, [string]$BackupRoot) {
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $relative = $Path.Substring($script:ProjectRoot.Length).TrimStart('\','/')
        $target = Join-Path $BackupRoot $relative
        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
        Copy-Item -LiteralPath $Path -Destination $target -Force
        Write-Info "Backup: $target"
    }
}
function Write-Utf8NoBom([string]$Path, [string]$Content) {
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

$script:ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot)
$TemplateRoot = [IO.Path]::GetFullPath($TemplateRoot)
$Android = Join-Path $script:ProjectRoot 'android'
$TemplateAndroid = Join-Path $TemplateRoot 'android'
$ConfigPath = Join-Path $script:ProjectRoot 'app.config.json'
$BuilderPath = Join-Path $script:ProjectRoot '.trade-build\build-daftar-android.ps1'
$RequirementsPath = Join-Path $script:ProjectRoot 'backend\requirements-android.txt'
$PythonPath = Join-Path $script:ProjectRoot 'backend\.venv\Scripts\python.exe'
$Wheelhouse = Join-Path $script:ProjectRoot '.trade-android-build\wheels'

Write-Host '=== DaftarMan Android integration (safe, isolated copy) ===' -ForegroundColor Cyan
Write-Host "Project:       $script:ProjectRoot"
Write-Host "Template:      $TemplateRoot"
Write-Host "Android target:$Android"
Write-Host "ApplicationId:$ApplicationId"

foreach ($path in @($script:ProjectRoot, $TemplateAndroid, $ConfigPath, $BuilderPath, $RequirementsPath, $PythonPath, $Wheelhouse)) {
    if (-not (Test-Path -LiteralPath $path)) { Stop-Now "Required path is missing: $path" }
}
if (Test-Path -LiteralPath $Android) {
    Stop-Now "Target Android folder already exists: $Android. Nothing was overwritten. Review it manually or move it aside before running this integration script."
}
if ($ApplicationId -notmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$') {
    Stop-Now "Invalid applicationId: $ApplicationId"
}
if ($ApplicationId -eq 'ir.trademilad.app') {
    Stop-Now 'The Trade Milad applicationId is prohibited for DaftarMan.'
}

$oldAppGradle = Join-Path $TemplateAndroid 'app\build.gradle'
$oldSettings = Join-Path $TemplateAndroid 'settings.gradle'
$oldManifest = Join-Path $TemplateAndroid 'app\src\main\AndroidManifest.xml'
$oldNetworkConfig = Join-Path $TemplateAndroid 'app\src\main\res\xml\network_security_config.xml'
$oldGradleProperties = Join-Path $TemplateAndroid 'gradle.properties'
foreach ($path in @($oldAppGradle, $oldSettings, $oldManifest, $oldNetworkConfig)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Stop-Now "Template file is missing: $path" }
}

$oldGradleText = Get-Content -LiteralPath $oldAppGradle -Raw
$agpMatch = [regex]::Match($oldGradleText, 'id\s+[''"]com\.android\.application[''"]\s+version\s+[''"]([^''"]+)[''"]')
$chaquoMatch = [regex]::Match($oldGradleText, 'id\s+[''"]com\.chaquo\.python[''"]\s+version\s+[''"]([^''"]+)[''"]')
$compileMatch = [regex]::Match($oldGradleText, 'compileSdk\s+(\d+)')
$minMatch = [regex]::Match($oldGradleText, 'minSdk\s+(\d+)')
$targetMatch = [regex]::Match($oldGradleText, 'targetSdk\s+(\d+)')
$ndkMatch = [regex]::Match($oldGradleText, 'ndkVersion\s+[''"]([^''"]+)[''"]')
$pythonMatch = [regex]::Match($oldGradleText, '(?s)chaquopy\s*\{.*?version\s*=\s*[''"](\d+\.\d+)[''"]')
$oldIdMatch = [regex]::Match($oldGradleText, 'applicationId\s+[''"]([^''"]+)[''"]')
foreach ($entry in @(
    @{Name='Android Gradle Plugin';Match=$agpMatch},
    @{Name='Chaquopy plugin';Match=$chaquoMatch},
    @{Name='compileSdk';Match=$compileMatch},
    @{Name='minSdk';Match=$minMatch},
    @{Name='targetSdk';Match=$targetMatch},
    @{Name='NDK version';Match=$ndkMatch},
    @{Name='Chaquopy Python';Match=$pythonMatch},
    @{Name='Template applicationId';Match=$oldIdMatch}
)) {
    if (-not $entry.Match.Success) { Stop-Now "Could not extract $($entry.Name) from the reference app/build.gradle." }
}
$agp = $agpMatch.Groups[1].Value
$chaquo = $chaquoMatch.Groups[1].Value
$compileSdk = [int]$compileMatch.Groups[1].Value
$minSdk = [int]$minMatch.Groups[1].Value
$targetSdk = [int]$targetMatch.Groups[1].Value
$ndkVersion = $ndkMatch.Groups[1].Value
$pythonVersion = $pythonMatch.Groups[1].Value
if ($minSdk -lt 24) { Stop-Now "Chaquopy $chaquo requires minSdk >= 24; template minSdk is $minSdk." }

$pythonVersionText = (& $PythonPath --version 2>&1 | Out-String)
$pythonRuntimeMatch = [regex]::Match($pythonVersionText, '(\d+\.\d+)')
if (-not $pythonRuntimeMatch.Success -or $pythonRuntimeMatch.Groups[1].Value -ne $pythonVersion) {
    Stop-Now "Python mismatch: Android template expects $pythonVersion but backend venv reports '$($pythonVersionText.Trim())'."
}

$reqText = Get-Content -LiteralPath $RequirementsPath -Raw
$coreMatch = [regex]::Match($reqText, '(?im)^\s*pydantic[-_]core\s*==\s*([^\s;#]+)')
if (-not $coreMatch.Success) { Stop-Now 'Could not find a pinned pydantic-core version in backend/requirements-android.txt.' }
$coreVersion = $coreMatch.Groups[1].Value
$cpTag = 'cp' + ($pythonVersion -replace '\.', '')
$wheelNames = @(
    "pydantic_core-$coreVersion-$cpTag-$cpTag-android_24_arm64_v8a.whl",
    "pydantic_core-$coreVersion-$cpTag-$cpTag-android_24_x86_64.whl"
)
foreach ($wheelName in $wheelNames) {
    if (-not (Test-Path -LiteralPath (Join-Path $Wheelhouse $wheelName) -PathType Leaf)) {
        Stop-Now "Required Android native wheel is missing: $(Join-Path $Wheelhouse $wheelName)"
    }
}

# Ensure template only contributes reusable infrastructure; signing identity and Trade Milad Java are not copied.
$networkText = Get-Content -LiteralPath $oldNetworkConfig -Raw
if ($networkText -notmatch '127\.0\.0\.1' -or $networkText -notmatch 'cleartextTrafficPermitted="true"') {
    Stop-Now 'The reference network security config does not explicitly permit HTTP loopback. Review it before integration.'
}

$diagRoot = Join-Path $script:ProjectRoot '.daftar-diagnostics'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = Join-Path $diagRoot "android-integration-backup-$stamp"
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
Save-Backup $ConfigPath $backupRoot
Save-Backup $BuilderPath $backupRoot
Save-Backup (Join-Path $script:ProjectRoot 'backend\scripts\check_android_wheels.py') $backupRoot

# Create a fresh DaftarMan Android module using only generic template settings/resources.
New-Item -ItemType Directory -Path $Android -Force | Out-Null
$javaPackagePath = $ApplicationId.Replace('.', [IO.Path]::DirectorySeparatorChar)
$javaSourceRoot = Join-Path $Android (Join-Path 'app\src\main\java' $javaPackagePath)
New-Item -ItemType Directory -Path $javaSourceRoot -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $Android 'app\src\main\res\xml') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $Android 'app\src\main\res\drawable') -Force | Out-Null
Copy-Item -LiteralPath $oldSettings -Destination (Join-Path $Android 'settings.gradle')
if (Test-Path -LiteralPath $oldGradleProperties) {
    Copy-Item -LiteralPath $oldGradleProperties -Destination (Join-Path $Android 'gradle.properties')
}
$settingsText = Get-Content -LiteralPath (Join-Path $Android 'settings.gradle') -Raw
$settingsText = [regex]::Replace($settingsText, 'rootProject\.name\s*=\s*[''"][^''"]+[''"]', "rootProject.name = 'DaftarMan'")
Write-Utf8NoBom (Join-Path $Android 'settings.gradle') $settingsText
Copy-Item -LiteralPath $oldNetworkConfig -Destination (Join-Path $Android 'app\src\main\res\xml\network_security_config.xml')

$gradleContent = @"
plugins {
    id 'com.android.application' version '$agp'
    id 'com.chaquo.python' version '$chaquo'
}

def daftarRoot = rootProject.projectDir.parentFile
def daftarWheelhouse = new File(daftarRoot, '.trade-android-build/wheels')
def daftarRequirements = new File(daftarRoot, 'backend/requirements-android.txt')

android {
    namespace '$ApplicationId'
    compileSdk $compileSdk
    ndkVersion '$ndkVersion'

    defaultConfig {
        applicationId '$ApplicationId'
        minSdk $minSdk
        targetSdk $targetSdk
        versionCode 1
        versionName '1.0.0'
        ndk {
            abiFilters 'arm64-v8a', 'x86_64'
        }
    }

    buildTypes {
        release {
            // Local installable build only. This deliberately does NOT reuse
            // the Trade Milad private signing key or its release certificate.
            signingConfig signingConfigs.debug
            minifyEnabled false
        }
    }
}

chaquopy {
    defaultConfig {
        version = '$pythonVersion'
        def pythonExecutable = System.getenv('TRADE_ANDROID_BUILD_PYTHON')
        if (pythonExecutable) {
            buildPython(pythonExecutable)
        }
        pip {
            options('--no-index', '--find-links', daftarWheelhouse.absolutePath)
            install('-r', daftarRequirements.absolutePath)
        }
    }
}
"@
Write-Utf8NoBom (Join-Path $Android 'app\build.gradle') $gradleContent

$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <application
        android:name=".DaftarManApplication"
        android:allowBackup="false"
        android:icon="@drawable/ic_daftar_man"
        android:label="دفتر من"
        android:networkSecurityConfig="@xml/network_security_config"
        android:supportsRtl="true"
        android:theme="@android:style/Theme.Material.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:configChanges="orientation|screenSize|keyboardHidden"
            android:exported="true"
            android:windowSoftInputMode="adjustResize">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
"@
Write-Utf8NoBom (Join-Path $Android 'app\src\main\AndroidManifest.xml') $manifest

$icon = @'
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="48dp" android:height="48dp" android:viewportWidth="48" android:viewportHeight="48">
    <path android:fillColor="#2F806B" android:pathData="M8,3h32a5,5 0,0 1,5 5v32a5,5 0,0 1,-5 5h-32a5,5 0,0 1,-5 -5v-32a5,5 0,0 1,5 -5z" />
    <path android:fillColor="#FFFFFFFF" android:pathData="M14,11h20a2,2 0,0 1,2 2v22a2,2 0,0 1,-2 2h-20a2,2 0,0 1,-2 -2v-22a2,2 0,0 1,2 -2z" />
    <path android:fillColor="#2F806B" android:pathData="M18,17h12v2h-12zM18,23h12v2h-12zM18,29h8v2h-8z" />
</vector>
'@
Write-Utf8NoBom (Join-Path $Android 'app\src\main\res\drawable\ic_daftar_man.xml') $icon

$applicationJava = @'
package ir.daftar.man;

import android.app.Application;
import android.content.SharedPreferences;
import android.util.Base64;
import android.util.Log;

import com.chaquo.python.Python;
import com.chaquo.python.android.AndroidPlatform;

import java.security.SecureRandom;
import java.util.concurrent.CompletableFuture;

public final class DaftarManApplication extends Application {
    private static final String TAG = "DaftarMan";
    private final CompletableFuture<BackendInfo> backend = new CompletableFuture<>();
    private volatile String apiToken = "";
    private volatile String apiBaseUrl = "";
    private volatile int apiPort = 0;

    @Override
    public void onCreate() {
        super.onCreate();
        SharedPreferences preferences = getSharedPreferences("daftar_man_private", MODE_PRIVATE);
        apiToken = preferences.getString("api_token", null);
        if (apiToken == null || apiToken.isEmpty()) {
            byte[] secret = new byte[32];
            new SecureRandom().nextBytes(secret);
            apiToken = Base64.encodeToString(secret,
                    Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING);
            preferences.edit().putString("api_token", apiToken).apply();
        }

        Thread pythonThread = new Thread(() -> {
            try {
                if (!Python.isStarted()) {
                    Python.start(new AndroidPlatform(getApplicationContext()));
                }
                int port = Python.getInstance()
                        .getModule("app.android_entry")
                        .callAttr("start_server", getFilesDir().getAbsolutePath(), 0, apiToken)
                        .toInt();
                apiPort = port;
                apiBaseUrl = "http://127.0.0.1:" + port + "/api/v1";
                backend.complete(new BackendInfo(apiBaseUrl, port));
                Log.i(TAG, "Local API is ready on loopback port " + port);
            } catch (Throwable error) {
                Log.e(TAG, "Could not start DaftarMan Python backend", error);
                backend.completeExceptionally(error);
            }
        }, "daftar-man-python");
        pythonThread.setDaemon(true);
        pythonThread.start();
    }

    public CompletableFuture<BackendInfo> backend() { return backend; }
    public String apiToken() { return apiToken; }
    public String apiBaseUrl() { return apiBaseUrl; }
    public int apiPort() { return apiPort; }

    public static final class BackendInfo {
        public final String baseUrl;
        public final int port;
        BackendInfo(String baseUrl, int port) {
            this.baseUrl = baseUrl;
            this.port = port;
        }
    }
}
'@
$applicationJava = $applicationJava.Replace('package ir.daftar.man;', "package $ApplicationId;")
Write-Utf8NoBom (Join-Path $javaSourceRoot 'DaftarManApplication.java') $applicationJava

$bridgeJava = @'
package ir.daftar.man;

import android.webkit.JavascriptInterface;

public final class DaftarManBridge {
    private final MainActivity activity;
    private final DaftarManApplication application;

    DaftarManBridge(MainActivity activity) {
        this.activity = activity;
        this.application = (DaftarManApplication) activity.getApplication();
    }

    @JavascriptInterface
    public String getApiBaseUrl() { return application.apiBaseUrl(); }

    @JavascriptInterface
    public String getApiToken() { return application.apiToken(); }

    @JavascriptInterface
    public void createDatabaseBackup() {
        activity.runOnUiThread(activity::requestDatabaseBackup);
    }

    @JavascriptInterface
    public void restoreDatabaseBackup() {
        activity.runOnUiThread(activity::requestDatabaseRestore);
    }
}
'@
$bridgeJava = $bridgeJava.Replace('package ir.daftar.man;', "package $ApplicationId;")
Write-Utf8NoBom (Join-Path $javaSourceRoot 'DaftarManBridge.java') $bridgeJava

$activityJava = @'
package ir.daftar.man;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.ViewGroup;
import android.webkit.WebResourceRequest;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.TextView;
import android.widget.Toast;
import android.util.Log;

import com.chaquo.python.Python;

import java.io.File;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class MainActivity extends Activity {
    private static final String TAG = "DaftarMan";
    private static final int CREATE_BACKUP = 7301;
    private static final int RESTORE_BACKUP = 7302;
    private final ExecutorService fileWorker = Executors.newSingleThreadExecutor();
    private WebView webView;
    private TextView statusView;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        statusView = new TextView(this);
        statusView.setText("در حال آماده‌سازی دفتر من و پایگاه داده…");
        statusView.setTextSize(18f);
        statusView.setGravity(android.view.Gravity.CENTER);
        statusView.setPadding(32, 32, 32, 32);
        setContentView(statusView);

        DaftarManApplication application = (DaftarManApplication) getApplication();
        application.backend().whenComplete((backend, error) -> runOnUiThread(() -> {
            if (isFinishing() || isDestroyed()) return;
            if (error != null) {
                Log.e(TAG, "Backend startup failed", error);
                statusView.setText("راه‌اندازی پایگاه داده و سرویس محلی ناموفق بود. برنامه را دوباره اجرا کنید.");
                return;
            }
            openFrontend(backend.port);
        }));
    }

    private void openFrontend(int apiPort) {
        webView = new WebView(this);
        webView.setLayoutParams(new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
        webView.getSettings().setJavaScriptEnabled(true);
        webView.getSettings().setDomStorageEnabled(true);
        webView.getSettings().setAllowFileAccess(true);
        webView.getSettings().setAllowContentAccess(false);
        webView.getSettings().setAllowFileAccessFromFileURLs(false);
        webView.getSettings().setAllowUniversalAccessFromFileURLs(false);
        webView.addJavascriptInterface(new DaftarManBridge(this), "DaftarManBridge");
        webView.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri uri = request.getUrl();
                if ("file".equals(uri.getScheme()) &&
                        uri.toString().startsWith("file:///android_asset/")) return false;
                if ("http".equals(uri.getScheme()) &&
                        "127.0.0.1".equals(uri.getHost()) && uri.getPort() == apiPort) return false;
                return true;
            }

            @Override
            public void onReceivedError(WebView view, WebResourceRequest request,
                                        android.webkit.WebResourceError error) {
                if (request.isForMainFrame()) {
                    runOnUiThread(() -> {
                        if (statusView != null) statusView.setText("بارگذاری رابط دفتر من ناموفق بود.");
                        if (webView != null) webView.setVisibility(WebView.GONE);
                    });
                }
            }
        });
        setContentView(webView);
        webView.loadUrl("file:///android_asset/www/index.html");
    }

    public void requestDatabaseBackup() {
        Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("application/x-sqlite3")
                .putExtra(Intent.EXTRA_TITLE, "daftar-man-backup.sqlite3");
        startActivityForResult(intent, CREATE_BACKUP);
    }

    public void requestDatabaseRestore() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("*/*")
                .putExtra(Intent.EXTRA_MIME_TYPES, new String[]{
                        "application/x-sqlite3", "application/vnd.sqlite3", "application/octet-stream"});
        startActivityForResult(intent, RESTORE_BACKUP);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (resultCode != RESULT_OK || data == null || data.getData() == null) return;
        Uri uri = data.getData();
        if (requestCode == CREATE_BACKUP) exportBackup(uri);
        if (requestCode == RESTORE_BACKUP) importBackup(uri);
    }

    private void exportBackup(Uri destination) {
        fileWorker.execute(() -> {
            File temporary = new File(getCacheDir(), "daftar-man-export.sqlite3");
            try {
                Python.getInstance().getModule("app.android_entry")
                        .callAttr("create_backup", getFilesDir().getAbsolutePath(), temporary.getAbsolutePath());
                try (InputStream input = temporary.getInputStream();
                     OutputStream output = getContentResolver().openOutputStream(destination, "wt")) {
                    if (output == null) throw new IllegalStateException("فایل مقصد قابل نوشتن نیست.");
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                }
                runOnUiThread(() -> Toast.makeText(this, "نسخه پشتیبان ذخیره شد.", Toast.LENGTH_LONG).show());
            } catch (Throwable error) {
                Log.e(TAG, "Backup export failed", error);
                runOnUiThread(() -> Toast.makeText(this, "تهیه نسخه پشتیبان ناموفق بود.", Toast.LENGTH_LONG).show());
            } finally {
                temporary.delete();
            }
        });
    }

    private void importBackup(Uri source) {
        fileWorker.execute(() -> {
            File temporary = new File(getCacheDir(), "daftar-man-import.sqlite3");
            try {
                try (InputStream input = getContentResolver().openInputStream(source);
                     OutputStream output = temporary.getOutputStream()) {
                    if (input == null) throw new IllegalStateException("فایل انتخاب‌شده قابل خواندن نیست.");
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                }
                Python.getInstance().getModule("app.android_entry")
                        .callAttr("restore_backup", getFilesDir().getAbsolutePath(),
                                temporary.getAbsolutePath(),
                                ((DaftarManApplication) getApplication()).apiToken());
                runOnUiThread(() -> {
                    Toast.makeText(this, "نسخه پشتیبان بازیابی شد.", Toast.LENGTH_LONG).show();
                    if (webView != null) webView.reload();
                });
            } catch (Throwable error) {
                Log.e(TAG, "Backup restore failed", error);
                runOnUiThread(() -> Toast.makeText(this, "بازیابی نسخه پشتیبان ناموفق بود.", Toast.LENGTH_LONG).show());
            } finally {
                temporary.delete();
            }
        });
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) webView.goBack();
        else super.onBackPressed();
    }

    @Override
    protected void onDestroy() {
        if (webView != null) {
            webView.removeJavascriptInterface("DaftarManBridge");
            webView.destroy();
            webView = null;
        }
        fileWorker.shutdown();
        super.onDestroy();
    }
}
'@
$activityJava = $activityJava.Replace('package ir.daftar.man;', "package $ApplicationId;")
Write-Utf8NoBom (Join-Path $javaSourceRoot 'MainActivity.java') $activityJava

# Update centralized app configuration.
$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
$config.applicationId = $ApplicationId
$config.androidProject = 'android'
$config.chaquopyPythonSource = 'app/src/main/python/app'
$config.androidWheelhouse = '.trade-android-build/wheels'
$config.androidAbis = @('arm64-v8a', 'x86_64')
$config.referenceBuildRoot = $TemplateRoot
$config.applicationIdNote = 'New DaftarMan package ID; does not reuse the Trade Milad application ID or signing key.'
$config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8

# Make the Android wheel checker follow the pinned pydantic-core requirement instead of a stale hard-coded version.
$builderText = Get-Content -LiteralPath $BuilderPath -Raw
if ($builderText -notmatch '\$script:PydanticCoreVersion') {
    $anchor = '$wheelhouse = Join-Path $ProjectRoot $script:Config.androidWheelhouse'
    if (-not $builderText.Contains($anchor)) { Stop-Now 'Could not locate wheelhouse initialization in the DaftarMan build script; it was not patched.' }
    $insert = @'
$androidRequirementsPath = Join-Path $script:Backend 'requirements-android.txt'
$androidRequirementsText = Get-Content -LiteralPath $androidRequirementsPath -Raw
$coreVersionMatch = [regex]::Match($androidRequirementsText, '(?im)^\s*pydantic[-_]core\s*==\s*([^\s;#]+)')
if (-not $coreVersionMatch.Success) { Stop-Build 'Could not read the pinned pydantic-core version from requirements-android.txt.' }
$script:PydanticCoreVersion = $coreVersionMatch.Groups[1].Value
'@
    $builderText = $builderText.Replace($anchor, $anchor + "`r`n" + $insert)
    $builderText = $builderText.Replace("'--pydantic-core', '2.41.5'", "'--pydantic-core', `$script:PydanticCoreVersion")
    Write-Utf8NoBom $BuilderPath $builderText
}

# Set the standalone checker default to the staged wheel version; the build script also passes it explicitly.
$checkerPath = Join-Path $script:ProjectRoot 'backend\scripts\check_android_wheels.py'
if (Test-Path -LiteralPath $checkerPath) {
    $checkerText = Get-Content -LiteralPath $checkerPath -Raw
    $checkerText = $checkerText.Replace('default="2.41.5"', 'default="2.50.5"')
    Write-Utf8NoBom $checkerPath $checkerText
}

Write-Ok "Android project created at $Android"
Write-Ok "Gradle plugin versions: AGP $agp / Chaquopy $chaquo"
Write-Ok "Python $pythonVersion; compileSdk $compileSdk; minSdk $minSdk; targetSdk $targetSdk; NDK $ndkVersion"
Write-Ok "New independent applicationId: $ApplicationId"
Write-Ok "Chaquopy Python package target: android/app/src/main/python/app"
Write-Ok "Android wheelhouse: .trade-android-build/wheels (pydantic-core $coreVersion)"
Write-Ok 'Trade Milad signing configuration and Java application sources were NOT copied.'
Write-Host "Backups: $backupRoot" -ForegroundColor Yellow
Write-Host "NEXT: run the Android preflight / Gradle dependency check. This script has not built an APK." -ForegroundColor Cyan
