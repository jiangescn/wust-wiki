package com.wustacm.wiki;

import android.content.Context;
import android.graphics.Color;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.platform.PlatformView;
import java.io.InputStream;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;
import org.json.JSONObject;

final class GeeTestVerificationView implements PlatformView {
    private static final String DORM_ORIGIN = "https://dorm.wustacm.com/";
    private static final String COURSE_STATS_ORIGIN = "https://schedule.wiki.jianges.com/";
    private final WebView web;
    private final MethodChannel channel;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final String captchaId;
    private volatile boolean disposed;
    private boolean started, finished;

    GeeTestVerificationView(Context context, MethodChannel channel, Map<?, ?> args) {
        this.channel = channel;
        Object id = args.get("captchaId");
        captchaId = id instanceof String ? (String) id : "";
        String origin = "courseGradeStats".equals(args.get("scene")) ? COURSE_STATS_ORIGIN : DORM_ORIGIN;
        web = new WebView(context);
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setTextZoom(100);
        web.setBackgroundColor(Boolean.TRUE.equals(args.get("dark")) ? Color.rgb(35, 35, 41) : Color.WHITE);
        web.addJavascriptInterface(new Bridge(), "WikiVerification");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return request.isForMainFrame();
            }
            @Override public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
                if (request.isForMainFrame()) emit("error", null);
            }
        });
        channel.setMethodCallHandler((call, result) -> {
            if (!"start".equals(call.method)) { result.notImplemented(); return; }
            result.success(null);
            if (disposed || started) return;
            started = true;
            try {
                if (!captchaId.matches("[a-fA-F0-9]{32}")) throw new IllegalArgumentException();
                String html;
                try (InputStream input = context.getAssets().open("geetest-verification.html")) {
                    ByteArrayOutputStream output = new ByteArrayOutputStream();
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
                    html = new String(output.toByteArray(), StandardCharsets.UTF_8);
                }
                web.loadDataWithBaseURL(origin, html.replace("__CAPTCHA_ID__", JSONObject.quote(captchaId)), "text/html", "UTF-8", null);
            } catch (Exception error) { emit("error", null); }
        });
    }

    private void emit(String state, Map<String, String> validation) {
        main.post(() -> {
            if (disposed || finished) return;
            if ("verified".equals(state) || "cancelled".equals(state)) finished = true;
            Map<String, Object> event = new HashMap<>();
            event.put("state", state);
            if (validation != null) event.put("validation", validation);
            channel.invokeMethod("event", event);
        });
    }

    private final class Bridge {
        @JavascriptInterface public void postMessage(String raw) {
            if (disposed || raw == null || raw.length() > 65536) return;
            try {
                JSONObject event = new JSONObject(raw);
                String state = event.getString("state");
                if ("verified".equals(state)) {
                    JSONObject data = event.getJSONObject("validation");
                    Map<String, String> proof = new HashMap<>();
                    for (String key : new String[]{"lot_number", "captcha_output", "pass_token", "gen_time"}) {
                        Object value = data.get(key);
                        if (!(value instanceof String) || ((String) value).isEmpty() || ((String) value).length() > 16384) throw new IllegalArgumentException();
                        proof.put(key, (String) value);
                    }
                    emit(state, proof);
                } else if ("ready".equals(state) || "failure".equals(state) || "error".equals(state) || "cancelled".equals(state)) {
                    emit(state, null);
                }
            } catch (Exception error) { emit("error", null); }
        }
    }

    @Override public View getView() { return web; }
    @Override public void dispose() {
        disposed = true;
        channel.setMethodCallHandler(null);
        main.removeCallbacksAndMessages(null);
        web.removeJavascriptInterface("WikiVerification");
        web.stopLoading();
        web.destroy();
    }
}
