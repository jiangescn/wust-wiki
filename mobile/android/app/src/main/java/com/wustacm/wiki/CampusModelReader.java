package com.wustacm.wiki;

import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URL;
import java.util.zip.GZIPInputStream;

/** Anonymous transport for the offline reader's public campus model only. */
final class CampusModelReader {
    static final String PREFIX = "/reader-model/campus/";
    private static final String HOST = "https://models.wust.club/campus/";
    private static final String PART = "r[0-9]{3,6}-m[0-9]{1,3}-[a-f0-9]{12}/batched/part-[0-9]{3,4}\\.glb";

    private static final String MESHOPT = "r[0-9]{3,6}-m[0-9]{1,3}-meshopt-[a-f0-9]{12}/"
            + "(?:manifest\\.json|(?:overview|part-[0-9]{3,4})-[a-f0-9]{16}\\.glb)";

    static URL target(String method, String value) {
        try {
            URI uri = new URI(value);
            if (!"GET".equals(method) || !"https".equals(uri.getScheme())
                    || !"appassets.androidplatform.net".equals(uri.getRawAuthority())
                    || uri.getRawQuery() != null || uri.getRawFragment() != null
                    || !uri.getRawPath().startsWith(PREFIX)) return null;
            String file = uri.getRawPath().substring(PREFIX.length());
            if (!file.equals("latest.json") && !file.matches(PART) && !file.matches(MESHOPT)) return null;
            return new URL(HOST + file);
        } catch (Exception invalid) {
            return null;
        }
    }

    static InputStream stream(HttpURLConnection connection) throws IOException {
        // Do not forward WebView cookies or headers. Decode gzip once and stream
        // to Chromium, without materializing another copy of each part in Java.
        try {
            connection.setRequestMethod("GET");
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(60000);
            connection.setRequestProperty("Accept-Encoding", "gzip");
            if (connection.getResponseCode() != 200) throw new IOException("Campus model unavailable");
            InputStream raw = connection.getInputStream();
            String encoding = connection.getContentEncoding();
            InputStream body = "gzip".equalsIgnoreCase(encoding) ? new GZIPInputStream(raw) : raw;
            return new FilterInputStream(body) {
                @Override public void close() throws IOException {
                    try { super.close(); } finally { connection.disconnect(); }
                }
            };
        } catch (IOException | RuntimeException failure) {
            connection.disconnect();
            throw failure;
        }
    }
}
