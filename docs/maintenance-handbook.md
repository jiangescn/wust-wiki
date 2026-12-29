# WUST Wiki 维护手册与项目记录

本手册汇总 WUST Wiki 的系统组成、目录职责、Web 组件接入约定、资料归档流程、教务后端、Android 客户端以及测试发版规范。日常快速查阅命令与入口请看 [维护速查](./maintenance-index.md)，仓库文档检索请看 [文档总目录](./documentation-catalog.md)。

首次贡献请看[协作指南](../CONTRIBUTING.md)。账号切换、缓存失效和升级兼容见[数据与代码边界](architecture.md)。

## 1. 项目组成与当前基线

### 1.1 三端运行架构

| 组成部分 | 核心职责 | 构建产物与线上地址 |
| --- | --- | --- |
| **Web 静态站点** | 基于 Docus / Nuxt Content 的校园百科文章、结构化目录、三维校园与周边地图 | 静态产物 `.output/public/`，托管于 Vercel（`https://wiki.wustacm.com`） |
| **独立教务后端** | 学校统一认证微信扫码会话、课表与成绩解析、课程成绩统计与极验挑战 | `server/schedule-service.mjs`，容器化运行于 `https://schedule.wiki.jianges.com` |
| **Android 客户端** | Flutter 五栏客户端（首页、钱包、课表、校园、个人）、本机直连教务与一卡通、随包离线阅读器 | `mobile/`（包名 `com.wustacm.wiki`），更新清单 `https://download.wust.club/wiki/latest.json` |

注意：纯静态托管 `.output/public/` 不包含服务端 API。美食推荐页的 `/api/food/*` 在生产环境需要配置同源反向代理或 Nitro 服务转发。Android 客户端的本机登录直接访问学校服务器，同时保留经 Wiki 后端中转的网页/微信登录作为备选。

### 1.2 环境与数据基线

| 项目 | 当前数值 / 规格 | 配置或数据来源 |
| --- | --- | --- |
| Node.js / pnpm | `>=26.14.0 <27` / `pnpm@12.26.0` | `package.json` |
| Docus / Nuxt / Nuxt Content | `5.13.0` / `4.5.2` / `3.15.2` | `package.json` |
| Nuxt UI / Vue | `4.11.1` / `3.5.42` | `package.json` |
| Android 客户端版本 | `0.7.0+67` | `mobile/pubspec.yaml` |
| Android 编译工具链 | Flutter `>=3.50.0`（构建验证 `3.50.4`）、JDK `17`、Android SDK `36`、NDK `28.2.13676358` | `mobile/pubspec.yaml`、`.github/workflows/android-release.yml` |
| Wiki Markdown 页面 | `content/` 下共 33 份 Markdown（含 `index.md` 与 `0.overview.md`） | `content/` 实际文件 |
| 本科专业卡片 | 22 个学院（部）、76 张独立专业卡片 | `app/data/majors.ts` |
| 培养方案目录与附件 | 333 条学院专业/项目记录（本科 173、研究生 160）、4 份全校汇编、404 个去重公开附件 | `app/data/curricula.json`、`docs/curricula-public-manifest.json` |
| 学科竞赛目录 | 2025 版 224 项（默认）、2024 版 253 项 | `app/data/competitions-2025.json`、`competitions-2024.json` |
| 武科大导航 / Coder | 导航 12 类 78 项。俱乐部 21 条、校友博客 7 条 | `app/data/navigation*.ts`、`app/data/coder/*.json` |

## 2. 目录职责与本地忽略边界

| 路径 | 职责说明 | 维护注意事项 |
| --- | --- | --- |
| `content/` | Wiki 文章 Markdown、Frontmatter 元数据与 MDC 组件调用 | 数字前缀仅控制同级排序，不进入路由 URL |
| `app/pages/` | 首页、全部文章、导航、Coder、组件示例及普通文档渲染外壳 | 保留既有公开路由，避免破坏站内外链接 |
| `app/components/` | 业务组件（课表、成绩、培养方案、竞赛、专业卡片、三维校园、周边地图、美食等） | 优先复用已有组件与 Nuxt UI 原子控件 |
| `app/data/` | 专业、导航、俱乐部、博客、兴趣群、竞赛、培养方案、周边点位与分类配置 | 改动数据时同步更新 `docs/` 下对应的来源记录与 QA 断言 |
| `app/clarity/`、`app/xupt/` | `blog-v3` 与 `xupt-wiki` 组件的运行副本 | 修改适配边界时同步核对 `vendor/` 下的迁移清单 |
| `vendor/` | 上游开源项目的原始快照、许可证与部分直接参与构建的 SCSS / Markdown 插件 | 先比对上游提交差异，不直接全量覆盖本地适配 |
| `server/`、`deploy/schedule/` | Nuxt 开发接口、独立教务服务源码、美食只读代理与容器部署模板 | 严格区分开发沙盒接口与生产服务入口 |
| `mobile/` | Flutter Android 客户端源码、打包校验脚本、第三方许可证与 `migration/` 档案 | 业务逻辑在 Dart 层修复，不直接手改生成目录或 APK |
| `public/` | 图标、字体、三维回退模型以及允许公开分发的培养方案与竞赛原件 | 仅存放可公开分发的脱敏或官方公开文件 |
| `docs/`、`sources/` | 维护手册、各模块接入与来源核对文档、新生宝典引用索引 | 与代码和线上实际行为保持同步 |
| `scripts/` | 内容/组件检查、培养方案构建、后端打包、单元回归与 Playwright 浏览器 QA | 按修改模块选择对应脚本执行 |

被 `.gitignore` 排除的本地目录与敏感材料（普通 `git clone` 中不存在，切勿写入硬编码依赖）：
- `docs/curricula/`：维护者本地保存的培养方案原始采集归档。日常构建网站直接依赖仓库内已生成的 `app/data/curricula.json` 与 `public/files/curricula/` 即可。
- `WUSTFoundation-android/`、`research/`、`artifacts/`、`.cache/`、`.data/`：本地参考仓库、阶段调研草稿与构建缓存。
- 各类签名证书（`*.jks`、`*.keystore`）、环境变量（`.env*`）、数据库与安装包（`*.apk`）。此外，若本机存在指向 `.output/public` 的 `dist` 目录联接，执行 `pnpm generate` 前请先备份 `dist/android/` 下的本地打包成品。

## 3. 本地开发与配置

### 3.1 Web 开发与静态构建

```powershell
pnpm install --frozen-lockfile
pnpm dev
```

需要完整验证静态生成产物时，先关闭正在共享 `.nuxt` 的开发进程（或平时使用 `node scripts/dev-preview.mjs` 在 `.cache/wiki-preview/` 隔离目录运行预览），再串行执行：

```powershell
pnpm check
pnpm check:curricula:public
pnpm typecheck
pnpm generate
pnpm check:site
$env:PORT = '4178'
pnpm preview:static
```

`pnpm preview:static` 调用 `scripts/serve-static.mjs`，在托管 `.output/public/` 的同时挂载本地 `/api/food/` 只读代理。

### 3.2 关键环境变量

| 变量名 | 默认值 / 定义位置 | 用途 |
| --- | --- | --- |
| `NUXT_SITE_URL` | `https://wiki.wustacm.com`（`nuxt.config.ts`） | 生成规范链接（Canonical）与 `sitemap.xml` 的站点根地址 |
| `NUXT_PUBLIC_SCHEDULE_API_BASE` | `https://schedule.wiki.jianges.com` | 课表、成绩与课程统计后端地址（静态生成时固化进前端包） |
| `NUXT_PUBLIC_FOOD_API_BASE` | `/api/food` | 食堂美食 API 前缀 |
| `NUXT_PUBLIC_DORMITORY_EMBED_URL` | `https://dorm.wustacm.com/embed` | 沁湖一舍寝室查询嵌入页地址 |
| `NUXT_PUBLIC_CAMPUS_MANIFEST_URL` | R2 `r091-m4-meshopt` 清单地址 | 三维校园分块清单 URL（设为空字符串回退本地教一楼单栋模型） |
| `NUXT_BING_SITE_VERIFICATION` / `NUXT_INDEXNOW_KEY` | 未设置 | 生产构建注入 Bing 验证 meta 标签及根目录 IndexNow 验证 TXT |
| `WIKI_LOGIN_TEMPLATES` | 未设置（由 `pnpm dev:login` 注入 `1`） | 仅在本地开启 `/previews/schedule-login` 实验认证接口 |
| `WIKI_QA_URL` | 各 QA 脚本默认值 | 指定 Playwright 浏览器回归脚本连接的目标预览服务地址 |

升级前端依赖时，请一并检查 `pnpm-workspace.yaml` 中的 Nuxt Content 版本固定配置，以及 `patches/docus@5.13.0.patch`、`patches/plain-shiki.patch` 是否仍适用。

## 4. 文章、导航与普通页面

### 4.1 内容集合与 Frontmatter 规范

`content.config.ts` 定义首页集合 `landing` 与文档集合 `docs`（排除 `index.md` 与 `0.overview.md`）。新建文章可使用 `templates/article.md` 模板：

```yaml
---
title: 条目名称
description: 一句话概括页面内容
status: draft
# 核实完主要内容并改为 published 后再填写实际修改日期
# updated: '2026-12-01'
---
```

- `status: draft` 页面仍可正常访问，但会在侧栏以浅灰色显示，并自动输出 `noindex`、移出 `sitemap.xml` 与首页“最近更新”。
- 仅 `status: published` 且带有 `updated: 'YYYY-MM-DD'`（且未设 `indexable: false`）的文章会按更新日期倒序进入首页“最近更新”。`updated` 必须填写真实修改日期，资料本身的发布年份另写在正文中。

### 4.2 常用修改位置

| 修改目标 | 源码路径 |
| --- | --- |
| 首页 14 个快捷入口卡片 | `app/data/wiki.ts`、`app/pages/index.vue` |
| 首页安卓下载弹窗与二维码 | `app/components/WikiAndroidDownload.vue` |
| 顶部菜单、侧栏分类与全部文章页 | `app/data/article-categories.ts`、`app/pages/articles.vue` |
| 全局外壳、站内搜索与导航树 `exact: true` 处理 | `app/app.vue` |
| 左侧栏草稿弱化着色 | `app/components/docs/DocsAsideLeftBody.vue` |
| 普通文章博客风格渲染与右侧补充卡片 | `app/pages/[[lang]]/[...slug].vue`、`app/utils/blog-prose.ts`、`app/components/docs/DocsArticleAside.vue` |
| 全局样式、组件样式与锚点平滑滚动 | `app/app.css`、`app/assets/`、`app/plugins/anchor-scroll.client.ts` |

导航与滚动必须保持两项既有行为：
1. `app/app.vue` 为所有文档导航项递归注入 `exact: true`，防止访问 `/campus/anti-fraud` 等子页时父级 `/campus`（学校简介）同时高亮。
2. 右侧文章目录固定在顶栏下方，超长目录由外层侧栏统一内部滚动并隐藏滚动条，不要再套一层嵌套滚动容器。

## 5. 原版组件与样式维护

### 5.1 blog-v3 正文组件体系

上游基准提交为 `f6ea97d745517feb52f0c100e89acb36f0adc12f`（原始快照在 `vendor/blog-v3/`，运行副本在 `app/clarity/`，一致性记录在 `vendor/blog-v3/migration-manifest.json`）。

- **注册与命名隔离**：全部 27 个正文组件在 `nuxt.config.ts` 中带 `Blog` 前缀显式注册，因此普通文章 Markdown 中使用 `::blog-tab`、`::blog-pic`、`::blog-folding`、`:blog-tip` 等名称。仅 `/blog-components`（及别名 `/previews/example`）示例页专门映射上游无前缀原名。
- **不可破坏的适配细节**：
  - 普通文章与示例页均通过 `.blog-components .article.md-tech` 容器渲染，关闭默认 Prose 替换但保留段落和标题组件（`Chat`、`Timeline` 依赖段落插槽结构）。
  - 样式范围必须包裹在 `:where(.blog-components)` 内，避免选择器优先级升高后覆盖组件自带的图片高度与代码块行号留白。
  - 保留 `BlogInlineCodeBridge.vue`（将 Nuxt Content 的行内代码插槽桥接为上游组件的 `code` 属性）、`useBlogComponentConfig`（隔离 Docus 与 BlogHeader 的同名配置）和 `rehype-meta-slots`（提取侧栏与版权插槽）。
  - `katex` CSS 版本须与 `rehype-katex` 实际渲染版本一致（当前 `0.16.47`），防止分式等公式错位重叠。Tippy 默认 CSS 须先于博客样式加载。
  - Shiki 远程模块通过本地 alias 解析。Mermaid、ABC 乐谱、灯箱保持按需懒加载与深浅色联动重绘。

### 5.2 西邮 Coder 与卡片复用

上游基准提交为 `f1ba156d8f91374422921df51a9bc26703c298ab`（原始快照在 `vendor/xupt-wiki/`，运行副本在 `app/xupt/`，共 14 个组件，由 `pnpm check:xupt` 自动校验源码与动画样式块）。

- `/coder`（武科大俱乐部）：通过 `WustLabList.vue` 加载武科大数据，直接复用原版 `LabItem`、`BlurCard` 与 `Link`。
- `/coder/blog`（校友博客）：通过 `WustBlogList.vue` 加载武科大校友博客数据，按需求复用 `blog-v3` 的 `FeedCard` 渐变卡片与悬浮框（日期未知时自动隐藏，支持 `?shuffle=false` 固定排序以便测试）。
- `/campus/apps`（手机必备 APP）与 `/campus/major`（本科专业卡片）：分别在 `AppDirectory.vue` 与 `MajorCards.vue` 中复用原版 `LinkList` 与 `BlurCard`。

### 5.3 开源组件复用与许可证总表

| 模块 | 接入方式 | 许可证与声明位置 |
| --- | --- | --- |
| Docus 文档主题 | Nuxt Layer 继承 + 类型兼容补丁 | MIT（`licenses/docus-MIT.txt`） |
| blog-v3 正文组件 | 25 个组件原样复用，2 个（FeedCard/FeedGroup）做最小类型与可选日期适配 | 代码 MIT，示例正文 CC0（`vendor/blog-v3/README.md`） |
| 西邮 Wiki Coder 组件 | 原版组件与动画样式复用，数据替换为武科大条目 | 代码 MIT，参考文本 CC BY-NC-SA 4.0（`vendor/xupt-wiki/README.md`） |
| CO 导航（`xupt-nav`） | 复用多栏网格与卡片样式结构，改用 Vue 渲染与本地 Lucide 图标 | **GPL-3.0**（`vendor/xupt-nav/LICENSE`） |
| 周边地图 / 三维校园 | 直接调用 MapLibre GL JS / Three.js SDK | BSD-3-Clause / MIT（黄家湖三维模型本身保留原创著作权） |
| Android 教务与校内业务 | 参考 WUSTFoundation 协议移植为纯 Dart 实现 | **AGPL-3.0**（`mobile/licenses/AGPL-3.0.txt`，移动端整体按 AGPL-3.0 分发） |
| Android 一卡通 OCR / 动效与高刷 | `ddddocr` 旧版 ONNX 模型。`liquid_glass_widgets`、`prism_ui`、`FlClash`、`Wenku8_Flutter` | 逐项查阅[第三方声明](../THIRD_PARTY_NOTICES.md)与[移动端许可](../mobile/licenses/) |

完整第三方来源声明统一维护在根目录 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。

## 6. 专业、培养方案与竞赛资料维护

### 6.1 本科专业卡片

维护前请先阅读 [专业填写指南](./major-editing-guide.md) 与 [专业来源记录](./major-mvp-sources.md)。当前按 2026 年普通本科招生计划收录 22 个学院（部）、76 张独立专业卡片。大类、试验班、双学位和辅修项目保留在各学院折叠的“专业备注”表格中。

`MajorCards.vue` 背面展示“所属学院”、动态楼宇参考标签（根据 `majors.ts` 中的 `teachingBuilding`、`location` 和自定义标签区分“学院地点”“教学楼参考（2024）”“本科实验室（2026）”或“待核实”）以及官网链接（材料学院固定使用 `https://cl.wust.edu.cn/`）。修改卡片数量后需同步更新 `scripts/qa-major.cjs`。

### 6.2 培养方案归档链路

```text
校方公开原件 / Issue 投稿文件
  → 本地 docs/curricula/ 原始归档 + docs/curricula-supplement.json 补充元数据
  → scripts/build-curricula-catalog.mjs（pnpm build:curricula）
  → app/data/curricula.json + docs/curricula-public-manifest.json + public/files/curricula/ 白名单附件
  → Web /study/status 页面 & Android 随包培养方案目录
```

增补培养方案时需逐份核对正文首页的专业名称、适用年级、学分表与文件 SHA-256（切勿直接相信原文件名），严格区分主修完整方案、历史方案、专项计划、强基阶段模板、辅修与微专业拟开清单。公开仓库运行 `pnpm check:curricula:public` 核对附件。有原始归档时再运行 `pnpm check:curricula` 校验文件头签名、Office 压缩包结构与哈希一致性。详细规则见 [培养方案页面说明](./curricula-directory.md)。

### 6.3 学科竞赛目录

默认展示 2025 版官方分类表（224 项：A1 3、A2 25、B1 83、B2 73、C 40），可切换查看 2024 版（253 项）。官网链接保存在 `app/data/competition-official-urls.json`，新版仅在与旧版竞赛名称完全一致时复用已知官网（143 项）。更新数据后运行 `node scripts/check-competitions.mjs` 校验 PDF 哈希与条目完整性，详见 [竞赛目录说明](./competition-catalog-sources.md)。

## 7. 导航、社区与生活服务维护

- **武科大导航（`/navigation`）**：`app/data/navigation.ts`（教务、服务和就业 18 项）与 `navigation-extra.ts`（站内入口、在线学习与“发现更多”共 60 项），合计 12 类 78 项。新增条目必须配置本地已安装的 `lucide:` 图标并登记至 [导航来源](./navigation-sources.md) 或 [扩充来源](./navigation-discovery-sources.md)。
- **俱乐部与校友博客（`/coder`、`/coder/blog`）**：数据位于 `app/data/coder/labs.json`（21 条）与 `blog.json`（7 条），新增或修改简介前核对 [俱乐部来源](./coder-lab-sources.md) 与 [博客来源](./coder-blog-sources.md)。
- **食堂美食（`/life/food`）**：前端 `FoodDirectory.vue` + 同源只读代理 `server/utils/food-proxy.mjs`（固定转发至 `https://api-eat.wustacm.com/api/v1`）。Android 离线阅读器通过 `FoodReaderProxy.java` 转发至线上 Wiki 同源接口，详见 [美食接入说明](./food-integration.md)。
- **周边地图（`/life/nearby`）与三维校园（`/campus/map`）**：周边地图使用 MapLibre + OpenFreeMap，坐标统一采用 WGS84 `[经度, 纬度]`（见 [周边地图说明](./nearby-map.md)）。三维校园采用鸟瞰预载 + 6 并发 Meshopt 分块替换 + 对数深度缓冲（见 [三维校园说明](./campus-model.md)）。

## 8. Web 教务接口与会话

### 8.1 接口协议与组件装配

`/study/curriculum`（课表）、`/study/grades`（成绩与绩点，承接 `/study/gpa` 跳转）和 `/study/course-grade-stats`（课程成绩统计“我的课程”）共用 `SchoolAcademicQuery.vue` 与 `POST /api/academic` 接口（详见 [统一认证协议](./academic-query.md)）。

Web 扫码登录在 `start` 时获取令牌，后续请求携带 `Authorization: Bearer <sessionToken>`（`credentials: 'omit'`）。扫码流程支持 `start`、`poll`、`inspect`、`query`（`schedule` / `grades`）和 `logout` 五个动作。二维码有效期 3 分钟。前端创建二维码后立即首查，随后按约 `3.1 秒` 串行轮询。

### 8.2 会话存储与数据生命周期

| 数据项 | 存储位置与失效策略 |
| --- | --- |
| 校方 Cookie 与续期凭据 | 仅保存在教务后端（开启持久化卷时加密落盘），绝不下发前端 |
| Wiki `sessionToken` | 浏览器 `localStorage` 按 API 域名隔离保存 256 位随机令牌，请求严格校验创建时的 `Origin` |
| Web 个人成绩单 | 仅驻留当前页面内存，离开页面或退出登录立即清空（后端同结果仅做 60 秒内存短缓存） |
| Web 七天课表缓存 | 浏览器 `localStorage`（键 `wust-wiki:schedule:v1`），保存白名单内的课程与教务备注，固定 `7 × 24h` 有效，与登录态独立 |

### 8.3 解析规则与后端运维

- **课表解析**：`server/utils/school-schedule.mjs` 使用 `parse5` 读取 `xskb/xskb_list.do` 的 `#kbtable`，忽略 `#kbcontent1` 重复节点。2026–2027 第一学期以 `2026-08-31` 周一为第 1 周起点。
- **成绩与绩点**：成绩页读取 `kscj/cjcx_list`（无 `.do` 后缀）。`app/utils/gpa.ts` 直接按教务绩点做学分加权，同课程编号优先取最新补重学期、其次最新开课学期。
- **容器运维**：生产容器 `services-wust-schedule` 运行于 AlmaLinux（监听 `127.0.0.1:18318`），挂载 `wust-schedule-session-data`、`wust-schedule-session-key` 加密卷及只读的 `course-grade-stats.json` 凭据文件。打包与发布流程见 [课表后端部署说明](./schedule-deployment.md)。

## 9. Android 客户端架构与业务

### 9.1 界面和源码入口

客户端默认采用「首页、钱包、课表、校园、个人」五栏布局（旧版升级自动合入钱包，已自定义的底栏保持用户顺序），主要代码入口如下：

| 模块 | 源码文件（位于 `mobile/lib/`） |
| --- | --- |
| 应用入口、三套界面风格与悬浮玻璃底栏 | `main.dart`、`expressive.dart`、`wiki_style.dart`、`wiki_glass.dart` |
| 首页时间轴、考试倒计时、原位编辑与全局配色编辑 | `daily_timeline.dart`、`home_agenda.dart`、`exam_schedule.dart`、`countdown.dart`、`home_editor.dart`、`wiki_design.dart`、`design_editor.dart` |
| 钱包、一卡通、双电表电费与消费看板 | `campus_card/`（含本地 ONNX 验证码推理适配） |
| 周课表、自建课程与单科样式定制 | `week.dart`、`personal_schedule.dart`、`course_editor.dart` |
| 成绩查询、重修归组、平均分统计与培养方案表格 | `grade_results.dart`、`grade_selection.dart`、`course_grade_stats_page.dart`、`major_progress.dart`、`training_plan.dart`、`training_plan_view.dart` |
| 本机统一认证、通行密钥、OTP 与校内服务 | `foundation/`、`local_academic.dart`、`foundation_service_page.dart`、`school_operation_status.dart` |
| 洗衣机总览与区域/楼栋关注、寝室极验查询 | `laundry_page.dart`、`laundry_follow.dart`、`laundry_categories.dart`、`dorm.dart`、`geetest_verification.dart` |
| 随包离线文章阅读器、原生工具与断点续传更新 | `article_reader.dart`、`native_pages.dart`、`app_update.dart`、`update_transport.dart`、`update_download.dart` |

Android 原生层（`mobile/android/app/src/main/kotlin/` 与 `java/com/wustacm/wiki/`）负责 Keystore 密钥管理、ONNX Runtime 桥接、高刷新率控制（`HighRefreshRateController.kt`）、离线阅读器 WebView 首帧交接与美食接口转发（`FoodReaderProxy.java`）。

教务状态、考试缓存和洗衣偏好位于 `mobile/lib/academic/`。成绩图表见 `grade_statistics_page.dart`。校园查询结果和敏感输入分别由 `school_service_result.dart`、`school_service_privacy.dart` 处理。账号切换和请求失效见[数据与代码边界](architecture.md)。

### 9.2 本机认证与会话恢复策略

- **分层会话**：统一认证（`union-session:账号`）与各业务会话（教务 `dart-session:账号`、图书馆/校车/第二课堂 `business-session:业务:账号`）分开保存。一卡通（6 位独立密码）与胖乖洗衣机凭据各自独立存储。
- **免密与自动恢复**：支持校外登录短信绑定 OTP 令牌，以及基于 Android Keystore 的本机通行密钥免密续接（默认 HTTP `User-Agent` 已与密钥登录标识统一，确保后台返回前台复核时正常签发 ST）。
- **失败熔断**：临时网络或滑块失败最多重试 4 次（累计 5 次停止）。一旦学校明确返回密码错误（`credentials_rejected`）、账号锁定或密码过期，立即清除已保存密码并写入 `auth-blocked:账号` 阻止自动重提，直至用户手动更新密码。

## 10. Android 构建、交付与更新

### 10.1 本地标准构建

按[移动端说明](../mobile/README.md#跑测试)运行离线测试。构建前检查 `dist` 是否指向 `.output/public/`，将需要保留的交付物存到构建目录之外。完整检出后从仓库根目录执行以下命令。

```powershell
pnpm install --frozen-lockfile
pnpm generate
python -I -B -X utf8 mobile/scripts/build-local-preview.py --abi both
```

脚本生成导航、工具和阅读器资源并校验两个架构的预览 APK。预览使用独立应用 ID 和调试签名，仅用于本地测试。模拟器选 x86_64，常见安卓手机选 ARM64。详见[构建本地预览包](../mobile/README.md#构建本地预览包)。

### 10.2 正式发布与更新

正式发布需单独授权。核对版本、发布说明与两种架构的版本码后，按[分发流程](../mobile/migration/cnb-release.md)执行。

1. 推送匹配版本的 `android-vX.Y.Z` 标签触发[签名及发布工作流](../.github/workflows/android-release.yml)。验证 R2 两个安装包、签名与更新清单。
2. 通过 `mobile/scripts/publish-cnb.py` 将同一批正式包同步到 [CNB](https://cnb.cool/wust-wiki/android/-/releases)。验证两个架构的下载后，再切换并核对 `/wiki` 与 `/wiki/` 两条官网短链。
3. 保留 R2 的 `/wiki/latest.json` 和备用 APK。旧客户端依赖同源下载，清单中保留原路径。当前更新器优先尝试 CNB，三轮失败再回退至 R2，支持四路分段下载和断点续传。

## 11. 验证矩阵与常见故障排查

### 11.1 按改动选择检查

| 修改范围 | 必跑自动化检查 | 浏览器 / 设备交互检查要点 |
| --- | --- | --- |
| 维护文档（`docs/*.md`） | 检查相对链接、标题锚点与版本号一致性 | 阅读排版与表格渲染 |
| Wiki 文章正文（`content/`） | `pnpm check:content` | 标题层级、内链图片、移动端阅读宽度 |
| 博客组件或全局样式 | `check:content`、`check:xupt`、`typecheck`、`generate` | `scripts/qa-blog-layout.cjs`、`/blog-components`、普通文章、导航高亮 `qa-navigation.cjs` |
| Coder / 专业卡片 | 上述四项基础检查 | `scripts/qa-xupt.cjs`、`qa-feed-style.cjs`、`qa-major.cjs` |
| 培养方案 / 竞赛目录 | `pnpm check:curricula:public` 或 `node scripts/check-competitions.mjs` + 基础检查 | `scripts/qa-curricula.cjs`、`qa-competitions.cjs` |
| 三维校园 / 周边地图 | `node scripts/check-campus.mjs`（模型变更时）+ 基础检查 | `scripts/qa-campus.cjs`、`qa-nearby.cjs` |
| 食堂美食 | `node --test scripts/food-client.test.mjs scripts/food-proxy.test.mjs scripts/food-preview.test.mjs` | `scripts/qa-food.cjs`（静态预览测试前先 `pnpm generate`） |
| Web 教务、课表与成绩统计 | `pnpm check:login-templates`、`pnpm check:schedule`、`pnpm check:academic` | 二维码生成与换码、七天缓存保留、绩点归组、极验弹层 |
| Android 客户端 | `dart analyze lib test`、`flutter test` | 真机覆盖安装、前后台登录恢复、深浅色与平板横屏布局 |

### 11.2 常见故障速查

| 现象 | 常见原因 | 处理办法 |
| --- | --- | --- |
| 改了前端源码但预览页面没变 | 正在看 `pnpm preview:static` 静态产物，未重新 `pnpm generate` | 开发调试用 `pnpm dev`，验收静态站需重新执行 `pnpm generate` |
| 开发预览突然报 `_content_docs` 缺失或文章 404 | `pnpm dev` 与 `typecheck` / `generate` 同时读写了同一个 `.nuxt/` | 关闭冲突进程串行执行，或日常预览改用 `node scripts/dev-preview.mjs` |
| KaTeX 分式重叠或代码块行号被挤掉 | KaTeX CSS 版本失配，或 `.blog-components` 没加 `:where()` 拔高了优先级 | 核对 `katex` 版本（`0.16.47`）及 `blog-components.scss` 中的 `:where(.blog-components)` |
| 文章内行内代码空白不显示 | 误删或绕过了 `BlogInlineCodeBridge.vue` 插槽桥接 | 检查 `app/utils/blog-prose.ts` 中的 `code` 映射 |
| 左侧栏父级“学校简介”在子页面也跟着高亮 | 导航树的递归 `exact: true` 被移除 | 检查 `app/app.vue` 的导航数据处理逻辑并跑 `qa-navigation.cjs` |
| 线上静态站打不开食堂菜单 | 仅部署了静态文件，缺少 `/api/food/*` 同源代理转发 | 在托管平台或反向代理补齐 `/api/food/* → api-eat.wustacm.com/api/v1/*` 只读转发 |
| Android 密钥登录成功后查成绩仍跳回登录页 | 后续 SSO 请求的 HTTP `User-Agent` 与密钥登记时不一致 | 保持 `0.6.25+` 统一的默认客户端 `User-Agent` 标识 |

## 12. 项目变更记录

| 阶段 / 版本 | 核心进展 | 关联文档 |
| --- | --- | --- |
| 2026-09-12 – 09-15 | 确立 Docus / Nuxt 4 框架，完成 `blog-v3` 27 个正文组件、西邮 Coder 原版组件迁移及 22 院 76 张本科专业卡片 | `vendor/*/README.md`、`major-mvp-sources.md` |
| 2026-09-22 – 09-24 | 上线学科竞赛目录、食堂美食接入、学校微信扫码课表与成绩统一认证、武科大导航（78 项），移除校园墙 | `academic-query.md`、`food-integration.md`、`navigation-sources.md` |
| 2026-09-26 – 10-04 | 校友博客切换 `FeedCard` 浮层卡片。培养方案平铺改版与全量附件哈希核验。周边去处地图定版（2 校区 + 15 点位） | `coder-blog-sources.md`、`curricula-directory.md`、`nearby-map.md` |
| 2026-11-07 – 12-17 | 上线黄家湖三维校园（R2 分块托管、材质烘焙修复、6 并发加载、对数深度缓冲与 Meshopt 压缩 + 鸟瞰预载） | `campus-model.md` |
| 2026-11-24 – 11-25 | Android `0.5.0` 接入教务，随后在 `0.6.0 – 0.6.3` 全面迁移至纯 Dart 实现，建立分层 SSO 会话与滑块轨迹校准 | `mobile/foundation-integration.md`、`mobile/migration/unified-0.6.3.md` |
| 2026-11-30 – 12-22 | 培养方案持续扩充至 333 条目录、404 份公开附件。完成 Bing 收录索引治理。上线 2025 版竞赛目录与课程成绩统计 | `curricula-directory.md`、`bing-quality-release-2026-12-02.md` |
| Android `0.6.17 – 0.6.32` | 支持校外 OTP 绑定、高刷新率、本机通行密钥免密登录、APK 符号剥离瘦身（约 28 MB）、楼栋洗衣关注与课程成绩统计自动同步 | `mobile/README.md`、`mobile/migration/release-0.6.32.md` |
| Android `0.6.33 – 0.6.35` | 上线 Material 3 Expressive 与按压液态玻璃、自定义首页/底栏/动效、随包离线正文、五栏「钱包」（一卡通 + 双电表 + 消费看板）及平板横屏双栏布局 | `mobile/README.md`、`mobile/migration/release-0.6.35.md` |
| Android `0.6.36 – 0.7.0` | 成绩图表、沁湖双表、CNB 分段下载、切换账号时清理旧数据与重试保护 | [0.7.0 记录](../mobile/migration/release-0.7.0.md) · [代码边界](architecture.md) |

## 13. 文档差异与待补记录

阅读早期归档文件时需留意以下已演进的事实，一切以当前代码和本手册为准：

- **Android 构建与架构**：`0.5.0` 时期的 Swift 编译脚本（`build-foundation.sh`）已退役，当前业务全部在 `mobile/lib/` 下以纯 Dart 维护。旧文档中“图书馆/第二课堂必须手动提供 TGT”的限制已由 `0.6.3` 的 authserver SSO 自动签发 ST 取代。
- **专业卡片背面标签**：早期指南曾简写为固定显示“学院地点”或“教学楼”，现 `MajorCards.vue` 已支持按学院数据自动区分显示`学院地点`、`教学楼参考（2024）`、`本科实验室（2026）`、`原理学院楼宇（2024）`或`待核实`。
- **培养方案统计口径**：`app/data/curricula.json` 顶部的 `checked` 字段停留在早期基线日期，实际数据已包含 11 月至 12 月的多轮学院与 Issue 增补，统计数量直接读取 JSON 中的 `records`（333）与公开附件清单（404）。
- **当前持续跟进的待办边界**：
  1. 早期校车解析出现过 `invalid_schedule`。预览版 2067、2068 已在手机核对通知、方向和班次，见[反馈队列](../mobile/migration/preview-queue.md)。后续版本仍需按实际返回复测。
  2. 尚未取得公开原件的少数本科主修/辅修培养方案、俱乐部与校友博客空缺字段仍在持续征集中。
  3. 三维校园教一楼的 4 处楼体立体文字标牌待后续从源建模工程提取合入。
