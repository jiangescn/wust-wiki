# 钱包编辑与一卡通会话恢复 · 预览 2075

本地预览为 `0.6.34-campus-card.5`，包名为 `com.wustacm.wiki.preview`。保留[上一版](campus-card-2074.md)的双表、计费和登录约定，不更改正式版、在线更新清单或学校数据。

## 使用

- 点「钱包」右上角的铅笔。拖动左侧手柄调整顺序，点眼睛显示或隐藏整个板块。调色盘可分别调整强调色和底色。点「完成」保存，点关闭或按系统返回取消。全部隐藏时仍可从同一入口恢复。
- 余额可以切换图标和子账户余额，默认隐藏子账户。右上角的金额遮罩同时作用于各账户、电费和账单。电费可以隐藏宿舍地址。消费看板可以选择收支趋势、分类构成、各期对比和单笔排行。关掉趋势图仍显示收支合计。
- 钱包和一卡通的宿舍地址按一行显示。省去重复的校区和楼层，空间不足时优先保留房号。长按查看完整路径，读电表仍使用校方返回的完整地址和原始编号。
- 两个入口都先尝试恢复当前账号的会话。有效会话不读取密码。会话过期时先用原令牌续期，明确过期或本机会话缺失时才检查当前学号已记住的一卡通密码。取消记忆、已有拒绝记录或失败达到上限时不会自动提交。主动退出会清除一卡通密码。网页渠道继续使用原 Wiki 会话，未增加本机密码存储。

## 实现

**直接复用** [首页编辑器](../../../lib/home_editor.dart)和钱包共用[编辑栏、拖动手柄、调色与显隐按钮](../../../lib/dashboard_edit.dart)，直接沿用已引入的 [FlClash 抬升和摆动](../../../lib/third_party/flclash_dashboard_edit.dart)、`WikiSwap`、`WikiDockVisibility`、`pickAreaStyle` 和原收支图表。

**必要适配** [页面](../../../lib/campus_card/page.dart)在会话恢复结束前不创建密码表单，避免转场下层短暂显示。已加载的卡片在后台续期时保留，学校身份切换时仍丢弃旧数据。通过[本机客户端](../../../lib/campus_card/client.dart)复用原有凭据存储、拒绝和失败限制。钱包隐藏电费或看板时跳过相应查询，重新显示时补查缺失的数据，不因排序和改色重新请求。

**自行实现** [钱包布局偏好](../../../lib/wallet_preferences.dart)、[编辑内容](../../../lib/campus_card/wallet_editor.dart)、[单行宿舍地址](../../../lib/campus_card/card_components.dart)以及[看板布局](../../../lib/campus_card/report_view.dart)的排序适配。宽屏只在电费和余额相邻时并排。偏好通过 `wikiDesign` 保存板块名、显隐、字段和配色，排除真实账号、房间、密码、余额和账单。钱包重置保留首页、课表和底栏设置。没有新增运行时依赖。

## 验证范围

- [会话入口测试](../../../test/campus_card/session_gate_test.dart)对初次打开、重开、慢请求与自动续期按 16 毫秒间隔逐帧检查，连不可见的密码框和登录按钮也计入。另测退出、拒绝、关闭记忆、失败上限、续期期间保留金额遮罩及两入口长按地址。
- [钱包编辑测试](../../../test/campus_card/wallet_editor_test.dart)验证拖动、局部调色、独立重置、保存失败重试、模拟 Android 偏好存取与重开、切换显示项和延迟电表响应。[主界面测试](../../../test/dashboard_test.dart)核对底栏收起、系统返回和首页编辑互不干扰。
- [实绘检查](../../../tests/campus_card_preview.dart)使用合成数据和本机中文字体，覆盖经典、Material 3 Expressive、交互玻璃三种外观及深浅色。每种外观包括 390 × 844、320 × 680 双倍文字、844 × 390 横屏、1024 × 750 平板与 360 × 780 自选主题。每组 32 个状态，含编辑、隐藏、保存后的布局。检查 Flutter 溢出、裁切和末尾单字换行。
- 最终全量 Flutter 测试 566 项、本地 HTTP 回环测试（预览工作区） 1 项、实绘 30 组共 960 个画面通过。回环测试使用模拟服务和合成身份。Android Release 的 7 组单元测试合计 25 项，错误、失败和跳过均为零。对本次入口及相关测试执行 Dart 静态分析，0 个错误、0 个警告，34 条 SDK 弃用信息。
- 2074 的真机双表与已登录会话检查见[上一版记录](campus-card-2074.md)。本轮生成安装包时无线调试未连接，2075 的界面、真实校方会话和读数未在手机上复测。

## 安装包

三份预览 APK 均通过 Android 签名、应用 ID、架构、16 KB 对齐、原生类和离线资源检查。已有 ARM64 预览使用对应分包覆盖。版本码分别为 ARM64 的 2075、x86-64 的 4075 和双架构包的 75。

`WUST-Wiki-0.6.34-campus-card.5-arm64-v8a.apk` 共 33,035,910 字节，SHA-256 为 `1b806bf4b511ee951a8ae7a8849ea77cdfb79a67a8ffa4b02ee7fdaa396ffab1`。签名证书与手机已安装并核验过的 2074 相同。其他文件的校验值见同名 SHA256SUMS 清单。

## 本地复现

从 `mobile` 目录运行。实绘命令需要把 `WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS` 指向本机的中文字体与 Material Icons。生成的示例图保存在本机验证目录，安装包内不携带截图。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/campus-card-2075'
flutter test --no-pub
flutter test --no-pub tests/campus_card_preview.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
