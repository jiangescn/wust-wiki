# 安卓预览 2070 · 转场与校园卡片

2026-12-26 本地预览，应用 ID `com.wustacm.wiki.preview`，版本 `0.6.33-m3e-dock.6`。ARM64 版本码 2070，x86_64 版本码 4070，通用包版本码 70。三个安装包与 2069 ARM64 预览包的签名证书相同。已装 2069 的手机请用 ARM64 包，通用包的版本码较低。

## 使用

- 在「个人 → 设置 → 配色与样式 → 动效」选择全局效果，点选即演示一次。点预览里的底栏、左右拖动或点重播可重复试用。可选经典翻页、弹性浮入、横向滑动、层叠卡片、柔和渐变和无动画。柔和渐变只改变透明度。跟随界面时保留新旧版各自的默认切换方式。
- 在「分场景设置」分别选择底栏、子页和卡片的转场，也可设回跟随全局。弹出菜单支持跟随全局、融合展开、简洁弹出或无动画。融合展开在启用液态玻璃的课表菜单上使用原 Prism 组件。普通菜单、底部面板和对话框使用对应时长。
- 切换速度为 0.5 至 2 倍，弹性强度为 0 至 100%。可关闭底栏页面跟手，保留拖动选页。底栏、筛选栏、开关和按压回弹可分别控制。低性能模式、系统减少动画和关闭动画优先。高对比度时停用玻璃。恢复经典动效只重置转场、时序、强度和跟手选择，保留配色、布局和玻璃分项。
- 在「布局 → 校园卡片」切换左侧图标和右下角淡色图案。两者独立，未指定的项跟随界面。右下角直接使用校园目录的原始图案，缺少图案的文章使用自己的图标。两个图标同时显示时，只有左侧图标参与进入文章的飞行动画。旧版开启左侧图标后会在窄屏改为单列。
- 点「完成」保存。直接返回会丢弃本次草稿。

## 实现与来源

**直接复用** 原版 `ArchivePlaneTransition` 斜边揭页、Motor 的单值控制器、`liquid_glass_widgets` 的底栏及弹簧组件、现有 Prism 弹出菜单和项目里的两层卡片高度插值。依赖版本和许可不变。

**必要适配** `lib/archive_motion.dart` 接受已由手势或物理控制器计算的进度。`lib/wiki_dock.dart` 延后提交选择，处理玻璃控件的内部边距、系统取消和自定义快捷项。`lib/third_party/prism_popup.dart` 只给原路由时钟增加速度参数。`lib/wiki_page.dart` 沿用默认玻璃路由、Android 返回手势和原有贴纸时长，按偏好接入子页效果。

**自行实现** `lib/motion_preferences.dart` 在原有样式 JSON 内增量存储偏好。`lib/page_effect.dart` 和 `lib/tab_deck.dart` 统一转场、拖动进度和图层顺序。已访问页保留原滚动状态，在切换完成前后按已选栏目分配焦点、无障碍语义及图标所有权。`lib/motion_editor.dart`、`lib/motion_preview.dart` 提供设置和交互示例。`lib/campus_directory.dart` 里的实际文章卡片也供布局和分区预览使用。

## 验证

- Flutter 3.50.4 全量 463 项通过。新增的 `test/page_effect_test.dart` 与 `test/transition_settings_test.dart` 共 17 项，覆盖六种转场、拖动与取消、中途反向、连切、菜单和卡片的独立选择、快捷入口、保存与重开、丢弃草稿及校园图标四种组合。
- Android SDK 36，Release JVM 20 项通过。Dart 静态分析覆盖应用、测试与本次渲染入口，零错误、零警告，94 条 SDK 弃用提示。
- 三种界面分别实绘浅色、深色，共 42 张界面图。画册和演示使用本地示例数据，动画按每秒 30 帧推进测试时钟，共 343 帧，其中课表菜单 69 帧另做半速演示。这些图和视频不打入 APK。
- 三个 APK 均已核对包名、版本、架构、签名和 16 KiB 对齐。863 个离线资源与随源码提供的构建输入逐文件一致，保留 0.6.33 的两张大图按需下载机制。ARM64 为 18,867,638 字节，SHA-256 为 `e1812f7baa7df4c71752183fac053ce9ab0232b9a5aa47d16a5fcce4c19c9f8f`。
- 只读 Android 15 模拟器缺少硬件加速，软件模拟未进入可操作状态。随后经用户授权在 V2454A 上将预览版 2069 覆盖更新为 2070，回读版本和整包 SHA-256 相符。未测真机帧率、GPU 折射或登录后的真实业务。正式发布另见 [0.6.34](../releases/release-0.6.34.md)。

## 本地复现

在 `mobile/` 下使用项目指定的 Flutter 和 JDK。提前配置 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS` 和 `WIKI_PREVIEW_EMOJI`，分别指向本地中文字体、Flutter Material Icons 和表情字体。画册生成使用支持 libx264 的 FFmpeg。预览源码包内保留实际构建用的 `android/app/src/main/assets/wiki-reader.zip`。正式站点和正式安装包保持原样。

```powershell
flutter pub get
flutter test --no-pub
dart analyze lib test tests/transition_preview.dart
$env:WIKI_CAPTURE_MOTION = 'true'
flutter test --no-pub tests/transition_preview.dart
python scripts/build-expressive-preview.py --transitions
$env:WIKI_ANDROID_PREVIEW = 'true'
flutter build apk --release --no-pub --target-platform android-arm64,android-x64 --split-per-abi
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/verify-apk.py build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
python scripts/package-android.py --preview
```
