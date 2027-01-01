# 安卓正式版分发

[官网下载入口](https://download.wust.club/wiki)面向日常分享，当前跳转到 [CNB 的安卓发行仓库](https://cnb.cool/wust-wiki/android/-/releases)中的 ARM64 附件。网络不通时，可以从[应用更新清单](https://download.wust.club/wiki/latest.json)的 `artifacts` 中取得 R2 的备用地址。

## 默认下载源

今后的安卓正式版优先通过 CNB 分发。官网沿用稳定短链，应用内按设备架构选择 CNB 的对应 APK。保留 R2 清单与原签名安装包，兼容旧客户端和网络故障。每次发版都要同步 CNB、验证匿名下载及续传，并确认官网短链已切到对应版本。只推源码和文档时不创建发布标签。

## 一次发布

1. 用户确认推送正式更新后，沿用原来的正式版包名、证书与递增版本码，运行回归。推送主仓库源码及 `android-vX.Y.Z` 标签，由 [GitHub Actions](../../.github/workflows/android-release.yml) 生成、签名并发布两个架构的 APK。核对 R2 上的实际清单、签名和两个安装包。
2. 在发布电脑上使用[分发脚本](../scripts/publish-cnb.py)同步相同文件到 CNB。它读取当前线上 R2 清单，检查版本与正式证书指纹，核对本地文件大小和哈希。发行版草稿仅上传缺失的附件。相同版本存在冲突文件时会停止。
3. 从 CNB 匿名下载两个 APK 和校验文件，验证完整字节、签名和 ARM64 断点续传。启用 `--switch` 后，再更新 `/wiki` 和 `/wiki/` 共用的 302 规则，复查官网整包和分段请求。其他规则保持不变。不会把 CNB 的临时签名链接写入官网。
4. 回读 R2 清单，验证旧 App 可以通过原域名的版本地址直接下载和续传。将结果写入对应版本的发布记录。CNB 暂时不可用时可继续用 R2，在恢复后重新执行同一命令。

示例在完整仓库根目录执行。将 `ANDROID_HOME` 指向 SDK，确保 `dart` 在 PATH 中，保留上次正式发布时已核对的清单。下面的 `--previous` 指向旧清单，`--output` 必须是未创建的新目录。首次没有可信旧清单时省略 `--previous`，单独记录缺少的升级连续性检查。

```powershell
python -I -B -X utf8 mobile/scripts/verify-r2.py --previous dist/android/WUST-Wiki-0.6.38-latest.json --output .cache/verified-0.7.0
python -I -B -X utf8 mobile/scripts/publish-cnb.py 0.7.0 --source-dir .cache/verified-0.7.0 --publish --switch
```

第一条[只读回验](../scripts/verify-r2.py)核对正式证书、包名、递增版本码、应用内清单、APK 摘要、16 KiB 对齐、两个架构的离线正文和按需图片，成功后保留 APK、清单和解包的 `reader/`。第二条仅在已获正式发布授权且第一条成功后执行。脚本默认从 `dist/android` 读取已验证的 APK，也可以像示例一样指定目录。

去掉 `--publish --switch` 只做公开下载验证。加上 `--verify-website` 同时只读检查两个官网入口的首跳、整包 SHA-256 和分段响应。仅传 `--publish` 会同步发行附件并验证，保留现有官网去向。脚本使用 Python 3.11 及以上、Git for Windows 的 wincred、curl 和 Android SDK Build Tools 36.0.0。GitHub 工作流仍负责原有的 R2 发布。CNB 与官网步骤由发布电脑执行，未给 GitHub 增加账号级令牌。

### 发布后回读

确认 `/wiki` 和 `/wiki/` 首跳均为 302 且指向当前 CNB ARM64 稳定地址。两条路径均下载整包并与清单 SHA-256 一致。保留上一版源码副本，在该副本的 `mobile/` 运行 `flutter test --no-pub tests/update_cnb_live.dart`。该联网测试会下载两个架构，检查续传和三次失败后的备用线路，不安装到设备。为降低日志风险，只记录稳定链接、结果和摘要。

如需复查正式包内的文章，设置 `WIKI_READER_DIR` 为第一步得到的 `reader/` 绝对路径，在能解析 Playwright 且已安装 Edge 的环境中执行 `node mobile/scripts/qa-offline-reader.cjs`。保留标签对应的源码归档、两个 APK、清单、检查记录与校验值，避免站点重建时覆盖。

## 兼容性与权限

- [更新器](../lib/app_update.dart)仍从 [R2 清单](https://download.wust.club/wiki/latest.json)核对包名、版本码、最低系统版本、设备架构和签名指纹。保留清单里的同源版本地址，清单和 R2 安装包都直接返回内容。已发布的 0.6.35 及更早的内置更新器继续用原地址下载。
- 新版[传输层](../lib/update_transport.dart)仅对官方清单中符合版本及命名约定的 ARM64 和 x86_64 安装包，优先请求 `cnb.cool/wust-wiki/android/-/releases/download/android-v<版本>/WUST-Wiki-<版本>-<架构>.apk`。每次续传都先取稳定的发行链接，只允许一次 302 到 `https://asset.cnb.cool/assets/t/…`。App 不携带发布凭据，不保存临时下载链接。官网短链固定指向 ARM64，应用内下载不使用该短链。
- [分段下载器](../lib/update_download.dart)对至少 4 MiB 的正式安装包默认使用 4 路并发，较小的文件和已连续下载超过四分之一的旧断点使用单连接。每轮共用一个临时附件地址。分段必须返回 206、准确的 Content-Range 和对应的字节数。原有 `.part` 保存连续前缀，另外三段按同一 SHA-256 和段号保存。重开应用后按实际长度补齐缺口，完成后按顺序合并。
- 每次用户发起下载最多先尝试 CNB 三轮，首轮四路中的多个分段同时失败也只算一次。第二、三轮改为单连接，逐段续传并重新取得临时地址。若服务端不支持分段，退回普通连续下载。三轮均失败后才改用清单中的 R2 补齐。主动暂停、退出和本地写入错误不触发换源。只有整包 SHA-256 匹配才生成待安装文件，系统安装前继续核对包名、版本码与签名。独立预览包保持禁用正式更新。
- 已安装的版本继续使用随包附带的更新器。用户安装含此改动的版本后，从下一次应用内下载开始使用四路并发。官网短链、浏览器下载、发行包及更新清单格式保持原样。
- 在 `mobile` 目录执行 `flutter test --no-pub test/app_update_test.dart test/app_update_cnb_test.dart` 检查本地故障场景。同步后执行 `flutter test --no-pub tests/update_cnb_live.dart`，用模拟设备版本读取公开清单，下载两个 CNB 附件，并对 x86_64 暂停、重开和续传。该检查还会模拟 CNB 连续三次不可用，用实际 R2 文件补齐两份安装包的最后 256 KiB 并验证 SHA-256。只写入本机测试临时目录。
- 在 Windows 凭据管理器中按 `cnb.cool` 和 Git 用户名 `cnb` 读取凭据。公开仓库只存说明、正式版发行附件与校验值。源码和构建记录留在 GitHub。组织使用免费额度，未绑定付费预算。额度与限制见 [CNB 定价说明](https://docs.cnb.cool/zh/pricing.html)。
- 已有仓库的发行操作使用 [CNB OpenAPI](https://docs.cnb.cool/zh/develops/openapi.html) 的 `repo-release:rw`。仓库可见性查询需要读取仓库的权限。若今后接入云端自动同步，应单独配置仅限发行仓库的令牌。Cloudflare 仅使用本机的短链凭据助手。
- 如需临时回退，在核对 R2 的原始 ARM64 文件后，只把同一条 302 规则的目标改回清单中的 ARM64 地址。保留 R2 安装包、CNB 历史版本和原标签。已安装设备如需修复，按正式签名发布更高版本码。

## 2026-12-28 首次分发

[0.6.35 发行页](https://cnb.cool/wust-wiki/android/-/releases/tag/android-v0.6.35)复用[原签名包](archive/releases/release-0.6.35.md)，并附有[两份 APK 的 SHA-256](https://cnb.cool/wust-wiki/android/-/releases/download/android-v0.6.35/WUST-Wiki-0.6.35-SHA256SUMS.txt)。

- 手机包 33,085,862 字节。发布电脑匿名下载两次，CNB 直链分别用时 6.53 秒和 6.52 秒，经官网短链分别用时 7.46 秒和 7.35 秒。这些是本次网络环境的样本。
- 两个架构的 SHA-256、包名、版本、正式证书和 16 KiB ZIP 对齐通过。从 512 KiB 处续传返回 HTTP 206，拼接后与原包逐字节一致。两个官网地址、原清单及 R2 两个架构的分段下载均已复核。重复执行同一版本未重新上传或改写现有规则。
