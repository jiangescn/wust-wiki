# 参与武科大 Wiki

可以从一条过期的开放时间、一个能稳定复现的问题，或一项小测试开始。网页贡献与安卓贡献用同一个主仓库。选一条路径就能开工，不用先配置发布权限。

| 想做什么 | 从这里开始 | 提交前核对 |
| --- | --- | --- |
| 改文章、补资料 | [写作指南](../content/contributing.md) · [专业卡片](../docs/major-editing-guide.md) | 写明来源、适用校区和年级。按实际更新时间填写元数据 |
| 改网站、教务服务 | [维护速查](../docs/maintenance-index.md) · [数据与代码边界](../docs/architecture.md) | 检查改到的路由、返回操作和窄屏。服务解析用虚构样本 |
| 改 Android | [移动端说明](../mobile/README.md) · [离线回归](../mobile/migration/release-0.7.0.md) | 跑相关测试。涉及账号时还要覆盖退出、切换和请求迟到 |
| 仅反馈问题 | [问题模板](https://github.com/jiangescn/wust-wiki/issues/new/choose) | 写清版本、步骤、预期与实际结果。先看[隐私说明](SECURITY.md) |

## 只改安卓

只运行 Dart 和 Flutter 测试可以跳过网站的大附件。在支持部分克隆的 Git 服务上，新建一个只取移动端的目录。已有完整仓库直接进入 `mobile/` 即可。

```sh
git clone --filter=blob:none --no-checkout https://github.com/jiangescn/wust-wiki.git
cd wust-wiki
git sparse-checkout init --cone
git sparse-checkout set mobile .github
git checkout main
cd mobile
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test
flutter test --no-pub
```

测试使用仓库内的固定数据和模拟平台调用。无需手机、学校账号、签名文件或分发凭据。需要构建 APK 时，在仓库根目录执行 `git sparse-checkout disable` 取回完整文件，再按[本地预览](../mobile/README.md#构建本地预览包)操作。

## 改网站或共享内容

使用 Node.js 26.14 或更高的 26.x 和 pnpm 12.26.0，在完整仓库根目录执行。开发服务地址以终端输出为准。

```sh
pnpm install --frozen-lockfile
pnpm check
pnpm dev
```

正文改动可以单独运行 `pnpm check:content`。组件、配置或共享数据改动还要运行下面的检查。静态生成会重建 `.output/public/`。如果本地 `dist` 指向这里，先把交付文件保存到构建目录之外。

```sh
pnpm check:curricula:public
pnpm typecheck
pnpm generate
pnpm check:site
```

最后一项检查生成的搜索索引以及 Node 测试。缺少本地采集归档时，用[公开目录检查](../docs/curricula-directory.md#公开仓库验证)即可。涉及文章时也要确认 Android 离线阅读能打开对应内容。

## 多人同时开发

先按[功能目录](../docs/architecture.md#多人并行改功能)找实现和测试。改查询解析时，把样本放到对应业务的测试中。改页面时，由外层提供需要的接口和跳转回调。新增工具的名称、图标和查询类型放在同一条[学习](../mobile/lib/navigation/study.dart)或[生活](../mobile/lib/navigation/life.dart)记录中。

在完整检出中运行 `python -I -B scripts/check_coupling.py --compare HEAD` 检查依赖方向。质量检查会列出有问题的引用路径。移动归档记录后，运行 `node --test scripts/documentation.test.mjs` 检查本地链接和历史索引。

## 提交与审阅

提交标题使用 `类型: 简短说明`，可带范围，例如 `fix: 修复课程时间显示`、`perf(reader): 加快文章首屏渲染`。支持 `feat`、`fix`、`perf`、`refactor`、`docs`、`chore`、`ci`、`test`、`build`、`style`、`revert`。重大变更可在冒号前加 `!`。Quality 检查 PR 和推送至 `main` 的新提交，跳过合并提交。推送前可在仓库根目录运行 `node scripts/check-commits.mjs origin/main..HEAD`。

1. 从最新 `main` 建立主题分支，先记录复现方法。一次提交集中解决一类问题，尽量将批量挪动文件与行为改动分开。
2. 说明变更动机、影响范围和实际验证环境。界面改动附上脱敏前后图，内容补充附原始出处。改动接口、数据格式或升级流程时写明旧数据如何处理及回退办法。
3. 提交前查看 `git diff --cached`。不要提交本地下载、临时脚本、账号资料、签名文件或构建缓存。引用第三方实现时保留来源、许可和适配说明。
4. 向 `main` 提交 PR。查看 [Quality](workflows/quality.yml) 的站点和 Flutter 结果，在 PR 中标明没有验证的部分。合并普通 PR 不会发布 Android 正式包。

后续方向见[维护计划](../docs/roadmap.md)。发版人员按[正式分发流程](../mobile/migration/cnb-release.md)单独操作。
