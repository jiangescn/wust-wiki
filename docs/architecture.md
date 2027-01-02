# 数据与代码边界

从数据流找改动入口。具体文件按[维护速查](maintenance-index.md)定位，历史背景见[维护手册](maintenance-handbook.md)。

## 网站与离线内容

| 来源 | 运行时使用 | 修改后怎么验证 |
| --- | --- | --- |
| `content/`、`app/data/` 与 `content.config.ts` | Docus / Nuxt Content 页面、侧栏与站内搜索 | `pnpm check`、`pnpm typecheck`、`pnpm generate` 后执行 `pnpm check:site` |
| `app/clarity/`、`app/xupt/` 和 `vendor/` 中注明的共享样式、插件 | 正文组件与 Coder 页面 | 保留[上游出处](THIRD_PARTY_NOTICES.md)，更新适配清单。验证组件交互和窄屏滚动 |
| `app/data/curricula.json`、`docs/curricula-public-manifest.json` | 培养方案公开目录及固定路径的附件 | `pnpm check:curricula:public` 核对来源、目录和完整摘要 |
| 站点生成结果与结构化数据 | `mobile/scripts/build-native-data.mjs` 生成导航数据，`build-tools.mjs` 和 `build-reader.py` 打包工具与正文 | 从完整仓库构建预览，检查离线阅读、图片加载和原文入口 |

修改上游来源或生成脚本，避免手工改写 `.nuxt/`、`.output/` 和 APK。`mobile/assets/native.json` 是跟踪的移动端输入。共享内容改动后重建并核对差异，保留阅读器按需获取大图的方式。

## 多人并行改功能

多人协作时，先在功能目录里改实现和测试。只有跨页面跳转、共享接口或应用装配发生变化时，才需要改入口。[main.dart](../mobile/lib/main.dart) 负责启动与主题恢复，[Dashboard](../mobile/lib/dashboard/dashboard.dart) 管理当前标签、返回路径和页面缓存。

| 改动 | 优先修改 |
| --- | --- |
| 首页、个人、校园 | [首页](../mobile/lib/home/tab.dart)、[个人页](../mobile/lib/profile/tab.dart)、[校园页](../mobile/lib/dashboard/campus_tab.dart) 各自管理内容，复用[顶栏和可用宽度](../mobile/lib/dashboard/section.dart) |
| 首页快捷工具和底栏 | 在[学习](../mobile/lib/navigation/study.dart)或[生活](../mobile/lib/navigation/life.dart)里维护路径、名称、简称、图标、色调和查询资源。路径变更时保留[旧标识映射](../mobile/lib/navigation/keys.dart) |
| 课表与考试 | [周课表](../mobile/lib/timetable/week_view.dart)负责显示与选周，从[页面入口](../mobile/lib/week.dart)取得导出页，[考试组件](../mobile/lib/exams/)负责时间、历史考试和个人提醒。首页的课表卡片和考试卡片各自使用摘要接口 |
| 成绩、学分和培养方案 | [教务请求和解析](../mobile/lib/foundation/academic/)按资源分开。调整[成绩结果](../mobile/lib/grade_results.dart)、[课程统计卡片](../mobile/lib/grades/course_grade_card.dart)或[培养方案正文](../mobile/lib/services/plan_body.dart)无需改登录 |
| 图书馆、通知、校车、第二课堂、洗衣 | [各服务请求与解析](../mobile/lib/foundation/campus/)按业务分开。共用[表单和结果组件](../mobile/lib/services/)。[洗衣概览](../mobile/lib/laundry/)通过回调打开查询页 |
| 钱包和一卡通 | [连接](../mobile/lib/campus_card/connection.dart)、[双表](../mobile/lib/campus_card/meter_controller.dart)、[报表](../mobile/lib/campus_card/report_controller.dart)、[明细](../mobile/lib/campus_card/detail_controller.dart)各自管理请求。页面组装位于 [page.dart](../mobile/lib/campus_card/page.dart) |
| 作息、绩点计算、竞赛和培养方案目录、周边地图 | [tools/](../mobile/lib/tools/) 管理交互，[native_pages.dart](../mobile/lib/native_pages.dart) 分发路由 |
| 网站和服务端共享登录类型 | [shared/contracts/login.ts](../shared/contracts/login.ts) 供两端以类型导入复用，旧入口继续转发 |

新增调用直接导入对应实现。原有 `academic.dart`、`local_academic.dart`、`home_agenda.dart`、`campus_service_views.dart` 和解析器总入口继续转发公开接口，方便旧调用方逐步迁移。

### 依赖检查

在仓库根目录使用 Python 3 运行。比较时可把 `HEAD` 换成分支的共同祖先提交。

```sh
python -I -B scripts/check_coupling.py --compare HEAD
python -I -B scripts/test_coupling.py
```

[Quality](../.github/workflows/quality.yml) 在 PR 中检查当前代码。检查器会列出循环引用组。发生越界依赖时，会显示包含中间转发文件的最短引用路径。主要约束如下。

- 网站与服务端通过共享类型通信。两端各自维护实现，共享类型不能反向依赖任一端。
- 功能页从调用方取得所需接口或回调。只有装配层和保留的兼容入口可以引入完整控制器或具体学校客户端。
- [首页](../mobile/lib/home_editor.dart)和[钱包](../mobile/lib/campus_card/wallet_editor.dart)共用[编辑列表、卡片操作和设置抽屉](../mobile/lib/dashboard_edit.dart)。两页通过同一条可反向播放的动画展开标题栏，卡面用当前草稿渲染。返回或下滑关闭抽屉会撤销本次调整，「应用」保留到草稿，点页面上的「完成」才写入偏好。预览钱包时沿用现有数据与金额隐藏状态。
- 表单和筛选统一用 [WikiSelect](../mobile/lib/wiki_select.dart)。传入选项、当前值和选择回调即可。空间有限时用 `compact`，选项较长时用 `caption` 指定收起后的短标题。
- 按钮需要展开多级操作时，使用 [WikiPopupMenu](../mobile/lib/wiki_popup_menu.dart) 和 `WikiMenuAction.submenu`。玻璃动效和系统菜单共用一份操作列表。可参考[课表菜单](../mobile/lib/week_menu.dart)。[学期浏览](../mobile/lib/timetable/term_browser.dart)独立处理缓存和异步请求，避免查看往期课程时改动首页课表。
- 首页复用考试展示和课程详情，洗衣页复用查询结果组件。跨功能跳转由调用方传入回调。导航定义只保存元数据，检查器会拦截经共享组件引入其他功能整页或控制器的路径。
- 不同业务的教务查询和校园服务共用传输与认证策略，解析器独立处理数据。钱包的报表、明细与电表控制器相互独立。
- 自维护的 Dart 文件使用独立库和显式导入。共享私有作用域的 `part` 会触发检查。

统计范围为 `mobile/lib`、`app`、`server` 和 `shared` 的源码，跳过 `mobile/lib/third_party`、`app/clarity`、`app/xupt`。检查器按源码文本识别显式导入、导出、Dart part 和字面量动态导入，包含类型引用。Nuxt 自动导入、运行时路由、生成代码、跨进程请求和共享状态不在指标内。

每个目录内，A 直接或间接依赖 B 就计一对，重复路径只计一次，排除自身。设文件数为 n，可达率为 `pairs / (n × (n − 1))`。跨目录的直接引用单独列出。比较同名 Dart 文件时，新文件仍可作为中间节点。拆分会改变分母和原文件职责，不能用这个百分比预测 PR 冲突概率。

## 学校账号与设备状态

- 网页请求由 `server/schedule-service.mjs` 和 `server/utils/` 处理。[Web 会话文档](academic-query.md)适用于这一条链路。
- [AcademicStore](../mobile/lib/academic/store.dart) 负责组装 [DartFoundationClient](../mobile/lib/foundation/client.dart) 与 [AcademicController](../mobile/lib/academic/controller.dart)。[SchoolSession](../mobile/lib/academic/session.dart) 协调登录、恢复、退出和账号切换。Android 原生代码负责系统能力、设备存储和安装交接。
- [登录页](../mobile/lib/academic/login.dart) 与[成绩页](../mobile/lib/academic/query_page.dart)分开维护。[成绩请求](../mobile/lib/academic/results.dart)合并并发读取，[课表缓存](../mobile/lib/academic/schedule_cache.dart)管理有效期，[本地课程](../mobile/lib/academic/personal_timetable.dart)按账号和学期区分。[考试缓存](../mobile/lib/academic/exam_cache.dart)保留默认结果，带筛选的查询单独处理。[洗衣偏好](../mobile/lib/academic/laundry_preferences.dart)负责串行保存与旧格式兼容。
- [FoundationServicePage](../mobile/lib/foundation_service_page.dart) 负责页面、交互和查询生命周期。[敏感字段处理](../mobile/lib/school_service_privacy.dart) 过滤重试参数、回显和异常信息。[ServiceResult](../mobile/lib/school_service_result.dart) 仅复用当前结果的正文与行数据。培养方案另有[按账号隔离的缓存](../mobile/lib/training_plan_cache.dart)。
- [钱包](../mobile/lib/campus_card/page.dart)有独立的一卡通会话。调整余额、账单和宿舍电费时，分别验证登录状态、隐私切换、房间配对、报表重开和编辑保存。

### 哪些状态可以复用

| 事件 | 应保留 | 应失效或重新核对 |
| --- | --- | --- |
| 同一页面重建 | 当前解析结果、选项及滚动位置 | 收到新响应后换用新结果 |
| 查询失败后重试 | 普通筛选、页码 | 密码、验证码、需要明确确认的动作 |
| 切换账号或退出 | 设备偏好，如主题、首页布局 | 上一个账号的成绩、图表、考试结果与未完成请求。启动恢复也要核对归属 |
| 网络临时异常 | 符合条件的已有数据 | 按现有退避策略重新校验。凭据被明确拒绝时停止重放 |

修改账号逻辑时，至少覆盖请求先后顺序相反的两种场景。可参考 [同步测试](../mobile/test/academic_sync_test.dart)、[模块测试](../mobile/test/academic_modules_test.dart)和[校园服务测试](../mobile/test/foundation_service_page_test.dart)。把个人数据替换为虚构字段，并区分协议样本、Flutter 实绘、模拟器和真机验收。

## 从提交到安装

[Quality](../.github/workflows/quality.yml) 对普通 PR 和主线使用只读权限，检查站点、离线资源以及移动端。维护者确认版本和授权后推送 `android-vX.Y.Z` 标签，触发[正式签名与 R2 发布](../.github/workflows/android-release.yml)。再用[分发脚本](../mobile/migration/cnb-release.md)同步同一份文件至 CNB 并切换短链。预览包保持独立的应用 ID。

旧客户端读取 R2 同源清单。支持 CNB 的更新器优先下载所需架构的发行附件。当前下载器支持四路并发和续传，CNB 三轮失败后回到 R2。更改路径或签名相关判断前，使用旧客户端代码核对升级和回退。
