package com.wustacm.wiki;

import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.List;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.Assert.*;

public class ReaderImagesTest {
    @Rule public final TemporaryFolder temp = new TemporaryFolder();
    private static final String ABC = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
    private static final String DEF = "cb8379ac2098aa165029e3938a51da0bcecfc008fd6795f401178647f96c5b34";
    private static final ArticleAssets.Source INDEX = name -> {
        assertEquals("reader-images.properties", name);
        return bytes(ReaderImages.MAP + "=3," + ABC + "\n" + ReaderImages.TEACHING + "=3," + DEF + "\n");
    };

    private static InputStream bytes(String value) {
        return new ByteArrayInputStream(value.getBytes(StandardCharsets.US_ASCII));
    }

    private String read(String path, ArticleAssets.Source assets, ReaderImages.Download fetch) throws IOException {
        try (InputStream in = ReaderImages.open(path, temp.getRoot(), assets, fetch)) {
            return new String(in.readAllBytes(), StandardCharsets.US_ASCII);
        }
    }

    @Test public void downloadsOnlyRequestedFileThenOpensOffline() throws Exception {
        assertEquals("abc", read(ReaderImages.MAP, INDEX, url -> {
            assertEquals("https://download.wust.club/wiki/media/" + ABC + "/huangjiahu-campus-map.jpg", url.toString());
            return bytes("abc");
        }));
        ReaderImages.Download offline = url -> { throw new IOException("offline"); };
        assertEquals("abc", read(ReaderImages.MAP, INDEX, offline));
        assertThrows(IOException.class, () -> read(ReaderImages.TEACHING, INDEX, offline));
        assertEquals("def", read(ReaderImages.TEACHING, INDEX, url -> {
            assertEquals("https://download.wust.club/wiki/media/" + DEF + "/teach1.png", url.toString());
            return bytes("def");
        }));
        assertEquals("def", read(ReaderImages.TEACHING, INDEX, offline));
    }

    @Test public void neverPublishesAnInterruptedOversizedOrCorruptFile() throws Exception {
        for (String body : List.of("", "ab", "abcd", "bad")) {
            assertThrows(IOException.class, () -> read(ReaderImages.MAP, INDEX, url -> bytes(body)));
        }
        assertThrows(IOException.class, () -> read(ReaderImages.MAP, INDEX, url -> new InputStream() {
            int bytes;
            @Override public int read() throws IOException {
                if (bytes++ == 0) return 'a';
                throw new IOException("connection lost");
            }
        }));
        assertEquals(0, new File(temp.getRoot(), "reader-images").list().length);
        assertEquals("abc", read(ReaderImages.MAP, INDEX, url -> bytes("abc")));
    }

    @Test public void refreshesAfterEvictionOrVersionChange() throws Exception {
        AtomicInteger count = new AtomicInteger();
        ReaderImages.Download get = url -> { count.incrementAndGet(); return bytes("abc"); };
        read(ReaderImages.MAP, INDEX, get);
        File target = new File(temp.getRoot(), "reader-images/" + ABC + ".jpg");
        Files.write(target.toPath(), new byte[]{1});
        assertEquals("abc", read(ReaderImages.MAP, INDEX, get));
        Files.write(target.toPath(), new byte[]{1, 2, 3});
        assertEquals("abc", read(ReaderImages.MAP, INDEX, get));
        assertTrue(target.delete());
        assertEquals("abc", read(ReaderImages.MAP, INDEX, get));
        assertEquals(4, count.get());
        ArticleAssets.Source update = name -> bytes(ReaderImages.MAP + "=3," + DEF);
        assertEquals("def", read(ReaderImages.MAP, update, url -> bytes("def")));
    }

    @Test public void twoReadersShareOneDownload() throws Exception {
        ExecutorService readers = Executors.newFixedThreadPool(2);
        AtomicInteger calls = new AtomicInteger();
        CountDownLatch start = new CountDownLatch(2);
        Callable<String> load = () -> {
            start.countDown();
            assertTrue(start.await(3, TimeUnit.SECONDS));
            return read(ReaderImages.MAP, INDEX, url -> {
                calls.incrementAndGet();
                return bytes("abc");
            });
        };
        try {
            Future<String> article = readers.submit(load);
            Future<String> original = readers.submit(load);
            assertEquals("abc", article.get(5, TimeUnit.SECONDS));
            assertEquals("abc", original.get(5, TimeUnit.SECONDS));
            assertEquals(1, calls.get());
        } finally {
            readers.shutdownNow();
        }
    }

    @Test public void unknownPathsAndInvalidVersionsCannotFetch() {
        ReaderImages.Download reject = url -> { throw new AssertionError(url); };
        for (String path : List.of("../" + ReaderImages.MAP, "images/campus/other.png",
                ReaderImages.TEACHING + "?x", "https://example.org/teach1.png")) {
            assertFalse(ReaderImages.handles(path));
            assertThrows(IOException.class, () -> read(path, INDEX, reject));
        }
        assertThrows(IOException.class, () -> read(ReaderImages.MAP, name -> bytes("invalid"), reject));
    }
}
