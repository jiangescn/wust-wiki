package com.wustacm.wiki;

import android.content.*;
import android.net.Uri;
import android.os.*;
import android.view.View;
import android.webkit.*;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.*;
import io.flutter.plugin.platform.*;
import java.util.Map;
import org.json.*;

public final class MainActivity extends FlutterActivity {
    private final Handler handler = new Handler(Looper.getMainLooper());
    private SharedPreferences prefs;
    private SharedPreferences countdowns;
    private NativeCapabilities capabilities;
    private WikiUpdateInstaller updater;
    private BackgroundPhotos backgrounds;
    private HighRefreshRateController refreshRate;
    @Override protected void onCreate(Bundle savedInstanceState) {
        String theme = getSharedPreferences("native-wiki", MODE_PRIVATE)
                .getString("appearanceTheme", "dark");
        int night = getResources().getConfiguration().uiMode & android.content.res.Configuration.UI_MODE_NIGHT_MASK;
        boolean dark = "dark".equals(theme) || ("system".equals(theme)
                && night == android.content.res.Configuration.UI_MODE_NIGHT_YES);
        getWindow().setBackgroundDrawable(new android.graphics.drawable.ColorDrawable(
                dark ? 0xff1b1b1f : 0xfffafafa));
        super.onCreate(savedInstanceState);
        refreshRate = new HighRefreshRateController(this);
    }
    @Override protected void onResume() {
        super.onResume();
        if (refreshRate != null) refreshRate.start();
    }
    @Override protected void onPause() {
        if (refreshRate != null) refreshRate.stop();
        super.onPause();
    }
    @Override public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused && refreshRate != null) refreshRate.refresh();
    }
    @Override public void onConfigurationChanged(android.content.res.Configuration configuration) {
        super.onConfigurationChanged(configuration);
        if (refreshRate != null) refreshRate.refresh();
    }
    @Override public void dump(String prefix, java.io.FileDescriptor fd, java.io.PrintWriter writer, String[] args) {
        super.dump(prefix, fd, writer, args);
        writer.println(prefix + "WikiRefreshRate=" + (refreshRate == null ? "uninitialized" : refreshRate.status()));
    }
    @Override public String getInitialRoute() {
        if((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE)!=0 && getIntent().getBooleanExtra("foundationAuthProbe",false)) {
            String mode=getIntent().getStringExtra("probeMode");
            if(!java.util.Arrays.asList("restore","expire","warm","queries","additional","identity","campus","slider","slider-service","files","capabilities").contains(mode)) mode="restore";
            return "/foundation-auth-probe/"+mode;
        }
        return super.getInitialRoute();
    }
    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        prefs = getSharedPreferences("native-wiki", MODE_PRIVATE);
        countdowns = getSharedPreferences("wiki-countdowns", MODE_PRIVATE);
        updater = new WikiUpdateInstaller(this);
        backgrounds = new BackgroundPhotos(this);
        try { capabilities = new NativeCapabilities(this); }
        catch(Exception error) { throw new IllegalStateException("无法初始化安卓能力插件",error); }
        BinaryMessenger messenger = engine.getDartExecutor().getBinaryMessenger();
        new MethodChannel(messenger,"wiki/native").setMethodCallHandler((call,result)->{
            switch(call.method){
                case "foundationCapability": {
                    if (!(call.arguments instanceof Map<?,?>)) { result.error("invalid_arguments","平台参数无效。",null); break; }
                    JSONObject args=new JSONObject((Map<?,?>)call.arguments);
                    String operation=args.optString("operation"); args.remove("operation");
                    capabilities.request(operation,args,new NativeCapabilities.Callback() {
                        public void complete(JSONObject value) { handler.post(()->{try{result.success(jsonValue(value));}catch(JSONException error){result.error("invalid_response","平台响应无效。",null);}}); }
                        public void failed(String code) { handler.post(()->result.error(code,"安卓能力调用未完成。",null)); }
                    }); break;
                }
                case "restore": restore(result); break;
                case "pickBackground": backgrounds.pick(result); break;
                case "loadAppearance": {
                    Map<String,Object> appearance = new java.util.HashMap<>();
                    appearance.put("theme", prefs.getString("appearanceTheme", "dark"));
                    appearance.put("wikiDesign", prefs.getString("wikiDesign", null));
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        appearance.put("systemSeed", getColor(android.R.color.system_accent1_500));
                        appearance.put("systemColor", prefs.getBoolean("systemColor", false));
                    }
                    appearance.put("classicStyle", prefs.getBoolean("classicStyle", false));
                    appearance.put("liquidGlass", prefs.getBoolean("liquidGlass", true));
                    appearance.put("lowPerformance", prefs.getBoolean("lowPerformance", false));
                    appearance.put("openScheduleOnLaunch", prefs.getBoolean("openScheduleOnLaunch", false));
                    if (prefs.getBoolean("hasBackground", false) && !Boolean.TRUE.equals(call.argument("paletteOnly"))) {
                        backgrounds.load(appearance, result);
                    } else {
                        result.success(appearance);
                    }
                    break;
                }
                case "saveAppearance":
                    String theme = call.argument("theme");
                    if (!"light".equals(theme) && !"dark".equals(theme)) theme = "system";
                    SharedPreferences.Editor settings = prefs.edit()
                        .putString("appearanceTheme", theme)
                        .putString("wikiDesign", call.argument("wikiDesign"))
                        .putBoolean("systemColor", Boolean.TRUE.equals(call.argument("systemColor")))
                        .putBoolean("classicStyle", Boolean.TRUE.equals(call.argument("classicStyle")))
                        .putBoolean("liquidGlass", !Boolean.FALSE.equals(call.argument("liquidGlass")))
                        .putBoolean("lowPerformance", Boolean.TRUE.equals(call.argument("lowPerformance")))
                        .putBoolean("openScheduleOnLaunch", Boolean.TRUE.equals(call.argument("openScheduleOnLaunch")));
                    if (call.hasArgument("backgroundBytes")) {
                        backgrounds.save(call.argument("backgroundBytes"), settings, result);
                    } else {
                        settings.apply();
                        result.success(null);
                    }
                    break;
                case "wikiUpdateInfo": updater.info(result); break;
                case "recordWikiUpdateCheck": updater.recordCheck(); result.success(null); break;
                case "installWikiUpdate":
                    updater.install(call.argument("versionCode"), Boolean.TRUE.equals(call.argument("openSettings")), result);
                    break;
                case "loadCountdowns": result.success(countdowns.getString("items", "[]")); break;
                case "loadPersonalSchedule":
                    result.success(prefs.getString("personalSchedule", null));
                    break;
                case "savePersonalSchedule":
                    if (!(call.arguments instanceof String schedule)) {
                        result.error("invalid_arguments", "课程数据无效。", null);
                        break;
                    }
                    new Thread(() -> {
                        boolean saved = prefs.edit().putString("personalSchedule", schedule).commit();
                        handler.post(() -> {
                            if (saved) result.success(null);
                            else result.error("save_failed", "课程保存失败。", null);
                        });
                    }, "save-personal-schedule").start();
                    break;
                case "saveCountdowns":
                    if (call.arguments instanceof String items) {
                        countdowns.edit().putString("items", items).apply();
                        result.success(null);
                    } else {
                        result.error("invalid_arguments", "倒计时数据无效。", null);
                    }
                    break;
                case "save":
                    SharedPreferences.Editor edit=prefs.edit();
                    for(String key:new String[]{
                        "token","snapshot","campus","pinnedHomeTools","homeLayout","wikiDesign",
                        "laundryShopId","laundryShopName","laundryShopFilter","laundryFollows","laundryInventory"
                    }){
                        String value=call.argument(key);
                        if(value!=null)edit.putString(key,value);
                    }
                    for(String key:new String[]{"pauseSchoolLogin","scheduleCleared"}){
                        Boolean value=call.argument(key);
                        if(value!=null)edit.putBoolean(key,value);
                    }
                    Number expiry=call.argument("expires");if(expiry!=null)edit.putLong("expires",expiry.longValue());
                    edit.apply();result.success(null);break;
                case "wechat":
                    AcademicWechat.open(this,call.argument("qr"),call.argument("mode"));result.success(null);break;
                case "external":
                    Uri uri=Uri.parse((String)call.arguments);
                    if(!"https".equals(uri.getScheme())&&!"http".equals(uri.getScheme())){result.success(false);break;}
                    try{startActivity(new Intent(Intent.ACTION_VIEW,uri));result.success(true);}
                    catch(ActivityNotFoundException e){result.success(false);}break;
                default:result.notImplemented();
            }
        });
        if (!prefs.getBoolean("retiredReaderCopies", false)) {
            Context app = getApplicationContext();
            SharedPreferences settings = prefs;
            new Thread(() -> {
                if (ArticleAssets.retireLegacyCopies(app.getCacheDir())) {
                    settings.edit().putBoolean("retiredReaderCopies", true).apply();
                }
            }, "wiki-reader-cleanup").start();
        }
        engine.getPlatformViewsController().getRegistry().registerViewFactory("wiki/article",new PlatformViewFactory(StandardMessageCodec.INSTANCE){
            @Override public PlatformView create(Context context,int id,Object args){
                Map<?,?> values=(Map<?,?>)args;
                return new ArticleReader(context,new MethodChannel(messenger,"wiki/article/"+id),(String)values.get("path"),Boolean.TRUE.equals(values.get("dark")));
            }
        });
        engine.getPlatformViewsController().getRegistry().registerViewFactory("wiki/human-verification",new PlatformViewFactory(StandardMessageCodec.INSTANCE){
            @Override public PlatformView create(Context context,int id,Object args){
                return new GeeTestVerificationView(context,new MethodChannel(messenger,"wiki/human-verification/"+id),args instanceof Map?(Map<?,?>)args:java.util.Collections.emptyMap());
            }
        });
        engine.getPlatformViewsController().getRegistry().registerViewFactory("wiki/school-portal",new PlatformViewFactory(StandardMessageCodec.INSTANCE){
            @Override public PlatformView create(Context context,int id,Object args){
                return new SchoolPortal(context,args instanceof String?(String)args:null);
            }
        });
        engine.getPlatformViewsController().getRegistry().registerViewFactory("wiki/school-service",new PlatformViewFactory(StandardMessageCodec.INSTANCE){
            @Override public PlatformView create(Context context,int id,Object args){
                return SchoolPortal.campusService(context,args);
            }
        });
    }
    private static void configure(WebView w){
        w.getSettings().setJavaScriptEnabled(true);
        w.getSettings().setAllowFileAccess(false);
        w.getSettings().setAllowContentAccess(false);
        w.getSettings().setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
    }
    private void restore(MethodChannel.Result result){
        if(prefs.getBoolean("migrated",false)){restoreResult(result);return;}
        WebView w=new WebView(this);configure(w);w.getSettings().setDomStorageEnabled(true);
        boolean[] finished={false};
        Runnable finish=()->{if(finished[0])return;finished[0]=true;w.destroy();restoreResult(result);};
        handler.postDelayed(finish,4500);
        w.setWebViewClient(new WebViewClient(){
            @Override public void onPageFinished(WebView view,String url){
                if(finished[0])return;
                view.evaluateJavascript("(()=>[localStorage.getItem('wust-wiki:schedule:v1'),localStorage.getItem('wust-wiki:academic-session:v1:https://schedule.wiki.jianges.com')])()",raw->{
                    if(finished[0])return;
                    try{
                        JSONArray data=new JSONArray(raw);SharedPreferences.Editor edit=prefs.edit();
                        if(!prefs.contains("snapshot")&&!data.isNull(0))edit.putString("snapshot",data.getString(0));
                        if(!prefs.contains("token")&&!data.isNull(1)){
                            JSONObject session=new JSONObject(data.getString(1));long end=session.optLong("expiresAt"),now=System.currentTimeMillis();
                            if(session.optString("token").matches("[a-f0-9]{64}")&&end>now&&end<=now+86400000L)edit.putString("token",session.getString("token")).putLong("expires",end);
                        }
                        edit.putBoolean("migrated",true).apply();
                    }catch(JSONException ignored){}
                    handler.removeCallbacks(finish);finish.run();
                });
            }
        });
        w.loadDataWithBaseURL("https://wiki.wustacm.com/","<meta charset=utf-8>","text/html","utf-8",null);
    }
    private void restoreResult(MethodChannel.Result result) {
        Map<String,Object> values = new java.util.HashMap<>(prefs.getAll());
        values.put("localAvailable", true);
        try { values.put("localSaved", capabilities != null && capabilities.hasSavedAccount()); }
        catch (Exception error) {
            // A temporarily unavailable keystore is distinct from no account.
            values.put("localSaved", false);
            values.put("localReadFailed", true);
        }
        result.success(values);
    }
    private static Object jsonValue(Object value) throws JSONException {
        if (value == JSONObject.NULL) return null;
        if (value instanceof JSONObject object) {
            Map<String,Object> map = new java.util.HashMap<>();
            java.util.Iterator<String> keys = object.keys();
            while (keys.hasNext()) { String key = keys.next(); map.put(key, jsonValue(object.get(key))); }
            return map;
        }
        if (value instanceof JSONArray array) {
            java.util.List<Object> list = new java.util.ArrayList<>();
            for (int i=0;i<array.length();i++) list.add(jsonValue(array.get(i)));
            return list;
        }
        return value;
    }
    @Override protected void onActivityResult(int requestCode,int resultCode,Intent data) {
        if(backgrounds!=null && backgrounds.onActivityResult(requestCode,resultCode,data)) return;
        if(updater!=null && updater.onActivityResult(requestCode)) return;
        if(capabilities!=null && capabilities.onActivityResult(requestCode,resultCode,data)) return;
        super.onActivityResult(requestCode,resultCode,data);
    }
    @Override protected void onDestroy() {
        if(backgrounds!=null)backgrounds.close();
        if (refreshRate != null) { refreshRate.stop(); refreshRate = null; }
        if(capabilities!=null)capabilities.close();
        super.onDestroy();
    }
}
