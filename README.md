# WUST Wiki

武汉科技大学非官方校园生活指南，包含 **Web 静态站点**（基于 Docus / Nuxt）与配套 **Android 客户端**（基于 Flutter）。

[访问 WUST Wiki](https://wiki.wustacm.com/)

## 项目简介

本项目面向武汉科技大学在校生及新生，提供持续维护的校园信息与常用工具：

- **校园与生活指南**：入学办理、住宿生活、防骗指南、快递外卖、美食与周边地图等。
- **学习与社团目录**：课程与培养方案索引、成绩与绩点说明、竞赛证书、武科大导航、校园俱乐部与校友博客。
- **Android 客户端**：在手机端集成课表、成绩与绩点、考试倒计时、校内常用服务以及离线 Wiki 阅读。

## 环境要求

- **Web 站点**：Node.js `>=26.14.0 <27`、pnpm `12.26.0`
- **Android 客户端**（仅构建 APK 时需要）：Flutter `3.41.5`、Android SDK 36、NDK `28.2.13676358`、JDK 17、Python 3

2026-12-08 已在 Windows 环境验证 Node.js `26.14.0` 与 pnpm `12.26.0`：冻结锁文件安装、SQLite 读写、97 项 Node 回归、类型检查和静态生成通过。业务依赖保持原锁定版本。使用 pnpm 的 Windows 安装器后重新打开终端；当前 PowerShell 会话可执行 `$env:Path = "$env:LOCALAPPDATA\pnpm\bin;$env:Path"`。

## 快速开始（Web）

1. 克隆仓库并安装依赖：

```bash
git clone git@github.com:jiangescn/wust-wiki.git
cd wust-wiki
pnpm install --frozen-lockfile
```

2. 启动本地开发服务：

```bash
pnpm dev
```

启动后访问终端输出的地址即可实时预览。

若需要在预览期间同时运行类型检查或构建，使用 `node scripts/dev-preview.mjs`。此入口默认监听 `127.0.0.1:4408`，将构建文件和内容数据库隔离到 `.cache/wiki-preview/`，避免共享 `.nuxt/` 与内容数据库被重建后导致文章 404；支持 `--port` 指定其他端口。同一隔离目录只运行一个预览进程。

### 常用命令

| 命令 | 说明 |
| --- | --- |
| `pnpm dev` | 启动本地开发服务器（支持热更新） |
| `pnpm generate` | 生成静态站点到 `.output/public/` |
| `pnpm preview:static` | 本地预览静态生成产物（可通过环境变量 `PORT` 指定端口） |
| `pnpm check:content` | 检查 Markdown 文档与站内链接 |
| `pnpm typecheck` | 运行 TypeScript 类型检查 |

### Bing 收录

构建时以 `https://wiki.wustacm.com` 为正式域名生成首选网址和站点地图。更换正式域名时设置 `NUXT_SITE_URL`。

1. 添加或导入正式站点，并按提示验证所有权。[Bing Webmaster Tools](https://www.bing.com/webmasters/)
2. 若选择 **HTML meta 标签**，把 `msvalidate.01` 的 `content` 值填入 Vercel 生产环境的 `NUXT_BING_SITE_VERIFICATION`。重新部署后，在 Bing 点击 **验证**。
3. 在 **站点地图** 提交 `https://wiki.wustacm.com/sitemap.xml`。在 **URL 检查**输入 `https://wiki.wustacm.com/`，若首页尚未收录，点击 **请求编入索引**。[Bing URL 检查说明](https://www.bing.com/webmasters/help/url-inspection-55a30305)

通过 IndexNow 通知 Bing 页面更新时，在 Vercel **Production** 设置 `NUXT_INDEXNOW_KEY`。构建会在站点根目录生成对应的 TXT 验证文件。部署生效后，提交发生变化的正式网址。[Bing IndexNow 文档](https://www.bing.com/indexnow/getstarted)

草稿 `status: draft` 自动禁止索引并排除 sitemap 和文章推荐。导航元数据不作为文章生成。`/raw/` 原文响应统一使用 `X-Robots-Tag: noindex, follow`，保留复制与工具读取功能。内容页设置 `indexable: false` 后仍可在站内打开，构建会添加 `noindex` 并从 sitemap 移除。HTTP 跳转入口使用 `sitemap: false`。如已记录实际更新日期，在正文前置元数据中填写 `updated`，沿用现有日期格式。

运行 `node scripts/check-search-index.mjs` 检查静态产物。发布后在命令末尾加上 `https://wiki.wustacm.com`，可一并检查线上 HTTP 301 跳转。

## 参与编辑与贡献

欢迎补充资料、修正过期信息或新增条目：

- **提交反馈 / 提供资料**：直接在 [GitHub Issues](https://github.com/jiangescn/wust-wiki/issues/new) 说明对应页面、补充内容与信息来源。
- **直接修改文章**：编辑 `content/` 下对应的 Markdown 文件并提交 Pull Request（目录与文件名的数字前缀仅用于排序，不进入 URL）。
- **修改目录数据**：专业列表、武科大导航、俱乐部、校友博客、兴趣群等结构化数据位于 `app/data/`。

文章分类与排序统一在 `app/data/article-categories.ts` 维护，顶部菜单、侧栏和全部文章共用；未完成条目保留并灰色显示。具体入口见[文章目录维护说明](./docs/article-directory.md)。

详细的写作规范、元数据格式与提交流程请参考 [贡献指南](./content/contributing.md)。

普通文章正文下方会显示元数据 `updated` 中的最后更新日期（`YYYY-MM-DD`），未填写时不显示。修改文章内容后请按实际更新时间维护此字段。

## 构建 Android 客户端

需先在仓库根目录生成静态内容与移动端资源，再使用 Flutter 构建 APK：

```bash
# 1. 在仓库根目录生成站点与移动端资源
pnpm install --frozen-lockfile
pnpm generate
node mobile/scripts/build-native-data.mjs
node mobile/scripts/build-tools.mjs
python mobile/scripts/build-reader.py

# 2. 进入 mobile 目录构建安装包
cd mobile
flutter pub get
flutter test
flutter build apk --release
```

更多移动端功能与发版说明见 [mobile/README.md](./mobile/README.md)。

## 目录概览

维护入口：[维护速查](./docs/maintenance-index.md) · [维护手册与项目记录](./docs/maintenance-handbook.md) · [文档总目录](./docs/documentation-catalog.md)。

```text
├── content/    # Wiki 文章（Markdown）
├── app/        # 网站页面、组件与结构化数据
├── mobile/     # Flutter Android 客户端
├── public/     # 静态资源
└── docs/       # 维护说明与参考记录
```

## 致谢与许可

- 本项目参考或复用了 [西邮 Wiki](https://wiki.cooo.site/)、[blog-v3](https://github.com/L33Z22L11/blog-v3)、[xupt-nav](https://github.com/xupt-wiki/xupt-nav)、[Docus](https://github.com/nuxt-content/docus) 与 [WUSTFoundation](https://github.com/xiaoka520/WUSTFoundation) 等开源项目。
- 各模块的详细来源与许可证（含导航模块 GPL-3.0、移动端教务模块 AGPL-3.0 及文章/字体说明）请查阅 [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)。
