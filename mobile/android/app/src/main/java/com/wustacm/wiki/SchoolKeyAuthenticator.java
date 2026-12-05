package com.wustacm.wiki;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.security.interfaces.ECPublicKey;
import java.security.spec.ECGenParameterSpec;
import org.json.*;

final class SchoolKeyAuthenticator {
    private final KeyStore keys;
    private final SharedPreferences counters;

    SchoolKeyAuthenticator(Context context) throws Exception {
        keys = KeyStore.getInstance("AndroidKeyStore");
        keys.load(null);
        counters = context.getSharedPreferences("school-key-counters", Context.MODE_PRIVATE);
    }

    static String encode(byte[] value) {
        return Base64.encodeToString(value, Base64.URL_SAFE | Base64.NO_PADDING | Base64.NO_WRAP);
    }

    private static byte[] decode(String value) {
        if (value.isEmpty() || value.length() > 8192 || !value.matches("[A-Za-z0-9_-]+={0,2}")) throw new IllegalArgumentException();
        return Base64.decode(value, Base64.URL_SAFE | Base64.NO_WRAP);
    }

    private static String rp(JSONObject options, boolean creating) throws JSONException {
        String rp = creating ? options.getJSONObject("rp").optString("id", "auth.wust.edu.cn")
                : options.optString("rpId", "auth.wust.edu.cn");
        if (!rp.equals("auth.wust.edu.cn") && !rp.equals("wust.edu.cn")) throw new IllegalArgumentException();
        int size = decode(options.getString("challenge")).length;
        if (size < 16 || size > 1024) throw new IllegalArgumentException();
        return rp;
    }

    private static String alias(String account, String id) throws Exception {
        if (account.isEmpty() || account.length() > 128 || decode(id).length != 32) throw new IllegalArgumentException();
        return "WustWiki.school-key." + encode(MessageDigest.getInstance("SHA-256").digest(account.getBytes(StandardCharsets.UTF_8))) + "." + id;
    }

    private static byte[] clientData(String type, JSONObject options) throws JSONException {
        return new JSONObject().put("type", type).put("challenge", encode(decode(options.getString("challenge"))))
                .put("origin", "https://auth.wust.edu.cn").put("crossOrigin", false).toString().getBytes(StandardCharsets.UTF_8);
    }

    synchronized JSONObject perform(String operation, JSONObject args) throws Exception {
        String account = args.getString("account");
        if (operation.equals("passkeyCreate")) {
            JSONObject options = args.getJSONObject("options");
            String relyingParty = rp(options, true);
            boolean supported = false;
            JSONArray algorithms = options.getJSONArray("pubKeyCredParams");
            for (int i = 0; i < algorithms.length(); i++) {
                JSONObject algorithm = algorithms.getJSONObject(i);
                supported |= algorithm.optString("type").equals("public-key") && algorithm.optInt("alg") == -7;
            }
            if (!supported) throw new IllegalArgumentException();
            byte[] id = new byte[32];
            new SecureRandom().nextBytes(id);
            String credential = encode(id), name = alias(account, credential);
            KeyPairGenerator generator = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore");
            generator.initialize(new KeyGenParameterSpec.Builder(name, KeyProperties.PURPOSE_SIGN | KeyProperties.PURPOSE_VERIFY)
                    .setAlgorithmParameterSpec(new ECGenParameterSpec("secp256r1"))
                    .setDigests(KeyProperties.DIGEST_SHA256).setUserAuthenticationRequired(false).build());
            KeyPair pair = generator.generateKeyPair();
            try {
                JSONObject response = new JSONObject()
                        .put("clientDataJSON", encode(clientData("webauthn.create", options)))
                        .put("attestationObject", encode(SchoolKeyEncoding.registration(relyingParty, id, (ECPublicKey)pair.getPublic())));
                JSONObject result = new JSONObject().put("id", credential).put("type", "public-key")
                        .put("response", response).put("clientExtensionResults", new JSONObject());
                return new JSONObject().put("credential", result);
            } catch (Exception error) { keys.deleteEntry(name); throw error; }
        }
        String id = args.getString("credentialId"), name = alias(account, id);
        if (operation.equals("passkeyExists")) return new JSONObject().put("exists", keys.containsAlias(name));
        if (operation.equals("passkeyDelete")) {
            keys.deleteEntry(name);
            if (!counters.edit().remove(name).commit()) throw new java.io.IOException();
            return new JSONObject().put("ok", true);
        }
        if (!operation.equals("passkeySign") || !keys.containsAlias(name)) throw new IllegalArgumentException();
        JSONObject options = args.getJSONObject("options");
        String relyingParty = rp(options, false);
        JSONArray allowed = options.optJSONArray("allowCredentials");
        if (allowed != null && allowed.length() > 0) {
            boolean found = false;
            for (int i = 0; i < allowed.length(); i++) {
                JSONObject item = allowed.getJSONObject(i);
                found |= "public-key".equals(item.optString("type")) && MessageDigest.isEqual(decode(item.getString("id")), decode(id));
            }
            if (!found) throw new IllegalArgumentException();
        }
        long count = counters.getLong(name, 0) + 1;
        if (count > 0xffffffffL || !counters.edit().putLong(name, count).commit()) throw new java.io.IOException();
        // Matches WUSTFoundation's explicitly enabled silent experiment, including its UP/UV assertion semantics.
        byte[] authData = SchoolKeyEncoding.authenticatorData(relyingParty, 0x05, count);
        byte[] client = clientData("webauthn.get", options);
        Signature signer = Signature.getInstance("SHA256withECDSA");
        signer.initSign((PrivateKey)keys.getKey(name, null));
        signer.update(authData);
        signer.update(MessageDigest.getInstance("SHA-256").digest(client));
        JSONObject response = new JSONObject().put("authenticatorData", encode(authData))
                .put("clientDataJSON", encode(client)).put("signature", encode(signer.sign())).put("userHandle", JSONObject.NULL);
        return new JSONObject().put("credential", new JSONObject().put("id", id).put("type", "public-key")
                .put("response", response).put("clientExtensionResults", new JSONObject()));
    }
}
