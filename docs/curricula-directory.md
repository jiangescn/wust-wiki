# 培养方案页面与归档维护说明

培养方案页面路由为 `/study/status`，正文位于 `content/2.study/5.status.md`，目录组件为 `app/components/content/CurriculumDirectory.vue`。

页面采用按学院分组的平铺卡片布局（早期原型的 `?variant=flat` 与 `?variant=select` 参数均统一渲染该平铺视图）：默认展示本科，可切换至研究生，支持关键词搜索、“仅有资料”过滤、年级/版本筛选和学院快速跳转。每个专业默认展示前 2 份文档，更多历史版本通过折叠面板展开。PDF 支持在线预览（合编文件带 `#page=` 页码定位）与原件下载，DOC/DOCX/XLSX 提供直接下载。

## 当前数据规模与口径

公开站点使用静态 JSON 目录 `app/data/curricula.json` 与哈希命名的白名单附件 `public/files/curricula/`，无需独立后端：

- **学院专业目录**：共 **333 条**记录（本科 173 条，覆盖 26 个学院与专项/辅修/微专业分组。研究生 160 条，覆盖 21 个学院分组）。
- **历年全校汇编**：`collections` 独立收录 **4 份**跨版本全校汇编（共 247 项原文目录，不重复计入学院专业总数）。
- **公开原件附件**：去重后共 **404 个**文件（清单记录于 `docs/curricula-public-manifest.json`）。

阅读与维护时需注意以下数据边界：

1. **关联材料不等于当届完整覆盖**：目录中包含历史年级方案、专项计划、辅修/微专业以及香涛学院阶段课程模板，不能将“有附件的条目数”等同于当届普通本科专业的最新方案覆盖数。
2. **文件标注与核验说明**：列表标题和下载文件名由 `app/utils/curriculum-labels.ts` 统一清理冗余后缀。少数需要特别提示版本差异的条目在 `app/data/curricula-reading-notes.json` 中按文件 URL 配置简明阅读说明（如 2025 级资源智能提取双学士项目原件存在目录写 2024 级、课表写 2025 级及中英文总学分不一致的情况）。
3. **来源区分**：校方公开文件提供“来源”直链。同学通过 Issue 投稿的 PDF/DOC 在展开“来源与版本说明”后标明“用户提供 / 版本待核”，绝不伪造官方链接。第三方文库候选、聊天记录、未解包 ZIP 和网页快照不进入公开附件。

合编文件保留原件页码。不同年份的同名专业分别核对，不能将信息安全直接映射为网络空间安全。

## 界面与交互约定

- **补充入口**：桌面右侧栏（移动端位于正文顶部）通过 `DocsArticleAside.vue` 与 `meta-aside-*` 插槽展示“补充培养方案”卡片，直达仓库 GitHub Issues。
- **层级与动效**：学院标题使用 `h2`，专业卡片标题使用 `h3`（圆角 `12px`，筛选控件圆角 `6px`）。筛选列表切换采用 `160ms` 轻淡入，更多版本展开采用原生 `<details>` 配合 `220ms` 过渡。系统开启“减少动态效果”时自动关闭动画。

## 公开仓库验证

在仓库根目录运行 `pnpm check` 可校验目录、来源和引用关系。完整检出还可以对照白名单检查每个附件的名称、大小和 SHA-256，无需原始采集归档。

```sh
pnpm check:curricula:public
```

若想评估独立托管，可在本地新建一个镜像并再次验证。下面两条命令在根目录执行，先确保 `.cache/` 存在并且目标目录尚未创建。示例需要约 705 MiB 可用空间。

```sh
pnpm check:curricula:public --stage .cache/curricula-mirror
pnpm check:curricula:public --dir .cache/curricula-mirror
```

[脚本](../scripts/check-public-curricula.mjs)先核对源目录，复制清单中的文件，再核对目标目录。遇到已有目录、文件不齐或摘要变化即停止。镜像仅用于验证，不上传文件，不改页面链接。删除测试镜像即可撤销这一步。正式迁移前还要确认托管许可、原路径对应关系、历史链接和回退方式。

## 归档生成与增补流程

完整的原始采集归档目录 `docs/curricula/` 保存在维护者本地（已在 `.gitignore` 忽略），公共仓库中直接包含生成好的 `app/data/curricula.json`、`docs/curricula-public-manifest.json`、`docs/curricula-supplement.json` 与 `public/files/curricula/` 附件，普通克隆直接执行 `pnpm generate` 即可构建。

在具备本地原始归档的环境下增补方案时，按以下三步操作：

1. **登记元数据**：
   - 官方新采集文件或跨学院共用合编：写入 `docs/curricula-supplement.json`（记录原件路径、官方发布页 URL、适用专业、页数、字节数、SHA-256 及合编内的正文起始页码。跨院共用同一附件时通过 `relatedColleges` 关联）。
   - Issue 投稿文件：将原件按 SHA-256 前 24 位重命名放入 `public/files/curricula/`，并在 `docs/curricula-supplement.json` 的 `contributions` 中登记来源 Issue、专业、页数与哈希。
2. **重新生成目录**：运行 `pnpm build:curricula`（执行 `scripts/build-curricula-catalog.mjs`，仅导出白名单映射文件）。
3. **一致性与浏览器检查**：

```powershell
pnpm check:curricula   # 校验索引一致性、PDF/DOC 文件头、DOCX/XLSX 包结构与 SHA-256
pnpm check:content
pnpm typecheck
pnpm generate

# 可选：启动预览服务后运行浏览器回归
$env:WIKI_QA_URL = 'http://127.0.0.1:4178'
node scripts/qa-curricula.cjs
```

## 近期重要增补记录

- **2026-12-22（Issue 投稿）**：收录 [Issue #6](https://github.com/jiangescn/wust-wiki/issues/6) 中 FGFRN 提供的 2025 级四年制本科《智能建造专业培养方案》（[18 页 PDF](https://github.com/user-attachments/files/36304597/08.pdf)，第 10、11 页标注年级，学院最终印发版本待核），归入城市建设学院主修专业条目，微专业项目保持单列。
- **2026-11-30（多学院官网增补）**：
  - [电子信息学院](https://dx.wust.edu.cn/info/1942/8571.htm)：归档 2026 级集成电路、电子信息类及 3 个电子信息工程专项计划共 5 份 PDF（专项计划单列）。
  - [资源与环境工程学院](https://cree.wust.edu.cn/info/1481/26852.htm)：归档 2025 版研究生培养方案汇编并核对全部 12 个专业的物理页码。
  - [马克思主义学院](https://my.wust.edu.cn/info/1472/97352.htm)：归档 2025 版公共管理、哲学、马克思主义理论 3 份 DOC，以及[2024 级](https://my.wust.edu.cn/info/1081/85352.htm)哲学、马克思主义理论学术硕士 2 份 DOCX。
  - [香涛学院](https://xtxy.wust.edu.cn/info/1521/3832.htm)：归档 2022 级强基班培养方案制定模板（XLSX，含机械、经管、数学、信息、医学 5 个工作表预置第一阶段课程，确认无个人隐私信息，按阶段模板提供下载）。
- **2026-09-24 – 10-02（平铺改版与全量核验）**：完成平铺视图定型、侧栏投稿入口接入、历史全校汇编页码核对及 Edge 桌面/移动端（1440px / 390px）深浅色与附件 HTTP/SHA-256 回归验证。
