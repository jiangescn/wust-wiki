# 武科大 Wiki 安卓客户端

[正式下载](https://download.wust.club/wiki) · [版本记录](migration/release-0.7.0.md) · [旧版说明与预览记录](HISTORY.md) · [协作指南](../CONTRIBUTING.md)

## 跑测试

使用 Flutter 3.50.4。在 `mobile/` 下执行，完整仓库和[仅取移动端的检出](../CONTRIBUTING.md#只改安卓)都可以。测试自带虚构数据和平台替身。

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test
flutter test --no-pub
flutter test --no-pub tests/surface_probe.dart tests/plan_gestures.dart
```

最后一条模拟启动、切换标签、编辑、考试展开和培养方案手势。查看 [0.7.0 回归记录](migration/release-0.7.0.md)了解测试范围。更多页面按[平板实绘](migration/tablet-2078.md)和[动效预览](migration/motion-2070.md)的字体与输出目录配置，在 `mobile/` 执行 `flutter test --no-pub tests/expressive_preview.dart`。实绘测试使用系统字体，结果随字库和当前时间变化。

## 构建本地预览包

使用完整仓库、Node.js 26.14 至 26.x、pnpm 12.26.0、Python 3.11 以上、JDK 17、Android SDK 36、Build Tools 36.0.0、NDK 28.2.13676358 和 Flutter 3.50.4。将 `ANDROID_HOME` 指向 SDK 并将 Flutter 加入 PATH。在仓库根目录执行。

```sh
pnpm install --frozen-lockfile
pnpm generate
python -I -B -X utf8 mobile/scripts/build-local-preview.py --abi both
```

生成站点会重建 `.output/public/`，先把需要保留的本地交付物存到构建目录之外。已有同一份源码生成的站点时，可用 `--site <目录>` 指定。只构建手机包时省略 `--abi both`。

[脚本](scripts/build-local-preview.py)生成导航数据、工具和离线文章，使用调试签名，检查应用 ID、签名和 APK 资源，将通过检查的 APK 留在仓库的 `.cache/android-preview/`。预览包 `com.wustacm.wiki.preview` 可与正式版 `com.wustacm.wiki` 共存。请勿把预览包上传到发行渠道。

## 找代码

| 任务 | 入口 |
| --- | --- |
| 首页、导航、外观 | [main.dart](lib/main.dart)、[native_pages.dart](lib/native_pages.dart)、[界面布局](reference-layout.md) |
| 教务和登录 | [页面入口](lib/academic.dart)、[状态和缓存](lib/academic/)、[服务协议](lib/foundation/)、[接口说明](migration/api.md) |
| 校园查询和培养方案 | [查询页](lib/foundation_service_page.dart)、[结果模型](lib/school_service_result.dart)、[敏感字段](lib/school_service_privacy.dart)、[培养方案](lib/training_plan_view.dart) |
| 钱包和一卡通 | [业务目录](lib/campus_card/)、[钱包布局](lib/campus_card/wallet.dart) |
| 本机更新与发行 | [更新器](lib/app_update.dart)、[传输层](lib/update_transport.dart)、[分段下载](lib/update_download.dart)、[正式分发](migration/cnb-release.md) |

跨端改动先看[数据与代码边界](../docs/architecture.md)。正式发布使用固定证书和递增版本码，由发布工作流处理。组合移动端按 AGPL-3.0 分发，其他组件保留各自许可，参阅 [licenses](licenses/) 与[第三方声明](../THIRD_PARTY_NOTICES.md)。
