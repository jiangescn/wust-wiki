# 本科缺口学院官方培养方案检索

检索始于2026-09-30，原件取得与核验于2026-10-01。只使用学校/学院官网；不把专业简介、修订会议报道或研究生方案当成本科完整方案。基线为 `app/data/curricula.json` 与 `docs/curricula/本科/专业覆盖总表.csv`。

## 已新增并核验的完整官方原件

| 项目 | 原页及附件 | 核验与新增区别 |
| --- | --- | --- |
| 机械工程（中外合作办学，迪肯大学） | [官方原页](https://wis.wust.edu.cn/info.jsp?urltype=news.NewsContentUrl&wbtreeid=1571&wbnewsid=1251)、[PDF](https://wis.wust.edu.cn/_mediafile/gjxy/_upload/article/files/2e/83/b4d53de346e199cd98a5d90c8afc/25421a13-278a-429b-b934-3f6971dd4230.pdf) | 新增10页官方原件，包含毕业要求、实践教学、课程设置和学分。正文未标适用年级；原页2018-09-29不是年级依据。位于 `docs/curricula/本科/机械工程学院/机械工程-中外合作-年级未标-官网历史原件.pdf`。不替代普通机械工程方案。 |
| 电子信息工程（中外合作办学，美国桥港大学） | [官方原页](https://wis.wust.edu.cn/info.jsp?urltype=news.NewsContentUrl&wbtreeid=1571&wbnewsid=1261)、[PDF](https://wis.wust.edu.cn/_mediafile/gjxy/_upload/article/files/fc/45/bad4bd5f4a41a13fc64a4db94b5d/c5787457-99b2-4e06-ba6e-c03784996048.pdf) | 新增14页官方原件，课程表标2018级。位于 `docs/curricula/本科/国际教育学院/2018级-电子信息工程-中外合作-官网历史原件.pdf`。独立历史项目，不纳入2026普通本科专业覆盖分母，不推断当前招生。 |

两文件真实下载字节经 pypdf 解析全部页面并提取正文；不是网站维护HTML改后缀。机械 SHA256：`D8502E7E3E79122B9217A3D6E3517A0D9481A8186286AAEAD428AC329DB30C7A`；电子信息 SHA256：`A38CF45D5AD6FBF4052AF28AE0FF170D52308D65672A644F6E97992C7AAFDAB4`。

### 医学部迁移附件恢复（额外新增2份）

- [2015级药学专业培养方案](https://yxb.wust.edu.cn/__local/3/E5/71/D78406A4014C3D5CC02224857A5_8396BD58_12C00.pdf?e=.pdf)：3页，76800字节。首页明确2015级；174毕业学分要求及第3页课程设置表。归档 `docs/curricula/本科/医学部/2015级-药学-官网历史培养方案.pdf`；SHA256 `FAE0C2DABAAC6EBA3B46CC60383D22C90C164B7BA685B5D95D10652309828FB7`。
- [2015级卫生检验与检疫专业培养方案](https://yxb.wust.edu.cn/__local/1/7C/7B/89DDB71CDA23E1556808FD8F811_1EB681DF_14800.pdf?e=.pdf)：3页，83968字节。首页明确2015级；174毕业学分要求及第3页课程设置表。归档 `docs/curricula/本科/公共卫生学院/2015级-卫生检验与检疫-官网历史培养方案.pdf`；SHA256 `D0E5E1BD9882723FDE648C5B48E2B9F758320ADD45F09DC592E33EAB177AFCAA`。

原 `yxy.wust.edu.cn` 路径在沙箱外仍返回199字节403 HTML。根据医学院迁为医学部的官网结构，核对迁移后 `yxb.wust.edu.cn` 相同附件路径，确实取得PDF并解析全文；因此从“索引线索/未归档”提升为“已取得完整官方历史方案”。新链接是实际核验后使用，不能批量假设所有附件都迁移成功。

## 逐学院检索结果与排除理由

| 学院 | 当前核对入口/搜索范围 | 结果与限制 |
| --- | --- | --- |
| 材料科学与工程学院 | [本科培养](https://cl.wust.edu.cn/rcpy/bkspy.htm)，站内材料成型、无机非金属、金属材料、功能材料+培养方案/PDF搜索 | 未新增完整本科原件；搜索返回材料科学与工程研究生方案，以及[无机非金属迎评新闻](https://cl.wust.edu.cn/info/1311/51512.htm)。后者仅描述课程改进，不能视作完整方案。 |
| 冶金与能源学院 | [本科培养](https://yn.wust.edu.cn/rcpy/bkspy.htm)，冶金工程、能源与动力、储能科学+培养方案/PDF搜索 | 未新增完整本科原件，返回多为冶金工程硕士/博士方案；已排除研究生文件。 |
| 机械工程学院 | [本科教育](https://jxzdh.wust.edu.cn/jxgl/bksjy.htm)及国际教育学院合作办学目录 | 取得中澳机械工程完整历史原件；普通机械工程、机械电子、智能制造未定位新原件。不能把合作项目版本套用于普通班。 |
| 管理学院 | som.wust.edu.cn+本科/培养方案、[2026责任教授会议](https://som.wust.edu.cn/info/1311/25402.htm) | 会议明确部署2026版本科方案修订，但无方案附件；搜索多为2025研究生方案，均排除。现有会议信息只可补充线索。 |
| 城市建设学院 | [本科教育目录](https://cjxy.wust.edu.cn/rcpy/bksjy.htm)、[土木2024目标要求](https://cjxy.wust.edu.cn/info/1832/36392.htm) | 2024土木条目无课程表；目录另为实习及转专业通知。本轮未新增普通土木/建环/建筑学完整方案；已有2020给排水产业计划不重复下载。 |
| 医学部 | yxb/yxy.wust.edu.cn+本科/临床/护理/药学/培养方案，2015级PDF搜索 | 2015药学官方PDF已为基线线索，非新发现；检索主要命中研究生方案。尚未新增临床、护理完整本科原件。 |
| 人工智能与自动化学院 | [旧站2020目录](https://xxkx.wust.edu.cn/bksjy/5.htm)、[旧2013目录](https://aia.wust.edu.cn/jyjx/3.htm)、[2019目录](https://aia.wust.edu.cn/jyjx/17.htm) | 搜索索引可见2020自动化、机器人工程，2013电气，2019自动化/卓越、机器人工程等历史条目；需真实原页进一步下载。索引条目不计完整已取得原件。 |
| 物理与力学学院 | [本科教育](https://wlylx.wust.edu.cn/xyjy/bksjy.htm)、光电/材料物理/工程力学+培养方案 | 本科目录导航中的培养方案实际属于研究生教育子栏；应修正“本科方案入口存在”的误读。未找到本科附件。 |
| 艺术与设计学院 | ysysj.wust.edu.cn+视觉传达/产品/环境/公共艺术+培养方案；[2025中意会议](https://ysysj.wust.edu.cn/info/1411/24292.htm)、[巡察整改](https://jw.wust.edu.cn/info/1453/19552.htm) | 中意会议仅讲合作制定方案，巡察整改提到视觉传达和产品新方案落地，均不附完整方案；可补充来源线索。艺术教育年报不是专业培养方案。 |
| 体育学院 | tyxy.wust.edu.cn+运动训练+培养方案，[2025方案论证](https://tyxy.wust.edu.cn/info/1041/17342.htm) | 与基线相同会议线索，未新取得完整方案。 |
| 国际教育学院 | [合作办学教学目录](https://wis.wust.edu.cn/jxgl/hzbxjx.htm) | 新取得中澳机械及中美电子信息方案；中英网络工程已归档2018级原件不重复。目录指向动态info.jsp，web click失败时用真实目录HTML取完整链接。 |

## 网络核验方法

人工智能学院真实目录已取得 `.cache/aia-3.html`、`.cache/aia-17.html`。2019自动化、机器人工程、电气工程条目分别仍链接旧主站 `https://www.wust.edu.cn/xxkx/2018/1125/c644a230149/page.htm`、`https://www.wust.edu.cn/xxkx/2018/1125/c644a230124/page.htm`、`https://www.wust.edu.cn/xxkx/2020/1229/c644a230114/page.htm`；沙箱外真实请求均取得1687字节的“404错误提示”HTML。旧 `xxkx.wust.edu.cn/bksjy/5.htm` 沙箱外返回199字节403页面。故旧索引只能作为历史公开线索，尚不能归档完整方案。

沙箱内 Windows HTTPS出现 `SEC_E_NO_CREDENTIALS`；沙箱外 `curl.exe -k -L` 能取得正常目录、原页和PDF。沙箱内返回维护HTML不可据此断言学校停站。保存原页于 `.cache/wis-mech.html`、`.cache/wis-electronic.html`；候选结构文件为 `.cache/curricula-research/undergrad-candidates.json`。需要父任务统一更新索引和覆盖表。
