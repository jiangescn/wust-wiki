# WUST Wiki 维护速查

首次参与请看[协作指南](../.github/CONTRIBUTING.md)、[数据与代码边界](architecture.md)和[维护计划](roadmap.md)。完整架构与排障细节见 [维护手册与项目记录](./maintenance-handbook.md)，仓库全部说明文件清单见 [文档总目录](./documentation-catalog.md)。

## 当前技术基线

- **Web 站点**：Docus `5.13.0`、Nuxt `4.5.2`、Nuxt Content `3.15.2`。运行环境要求 Node.js `>=26.14.0 <27`、pnpm `12.26.0`，静态构建输出至 `.output/public/`。
- **Android 客户端**：`mobile/pubspec.yaml` 当前版本 `0.7.0+67`（Flutter `>=3.50.0`，验证版本 `3.50.4`）。教务、一卡通与校内业务全部由 Dart 实现（`mobile/lib/foundation/`、`mobile/lib/campus_card/`），Android 原生层处理设备能力、模型推理和安装交接。
- **认证与后端**：Web 端调用独立教务服务 `POST /api/academic` 与 `/api/course-grade-stats`。Android 端本机登录直连学校统一认证（支持 OTP 与本机通行密钥），SSO 与各业务 Cookie 分层管理。
- **结构化数据规模**：本科专业 22 院 76 卡。培养方案 333 条目录、404 个公开附件、4 份全校汇编。学科竞赛默认 2025 版 224 项（保留 2024 版 253 项）。武科大导航 12 类 78 项。俱乐部 21 条、校友博客 7 条。
- **正式下载**优先使用 CNB，R2 保留更新清单和备用包。[0.7.0 发布记录](../mobile/migration/release-0.7.0.md) · [Windows 模拟器](../mobile/README.md#windows-模拟器)

## 按任务找入口

| 维护任务 | 主要修改位置 | 参考说明 |
| --- | --- | --- |
| 维护网站访问统计 | [Nuxt 配置](../nuxt.config.ts) · [客户端插件](../app/analytics/vercel.client.ts) · [公开路径清单](../app/analytics/privacy.ts) | 仅 Vercel 生产构建注册插件，仅在 `https://wiki.wustacm.com` 启用。通过 [官方 Nuxt 接口](https://vercel.com/docs/analytics/quickstart) 过滤页面浏览事件，移除网址参数和片段。新增路径默认不统计，核对隐私后再加入清单。用 `node --test scripts/analytics.test.mjs` 回归。 |
| 管理 Android 发布缓存 | [发布工作流](../.github/workflows/android-release.yml) | 仅在 `main` 手动发布时启用 pnpm、Flutter SDK 和 Pub 缓存。标签发布直接下载依赖，避免每个版本重复保存。日常 Quality 保留缓存。 |
| 调整 Vercel 构建过滤 | [过滤脚本](../scripts/vercel-ignore.sh) · [部署配置](../vercel.json) | 与同分支上次成功部署比较。仅修改 `mobile/`、`docs/`、`.github/` 或根目录 `README.md`、`AGENTS.md` 时跳过。首次部署、同一提交重部署、历史不足时继续构建。GitHub Actions 独立运行。 |
| 调整新 Issue 的默认负责人 | [自动指派工作流](../.github/workflows/assign-issue.yml) | 主仓库新建 Issue 时追加 `@jiangescn`，保留已有负责人。重新打开时不触发。 |
| 修改文章正文、元数据与侧栏分类 | `content/`、`app/data/article-categories.ts`、`app/app.vue` | [手册第 4 节](./maintenance-handbook.md#4-文章导航与普通页面) · [文章目录说明](./article-directory.md) · [贡献指南](../content/contributing.md) |
| 修改首页入口与安卓下载卡片 | `app/data/wiki.ts`、`app/pages/index.vue`、`app/components/WikiAndroidDownload.vue` | [常用修改位置](./maintenance-handbook.md#42-常用修改位置) |
| 调整博客正文组件与排版样式 | `app/clarity/`、`app/utils/blog-prose.ts`、`app/assets/blog-components.scss` | [原版组件维护](./maintenance-handbook.md#5-原版组件与样式维护) · [blog-v3 说明](../vendor/blog-v3/README.md) |
| 补充本科专业卡片 | `app/data/majors.ts`、`content/1.campus/2.major.md` | [专业填写指南](./major-editing-guide.md) · [专业来源记录](./major-mvp-sources.md) |
| 归档与生成培养方案 | 本地 `docs/curricula/`、`docs/curricula-supplement.json` | [培养方案归档链路](./maintenance-handbook.md#62-培养方案归档链路) · [页面说明](./curricula-directory.md) |
| 更新学科竞赛年度目录 | `app/data/competitions-*.json`、`app/components/content/CompetitionDirectory.vue` | [竞赛目录说明](./competition-catalog-sources.md) |
| 维护导航、俱乐部与校友博客 | `app/data/navigation*.ts`、`app/data/coder/` | [导航来源](./navigation-sources.md) · [俱乐部来源](./coder-lab-sources.md) · [博客来源](./coder-blog-sources.md) |
| 维护三维校园、周边地图或美食页 | `CampusScene.client.vue`、`NearbyMap.client.vue`、`FoodDirectory.vue`、`server/utils/food-proxy.mjs` | [三维校园](./campus-model.md) · [周边地图](./nearby-map.md) · [美食接入](./food-integration.md) |
| 修改 Web 扫码登录、课表与成绩 | `SchoolAcademicQuery.vue`、`server/utils/academic-store.mjs` 及解析模块 | [统一认证协议](./academic-query.md) · [手册第 8 节](./maintenance-handbook.md#8-web-教务接口与会话) |
| 运维独立课表与教务后端 | `server/schedule-service.mjs`、`server/deploy/schedule/`、`scripts/package-schedule-service.mjs` | [后端部署说明](./schedule-deployment.md) |
| 修成绩、考试缓存与退出 | `mobile/lib/academic/`、`mobile/lib/foundation/academic/` | [数据边界](architecture.md)、[回归](../mobile/migration/release-0.7.0.md) |
| 修校园查询表单与重试 | `mobile/lib/foundation_service_page.dart`、`school_service_result.dart`、`school_service_privacy.dart` | [隐私约定](../.github/SECURITY.md) |
| 修一卡通、账单或宿舍电费 | `mobile/lib/campus_card/` | [移动端说明](../mobile/README.md) |
| 修改 Android 认证或洗衣关注 | `mobile/lib/foundation/`、`mobile/lib/academic/laundry_preferences.dart`、`mobile/lib/laundry/` | [移动端说明](../mobile/README.md) · [接口总册](../mobile/migration/api.md) |
| 修改 Android 界面、课表或离线阅读器 | [按功能找源码](architecture.md#多人并行改功能)、[移动端说明](../mobile/README.md) | [界面和源码入口](./maintenance-handbook.md#91-界面和源码入口) |
| 构建与发布 Android 更新 | `mobile/scripts/`、`.github/workflows/android-release.yml` | [Android 构建与更新](./maintenance-handbook.md#10-android-构建交付与更新) |
| 查阅演进历史与待办边界 | [早期专题](./archive/) · [安卓按版本查找](../mobile/HISTORY.md) | [变更记录](./maintenance-handbook.md#12-项目变更记录) · [差异与待办](./maintenance-handbook.md#13-文档差异与待补记录) |

## 共用脚本

- 浏览器回归统一使用 [browser.cjs](../scripts/qa/browser.cjs) 管理 Edge、预览地址和退出清理。各场景保留自己的页面操作与断言。
- 培养方案构建和公开附件校验共用[学校来源判定](../scripts/curricula-source.mjs)。
- 安卓构建、验包和发布共用 [release_artifacts.py](../mobile/scripts/release_artifacts.py) 的架构、命名和摘要函数。[阅读器校验](../mobile/scripts/reader_bundle.py)统一检查资源名和内容。执行 `python -I -B mobile/scripts/test_release_checks.py` 可用模拟包检查两个发布通道的命名和校验规则。

## 站点环境变量

本地开发使用[默认配置](../nuxt.config.ts)即可。需要覆盖时，只把用到的行复制到仓库根目录的 `.env`，生产环境在部署平台设置。验证值留空时不启用对应功能。

```dotenv
NUXT_SITE_URL=https://wiki.wustacm.com
NUXT_BING_SITE_VERIFICATION=
NUXT_INDEXNOW_KEY=
NUXT_PUBLIC_DORMITORY_EMBED_URL=https://dorm.wustacm.com/embed
NUXT_PUBLIC_FOOD_API_BASE=/api/food
# 默认沿用站点锁定版本。取消下一行的注释可跟随最新模型，设为空值可切换到本地教一楼模型。
# NUXT_PUBLIC_CAMPUS_MANIFEST_URL=https://models.wust.club/campus/latest.json
```

宿舍查询使用嵌入页地址 `/embed`。搜索引擎验证步骤见[仓库说明](../README.md)。

## 常用开发与检查命令

在仓库根目录执行（注意 `typecheck` 与 `generate` 会改写 `.nuxt/`，执行前请关闭共享目录的 `pnpm dev`，或改用 `node scripts/dev-preview.mjs` 隔离预览）：

```powershell
# 安装与启动开发
pnpm install --frozen-lockfile
pnpm dev

# 按改动范围运行校验
pnpm check
pnpm check:curricula:public
pnpm typecheck
pnpm generate
pnpm check:site
pnpm check:academic
pnpm check:schedule

# 预览静态生成产物
$env:PORT = '4178'
pnpm preview:static
```

浏览器自动化回归脚本（`scripts/qa-*.cjs`）依赖本机 Playwright 与 Edge，运行前将环境变量 `WIKI_QA_URL` 指向已启动的预览地址（详见 [验证矩阵](./maintenance-handbook.md#111-按改动选择检查)）。

公开检出按[公开仓库验证](curricula-directory.md#公开仓库验证)检查附件。`pnpm check:curricula` 用于有采集归档的维护环境。安卓开发见[离线测试](../mobile/README.md#跑测试)、[本地预览](../mobile/README.md#构建本地预览包)和[正式分发](../mobile/migration/cnb-release.md)。

## 关键维护约束

1. **排版与组件作用域**：普通文章使用 `::blog-` 前缀组件。保留 `.blog-components .article.md-tech` 正文容器、`BlogInlineCodeBridge.vue` 行内代码桥接以及 `:where(.blog-components)` 低优先级样式包装。
2. **导航与无障碍**：左侧文档树必须保留递归 `exact: true` 精确高亮。右侧长目录只保留单层滚动容器。所有新增动效需兼容 `prefers-reduced-motion`。
3. **资料真实性**：主修、专项、辅修、微专业和历史年级方案分开归档。来源年份按原件落款记录，不用抓取或下载日期代替。未知联系方式、楼栋或域名保持留空或 `待核实`。
4. **会话与凭据安全**：Web 七天课表缓存与教务登录态独立。Android 遇到明确密码错误、账号锁定或密码过期时立即停止自动重试并清除失效密码。任何密钥、签名证书和真实个人学业数据均不进入版本库。
5. **本地构建产物保护**：若本地将 `dist` 设为指向 `.output/public` 的目录联接，重新运行 `pnpm generate` 前请先备份 `dist/android` 下的本地安装包交付物。
