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