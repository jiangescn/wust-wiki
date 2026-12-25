# 武科大 Wiki Android · Material 3 Expressive 界面预览

2026-12-24 · 0.6.23-m3e · 本地预览

> 本文记录首版预览和当时的构建步骤。当前源码增加了新旧版切换、玻璃渲染和物理动效。新版构建、演示与打包命令见[液态玻璃预览](liquid-glass.md)。

沿用 Flutter 和 Dart。主入口是 `lib/main.dart`，主题、通用形状、按钮状态、分组容器、课程配色和等待指示器在 `lib/expressive.dart`。参考 [Google Design 的 Material 3 Expressive 设计研究](https://design.google/library/expressive-material-design-google-research)、[Material 3 列表](https://m3.material.io/components/lists/specs)与[加载指示器](https://m3.material.io/components/loading-indicator/guidelines)。项目结合 Flutter 自带的 Material 组件和自绘部件实现这一风格，保留原有路由入口、数据与认证流程。

## 可以怎样看

直接打开同目录的 `WUST-Wiki-0.6.23-m3e-preview.html`。画册包含 18 个页面或状态，每个都有浅色、深色两张图。首页、周课表、教学周选择、未同步课表、个人、设置、登录和工具页还可比较改版前后的界面。点图可放大，左右方向键切换页面。画面来自 Flutter 测试引擎，课程、教室、考试、成绩和绿色系统主题均使用测试数据。两次采集的时钟与下一节课提示随时间变化。

本地预览 APK 使用独立包名 `com.wustacm.wiki.preview`、应用名「武科大 Wiki 预览」和本机调试密钥签名，按 release 模式构建。预览安装与正式应用的数据目录分开，首次启动没有正式版账号、课表或成绩。预览包关闭正式版更新检查。优先在 ARM64 手机上选择 `-arm64-v8a.apk`。通用包支持 ARM64 和 x86_64。所有安装包最低 API 24，目标 API 36。本次未发布。

## 实现范围

- **直接复用** Flutter Material 3 表单、分段按钮、筛选控件、弹层和路由，原有 Wenku8 栏目动效与图标飞行，原有教务与校园服务、Vue 文章、博客与 Coder 组件。
- **必要适配** 四栏导航的选中状态和手势反馈，校园分类的窄屏换行，首页工具固定，周课表、课程编辑与详情、成绩、绩点、主修进度、考试倒计时、查宿舍、统一认证和服务页的排版、色阶与容器。Android 端适配启动背景、PDF 工具栏和系统栏。离线文章只调整阅读背景与宿主按钮，校方网页和第三方验证界面由其提供方控制。
- **自行实现** 花形时钟和徽标、等待形状变化、成组圆角、跨首页与周课表的课程色表、系统主题色读取及开关、演示数据与离线画册。时钟和课程时间线共用北京时间。启用减少动效时，加载指示器换成静态图标。
- 默认沿用已保存的主题，新安装默认深色。Android 12 及以上可在「个人 → 设置」打开「使用系统配色」。应用读取系统强调色并生成 Flutter 明暗色阶，返回前台时刷新。课程保留独立配色以便辨认。
- 从当前工作区的静态站点重新生成随包目录，避开已重定向的旧文章路径。`/study/labs` 和 `/study/clubs` 复用现有 Coder 入口。未变更网站源码、学校业务接口、密码保存或重试策略。

## 本次验证

- Windows，Flutter 3.41.5 和 Dart 3.11.3。使用已锁定依赖。`dart analyze lib test tests/expressive_preview.dart` 无问题，`flutter test --no-pub` 通过 199 项。新增检查覆盖主题配色组合与课程文字对比度、系统色保存和刷新、旧系统回退、预览包的更新隔离、静态加载和四栏交互。
- 交互测试覆盖 320×640（160%）、360×780（200%）、390×844、740×350 横屏和 1024×760（120%）。课程格对超大字号设上限以保留周视图，课程详情跟随系统字号。
- 深色与浅色两项独立截图测试通过。视口 412×892 逻辑像素，输出 1× 及 2× PNG。使用本机中文字体和 Flutter 图标字体渲染。截图、示例数据与本机中文字体不属于应用资源。
- Android `:app:testReleaseUnitTest` 通过 7 项，极验宿主脚本测试通过 3 项。离线阅读器包含 24 条路线，三包中的目录与本地 `assets/native.json` 一致。
- 三个 APK 均通过 `aapt dump badging` 包名和 ABI 检查、`apksigner verify`、`zipalign -c -P 16 4` 及 `scripts/verify-apk.py`。版本码为通用包 51、ARM64 包 2051、x86_64 包 4051。三包使用同一本地签名，无旧 Swift 业务库。文件校验值见随附的 SHA256SUMS 清单。
- 本机无已连接的 Android 设备，模拟器缺少可用的虚拟化加速，软件启动也未成功。本次未做实际安装、真机桌面与系统色、手势返回、PDF 翻页、WebView 交互、真实账号或学校网络验收。未测试真实校车查询。已知构建提示涉及项目原有的 Kotlin 插件版本及 Android 旧版系统栏兼容 API。

## 复现

在项目根目录按 `mobile/README.md` 生成网站、目录数据、工具和阅读器，随后进入 `mobile/`。若 `dist` 指向静态站点输出目录，请在重新生成网站之前保留本地交付包。下列命令使用 PowerShell。

```powershell
flutter pub get --offline --enforce-lockfile
dart analyze lib test tests/expressive_preview.dart
flutter test --no-pub
$env:WIKI_PREVIEW_FONT = 'C:\Windows\Fonts\NotoSansSC-VF.ttf'
$flutterRoot = Split-Path -Parent (Split-Path -Parent (Get-Command flutter).Source)
$env:WIKI_PREVIEW_ICONS = Join-Path $flutterRoot 'bin/cache/artifacts/material_fonts/materialicons-regular.otf'
$env:WIKI_PREVIEW_OUTPUT = 'verification/expressive'
flutter test --no-pub tests/expressive_preview.dart --reporter expanded
python scripts/build-expressive-preview.py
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

需要预先缓存锁定依赖。中文字体可换为本机可用的简体中文字体文件。历史截图放在 `verification/original/` 时，生成脚本会自动加入适用页面的前后对照。没有历史截图时可正常查看全部新界面的明暗模式。旧版图片已嵌入本次随包交付的画册。
