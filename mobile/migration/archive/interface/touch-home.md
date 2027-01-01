# 武科大 Wiki 安卓预览 · 首页、考试与配色

2026-12-24 · 0.6.23-m3e-touch · 本地构建

## 安装与使用

手机一般使用 `WUST-Wiki-0.6.23-m3e-touch-arm64-v8a.apk`。已安装旧预览时请沿用同一架构，分架构包的版本码高于通用包。通用包覆盖 ARM64 和 x86_64。应用名「武科大 Wiki 预览」，包名 `com.wustacm.wiki.preview`，使用本机调试签名的 release 构建。可以和正式版并存，两者各自保存账号、缓存和设置。预览版关闭正式更新检查。

### 选择首页内容

1. 点首页右上角的铅笔。拖动左侧把手排列「今日课表」「考试」「学习」「生活」，点眼睛隐藏或恢复一整组。四组全部隐藏后，仍能从右上角重新进入。
2. 学习和生活可分别选自动或 1–4 列。空间不足时先减少列数。点工具名可隐藏或显示，长按可调色。点图钉在组内置顶，拖动把手调整顺序。已置顶与普通工具分开排序，跨区时先改置顶状态。
3. 点调色板单独修改板块。时钟可直接拖到另一侧，也可使用移动按钮。课程时间轴可单独关闭。
4. 点「完成」保存首页、固定项与本次调色。返回或点 × 放弃草稿。恢复默认也可在保存前撤销。恢复首页只重置首页布局、考试筛选及首页相关配色，保留其他页面样式和原始教务数据。

### 只看关心的考试

在「编辑首页 → 考试」点当前范围。点「应用」回到编辑页，再点「完成」保存。

| 方式 | 首页规则 |
| --- | --- |
| 按天数 | 预设一周、两周、30 天，或输入 1–180 的整数。默认两周。以当前时刻为起点，按连续的 24 小时计算，截止时刻不计入。可关闭「包含个人倒计时」。 |
| 手动选择 | 可选任意待考科目，包含当前天数范围以外的考试。首次切换从当下的范围和来源开始勾选。以后保留上次自选清单，支持全选或清空。改回按天数时保留手选结果。 |
| 隐藏考试 | 整张卡片从首页移除。再次显示时沿用之前的筛选。 |

教务考试和本机倒计时按开考时间排列。同名且同一时刻的记录合并，优先使用教务的场地与座位。已过开考时间、缺少有效日期的记录不进入首页。手选只记名称和开考瞬间生成的摘要，修改教室或座位仍会匹配。更名或改期后需重新勾选。首页规则不删除倒计时，也不会改写同步的考试安排。点考试卡片标题可打开教务考试安排，右侧计时器管理倒计时。

### 时钟和显示细节

「编辑首页 → 今日课表 → 更换表盘」包含花瓣原款、四向数字、四叶草、日期窗、方圆刻线、上下叠字、横排胶囊、课程进度、简约表盘、分钟圆环、翻页时钟，共 11 种。另可隐藏时钟、修改强调色并在 70%–135% 调节大小。首次使用时，新版默认花瓣，经典默认隐藏。显式选择后两种布局共用。

课程进度按北京时间、当日课程和所选校区的实际作息计算。连续节次合并，分开的上课时段分别计算，冲突时显示最早结束的在上课程。无课、下一节和已结束分别显示对应状态。选择器单独提供 18:40–20:20 的演示时段，19:53 显示「余 27 分」。滑动演示时间不改变系统时间、课表或考试。

「个人 → 设置 → 配色与样式」包含三个页签。

- **主题** 有 12 个色板颜色、4 套预设、自定义十六进制颜色和 RGB 滑杆。Android 12 及以上的新版还可打开系统配色。修改主题色会切回自选主题。
- **分区** 有 24 项，覆盖通用及四栏顶栏、底栏与四个选中项、今日课表、时钟、课程列表、考试、学习与生活、课表课程、校园分类和文章卡、账号、列表、成绩、绩点和倒计时。另可对 12 个工具或课表中的单门课程指定样式。工具和课程默认跟随所在分组，可逐项重置。时钟只设置强调色，其余项目支持默认、素色、浅强调、强调色或自选底色。浅强调浓度可调 5%–60%。文字前景按底色选择对比度。
- **布局** 提供紧凑、标准、宽松，圆角 0–36，图标多色开关、底栏文字、首页日期、教室、教师、校园简介，以及完整、轻柔、关闭三档动效。课程显示开关作用于卡片摘要，仍可打开详情查看完整信息。

「个人 → 设置」中的「使用旧版界面」恢复经典布局，保留对新版玻璃和系统色的选择。新版关闭「液态玻璃」后使用纯 Material 3 Expressive。切换外观不重建教务会话。

## 重复入口与排版处理

| 原有入口 | 本次处理 |
| --- | --- |
| 首页和「更多工具」 | 统一使用首页编辑。保留学习 8 项和生活 4 项原路径及原有置顶顺序。 |
| 今日课表和完整课表按钮 | 标题和箭头直接打开课表。 |
| 考试卡片和考试安排按钮 | 标题打开教务考试，保留管理个人倒计时的计时器。 |
| 校园概览中的课表、成绩与竞赛 | 从概览移除与现有入口重复的学习组，校园的「学习」分类仍可访问。 |
| 课程详情及成绩列表 | 标题已显示相同节次时省略重复行，多段节次保留。成绩按学期显示时省略单行重复学期，绩点跨学期选课保留学期。 |
| 上课时间与课表设置、公开和个人培养方案 | 查询作息、配置课表及两类不同来源的方案仍各有入口。 |

主界面卡片、课程弹层和导航静止时使用平面实色。窄屏下改为堆叠表单和多行分类，短标题用实际中文字体测量并调整换行，尽量保留字号、朗读文本和复制内容。课程网格仍有行数上限，过长的名称可打开详情查看。网页正文、校方验证控件和系统窗口保留原有样式。

## 复用范围与源码

- **直接复用** [liquid_glass_widgets 1.33.0](https://pub.dev/packages/liquid_glass_widgets/versions/1.33.0) 的 `GlassTabBar.bottom`、`GlassSegmentedControl`、镜片、拖动与形变物理。[Motor 2.0.0](https://pub.dev/packages/motor/versions/2.0.0) 的同一个 `SingleMotionController` 处理连续改选并继承速度。排序、拖动、对话框和颜色按钮基于 Flutter 原生组件。考试与课程复用原来的本机数据、教务解析和详情页。
- **必要适配** 核对 [FlClash 3bd22c4 的首页编辑](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/views/dashboard/edit.dart) 及面板组织。保留 `DashboardEditSway` 和 `DashboardEditLift` 的尺度限制，改用已有 Material 拖动层，进入时短暂摆动后停止。沿用从 [prism_ui 9e72834](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/navigation_dock.dart) 复用的按压、悬停、弹簧和绘制变换，适配 Motor。两者完整工程要求 Flutter 3.50 和 3.47，本机为 3.41.5。运行副本见 `lib/third_party/`，来源和 GPL-3.0 许可见 `licenses/`，上一版查阅的导航及着色器来源见 [liquid-glass.md](liquid-glass.md)。
- **自行实现** 首页布局与工具的草稿、分组、持久化，按参考图绘制的表盘与课程进度，首页考试来源合并和筛选，独立分区配色、对比度、样式偏好及中文换行检查。Apple 与 OriginOS 作为视觉和交互参考。

原版校园分类固定用 standard。检查库的 `SegmentedControlContent.supportsNativeLens` 后确认，双通道折射同时要求 premium 和引擎支持 `ImageFilter.isShaderFilterSupported`。现按能力选择 premium 或 standard，底栏使用 native 镜片，校园使用 segmentedControl 镜片。静止底轨为实色，不设置模糊和厚度。按下或滑动才由库托起当前镜片，松开、取消后回落。空间不足以一行放下六个分类时，改用分行按钮。低性能、系统减少动画、高对比度和应用关闭动画时使用静态界面。

| 功能 | 主要入口 |
| --- | --- |
| 首页与本机偏好 | `lib/main.dart`、`lib/home_layout.dart`、`lib/home_editor.dart`、`lib/home_tools.dart`、`lib/academic.dart`、`android/app/src/main/java/com/wustacm/wiki/MainActivity.java` |
| 考试 | `lib/exam_schedule.dart`、`lib/home_exam_picker.dart`、`lib/countdown.dart` |
| 表盘 | `lib/home_clock.dart`、`lib/clock_picker.dart`、`lib/home_agenda.dart` |
| 配色与交互 | `lib/wiki_settings.dart`、`lib/wiki_design.dart`、`lib/design_editor.dart`、`lib/color_picker.dart`、`lib/wiki_style.dart`、`lib/wiki_glass.dart` |
| 排版和回归 | `lib/balanced_text.dart`、`test/home_editor_test.dart`、`test/design_editor_test.dart`、`test/wiki_glass_test.dart`、`tests/expressive_preview.dart` |

`homeLayout` 与旧版 `pinnedHomeTools` 分开保存。新偏好使用稳定键名，未知板块会跳过，新增板块补在末尾，解析异常回落到默认值。首页编辑完成时通过同一次 Android 偏好写入同步布局、固定工具和有改动的 `wikiDesign`。外观设置依旧通过原偏好通道读写。账号、密码、教务会话和业务记录保持独立。

## 本地验证与边界

- Windows，Flutter 3.41.5、Dart 3.11.3，Android SDK 36。静态分析通过，Flutter 全套 231 项通过。检查了板块和工具拖动、单项隐藏与恢复、全部隐藏后再编辑、取消、写入失败重试、旧置顶偏好、二次打开、表盘与实际进度计算。考试检查包括边界时刻、来源合并、个人记录开关、手选超出窗口、清空、全选和两种模式间恢复。
- 浅色使用中文字体，对三种外观各执行 11 组排版检查。逻辑宽度 320、360、390、412 使用原字号，另有 360×125%、320×160%、360×200%、320×200%、393×115%、430×130%、480×150%。对示例页面中的可见段落检查短标签截断和末行单字，排除已有硬换行和超长正文。组件测试另覆盖横屏、底部手势区和大屏。
- 离线画册含 29 个页面与状态。新版、纯 Material、经典分别有 29、29、28 个深浅色页面，系统配色只在新版提供。共 172 张 824×1784 PNG，按 412×892 逻辑像素渲染。动效使用测试手势驱动实际 Flutter 组件树，1,176 帧，618×1338，30 fps，39.2 秒，H.264 无声。展示时钟选择、进度示例、拖动、考试自选和板块隐藏、导航与校园分类、配色及切换旧版。画册内「播放动效」和独立 MP4 使用同一个视频。课程、考试、成绩、教室和系统主题色为样例，演示素材不进入 APK。
- 组件测试覆盖镜片质量选择、按下与拖动、只有当前指示器抬起、取消后回落、切换途中重新指定目标和滚动位置保留。测试渲染器采用兼容路径。设备支持高级着色器时才启用实际折射。
- Android release 单元测试 7 项和验证页宿主脚本 3 项通过。三份 APK 均通过 `verify-apk.py`、APK v2 签名与 16 KB 对齐检查。最低 API 24，目标 API 36。逐一核对包名和证书与上一版预览一致。通用版本码 52 → 53，ARM64 为 2052 → 2053，x86_64 为 4052 → 4053。每包含双风格的 24 个离线文章页面、6 个玻璃着色器、Material 与 Cupertino 图标字体和组件许可，不含旧 Swift 运行库。构建保留现有 Kotlin 插件和 Gradle 的升级提示。
- 从实际画册提取目录和交互脚本，在 390 和 1110 像素宽度用代表性截图检查目录、前后切换、键盘、放大、系统色页面的对照限制、明暗及视频入口。完整视频用 FFmpeg 解码检查。
- 本机无连接的 Android 设备。真机安装与升级、现场折射和帧率、不同系统的主题色与功耗仍需实测。此轮未登录真实学校账号，未重新验收校车或其他校方服务。本次只在本机生成预览，未发布。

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
    $dir = switch ($look) {
        'expressive' { 'touch-plain' }
        'classic' { 'touch-classic' }
        'liquid' { 'touch' }
    }
    $env:WIKI_PREVIEW_OUTPUT = "verification/$dir"
    $env:WIKI_PREVIEW_AUDIT = 'true'
    $env:WIKI_PREVIEW_MOTION = 'false'
    flutter test --no-pub tests/expressive_preview.dart --reporter expanded
    if ($LASTEXITCODE) { throw "排版检查失败 $look" }
    $env:WIKI_PREVIEW_AUDIT = 'false'
    $env:WIKI_PREVIEW_MOTION = if ($look -eq 'liquid') { 'true' } else { 'false' }
    flutter test --no-pub tests/expressive_preview.dart --reporter expanded
    if ($LASTEXITCODE) { throw "渲染失败 $look" }
}
python scripts/build-expressive-preview.py --touch
if ($LASTEXITCODE) { throw '画册和交互视频生成失败' }
$env:WIKI_ANDROID_PREVIEW = 'true'
try {
    flutter build apk --no-pub --release --target-platform android-arm64,android-x64
    if ($LASTEXITCODE) { throw '通用包构建失败' }
    flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
    if ($LASTEXITCODE) { throw '分架构包构建失败' }
    python scripts/verify-apk.py (Get-ChildItem build/app/outputs/flutter-apk/app*release.apk).FullName
    if ($LASTEXITCODE) { throw 'APK 校验失败' }
    node --test tests/geetest-verification.test.cjs
    if ($LASTEXITCODE) { throw '验证页宿主测试失败' }
    Push-Location android
    try {
        .\gradlew.bat :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64'
        if ($LASTEXITCODE) { throw 'Android 单元测试失败' }
    } finally {
        Pop-Location
    }
    python scripts/package-android.py --preview
    if ($LASTEXITCODE) { throw '打包失败' }
} finally {
    Remove-Item Env:WIKI_ANDROID_PREVIEW -ErrorAction SilentlyContinue
}
```

FFmpeg 不在 PATH 中时使用 `--ffmpeg` 指定路径。测试素材在 `verification/`，应用源码不依赖本机字体路径。打包脚本将新产物写到 `dist/android/WUST-Wiki-0.6.23-m3e-touch*`，保留上版预览。
