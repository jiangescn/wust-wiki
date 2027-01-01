# 武科大 Wiki 0.6.32-m3e-dock 安卓预览

## 安装与范围

本地预览使用应用 ID `com.wustacm.wiki.preview`，启动器名称为「武科大 Wiki 预览」。通用、arm64-v8a、x86_64 的版本码分别是 65、2065、4065。同架构的 0.6.23-m3e-touch 或预览版 2063、2064 可覆盖更新，已有设置和账号继续使用预览包自己的应用数据。预览包使用本机调试签名，关闭正式更新检查。正式版 `com.wustacm.wiki` 与体验包 `com.wustacm.wiki.ux` 保持独立。未发布正式更新。

当前工作目录的原安卓版本为 0.6.23+51。此预览在保留本地界面改动的同时，合入正式 0.6.32+60 和后续体验分支 `codex/ux-0.6.32` 至 `7ea3009` 的移动端变更。原生桥保留洗衣关注、设备清单、首页编辑与样式存储。可参阅 [0.6.32 体验分支历史记录](../services/ux-0.6.32.md) 与 [上一预览版说明](touch-home.md)。两份旧记录的测试结果仅适用于旧包。

## 使用

- 在「个人 → 设置」切换「使用旧版界面」或「液态玻璃」。经典、纯 Material 3 Expressive 和交互玻璃共用应用数据。减少动画、高对比度、低性能或关闭动效时使用简化控件。
- 在「个人 → 设置 → 配色与样式」选主题、分区、布局或底栏。上方示例使用当前草稿，可以单独预览明暗。分区中的考试卡片直接显示考试时间与倒计时。改强调色时，默认底色保持不变。选「淡化强调色」和「跟随强调色」可显式联动。自选底色和强调色分别继承分组设置。文字与图标遇到低对比色会调整明度。
- 底栏可在四个主栏目和 17 个快捷功能之间组合，支持添加、点按替换、删除和拖动排序。保留 1 至 5 个自选项，隐藏主栏目时自动补上「切换」。隐藏首页或个人后仍能回到编辑入口。编辑器中的底栏可试点，点右上角「完成」才会保存。
- 首页右上角进入编辑。工具和板块用把手排序，眼睛控制显示。老版本置顶的工具自动排到对应分组前面，保存后可与其余工具混排。考试可按一周、两周、30 天、自定天数或手选科目显示。首页先显示最近一场和场次数，点开查看其余考试。原课程成绩统计入口改为「平均分」，仍可用原名搜索。洗衣机保留楼栋查询、关注、设备列表、订单和账号入口。
- 点课表右上角的三个点，菜单从原位展开。点外部或按返回键，菜单缩回原位。也可以按住三个点，滑到操作后松开，滑出菜单松开取消。玻璃开关可以拖动，切换样式时保留原设置页面。取消拖动不会提交。移除了悬浮底栏外层手绘描边，玻璃折射本身仍可能出现高光。
- 培养方案先显示「我的培养方案」。右上角可查「所有培养方案」。课程设置总表可按名称或编号搜索并按学期过滤。左右拖动看各列，上下拖动看课程，表头和课程名固定。双指缩放或点减号、加号可在 70% 到 180% 间调整。拖动表头分隔柄单独调列宽。双击分隔柄恢复列宽，点百分比恢复比例和列宽。初始列宽在常规手机上约占 31%。点行查看完整记录。点「方案正文」阅读段落和其他表格，返回总表时保留滚动位置和缩放。表格尺寸仅在本次打开期间保留。
- 课程列不会因缩放重写教务原始记录。连续的多学期在表中压缩为区间，行详情保留原值。合并单元格形成的小计行只显示一个标签，不计入课程数，不参与筛选。附表缺失的勾号位置不做推断。

## 实现来源

- **直接复用** [liquid_glass_widgets 1.33.0](https://github.com/sdegenaar/liquid_glass_widgets) 的底栏、分段选择器和开关。课表菜单依赖 [prism_ui 0.2.0](https://pub.dev/packages/prism_ui/versions/0.2.0) 的 ElasticPress、GlyphIcon、goo、LiquidGlassHost、LiquidGlassPane 和配套着色器。复用 [Motor 2.0.0](https://pub.dev/packages/motor/versions/2.0.0) 和应用已有动画。培养方案用 Flutter 团队的 [two_dimensional_scrollables 0.5.6](https://pub.dev/packages/two_dimensional_scrollables/versions/0.5.6) 的 TableView 管理可见单元格、固定行列和双向滚动。许可证随包位于 `mobile/licenses/`。
- **必要适配** 参考 [FlClash](https://github.com/concord-net/FlClash) 的工具编辑和导航交互，沿用项目已有的 [prism_ui](https://github.com/chen08209/prism_ui) 按压拉伸适配。对接返回键、点击取消、系统减少动画和样式切换。沿用 0.6.32 的登录、同步、洗衣和成绩统计业务，保留阅读器首帧握手、短请求延迟显示加载提示、页面与课表状态恢复。
- **自行实现** 底栏配置和旧偏好迁移、颜色通道与真实组件预览、分组工具拖动、中文断行修整、总表字段识别和缩放列宽控制。相关源码在 `lib/navigation_catalog.dart`、`lib/dock_editor.dart`、`lib/wiki_dock.dart`、`lib/wiki_glass.dart`、`lib/week_menu.dart`、`lib/wiki_design.dart`、`lib/style_example.dart`、`lib/home_layout.dart`、`lib/home_tools.dart`、`lib/foundation/academic_parsers.dart`、`lib/training_plan.dart`、`lib/training_plan_view.dart` 和 `lib/plan_grid.dart`。

## 培养方案查询修复（预览版 2065）

在 2064 的「我的培养方案」真机复现了「培养方案列名重复或空白」。应用已收到学校页面。修复 Word 导出的标签空格后，原本隐藏的 `#dataList table#mxh` 可能重新被识别。旧式分支只读第一层表头，遇到「学时分类」横跨多列就会把展开后的同名格当成错误。

- 两条路径共用 `lib/foundation/plan_table.dart` 解析表头。固定表头跨行时读完各级标题，学时子列分别显示。空标题按源位置编号，同名附加列保留并加序号。只有完整表格展示合计行，筛选和课程计数不计合计行。
- 对带外层布局表的 Word 导出，`lib/foundation/academic_parsers.dart` 识别修复出的课程表，并继续按文档读取段落、附表和课程。原有的越界、重叠、嵌套和结构检查仍保留。旧式课程列表沿用学分数值校验。
- 两份独立的合成样例在 2064 代码上都复现相同报错。修复后检查了课程、两列学时、两列备注、空表头、合计行、课程名和学期筛选，以及附表中空白格和勾号的位置。没有保存用户教务页面或凭据作为测试数据。

## 课表菜单的来源与适配

所选示例使用的是 [FlClash 的菜单装配](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/ui/scaffold/scaffold_actions.dart#L256)。示例通过独立的 Flutter 测试载入 FlClash 的工具栏按钮和 prism_ui，替换为四条课表测试数据。示例仅包含这段交互。对比了 [prism_ui 固定提交](https://github.com/chen08209/prism_ui/tree/9e728349ffc6c33b910be5fe602f8060d8cdc590)、生成示例的源码与 pub.dev 0.2.0 压缩包。发布包的库、着色器和依赖清单与固定提交一致。原始 `popup.dart` 的 SHA-256 是 `1dc749a0a1d93e8a6c52a68b1d06761755630c8c48a159588bac6df7d4a092dc`。

- `lib/week_menu.dart` 将课表操作接入 FlClash 的 ElasticPress、PopupAnchor、IconButton 和 PopupMenu 组合。沿用教务操作、权限状态和确认对话框，菜单收回后才执行所选动作。经典、纯 Material、减少动画和高对比度使用现有系统菜单。
- `lib/third_party/prism_popup.dart` 是 [上游 popup.dart](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/popup.dart) 的 GPL-3.0 运行副本。上游把 12 dp 毛玻璃和边缘高光写在菜单内部，未提供对应的公开样式参数。本地只在项目源码内适配，依赖缓存保持原样。保留控件快照交接、单一水滴轮廓、450 毫秒展开、500 毫秒回弹收拢、按压和拖选。按下时由原组件的形变幅度驱动折射。三个点交接时保持清晰，菜单文字保留上游短暂的虚实过渡，背景模糊、雾化和轮廓线关闭。停稳后只画纯色，不保留背景快照。
- 在菜单展开前几帧连点时，第二次点击只收回菜单。收回途中再点原按钮，当前动画落地后重新打开。拖出松开、系统取消指针、按住时返回不会选中项目。已选中操作的收回阶段不再次执行或重新弹出。
- `-menu.mp4` 以半速播放点按、收起、滑动选择，`-motion.mp4` 为正常速度的完整操作。离线画册在「底栏与交互 → 课表菜单」可点「菜单慢放」，其他页点「播放动效」。画面来自 Flutter 测试渲染。物理设备上的实时着色器折射、帧率和触感需单独验证。

## 回归与限制

### 开合过程

比较 FlClash 的按钮和本项目的 `WeekMenu`。两者在 360 × 520 逻辑像素、同一字体、相同示例与手势下按 60 帧每秒采样，从点下到收回各取 70 帧。两边按钮都位于 (296, 36) 至 (344, 84)，展开后面板都位于 (167, 28) 至 (344, 220)。最后一段水滴回弹时，原组件保留玻璃圆片至交接结束。这里让镜片跟随水滴逐步消退，回到平面的三个点。

早期适配把玻璃延迟淡入了 100 毫秒，浅色场景中旧图标淡出时水滴还不够明显。现已恢复 Prism 图标按钮起始帧的原版镜片和着色，关闭模糊、边缘高光和细线。三个点保持清晰并跟随原弹簧逐渐交给第一行内容，结束时回到同一位置。测试使用真实渲染的 RGBA 像素，逐帧检查图形与背景的色差，并用总色差检查相邻帧是否突跳。参考蓝色和应用浅色、深色各检查 70 次，均未出现前景消失的帧。实际 Android 硬件上可能出现的丢帧无法由这组数据判断。

### 本机构建和检查

- Flutter 3.50.4、Dart 3.14.4。使用独立 SDK 目录，保留原有 Flutter 环境。锁文件强制校验通过。使用原版 `prism_ui 0.2.0` 运行上游弹出菜单测试，81 项通过。
- 课表菜单与玻璃控件 35 项通过。覆盖首帧交接、短按、按住滑选、滑出取消、指针取消、连续开合、键盘、无障碍操作、返回键、权限差异、减少动画及高对比度。校验稳定状态不保留背景捕获，并验证在按下菜单时仅由一块玻璃负责形变。
- 应用 Flutter 测试 386 项通过，包含上述 35 项。培养方案、教务解析与查询、业务页面共 41 项通过。三种风格都使用同一套业务入口。Android JVM 的 Debug、Release 各 9 项通过，覆盖刷新率策略、离线资源读取和编码。JavaScript 校验页面 3 项测试通过。
- 通用、arm64-v8a、x86_64 三个 APK 用 Android 工具核对包名、版本号、签名、16 KiB 对齐和原生架构。签名与对应架构的旧预览包相同。确认三包不含 Swift 负载。
- 经典、纯 Material、交互玻璃各 11 组浅色样例，宽度 320 至 480 dp，字号缩放 1.0 至 2.0。使用 Noto Sans SC 实际中文字形，33 组均通过。抽查短标签截断与末行单字，受控样例未报告 `CLIP` 或 `WRAP`。手动输入了换行符的段落和超长文本不在这项自动判断内。深、浅色另各使用 412 × 892 dp 渲染画册。
- 离线画册包含 43 个页面样例、256 张 824 × 1784 图像。经典版没有系统配色示例。录制使用测试数据，应用投影按正常渲染方式绘制。全程 2832 帧，60 帧每秒，47.2 秒。课表菜单特写 236 帧，以 30 帧每秒半速播放约 7.9 秒。视频经 FFmpeg 逐帧解码检查，画册另核对目录、前后页、明暗、旧版对照、放大、键盘和视频入口切换。
- `dart analyze lib test tests/expressive_preview.dart` 未达到零警告，退出码 2。没有错误。认证代码 `lib/foundation/auth.dart` 原有 3 处 `unawaited_return_in_try_block` 警告，涉及错误处理和会话写入，保持原语义。Flutter 新增 82 条 Material、Cupertino 和本地化旧入口弃用提示，保留与当前控件依赖一致的 Flutter SDK 类型。未屏蔽诊断。详见 [Flutter 独立组件包迁移说明](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)。安卓构建还提示 `PdfActivity.java` 使用过时的 API，并提醒 Flutter 当前模板使用的 `android.newDsl=false` 选项已弃用。
- 网页侧的内容检查、XUPT 来源检查、类型检查与阅读器目录测试通过。实际为 Node 26.14，项目声明为 Node 24。没有重建本目录中的 `dist`，也没有发布网页、正式版 APK 或远端更新。

### 手机

配对的 vivo V2454A 预览包从 2063 覆盖更新到 2064，再从 2064 更新到 2065。安装前确认旧包校验值与已验证包相同，安装后从设备取回预览版的实际文件散列，确认与各自的 arm64-v8a 安装包一致。保留数据，正式应用不参与。实机为深色主题。

- 首页原有课程和个性化设置可见。长课名分成两行，最后一行保留多个字。当天课程和倒计时可以共存。快捷入口可读到「平均分」。
- 在 2064 上对同一次 4 秒录屏解码了 301 帧，可辨认两次展开和两次收回。点按后三个点处出现一块连续变形的镜片。菜单展开后为平面，点击外部收回，最后圆片逐步消失，三个点回到原位置。此观察限于所测设备和交互，未做硬件帧率统计。真机操作过程中页面切回首页，后续滑选、键盘和返回键由 Flutter 测试核对。录屏与界面检查材料仅在本机使用。
- 2064 已复现个人培养方案报错。覆盖安装 2065 后通过首页重新查询，实际课程总表与正文均可打开。确认缩小一档时固定列同步变窄，横滑可以看到讲课、实验、上机和课外实践各列，并恢复起始列和原比例。附表和勾号的位置由合成样例核对，手机上只抽查了部分正文，未逐表核对。
- 此前在 2063 上检查了个人页面、已存在的方案数据、总表双向滚动、详情和正文切回。2064 的新增缩放、列宽与菜单行为另用 Flutter 组件测试覆盖。未对生产账号的登录成功率和线上洗衣设备进行新一轮验收。

## 构建与复现

本次使用 Flutter 3.50.4、Android SDK 36、本机 JDK 和已锁定依赖。使用代码仓库重新生成内容时，先保存现有交付物。此工作区的 `dist` 可能指向 `.output/public`。本次只读另一份已生成的站点，未在当前目录重建网页。详见 [Android README](../../../README.md)。

对应源码压缩包包含 `mobile/assets/native.json` 及实际随包的 `mobile/android/app/src/main/assets/wiki-reader.zip`。使用已有离线内容时可直接编译。若要重建本次所用的离线站点，在解压源码的单独副本根目录执行 `git apply --check reader-site.patch`、`git apply reader-site.patch` 后按站点说明安装依赖和生成。补丁恢复 `7ea3009` 的页面与构建输入。原始解压目录保留本地的培养方案目录数据，在其中将 `WIKI_READER_SITE` 指向上述副本的 `.output/public` 后运行 `node mobile/scripts/build-native-data.mjs` 和 `python mobile/scripts/build-reader.py`。不指定这个变量时从当前站点的 `.output/public` 读取。网页上游来源差异与本机预览修改各自保存。

在 `mobile/` 运行以下命令。当前 Android Gradle 插件默认只创建 Debug 的单元测试任务。本地 Release 测试和对应的工作流步骤单独传入构建参数来启用 Release 测试。预览使用 `WIKI_ANDROID_PREVIEW`，勿与 `WIKI_UX_PREVIEW` 同时启用。

```powershell
flutter pub get --enforce-lockfile
dart analyze lib test tests/expressive_preview.dart
flutter test --no-pub
node --test tests/geetest-verification.test.cjs
$env:WIKI_ANDROID_PREVIEW='true'
flutter build apk --no-pub --release --target-platform android-arm64,android-x64
flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
```

画册和无声视频使用 `tests/expressive_preview.dart` 的 Flutter 组件和合成样例，手机截图、真实课表、考试和成绩不进入演示。相邻两帧按 16667 微秒间隔推进，特写按每秒 30 帧播放。按 [上一版渲染说明](touch-home.md) 准备 `WIKI_PREVIEW_FONT`、`WIKI_PREVIEW_ICONS` 与可选的 `WIKI_PREVIEW_EMOJI`，依次将 `WIKI_PREVIEW_LOOK` 设为 `classic`、`expressive` 和 `liquid`，将 `WIKI_PREVIEW_OUTPUT` 分别设为 `verification/dock-classic`、`verification/dock-plain`、`verification/dock`。仅在最后一次设置 `WIKI_PREVIEW_MOTION=true`。每次运行 `flutter test --no-pub tests/expressive_preview.dart`。另设 `WIKI_PREVIEW_AUDIT=true` 可检查实际字形的断行和截断。运行 `python scripts/build-expressive-preview.py --dock --ffmpeg <ffmpeg路径>` 生成画册和视频。带有本地体验分支提交时，交付脚本为 `python scripts/package-android.py --preview --reader-ref 7ea3009`。
