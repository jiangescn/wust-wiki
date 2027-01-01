# WUST Wiki 文档目录说明

`docs/` 存放项目的维护手册、功能技术说明和各栏目的资料来源核对记录。在线站点请访问 <https://wiki.wustacm.com>，项目总览与快速上手请看仓库根目录的 [README.md](../README.md)。

## 文档索引

如果是日常改文章，直接看站内的[贡献指南](https://wiki.wustacm.com/contributing)即可，不需要通读本目录。需要查特定模块的数据口径或接口实现时，可按下面分类检索：

### 维护总览

- [协作指南](../.github/CONTRIBUTING.md) · [安全与隐私](../.github/SECURITY.md) · [移动端开发](../mobile/README.md)
- [数据与代码边界](./architecture.md) · [维护计划](./roadmap.md)

- [维护速查](./maintenance-index.md)：常用命令、常见任务的修改入口与核心约定
- [维护手册与项目记录](./maintenance-handbook.md)：Web、教务后端、Android 客户端、资料归档与发布流程的完整说明
- [文档总目录](./documentation-catalog.md)：仓库内全部说明文档与归档清单索引

### 栏目数据与资料来源

- **文章与分类**：[文章目录维护说明](./article-directory.md)
- **本科专业**：[专业卡片填写指南](./major-editing-guide.md) · [专业卡片来源核对](./major-mvp-sources.md) · [官方专业资料检索记录](archive/major-research-agent.md)
- **培养方案与竞赛**：[培养方案页面与归档说明](./curricula-directory.md) · [学科竞赛目录来源与维护](./competition-catalog-sources.md)
- **导航与社区**：[武科大导航链接来源](./navigation-sources.md) · [导航“发现更多”扩充来源](./navigation-discovery-sources.md) · [俱乐部来源补充](./coder-lab-sources.md) · [校友博客简介来源](./coder-blog-sources.md)

### 功能模块与后端服务

- **校园地图与生活**：[黄家湖三维校园模型说明](./campus-model.md) · [周边去处地图与坐标来源](./nearby-map.md) · [食堂美食接口接入](./food-integration.md)
- **课表与教务服务**：[课表与成绩统一认证协议](./academic-query.md) · [学校课表正式版说明](./schedule-production.md) · [课表后端部署与运维](./schedule-deployment.md) · [扫码登录方案对比](./schedule-login-templates.md) · [课表接入可行性调研](archive/schedule-feasibility.md) · [课表渲染与缓存调研](archive/schedule-rendering-research.md)
- **视觉与收录记录**：[视觉与交互调整记录](archive/visual-refinement.md) · [Bing 收录问题排查与修复](archive/bing-quality-release-2026-12-02.md)

> [!NOTE]
> 部分技术记录与调研文档按当时的开发版本写成。如果后续代码做过调整，具体行为以当前源码和根目录配置为准。第三方组件、图标与模型的许可证说明统一见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
