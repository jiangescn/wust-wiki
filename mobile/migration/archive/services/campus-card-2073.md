# 一卡通消费看板 · 安卓预览 2073

本地预览版本为 `0.6.34-campus-card.3`，包名为 `com.wustacm.wiki.preview`。使用现有一卡通登录，保持只读。上一版 [2072](campus-card-2072.md) 已装到测试手机。本次保留旧包、正式版、服务端开关与线上更新清单。

## 在手机上查看

从「首页 → 生活 → 一卡通」进入，点余额旁的「消费看板」。原来六个查询入口保持原位，底栏已加入一卡通的用户也可从底栏进入。

- 默认看本月支出。选周报、月报、年报或自定义，点日期可以选取区间。左右箭头切换到相邻期。周一为每周第一天，当前自然周期统计到今天。自定义按相同天数前后移动。
- 「支出」「收入」复用同一份账单。看板显示合计、笔数、日均与趋势，点按或横向拖动曲线读数。右上角的眼睛和余额卡共用显示状态，隐藏金额时也隐藏图表金额、纵轴金额刻度、单笔金额与读屏金额。日期、笔数和比例保留。
- 环图可以在交易类型和商户之间切换。点色块或图例查看该组金额并筛选单笔排行，再点一次或点排行旁的清除按钮恢复全部。超过六组时展示金额最大的五组，其余合并为一组。
- 对比图展示当前期与此前四期，点柱子可回查该期。短周期靠近对比区域时按需加载。年报和超过 31 天的自定义范围点「加载对比」再查历史。短横线表示尚未取得该期账单，零金额单独显示。当前期可能尚未结束，往期为完整周期。
- 单笔排行按金额从大到小排列，同额优先显示时间较晚的交易。默认显示五笔，点「查看更多」继续展开。

## 统计口径与实现

**直接复用** [分类账单](../../../lib/campus_card/details.dart) 的本机学校 H5 与 Wiki v1 两条查询路径。统一使用全部类型 `-1`，每页 20 行，从第 0 页开始。账单和交易记录有重叠，看板只用分类账单一个来源，未合并金额单位、时间与粒度不同的其他统计接口。本机查询见[查询客户端](../../../lib/campus_card/client.dart)。

**必要适配** [一卡通首页](../../../lib/campus_card/card_views.dart)增加看板入口，[原账单筛选](../../../lib/campus_card/card_components.dart)抽出可共用的分段控件。[看板页面](../../../lib/campus_card/report_view.dart)沿用工具配色、列表底色、动态字号与动效偏好。横屏或平板空间充足时并排显示。折线直接使用 `prism_ui` 的 `monotonePath` 与 `chartStroke`，逐个保留原始汇总值。分段控件复用应用的液态玻璃交互，大字号和经典界面使用原有 Material 控件。

**自行实现** [统计与分页](../../../lib/campus_card/report.dart)、[界面请求切换](../../../lib/campus_card/report_actions.dart)、[看板图表与触摸选点](../../../lib/campus_card/report_charts.dart)。未新增运行时依赖或服务端接口。

- 学校返回的 `txamt` 为分，Wiki 返回的 `amount` 为元。沿用各自的账单解析，再使用整数分求和。负值取绝对值计入支出，正值含充值、补助等计入收入，零值不计笔数。日均分母是所选区间已过的自然日数，包含零交易日。分类使用 `txname` 和 `mername`，缺失项分别归入「未分类」「未知商户」。同商户同金额的合法重复交易保留。
- 周报和月报按日显示。年报按月，自定义区间不超过 31 天按日、32 至 91 天从首日开始每七天汇总，更长的区间按自然月汇总。边界只统计所选日期，日期均包含首尾。
- 全部分页通过检查后才展示该期结果。页数变化、异常空页、读数精度或日期异常均中止本期统计。刷新失败会保留已有的完整结果并显示提示。历史对比失败可单独重试。请求串行执行，切换日期、返回或切换身份后停止旧请求的后续翻页并丢弃迟到结果。
- 完整结果仅保留在当前一卡通页面的内存中，最多八个起止日期组合。重新打开看板刷新本月，刷新一卡通总览、退出登录或切换学校账号时清空。账单没有新增落盘副本，未增加后台订阅、转账、改密或挂失办理功能。

## 本机验证

[统计用例](../../../test/campus_card/report_test.dart)覆盖金额换算、相同扣款、分页中断、异常日期、跨年、闰年和零值。[交互用例](../../../test/campus_card/report_page_test.dart)覆盖手势选点、类型和商户切换、排行联动、切换周期、日历、迟到请求、账号切换、金额遮罩、空状态与失败重试。

Wiki v1 本机回环测试（预览工作区）走真实客户端、项目 HTTP 路由和会话存储，学校响应使用模拟数据。看板读取两页共 21 行，核对 20 笔支出共 24.60 元，一笔充值 100.00 元，以及交易类型和商户。测试没有登录用户真实账号。

[实绘回归](../../../tests/campus_card_preview.dart)覆盖经典、Material 3 Expressive 和交互玻璃三种样式，明暗两种主题，五种布局。包括 390×844 竖屏、320×680 双倍字号、844×390 横屏、1024×750 平板和 360×780 自定义颜色与字号。30 组各 24 个状态，共 720 张模拟数据实绘，含 240 张看板状态图。检查可见文字的截断、末行单字符和 Flutter 布局异常。

- 529 项 Flutter 应用测试通过，含 12 项新增看板测试。上述回环与实绘另行运行。
- 相关 Dart 分析无错误、警告，12 条 Material API 弃用提示。14 个相关 Dart 文件格式检查通过。
- Android Release 单元测试任务成功，Gradle 复用已有测试结果。7 份报告共 25 项测试，失败、错误和跳过均为零。

本轮未上传学校凭据、安装到手机或发布更新。真实账号流水的日期与正负号、学校接口历史可查范围和速度、手机 GPU 的玻璃折射与实机流畅度仍需在手机上确认。网页和微信登录路径仍依赖原有 Wiki 一卡通接口的开放状态。

## 本地安装包

ARM64 分包为 `WUST-Wiki-0.6.34-campus-card.3-arm64-v8a.apk`，版本码 2073，32,991,546 字节。SHA-256 为 `13638e26c69a08984a5edccdc6d684dedfabbba1c92bee4adfa0fb86ea64d307`。与手机 2072 原包逐一验证签名，两个证书指纹一致。可以用该 ARM64 包覆盖同签名的 2072 预览版。

x86-64 分包版本码 4073，双架构包版本码 73。更新已有分包请使用对应架构的分包。三份 APK 均通过签名、包名、版本、架构、16 KB 对齐、原生类与资源清单检查。

## 本地复现


从 `mobile` 目录运行。实绘命令需要把 `WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS` 指向本机的中文字体与 Material Icons。生成的示例图保存在本机验证目录，安装包内不携带截图。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/campus-card-2073'
flutter test --no-pub
flutter test --no-pub tests/campus_card_preview.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
