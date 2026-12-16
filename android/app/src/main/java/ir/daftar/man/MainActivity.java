package ir.daftar.man;

import java.io.FileInputStream;
import java.io.FileOutputStream;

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
        statusView.setText("Ã˜Â¯Ã˜Â± Ã˜Â­Ã˜Â§Ã™â€ž Ã˜Â¢Ã™â€¦Ã˜Â§Ã˜Â¯Ã™â€¡Ã¢â‚¬Å’Ã˜Â³Ã˜Â§Ã˜Â²Ã›Å’ Ã˜Â¯Ã™ÂÃ˜ÂªÃ˜Â± Ã™â€¦Ã™â€  Ã™Ë† Ã™Â¾Ã˜Â§Ã›Å’ÃšÂ¯Ã˜Â§Ã™â€¡ Ã˜Â¯Ã˜Â§Ã˜Â¯Ã™â€¡Ã¢â‚¬Â¦");
        statusView.setTextSize(18f);
        statusView.setGravity(android.view.Gravity.CENTER);
        statusView.setPadding(32, 32, 32, 32);
        setContentView(statusView);

        DaftarManApplication application = (DaftarManApplication) getApplication();
        application.backend().whenComplete((backend, error) -> runOnUiThread(() -> {
            if (isFinishing() || isDestroyed()) return;
            if (error != null) {
                Log.e(TAG, "Backend startup failed", error);
                statusView.setText("Ã˜Â±Ã˜Â§Ã™â€¡Ã¢â‚¬Å’Ã˜Â§Ã™â€ Ã˜Â¯Ã˜Â§Ã˜Â²Ã›Å’ Ã™Â¾Ã˜Â§Ã›Å’ÃšÂ¯Ã˜Â§Ã™â€¡ Ã˜Â¯Ã˜Â§Ã˜Â¯Ã™â€¡ Ã™Ë† Ã˜Â³Ã˜Â±Ã™Ë†Ã›Å’Ã˜Â³ Ã™â€¦Ã˜Â­Ã™â€žÃ›Å’ Ã™â€ Ã˜Â§Ã™â€¦Ã™Ë†Ã™ÂÃ™â€š Ã˜Â¨Ã™Ë†Ã˜Â¯. Ã˜Â¨Ã˜Â±Ã™â€ Ã˜Â§Ã™â€¦Ã™â€¡ Ã˜Â±Ã˜Â§ Ã˜Â¯Ã™Ë†Ã˜Â¨Ã˜Â§Ã˜Â±Ã™â€¡ Ã˜Â§Ã˜Â¬Ã˜Â±Ã˜Â§ ÃšÂ©Ã™â€ Ã›Å’Ã˜Â¯.");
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
                        if (statusView != null) statusView.setText("Ã˜Â¨Ã˜Â§Ã˜Â±ÃšÂ¯Ã˜Â°Ã˜Â§Ã˜Â±Ã›Å’ Ã˜Â±Ã˜Â§Ã˜Â¨Ã˜Â· Ã˜Â¯Ã™ÂÃ˜ÂªÃ˜Â± Ã™â€¦Ã™â€  Ã™â€ Ã˜Â§Ã™â€¦Ã™Ë†Ã™ÂÃ™â€š Ã˜Â¨Ã™Ë†Ã˜Â¯.");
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
                try (InputStream input = new FileInputStream(temporary);
                     OutputStream output = getContentResolver().openOutputStream(destination, "wt")) {
                    if (output == null) throw new IllegalStateException("Ã™ÂÃ˜Â§Ã›Å’Ã™â€ž Ã™â€¦Ã™â€šÃ˜ÂµÃ˜Â¯ Ã™â€šÃ˜Â§Ã˜Â¨Ã™â€ž Ã™â€ Ã™Ë†Ã˜Â´Ã˜ÂªÃ™â€  Ã™â€ Ã›Å’Ã˜Â³Ã˜Âª.");
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                }
                runOnUiThread(() -> Toast.makeText(this, "Ã™â€ Ã˜Â³Ã˜Â®Ã™â€¡ Ã™Â¾Ã˜Â´Ã˜ÂªÃ›Å’Ã˜Â¨Ã˜Â§Ã™â€  Ã˜Â°Ã˜Â®Ã›Å’Ã˜Â±Ã™â€¡ Ã˜Â´Ã˜Â¯.", Toast.LENGTH_LONG).show());
            } catch (Throwable error) {
                Log.e(TAG, "Backup export failed", error);
                runOnUiThread(() -> Toast.makeText(this, "Ã˜ÂªÃ™â€¡Ã›Å’Ã™â€¡ Ã™â€ Ã˜Â³Ã˜Â®Ã™â€¡ Ã™Â¾Ã˜Â´Ã˜ÂªÃ›Å’Ã˜Â¨Ã˜Â§Ã™â€  Ã™â€ Ã˜Â§Ã™â€¦Ã™Ë†Ã™ÂÃ™â€š Ã˜Â¨Ã™Ë†Ã˜Â¯.", Toast.LENGTH_LONG).show());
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
                    if (input == null) throw new IllegalStateException("Ã™ÂÃ˜Â§Ã›Å’Ã™â€ž Ã˜Â§Ã™â€ Ã˜ÂªÃ˜Â®Ã˜Â§Ã˜Â¨Ã¢â‚¬Å’Ã˜Â´Ã˜Â¯Ã™â€¡ Ã™â€šÃ˜Â§Ã˜Â¨Ã™â€ž Ã˜Â®Ã™Ë†Ã˜Â§Ã™â€ Ã˜Â¯Ã™â€  Ã™â€ Ã›Å’Ã˜Â³Ã˜Âª.");
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                }
                Python.getInstance().getModule("app.android_entry")
                        .callAttr("restore_backup", getFilesDir().getAbsolutePath(),
                                temporary.getAbsolutePath(),
                                ((DaftarManApplication) getApplication()).apiToken());
                runOnUiThread(() -> {
                    Toast.makeText(this, "Ã™â€ Ã˜Â³Ã˜Â®Ã™â€¡ Ã™Â¾Ã˜Â´Ã˜ÂªÃ›Å’Ã˜Â¨Ã˜Â§Ã™â€  Ã˜Â¨Ã˜Â§Ã˜Â²Ã›Å’Ã˜Â§Ã˜Â¨Ã›Å’ Ã˜Â´Ã˜Â¯.", Toast.LENGTH_LONG).show();
                    if (webView != null) webView.reload();
                });
            } catch (Throwable error) {
                Log.e(TAG, "Backup restore failed", error);
                runOnUiThread(() -> Toast.makeText(this, "Ã˜Â¨Ã˜Â§Ã˜Â²Ã›Å’Ã˜Â§Ã˜Â¨Ã›Å’ Ã™â€ Ã˜Â³Ã˜Â®Ã™â€¡ Ã™Â¾Ã˜Â´Ã˜ÂªÃ›Å’Ã˜Â¨Ã˜Â§Ã™â€  Ã™â€ Ã˜Â§Ã™â€¦Ã™Ë†Ã™ÂÃ™â€š Ã˜Â¨Ã™Ë†Ã˜Â¯.", Toast.LENGTH_LONG).show());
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