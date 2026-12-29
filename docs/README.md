# WUST Wiki

武汉科技大学的非官方校园指南。在线版：<https://wiki.wustacm.com>

## 前言

读大学的这几年，会遇到很多没有人系统讲过的问题：报到当天到底要带哪些材料，宿舍是几人间、晚上几点断网，这门课值不值得选、那位老师给分如何，转专业要提前多久准备，培养方案在哪个网站挂着，找实习该从哪一步开始。

这些问题的答案其实都存在，只是存在得很散。它在学院官网一条没人转发的通知里，在群里刷过去的一段消息里，在某位同学毕业前随手整理的文档里，更多的时候，在一个恰好在场、又恰好愿意讲的人脑子里。要找到它，往往得先知道该问谁；而要问对人，本身就需要一点运气。

难的不是问一次，而是同一个问题每年都要被重新问一遍。每年都有人重新摸索一遍报到流程，重新打听一遍哪门课好过，重新在群里请求一份培养方案。前面的人摸索完就走了，带走的还有那些好不容易才攒起来的经验；后面的人不知道有人走过，只能从头再走。

我们想做的是把这些能公开、能核对的东西固定下来：办事入口写清材料和步骤，地点写清校区和位置，经验写清时间和适用条件。能附上学校或学院的通知、原文件就附上。这样至少下一次有人问起时，有个地方可以先看一看，而不是只能等一个恰好知道的人出现。

这份指南还远远没有写完。有些页面只有标题，有些资料暂时只找到往年版本，有些说法只是一位同学在某一个校区的经历。所以看的时候请留意年份和适用校区，尤其是入学安排、培养方案、收费标准这些内容，最终以学校和学院当期发布的通知为准。如果发现哪条已经过时，或者和你遇到的情况不一样，那很正常，也正因如此才需要有人不断改它。

前人走过的弯路，后人不必再走一遍。这个项目存在的理由就这一句。

## 这里有什么

- **入学与校园**：报到流程、军训、住宿、防诈骗、常用校园应用。
- **学习**：本科专业、课表与成绩查询、培养方案、竞赛与证书、兴趣小组。
- **生活**：食堂与校内店铺、快递、校园周边、兴趣群。
- **[武科大导航](https://wiki.wustacm.com/navigation)**：把常去的校内外入口收在一页。
- **[武科大俱乐部](https://wiki.wustacm.com/coder)** 和 **[校友博客](https://wiki.wustacm.com/coder/blog)**：社团、实验室，以及在校同学自己写的博客。

内容都在侧栏和[全部文章](https://wiki.wustacm.com/articles)里，也可以直接搜索。标着「待补充」的页面能打开，只是还没写完。

## 一起来写

**欢迎贡献，三重强调：欢迎贡献，欢迎贡献，欢迎贡献。**

不会写代码也完全可以参与：

- 看到写错的地方，或者手里有这里缺的资料，[开个 Issue](https://github.com/jiangescn/wust-wiki/issues/new) 说一声，剩下的交给维护者整理。页面上的「补充与纠正」通往同一个地方。
- 只想改一两句话，直接在 GitHub 网页上编辑 `content/` 里的 Markdown 文件，提交 Pull Request 即可。培养方案、竞赛证书这类文件不方便上传的，也可以先提 Issue 说明。
- 想写整篇文章、调整卡片数据或改组件，照[贡献指南](https://wiki.wustacm.com/contributing)在本地跑起来。

提交时说清楚依据：通知链接、原文件，或者你亲身经历的时间和校区。来源写得越明白，别人越敢照着做。

## 本地运行

需要 Node.js 26（>=26.14）和 pnpm 12.26.0：

```sh
pnpm install --frozen-lockfile
pnpm dev
```

打开终端显示的地址即可。改完内容跑 `pnpm check:content`；动了组件或配置，再加 `pnpm typecheck` 和 `pnpm generate`。静态产物在 `.output/public/`。

## 维护说明与出处

首次提交请看[协作指南](../CONTRIBUTING.md)。按任务查找[源码入口](maintenance-index.md)，了解[数据与代码边界](architecture.md)、[后续计划](roadmap.md)和[隐私反馈方式](../SECURITY.md)。

项目维护入口：[维护速查](./maintenance-index.md)、[维护手册与项目记录](./maintenance-handbook.md)、[文档总目录](./documentation-catalog.md)。

`docs/` 存的是维护说明和资料来源，写文章不需要全看。常见几张表：

| 想了解 | 看这里 |
| --- | --- |
| 培养方案的目录、附件和来源 | [curricula-directory.md](./curricula-directory.md)、[公开附件清单](./curricula-public-manifest.json) |
| 课表与成绩的扫码登录、后端接口 | [schedule-production.md](./schedule-production.md)、[academic-query.md](./academic-query.md)、[schedule-deployment.md](./schedule-deployment.md) |
| 本科专业卡片怎么填写 | [major-editing-guide.md](./major-editing-guide.md)、[major-mvp-sources.md](./major-mvp-sources.md) |
| 导航链接的来源与核对 | [navigation-sources.md](./navigation-sources.md)、[navigation-discovery-sources.md](./navigation-discovery-sources.md) |
| 竞赛目录、美食页面的资料出处 | [competition-catalog-sources.md](./competition-catalog-sources.md)、[food-integration.md](./food-integration.md) |
| 路由、组件和内容状态 | 仓库根目录的 [README.md](../README.md)、[AGENTS.md](../AGENTS.md) |

这些说明按当时那次改动的实际情况写成，代码后来动过就未必同步，遇到对不上的地方以源码为准。

栏目分类参考了[西邮 Wiki](https://wiki.cooo.site/)，正文组件和 Coder 页面的卡片来自它的开源实现与 [blog-v3](https://github.com/L33Z22L11/blog-v3)，字体、图标等第三方素材的授权记录见 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。

本站由在校同学维护，和学校各部门没有隶属关系，也不代表学校立场。文中引用学校通知和文件时保留原出处，转载站内内容请注明来自 WUST Wiki。
