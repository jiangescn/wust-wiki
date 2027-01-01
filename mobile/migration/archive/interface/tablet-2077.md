# 安卓预览 2077 · 平板横屏布局

本地预览 `0.6.34-campus-card.7` 使用独立应用 ID `com.wustacm.wiki.preview`。沿用 [2076 文字过渡和课表适配](motion-2076.md)，保留用户的页面顺序、板块开关、配色及动效设置。正式包和在线更新清单保持原样。

## 使用方式

- **首页**　从今天起最多展示七天，日期下的色点对应课程颜色。点日期在原处查看当天课程，跨周按对应教学周取课。时钟始终显示当前时间，只有今天的课程标注进行中或即将开始。课表隐藏、日期关闭或无法定位教学周时不显示日期条。较高的窗口默认展开更多课程。常用工具按可用宽度排版，手动设定的列数优先。
- **编辑首页**　点右上角铅笔，左侧拖动、隐藏和调色，右侧实时查看草稿。预览区可滚动，卡片不会触发业务跳转。点「完成」保存，取消时丢弃草稿。
- **校园**　左侧看分类文章，右侧直接搜索「武科大导航」。切换左侧分类保留右侧查询。缩窄窗口后从右上角进入独立导航页。
- **个人与样式**　左侧是账户、版本和配色入口，右侧直接操作常用设置。配色、布局和底栏编辑可同时看预览与选项。动效页把预览和全局选项放在左侧，场景、玻璃选项放在右侧。
- **钱包**　余额和宿舍电费在保存顺序中相邻时并排等高，调换顺序仍对齐。看板可单独占一行，宽度足够时标题和周期、收支筛选排在一起。看板排在两张卡中间时保留原顺序。

## 源码与适配

- **直接复用**　[首页](../../../lib/main.dart)沿用个人课、教学周、连续节次、课程配色和本地课表。校园两种入口共用[导航搜索与跳转](../../../lib/navigation_directory.dart)。横屏个人页和独立设置页共用[设置项](../../../lib/wiki_settings.dart)。[钱包](../../../lib/campus_card/wallet.dart)复用原有查询和缓存。未新增依赖、远程接口或新的账号权限。
- **必要适配**　[布局规则](../../../lib/responsive_layout.dart)按逻辑像素判断。横向窗口至少 900 × 560，且 16 号文字经系统缩放后的大小乘 54 不超过可用宽度，才启用本次平板布局。内容宽度上限 1360。较窄或大字号窗口沿用基础宽屏或单栏规则。课表和培养方案表格保留全宽。
- **自行实现**　[日期与课程](../../../lib/home_agenda.dart)按所选日期生成时间线，选日只改变当前查看状态。[编辑器](../../../lib/home_editor.dart)用草稿构建实时预览。[校园分栏](../../../lib/campus_directory.dart)与[外观编辑](../../../lib/design_editor.dart)按可用宽度组合原有功能。相邻卡片按实际较高的一侧对齐。

## 验证与边界

- Flutter 3.50.4 全量测试 582 项通过。另测[页面连续操作](../../../tests/surface_probe.dart)和一卡通本机回环接口（预览工作区）。Android Release 单元测试 7 组共 25 项通过。Dart 分析覆盖 `lib`、`test`、`tests`，无错误或警告，保留 114 条 SDK 弃用提示。
- [首页交互](../../../test/home_editor_test.dart)覆盖跨周、日期开关、手机回退、旋转、编辑和取消。[校园及设置](../../../test/transition_settings_test.dart)覆盖搜索、分类切换、导航跳转、主题保存及五个样式标签。[钱包](../../../test/campus_card/wallet_test.dart)覆盖卡片对齐、顺序、显隐和读取次数。
- [主界面实绘](../../../tests/expressive_preview.dart)覆盖经典、Material 3 Expressive、交互玻璃三种风格与深浅色。每种组合实绘 12 组窗口和字号，共 72 组。包括 900 × 620、1024 × 768、1100 × 720、1138 × 640、1280 × 720、1280 × 800、1366 × 768、1600 × 1000，另含平板竖屏、手机横竖屏和双倍字号。
- [一卡通实绘](../../../tests/campus_card_preview.dart)用合成数据覆盖 42 组窗口、字号及主题，每组 32 幅。钱包标题调整后复测其中 18 组平板窗口。离线对照选取 2076 和 2077 各 8 个页面、三种风格、两种亮度，共 96 幅。首页等窗口为 1280 × 800，钱包窗口为 1024 × 750，钱包按 1.5 倍像素密度输出。对照文件存于项目目录下的 `artifacts/android-preview/2077.html`，独立于安装包。
- 以上均为本机自动化验证和 Flutter 实绘。未操作手机、访问真实学校账号或发布版本。真实平板的触控、系统分屏、导航栏及帧率仍需实机确认。

## 本地交付

三个 APK 已核对签名证书、应用 ID、版本、架构、16 KB 对齐、原生类及离线资源。版本码分别为 ARM64 的 2077、x86_64 的 4077、通用包的 77。已装 ARM64 预览的设备继续使用 ARM64 分包。ARM64 安装包为 33,081,538 字节，SHA-256 为 `a190b9161d4d4dd6ba88659bb1f28122ee7227205717605de6a1882af841449c`。其他文件见同名校验清单。

在 `mobile` 目录运行以下命令。实绘前把 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS`、`WIKI_PREVIEW_EMOJI` 指向本地中文、Material Icons 和表情字体，字体和测试数据不随安装包分发。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/tablet-2077'
flutter test --no-pub
flutter test --no-pub tests/surface_probe.dart
flutter test --no-pub tests/campus_card_preview.dart
$env:WIKI_PREVIEW_RESPONSIVE = 'all'
foreach ($look in 'classic','expressive','liquid') {
    $env:WIKI_PREVIEW_LOOK = $look
    flutter test --no-pub tests/expressive_preview.dart
}
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
