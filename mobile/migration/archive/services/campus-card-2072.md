# 一卡通界面与交互验证 · 安卓预览 2072

本地版本为 `0.6.34-campus-card.2`，包名为 `com.wustacm.wiki.preview`。手机使用 ARM64 分包，可覆盖相同签名的 2071。保留上一版交付物，正式应用、更新清单和服务端开关维持原状。

## 使用入口

从「首页 → 生活 → 一卡通」进入。学校账号有效时，核对脱敏学号，输入一卡通独立密码。「在本机记住密码」默认关闭。密码、验证码与学校身份的处理沿用 2071，接入范围见[首次预览](campus-card-2071.md)。网页或微信登录仍需服务端另行启用一卡通接口。

个人设置中的「使用旧版界面」切换经典样式。新版沿用 Material 3 Expressive，开启「液态玻璃」后可以在拖动开关和滑动分类时看到交互效果。高对比度、关闭动效、低性能模式或关闭对应区域的玻璃时使用常规控件。

## 设计和适配

- **直接复用**了 [WikiPageTitle、BlogPanel 和 WikiPress](../../../lib/blog_surface.dart)、[ExpressiveList 和 ExpressiveBadge](../../../lib/expressive.dart)、[开关与筛选栏](../../../lib/wiki_glass.dart) 和 [页面与展开动效](../../../lib/wiki_motion.dart)。从[首页工具](../../../lib/home_tools.dart)抽出共享网格和入口，保留首页的编辑、拖动、隐藏和排序逻辑。
- **必要适配**包括生活工具与单项配色的继承、分组列表在反色背景下的可读性、金额的排列、日期选择器标题和筛选框内标签。按钮采用 Material 本地化后的文字样式，列表和选项同步使用中文字体度量，修复切换经典界面时 Flutter 无法在两种文字样式之间过渡的问题。
- **一卡通页面**由[页面状态](../../../lib/campus_card/page.dart)、[登录及查询布局](../../../lib/campus_card/card_views.dart)和[账单、电量及筛选组件](../../../lib/campus_card/card_components.dart)组成。竖屏优先展示余额和六个入口，宽屏在空间足够时并排显示余额与宿舍电量。双倍字号减少工具列数，金额过长时换到下方右对齐。账户与交易类型按宽度并排或纵向显示。
- 「交易记录」「分类账单」「通知公告」「丢卡招领」「消费限额」「用水服务」均为查询入口。分类栏的充值和转账只筛选历史记录。挂失、改密、绑卡、支付、转账等办理页面均未接入。

## 验证记录

[实绘用例](../../../tests/campus_card_preview.dart)使用真实 Flutter 组件、中文字体、Material Icons 和合成学校响应。每个比例都覆盖经典、Material 3 Expressive、交互玻璃的深色和浅色。

| 布局 | 逻辑像素 | 文字倍率 | 额外设置 |
| --- | --- | --- | --- |
| 竖屏 | 390 × 844 | 1.0 | 默认 |
| 小屏 | 320 × 680 | 2.0 | 宽松间距 |
| 横屏 | 844 × 390 | 1.15 | 左右分栏 |
| 平板 | 1024 × 750 | 1.0 | 左右分栏 |
| 自定义 | 360 × 780 | 1.3 | 绿色主题、独立强调色、紧凑间距和自定义圆角 |

30 组实绘均通过。每组覆盖登录、总览、资料展开、交易记录、日期选择器、钱包菜单、月度统计、分类账单、跨年结果、跨年日历、通知列表、通知正文、消费限额、用水服务、丢卡招领和选房搜索，共 480 张图。检查了 Flutter 布局异常、可见文字截断和末行单字符，另对输入、筛选和跨年查询做实际点击验证。输出文件按界面、明暗、布局和页面命名。

[连续交互测试](../../../test/campus_card/appearance_test.dart)覆盖密码框焦点、玻璃开关按下与回弹、切换主题、横屏键盘下密码错误与重新提交、隐藏金额、搜房过程中旋转屏幕、账单筛选降级和自定义底色。测试确认切换样式不会重复请求，反色背景下抽查的文本与控件前景对比度至少为 4.5 比 1。

- 517 项 Flutter 应用测试通过，其中 43 项为一卡通专项测试。另行通过 Wiki v1 本机回环测试（预览工作区），使用本机 HTTP 路由、模拟授权和学校响应。
- Android Release 单元测试任务成功。Gradle 复用已有结果，7 份报告共 25 项测试，错误、失败、跳过均为零。
- 相关 Dart 静态分析无错误和警告，14 条 Material API 弃用提示。14 个改动的 Dart 文件格式检查通过。

本轮仅在本机验证，未安装到用户手机，也未向学校提交真实凭据或发布更新。实绘检查与测试中的玻璃交互状态不能验证手机 GPU 的折射效果、实际流畅度或真实账号登录。线上 Wiki 接口仍待单独开通。

## 安装包

ARM64 分包的版本码为 2072，文件为 `WUST-Wiki-0.6.34-campus-card.2-arm64-v8a.apk`，共 32,946,662 字节，SHA-256 为 `2601b683fc16478f64f8c386130fe4578c321712bd295e6a96bdbc465b0ebc53`。x86-64 分包版本码为 4072。双架构包版本码为 72，请使用对应架构的分包升级已有的分包安装。

三个包的签名与 2071 预览证书一致，包名、版本、ABI、ZIP 对齐、原生类和模型检查通过。预览版与正式版可并存。使用真实学校账号前，请先确认打开的是「武科大 Wiki 预览」。

## 本地复现

从 `mobile` 目录运行。实绘命令需要把 `WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS` 指向本机的中文字体与 Material Icons。生成的示例图保存在本机验证目录，安装包内不携带截图。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/campus-card-2072'
flutter test --no-pub
flutter test --no-pub tests/campus_card_preview.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
python scripts/package-android.py --card-preview
```
