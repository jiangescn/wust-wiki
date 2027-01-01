# 武科大 Wiki 安卓预览 0.6.32-m3e-dock.3

此版本只作本地预览。应用 ID 为 `com.wustacm.wiki.preview`，手机上的 arm64-v8a 版从 2066 更新到 2067，x86_64 版为 4067，通用版为 67。升级请沿用原架构，使用预览包的同一签名，保留已有数据。正式版和体验版保持独立。旧包、[上一版验证](dock-update.md)和[反馈队列](preview-queue.md)保留。

## 课表

- 打开「课表 → ⋯ → 课表样式」。顶部用本学期实际课程预览。左右滑动可看其他课程，点课程可单独设置。没有导入课表时展示示例。保存前可以来回切换，直接返回放弃草稿。
- 可以在原版、晴海、青苔、杏桃、暮色、主题色和自定义间切换。第一次自定义继承当前色板，八个色块都能用 RGB 或 HEX 修改。选择整套配色会解除统一底色，单科设置和单独的强调色保留。重置按钮只重置课表相关显示项与课程颜色，保存后生效。
- 所有周课表课程格使用相同的 8 dp 圆角，包括非本周、单节、跨节和冲突格。移除了顶部提示。点星期仍可查看全天，点课程仍能看到原名和完整信息。
- 可选显示课程名称、教室、教师、节次和其他周课程。课程格内可用均衡换行、逐项分行或单行省略。隐藏名称后若课程没有其他可显示信息，保留名称。字体可选默认、自动黑白、彩色和跟随底色。跟随底色时在浅底加深、深底提亮，兼顾可读性。
- 长按课程可以单独修改底色、强调色和显示名。显示名中回车可手动换行，留空恢复原名。颜色与别名按原课程名在本机保存，同名的各次上课共用一套外观，原始课表保留。长按自建课程可编辑时间，长按教务课程可本地补录时间。
- 长按空白处时按当前浏览的周、星期和一大节预填。1、2 节带入 1–2 节，依此类推到 9–10 节。可以在保存前修改。复用原来的本地课程编辑器、学期起始日选择和冲突确认。长按本身不写数据。

主要入口为 `lib/week.dart`、`lib/week_menu.dart`、`lib/course_style_editor.dart`、`lib/course_tile.dart`、`lib/course_preferences.dart` 和 `lib/course_editor.dart`。设置与课表共用 `WikiDesign` 和 Android 原有的 `saveAppearance`。原先的颜色、主题和显示偏好沿用。

## 页面与交互

- **直接复用** 继续使用 [liquid_glass_widgets](https://github.com/sdegenaar/liquid_glass_widgets) 的 `GlassTabBar.bottom`、`SpringBuilder`、`GlassSpring.smooth` 和 `GlassPageTransitionsBuilder`。保留 Motor 主栏弹簧，课表菜单沿用 prism_ui。首页编辑沿用仓库中已移植的 FlClash 抬起和摇摆组件。
- **必要适配** 对照 FlClash 的[首页编辑入口](https://github.com/concord-net/FlClash/blob/main/lib/views/dashboard/dashboard.dart#L448-L514)、[卡片编排](https://github.com/concord-net/FlClash/blob/main/lib/views/dashboard/flow.dart#L582-L653)和[编辑逻辑](https://github.com/concord-net/FlClash/blob/main/lib/views/dashboard/edit.dart)。首页浏览和编辑共用同一个可排序列表，保留卡片、滚动位置和草稿，保存或取消时原位过渡。主栏按需刷新。底栏独立移入和移出，避免重新计算内容区高度。设置的两处预览去掉外层整体缩放和额外的发光层。镜片留有按压空间，保留自定义强调色。
- **自行实现** `lib/wiki_motion.dart` 的高度和透明度过渡在两棵内容之间交接，中途反向沿用同一弹簧。首页考试、今日课程、已开考、筛选模式、登录方式和样式预览接入相应过渡。倒计时将短句、数字与单位作为整体布局，已开考只有圆角标题行响应按压。
- **培养方案** 在 2066 的滚动、缩放与静默更新基础上，识别整段重复的开篇章节，读取旧的本机缓存时同样生效。保留不相同的正文、标题和表格。见 `lib/training_plan.dart`、`lib/training_plan_cache.dart`。
- **校车** 继续调用现有学校门户卡片。支持合并单元格、分校区列、变更列顺序、多张表和一格多次发车。仅有出发校区时按出发校区分组，时间范围或无法确认的内容保留原文。图片、空卡片和未知格式可进门户。参考[学校普通班次表](https://www.wust.edu.cn/__local/7/8D/2A/8EEA4EA8323C1DBEEDF911D93A1_0BB04DD3_5AF99.pdf)、[分校区表格](https://www.wust.edu.cn/info/1501/464412.htm)和[临时变更通知](https://www.wust.edu.cn/info/1501/474662.htm)。没有把历史时刻作为当前班次。详见[校车数据合同](../../campus-port.md#shuttle)。

## 性能和回归

Windows 上使用 Flutter 3.50.4，同一份 390 × 844 合成数据，运行 `tests/surface_probe.dart`。计数来自 Flutter 测试环境的构建回调。总数涵盖点击后首帧和随后 32 个 16 毫秒时间步。实际手机帧率还取决于设备和绘制开销。

| 操作 | 2066 | 2067 |
| --- | ---: | ---: |
| 各主栏已打开后，返回首页首帧控件构建回调 | 933 | 274 |
| 同一操作整段控件构建回调 | 3969 | 2365 |
| 取消编辑整段控件构建回调 | 1105 | 642 |
| 首页考试展开，前 22 帧中不同的高度数 | 1 | 18 |
| 首页考试收起，前 22 帧中不同的高度数 | 1 | 17 |

- 课表覆盖三种外观、深浅配色、两倍字号、选择和还原色板、单课实际 RGB、手动换行、原始课程详情及部分冲突。换周后滑到底部，长按第十节并保存再编辑，核对星期和第 9–10 节。
- 考试、底栏与首页检查包括窄屏、大字、手动添加、已开考展开和收起、快速反向、预览首末项的按住与松手、四栏和六栏、自选考试与取消保存。
- 校车覆盖离线解析、模拟门户查询和实际 Flutter 页面交互，区分可识别班次、纯通知、异常时间、图片、空白和非课表内容。真实门户查询单列在手机结果中。
- 方案手势脚本 18 次连续滚动均有前进，双指跟随过程中无文本重建。账号隔离、旧缓存、离线读取和学校返回变化使用受控样例。
- 静态分析无错误，退出码 2。保留 `lib/foundation/auth.dart` 第 226、569、938 行的 3 条 `unawaited_return_in_try_block` 警告和 89 条框架 API 弃用信息。
- 用 Noto Sans SC 检查经典、纯 Material 和交互玻璃三种外观，每种 11 组，共 33 组通过。覆盖 320 至 480 dp 和 1.0 至 2.0 字号，受测短标签未发现截断或末行单字。长文及用户手动换行不在短标签断行检查内。

- Windows 上共 417 项 Flutter 回归通过。另有方案连续手势、长文解析和页面切换计数脚本。Release JVM 测试 9 项、JavaScript 测试 3 项通过。三个 APK 已验证包名、版本、架构、v2 签名和 16 KiB 对齐。
- 预览画册含 46 个页面状态和 274 张完整的 Flutter 渲染图。演示共 2,862 帧、60 fps、47.7 秒，课表菜单特写 236 帧，30 fps 慢放。两段都使用合成数据，无声，不含真实账号、手机记录或个人课表。

## 配对手机

[2066 真机记录](dock-update.md#配对手机)中的正文连续滚动、重开和菜单缩放结果仅适用于该版本。2067 手机包的应用 ID 和签名证书与 2066 一致，文件 SHA-256 为 `860892beb0e37cd2d585542fd85ccf9aeefb57f9a3c6cdc64d7bc3be786e2191`。此次打包时尚未在手机上确认安装 2067，校车真实查询和交互动效等待现场复查。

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
