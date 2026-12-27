package com.wustacm.wiki;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.util.Base64;
import ai.onnxruntime.*;
import java.io.InputStream;
import java.io.ByteArrayOutputStream;
import java.nio.FloatBuffer;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.*;
import org.json.*;
import org.bouncycastle.asn1.gm.GMNamedCurves;
import org.bouncycastle.crypto.engines.SM2Engine;
import org.bouncycastle.crypto.engines.SM4Engine;
import org.bouncycastle.crypto.paddings.PaddedBufferedBlockCipher;
import org.bouncycastle.crypto.params.*;
import org.bouncycastle.util.encoders.Hex;

/** Independent platform adapter: established SM algorithms and local ONNX
 * inference only. No account persistence, network or login orchestration. */
final class CampusCardCapabilities {
    private static OrtSession model;
    private static JSONArray charset;
    private static OrtEnvironment environment;
    private static byte[] readAsset(Context context, String name, int limit) throws Exception {
        try (InputStream stream=context.getAssets().open("campus-card/"+name); ByteArrayOutputStream result=new ByteArrayOutputStream()) {
            byte[] block=new byte[8192]; int length;
            while ((length=stream.read(block))!=-1) { if(result.size()+length>limit) throw new IllegalArgumentException(); result.write(block,0,length); }
            return result.toByteArray();
        }
    }
    static byte[] unwrap(String wrapped) throws Exception {
        byte[] ciphertext = org.bouncycastle.util.encoders.Base64.decode(wrapped);
        if (ciphertext.length == 0 || ciphertext.length > 1024 * 1024 || ciphertext.length % 16 != 0) throw new IllegalArgumentException();
        PaddedBufferedBlockCipher cipher = new PaddedBufferedBlockCipher(new SM4Engine());
        cipher.init(false, new KeyParameter("w687-9+3C_H&je_5".getBytes(StandardCharsets.US_ASCII)));
        byte[] output = new byte[cipher.getOutputSize(ciphertext.length)];
        int size = cipher.processBytes(ciphertext, 0, ciphertext.length, output, 0);
        size += cipher.doFinal(output, size);
        return Arrays.copyOf(output, size);
    }
    static String seal(String payload, String publicKey) throws Exception {
        if (payload.length() > 4096) throw new IllegalArgumentException();
        String hex = new String(unwrap(publicKey), StandardCharsets.US_ASCII);
        if (!hex.matches("04[0-9a-fA-F]{128}")) throw new IllegalArgumentException();
        var curve = GMNamedCurves.getByName("sm2p256v1");
        var domain = new ECDomainParameters(curve.getCurve(), curve.getG(), curve.getN(), curve.getH());
        var key = new ECPublicKeyParameters(curve.getCurve().decodePoint(Hex.decode(hex)), domain);
        var cipher = new SM2Engine(SM2Engine.Mode.C1C3C2);
        cipher.init(true, new ParametersWithRandom(key, new SecureRandom()));
        byte[] plain = payload.getBytes(StandardCharsets.UTF_8);
        byte[] sealed = cipher.processBlock(plain, 0, plain.length);
        Arrays.fill(plain, (byte) 0);
        // V8 omits the uncompressed point's 04 prefix.
        return Hex.toHexString(Arrays.copyOfRange(sealed, 1, sealed.length));
    }
    static JSONObject perform(Context context, String operation, JSONObject args) throws Exception {
        return switch (operation) {
            case "cardSeal" -> new JSONObject().put("params", seal(args.getString("payload"), args.getString("publicKey")));
            case "cardUnwrap" -> new JSONObject().put("text", new String(unwrap(args.getString("data")), StandardCharsets.UTF_8));
            case "cardRecognize" -> new JSONObject().put("code", recognize(context, Base64.decode(args.getString("image"), Base64.NO_WRAP)));
            default -> throw new IllegalArgumentException();
        };
    }
    private static synchronized String recognize(Context context, byte[] image) throws Exception {
        if (image.length == 0 || image.length > 1024 * 1024) throw new IllegalArgumentException();
        BitmapFactory.Options bounds = new BitmapFactory.Options(); bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeByteArray(image, 0, image.length, bounds);
        if (bounds.outWidth != 120 || bounds.outHeight != 40) throw new IllegalArgumentException();
        BitmapFactory.Options options = new BitmapFactory.Options(); options.inPreferredConfig = Bitmap.Config.ARGB_8888; options.inScaled = false;
        Bitmap bitmap = BitmapFactory.decodeByteArray(image, 0, image.length, options);
        if (bitmap == null) throw new IllegalArgumentException();
        int width = bitmap.getWidth(), height = bitmap.getHeight();
        int targetWidth = Math.max(1, width * 64 / height);
        if (targetWidth > 1024) { bitmap.recycle(); throw new IllegalArgumentException(); }
        int[] pixels = new int[width * height]; bitmap.getPixels(pixels, 0, width, 0, 0, width, height); bitmap.recycle();
        // Match the server's explicit white alpha background.
        for (int i=0;i<pixels.length;i++) { int p=pixels[i], a=p>>>24; if(a!=255) { int rgb=0xff000000; for(int c=0;c<3;c++){int shift=16-8*c; int v=(p>>shift)&255; rgb|=((v*a+255*(255-a)+127)/255)<<shift;} pixels[i]=rgb; } }
        float[] input = CardOcrPreprocessing.pixels(pixels, width, height, targetWidth);
        if (model == null) {
            environment = OrtEnvironment.getEnvironment();
            byte[] bytes=readAsset(context,"common.onnx",16*1024*1024);
            byte[] characters=readAsset(context,"charset.json",1024*1024);
            JSONObject manifest=new JSONObject(new String(readAsset(context,"manifest.json",65536),StandardCharsets.UTF_8));
            String modelHash=Hex.toHexString(java.security.MessageDigest.getInstance("SHA-256").digest(bytes));
            String charHash=Hex.toHexString(java.security.MessageDigest.getInstance("SHA-256").digest(characters));
            if(!modelHash.equals(manifest.getString("sha256")) || !charHash.equals(manifest.getString("charsetSha256"))) throw new IllegalArgumentException();
            JSONArray alphabet=new JSONArray(new String(characters,StandardCharsets.UTF_8));
            try (OrtSession.SessionOptions settings = new OrtSession.SessionOptions()) {
                settings.setIntraOpNumThreads(1); settings.setInterOpNumThreads(1);
                OrtSession candidate = environment.createSession(bytes, settings);
                if (!candidate.getInputNames().contains("input1") || alphabet.length() != 8210 || !alphabet.getString(0).isEmpty()) { candidate.close(); throw new IllegalArgumentException(); }
                charset = alphabet; model = candidate;
            }
        }
        try (OnnxTensor tensor = OnnxTensor.createTensor(environment, FloatBuffer.wrap(input), new long[]{1,1,64,targetWidth});
             OrtSession.Result result = model.run(Collections.singletonMap("input1", tensor))) {
            Object output = result.get(0).getValue();
            if (!(output instanceof float[][][] logits)) throw new IllegalArgumentException();
            StringBuilder code = new StringBuilder(); int previous = -1;
            for (float[][] step : logits) {
                if (step.length != 1 || step[0].length != charset.length()) throw new IllegalArgumentException();
                int best = 0;
                for (int i = 0; i < step[0].length; i++) { if (!Float.isFinite(step[0][i])) throw new IllegalArgumentException(); if (step[0][i] > step[0][best]) best = i; }
                if (best != previous && best != 0) code.append(charset.getString(best));
                previous = best;
            }
            String text = code.toString();
            // The Dart policy classifies a non-four-character prediction as
            // recognition_failed; model/runtime failures remain platform errors.
            return text;
        }
    }
}
