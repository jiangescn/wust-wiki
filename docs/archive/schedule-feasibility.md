# 课表查询接入早期可行性调研（2026-09-23）

本文件归档 Web 端课表功能立项初期（2026-09-23）的技术路线调研记录。当时的核心诉求是在**不让同学向 Wiki 提交教务账号密码**的前提下实现个人课表展示。

> **后续演进说明**：调研完成后，项目先后在本地验证了三种扫码原型（见 [扫码登录模板说明](../schedule-login-templates.md)），最终正式上线了「学校统一认证微信扫码 → 受控后端会话 → 课表与成绩共用查询 + 浏览器七天缓存」方案（见 [课表正式版说明](../schedule-production.md) 与 [统一认证协议](../academic-query.md)）。以下保留立项当日对各候选渠道的实测证据。

## 候选渠道实测对比

### 1. 学习通（超星）课表分享与扫码

- **匿名分享链接（已实测跑通）**：
  - 查阅学习通 PC 课表前端脚本 `schedule.pc.js`（`Schedule.loadLessons`），当 URL 带有 `curriculumUuid` 参数时会调用公开接口 `GET /curriculum/getOtherLessons`（无 UUID 时才调用需登录的 `/pc/curriculum/getMyLessons`）。
  - 使用不带任何 Cookie 与 `Authorization` 的 Node `fetch` 实测用户提供的样例 UUID，默认周与指定 `week=5` 均返回 HTTP 200（`result: 1, visitor: 2`），包含课程名、教师、地点、星期、起始节次、连堂节数、周次及节次时刻表。注意返回体中的 `curriculum.currentWeek` 固定为当前自然教学周，前端切换周次时需以请求的 `week` 参数为准。
  - **跨域限制**：接口未返回 `Access-Control-Allow-Origin`，且分享页在内置浏览器 iframe 中呈现空白，因此无法纯前端跨域直连或直接 iframe 嵌入，必须经由固定上游的同源只读代理转发。
- **学习通 App 扫码与开放平台 OAuth**：
  - 官方登录页 `passport2.chaoxing.com/login` 支持学习通 App 扫码（通过 `/createqr`、`/refreshQRCode` 与 `/getauthstatus/v2` 轮询），但扫码建立的是完整超星账号会话（且可能触发二次认证），并非仅授予课表只读权限。
  - 超星开放平台 OAuth 文档仅说明了基础用户信息授权，未见公开可申请的个人课表读取接口。

### 2. 第三方参考客户端（武科大助手反编译分析）

对照本地反编译的武科大助手 APK（`com.example.wusthelper`）网络层代码：
- 本科课表请求的是助手自建后端 `https://lyzyy.love:8081/UnderGraduate/Support/getCoursesPage`（携带 Bearer Token，支持短信或微信扫码获取），并非学校官方直连接口。
- 研究生课表分支仍需提交学号与密码。动态共享课表二维码同样依赖助手侧 Token。

### 3. 学校统一身份认证与教务系统（最终采用路线）

- **嵌入限制**：直接匿名请求本科教务系统 `https://bkjx.wust.edu.cn/` 返回 `X-Frame-Options: SAMEORIGIN`，统一认证中心返回 `X-Frame-Options: DENY`，因此无法通过 iframe 将学校官方登录页直接嵌进静态 Wiki。
- **官方微信扫码可行性**：实测访问学校「认证中心 - 统一身份认证平台」，除账号密码与短信登录外，官方原生提供**微信扫码登录**（另有[本科生院通知](https://jwc.wust.edu.cn/info/1371/47472.htm)说明绑定学校企业微信后可从工作台进入教务系统）。
- **权威性优势**：学校《课程正选通知》明确指出第三方课表工具可能存在同步延迟或漏掉未排定时间课程的情况，一切排课以本科教学综合管理系统为准。因此通过受控后端桥接学校官方微信扫码并直接解析教务课表，既能免除密码输入，又能保证排课数据与教务系统完全一致。

## 调研原始资料

[PC 课表页面](https://kb.chaoxing.com/res/pc/curriculum/schedule.html) · [schedule.pc.js](https://kb.chaoxing.com/res/pc/curriculum/js/schedule.pc.js?v=15) · [学校 2026–2027 学年第一学期课程正选通知](https://jwc.wust.edu.cn/info/1371/50802.htm) · [学习通官方登录页](https://passport2.chaoxing.com/login) · [OAuth 接入流程](https://auth.open.chaoxing.com/open/doc/list/yluywps0/zpsakobd/u58aqj3r) · [获取认证 code](https://auth.open.chaoxing.com/open/doc/list/yluywps0/zpsakobd/88c1cxll) · [用户信息接口](https://auth.open.chaoxing.com/open/doc/list/yluywps0/zpsakobd/ous9d2kh)
