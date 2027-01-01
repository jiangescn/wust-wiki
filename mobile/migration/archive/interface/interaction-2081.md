# 考试与钱包交互预览 2081

2026-12-27 · 0.6.34-campus-card.11 · `com.wustacm.wiki.preview`

## 试用路径

1. 在首页点「近两周考试」等考试标题进入「考试倒计时」。点摘要或下箭头仍在首页展开，点底部文字收起。倒计时页右上角可刷新当前学期和类别，下方保留时间待定和已开考的场次。教务返回学期和类别时可直接切换。长按考试文本可复制。
2. 从底栏进入钱包，或先拖过钱包再松开。恢复身份期间只保留同一个页面和延迟提示。余额就绪后先显示，电表及账单按各自的响应填入。返回已读的钱包继续使用原来的卡片、金额遮罩和滚动位置。
3. 在首页、钱包点右上角铅笔，拖动后可取消或保存。使用「经典翻页」时，编辑和退出恢复为原位弹动。其他页面继续遵循原设置。单独选择的渐变、滑动或关闭动画等偏好仍有效。

## 直接复用

- [学校考试接口](../../../lib/foundation/academic_queries.dart)、[共享同步与登录](../../../lib/academic.dart)和原有 15 分钟默认考试缓存。个人提醒仍保存在本机，游客可直接查看或编辑。手动刷新会主动查询，连续刷新合并到当前请求。
- [底栏页面容器](../../../lib/tab_deck.dart)、[文字动画](../../../lib/archive_motion.dart)、[编辑卡片和拖动](../../../lib/dashboard_edit.dart)与原有弹簧参数。继续使用一卡通已有的会话恢复、静默续期和输入保护逻辑。

## 必要适配

- [导航目录](../../../lib/navigation_catalog.dart)、[路由](../../../lib/native_pages.dart)与[首页](../../../lib/main.dart)只保留一个倒计时入口。`/study/exams` 转到 `/tools/countdown`。两个快捷方式都存在时保留第一次出现的位置，颜色优先用原倒计时设置。独立的考试安排界面已从[通用教务页](../../../lib/foundation_service_page.dart)移除。
- [倒计时](../../../lib/countdown.dart)显示原考试记录的周次、星期、节次、课程编号、地点和座位，宽屏沿用双列。只使用学校提供的筛选项。选其他学期或类别时独立保存当前页的结果，不覆盖首页。查询失败保留原记录，换账号清除筛选结果。个人提醒读取失败仍能查看教务考试。
- [钱包](../../../lib/campus_card/page.dart)移除未选中时的临时骨架和登录后额外的整页翻动。电表到达时只在[宿舍电费](../../../lib/campus_card/card_views.dart)内展开读数。普通一卡通详情及公告仍可单独切页。
- [首页编辑](../../../lib/home_editor.dart)和钱包编辑在[卡片切换](../../../lib/wiki_motion.dart)里单独处理翻页偏好，不改变全局转场设置。

## 自行实现

- [筛选数据模型](../../../lib/exam_schedule.dart)区分有效的空类别和无效的空学期。筛选成功后同时替换条件和记录。筛选结果只在发起查询的账号仍然有效时显示。
- [钱包逐帧回归](../../../test/campus_card/session_gate_test.dart)使用应用的底栏容器、合成的一卡通会话和双表响应。实绘对照中，切入后模拟延迟返回余额，等原文字显示完成再返回电表。修复前，电表返回后第一个 16 毫秒采样点的余额文字显示进度由 1 降至约 0.028，修复后保持 1，后续账单返回也保持 1。这项指标仅描述文字裁切进度，不等同于真机帧率。登录速度会影响出现顺序，已复现的闪烁由重复转场和文字重播引起。

## 验证范围

- 本地 Windows、Flutter 3.50.4。Flutter 全量测试 625 项，补充检查 3 项，Android 发布单元测试 25 项。Dart 分析无错误和警告，已有 117 条 SDK 弃用提示。22 个改动的 Dart 文件格式检查通过。
- [考试同步](../../../test/academic_sync_test.dart)验证旧链接、访客登录、重复点击、条件迁移、刷新失败、账号退出和个人提醒损坏。[倒计时排版](../../../test/countdown_test.dart)验证右对齐和座位号完整性。使用合成数据实绘深色 390、经典浅色 320 放大 1.35 倍、横屏 1180 三种逻辑宽度，另有双倍字号与横屏测试。
- [首页编辑](../../../test/home_editor_test.dart)验证原位过渡、快速取消、从首页进入倒计时和返回后的展开状态。[钱包编辑](../../../test/campus_card/wallet_editor_test.dart)验证保存、取消、单独卡片转场设置和关闭动画。首页重复展开的四场样本首次构建 21 个文字组件，重开构建 0 个。
- ARM64 2081、x86_64 4081 和通用版 81 的包名、版本、签名和 16 KB 对齐均已核对。签名与 2080 一致。ARM64 的 SHA-256 为 `e702138f5adea9c6a51f722d9121950c372cd8ef73256e51923ed11120887f53`。
- 本次交互复核使用合成会话与本地数据。没有使用真实账号在线查询考试或账单，没有发布或更新正式版。

## 本地复核

在 mobile 目录用项目现有的 Flutter 和 Android 工具链运行。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
flutter test --no-pub --concurrency=5
flutter test --no-pub tests/surface_probe.dart tests/plan_gestures.dart
dart analyze lib test tests
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
