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