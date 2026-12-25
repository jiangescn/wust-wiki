# 安卓预览 2069 · 登录、课表与安装包

2026-12-25 本地交付，预览版 `com.wustacm.wiki.preview`，版本 `0.6.32-m3e-dock.5`。沿用上版的本机预览签名。手机使用 arm64-v8a 包，版本码 2069。对应 x86_64 为 4069，通用包为 69。正式版与体验版独立保留，未发布。

## 本次调整

- **登录恢复** 冷启动恢复已保存的统一认证会话时，学校已签发并校验一次教务服务票据。原来的 `inspect` 又取一次。现在复用该次校验结果，已有内存会话的前台复核仍向学校取票。合成服务上，一次有效会话冷启动检查从两次请求降为一次。各业务仍需自己的 Cookie 和一次性票据，未在业务间共用票据。
- **密钥与密码** 旧密码被拒后，通行密钥已获学校认可，图书馆、校车和第二课堂仍可能因旧标记直接报错。现在先核实身份再载入对应业务会话，不清除拒绝标记，不重交被拒的密码。账号锁定、密码过期及需本人验证的处理保持不变。手机号验证与本机免密登记仍需用户操作。登记提示及「稍后」的原有时机保留。
- **保存失败** 本机无法写入已验证的会话时，原来的异步返回可能绕过清理，或将密钥成功后的写入错误当成密钥登录失败而改用密码。现区分为 `session_save_failed`，关闭未接纳的连接，保留有效快照，不因写入错误而再次提交密码。登录和教务处理见 `lib/foundation/auth.dart`、`lib/foundation/client.dart`、`test/foundation/unified_auth_test.dart`。
- **教室** `lib/academic.dart` 的 `Lesson.timetablePlace` 只在显示时去掉末尾「(黄家湖)」「（黄家湖）」及带「校区」的变体。周课表、待排课、课程详情和两种首页样式共用。保留原始地点、其他校区、非后缀的黄家湖字样及其他括号。在很窄的课程格内，三字楼名和三位房号优先分成两行。入口见 `lib/course_tile.dart`、`lib/home_agenda.dart` 和 `lib/week.dart`。

## APK 构成

按签名 APK 的实际字节数和 ZIP 条目的压缩大小统计。1 MiB 为 1,048,576 字节。其他一项含 DEX、字体、图标、资源表和 APK 签名等开销。数据与手机系统显示的安装后存储用量口径不同。

| ARM64 组件 | 2068 MiB | 2069 MiB |
| --- | ---: | ---: |
| 离线 Wiki | 10.88 | 10.78 |
| Flutter 引擎 | 5.16 | 5.16 |
| Dart 业务与框架编译代码 | 4.90 | 4.90 |
| ML Kit OCR 原生库及模型 | 5.42 | 0 |
| 其他 | 1.57 | 1.05 |
| **总计** | **27.91** | **21.88** |

| 包 | 上一版字节 | 本版字节 | 减少 MiB | 降幅 |
| --- | ---: | ---: | ---: | ---: |
| arm64-v8a | 29,269,939 | 22,947,208 | 6.03 | 21.6% |
| x86_64 | 29,608,583 | 23,221,875 | 6.09 | 21.6% |
| 通用 | 44,584,677 | 33,792,750 | 10.29 | 24.2% |

**直接复用** 现有 Vue 文章、原始资源、Flutter 运行库、界面组件与 ZXing 二维码。三份 APK 各含全部 864 个离线文件，其中有 24 个文章入口。离线文件均与本次的 `wiki-reader.zip` 构建输入逐字节一致。

**必要适配** 移除历史 Swift 算式识别留下的 Android `ocr` 分支与 ML Kit Latin Text Recognition 依赖。当前 Dart 业务没有调用它。图片解码、令牌二维码、密钥与现有学校登录功能保留。历史许可清单仍保留 ML Kit 及其旧版随包说明，当前包以本次 Gradle 配置和实际 APK 清单为准。原始 Swift 仓库不变。

**本次实现** `android/app/build.gradle.kts` 的 `stageWikiAssets` 负责在构建时把 ZIP 拆为 APK 内置资源。原生 `ArticleAssets.java` 与 `ArticleReader.java` 在请求文章、脚本、字体或图片时按文件打开，不再于启动时复制整个 ZIP。原来的启动路径每次更新后可能多写约 10.93 MiB。迁移只清理旧版私有缓存 `reader-数字` 下的 `articles.zip` 和 `bundle.partial`，保留其他文件。未读取手机私有目录或实测清理字节数。Android 读取方式见 [AssetManager](https://developer.android.com/reference/android/content/res/AssetManager)。

## 安装后再下载的取舍

现在可在安装后按需读取，第一次打开本地资料无需联网。离线 Wiki 约占手机新包的一半，内含图片约 4.36 MiB、JavaScript 约 4.09 MiB。黄家湖地图和教学楼图片共 3.96 MiB。若只将两张大图放到服务器，首包按现有压缩字节粗估约 17.93 MiB。该数值未计下载代码或缓存元数据，没有制作或发布联网依赖包。首次查看图片需要联网，首次失败时应能直接重试，之后可读取本机缓存。实施时宜限定到版本化的图片清单，校验内容后原子写入，并保留已验证的旧图。

本项目直接分发 APK。Google Play 分发可另考虑 [Play Asset Delivery](https://developer.android.com/guide/playcore/asset-delivery) 和 [Flutter 延迟组件](https://docs.flutter.dev/perf/deferred-components)。不建议将整个含脚本的阅读包直接改成远程热更新，也不建议让登录依赖额外模型下载。见 [Android 动态代码加载说明](https://developer.android.com/privacy-and-security/risks/dynamic-code-loading)。

## 验证边界

- **真机** 12 月 25 日在已配对的 vivo V2454A 上从 2068 覆盖安装，回读版本及 APK SHA-256 与本地相符。原登录与设置保留，本机免密提示如常出现。午间空档下一节课距开始近 4 小时，课程均无误高亮。首页、周课表和详情均能看清「教三楼207」，不再显示黄家湖后缀。已检查住宿生活及滚动、防骗指南、手机必备 APP 图标、本科专业列表长文、校区示意图和查看原图。按返回键回到原阅读位置，最后停在首页。未断手机网络，未让真实账号过期、重输密码、发短信或重新登记密钥。
- **自动化** 433 项 Flutter 测试通过，其中 110 项覆盖登录、密钥、重试限制、账号同步及提示，47 项覆盖课表、课程详情和首页。三种外观共 33 组中文排版检查通过。静态分析无错误或警告，保留 89 条 SDK 弃用信息。14 项 Release JVM 测试及 3 项 JavaScript 测试通过。JVM 覆盖路径、合法连续点文件名、首页回退与旧缓存清理。
- **离线检查** 本机模拟器未能启动。另从最终 ARM64 APK 按原路径取出全部资源，在电脑上运行 `scripts/qa-offline-reader.cjs` 只允许本地文件响应。3 个页面、3 种显示模式、各两轮，共 18 组首帧、动效和排版检查通过。网络地图、第三方图片、校方服务与外部链接仍依赖相应服务。
- **交付** 三个 APK 均核对应用 ID、架构、版本、v2 签名及 16 KiB 对齐。手机对应的 SHA-256 为 `958e425efecd7f707121e9fc8656061d596259c0cbce94ae56de464404a90662`。真机临时截图已清理。演示画册使用合成数据。

## 复现

Flutter 3.50.4、Android SDK 36。沿用[上一版的离线站点与画册生成步骤](dock-agenda.md#构建与复现)，源码包中的 `mobile/android/app/src/main/assets/wiki-reader.zip` 现在只作为构建输入。保留已有站点交付物。以下命令在 `mobile/` 运行。

```powershell
flutter test --no-pub
$env:WIKI_ANDROID_PREVIEW='true'
flutter build apk --no-pub --release --target-platform android-arm64,android-x64 --split-per-abi
flutter build apk --no-pub --release --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android :app:testReleaseUnitTest '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/verify-apk.py build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
python scripts/package-android.py --preview --reader-ref 7ea3009
```

`verify-apk.py` 输出 `compressedBytes` 可用于跨版本复查。使用 `--reader-ref` 时，交付脚本还会逐一比对原始文章和打入三份 APK 的资源。源码中附上对应的阅读站点差异。见[问题队列](preview-queue.md)与[上一版真机记录](device-2068.md)。
