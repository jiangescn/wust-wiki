# WUST Wiki 文档总目录

本目录索引仓库内全部 **141 份受 Git 跟踪的 Markdown 文档**，方便按模块快速检索说明文件、站点文章、移动端迁移档案与上游快照记录。日常开发命令请看 [维护速查](./maintenance-index.md)，系统架构详解请看 [维护手册与项目记录](./maintenance-handbook.md)。

## 分类统计

| 分组 | 文件数 | 说明 |
| --- | ---: | --- |
| 仓库入口、模板与资源说明 | 9 | 根目录入口、Agent 规则、第三方许可证声明、文章模板与模型资源说明 |
| 功能与资料维护文档（`docs/`） | 27 | 维护手册、各栏目资料来源核对、地图/三维模型/美食/课表与教务后端文档 |
| Wiki 站点正文（`content/`） | 33 | 校园、学习、生活、Coder、导航、关于、贡献指南及组件示例正文 |
| Android 客户端与迁移档案（`mobile/`） | 63 | 移动端总说明、参考拆包记录、第三方归属声明及 57 份版本迁移与真机验证记录 |
| 上游开源组件快照说明（`vendor/`） | 9 | `blog-v3`、`xupt-wiki`、`xupt-nav`、`eat-in-wust`、`wenku8-high-refresh` 快照说明 |

## 1. 仓库入口、模板与资源说明（9 份）

| 文件 | 内容说明 |
| --- | --- |
| [README.md](../README.md) | 仓库主入口：双端界面预览、内容概览、分层贡献引导与本地构建命令 |
| [.github/CONTRIBUTING.md](../.github/CONTRIBUTING.md) | 协作流程、局部检出和验证 |
| [.github/SECURITY.md](../.github/SECURITY.md) | 隐私与安全问题反馈 |
| [PR 模板](../.github/pull_request_template.md) | 提交前检查与审阅说明 |
| [AGENTS.md](../AGENTS.md) | 面向协作 Agent 的项目工作约定、目录定位、样式与验证约束 |
| [docs/THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) | 全站与 Android 客户端第三方代码、组件、模型、图标和地图数据的来源与许可证声明 |
| [templates/article.md](../templates/article.md) | 新增 Wiki 文章的标准 Frontmatter 与章节模板 |
| [sources/wust-2024-freshman-guide.md](../sources/wust-2024-freshman-guide.md) | 《WUST 2024 级新生宝典》章节页码索引及站内引用位置说明 |
| [assets/campus-card/README.md](../assets/campus-card/README.md) | 一卡通验证码本地 `ddddocr` ONNX 模型、字符表与 CTC 解码规格说明 |

## 2. 功能与资料维护文档 `docs/`（27 份）

| 文件 | 内容说明 |
| --- | --- |
| [docs/README.md](./README.md) | `docs/` 目录导航页 |
| [docs/architecture.md](./architecture.md) | 数据流、账号隔离和代码入口 |
| [docs/roadmap.md](./roadmap.md) | 维护计划和验收范围 |
| [docs/maintenance-index.md](./maintenance-index.md) | 常用开发检查命令、常见修改入口速查表与核心维护约束 |
| [docs/maintenance-handbook.md](./maintenance-handbook.md) | Web、教务后端、Android 客户端、资料归档链路与故障排查完整手册 |
| [docs/documentation-catalog.md](./documentation-catalog.md) | 本文件：全仓库 Markdown 文档总索引（配套历史快照元数据见 [documentation-inventory.json](./documentation-inventory.json)） |
| [docs/article-directory.md](./article-directory.md) | 顶部菜单、左侧栏与 `/articles` 共用的文章分类配置规则 |
| [docs/major-editing-guide.md](./major-editing-guide.md) | 本科专业翻面卡片字段规范、楼宇查证准则与新增学院流程 |
| [docs/major-mvp-sources.md](./major-mvp-sources.md) | 22 个学院（部）、76 张本科专业卡片的官方出处与楼宇参考核对表 |
| [docs/major-research-agent.md](./major-research-agent.md) | 补全本科专业卡片前的 2026 官方招生计划与学院官网检索底稿 |
| [docs/curricula-directory.md](./curricula-directory.md) | 培养方案页面交互、333 条目录与 404 份附件口径、归档生成步骤与增补记录 |
| [docs/competition-catalog-sources.md](./competition-catalog-sources.md) | 2025 版（224 项）与 2024 版（253 项）学科竞赛分类表来源、字段口径与校验方法 |
| [docs/navigation-sources.md](./navigation-sources.md) | 武科大导航校内教务、校园服务、升学就业与在线学习链接出处 |
| [docs/navigation-discovery-sources.md](./navigation-discovery-sources.md) | 武科大导航“发现更多”（8 类 52 项）通用平台、AI 助手与工具来源核对 |
| [docs/coder-lab-sources.md](./coder-lab-sources.md) | 武科大俱乐部条目补充来源记录 |
| [docs/coder-blog-sources.md](./coder-blog-sources.md) | 校友博客简介、备注、技术栈标签、RSS 与 `FeedCard` 浮层样式核对记录 |
| [docs/campus-model.md](./campus-model.md) | 黄家湖三维校园模型：鸟瞰预载、6 并发 Meshopt 分块、对数深度缓冲与 R2 发布流程 |
| [docs/nearby-map.md](./nearby-map.md) | 周边去处地图：MapLibre + OpenFreeMap 接入、两校区与 15 个点位的 WGS84 坐标来源 |
| [docs/food-integration.md](./food-integration.md) | 食堂美食页面布局、同源只读代理与 Android 离线阅读器转发说明 |
| [docs/academic-query.md](./academic-query.md) | Web 课表、成绩绩点与课程成绩统计共用的 `/api/academic` 认证协议与安全边界 |
| [docs/schedule-production.md](./schedule-production.md) | Web 课表正式版组件分工、固定课程配色、七天本地缓存与轮询优化 |
| [docs/schedule-deployment.md](./schedule-deployment.md) | `schedule.wiki.jianges.com` 独立教务容器、持久化卷、网关限流与打包部署步骤 |
| [docs/schedule-login-templates.md](./schedule-login-templates.md) | `/previews/schedule-login` 本地学习通、学校微信、武科大助手三分支扫码实验沙盒说明 |
| [docs/schedule-feasibility.md](./schedule-feasibility.md) | Web 课表立项初期对学习通匿名分享、OAuth 与学校微信扫码的可行性实测档案 |
| [docs/schedule-rendering-research.md](./schedule-rendering-research.md) | Web 课表前端日历库选型对比、黄家湖/青山第 1–10 节作息表与七天缓存设计 |
| [docs/visual-refinement.md](./visual-refinement.md) | 窄屏目录折叠、筛选空状态重置、键盘焦点与减少动态效果微调记录 |
| [docs/bing-quality-release-2026-12-02.md](./bing-quality-release-2026-12-02.md) | Bing 收录整改：草稿 `noindex`、`.navigation` 排除、`/raw/` 响应头与来源补齐记录 |

## 3. Wiki 站点正文 `content/`（33 份）

| 分类 | 文件与页面标题 |
| --- | --- |
| 根级与关于 | [content/index.md](../content/index.md)（首页数据占位） · [content/0.overview.md](../content/0.overview.md)（写在开头） · [content/navigation.md](../content/navigation.md)（武科大导航） · [content/about.md](../content/about.md)（关于我们） · [content/contributing.md](../content/contributing.md)（贡献指南） · [content/changelog.md](../content/changelog.md)（更新日志） · [content/links.md](../content/links.md)（友情链接，草稿） · [content/components.md](../content/components.md)（早期适配组件演示） · [content/blog-components.md](../content/blog-components.md)（`blog-v3` 完整 27 个正文组件示例） |
| 校园（`1.campus/`） | [1.index.md](../content/1.campus/1.index.md)（学校简介） · [2.major.md](../content/1.campus/2.major.md)（本科专业列表） · [3.accommodation.md](../content/1.campus/3.accommodation.md)（住宿生活） · [4.enrollment.md](../content/1.campus/4.enrollment.md)（入学办理） · [5.anti-fraud.md](../content/1.campus/5.anti-fraud.md)（防骗指南） · [6.apps.md](../content/1.campus/6.apps.md)（手机必备 APP） · [7.anecdote.md](../content/1.campus/7.anecdote.md)（趣闻，草稿） · [8.feedback.md](../content/1.campus/8.feedback.md)（反馈与舆论，草稿） · [9.map.md](../content/1.campus/9.map.md)（三维校园） |
| 学习（`2.study/`） | [1.index.md](../content/2.study/1.index.md)（学习简介，草稿） · [2.curriculum.md](../content/2.study/2.curriculum.md)（课程安排） · [3.grades.md](../content/2.study/3.grades.md)（成绩与绩点） · [4.course-grade-stats.md](../content/2.study/4.course-grade-stats.md)（课程成绩统计） · [5.status.md](../content/2.study/5.status.md)（培养方案） · [6.labs.md](../content/2.study/6.labs.md)（兴趣小组跳转页） · [7.contest.md](../content/2.study/7.contest.md)（竞赛） · [8.clubs.md](../content/2.study/8.clubs.md)（社团与爱好） |
| 生活（`3.life/`） | [1.index.md](../content/3.life/1.index.md)（生活简介，草稿） · [3.groups.md](../content/3.life/3.groups.md)（兴趣群列表） · [4.delivery.md](../content/3.life/4.delivery.md)（快递与外卖） · [5.food.md](../content/3.life/5.food.md)（美食推荐） · [6.nearby.md](../content/3.life/6.nearby.md)（周边去处） |
| Coder（`4.coder/`） | [1.index.md](../content/4.coder/1.index.md)（武科大俱乐部） · [2.blog.md](../content/4.coder/2.blog.md)（个人博客） |

## 4. Android 客户端与迁移档案 `mobile/`（63 份）

### 总览、参考拆包与许可证归属（6 份）

- [mobile/README.md](../mobile/README.md)：Android 客户端功能概览、源码地图、本地预览与 CNB 优先更新
- [mobile/HISTORY.md](../mobile/HISTORY.md) 早期版本说明与验收记录
- [mobile/foundation-integration.md](../mobile/foundation-integration.md)：本机统一认证与教务/校园服务集成基线说明
- [mobile/reference-layout.md](../mobile/reference-layout.md)：参考客户端页面结构拆包与 Wiki 栏目对照记录
- [mobile/licenses/WUSTFoundation-NOTICE.md](../mobile/licenses/WUSTFoundation-NOTICE.md)：WUSTFoundation Dart 移植与历史组件第三方声明
- [mobile/licenses/liquid_glass_renderer-ATTRIBUTION.md](../mobile/licenses/liquid_glass_renderer-ATTRIBUTION.md)：液态玻璃着色器与渲染引擎归属声明

### 接口合同与历史迁移验证档案 `mobile/migration/`（57 份）

- **接口总册与业务移植（8 份）**：[api.md](../mobile/migration/api.md)（移动端接口总册） · [academic-port.md](../mobile/migration/academic-port.md)（Dart 教务移植） · [campus-port.md](../mobile/migration/campus-port.md)（校园与洗衣服务移植） · [unified-0.6.3.md](../mobile/migration/unified-0.6.3.md)（分层 SSO 与过程状态） · [dart-plan.md](../mobile/migration/dart-plan.md)（Dart 迁移计划） · [dart-0.6.0-integration.md](../mobile/migration/dart-0.6.0-integration.md) · [dart-0.6.1-integration.md](../mobile/migration/dart-0.6.1-integration.md) · [swift-0.5.0-integration.md](../mobile/migration/swift-0.5.0-integration.md)
- **登录认证、密钥与验证码（7 份）**：[slider-0.6.1.md](../mobile/migration/slider-0.6.1.md)（滑块轨迹校准与测量） · [otp-login.md](../mobile/migration/otp-login.md)（校外 OTP 绑定） · [school-passkey.md](../mobile/migration/school-passkey.md)（本机通行密钥） · [silent-login-0.6.24.md](../mobile/migration/silent-login-0.6.24.md) · [silent-login-0.6.25.md](../mobile/migration/silent-login-0.6.25.md) · [academic-session-0.6.26.md](../mobile/migration/academic-session-0.6.26.md) · [dorm-verification.md](../mobile/migration/dorm-verification.md)（宿舍极验弹层）
- **一卡通钱包、洗衣与成绩统计（12 份）** [grades-2083.md](../mobile/migration/grades-2083.md) · [grades-2082.md](../mobile/migration/grades-2082.md) · [campus-card-2071.md](../mobile/migration/campus-card-2071.md) · [campus-card-2072.md](../mobile/migration/campus-card-2072.md) · [campus-card-2073.md](../mobile/migration/campus-card-2073.md) · [campus-card-2074.md](../mobile/migration/campus-card-2074.md) · [campus-card-2075.md](../mobile/migration/campus-card-2075.md) · [laundry-0.6.27.md](../mobile/migration/laundry-0.6.27.md) · [laundry-building-0.6.29.md](../mobile/migration/laundry-building-0.6.29.md) · [course-stats-0.6.30.md](../mobile/migration/course-stats-0.6.30.md) · [phone-fixes-0.6.31.md](../mobile/migration/phone-fixes-0.6.31.md) · [auto-sync-0.6.32.md](../mobile/migration/auto-sync-0.6.32.md)
- **M3E 界面、液态玻璃、动效与平板适配（20 份）**：[high-refresh-rate.md](../mobile/migration/high-refresh-rate.md) · [material-3-expressive.md](../mobile/migration/material-3-expressive.md) · [liquid-glass.md](../mobile/migration/liquid-glass.md) · [touch-home.md](../mobile/migration/touch-home.md) · [size-0.6.28.md](../mobile/migration/size-0.6.28.md) · [ux-0.6.32.md](../mobile/migration/ux-0.6.32.md) · [dock-plan.md](../mobile/migration/dock-plan.md) · [dock-update.md](../mobile/migration/dock-update.md) · [dock-motion.md](../mobile/migration/dock-motion.md) · [dock-agenda.md](../mobile/migration/dock-agenda.md) · [dock-compact.md](../mobile/migration/dock-compact.md) · [device-2067.md](../mobile/migration/device-2067.md) · [device-2068.md](../mobile/migration/device-2068.md) · [motion-2070.md](../mobile/migration/motion-2070.md) · [motion-2076.md](../mobile/migration/motion-2076.md) · [tablet-2077.md](../mobile/migration/tablet-2077.md) · [tablet-2078.md](../mobile/migration/tablet-2078.md) · [interaction-2079.md](../mobile/migration/interaction-2079.md) · [interaction-2080.md](../mobile/migration/interaction-2080.md) · [interaction-2081.md](../mobile/migration/interaction-2081.md)
- **正式发版记录与反馈队列（10 份）** [cnb-release.md](../mobile/migration/cnb-release.md) · [release-0.7.0.md](../mobile/migration/release-0.7.0.md) · [release-0.6.38.md](../mobile/migration/release-0.6.38.md) · [release-0.6.37.md](../mobile/migration/release-0.6.37.md) · [release-0.6.36.md](../mobile/migration/release-0.6.36.md) · [release-0.6.32.md](../mobile/migration/release-0.6.32.md) · [release-0.6.33.md](../mobile/migration/release-0.6.33.md) · [release-0.6.34.md](../mobile/migration/release-0.6.34.md) · [release-0.6.35.md](../mobile/migration/release-0.6.35.md) · [preview-queue.md](../mobile/migration/preview-queue.md)

## 5. 上游开源组件快照说明 `vendor/`（9 份）

| 文件 | 内容说明 |
| --- | --- |
| [vendor/blog-v3/README.md](../vendor/blog-v3/README.md) | `blog-v3` 完整组件迁移范围、必要适配点与验证记录 |
| [vendor/blog-v3/example.md](../vendor/blog-v3/example.md) | 上游 `content/previews/example.md` 原始正文快照 |
| [vendor/xupt-wiki/README.md](../vendor/xupt-wiki/README.md) | 西邮 Wiki Coder 原版组件与 `LinkList` 迁移说明 |
| [vendor/xupt-wiki/pages/index.md](../vendor/xupt-wiki/pages/index.md) | 上游西邮实验室页面快照 |
| [vendor/xupt-wiki/pages/blog.md](../vendor/xupt-wiki/pages/blog.md) | 上游西邮个人博客页面快照 |
| [vendor/xupt-nav/README.md](../vendor/xupt-nav/README.md) | CO 导航（GPL-3.0）上游快照校验值与武科大适配边界 |
| [vendor/xupt-nav/upstream-README.md](../vendor/xupt-nav/upstream-README.md) | `xupt-nav` 上游原始 README |
| [vendor/eat-in-wust/README.md](../vendor/eat-in-wust/README.md) | “吃在武科”无框架匿名读取客户端快照说明 |
| [vendor/wenku8-high-refresh/README.md](../vendor/wenku8-high-refresh/README.md) | `Wenku8_Flutter` Android 高刷新率控制器快照说明 |

## 附：未纳入 Git 公共仓库的本地归档说明

以下目录已在 `.gitignore` 中排除，仅保存在维护者本机环境，因此不在上表建立超链接，避免普通克隆工作区出现死链：

- `docs/curricula/`：本科与研究生各学院培养方案原始采集归档、学院 README 与覆盖总表（公开站点所需的生成清单与白名单附件已随公共仓库发布）。
- `WUSTFoundation-android/`：早期独立参考仓库与 Swift 原始快照。
- `research/`、`docs/academic-password-api.md`、`artifacts/`：本地阶段性调研草稿与独立隔离副本。
