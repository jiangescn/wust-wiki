# 一卡通安卓预览 2071

本地预览版本为 `0.6.34-campus-card.1`。ARM64 更新包使用 `com.wustacm.wiki.preview` 和上一版预览签名。正式应用、线上更新清单和服务器开关保持原样。

## 使用方法

1. 在 Wiki 完成学校登录，进入「首页 → 生活 → 一卡通」。首页编辑和自定义底栏都可以选择这个入口。旧「查电费」的地址和个人偏好会迁移。
2. 核对页面上的脱敏学号，输入独立的一卡通密码。「在本机记住密码」默认关闭。验证码交给已有校园卡组件处理，页面没有学号或验证码输入框。
3. 可下拉刷新、隐藏余额、展开校园卡资料和分账户余额。查询消费记录时可切换账户和交易类型、选日期、翻页及按月汇总。分类账单的消费、充值、补助和转账按钮只用于筛选历史记录。
4. 默认展示学校返回的宿舍电表。没有默认电表时按学校返回的层级选房，支持搜索、返回上一级及切换。手动选择只用于本次页面查询，不修改学校的默认绑定。
5. 其他入口查看一卡通通知、本人丢卡招领、实体卡和虚拟卡限额及用水配置。右上角可单独退出一卡通。没有接入挂失、解挂、改密、绑卡、转账、缴费或其他办理入口。

## 接入边界

- 直接复用现有学校登录、学籍解析、校园卡本机客户端、系统安全存储和应用转场。安卓本机登录走学校接口，使用 [identity_adapter.dart](../../../lib/campus_card/identity_adapter.dart) 验证 `student` 结果中唯一的学号。路由、用户名、课表归属标记和 Cookie 都不能充当学号。会话按学号保存，返回页面时可复用。密码由用户选择是否在本机保存。
- 网页或微信教务登录走 [remote.dart](../../../lib/campus_card/remote.dart)。需服务端单独启用 `WIKI_CAMPUS_CARD=1`，本次未部署。固定 HTTPS 域名、Origin 和当前教务 Bearer，先读 `status`，验证 v1 和学号后才显示密码框。登录请求体仅有 `action` 和 `password`。此模式不提供记住密码选项。服务未启用时可改用本机学校登录。
- 必要适配包括分与元的转换、分账户收支方向、通知纯文本化和动态位置编号。不同电表分开展示，按组估算电费，标注估算值。切换学校身份会清除当前画面并丢弃迟到的查询。学校拒绝密码后不自动重试。
- 新增 [统一查询接口](../../../lib/campus_card/access.dart)、[页面状态和导航](../../../lib/campus_card/page.dart)、[查询界面](../../../lib/campus_card/card_views.dart) 和前后端回环测试。本机接口由[查询客户端](../../../lib/campus_card/client.dart)调用。
- 预览保留本机模型及其许可和 ONNX Runtime，无需另行下载。增加 [R8 保留规则](../../../android/app/campus-card-rules.pro) 保护 JNI 按名称查找的类型，排除未使用的 Bouncy Castle Picnic 查找表。APK 检查脚本会验证原生库和模型、字符集、许可文件以及 JNI 使用的类名。

## 本轮验证

- 512 项 Flutter 应用测试通过。另行通过安卓客户端到 Wiki v1 真实 HTTP 边界的本机回环测试。该测试使用真实路由处理和会话存储，模拟学校授权和学校响应，覆盖状态、单密码登录、会话复用、余额、分账户交易、金额单位、位置选择和退出。
- 111 项现有 Node 接口与合成业务测试通过，25 项 Android Release JVM 测试通过。相关 Dart 分析无错误和警告，保留 15 条现有 Material API 弃用提示。
- 使用 Flutter 实际组件和合成数据，分别验证 320 宽双倍文字的经典界面、390 宽的交互玻璃界面、840 宽的 Material 界面及各自的深浅色。共 6 组 24 张画面，另测页面返回、隐藏金额、切换账号、无电表和服务未启用的状态。
- 三个 APK 均通过 Android 签名、包名、ABI、ZIP 对齐、模型与原生类检查。ARM64 包 32,941,738 字节，版本码 2071，SHA-256 为 `c8f083ad9b3b608ae98bba2082aef2846ed538da39a3404496b4d10d3946a1f2`。x86-64 包的版本码为 4071，双架构包为 71，不能用低版本码包覆盖高版本码包。

- 安卓 15 只读模拟器在本机无硬件加速的环境下未进入系统。没有操作用户手机，没有向学校提交真实账号、验证码或密码，未验收手机端的真实登录、识别成功率和线上 Wiki 接口。此前 Node 客户端的真实查询记录单独保留。
- 本地交付包括 ARM64、x86-64 和双架构 APK、源码及 SHA-256 清单。使用 ARM64 手机升级预览版时选 ARM64 分包。离线阅读器的 863 个条目已逐项核对，保留大图首次访问下载的逻辑。

## 本地复现

使用项目已有的 Flutter 3.50.4、JDK 17、Android SDK 36、Node 和仓库依赖。从 `mobile/` 运行下列 PowerShell 命令。回环测试使用仓库现有的 Node 服务代码和模拟学校数据，绑定本机随机端口，测试结束自动退出。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
flutter test --no-pub
flutter test --no-pub tests/campus_card_preview.dart
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
python scripts/package-android.py --card-preview
```

实绘时将 `WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS` 指向本地中文字体与 Flutter Material Icons，可用 `WIKI_PREVIEW_OUTPUT` 选择目录。图中的姓名、学号、余额、账单和房号都是示例数据。
