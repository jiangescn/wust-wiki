package com.wustacm.wiki;

import org.junit.Test;
import static org.junit.Assert.*;
import java.nio.charset.StandardCharsets;
import java.math.BigInteger;
import org.bouncycastle.asn1.gm.GMNamedCurves;
import org.bouncycastle.crypto.engines.SM2Engine;
import org.bouncycastle.crypto.engines.SM4Engine;
import org.bouncycastle.crypto.paddings.PaddedBufferedBlockCipher;
import org.bouncycastle.crypto.params.*;
import org.bouncycastle.util.encoders.Hex;
import org.bouncycastle.util.encoders.Base64;

public class CampusCardCipherTest {
    private String wrap(byte[] value) throws Exception {
        PaddedBufferedBlockCipher cipher=new PaddedBufferedBlockCipher(new SM4Engine());
        cipher.init(true,new KeyParameter("w687-9+3C_H&je_5".getBytes(StandardCharsets.US_ASCII)));
        byte[] result=new byte[cipher.getOutputSize(value.length)];
        int n=cipher.processBytes(value,0,value.length,result,0); n+=cipher.doFinal(result,n);
        return Base64.toBase64String(java.util.Arrays.copyOf(result,n));
    }
    @Test public void wrapperPreservesUtf8AndRejectsInvalidPadding() throws Exception {
        byte[] text="协议一致性测试".getBytes(StandardCharsets.UTF_8);
        assertArrayEquals(text,CampusCardCapabilities.unwrap(wrap(text)));
        assertThrows(Exception.class,()->CampusCardCapabilities.unwrap("AA=="));
    }
    @Test public void sealsInteroperableC1C3C2WithoutPointPrefix() throws Exception {
        var curve=GMNamedCurves.getByName("sm2p256v1");
        var domain=new ECDomainParameters(curve.getCurve(),curve.getG(),curve.getN(),curve.getH());
        // Fixed non-production fixture for functional wire-format verification.
        var privateKey=new ECPrivateKeyParameters(BigInteger.ONE,domain);
        String publicKey=Hex.toHexString(curve.getG().getEncoded(false));
        String payload="{\"userCode\":\"synthetic\",\"code\":\"ab23\"}";
        String sealed=CampusCardCapabilities.seal(payload,wrap(publicKey.getBytes(StandardCharsets.US_ASCII)));
        byte[] prefixed=Hex.decode("04"+sealed);
        var decryptor=new SM2Engine(SM2Engine.Mode.C1C3C2); decryptor.init(false,privateKey);
        assertEquals(payload,new String(decryptor.processBlock(prefixed,0,prefixed.length),StandardCharsets.UTF_8));
        assertNotEquals(sealed,CampusCardCapabilities.seal(payload,wrap(publicKey.getBytes(StandardCharsets.US_ASCII))));
    }
}
