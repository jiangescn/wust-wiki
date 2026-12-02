# Bing 收录问题修复（2026-12-02）

发布基线：`058356168e19a614e8f608315c70026da0c61fc4`。该提交对应发布前的正式站点。用户要求修复并发布，随后明确要求保留原有内容，避免泛泛扩写和免责声明。

## 改动

- 四个 `.navigation` 元数据地址停止生成；文章查询、前后篇与首页更新排除导航配置、草稿及不可索引内容。
- `status: draft` 自动输出 noindex 并退出 sitemap；快递草稿保留待补充状态。首页保留原 14 个入口顺序，快递和趣闻卡片暂不链接到占位正文。
- `/study/labs` 301 到 `/coder`，统一相关内链；原 Markdown 仅保留跳转提示。
- `/raw/*` 在 Vercel 与 Nitro 配置中设置 `X-Robots-Tag: noindex, follow`，仍允许读取。
- 入学指南去除一处整段重复并校对错字，未重写迎新政策和办理流程。住宿修正一处病句。
- 学校数据、专业目录、竞赛和住宿资料补充能对应的原始来源；学校统计标明原文日期。
- 关于页增加维护者与反馈入口；地图、美食、成绩和培养方案各补一条直接使用说明。
- 培养方案公开展示的技术核验说明改为简明版本说明，原归档数据保留。对应表为 `app/data/curricula-reading-notes.json`。
- 保留此前指定的导航外链；审查没有证明该外链是 Bing 处理原因。

## 本地验证

- 内容检查：31 篇文档、14 个首页入口、66 个内部链接。
- 上游组件检查：14 个组件的来源与动画保持。
- Nuxt 类型检查通过，静态生成 106 条路由。
- `node scripts/check-search-index.mjs`：21 个 sitemap 地址（20 个有 lastmod）、8 个 noindex 页面、4 个导航配置地址不生成。
- Edge：首页卡片、文章列表、草稿切换至正式文档后的 robots 清理、培养方案搜索/说明、入学重复标题、Coder 两页、美食/地图页面及 390px 布局通过，未观察到运行时或 hydration 错误。
- `scripts/qa-navigation.cjs`：直接加载、跨栏目切换及前进后退仅高亮当前文章。

生产验收执行 `node scripts/check-search-index.mjs https://wiki.wustacm.com`，额外验证 HTTP 301、404 和 Markdown 响应头。Bing 未披露具体触发项，本记录只确认修复与响应，不把部署成功记为恢复收录。

## 发布与回退

通过现有 GitHub main → Vercel 流程发布。发布前成功部署为 `https://wust-wiki-8gpwteow4-jianges-projects-413191fb.vercel.app`。如需回退，可在 Vercel 恢复该部署，或在 Git 中回退本次提交并重新部署。根工作区已有的其他未提交内容不纳入本次发布。
