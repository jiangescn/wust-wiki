# 交互预览 2079

2026-12-27 · 0.6.34-campus-card.9 · Android 预览版 `com.wustacm.wiki.preview`

## 使用和验证

| 入口 | 操作和结果 |
| --- | --- |
| 首页 → 考试 | 点开后收起，再点开。已有明细保持挂载，文字不会因开合重播。无箭头行也留出 20 个逻辑像素，日期、时间和倒计时对齐。资料或筛选变化仍会更新。 |
| 考试倒计时 → 已开考 | 开合复用已显示的项目。收起后明细不响应触摸，退出焦点和无障碍树，停止内部动画。 |
| 钱包 → 消费看板 | 切换周报、月报和上一期、下一期。保留滚动位置，余额和宿舍电费不重播。数据不足时，只在报表里等待查询，新日期下不沿用上期金额。 |
| 个人 → 配色与样式 → 动效 | 默认「经典翻页」。旧版保存的「跟随界面」与默认值相同，升级后均采用「经典翻页」。可重新选回「跟随界面」，之后会记住。其他已选全局转场、分场景选择、速度和玻璃开关保留。 |
| 首页 → 按住底栏「校园」 | 收到按下手势即可开始切页。松手不会再选一次，也可继续拖动改选。工具和页面切换菜单仍在松手时打开，取消手势不会误开。 |

## 实现

- **直接复用** `liquid_glass_widgets` 的 GlassTabBar 手势和弹簧、现有文字显现机制 ArchiveBatch、转场 PagePlane、账单分页和账号隔离。保留现有的经典、Material 3 Expressive 和交互玻璃外观。
- **必要适配** `lib/home_agenda.dart`、`lib/countdown.dart` 和 `lib/wiki_motion.dart` 把展开状态与数据变化分开，首次展开时挂载明细。只在切换时保留当前页内组件，退出页面后不做持久化。普通底栏和玻璃底栏均由 `lib/wiki_dock.dart` 区分页面按下、拖动和快捷操作。`lib/motion_preferences.dart` 处理转场默认项和旧配置。
- **自行实现** `lib/archive_motion.dart` 与 `lib/wiki_motion.dart` 使用同一条翻页边界裁切两侧透明卡片，避免文字叠印。`lib/campus_card/report_view.dart`、`lib/campus_card/report_actions.dart` 和 `lib/campus_card/page.dart` 保留滚动容器，局部更新报表。`lib/campus_card/report.dart` 按日期复用同一会话下已完整读取的账单，最多保留 10 份。单份数据须覆盖目标区间，不拼接不完整或不同批次的账单。主动刷新成功后使相交的旧区间失效。账号变化会清空缓存。

## 检查记录

- Flutter 3.50.4 全量测试 618 项通过。补充检查 3 项通过，涉及组件构建次数、一卡通本机模拟接口、培养方案手势。Android 发布构建单元测试 25 项通过。Dart 分析无错误和警告，保留现有 117 条 SDK 弃用提示。
- 4 场模拟考试连续展开、收起和重开，首次展开记录到 21 次 Text 构建，原数据重开为 0 次。320 逻辑像素宽度、正常及两倍字号检查了右侧对齐。检查了翻页中间帧、正反向互补裁切及系统预测返回的取消和确认。构建次数来自 Flutter 测试环境，不表示真机帧率。
- 三种界面核查了 390 × 844 窗口的看板滚动、缓存命中、跨期慢请求、相邻卡片的文字和请求次数。底栏测试在按住后 115 毫秒检查，三种界面均已选中校园。该数值为测试取样点。
- ARM64、x86_64 和通用包分别为 2079、4079、79。三包通过 Android 签名校验和 16 KB 对齐检查，与已装 2078 签名一致。ARM64 文件 SHA-256 为 `9fb761b0b9c09bc195c97dbf8c5ba34ffcab601c37cb24c3161e61dc5ee3b35e`。
- 在 V2454A 上覆盖安装 2079 并已打开主界面。系统报告升级前后应用 ID 和首次安装时间相同，装机文件校验值与 ARM64 交付包相同。交互测试使用模拟数据，真机核对限于安装和启动。未操作用户账号、考试和真实账单。正式版未变动。

## 本地复核

在 mobile 目录用项目现有的 Flutter 和 Android 工具链运行。

```powershell
$env:WIKI_ANDROID_PREVIEW = 'true'
flutter test --no-pub --concurrency=5
flutter test --no-pub tests/surface_probe.dart tests/plan_gestures.dart
dart analyze lib test tests
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64,android-x64
flutter build apk --release --no-pub --target-platform android-arm64,android-x64
.\android\gradlew.bat -p android --offline :app:testReleaseUnitTest --rerun '-Ptarget-platform=android-arm64,android-x64' '-Psplit-per-abi=true' '-Pandroid.onlyEnableUnitTestForTheTestedBuildType=false'
python scripts/package-android.py --card-preview
```
