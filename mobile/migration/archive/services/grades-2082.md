# 个人成绩图表与应用内下载预览 2082

2026-12-28 · 0.6.35-grades.1 · `com.wustacm.wiki.preview`

## 试用

1. 打开「成绩查询」，在右上角刷新按钮左侧点柱状图。列表仍按所选学期和搜索词显示，图表统计全部学期，返回后保留原有筛选。
2. 在「图表统计」查看平均学分绩点和平均成绩，两个数字下方各有实际参与计算的门数和学分。点绩点分布的扇区、图例、学期柱或学年柱，可以核对相应的课程与分数。学期较多时，可横向滚动柱形图。右上角可以查看统计说明。
3. 正式版更新清单保留在 [download.wust.club](https://download.wust.club/wiki/latest.json)。新下载器优先使用 [CNB 安卓发行附件](https://cnb.cool/wust-wiki/android/-/releases)。现有 0.6.35 通过原线路升级到包含新下载器的正式版，之后才优先使用 CNB。独立预览版继续隔离正式更新。详见[分发流程](../../cnb-release.md)。

## 直接复用

- [教务查询](../../../lib/academic.dart)已经加载的成绩。打开统计页使用本次结果，不额外登录、不请求教务或上传成绩，不写入新的个人数据缓存。
- [成绩卡片](../../../lib/grade_course_summary.dart)、页面转场、底部抽屉、卡片着色和横屏分栏。手机单列，横屏在可用宽度和字号允许时分为两栏。沿用「成绩查询」的强调色与底色。
- 原版 [Android 安装校验](../../../android/app/src/main/java/com/wustacm/wiki/WikiUpdateInstaller.java)继续核对签名、包名和版本码。

## 必要适配

- 将[绩点计算器](../../../lib/grade_selection.dart)的课程编号分组、补重选择和按学分加权计算提取至[共用逻辑](../../../lib/grade_statistics.dart)。同编号采用默认选中的最新记录，无法判定的冲突记录暂不计入，未提供编号的记录各自独立。个人图表独立于原来的课程历史平均分查询。
- 从[消费看板](../../../lib/campus_card/report_charts.dart)提取[环图](../../../lib/distribution_ring.dart)的绘制、点选和颜色规则。钱包仍按金额计算，成绩改用课程门数。
- [版本判断](../../../lib/app_update.dart)保留旧清单中的版本地址。只有正式应用匹配固定域名、版本和架构的 APK 才使用 CNB。下载器不带发布凭证，只接受从指定发行路径到 `asset.cnb.cool` 附件的一次 HTTPS 302。文件名、版本码、大小与哈希仍由原清单确定。

## 自行实现

- [个人图表统计](../../../lib/grade_statistics_page.dart)将绩点和百分制数字成绩分别按有效学分加权至三位小数。零分和零绩点有效，等级成绩不换算分数。学年绩点按当年课程重新加权。年级标签从成绩中的最早学年推算，明细显示实际学年。未知学期的有效绩点计入总览和分布。
- [下载传输](../../../lib/update_transport.dart)在续传时重新获取临时地址，核对范围和返回大小。附件缺失、跳转异常或断流自动改用 R2。摘要不一致的文件清除后重下，用户主动暂停不会触发换源。

## 本次验证

- Windows 和 Flutter 3.50.4。Flutter 全量 653 项通过，另有 3 项首页、培养方案与一卡通用例、6 项成绩实绘和 25 项 Android 单元测试通过。13 个 Dart 文件格式检查通过。全工程静态分析无错误和警告，有 121 条 SDK 弃用提示。
- [统计与交互](../../../test/grade_statistics_test.dart)覆盖补考、重修、冲突、零值、等级成绩、未知学期、空数据、筛选恢复和长时间序列。使用[合成成绩](../../../tests/grade_statistics_preview.dart)检查经典、表现力和液态主题，深浅色、320 宽双倍字号及横屏分栏。未使用真实学生账号，未在手机安装。
- [更新器回归](../../../test/app_update_test.dart)和 [CNB 模拟故障](../../../test/app_update_cnb_test.dart)共 26 项通过，包含无效域名与协议、重复跳转、续传范围、损坏片段、两条线路都损坏、取消及安装交接。
- [实网程序](../../../tests/update_cnb_live.dart)模拟已安装版本和安卓平台通道，使用实际 Dart 更新器请求公开 0.6.35。ARM64 完整下载 33,085,862 字节，x86_64 在 530,564 字节处暂停，重开后续传至 34,674,871 字节。两份文件均经 CNB 校验成功。模拟 CNB 不可用后，两份已下载文件均由公开 R2 补齐最后 262,144 字节，SHA-256 再次匹配，当前版本不会重复提示。未调用系统安装器。
- ARM64 2082、x86_64 4082、通用版 82 的包名、证书、16 KiB ZIP 对齐均已核对，v2 签名与预览版 2081 一致。每份包含与 0.6.35 相同的 863 项离线阅读资源。ARM64 共 33,146,554 字节，SHA-256 为 `87151b7fe008dcb72541572e41b88a6ddeddb0be63e35f326d3de9dae44a645e`。本次未更改线上清单、短链或正式版本。

## 本地复核

在 mobile 目录执行。实绘脚本读取 `WIKI_PREVIEW_OUTPUT`、`WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS`，分别指向截图目录、中文字体和 Material Icons。实网程序需能访问两个公开下载源。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
dart analyze lib test tests
flutter test --no-pub --concurrency=5
flutter test --no-pub tests/surface_probe.dart tests/plan_gestures.dart tests/campus_card_api.dart
flutter test --no-pub tests/grade_statistics_preview.dart
flutter test --no-pub tests/update_cnb_live.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --grades-preview
```
