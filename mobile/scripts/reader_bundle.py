"""Canonical reader paths and decoded contents for APK verification."""
from hashlib import sha256
from zipfile import ZipFile

PREFIX = "assets/wiki-reader/"


def reader_asset_name(name):
    """Match the prefix applied to each path segment in the Android build."""
    return PREFIX + "r" + name.replace("/", "/r") + ".bin"


def _original_name(encoded):
    parts = encoded.removesuffix(".bin").split("/")
    if not encoded.endswith(".bin") or any(not p.startswith("r") for p in parts):
        raise ValueError("Unexpected reader asset name")
    return "/".join(p[1:] for p in parts)


def reader_manifest(archive, output=None, *, packed=True):
    """Return relative name -> SHA-256 for the generated ZIP or a packaged APK."""
    items = {}
    with ZipFile(archive) as package:
        for item in package.infolist():
            if item.is_dir():
                continue
            name = item.filename
            if packed:
                if name == "assets/wiki-reader.zip":
                    raise ValueError("Unexpected embedded reader ZIP")
                if not name.startswith(PREFIX):
                    continue
                name = _original_name(name.removeprefix(PREFIX))
            if any(p in ("", ".", "..") or "\\" in p or ":" in p for p in name.split("/")):
                raise ValueError("Unexpected reader asset name")
            if name in items:
                raise ValueError("Duplicate reader asset")
            items[name] = item
        if "app-reader.js" not in items or not any(p.endswith("/index.html") for p in items):
            raise ValueError("No offline article bundle")

        entries = {}
        for name, item in items.items():
            data = package.read(item)
            entries[name] = sha256(data).hexdigest()
            if output is not None:
                path = output / name
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("xb") as target:
                    target.write(data)
        return entries


def check_reader(apk, expected):
    actual = reader_manifest(apk)
    if actual.keys() != expected.keys():
        raise ValueError(f"Offline reader entry mismatch in {apk.name}")
    for name, digest in expected.items():
        if actual[name] != digest:
            raise ValueError(f"Offline reader changed in {apk.name}: {name}")
