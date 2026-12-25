package com.wustacm.wiki;

import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import java.io.*;
import java.util.*;
import static org.junit.Assert.*;

public class ArticleAssetsTest {
    @Rule public final TemporaryFolder temp = new TemporaryFolder();

    @Test public void opensOnlyRequestedAssetAndKeepsMimeName() throws Exception {
        List<String> calls = new ArrayList<>();
        ArticleAssets item = ArticleAssets.open("_nuxt/main.js", path -> {
            calls.add(path);
            return new ByteArrayInputStream(new byte[]{42});
        });
        assertEquals(Collections.singletonList("wiki-reader/r_nuxt/rmain.js.bin"), calls);
        assertEquals("_nuxt/main.js", item.name);
        try (InputStream stream = item.content) { assertEquals(42, stream.read()); }
    }

    @Test public void generatedNuxtNamesAllowConsecutiveDots() throws Exception {
        String css = "_nuxt/_...HycdN3vA.css";
        ArticleAssets item = ArticleAssets.open(css, path -> {
            assertEquals("wiki-reader/r_nuxt/r_...HycdN3vA.css.bin", path);
            return new ByteArrayInputStream(new byte[]{1});
        });
        assertEquals(css, item.name);
        item.content.close();
    }

    @Test public void directoryRoutesWorkWithAndWithoutTrailingSlash() throws Exception {
        for (String url : new String[]{"campus/major", "campus/major/"}) {
            ArticleAssets item = ArticleAssets.open(url, path -> {
                if (!path.equals("wiki-reader/rcampus/rmajor/rindex.html.bin")) {
                    throw new FileNotFoundException();
                }
                return new ByteArrayInputStream(new byte[0]);
            });
            assertEquals("campus/major/index.html", item.name);
            item.content.close();
        }
    }

    @Test public void rejectsPathsOutsideReaderAndMissingImages() {
        for (String path : new String[]{"", "/outside", "../tools.html", "a/../b", "a/./b", "a/..", "a//b", "a\\b", "a\0b"}) {
            assertThrows(FileNotFoundException.class, () -> ArticleAssets.open(path, name -> {
                throw new AssertionError(name);
            }));
        }
        assertThrows(FileNotFoundException.class, () -> ArticleAssets.open("images/no.png", name -> {
            throw new FileNotFoundException(name);
        }));
    }

    @Test public void onlyRemovesGeneratedFilesInLegacyCacheDirectories() throws Exception {
        File old = temp.newFolder("reader-701");
        File newer = temp.newFolder("reader-702");
        File unrelated = temp.newFolder("reader-manual");
        assertTrue(new File(old, "articles.zip").createNewFile());
        assertTrue(new File(newer, "bundle.partial").createNewFile());
        File keep = new File(newer, "user.pdf");
        assertTrue(keep.createNewFile());
        File other = new File(unrelated, "articles.zip");
        assertTrue(other.createNewFile());
        assertTrue(ArticleAssets.retireLegacyCopies(temp.getRoot()));
        assertFalse(old.exists());
        assertFalse(new File(newer, "bundle.partial").exists());
        assertTrue(keep.exists());
        assertTrue(other.exists());
        assertTrue(ArticleAssets.retireLegacyCopies(temp.getRoot()));
    }
}
