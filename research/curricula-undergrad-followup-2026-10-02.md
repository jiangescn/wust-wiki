# 本科培养方案缺口再检索：材料、冶能、机械、管理、艺术、体育

核对时间：2026-10-02。基线为当前 `app/data/curricula.json` 与 `docs/curricula-supplement.json`。本轮未新增可独立核验的完整本科方案，候选文件 `.cache/curricula-followup/undergrad-candidates.json` 为 `{"documents":[]}`。上一轮已取得的国际机械、国际电子信息、2015药学及2015卫检原件不重复登记。

本轮扩大到学院实际目录及全部可见分页、教学规范、资源下载、旧学院域名和主站索引，以及官网课程查询通知。公开结果以实际HTML原文为依据；简介、会议报道、规章汇编、研究生方案均未计作完整本科方案。未经登录读取到的学校认证页不能归档为方案。

## 材料学院：目录可见，专业原页要求认证

[本科生培养目录](https://cl.wust.edu.cn/rcpy/bkspy.htm)真实取得19579字节HTML，共7条：无机非金属材料工程、金属材料工程、材料成型及控制工程、材料化学，以及无机非金属卓越、材料类国际化英才、材料成型产业计划三个项目。目录保存为 `.cache/curricula-followup/cl.html`。

这7项使用公开目录明确给出的动态原页链接，实际请求全部最终取得7612字节统一身份认证登录HTML。以[金属材料原页](https://cl.wust.edu.cn/info.jsp?urltype=news.NewsContentUrl&wbtreeid=1502&wbnewsid=3211)为例，真实响应头依次为302 `/system/resource/code/auth/caslogin.jsp`、302 `auth.wust.edu.cn/lyuapServer/login`、200认证页面。保存完整重定向证据 `.cache/curricula-followup/cl-redirect-headers.txt`。未提交账户信息，未变更请求路径绕认证。

因此准确结论是“当前官网专业原页访问需要学校统一身份认证，本轮不能公开读取其正文或确认附件”，不能声称这7项“完全未发布”或“都是已核验简介”。功能材料未见于当前7项培养目录。旧 `cy.wust.edu.cn` 搜索结果主要是[迎评新闻](https://cy.wust.edu.cn/info/1311/51512.htm)和[2024拔尖计划实施细则](https://cy.wust.edu.cn/__local/C/D8/6F/C4B3CB77EE4294B6E22B9FC11C5_66D2720A_2C76A.pdf)，不含完整本科专业课程学分表。

## 冶金与能源：5条原页均为专业或项目介绍

[本科培养目录](https://yn.wust.edu.cn/rcpy/bkspy.htm)共5条；原页均真实取得18–20 KB正常HTML，未出现完整课程学分表或可下载方案附件：

- [冶金工程（数智冶金双学士学位项目）](https://yn.wust.edu.cn/info/1502/2911.htm)：项目介绍、主要课程、学制及学位；不是全学程方案。
- [冶金类英才试点班](https://yn.wust.edu.cn/info/1502/1301.htm)：项目介绍；不能替代普通冶金工程专业方案。
- [冶金工程](https://yn.wust.edu.cn/info/1502/1311.htm)：主要课程及专业介绍，没有各课程学分。
- [能源与动力工程](https://yn.wust.edu.cn/info/1502/1291.htm)：主要课程及专业介绍，没有各课程学分。
- [储能科学与工程](https://yn.wust.edu.cn/info/1502/1321.htm)：主要课程及专业介绍，没有各课程学分。

目录和原页保存为 `.cache/curricula-followup/yn.html` 与 `yn-7.html` 至 `yn-11.html`；完整标题、真实URL、保存路径见 `targets.json`。

## 机械：本科及规范/资源目录未列普通专业完整方案

[本科生教育目录](https://jxzdh.wust.edu.cn/jxgl/bksjy.htm)共18条（真实取得35905字节HTML），主要是转专业、外语考试、合作办学及拔尖计划通知，没有普通机械工程、机械电子、智能制造、测控、工业工程的完整方案。

继续真实读取[教学规范及评估](https://jxzdh.wust.edu.cn/jxgl/bksjy/jxgfjpg.htm)及[教学管理文件](https://jxzdh.wust.edu.cn/zyzx/jxglwj.htm)。前者的[2019香涛选专业、选导师和制定方案通知](https://jxzdh.wust.edu.cn/info.jsp?urltype=news.NewsContentUrl&wbtreeid=2023&wbnewsid=42242)原页只有通知标题和开头，未出现完整方案、PDF、DOC或附件下载入口。规范中的教学管理法规不计作方案。

旧机械学院名称与国际中澳项目搜索未取得新普通专业原件；中澳历史原件已在上一轮归档，不能借该方案提升普通机械工程覆盖。

## 管理：本科目录共17条，完整公开方案仍缺

[本科教学](https://som.wust.edu.cn/jxgl/bkjx.htm)真实取得30816字节HTML，共17条，主要为本科教学通知和2018年历史事项。没有工商管理、会计学、工程管理、物流管理、信管、大数据管理的完整方案文件。

[2026责任教授会议](https://som.wust.edu.cn/info/1311/25402.htm)明确2026版本科方案修订，但未附课程表；[2024迎评成果](https://www.wust.edu.cn/info/1531/435962.htm)明确修订8个本科专业方案，也未附原件。检索“培养方案+课程”多数命中MBA、MPAcc、MEM与学术研究生文件，均排除。

公开的[2023辅修报名通知](https://jwc.wust.edu.cn/info/1682/45422.htm)说明学生报名成功后，在本科教学综合管理系统“培养管理→辅修培养方案明细/辅修执行计划”查询。它只提供查询渠道，不能填补普通会计学或工商管理主修方案，也不能当作已取得辅修完整方案。

## 艺术：教学动态78条，全部6页检查

[教学动态](https://ysysj.wust.edu.cn/jxgl/jxdt.htm)共78条，依次读取首页及路径 `jxgl/jxdt/5.htm`、`4.htm`、`3.htm`、`2.htm`、`1.htm` 全部6页。未找到视觉传达、产品设计、环境设计或中意公共艺术的完整课程学分方案。

搜索中意项目仅命中[2025联合管理委员会会议](https://ysysj.wust.edu.cn/info/1411/24292.htm)讨论共同制定培养方案，以及已有环境设计研讨会；未公开完整附件。公共艺术通识课程、艺术教育年报和设计学研究生文件均不能替代中外合作本科项目方案。没有用意大利合作院校普通项目的课程表冒充武汉科技大学中意联合项目。

## 体育：教学教务34条，全部4页检查

[教学教务](https://tyxy.wust.edu.cn/jxgl/jxjw.htm)共34条，读取首页及 `jxgl/jxjw/3.htm`、`2.htm`、`1.htm` 全部4页，未列运动训练完整本科方案。原始目录含推免、补缓考、教学检查及硕士复试等事项。

[2025版方案论证会议](https://tyxy.wust.edu.cn/info/1041/17342.htm)与原有线索一致，没有完整课程表；不重复增加“已取得方案”数量。

## 进一步可用于页面的可靠查询来源

学校[2026–2027学年第一学期课程正选通知](https://jwc.wust.edu.cn/info/1371/50802.htm)明确：本科教学综合管理系统用于查询培养方案、课表、选课和成绩，并要求以系统信息为准。可将此链接作为公开完整方案缺失时的校内查询指引，不收集用户密码，不推断系统内方案版本，不算公开原件覆盖。

本轮搜索范围亦包含“本科培养方案汇编”“培养方案及教学计划”“材料成型+PDF”“机械工程+下载”“环境设计+下载”“冶金工程+课程设置表”与旧 `cy.wust.edu.cn`、学院/主站官方域名。零新增是实际检索结果，不把会议/介绍扩充为完整方案以填满覆盖数字。
