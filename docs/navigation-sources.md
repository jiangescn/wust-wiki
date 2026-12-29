# 武科大导航链接来源说明

武科大导航页（`/navigation`）整合了校内常用系统、站内高频页面与外部通用学习工具，目前共 **12 个分类、78 个入口**。布局与卡片交互适配自 `xupt-nav`（详见 [CO 导航适配说明](../vendor/xupt-nav/README.md)）。

数据分两份文件维护：
- `app/data/navigation.ts`：校方公开业务系统与升学就业官方入口（共 18 项，本文件记录来源）。
- `app/data/navigation-extra.ts`：武科大生活（8 项）和“发现更多”（共 52 项，含 Wiki 查询 5 项、在线学习 6 项及其他工具 41 项，详见 [“发现更多”扩充来源](./navigation-discovery-sources.md)）。

核对说明：以下校内链接均从学校官网或对应职能部门主页提取公开入口，不包含任何个人会话参数或临时 Ticket。采集时仅核实公开页面身份，未登录个人账号验证内部业务。

## 教务学习（7 项）

| 条目 | 目标链接 | 官方出处 | 核对情况 |
| --- | --- | --- | --- |
| 本科教务系统 | <https://bkjx.wust.edu.cn/jsxsd/sso.jsp> | [学校官网](https://www.wust.edu.cn/)底部“教务系统”（[本科生院](https://jwc.wust.edu.cn/)另列 `/jsxsd`） | 官方 SSO 入口已核实 |
| 本科生院 | <https://jwc.wust.edu.cn/> | [学校官网教育教学栏目](https://www.wust.edu.cn/jyjx.htm)“本科生教育” | 公开首页正常访问，搜索关键词同时保留“教务处” |
| 教学校历 | <https://jwc.wust.edu.cn/xl/xiaoli.html> | [本科生院首页](https://jwc.wust.edu.cn/)内嵌校历页 | 公开页含青山、黄家湖作息与校历，不在站内写死单学期日期 |
| 图书馆 | <https://tsg.wust.edu.cn/> | 图书馆官方主页 | 公开首页与读者服务入口正常 |
| 电子资源 | <https://tsg.wust.edu.cn/info/1691/4471.htm> | [图书馆电子资源栏](https://tsg.wust.edu.cn/info/1691/4471.htm)及[访问指南](https://tsg.wust.edu.cn/dzzn/dzzyfwzn.htm) | 指向公开说明页，校外/校内访问数据库需经学校统一身份认证 |
| 座位预约 | <https://ic.lib.wust.edu.cn/clientweb/xcus/ic2/Default.aspx> | [图书馆首页](https://tsg.wust.edu.cn/)“热门服务 / 座位预约”及[预约指南](https://tsg.wust.edu.cn/dzzn/zwyy.htm) | 官方预约入口已核实，需学工号登录 |
| 云课程中心 | <https://wust.zhihuishu.com/> | [本科生院首页](https://jwc.wust.edu.cn/)“快捷服务 / 云课程中心” | 武科大智慧树定制域名入口已核实 |

## 校园服务（6 项）

| 条目 | 目标链接 | 官方出处 | 核对情况 |
| --- | --- | --- | --- |
| 学校官网 | <https://www.wust.edu.cn/> | 武汉科技大学主站 | 公开首页正常访问 |
| 信息门户 | <https://portal.wust.edu.cn/> | [学校官网](https://www.wust.edu.cn/)顶部“学生 / 教工”入口 | 统一身份认证门户入口（职责说明见[网络信息中心](https://its.wust.edu.cn/zxgk/zygz.htm)） |
| 办事大厅 | <https://ehall.wust.edu.cn/taskcenter/workflow/index> | [学校官网](https://www.wust.edu.cn/)底部“办事大厅”及[网信中心快捷服务](https://its.wust.edu.cn/) | 官方网上事务办理入口已核实 |
| 学校邮箱 | <https://mail.wust.edu.cn/> | [学校官网](https://www.wust.edu.cn/)顶部“学校邮箱” | 登录表单页标题为武汉科技大学，需师生邮箱账号 |
| 网络信息中心 | <https://its.wust.edu.cn/> | 网络信息中心主页 | 含校园网、一卡通与账号指南 |
| 账号登录帮助 | <https://its.wust.edu.cn/info/1201/4282.htm> | [网络信息中心](https://its.wust.edu.cn/)服务指南《认证平台无法登录？密码重置、换号绑定看这里》 | 官方排障说明页（具体步骤见原页 PDF 附件） |

## 升学就业（5 项）

| 条目 | 目标链接 | 官方出处 | 核对情况 |
| --- | --- | --- | --- |
| 本科招生网 | <https://zs.wust.edu.cn/> | [学校招生就业栏](https://www.wust.edu.cn/zsjy.htm)“本科招生” | 官方入口已核实 |
| 研究生院 | <https://ysxy.wust.edu.cn/> | [学校教育教学栏](https://www.wust.edu.cn/jyjx.htm)“研究生教育” | 公开首页含招生、培养、学位栏目 |
| 本科就业信息网 | <https://wust.91wllm.cn/> | [学校招生就业栏](https://www.wust.edu.cn/zsjy.htm)“本科就业” | 学校官网直链的高校就业平台分站 |
| 研究生就业网 | <https://wustyjs.91wllm.cn/> | [学校招生就业栏](https://www.wust.edu.cn/zsjy.htm)“研究生就业” | 采用学校主站现行的 `.cn` 链接（研究生院旧栏曾留 `.com`） |
| 学信网 | <https://www.chsi.com.cn/> | [本科生院首页](https://jwc.wust.edu.cn/)“快捷服务 / 学信网” | 教育部学历学籍查询官方入口 |

## 在线学习与图标打包说明

- **在线学习（6 项）**：收录[学习通](https://i.chaoxing.com/)、[U 校园](https://u.unipus.cn/)、[中国大学 MOOC](https://www.icourse163.org/)、[雨课堂](https://www.yuketang.cn/)、[PTA](https://pintia.cn/) 及电脑基础入门课[你缺失的那门计算机课](https://www.criwits.top/missing/)。
- **暂未收录项**：暂未查到学校公开确认的现行通用 WebVPN 地址，为避免误导未猜测域名。校外查阅文献请按上方图书馆“电子资源”官方指南操作。
- **本地图标打包**：每个分类和条目均使用 [Lucide](https://icon-sets.iconify.design/lucide/)（`@iconify-json/lucide`） 线性图标，构建时由 `nuxt.config.ts` 自动扫描两份导航数据并打入本地客户端包，运行时不请求外部图标 CDN。新增条目前需确认图标名在当前安装的 Lucide 包中存在，扩充验证记录见 [发现更多：本地验证](./navigation-discovery-sources.md#本地验证)。
