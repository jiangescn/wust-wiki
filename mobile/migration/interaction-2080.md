# 首页考试和钱包预览 2080

2026-12-27 · 0.6.34-campus-card.10 · Android 预览版 `com.wustacm.wiki.preview`

## 首页考试

- 点考试摘要或右侧下箭头。整行是点击区域，按压反馈仅出现在箭头周围。展开时箭头隐藏，首场倒计时向右移动 20 个逻辑像素，日期、时间和其他倒计时对齐到卡片内容的右侧。
- 明细从上向下展开。开合不使用翻页和横向文字动画。点第一场不会收回，单场和多场都通过底部「收起考试安排」收起。再次展开保留已挂载的明细，新资料和筛选仍会更新。
- 用户补充确认第一行灰色高亮影响阅读。这一版保留既有倒计时算法。天数按剩余整天计算，不满一天时显示小时或分钟。考试时刻、地点、筛选逻辑与教务接口均未改动。全局默认仍为经典翻页。

## 钱包消费看板

- 选择周报、月报、年报或切换日期时，能从同一会话的完整账单获得数据就直接切换。需要查询时保留上一份完整报表及其日期，收到新一期的完整数据后同时替换日期和金额。连续点「上一期」按最近一次选择递进。
- 钱包不显示顶部加载条。等待换期时不会先清空图表或插入转圈指示。等待超过 900 毫秒后，在笔数处提示正在读取的目标区间。首次载入还没有报表时，在报表区域显示等待文字。失败会显示相应提示，账号变化时清空已读数据。
- 自动补齐对比数据时，缺少的柱保留占位，读完再填入。不会在图表和排行之间临时插入按钮或加载提示。仍需手动读取的对比可以点「加载对比」。

## 源码与复用

**直接复用** 现有表格模型、报告缓存、`ArchiveMotionScope`、`_SwapStack` 的高度插值和 Flutter 的动画控制器。延续减弱动态效果、关闭动画和用户设置速度。

**必要适配** [首页考试](../lib/home_agenda.dart)、[考试明细](../lib/countdown.dart)与[卡片动效](../lib/wiki_motion.dart)隔离展开交互和整页转场。[一卡通页面](../lib/campus_card/page.dart)和[对比图](../lib/campus_card/report_charts.dart)移除报表重复等待反馈。[延迟提示](../lib/delayed_loading.dart)允许单独指定延迟，其他页面原有默认 500 毫秒保留。

**自行实现** 在原有卡片布局中按展开进度裁切明细，单独移动首场倒计时。[报表视图](../lib/campus_card/report_view.dart)区分正在申请和当前展示的日期，仅保留缓存中仍有效的同一份数据，不跨账号持有旧金额。

## 验证边界

- Windows，Flutter 3.50.4。全量测试 619 项、补充检查 3 项、Android 发布单元测试 25 项全部通过。Dart 分析无错误和警告，保留已有的 117 条 SDK 弃用提示。
- 使用模拟数据检查单场和多场、320 逻辑像素宽度、正常与双倍字号、第一行误触、底部收回及重复展开。[考试交互](../test/countdown_test.dart)和[首页编辑](../test/home_editor_test.dart)包含这些场景。[组件探针](../tests/surface_probe.dart)的 4 场样本首次展开记录到 21 次 Text 构建，重开为 0 次。构建次数不表示真机帧率。
- [钱包回归](../test/campus_card/wallet_test.dart)在经典、Material 3 Expressive 和交互玻璃三套界面核查周月切换、慢请求、保留滚动与相邻卡片。另测首次查询未完成时连续切周月，自动补齐对比前后排行位置不变。实绘抽查深色考试开合中间帧和钱包等待 650、1050 毫秒时的图表。
- ARM64、x86_64、双架构通用包的版本号分别为 2080、4080、80，均通过 Android 签名校验与 16 KB 对齐检查。ARM64 文件 SHA-256 为 `9b0e91c6722d75e76bc10bdd9effe3e355ac01b52088538e71176981e21da445`。
- V2454A 已从 2079 覆盖安装到 2080 并打开。应用 ID 与首次安装时间保持不变，手机安装文件与交付包校验值相同。真机只核对了安装和启动，交互测试使用本地模拟数据。未操作真实账单和考试，未改动正式版。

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
