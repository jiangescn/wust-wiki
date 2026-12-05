package com.wustacm.wiki;

import org.junit.Test;
import static org.junit.Assert.*;
import java.nio.charset.StandardCharsets;
import java.security.KeyPairGenerator;
import java.security.MessageDigest;
import java.security.interfaces.ECPublicKey;
import java.security.spec.ECGenParameterSpec;
import java.util.Arrays;
import java.util.LinkedHashMap;

public class SchoolKeyEncodingTest {
    @Test public void assertionBindsTheSchoolRpAndPersistsTheCounterEncoding() throws Exception {
        byte[] data = SchoolKeyEncoding.authenticatorData("auth.wust.edu.cn", 5, 0x12345678);
        assertEquals(37, data.length);
        assertArrayEquals(MessageDigest.getInstance("SHA-256").digest("auth.wust.edu.cn".getBytes(StandardCharsets.UTF_8)), Arrays.copyOf(data, 32));
        assertArrayEquals(new byte[]{5,0x12,0x34,0x56,0x78}, Arrays.copyOfRange(data,32,37));
    }

    @Test public void cborKeepsNegativeCoseKeysAndByteStringLengths() throws Exception {
        LinkedHashMap<Object,Object> map = new LinkedHashMap<>();
        map.put(3, -7);
        map.put(-2, new byte[]{1,2});
        assertArrayEquals(new byte[]{(byte)0xa2,3,0x26,0x21,0x42,1,2},SchoolKeyEncoding.cbor(map));
    }

    @Test public void registrationUsesNoneAttestationWithTheGeneratedPublicKey() throws Exception {
        KeyPairGenerator generator=KeyPairGenerator.getInstance("EC");
        generator.initialize(new ECGenParameterSpec("secp256r1"));
        ECPublicKey key=(ECPublicKey)generator.generateKeyPair().getPublic();
        byte[] id=new byte[32];
        Arrays.fill(id,(byte)7);
        byte[] result=SchoolKeyEncoding.registration("auth.wust.edu.cn",id,key);
        assertEquals(0xa3,result[0]&255);
        String encoded=new String(result,StandardCharsets.ISO_8859_1);
        assertTrue(encoded.contains("none"));
        assertTrue(encoded.contains("authData"));
        assertTrue(encoded.contains(new String(id,StandardCharsets.ISO_8859_1)));
        assertFalse(encoded.contains("signature"));
    }
}
