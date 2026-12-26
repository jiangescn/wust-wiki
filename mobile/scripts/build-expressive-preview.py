'''Build the offline gallery from actual Flutter test renders.'''
import argparse
import base64
import subprocess
import json
from pathlib import Path

mobile = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--glass', action='store_true', help='Compare all three live styles and include the gesture recording')
parser.add_argument('--dock', action='store_true', help='Include navigation editing, the schedule menu and the training plan reader')
parser.add_argument('--touch', action='store_true', help='Compare home editing, colors and three current UI styles')
parser.add_argument('--transitions', action='store_true', help='Build the motion and campus style preview')
parser.add_argument('--ffmpeg', default='ffmpeg', help='Path to ffmpeg with libx264, used by --glass')
args = parser.parse_args()
args.touch |= args.dock
args.glass |= args.touch or args.transitions
current = mobile / "verification" / ("liquid" if args.glass else "expressive")
previous = mobile / "verification" / ("classic" if args.glass else "original")
plain = mobile / "verification/plain"
groups = {
    "主界面": {"home": "首页", "week": "周课表", "campus": "校园", "profile": "个人"},
    "课程": {"weeks": "切换教学周", "detail": "课程详情", "edit": "添加课程", "empty": "未同步课表"},
    "学习与生活": {"grades": "成绩查询", "gpa": "绩点计算", "countdown": "考试倒计时",
                 "tools": "更多工具", "times": "上课时间", "dorm": "查宿舍", "navigation": "武科大导航"},
    "偏好与登录": {"settings": "设置", "system": "系统配色示例", "login": "学校统一认证"},
}


if args.touch:
    current = mobile / "verification/touch"
    previous = mobile / "verification/touch-classic"
    plain = mobile / "verification/touch-plain"
    groups = {
        "首页与编辑": {"home": "首页", "tools": "编辑首页", "clocks": "时钟样式", "progress": "课程进度",
                       "exams": "考试范围", "select-exams": "手选考试", "custom": "编辑后的首页"},
        "配色与布局": {"theme": "全局主题", "areas": "分区配色", "rgb": "自选颜色", "color": "课表卡片底色",
                       "layout": "布局与动效", "painted": "自定义首页"},
        "主界面": {"week": "周课表", "campus": "校园", "profile": "个人"},
        "课程": groups["课程"],
        "学习与生活": {k: v for k, v in groups["学习与生活"].items() if k != "tools"},
        "偏好与登录": groups["偏好与登录"],
    }

if args.dock:
    current = mobile / "verification/dock"
    previous = mobile / "verification/dock-classic"
    groups["配色与布局"]["exam-palette"] = "考试强调色"
    groups["学习与生活"] = {"laundry": "洗衣机", "shuttle": "校车", **groups["学习与生活"]}
    groups["课程"] = {"course-style": "课表样式", "course-edit": "单科设置", **groups["课程"]}
    plain = mobile / "verification/dock-plain"
    groups = {
        "底栏与交互": {"dock": "底栏设置", "dock-add": "添加功能", "dock-sorted": "排序与隐藏",
                    "dock-pages": "切换页面", "switch": "拖动开关", "week-menu": "课表菜单"},
        "培养方案": {"plan": "课程设置总表", "plan-zoom": "缩放与列宽", "plan-scroll": "横纵滑动", "plan-detail": "课程详情",
                   "plan-prose": "方案正文", "all-plans": "所有培养方案"},
        **groups,
    }


if args.transitions:
    current = mobile / 'verification/transitions'
    previous = current / 'classic'
    plain = current / 'expressive'
    groups = {
        '动效': {'motion': '六种转场', 'scenes': '分场景设置', 'week-menu': '课表菜单'},
        '校园卡片': {'layout': '图标设置', 'campus': '左侧图标与底图', 'art': '单独显示底图', 'watermark': '仅底图的校园页'},
    }


def image(path):
    data = path.read_bytes()
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError(path)
    return "data:image/png;base64," + base64.b64encode(data).decode("ascii")


screens = []
for group, entries in groups.items():
    for key, label in entries.items():
        item = dict(group=group, key=key, label=label)
        for mode in ("light", "dark"):
            filename = f"{mode}-{key}.png"
            item[mode] = image(current / filename)
            if args.glass:
                item["plain" + mode] = image(plain / filename)
                if key != "system":
                    item["old" + mode] = image(previous / filename)
            elif key in ("home", "week", "weeks", "profile", "empty", "tools", "login", "settings") and (previous / filename).is_file():
                item["old" + mode] = image(previous / filename)
        screens.append(item)

gallery = Path(__file__).with_name("expressive-preview.html").read_text(encoding="utf-8")
if args.glass:
    count = int((current / 'frame-count.txt').read_text(encoding='ascii'))
    if count < 1 or any(not (current / 'frames' / f'{i:04d}.png').is_file() for i in range(count)):
        parser.error('Render motion frames with WIKI_PREVIEW_MOTION=true first.')
    rate_file = current / 'frame-rate.txt'
    fps = int(rate_file.read_text(encoding='ascii')) if rate_file.is_file() else 30
    if fps not in (30, 60):
        parser.error('Unexpected Flutter render frame rate')
    video = current / 'motion.mp4'
    subprocess.run([
        args.ffmpeg, '-hide_banner', '-v', 'error', '-y', '-framerate', str(fps),
        '-i', str(current / 'frames/%04d.png'), '-frames:v', str(count),
        '-an', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium',
        '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(video),
    ], check=True)
    subprocess.run([args.ffmpeg, '-v', 'error', '-xerror', '-i', str(video),
                    '-f', 'null', '-'], check=True)
    movie = "data:video/mp4;base64," + base64.b64encode(video.read_bytes()).decode('ascii')
    if gallery.count('/*VIDEO*/null') != 1:
        parser.error('Missing gallery video placeholder')
    gallery = gallery.replace('/*VIDEO*/null', json.dumps(movie))
    gallery = gallery.replace('Android · Material 3 Expressive', 'Android · Material 3 Expressive + 液态玻璃')
    gallery = gallery.replace('武科大 Wiki · Material 3 Expressive', '武科大 Wiki · 液态玻璃与经典界面')
    print(f'{count} frames, {video.stat().st_size:,} bytes in {video}')
if args.touch:
    gallery = (gallery.replace('Android · Material 3 Expressive + 液态玻璃', 'Android · 自定义首页与配色')
               .replace('武科大 Wiki · 液态玻璃与经典界面', '武科大 Wiki · 自定义首页与配色')
               .replace('悬浮导航、课程详情与风格切换', '首页拖动编辑、表盘、考试、配色与导航')
               .replace('玻璃明暗', '新版明暗')
               .replace('液态玻璃 · 浅色', '新版 · 浅色')
               .replace('液态玻璃 · 深色', '新版 · 深色')
               .replace('Material 3 Expressive + 液态玻璃', '新版 · 交互玻璃'))
if args.dock or args.transitions:
    # Keep the actual frames. Play the cropped menu at half speed so both
    # the transfer to the moving surface and the return can be inspected.
    first, stop = json.loads((current / 'menu-range.json').read_text(encoding='ascii'))
    if not (0 <= first < stop <= count):
        parser.error('Invalid menu frame range')
    menu = current / 'menu.mp4'
    subprocess.run([
        args.ffmpeg, '-hide_banner', '-v', 'error', '-y', '-framerate', str(fps // 2),
        '-start_number', str(first), '-i', str(current / 'frames/%04d.png'),
        '-frames:v', str(stop - first), '-an', '-vf', 'crop=iw:570:0:0',
        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
        '-movflags', '+faststart', str(menu),
    ], check=True)
    subprocess.run([args.ffmpeg, '-v', 'error', '-xerror', '-i', str(menu),
                    '-f', 'null', '-'], check=True)
    if gallery.count('/*MENU_VIDEO*/null') != 1:
        parser.error('Missing menu video placeholder')
    clip = "data:video/mp4;base64," + base64.b64encode(menu.read_bytes()).decode('ascii')
    gallery = gallery.replace('/*MENU_VIDEO*/null', json.dumps(clip))
    print(f'{stop - first} menu frames, {menu.stat().st_size:,} bytes in {menu}')
    version = next(line.split(':', 1)[1].split('+')[0].strip()
                   for line in (mobile / 'pubspec.yaml').read_text(encoding='utf-8').splitlines()
                   if line.startswith('version:'))
    gallery = (gallery.replace('Android · 自定义首页与配色', f'Android · {version} 预览')
                      .replace('自定义首页与配色', '底栏、玻璃交互与培养方案')
                      .replace('首页拖动编辑、表盘、考试、配色与导航', '底栏排序、开关、课表菜单与培养方案'))
if args.transitions:
    gallery = (gallery.replace('Android · Material 3 Expressive + 液态玻璃', f'Android · {version} 预览')
                      .replace('武科大 Wiki · 液态玻璃与经典界面', '武科大 Wiki · 转场与校园卡片')
                      .replace('悬浮导航、课程详情与风格切换', '六种转场、底栏跟手与课表菜单')
                      .replace('课表菜单开合与滑选 · 半速', '课表菜单开合 · 半速')
                      .replace('aspect-ratio:618/570', 'aspect-ratio:780/570')
                      .replace('aspect-ratio:412/892', 'aspect-ratio:390/844'))
output = current / "index.html"
output.write_text(gallery.replace("/*SCREENS*/[]", json.dumps(screens, ensure_ascii=False)), encoding="utf-8")
print(f"{len(screens)} screens, {output.stat().st_size:,} bytes in {output}")
