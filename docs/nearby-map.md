# 周边去处地图与坐标来源说明

周边去处页路由为 `/life/nearby`，正文位于 `content/3.life/6.nearby.md`。页面完全在客户端运行，无自建后端、登录或路径规划接口。

## 组件与交互设计

- **地图渲染（`app/components/NearbyMap.client.vue`）**：基于 `maplibre-gl@6.11.2` 与 [OpenFreeMap](https://openfreemap.org/) 免费公共矢量瓦片服务（无需 API Key），按页懒加载 SDK。地图每次打开默认使用亮色底图（独立于 Wiki 深浅色主题），可通过缩放按钮下方的图标手动切换地图亮/暗样式。右下角原生署名控件首次加载时默认收起为信息图标，点击或回车可展开完整版权链接。
- **列表与筛选（`app/components/content/NearbyPlaces.vue`）**：数据源位于 `app/data/nearby.ts`。上方固定置顶 **黄家湖校区、青山校区** 两个蓝色定位按钮（洪山校区保留坐标记录但不在默认视图展示，校区标记不参与聚合，也不随分类筛选隐藏）。下方滚动展示 **15 个周边去处与交通枢纽**，支持分类筛选、关键词搜索与“查看全部”复位。地图在缩放级别 `<= 12` 时自动聚合密集点位。

## 坐标来源与精度说明

所有点位统一采用 **WGS84** 坐标系（严禁直接混入 GCJ-02 高德/腾讯坐标或 BD-09 百度坐标），数据取自 Wikidata（[CC0](https://www.wikidata.org/wiki/Wikidata:Licensing)）与 OpenStreetMap（[ODbL](https://www.openstreetmap.org/copyright)）。

注意：下列坐标均为园区、建筑、步行街路段或车站的**几何参考点**，并非精确的大门或地铁出入口坐标，仅供方位概览，不用于步行导航。

| 地点 | 经度（WGS84） | 纬度（WGS84） | 数据来源 | 口径备注 |
| --- | ---: | ---: | --- | --- |
| 黄鹤楼 | 114.296944 | 30.546944 | [Wikidata Q462372](https://www.wikidata.org/wiki/Q462372) | 景区参考点 |
| 湖北省博物馆 | 114.358889 | 30.563889 | [Wikidata Q4391403](https://www.wikidata.org/wiki/Q4391403) | 场馆参考点 |
| 武汉大学 | 114.361111 | 30.540833 | [Wikidata Q1108197](https://www.wikidata.org/wiki/Q1108197) | 校园参考点 |
| 古德寺 | 114.302583 | 30.620972 | [Wikidata Q10913316](https://www.wikidata.org/wiki/Q10913316) | 建筑参考点 |
| 武汉植物园 | 114.414444 | 30.545833 | [Wikidata Q10874031](https://www.wikidata.org/wiki/Q10874031) | 采用 `30°32′45″N, 114°24′52″E` 园区声明 |
| 白沙天街 | 114.2865347 | 30.4790718 | [OSM way 1390462403](https://www.openstreetmap.org/way/1390462403) | 龙湖白沙天街 A 馆包围框中心 |
| 江汉路 | 114.2891825 | 30.580974 | [OSM way 128398503](https://www.openstreetmap.org/way/128398503) | 步行街路段中心 |
| 东湖绿道 | 114.3857299 | 30.584778 | [OSM way 1054176899](https://www.openstreetmap.org/way/1054176899) | 西侧已命名绿道路段参考点 |
| 昙华林 | 114.3019253 | 30.55518 | [OSM way 1411750190](https://www.openstreetmap.org/way/1411750190) | 历史街区路段中心 |
| 黄家湖（武科大）站 | 114.2574358 | 30.4459077 | [OSM node 11389760009](https://www.openstreetmap.org/node/11389760009) | 地铁 5 号线车站节点（不含具体出口） |
| 武汉站 | 114.41898 | 30.60967 | [Wikidata Q584376](https://www.wikidata.org/wiki/Q584376) | 国铁车站 `P625` 坐标 |
| 武昌站 | 114.311773 | 30.531313 | [Wikidata Q5959771](https://www.wikidata.org/wiki/Q5959771) | 国铁车站 `P625` 坐标 |
| 汉口站 | 114.24984 | 30.62043 | [Wikidata Q1010546](https://www.wikidata.org/wiki/Q1010546) | 国铁车站 `P625` 坐标 |
| 武汉东站 | 114.425 | 30.4861 | [Wikidata Q15916087](https://www.wikidata.org/wiki/Q15916087) | 国铁车站 `P625` 坐标 |
| 天河机场 | 114.2181778 | 30.775834 | [OSM way 233511368](https://www.openstreetmap.org/way/233511368) | 机场区域包围框中心 |
| 武科大黄家湖校区 | 114.263847 | 30.4416718 | [OSM way 491613595](https://www.openstreetmap.org/way/491613595) | 校园区域中心（地址核对自[招生章程](https://zs.wust.edu.cn/info/1081/15151.htm)） |
| 武科大青山校区 | 114.3636069 | 30.6253445 | [OSM way 1073158160](https://www.openstreetmap.org/way/1073158160) | 校园区域中心（地址核对自招生章程） |
| 武科大洪山校区 | 114.3347276 | 30.5179177 | [OSM way 1416272579](https://www.openstreetmap.org/way/1416272579) | 校园区域中心（地址核对自[继续教育学院](https://jxjyxy.wust.edu.cn/xygk/lxwm.htm)） |

原始查询快照保存在同目录的 [`nearby-osm-points.json`](./nearby-osm-points.json)（Overpass 包围框元数据，含早期曾测试后移除的复兴路、积玉桥节点）和 [`nearby-rail-coordinates.json`](./nearby-rail-coordinates.json)（Wikidata `wbgetentities` 四个火车站快照）。

## 新增点位与本地验证

新增地点时需在 `app/data/nearby.ts` 中填写唯一 `id`、名称、分类、片区、WGS84 `[经度, 纬度]`、选中缩放级别及可公开查证的坐标来源链接。修改后运行：

```powershell
pnpm check:content
pnpm check:xupt
pnpm typecheck
pnpm generate

# 启动预览服务后执行浏览器回归（需本地 Playwright + Edge）
$env:WIKI_QA_URL = 'http://127.0.0.1:4178'
node scripts/qa-nearby.cjs
```

`qa-nearby.cjs` 会实测底图瓦片加载、聚合点点击展开、校区与普通点位切换、分类搜索、地图独立亮暗色切换、署名默认折叠、减少动态效果、390px 手机双列排版以及断网失败后的重试恢复（OpenFreeMap 上游样式自带的少量道路空值或缺失 POI 图标控制台提示不影响本站交互）。

校区资料见[本科招生网学校介绍](https://zs.wust.edu.cn/zjkd.htm)，地图接入见 [OpenFreeMap 文档](https://openfreemap.org/quick_start/)。
