# Bing 收录问题排查与修复记录（2026-12-02）

发布前基线提交：`058356168e19a614e8f608315c70026da0c61fc4`。本次针对站点被 Bing 限制收录的潜在问题做了一轮索引策略收口与页面质量清理，保持原有正文内容结构，不做无依据扩写。

## 修复内容

- **清理无效路由与索引范围**：停止将 4 个 `.navigation` 目录配置文件作为页面生成。文章列表、上下篇导航和首页“最近更新”统一排除导航元数据、草稿及不可索引页面。
- **草稿与原文响应头控制**：`status: draft` 页面自动添加 `noindex` 并移出 `sitemap.xml`。首页保留原有 14 个卡片顺序，当时仍处于占位状态的条目暂不挂接空白链接。`/raw/*` 原文接口在 Vercel 与 Nitro 配置中统一返回 `X-Robots-Tag: noindex, follow`，不影响站内复制与工具读取。
- **重复与跳转整理**：`/study/labs` 设为 301 重定向至 `/coder` 并统一站内链接。删去入学指南中的一处重复段落，修正住宿生活页面的一处病句与错别字。
- **补充来源与使用提示**：为学校概况统计、本科专业、竞赛目录和住宿资料补齐官方出处与发布日期。关于页补充维护者与 Issue 反馈入口。地图、美食、成绩和培养方案页面各补一句简明使用说明。
- **简化培养方案公开备注**：将原本面向维护核验的技术备注改写为面向读者的简明版本说明（保存在 `app/data/curricula-reading-notes.json`），底层归档记录保持不变。既有导航外链经排查无异常，按原样保留。

## 验证记录

- **静态与索引检查**：`pnpm check:content`（31 篇文档、14 个首页入口、66 个内部链接）、`pnpm check:xupt`（14 个上游组件）、`pnpm typecheck` 与 `pnpm generate`（106 条路由）全部通过。
- **搜索收录脚本**：运行 `node scripts/check-search-index.mjs`，确认 `sitemap.xml` 仅包含 21 个正式地址（其中 20 个带 `lastmod`），8 个页面正确输出 `noindex`，4 个导航配置文件不再生成 HTML。
- **浏览器回归**：通过 Edge 与 `scripts/qa-navigation.cjs` 验证首页卡片、文章列表、草稿切换至正式页后的 `robots` 标签更新、培养方案检索、Coder 两页、美食与地图页以及 390px 移动端布局，无运行时错误或水合警告。
- **线上复核**：部署后执行 `node scripts/check-search-index.mjs https://wiki.wustacm.com` 复核 301 跳转、404 状态码及 `/raw/` 响应头。由于 Bing 官方未公布具体触发规则，本记录仅反映站点侧的技术整改结果。

## 部署与回退

通过 GitHub `main` 分支触发 Vercel 自动部署。整改前的线上稳定部署快照为 `https://wust-wiki-8gpwteow4-jianges-projects-413191fb.vercel.app`。如需回退，可直接在 Vercel 控制台切回该部署版本，或在 Git 回退对应提交后重新发布。
