# 本机学校密钥

2026-12-04 本地接入，沿用现有学校统一认证和业务会话。

## 入口与流程

首次登录先完成 OTP 绑定，包括校内登录。校外挑战已签发并保存令牌时直接继续；校内通过个人中心主动申请令牌。`AcademicStore` 在本机令牌确认前保留登录表单，不设置登录完成状态，也不加载个人课表和成绩。

OTP 绑定后完成登录，再显示可跳过的免密登录提示。用户点击「启用」才打开密钥登记，点击「稍后」即可继续使用。学校个人中心要求复核时，展示实际提供的短信、邮箱和 OTP 方式。获取验证码由用户发起。验证后创建 P-256 私钥，将公钥登记到学校，只有完整成功响应才保存学校的用户标识、设备标识和自动登录设置。

0.6.23 仅延后这条现有提醒：从最近一次成功申请学校短信起至少等待 3 分钟，学校返回更长冷却时相应延长。时间以 `school-key-reminder:<account>` 保存，切换页面或重启后继续等待；旧版本没有时间记录时，从本次使用起等待 3 分钟。到点后在前台、主页面且没有登录表单、其他路由弹层或软键盘时显示原提醒，本次使用每账号只显示一次。短信发送接口、原重发间隔、登录流程和提醒文案不变。源码在 `lib/school_key_reminder.dart` 和 `lib/foundation/school_key_reminder_time.dart`。

个人 → 本机免密登录可管理本 App 的登记。有效统一认证和业务 Cookie 继续复用。失效后以新挑战调用本机密钥，学校明确拒绝时关闭该密钥的自动尝试，再沿用密码、滑块和 OTP。网络故障保留登记，不提交密码。退出学校账号保留已登记密钥，下一次登录页提供主动使用本机密钥的入口。

2026-12-05 核对学校当前公开的 `personCenter/js/chunk-6d26fb54.08768c93.js`：网页「生物识别登录」开关仅读写当前浏览器的 `localStorage.anonbiometricso`，不提交账号级设置。App 的对应设置是本机绑定记录中的 `enabled`，登记成功后自动设为 `true`；无需另开学校网页切换该浏览器的开关。

登记结果不确定时保留候选私钥并禁止重复登记。「核对登记结果」分页查找本次随机命名的设备，找到后恢复绑定；完整列表确认未登记后清理候选。学校确认删除指定设备后才清除对应本机私钥。

## 来源与适配

直接核对学校公开 `fido.js` 及个人中心接口，协议按 [WUSTFoundation 9d5451f7](https://github.com/xiaoka520/WUSTFoundation/tree/9d5451f78102276c9083bb819e7a881d0d0982e3) 必要适配。

- `lib/foundation/school_passkey.dart` 负责登录和个人中心登记、复核、删除及恢复。
- `lib/foundation/school_security.dart` 复用个人中心会话、CSRF 与身份复核。
- `lib/foundation/school_otp_enrollment.dart` 通过个人中心申请并验证校内首次登录的 OTP。
- `lib/foundation/auth.dart` 复用当前会话生命周期、取消和密码回退。
- `SchoolKeyAuthenticator.java` 使用 Android Keystore，不导出私钥；计数在签名前持久化。
- `SchoolKeyEncoding.java` 编码 COSE 公钥、CBOR attestation 与 authenticatorData。
- `school_key_page.dart` 采用现有 Wiki 表面、按钮和统一进度组件。

静默签名沿用上游明确标注的 `.silentExperiment`：登记 UP=1/UV=0，登录 UP=1/UV=1，实际未执行生物识别。这是学校兼容性实验。标准 WebAuthn 用户验证标志的含义与此行为存在差异，不能将它描述为已经执行系统身份验证。

学校域名限定为 `auth.wust.edu.cn`；RP 限定该域名及 `wust.edu.cn`；教务取票仍使用现有 `checkedServiceTicket`。本机密钥绑定和已保存密码互相独立，密码被明确拒绝后继续遵守现有停止自动重试的规则。

## 验证

### 首次两次短信复核

校外首次绑定或恢复 OTP 使用 `authserver/otp/getDynamicCodeByReAuthOtp.do`、`checkDynamicCodeByReAuthOtp.do`，验证后才能申请 OTP 密钥。通行密钥登记由个人中心的 `common/sendReAuthPhoneDynamicCode`、`common/recheckUserInfo` 独立复核。此前真实账号联调中，个人中心提供 `email,phone`。

0.6.20 保留已有、仍有效的 `MULTIFACTOR_BROWSER_FINGERPRINT`，仅在缺失时创建本机设备标识；学校已认可个人中心复核时直接登记。9 项密钥协议回归通过，包含保留原标识、校方已完成复核时不再发验证码，以及校方仍要求复核时展示实际方式。OTP 与密钥的复核仍由学校分别决定，密钥登记已改为用户主动选择。

### 校内主动绑定 OTP

按学校个人中心当前脚本 `index.d0da80ad.js` 和 `chunk-c0d5ac56.81fae6f4.js` 适配。先请求 `common/isUserRecheckNecessary?needOtpSign=true`，按 `common/recheckApproach` 提供的方式完成身份复核。以返回的签名调用 `otpToken/getOtpInfo`，读取 `data.base64OptUrl` 和 `data.date`，本机解码后用校准时间生成动态码，调用 `otpToken/bindOtp`。学校确认绑定成功后保存 `school-otp:<account>`。流程不自动解绑已有学校令牌。

2026-12-04 真实账号检查确认，校内统一认证可进入个人中心；OTP 绑定状态返回 `code:0,data:true`，主动绑定要求复核，支持 `email,phone`。一次用户提供的短信验证后，`otpToken/getOtpInfo` 返回 `code:0`，含二维码和校准时间。该次预检未提交 `bindOtp`，未替换本人现有令牌。6 项合成协议测试覆盖已有令牌跳过、短信复核续接、验证码更正、绑定失败不保存、二维码异常与账号隔离。界面测试覆盖校内必须先绑定 OTP，再选择启用或稍后登记密钥，以及校外一次绑定后直接完成登录。

0.6.20 本地验证：`flutter test --no-pub test` 通过 161 项，`flutter analyze --no-pub lib test` 无问题，`:app:testDebugUnitTest` 通过 7 项。最终个人中心令牌绑定和校外回退由手机验收。

0.6.21 补齐绑定中断后的恢复：加密账号存在且本地登录标记为空时保留未登录状态，登录页可恢复已有学校会话并继续绑定。OTP 确认成功后才写入本地登录标记。

0.6.21 全量 Flutter 回归通过 162 项，静态分析无问题。Android 系统能力沿用本次已通过的 7 项 JVM 回归。

0.6.19 的验证记录：2026-12-04，152 项 Flutter 测试通过，7 项 Android JVM 测试通过；Flutter `lib` 和新增协议测试静态分析通过。合成协议测试覆盖密钥优先、密码回退入口、网络超时保留、短信复核续接、验证码错误重试，以及登记提交不确定时不重复创建。

同日在 API 37 安卓模拟器以用户授权的真实账号联调，完成一次学校身份验证和通行密钥登记。清除该独立测试包的统一认证和教务 Cookie 后，用新挑战和 Android Keystore 私钥恢复登录，课表、成绩查询均成功。实际阶段为 `passkey-login → identity → authorizing → verifying-identity`，没有密码、滑块和 OTP 提交。

登记响应必须沿用学校 `responseToObject` 的字段集合；额外添加 `response.transports` 会被学校返回 `-1/当前设备不支持此功能`，移除该字段后登记和后续登录通过。当前证据来自本机模拟器网络，手机及校外网络的表现仍需实机验收。

同次真实账号联调还验证了精确移除：从学校分页设备列表定位本次保存的设备 ID，使用该记录的所有者标识提交删除。学校确认成功后清除本机密钥，并退出独立测试包、清理其临时会话。本次模拟器测试登记已移除。
