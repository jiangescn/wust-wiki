package com.wustacm.wiki;

import java.io.File;
import java.io.FileNotFoundException;
import java.io.IOException;
import java.io.InputStream;

/** Maps the reader's local URLs to the files staged by stageWikiAssets. */
final class ArticleAssets {
    interface Source {
        InputStream open(String name) throws IOException;
    }

    final String name;
    final InputStream content;

    private ArticleAssets(String name, Source source) throws IOException {
        this.name = name;
        this.content = source.open("wiki-reader/r" + name.replace("/", "/r") + ".bin");
    }

    static boolean validPath(String path) {
        if (path.isEmpty() || path.startsWith("/") || path.contains("\\") ||
                path.indexOf(0) >= 0 || path.contains("//")) return false;
        // Nuxt emits filenames with consecutive dots. Reject path segments only.
        if (path.indexOf('.') >= 0) {
            for (String part : path.split("/")) {
                if (part.equals(".") || part.equals("..")) return false;
            }
        }
        return true;
    }

    static ArticleAssets open(String path, Source source) throws IOException {
        if (!validPath(path)) throw new FileNotFoundException("Invalid article path");
        if (path.endsWith("/")) return new ArticleAssets(path + "index.html", source);
        try {
            return new ArticleAssets(path, source);
        } catch (FileNotFoundException missing) {
            return new ArticleAssets(path + "/index.html", source);
        }
    }

    // Before dock.5 every update could leave a full reader ZIP behind. Only
    // remove the two known cache files, never other files in those folders.
    static boolean retireLegacyCopies(File cache) {
        File[] dirs = cache.listFiles((parent, name) -> name.matches("reader-[0-9]+"));
        if (dirs == null) return false;
        boolean complete = true;
        for (File dir : dirs) {
            try {
                File expected = new File(cache.getCanonicalFile(), dir.getName());
                if (!dir.isDirectory() || !expected.equals(dir.getCanonicalFile())) continue;
                for (String name : new String[]{"articles.zip", "bundle.partial"}) {
                    File copy = new File(dir, name);
                    if (copy.isFile() && !copy.delete()) complete = false;
                }
                // File.delete only removes an empty directory.
                dir.delete();
            } catch (IOException ignored) {
                complete = false;
            }
        }
        return complete;
    }
}
