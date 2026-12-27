package com.wustacm.wiki;

import org.junit.Test;
import static org.junit.Assert.*;
import java.util.Arrays;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.security.MessageDigest;

public class CardOcrPreprocessingTest {
    @Test public void preservesBlackWhiteAndExpectedShape() {
        int[] image=new int[120*40]; Arrays.fill(image,0xffffffff);
        float[] white=CardOcrPreprocessing.pixels(image,120,40,192);
        assertEquals(64*192,white.length);
        for(float value:white) assertEquals(1f,value,0f);
        Arrays.fill(image,0xff000000);
        for(float value:CardOcrPreprocessing.pixels(image,120,40,192)) assertEquals(-1f,value,0f);
    }
    @Test public void matchesByteGrayscaleForRed() {
        int[] image=new int[120*40]; Arrays.fill(image,0xffff0000);
        for(float value:CardOcrPreprocessing.pixels(image,120,40,192)) assertEquals((float)((76d/255-0.5)/0.5),value,0f);
    }
    @Test public void matchesNodeGoldenTensorExactly() throws Exception {
        int[] image=new int[120*40];
        for(int i=0;i<image.length;i++) image[i]=0xff000000|((i*13)%256)<<16|((i*29+11)%256)<<8|(i*7+83)%256;
        float[] values=CardOcrPreprocessing.pixels(image,120,40,192);
        ByteBuffer bytes=ByteBuffer.allocate(values.length*4).order(ByteOrder.LITTLE_ENDIAN);
        for(float value:values) bytes.putFloat(value);
        StringBuilder hash=new StringBuilder();
        for(byte b:MessageDigest.getInstance("SHA-256").digest(bytes.array())) hash.append(String.format("%02x",b&255));
        assertEquals("0ec6bd8a9562b9a4939d75a6d603188407c977b6eecd76d5bfa2cc156b7fdb26",hash.toString());
    }
}
