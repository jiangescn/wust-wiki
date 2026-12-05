package com.wustacm.wiki;

import java.io.ByteArrayInputStream;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URL;
import java.nio.charset.StandardCharsets;

/** System transport for the reader's anonymous, same-origin food requests. */
final class FoodReaderProxy {
    private static final String ENTITY = "[A-Za-z0-9_-]{1,160}";
    private static final String PATH = "/api/food/(?:canteens|stalls/feed|stalls/" + ENTITY
            + "/dishes|dishes/" + ENTITY + "(?:/comments)?|comments/feed|reputation"
            + "|media/[a-fA-F0-9-]{36}(?:/thumbnail|/medium)?)";

    static URL target(String method, String value) {
        try {
            URI uri = new URI(value);
            if (!"GET".equals(method) || !"https".equals(uri.getScheme())
                    || !"appassets.androidplatform.net".equals(uri.getHost())
                    || uri.getUserInfo() != null || uri.getFragment() != null
                    || (uri.getPort() != -1 && uri.getPort() != 443)
                    || uri.getRawPath() == null || !uri.getRawPath().matches(PATH)) return null;
            String query = uri.getRawQuery();
            if (query != null && query.length() > 2048) return null;
            return new URL("https://wiki.wustacm.com" + uri.getRawPath()
                    + (query == null ? "" : "?" + query));
        } catch (Exception invalid) {
            return null;
        }
    }

    static final class Response {
        final int status;
        final String mime;
        final InputStream body;
        Response(int status, String mime, InputStream body) {
            this.status = status;
            this.mime = mime;
            this.body = body;
        }
    }

    interface ConnectionFactory { HttpURLConnection open(URL target) throws IOException; }

    static Response open(String method, String url) {
        return open(method, url, target -> (HttpURLConnection) target.openConnection());
    }

    static Response open(String method, String url, ConnectionFactory factory) {
        URL target = target(method, url);
        if (target == null) return error("GET".equals(method) ? 404 : 405, "接口不存在或不支持此请求");
        HttpURLConnection connection = null;
        try {
            connection = factory.open(target);
            connection.setRequestMethod("GET");
            connection.setInstanceFollowRedirects(false);
            connection.setUseCaches(false);
            connection.setConnectTimeout(5000);
            connection.setReadTimeout(target.getPath().contains("/media/") ? 20000 : 10000);
            connection.setRequestProperty("Accept", "*/*");
            int status = connection.getResponseCode();
            if (status >= 300 && status < 400) {
                connection.disconnect();
                return error(502, "餐饮接口返回了意外的跳转");
            }
            String contentType = connection.getContentType();
            String mime = contentType == null ? "application/octet-stream" : contentType.split(";", 2)[0].trim();
            InputStream body = status >= 400 ? connection.getErrorStream() : connection.getInputStream();
            if (body == null) body = new ByteArrayInputStream(new byte[0]);
            HttpURLConnection owned = connection;
            return new Response(status, mime, new FilterInputStream(body) {
                @Override public void close() throws IOException {
                    try { super.close(); } finally { owned.disconnect(); }
                }
            });
        } catch (IOException unavailable) {
            if (connection != null) connection.disconnect();
            return error(502, "餐饮数据暂时无法连接，请稍后重试");
        }
    }

    private static Response error(int status, String message) {
        String body = "{\"error\":{\"code\":\"FOOD_API_ERROR\",\"message\":\"" + message + "\"}}";
        return new Response(status, "application/json", new ByteArrayInputStream(body.getBytes(StandardCharsets.UTF_8)));
    }
}
