# 后续 Agent 工作指引

今后安卓正式版下载安装优先使用 CNB。官网短链和应用内升级按 mobile/migration/cnb-release.md 核验，保留 R2 清单和备用包。预览版仅本地交付，未经授权不公开发布。

## 安卓 CNB 分发（2026-12-28）

正式签名与 R2 更新流程沿用原工作流。用户授权正式发布后，按 mobile/migration/cnb-release.md 使用 mobile/scripts/publish-cnb.py 同步至 wust-wiki/android，验证后切换官网短链。CNB 的 Git 用户名是 cnb，本机通过 Windows wincred 读取授权。不要把带跳转的 CNB 地址填进旧客户端使用的 latest.json。

## 安卓官网下载短链（2026-12-27）

本机的短链令牌保存在当前用户的 Windows 凭据管理器中。后续获授权发布时，可通过 %LOCALAPPDATA%\wust-wiki\Private\wiki_redirect_credential.py 的 read_redirect_token() 直接在进程内读取。用 --check 检查是否可用，避免打印令牌或写入项目文件。确认公开清单和两个正式 APK 验签通过后，更新 download.wust.club 的 /wiki 与 /wiki/ 共用的重定向目标，核对两条路径返回 302 并验算下载文件的 SHA-256。

## 日常协作与验证（0.7.0）

先看 [贡献说明](.github/CONTRIBUTING.md)、[维护速查](docs/maintenance-index.md)和[移动端说明](mobile/README.md)。按[功能目录](docs/architecture.md#多人并行改功能)定位代码。设备状态、考试缓存与洗衣关注分在 `mobile/lib/academic/`，学校查询分在 `mobile/lib/foundation/academic/` 和 `mobile/lib/foundation/campus/`。历史记录见 [Android 版本索引](mobile/HISTORY.md)。查询结果与敏感输入处理分在 `school_service_result.dart` 和 `school_service_privacy.dart`。沿用旧调用入口，切换账号时检查过期请求和缓存。只在本机保留实验和含个人资料的样本，提交前核对跟踪清单。

日常 PR 使用 [Quality](.github/workflows/quality.yml)。站点依赖版本以 `package.json` 为准。公开目录运行 `pnpm check:curricula:public`，`pnpm check:curricula` 需维护者另有采集归档。安卓预览运行 `python -I -B -X utf8 mobile/scripts/build-local-preview.py --abi both`。优先在独立构建目录生成站点，避免覆盖已有交付物。

## 安卓 0.6.32 补充（2026-12-10）

0.6.32新增原生课程统计，入口默认在首页学习区，更多工具和校园学习分类同时保留。`mobile/lib/course_grade_stats_page.dart` 通过现有AcademicStore通知跟随课表更新，移除手动刷新；统计服务使用独立传输，不转发学校凭据。正式后端尚无captchaId字段时，从绑定当前挑战的既有验证页读取公开ID；私钥和供应商令牌仍只在服务器。

洗衣总览及关注在 `mobile/lib/laundry_page.dart`，按区域、楼栋选择，不选择楼层。`laundry_inventory.dart` 仅记录确认过的名称，未返回空闲的已记录设备保留为非空闲，不推断正在运行；黄家湖58个API名称及用户确认的南4楼3号机合计59个，门店声明60台，剩余名称不猜测。南4楼1–6与南5楼六台完整名单已确认。标题单行显示楼栋，完整地点在管理信息中。

恢复NDK发布符号剥离后ARM64包约28MB，保留运行库与离线资源。234项Flutter回归、静态分析通过；0.6.31已在手机核对首页入口、南4楼六台及短标题。真实统计验证码提交和课表刷新同步的验收边界见 `mobile/migration/archive/services/auto-sync-0.6.32.md`，正式发布过程另记 `mobile/migration/archive/releases/release-0.6.32.md`。

## 安卓统一认证现状补充（2026-11-25，0.6.3）

当前维护统一认证SSO，再为各业务维护独立Cookie；原TGT REST配置端点本次核对返回404，正式调用使用authserver受控ST签发，不把教务Cookie冒充TGT。统一认证过期才用保存密码；明确密码错误、锁定或密码过期立即停止，清除已拒绝密码并阻止自动重复提交，用户手动更新才恢复。临时失败上限仍为累计5次。

统一过程状态源在mobile/lib/foundation/progress.dart，登录、教务和校园服务显示实际阶段与等待时间。完整合同见mobile/migration/api.md和mobile/migration/archive/platform/unified-0.6.3.md。已验证四项取票、图书馆和第二课堂查询；校车业务卡片解析返回invalid_schedule，不能声称校车查询已通过。0.6.1验证码统计和此前验收均须保留版本与环境边界。

## 安卓 Dart 现状补充（2026-11-25）

0.6.0 已将业务迁至 `mobile/lib/foundation/` 的 Dart 实现，Android 只保留系统能力；下方0.5.0的Swift构建说明属于历史记录，不是当前Flutter构建步骤。保留 `WUSTFoundation-android/Sources/` 原始快照，当前业务问题应修复Dart源码，不修改生成目录或直接改APK。

0.6.0手机现场滑块失败（业务码0）已推翻“模拟器曾成功即可代表手机可用”的假设。0.6.1 修复轨迹末点精度、变速与小幅漂移、实际采样计时及短距离运动耗时下限；首次加四次登录重试限制保持。统计与同图同坐标诊断见 `mobile/migration/archive/platform/slider-0.6.1.md`，完整接口见 `mobile/migration/api.md`。成功率必须报告样本量、环境及学校业务码1计数，不把HTTP200、定位分数或匿名验证码成功等同真实账号登录／手机验收。

## 安卓 0.5.0 补充（2026-11-24）

`mobile/` 的四栏正式界面已接入本机 WUSTFoundation 登录与教务查询，说明见 `mobile/migration/archive/platform/foundation-integration.md`。用户已确认采用此方案，并按原库已有功能补齐入口。保留有效会话、过期用本机加密密码自动重登；首次失败后最多重试 4 次，累计 5 次失败停止。原网页/微信登录作为可选方式保留，继续调用已有后端。

原始 Swift 快照保留在 `WUSTFoundation-android/Sources/`，修改适配生成器及 `Android/swift/`；不要通过改生成目录或删运行库代替源码修复。`mobile/scripts/build-foundation.sh` 生成两个架构的运行库；Flutter 入口在 `mobile/lib/local_academic.dart`。图书馆、校车和第二课堂的 TGT 授权要求须明确展示，不以教务 Cookie 冒充。

`dist` 当前是指向 `.output/public` 的目录联接，`dist/android` 保存安装包。`mobile/scripts/package-android.py` 交付 APK、完整对应源码、验证记录与校验值，不包含凭据、构建缓存和签名私钥；旧包保留。重新生成静态站点前注意备份这些本地交付产物。此补充仅描述已完成的本地移动端集成，不代表上线发布。

适用范围：本项目全目录。交接基线：2026-09-13。此文件记录项目约定；用户后续明确指令优先。修改前核对当前文件，不把交接记录当作实时检查结果。

## 1. 用户意图与实现原则

- 项目是 WUST（武汉科技大学）校园 Wiki，当前工作以参考站移植、组件拼接和必要适配为主。
- 优先找到原项目实现，复用组件、依赖、样式和数据结构。不要为已有功能重新写一个近似版本；确实无法兼容时，说明原因，把改动限制在接口边界。
- 保持简洁，搭建框架与入口即可，不添加大量口号、重复介绍或虚构的校园正文。
- 页面提示使用简短、直接的陈述，禁止“未……不代表……”这类绕弯的否定句式。
- 保留现有参考站分类、首页 14 个入口及页面路径，除非用户明确要求更换。2026-09-24 按用户要求移除“校园墙”文章及首页、顶部菜单入口。CO 导航外链已按用户要求替换为站内 `/navigation`“武科大导航”，采用现有 Wiki 风格。参考站实际是**西邮 Wiki**，不要混写为西电。
- 西邮实验室、博客等参考名单不等于 WUST 信息；保留来源标记，不擅自改成“武科大名单”。未知联系人、地址、群号、域名、仓库等不猜测。
- 默认完成本地开发与验证。发布、推送或部署需用户明确授权，不把实现请求自动扩展为上线。
- 用中文沟通；交付时说明实际改动、源码入口、预览地址、已验证与未验证事项。

## 2. 先读哪些文件

1. `README.md`：运行方法、路由、内容状态和维护入口。
2. `vendor/blog-v3/README.md`：完整博客组件迁移说明、适配点和验证边界。
3. `vendor/blog-v3/migration-manifest.json`：逐组件来源与源码一致性记录。
4. `docs/THIRD_PARTY_NOTICES.md`：来源及许可。
5. `package.json`、`pnpm-workspace.yaml`、`nuxt.config.ts`：当前依赖、补丁和集成配置。
6. `vendor/xupt-wiki/README.md` 及迁移清单：Coder 两页原版组件、动画和必要适配。

不要先删除缓存、升级依赖或更换框架。先定位问题及现有实现。

## 3. 当前实现与仍未完成的目标

| 部分 | 当前情况 |
| --- | --- |
| 框架 | Docus 5.13.0 / Nuxt 4.5.2 / Nuxt Content 3.15.2，默认静态生成 |
| 首页 | 保留 14 个原有入口和最近更新，末位新增安卓 App 下载卡片。卡片悬停或点按时显示下载链接和二维码 |
| `/navigation` | 武科大导航；参考 CO 导航分组与布局，沿用 Wiki 外壳、主题、字体与卡片风格，支持 78 个入口搜索；其中“发现更多”8 组52项，在线学习6项（含“你缺失的那门计算机课”）。每项配本地 Lucide 图标；来源见 `docs/navigation-sources.md` 与 `docs/navigation-discovery-sources.md`，GPL-3.0 上游快照及适配说明见 `vendor/xupt-nav/` |
| 校园正文 | 以框架和待补充条目为主，不能宣称 WUST 信息已经核实完整 |
| `/coder/`、`/coder/blog` | 俱乐部复用西邮原版卡片；博客复用 blog-v3 FeedCard 悬浮友链卡片；两页均使用武科大条目 |
| `/components` | 早期三个适配组件的演示，仍保留 |
| `/blog-components`、`/previews/example` | 同一完整博客组件示例页；迁入原正文、27 个正文组件、BlogHeader 及相关依赖 |

Coder 组件移植已在博客组件迁移后完成。运行副本在 `app/xupt/`，源码快照在 `vendor/xupt-wiki/`。`/coder/` 通过 `WustLabList.vue` 装配武科大数据并直接复用原版 LabItem、BlurCard 与 Link；`/coder/blog` 通过 `WustBlogList.vue` 装配武科大数据，自 2026-09-26 按用户要求直接复用 blog-v3 FeedCard 的渐变友链卡片与悬浮框；标题、域名、简介置于浮层，日期未知时不显示。不要恢复旧的自写翻面按钮。修改动画前核对上游 BlurCard、BlogCard 和博客列表的 TransitionGroup。

参考来源：

- 西邮 Wiki：<https://wiki.cooo.site/>；Coder：<https://wiki.cooo.site/coder/>、<https://wiki.cooo.site/coder/blog>。
- 博客示例：<https://blog.zhilu.site/previews/example>。
- 博客源码：<https://github.com/L33Z22L11/blog-v3>。
- 已迁移提交：`f6ea97d745517feb52f0c100e89acb36f0adc12f`。上游更新时先比较差异，不直接覆盖本地适配。

## 4. 文件定位

| 修改对象 | 入口 |
| --- | --- |
| 首页入口、顶部分类 | `app/data/wiki.ts`、`app/pages/index.vue` |
| 全部文章 | `app/pages/articles.vue` |
| Markdown 与侧栏结构 | `content/`、`content.config.ts`、`docs/templates/article.md` |
| Coder 页面装配 | `app/pages/coder/`、`app/components/content/CoderDirectory.vue`、`app/components/content/WustLabList.vue`、`app/components/content/WustBlogList.vue` |
| Coder 原版组件与样式接入 | `app/xupt/`、`app/assets/xupt-coder.css`、`app/assets/xupt-variables.css` |
| Coder 相对链接兼容 | `app/utils/coder.ts` |
| 实验室、博客名单 | `app/data/coder/labs.json`、`app/data/coder/blog.json` |
| 原博客组件运行副本 | `app/clarity/` |
| 原博客源码快照 | `vendor/blog-v3/components/` 及相邻依赖目录 |
| 完整示例正文 | `content/blog-components.md`；原文快照为 `vendor/blog-v3/example.md` |
| 示例布局、组件映射、侧栏与许可插槽 | `app/pages/blog-components.vue` |
| Wiki 样式 | `app/app.css` |
| 博客样式接入 | `app/assets/blog-components.scss`、`vendor/blog-v3/styles/` |
| 品牌、组件选项 | `app/app.config.ts`、`app/blog.config.ts` |
| 注册、Markdown 插件、构建配置 | `nuxt.config.ts` |
| 全局浮层、搜索、页面外壳 | `app/app.vue` |

`content/` 的数字前缀用于排序，不进入 URL。`status: draft` 仍会生成页面；最近更新要求 `status: published` 且填写 `updated`。不要用今天的日期代替实际内容更新时间。

文档导航在 `app/app.vue` 查询后递归添加 `exact: true`，使用 Nuxt UI 原生精确匹配。不要移除：默认非精确匹配会让 `/campus` 的“学校简介”在 `/campus/anti-fraud` 等子页同时高亮，学习/生活分类同理。`scripts/qa-navigation.cjs` 是对应浏览器回归检查，验证直接访问、栏目切换和前进后退仅高亮当前文档；需要 Playwright、Edge 和 `WIKI_QA_URL` 指定的预览服务。

文章右侧目录在桌面固定于页头下方，长目录由外层侧栏内部滚动并隐藏滚动条；不要恢复嵌套滚动容器。`app/plugins/anchor-scroll.client.ts` 使用 Nuxt 的 `scrollBehaviorType` 实现平滑锚点定位，并响应减少动态效果偏好。组件示例目录使用 `NuxtLink` 接入相同行为。

## 5. 博客组件的接入约定

- 普通文档正文现由 `app/pages/[[lang]]/[...slug].vue` 接入博客渲染。该文件复用 Docus 5.13.0 页面外壳，仅调整正文及本地类型/查询键；升级 Docus 时对照上游。共享基础 Markdown 映射在 `app/utils/blog-prose.ts`，作用于普通正文和完整示例。正文使用 `.blog-components .article.md-tech`、关闭默认 Prose 映射并保留段落和标题组件。不要恢复为裸 ContentRenderer，否则会回到 Docus 默认排版。

- `vendor/blog-v3/` 的组件和示例快照用于追溯，实际修改运行副本 `app/clarity/`。样式和 Markdown 插件部分直接从 vendor 使用，并非整个 vendor 都是只读快照；适配范围见其 README。
- 27 个正文组件通过 `nuxt.config.ts` 显式注册，名称带 `Blog` 前缀。普通 Markdown 使用 `::blog-tab`、`::blog-pic` 等，参数和插槽以原组件与完整示例为准。
- 完整示例页专门映射 `::tab`、`::pic` 等原名称，并映射链接、行内代码、代码块和表格。不要误认为全站自动拥有同样的 Markdown 映射。
- 示例页保留段落组件与标题锚点，正文关闭默认 Prose 映射，避免 Docus 表格等样式覆盖原博客样式。Chat、Timeline 依赖段落插槽结构，修改渲染方式时必须回归验证。
- 原文章与可复用样式作用于 `.blog-components` 范围，正文使用 `.article.md-tech`。迁入其他文档时核对实际容器和样式覆盖；仅注册组件不能保证外观完全一致。
- 样式范围必须使用 `:where(.blog-components)`，避免前缀提高优先级后覆盖原组件的图片高度和代码块行号留白。KaTeX CSS 版本须与 rehype-katex 实际渲染版本一致，当前为 0.16.47；不一致会使分数等公式重叠。对应布局回归脚本为 `scripts/qa-blog-layout.cjs`。
- 当前 27 个正文组件中，25 个保持源文件原样；FeedCard/FeedGroup 改类型导入路径，FeedCard 另将日期设为可选并条件渲染。改动后同步更新迁移清单，不继续沿用过期的一致性声明。
- BlogHeader 使用 `useBlogComponentConfig` 隔离博客与 Docus 的 header 配置。
- `BlogInlineCodeBridge.vue` 将当前 Content 版本的行内代码插槽转换为原组件的 `code` 属性；不要删掉后只检查构建成功，需查看行内代码是否真正显示。
- `rehype-meta-slots` 提取侧栏和许可内容，由示例页显式渲染；保留具名插槽。
- Mermaid、ABC 乐谱、KaTeX、Shiki、Tippy 与灯箱使用原项目库和插件；保留按需加载、深色模式重绘及浮层挂载。
- Shiki 远程模块导入已通过 alias 指向本地包；新增图标时检查客户端图标集合，不依赖碰巧可用的远程加载。
- 保留 `patches/` 及 `pnpm-workspace.yaml` 中的 Docus、plain-shiki 补丁与 Content 版本统一配置。升级时复核上游是否已修复。
- 原源码可保留作者说明。代码 MIT、示例正文自述 CC0；字体、外部素材及其他文章不因此自动获得相同许可。

## 6. 开发与验证

环境以 `package.json` 为准：Node.js `>=26.14.0 <27`，pnpm `12.26.0`。2026-12-08 在 Windows 环境完成冻结锁文件安装、SQLite 读写、97 项 Node 回归、类型检查和静态生成验证；业务依赖版本保持原锁定值。PowerShell 中在项目根目录运行：

```powershell
pnpm install --frozen-lockfile
pnpm dev
```

采用终端实际输出的地址。开发服务支持热更新；静态预览不会随着源码修改自动重新生成。不要假设旧会话的 4178 端口仍有服务。若端口无法绑定，检查占用和 Windows 排除端口，选择可用端口，不直接改系统保留范围。

代码、样式或依赖变更后，执行与改动相关的检查：

```powershell
pnpm check:content
pnpm check:xupt
pnpm typecheck
pnpm generate
$env:PORT = '4178'
pnpm preview:static
```

静态产物为 `.output/public/`。仅文档指引修改不必重跑应用构建。不要编辑 `.nuxt/`、`.output/`、`node_modules/` 来代替源码修复。

涉及组件或页面时，至少验证相关实际交互，不能仅凭构建通过判断功能可用：

- 直接访问及站内跳转到 `/blog-components`、`/previews/example`；检查标题、侧栏插槽、许可及行内代码。
- 检查标签切换、代码展开/复制、可编辑命令与撤销、灯箱开关、友链浮层、键盘反馈、表格换行。
- 滚动至 Mermaid 和乐谱触发懒加载；检查 Mermaid 缩放与深色切换、乐谱 SVG 和播放控件。
- 检查桌面、390px 手机视口、深浅色，区分组件内部横向滚动与整页溢出。
- 查看浏览器运行时异常、hydration 和组件解析警告；全局变更同时回归首页、普通正文及 Coder 两页。
- 仅 Coder 博客页可用 `?shuffle=false` 固定顺序并保留随机排序；武科大 Coder 条目按数据顺序展示。检查悬停 3D 翻面、QQ 群头像、群号复制、官网目标，以及博客淡入淡出和排序位移动画。
- 示例里的命令是渲染/复制测试文本，不应执行这些示例命令。

2026-09-13 的历史验证：静态生成 108 条路由，内容检查 31 篇文档、15 个入口、44 个内部链接，类型检查及主要浏览器交互通过。这些数量不是未来必须固定的断言。

博客历史浏览器测试脚本位于 `.cache/full-blog-qa.cjs`、`.cache/blog-extra-qa.cjs`，属于被忽略的临时文件，其他 checkout 可能没有。旧 `.cache/qa-coder.cjs` 针对已移除的自写版本，不再适用。原版 Coder 测试为 `scripts/qa-xupt.cjs`，通过 `WIKI_QA_URL` 指定服务地址，需要环境可解析 Playwright 且安装 Edge，未将测试浏览器加入生产依赖。`pnpm check:xupt` 则不依赖浏览器，校验迁移清单和原样动画样式。不要把本机运行时路径写成项目依赖。

外部资源验证须单独报告：历史灯箱自动检查替换了随机图片响应；外部图片服务可用性、外部视频实际播放、乐谱实际出声尚未验证。播放控件存在不等于已播放成功。

## 7. 交接与后续工作

左侧文档导航通过 `app/app.vue` 的导航查询携带 `status`，`app/components/docs/DocsAsideLeftBody.vue` 使用原生 link-title 插槽将非当前页草稿标题设为 `--ui-text-dimmed`。当前页仍保留正常高亮；不要移除 exact 精确匹配或把分类标题统一当作草稿。

补全本科专业列表前，先读 [本科专业列表填写指南](./docs/major-editing-guide.md) 和 [专业卡片来源记录](./docs/major-mvp-sources.md)。沿用原文学院分类及原版翻面组件，保持无图标、桌面5列和背面的“所属学院”“学院地点”标签。材料学院链接按用户指定使用 `https://cl.wust.edu.cn/`。楼宇信息须查证校区与用途，不能将学院办公地点当作所有专业的上课地点。2026-09-13 已按官方招生计划补全为22个学院（部）和76张卡片；后续扩展或调整时同步原表格、数据、来源及 QA 数量断言。

完成修改后更新相应 README、迁移清单或本文件中的过期事实，保留来源与适配理由。总结使用“直接复用”“必要适配”“自行实现”的真实分类。

未完成方向包括：继续补充和核实 WUST Coder 条目的学院、地点、官网与招新资料，以及博客的年级、学院、标签、GitHub、RSS 信息；博客头像优先读取主页声明的 icon，Chord 因主页没有 icon 声明暂用其默认文章图。其他文档使用完整博客组件时的逐页样式验证、外部媒体实际播放验证、正式域名与仓库配置。按用户下一次任务推进，不默认全部执行，也不为此重写现有组件。
