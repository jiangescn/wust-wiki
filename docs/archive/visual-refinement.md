# 视觉与无障碍交互微调记录（2026-09-24）

本文件记录一轮针对移动端折叠导航、筛选空状态、键盘无障碍焦点与减少动态效果的小范围交互优化。本轮改动未引入新依赖，也不改动上游 `blog-v3` 与 `xupt-wiki` 的原始组件快照。

## 改动清单

| 模块 | 调整内容 | 涉及文件 |
| --- | --- | --- |
| 培养方案窄屏导航 | 视口 `<= 640px` 时将顶部的平铺学院跳转链接收进默认折叠的“学院定位”面板，补充键盘焦点与锚点落点留白。桌面端保持平铺 | `app/components/content/CurriculumDirectory.vue` |
| 完整博客组件示例页 | 视口 `<= 1024px` 时将文章目录默认折叠并移至正文前，辅助侧栏移至正文与许可声明之后。桌面端保持右侧粘性双栏，保证正文单实例渲染 | `app/pages/blog-components.vue`（同步说明至 `vendor/blog-v3/README.md`） |
| 目录筛选空状态 | 新增共享组件 `DirectoryState.vue`（基于 Nuxt UI `UEmpty` 与 `UButton`），在培养方案和竞赛目录无匹配结果时提供一键“清除筛选”按钮，点击后保留培养层次并将焦点归还搜索框 | `app/components/DirectoryState.vue`、`CurriculumDirectory.vue`、`CompetitionDirectory.vue` |
| 竞赛筛选过渡 | 筛选结果区接入 `WikiMotion`（`160ms`、透明度 `0.9 → 1` 轻淡入），关闭外层高度动画，保留单条详情展开过渡 | `app/components/content/CompetitionDirectory.vue` |
| 首页卡片反馈 | 补充 `2px` 键盘 `:focus-visible` 轮廓。仅在精细指针设备（鼠标）悬停时上移 `2px` 并加轻阴影，触屏设备不触发悬停位移 | `app/app.css` |
| 校友博客随机排序 | 将原图标点击区改为带无障碍名称的原生 `<button>`，支持 `Enter` / `Space` 触发与焦点可见性，保留原卡片排序位移动画 | `app/components/content/WustBlogList.vue` |
| 减少动态效果 | 在 `prefers-reduced-motion: reduce` 下覆盖博客 `float-in-*` 入场动画并关闭首页卡片悬停位移 | `app/app.css` |

## 验证情况

- **静态构建与类型检查**：`pnpm check:content`、`pnpm check:xupt`、隔离构建目录 `pnpm generate` 与 `vue-tsc` 类型检查均通过。
- **桌面与手机端实测**：在 `1440px` 桌面与 `390px` 手机视口下逐页检查深浅色模式、培养方案学院折叠跳转（约 `90px` 顶部留白）、空结果一键重置、竞赛“显示更多”分页、组件示例折叠目录以及博客键盘排序操作，页面无横向溢出与控制台报错。

## 回退说明

早期哈希回退脚本只保存在本机缓存，跨机器维护请通过 Git 历史查看修改。回退时保留后续对同一文件的编辑。
