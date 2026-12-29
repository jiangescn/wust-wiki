# 本科专业列表填写指南

本科专业页（`/campus/major`）按学院分组展示独立本科专业的 3D 翻面卡片，并在每个学院下方折叠保留包含招生大类、试验班、双学位与辅修方向的备注表格。

当前页面已按 2026 年本科招生计划收录 **22 个学院（部）、76 张独立本科专业卡片**。页面仅作校园资料整理，不作为高考志愿填报的最终依据。

## 相关文件

| 文件 | 作用 |
| --- | --- |
| `content/1.campus/2.major.md` | 学院标题、专业简称汇总、`<details>` 备注表及 `::major-cards` 组件调用 |
| `app/data/majors.ts` | `majorColleges` 结构化数据（学院名称、官网、地点、教学楼参考及专业列表） |
| `app/components/content/MajorCards.vue` | 响应式网格（桌面 `>=1200px` 5 列、`600–1199px` 3 列、`<=599px` 2 列）与卡片背面字段渲染 |
| `docs/major-mvp-sources.md` | 各学院官网、楼宇地点及专业名单的官方来源记录 |
| `scripts/qa-major.cjs` | Playwright + Edge 浏览器布局与交互回归脚本 |

注意：`MajorCards.vue` 直接复用 `app/xupt/components/atomic/BlurCard.vue` 与 `Link.vue` 实现翻面动画和链接样式，补充专业数据时不要改动上游原子组件。

## 字段规范（`app/data/majors.ts`）

卡片正面展示专业全称与简短标签，不展示图标。背面依次展示「所属学院」、地点/教学楼参考标签（由 `MajorCards.vue` 按字段自动判断标题，如“学院地点”“教学楼参考（2024）”“本科实验室（2026）”等）以及专业官网入口。

| 字段 | 填写要求 |
| --- | --- |
| `name` | 学院正式全称，需与 Markdown 二级标题一致 |
| `website` | 已核实的学院官网首页 URL |
| `address` | 官网页脚通信/邮寄地址（仅作记录，不在卡片背面显示，勿当作校内楼栋） |
| `location` | 已确认的学院办公楼宇，必须带校区前缀（如 `青山校区 · 教六楼`）。无确切官方证据时填 `待核实` |
| `locationSource` | 支撑 `location` 的官方页面 URL。`location` 为 `待核实` 时留空字符串 |
| `teachingBuilding` | 可选。黄家湖校区教学楼参考（源自《WUST 2024 级新生宝典》或学校实验室公告），不替代 `location` |
| `teachingBuildingLabel` | 可选。自定义背面地点行的小标题（如 `本科实验室（2026）`） |
| `majors[].name` | 独立本科专业正式名称（保留“中外合作办学”等区分后缀） |
| `majors[].tags` | 常用简称或必要短标签，多个标签用英文逗号分隔 |
| `majors[].url` | 官方目标链接（材料学院按项目约定统一填 `https://cl.wust.edu.cn/`） |
| `majors[].label` | 链接文字，如 `学院官网`、`官网专业介绍` |

## 新增或调整学院的步骤

1. **核对官方口径**：对照当年本科招生计划、信息公开网专业一览表和学院官网，区分“独立本科专业”与“招生大类 / 拔尖班 / 英才计划 / 双学士学位项目”。遇到两份官方材料表述不一致时，在 `docs/major-mvp-sources.md` 记录差异，不私自猜测合并。
2. **更新 `app/data/majors.ts`**：新增或修改学院对象，核对专业名称、简称标签与 Markdown 原表一致。
3. **更新 `content/1.campus/2.major.md`**：在对应学院标题下放置组件调用，并将原有详细表格收进 `<details>` 折叠块（注意 HTML 标签与 Markdown 表格之间必须留空行）：

```markdown
::major-cards{college="materials"}
::

<details>
<summary>专业备注</summary>

| 专业 | 简称 | 备注 |
| --- | --- | --- |
| ... | ... | ... |

</details>
```

4. **查证楼宇与官网注意事项**：
   - 严格区分**学院办公楼、辅导员/团委办公室、单次会议活动地点、实验室改造项目**与**学生日常上课教室**。单次讲座或某位教师个人主页的地址不能直接当作全院固定地点。
   - 官网出现多个冲突地址或学院正处于跨校区搬迁期时，`location` 保持 `待核实`。
5. **记录来源并运行验证**：把新增依据写入 `docs/major-mvp-sources.md`，若卡片或学院总数有变化，同步更新 `scripts/qa-major.cjs` 中的数量断言。

## 本地检查命令

```powershell
pnpm check:content
pnpm check:xupt
pnpm typecheck
pnpm generate

# 启动预览服务后运行浏览器回归（按实际端口替换）
$env:WIKI_QA_URL = 'http://127.0.0.1:4178'
node scripts/qa-major.cjs
```

在浏览器中核对桌面 5 列与手机 2 列排版、鼠标悬停与键盘 Tab 翻面、背面文字是否溢出、官网跳转及折叠表格展开是否正常。
