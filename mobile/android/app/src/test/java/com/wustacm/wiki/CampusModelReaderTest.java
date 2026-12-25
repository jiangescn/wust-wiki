package com.wustacm.wiki;

import org.junit.Test;
import static org.junit.Assert.*;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.zip.GZIPOutputStream;

public class CampusModelReaderTest {
    private static final String ORIGIN = "https://appassets.androidplatform.net/reader-model/campus/";
    private static final String PATH = "r091-m4-f3de857a55b7/batched/part-092.glb";
    private static final String MODEL = "https://models.wust.club/campus/";

    @Test public void servesOnlyTheKnownModelPaths() {
        for (String path : new String[]{"latest.json", PATH, PATH.replace("m4", "m2")}) {
            assertEquals(MODEL + path, CampusModelReader.target("GET", ORIGIN + path).toString());
        }
        assertNull(CampusModelReader.target("POST", ORIGIN + PATH));
        for (String invalid : new String[]{"other.json", "../latest.json", "%2e%2e/latest.json",
                "latest.json?url=x", PATH + "#fragment", "https://example.org/part-092.glb",
                PATH.replace("batched", "private"), PATH.replace("glb", "html")}) {
            assertNull(CampusModelReader.target("GET", ORIGIN + invalid));
        }
        assertNull(CampusModelReader.target("GET", ORIGIN.replace("https:", "http:") + PATH));
        assertNull(CampusModelReader.target("GET", ORIGIN.replace(".net/", ".net.example/") + PATH));
    }

    @Test public void allowsThePublishedMeshoptManifestOverviewAndDetailsOnly() {
        String directory = "r091-m4-meshopt-f144ace0f59c/";
        for (String name : new String[]{"manifest.json", "overview-075a17d89f970a82.glb",
                "part-000-2d6cb85a7871ea34.glb", "part-099-864f99786ccb13fd.glb"}) {
            String path = directory + name;
            assertEquals(MODEL + path, CampusModelReader.target("GET", ORIGIN + path).toString());
            assertNull(CampusModelReader.target("POST", ORIGIN + path));
            assertNull(CampusModelReader.target("GET", ORIGIN + path + "?x"));
        }
        for (String invalid : new String[]{"latest.json", "other.glb", "overview.glb", "part-001.glb",
                "../manifest.json", "part-000-2d6cb85a7871ea34.js", "private/overview-075a17d89f970a82.glb"}) {
            assertNull(CampusModelReader.target("GET", ORIGIN + directory + invalid));
        }
    }

    private static class Connection extends HttpURLConnection {
        boolean closed;
        final byte[] content;
        final String encoding;
        final int status;
        Connection(byte[] content, String encoding, int status) throws Exception {
            super(new URL(MODEL + PATH));
            this.content = content;
            this.encoding = encoding;
            this.status = status;
        }
        @Override public void connect() {}
        @Override public boolean usingProxy() { return false; }
        @Override public void disconnect() { closed = true; }
        @Override public int getResponseCode() { return status; }
        @Override public String getContentEncoding() { return encoding; }
        @Override public InputStream getInputStream() { return new ByteArrayInputStream(content); }
    }

    @Test public void decodesOnceAndReleasesConnection() throws Exception {
        byte[] bytes = "glTF".getBytes(StandardCharsets.UTF_8);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (GZIPOutputStream gzip = new GZIPOutputStream(out)) { gzip.write(bytes); }
        for (Connection c : new Connection[]{new Connection(bytes, null, 200),
                new Connection(out.toByteArray(), "gzip", 200)}) {
            try (InputStream body = CampusModelReader.stream(c)) {
                assertArrayEquals(bytes, body.readAllBytes());
                assertFalse(c.getInstanceFollowRedirects());
                assertNull(c.getRequestProperty("Cookie"));
                assertNull(c.getRequestProperty("Authorization"));
            }
            assertTrue(c.closed);
        }
        for (Connection c : new Connection[]{new Connection(bytes, null, 302),
                new Connection(bytes, "gzip", 200), new Connection(bytes, null, 404)}) {
            assertThrows(IOException.class, () -> CampusModelReader.stream(c));
            assertTrue(c.closed);
        }
    }
}
