package ir.daftar.man

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Process-wide Chaquopy / Uvicorn lifecycle. Call start before loading the
 * bundled WebView page. It returns only after FastAPI's lifespan has created
 * and checked the SQLite schema.
 */
object DaftarManPythonRuntime {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    @Volatile private var apiPort: Int = 0
    @Volatile private var apiToken: String = ""

    fun start(context: Context, onReady: () -> Unit, onError: (String) -> Unit) {
        worker.execute {
            try {
                val appContext = context.applicationContext
                val preferences = appContext.getSharedPreferences("daftar_man_local", Context.MODE_PRIVATE)
                val savedToken = preferences.getString("api_token", null)
                apiToken = savedToken ?: UUID.randomUUID().toString().also {
                    preferences.edit().putString("api_token", it).apply()
                }

                if (!Python.isStarted()) {
                    Python.start(AndroidPlatform(appContext))
                }
                val module = Python.getInstance().getModule("app.android_entry")
                apiPort = module.callAttr(
                    "start_server",
                    appContext.filesDir.absolutePath,
                    0,
                    apiToken
                ).toInt()
                main.post(onReady)
            } catch (error: Throwable) {
                main.post { onError(error.message ?: "راه‌اندازی سرویس محلی ناموفق بود.") }
            }
        }
    }

    fun apiBaseUrl(): String = if (apiPort > 0) "http://127.0.0.1:$apiPort/api/v1" else ""
    fun token(): String = apiToken

    fun createDatabaseBackup(destination: String): String {
        check(apiPort > 0) { "سرویس محلی آماده نیست." }
        return Python.getInstance().getModule("app.android_entry").callAttr(
            "create_backup", "${currentFilesDir}", destination
        ).toString()
    }

    // Set by Activity before using backup functions, always from app-private storage.
    @Volatile var currentFilesDir: String = ""

    fun restoreDatabaseBackup(source: String): Int {
        check(apiPort > 0) { "سرویس محلی آماده نیست." }
        val newPort = Python.getInstance().getModule("app.android_entry").callAttr(
            "restore_backup", currentFilesDir, source, apiToken
        ).toInt()
        apiPort = newPort
        return newPort
    }

    fun stop() {
        worker.execute {
            try {
                if (Python.isStarted() && apiPort > 0) {
                    Python.getInstance().getModule("app.android_entry").callAttr("stop_server")
                }
            } catch (_: Throwable) {
                // Shutdown is best effort; the process will release its resources.
            } finally {
                apiPort = 0
            }
        }
    }
}
