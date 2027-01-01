"""Collect and verify the current official Android release. No credentials or writes to remote services."""
import argparse
from importlib import import_module
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

# Use the release jobs' actual validators and Android download transport.
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from reader_bundle import reader_manifest as reader
from release_artifacts import BUILD_TOOLS, built_apk, release_apk, sdk_tools, sha256_file, version_and_build

cnb = import_module("publish-cnb")
r2 = import_module("publish-update")


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def collect(output, previous):
    version, build = version_and_build()
    info = cnb.manifest(version)
    cnb.require(not output.exists(), "Select a new output directory")
    sdk = sdk_tools()

    def tool(name):
        path = shutil.which(name, path=str(sdk))
        cnb.require(path, f"Missing {name} in Android SDK Build Tools {BUILD_TOOLS}")
        return path

    aapt, signer, align = (tool(name) for name in ("aapt", "apksigner", "zipalign"))
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as work:
        work = Path(work)
        staged = work / "checked"
        for abi, offset in (("arm64-v8a", 2000), ("x86_64", 4000)):
            entry = info["artifacts"][abi]
            cnb.require(entry["versionCode"] == build + offset and entry["minSdk"] == 24,
                        f"Unexpected version code or minimum SDK for {abi}")
            if previous:
                cnb.require(previous["signerSha256"] == info["signerSha256"] and
                            previous["packageName"] == info["packageName"] and
                            previous["artifacts"][abi]["versionCode"] < entry["versionCode"],
                            f"Upgrade continuity check failed for {abi}")
            apk = work / built_apk(abi)
            r2.download_public(entry["url"], apk)
            cnb.require(apk.stat().st_size == entry["size"] and sha256_file(apk) == entry["sha256"],
                        f"Public APK differs from manifest for {abi}")
            cnb.check_signature(apk)
            subprocess.run([align, "-c", "-P", "16", "4", apk], check=True)
            subprocess.run([sys.executable, "-B", HERE / "verify-apk.py", apk], check=True)
        r2.stage(argparse.Namespace(apk_dir=work, output=staged, tag=f"android-v{version}",
                 notes=HERE.parent / "release-notes.txt", aapt=aapt, apksigner=signer, allow_debug=False))
        cnb.require(read(staged / "latest.json") == info, "Release metadata differs from this checkout")
        for _, _, image in r2.image_artifacts():
            r2.verify_file(image)
        arm = reader(staged / release_apk(version, "arm64-v8a"), staged / "reader")
        other = reader(staged / release_apk(version, "x86_64"))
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
