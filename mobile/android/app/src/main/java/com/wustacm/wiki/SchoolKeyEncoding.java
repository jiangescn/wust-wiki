package com.wustacm.wiki;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.interfaces.ECPublicKey;
import java.util.LinkedHashMap;
import java.util.Map;

/** WebAuthn encoding adapted from xiaoka520/WUSTFoundation's local authenticator (AGPL-3.0). */
final class SchoolKeyEncoding {
    static byte[] authenticatorData(String rp, int flags, long counter) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write(MessageDigest.getInstance("SHA-256").digest(rp.getBytes(StandardCharsets.UTF_8)));
        out.write(flags);
        for (int shift = 24; shift >= 0; shift -= 8) out.write((int)(counter >>> shift) & 255);
        return out.toByteArray();
    }

    static byte[] registration(String rp, byte[] id, ECPublicKey key) throws Exception {
        ByteArrayOutputStream data = new ByteArrayOutputStream();
        data.write(authenticatorData(rp, 0x41, 0));
        data.write(new byte[16]);
        data.write(id.length >>> 8);
        data.write(id.length & 255);
        data.write(id);
        Map<Object,Object> cose = new LinkedHashMap<>();
        cose.put(1, 2);
        cose.put(3, -7);
        cose.put(-1, 1);
        cose.put(-2, coordinate(key.getW().getAffineX().toByteArray()));
        cose.put(-3, coordinate(key.getW().getAffineY().toByteArray()));
        data.write(cbor(cose));
        Map<Object,Object> attestation = new LinkedHashMap<>();
        attestation.put("fmt", "none");
        attestation.put("attStmt", new LinkedHashMap<>());
        attestation.put("authData", data.toByteArray());
        return cbor(attestation);
    }

    private static byte[] coordinate(byte[] bytes) {
        byte[] value = new byte[32];
        int count = Math.min(32, bytes.length);
        System.arraycopy(bytes, bytes.length - count, value, 32 - count, count);
        return value;
    }

    static byte[] cbor(Object value) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        if (value instanceof Integer number) {
            head(out, number >= 0 ? 0 : 1, number >= 0 ? number : -1L - number);
        } else if (value instanceof byte[] bytes) {
            head(out, 2, bytes.length);
            out.write(bytes);
        } else if (value instanceof String text) {
            byte[] bytes = text.getBytes(StandardCharsets.UTF_8);
            head(out, 3, bytes.length);
            out.write(bytes);
        } else if (value instanceof Map<?,?> map) {
            head(out, 5, map.size());
            for (Map.Entry<?,?> entry : map.entrySet()) {
                out.write(cbor(entry.getKey()));
                out.write(cbor(entry.getValue()));
            }
        } else throw new IllegalArgumentException("Unsupported CBOR value");
        return out.toByteArray();
    }

    private static void head(ByteArrayOutputStream out, int type, long size) {
        if (size < 24) out.write((type << 5) | (int)size);
        else if (size < 256) { out.write((type << 5) | 24); out.write((int)size); }
        else { out.write((type << 5) | 25); out.write((int)(size >>> 8)); out.write((int)size); }
    }
}
