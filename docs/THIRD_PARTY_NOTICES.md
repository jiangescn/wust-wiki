# 第三方来源

## 独立一卡通查询与验证码

`mobile/lib/campus_card/` 为独立业务实现，协议参考用户提供的一卡通接口文档与 [WUSTFoundation e7c7cce](https://github.com/xiaoka520/WUSTFoundation/tree/e7c7ccef2ac64e27579c840595f3352aec943f13/Sources/WUSTFoundation/CampusCard)。没有复制其 Swift 密码原语或原 `foundation/` 查询代码；现有学校身份与安全存储通过边界适配接入。

验证码直接分发 [ddddocr](https://github.com/sml2h3/ddddocr) 提交 `db75d4ac99166d81f0bf0b94554f9c44c069e6f5` 的默认 `common_old.onnx` 模型和对应字符表，本地资源名为 `assets/campus-card/common.onnx`。MIT 许可保存在 [模型许可](../assets/campus-card/LICENSE-ddddocr.txt)，精确摘要、模型来源、字符表和验证状态见 [manifest](../assets/campus-card/manifest.json)。图片预处理与CTC解码为跨平台必要适配，采用该版本的输入合同；不承诺上游通用模型对学校验证码的未经测量准确率。

安卓使用 [Microsoft ONNX Runtime 1.23.2](../mobile/licenses/onnxruntime-LICENSE.txt) 和 [Bouncy Castle 1.83](../mobile/licenses/BouncyCastle-LICENSE.html)。模型、字符表及其许可随包分发，接入范围见[安卓发布说明](../mobile/migration/archive/releases/release-0.6.35.md)。

## 正文组件：blog-v3

来源：https://github.com/L33Z22L11/blog-v3

核查版本：`f6ea97d745517feb52f0c100e89acb36f0adc12f`。

`LinkCard.vue`、`WikiCallout.vue`、`Folding.vue` 分别改编自上游 `LinkCard.vue`、`Alert.vue`、`Folding.vue`。
移除了博客专属配置、工具与状态管理依赖，改用 NuxtLink、Nuxt UI 图标和当前主题配色，样式位于 `app/app.css`。
这三个历史适配组件仍保留；本次完整原版迁移另见下节。下列 MIT 许可适用于代码。

MIT License

Copyright (c) 2024 Zhilu

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## blog-v3 原版示例组件

`vendor/blog-v3/components/` 保存同一提交全部 27 个正文组件的原始快照，`app/clarity/` 为运行副本，另含 BlogHeader、图片工具、按钮和灯箱依赖；原许可证见 `vendor/blog-v3/LICENSE`。运行副本中 25 个正文组件与上游逐字节一致，FeedCard/FeedGroup 调整类型导入路径，FeedCard 另允许省略未知日期；其他必要适配详见 `vendor/blog-v3/README.md`。

组合函数、工具、Tippy 插件、Markdown 插件、Shiki 配置及相关 SCSS 也取自该提交。`patches/plain-shiki.patch` 直接沿用上游补丁。样式只引入所需的变量与运行规则，不引入原站全局布局重置。

`vendor/blog-v3/example.md` 是上游 `content/previews/example.md` 的原始快照，页面自身声明通过 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/deed.zh-hans) 贡献至公共领域。`content/blog-components.md` 保留其正文，仅替换页面元数据并补充友链组件实例。此声明不适用于作者其他文章。

`public/fonts/AlimamaFangYuanTi.woff2` 为上游提供的阿里妈妈方圆体子集，字体权利归原作者，来源链接保留在示例正文。远程图片、音色和视频仍由对应站点提供，不被视为 MIT 代码素材。

## 栏目与首页入口：西邮 Wiki

来源：https://github.com/xupt-wiki/xupt-wiki

参考版本：`f1ba156d8f91374422921df51a9bc26703c298ab`。

保留 `docs/index.md` 的入口顺序、标题和简短描述，并按 WUST 修改学校名称；导航参考 `docs/.vitepress/config.mts`。
Coder 目录使用同一参考版本的 `docs/.vitepress/data/labs.json`（20 项）和 `blog.json`（35 项）作为明确标注的西邮参考数据，保留原始事实字段与来源，不代表 WUST 的实验室或校友。未迁入校徽。
Coder 已由自行实现替换为原版迁移：`vendor/xupt-wiki/` 保存上游 12 个组件和工具、页面、数据、样式快照，`app/xupt/` 为运行副本。保留原组件全部动画 style 块，仅调整导入、Nuxt 生命周期与相对链接，详见该目录 README 和迁移清单。VitePress `2.0.0-alpha.19` 的 VPBadge 与主题变量一并复用，MIT 许可见 `vendor/xupt-wiki/vitepress/LICENSE`。参考目录数据沿用上游内容的 CC BY-NC-SA 4.0 署名与共享说明；头像由上游使用的 GitHub 代理和 QQ 服务加载，权利归各自权利人。静态图标来自 Iconify 的 Remix Icon 和 Phosphor 集合，保留安装包所附许可。
对参考首页的文字保留 [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) 署名及相同方式共享说明；上游代码许可证另见 `vendor/licenses/xupt-wiki-MIT.txt`。

## CO 导航：xupt-nav

来源：https://github.com/xupt-wiki/xupt-nav

参考版本：`22c863940ce888ae744929b8aaa205ff6c280f19`，上游页面署名 `2026 纸鹿`。

武科大导航复用 CO 导航的自动多栏布局、圆角分类卡片、紧凑图标链接与小字说明结构；在 Vue 渲染、Wiki 样式作用域及主题边界进行必要适配，导航数据改为武科大入口。原 `asset/index.css`、`asset/nav.js`、`index.html`、`README.md` 及 `LICENSE` 的精确快照、SHA-256 和迁移说明保存在 `vendor/xupt-nav/`；上游 README 重命名为 `upstream-README.md`。

上游按 **GPL-3.0** 授权，完整许可文本见 [`vendor/xupt-nav/LICENSE`](../vendor/xupt-nav/LICENSE)。相关原代码及改编保留 GPL-3.0 的来源与许可声明，不归入本文件其他章节的 MIT 许可。上游的统计、群聊/联系入口、弹窗数据和西邮专属链接只保留于来源快照，不作为武科大页面运行内容；链接目标及第三方素材仍由各自权利人管理。

## 导航图标：Lucide

导航页图标使用已安装的 Iconify Lucide 集合（Lucide Contributors，ISC），来源 [Iconify Lucide](https://icon-sets.iconify.design/lucide/)。按导航数据中的图标名本地打包，完整声明保留在 `@iconify-json/lucide` 包内；不把图标许可与 CO 导航的 GPL-3.0 混同。

## 文档框架：Docus

来源：https://github.com/nuxt-content/docus ，使用版本 5.13.0。

通过 Nuxt layer 使用其文档布局、内容导航和搜索。`patches/docus@5.13.0.patch` 是类型兼容补丁，许可证见 `vendor/licenses/docus-MIT.txt`。

## 安卓液态玻璃与按压动效

- 培养方案阅读器直接使用 Flutter 团队的 [two_dimensional_scrollables 0.5.6](https://pub.dev/packages/two_dimensional_scrollables/versions/0.5.6) 的 `TableView` 实现懒加载、双向滚动、冻结首行与课程名列。合并表头处理、筛选、详情和正文切换位于 `mobile/lib/training_plan.dart` 与 `mobile/lib/training_plan_view.dart`。保留 [BSD-3-Clause 许可](../mobile/licenses/two_dimensional_scrollables-LICENSE)。
- 直接依赖 [liquid_glass_widgets 1.33.0](https://pub.dev/packages/liquid_glass_widgets/versions/1.33.0)。MIT 许可与内置引擎、着色器的分项声明见 [组件许可](../mobile/licenses/liquid_glass_widgets-LICENSE)、[上游第三方声明](../mobile/licenses/liquid_glass_widgets-THIRD_PARTY_NOTICES)与[引擎来源](../mobile/licenses/liquid_glass_renderer-ATTRIBUTION.md)。其中 progressive_blur.frag 使用 Flutter Authors 的 BSD 风格许可。
- [Motor 2.0.0](https://pub.dev/packages/motor/versions/2.0.0)、[fixed_ticker 0.2.1](https://pub.dev/packages/fixed_ticker/versions/0.2.1) 和 [cupertino_icons 1.0.8](https://pub.dev/packages/cupertino_icons/versions/1.0.8) 的 MIT 许可保存在 `mobile/licenses/`。
- 课表菜单依赖 [prism_ui 0.2.0](https://pub.dev/packages/prism_ui/versions/0.2.0)。[弹出菜单运行副本](../mobile/lib/third_party/prism_popup.dart) 源自 [popup.dart](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/popup.dart)，使用 GPL-3.0。沿用原版水滴合并轮廓、弹簧、来源图像交接、拖动选择与收回路径。将常驻毛玻璃调整为交互时的清透折射，适配 Material 主题、辅助功能、手势中断和中文菜单宽度。按钮装配参照 [FlClash 的工具栏菜单](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/ui/scaffold/scaffold_actions.dart#L256)。详见[来源说明](../mobile/licenses/prism_ui-NOTICE)。
- [prism_ui 的 navigation_dock.dart](https://github.com/chen08209/prism_ui/blob/9e728349ffc6c33b910be5fe602f8060d8cdc590/lib/navigation_dock.dart) 按 GPL-3.0 复用按压、指针悬停、阻尼拉伸及绘制变换。运行副本见 [prism_elastic_press.dart](../mobile/lib/third_party/prism_elastic_press.dart)，适配过程见[来源声明](../mobile/licenses/prism_ui-NOTICE)，许可全文见 [GPL-3.0](../mobile/licenses/GPL-3.0.txt)。
- [FlClash 的首页](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/pages/home.dart) 供参考悬浮导航、内容避让和动效分级。首页编辑按 GPL-3.0 复用 [dashboard/edit.dart](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/views/dashboard/edit.dart) 的 DashboardEditSway 和 DashboardEditLift 缩放部分。运行副本见 [flclash_dashboard_edit.dart](../mobile/lib/third_party/flclash_dashboard_edit.dart)，[改动声明](../mobile/licenses/FlClash-NOTICE)与 [GPL-3.0 许可](../mobile/licenses/GPL-3.0.txt)同步随包分发。版本、适配与验证见[自定义首页记录](../mobile/migration/archive/interface/touch-home.md)。

## 安卓高刷新率控制器：Wenku8 Flutter

直接复用 [mikufoxxx/Wenku8_Flutter](https://github.com/mikufoxxx/Wenku8_Flutter) 提交 `ebcd7f1891b54a92fc045c372974d70ec829f10a` 的 `HighRefreshRateController.kt` 和 `RefreshRatePolicy.kt`。运行副本位于 `mobile/android/app/src/main/kotlin/com/wustacm/wiki/`，仅适配包名并为 Java 启动入口提供构造重载。原始快照见 `vendor/wenku8-high-refresh/`；上游许可和声明保留于 `mobile/licenses/Wenku8-LICENSE`、`Wenku8-NOTICE`，组合分发使用 GPL-3.0。生命周期装配、测试和记录由本项目补充。

## 安卓教务与校园服务：WUSTFoundation

来源：https://github.com/xiaoka520/WUSTFoundation ，固定提交 `f421a1e3d4da364cdf773b1bd54433e2630dd10b`。
本机通行密钥增量适配自同仓库 `9d5451f78102276c9083bb819e7a881d0d0982e3` 的登录、登记与本机认证器协议，沿用 AGPL-3.0，细节见 `mobile/migration/school-passkey.md`。
移动端按其认证协议、教务解析和校园服务行为移植为 Dart；Android 图像、二维码、加密及 WebView 为必要适配。0.6.0 不再打包 Swift 执行程序与运行库。原始 Swift 源码可查阅 [WUSTFoundation 上游固定提交](https://github.com/xiaoka520/WUSTFoundation/tree/f421a1e3d4da364cdf773b1bd54433e2630dd10b/Sources)，Dart 移植源码位于 `mobile/lib/foundation/`。
该模块采用 AGPL-3.0，许可全文见 `mobile/licenses/AGPL-3.0.txt`；历史 Swift 快照、旧版 ML Kit 等来源和许可见 `mobile/licenses/WUSTFoundation-NOTICE.md`。完整对应源码与本地 APK 一并交付。此新增模块的许可不更改网站文章和其他第三方素材各自的许可。

## 周边去处地图

地图渲染直接使用 [MapLibre GL JS](https://github.com/maplibre/maplibre-gl-js) 6.11.2（BSD-3-Clause）；完整包内许可及所含代码声明保存在 [`vendor/licenses/maplibre-gl-LICENSE.txt`](../vendor/licenses/maplibre-gl-LICENSE.txt)。未复制或改写 SDK 源码。

底图使用 [OpenFreeMap](https://openfreemap.org/) 公共服务；地图保留服务样式提供的 OpenFreeMap、OpenMapTiles 和 OpenStreetMap 署名及链接。OpenStreetMap 数据使用 ODbL，见 [版权说明](https://www.openstreetmap.org/copyright)；校区和部分地点坐标同样来自 OpenStreetMap，所用节点及区域参考数据见 `docs/nearby-osm-points.json`。其余地点参考坐标来自 [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing)，结构化数据按 CC0 提供；逐项来源及精度边界见 [`docs/nearby-map.md`](nearby-map.md)。页面布局、列表筛选、校区标记外观与 Vue 生命周期适配为本项目自行实现。

## 三维校园

模型显示直接使用 [Three.js](https://github.com/mrdoob/three.js) 0.187.0 及其 GLTFLoader、OrbitControls 和 RoomEnvironment（MIT），完整许可见 [`vendor/licenses/three-MIT.txt`](../vendor/licenses/three-MIT.txt)。Vue 生命周期、Wiki 页面装配与交互按钮为本项目实现。校园模型来自用户的校园建模项目，版本与导出边界见 [`docs/campus-model.md`](campus-model.md)。模型素材不因渲染库的 MIT 许可而自动获得相同许可。
