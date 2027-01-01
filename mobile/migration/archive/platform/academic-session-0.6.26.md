# 0.6.26 教务会话响应修复与本地交付

日期：2026-12-10。源码版本 `0.6.26+54`，包名 `com.wustacm.wiki`。本次为用户手机测试交付，未推送或发布正式更新。

## 改动与验证

- 必要适配：`lib/foundation/academic_queries.dart` 将学校 HTTP 200、原地址内立即跳往指定 HTTPS 登录端点的内联脚本识别为 `authentication_required`，复用既有教务会话恢复及一次重查。有效 SSO 直接取票，SSO 过期后按原流程使用已有密钥恢复。没有执行学校页面脚本。
- 203 项 Flutter 回归通过，`flutter analyze --no-pub lib test` 无问题。新增 5 项响应识别和 3 项集成恢复测试，覆盖 GET/POST 间过期、有效 SSO、密钥恢复、重复失效停止和正常页面不误判。
- 学校匿名实测响应为 HTTP 200、170 字节脚本，无成绩表单；修复前复现 `form[id="kscjQueryForm"]` 错误，修复后实际请求识别为 `authentication_required`。用户原失败查询的实际账号响应尚未采集。
- 删除学校简介中指定的招生章程说明句，保留校区地址表。内容检查通过，静态生成 109 条路由；本地 HTML 确认该句已移除且地址保留。原生目录 29 篇文章，离线阅读器包含 24 条文章路由。

## 构建与签名

在 PVE Windows 本地使用 Flutter 3.41.5 / Dart 3.11.3、JDK 17、Android SDK 36、NDK 28.2.13676358 构建，显式设置 `WIKI_AUTH_TRACE=false`。ARM64 `libapp.so` 检查不含诊断日志标记。

沿用仓库外原签名库及当前用户 DPAPI 保存的密码。T3 以 S4U 后台方式启动且 Windows 用户未登录时，原密码和新建非秘密测试值均无法加解密；用户以 `pve-win11` 登录 PVE Windows 桌面后恢复，本次直接读取原 DPAPI 配置完成签名，没有更换密钥或重新输入密码。

三个 APK 均经 `aapt`、`apksigner` 校验，正式证书 SHA-256 与 0.6.25 一致：

```text
48ce6ec693dd0e9a6911b4041724bc273bb6cc65908a5633931f7fe5cd2cdbfa
```

| 文件 | 版本码 | 字节数 |
| --- | --- | --- |
| WUST-Wiki-0.6.26.apk | 54 | 109480969 |
| WUST-Wiki-0.6.26-arm64-v8a.apk | 2054 | 61624191 |
| WUST-Wiki-0.6.26-x86_64.apk | 4054 | 62033439 |

```text
a062ad5bb22410743ed713233e058da92005f89a1c6948e1141de0f9150013f1  WUST-Wiki-0.6.26.apk
bca19eb3aa3981c8a89ab55670cac78c0c1caf3c5fe534c041111866e4ca8f54  WUST-Wiki-0.6.26-arm64-v8a.apk
30e12ff11dd81be67731b18570afe0ae79a5813c0341b57f14ffb74eb0eefe76  WUST-Wiki-0.6.26-x86_64.apk
```

## 手机交付范围

已通过已有无线 ADB 连接向 V2454A 传送 ARM64 包，并核对手机端 SHA-256；通过 `adb install -r` 从 0.6.25/2053 覆盖安装为 0.6.26/2054。手机下载文件为 `/sdcard/Download/WUST-Wiki-0.6.26-arm64-v8a.apk`。保留账号、密钥与原数据，没有清空数据、卸载或进行界面点击；本次修复后的真实账号查询效果待用户复验。

完整对应源码以 `9969377139149c75abf9a6d8f8746859de0e399d` 加本次未提交工作区打包；不包含凭据、签名私钥、构建缓存和本机路径配置。0.6.24、0.6.25 的旧本地交付保留；本次交付另备份至静态生成目录之外。
