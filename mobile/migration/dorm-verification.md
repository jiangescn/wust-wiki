# 宿舍验证组件

2026-12-05，0.6.23 接入与验证记录。

## 交互与源码

查宿舍保留 Flutter 区域选择、寝室号输入和结果卡片。提交后在独立弹层中显示官方极验组件，取消后保留输入；验证未通过可继续操作，组件加载失败可单独重载。组件占用弹层可用高度，触摸由验证视图接收。

- `lib/geetest_verification.dart`：验证弹层、加载状态、取消和单次结果回传。
- `android/app/src/main/java/com/wustacm/wiki/GeeTestVerificationView.java`：受限 WebView 和事件桥。
- `android/app/src/main/assets/geetest-verification.html`：官方 GT4 SDK 宿主，仅处理验证。
- `lib/dorm_service.dart`：配置读取、查询和结果解析，使用独立网络客户端。
- `lib/dorm.dart`：区域与寝室号表单、查询状态和原生结果。

删除旧 `wiki/dorm` 视图及其网页注入、360 高度容器和 DOM 状态轮询。其他验证入口按原有方式运行。

## 服务合同

本次匿名读取 [宿舍服务](https://dorm.wustacm.com/) 当前的 `/static/js/main.js` 和 `/api/public-config`，沿用其官方 GT4 配置及字段。SDK 从 `https://static.geetest.com/v4/gt4.js` 加载，未复制供应商实现。

1. `GET /api/public-config` 返回 `geetest_enabled` 和 `geetest_captcha_id`。明确关闭验证时直接查询。
2. 独立验证组件只接收 `captchaId` 和主题，不接收区域或寝室号。
3. `wiki/human-verification/<viewId>` 的 `start` 在 Flutter 安装回调后启动组件；原生通过 `event` 回传 `ready`、`failure`、`error`、`cancelled`、`verified`。
4. `verified.validation` 包含 `lot_number`、`captcha_output`、`pass_token`、`gen_time` 四个非空字符串。
5. `POST /api/query` 提交 `{area, room, geetest: {...}}`，解析 `{success: true, data: {area, room, type, people}}`。核对返回目标、人数和类型后显示结果。

失败验证保留组件，成功或取消只回传一次。关闭、返回、重试或取消查询后，迟到事件不再提交。验证码凭据只用于当前请求。

## 验证

- 修改前在 390 × 740 逻辑视口复现固定 360 高度；同一回归在修改后通过，验证区域高度大于 450。
- 另复现关闭弹层退场期间的迟到成功事件会再次关闭页面，加入关闭状态后回归通过。
- Android API 37 模拟器：1080 × 2400 和 1080 × 1920 竖屏下实际加载官方验证码，图片、滑块和底部按钮完整可见；点击刷新更换图片，点击组件关闭按钮返回 Flutter 页面。
- 模拟器初次加载失败源于残留失效代理。临时修正网络后成功，结束时恢复原设置。
- Dart 测试使用合成验证凭据，覆盖取消、继续验证、重载、单次查询、迟到回传和服务错误；JS 测试覆盖宿主事件桥。真实人工验证通过后的宿舍查询留待手机验收。

在 `mobile/` 执行：

```text
flutter analyze --no-pub lib test
flutter test --no-pub test
node --test tests/geetest-verification.test.cjs
```

Android 使用项目现有 Gradle 构建与 `:app:testDebugUnitTest` 检查。此次不改动学校登录逻辑或保存的登录状态。
