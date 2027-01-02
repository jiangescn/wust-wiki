# 武科大 Wiki 安卓客户端

基于 Flutter 开发的配套 Android 客户端（包名 `com.wustacm.wiki`，当前版本 `0.7.0`）。底栏默认设为「首页、钱包、课表、校园、个人」五栏，整合了校内常用查询和离线 Wiki 阅读。

[官网下载短链](https://download.wust.club/wiki)提供 ARM64 正式包。[CNB 发行页](https://cnb.cool/wust-wiki/android/-/releases)另提供 x86_64 包。应用内更新支持四路分段下载和断点续传，优先尝试 CNB，连续三轮失败后回到 R2。预览包使用独立包名 `com.wustacm.wiki.preview`，可与正式版并存。

[版本记录](migration/release-0.7.0.md) · [旧版说明与预览记录](HISTORY.md) · [协作指南](../.github/CONTRIBUTING.md)

[跑测试](#跑测试) · [构建本地预览包](#构建本地预览包) · [Windows 模拟器](#windows-模拟器) · [找代码](#找代码)

## 功能概览

### 首页与考试倒计时

- **今日课表**：按当前日期与教学周展示当天排课、课程时间轴和下一节课提醒，配有 11 款可选表盘。点击时段可查看完整课程信息，也可一键进入周课表。
- **考试倒计时**：教务考试安排与个人手动提醒合在同一入口，支持按学期与考试类别筛选。首页考试卡片可直接在原位展开明细。
- **自定义首页**：首页和钱包点右上角铅笔后，卡片间会展开标题栏。拖动标题左侧的手柄调整板块顺序，点右侧铅笔打开设置抽屉。长按工具卡片排序，轻点可单独调色。减号隐藏项目，加号恢复。首页和钱包都能实时预览，点「完成」后保存。

### 钱包与一卡通

- **一卡通查询**：在本机学校登录有效时自动读取学号，输入 6 位一卡通密码即可查询卡余额、分账户、交易流水与分类账单（一卡通密码与教务密码独立，初始密码说明见[校方通知](https://its.wust.edu.cn/info/1191/4292.htm)）。支持本机记住密码，退出一卡通时一并清除。
- **宿舍电费**：选房后按校区、楼栋和房间匹配插座与空调电表，兼容沁湖分区。只匹配到一块电表时只展示该表。接口返回金额时直接显示余额。仅返回剩余电量时按单价（缺省采用[学校公开电价](https://www.wust.edu.cn/info/1501/404861.htm)）换算估算余额。
- **消费看板**：支持按周、月、年或自定义日期区间查看消费趋势、分类占比和单笔排行。右上角眼睛按钮可一键隐藏卡余额、电费与看板金额，铅笔按钮支持调整卡片顺序与显隐。挂失、改密、转账与充值缴费暂未接入。

### 周课表

- **周视图**：与首页共用本机课表缓存，按北京时间与核实校历换算教学周。彩色卡片显示当周课程，灰色显示非本周课程，重课时段带角标提示。左右滑动切周。在课表顶部下拉或点击周次可展开各周速览，点选不同周可连续对比。上推或再点周次即可收起，收起后再次上推才滚动课表。
- **学期与作息**　点学期文字或右上角「更多 → 切换学期」，可查看教务系统提供的其他学期。其他学期的课表只在当前会话中缓存，首页和上课提醒仍使用本学期课表。通过「更多 → 作息表」选择黄家湖或青山校区。课表菜单使用纯色背景和功能图标，融合动效保留。
- **自建与调课**：右上角「＋」可新建课程与多时段安排，教务课程详情内也可在本机补充时段。教务同步只更新学校排课，不会覆盖自建记录。
- **样式定制**：内置原版、晴海、青苔、杏桃、暮色、主题色及自选色板，长按单门课可单独修改显示名称、换行和配色。深色模式课表采用 Catppuccin Mocha 色阶。

### 教务与校内服务

- **登录与免密**：支持本机直接连接学校统一认证（SSO 与各业务 Cookie 分层维护），校外登录自动引导绑定或生成 OTP 动态码。登录成功后可登记 Android Keystore 本机通行密钥实现免密续接。同时也保留学校网页/微信扫码登录（经 Wiki 后端中转）。
- **成绩、绩点与平均分**：成绩默认筛选当前学期，自动归组重修记录并可勾选计算加权绩点，支持查看绩点分布、学期与学年统计。「课程成绩统计（平均分）」随课表刷新自动同步历史课程与任课教师，查看平均分、中位数、及格率与满绩率（统计请求使用独立通道，不转发学校凭据）。
- **培养方案与主修进度**：支持查看个人培养方案与全校方案，按账号缓存已读取的方案并在重开时后台更新。课程设置总表固定首行与课程名列，支持搜索筛选与双指缩放。主修进度集中展示已修学分、毕业要求与通识类别完成度。
- **生活与图书服务**：
  - **洗衣机**：顶部查看胖乖进行中订单，下方按「南区/北区 → 楼栋」添加常用楼栋关注（胖乖设备接口仅返回空闲机号，已确认设备中未出现在空闲列表的显示为“非空闲”）。
  - **宿舍、图书馆、通知与第二课堂**：支持沁湖一舍寝室查询（极验弹层验证）、图书馆当前借阅与即将到期查询、学校通知阅读及第二课堂学分查看。统一认证和业务会话分别管理，过期时先尝试通过 SSO 恢复。
  - **校车**：展示学校通知、线路、方向和时刻。遇到图片或空结果时提供门户入口，历史真机验证见[反馈队列](migration/archive/interface/preview-queue.md)。

### 离线 Wiki 阅读与美食数据

- 构建时将 Wiki 文章、编译后的页面组件、样式、字体和路由数据打包进 APK `assets/wiki-reader/`，打开文章按需加载，无需首次联网整包下载。
- 普通文章先显示随包排好的正文，浏览器有机会绘制后再启动 Nuxt，启用表格等交互。网页构建产物中的预取和模块预加载提示只在[安卓打包时](scripts/build-reader.py)移除。需要脚本生成首屏的目录与组件示例仍等组件就绪。打开文章时沿用页面底色，超过一秒才显示加载提示。
- 修改[首屏时序](scripts/reader-links.js)或[阅读页](lib/article_reader.dart)后，在 `mobile/` 下运行 `flutter test test/article_reader_test.dart`。安装 Edge 和 Playwright 的环境还可将 `WIKI_READER_DIR` 指向解压后的 `wiki-reader.zip` 目录，从仓库根目录运行 `node mobile/scripts/qa-offline-reader.cjs`，检查脚本延迟时的正文、按钮、首屏位置和图片重试。
- 黄家湖校区示意图、教一楼外观图等大图在首次浏览时按需下载并缓存。食堂菜单与评价（`/api/food/`）通过阅读器代理访问线上公开接口，需联网加载（见 [美食接入说明](../docs/food-integration.md)）。

### 外观、动效与设备适配

- **三套界面风格**：支持交互玻璃（`liquid_glass_widgets` + `prism_ui` 弹出菜单）、纯 Material 3 Expressive 与经典布局切换。可在「个人 → 配色与样式」独立调整主题色、底栏项目、圆角间距与转场动效。
- **高刷新率与无障碍**：接入高刷控制器自动请求设备支持的最高刷新率（vivo 设备需在系统设置中对「武科大 Wiki」开启高刷）。开启低性能模式或系统“减少动态效果”时自动简化动画并关闭实时玻璃折射。
- **平板与横屏分栏**：大屏横屏下首页支持七天课表并排预览，成绩、作息、培养方案正文与附表、一卡通账单筛选均自动切换为双栏布局，窗口收窄或字号放大时自动收回单栏。

## 跑测试

使用 Flutter 3.50.4。在 `mobile/` 下执行，完整仓库和[仅取移动端的检出](../.github/CONTRIBUTING.md#只改安卓)都可以。测试自带虚构数据和平台替身。

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test
flutter test --no-pub
flutter test --no-pub tests/surface_probe.dart tests/plan_gestures.dart
```

最后一条模拟启动、切换标签、编辑、考试展开和培养方案手势。查看 [0.7.0 回归记录](migration/release-0.7.0.md)了解测试范围。更多页面按[平板实绘](migration/archive/interface/tablet-2078.md)和[动效预览](migration/archive/interface/motion-2070.md)的字体与输出目录配置，在 `mobile/` 执行 `flutter test --no-pub tests/expressive_preview.dart`。实绘测试使用系统字体，结果随字库和当前时间变化。

## 构建本地预览包

使用完整仓库、Node.js 26.14 至 26.x、pnpm 12.26.0、Python 3.11 以上、JDK 17、Android SDK 36、Build Tools 36.0.0、NDK 28.2.13676358 和 Flutter 3.50.4。将 `ANDROID_HOME` 指向 SDK 并将 Flutter 加入 PATH。在仓库根目录执行。

```sh
pnpm install --frozen-lockfile
pnpm generate
python -I -B -X utf8 mobile/scripts/build-local-preview.py --abi both
```

生成站点会重建 `.output/public/`，先把需要保留的本地交付物存到构建目录之外。已有同一份源码生成的站点时，可用 `--site <目录>` 指定。只构建手机包时省略 `--abi both`。

[脚本](scripts/build-local-preview.py)生成导航数据、工具和离线文章，使用调试签名，检查应用 ID、签名和 APK 资源，逐项比对打包前后的离线文章，将通过检查的 APK 留在仓库的 `.cache/android-preview/`。预览包 `com.wustacm.wiki.preview` 可与正式版 `com.wustacm.wiki` 共存。请勿把预览包上传到发行渠道。

## Windows 模拟器

在 Android Studio 的 Device Manager 中创建 Android 15（API 35）、x86_64 的 AVD。先用 Android SDK 的工具检查加速，再打开模拟器。Windows 推荐使用 Windows 虚拟机监控程序平台（WHPX），启用该功能后重启。如果 Windows 本身运行在虚拟机内，还要确认宿主机已提供嵌套虚拟化。详见 [Android Emulator 加速说明](https://developer.android.com/studio/run/emulator-acceleration?hl=zh-cn)。

```powershell
& "$env:ANDROID_HOME/emulator/emulator-check.exe" accel
& "$env:ANDROID_HOME/emulator/emulator.exe" -list-avds
```

T3 设备面板需要带 `libx264` 的 FFmpeg。在设备宿主机的 PATH 中提供 `ffmpeg`，或把 `SERVE_EMU_FFMPEG` 指向其可执行文件。修改环境变量后，重新启动本机的 T3 环境服务。运行 `ffmpeg -hide_banner -encoders` 可确认编码器是否可用。

如果启动日志显示 `lavapipe` 且交互卡顿，可以关闭这台 AVD 后用 SDK 指定宿主机显卡。下面以 `Wiki_API_35` 为例，替换为本机的 AVD 名称。

```powershell
& "$env:ANDROID_HOME/emulator/emulator.exe" -avd Wiki_API_35 -gpu host -no-snapshot-load
```

从启动日志的 `Graphics Adapter` 和 `Selecting Vulkan device` 核对实际显卡。WHPX 只说明 CPU 加速可用。显卡驱动不兼容时可改回 `-gpu auto`。首次启动等到桌面可操作后再安装 APK。

在 x86_64 模拟器上安装对应架构的预览包或正式包。正式版的两个架构均可从 [CNB 发行页](https://cnb.cool/wust-wiki/android/-/releases)下载，公用短链默认提供 ARM64 包。

## 找代码

| 任务 | 入口 |
| --- | --- |
| 首页、个人、课表 | [首页](lib/home/)、[个人](lib/profile/)、[课表入口](lib/week.dart)、[课表组件](lib/timetable/)、[考试显示](lib/exams/) |
| 启动、导航与工具 | [应用启动](lib/main.dart)、[底栏和页面切换](lib/dashboard/dashboard.dart)、[入口定义](lib/navigation/)、[路由](lib/native_pages.dart)、[工具](lib/tools/) |
| 外观与布局 | [主题](lib/wiki_design.dart)、[下拉选择](lib/wiki_select.dart)、[多级菜单](lib/wiki_popup_menu.dart)、[选色](lib/rgb_picker.dart)、[编辑预览](lib/style_example.dart)、[界面布局](reference-layout.md) |
| 教务和登录 | [登录](lib/academic/login.dart)、[会话](lib/academic/session.dart)、[状态和缓存](lib/academic/)、[教务请求和解析](lib/foundation/academic/)、[接口说明](migration/api.md) |
| 成绩与绩点图表 | [成绩归组](lib/grade_results.dart)、[统计计算](lib/grade_statistics.dart)、[图表页面](lib/grade_statistics_page.dart) |
| 校园服务与洗衣 | [请求和解析](lib/foundation/campus/)、[洗衣概览与关注](lib/laundry/)、[设备操作](lib/services/device_actions.dart) |
| 校园查询和培养方案 | [查询页](lib/foundation_service_page.dart)、[各业务组件](lib/services/)、[结果模型](lib/school_service_result.dart)、[敏感字段](lib/school_service_privacy.dart)、[培养方案](lib/training_plan_view.dart) |
| 钱包和一卡通 | [连接](lib/campus_card/connection.dart)、[双表](lib/campus_card/meter_controller.dart)、[消费报表](lib/campus_card/report_controller.dart)、[明细](lib/campus_card/detail_controller.dart)、[钱包布局](lib/campus_card/wallet.dart) |
| 本机更新与发行 | [更新器](lib/app_update.dart)、[传输层](lib/update_transport.dart)、[分段下载](lib/update_download.dart)、[正式分发](migration/cnb-release.md) |

跨端改动先看[数据与代码边界](../docs/architecture.md)。正式发布使用固定证书和递增版本码，由发布工作流处理。组合移动端按 AGPL-3.0 分发，其他组件保留各自许可，参阅 [licenses](licenses/) 与[第三方声明](../docs/THIRD_PARTY_NOTICES.md)。
