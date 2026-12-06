# 学校课表后端

20260924-1 新增 `/api/academic`，复用扫码后最多保留24小时的学校会话，同时查询课表和成绩。沿用现有域名和服务器；旧 `/api/login-template` 兼容保留。新接口及会话规则详见 [教务查询说明](./academic-query.md)。

Wiki 正式域名：**https://wiki.wustacm.com**，保持现有 Nuxt/Docus 静态部署与页面外壳。
教务后端位于 **https://schedule.wiki.jianges.com**，提供 `/api/academic` 和 `/api/course-grade-stats`。Wiki 页面由 Vercel 托管。

## Wiki 调用

`nuxt.config.ts` 的 `public.scheduleApiBase` 默认指向上述后端；可通过 `NUXT_PUBLIC_SCHEDULE_API_BASE` 覆盖。静态构建时确定该值，修改后必须重新生成并发布 Wiki。`pnpm dev:login` / `pnpm dev:login:lan` 仍使用本地实验接口。

`content/2.study/2.curriculum.md` 通过 `::schedule-curriculum` 嵌入查询入口，由 `AcademicSchedule.vue` 和 `SchoolAcademicQuery.vue` 展示学校微信扫码与课表。`?schedule=sample` 显示虚构样例。课表、成绩与「我的课程」共用学校会话，由正式后端加密保存。浏览器另保留七天课表缓存，可通过「清除本机课表」删除。`app/pages/previews/schedule-login.vue` 保留三种方式的本地测试。Wiki 从 GitHub `main` 发布到 Vercel。

后端精确允许 `Origin: https://wiki.wustacm.com`，支持 POST 的 CORS 预检及 `Content-Type, Authorization`。不使用第三方 Cookie：Wiki 与后端属于不同主域名，单纯放开 CORS 无法保证第三方 Cookie 可用。

## 旧接口兼容

以下仅描述旧 `/api/login-template`；正式页面使用新 `/api/academic`，详见上方链接。旧接口 JSON 请求如下：

| 动作 | 请求体 | 用途 |
| --- | --- | --- |
| inspect | `{"action":"inspect"}` | 首次取得 `sessionToken`、登录方式和状态 |
| start | `{"action":"start","provider":"wust"}` | 创建学校微信二维码 |
| poll | `{"action":"poll"}` | 首次立即检查，之后按约 3.1 秒起始间隔串行查询，成功时返回 `result` |
| clear | `{"action":"clear"}` | 取消并销毁当前会话 |

首次请求后，将返回的 `sessionToken` 通过 `Authorization: Bearer <sessionToken>` 带回。使用 `credentials: 'omit'`，不要存入 URL、localStorage、日志或静态文件。它只是本服务随机生成、绑定来源且有效期十分钟的会话标识，**不是学校 Cookie、票据或密码**。401 表示会话失效，应清除标识后重新开始。不同页面会话隔离；清除后旧标识失效。

学校认证材料只保存在服务端内存中，成功、失败、取消或到期后清除。结果最多暂存五分钟。服务重启会中断当前扫码。每 IP 每分钟最多 6 次新二维码、180 次 API 请求，同时最多 20 个临时会话；这些是保护限制，不是并发压测结果。

## 部署与维护

- 教务容器 `services-wust-schedule` 运行在 AlmaLinux，Compose 项目为 `wust-schedule`。容器以 `node` 用户运行，内存上限 256 MB，仅在宿主机监听 `127.0.0.1:18318`。
- 2026-12-06 的课程统计镜像为 `local/wust-schedule:course-stats-b64683fc2f10`。部署账户通过 `~/.config/wust-schedule/compose.yaml` 管理容器。该链接指向本次发布的 Compose 配置。同目录的 `compose-before-b64683fc2f10.yaml` 可用于回退。
- `wust-schedule-session-data` 和 `wust-schedule-session-key` 保存加密会话数据库和密钥。重建容器时继续挂载这两个卷。课程统计配置文件 `~/.config/wust-schedule/course-grade-stats.json` 权限为 `0600`，在容器中挂载为只读。
- 使用 `COURSE_GRADE_STATS_RATE_LIMIT=off` 暂停课程统计接口的 IP 限流。删除该变量并重建容器即可恢复每来源地址每分钟 60 次的默认额度。极验、学校登录校验与原教务接口的限制独立生效。
- 公网 OpenResty 通过 FRP 转发到 AlmaLinux 的 `services-web-gateway-panel`。内层域名配置位于 `/srv/data/web-gateway/conf.d/schedule.wiki.jianges.com.conf`，请求体上限为 8 KiB。`server/schedule-service.mjs` 对原教务接口单独限制为 2 KiB。
- 公网证书续期保留现有 `wust-schedule-cert-renew.timer`，证书和 ACME 验证目录位于 `/opt/1panel/www/sites/schedule.wiki.jianges.com/`。

本地打包收录后端代码和部署模板。运行时凭据由服务器提供。

```powershell
pnpm check:login-templates
pnpm check:academic
node scripts/package-schedule-service.mjs
tar -czf .cache/wust-schedule-20260924-1.tar.gz -C .cache/schedule-release-20260924-1 .
```

使用部署账户验证配置并更新容器。

```sh
config_dir="$HOME/.config/wust-schedule"
docker compose -p wust-schedule --project-directory "$config_dir" -f "$config_dir/compose.yaml" config --quiet
docker compose -p wust-schedule --project-directory "$config_dir" -f "$config_dir/compose.yaml" up -d --no-deps --no-build --pull never --wait wust-schedule
docker inspect services-wust-schedule --format '{{.State.Health.Status}}'
```

## 验证边界

2026-12-06：正式课程统计接口通过公网课程目录、挑战 iframe、CORS 和未授权请求检查。教务接口已实际创建学校二维码。隔离容器重建后，两次均从挂载文件读取凭据并完成真实课程查询。正式容器继续使用原教务会话卷。

2026-09-24：`20260924-1` 容器健康，正式 `/api/academic` 的 HTTPS、CORS、二维码创建、等待轮询、退出撤销与拒绝未授权请求均通过。16 项教务测试、30 项课表测试和 107 条路由静态生成通过。服务器扫码确认后的真实成绩读取尚未再次验证；本地真实数据核对已通过。

2026-09-23：16 项自动测试、类型检查、Wiki 静态生成通过；公网上以 Wiki Origin 验证 OPTIONS、inspect、二维码创建、轮询、隔离、清除均通过，不使用 Cookie。错误域名返回 403，原独立页面返回 404，根路径仅返回服务状态 JSON。HTTPS、自动续期演练与原有宿舍站点响应通过。

学校完整课表读取此前已在本地真实扫码验证。服务器上此前一次用户确认未观察到最终课程结果，不能写成已验证；当前后端已确认二维码和等待轮询可用。正式 Wiki 的浏览器端验收需在其下次构建发布后完成。
