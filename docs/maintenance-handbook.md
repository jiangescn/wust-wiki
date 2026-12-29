# WUST Wiki 维护手册与项目记录

> 本文保存 2026 年 12 月初的维护记录。当前目录、测试、构建和正式更新请先看[维护速查](maintenance-index.md)、[移动端开发](../mobile/README.md)和[正式版分发](../mobile/migration/cnb-release.md)。

维护基线：2026-12-01，工作目录 `E:\blog\WUST wiki`。本文汇总 Web、教务后端、Android、资料归档、组件来源、验证和发布流程。按任务查找文件用 [维护速查](maintenance-index.md)，查阅全部文档用 [文档总目录](documentation-catalog.md)。

## 1. 项目组成与当前基线

### 1.1 三条运行链路

| 部分 | 入口与职责 | 产物或服务 |
| --- | --- | --- |
| Web Wiki | Docus 外壳、Nuxt Content 文章、结构化目录、浏览器工具 | `.output/public/`，正式站地址记录为 `https://wiki.wustacm.com` |
| 教务后端 | 学校认证、课表与成绩查询、服务端会话 | `server/schedule-service.mjs`，配置地址 `https://schedule.wiki.jianges.com` |
| Android | Flutter 四栏界面、本机 Dart 教务与校园业务、随包文章阅读器 | `mobile/`，包名 `com.wustacm.wiki`，更新源 `https://download.wust.club/wiki/latest.json` |

Web 静态生成不包含独立教务服务。美食页面的 `/api/food` 也需要代理。Android 的账号密码入口直接连接学校，保留的学校网页和微信入口调用 Wiki 教务后端。

### 1.2 文件核对结果

| 项目 | 本次工作区数值 | 依据 |
| --- | --- | --- |
| Node.js 要求 | `>=26.14.0 <27` | `package.json`，2026-12-08 更新 |
| pnpm | `12.26.0` | `packageManager`，2026-12-08 更新 |
| Docus / Nuxt / Nuxt Content | `5.13.0` / `4.5.2` / `3.15.2` | `package.json` |
| Nuxt UI / Vue | `4.11.1` / `3.5.42` | `package.json` |
| Web 包版本字段 | `0.1.0` | 与 Android 发版号独立 |
| Android 源码版本 | `0.6.16+41` | `mobile/pubspec.yaml` |
| Android 构建工具 | Flutter `3.50.4`、JDK `17`、SDK `36`、NDK `28.2.13676358` | Android release 工作流 |
| Wiki Markdown 文件 | 31 份，含首页及被排除的开篇 | `content/` 实际文件 |
| Coder 俱乐部 / 博客 | 21 / 7 条 | `app/data/coder/labs.json`、`blog.json` |
| 培养方案学院目录 | 333 个专业与项目条目 | `app/data/curricula.json` 的 `records` |
| 本科目录 | 173 条，153 条关联材料，26 个学院或项目分组 | 当前目录包含历史、专项、辅修、微专业 |
| 研究生目录 | 160 条，160 条关联材料，21 个学院分组 | 与本科招生专业不一一对应 |
| 全校汇编 | 4 份，247 项跨版本目录 | `collections` 独立保存，66 + 25 + 66 + 90 |
| 培养方案公开附件 | 403 个去重文件，清单合计约 701.70 MiB | `docs/curricula-public-manifest.json` |
| 竞赛目录 | 2025 版 224 项，2024 版 253 项 | 两版 JSON 及来源文档 |
| 文档清单 | 主工作区及 Foundation 参考库 192 份，隔离副本 82 份 | 不含本次新建维护文档，见文档总目录 |

“关联材料”包括完整方案、历史方案、课程清单和阶段模板。该数量不等于当年普通本科完整培养方案覆盖数。`curricula.json` 和补充清单的 `checked` 仍写 `2026-10-02`，其中已有 11 月和 12 月增补，不能用这个字段判断最后一次资料更新。

在根目录重新统计目录与附件：

```powershell
@'
const fs = require('node:fs');
const data = JSON.parse(fs.readFileSync('app/data/curricula.json', 'utf8'));
const files = JSON.parse(fs.readFileSync('docs/curricula-public-manifest.json', 'utf8'));
for (const level of new Set(data.records.map(row => row.level))) {
  const rows = data.records.filter(row => row.level === level);
  console.log(level, { records: rows.length, withDocuments: rows.filter(row => row.documents.length).length });
}
console.log({ records: data.records.length, collections: data.collections.length,
  files: Object.keys(files).length, MiB: Object.values(files).reduce((sum, file) => sum + file.bytes, 0) / 1048576 });
'@ | node
```

### 1.3 工作区与独立仓库

主仓库维护网站、移动端和公开资料。`WUSTFoundation-android/` 是独立 Git 仓库及 Swift 行为参考；`artifacts/bing-search-discovery/` 是另一份独立 Git checkout。它们的历史和分支分别管理。

本次整理前，主工作区已经存在大量已修改文件和未跟踪资料。维护操作应先查看 `git status --short` 和目标文件差异，提交时按任务选择文件。不要用旧提交整体覆盖工作区。

`dist` 是指向 `.output/public` 的目录联接。`dist/android` 内的本地交付文件可能随静态生成目录一起被重建，生成前应复制到联接之外的备份位置。

## 2. 文件职责与资料保存位置

| 目录或文件 | 维护内容 | 更新方式 |
| --- | --- | --- |
| `content/` | 公开文章、页面元数据和组件调用 | 编辑 Markdown，验证路由与渲染 |
| `app/pages/` | 首页、列表、特定页面及文档外壳 | 修改页面装配，保留已有路由 |
| `app/components/content/` | 目录、卡片、课表、成绩、美食等正文功能 | 优先使用现有组件和数据接口 |
| `app/data/` | 专业、导航、俱乐部、博客、竞赛、培养方案和地点 | 同步来源文档及相应数量断言 |
| `app/clarity/` | blog-v3 运行副本 | 修改适配处并核对迁移清单 |
| `app/xupt/` | 西邮 Wiki 运行副本 | 保留原版样式和动画，运行来源检查 |
| `vendor/` | 固定上游源码、样式、插件和迁移清单 | 先比较上游差异；部分样式与插件仍直接参与构建 |
| `server/` | 开发 API、教务服务、公开美食代理 | 区分 Nuxt API 与独立服务入口 |
| `deploy/schedule/` | 后端镜像、Compose、OpenResty 与证书续期模板 | 与实际部署环境一起核对 |
| `mobile/lib/` | Flutter 界面、状态、缓存、更新器 | 按 Dart 源码修改 |
| `mobile/lib/foundation/` | 认证、HTTP、Cookie、教务和校园业务 | 当前业务修复入口 |
| `mobile/android/` | Keystore、图像、二维码、文件、PDF、WebView | 仅平台能力及 Android 构建配置 |
| `mobile/migration/` | 接口合同、迁移版本、决策记录 | 变更接口时同步总册和分册 |
| `mobile/verification/` | 按版本保存的验证记录 | 保存环境、样本量、错误码和脱敏结果 |
| `public/files/` | 对外分发的原件 | 只放明确允许公开的附件 |
| `docs/curricula/` | 原始培养方案归档、学院 README、覆盖表、原件 | 本地维护，已被 Git 忽略 |
| `docs/` | 维护约定、来源、公开清单 | 与相关实现同步 |
| `research/` | 调研、方案比较、查找过程和后续核对 | 按日期保留结论及其适用版本 |
| `sources/` | 用户材料及正文采用位置说明 | 保留文件年份和出处 |
| `scripts/` | 检查、数据生成、开发启动、打包与浏览器 QA | 按变更范围选择运行 |
| `.cache/`、`.data/` | 本机验证、临时文件与状态 | 不作为公共仓库交付内容 |

公开仓库依靠生成好的培养方案目录及白名单附件即可构建。重新运行 `build:curricula`、归档比对或恢复原件，需要维护者本地的 `docs/curricula/`。备份时应同时保留归档、补充清单和公开文件映射。

`.gitignore` 另排除 APK、签名材料、环境文件、数据库、HAR、`WUSTFoundation-android/` 和本地 `docs/academic-password-api.md`。索引中的“本地资料”链接在普通 clone 中可能不存在。

## 3. 本地开发和构建

### 3.1 Web 开发

在项目根目录运行：

```powershell
node --version
pnpm --version
pnpm install --frozen-lockfile
pnpm dev
```

使用终端实际输出的地址。开发服务热更新，静态预览读取已经生成的文件。端口不能绑定时先查进程占用和 Windows 排除端口，再选择可用端口。

### 3.2 静态生成与预览

先备份 `dist/android` 中需要保留的本地产物。确认没有其他开发或类型检查任务正在写同一 `.nuxt` 目录，再依次执行：

```powershell
pnpm check:content
pnpm check:xupt
pnpm typecheck
pnpm generate
$env:PORT = '4178'
pnpm preview:static
```

`4178` 是示例端口。构建输出为 `.output/public/`，`scripts/serve-static.mjs` 负责本地静态服务及美食只读代理。`pnpm build` 构建 Nitro 服务，`pnpm preview` 预览该构建；二者用途与纯静态预览不同。

只改维护 Markdown 时检查内容、文件链接与事实即可。更改组件、配置或数据时执行相关应用检查。不要修改 `.nuxt/`、`.output/` 或 `node_modules/` 来修源码问题。

### 3.3 配置入口

| 配置 | 位置 | 生效点 |
| --- | --- | --- |
| 网站地址 | `NUXT_SITE_URL`、`.env.example`、`nuxt.config.ts` | 生成站点时核对 |
| 教务后端 | `public.scheduleApiBase`、`NUXT_PUBLIC_SCHEDULE_API_BASE` | 静态生成时固化；本地登录模板模式使用本机 API |
| 美食代理 | `NUXT_PUBLIC_FOOD_API_BASE`，默认 `/api/food` | 页面请求的 API base |
| 宿舍桥接 | `NUXT_PUBLIC_DORMITORY_EMBED_URL`，默认 `https://dorm.wustacm.com/embed` | 指向嵌入桥接页 |
| 登录实验 | `WIKI_LOGIN_TEMPLATES`、开发启动器 | 明确开启才使用开发认证接口 |
| 静态预览端口 | `PORT` | 启动预览时读取 |
| 浏览器 QA 地址 | `WIKI_QA_URL` | 指向实际运行的预览服务 |

当前主工作区 `nuxt.config.ts` 的 `site` 仅显式设置名称，`llms.domain` 回退为 localhost。SEO 隔离副本的配置不能直接视为本目录已合入；发布前核对实际 checkout 和构建环境中的站点地址。

依赖升级同时核对 `pnpm-lock.yaml`、`pnpm-workspace.yaml` 里的 Content 统一版本，以及 `patches/docus@5.13.0.patch`、`patches/plain-shiki.patch`。

## 4. 文章、导航与普通页面

### 4.1 内容模型

`content.config.ts` 分别定义首页 `landing` 和正文 `docs`。正文集合排除 `index.md` 与暂时隐藏的 `0.overview.md`。文件数字前缀只决定排序，例如 `content/1.campus/3.accommodation.md` 对应 `/campus/accommodation`。

最小文章头：

```yaml
---
title: 条目名称
description: 页面解决的问题
status: draft
---
```

`draft` 仍生成公开页面。核对并补齐关键内容后改为 `published`，填写实际内容更新日期 `updated: 'YYYY-MM-DD'`。首页最近更新筛选已发布且带日期的条目；来源文件年份另写在正文。

本次仍为草稿的文件：校园趣闻、反馈、学习概览、生活概览、快递外卖和友情链接。专业、住宿、入学、反诈、必备 APP、课表、成绩、培养方案、竞赛、小组、社团、兴趣群、美食、周边等文件已标为 `published`。页面状态与资料完整性分别维护。

### 4.2 常用修改位置

| 任务 | 入口 |
| --- | --- |
| 首页卡片与顶部分类 | `app/data/wiki.ts`、`app/pages/index.vue` |
| Android 下载卡片 | `app/components/WikiAndroidDownload.vue` |
| 全部文章 | `app/pages/articles.vue` |
| 全站外壳、搜索、导航查询 | `app/app.vue` |
| 左侧草稿颜色 | `app/components/docs/DocsAsideLeftBody.vue` |
| 普通正文渲染 | `app/pages/[[lang]]/[...slug].vue`、`app/utils/blog-prose.ts` |
| 文章补充入口与侧栏插槽 | `app/components/docs/DocsArticleAside.vue` |
| 主题与局部样式 | `app/app.css`、`app/assets/`、`app/app.config.ts` |
| 锚点滚动 | `app/plugins/anchor-scroll.client.ts` |
| 投稿规范 | `content/contributing.md`、`templates/article.md` |

左侧导航保留递归 `exact: true`，防止父路径与子路径同时高亮。非当前页草稿使用弱化颜色，当前页仍正常高亮。长目录由外层侧栏内部滚动，不增加嵌套滚动容器。

新增校园事实时记录校区、适用年份和来源。未知联系人、群号、地址、官网保持空白。学校政策与费用优先引用对应通知；个人经验按发生时间和场景书写。

正文站内链接用页面路径；图片放在 `public/images/`，URL 从 `/images/` 开始。页面上已有的反馈入口统一到本项目 Issues，维护说明不另造联系方式。

## 5. 原版组件与样式维护

### 5.1 blog-v3

固定来源提交为 `f6ea97d745517feb52f0c100e89acb36f0adc12f`。运行副本在 `app/clarity/`，来源在 `vendor/blog-v3/`，逐组件记录在其 `migration-manifest.json`。

27 个正文组件包括 Alert、Badge、Blur、CardList、Chat、Copy、EmojiClock、FeedCard、FeedGroup、Folding、Key、LinkBanner、LinkCard、MdTitle、Mermaid、MusicScore、Pic、Poetry、ProseA、ProseCode、ProsePre、ProseTable、Quote、Tab、Timeline、Tip、VideoEmbed。BlogHeader 另行装配。

普通文章使用 `::blog-tab`、`::blog-pic` 等带前缀名称。`/blog-components` 和 `/previews/example` 共用完整示例页面，显式映射原名称。两种场景的基础 Markdown 映射共用 `app/utils/blog-prose.ts`。

维护时保留以下适配：

- 正文容器 `.blog-components .article.md-tech` 和关闭默认 Prose 的配置。段落与标题组件仍需要保留，Chat、Timeline 依赖段落插槽。
- `BlogInlineCodeBridge.vue` 把 Content 行内代码插槽转换为原组件的 `code` 属性。
- BlogHeader 使用 `useBlogComponentConfig`，隔离 Docus 同名配置。
- `rehype-meta-slots` 提取侧栏与许可内容，由页面或 `DocsArticleAside` 渲染。
- 样式作用域使用 `:where(.blog-components)`，避免增加优先级后覆盖徽章图片高度和代码行号留白。
- KaTeX CSS 与实际渲染器版本匹配；当前基线为 `0.16.47`。
- Tippy 基础 CSS 先于博客样式加载。FeedCard 字体、圆角、内边距和背景只在浮层局部恢复。
- FeedCard 日期可选，只有实际值才显示；`mouseenter focusin` 让键盘聚焦也能打开浮层。
- Shiki 远程模块经 alias 指向本地包。新增图标同时核对 `nuxt.config.ts` 的客户端图标收集范围。
- Mermaid、乐谱、灯箱保留原库、按需加载及深色重绘；不要把同名自写组件替换进去。

示例页在窄屏把目录移到正文前并默认折叠，辅助侧栏移到正文之后。正文和交互插槽只渲染一次。外部图片、视频和音色分别依赖各自源站。

### 5.2 西邮 Coder 与专业卡片

西邮 Wiki 固定提交 `f1ba156d8f91374422921df51a9bc26703c298ab`。当前迁移清单含 14 个组件，包含后来加入的 LinkList。`check:xupt` 核对源码快照、运行副本和保留的样式块。

俱乐部由 `WustLabList.vue` 装配武科大名单，直接复用 LabItem、BlurCard 与 Link。博客由 `WustBlogList.vue` 装配 blog-v3 FeedCard；原 XUPT BlogCard 作为参考实现保留。武科大俱乐部按数据顺序展示；博客保留随机排序与 `?shuffle=false`。不要按早期研究笔记恢复自写翻面按钮。

必备 APP 页的 `AppDirectory.vue` 使用原版 LinkList；Link 已适配 `/` 开头的本地图片路径。专业卡片复用 BlurCard，在 `MajorCards.vue` 中维护网格和字段标签。

组件有实质适配时更新迁移清单和来源说明。哈希变动先解释差异，再更新记录。

### 5.3 复用分类与许可

| 模块 | 实际接入 | 许可入口 |
| --- | --- | --- |
| blog-v3 正文、交互库 | 直接复用，增加类型、插槽、配置和样式边界适配 | `vendor/blog-v3/README.md`；代码 MIT，示例正文自述 CC0 |
| 西邮 Coder | 原版组件、样式和动画，武科大数据装配 | `vendor/xupt-wiki/README.md`、许可证 |
| CO 导航 | 原布局和样式结构，Vue 与主题适配 | `vendor/xupt-nav/README.md`，GPL-3.0 |
| 食堂客户端 | 复用匿名 HTTP 客户端，目录界面自行装配 | `vendor/eat-in-wust/README.md` |
| 周边地图 | 直接使用 MapLibre；列表、筛选和 Vue 生命周期适配 | `docs/nearby-map.md`、BSD-3-Clause 声明 |
| Android 学校业务 | 从 WUSTFoundation 协议和行为移植为 Dart | `mobile/licenses/WUSTFoundation-NOTICE.md`、AGPL-3.0 |
| Android 动效 | 复用或适配 Wenku8_Flutter 的时序与组件 | `mobile/reference-layout.md`、动效研究记录及移动端许可 |

文章、字体、图片、地图数据分别保留各自来源和许可。总入口是 [第三方声明](../THIRD_PARTY_NOTICES.md)。

## 6. 专业、培养方案与竞赛资料

### 6.1 本科专业卡片

先读 [填写指南](major-editing-guide.md) 和 [来源记录](major-mvp-sources.md)。基线按 2026 招生计划维护 22 个学院、76 张卡片，与培养方案目录的历史和专项条目计数不同。

同步维护 `content/1.campus/2.major.md`、`app/data/majors.ts` 和 `scripts/qa-major.cjs`。原学院分类、简称和备注表保留。卡片无图标，桌面五列，中屏三列，手机两列。

学院地址、办公地点与专业上课楼分别保存。`location`、`locationSource`、`teachingBuilding` 的含义不能互换；新生宝典的教学楼表按 2024 年黄家湖场景记录。当前 `MajorCards.vue` 背面显示“所属学院”和“教学楼”，读取 `teachingBuilding`。材料学院网址固定采用用户指定的 `https://cl.wust.edu.cn/`。

### 6.2 培养方案归档链路

```text
官方文件或用户提供材料
  → docs/curricula/ 原件、学院 README、CSV 与原始清单
  → docs/curricula-supplement.json 的明确补充映射
  → scripts/build-curricula-catalog.mjs
  → app/data/curricula.json
  → docs/curricula-public-manifest.json
  → public/files/curricula/ 白名单副本
  → /study/status 与移动端随包目录
```

`CurriculumDirectory.vue` 默认本科，按学院平铺，支持层次切换、关键词、版本、仅有资料、学院定位和其他版本展开。PDF 可定位正文物理页，下载保持完整原件；DOC、DOCX、XLS、XLSX 按实际格式处理。

归档一份新材料的步骤：

1. 记录发布页、原始附件地址、发布日期及正文年级。原件名称与正文不同，按正文确定专业并记录差异。
2. 核对专业或项目名称、课程、学分与学期。区分完整方案、课程表、拟开设清单、专业介绍和制定模板。
3. 保存原始字节、大小和 SHA-256。检查 PDF 页数与正文起始页；Office 文件核对实际签名和压缩包结构。
4. 把本科主修、历史专业、产业计划、卓越计划、强基阶段模板、辅修和微专业分开。研究生区分学术、专业学位及硕博类别。
5. 在补充清单登记 `path`、`title`、`version`、`sources`、`bytes`、`sha256` 和实际需要的页码、专业关联。相同文件以哈希去重；`relatedColleges` 可复用已核对的跨学院材料。
6. 执行 `pnpm build:curricula` 和 `pnpm check:curricula`，查看生成差异，确认没有额外公开聊天记录、压缩包或未列入清单的原始网页。
7. 验证目录搜索、版本筛选、页码定位、下载后缀与文件哈希。更改移动端资料时再生成 native data 和阅读器。

`documents` 关联学院与专业，`collections` 保存全校汇编及其原目录。一个专业可关联多份文件，一份文件也可关联多个专业；附件数、目录条目数和主修覆盖数需要分别统计。

### 6.3 最近的归档结论

11 月 30 日和 12 月 1 日的跟进记录留在本地研究目录。公开增补流程见[培养方案页面](curricula-directory.md)。

| 材料 | 归档处理 |
| --- | --- |
| 2017 级本科历史压缩包 | 93 份 PDF；按首页和课程表核对专业，保留历史年份；“会计学”文件名与人力资源管理正文不符 |
| 2026 级电子信息学院 5 份 PDF | 电子信息类、集成电路及三个专项分开；电子信息类内两个专业定位不同正文页 |
| 资源与环境 2025 版研究生汇编 | 71 页，按 12 个方案标题及物理页码关联 |
| 马克思主义学院 2024、2025 版材料 | 保留各 DOC、DOCX 的正文名称、代码、学分及课程表 |
| 香涛 2022 级强基模板 | 五类第一阶段课程，第二阶段待学生与导师制定，归为阶段模板 |
| 2020—2022 级辅修附件 | 15 份附件中 14 个不同文件，关联 5 个辅修专业；工商管理重复哈希合并，国贸年级冲突保留 |
| 2024、2025、2026 微专业清单 | 分别列 18、20、27 个拟开设项目；保留各年清单，与有学分、学期的方案分开 |
| 2024 级资源智能提取双学士 | 与另一个含 2025 级课程表的 PDF 为不同文件；旧记录中的跨文件版本冲突推断已被纠正 |
| 2018 级网络工程中外合作 | 首页与中间软件工程产业计划表头冲突，保留课程适用性待核记录 |
| 新增本科专业、学院介绍与招生问答 | 可补官方线索；缺课程学分和学期时保持完整方案缺口 |

页面为了简洁隐藏部分来源标签，原始元数据仍保留。不要把展示标题的清理结果反写成原件标题或认证年份。

### 6.4 竞赛目录

默认使用学校 2025 年更新目录，保留 2024 年历史选择。2025 年计数为 A1 3、A2 25、B1 83、B2 73、C 40；2024 年为 A1 3、A2 17、B1 88、B2 65、C1 61、C2 19。

维护入口为两版 `app/data/competitions-*.json`、`competition-official-urls.json`、`CompetitionDirectory.vue` 和 [来源说明](competition-catalog-sources.md)。官网映射以 2024 序号保存，2025 条目仅在名称完全一致时沿用；当前沿用 143 项，其余 81 项留空。

2025 版后 113 项未填面向对象，数据保留 `null`。名称接近但级别或主办方不同的竞赛分开保存；`ranked` 仅表示是否列入原表排行榜。

提取新版本时另存官方 PDF；`scripts/extract-competitions-2025.py` 依赖本地 pdfplumber。随后运行 `node scripts/check-competitions.mjs`，核对哈希、序号、分类、页码和空值。年份切换重置筛选，每次显示 20 项，筛选遍历整版目录。

## 7. 导航、俱乐部、生活服务

### 7.1 武科大导航

路由 `/navigation`，数据为 `app/data/navigation.ts` 和 `navigation-extra.ts`。现有来源记录维护 78 个入口，“发现更多”为 8 组 52 项。布局来源为 xupt-nav 固定提交 `22c863940ce888ae744929b8aaa205ff6c280f19`。

增加入口时同步名称、用途、URL、分组、本地 Lucide 图标和 [校园入口来源](navigation-sources.md) 或 [发现更多来源](navigation-discovery-sources.md)。保留 Wiki 外壳与主题，西邮的统计、联系和专属链接只留在快照。

### 7.2 俱乐部与博客

数据分别在 `app/data/coder/labs.json`、`blog.json`，补充前先核对 [博客资料来源](coder-blog-sources.md)。简介、备注、架构标识、RSS 和头像各有独立依据；友链添加日期不能当作 Wiki 收录日期。

博客头像优先采用主页声明的 icon。Chord 的既有图片选择保留来源说明。未知学院、年级、招新联系人和地址保持空白。检查群号复制、官网跳转、FeedCard 浮层和随机排序后的成员集合。

### 7.3 美食

`FoodDirectory.vue` 在客户端匿名读取公开 API，默认南苑食堂。先加载店铺，点击店铺后加载菜单；搜索、楼层与价格排序在对应层级处理。排行使用服务端顺序和游标，评价使用发布时评分。

卡片图片使用 thumbnail，详情和评价使用 medium，放大才取 displayUrl。`derivedCover` 是菜品衍生封面，评分次数与人数分别展示。无图保留版式，过期响应不能覆盖新筛选结果。

`server/utils/food-proxy.mjs` 只允许固定上游的公开 GET，不转发 Cookie 或 Authorization。Nuxt 开发 API 与静态预览共用此模块。纯静态托管需要另配同源转发；仅上传 `.output/public` 不包含该代理。配置与验证见 [美食接入](food-integration.md)。

### 7.4 周边地图

`NearbyPlaces.vue` 管列表，`NearbyMap.client.vue` 管 MapLibre 生命周期和主题，`app/data/nearby.ts` 管地点。现有说明记录 15 个普通地点，默认显示黄家湖与青山两个校区；洪山原始资料保留但默认不展示。

地图每次进入默认亮色，独立于 Wiki 主题；支持手动切换、选点、分类、搜索、聚合和查看全部。校区标记不进入普通地点聚合，也不随搜索消失。加载失败保留列表和来源。

坐标统一 WGS84，字段顺序为 `[经度, 纬度]`。OSM 区域中心、Wikidata 建筑参考点与真实入口分别记录；不混入高德或百度坐标。保留 MapLibre 原生署名、OpenFreeMap、OpenMapTiles 和 OpenStreetMap 链接。

### 7.5 宿舍与新生资料

Web 宿舍入口使用 `dormitoryEmbedUrl` 的桥接页。Android 的 `dorm.dart` 展示查询界面，验证码由受限 WebView 中的官方服务呈现。新生材料的采用位置见 `sources/wust-2024-freshman-guide.md`；更新住宿、教学楼和入学文章时保留来源年份和校区。

## 8. Web 教务接口与会话

### 8.1 页面装配

`/study/curriculum` 经 `ScheduleCurriculum.vue` 装配 `AcademicSchedule.vue`、`SchoolAcademicQuery.vue` 和 `ScheduleBoard.vue`。`/study/grades` 使用 `GradeQuery.vue`，绩点计算器共享页面内成绩。旧 `/study/gpa` 跳转到合并页。

`/previews/schedule-login` 保留三种实验方式，旧 `ScheduleQuery.vue` 和 `/api/login-template` 保留兼容回归。当前正式接口合同见 [academic-query.md](academic-query.md)，本机旧密码接口记录见 `academic-password-api.md`（本地留档）。

### 8.2 请求和状态

请求为 `POST /api/academic`，JSON；取得会话后携带 `Authorization: Bearer <sessionToken>`，浏览器使用 `credentials: 'omit'`。

| 动作 | 关键输入 | 返回处理 |
| --- | --- | --- |
| `start` | 新客户端带 `sessionPolicy: "school"` | 保存令牌、显示二维码或学校认证链接 |
| `poll` | 同一令牌，可带学校会话策略 | 处理 waiting、scanned、authenticated、expired、needs_action |
| `inspect` | 同一令牌 | 恢复页面前核对服务端状态 |
| `query` | `resource: schedule` 或 `grades` | complete 返回结果；needs_adapter 表示解析需适配 |
| `logout` | 同一令牌 | 撤销服务端会话 |

二维码约三分钟有效；首次立即轮询，后续按至少约 3.1 秒的起始间隔串行发送。学校验证、错误或取消后按状态停止，不能并发堆积轮询。

### 8.3 存储期限分别处理

| 数据 | 位置与期限 |
| --- | --- |
| 学校 Cookie、续期凭据 | 服务端独立 Cookie jar；启用持久化时加密保存 |
| Wiki bearer | 浏览器按 API base 隔离保存；绑定创建时 Origin |
| 未持久化教务会话 | 认证后 24 小时 |
| 学校管理的持久化会话 | 由学校授权和续期结果判断，不沿用固定一天结论 |
| 服务端查询结果 | 每种资源短暂复用 60 秒 |
| Web 成绩 | 查询页内存；离页或退出清除 |
| 课表缓存 | 成功获取后固定七天；读取不续期，主动清理独立于退出登录 |

教务会话失效时，有学校续期凭据则换票并重查一次。要求重新验证时返回 401 并撤销会话；临时上游故障保留恢复机会。页面取消、退出、账号变化后的迟到结果不得恢复旧数据显示。

服务端持久化配置为 `SCHEDULE_SESSION_DIR` 与 `SCHEDULE_SESSION_KEY_FILE`，需成对配置。当前仓库 Compose 模板未列这两个变量和相应挂载，部署时需与实际实例核对，不能从模板推出当前实例已启用持久化。

### 8.4 课表与绩点规则

课表保留学校周次、节次和备注。间断节次分开绘制，重叠课程并列或展开，未知规则单列。缓存键为 `wust-wiki:schedule:v1`。2026—2027 第一学期按已记录的 2026-08-31 起点换算教学周，其他学期没有可靠起点时不套用旧值。

学校课表解析用 `kbtable` 列与 `周次(节次)`，忽略重复的 `kbcontent1` 副本。成绩页面实际端点 `cjcx_frm`、`cjcx_query`、`cjcx_list` 没有 `.do` 后缀，解析按表头映射，保留非数字成绩和重复考试记录。

绩点计算使用学校返回的绩点，按学分加权。按课程编号归组，优先补重学期，再按开课学期确定最新记录；先后不明由用户选择。零绩点正常计入，缺少有效学分或绩点的记录不计。计算结果不代替学校认定。

### 8.5 开发与后端维护

`pnpm dev:login` 和 `pnpm dev:login:lan` 启动本地登录实验；记录中的 Nuxt 端口为 3017，独立开发会话进程为 loopback 3019，实际以启动日志为准。独立进程避免 Nuxt 热更新丢失登录。

后端打包执行 `node scripts/package-schedule-service.mjs`。当前脚本固定输出 `.cache/schedule-release-20260924-1`，以白名单复制部署文件、HTTP 服务和认证解析模块。更改版本时同时核对脚本输出名、Compose 镜像名和发布记录。

历史部署位置：`139.224.226.170:2222`，`/opt/wust-schedule/current` 指向 `releases/`，容器 `wust-schedule`，Compose 项目名 `20260923-1`，只映射 `127.0.0.1:3018`，由 OpenResty 提供 HTTPS。证书配置和续期单元见 [部署记录](schedule-deployment.md)。其证书到期日和镜像版本是 2026-09-24 的记录，执行维护前读取实际值。

后端发布顺序为：保存当前镜像、配置、持久化目录和密钥备份；构建并检查新包；切换目标服务；检查健康、Host、Origin、认证与查询；记录回滚版本。仅重启目标服务，保留原网站与代理的其他虚拟主机。

## 9. Android 界面、数据与认证

### 9.1 界面和源码入口

| 功能 | 源码 |
| --- | --- |
| 四栏、路由和页面装配 | `mobile/lib/main.dart` |
| 周课表、选周、详情 | `week.dart` |
| 本机课程与课程编辑 | `personal_schedule.dart`、`course_editor.dart` |
| 今日课程与首页日程 | `daily_timeline.dart`、`home_agenda.dart` |
| 工具分组和固定 | `home_tools.dart` |
| 考试与手工倒计时 | `exam_schedule.dart`、`countdown.dart` |
| 成绩与计入选择 | `grade_results.dart`、`grade_selection.dart` |
| 主修学分进度 | `major_progress.dart` |
| 应用状态、课表缓存、远程兼容接口 | `academic.dart` |
| 学校账号输入 | `local_academic.dart` |
| 校园服务表单与业务界面 | `foundation_service_page.dart`、`campus_service_views.dart` |
| 实际认证和查询阶段 | `school_operation_status.dart`、`foundation/progress.dart` |
| 设置、低性能、初始页面 | `wiki_settings.dart` |
| 阅读器与原生工具 | `article_reader.dart`、`native_pages.dart` |
| 应用更新与下载网络 | `app_update.dart`、`update_transport.dart` |
| 动效和主题 | `archive_motion.dart`、`wiki_motion.dart`、`wiki_sticker_flight.dart`、`blog_surface.dart` |

首页、课表、校园、个人四栏保持固定。自定义课程可有多个时段，支持教学周集合和单次日期；教务刷新只更新学校数据，本机课程单独维护。今日课程与周课表读取一致的合并结果。

设置支持主题、低性能模式和启动打开课表。加载提示延迟 0.5 秒。通知可以直接阅读公开内容，需要认证的原文通过校方页面打开。

### 9.2 随包文章与平台能力

文章正文复用 Vue 渲染器及原组件，构建时从 `wiki-reader.zip` 提取离线内容，Android WebView 从 APK 中的 `assets/wiki-reader/` 按需加载 JS、CSS、路由和文章数据。Flutter 负责列表、工具、导航和课表。正文首帧准备并提交后再撤去占位，减少动态效果时直接显示。黄家湖校区示意图与教一楼外观图首次显示时下载，文章和原图查看器共用应用私有缓存。

地图瓦片、远程图片、外链视频、学校附件仍按实际网络加载。修改网站文章后，需要重新生成站点、native data、tools 和 reader，已有 APK 不会因网页源码改动而自动更新。

Android Java 提供 Keystore、AES、RSA、摘要、图像、二维码、文字解码、文件保存、PDF 与 WebView。0.6.0 起业务已迁入 Dart，当前 Flutter 构建无需 Swift 工具链。

### 9.3 Foundation 接口

统一入口 `FoundationApi.request(Map<String, dynamic>)`，默认实现 `DartFoundationClient(AndroidFoundationPlatform())`。动作包括 `login`、`inspect`、`query`、`logout`、`cancel`。失败抛 `FoundationException`，不返回伪造的空结果。

28 个资源分组如下：

| 分组 | resource |
| --- | --- |
| 教务 | schedule、grades、student、exams、credits、calendar、training-plan、raw-schedule |
| 通知 | notices、notice-detail、notice-file |
| 图书馆 | library、library-profile、library-loans、library-search、library-fines、library-requests、library-booklist、library-booklist-books |
| 校内服务 | shuttle、second-class |
| 洗衣 | laundry、laundry-shops、laundry-devices、laundry-sms、laundry-login、laundry-orders、laundry-order |

调用参数和返回以 [总册](../mobile/migration/api.md)、[教务分册](../mobile/migration/academic-port.md)、[校园与洗衣分册](../mobile/migration/campus-port.md) 为准。`library-search` 是原库书单目录名称筛选，不是全馆关键词检索。

通用返回包含 `rows`、`controls`、`actions`、`files`。同资源动作合并当前查询与控件，跨资源只带当前控件和动作参数，行级动作直接使用自己的 options。隐藏表单字段每次从学校新表单读取。

文件经系统保存或预览，Android 导出返回 `ok` 才算保存完成；用户取消是独立结果。短信必须由用户明确操作，不后台自动发送或重试。

### 9.4 统一认证与业务会话分层

统一认证负责确认身份，各业务保存独立 Cookie。有效业务会话直接复用；业务过期先由 SSO 取得一次性 ST，再建立业务会话；统一认证本身过期才读取已加密保存的密码。

| 存储键 | 含义 |
| --- | --- |
| `active-account` | 当前账号 |
| `password:账号` | 本机加密密码 |
| `union-session:账号` | 统一认证 Cookie |
| `dart-session:账号` | 教务业务会话，version 2 |
| `business-session:业务:账号` | 图书馆、校车或第二课堂 Cookie |
| `auth-blocked:账号` | 明确拒绝后阻止自动尝试的错误码 |
| 旧 `session:账号`、`tgt:账号` | 升级与清理时处理的兼容键 |
| 独立 laundry | 胖乖凭据，与学校退出分开 |

凭据继续采用 Android Keystore AES-GCM。旧 Swift 会话日期使用 2001 纪元，新 Dart 快照使用 Unix 毫秒；迁移时按对应格式读取，不能混用。

当前正式路径使用 authserver SSO 签发 ST。旧 `/lyuapServer` 配置端点在 0.6.3 核对时返回 404，旧 TGT provider 只保留兼容合同。四个 service 使用固定允许值，图书馆注册地址保留显式 `:443`。ST 仅在内存流转，业务 transport 不携带认证中心 Cookie。

### 9.5 失败、取消与状态

临时登录失败最多首次加四次重试，共五次。明确 `credentials_rejected`、`account_locked`、`password_expired` 或 `interactive_login_required` 立即停止。已拒绝密码被清除，并记录阻止标记；用户手动更新后才恢复自动流程。

验证码失败与密码失败分别处理。未知错误不能推断为密码错误，错误识别只读学校实际错误容器。并发恢复共享一次流程；手动登录先取消并等待旧操作收尾，防止迟到快照覆盖新账号。

`FoundationProgress` 记录 message、startedAt、activeCount、resource、attempt。页面显示实际阶段、等待秒数和尝试次数，八秒后提示仍在处理，不显示虚构百分比。请求编号和取消代次保证旧完成事件不会清掉新请求状态。

### 9.6 现有验证结论

0.6.1 的最终匿名滑块测量环境是 API 37 x86_64 模拟器、Flutter AOT profile：30 轮、34 张验证码，学校业务码 1 为 30 张；单张 30/34，首张 26/30，最多三张的轮成功数 30/30。四张为本地无可靠定位。定位阈值、轨迹实际等待与取消规则见 [滑块记录](../mobile/migration/slider-0.6.1.md)。

0.6.3 已有统一认证恢复、四个 service 取票、过期密码恢复、重启复用、图书馆和第二课堂只读查询的版本化记录。校车取票后解析返回 `invalid_schedule`，此项仍需适配。最终离线回归 93 项是该版本记录，不是 0.6.16 的重新验收结果。

## 10. Android 构建、交付与更新

### 10.1 本机构建顺序

在项目根目录，备份本地产物后执行：

```powershell
pnpm install --frozen-lockfile
pnpm generate
node mobile/scripts/build-native-data.mjs
node mobile/scripts/build-tools.mjs
python mobile/scripts/build-reader.py
```

进入 `mobile/`：

```powershell
flutter pub get
dart analyze lib test
flutter test
flutter build apk --release --target-platform android-arm64,android-x64
flutter build apk --release --target-platform android-arm64,android-x64 --split-per-abi
python scripts/verify-apk.py build/app/outputs/flutter-apk/app-release.apk build/app/outputs/flutter-apk/app-arm64-v8a-release.apk build/app/outputs/flutter-apk/app-x86_64-release.apk
```

Windows 带空格工具链路径遇到问题时，按移动端集成记录使用已确认的短路径或进程级配置。只处理确认属于本项目且空闲的 Gradle 进程。构建和验证串行执行。

`mobile/scripts/package-android.py` 从 `pubspec.yaml` 读取版本，向 `dist/android` 输出三个 APK、`WUST-Wiki-版本-source.zip`、verification Markdown 和 SHA256SUMS。它要求通用包和两个分架构包都已构建；验证 Markdown 当前复制自 `foundation-integration.md`，发版前应核对其业务验收版本。源码按目录白名单及 Git 忽略规则收集，不包含凭据、私钥和缓存。保留旧版交付文件。

### 10.2 自动发版

`.github/workflows/android-release.yml` 提供两个触发方式：

- 手动 `workflow_dispatch`：构建、测试、签名、生成更新产物并上传 Actions artifact。
- 推送 `android-vX.Y.Z` 标签：完成上述步骤后，发布 job 上传到 R2。

流水线使用锁定 pnpm 安装、生成阅读器、`flutter pub get --enforce-lockfile`、Flutter 测试和 ARM64/x86_64 分包。`publish-update.py stage` 从签名 APK 读取实际版本码、架构和哈希，核对标签与版本；公开下载校验完成后发布清单。

所需 Secrets 为 `R2_ACCESS_KEY_ID`、`R2_SECRET_ACCESS_KEY`、`ANDROID_KEYSTORE_BASE64`、`ANDROID_STORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`；变量为 `R2_ENDPOINT`。R2 桶为 `wust-wiki-downloads`，域名为 `download.wust.club`，`/wiki/latest.json` 绕过缓存。

更新版本时同步 `mobile/pubspec.yaml` 和 `mobile/release-notes.txt`。保持正式签名证书一致，各架构版本码递增。调试签名包与正式签名包的覆盖兼容性需要单独判断。

公开产物复核命令：

```powershell
python mobile/scripts/publish-update.py verify --release <本地发布文件目录>
```

该步骤需要 PATH 中的 Dart。断点续传涉及 `app_update.dart`、`update_transport.dart` 和 `download-update.dart`；检查暂停、断网、重启后对同一 APK 的续传，以及最终长度、哈希和签名。

### 10.3 发布记录字段

每次发版记录版本名、源码提交或工作区快照、各架构实际版本码、签名指纹、文件名、字节数、SHA-256、构建环境、测试结果、下载验证和旧版本回退位置。手机升级、登录恢复与业务查询各写实际结果。

## 11. 验证矩阵与故障定位

### 11.1 按改动选择检查

| 改动 | 自动检查 | 页面或业务验证 |
| --- | --- | --- |
| 维护 Markdown | 本地链接、文件路径、数字和版本一致性 | 阅读目录与步骤 |
| Wiki 正文 | `pnpm check:content` | 标题、表格、链接、图片、手机阅读 |
| blog-v3 或全局样式 | `check:content`、`check:xupt`、`typecheck`、`generate` | 两个示例路径、普通正文、首页、Coder；`qa-blog-layout.cjs` |
| Coder / FeedCard | 上述检查 | `qa-xupt.cjs`、`qa-feed-style.cjs` |
| 专业卡片 | 上述检查 | `qa-major.cjs` |
| 培养方案 | `build:curricula`、`check:curricula`、内容、类型、构建 | `qa-curricula.cjs`，附件哈希和页码 |
| 竞赛 | `node scripts/check-competitions.mjs`、内容、类型、构建 | `qa-competitions.cjs` |
| 地图 | 内容、类型、构建 | `qa-nearby.cjs`，真实瓦片、选点与失败恢复 |
| 美食 | `node --test scripts/food-proxy.test.mjs scripts/food-preview.test.mjs` | `qa-food.cjs`；预览测试先生成站点 |
| 登录与课表 | `pnpm check:login-templates`、`pnpm check:schedule` | 扫码状态、恢复、缓存、取消、重叠课程 |
| 成绩、密码与持久化 | `pnpm check:academic` | 登录方式、真实字段、退出、重启恢复 |
| Android | `dart analyze lib test`、`flutter test`、APK 检查 | 对应设备上的安装、操作和业务结果 |

浏览器脚本使用现有 Playwright 与 Edge 环境，`WIKI_QA_URL` 指向当前服务。不要把本机依赖路径写成生产依赖。

### 11.2 页面检查要点

直接访问与站内跳转分别检查。桌面、390px 手机、深浅色和减少动态效果分别覆盖。长表格可在组件内滚动，整页不应被撑宽。

博客示例检查标签、代码复制与展开、命令编辑与撤销、行内代码、灯箱、FeedCard、Mermaid 缩放和深色重绘、乐谱 SVG 与播放。示例命令只作为显示和复制内容，不执行。

导航检查栏目切换、前进、后退后只高亮当前文档。目录和筛选检查空结果、重置焦点、更多条目、版本切换及快速操作时的迟到响应。

### 11.3 常见问题

| 现象 | 优先检查 | 处理入口 |
| --- | --- | --- |
| 改源码后预览仍旧 | 当前是否静态预览、是否重新生成 | 构建与 `serve-static.mjs` |
| `_content_docs` 缺失或导入声明混乱 | 是否有多个任务同时改 `.nuxt` | 停止冲突写入后串行准备和构建 |
| 公式重叠、行号挤压 | KaTeX CSS 版本、作用域优先级 | `blog-components.scss`、锁文件 |
| 行内代码为空 | Markdown 映射及桥接组件 | `blog-prose.ts`、BlogInlineCodeBridge |
| 父分类与子页同时高亮 | `exact: true` 是否被去掉 | `app/app.vue` |
| 静态站美食失败 | `/api/food` 是否真的存在代理 | 托管转发与 food-proxy |
| 学校登录页被当成空课表 | HTTP 最终地址、页面结构、解析错误分类 | school-schedule 与教务查询层 |
| 重启后登录丢失 | 持久化目录、密钥、挂载和学校管理会话策略 | academic-session-storage |
| 密码错误反复提交 | 明确拒绝分类及 auth-blocked 状态 | Dart authentication 与页面错误处理 |
| 校车取票成功却无时刻表 | 实际业务卡片与 `invalid_schedule` | 校园服务解析器 |
| 更新下载无法续传 | 目标版本身份、Range 响应、临时文件、长度及哈希 | update_transport、app_update |
| 生成后本地 APK 消失 | `dist` 联接目标及生成前备份 | `.output/public/android` 与外部备份 |

## 12. 项目变更记录

| 时间或版本 | 已有记录中的变化 | 主要文档 |
| --- | --- | --- |
| 2026-09-12 | 框架比较后建立 Docus 基础、文章目录和首页入口 | `research/wiki-framework-options.md`、更新日志 |
| 2026-09-13 | blog-v3 完整示例、原版 Coder、专业 22 院 76 卡片 | vendor README、专业来源 |
| 2026-09-15 起 | Coder 名单换为武科大条目，保留上游组件 | `vendor/xupt-wiki/README.md` |
| 2026-09-22 | 2024 竞赛目录与美食接入 | 竞赛来源、美食接入 |
| 2026-09-23 | 登录模板、真实课表解析、周表及七天缓存 | schedule 系列文档 |
| 2026-09-24 | 成绩与课表共享认证、导航、贡献指南、视觉调整；移除校园墙 | academic-query、visual-refinement、更新日志 |
| 2026-09-26—27 | 博客页换用 FeedCard，补充简介、备注、架构和 RSS | coder-blog-sources |
| 2026-09-30—10-02 | 培养方案扩展、历史汇编、扫描标题核对 | curricula 研究记录 |
| 2026-10-04 | 周边地图收敛到 15 个普通地点、两个默认校区 | nearby-map、更新日志 |
| Android 0.5.0 | Flutter 接入本机 Swift WUSTFoundation | swift-0.5.0-integration |
| Android 0.6.0 | 业务迁为 Dart，Android 仅保留平台能力 | dart-0.6.0-integration |
| Android 0.6.1 | 滑块末点、变速漂移、实际采样计时和短距离时长修正 | slider-0.6.1、dart-0.6.1-integration |
| Android 0.6.2—0.6.3 | 校内官方网页入口、统一认证与业务 Cookie 分离、明确密码错误停止、过程状态 | unified-0.6.3、api |
| Android 0.6.4—0.6.10 | 首页工具、图书馆洗衣首屏、考试、学分进度和工具固定调整，移除床铺尺寸工具 | mobile README |
| Android 0.6.12 | 设置、登录后课表成绩同步、通知原文 | mobile README |
| Android 0.6.13—0.6.15 | 自定义课、启动进课表、周次滑选、间距和洗衣订单流程 | mobile README、自定义课调研 |
| Android 0.6.16 | 应用更新断点续传；当前源码版本为 +41 | pubspec、release-notes、更新实现 |
| 2026-11-30—12-01 | 本科历史、电子信息、资源环境、辅修和微专业继续归档 | 两份 followup 记录与补充清单 |

`content/changelog.md` 是面向读者的站点更新记录，目前最后条目为 2026-10-04。实现历史、研究结论和移动端版本记录分别保留在对应目录，不能用站点日志日期代替全部项目最近修改时间。

## 13. 文档差异与待补记录

本次集中整理发现以下维护差异。涉及业务结论的项在后续对应任务中修订，旧验收记录保留版本。

| 位置 | 差异 | 当前应采用的依据 |
| --- | --- | --- |
| `AGENTS.md` 顶部 | 最近 Android 补充停在 0.6.3 | 当前版本读 `pubspec.yaml`；认证合同仍看 api 和 unified |
| `mobile/README.md` 数据章节 | 仍有“图书馆、校车、第二课堂需要用户 TGT”的旧文字 | 0.6.3 已通过 SSO 给各业务取 ST |
| `mobile/foundation-integration.md` | 当前总记录为 0.6.3，打包脚本继续复制该文件 | 0.6.16 交付需另补该版本实际验证；Swift 历史在 migration 分册 |
| `mobile/README.md` 末尾 | 链接 `migration/slider-0.6.3.md` 不存在 | 实际测量记录为 `migration/slider-0.6.1.md` |
| `mobile/migration/dart-0.6.1-integration.md` | 部分相对链接多写一层 `migration/` | 从当前目录直接链接兄弟文件 |
| 旧 AGENTS Swift 构建说明 | `mobile/scripts/build-foundation.sh` 当前不存在 | 当前构建执行 Dart/Flutter 流程 |
| `schedule-production.md`、`schedule-deployment.md` 开头 | 仍概括“最多 24 小时” | 区分未持久化会话与学校管理会话 |
| 密码 API 错误表 | 502 清令牌的旧说明与查询临时故障保留令牌说明不一致 | 按动作及实际错误类型处理，后续统一合同 |
| `deploy/schedule/compose.yaml` | 保留旧镜像名，未表达持久化配置 | 发布前读取实际部署配置；打包脚本也仍固定旧目录名 |
| 培养方案维护与 JSON 日期 | 10 月数量和 `checked` 未反映后续材料 | 当前数量读 records、collections、公开附件清单 |
| 资源智能提取旧说明 | 旧推断把两份 PDF 当成同一版本冲突 | 采用 12 月 1 日“不同原件”的复核结论 |
| 专业卡片标签 | AGENTS 写“学院地点”，专业指南及来源记录写“教学楼” | 当前 MajorCards 已确认显示“所属学院”和“教学楼”，读取 teachingBuilding |
| Coder 早期研究 | 20 个西邮实验室、35 个博客和旧动画描述 | 当前数据为 21 个武科大俱乐部、7 个博客，博客用 FeedCard |
| `artifacts/bing-search-discovery/` | 含主工作区没有的校园模型页面和 SEO 相关状态 | 独立 checkout 的内容单列，不推断为主目录实现 |

业务待补事项以可执行任务记录：校车 `invalid_schedule` 解析；当前版本 ARM64 手机和多日会话验收；原件尚未覆盖的本科主修及辅修；待核课程表年级冲突；外部视频和乐谱实际播放；博客和俱乐部缺失资料。后续处理时写清修改入口、采用的证据与验证结果。

## 14. 维护记录格式与交接

一次修改围绕一个主题。新建或更新记录时使用以下字段即可：

```text
日期与版本：
修改目的：
源码和数据入口：
来源、原件与哈希：
实际变更：
验证环境与结果：
剩余问题：
交付或部署位置：
回退版本或备份：
```

内容更新同时维护正文、结构化数据和来源记录。组件适配同时维护运行副本与迁移清单。接口更新同时维护总册、分册、状态与错误约定。发版同时维护版本、release notes、签名产物和下载清单。

备份至少覆盖 Git 之外的培养方案原件、本地版本化交付包，以及恢复服务所需的配置和加密存储。密钥单独保存，不加入文档、日志或源码包。不要把被忽略的 `.cache` 当作唯一长期备份。

交接时给出当前工作区与分支、未提交任务、可运行命令、实际产物、已验证结果和下一项具体工作。实现、本地验证、CI、公开下载与生产查询分别记录；默认本地维护，推送和部署按明确授权执行。

### 本次文档整理记录

2026-12-01 新增本手册、维护速查、逐文件目录和 JSON 清单，并在两份 README 添加入口。清单覆盖主工作区及 Foundation 参考库 192 份文档，以及 SEO 隔离副本 82 份；副本中 56 份与主目录相同，24 份不同，2 份仅存在于副本。

已检查五份入口和新文档中的 367 个本地链接及目标锚点，全部可解析。目录中的 274 个来源路径存在；整理前后哈希变化仅涉及本次添加入口的两份 README。源码路径检查中唯一缺失的是差异表明确标出的历史 `build-foundation.sh`。版本与数量按工作区配置和 JSON 重新统计，未运行应用构建或线上验收。
