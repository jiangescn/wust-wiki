# 0.6.28 安装包精简与手机交付

日期：2026-12-10。包名 `com.wustacm.wiki`，源码版本 `0.6.28+56`。本次仅本地测试交付，未提交、推送或发布正式更新。

## 精简方法及验证

删除 `android/app/build.gradle.kts` 中全局 `keepDebugSymbols.add("**/*.so")`，恢复 NDK 正常去除发布库调试符号的处理，没有移除运行库或功能。保留 `useLegacyPackaging=true` 及原架构筛选。

ARM64 包由 61634183 字节变为 27918115 字节；x86_64 包由 62046155 字节变为 28170039 字节；通用包为 41911469 字节。两种架构均保留原来的 `libflutter.so`、`libapp.so`、`libdartjni.so`、`libmlkit_google_ocr_pipeline.so`。

对比 0.6.27，Flutter、JNI、OCR 运行库的 `.text`、`.rodata`、`.dynsym`、`.dynstr` 逐字节一致，调试节区和普通符号表已移除。离线 `wiki-reader.zip` 逐字节不变；ARM64 AOT 中无诊断日志标记。此前 217 项 Flutter 回归及静态分析通过的关注入口与选择改动一并打包。

## 分类边界

此包将名称中的首个数字当作楼层，提供“南楼/北楼→楼层”选择。交付后用户澄清首个数字为楼号，最终要求是“南区/北区→楼栋”，例如“南4楼”；无需选择楼层，展示该楼各层设备。本记录保留此包实际源码和边界，分类层级将在下一份测试包修正；此包不能作为正确楼栋分类的验收。

## 签名、构建与文件

PVE Windows，Flutter 3.41.5 / Dart 3.11.3，JDK 17、SDK 36、NDK 28.2.13676358，显式 `WIKI_AUTH_TRACE=false`。在已登录用户 Session 2 中通过临时 Interactive 任务读取原 DPAPI 签名配置完成构建，任务已移除，没有另存密码。三个 APK 均经 aapt/apksigner 校验。

正式证书 SHA-256：

```text
48ce6ec693dd0e9a6911b4041724bc273bb6cc65908a5633931f7fe5cd2cdbfa
```

| 文件 | 版本码 | 字节数 |
| --- | --- | --- |
| WUST-Wiki-0.6.28.apk | 56 | 41911469 |
| WUST-Wiki-0.6.28-arm64-v8a.apk | 2056 | 27918115 |
| WUST-Wiki-0.6.28-x86_64.apk | 4056 | 28170039 |

```text
a3b7ba5d47f374812fd06abe06ab146ee89f714aa20fc30b68abd58922bef946  WUST-Wiki-0.6.28.apk
eba34a804fc9a28e5be1e6b3cdf0a9dc14b69e24706a1cb436601903f3cd9a32  WUST-Wiki-0.6.28-arm64-v8a.apk
28670dd3b27005857c1d83d211127d7cfb51426c8e8f254bfdca61712f1a697e  WUST-Wiki-0.6.28-x86_64.apk
```

ARM64 已传至 V2454A 的 `/sdcard/Download/WUST-Wiki-0.6.28-arm64-v8a.apk`，手机端 SHA-256 一致。`adb install -r` 成功覆盖安装，实际版本为 0.6.28/2056。保留账号、密钥及设置，没有清除数据或进行界面点击，实际业务效果待用户测试。

完整对应源码以 `9969377139149c75abf9a6d8f8746859de0e399d` 加交付时未提交工作区打包。排除凭据、签名私钥、缓存和本机配置；旧交付保留，本次另备份至静态产物目录外。
