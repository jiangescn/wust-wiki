# 本科专业卡片来源与核对记录

本文件记录 `/campus/major`（本科专业列表）中 22 个学院（部）、76 张独立本科专业卡片的数据来源、楼宇参考依据及口径差异。前期检索底稿见 [官方资料检索记录](archive/major-research-agent.md)，录入规范见 [专业列表填写指南](./major-editing-guide.md)。

## 核心依据

1. **专业名称与学院归属**：主依据为武科大本科招生网《[2026 年各专业招生计划及学费标准](https://zs.wust.edu.cn/info/1891/15281.htm)》（2026-06-20）。辅助对照信息公开网《[本科专业一览表（2026 年）](https://xxgk.wust.edu.cn/info/1071/70172.htm)》及[官方 PDF 原件](https://xxgk.wust.edu.cn/__local/1/CB/0C/801E17506A9732485387E7BDBB6_2E949DC8_18B1F.pdf)。2026 年新增的 6 个本科专业（集成电路设计与集成系统、低空技术与工程、网络空间安全、合成生物学、功能材料、大数据管理与应用）另由学校新闻《[我校新增 6 个本科专业](https://www.wust.edu.cn/info/1521/468542.htm)》佐证。
2. **学院官网链接**：依据本科招生网《[2026 年招生热线及各院（部）网址和咨询电话](https://zs.wust.edu.cn/info/1071/15121.htm)》（2026-06-08）及各学院现行主页核定。其中材料科学与工程学院按项目约定统一使用 `https://cl.wust.edu.cn/`。
3. **教学楼参考补充**：黄家湖校区各学院常见教学楼参考自用户提供的《WUST 2024 级新生宝典》（2024 年 PDF 第 6 页“学校教学楼”），在 `app/data/majors.ts` 中存入 `teachingBuilding`，卡片背面显式标注年份（如 `教学楼参考（2024）`），与学院正式办公地址区分展示。

## 22 个学院（部）官网与地点核对表

官网页脚的“和平大道 947 号 / 黄家湖西路 10 号”仅代表校区通信地址。下方“卡片地点 / 楼宇参考”仅收录有明确文件或通知支撑的楼栋信息，缺乏统一楼宇证据的保持 `待核实`，不据此推断所有年级与课程的固定上课教室。

| 数据键（`majors.ts`） | 学院（部） | 学院官网 | 卡片地点 / 楼宇参考 | 依据与说明 |
| --- | --- | --- | --- | --- |
| `materials` | 材料科学与工程学院 | [cl.wust.edu.cn](https://cl.wust.edu.cn/) | 青山校区 · 教六楼（学院地点） | [学院活动通知](https://cl.wust.edu.cn/info/1562/54252.htm) |
| `urbanConstruction` | 城市建设学院 | [cjxy.wust.edu.cn](https://cjxy.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教五楼（2024） | 官网活动多提教五楼，尚无统一联系页确认学院办公楼。教学楼参考自 2024 新生宝典 |
| `electronicInformation` | 电子信息学院 | [dx.wust.edu.cn](https://dx.wust.edu.cn/) | 黄家湖校区 · 教十三楼（本科实验室 2026） | [2026 实验室改造公告](https://xxgk.wust.edu.cn/info/2131/72692.htm)与[学院报道](https://dx.wust.edu.cn/info.jsp?urltype=news.NewsContentUrl&wbnewsid=7981&wbtreeid=1762)。2026 年 7 月启动跨校区搬迁，统一办公地址待更新 |
| `lawAndEconomics` | 法学与经济学院 | [fxyjj.wust.edu.cn](https://fxyjj.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教四楼（2024） | 官方页面曾分别出现黄家湖西路 10 号、2 号/教四楼等表述，办公地点暂留待核实 |
| `publicHealth` | 公共卫生学院 | [sph.wust.edu.cn](https://sph.wust.edu.cn/) | 黄家湖校区 · 教六楼（原医学部楼宇 2024） | 2024 新生宝典及[2026 学院教学活动](https://sph.wust.edu.cn/xydt.htm) |
| `management` | 管理学院 | [som.wust.edu.cn](https://som.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教八楼（2024） | 通信地址为黄家湖西路 10 号，教学楼参考自 2024 新生宝典 |
| `chemistryAndChemicalEngineering` | 化学与化工学院 | [hxyhg.wust.edu.cn](https://hxyhg.wust.edu.cn/) | 青山校区 · 教二楼（学院地点） | [学院介绍与联系页](https://hxyhg.wust.edu.cn/xygk/xyjs.htm) |
| `mechanical` | 机械工程学院 | [jxzdh.wust.edu.cn](https://jxzdh.wust.edu.cn/) | 青山校区 · 教一楼、教四楼（实验用房项目 2025） | [2025 实验用房改造公告](https://xxgk.wust.edu.cn/info/2131/68432.htm)及[2026 学院报道](https://jxzdh.wust.edu.cn/info/1311/44122.htm) |
| `computing` | 计算机科学与技术学院 | [jsjkx.wust.edu.cn](https://jsjkx.wust.edu.cn/) | 黄家湖校区 · 教三楼 | [学院会议通知](https://jsjkx.wust.edu.cn/info/1741/49172.htm)及 2024 新生宝典 |
| `marxism` | 马克思主义学院 | [my.wust.edu.cn](https://my.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教四楼（2024） | 通信地址为黄家湖西路 10 号，教学楼参考自 2024 新生宝典 |
| `automobileAndTransportation` | 汽车与交通工程学院 | [qcyjt.wust.edu.cn](https://qcyjt.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教九楼（2024） | 通信地址为黄家湖西路 10 号，教学楼参考自 2024 新生宝典 |
| `artificialIntelligenceAndAutomation` | 人工智能与自动化学院 | [aia.wust.edu.cn](https://aia.wust.edu.cn/) | 黄家湖校区 · 教十三楼（本科实验室 2026） | [2026 实验室改造公告](https://xxgk.wust.edu.cn/info/2131/72692.htm)及[学生搬迁报道](https://news.wust.edu.cn/info/1071/497412.htm) |
| `lifeSciencesAndHealth` | 生命科学与健康学院 | [smkx.wust.edu.cn](https://smkx.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教十楼（2024） | 教师主页散见教十楼通信地址，教学楼参考自 2024 新生宝典 |
| `mathematicsAndSystemsScience` | 数学与系统科学学院 | [maths.wust.edu.cn](https://maths.wust.edu.cn/) | 黄家湖校区 · 教二楼（原理学院楼宇 2024） | [2025 分设成立报道](https://www.wust.edu.cn/info/1521/460792.htm)与 2024 新生宝典原理学院记录 |
| `physicalEducation` | 体育学院 | [tyxy.wust.edu.cn](https://tyxy.wust.edu.cn/) | 黄家湖校区 · 北区体育活动中心（2026 级辅导员办公室） | [2026 级新生辅导员介绍](https://kandian.sina.cn/article_1628010013_6109761d020027zq8.html?from=edu)及[校方文件](https://www.wust.edu.cn/__local/F/60/90/AAB81F127AA8E71BF425AA9B286_E4F97E77_4B9C7.pdf) |
| `foreignLanguages` | 外国语学院 | [wgy.wust.edu.cn](https://wgy.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教四楼（2024） | 通信地址为黄家湖西路 10 号，教学楼参考自 2024 新生宝典 |
| `physicsAndMechanics` | 物理与力学学院 | [wlylx.wust.edu.cn](https://wlylx.wust.edu.cn/) | 黄家湖校区 · 教二楼（原理学院楼宇 2024） | [2025 分设成立报道](https://www.wust.edu.cn/info/1521/460792.htm)与 2024 新生宝典原理学院记录 |
| `metallurgyAndEnergy` | 冶金与能源学院 | [yn.wust.edu.cn](https://yn.wust.edu.cn/) | 青山校区 · 教六楼（学生工作办公室） | [学院 2026 年公示](https://yn.wust.edu.cn/info/1321/9871.htm) |
| `medicine` | 医学部 | [yxb.wust.edu.cn](https://yxb.wust.edu.cn/) | `location` 待核实。教学楼参考：黄家湖 · 教六楼（2024） | 通信地址为黄家湖西路 10 号，临床实习与课程分布依培养阶段变化 |
| `artAndDesign` | 艺术与设计学院 | [ysysj.wust.edu.cn](https://ysysj.wust.edu.cn/) | 黄家湖校区 · 逸夫楼（教七楼） | [学院简介](https://ysysj.wust.edu.cn/info/1111/1121.htm)明确写明“黄家湖校区逸夫楼” |
| `resourcesAndEnvironmentalEngineering` | 资源与环境工程学院 | [cree.wust.edu.cn](https://cree.wust.edu.cn/) | 青山校区 · 教五楼（学院地点） | [2025 推免文件](https://cree.wust.edu.cn/__local/B/C7/31/9A564311C6ED882530676CF391B_D35EDD11_22948.pdf)及[2026 学院活动报道](https://cree.wust.edu.cn/info/1481/37682.htm) |
| `madridComplutense` | 马德里康普顿斯学院 | [wmci.wust.edu.cn](https://wmci.wust.edu.cn/) | 黄家湖校区 · 教十一楼 C 区（学院地点 2026） | [2026 年招生问答](https://wmci.wust.edu.cn/info/1141/4901.htm) |

## 口径处理与特殊差异记录

- **项目与基础专业拆分**：招生大类、拔尖创新人才试验班、英才计划、双学士学位项目统一留在各学院折叠的“专业备注”表中，不重复建卡。例外：外国语学院的`英语（辅修法学专业）`和`德语（辅修法学专业）`在 2026 招生计划中作为独立项目列出，为避免卡片重名，保留完整项目名建卡。
- **方向文字差异**：城市建设学院的土木工程在 2026 招生计划中标为“韧性城市建设与智能装备方向”，在本科专业一览表中标为“城市更新方向”。页面采用发布日期更新的招生计划表述。
- **历史与非普通计划专业**：体育学院官网提及“体育教育”，法经学院、艺术学院官网简介提及“投资学、国际经济与贸易、工业设计、绘画”等历史或专项专业，因未出现在 2026 普通本科专业招生计划页中，暂未纳入当前 76 张卡片。
- **跨校区排课说明**：[本科生院调课通知](https://jwc.wust.edu.cn/info/1612/41852.htm)及多学院搬迁报道均表明教学楼由学校统一调配、年级间存在跨校区搬迁，因此卡片上的楼栋信息仅作学院办公或常见楼宇参考。

## 楼宇标注的补充依据

2026-12 复核：卡片现将上述资料标为“教学楼参考（2024）”。没有教学楼速查但已记录学院地点的材料学院显示“学院地点”；马德里康普顿斯学院的黄家湖校区教十一楼 C 区按[2026 年招生问答](https://wmci.wust.edu.cn/info/1141/4901.htm)标为学院地点，不推断各课程教室。[本科生院 2024 年调课通知](https://jwc.wust.edu.cn/info/1612/41852.htm)显示不同学院课程可使用青山校区教三楼及主楼，进一步说明教学楼并非专业独占。[电子信息学院 2026 年搬迁部署](https://dx.wust.edu.cn/info/1762/6801.htm)和[人工智能与自动化学院学生搬迁报道](https://news.wust.edu.cn/info/1071/497412.htm)表明校区安排会变动，不能由旧资料或办公地点推断各年级上课校区。

2024 年新生宝典将黄家湖教六楼列为医学部教学楼；[医学部 2024 年活动报道](https://yxb.wust.edu.cn/xsdt.htm)记载医学部公共卫生学院的预防医学、卫生检验与检疫新生参加活动。公共卫生学院后来独立建制，2026 年[师生教学活动](https://sph.wust.edu.cn/xydt.htm)仍在教六楼举行。两专业卡片因此采用“原医学部楼宇（2024）”参考，不推断每门课的教室。
