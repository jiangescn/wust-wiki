package com.wustacm.wiki;

import android.app.Activity;
import android.content.SharedPreferences;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import android.os.*;
import android.graphics.*;
import android.graphics.pdf.PdfRenderer;
import android.widget.*;
import java.io.File;

public class PdfActivity extends Activity {
    private PdfRenderer renderer;
    private int index;
    private ImageView image;
    private TextView page;
    private Bitmap bitmap;
    private Button previous, next;
    private ScrollView scroll;
    private boolean classicStyle;

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private RippleDrawable actionBackground(int fill, int ink) {
        GradientDrawable pill = new GradientDrawable();
        pill.setColor(fill);
        pill.setCornerRadius(dp(classicStyle ? 12 : 36));
        return new RippleDrawable(ColorStateList.valueOf((ink & 0x00ffffff) | 0x26000000), pill, null);
    }

    private Button action(String label, int fill, int ink, View.OnClickListener click) {
        Button button = new Button(this);
        button.setText(label);
        button.setMinWidth(0);
        button.setMinHeight(dp(48));
        button.setTextSize(14);
        button.setPadding(dp(8), dp(8), dp(8), dp(8));
        button.setBackground(actionBackground(fill, ink));
        button.setStateListAnimator(null);
        button.setTextColor(new ColorStateList(
            new int[][] { {-android.R.attr.state_enabled}, {} },
            new int[] { (ink & 0x00ffffff) | 0x68000000, ink }));
        button.setOnClickListener(click);
        return button;
    }

    private void buildReader(String name) {
        SharedPreferences prefs = getSharedPreferences("native-wiki", MODE_PRIVATE);
        String theme = prefs.getString("appearanceTheme", "dark");
        boolean dark = "system".equals(theme)
            ? (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            : "dark".equals(theme);
        int background = dark ? 0xff10131c : 0xfff3f5fc;
        int text = dark ? 0xffeff1fa : 0xff181d2c;
        int fill = dark ? 0xff233f79 : 0xffdbe6ff;
        int ink = dark ? 0xffe1eaff : 0xff0c317f;
        classicStyle = prefs.getBoolean("classicStyle", false);
        if (classicStyle) {
            background = dark ? 0xff1b1b1f : 0xfffafafa;
            text = dark ? 0xffe4e4e7 : 0xff27272a;
            fill = dark ? 0xff232329 : 0xffffffff;
            ink = dark ? 0xff51a2ff : 0xff245ac0;
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && prefs.getBoolean("systemColor", false)) {
            fill = getColor(dark ? android.R.color.system_accent1_700 : android.R.color.system_accent1_100);
            ink = getColor(dark ? android.R.color.system_accent1_100 : android.R.color.system_accent1_900);
        }
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setBackgroundColor(background);
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        WindowInsetsControllerCompat bars = WindowCompat.getInsetsController(getWindow(), layout);
        bars.setAppearanceLightStatusBars(!dark);
        bars.setAppearanceLightNavigationBars(!dark);
        getWindow().setStatusBarColor(Color.TRANSPARENT);
        if (Build.VERSION.SDK_INT >= 26) getWindow().setNavigationBarColor(Color.TRANSPARENT);
        ViewCompat.setOnApplyWindowInsetsListener(layout, (view, insets) -> {
            Insets safe = insets.getInsets(WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout());
            view.setPadding(safe.left + dp(12), safe.top, safe.right + dp(12), safe.bottom + dp(8));
            return insets;
        });

        LinearLayout header = new LinearLayout(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(0, dp(6), 0, dp(6));
        ImageButton close = new ImageButton(this);
        close.setContentDescription("关闭 PDF 预览");
        close.setImageResource(android.R.drawable.ic_menu_close_clear_cancel);
        close.setColorFilter(ink);
        close.setBackground(actionBackground(fill, ink));
        close.setOnClickListener(view -> finish());
        header.addView(close, new LinearLayout.LayoutParams(dp(48), dp(48)));
        TextView title = new TextView(this);
        title.setText(name);
        title.setTextColor(text);
        title.setTextSize(20);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setSingleLine();
        title.setEllipsize(TextUtils.TruncateAt.MIDDLE);
        title.setPadding(dp(12), 0, 0, 0);
        header.addView(title, new LinearLayout.LayoutParams(0, -2, 1));
        layout.addView(header);

        scroll = new ScrollView(this);
        image = new ImageView(this);
        image.setAdjustViewBounds(true);
        scroll.addView(image, new ScrollView.LayoutParams(-1, -2));
        layout.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));
        LinearLayout controls = new LinearLayout(this);
        controls.setGravity(Gravity.CENTER_VERTICAL);
        controls.setPadding(0, dp(10), 0, 0);
        previous = action("上一页", fill, ink, view -> show(index - 1));
        next = action("下一页", fill, ink, view -> show(index + 1));
        page = new TextView(this);
        page.setTextColor(text);
        page.setTextSize(15);
        page.setGravity(Gravity.CENTER);
        page.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        controls.addView(previous, new LinearLayout.LayoutParams(0, -2, 1));
        controls.addView(page, new LinearLayout.LayoutParams(0, -2, 1.2f));
        controls.addView(next, new LinearLayout.LayoutParams(0, -2, 1));
        layout.addView(controls);
        setContentView(layout);
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String name=getIntent().getStringExtra("name");
        setTitle(name == null ? "PDF 预览" : name);
        buildReader(getTitle().toString());
        ParcelFileDescriptor descriptor=null;
        try {
            descriptor=ParcelFileDescriptor.open(new File(getCacheDir(), "notice.pdf"), ParcelFileDescriptor.MODE_READ_ONLY);
            renderer = new PdfRenderer(descriptor); descriptor=null;
            if(renderer.getPageCount()<1) throw new IllegalStateException();
            show(state == null ? 0 : Math.min(state.getInt("page"),renderer.getPageCount()-1));
        } catch (Exception error) { page.setText("PDF 预览失败"); previous.setEnabled(false); next.setEnabled(false); }
        finally { if(descriptor!=null) try { descriptor.close(); } catch(Exception ignored) {} }
    }
    private void show(int selected) {
        if (renderer == null || selected < 0 || selected >= renderer.getPageCount()) return;
        Bitmap rendered=null;
        try (PdfRenderer.Page current = renderer.openPage(selected)) {
            int sourceWidth=current.getWidth(),sourceHeight=current.getHeight();
            if(sourceWidth<1 || sourceHeight<1) throw new IllegalArgumentException();
            double scale=Math.min((double)Math.max(1,Math.min(1600,getResources().getDisplayMetrics().widthPixels))/sourceWidth,
                Math.min(8192.0/sourceHeight,Math.sqrt(8000000.0/sourceWidth/sourceHeight)));
            int width=Math.max(1,(int)(sourceWidth*scale)),height=Math.max(1,(int)(sourceHeight*scale));
            rendered = Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);
            rendered.eraseColor(Color.WHITE); current.render(rendered, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
            image.setImageBitmap(rendered); if (bitmap != null) bitmap.recycle(); bitmap = rendered; rendered=null;
            index=selected;
            scroll.scrollTo(0, 0);
            image.setContentDescription("PDF 第 " + (index + 1) + " 页");
            page.setText((index + 1) + " / " + renderer.getPageCount());
            previous.setEnabled(index>0); next.setEnabled(index+1<renderer.getPageCount());
        } catch(Exception | OutOfMemoryError error) { page.setText("此页无法预览"); }
        finally { if(rendered!=null) rendered.recycle(); }
    }
    @Override public void onSaveInstanceState(Bundle state) { state.putInt("page", index); super.onSaveInstanceState(state); }
    @Override protected void onDestroy() { if (renderer != null) renderer.close(); if (bitmap != null) bitmap.recycle(); super.onDestroy(); }
}
