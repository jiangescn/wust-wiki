package com.wustacm.wiki;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Properties;

/** Two versioned public images. All disk and network work runs on the reader's request thread. */
final class ReaderImages {
    static final String MAP = "images/campus/huangjiahu-campus-map.jpg";
    static final String TEACHING = "images/campus/teach1.png";
    private static final Object MAP_LOCK = new Object();
    private static final Object TEACHING_LOCK = new Object();
    private static final String BASE = "https://download.wust.club/wiki/media/";

    interface Download {
        InputStream open(URL url) throws IOException;
    }

    static boolean handles(String path) {
        return MAP.equals(path) || TEACHING.equals(path);
    }

    static InputStream open(String path, File cache, ArticleAssets.Source assets) throws IOException {
        return open(path, cache, assets, ReaderImages::download);
    }

    static InputStream open(String path, File cache, ArticleAssets.Source assets, Download fetch) throws IOException {
        if (!handles(path)) throw new IOException("Unknown reader image");
        Properties versions = new Properties();
        try (InputStream in = assets.open("reader-images.properties")) {
            versions.load(in);
        }
        String entry = versions.getProperty(path, "");
        if (!entry.matches("[1-9][0-9]{0,7},[0-9a-f]{64}")) throw new IOException("Invalid reader image entry");
        int size = Integer.parseInt(entry.substring(0, entry.indexOf(',')));
        String digest = entry.substring(entry.indexOf(',') + 1);
        File directory = new File(cache, "reader-images");
        File target = new File(directory, digest + path.substring(path.lastIndexOf('.')));
        // WebViews for the article and the zoom viewer can ask for the same image concurrently.
        synchronized (MAP.equals(path) ? MAP_LOCK : TEACHING_LOCK) {
            if (target.length() == size) {
                try (FileInputStream cached = new FileInputStream(target)) {
                    if (matches(cached, null, size, digest)) return new FileInputStream(target);
                }
            }
            if (!directory.mkdirs() && !directory.isDirectory()) throw new IOException("No image cache");
            File partial = new File(directory, target.getName() + ".part");
            URL url = new URL(BASE + digest + "/" + new File(path).getName());
            try {
                try (InputStream input = fetch.open(url); FileOutputStream output = new FileOutputStream(partial)) {
                    if (!matches(input, output, size, digest)) throw new IOException("Invalid reader image");
                }
                // Only an invalid file can remain here. Windows refuses to rename over it.
                if (target.exists() && !target.delete()) throw new IOException("Cannot replace reader image");
                if (!partial.renameTo(target)) throw new IOException("Cannot save reader image");
            } finally {
                partial.delete();
            }
            return new FileInputStream(target);
        }
    }

    private static boolean matches(InputStream input, FileOutputStream copy, int size, String digest)
            throws IOException {
        MessageDigest hash = sha256();
        byte[] buffer = new byte[32768];
        int count = 0;
        for (int n; (n = input.read(buffer)) != -1; ) {
            count += n;
            if (count > size) return false;
            hash.update(buffer, 0, n);
            if (copy != null) copy.write(buffer, 0, n);
        }
        return count == size && digest.equals(hex(hash.digest()));
    }

    private static MessageDigest sha256() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException impossible) {
            throw new AssertionError(impossible);
        }
    }

    private static String hex(byte[] bytes) {
        StringBuilder value = new StringBuilder(64);
        for (byte b : bytes) value.append(Character.forDigit((b >>> 4) & 15, 16)).append(Character.forDigit(b & 15, 16));
        return value.toString();
    }

    private static InputStream download(URL url) throws IOException {
        HttpURLConnection connection = (HttpURLConnection) url.openConnection();
        connection.setUseCaches(false);
        connection.setConnectTimeout(6000);
        connection.setReadTimeout(15000);
        connection.setInstanceFollowRedirects(false);
        connection.setRequestProperty("Accept-Encoding", "identity");
        try {
            if (connection.getResponseCode() != 200) throw new IOException("Reader image unavailable");
            return new java.io.FilterInputStream(connection.getInputStream()) {
                @Override public void close() throws IOException {
                    try { super.close(); } finally { connection.disconnect(); }
                }
            };
        } catch (IOException | RuntimeException error) {
            connection.disconnect();
            throw error;
        }
    }
}
