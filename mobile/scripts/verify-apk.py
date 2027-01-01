"""Verify native inventory of the delivered Dart-business APK, not build staging."""
from pathlib import Path
import hashlib
import json
import re
import sys
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from release_artifacts import ABIS, sha256_file


def payload_size(archive, total):
    """Compressed bytes, counting archive headers and signatures separately."""
    sizes = dict(reader=0, flutter=0, app=0, mlkit=0, other=0)
    for item in archive.infolist():
        name = item.filename
        if name == 'assets/wiki-reader.zip' or name.startswith('assets/wiki-reader/'):
            group = 'reader'
        elif name.endswith('/libflutter.so'):
            group = 'flutter'
        elif name.endswith('/libapp.so'):
            group = 'app'
        elif 'mlkit' in name.lower():
            group = 'mlkit'
        else:
            group = 'other'
        sizes[group] += item.compress_size
    sizes['apkOverhead'] = total - sum(sizes.values())
    return sizes


def verify_card_runtime(archive, native, dex):
    """Check the release APK, including names referenced only by native code."""
    assets = 'assets/campus-card/'
    if not any('onnxruntime' in name for name in native) and not any(
            name.startswith(assets) for name in archive.namelist()):
        return
    manifest = json.loads(archive.read(assets + 'manifest.json'))
    for filename, key in (('common.onnx', 'sha256'), ('charset.json', 'charsetSha256')):
        blob = archive.read(assets + filename)
        assert hashlib.sha256(blob).hexdigest() == manifest[key], f'Damaged card asset: {filename}'
    assert archive.read(assets + 'LICENSE-ddddocr.txt'), 'Missing card model license'
    for abi in {name.split('/')[1] for name in native if name.endswith('/libapp.so')}:
        assert f'lib/{abi}/libonnxruntime.so' in native, 'Card runtime missing for ' + abi
        jni = archive.read(f'lib/{abi}/libonnxruntime4j_jni.so')
        classes = set(re.findall(rb'ai/onnxruntime/[A-Za-z0-9_$]+', jni))
        assert b'ai/onnxruntime/TensorInfo' in classes, 'Unexpected card runtime'
        missing = sorted(name for name in classes if b'L' + name + b';' not in dex)
        assert not missing, f'R8 removed card runtime names used by {abi} JNI: {missing!r}'


for argument in sys.argv[1:]:
    path = Path(argument)
    with zipfile.ZipFile(path) as archive:
        native = sorted(name for name in archive.namelist() if name.startswith('lib/'))
        assert native, 'No native APK payload'
        forbidden = ('swift', 'foundation', 'wust', 'libicu', 'libdispatch', 'libblocksruntime')
        assert not any(any(word in Path(name).name.lower() for word in forbidden)
                       for name in native), 'Swift payload still packaged'
        assert all(name.split('/')[1] in ABIS for name in native)
        dex = b''.join(archive.read(name) for name in archive.namelist() if name.endswith('.dex'))
        assert b'Lcn/edu/wust/foundation/' not in dex, 'Legacy business bridge in DEX'
        verify_card_runtime(archive, native, dex)
        print(json.dumps({'file':path.name,'bytes':path.stat().st_size,
                          'sha256':sha256_file(path),
                          'compressedBytes':payload_size(archive, path.stat().st_size),
                          'native':native,'swiftPayload':False}, ensure_ascii=False))
