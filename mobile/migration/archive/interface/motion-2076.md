# 安卓预览 2076 · 文字显现与横屏布局

本地预览 `0.6.34-campus-card.6` 使用独立包名 `com.wustacm.wiki.preview`。延续[上一版钱包和一卡通](../services/campus-card-2075.md)的登录、双表与编辑逻辑。未改正式包版本或在线更新清单。

## 页面交互

- 点底栏切换页面、切换校园分类或返回缓存标签时，新内容从左向右显现。拖动底栏时已露出的内容不在松手时重新隐藏。连续反向切换保留已显示的页面。
- 新结果到达后再触发文字动画。覆盖成绩与学期、平均分、考试、图书馆、校园服务、洗衣筛选、钱包和消费看板、培养方案正文、样式编辑标签等。普通滑动和搜索输入不重启动画。切换看板收支不重播余额和电费。
- 从长考试列表底部收起时，若摘要已在视口上方，随收起将摘要带回屏内。摘要原本可见时保持当前位置。
- 沿用系统减少动态效果、应用低性能模式和「个人 → 配色与样式 → 动效」中的强度、速度和分场景开关。交互玻璃的开关和主题不变。

## 实现与边界

**直接复用** [ArchiveRevealRender](../../../lib/archive_motion.dart) 在绘制时逐步放宽矩形裁切区，由原有的缓出曲线控制进度。文字在固定位置排版。独立标题仍遵循原有的路由和图标交接时机。离线文章由 [reader-links.js](../../../scripts/reader-links.js) 使用 Web Animations 的 `clipPath`，保留原有 WebView 实现。

**必要适配** [底栏](../../../lib/tab_deck.dart) 原来只在经典翻页时提供内容时钟，新界面的 [ContentReveal](../../../lib/blog_surface.dart) 对分组关闭内部显现。现在按选中次数、结果版本或用户明确切换的分类触发。[ArchiveBatch](../../../lib/archive_motion.dart) 通过继承作用域共享有限时长的动画，嵌套内容取父子进度的较小值。普通文字复用行的绘制层，按文字自然宽度裁切，保留整块点击区与读屏标签。图标、输入框、图表和可缩放表格不随整张卡片擦除。无新增依赖。

**自行实现** [宽度和双栏规则](../../../lib/responsive_layout.dart) 使用逻辑像素及系统字号。横屏至少 840，或窗口宽度达到 1000 时启用宽屏规则。字号过大时退回单栏。首页按已保存的可见顺序先排左列再排右列，两列共用一条滚动轴。编辑时保持单列拖动。个人页并排显示账号与设置，校园卡片按可用空间排列。样式页宽度达到 920 且字号允许时，预览和选项并排。普通底栏在宽屏中居中，玻璃底栏沿用原有限宽。课表和培养方案课程表保留全宽，横屏课表在宽格放大课程名与地点，在较矮的窗口减小留白。

## 验证

- Flutter 3.50.4 本地全量测试 575 项通过，另测本机回环接口（预览工作区）和[首页连续操作](../../../tests/surface_probe.dart)。后者在 390 × 844 模拟窗口中，考试展开和收起分别采到 17 和 18 种高度。这里的 16 毫秒为模拟采样步长，未测设备帧率。
- [文字绘制测试](../../../test/label_reveal_test.dart)检查三种界面的缓存标签、拖动与松手、首帧点击、迟到结果、复用时钟、输入焦点和减少动画。采样中间帧的裁切宽度大于零且小于文字宽度，高度固定，布局次数不随动画帧增加。[慢刷新测试](../../../test/surface_motion_test.dart)检查请求期间旧列表保持可见，响应到达后保留滚动位置。
- [首页测试](../../../test/home_editor_test.dart)覆盖平板拖动排序、旋转、保存、切回双栏和放大字号。[分类测试](../../../test/transition_settings_test.dart)检查校园分类切换时的实际内容和返回后的选中状态。
- [界面实绘](../../../tests/expressive_preview.dart)覆盖经典、Material 3 Expressive、交互玻璃，各测深浅色与 9 种窗口和字号组合，共 54 组。包括 1280 × 800、1024 × 768、1366 × 768、1138 × 640、900 × 620、600 × 960、844 × 390、390 × 844，以及 1280 × 800 双倍字号。另录校园「概览 → 学习」切换，两种亮度各 23 帧，每帧间隔 20 毫秒。
- [一卡通实绘](../../../tests/campus_card_preview.dart)使用合成数据，覆盖 30 组窗口、主题及字号，共 960 个画面。Android Release 单元测试 7 组共 25 项通过。Dart 分析覆盖 `lib`、`test`、`tests`，无错误或警告，保留 113 条 SDK 弃用信息。
- 所有验证都在电脑本地进行。未连接手机、更新手机应用、访问真实学校账号或向外发布。实际设备刷新率、厂商分屏和系统导航栏表现仍待真机确认。

## 本地交付

三个 APK 已核对签名证书、应用 ID、版本、架构、16 KB 对齐、原生类及离线资源。版本码分别为 ARM64 的 2076、x86_64 的 4076、通用包的 76。已装 ARM64 预览的设备继续使用 ARM64 分包。ARM64 安装包为 33,046,046 字节，SHA-256 为 `d292f240a38e4470d2b1ad8742ce09a5e2bc48b7a8bb2e27245bb55af9df9c1e`。其它文件见同名校验清单。

在 `mobile` 目录运行以下命令。实绘前把 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS`、`WIKI_PREVIEW_EMOJI` 指向本地中文、Material Icons 和表情字体，字体和测试数据不随安装包分发。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/motion-2076'
flutter test --no-pub
flutter test --no-pub tests/surface_probe.dart
flutter test --no-pub tests/campus_card_preview.dart
$env:WIKI_PREVIEW_RESPONSIVE = 'all'
foreach ($look in 'classic','expressive','liquid') {
    $env:WIKI_PREVIEW_LOOK = $look
    flutter test --no-pub tests/expressive_preview.dart
}
$env:WIKI_PREVIEW_RESPONSIVE = 'frames'
flutter test --no-pub tests/expressive_preview.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
