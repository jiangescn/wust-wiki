# 武科大 Wiki Android · 液态玻璃与经典界面

2026-12-24 · 0.6.23-m3e-glass · 本地预览

## 安装与切换

手机通常选 `WUST-Wiki-0.6.23-m3e-glass-arm64-v8a.apk`。已有上一版预览时，优先使用与上次同一架构的 APK。通用包支持 ARM64、x86_64。分架构包使用较高版本码，已装分架构包的设备直接换通用包可能提示降级。预览应用「武科大 Wiki 预览」包名为 `com.wustacm.wiki.preview`，沿用上个预览版的本机调试签名，按 release 模式构建。与正式版并存，各自保存账号和缓存。预览包关闭正式版更新检查。

在 **个人 → 设置** 中操作，切换后即时生效。

| 想使用的外观 | 使用旧版界面 | 液态玻璃 |
| --- | --- | --- |
| Material 3 Expressive + 液态玻璃 | 关 | 开，安卓预览默认 |
| 纯 Material 3 Expressive | 关 | 关 |
| 经典布局和蓝灰配色 | 开 | 隐藏，保留上次选择 |

沿用既有深浅色偏好，初次使用默认深色。经典界面保留主题下拉框、蓝灰卡片、课程色表、校园图文卡片和固定底栏。现代界面可在 Android 12 及以上使用系统配色。低性能模式、系统减少动态效果或高对比度会暂停玻璃组件和弹性反馈。低性能模式与系统减少动态效果还会简化其他动效。关闭这些限制后恢复用户选择。设置项仅写入外观偏好，切换时共享当前页面、教务会话、课表和本机课程。

同目录下的 `-preview.html` 可以离线查看 18 个页面或状态。左侧为玻璃界面，右侧可选旧版或纯 Material，也能比较玻璃界面的两种亮度。系统配色仅有现代界面。点击截图可放大，左右方向键切页。「播放动效」和独立的 `-motion.mp4` 展示底栏拖动、课程弹层、分类滑动、快速改选、明暗主题与旧版切换。课表、教室、考试、成绩及系统色为测试数据。时钟和上课提示会随录制时间改变。

## 实际复用与适配

先阅读了下列上游源码，再在现有 Flutter 工程中接入。具体依赖及校验摘要见 `mobile/pubspec.lock`。

| 来源 | 对应代码与取舍 |
| --- | --- |
| [FlClash 3bd22c4](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/pages/home.dart) | 参考首页 Stack、BottomInsetScope 和[外观设置](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/application.dart)。用已有四栏和滚动控制器承载悬浮导航。列表末端预留底栏与系统手势区域。上游应用要求 Flutter 3.50 及以上，仅参考其交互与布局。 |
| [prism_ui 9e72834](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/navigation_dock.dart) | 核对导航、[玻璃组件](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/liquid_glass.dart)、[着色器](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/shaders/liquid_glass.frag)和动效。0.2.0 要求 Flutter 3.47 及以上。直接提取 ElasticPress、ElasticHover、阻尼拉伸、绘制变换和弹簧参数，适配当前 SDK 的 Offset 写法、Motor 控制器及整块按钮的命中检测。运行副本在 `lib/third_party/prism_elastic_press.dart`，许可见 `licenses/prism_ui-NOTICE` 和 `GPL-3.0.txt`。 |
| [liquid_glass_widgets 1.33.0](https://pub.dev/packages/liquid_glass_widgets/versions/1.33.0) · [源码](https://github.com/sdegenaar/liquid_glass_widgets) | 直接使用 GlassTabBar.bottom、GlassSegmentedControl、GlassContainer 和 GlassModalSheet.show。复用库的镜片、交互高光、拖动、形变和按内容高度适配的弹层。底栏与弹层根据 ImageFilter.isShaderFilterSupported 选择 premium 或 standard，滚动卡片使用 standard。库内置渲染器及着色器的署名和许可保留在 `licenses/`。 |
| [Motor 2.0.0](https://pub.dev/packages/motor/versions/2.0.0) · [源码](https://github.com/whynotmake-it/rivership/tree/main/packages/motor) | 每个栏目保留一个 SingleMotionController，切换目标时调用已有控制器的 animateTo。按压拉伸用 Motion.customSpring 保留 prism_ui 参数，栏目入场用 Motion.cupertino。回归测试在运动中重定向，检查同一时刻的位置和速度。 |

- **直接复用** 上表三个组件或库的实际实现，现有 Flutter Material 控件、教务和校园业务、Wenku8 动效和原有经典布局。Apple Liquid Glass 和 OriginOS 作为视觉与触控参考。
- **必要适配** 对着色能力、字号、系统底部安全区和窄屏分别处理。首页、个人、设置、登录、绩点等重点区域应用玻璃，正文和密集列表使用清晰的实色内容层。课程详情传入课程卡片位置，支持时由库执行形变。验证码和安装更新沿用原弹层。Android 本地文章背景、工具按钮和 PDF 阅读器读取经典偏好。校方网页、第三方验证界面和系统启动画面保留各自外观。
- **自行实现** `lib/wiki_style.dart` 的风格选择、`lib/wiki_settings.dart` 的设置和持久化、`lib/wiki_glass.dart` 的组件装配与色彩参数、`lib/main.dart` 的栏目状态和转场、Android 偏好桥接、自动化检查以及离线对照画册。业务和认证数据继续由原模块管理。

## 本地验证与边界

- Windows、Flutter 3.41.5、Dart 3.11.3、Android SDK 36。离线锁文件校验与静态分析通过。Flutter 测试 212 项通过，其中玻璃专项 13 项。Android release 单元测试 7 项通过，验证页宿主脚本 3 项通过。
- 专项测试覆盖恢复偏好、低性能和系统辅助功能、设置时保留会话与当前栏目、拖动与取消、弹层返回值、切换过程中改变主题、手指快速改选、底部内容可达与滚动位置保留。包括 320×640（160%）、360×780（200%）、390×844、740×350 横屏和 1024×760（120%），底部安全区覆盖 0 至 36 逻辑像素。
- 3 种外观各跑了深浅色两项截图测试。使用 Flutter 测试渲染器和本地中文字体，412×892 逻辑像素，输出 1× 与 2×。画册嵌入 106 张 2× PNG，示例账号数据、演示帧和本机字体均不进入 APK。动效按测试时钟逐帧渲染，377 帧，618×1338，30 fps，约 12.57 秒，H.264 无声。视频按固定帧率导出，设备实测帧率待验证。
- 24 条离线文章路线已重新生成。全部 APK 均通过包名、版本、架构、签名、16 KB 对齐与 verify-apk.py 检查，均含 6 个玻璃着色器、Material 与 Cupertino 图标字体，未携带旧 Swift 运行库。最低 API 24，目标 API 36。逐包核对了上一版预览的包名与签名，通用版本码 51 → 52，ARM64 为 2051 → 2052，x86_64 为 4051 → 4052。
- 本机没有已连接的 Android 设备，先前的模拟器尝试也未能启动。尚未实测安装升级、Android Impeller 高级折射、真机流畅度和功耗、系统配色、PDF 和 WebView 交互。未连接真实学校账号验证业务，校车查询仍需实测。构建保留既有 Kotlin 插件、Gradle 与 Android 系统栏兼容 API 的升级提示。仅本地交付，未发布。

## 复现

从仓库根目录按 `mobile/README.md` 准备静态站点、文章和工具资源，再进入 `mobile/`。已有本地交付时，重新生成网站之前应先保留 `dist/android`，该目录位于静态输出下。预先缓存锁定依赖，准备本机中文字体和带 libx264 的 FFmpeg。以下示例使用 PowerShell。

```powershell
flutter pub get --offline --enforce-lockfile
dart analyze lib test tests/expressive_preview.dart
flutter test --no-pub
$env:WIKI_PREVIEW_FONT = 'C:\Windows\Fonts\NotoSansSC-VF.ttf'
$env:WIKI_PREVIEW_EMOJI = 'C:\Windows\Fonts\seguiemj.ttf'
$flutterRoot = Split-Path -Parent (Split-Path -Parent (Get-Command flutter).Source)
$env:WIKI_PREVIEW_ICONS = Join-Path $flutterRoot 'bin/cache/artifacts/material_fonts/materialicons-regular.otf'
foreach ($look in @('classic', 'expressive', 'liquid')) {
    $env:WIKI_PREVIEW_LOOK = $look
    $dir = if ($look -eq 'expressive') { 'plain' } else { $look }
    $env:WIKI_PREVIEW_OUTPUT = "verification/$dir"
    $env:WIKI_PREVIEW_MOTION = if ($look -eq 'liquid') { 'true' } else { 'false' }
    flutter test --no-pub tests/expressive_preview.dart --reporter expanded
    if ($LASTEXITCODE) { throw "渲染失败 $look" }
}
python scripts/build-expressive-preview.py --glass
if ($LASTEXITCODE) { throw '画册和交互视频生成失败' }
$env:WIKI_ANDROID_PREVIEW = 'true'
try {
    flutter build apk --no-pub --release --target-platform android-arm64,android-x64
    if ($LASTEXITCODE) { throw '通用包构建失败' }
    flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
    if ($LASTEXITCODE) { throw '分架构包构建失败' }
    python scripts/package-android.py --preview
} finally {
    Remove-Item Env:WIKI_ANDROID_PREVIEW -ErrorAction SilentlyContinue
}
```

FFmpeg 不在 PATH 中时使用 `--ffmpeg` 指定路径。测试素材在 `verification/`，应用源码不依赖本机字体路径。打包脚本将新产物写到 `dist/android/WUST-Wiki-0.6.23-m3e-glass*`，保留上版预览。
