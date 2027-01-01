# 武科大 Wiki 安卓预览 0.6.32-m3e-dock.4

这是 2026-12-25 的本地预览包，应用 ID 为 `com.wustacm.wiki.preview`。arm64-v8a 版为 2068，x86_64 版为 4068，通用版为 68。沿用相同架构和签名可以保留原有数据。正式版与体验版保持独立。见[上版真机记录](device-2067.md)与[问题队列](preview-queue.md)。

## 使用与实现

- **首页今日课表** 在当天全部有效时段中判断上课状态，再决定折叠列表的显示。上课时间包含开始分钟，到结束分钟解除高亮。有课正在上时，下一节显示普通倒计时。空档期只高亮 30 分钟内最近开始的课。课程自己的色条和周课表配色保留。入口为 `lib/daily_timeline.dart`、`lib/main.dart` 和 `lib/home_agenda.dart`。
- **考试倒计时** 顶部左侧为待考数和同步状态，右侧为日期和星期。移除大沙漏和多余留白。标题与地点在左，剩余时间、考试日期和起止时间在右。空间不足时将时间整体移到下方靠右。手动提醒可点名称编辑，旁边的菜单可编辑或删除。已开考的教务考试仍在原位展开。
- **首页考试** 一场考试也能展开看完整日期、考场和教务提供的考试时间范围。收起保留简要信息。教务没有给出结束时间时只显示已有时间。两处共用 `lib/countdown.dart` 的 `ExamDetails` 和 `ExamTimeBadge`，首页沿用 `WikiSwap` 过渡。
- **配色** 深色模式的考试标签、入口和计时按钮默认采用主题色，浅色保留原配色。已有的分区底色和强调色优先。可在「个人 → 设置 → 配色与样式 → 分区」分别调整首页考试卡片和考试倒计时。逻辑见 `lib/wiki_design.dart`。
- **课表与校车** 五字课名在狭窄课程格内优先按三字、两字分行，手写换行保留。教室位置太长时优先保留楼名和房号。点课程仍能查看原始地点。校车顶栏改为短标题，完整通知标题在正文显示一次。见 `lib/course_tile.dart` 与 `lib/foundation_service_page.dart`。
- **培养方案** 识别英文空格缺失、分段不一致的重复开篇。仅在标题及两节开篇正文连续匹配、双方都读完一整段时合并。首份保留原格式，差异内容与附表保留。新查询和旧缓存共用 `lib/training_plan.dart` 的读取逻辑，无需清缓存。

直接复用项目现有的课程时间轴、液态交互和过渡组件。必要适配集中在课表、考试行、颜色和校车页面。当天高亮优先级及培养方案的空白、跨段比较由本次实现。保留现有 SSO、教务请求、洗衣和离线资料。

## 已验证的范围

- 在 Windows 上使用 Flutter 3.50.4。默认测试集 423 项通过，另有 9 项 Release JVM 测试、3 项 JavaScript 测试通过。静态分析没有错误，退出码 2。保留 `lib/foundation/auth.dart` 第 226、569、938 行 3 条异步返回警告及 89 条 SDK 弃用信息。
- 高亮覆盖距上课 31 和 30 分钟、开始和结束时刻、两门课时间相近及全天结束。界面测试核对单场展开和收起、教务与手动记录、待定与已开考、两种主题种子和独立自定义颜色。在 320 和 393 宽、正常和两倍字号下实际计算时间字段的右缘。
- 中文排版审查使用 Noto Sans SC。经典、纯 Material 和交互玻璃分别测试 11 组宽度与字号组合，共 33 组通过。覆盖 320 至 480 dp 与 1.0 至 2.0 倍字号。长篇文本和手动换行不计入短标签审查。
- `tests/plan_gestures.dart` 中连续滚动 18 次均有前进，双指缩放期间文本构建次数为零。长文解析样例 64,527 字符，执行 7 轮。旧缓存与相同响应不替换阅读对象的测试通过。真实学校文档受原文格式影响。
- `tests/surface_probe.dart` 在合成数据下检查首页、编辑和切换。考试展开与收回各出现 18 个不同的中间或最终高度。这里的构建和位置数据仅适用于 Flutter 测试环境。
- 三种 APK 均已检查包名、版本、架构、v2 签名和 16 KiB 对齐。手机包 SHA-256 为 `5fb1aaa99f4458bb4dac11ddd2febcfd9a594f155de5c5c9f83b7ad2fcfda8a2`。画册使用合成数据，视频从 Flutter 渲染帧生成，无声。未打包个人课表、考试、成绩或手机截图。

## 手机安装

2026-12-25 已覆盖安装至配对手机。首页、考试、培养方案、周课表与校车的实测范围见 [2068 真机记录](device-2068.md)。后续的登录、安装包与课表教室显示调整见 [2069 说明](dock-compact.md)。

## 构建与复现

本次使用 Flutter 3.50.4、Android SDK 36、本机 JDK 和已锁定依赖。使用代码仓库重新生成内容时，先保存现有交付物。此工作区的 `dist` 可能指向 `.output/public`。本次只读另一份已生成的站点，未在当前目录重建网页。详见 [Android README](../../../README.md)。

对应源码压缩包包含 `mobile/assets/native.json` 及实际随包的 `mobile/android/app/src/main/assets/wiki-reader.zip`。使用已有离线内容时可直接编译。若要重建本次所用的离线站点，在解压源码的单独副本根目录执行 `git apply --check reader-site.patch`、`git apply reader-site.patch` 后按站点说明安装依赖和生成。补丁恢复 `7ea3009` 的页面与构建输入。原始解压目录保留本地的培养方案目录数据，在其中将 `WIKI_READER_SITE` 指向上述副本的 `.output/public` 后运行 `node mobile/scripts/build-native-data.mjs` 和 `python mobile/scripts/build-reader.py`。不指定这个变量时从当前站点的 `.output/public` 读取。网页上游来源差异与本机预览修改各自保存。

在 `mobile/` 运行以下命令。当前 Android Gradle 插件默认只创建 Debug 的单元测试任务。本地 Release 测试和对应的工作流步骤单独传入构建参数来启用 Release 测试。预览使用 `WIKI_ANDROID_PREVIEW`，勿与 `WIKI_UX_PREVIEW` 同时启用。

```powershell
flutter pub get --enforce-lockfile
dart analyze lib test tests/expressive_preview.dart tests/plan_gestures.dart tests/plan_parse.dart tests/surface_probe.dart
flutter test --no-pub
flutter test --no-pub tests/plan_gestures.dart
flutter test --no-pub tests/surface_probe.dart
dart --packages=.dart_tool/package_config.json tests/plan_parse.dart
node --test tests/geetest-verification.test.cjs
$env:WIKI_ANDROID_PREVIEW='true'
flutter build apk --no-pub --release --target-platform android-arm64,android-x64
flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
```

画册和无声视频使用 `tests/expressive_preview.dart` 的 Flutter 组件和合成样例，手机截图、真实课表、考试和成绩不进入演示。相邻两帧按 16667 微秒间隔推进，特写按每秒 30 帧播放。按 [上一版渲染说明](touch-home.md) 准备 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS` 与可选的 `WIKI_PREVIEW_EMOJI`，依次将 `WIKI_PREVIEW_LOOK` 设为 `classic`、`expressive` 和 `liquid`，将 `WIKI_PREVIEW_OUTPUT` 分别设为 `verification/dock-classic`、`verification/dock-plain`、`verification/dock`。仅在最后一次设置 `WIKI_PREVIEW_MOTION=true`。每次运行 `flutter test --no-pub tests/expressive_preview.dart`。另设 `WIKI_PREVIEW_AUDIT=true` 可检查实际字形的断行和截断。运行 `python scripts/build-expressive-preview.py --dock --ffmpeg <ffmpeg路径>` 生成画册和视频。带有本地体验分支提交时，交付脚本为 `python scripts/package-android.py --preview --reader-ref 7ea3009`。
