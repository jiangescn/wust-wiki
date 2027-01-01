"""Mirror a signed R2 Android release to CNB, then optionally switch the website.

Run on the publishing workstation after android-release.yml succeeds. Default
mode verifies public downloads only. No access token belongs in an argument.
"""
import argparse
import hashlib
import http.client
import importlib.util
import json
import os
import sys
from pathlib import Path
import re
import subprocess
import tempfile
import time
from urllib.parse import parse_qs, urlencode, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
from release_artifacts import ABIS, PACKAGE_NAME, PUBLIC_BASE as R2, VERSION, release_apk, sdk_tools


ROOT = Path(__file__).resolve().parents[2]
PROJECT = "wust-wiki/android"
RELEASES = f"/{PROJECT}/-/releases"
CNB = "https://cnb.cool" + RELEASES + "/download/"
SIGNER = "48ce6ec693dd0e9a6911b4041724bc273bb6cc65908a5633931f7fe5cd2cdbfa"
EXPRESSION = 'http.host eq "download.wust.club" and http.request.uri.path in {"/wiki" "/wiki/"}'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(content):
    return hashlib.sha256(content).hexdigest()


def request(host, method, path, *, token=None, data=None, accepted=(200,)):
    """Signed calls never follow redirects. Never log credentials or signed URLs."""
    require(path.startswith("/") and not path.startswith("//"), "Invalid API path")
    headers = {"User-Agent": "WUST-Wiki-release", "Accept": "application/json"}
    if token:
        require(host in ("api.cnb.cool", "api.cloudflare.com"), "Invalid API origin")
        headers["Authorization"] = "Bearer " + token
    if data is not None:
        data = json.dumps(data, ensure_ascii=False).encode()
        headers["Content-Type"] = "application/json"
    client = http.client.HTTPSConnection(host, timeout=45)
    try:
        client.request(method, path, body=data, headers=headers)
        response = client.getresponse()
        require(response.status in accepted, f"{host} {method} returned HTTP {response.status}")
        body = response.read()
        return json.loads(body) if body and response.status != 404 else None
    finally:
        client.close()


def manifest(version):
    require(re.fullmatch(VERSION, version), "Expected a version such as 0.6.35")
    info = request("download.wust.club", "GET", "/wiki/latest.json")
    require(info.get("packageName") == PACKAGE_NAME and
            info.get("schemaVersion") == 1 and info.get("versionName") == version and
            info.get("signerSha256") == SIGNER and set(info["artifacts"]) == set(ABIS),
            "Version, package, certificate or architectures differ from the live app feed")
    for abi, artifact in info["artifacts"].items():
        name = release_apk(version, abi)
        require(artifact["url"] == f"{R2}/{version}/{name}" and
                0 < artifact["size"] <= 512 * 1024 * 1024 and
                re.fullmatch("[0-9a-f]{64}", artifact["sha256"]), f"Invalid R2 metadata for {abi}")
    return info


def release_files(info, folder):
    files = {}
    lines = []
    for abi in ABIS:
        entry = info["artifacts"][abi]
        name = entry["url"].split("/")[-1]
        path = folder / name
        require(path.stat().st_size == entry["size"], f"Wrong size for {name}")
        content = path.read_bytes()
        require(digest(content) == entry["sha256"], f"Wrong digest for {name}")
        files[name] = content
        lines.append(entry["sha256"] + "  " + name + "\n")
    # The local bundle also includes source, verification notes and feed data.
    # Only the two APKs belong in the CNB checksum file.
    files[f"WUST-Wiki-{info['versionName']}-SHA256SUMS.txt"] = "".join(lines).encode()
    return files


def cnb_token():
    env = {k: v for k, v in os.environ.items()
           if not k.upper().startswith(("GIT_TRACE", "GIT_CURL_VERBOSE", "GCM_TRACE"))}
    result = subprocess.run(["git", "credential-wincred", "get"], env=env, timeout=15,
                            input=b"protocol=https\nhost=cnb.cool\nusername=cnb\n\n",
                            capture_output=True, check=True)
    values = dict(line.split(b"=", 1) for line in result.stdout.splitlines() if b"=" in line)
    require(values.get(b"username") == b"cnb" and values.get(b"password"),
            "Missing CNB credential in Windows Credential Manager")
    return values[b"password"].decode("ascii")


def upload(api, endpoint, name, content):
    params = {"asset_name": name, "size": len(content), "overwrite": False, "ttl": 0}
    links = api("POST", endpoint + "/asset-upload-url", data=params, accepted=(201,))
    upload_url = urlsplit(links["upload_url"])
    verify = urlsplit(links["verify_url"])
    require(upload_url.scheme == "https" and upload_url.netloc == "asset.cnb.cool" and
            verify.scheme == "https" and verify.netloc == "api.cnb.cool" and
            verify.path.startswith(endpoint + "/asset-upload-confirmation/"),
            "Unexpected CNB asset location")
    client = http.client.HTTPSConnection(upload_url.hostname, timeout=180)
    try:
        target = upload_url.path + "?" + upload_url.query
        client.request("PUT", target, body=content, headers={"Content-Type": "application/octet-stream"})
        response = client.getresponse()
        require(response.status in (200, 201, 204), f"Upload failed for {name}: HTTP {response.status}")
        response.read()
    finally:
        client.close()
    query = parse_qs(verify.query)
    query["ttl"] = ["0"]
    api("POST", verify.path + "?" + urlencode(query, doseq=True), accepted=(200, 201, 204))


def check_assets(release, tag, files):
    require(release["tag_name"] == tag and not release.get("prerelease"), "Unexpected CNB release")
    present = set()
    for item in release.get("assets") or []:
        name = item["name"]
        require(name in files and name not in present, "Unexpected or duplicate CNB attachment")
        require(not item.get("expired_at") and item["size"] == len(files[name]) and
                item["hash_algo"] == "sha256" and item["hash_value"] == digest(files[name]),
                f"Conflicting or expiring CNB attachment: {name}")
        present.add(name)
    return present


def notices_path(tag):
    # Historical tags keep their original notice at the repository root.
    name = "THIRD_PARTY_NOTICES.md"
    legacy = subprocess.run(
        ["git", "cat-file", "-e", f"refs/tags/{tag}:{name}"],
        cwd=ROOT, stderr=subprocess.DEVNULL,
    )
    return name if legacy.returncode == 0 else f"docs/{name}"


def sync_release(info, files):
    key = cnb_token()

    def api(method, path, **kwargs):
        return request("api.cnb.cool", method, path, token=key, **kwargs)

    version = info["versionName"]
    tag = "android-v" + version
    repo = api("GET", "/" + PROJECT)
    require(repo["visibility_level"] == "Public" and repo["path"] == PROJECT and
            not repo.get("freeze"), "CNB repository changed")
    # CNB may omit drafts from lookup by tag. Check the authenticated list first.
    recent = api("GET", RELEASES + "?page=1&page_size=50")
    matches = [r for r in recent if r["tag_name"] == tag]
    require(len(matches) <= 1, "Ambiguous CNB drafts")
    if matches:
        current = matches[0]
    else:
        current = api("GET", RELEASES + "/tags/" + tag, accepted=(200, 404))
        if not current or "id" not in current:
            checksums = f"WUST-Wiki-{version}-SHA256SUMS.txt"
            body = ("大多数手机请选择 `arm64-v8a.apk`，x86_64 模拟器请选择 `x86_64.apk`。\n\n"
                    "## 更新内容\n\n" + "\n\n".join(info["notes"].strip().splitlines()) +
                    f"\n\n## 校验与源码\n\n请用附件中的 `{checksums}` 核对 SHA-256。\n\n"
                    f"[对应版本源码](https://github.com/jiangescn/wust-wiki/tree/{tag}) · "
                    f"[第三方许可](https://github.com/jiangescn/wust-wiki/blob/{tag}/{notices_path(tag)})")
            current = api("POST", RELEASES, accepted=(201,), data={
                "tag_name": tag, "target_commitish": "main", "name": "武科大 Wiki " + version,
                "body": body, "draft": True, "prerelease": False,
            })
    rid = str(current["id"])
    require(rid.isdigit(), "Unexpected release identifier")
    endpoint = RELEASES + "/" + rid
    release = api("GET", endpoint)
    present = check_assets(release, tag, files)
    if release["draft"]:
        for name in files:
            if name not in present:
                upload(api, endpoint, name, files[name])
                print("Uploaded", name)
        release = api("GET", endpoint)
        require(check_assets(release, tag, files) == set(files), "Incomplete draft")
        require(manifest(version) == info, "R2 changed during upload")
        api("PATCH", endpoint, data={"draft": False, "prerelease": False, "make_latest": "true"},
            accepted=(200, 204))
    final = api("GET", RELEASES + "/latest")
    require(str(final["id"]) == rid and not final["draft"] and final["is_latest"] and
            check_assets(final, tag, files) == set(files), "CNB latest differs from the expected version")
    for item in final["assets"]:
        url = item.get("browser_download_url") or item.get("brower_download_url")
        require(url == CNB + tag + "/" + item["name"], "Unexpected public release URL")
    print("CNB metadata verified", tag)


def download(url, target, byte_range=None, first_redirect=None):
    """Run without .curlrc, auth headers or cookies. Do not expose CDN query strings."""
    args = ["curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
            "--max-redirs", "5", "--connect-timeout", "20", "--max-time", "240",
            "-H", "Accept-Encoding: identity", "-D", "-", "-o", str(target), "-w", "\n%{http_code}"]
    if byte_range:
        args.extend(["--range", f"{byte_range[0]}-{byte_range[1]}"])
    start = time.monotonic()
    result = subprocess.run([*args, url], capture_output=True, timeout=250)
    elapsed = time.monotonic() - start
    require(result.returncode == 0, f"Anonymous download failed for {target.name} (curl {result.returncode})")
    headers, _, code = result.stdout.decode("latin-1").rpartition("\n")
    require(code == ("206" if byte_range else "200"), f"Unexpected HTTP {code} for {target.name}")
    if first_redirect:
        # curl can include a proxy's "200 Connection established" preface.
        # Check status and Location on the same first redirect, not the CDN hop.
        blocks = re.split(r"\r?\n\r?\n", headers)
        first = next((b for b in blocks if re.match(r"HTTP/\S+ 3\d\d\b", b)), "")
        location = re.search(r"^Location:[ \t]*(.+)$", first, re.I | re.M)
        require(re.match(r"HTTP/\S+ 302\b", first) and location and
                location[1].strip() == first_redirect, "Unexpected website redirect")
    if byte_range:
        start, end, total = byte_range
        ranges = re.findall(r"^Content-Range:\s*bytes\s+(\d+)-(\d+)/(\d+)", headers, re.I | re.M)
        require(ranges and tuple(map(int, ranges[-1])) == byte_range and
                target.stat().st_size == end - start + 1, "Incorrect partial response")
    print(f"HTTP {code} {target.name} {target.stat().st_size:,} bytes {elapsed:.2f} s")
    return target.read_bytes()


def check_signature(apk):
    sdk = sdk_tools()
    signer = sdk / ("apksigner.bat" if os.name == "nt" else "apksigner")
    result = subprocess.run([str(signer), "verify", "--verbose", "--print-certs", str(apk)],
                            capture_output=True, timeout=60, check=True)
    certs = re.findall(rb"^Signer #\d+ certificate SHA-256 digest: ([0-9a-f]{64})", result.stdout, re.M)
    require(certs == [SIGNER.encode()] and
            b"Verified using v2 scheme (APK Signature Scheme v2): true" in result.stdout,
            "Invalid Android signing certificate")


def verify_cnb(info, files, work):
    prefix = CNB + "android-v" + info["versionName"] + "/"
    for name, content in files.items():
        dest = work / name
        require(download(prefix + name, dest) == content, f"Anonymous CNB file mismatch: {name}")
        if name.endswith(".apk"):
            check_signature(dest)
    name = info["artifacts"]["arm64-v8a"]["url"].split("/")[-1]
    data = files[name]
    offset = 512 * 1024
    resumed = download(prefix + name, work / "resume.part", (offset, len(data) - 1, len(data)))
    require(resumed == data[offset:], "CNB resumed bytes differ from the official APK")
    return prefix + name, data


def switch_redirect(info, target):
    """Only change the existing 302 rule for the two exact website paths."""
    location = Path(os.environ["LOCALAPPDATA"]) / "wust-wiki/Private/wiki_redirect_credential.py"
    spec = importlib.util.spec_from_file_location("wiki_redirect_credential", location)
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    key = helper.read_redirect_token()

    def cloudflare(method, path, data=None):
        doc = request("api.cloudflare.com", method, "/client/v4/" + path, data=data, token=key)
        require(doc["success"], "Cloudflare rejected the request")
        return doc["result"]

    zones = cloudflare("GET", "zones?name=wust.club")
    require(len(zones) == 1 and zones[0]["name"] == "wust.club", "Unexpected Cloudflare zone")
    root = f"zones/{zones[0]['id']}/rulesets/"
    rules_url = root + "phases/http_request_dynamic_redirect/entrypoint"
    before = cloudflare("GET", rules_url)
    matches = [x for x in before["rules"] if x["expression"] == EXPRESSION]
    require(len(matches) == 1, "Wiki redirect rule is missing or ambiguous")
    rule = matches[0]
    require(rule["action"] == "redirect" and rule["enabled"] and
            rule["action_parameters"]["from_value"]["status_code"] == 302, "Wiki rule has changed")
    dest = rule["action_parameters"]["from_value"]["target_url"]
    current = dest["value"]
    if current == target:
        print("Website already points to the verified CNB release.")
        return
    previous = re.fullmatch(re.escape(CNB) + r"android-v(" + VERSION +
                            r")/WUST-Wiki-\1-arm64-v8a\.apk", current)
    if previous:
        require(tuple(map(int, previous[1].split("."))) < tuple(map(int, info["versionName"].split("."))),
                "Refusing to move the CNB shortcut backwards")
    else:
        require(current == info["artifacts"]["arm64-v8a"]["url"], "Existing website target is unexpected")
    require(manifest(info["versionName"]) == info, "R2 changed before redirect update")
    keys = ("action", "expression", "description", "enabled", "action_parameters", "ref", "logging")
    dest["value"] = target
    payload = {k: rule[k] for k in keys if k in rule}
    cloudflare("PATCH", root + before["id"] + "/rules/" + rule["id"], payload)
    after = cloudflare("GET", rules_url)

    def comparable(ruleset):
        return [(row["id"], [row.get(k) for k in keys]) for row in ruleset["rules"]]

    require(comparable(before) == comparable(after), "Unexpected redirect rules after update")
    print("Website redirect switched to", target)


def verify_website(public, arm, work):
    expected = digest(arm)
    for suffix, name in (("", "website.apk"), ("/", "website-slash.apk")):
        content = download(R2 + suffix, work / name, first_redirect=public)
        require(digest(content) == expected, f"Website APK mismatch for {name}")
    part = download(R2 + "/", work / "website.part", byte_range=(0, 65535, len(arm)),
                    first_redirect=public)
    require(part == arm[:65536], "Trailing slash shortcut range mismatch")
    print("Both website redirects and SHA-256 verified:", expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="Already released version on the production R2 feed")
    parser.add_argument("--source-dir", type=Path, default=ROOT / "dist/android")
    parser.add_argument("--publish", action="store_true", help="Create or finish the matching draft on CNB")
    parser.add_argument("--switch", action="store_true", help="Switch the website after anonymous verification")
    parser.add_argument("--verify-website", action="store_true", help="Also verify both current website shortcuts")
    args = parser.parse_args()
    info = manifest(args.version)
    files = release_files(info, args.source_dir)
    if args.publish:
        sync_release(info, files)
    with tempfile.TemporaryDirectory(prefix="wust-cnb-") as folder:
        work = Path(folder)
        public, arm = verify_cnb(info, files, work)
        if args.switch:
            switch_redirect(info, public)
        if args.switch or args.verify_website:
            verify_website(public, arm, work)
        require(manifest(args.version) == info, "The app update feed changed")
        print("Verified", public)


if __name__ == "__main__":
    main()
