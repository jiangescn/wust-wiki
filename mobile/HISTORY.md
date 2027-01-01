# 安卓版本与验收记录

开发和安装步骤见[移动端说明](README.md)，接口见[总册](migration/api.md)，正式分发见[发布流程](migration/cnb-release.md)。查某个版本时，请以该记录的设备、测试样本和验证范围为准。预览版编号只对应本地交付。

## 正式版

| 版本 | 主要变化 |
| --- | --- |
| [0.7.0](migration/release-0.7.0.md) | 切换账号时清理旧结果，重试时排除敏感输入 |
| [0.6.38](migration/archive/releases/release-0.6.38.md) | 应用内分段下载、续传和备用线路 |
| [0.6.37](migration/archive/releases/release-0.6.37.md) | 修复沁湖区域插座与空调电表配对 |
| [0.6.36](migration/archive/releases/release-0.6.36.md) | 个人成绩图表、平板卡片对齐和 CNB 下载 |
| [0.6.35](migration/archive/releases/release-0.6.35.md) | 钱包、消费看板、考试页面合并和平板布局 |
| [0.6.34](migration/archive/releases/release-0.6.34.md) | 转场和校园卡片样式 |
| [0.6.33](migration/archive/releases/release-0.6.33.md) | 首页编辑、课表和导航交互 |
| [0.6.32](migration/archive/releases/release-0.6.32.md) | 课程成绩统计、按楼栋关注洗衣机 |

## 预览与真机核对

需要追溯问题的处理顺序时，先看[预览问题队列](migration/archive/interface/preview-queue.md)。

| 功能 | 记录 |
| --- | --- |
| 外观与手势 | [Material 3 Expressive](migration/archive/interface/material-3-expressive.md) · [按压玻璃](migration/archive/interface/liquid-glass.md) · [首页编辑](migration/archive/interface/touch-home.md) · [高刷新率](migration/archive/platform/high-refresh-rate.md) |
| 底栏、课表与培养方案 | [导航编辑](migration/archive/interface/dock-plan.md) · [方案阅读](migration/archive/interface/dock-update.md) · [动效](migration/archive/interface/dock-motion.md) · [首页课表](migration/archive/interface/dock-agenda.md) |
| 手机反馈 | [2067](migration/archive/interface/device-2067.md) · [2068](migration/archive/interface/device-2068.md) · [2069 登录与包体](migration/archive/interface/dock-compact.md) · [2070 转场](migration/archive/interface/motion-2070.md) |
| 一卡通与钱包 | [2071 接口](migration/archive/services/campus-card-2071.md) · [2072 界面](migration/archive/services/campus-card-2072.md) · [2073 看板](migration/archive/services/campus-card-2073.md) · [2074 双表](migration/archive/services/campus-card-2074.md) · [2075 编辑与会话](migration/archive/services/campus-card-2075.md) |
| 文字显现与平板 | [2076](migration/archive/interface/motion-2076.md) · [2077 横屏](migration/archive/interface/tablet-2077.md) · [2078 逐页核对](migration/archive/interface/tablet-2078.md) |
| 首页考试与钱包 | [2079](migration/archive/interface/interaction-2079.md) · [2080](migration/archive/interface/interaction-2080.md) · [2081](migration/archive/interface/interaction-2081.md) |
| 成绩图表 | [2082](migration/archive/services/grades-2082.md) · [2083 平板](migration/archive/services/grades-2083.md) |

## 早期迁移

- **0.6.30 至 0.6.32**　[课程统计](migration/archive/services/course-stats-0.6.30.md) · [手机问题修正](migration/archive/services/phone-fixes-0.6.31.md) · [课表同步](migration/archive/services/auto-sync-0.6.32.md) · [体验分支验收](migration/archive/services/ux-0.6.32.md)
- **0.6.27 至 0.6.29**　[洗衣总览](migration/archive/services/laundry-0.6.27.md) · [安装包精简](migration/archive/platform/size-0.6.28.md) · [楼栋关注](migration/archive/services/laundry-building-0.6.29.md)
- **0.6.24 至 0.6.26**　[静默登录](migration/archive/platform/silent-login-0.6.24.md) · [现场定位](migration/archive/platform/silent-login-0.6.25.md) · [会话修复](migration/archive/platform/academic-session-0.6.26.md)
- **0.6.4 至 0.6.23**　这一阶段加入课程编辑、洗衣、主修进度和本机免密登录。相关实现见 [OTP](migration/otp-login.md)、[学校密钥](migration/school-passkey.md)和[宿舍验证](migration/dorm-verification.md)。
- **0.6.3**　[集成范围](migration/archive/platform/foundation-integration.md) · [统一认证与业务会话](migration/archive/platform/unified-0.6.3.md)
- **0.5.0 至 0.6.1**　[Swift 集成](migration/archive/platform/swift-0.5.0-integration.md) · [迁移计划](migration/archive/platform/dart-plan.md) · [Dart 集成](migration/archive/platform/dart-0.6.0-integration.md) · [手机回归](migration/archive/platform/dart-0.6.1-integration.md) · [滑块测量](migration/archive/platform/slider-0.6.1.md)

[旧版说明原文](https://github.com/jiangescn/wust-wiki/blob/9abbafe4e2d61096ae754786832a3f91d164d448/mobile/HISTORY.md)保留逐版说明、当时的构建命令和交付记录。
