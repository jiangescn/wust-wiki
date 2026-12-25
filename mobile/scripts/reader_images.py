"""Exact public image versions shared by reader generation and the release feed."""
from hashlib import file_digest
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
INDEX = ROOT / 'mobile/android/app/src/main/assets/reader-images.properties'


def reader_images(public=ROOT / 'public'):
    images = {}
    for line in INDEX.read_text(encoding='ascii').splitlines():
        match = re.fullmatch(r'(images/campus/[a-z0-9-]+\.(?:jpg|png))=([0-9]+),([a-f0-9]{64})', line)
        if not match:
            raise ValueError('Invalid reader image entry')
        path, length, digest = match.groups()
        file = public / path
        with file.open('rb') as source:
            if (not 0 < int(length) <= 12 * 1024 * 1024 or
                    file.stat().st_size != int(length) or file_digest(source, 'sha256').hexdigest() != digest):
                raise ValueError(f'Update the reader image version before releasing {path}')
        images[path] = (file, int(length), digest)
    if set(images) != {'images/campus/huangjiahu-campus-map.jpg', 'images/campus/teach1.png'}:
        raise ValueError('Unexpected list of on-demand images')
    return images
