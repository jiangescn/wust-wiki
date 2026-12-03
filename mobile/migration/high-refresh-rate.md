# 安卓高刷新率接入

2026-12-03，0.6.18。

直接复用 Wenku8 Flutter 提交 `ebcd7f1891b54a92fc045c372974d70ec829f10a` 的 `HighRefreshRateController.kt`、`RefreshRatePolicy.kt`。原样快照、哈希及许可入口见 `vendor/wenku8-high-refresh/README.md`。

运行副本仅适配包名及 Java 构造重载。现有 `MainActivity.java` 新增 `onCreate/onResume/onPause/onDestroy` 装配，并在获得焦点和配置变化时刷新请求。新增 Kotlin Android 插件 2.0.21，JVM 目标与 Java 一致使用 17；Gradle、AGP、Flutter 版本保持现状。

自动模式选择当前分辨率可用的最高刷新率；API 34 起优先只请求刷新率，旧版使用同分辨率模式 ID。API 30 起向真实 Flutter Surface 提交请求，API 36 同时设置 Flutter View 刷新率。Surface 重建后重新提交；相同 Surface 和速率只提交一次，不通过逐帧调用或定时轮询申请。暂停时移除监听并清除 Surface 请求，恢复时重新绑定。现有低性能模式继续控制动效，未新增帧率设置页面。

`adb shell dumpsys activity com.wustacm.wiki/.MainActivity` 的 `WikiRefreshRate=` 行显示控制器活动状态、窗口请求及有效 Surface 提交状态；其中 `surfaceRate` 是申请值，不是测得的 Flutter FPS。

原生回归：`cd mobile/android` 后运行 `gradlew.bat :app:testDebugUnitTest :app:assembleDebug -Ptarget-platform=android-x64 -Ptarget=lib/main.dart`。测试覆盖同分辨率最高速率、60Hz 屏、无效模式、Surface 申请去重、销毁恢复和提交失败后的重试。

实体高刷手机的实际显示刷新率及 Flutter 帧耗时仍需设备验收。现有模拟器仅支持 60Hz，不能作为 90/120Hz 实机验证。

## 本次验证

- `:app:testDebugUnitTest :app:assembleDebug` 成功；原生测试 4 项，失败和错误均为 0。两个运行副本与上游快照的比较通过，差异仅为上述包名及构造重载。
- API 37 模拟器使用独立临时包名 `com.wustacm.wiki.refreshsmoke`，正常启动后实际状态为 `active=true,surfaceCount=1,submittedSurfaceCount=1,surfaceState=submitted,surfaceError=null`。View、窗口和 Surface 请求均为设备实际支持的 `60.000004` Hz。
- 回桌面后为 `active=false,surfaceCount=0,surfaceState=inactive`；重新进入后恢复为一个有效 Surface、一个已提交请求且无错误。验证完毕移除临时包，原模拟器应用和账号数据保留。日志位于忽略目录 `.cache/high-refresh-lifecycle.txt`。
- 本次没有进行学校登录或短信请求，也没有推送 GitHub 或更新 R2 正式包。

用户在 v2454a-1 手机安装正式签名的 0.6.18 测试包后，最初系统刷新率叠层仍显示 60Hz。开启 vivo「使用高刷新率的应用」中的「武科大 Wiki」后，用户确认显示 120Hz 并表示可以发布。此结果是用户报告的系统显示刷新率，不是 Flutter 渲染 FPS 测量。

正式发布沿用 `0.6.18` 版本名，基础版本码增加至 `46`，ARM64 为 `2046`，x86_64 为 `4046`，使之前版本码 `2045` 的个人测试包也能收到正式更新。通过标签 `android-v0.6.18` 触发现有签名构建和 R2 发布流程。
