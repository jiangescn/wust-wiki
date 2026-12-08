# WUST Wiki 维护速查

基线：2026-12-01。详细操作见 [维护手册与项目记录](maintenance-handbook.md)，逐文件入口见 [文档总目录](documentation-catalog.md)。

## 当前状态

- Web：Docus 5.13.0、Nuxt 4.5.2、Content 3.15.2；Node >=26.14 <27、pnpm 12.26.0（2026-12-08 验证），静态输出 `.output/public/`。
- Android：`mobile/pubspec.yaml` 为 `0.6.16+41`。业务在 `mobile/lib/foundation/`，Java 提供系统能力；Swift 目录用于追溯。
- 教务：Web 调用独立 `/api/academic`；Android 本机入口直接连接学校，统一认证 SSO 与各业务 Cookie 分层保存。
- 培养方案：333 个目录条目、403 个公开附件、4 份全校汇编。关联材料含历史和专项，不等于当年完整方案覆盖数。
- 竞赛：默认 2025 版 224 项，另保留 2024 版 253 项。俱乐部 21 条、博客 7 条。
- `dist` 指向 `.output/public`，重新生成前备份 `dist/android`。

## 按任务找入口

| 要做的事 | 修改入口 | 详细说明 |
| --- | --- | --- |
| 改文章、元数据、侧栏 | `content/`、`content.config.ts`、`app/app.vue` | [手册第 4 节](maintenance-handbook.md#4-文章导航与普通页面)、[贡献指南](../content/contributing.md) |
| 改首页和下载卡片 | `app/data/wiki.ts`、`app/pages/index.vue`、`WikiAndroidDownload.vue` | [文件定位](maintenance-handbook.md#42-常用修改位置) |
| 调整正文组件和排版 | `app/clarity/`、`app/utils/blog-prose.ts`、`app/assets/blog-components.scss` | [组件维护](maintenance-handbook.md#5-原版组件与样式维护)、[blog-v3 迁移](../vendor/blog-v3/README.md) |
| 补本科专业 | `app/data/majors.ts`、`content/1.campus/2.major.md` | [填写指南](major-editing-guide.md)、[来源](major-mvp-sources.md) |
| 补培养方案 | 本地 `docs/curricula/`、`docs/curricula-supplement.json` | [归档链路](maintenance-handbook.md#62-培养方案归档链路)、[页面说明](curricula-directory.md) |
| 更新竞赛年度 | `app/data/competitions-*.json`、`CompetitionDirectory.vue` | [竞赛来源](competition-catalog-sources.md) |
| 补导航、俱乐部、博客 | `app/data/navigation*.ts`、`app/data/coder/` | [导航来源](navigation-sources.md)、[博客来源](coder-blog-sources.md) |
| 维护美食接口 | `FoodDirectory.vue`、`server/utils/food-proxy.mjs` | [美食接入](food-integration.md) |
| 改周边地点或地图 | `app/data/nearby.ts`、`NearbyMap.client.vue`、`NearbyPlaces.vue` | [地图说明](nearby-map.md) |
| 修 Web 登录、课表、成绩 | `SchoolAcademicQuery.vue`、`server/utils/academic-store.mjs` 及对应解析模块 | [教务协议](academic-query.md)、[手册第 8 节](maintenance-handbook.md#8-web-教务接口与会话) |
| 维护教务部署 | `server/schedule-service.mjs`、`deploy/schedule/`、打包脚本 | [部署记录](schedule-deployment.md) |
| 修 Android 认证或校园业务 | `mobile/lib/foundation/` | [接口总册](../mobile/migration/api.md)、[统一认证](../mobile/migration/unified-0.6.3.md) |
| 改 Android 课表或本机课 | `week.dart`、`personal_schedule.dart`、`course_editor.dart` | [移动端说明](../mobile/README.md)、[源码地图](maintenance-handbook.md#91-界面和源码入口) |
| 改阅读器、主题、动效 | `article_reader.dart`、`archive_motion.dart`、`wiki_motion.dart` | [布局记录](../mobile/reference-layout.md)、[动效研究](../research/wenku8-flutter-motion-audit-2026-11-23.md) |
| 构建或发布 Android | `mobile/scripts/`、`.github/workflows/android-release.yml` | [构建与更新](maintenance-handbook.md#10-android-构建交付与更新) |
| 查过往变化或冲突说明 | `research/`、`mobile/migration/`、来源文档 | [变更记录](maintenance-handbook.md#12-项目变更记录)、[差异表](maintenance-handbook.md#13-文档差异与待补记录) |

## 常用命令

在项目根目录执行 Web 命令，生成相关操作串行运行：

```powershell
pnpm install --frozen-lockfile
pnpm dev
```

按改动范围选用检查：

```powershell
pnpm check:content
pnpm check:xupt
pnpm typecheck
pnpm generate
pnpm check:curricula
node scripts/check-competitions.mjs
pnpm check:academic
pnpm check:schedule
```

静态预览：

```powershell
$env:PORT = '4178'
pnpm preview:static
```

Android 先在根目录生成网页和随包资源，再在 `mobile/` 执行 Flutter。完整顺序见手册第 10 节。浏览器 QA 使用 `WIKI_QA_URL` 指向实际服务；按功能选择 [验证矩阵](maintenance-handbook.md#111-按改动选择检查) 中的脚本。

## 必须保持的约定

- 普通文章用 `blog-` 前缀；保留正文渲染容器、行内代码桥接和 `:where(.blog-components)`。
- 左侧导航保留 `exact: true`；长目录只设一层滚动；尊重减少动态效果。
- 专业、专项、辅修、微专业和历史版本分别归档；来源年份不能用下载日期替换。
- Web 七天课表缓存与学校登录态独立；Android 业务过期先复用 SSO，明确密码拒绝后立即停止。
- `vendor` 来源快照与运行副本分别维护，部分 vendor 样式和插件仍参与构建。
- 本地原始归档、密钥和签名材料不随公共仓库发布。推送和部署按明确授权执行。

## 接手时优先核对

1. 当前分支和未提交修改，特别是其他任务正在维护的数据与文档。
2. `pubspec.yaml`、实际 APK 版本和更新清单是否对应。
3. 本地培养方案归档是否齐全，公开附件清单是否与目录一致。
4. 旧文档的 TGT、固定一天会话、Swift 构建与失效链接，统一参照手册差异表。
5. 校车 `invalid_schedule`、当前版本手机验收及未取得的培养方案，保留为具体待办。
