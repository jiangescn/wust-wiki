package com.wustacm.wiki;

/** ddddocr common_old: RGB resize with Lanczos3, grayscale, [-1, 1].
 * Rounds each resize pass to 8-bit. Cross-runtime fidelity must be measured
 * against the Python reference; Android Bitmap bilinear is not substituted. */
final class CardOcrPreprocessing {
    private static double lanczos(double x) {
        x = Math.abs(x);
        if (x == 0) return 1;
        if (x >= 3) return 0;
        return Math.sin(Math.PI*x) * Math.sin(Math.PI*x/3) / (Math.PI*Math.PI*x*x/3);
    }
    private static int channel(int value, int c) { return value >> (16-8*c) & 255; }
    private static int sample(int[] data, int width, int height, int position, int fixed, int output, boolean horizontal) {
        int source = horizontal ? width : height;
        double scale = (double) source/output, filterScale = Math.max(1, scale), center = (position+0.5)*scale;
        int first = Math.max(0, (int)Math.floor(center-3*filterScale+0.5));
        int last = Math.min(source, (int)Math.floor(center+3*filterScale+0.5));
        double sum=0;
        double[] weights = new double[last-first];
        for (int i=first;i<last;i++) {
            weights[i-first]=lanczos((i-center+0.5)/filterScale); sum += weights[i-first];
        }
        long[] color = new long[3];
        for (int i=first;i<last;i++) {
            double w = weights[i-first];
            int weight = (int)(w/sum*4194304+(w<0?-0.5:0.5));
            int pixel = horizontal ? data[fixed*width+i] : data[i*width+fixed];
            for (int c=0;c<3;c++) color[c] += channel(pixel,c)*weight;
        }
        int rgb=0xff000000;
        for (int c=0;c<3;c++) rgb |= Math.max(0, Math.min(255,(int)Math.floor((color[c]+2097152d)/4194304))) << (16-8*c);
        return rgb;
    }
    static float[] pixels(int[] source, int width, int height, int targetWidth) {
        int[] horizontal = new int[targetWidth*height];
        for (int y=0;y<height;y++) for(int x=0;x<targetWidth;x++) horizontal[y*targetWidth+x] = sample(source,width,height,x,y,targetWidth,true);
        float[] result = new float[targetWidth*64];
        for(int y=0;y<64;y++) for(int x=0;x<targetWidth;x++) {
            int rgb=sample(horizontal,targetWidth,height,y,x,64,false);
            int gray=(channel(rgb,0)*19595+channel(rgb,1)*38470+channel(rgb,2)*7471+32768)>>16;
            result[y*targetWidth+x]=(float)((gray/255d-0.5d)/0.5d);
        }
        return result;
    }
}
