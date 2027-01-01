# WUST Wiki 协作与开发指引

武科大 Wiki 是武汉科技大学的非官方校园指南。仓库里有网站、教务服务和安卓客户端。先看 `git status`，保留工作区里已有的改动，再按[维护速查](docs/maintenance-index.md)找要改的文件。功能分工见[项目架构](docs/architecture.md)，版本沿革见[安卓历史记录](mobile/HISTORY.md)。

用中文沟通。默认在本地完成开发和验证。推送源码、单独部署和发布正式版都要得到用户明确授权，授权只适用于约定的范围。交付时说清改了什么、在哪里看、试过哪些操作，还有哪些没测。涉及移植时，说明哪些直接复用、哪些做了适配、哪些自行实现。

## 写文章

**新写或改写 Wiki 正文前，先读[正文组件示例](content/blog-components.md)。** 在站内打开 `/blog-components` 或 `/previews/example`，切换“组件”和“语法”对照看。按读者查找信息的方式安排内容，尽量用现有组件改善排版。

### 怎样选组件

以新生报到指南为例，先把报到时间、地点和必带材料放在开头。接下来按读者的需要分组。

- **不同人走不同流程**。用 `::blog-tab` 分开校区或办理对象。各组都要做的事写在标签页外，免得读者来回切换。参照[入学办理](content/1.campus/4.enrollment.md)里的党团关系转接。
- **按时间办事**。日程用 `::blog-timeline`，普通操作步骤用有序列表。分支较多时可以用 Mermaid 画流程图。
- **容易漏看的事项**。用 `::blog-alert` 提醒截止时间、办理条件或安全风险。套餐细则、排障步骤等补充材料可放进 `::blog-folding`。重要限制要让人一眼看到。
- **找入口、查资料**。办事链接用 `::blog-link-card`，几组并列信息可用 `::blog-card-list`，需要逐项比较时用表格。参照[学籍管理](content/2.study/5.status.md)和[住宿生活](content/1.campus/3.accommodation.md)。
- **看图认路**。地图和截图用 `::blog-pic`，写清图中位置和操作要点，补上 `alt`。本地图片按主题放进 `public/images/`，正文从 `/images/` 引用。

示例页给博客组件设置了简写。普通文章要加 `blog-` 前缀，例如把 `::tab` 写成 `::blog-tab`。保留示例里的参数、插槽和嵌套缩进。站内专用组件沿用原名，例如 `::dormitory-lookup`。下面是普通文章的标签页写法。

```mdc
::blog-tab{:tabs='["黄家湖校区", "青山校区"]'}
#tab1
黄家湖校区的办理地点和时段。

#tab2
青山校区的办理地点和时段。
::
```

### 核实资料，再加入目录

- 写清适用校区、年级和时间。学籍、收费、培养要求优先引用学校或学院的通知，在相关段落旁附原文链接和日期。个人经验注明时间和地点。查不到的资料留空或标“待核实”。群聊只摘录能核实的内容，联系方式须经同意方可公开。
- 新文章从[模板](docs/templates/article.md)起稿，正文从二级标题开始。文件名的数字前缀不进入网址。按[目录说明](docs/article-directory.md)把路由加到 `app/data/article-categories.ts` 对应分组。首页快捷入口另由 `app/data/wiki.ts` 管理，保留已有入口和路径，除非用户要求调整。
- 草稿用 `status: draft`，页面仍可直接访问，不要放入私密资料。核实后改为 `status: published`，`updated` 填实际修改日期。设置 `indexable: false` 的文章不进首页“最近更新”。
- 运行 `pnpm check:content`，再用 `pnpm dev` 打开实际文章。检查手机和桌面的排版、深浅色、图注和长表格，点开各个标签页与折叠块。GitHub 的 Markdown 预览看不到这些组件的实际效果。

## 改网站和教务服务

先找已有组件、样式和数据结构。复用前核对[第三方来源与许可](docs/THIRD_PARTY_NOTICES.md)，保留作者和出处。参考站是西邮 Wiki。引用外校名单时标明来源，不能当作武科大资料。

- **正文渲染**。普通文章和示例页共用 `app/utils/blog-prose.ts`。保留 `.blog-components .article.md-tech` 容器、`:prose="false"`、段落与标题插槽和行内代码桥接。样式限定在 `:where(.blog-components)`，以免覆盖组件自身的排版。
- **上游组件**。博客组件改 `app/clarity/`，西邮组件改 `app/xupt/`。部分样式和插件直接从 `vendor/` 加载。先查[博客移植说明](vendor/blog-v3/README.md)和[西邮移植说明](vendor/xupt-wiki/README.md)，改动后同步相应迁移清单。俱乐部沿用原版卡片，校友博客沿用 FeedCard。
- **导航和动效**。左侧目录保留递归的 `exact: true`，确保只高亮当前页。右侧长目录只用一层滚动容器。动效要兼容系统的“减少动态效果”设置。
- **专题资料**。改专业列表先查[填写指南](docs/major-editing-guide.md)和[来源记录](docs/major-mvp-sources.md)，区分学院办公地和上课地点。培养方案按[归档说明](docs/curricula-directory.md)处理。公开仓库用 `pnpm check:curricula:public`，有本地采集归档时再用 `pnpm check:curricula`。

Node.js 和 pnpm 版本以 `package.json` 为准。首次安装用 `pnpm install --frozen-lockfile`。改页面、组件或共享数据后，依次运行 `pnpm check`、`pnpm typecheck`、`pnpm generate` 和 `pnpm check:site`。改教务或课表时补跑 `pnpm check:academic`、`pnpm check:schedule`。仅改维护文档时运行 `node --test scripts/documentation.test.mjs` 即可。

生成站点前先检查 `dist` 的指向。若它联接到 `.output/public`，先备份 `dist/android` 中的交付物，或另选构建目录。不要手改生成文件、依赖目录或 APK。需要同时预览和构建时，用 `node scripts/dev-preview.mjs` 隔离预览缓存。

界面改动要实际操作。检查直接访问、站内跳转、前进后退、390 像素窄屏和桌面布局，留意整页横向溢出和控制台报错。改共享渲染逻辑时，复查普通文章、组件示例和受影响的 Coder 页面。浏览器脚本及专项检查见[验证矩阵](docs/maintenance-handbook.md#111-按改动选择检查)。

## 改安卓客户端

按[移动端说明](mobile/README.md)在相应功能目录里改代码和测试。学校业务在 `mobile/lib/foundation/`，设备状态和缓存见 `mobile/lib/academic/`，钱包与一卡通在 `mobile/lib/campus_card/`。接口细节对照[接口总册](mobile/migration/api.md)和当前 Dart 实现。

- 统一认证和各业务会话分开维护。统一认证过期后才用已保存的密码续登。密码错误、账号锁定或密码过期时立即停试，清除已拒绝的密码，等用户更新后再试。临时登录失败连同首次请求最多尝试五次。
- 退出或切换账号后，旧缓存和迟到的请求都不能恢复上一人的数据。重试保留普通筛选项，密码和验证码由用户重新填写。课程统计服务不得接收学校凭据。
- 在 `mobile/` 下运行 `flutter analyze --no-pub --no-fatal-infos lib test` 和 `flutter test --no-pub`。区分模拟数据、模拟器和真机结果。报告登录成功率时写明环境、样本量和学校业务码，不能只看 HTTP 状态。
- 改文章、导航或工具后，先生成最新站点，再按[本地预览步骤](mobile/README.md#构建本地预览包)重建随包资源，核对 `mobile/assets/native.json` 和离线阅读效果。网站上线后，已安装的客户端仍使用随包正文。

## 提交与推送

从最新 `main` 建主题分支，一次提交只解决一类问题。批量移文件和改业务逻辑分开提交。提交前查看 `git status`、`git diff --cached`，运行 `git diff --cached --check`。按[隐私说明](.github/SECURITY.md)处理截图和样本。凭据、签名文件、个人数据、临时脚本和构建缓存不得入库。日志和回复里也不要贴出密钥或真实账号资料。

标题用半角冒号和空格分隔类型与中文简述，例如 `fix: 修复课表时间`、`perf(reader): 加快文章首屏显示`。范围可省，破坏性变更在冒号前加 `!`。支持 `feat`、`fix`、`perf`、`refactor`、`docs`、`chore`、`ci`、`test`、`build`、`style`、`revert`。

推送前运行 `node scripts/check-commits.mjs origin/main..HEAD`。改模块依赖时补跑 `python -I -B scripts/check_coupling.py --compare origin/main`。按[协作指南](.github/CONTRIBUTING.md)向 `main` 提交 PR，说明影响范围、实测结果和哪些情况还没测。界面改动附脱敏截图，数据格式或升级流程有变化时写清兼容和回退办法。核对 [Quality](.github/workflows/quality.yml) 的提交标题、站点与离线阅读器、Flutter 三项检查。标题检查跳过合并提交，手动运行 Quality 时也会跳过。

用户说“可以推送了”，只推送本次约定的源码，核对远端提交和检查结果，并说明还有哪些改动留在本地。Vercel 会按[过滤脚本](scripts/vercel-ignore.sh)判断是否构建网站。仅改 `mobile/`、`docs/`、`.github/`、根目录 `README.md` 或 `AGENTS.md` 时通常跳过。改了 `content/` 或网站代码时核对部署结果。修改仓库保护规则和改写公开历史需另行授权。

**改写历史前**，确认范围和远端旧 SHA，备份并验证完整历史，另存未提交和未跟踪文件。整理旧标题时默认只动最近正式版标签之后的提交。逐条核对文件树、作者、提交者、两种时间及各自时区，保留新旧 SHA 对照。提前说明签名和协作者同步会受影响。只用绑定预期旧 SHA 的 `--force-with-lease` 更新指定分支。远端有新提交时先停下核对。推送后复查分支和发行标签。

## 交付安卓安装包

**预览版只在本地交付。** 生成站点后，在仓库根目录运行 `python -I -B -X utf8 mobile/scripts/build-local-preview.py --abi both`。预览版包名为 `com.wustacm.wiki.preview`，不接收正式更新。用户要求装到手机时，默认安装预览版。先核对设备、架构、包名、签名和版本码，保留数据覆盖安装，再回读版本。未经授权不卸载、不清数据、不替换正式版。

**正式发布须经用户明确授权。** 按[安卓分发手册](mobile/migration/cnb-release.md)操作，普通源码推送不会发布 APK。

1. 沿用正式包名 `com.wustacm.wiki` 和原签名。更新 `mobile/pubspec.yaml` 的版本名和构建号，保证版本码递增。填写 `mobile/release-notes.txt`，完成回归与必要的真机验收。
2. 先核对远端源码和检查结果，再推送匹配的 `android-vX.Y.Z` 标签。[发布工作流](.github/workflows/android-release.yml)会签名并发布 ARM64、x86_64 两份 APK 和 R2 更新清单。手动运行该工作流只生成构建产物。
3. 用 [verify-r2.py](mobile/scripts/verify-r2.py) 回读清单和两份安装包，核对包名、架构、版本码、签名和 SHA-256。通过后，在发布电脑上用 [publish-cnb.py](mobile/scripts/publish-cnb.py) 把同一批文件同步到 CNB 的 `wust-wiki/android`。匿名验证下载和续传后，再切换官网短链。
4. 确认 `download.wust.club` 的 `/wiki` 和 `/wiki/` 均以 302 跳转到 CNB 的稳定 ARM64 地址，复核整包摘要和分段响应。保留 R2 的同源 `latest.json` 和备用包。在 `mobile/` 下运行 `flutter test --no-pub tests/update_cnb_live.dart`，验证两个架构的下载、断点续传和 CNB 连续三轮失败后切换到 R2 的流程。归档源码、安装包、清单、校验值和验证记录。中途失败时说明哪些步骤已经生效。

只改线上更新说明时，修改 `mobile/release-notes.txt`，核实版本一致，获授权后从含新文案的提交运行 [Android update notes](.github/workflows/android-update-notes.yml)，回读 R2 清单。CNB 发行页和网站更新日志另行维护。
