package com.wustacm.wiki;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.util.AtomicFile;
import io.flutter.plugin.common.MethodChannel.Result;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Single-photo grants are temporary. Keep only a resized still, never the source URI. */
final class BackgroundPhotos {
    private static final int PICK_IMAGE = 0x5601;
    private static final int MAX_EDGE = 1920;
    private static final int MAX_BYTES = 5 * 1024 * 1024;
    private final Activity activity;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private Result picker;

    BackgroundPhotos(Activity activity) {
        this.activity = activity;
    }

    private AtomicFile photoFile() {
        return new AtomicFile(new File(activity.getNoBackupFilesDir(), "wiki-background.jpg"));
    }

    void pick(Result result) {
        if (picker != null) {
            result.error("busy", "正在选择图片", null);
            return;
        }
        picker = result;
        try {
            if (Build.VERSION.SDK_INT >= 33) {
                try {
                    activity.startActivityForResult(
                        new Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*"), PICK_IMAGE);
                    return;
                } catch (ActivityNotFoundException unavailable) {
                    // Fall back to the system document picker on devices without Photos.
                }
            }
            activity.startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"), PICK_IMAGE);
        } catch (RuntimeException error) {
            picker = null;
            result.error("picker_unavailable", "无法打开图片选择器", null);
        }
    }

    boolean onActivityResult(int code, int status, Intent data) {
        if (code != PICK_IMAGE) return false;
        Result result = picker;
        picker = null;
        if (result == null) return true;
        Uri uri = data == null ? null : data.getData();
        if (status != Activity.RESULT_OK) {
            result.success(null);
        } else if (uri == null || !"content".equals(uri.getScheme())) {
            result.error("invalid_image", "图片不可用", null);
        } else {
            worker.execute(() -> {
                try {
                    result.success(resize(activity.getContentResolver(), uri));
                } catch (IOException | RuntimeException | OutOfMemoryError error) {
                    result.error("invalid_image", "无法读取图片", null);
                }
            });
        }
        return true;
    }

    private static byte[] resize(ContentResolver resolver, Uri uri) throws IOException {
        Bitmap bitmap;
        if (Build.VERSION.SDK_INT >= 28) {
            // ImageDecoder applies EXIF orientation as part of decoding.
            bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(resolver, uri),
                (decoder, info, source) -> {
                    decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                    int w = info.getSize().getWidth(), h = info.getSize().getHeight();
                    double ratio = (double) MAX_EDGE / Math.max(w, h);
                    if (ratio < 1) decoder.setTargetSize(
                        Math.max(1, (int) (w * ratio)), Math.max(1, (int) (h * ratio)));
                });
        } else {
            bitmap = decodeLegacy(resolver, uri);
        }
        try {
            ByteArrayOutputStream jpeg = new ByteArrayOutputStream();
            if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 88, jpeg) || jpeg.size() > MAX_BYTES)
                throw new IOException();
            return jpeg.toByteArray();
        } finally {
            bitmap.recycle();
        }
    }

    // Android 7 and 8 need explicit sampling and EXIF correction.
    private static Bitmap decodeLegacy(ContentResolver resolver, Uri uri) throws IOException {
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inJustDecodeBounds = true;
        try (InputStream in = resolver.openInputStream(uri)) {
            BitmapFactory.decodeStream(in, null, options);
        }
        if (options.outWidth < 1 || options.outHeight < 1) throw new IOException();
        int edge = Math.max(options.outWidth, options.outHeight);
        options.inJustDecodeBounds = false;
        options.inSampleSize = 1;
        while (edge > (long) MAX_EDGE * options.inSampleSize) options.inSampleSize *= 2;
        Matrix transform = new Matrix();
        try (InputStream in = resolver.openInputStream(uri)) {
            int orientation = new ExifInterface(in).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1);
            switch (orientation) {
                case ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> transform.setScale(-1, 1);
                case ExifInterface.ORIENTATION_FLIP_VERTICAL -> transform.setScale(1, -1);
                case ExifInterface.ORIENTATION_ROTATE_180 -> transform.setRotate(180);
                case ExifInterface.ORIENTATION_ROTATE_90 -> transform.setRotate(90);
                case ExifInterface.ORIENTATION_ROTATE_270 -> transform.setRotate(270);
                case ExifInterface.ORIENTATION_TRANSPOSE, ExifInterface.ORIENTATION_TRANSVERSE -> {
                    transform.setRotate(orientation == ExifInterface.ORIENTATION_TRANSPOSE ? 90 : 270);
                    transform.postScale(-1, 1);
                }
            }
        } catch (IOException unsupportedExif) {
            // Some decodable formats have no EXIF support on these releases.
        }
        Bitmap original;
        try (InputStream in = resolver.openInputStream(uri)) {
            original = BitmapFactory.decodeStream(in, null, options);
        }
        if (original == null) throw new IOException();
        if (transform.isIdentity()) return original;
        try {
            return Bitmap.createBitmap(original, 0, 0, original.getWidth(), original.getHeight(), transform, true);
        } finally {
            original.recycle();
        }
    }

    void load(Map<String, Object> appearance, Result result) {
        worker.execute(() -> {
            try {
                AtomicFile file = photoFile();
                if (file.getBaseFile().length() <= MAX_BYTES) {
                    byte[] bytes = file.readFully();
                    BitmapFactory.Options bounds = new BitmapFactory.Options();
                    bounds.inJustDecodeBounds = true;
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.length, bounds);
                    if (bounds.outWidth > 0 && bounds.outHeight > 0 &&
                        Math.max(bounds.outWidth, bounds.outHeight) <= MAX_EDGE) {
                        appearance.put("backgroundBytes", bytes);
                    }
                }
            } catch (IOException | RuntimeException ignored) {
                // No saved photo, or it is no longer readable. Restore the rest of the theme.
            }
            result.success(appearance);
        });
    }

    void save(byte[] bytes, SharedPreferences.Editor settings, Result result) {
        worker.execute(() -> {
            try {
                AtomicFile file = photoFile();
                if (bytes == null) {
                    file.delete();
                    if (file.getBaseFile().exists()) throw new IOException();
                } else {
                    if (bytes.length == 0 || bytes.length > MAX_BYTES) throw new IOException();
                    FileOutputStream out = file.startWrite();
                    try {
                        out.write(bytes);
                        file.finishWrite(out);
                    } catch (IOException error) {
                        file.failWrite(out);
                        throw error;
                    }
                }
                settings.putBoolean("hasBackground", bytes != null).apply();
                result.success(null);
            } catch (IOException | RuntimeException error) {
                result.error("save_failed", "无法保存背景图片", null);
            }
        });
    }

    void close() {
        if (picker != null) picker.success(null);
        picker = null;
        worker.shutdown();
    }
}
