"""Package local Android APKs with the complete corresponding project source."""
from pathlib import Path
import argparse
import hashlib
import re
import shutil
import subprocess
import sys
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
modes = parser.add_mutually_exclusive_group()
modes.add_argument('--preview', action='store_true', help='Package the motion preview with the offline gallery and demo')
modes.add_argument('--card-preview', action='store_true', help='Package the campus card preview with read-only query verification')
root = Path(__file__).resolve().parents[2]
parser.add_argument('--verification', type=Path, default=root / 'mobile/foundation-integration.md',
                    help='Verification record corresponding to the packaged APKs')
parser.add_argument('--reader-ref', help='Include the source delta for a separately generated offline site in a preview source archive')
args = parser.parse_args()
is_preview = args.preview or args.card_preview
if args.reader_ref and not is_preview:
    parser.error('--reader-ref applies to the preview source archive only.')
version = re.search(r'^version: ([^+]+)', (root / 'mobile/pubspec.yaml').read_text(encoding='utf-8'), re.M).group(1)
output = root / 'dist/android'
output.mkdir(parents=True, exist_ok=True)
if args.preview:
    version += '-m3e-dock.6'
elif args.card_preview:
    version += '-campus-card.11'
name = 'WUST-Wiki-' + version
built = root / 'mobile/build/app/outputs/flutter-apk'
reader_delta = b''
reader_path = 'mobile/android/app/src/main/assets/wiki-reader.zip'
if args.reader_ref:
    # Keep changes confined to the source delivery. A separate site build can
    # provide matching reader assets without overwriting the active web tree.
    git = ['git', '-C', str(root), '-c', 'core.safecrlf=false']
    rev = subprocess.check_output([*git, 'rev-parse', '--verify', '--end-of-options',
                                   args.reader_ref + '^{commit}'], text=True).strip()
    reader_delta = subprocess.check_output([
        *git, 'diff', '--no-color', '--no-ext-diff', '--no-textconv', '--binary',
        '-R', rev, '--', 'app', 'content', 'public', 'nuxt.config.ts', 'package.json',
        'pnpm-workspace.yaml', 'pnpm-lock.yaml', 'patches', 'server', 'scripts',
        'tsconfig.json', 'content.config.ts', 'blog.config.ts', 'vendor',
    ])
    if reader_delta:
        subprocess.run([*git, 'apply', '--check', '-'], input=reader_delta, check=True)
artifacts = []
apks = [('', 'app-release.apk'), ('-arm64-v8a', 'app-arm64-v8a-release.apk'), ('-x86_64', 'app-x86_64-release.apk')]
report = root / 'mobile/migration/motion-2070.md' if args.preview else args.verification
if args.card_preview:
    report = root / 'mobile/migration/interaction-2081.md'
    if not report.is_file():
        parser.error('Missing campus card verification record.')
    subprocess.run([sys.executable, str(root / 'mobile/scripts/verify-apk.py'),
                    *(str(built / filename) for _, filename in apks)], check=True)
gallery = root / 'mobile/verification/transitions/index.html'
motion = gallery.with_name('motion.mp4')
menu_motion = gallery.with_name('menu.mp4')
if args.preview and not all(f.is_file() for f in (gallery, motion, menu_motion, report)):
    parser.error('Render tests/transition_preview.dart with WIKI_CAPTURE_MOTION=true and run build-expressive-preview.py --transitions first.')


def contains(manifest, value):
    return any(value.encode(encoding) in manifest for encoding in ('utf-16-le', 'utf-8'))


# Both build modes share Gradle's output directory. Check all three before copying
# any APK so stale splits cannot be delivered as the other application.
for _, filename in apks:
    with zipfile.ZipFile(built / filename) as apk:
        manifest = apk.read('AndroidManifest.xml')
        if args.card_preview:
            for asset in ('common.onnx', 'charset.json', 'manifest.json', 'LICENSE-ddddocr.txt'):
                if apk.read('assets/campus-card/' + asset) != (root / 'assets/campus-card' / asset).read_bytes():
                    parser.error(f'Campus card asset changed in {filename}: {asset}')
        if is_preview:
            with zipfile.ZipFile(root / reader_path) as reader:
                assets = {
                    'assets/wiki-reader/r' + item.filename.replace('/', '/r') + '.bin': item
                    for item in reader.infolist() if not item.is_dir()
                }
                packed = {key for key in apk.namelist() if key.startswith('assets/wiki-reader/')}
                if not assets or packed != assets.keys() or 'assets/wiki-reader.zip' in apk.namelist():
                    parser.error(f'Offline reader entry mismatch in {filename}.')
                for key, item in assets.items():
                    if apk.read(key) != reader.read(item):
                        parser.error(f'Offline reader changed in {filename}: {item.filename}')
    if contains(manifest, 'com.wustacm.wiki.preview') != is_preview or not contains(manifest, 'com.wustacm.wiki'):
        parser.error(f'{filename} has the wrong application ID for this package.')
    if is_preview and not contains(manifest, version):
        parser.error(f'Rebuild {filename} for preview version {version}.')
for suffix, filename in apks:
    target = output / (name + suffix + '.apk')
    shutil.copyfile(built / filename, target)
    artifacts.append(target)

def repository_files(directory):
    git = ['git', '-c', 'safe.directory=' + str(directory), '-C', str(directory)]
    raw = subprocess.check_output([
        *git, 'ls-files', '--cached', '--others', '--exclude-standard', '-z',
    ])
    ignored = subprocess.run(
        [*git, 'check-ignore', '--no-index', '--stdin', '-z'],
        input=raw,
        stdout=subprocess.PIPE,
    )
    if ignored.returncode not in (0, 1):
        ignored.check_returncode()
    ignored_paths = set(ignored.stdout.split(b'\0'))
    return [
        directory / path.decode('utf-8')
        for path in raw.split(b'\0')
        if path and path not in ignored_paths
    ]

folders = {'app', 'content', 'docs', 'vendor', 'patches', 'licenses', 'mobile', 'scripts', 'server', 'deploy', 'templates', 'tools', 'public'}
root_files = {'README.md', 'AGENTS.md', 'THIRD_PARTY_NOTICES.md', '.gitignore', '.env.example', 'package.json',
              'pnpm-lock.yaml', 'pnpm-workspace.yaml', 'nuxt.config.ts', 'tsconfig.json', 'content.config.ts', 'blog.config.ts'}
files = {path for path in repository_files(root) if path.is_file() and not path.is_symlink()
         and (path.relative_to(root).parts[0] in folders or path.relative_to(root).as_posix() in root_files)}
# The independent card model is shared by Android and the Node backend.
# Restrict the extra source directory to these reproducible, credential-free assets.
card_assets = root / 'assets/campus-card'
for asset in ('common.onnx', 'charset.json', 'manifest.json', 'LICENSE-ddddocr.txt'):
    path = card_assets / asset
    if not path.is_file() or path.is_symlink():
        parser.error(f'Missing campus card model source asset: {asset}')
    files.add(path)
if args.card_preview:
    files.add(card_assets / 'README.md')
excluded = {'.git', '.cache', '.data', '.dart_tool', '.gradle', '.kotlin', '.qa', '.nuxt', '.output', 'node_modules',
            '.pnpm-store', '__pycache__', 'build', 'dist', 'generated', 'jniLibs'}
source = output / (name + '-source.zip')
with zipfile.ZipFile(source, 'w', zipfile.ZIP_DEFLATED) as archive:
    for path in sorted(files):
        relative = path.relative_to(root)
        if excluded.intersection(relative.parts) or path.suffix in {'.log', '.apk', '.aab', '.keystore', '.jks', '.key', '.p12', '.pfx'} or path.name == 'local.properties':
            continue
        if path.name.startswith('.env') and path.name != '.env.example':
            continue
        if path.name == 'slider-location-isolation.png':
            continue  # Live public CAPTCHA image is a diagnosis artifact, not app source.
        archive.write(path, Path('wust-wiki') / relative)
    # Preview recipients need the exact reader input even when the web
    # sources are already in this working tree and no separate ref is needed.
    if is_preview:
        if ('wust-wiki/' + reader_path) not in archive.namelist():
            archive.write(root / reader_path, 'wust-wiki/' + reader_path)
        if reader_delta:
            archive.writestr('wust-wiki/reader-site.patch', reader_delta)
artifacts.append(source)
verification = output / (name + '-verification.md')
shutil.copyfile(report, verification)
if args.preview:
    preview = output / (name + '-preview.html')
    shutil.copyfile(gallery, preview)
    artifacts.append(preview)
    demo = output / (name + '-motion.mp4')
    shutil.copyfile(motion, demo)
    artifacts.append(demo)
    menu_demo = output / (name + '-menu.mp4')
    shutil.copyfile(menu_motion, menu_demo)
    artifacts.append(menu_demo)
artifacts.append(verification)
checksums = []
for path in artifacts:
    checksums.append(hashlib.sha256(path.read_bytes()).hexdigest() + '  ' + path.name)
    print(path.name, path.stat().st_size)
(output / (name + '-SHA256SUMS.txt')).write_text('\n'.join(checksums) + '\n', encoding='utf-8')
