package ir.daftar.man

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.ViewGroup
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.TextView
import android.widget.Toast
import com.chaquo.python.Python
import java.io.File
import java.util.concurrent.Executors

/**
 * Integration template only: merge the lifecycle / WebView / picker logic into
 * the existing Android Activity after inspecting its actual package and design.
 * Do not replace the user's Android project with this sample Activity.
 */
class DaftarManActivity : Activity() {
    private lateinit var webView: WebView
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    companion object {
        private const val REQUEST_CREATE_BACKUP = 7101
        private const val REQUEST_RESTORE_BACKUP = 7102
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        DaftarManPythonRuntime.currentFilesDir = filesDir.absolutePath

        webView = WebView(this)
        webView.layoutParams = ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
        )
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.allowFileAccess = true
        webView.settings.allowContentAccess = false
        webView.settings.allowFileAccessFromFileURLs = false
        webView.settings.allowUniversalAccessFromFileURLs = false
        webView.webChromeClient = WebChromeClient()
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val url = request.url.toString()
                return !(url.startsWith("file:///android_asset/") || url.startsWith("http://127.0.0.1:"))
            }
        }
        setContentView(webView)
        webView.addJavascriptInterface(DaftarManJavascriptBridge(this), "DaftarManBridge")

        DaftarManPythonRuntime.start(this, {
            webView.loadUrl("file:///android_asset/www/index.html")
        }, { message ->
            val errorView = TextView(this).apply {
                text = "راه‌اندازی دفتر من انجام نشد.\n$message"
                textSize = 18f
                setPadding(32, 32, 32, 32)
            }
            setContentView(errorView)
        })
    }

    fun requestDatabaseBackup() {
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/x-sqlite3"
            putExtra(Intent.EXTRA_TITLE, "daftar-man-backup.sqlite3")
        }
        startActivityForResult(intent, REQUEST_CREATE_BACKUP)
    }

    fun requestDatabaseRestore() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/x-sqlite3", "application/vnd.sqlite3", "application/octet-stream"))
        }
        startActivityForResult(intent, REQUEST_RESTORE_BACKUP)
    }

    @Deprecated("Template uses onActivityResult for broad Android compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val uri = data?.data ?: return
        if (resultCode != RESULT_OK) return

        when (requestCode) {
            REQUEST_CREATE_BACKUP -> exportBackup(uri)
            REQUEST_RESTORE_BACKUP -> importBackup(uri)
        }
    }

    private fun exportBackup(destination: Uri) {
        worker.execute {
            val temporary = File(cacheDir, "daftar-man-export-${System.currentTimeMillis()}.sqlite3")
            try {
                DaftarManPythonRuntime.createDatabaseBackup(temporary.absolutePath)
                contentResolver.openOutputStream(destination)?.use { output ->
                    temporary.inputStream().use { input -> input.copyTo(output) }
                } ?: error("امکان نوشتن فایل پشتیبان وجود ندارد.")
                main.post { Toast.makeText(this, "نسخه پشتیبان ذخیره شد.", Toast.LENGTH_LONG).show() }
            } catch (error: Throwable) {
                main.post { Toast.makeText(this, error.message ?: "تهیه نسخه پشتیبان ناموفق بود.", Toast.LENGTH_LONG).show() }
            } finally {
                temporary.delete()
            }
        }
    }

    private fun importBackup(source: Uri) {
        worker.execute {
            val temporary = File(cacheDir, "daftar-man-import-${System.currentTimeMillis()}.sqlite3")
            try {
                contentResolver.openInputStream(source)?.use { input ->
                    temporary.outputStream().use { output -> input.copyTo(output) }
                } ?: error("خواندن فایل انتخاب‌شده ممکن نیست.")
                DaftarManPythonRuntime.restoreDatabaseBackup(temporary.absolutePath)
                main.post {
                    Toast.makeText(this, "پشتیبان بررسی و بازیابی شد.", Toast.LENGTH_LONG).show()
                    webView.reload()
                }
            } catch (error: Throwable) {
                main.post { Toast.makeText(this, error.message ?: "بازیابی نسخه پشتیبان ناموفق بود.", Toast.LENGTH_LONG).show() }
            } finally {
                temporary.delete()
            }
        }
    }

    override fun onDestroy() {
        if (isFinishing && !isChangingConfigurations) DaftarManPythonRuntime.stop()
        webView.destroy()
        worker.shutdown()
        super.onDestroy()
    }

    override fun onBackPressed() {
        if (::webView.isInitialized && webView.canGoBack()) webView.goBack() else super.onBackPressed()
    }
}
