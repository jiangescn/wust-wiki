"""Names and byte-level checks shared by local builds and both release channels."""
from hashlib import file_digest
import os
from pathlib import Path
import re

MOBILE = Path(__file__).resolve().parents[1]
PACKAGE_NAME = "com.wustacm.wiki"
PUBLIC_BASE = "https://download.wust.club/wiki"
TARGETS = {"arm64-v8a": "android-arm64", "x86_64": "android-x64"}
ABIS = tuple(TARGETS)
BUILD_TOOLS = "36.0.0"
VERSION = r"[0-9]+\.[0-9]+\.[0-9]+"


def version_and_build(pubspec=MOBILE / "pubspec.yaml"):
    match = re.search(rf"^version: ({VERSION})\+([0-9]+)$", pubspec.read_text(encoding="utf-8"), re.M)
    if not match:
        raise ValueError(f"Expected version: X.Y.Z+N in {pubspec}")
    return match[1], int(match[2])


def sdk_tools():
    home = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    if not home:
        raise ValueError("Set ANDROID_HOME to the Android SDK folder.")
    return Path(home) / "build-tools" / BUILD_TOOLS


def built_apk(abi):
    return f"app-{abi}-release.apk"


def release_apk(version, abi):
    return f"WUST-Wiki-{version}-{abi}.apk"


def sha256_file(path):
    with path.open("rb") as content:
        return file_digest(content, "sha256").hexdigest()
