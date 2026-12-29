# 学校课表与教务后端部署维护说明

Web 端静态页面托管于 Vercel（正式域名 `https://wiki.wustacm.com`），课表查询、成绩查询与课程成绩统计共用的后端服务独立部署在 **`https://schedule.wiki.jianges.com`**（入口文件 `server/schedule-service.mjs`）。

## 前后端连接与跨域配置

- **前端构建配置**：`nuxt.config.ts` 中的 `runtimeConfig.public.scheduleApiBase` 默认指向 `https://schedule.wiki.jianges.com`，构建静态站时可通过环境变量 `NUXT_PUBLIC_SCHEDULE_API_BASE` 覆盖（修改后需重新生成并部署前端）。
- **跨域与鉴权方式**：由于前端与后端处于不同主域名，为避免浏览器第三方 Cookie 拦截，网页扫码成功后的教务查询采用 `Authorization: Bearer <sessionToken>` 鉴权（前端 `credentials: 'omit'`），后端 CORS 按 `SCHEDULE_ORIGIN` 与 `SCHEDULE_ALLOWED_ORIGINS` 校验来源（正式站为 `https://wiki.wustacm.com`） 并放行 `POST` 预检及 `Content-Type, Authorization` 请求头。
- **接口路径**：
  - `POST /api/academic`：当前正式课表与成绩统一认证接口（协议见 [统一认证协议说明](./academic-query.md)）。
  - `/api/course-grade-stats`：课程成绩统计与极验挑战接口。
  - `POST /api/login-template`：保留兼容的早期短期会话接口（`inspect` / `start` / `poll` / `clear`，绑定 Origin、有效期 10 分钟，每 IP 每分钟限 6 次新二维码、180 次请求、浏览器标识表上限 2048 条，待认证会话另有限制）。

## 服务器架构与目录约定

后端运行在 AlmaLinux 宿主机上，采用容器化隔离与反向代理接入：

- **运行容器**：Compose 项目名为 `wust-schedule`，容器名 `services-wust-schedule`（以非特权 `node` 用户运行，内存上限 `256 MB`，仅绑定宿主机回环端口 `127.0.0.1:18318`）。
- **部署配置与快速回退**：由部署账户下的 `~/.config/wust-schedule/compose.yaml` 管理，该文件是指向当前版本 `compose-<提交号>.yaml` 的符号链接。同目录保留历史版本配置以便一键切回。
- **持久化数据与密钥挂载**：
  - `wust-schedule-session-data` 与 `wust-schedule-session-key` 两个 Docker 卷保存加密后的教务会话数据库与主密钥，更新重建容器时必须继续挂载。
  - `~/.config/wust-schedule/course-grade-stats.json`（宿主机权限 `0600`，容器内只读挂载）存放课程统计上游 `token` 以及极验 `captchaId`、`captchaKey`。
  - 如需临时关闭课程统计接口的 IP 限流（默认每 IP 每分钟 60 次），可设置环境变量 `COURSE_GRADE_STATS_RATE_LIMIT=off` 后重建容器。移除变量重建即可恢复（极验校验与教务接口限流始终独立生效）。
- **网关与证书续期**：公网 OpenResty 经 FRP 转发至内层网关 `services-web-gateway-panel`（配置文件 `/srv/data/web-gateway/conf.d/schedule.wiki.jianges.com.conf`，网关层请求体上限 `8 KiB`，Node 进程对教务接口单独限制 `2 KiB`）。HTTPS 证书由 `wust-schedule-cert-renew.timer` 定时自动续期，证书与 ACME 验证目录位于 `/opt/1panel/www/sites/schedule.wiki.jianges.com/`。

## 打包与发布步骤

### 1. 本地测试与白名单打包

`scripts/package-schedule-service.mjs` 按白名单收集后端运行所需源码与部署模板（不含任何本地凭据）：

```powershell
pnpm check:login-templates
pnpm check:academic
node scripts/package-schedule-service.mjs
tar -czf .cache/wust-schedule-release.tar.gz -C .cache/schedule-release-20260924-1 .
```

打包前先确认输出目录为空，避免把上一次构建的额外文件打进归档。

### 2. 服务器更新与健康检查

使用服务器部署账户校验配置并滚动重启容器：

```sh
config_dir="$HOME/.config/wust-schedule"
docker compose -p wust-schedule --project-directory "$config_dir" -f "$config_dir/compose.yaml" config --quiet
docker compose -p wust-schedule --project-directory "$config_dir" -f "$config_dir/compose.yaml" up -d --no-deps --no-build --pull never --wait wust-schedule
docker inspect services-wust-schedule --format '{{.State.Health.Status}}'
```

更新完成后核对容器健康状态为 `healthy`，并从公网验证 `https://wiki.wustacm.com` Origin 预检、二维码生成、未授权 `401` 与非法来源 `403` 响应正常。
