# Web 课表、成绩与课程统计统一认证协议

Web 端的课程安排（`/study/curriculum`）、成绩与绩点（`/study/grades`）以及课程成绩统计中的“我的课程”（`/study/course-grade-stats`）共用同一套学校统一认证会话接口 `POST /api/academic`（正式后端部署在 `https://schedule.wiki.jianges.com`，运维细节见 [课表后端部署说明](./schedule-deployment.md)）。

## 前端页面与交互分工

- **共享登录组件（`SchoolAcademicQuery.vue`）**：负责请求学校微信登录二维码、串行轮询扫码状态（首次立即查询，后续间隔约 `3.1 秒`）、会话恢复、多标签页同步退出与错误提示。
- **课表查询（`/study/curriculum`）**：由 `AcademicSchedule.vue` 配合 `ScheduleBoard.vue` 渲染。优先读取浏览器本地的七天课表缓存（`wust-wiki:schedule:v1`），缓存有效时不自动拉起二维码，仅在用户主动点击刷新时才请求后端（见 [课表正式版说明](./schedule-production.md)）。
- **成绩查询与绩点计算（`/study/grades`）**：
  - 原独立路径 `/study/gpa` 自动跳转至本页合并展示。上方 `GradeQuery.vue` 提供学期筛选、课程搜索与原始成绩单展示。下方 `GradeQuery`（`calculator-only` 模式）挂载 `GradeGpaCalculator.vue`，共享当前页面内存中的成绩记录。
  - **重修与补考归组（`app/utils/gpa.ts`）**：直接采用教务返回的课程绩点做学分加权（公式由 KaTeX 渲染，不自行将百分制分数折算为绩点）。同课程编号的重复记录优先取最新补重学期、其次取最新开课学期，同学期内补考/重修优先于正考。若先后顺序无法自动判定则提示手动勾选。无编号课程单列，缺少有效学分或绩点的记录不计入，`0` 绩点正常计入。
- **课程成绩统计（`/study/course-grade-stats`）**：
  - **公开搜索**：`CourseGradeStats.vue` 支持按教师名、课程名或“教师 课程”空格组合检索目录。点击单条查询时消费一次极验 GT4 验证凭据，样本不足时显示「样本不足」，已查结果在当前标签页内复用。
  - **我的课程**：登录后首轮并行读取成绩单与本学期课表（本学期课程自动展示历年统计汇总），并从最早有成绩的学期向上学期逐期补齐历史课表中的任课教师（遇限流即停并保留已有数据）。切换统计学期或查询未缓存组合时单条触发极验。

## 教务成绩解析与会话安全边界

### 教务成绩源页面

服务端通过已认证会话请求教务系统 `https://bkjx.wust.edu.cn/jsxsd/kscj/cjcx_list`（嵌套于 [cjcx_frm](https://bkjx.wust.edu.cn/jsxsd/kscj/cjcx_frm) 与 `cjcx_query`，注意路径无 `.do` 后缀）。使用 `parse5` 按表头提取课程名、学期、课程编号、成绩、学分、绩点、课程性质、考核方式、考试性质、成绩标识、分组与补重学期。保留等级制/非数字成绩与多次考试原貌，遇到登录跳转页或未知表格结构时明确报错，绝不误判为空成绩单。

### 会话与存储隔离（`server/utils/academic-store.mjs`）

1. **凭据隔离**：正式后端在服务端加密持久化已认证的教务 Cookie 与学校续期凭据。校方 Cookie、票据等敏感材料绝不下发给前端。浏览器 `localStorage` 仅按 API 域名隔离存储本服务签发的 **256 位随机 Bearer 令牌**、到期时间和学校管理标记，请求必须匹配创建会话时的 `Origin`。
2. **有效期与自动换票**：待扫二维码有效期 3 分钟。未开启持久化存储的临时环境认证后保留会话 24 小时，正式后端按学校授权状态与续期凭据自动换票重试一次，若学校拒绝续期或要求二次验证则返回 `401` 并销毁会话。
3. **前端隐私清理**：个人成绩单仅保存在当前页面内存中，离开页面或退出登录立即清空（服务端对同一查询结果仅做 60 秒内存短缓存以减轻教务系统压力）。本地七天课表缓存与登录态相互独立，通过「清除本机课表」单独清理。
4. **限流容量保护**：服务端默认限制最多 20 个待认证会话、内存中最多 200 个会话，并启用 HTTPS、Host、CORS Origin 与请求体大小校验（教务接口上限 `2 KiB`，课程统计接口上限 `8 KiB`）。

## `/api/academic` 网页扫码流程

请求方式：`POST /api/academic`（`Content-Type: application/json`，浏览器 `credentials: 'omit'`，响应头固定 `Cache-Control: private, no-store`）。除 `start` 外，其余动作均通过请求头 `Authorization: Bearer <sessionToken>` 传递会话令牌。

| `action` | 附加参数 | 返回结果与状态说明 |
| --- | --- | --- |
| `start` | `sessionPolicy: "school"` | 创建新会话，返回学校微信二维码、确认链接、3 分钟过期时间与 `sessionToken` |
| `poll` | 可选 `sessionPolicy: "school"` | 返回 `waiting`、`scanned`、`authenticated`、`expired` 或 `needs_action`（后端持久化成功后附带 `schoolManaged: true`） |
| `inspect` | 无 | 查询当前令牌是否有效（不会顺延过期时间） |
| `query` | `resource: "grades" \| "schedule"` | 成功返回 `complete`、`result` 与 `fetchedAt`。若学校页面结构变更无法解析则返回 `needs_adapter` |
| `logout` | 无 | 立即撤销并删除服务端会话 |

（注：早期实验用的 `/api/login-template` 接口仍保留兼容，供本地登录模板回归测试。）

## 本地开发与回归检查

### 环境变量与凭据配置

- **本地开发**：运行 `pnpm dev:login`（或局域网 `pnpm dev:login:lan`），除 `3017` 预览端口外会额外启动监听 `127.0.0.1:3019` 的独立开发会话进程，避免 Nuxt 代码热更新冲掉已登录状态。课程统计开发凭据从环境变量 `COURSE_GRADE_STATS_TOKEN`、`GEETEST_CAPTCHA_ID`、`GEETEST_CAPTCHA_KEY` 读取。
- **生产容器**：从宿主机只读挂载的 JSON 文件（由 `COURSE_GRADE_STATS_CREDENTIALS_FILE` 指定路径）读取 `token`、`captchaId` 与 `captchaKey`。极验组件运行在教务后端提供的受限同源/白名单 iframe 中。

### 检查命令

```powershell
pnpm check:academic   # 校验会话有效期、Origin 隔离、退出撤销、迟到响应拦截、绩点归组与课程统计逻辑
pnpm check:schedule   # 校验课表解析、周次节次规则、七天缓存与轮询性能
pnpm check:content
pnpm typecheck
pnpm generate
```
