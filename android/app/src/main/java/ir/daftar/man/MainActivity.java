package ir.daftar.man;
import android.webkit.WebResourceResponse;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Collections;
import java.util.Locale;
import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.view.ViewGroup;
import android.webkit.WebResourceError;
import android.webkit.ConsoleMessage;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.TextView;
import android.widget.Toast;

import com.chaquo.python.Python;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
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
        showStatus("در حال آماده‌سازی دفتر من و پایگاه داده…");

        DaftarManApplication application = (DaftarManApplication) getApplication();
        application.backend().whenComplete((backend, error) -> runOnUiThread(() -> {
            if (isFinishing() || isDestroyed()) return;
            if (error != null) {
                Log.e(TAG, "Backend startup failed", error);
                showStatus("راه‌اندازی پایگاه داده و سرویس محلی ناموفق بود. برنامه را دوباره اجرا کنید.");
                return;
            }
            openFrontend(backend.port);
        }));
    }

    private void showStatus(String message) {
        if (statusView == null) {
            statusView = new TextView(this);
            statusView.setTextSize(18f);
            statusView.setGravity(Gravity.CENTER);
            statusView.setPadding(32, 32, 32, 32);
        }
        statusView.setText(message);
        setContentView(statusView);
    }


private void openFrontend(int apiPort) {
    webView = new WebView(this);

    webView.setLayoutParams(new ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
    ));

    webView.getSettings().setJavaScriptEnabled(true);
    webView.getSettings().setDomStorageEnabled(true);

    // Do not expose local files to JavaScript.
    webView.getSettings().setAllowFileAccess(false);
    webView.getSettings().setAllowContentAccess(false);
    webView.getSettings().setAllowFileAccessFromFileURLs(false);
    webView.getSettings().setAllowUniversalAccessFromFileURLs(false);

    webView.addJavascriptInterface(
            new DaftarManBridge(this),
            "DaftarManBridge"
    );

    // JavaScript error logging.
    webView.setWebChromeClient(new WebChromeClient() {
        @Override
        public boolean onConsoleMessage(ConsoleMessage message) {
            Log.e(TAG, "WEBVIEW_CONSOLE: " + message.message()
                    + " | " + message.sourceId()
                    + ":" + message.lineNumber());
            return true;
        }
    });

    webView.setWebViewClient(new WebViewClient() {

        // Serve Vue assets from Android assets using the local API origin.
        @Override
        public WebResourceResponse shouldInterceptRequest(
                WebView view,
                WebResourceRequest request) {

            Uri uri = request.getUrl();
            String path = uri.getPath();

            if ("http".equals(uri.getScheme())
                    && "127.0.0.1".equals(uri.getHost())
                    && uri.getPort() == apiPort
                    && path != null
                    && path.startsWith("/assets/")) {

                String assetPath = "www" + path;

                if (assetPath.contains("..")) {
                    return new WebResourceResponse(
                            "text/plain", "UTF-8", 403, "Forbidden",
                            Collections.emptyMap(),
                            new ByteArrayInputStream(new byte[0])
                    );
                }

                try {
                    String mime = getAssetMimeType(assetPath);

                    InputStream stream = getAssets().open(assetPath);

                    String encoding = mime.startsWith("text/")
                            || mime.contains("javascript")
                            || mime.contains("json")
                            || mime.contains("svg")
                            ? "UTF-8" : null;

                    return new WebResourceResponse(
                            mime,
                            encoding,
                            200,
                            "OK",
                            Collections.emptyMap(),
                            stream
                    );

                } catch (IOException error) {
                    Log.e(TAG, "Could not load Android asset: " + assetPath, error);

                    return new WebResourceResponse(
                            "text/plain",
                            "UTF-8",
                            404,
                            "Not Found",
                            Collections.emptyMap(),
                            new ByteArrayInputStream(new byte[0])
                    );
                }
            }

            return super.shouldInterceptRequest(view, request);
        }

        @Override
        public boolean shouldOverrideUrlLoading(
                WebView view,
                WebResourceRequest request) {

            Uri uri = request.getUrl();

            // Allow only the local application origin.
            if ("http".equals(uri.getScheme())
                    && "127.0.0.1".equals(uri.getHost())
                    && uri.getPort() == apiPort) {
                return false;
            }

            Log.w(TAG, "Blocked external navigation: " + uri);
            return true;
        }

        @Override
        public void onReceivedError(
                WebView view,
                WebResourceRequest request,
                WebResourceError error) {

            Log.e(TAG, "WEBVIEW_LOAD_ERROR url=" + request.getUrl()
                    + " mainFrame=" + request.isForMainFrame()
                    + " code=" + error.getErrorCode()
                    + " description=" + error.getDescription());

            if (request.isForMainFrame()) {
                runOnUiThread(() -> showStatus(
                        "بارگذاری رابط دفتر من ناموفق بود. لطفاً گزارش خطا را بررسی کنید."
                ));
            }
        }
    });

    setContentView(webView);

    try {
        String html = readAndroidAssetText("www/index.html");
        String localOrigin = "http://127.0.0.1:" + apiPort + "/";

        Log.i(TAG, "Loading frontend with local origin: " + localOrigin);

        webView.loadDataWithBaseURL(
                localOrigin,
                html,
                "text/html",
                "UTF-8",
                null
        );

    } catch (IOException error) {
        Log.e(TAG, "Could not read frontend index.html", error);

        showStatus("فایل اصلی رابط برنامه پیدا نشد.");
    }
}


private String readAndroidAssetText(String assetPath) throws IOException {
    try (
            InputStream input = getAssets().open(assetPath);
            ByteArrayOutputStream output = new ByteArrayOutputStream()
    ) {
        byte[] buffer = new byte[8192];
        int count;

        while ((count = input.read(buffer)) != -1) {
            output.write(buffer, 0, count);
        }

        return output.toString("UTF-8");
    }
}

private static String getAssetMimeType(String path) {
    String name = path.toLowerCase(Locale.ROOT);

    if (name.endsWith(".html")) return "text/html";
    if (name.endsWith(".js") || name.endsWith(".mjs")) return "text/javascript";
    if (name.endsWith(".css")) return "text/css";
    if (name.endsWith(".json")) return "application/json";
    if (name.endsWith(".svg")) return "image/svg+xml";

    if (name.endsWith(".png")) return "image/png";
    if (name.endsWith(".jpg") || name.endsWith(".jpeg")) return "image/jpeg";
    if (name.endsWith(".webp")) return "image/webp";
    if (name.endsWith(".ico")) return "image/x-icon";

    if (name.endsWith(".woff")) return "font/woff";
    if (name.endsWith(".woff2")) return "font/woff2";
    if (name.endsWith(".ttf")) return "font/ttf";
    if (name.endsWith(".otf")) return "font/otf";

    return "application/octet-stream";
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
                try (InputStream input = new FileInputStream(temporary);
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
                     OutputStream output = new FileOutputStream(temporary)) {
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
