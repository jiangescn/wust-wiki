# 食堂美食页面接入说明

美食推荐页路由为 `/life/food`，正文位于 `content/3.life/5.food.md`，由 `app/components/content/FoodDirectory.vue` 在浏览器端匿名拉取食堂档口、菜品、口碑排行与同学评价。静态生成阶段不预抓菜品数据，网页端也不提供发评或小程序登录入口。

## 页面布局与数据交互

- **食堂切换**：默认打开南苑食堂（稳定 ID `canteen-nanyuan` 固定排在首位，其余食堂保持接口顺序。若未返回南苑则回退至首个食堂）。
- **档口与店内菜单**：
  - 首屏按食堂请求 `/stalls/feed?canteenId=...` 展示档口卡片（宽屏双列、`<=38rem` 单列，左文右 `4:3` 封面图 `derivedCover`），支持楼层筛选、搜索及按评分/店名排序。
  - 点击具体档口后才按需请求 `/stalls/:id/dishes` 加载店内完整菜单（支持菜名搜索与单价排序），并平滑滚动至店名与筛选栏。
- **口碑排行与最新评价**：分别使用服务端 `nextCursor` 游标分页（每页 12 条）。口碑排行保持服务端综合排序，前三名以主题蓝色高亮。最新评价采用居中单列信息流（最大宽 `35rem`），支持单图、双图并排与三图主副网格。
- **评分与图片策略**：评分统一使用 `rating` / `ratingCount`（档口总次数标为“次评分”，单条评价标为“当时评分”，无评分显示灰星与“暂无评分”）。图片按场景分三级懒加载：列表卡片用 `thumbnail`、详情与评价正文用 `medium`、点击放大预览时才加载原图 `displayUrl`，无图条目不填充假图。

## 代码结构与只读代理

| 文件 | 职责 |
| --- | --- |
| `vendor/eat-in-wust/client.mjs` | 上游“吃在武科”项目的无框架匿名请求客户端快照（详见其目录 README） |
| `app/utils/food-client.ts`、`app/utils/food-api.ts` | 请求超时与单次重试封装、TypeScript 类型定义及媒体 URL 转换 |
| `server/utils/food-proxy.mjs`、`server/api/food/[...path].get.ts` | Web 端同源只读 GET 代理（固定转发至 `https://api-eat.wustacm.com/api/v1`） |
| [ArticleReader.java](../mobile/android/app/src/main/java/com/wustacm/wiki/ArticleReader.java)、[FoodReaderProxy.java](../mobile/android/app/src/main/java/com/wustacm/wiki/FoodReaderProxy.java) | Android 离线阅读器的 `/api/food/` 原生网络转发适配 |

### 超时恢复与安全限制

1. **前端重试边界**：`food-client.ts` 单次请求超时设为 15 秒。遇到网络中断、响应体读取超时或 HTTP `502/503/504` 时延迟 `700ms` 自动重试一次，遇到 `404` 或业务错误不重试。切换筛选用递增序号丢弃过期响应，离开页面立即取消在途请求。断网恢复时自动重载失败视图。
2. **Web 同源代理**：由于上游接口未返回跨域 `Access-Control-Allow-Origin` 头，浏览器默认通过同源 `/api/food/*` 访问。`food-proxy.mjs` 严格白名单校验公开 GET 路径与查询参数，不转发 Cookie 或 `Authorization`，并对媒体响应保持 `Cache-Control: private, no-store`。
   - **部署注意**：仅托管 `.output/public` 静态目录不会自动带上 Nitro 代理，线上需通过反向代理/Serverless 将 `/api/food/*` 映射至上游 `/api/v1/*`，或在上游开放 CORS 后通过 `NUXT_PUBLIC_FOOD_API_BASE` 重新构建静态站。
3. **Android 离线阅读器适配**：APK 内置文章运行在 `https://appassets.androidplatform.net` 虚拟域下。`FoodReaderProxy.java` 拦截 `/api/food/` 请求并直接以匿名流式 GET 转发至 `https://wiki.wustacm.com/api/food/`（连接超时 5 秒、JSON 读取 10 秒、图片读取 20 秒，禁止携带 Cookie 与跟随重定向），无需在 Flutter 侧另写一套重复 UI。

## 本地联调与测试

`pnpm dev` 与 `pnpm preview:static` 均已挂载同一套本地美食代理模块。修改相关代码后可执行：

```powershell
# 单元测试：客户端重试恢复、代理路径白名单与流中断处理
node --test scripts/food-client.test.mjs scripts/food-proxy.test.mjs scripts/food-preview.test.mjs

# 静态检查与生成
pnpm check:content
pnpm typecheck
pnpm generate

# 浏览器交互回归（需本地 Playwright + Edge，先启动预览服务）
$env:WIKI_QA_URL = 'http://127.0.0.1:4178'
node scripts/qa-food.cjs
```

若修改了 Android 端 `FoodReaderProxy.java`，可使用 JDK 17 编译运行 `mobile/tests/FoodReaderProxyTest.java` 校验路径白名单、分页参数编码与断网错误处理，随后重新打包阅读器资源。
