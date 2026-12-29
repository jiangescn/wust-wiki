# 校友博客资料与来源记录

校友博客名单存放在 `app/data/coder/blog.json`，由 `/coder/blog` 页面通过 `app/components/content/WustBlogList.vue` 装配，并复用 `blog-v3` 的 `FeedCard` 组件渲染卡片与悬浮信息框。

收录原则：优先采用各博客自身的首页标题、`meta description`、关于页或友链页自述，以及作者本人投稿。不根据文章内容自行推测作者年级、学院或个人经历，未知字段统一留空。

## 条目简介与技术栈核对（2026-09-26 / 09-27）

| 索引名 | 展示标题与采用简介 | 备注（`comment`）与来源依据 | 技术栈标识（`archs`） | 订阅源 |
| --- | --- | --- | --- | --- |
| `scandi` | **scandi的小屋**<br>心怀暖阳，步履生风 | 按作者投稿截图及后续修正收录。`comment` 原样保留作者提供的五项兴趣自述（纯文本渲染） | `Hexo`、`服务器`（依投稿填写） | 未公开声明 |
| `Jianges` | **Jiangse**<br>留此一方素纸，待岁生苔 | 简介取自[首页](https://blog.jianges.com/)副标题（去掉末尾竖线）。备注取自首页完整 `meta description` | `Nuxt`、`Vercel`、`Cloudflare`（据页面声明及响应头 `x-vercel-id`、`server: cloudflare`） | `/atom.xml`（已核实返回 Atom XML） |
| `WUSTACM` | **WUSTACM**<br>武汉科技大学 ACM 俱乐部博客，记录程序设计训练、竞赛题解、算法笔记、社团文档与技术分享。 | 简介取自[首页](https://blog.wustacm.com/) `meta description`。备注摘自[关于页](https://blog.wustacm.com/about) | `Nuxt`、`Cloudflare`（据首页声明与响应头。仅使用 GitHub 构建不能确认托管在 GitHub Pages，故不填后者） | `/atom.xml`（已核实返回 Atom XML） |
| `Everlasting` | **Everlasting Pages**<br>记录编程、学习与生活 | 标题见[友链页](https://blog.everlasting.xin/links/)。[主页](https://blog.everlasting.xin/)、头像、备注和 GitHub 用户名按[仓库更新](https://github.com/jiangescn/wust-wiki/commit/e6ff8646ae872260df90af52a1bce6fc9ed038d3)记录 | `Astro`、服务器 | `/rss.xml` |
| `Ichooooooo` | **icovo blog**<br>我能吞下玻璃而不伤身体。 | 标题、友链简介与两句自述均取自[关于页](https://blog.icovo.workers.dev/about) | `Astro`、`Cloudflare`（`generator` 为 Astro v6.3.7，使用 `.workers.dev` 域名） | 未找到公开声明 |
| `Chord` | **Welcome home**<br>记录学习、创作与生活的个人博客。 | 标题与简介取自[首页](https://blog.songline-blog.com/)。备注取自[站内个人页](https://blog.songline-blog.com/friends/songline/)。主页未声明站点图标，头像暂用其默认文章配图 | `Hugo`（`generator` 为 Hugo 0.166.0。响应头仅见 `nginx`，无法确认托管平台） | 未找到公开声明 |
| `ListFX的Blog` | **ListFX的Blog**<br>这里是FengXi的博客鸭～ | 保留作者投稿指定的标题与简介。备注取自[首页](https://www.listfx.top/)作者签名“紫华舞霓裳，佳人临玉钫” | `Hexo`、`Vercel`（据页脚 Hexo 8.1.2 与响应头 `x-vercel-id`） | 未找到公开声明 |

说明：响应头中的 `Cloudflare` 仅反映公开接入层，不代表源站服务器位置。其他友链站上的收录日期不作为本站收录日期（`FeedCard` 已做无日期隐藏处理）。

## 组件与浮层样式适配

- **数据映射**：`WustBlogList.vue` 将博客条目映射为 `FeedEntry`，头像同时作为悬浮卡片的小图标，保留原有的随机排序按钮（支持 `?shuffle=false` 固定顺序以便测试）。
- **浮层细节**：`FeedCard` 在上游组件基础上仅补充了无日期条件判断与键盘 `focusin` 触发。浮层外观对齐 `blog-v3` 原版样式（`0.8rem` 字号、`0.5em` 圆角、`--c-text-2` 文字色与 `--ld-bg-card` 底色，外层内边距清零），通过 `.blog-components` 作用域加载，同时确保 Tippy 默认 CSS 在博客样式之前引入。
- **回归测试**：运行 `scripts/qa-feed-style.cjs`（需本地 Playwright + Edge，通过 `WIKI_QA_URL` 指定预览服务地址）。

浮层样式参考 [Jiangse 原博客友链页](https://blog.jianges.com/link)与仓库中的 blog-v3 快照。
