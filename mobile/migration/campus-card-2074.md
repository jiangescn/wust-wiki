# 钱包与一卡通 · 安卓预览 2074

本地预览版本为 `0.6.34-campus-card.4`，包名为 `com.wustacm.wiki.preview`。保留此前的预览和正式版包，不调整服务端开关或线上更新清单。

## 入口和显示

1. 默认底栏为「首页、钱包、课表、校园、个人」。旧版原始四栏自动升级，已经自定义的顺序保留。点「个人 → 配色与样式 → 底栏」可移除、重新添加、替换或拖动。已保存的移除选择在重开时生效。四个基础页仍有「切换」入口。
2. 钱包把一卡通余额、宿舍电费和[消费看板](campus-card-2073.md)放在一条滚动列表里。真正选中页面后才请求一卡通数据。拖动底栏经过钱包时不发起登录。银行卡式密码输入和宿舍选房也用于原「首页 → 生活 → 一卡通」及原有快捷入口，原来其他查询功能继续保留。
3. 点六格输入框展开贴底键盘。支持数字、X、退格与长按清空，输满后由用户确认。数字默认遮住，X 保持原样。手机横屏时输入区和按键左右排列。用户可在输入框或抽屉中切换密码可见性。初始密码依据[校方一卡通说明](https://its.wust.edu.cn/info/1191/4292.htm)，客户端校验六位并在提交前把 X 或 x 统一转成 0。界面只显示初始密码与教务密码区分提示。
4. 本机登录默认打开「在本机记住密码」。登录成功后使用原有本机加密存储，关闭该开关时清除保存的密码，并记录本账号的选择。明确密码错误或退出一卡通会清除一卡通密码。移除学校账号会一并清理选择。网页登录路径不显示本机记住密码开关。保留原有验证码识别、错误密码阻断和累计失败上限。
5. 两个入口只在同一学校账号、同一次主界面会话中共享手选电表路径和隐藏金额偏好。没有新增房号、读数、账单的本地文件。隐藏金额时同时遮挡一卡通余额、电费与消费看板金额。切换身份清理显示状态，已过期的异步结果不更新屏幕。

## 双表和金额

已获授权，在手机上的 2073 通过已登录的一卡通只读查看选房列表，核对当前房间的照明、空调两次读数。旧版展示的路径依次为校区、宿舍楼、楼层、房间。校方在同一楼栋下使用「照明 N 层」和「N 层（空调）」两种标签。抽查同层两份列表中各 10 个可见选项，10 组显示名称符合空调多一位前缀 1 的规律。仅查询当前宿舍的两块表，未读取其他宿舍的用电量。查看后恢复原照明显示。记录不包含学号、真实房号、账户金额或实际读数。

- 列表合并仅用于选房显示，向学校发送的是其接口返回的原始路径。对上述双分支且楼层吻合的三位房号支持空调前缀。其他情况要求名称及层级完全匹配，独立保留两侧 ID 和前导零。同名歧义、不同楼层、无法配对时保持单表，房间校验失败时拒绝展示错误读数。
- 学校默认位置已标明分表时，校验同一条路径并尝试补读另一块，复用第一块读数。手动选房后按选中的两条路径查询，不修改学校绑定。单表缺失时保留有效读数，标明缺少的那一块。其他楼栋和校区是否都使用同一命名还需实际核对。
- 卡片优先显示学校返回的电费余额。只有电量时使用同一块表的电价，以十进制运算四舍五入到分。现场两块表仅显示剩余度数。缺少电价时按校方[宿舍用电说明](https://www.wust.edu.cn/info/1501/404861.htm)和[收费标准](https://xxgk.wust.edu.cn/__local/2/86/28/9D996727AE3F9E41290F6440548_463F91C2_289E9.pdf#page=5)换算，界面标注「估算余额」，不单列参考单价。赠送度数等因素可能影响与实际可用金额的差异。估算金额只用于查看，不参与账单、账户余额或缴费。

## 代码

**直接复用** [本机一卡通](../lib/campus_card/client.dart)、[Wiki 会话](../lib/campus_card/remote.dart)、[看板](../lib/campus_card/report_view.dart)、原有 `WikiDock`、`showWikiSheet`、`BlogPanel` 和颜色体系。本轮没有增加运行时依赖或支付、转账、挂失、改密入口。

**必要适配** [主界面](../lib/main.dart)与[底栏目录](../lib/navigation_catalog.dart)保留页面身份和样式标识，按保存的布局版本决定是否升级旧顺序。[样式配置](../lib/wiki_design.dart)支持钱包选中项单独设置。原一卡通页面沿用看板、查询列表、选房与遮罩。安卓端沿用现有安全存储并补充账号清理。

**自行实现** [密码抽屉](../lib/campus_card/card_pin.dart)、[钱包与双表卡片](../lib/campus_card/wallet.dart)、[两条电表路径配对及按表换算](../lib/campus_card/meter.dart)。金额计算沿用原十进制乘法，新增缺省电价与显示口径。

## 真机与本地验证

- 经用户授权，在已配对的 Android 手机上核对原 2073 的安装包、证书和包名，使用 `adb install -r` 覆盖安装 2074。系统返回 `Success`。安装后核对版本和手机安装路径中 APK 的完整 SHA-256，与本地 ARM64 文件相同。原有登录会话继续可用，正式版未改动。
- 在 2074 真机钱包中确认底栏第二项、选房列表、卡余额、宿舍电费两列、消费看板和收支切换入口。对当前展示的两列分别在本机内存复算，读数和估算金额 2/2 符合按分四舍五入的结果，未显示参考单价。无真实账号录入、密码重登、缴费或修改绑定操作。没有保存手机原始截图、学号、真实读数或房号。未逐笔核对真实历史账单，也没有在真机退出账号来测试密码输入。
- 547 项 Flutter 测试通过。新增覆盖[六位输入、显示、记住偏好与清理](../test/campus_card/pin_test.dart)、[默认与手动选房、路径校验及异常](../test/campus_card/meter_test.dart)、[钱包切换、遮罩及身份隔离](../test/campus_card/wallet_test.dart)和[底栏迁移、拖动与替换](../test/design_editor_test.dart)。Wiki 接口回环测试（预览工作区）另行通过，学校响应使用模拟数据。
- [界面实绘](../tests/campus_card_preview.dart)以模拟数据验证经典、Material 3 Expressive、交互玻璃三种样式，明暗两种主题，五种屏幕与字号组合。包含 390×844 手机、320×680 双倍字号、844×390 横屏、1024×750 平板、360×780 自定义主题。30 组各 28 个状态共 840 张，检查文字截断、末行孤字与布局异常。
- Android Release 单元测试成功。7 份报告共 25 项，错误、失败和跳过均为零。对一卡通、底栏、外观和相关测试执行 Dart 静态分析，0 个错误、0 个警告，26 条 SDK 弃用信息。

## 对应安装包

三份 APK 均已通过签名、包名、版本、架构、16 KB 对齐、原生类与资源检查。版本码 2074 对应 ARM64 分包，4074 对应 x86-64 分包，74 对应双架构包。已有分包使用相同架构的分包覆盖。

手机所装 `WUST-Wiki-0.6.34-campus-card.4-arm64-v8a.apk` 共 33,019,358 字节，SHA-256 为 `f7a3c463e3f18388df0e889a8f7617c6f06eaa07dc9c5381a526bbfc17c9c85e`。其余校验值见对应版本的 SHA256SUMS 清单。

## 本地复现

从 `mobile` 目录运行。实绘命令需要把 `WIKI_PREVIEW_FONT` 和 `WIKI_PREVIEW_ICONS` 指向本机的中文字体与 Material Icons。生成的示例图保存在本机验证目录，安装包内不携带截图。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
$env:WIKI_PREVIEW_OUTPUT = 'verification/campus-card-2074'
flutter test --no-pub
flutter test --no-pub tests/campus_card_preview.dart
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
