"""Build and verify a local Android preview from a generated Wiki site."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from reader_bundle import check_reader, reader_manifest
from release_artifacts import BUILD_TOOLS, PACKAGE_NAME, TARGETS, built_apk, sdk_tools

MOBILE = Path(__file__).resolve().parents[1]
ROOT = MOBILE.parent
PREVIEW = PACKAGE_NAME + ".preview"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--site", type=Path, default=ROOT / ".output/public",
                        help="Generated Wiki site. Defaults to .output/public.")
    parser.add_argument("--abi", choices=[*TARGETS, "both"], default="arm64-v8a")
    args = parser.parse_args()
    site = args.site.resolve()
    if not (site / "articles/index.html").is_file():
        parser.error("Generate the site first, or select a generated site with --site.")
    env = os.environ.copy()
    for key in ("ANDROID_KEYSTORE_PATH", "ANDROID_KEYSTORE_BASE64", "ANDROID_KEY_ALIAS",
                "ANDROID_KEY_PASSWORD", "ANDROID_STORE_PASSWORD"):
        env.pop(key, None)
    env.update(WIKI_ANDROID_PREVIEW="true", WIKI_READER_SITE=str(site))
    try:
        tools = sdk_tools()
    except ValueError as error:
        parser.error(str(error))
    aapt = shutil.which("aapt", path=str(tools))
    signer = shutil.which("apksigner", path=str(tools))
    flutter = shutil.which("flutter")
    if not all((flutter, aapt, signer)):
        parser.error(f"Install Flutter and Android SDK Build Tools {BUILD_TOOLS}.")

    def run(*cmd, cwd=MOBILE, capture=False):
        return subprocess.run(cmd, cwd=cwd, env=env, check=True, text=True,
                              encoding="utf-8", stdout=subprocess.PIPE if capture else None).stdout

    run("node", "--test", "mobile/scripts/card-assets.test.mjs", cwd=ROOT)
    run("node", "mobile/scripts/build-native-data.mjs", cwd=ROOT)
    run("node", "mobile/scripts/build-tools.mjs", cwd=ROOT)
    run(sys.executable, "-B", "-X", "utf8", "scripts/build-reader.py")
    run(flutter, "pub", "get", "--enforce-lockfile")
    abis = list(TARGETS) if args.abi == "both" else [args.abi]
    run(flutter, "build", "apk", "--release", "--no-pub", "--split-per-abi",
        "--target-platform=" + ",".join(TARGETS[abi] for abi in abis))
    expected_reader = reader_manifest(MOBILE / "android/app/src/main/assets/wiki-reader.zip", packed=False)
    packages = []
    for abi in abis:
        apk = MOBILE / "build/app/outputs/flutter-apk" / built_apk(abi)
        identity = re.search(r"^package: name='([^']+)' versionCode='(\d+)'",
                             run(aapt, "dump", "badging", apk, capture=True), re.M)
        if not identity or identity[1] != PREVIEW:
            raise SystemExit("Unexpected package name. No preview copied.")
        run(signer, "verify", apk)
        check_reader(apk, expected_reader)
        packages.append((apk, f"WUST-Wiki-preview-{identity[2]}-{abi}.apk"))
    run(sys.executable, "-B", "scripts/verify-apk.py", *(apk for apk, _ in packages))
    output = ROOT / ".cache/android-preview"
    output.mkdir(parents=True, exist_ok=True)
    for apk, name in packages:
        print(shutil.copyfile(apk, output / name))


if __name__ == "__main__":
    main()
