# 校外 OTP 登录（0.6.17，2026-12-03）

## 流程

沿用 `auth.dart` 的学校密码登录和 `slider.dart` 滑块验证。收到 `/authserver/reAuthCheck/reAuthLoginView.do` 后解析学校返回的 `reAuthParams`，核对原服务地址，并使用同一 Cookie 会话进入 OTP 校验。

- 未绑定：发送一次短信，校验短信后取得学校令牌二维码。Android 复用现有 ZXing 解码，Dart 根据标准 `otpauth://totp/` 生成动态码，提交学校确认。
- 已绑定且本机保存了令牌：校准学校时间后自动提交动态码。临近时间窗口末尾时等待下个窗口。
- 已绑定但本机没有令牌：默认直接显示短信绑定和主按钮「发送验证码」，保留输入已有动态码、导入令牌链接的次要入口。点击发送时使用学校页面的 `OTP unbound or lost` / `mobileCheckUserPhone()` 对应流程；进入页面本身不发短信。
- 只接受学校明确返回的 `reAuth_success`，然后重新请求原 service 的登录入口，继续既有受控 ST 签发及独立业务 Cookie 流程。验证成功不会直接将教务状态标记为成功。

## 状态和持久化

`SchoolOtpSession` 只在当前登录中持有二维码信息。学校确认动态码后，以 `school-otp:<账号>` 保存完整令牌 URI，复用 `FoundationPlatform` 的 AndroidKeyStore AES-GCM 加密存储。密码、OTP 与会话都在手机本机处理，未新增服务器端凭据托管。

正常重新登录保留令牌；退出账号清除本机令牌，学校端绑定仍由学校管理。短信恢复成功前保留旧的持久化令牌。手动输入一次动态码不会保存该动态码。

等待短信或动态码期间保留认证会话。OTP 错误停止自动提交，允许更正或短信恢复；网络失败保留待验证状态。验证成功后存储失败可重试保存，不重复消费 OTP。取消和切换账号使旧会话失效。密码错误、账号锁定和密码过期仍沿用原来的立即停止规则，密码临时失败累计 5 次限制保持。

界面复用 Wiki `BlogPanel` 和 `SchoolOperationStatus`，短信发送、令牌绑定和校外验证显示实际阶段；仍延迟 500 ms 显示等待状态。验证面板高度切换 240 ms，系统减少动画时关闭过渡。

首次登录提示连接学校并验证身份耗时较长。等待面板固定在标题下方，避免输入框自动滚动使列表首项被移出视口或回收；提交时收起键盘。安全验证获取、处理、提交、账号密码验证、校外验证方式获取、短信校验、令牌申请、时间校准、保存和登录续接分别按实际事件更新。总等待时间与当前阶段用时每秒刷新，保留取消与实际重试次数，不显示模拟百分比。

## 学校合同

所有请求为同源 HTTPS POST 表单，禁止自动跟随重定向。来源是本校公开的 [mobile-reAuth.js](https://auth.wust.edu.cn/authserver/wustTheme/static/js/mobile/mobile-reAuth.js) 与本次真实浏览器响应。

| 端点（相对 `/authserver/`） | 关键字段 / 成功判据 |
| --- | --- |
| `reAuthCheck/changeReAuthType.do` | `reAuthType=10,isMultifactor,service`；`code=1,data.otpIsBind` |
| `otp/getDynamicCodeByReAuthOtp.do` | `showPhoneOrEmail=phone`；`errCode=1` |
| `otp/checkDynamicCodeByReAuthOtp.do` | `checkPhoneCode,showPhoneOrEmail`；`errCode=1,data` 为下一步签名 |
| `otp/getOtpToken.do` | `otpSign`；`code=1,data.otpUrl,systemTime` |
| `systemTime` | `systemTime`，按北京时间解释 |
| `reAuthCheck/reAuthSubmit.do` | `service,reAuthType=10,isMultifactor,otpCode`；`code=reAuth_success` |

进度和错误详情仅携带脱敏手机号、绑定状态及重发间隔。未将真实二维码、密钥、密码、Cookie 或个人数据加入源码、测试和文档。

## 验证记录

2026-12-03 已在官方个人中心实际完成短信验证、取得标准 TOTP 二维码并成功绑定。Android 模拟器 Chrome 经校外出口实际触发了学校二次验证；使用本次新增 Dart 算法生成动态码，学校返回 `reAuth_success`，样本 1 次。

该真实样本验证的是令牌格式、生成算法及校外 OTP 接口。个人中心绑定与登录页 MFA 绑定是两套接口；App 内首次短信绑定、丢失恢复以及 OTP 后最终业务查询仍需完整真实账号验收。

离线测试覆盖 RFC 6238 的 SHA1/SHA256/SHA512 共 18 个标准向量、短信绑定、丢失恢复、令牌复用、错误码、受控回调、取消、存储失败续接，以及登录后课表与成绩自动拉取。`unified_auth_test.dart` 验证 OTP 更正期间只提交一次密码和一次滑块。

`flutter test --no-pub test/foundation test/local_academic_test.dart` 共 55 项通过；最后增加 URI 解码异常脱敏后，相关 12 项再次通过。相关 Dart 静态分析通过。

同日收到测试包反馈后，修复首次登录提示、无本机令牌默认短信入口和进度被滚动列表回收的问题。`flutter test --no-pub test/foundation test/local_academic_test.dart test/school_operation_status_test.dart` 共 64 项通过；相关静态分析通过。新增回归验证慢请求始终可见、首次无令牌不自动发短信、学校绑定与本机令牌区分、真实认证请求的阶段顺序、阶段计时和低性能模式。

API 37 模拟器独立测试包使用合成慢响应，实际操作登录后，截图确认等待时间从 2 秒更新至 6 秒，阶段从连接认证中心切换到安全验证；首次短信主入口与验证码输入均可达。本次 UI 验证没有请求学校登录或短信。

最终将安全验证重试提示限制为实际进入重试分支后，相关认证与滑块协议 15 项再次通过；正常 `lib/main.dart` Android 调试构建通过，模拟器临时测试包已移除。随后手机测试包交付见下文。

Android API 37 模拟器使用独立 `.otpsmoke` 包名和公开 RFC 合成密钥，验证 `otpQr`、AndroidKeyStore 保存/读取/清除全部通过，并实际操作短信输入、重发倒计时及错误反馈。测试入口位于被忽略的 `.cache/`，未接入正常 main。正常入口调试 APK 使用项目缓存 JDK 17 构建；系统 JDK 25 与当前 Gradle 不兼容。

2026-12-03 按用户要求，将正式签名的 ARM64 测试包 `0.6.17-otp.1` 通过 Taildrop 发送至 `v2454a-1`。实际版本码为 `2042`，文件大小 `59993483` 字节；SHA-256 为 `ec565610ded09814395e0454ca2eae8741391d4b089a8fd242e5fbe7484ef4d1`。正式下载清单仍为 `0.6.16`，没有公开发布；手机安装与真实流程验收等待用户反馈。

同日将登录提示与实时进度修复构建为 `0.6.17-otp.2`，通过 Taildrop 发送至 `v2454a-1`，传输命令成功结束。实际版本码 `2043`，ARM64，非调试包；正式签名证书与上一版一致。文件大小 `59995483` 字节，SHA-256 为 `9f15fe84563f96ac2afcc9ed7524af7f33bdfb0a355443c7ea5bd516c7450ecd`。本次仅发送个人测试包，未更新公开下载清单。

上述测试构建只覆盖 Gradle 版本元数据（首包基础版本码 42，第二包为 43），当时未修改 `pubspec.yaml` 的正式版本。本地交付及对应源码保存在 `dist/android/otp-test-20261203/`。学校端临时测试令牌未执行解绑。

正式版采用 `0.6.17+44`，不使用测试后缀。ARM64 实际版本码为 `2044`，x86_64 为 `4044`，可覆盖之前的正式包及两次测试包。在从正式 `main` 建立的隔离发版目录中，完整 `flutter test --no-pub` 共 144 项通过，`flutter analyze --no-pub lib test` 无问题。发布沿用 `android-v0.6.17` 标签触发 GitHub Actions 签名构建并更新 R2 下载清单。

首次 CI 在重新生成网站目录后发现组件示例入口缺失：网页的全部文章索引已排除该示例，而安卓打包读取此索引。已修正 `build-native-data.mjs`，从生成的示例页读取标题并保留安卓离线目录入口；未更改网页索引策略或降低原导航测试要求。隔离目录完成 `pnpm install --frozen-lockfile`、`pnpm generate` 与安卓目录重新生成后，完整 144 项测试再次通过。

源码：`lib/foundation/totp.dart`、`school_otp.dart`、`auth.dart`、`client.dart`，`lib/local_academic.dart`、`academic.dart`；Android QR 入口为 `NativeCapabilities.otpQr`。
