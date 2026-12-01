# 校友博客简介来源

核对日期：2026-09-26。简介优先使用站点自己的文案，不根据文章列表推测作者身份或经历。名单数据位于 `app/data/coder/blog.json`，卡片直接复用 blog-v3 FeedCard，在悬浮框中展示 `desc`。

| 条目 | 采用的简介 | 来源与处理 |
| --- | --- | --- |
| scandi | 心怀暖阳，步履生风 | 用户提供的原友链截图与后续纠正；标题为“scandi的小屋”。爱好介绍单独存入 `comment`，右上角使用 `archs: ["Hexo", "服务器"]`，直接复用原组件。 |
| Jianges | 留此一方素纸，待岁生苔 | [首页](https://blog.jianges.com/)站点副标题，去除末尾装饰符 `\|`。 |
| WUSTACM | 武汉科技大学 ACM 俱乐部博客，记录程序设计训练、竞赛题解、算法笔记、社团文档与技术分享。 | [首页](https://blog.wustacm.com/)的 meta description，原样采用。 |
| Everlasting | 记录编程、学习与生活 | [站点首页](https://blog.everlasting.xin/)的 meta description，原样采用；博客列表页的“博客文章与归档”仅描述页面用途。 |
| Ichooooooo | 我能吞下玻璃而不伤身体。 | 2026-09-27 改用[关于页](https://blog.icovo.workers.dev/about)明确提供的友链简介；原标题更新为其友链名称“icovo blog”。 |
| Chord | 记录学习、创作与生活的个人博客。 | [首页](https://blog.songline-blog.com/)的 meta description，原样采用。 |
| ListFX的Blog | 这里是FengXi的博客鸭～ | 用户于 2026-09-26 提供，保留投稿原文。 |

其余五个站点的描述已从公开 HTML 核对。scandi 按用户提供的截图与原文纠正，备注完整保留“矮个子篮球爱好者,瘦小足球爱好者,羸弱羽毛球爱好者,短腿跑步爱好者,不会<成都>的吉他爱好者”，以纯文本显示。架构标识来源为用户提供资料，不作为服务器部署现状的独立核验。年级、学院等未知信息仍留空。

展示适配位于 `app/components/content/WustBlogList.vue`：将博客数据及已提供的 `comment`、`archs` 映射为 FeedEntry，现有头像同时作为浮层小图标，不猜测未提供的技术架构、备注或日期；列表网格参照原 FeedGroup 的桌面/手机布局，保留既有随机排序按钮。原 FeedCard 仅增加可选日期判断与 `focusin` 触发，样式、渐变边框、悬浮动画和浮层结构直接复用；使用 `.blog-components` 接入原样式，不套用 XUPT 浮层样式。

浮层样式对照 [Jiangse 原博客友链页](https://blog.jianges.com/link)的实际 CSS 和已归档 blog-v3 源码：原 `.tippy-box` 使用 `0.8rem` 字号、`0.5em` 圆角、`--c-text-2` 文字与 `--ld-bg-card` 背景，FeedCard 自身将外层 padding 置零。原站全局 reset 将内容 padding 置零，并提供正文和等宽字体；Wiki 接入时仅在 FeedCard 浮层范围恢复这些规则。Tippy 默认 CSS 应在博客样式之前加载。回归入口：`scripts/qa-feed-style.cjs`（需要 Playwright 与 Edge，可用 `WIKI_QA_URL` 指定预览）。

## 2026-09-27 完整资料补充

按用户要求补齐其余六项的标题、备注和可确认架构。`comment` 使用站点自己的介绍或摘录，不将其他站主的评价改成 Wiki 的评价。作者索引名称和访问地址保留，用户指定的 ListFX 标题与简介优先于当前主页元描述。没有把原友链站的添加日期当作 Wiki 收录日期。

| 条目 | 标题与备注来源 | 架构依据 | 订阅源 |
| --- | --- | --- | --- |
| Jianges | [首页](https://blog.jianges.com/)标题 Jiangse；备注使用完整 meta description“兹将心事……” | 页面声明 Nuxt；响应含 `x-vercel-id`、`x-vercel-cache` 与 `server: cloudflare`，标识 Nuxt、Vercel、Cloudflare | 首页声明 `/atom.xml`，已确认返回 Atom XML |
| WUSTACM | [关于页](https://blog.wustacm.com/about)摘录“围绕程序设计、算法竞赛、训练交流和技术分享进行内容沉淀。” | 首页技术信息声明 Nuxt；响应 `server: cloudflare`。GitHub 构建不等同于 GitHub Pages 托管，因此不填写后者 | 首页声明 `/atom.xml`，已确认返回 Atom XML |
| Everlasting | [友链页](https://blog.everlasting.xin/links/)声明名称 Everlasting Pages；备注摘录[首页](https://blog.everlasting.xin/)完整自我介绍 | generator 为 Astro v6.2.1，首页响应 `server: GitHub.com`，采用 Astro、GitHub Pages | 首页声明 `/rss.xml`，已确认返回 RSS XML |
| Ichooooooo | [关于页](https://blog.icovo.workers.dev/about)声明名称 icovo blog、专用简介及两句自述 | generator 为 Astro v6.3.7，公开地址使用 Cloudflare Workers 域名，采用 Astro、Cloudflare | 未找到公开声明，保持空白 |
| Chord | [首页](https://blog.songline-blog.com/)标题 Welcome home；[站内个人页](https://blog.songline-blog.com/friends/songline/)介绍“希望各位都能在这里安个家awa” | generator 为 Hugo 0.166.0。响应仅显示 nginx，不能确认托管方式，因此只填 Hugo | 未找到公开声明，保持空白 |
| ListFX | 保留用户投稿名称和简介；[首页](https://www.listfx.top/)作者介绍“紫华舞霓裳，佳人临玉钫”作为备注 | generator 与页脚声明 Hexo 8.1.2；响应 `server: Vercel`、`x-vercel-id`，采用 Hexo、Vercel | 未找到公开声明，保持空白 |

这些是核对当日的公开证据；Cloudflare 标识仅说明公开服务接入，不证明源站托管平台。旧参考友链中的 Everlasting、Icho 与 WUSTACM 域名及异常标记未覆盖当前数据。
