# 武科大 Wiki 安卓预览 0.6.32-m3e-dock.2

## 安装

这是本地预览，应用 ID 为 `com.wustacm.wiki.preview`。arm64-v8a 使用版本码 2066，通用包为 66，x86_64 为 4066。与 2065 的应用 ID 和本机调试签名相同，同架构可直接覆盖，保留原有预览数据。正式包与体验包保持独立。基线、样式、菜单来源及历史验收范围见[上一版记录](dock-plan.md)。

## 我的培养方案

- 默认先显示「课程设置总表」，「所有培养方案」仍在右上角。多份课程表的切换入口与搜索、学期筛选放在一起。
- 双指可边移动边缩放，最小 10%，上限随冻结列宽与屏幕空间调整，最高 260%。点左上角表头可选「适合屏幕宽度」、放大、缩小或复原。拖动表头分隔柄调整首列，双击分隔柄恢复比例与列宽。低于 65% 时，也可双击表格恢复。总表和正文附表均取消常驻缩放栏。点课程行仍可看完整记录。
- 正文使用单一选择区域，长按可以选字。正文首次打开才创建列表，和总表分别保留阅读位置。再次点中当前栏目不会启动查询或重建列表。
- 首次成功查询的本人方案保存在 Android 原有的加密存储中。缓存键使用个人课表的账号摘要，内容限课程列、行、段落和附表。只缓存默认查询，筛选请求、其他专业目录、查询控件、附件和会话不写入方案缓存。
- 再次打开先显示已有副本，后台核对一次。比较的是阅读内容，服务包装或重复的正文副本变化不会使列表回到顶部。内容有更新时沿用阅读器，保留仍有效的筛选、缩放和滚动位置。学校返回空结果、缺少有效课程行或网络不可用时保留原方案。刷新按钮变为离线图标，可点按重试或重新登录。
- 使用已有的账号变更通知撤下旧阅读器并清理其缓存。过期请求无法回写当前账号。没有修改统一认证、密码、重试或会话恢复规则。只有已识别的本机学校账号才能读取对应缓存。

## 动画和性能

- **直接复用** [liquid_glass_widgets](https://github.com/sdegenaar/liquid_glass_widgets) 1.33.0 的 `GlassPageTransitionsBuilder`、`GlassSegmentedControl`、`SpringBuilder` 和 `GlassSpring.smooth`。新版详情页用滑动视差和过渡期间的圆角裁切，方案正文与总表共用连续弹簧。玻璃分段控件只在交互时显示镜片。保留 Motor 的主栏速度继承及 FlClash 同款 prism_ui 课表菜单。
- **必要适配** 保持 Android 返回手势对路由的进度、取消和提交。标题贴纸仍在飞行后交接。主栏切换保留一层完整背景，隐藏页暂停动画并保留已构建内容。在已有列表上刷新时保留原记录，新数据就位后再替换。轻柔、关闭动画、低性能和系统减少动态效果仍可用。
- **自行实现** 文档坐标与双指中心的映射、按账号保存并比对阅读内容、旧请求隔离。复用 two_dimensional_scrollables 的按需渲染与首行首列固定。缩放手势只更新视口和绘制变换，避免重复给同一个单元格排版。培养方案查询复用已解码的文档，达到 32,768 个 UTF-16 码元时将 HTML 解析与表格提取放到后台 isolate。
- 入口为 [training_plan_view.dart](../../../lib/training_plan_view.dart)、[plan_grid.dart](../../../lib/plan_grid.dart)、[training_plan_cache.dart](../../../lib/training_plan_cache.dart)、[foundation_service_page.dart](../../../lib/foundation_service_page.dart)、[academic_queries.dart](../../../lib/foundation/academic_queries.dart)、[wiki_page.dart](../../../lib/wiki_page.dart)、[wiki_motion.dart](../../../lib/wiki_motion.dart)、[blog_surface.dart](../../../lib/blog_surface.dart) 和 [main.dart](../../../lib/main.dart)。

## 可复现的对照

以 Windows 上的 Flutter 3.50.4 和相同的合成数据运行，基线是 2065。以下数值只描述这组操作，不能推断所有页面的手机帧率。

| 测试 | 2065 | 2066 |
| --- | ---: | ---: |
| 18 次正文拖动中没有前进的次数 | 15 | 0 |
| 12 帧双指缩放和平移中目标单元格最大偏移，逻辑像素 | 27.31 | 小于 0.1 |
| 同一手势期间 Text 构建次数 | 1,894 | 0 |
| 同一手势期间控件构建回调总次数 | 48,262 | 312 |
| 每次解析中最长计时器间隔的中位数，毫秒 | 41.94 | 15.81 |
| 解析总耗时中位数，毫秒 | 40.45 | 39.48 |

[手势脚本](../../../tests/plan_gestures.dart)采用 360 × 792 逻辑像素、62 门合成课程和中英混排段落。每帧在已滚动的表格上移动两指，测量同一个单元格与两指中心的偏差。[解析脚本](../../../tests/plan_parse.dart)不联网，输入为 64,527 个码元的模拟文档，预热一次后运行七次，记录 1 毫秒周期计时器实际回调间隔的峰值，受 Windows 定时粒度和系统负载影响。两次中位数来自分开排序的样本。

## 验证记录

- Windows 上的 Flutter 组件、业务与解析回归全部通过，共 398 项。另运行手势与长文档脚本。覆盖手机窄屏、先拖动再加第二指、双指变焦与平移、手势中断、固定列调节、缩至 10% 后访问末行末列、正文连滑与回滚、重复点按和快速切页。
- 使用模拟存储和延时响应核对首次查询、内存重开、模拟进程重启、响应无变化、正文修订、断网、缺失或损坏的表格、写入失败后重试、切换账号和迟到的请求。内容相同的响应不增加写入次数，更新正文后筛选值与正文滚动位置保持不变。
- 动画测试覆盖预测返回的取消和提交、动画中途切换目标、输入焦点、已有内容刷新时滚动位置和主栏目切换过程中的不透明背景。
- 静态分析无错误，退出码 2。保留 `foundation/auth.dart` 第 226、569、938 行的 3 条 `unawaited_return_in_try_block` 警告和 85 条旧 API 弃用提示。统一认证与教务账号管理代码对照 2065 源码包逐字节一致。
- 经典版、纯 Material、交互玻璃各 11 组中文浅色布局，共 33 组通过。使用 Noto Sans SC，覆盖宽度 320 至 480 dp 和字号 1.0 至 2.0，受测短标签未报告截断或末行单字。自动检查不包括手动换行和超长文章。另在 412 × 892 dp 渲染三种外观的深浅色样例。
- Android Release 的 9 项 JVM 测试和 3 项 JavaScript 测试通过。三个 APK 的包名、版本、架构、v2 签名与 16 KiB 对齐均已核对。
- 离线画册含 43 个页面样例、256 张完整图像。切换目录、明暗对照、键盘、缩放和视频入口的脚本已通过。本地演示逐帧解码无报错，正常速度 2,862 帧，60 fps、47.7 秒。菜单局部 236 帧，30 fps、约 7.9 秒。动画只使用 Flutter 合成数据，未录入真实账号和手机界面。

### 配对手机

在 vivo V2454A 的预览版 2065 上，进入「我的培养方案 → 方案正文」，重复使用相同距离和时长的上滑。第 4 至第 6 次滑动后仍在「二、培养目标」附近，正文内容的屏幕位置相同，重新点「方案正文」仍然停住。列表中的段落原先各自持有可滚动的选字控件。新版本让列表统一处理竖向滚动，文字由一个选择区域管理。

覆盖安装 2066 前，已核对 2065 的应用 ID、签名和设备上安装包的 SHA-256。使用保留数据的同包更新。安装后从手机回读的版本和 arm64-v8a 文件散列与本地签名包一致，正式版未操作。

- 从首页进入「我的培养方案」。课程表和正文可用。在同一台手机、同一份方案中，从 (570, 1910) 滑到 (570, 690)，每次 385 毫秒，8 次均有前进，已越过 2065 的卡点。重复点选正文、在正文中刷新、切回课程总表后返回，三次检查的文本位置和段落都保持一致，反向拖动可回看。
- 继续回看时，出现相同的专业介绍、培养目标标题和长段落。逐段比对确认有相同的文字序列，滚动位置仍在前进。此包已修复无法滚动的问题，仍会展示这部分重复正文。
- 旧的计数与操作提示行已取消。左上角菜单选择「适合屏幕宽度」从 100% 变为 27%，双击恢复到 100%。返回首页并重新进入，课程表正常显示。手机离开方案页后停止操作，没有改动账号、系统设置或用户的编辑。
- 手机检查仅涵盖本机已有账号、查询、阅读、刷新、菜单缩放、双击和重开。双指焦点、最低比例、学校更改内容、持久缓存恢复、断网降级及切换账号通过受控测试验证，未对真机断网、清空进程或切换账号。未测整机帧率。

## 构建与复现

本次使用 Flutter 3.50.4、Android SDK 36、本机 JDK 和已锁定依赖。使用代码仓库重新生成内容时，先保存现有交付物。此工作区的 `dist` 可能指向 `.output/public`。本次只读另一份已生成的站点，未在当前目录重建网页。详见 [Android README](../../../README.md)。

对应源码压缩包包含 `mobile/assets/native.json` 及实际随包的 `mobile/android/app/src/main/assets/wiki-reader.zip`。使用已有离线内容时可直接编译。若要重建本次所用的离线站点，在解压源码的单独副本根目录执行 `git apply --check reader-site.patch`、`git apply reader-site.patch` 后按站点说明安装依赖和生成。补丁恢复 `7ea3009` 的页面与构建输入。原始解压目录保留本地的培养方案目录数据，在其中将 `WIKI_READER_SITE` 指向上述副本的 `.output/public` 后运行 `node mobile/scripts/build-native-data.mjs` 和 `python mobile/scripts/build-reader.py`。不指定这个变量时从当前站点的 `.output/public` 读取。网页上游来源差异与本机预览修改各自保存。

在 `mobile/` 运行以下命令。当前 Android Gradle 插件默认只创建 Debug 的单元测试任务。本地 Release 测试和对应的工作流步骤单独传入构建参数来启用 Release 测试。预览使用 `WIKI_ANDROID_PREVIEW`，勿与 `WIKI_UX_PREVIEW` 同时启用。

```powershell
flutter pub get --enforce-lockfile
dart analyze lib test tests/expressive_preview.dart tests/plan_gestures.dart tests/plan_parse.dart
flutter test --no-pub
flutter test --no-pub tests/plan_gestures.dart
dart --packages=.dart_tool/package_config.json tests/plan_parse.dart
node --test tests/geetest-verification.test.cjs
$env:WIKI_ANDROID_PREVIEW='true'
flutter build apk --no-pub --release --target-platform android-arm64,android-x64
flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
```

画册和无声视频使用 `tests/expressive_preview.dart` 的 Flutter 组件和合成样例，手机截图、真实课表、考试和成绩不进入演示。相邻两帧按 16667 微秒间隔推进，特写按每秒 30 帧播放。按 [上一版渲染说明](touch-home.md) 准备 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS` 与可选的 `WIKI_PREVIEW_EMOJI`，依次将 `WIKI_PREVIEW_LOOK` 设为 `classic`、`expressive` 和 `liquid`，将 `WIKI_PREVIEW_OUTPUT` 分别设为 `verification/dock-classic`、`verification/dock-plain`、`verification/dock`。仅在最后一次设置 `WIKI_PREVIEW_MOTION=true`。每次运行 `flutter test --no-pub tests/expressive_preview.dart`。另设 `WIKI_PREVIEW_AUDIT=true` 可检查实际字形的断行和截断。运行 `python scripts/build-expressive-preview.py --dock --ffmpeg <ffmpeg路径>` 生成画册和视频。带有本地体验分支提交时，交付脚本为 `python scripts/package-android.py --preview --reader-ref 7ea3009`。
