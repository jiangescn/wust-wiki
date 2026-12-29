"""Collect and verify the current official Android release. No credentials or writes to remote services."""
import argparse
from hashlib import file_digest
from importlib import import_module
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

# Use the release jobs' actual validators and Android download transport.
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
cnb = import_module("publish-cnb")
r2 = import_module("publish-update")


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(path):
    with path.open("rb") as content:
        return file_digest(content, "sha256").hexdigest()


def reader(apk, output=None):
    """Compare both architectures by decoded asset name and content."""
    entries = {}
    with ZipFile(apk) as package:
        for item in package.infolist():
            if not item.filename.startswith("assets/wiki-reader/") or item.is_dir():
                continue
            encoded = item.filename.removeprefix("assets/wiki-reader/")
            parts = encoded.removesuffix(".bin").split("/")
            cnb.require(encoded.endswith(".bin") and all(p.startswith("r") and
                        p[1:] not in ("", ".", "..") and "\\" not in p and ":" not in p
                        for p in parts), "Unexpected reader asset name")
            name = "/".join(p[1:] for p in parts)
            cnb.require(name not in entries, "Duplicate reader asset")
            data = package.read(item)
            entries[name] = cnb.digest(data)
            if output is not None:
                path = output / name
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("xb") as file:
                    file.write(data)
    cnb.require("app-reader.js" in entries and any(p.endswith("/index.html") for p in entries),
                "No offline article bundle")
    return entries


def collect(output, previous):
    version, build = re.search(r"^version: (\d+\.\d+\.\d+)\+(\d+)$",
                               (HERE.parent / "pubspec.yaml").read_text(encoding="utf-8"), re.M).groups()
    info = cnb.manifest(version)
    cnb.require(not output.exists(), "Select a new output directory")
    sdk = Path(os.environ["ANDROID_HOME"]) / "build-tools/36.0.0"

    def tool(name):
        path = shutil.which(name, path=str(sdk))
        cnb.require(path, f"Missing {name} in Android SDK Build Tools 36.0.0")
        return path

    aapt, signer, align = (tool(name) for name in ("aapt", "apksigner", "zipalign"))
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as work:
        work = Path(work)
        staged = work / "checked"
        for abi, offset in (("arm64-v8a", 2000), ("x86_64", 4000)):
            entry = info["artifacts"][abi]
            cnb.require(entry["versionCode"] == int(build) + offset and entry["minSdk"] == 24,
                        f"Unexpected version code or minimum SDK for {abi}")
            if previous:
                cnb.require(previous["signerSha256"] == info["signerSha256"] and
                            previous["packageName"] == info["packageName"] and
                            previous["artifacts"][abi]["versionCode"] < entry["versionCode"],
                            f"Upgrade continuity check failed for {abi}")
            apk = work / f"app-{abi}-release.apk"
            r2.download_public(entry["url"], apk)
            cnb.require(apk.stat().st_size == entry["size"] and digest(apk) == entry["sha256"],
                        f"Public APK differs from manifest for {abi}")
            cnb.check_signature(apk)
            subprocess.run([align, "-c", "-P", "16", "4", apk], check=True)
            subprocess.run([sys.executable, "-B", HERE / "verify-apk.py", apk], check=True)
        r2.stage(argparse.Namespace(apk_dir=work, output=staged, tag=f"android-v{version}",
                 notes=HERE.parent / "release-notes.txt", aapt=aapt, apksigner=signer, allow_debug=False))
        cnb.require(read(staged / "latest.json") == info, "Release metadata differs from this checkout")
        for _, _, image in r2.image_artifacts():
            r2.verify_file(image)
        arm = reader(staged / f"WUST-Wiki-{version}-arm64-v8a.apk", staged / "reader")
        other = reader(staged / f"WUST-Wiki-{version}-x86_64.apk")
        cnb.require(arm == other, "Offline articles differ across architectures")
        r2.verify_manifest(info)
        cnb.require(not output.exists(), "Output directory was created during verification")
        staged.rename(output)
        print(f"Verified Android {version}, both architectures and {len(arm)} reader assets in {output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="New directory for verified artifacts")
    parser.add_argument("--previous", type=Path, help="Previous trusted latest.json for upgrade checks")
    args = parser.parse_args()
    collect(args.output.resolve(), read(args.previous) if args.previous else None)
