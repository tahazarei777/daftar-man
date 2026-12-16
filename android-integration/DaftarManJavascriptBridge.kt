package ir.daftar.man

import android.app.Activity
import android.webkit.JavascriptInterface

/** Only expose this bridge to the bundled, locally packaged WebView content. */
class DaftarManJavascriptBridge(private val activity: DaftarManActivity) {
    @JavascriptInterface
    fun getApiBaseUrl(): String = DaftarManPythonRuntime.apiBaseUrl()

    @JavascriptInterface
    fun getApiToken(): String = DaftarManPythonRuntime.token()

    @JavascriptInterface
    fun createDatabaseBackup() {
        activity.runOnUiThread { activity.requestDatabaseBackup() }
    }

    @JavascriptInterface
    fun restoreDatabaseBackup() {
        activity.runOnUiThread { activity.requestDatabaseRestore() }
    }
}
