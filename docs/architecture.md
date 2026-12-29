# 数据与代码边界

从数据流找改动入口。具体文件按[维护速查](maintenance-index.md)定位，历史背景见[维护手册](maintenance-handbook.md)。

## 网站与离线内容

| 来源 | 运行时使用 | 修改后怎么验证 |
| --- | --- | --- |
| `content/`、`app/data/` 与 `content.config.ts` | Docus / Nuxt Content 页面、侧栏与站内搜索 | `pnpm check`、`pnpm typecheck`、`pnpm generate` 后执行 `pnpm check:site` |
| `app/clarity/`、`app/xupt/` 和 `vendor/` 中注明的共享样式、插件 | 正文组件与 Coder 页面 | 保留[上游出处](../THIRD_PARTY_NOTICES.md)，更新适配清单。验证组件交互和窄屏滚动 |
| `app/data/curricula.json`、`docs/curricula-public-manifest.json` | 培养方案公开目录及固定路径的附件 | `pnpm check:curricula:public` 核对来源、目录和完整摘要 |
| 站点生成结果与结构化数据 | `mobile/scripts/build-native-data.mjs` 生成导航数据，`build-tools.mjs` 和 `build-reader.py` 打包工具与正文 | 从完整仓库构建预览，检查离线阅读、图片加载和原文入口 |

修改上游来源或生成脚本，避免手工改写 `.nuxt/`、`.output/` 和 APK。`mobile/assets/native.json` 是跟踪的移动端输入。共享内容改动后重建并核对差异，保留阅读器按需获取大图的方式。

## 学校账号与设备状态

- 网页请求由 `server/schedule-service.mjs` 和 `server/utils/` 处理。[Web 会话文档](academic-query.md)适用于这一条链路。
- 安卓本机查询由 [AcademicStore](../mobile/lib/academic/store.dart) 协调，交给 [DartFoundationClient](../mobile/lib/foundation/client.dart) 和对应解析器。Web 登录入口继续保留。Android 原生代码处理系统能力、设备存储和安装交接。学校统一认证、教务、图书馆等业务分别维护会话。
- [academic.dart](../mobile/lib/academic.dart) 保留原有调用入口，负责登录路由和成绩页面。数据模型位于 `academic/models.dart`。考试的默认查询合并、时效与失效规则由 [ExamCache](../mobile/lib/academic/exam_cache.dart) 管理，带筛选的独立查询不覆盖首页。洗衣关注的串行保存和旧格式兼容由 [LaundryPreferences](../mobile/lib/academic/laundry_preferences.dart) 管理。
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
