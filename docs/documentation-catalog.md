# WUST Wiki 文档总目录

编目基线：2026-12-01，整理前工作区。快速定位任务见 [维护速查](maintenance-index.md)，操作与历史结论见 [维护手册](maintenance-handbook.md)。

主工作区及 Foundation 参考库共 192 份 Markdown 和版本说明，另列 SEO 隔离副本的 82 份文档。收录本地被 Git 忽略的培养方案索引；不遍历依赖、构建输出、缓存、临时目录和目录联接。PDF、Office 原件和许可证全文通过原有资料清单及许可入口查阅。

[文档清单 JSON](documentation-inventory.json) 保存每份文档的标题、章节、字节数、行数和整理前 SHA-256，便于后续比较。新增的手册、速查及本目录不计入这 192 份。

## 总览

| 分组 | 文档数 |
| --- | ---: |
| 项目入口与资料规范 | 5 |
| 功能维护文档 | 19 |
| Android 与迁移合同 | 14 |
| 组件来源与上游快照 | 8 |
| 研究与历次核对 | 19 |
| Wiki 页面正文 | 31 |
| 本地本科归档索引 | 29 |
| 本地研究生归档索引 | 47 |
| 培养方案总索引 | 1 |
| Foundation 独立参考仓库 | 19 |
| SEO 隔离副本 | 82 |

## 项目入口与资料规范

| 文件 | 标题与内容入口 |
| --- | --- |
| [AGENTS.md](<../AGENTS.md>) | 后续 Agent 工作指引；安卓统一认证现状补充（2026-11-25，0.6.3）、安卓 Dart 现状补充（2026-11-25）、安卓 0.5.0 补充（2026-11-24） |
| [README.md](<../README.md>) | WUST Wiki；项目简介、环境要求、快速开始（Web） |
| [sources/wust-2024-freshman-guide.md](<../sources/wust-2024-freshman-guide.md>) | 《WUST 2024 级新生宝典》来源索引；来源身份、章节与 PDF 页码、使用优先级 |
| [templates/article.md](<../templates/article.md>) | 条目名称；核实并发布后填写，格式 YYYY-MM-DD；未填写时不会进入最近更新。、updated: '2026-09-12'、适用范围 |
| [THIRD_PARTY_NOTICES.md](<../THIRD_PARTY_NOTICES.md>) | 第三方来源；正文组件：blog-v3、blog-v3 原版示例组件、栏目与首页入口：西邮 Wiki |

## 功能维护文档

| 文件 | 标题与内容入口 |
| --- | --- |
| [docs/academic-password-api.md](<../docs/academic-password-api.md>) | Wiki 教务密码登录接口；请求头、新版学校扫码、旧版密码动作 |
| [docs/academic-query.md](<../docs/academic-query.md>) | 成绩与课表共用学校统一认证；页面与数据、会话边界、接口 |
| [docs/coder-blog-sources.md](<../docs/coder-blog-sources.md>) | 校友博客简介来源；2026-09-27 完整资料补充 |
| [docs/competition-catalog-sources.md](<../docs/competition-catalog-sources.md>) | 竞赛目录来源与维护；来源边界、数据入口、不可自动修正的原文差异 |
| [docs/curricula-directory.md](<../docs/curricula-directory.md>) | 培养方案页面；交互与样式、数据来源与边界、更新 |
| [docs/food-integration.md](<../docs/food-integration.md>) | 美食页面接入；展示布局、复用与适配、接口和数据语义 |
| [docs/major-editing-guide.md](<../docs/major-editing-guide.md>) | 本科专业列表填写指南；目标与当前范围、修改入口、新增一个学院的步骤 |
| [docs/major-mvp-sources.md](<../docs/major-mvp-sources.md>) | 本科专业卡片来源与核对记录；本轮补全、学院、官网与地点字段、专业范围与已知差异 |
| [docs/major-research-agent.md](<../docs/major-research-agent.md>) | 武汉科技大学本科专业列表补全：官方资料检索；先给结论、统一来源、尚未做卡片的学院与专业 |
| [docs/navigation-discovery-sources.md](<../docs/navigation-discovery-sources.md>) | 发现更多：扩充来源；本地验证、电脑入门课程补充（78 个入口）、历史验证（77 个入口） |
| [docs/navigation-sources.md](<../docs/navigation-sources.md>) | 武科大导航链接来源；教务学习、校园服务、升学就业 |
| [docs/nearby-map.md](<../docs/nearby-map.md>) | 周边去处地图；实现与成本、坐标来源、验证 |
| [docs/README.md](<../docs/README.md>) | WUST Wiki；前言、这里有什么、一起来写 |
| [docs/schedule-deployment.md](<../docs/schedule-deployment.md>) | 学校课表后端；Wiki 调用、旧接口兼容、部署与维护 |
| [docs/schedule-feasibility.md](<../docs/schedule-feasibility.md>) | 课表查询接入可行性；结论、学习通：实测证据、学校与武科大助手：认证边界 |
| [docs/schedule-login-templates.md](<../docs/schedule-login-templates.md>) | 课表扫码登录实现模板；一条命令启动、三个方案的实际边界、源码入口与复用分类 |
| [docs/schedule-production.md](<../docs/schedule-production.md>) | 学校课表正式版；实现边界、七天缓存、验证 |
| [docs/schedule-rendering-research.md](<../docs/schedule-rendering-research.md>) | 课表渲染与七天缓存方案；交互样例、现有边界、候选比较 |
| [docs/visual-refinement.md](<../docs/visual-refinement.md>) | 视觉与交互调整（2026-09-24）；实际改动、验证、单独回退本轮改动 |

## Android 与迁移合同

| 文件 | 标题与内容入口 |
| --- | --- |
| [mobile/foundation-integration.md](<../mobile/foundation-integration.md>) | 0.6.3 统一认证与业务会话集成；源码与完整接口、实测与未验证边界、构建和交付 |
| [mobile/licenses/WUSTFoundation-NOTICE.md](<../mobile/licenses/WUSTFoundation-NOTICE.md>) | 第三方来源 |
| [mobile/migration/academic-port.md](<../mobile/migration/academic-port.md>) | Dart 教务模块接口与移植记录；入口、通用返回模型与 UI 调用、resource 接口 |
| [mobile/migration/api.md](<../mobile/migration/api.md>) | 移动端接口总册（0.6.3）；应用入口、resource 索引、通用结果与界面动作 |
| [mobile/migration/campus-port.md](<../mobile/migration/campus-port.md>) | 0.6.3 授权合同更新；校园服务 Dart 移植与接口合同、来源与实现分类、依赖合同与生命周期 |
| [mobile/migration/dart-0.6.0-integration.md](<../mobile/migration/dart-0.6.0-integration.md>) | 0.6.0 Dart 业务集成与验证；登录和使用、入口与实现、接口与源码 |
| [mobile/migration/dart-0.6.1-integration.md](<../mobile/migration/dart-0.6.1-integration.md>) | 0.6.1 Dart 业务集成与验证；0.6.0现场回归与0.6.1修复、登录和使用、入口与实现 |
| [mobile/migration/dart-plan.md](<../mobile/migration/dart-plan.md>) | Dart 业务迁移工作流；验收谓词、阶段与分工、模块合同 |
| [mobile/migration/slider-0.6.1.md](<../mobile/migration/slider-0.6.1.md>) | 0.6.1 滑块回归与测量；测量合同、已复现、修复内容 |
| [mobile/migration/swift-0.5.0-integration.md](<../mobile/migration/swift-0.5.0-integration.md>) | 0.5.0 本机教务集成与验证；调用与登录、入口及呈现、验证结果 |
| [mobile/migration/unified-0.6.3.md](<../mobile/migration/unified-0.6.3.md>) | 0.6.3 统一认证、业务会话与过程状态；协议选择与来源、恢复和失败、统一过程状态 |
| [mobile/README.md](<../mobile/README.md>) | 武科大 Wiki 安卓客户端；0.6.15 页面间距与洗衣订单、0.6.14 周次选择与页面布局、0.6.13 自定义课程 |
| [mobile/reference-layout.md](<../mobile/reference-layout.md>) | 武科大助手 5.3.1.150 页面拆包记录；检查方法和证据范围、原版的页面结构、Wiki 客户端的导航 |
| [mobile/release-notes.txt](<../mobile/release-notes.txt>) | release-notes.txt |

## 组件来源与上游快照

| 文件 | 标题与内容入口 |
| --- | --- |
| [vendor/blog-v3/example.md](<../vendor/blog-v3/example.md>) | 组件样式示例；type: story、在 Markdown 中使用组件、通过 CSS 类名控制样式 |
| [vendor/blog-v3/README.md](<../vendor/blog-v3/README.md>) | blog-v3 完整组件迁移；文件位置、必要适配、验证记录（2026-09-13） |
| [vendor/eat-in-wust/README.md](<../vendor/eat-in-wust/README.md>) | 吃在武科匿名读取客户端 |
| [vendor/xupt-nav/README.md](<../vendor/xupt-nav/README.md>) | CO 导航上游快照与武科大适配；精确快照、原版实现与适配边界、许可与维护 |
| [vendor/xupt-nav/upstream-README.md](<../vendor/xupt-nav/upstream-README.md>) | CO导航 - 西邮导航服务；本地开发、方式一、方式二 |
| [vendor/xupt-wiki/pages/blog.md](<../vendor/xupt-wiki/pages/blog.md>) | 个人博客列表 |
| [vendor/xupt-wiki/pages/index.md](<../vendor/xupt-wiki/pages/index.md>) | 实验室列表 |
| [vendor/xupt-wiki/README.md](<../vendor/xupt-wiki/README.md>) | 西邮 Coder 原版组件迁移；APP 列表模板补充（2026-09-13）、原版复用范围、必要适配 |

## 研究与历次核对

| 文件 | 标题与内容入口 |
| --- | --- |
| [research/android-custom-courses.md](<../research/android-custom-courses.md>) | WUST Wiki 安卓端自定义课程调研；社区反馈、成熟学生课表和多来源日历、上游实现与官方说明 |
| [research/campus-wiki-writing-2026-09-24.md](<../research/campus-wiki-writing-2026-09-24.md>) | 校园 Wiki 开篇写法参考；阅读记录、USTC 不完全入学指南、南科手册 |
| [research/coder-implementation.md](<../research/coder-implementation.md>) | Coder 目录实现与验证；实现、验证 |
| [research/component-motion-visual-audit-2026-09-24.md](<../research/component-motion-visual-audit-2026-09-24.md>) | WUST Wiki / 博客组件、动效与视觉优化研究；范围与判断方式、已有能力：避免重复建设、候选组件与页面优先级 |
| [research/curricula-expansion-2026-10-01.md](<../research/curricula-expansion-2026-10-01.md>) | 培养方案补充检索与页面接入；本轮成果、仍未覆盖的范围、来源与核验记录 |
| [research/curricula-followup-2026-10-02.md](<../research/curricula-followup-2026-10-02.md>) | 培养方案继续检索及完成核对；新取得原件、补齐既有扫描目录、本科覆盖及访问边界 |
| [research/curricula-followup-2026-11-30.md](<../research/curricula-followup-2026-11-30.md>) | 培养方案补充检索（2026-11-30）；研究生验证码附件补全、本科生院2017级历史原件、人工智能学院2025版与香涛空表复查 |
| [research/curricula-followup-2026-12-01.md](<../research/curricula-followup-2026-12-01.md>) | 培养方案补充检索（2026-12-01）；待核的2023年辅修材料、待核的2024年微专业课程清单、教务入口会话复核 |
| [research/curricula-graduate-followup-2026-10-02.md](<../research/curricula-graduate-followup-2026-10-02.md>) | 研究生培养方案历史与留学版本追加核验（2026-10-02）；计算机科学与技术学院：2024级研究生培养方案（附件1）、计算机科学与技术学院：2024级研究生培养方案（附件2）、城市建设学院：2024级设计研究生培养方案 |
| [research/curricula-graduate-sources-2026-09-30.md](<../research/curricula-graduate-sources-2026-09-30.md>) | 研究生培养方案补充检索；已归档的真正新增版本、化工正文位置、城建正文位置 |
| [research/curricula-scanned-headings-2026-10-02.md](<../research/curricula-scanned-headings-2026-10-02.md>) | 2026扫描版研究生方案目录核验；计算机科学与技术学院、数学与系统科学学院 |
| [research/curricula-specialized-followup-2026-10-02.md](<../research/curricula-specialized-followup-2026-10-02.md>) | 医学、自动化、数理学院培养方案继续检索；实际新增原件、本科缺口与实测证据、人工智能与自动化学院 |
| [research/curricula-specialized-sources-2026-09-30.md](<../research/curricula-specialized-sources-2026-09-30.md>) | 本科培养方案专项补充检索；已新增官方原件、去重及检索边界、网络验证说明 |
| [research/curricula-undergrad-followup-2026-10-02.md](<../research/curricula-undergrad-followup-2026-10-02.md>) | 本科培养方案缺口再检索：材料、冶能、机械、管理、艺术、体育；材料学院：目录可见，专业原页要求认证、冶金与能源：5条原页均为专业或项目介绍、机械：本科及规范/资源目录未列普通专业完整方案 |
| [research/curricula-undergraduate-sources-2026-09-30.md](<../research/curricula-undergraduate-sources-2026-09-30.md>) | 本科缺口学院官方培养方案检索；已新增并核验的完整官方原件、医学部迁移附件恢复（额外新增2份）、逐学院检索结果与排除理由 |
| [research/grade-display-community.md](<../research/grade-display-community.md>) | 社区成绩展示方案调研；精选案例、1. 武科大助手：同校产品参照、2. 福大助手：学期摘要 + 成绩卡片 |
| [research/wenku8-flutter-motion-audit-2026-11-23.md](<../research/wenku8-flutter-motion-audit-2026-11-23.md>) | Wenku8_Flutter 动效全层级源码审计；1. 动效时序与属性、2. 按页面层级追踪、3. 跟手、状态与中断 |
| [research/wiki-contribution-guide-2026-09-24.md](<../research/wiki-contribution-guide-2026-09-24.md>) | Wiki 贡献指南社区调研；一手社区资料、推荐正文结构、本项目落地要点 |
| [research/wiki-framework-options.md](<../research/wiki-framework-options.md>) | WUST Wiki 框架候选调查；结论与决策条件、官方事实比较、参考站和博客源码审阅 |

## Wiki 页面正文

| 文件 | 标题与内容入口 |
| --- | --- |
| [content/0.overview.md](<../content/0.overview.md>) | 写在开头 |
| [content/1.campus/1.index.md](<../content/1.campus/1.index.md>) | 学校简介；校史简览、校区、官方入口 |
| [content/1.campus/2.major.md](<../content/1.campus/2.major.md>) | 本科专业列表；说明、材料科学与工程学院、城市建设学院 |
| [content/1.campus/3.accommodation.md](<../content/1.campus/3.accommodation.md>) | 住宿生活；寝室区域概览、沁湖一舍寝室查询、生活服务速查 |
| [content/1.campus/4.enrollment.md](<../content/1.campus/4.enrollment.md>) | 入学办理；1.入学准备、办理户口迁移手续、办理党、团员组织关系转接手续 |
| [content/1.campus/5.anti-fraud.md](<../content/1.campus/5.anti-fraud.md>) | 防骗指南；高频风险话术、核验顺序 |
| [content/1.campus/6.apps.md](<../content/1.campus/6.apps.md>) | 手机必备 APP；校园事务、学习工具、组织与志愿 |
| [content/1.campus/7.anecdote.md](<../content/1.campus/7.anecdote.md>) | 趣闻 |
| [content/1.campus/8.feedback.md](<../content/1.campus/8.feedback.md>) | 反馈与舆论 |
| [content/2.study/1.index.md](<../content/2.study/1.index.md>) | 学习简介 |
| [content/2.study/2.curriculum.md](<../content/2.study/2.curriculum.md>) | 课程安排；课表查询、行政班和教学班、教室编号 |
| [content/2.study/3.grades.md](<../content/2.study/3.grades.md>) | 成绩与绩点；学分与绩点、综合测评 |
| [content/2.study/5.status.md](<../content/2.study/5.status.md>) | 培养方案 |
| [content/2.study/6.labs.md](<../content/2.study/6.labs.md>) | 兴趣小组 |
| [content/2.study/7.contest.md](<../content/2.study/7.contest.md>) | 竞赛；竞赛目录、A、B、C 类（2025年版）、如何报名与寻找校内组织单位 |
| [content/2.study/8.clubs.md](<../content/2.study/8.clubs.md>) | 社团与爱好 |
| [content/3.life/1.index.md](<../content/3.life/1.index.md>) | 生活简介 |
| [content/3.life/3.groups.md](<../content/3.life/3.groups.md>) | 兴趣群列表 |
| [content/3.life/4.delivery.md](<../content/3.life/4.delivery.md>) | 快递与外卖；黄家湖校区、开学寄大件、外卖 |
| [content/3.life/5.food.md](<../content/3.life/5.food.md>) | 美食推荐；食堂菜单与评价 |
| [content/3.life/6.nearby.md](<../content/3.life/6.nearby.md>) | 周边去处 |
| [content/4.coder/1.index.md](<../content/4.coder/1.index.md>) | 武科大俱乐部 |
| [content/4.coder/2.blog.md](<../content/4.coder/2.blog.md>) | 个人博客 |
| [content/about.md](<../content/about.md>) | 关于我们；致谢 |
| [content/blog-components.md](<../content/blog-components.md>) | 原博客完整组件示例；在 Markdown 中使用组件、通过 CSS 类名控制样式、Markdown 语法组件 |
| [content/changelog.md](<../content/changelog.md>) | 更新日志；2026-10-04、2026-09-24、2026-09-22 |
| [content/components.md](<../content/components.md>) | 正文组件；链接卡片、提示框、折叠块 |
| [content/contributing.md](<../content/contributing.md>) | 贡献指南；提供资料或反馈问题、直接修改页面、内容怎么写 |
| [content/index.md](<../content/index.md>) | WUST Wiki |
| [content/links.md](<../content/links.md>) | 友情链接 |
| [content/navigation.md](<../content/navigation.md>) | 武科大导航 |

## 本地本科归档索引

| 文件 | 标题与内容入口 |
| --- | --- |
| [docs/curricula/本科/QQ群与其他非官方线索.md](<../docs/curricula/本科/QQ群与其他非官方线索.md>) | QQ群与其他非官方线索；本地 QQ 导出检索、2026-09-23 全量附件复核、公开社交平台检索 |
| [docs/curricula/本科/README.md](<../docs/curricula/本科/README.md>) | 武汉科技大学本科专业培养方案汇编；使用范围、校级规则与官方入口、按学院浏览 |
| [docs/curricula/本科/人工智能与自动化学院/README.md](<../docs/curricula/本科/人工智能与自动化学院/README.md>) | 人工智能与自动化学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/体育学院/README.md](<../docs/curricula/本科/体育学院/README.md>) | 体育学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/公共卫生学院/README.md](<../docs/curricula/本科/公共卫生学院/README.md>) | 公共卫生学院；专业培养方案索引、学院范围与版本备注、2026-10-01 补充核验 |
| [docs/curricula/本科/冶金与能源学院/README.md](<../docs/curricula/本科/冶金与能源学院/README.md>) | 冶金与能源学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/化学与化工学院/README.md](<../docs/curricula/本科/化学与化工学院/README.md>) | 化学与化工学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/医学部/README.md](<../docs/curricula/本科/医学部/README.md>) | 医学部；专业培养方案索引、学院范围与版本备注、2026-10-01 补充核验 |
| [docs/curricula/本科/历史专业与版本线索.md](<../docs/curricula/本科/历史专业与版本线索.md>) | 历史专业与版本线索；历史年级方案与往届网页、公开方案目录、修订报道和待核专业、专业范围口径 |
| [docs/curricula/本科/城市建设学院/README.md](<../docs/curricula/本科/城市建设学院/README.md>) | 城市建设学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/外国语学院/README.md](<../docs/curricula/本科/外国语学院/README.md>) | 外国语学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/外国语学院/非官方渠道-待核/README.md](<../docs/curricula/本科/外国语学院/非官方渠道-待核/README.md>) | 外国语学院第三方培养方案候选；德语专业：2018级候选 |
| [docs/curricula/本科/数学与系统科学学院/README.md](<../docs/curricula/本科/数学与系统科学学院/README.md>) | 数学与系统科学学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/数学与系统科学学院/非官方渠道-用户提供/README.md](<../docs/curricula/本科/数学与系统科学学院/非官方渠道-用户提供/README.md>) | 统计学用户提供材料 |
| [docs/curricula/本科/机械工程学院/README.md](<../docs/curricula/本科/机械工程学院/README.md>) | 机械工程学院；专业培养方案索引、学院范围与版本备注、2026-10-01 补充核验 |
| [docs/curricula/本科/材料科学与工程学院/README.md](<../docs/curricula/本科/材料科学与工程学院/README.md>) | 材料科学与工程学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/汽车与交通工程学院/README.md](<../docs/curricula/本科/汽车与交通工程学院/README.md>) | 汽车与交通工程学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/法学与经济学院/README.md](<../docs/curricula/本科/法学与经济学院/README.md>) | 法学与经济学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/物理与力学学院/README.md](<../docs/curricula/本科/物理与力学学院/README.md>) | 物理与力学学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/生命科学与健康学院/README.md](<../docs/curricula/本科/生命科学与健康学院/README.md>) | 生命科学与健康学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/电子信息学院/README.md](<../docs/curricula/本科/电子信息学院/README.md>) | 电子信息学院；专业培养方案索引、学院范围与版本备注、2026-10-01 补充核验 |
| [docs/curricula/本科/管理学院/README.md](<../docs/curricula/本科/管理学院/README.md>) | 管理学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/艺术与设计学院/README.md](<../docs/curricula/本科/艺术与设计学院/README.md>) | 艺术与设计学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/补充来源检索-20260923.md](<../docs/curricula/本科/补充来源检索-20260923.md>) | 本科培养方案补充来源检索（2026-09-23）；检索范围与边界、新发现或需要补充的官方线索、公共卫生学院｜卫生检验与检疫 |
| [docs/curricula/本科/计算机科学与技术学院/README.md](<../docs/curricula/本科/计算机科学与技术学院/README.md>) | 计算机科学与技术学院；专业培养方案索引、学院范围与版本备注、QQ群文件线索（未核验） |
| [docs/curricula/本科/计算机科学与技术学院/非官方渠道-用户提供/README.md](<../docs/curricula/本科/计算机科学与技术学院/非官方渠道-用户提供/README.md>) | 计算机学院用户提供材料；PDF、2024级ZIP及其中的DOC原件、收录边界 |
| [docs/curricula/本科/资源与环境工程学院/README.md](<../docs/curricula/本科/资源与环境工程学院/README.md>) | 资源与环境工程学院；专业培养方案索引、学院范围与版本备注、暂无法取得的方案目录入口 |
| [docs/curricula/本科/马克思主义学院/README.md](<../docs/curricula/本科/马克思主义学院/README.md>) | 马克思主义学院；专业培养方案索引、学院范围与版本备注 |
| [docs/curricula/本科/马德里康普顿斯学院/README.md](<../docs/curricula/本科/马德里康普顿斯学院/README.md>) | 马德里康普顿斯学院；专业培养方案索引、学院范围与版本备注 |

## 本地研究生归档索引

| 文件 | 标题与内容入口 |
| --- | --- |
| [docs/curricula/研究生/README.md](<../docs/curricula/研究生/README.md>) | 武汉科技大学研究生培养方案资料索引；校方合编资料：按学院查看、尚待取得或核实 |
| [docs/curricula/研究生/人工智能与自动化学院/README.md](<../docs/curricula/研究生/人工智能与自动化学院/README.md>) | 人工智能与自动化学院研究生培养方案；2026版研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/人工智能与自动化学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/人工智能与自动化学院/校方合编摘录（版本待核）/README.md>) | 人工智能与自动化学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/体育学院/README.md](<../docs/curricula/研究生/体育学院/README.md>) | 体育学院研究生培养方案；校方合编摘录（版本待核） |
| [docs/curricula/研究生/体育学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/体育学院/校方合编摘录（版本待核）/README.md>) | 体育学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/公共卫生学院/README.md](<../docs/curricula/研究生/公共卫生学院/README.md>) | 公共卫生学院研究生培养方案；2025公共卫生专业硕士、2024公共卫生与预防医学学术硕士、校方合编摘录（版本待核） |
| [docs/curricula/研究生/公共卫生学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/公共卫生学院/校方合编摘录（版本待核）/README.md>) | 公共卫生学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/冶金与能源学院/README.md](<../docs/curricula/研究生/冶金与能源学院/README.md>) | 冶金与能源学院研究生培养方案；2025级研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/冶金与能源学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/冶金与能源学院/校方合编摘录（版本待核）/README.md>) | 冶金与能源学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/化学与化工学院/README.md](<../docs/curricula/研究生/化学与化工学院/README.md>) | 化学与化工学院研究生培养方案；2025版研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/化学与化工学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/化学与化工学院/校方合编摘录（版本待核）/README.md>) | 化学与化工学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/化学与化工学院/留学生方案索引.md](<../docs/curricula/研究生/化学与化工学院/留学生方案索引.md>) | 留学研究生培养方案 |
| [docs/curricula/研究生/医学部/README.md](<../docs/curricula/研究生/医学部/README.md>) | 医学部研究生培养方案；2025临床医学专业硕士、2025护理专业硕士、2024药学专业硕士 |
| [docs/curricula/研究生/医学部/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/医学部/校方合编摘录（版本待核）/README.md>) | 医学部：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/城市建设学院/README.md](<../docs/curricula/研究生/城市建设学院/README.md>) | 城市建设学院研究生培养方案；2025级研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/城市建设学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/城市建设学院/校方合编摘录（版本待核）/README.md>) | 城市建设学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/外国语学院/README.md](<../docs/curricula/研究生/外国语学院/README.md>) | 外国语学院研究生培养方案；2025版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/外国语学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/外国语学院/校方合编摘录（版本待核）/README.md>) | 外国语学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/数学与系统科学学院/README.md](<../docs/curricula/研究生/数学与系统科学学院/README.md>) | 数学与系统科学学院研究生培养方案；2026版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/数学与系统科学学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/数学与系统科学学院/校方合编摘录（版本待核）/README.md>) | 数学与系统科学学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/机械工程学院/README.md](<../docs/curricula/研究生/机械工程学院/README.md>) | 机械工程学院研究生培养方案；2026版研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/机械工程学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/机械工程学院/校方合编摘录（版本待核）/README.md>) | 机械工程学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/材料学部/README.md](<../docs/curricula/研究生/材料学部/README.md>) | 材料学部研究生培养方案；2025版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/材料学部/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/材料学部/校方合编摘录（版本待核）/README.md>) | 材料学部：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/校方合编原件/2018版历史方案目录.md](<../docs/curricula/研究生/校方合编原件/2018版历史方案目录.md>) | 2018版全校研究生培养方案历史原件；武汉科技大学学术学位研究生培养方案（2018版）、武汉科技大学专业学位研究生培养方案（2018版） |
| [docs/curricula/研究生/校方合编原件/README.md](<../docs/curricula/研究生/校方合编原件/README.md>) | 校方合编研究生培养方案原件 |
| [docs/curricula/研究生/汽车与交通工程学院/README.md](<../docs/curricula/研究生/汽车与交通工程学院/README.md>) | 汽车与交通工程学院研究生培养方案；2026低空技术与工程学术硕士、2026低空技术与工程学术博士、2025车辆工程学术硕士 |
| [docs/curricula/研究生/汽车与交通工程学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/汽车与交通工程学院/校方合编摘录（版本待核）/README.md>) | 汽车与交通工程学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/法学与经济学院/README.md](<../docs/curricula/研究生/法学与经济学院/README.md>) | 法学与经济学院研究生培养方案；2025版研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/法学与经济学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/法学与经济学院/校方合编摘录（版本待核）/README.md>) | 法学与经济学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/物理与力学学院/README.md](<../docs/curricula/研究生/物理与力学学院/README.md>) | 物理与力学学院研究生培养方案；2026版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/物理与力学学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/物理与力学学院/校方合编摘录（版本待核）/README.md>) | 物理与力学学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/生命科学与健康学院/README.md](<../docs/curricula/研究生/生命科学与健康学院/README.md>) | 生命科学与健康学院研究生培养方案；2026生物医药工程学术博士、2026生物医药工程硕博连读、2026生物与医药专业硕士 |
| [docs/curricula/研究生/生命科学与健康学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/生命科学与健康学院/校方合编摘录（版本待核）/README.md>) | 生命科学与健康学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/电子信息学院/README.md](<../docs/curricula/研究生/电子信息学院/README.md>) | 电子信息学院研究生培养方案；校方合编摘录（版本待核） |
| [docs/curricula/研究生/电子信息学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/电子信息学院/校方合编摘录（版本待核）/README.md>) | 电子信息学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/管理学院/README.md](<../docs/curricula/研究生/管理学院/README.md>) | 管理学院研究生培养方案；2025会计专业硕士MPAcc、2025管理科学与工程学术硕士、2025管理科学与工程硕博连读与直博 |
| [docs/curricula/研究生/管理学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/管理学院/校方合编摘录（版本待核）/README.md>) | 管理学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/艺术与设计学院/README.md](<../docs/curricula/研究生/艺术与设计学院/README.md>) | 艺术与设计学院研究生培养方案；2025级硕士研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/艺术与设计学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/艺术与设计学院/校方合编摘录（版本待核）/README.md>) | 艺术与设计学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/计算机科学与技术学院/README.md](<../docs/curricula/研究生/计算机科学与技术学院/README.md>) | 计算机科学与技术学院研究生培养方案；2026级研究生培养方案、校方合编摘录（版本待核）、校方合编关联方案 |
| [docs/curricula/研究生/计算机科学与技术学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/计算机科学与技术学院/校方合编摘录（版本待核）/README.md>) | 计算机科学与技术学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/资源与环境工程学院/README.md](<../docs/curricula/研究生/资源与环境工程学院/README.md>) | 资源与环境工程学院研究生培养方案；2025版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/资源与环境工程学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/资源与环境工程学院/校方合编摘录（版本待核）/README.md>) | 资源与环境工程学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/马克思主义学院/README.md](<../docs/curricula/研究生/马克思主义学院/README.md>) | 马克思主义学院研究生培养方案；2024级学术硕士培养方案、2025版研究生培养方案、校方合编摘录（版本待核） |
| [docs/curricula/研究生/马克思主义学院/校方合编摘录（版本待核）/README.md](<../docs/curricula/研究生/马克思主义学院/校方合编摘录（版本待核）/README.md>) | 马克思主义学院：校方合编方案摘录（版本待核）；摘录 |
| [docs/curricula/研究生/马德里康普顿斯学院/README.md](<../docs/curricula/研究生/马德里康普顿斯学院/README.md>) | 马德里康普顿斯学院研究生培养方案 |

## 培养方案总索引

| 文件 | 标题与内容入口 |
| --- | --- |
| [docs/curricula/README.md](<../docs/curricula/README.md>) | 武汉科技大学培养方案资料汇编；使用说明、目前主要缺口 |

## Foundation 独立参考仓库

| 文件 | 标题与内容入口 |
| --- | --- |
| [WUSTFoundation-android/Android/README.md](<../WUSTFoundation-android/Android/README.md>) | WUSTFoundation Android；使用、实现与来源、构建 |
| [WUSTFoundation-android/Android/THIRD_PARTY_NOTICES.md](<../WUSTFoundation-android/Android/THIRD_PARTY_NOTICES.md>) | 第三方来源 |
| [WUSTFoundation-android/Android/VERIFICATION.md](<../WUSTFoundation-android/Android/VERIFICATION.md>) | APK 验证记录；登录行为、当前版本已验证、此前已完成的 Android 验证 |
| [WUSTFoundation-android/Documentation/CreditProgress.md](<../WUSTFoundation-android/Documentation/CreditProgress.md>) | 学分完成情况查询 |
| [WUSTFoundation-android/Documentation/Exams.md](<../WUSTFoundation-android/Documentation/Exams.md>) | 本科生考试安排查询；网页入口与当前证据、App 调用流程、返回内容 |
| [WUSTFoundation-android/Documentation/Grades.md](<../WUSTFoundation-android/Documentation/Grades.md>) | 本科生课程成绩查询；实际入口与验证范围、App 接入步骤、查询条件与服务器字段 |
| [WUSTFoundation-android/Documentation/LaundryLogin.md](<../WUSTFoundation-android/Documentation/LaundryLogin.md>) | 胖乖生活登录；短信登录与复用、有效期、查询洗衣机 |
| [WUSTFoundation-android/Documentation/Library.md](<../WUSTFoundation-android/Documentation/Library.md>) | 图书馆只读接口接入 |
| [WUSTFoundation-android/Documentation/Login.md](<../WUSTFoundation-android/Documentation/Login.md>) | 登录与会话接入；新版统一认证的学号登录、能做什么、认证过程中会遇到的凭据 |
| [WUSTFoundation-android/Documentation/Notices.md](<../WUSTFoundation-android/Documentation/Notices.md>) | 学校通知接入；1. 通知来源、2. 读取第一页与后续页面、3. 日期规则 |
| [WUSTFoundation-android/Documentation/SecondClass.md](<../WUSTFoundation-android/Documentation/SecondClass.md>) | 第二课堂成绩单；App 调用、返回内容、数据来源与验证 |
| [WUSTFoundation-android/Documentation/SliderCaptcha.md](<../WUSTFoundation-android/Documentation/SliderCaptcha.md>) | 新版统一认证与自动滑块；运行 Demo、App 调用、单独使用滑块模块 |
| [WUSTFoundation-android/Documentation/TeachingCalendar.md](<../WUSTFoundation-android/Documentation/TeachingCalendar.md>) | 教学周与日期接入；数据来源、1. 通过已有登录客户端校准、2. 返回值示例 |
| [WUSTFoundation-android/Documentation/Timetable.md](<../WUSTFoundation-android/Documentation/Timetable.md>) | 本科生课表接入；1. 复用账号的登录客户端、2. 让用户选择服务器提供的学期、3. 获取整学期课表 |
| [WUSTFoundation-android/Documentation/TimetableAcceptance.md](<../WUSTFoundation-android/Documentation/TimetableAcceptance.md>) | 课表第一版验收记录；已通过的正常路径、已写入但尚未运行的回归、保留的兼容边界 |
| [WUSTFoundation-android/Documentation/TimetablePlan.md](<../WUSTFoundation-android/Documentation/TimetablePlan.md>) | 本科生课表模块实施计划；1. 第一版交付目标、2. 已确认事实与待核实项、3. 文件与职责 |
| [WUSTFoundation-android/Documentation/TrainingPlan.md](<../WUSTFoundation-android/Documentation/TrainingPlan.md>) | 本科生培养方案；入口与范围、App 调用、返回内容 |
| [WUSTFoundation-android/Documentation/WatchOSPlan.md](<../WUSTFoundation-android/Documentation/WatchOSPlan.md>) | watchOS 后续支持规划；1. 能力边界、2. 当前证据和不能直接下结论的部分、3. 两条取数路径 |
| [WUSTFoundation-android/README.md](<../WUSTFoundation-android/README.md>) | WUSTFoundation；TODO |

## SEO 隔离副本文档

`artifacts/bing-search-discovery/` 是独立 checkout。下表按换行归一化后的全文与主工作区比较；“不同”仅表示内容有差异，不判断哪一份较新。该副本特有的校园模型说明和页面不属于当前主工作区文件。

| 副本中的文件 | 与主工作区比较 |
| --- | --- |
| [AGENTS.md](<../artifacts/bing-search-discovery/AGENTS.md>) | 不同 |
| [content/0.overview.md](<../artifacts/bing-search-discovery/content/0.overview.md>) | 相同 |
| [content/1.campus/1.index.md](<../artifacts/bing-search-discovery/content/1.campus/1.index.md>) | 相同 |
| [content/1.campus/2.major.md](<../artifacts/bing-search-discovery/content/1.campus/2.major.md>) | 相同 |
| [content/1.campus/3.accommodation.md](<../artifacts/bing-search-discovery/content/1.campus/3.accommodation.md>) | 不同 |
| [content/1.campus/4.enrollment.md](<../artifacts/bing-search-discovery/content/1.campus/4.enrollment.md>) | 相同 |
| [content/1.campus/5.anti-fraud.md](<../artifacts/bing-search-discovery/content/1.campus/5.anti-fraud.md>) | 不同 |
| [content/1.campus/6.apps.md](<../artifacts/bing-search-discovery/content/1.campus/6.apps.md>) | 相同 |
| [content/1.campus/7.anecdote.md](<../artifacts/bing-search-discovery/content/1.campus/7.anecdote.md>) | 不同 |
| [content/1.campus/8.feedback.md](<../artifacts/bing-search-discovery/content/1.campus/8.feedback.md>) | 不同 |
| [content/1.campus/9.map.md](<../artifacts/bing-search-discovery/content/1.campus/9.map.md>) | 仅副本存在 |
| [content/2.study/1.index.md](<../artifacts/bing-search-discovery/content/2.study/1.index.md>) | 不同 |
| [content/2.study/2.curriculum.md](<../artifacts/bing-search-discovery/content/2.study/2.curriculum.md>) | 相同 |
| [content/2.study/3.grades.md](<../artifacts/bing-search-discovery/content/2.study/3.grades.md>) | 相同 |
| [content/2.study/5.status.md](<../artifacts/bing-search-discovery/content/2.study/5.status.md>) | 不同 |
| [content/2.study/6.labs.md](<../artifacts/bing-search-discovery/content/2.study/6.labs.md>) | 相同 |
| [content/2.study/7.contest.md](<../artifacts/bing-search-discovery/content/2.study/7.contest.md>) | 不同 |
| [content/2.study/8.clubs.md](<../artifacts/bing-search-discovery/content/2.study/8.clubs.md>) | 不同 |
| [content/3.life/1.index.md](<../artifacts/bing-search-discovery/content/3.life/1.index.md>) | 不同 |
| [content/3.life/3.groups.md](<../artifacts/bing-search-discovery/content/3.life/3.groups.md>) | 相同 |
| [content/3.life/4.delivery.md](<../artifacts/bing-search-discovery/content/3.life/4.delivery.md>) | 相同 |
| [content/3.life/5.food.md](<../artifacts/bing-search-discovery/content/3.life/5.food.md>) | 相同 |
| [content/3.life/6.nearby.md](<../artifacts/bing-search-discovery/content/3.life/6.nearby.md>) | 相同 |
| [content/4.coder/1.index.md](<../artifacts/bing-search-discovery/content/4.coder/1.index.md>) | 相同 |
| [content/4.coder/2.blog.md](<../artifacts/bing-search-discovery/content/4.coder/2.blog.md>) | 相同 |
| [content/about.md](<../artifacts/bing-search-discovery/content/about.md>) | 相同 |
| [content/blog-components.md](<../artifacts/bing-search-discovery/content/blog-components.md>) | 不同 |
| [content/changelog.md](<../artifacts/bing-search-discovery/content/changelog.md>) | 不同 |
| [content/components.md](<../artifacts/bing-search-discovery/content/components.md>) | 不同 |
| [content/contributing.md](<../artifacts/bing-search-discovery/content/contributing.md>) | 相同 |
| [content/index.md](<../artifacts/bing-search-discovery/content/index.md>) | 相同 |
| [content/links.md](<../artifacts/bing-search-discovery/content/links.md>) | 不同 |
| [content/navigation.md](<../artifacts/bing-search-discovery/content/navigation.md>) | 相同 |
| [docs/academic-query.md](<../artifacts/bing-search-discovery/docs/academic-query.md>) | 不同 |
| [docs/campus-model.md](<../artifacts/bing-search-discovery/docs/campus-model.md>) | 仅副本存在 |
| [docs/competition-catalog-sources.md](<../artifacts/bing-search-discovery/docs/competition-catalog-sources.md>) | 不同 |
| [docs/curricula-directory.md](<../artifacts/bing-search-discovery/docs/curricula-directory.md>) | 不同 |
| [docs/food-integration.md](<../artifacts/bing-search-discovery/docs/food-integration.md>) | 相同 |
| [docs/major-editing-guide.md](<../artifacts/bing-search-discovery/docs/major-editing-guide.md>) | 相同 |
| [docs/major-mvp-sources.md](<../artifacts/bing-search-discovery/docs/major-mvp-sources.md>) | 相同 |
| [docs/major-research-agent.md](<../artifacts/bing-search-discovery/docs/major-research-agent.md>) | 相同 |
| [docs/navigation-discovery-sources.md](<../artifacts/bing-search-discovery/docs/navigation-discovery-sources.md>) | 相同 |
| [docs/navigation-sources.md](<../artifacts/bing-search-discovery/docs/navigation-sources.md>) | 相同 |
| [docs/nearby-map.md](<../artifacts/bing-search-discovery/docs/nearby-map.md>) | 相同 |
| [docs/schedule-deployment.md](<../artifacts/bing-search-discovery/docs/schedule-deployment.md>) | 相同 |
| [docs/schedule-feasibility.md](<../artifacts/bing-search-discovery/docs/schedule-feasibility.md>) | 不同 |
| [docs/schedule-login-templates.md](<../artifacts/bing-search-discovery/docs/schedule-login-templates.md>) | 不同 |
| [docs/schedule-production.md](<../artifacts/bing-search-discovery/docs/schedule-production.md>) | 相同 |
| [docs/schedule-rendering-research.md](<../artifacts/bing-search-discovery/docs/schedule-rendering-research.md>) | 相同 |
| [docs/visual-refinement.md](<../artifacts/bing-search-discovery/docs/visual-refinement.md>) | 相同 |
| [mobile/foundation-integration.md](<../artifacts/bing-search-discovery/mobile/foundation-integration.md>) | 相同 |
| [mobile/licenses/WUSTFoundation-NOTICE.md](<../artifacts/bing-search-discovery/mobile/licenses/WUSTFoundation-NOTICE.md>) | 相同 |
| [mobile/migration/academic-port.md](<../artifacts/bing-search-discovery/mobile/migration/academic-port.md>) | 相同 |
| [mobile/migration/api.md](<../artifacts/bing-search-discovery/mobile/migration/api.md>) | 相同 |
| [mobile/migration/campus-port.md](<../artifacts/bing-search-discovery/mobile/migration/campus-port.md>) | 相同 |
| [mobile/migration/dart-0.6.0-integration.md](<../artifacts/bing-search-discovery/mobile/migration/dart-0.6.0-integration.md>) | 相同 |
| [mobile/migration/dart-0.6.1-integration.md](<../artifacts/bing-search-discovery/mobile/migration/dart-0.6.1-integration.md>) | 相同 |
| [mobile/migration/dart-plan.md](<../artifacts/bing-search-discovery/mobile/migration/dart-plan.md>) | 相同 |
| [mobile/migration/slider-0.6.1.md](<../artifacts/bing-search-discovery/mobile/migration/slider-0.6.1.md>) | 相同 |
| [mobile/migration/swift-0.5.0-integration.md](<../artifacts/bing-search-discovery/mobile/migration/swift-0.5.0-integration.md>) | 相同 |
| [mobile/migration/unified-0.6.3.md](<../artifacts/bing-search-discovery/mobile/migration/unified-0.6.3.md>) | 相同 |
| [mobile/README.md](<../artifacts/bing-search-discovery/mobile/README.md>) | 相同 |
| [mobile/reference-layout.md](<../artifacts/bing-search-discovery/mobile/reference-layout.md>) | 相同 |
| [mobile/release-notes.txt](<../artifacts/bing-search-discovery/mobile/release-notes.txt>) | 相同 |
| [README.md](<../artifacts/bing-search-discovery/README.md>) | 不同 |
| [research/campus-wiki-writing-2026-09-24.md](<../artifacts/bing-search-discovery/research/campus-wiki-writing-2026-09-24.md>) | 相同 |
| [research/coder-implementation.md](<../artifacts/bing-search-discovery/research/coder-implementation.md>) | 相同 |
| [research/component-motion-visual-audit-2026-09-24.md](<../artifacts/bing-search-discovery/research/component-motion-visual-audit-2026-09-24.md>) | 相同 |
| [research/grade-display-community.md](<../artifacts/bing-search-discovery/research/grade-display-community.md>) | 相同 |
| [research/wiki-contribution-guide-2026-09-24.md](<../artifacts/bing-search-discovery/research/wiki-contribution-guide-2026-09-24.md>) | 相同 |
| [research/wiki-framework-options.md](<../artifacts/bing-search-discovery/research/wiki-framework-options.md>) | 相同 |
| [sources/wust-2024-freshman-guide.md](<../artifacts/bing-search-discovery/sources/wust-2024-freshman-guide.md>) | 不同 |
| [templates/article.md](<../artifacts/bing-search-discovery/templates/article.md>) | 相同 |
| [THIRD_PARTY_NOTICES.md](<../artifacts/bing-search-discovery/THIRD_PARTY_NOTICES.md>) | 不同 |
| [vendor/blog-v3/example.md](<../artifacts/bing-search-discovery/vendor/blog-v3/example.md>) | 相同 |
| [vendor/blog-v3/README.md](<../artifacts/bing-search-discovery/vendor/blog-v3/README.md>) | 不同 |
| [vendor/eat-in-wust/README.md](<../artifacts/bing-search-discovery/vendor/eat-in-wust/README.md>) | 相同 |
| [vendor/xupt-nav/README.md](<../artifacts/bing-search-discovery/vendor/xupt-nav/README.md>) | 相同 |
| [vendor/xupt-nav/upstream-README.md](<../artifacts/bing-search-discovery/vendor/xupt-nav/upstream-README.md>) | 相同 |
| [vendor/xupt-wiki/pages/blog.md](<../artifacts/bing-search-discovery/vendor/xupt-wiki/pages/blog.md>) | 相同 |
| [vendor/xupt-wiki/pages/index.md](<../artifacts/bing-search-discovery/vendor/xupt-wiki/pages/index.md>) | 相同 |
| [vendor/xupt-wiki/README.md](<../artifacts/bing-search-discovery/vendor/xupt-wiki/README.md>) | 不同 |

## 配套结构化记录

| 文件或目录 | 用途 |
| --- | --- |
| [package.json](../package.json)、[pnpm-workspace.yaml](../pnpm-workspace.yaml) | 命令、版本、依赖统一与补丁 |
| [nuxt.config.ts](../nuxt.config.ts)、[content.config.ts](../content.config.ts) | 构建、接口配置、内容集合 |
| [培养方案公开清单](curricula-public-manifest.json)、[补充清单](curricula-supplement.json) | 公开文件映射、原件哈希、来源与专业关联 |
| [本科覆盖表](<curricula/本科/专业覆盖总表.csv>) | 本科招生专业基线 |
| [研究生原件清单](<curricula/研究生/manifest.json>)、[合编摘录索引](<curricula/研究生/校方合编摘录索引.csv>) | 本地原件与正文索引 |
| [blog-v3 迁移清单](../vendor/blog-v3/migration-manifest.json)、[XUPT 迁移清单](../vendor/xupt-wiki/migration-manifest.json) | 逐组件来源和运行适配 |
| [Android pubspec](../mobile/pubspec.yaml)、[发版工作流](../.github/workflows/android-release.yml) | 当前版本、构建与发布 |
| [移动端决策记录](../mobile/migration/decisions.tsv)、[验证目录](../mobile/verification/) | 迁移决策和版本化验证证据 |
| [第三方声明](../THIRD_PARTY_NOTICES.md)、[Web 许可](../licenses/)、[移动端许可](../mobile/licenses/) | 许可证与素材来源 |

本地资料缺失时先恢复归档或查公开清单，不根据不存在的路径创建空原件。原文中的示例、计划和历史验收保留各自语境；当前操作以维护手册和实际配置为准。

