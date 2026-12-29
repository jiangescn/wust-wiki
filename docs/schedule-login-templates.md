# 课表扫码登录本地实验模板说明

页面路由 `/previews/schedule-login`（源码 `app/pages/previews/schedule-login.vue`）是开发阶段用于对比验证 **学习通扫码、学校官方微信扫码、武科大助手微信扫码** 三条技术路线的本地实验沙盒。

重要边界：该模板接口默认关闭，**不会**随 `pnpm dev`、`pnpm generate` 或正式静态站对外开放。线上生产环境仅单独部署了“学校官方微信扫码”分支（见 [课表后端部署说明](./schedule-deployment.md)）。

## 启动方式

在仓库根目录执行以下命令启动带登录模板接口的开发服务（子进程自动注入 `WIKI_LOGIN_TEMPLATES=1`）：

```powershell
# 仅本机回环访问（默认 http://127.0.0.1:3017/previews/schedule-login）
pnpm dev:login

# 局域网真机测试（监听 0.0.0.0，自动将当前本机私有 IPv4 加入白名单）
pnpm dev:login:lan
```

端口被占用时可先设置 `$env:PORT = '其他端口'`。切换 Wi-Fi 导致局域网 IP 变化后需重启 `dev:login:lan`。

## 三种适配分支对比

三种方案在实测中均已成功跑通扫码登录与当前学期课表拉取：

| 分支 | 上游协议契约 | 已验证能力 | 局限与未覆盖范围 |
| --- | --- | --- | --- |
| **学习通** | `passport2.chaoxing.com/login` 提取 `uuid/enc` → `/createqr` → 轮询 `/getauthstatus/v2` → `kb.chaoxing.com/pc/curriculum/getMyLessons` | 二维码生成、扫码登录、提取 `curriculumUuid` 与当前周课程 | 遇到 `containTwoFactorLogin` 二次验证直接停止。不支持多学期/多单位切换 |
| **学校微信** | `auth.wust.edu.cn`：GET `/lyuapServer/weChat/CreateQRcode` → POST `/weChat/wx/CheckScan` → POST `/lyuapServer/v1/tickets`（固定 `service=https://bkjx.wust.edu.cn/jsxsd/`、`loginType=3`）→ 读取 `xskb/xskb_list.do` | 官方扫码换票、解析全学期排课（19 条实测逐项与官网一致）及底部教务备注 | 仅读取默认当前学期。遇到未知 HTML 结构返回 `needs_adapter`，不伪装成空课表 |
| **武科大助手** | 固定上游 `https://lyzyy.love:8081`：`/UnderGraduate/Support/wechatLogin/start` → `/status` → `/getCoursesPage` | 扫码获取 Bearer Token 并拉取本科课表投影展示 | 依赖第三方助手服务，未覆盖首次账号绑定与多学期切换 |

## 代码结构与安全隔离

- **接口与会话管理**：
  - `server/api/login-template.post.ts`：统一接收同源 `POST` 动作（`inspect` / `start` / `poll` / `clear`），固定三种 provider 白名单，拒绝外部传入任意 URL、Cookie 或 Token。
  - `server/utils/login-template-store.mjs`：为每个浏览器会话（通过 `HttpOnly; SameSite=Strict` 本机标识区分）分配独立内存状态与 `tough-cookie` Cookie Jar。切换登录方式、成功读取后 5 分钟到期、出错或离开页面时立即销毁内存中的认证材料（包括学校扫码响应中的敏感 `passWord` 凭据与上游 Cookie，绝不下发浏览器或落盘写日志）。
  - `server/utils/login-template-http.mjs`：校验逐跳重定向域名白名单、响应体大小与超时，严控跨域泄露。
- **教务 HTML 解析（`server/utils/school-schedule.mjs`）**：使用 `parse5` 解析 `xskb_list.do` 中的 `#kbtable`，按列映射星期、按 `周次(节次)` 提取实际节次，完整保留单双周、间断周、同格多门课与未排课备注，自动跳过 `#kbcontent1` 重复简版节点。

## 自动化检查

```powershell
pnpm check:login-templates
```

运行 `scripts/login-templates.test.mjs` 与 `scripts/school-schedule.test.mjs`（使用脱敏虚构 HTML 样例），覆盖会话隔离、恶意重定向拦截、轮询限速（服务端最少间隔 3 秒）、迟到响应丢弃、局域网 IP 白名单及复杂课表单元格解析回归。

## 调研原始资料

[schedule.wiki.jianges.com](https://schedule.wiki.jianges.com) · [官方登录页](https://passport2.chaoxing.com/login) · [课表脚本](https://kb.chaoxing.com/res/pc/curriculum/js/schedule.pc.js?v=15) · [当前认证脚本](https://auth.wust.edu.cn/assets/js/app.8ac2ab125e78c30ed179.js) · [vendor](https://auth.wust.edu.cn/assets/js/vendor.167b3acdf49d24548614.js) · [用户提供的教务外壳](https://bkjx.wust.edu.cn/jsxsd/framework/xsMain.jsp) · [学期课表](https://bkjx.wust.edu.cn/jsxsd/xskb/xskb_list.do)
