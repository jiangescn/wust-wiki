"""Offline release checks. Use only synthetic data, no developer credentials."""
from importlib import import_module
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parent))
cnb = import_module("publish-cnb")
r2 = import_module("verify-r2")


class NoticeLinks(unittest.TestCase):
    def test_notice_location_follows_release_tag(self):
        for code, path in [(0, "THIRD_PARTY_NOTICES.md"), (128, "docs/THIRD_PARTY_NOTICES.md")]:
            with self.subTest(path=path), patch.object(cnb.subprocess, "run") as git:
                git.return_value.returncode = code
                self.assertEqual(cnb.notices_path("android-v1.0.0"), path)
                self.assertEqual(git.call_args.args[0][-1], "refs/tags/android-v1.0.0:THIRD_PARTY_NOTICES.md")


class ShortcutChecks(unittest.TestCase):
    target = "https://cnb.cool/example/release.apk"

    def download(self, status, location):
        def response(args, **kwargs):
            Path(args[args.index("-o") + 1]).write_bytes(b"apk")
            headers = (
                "HTTP/1.1 200 Connection established\r\n\r\n"
                f"HTTP/2 {status}\r\nlocation: {location}\r\n\r\n"
                "HTTP/2 302\r\nlocation: https://asset.cnb.cool/example\r\n\r\n"
                "HTTP/2 200\r\n\r\n\n200"
            )
            return subprocess.CompletedProcess(args, 0, headers.encode("ascii"))

        with TemporaryDirectory() as folder, patch.object(cnb.subprocess, "run", response):
            return cnb.download(cnb.R2, Path(folder) / "sample.apk", first_redirect=self.target)

    def test_redirect_after_proxy_tunnel(self):
        self.assertEqual(self.download(302, self.target), b"apk")

    def test_first_hop_must_be_a_temporary_redirect(self):
        with self.assertRaises(ValueError):
            self.download(301, self.target)

    def test_wrong_release(self):
        with self.assertRaises(ValueError):
            self.download(302, self.target + ".old")

    def test_full_download_for_both_paths_and_resume(self):
        full = b"x" * 65536 + b"end"
        with TemporaryDirectory() as folder, patch.object(
            cnb, "download", side_effect=[full, full, full[:65536]]
        ) as fetch:
            cnb.verify_website(self.target, full, Path(folder))
            first, second, part = fetch.call_args_list
            self.assertEqual([first.args[0], second.args[0]], [cnb.R2, cnb.R2 + "/"])
            for call in [first, second]:
                self.assertIsNone(call.kwargs.get("byte_range"))
                self.assertEqual(call.kwargs["first_redirect"], self.target)
            self.assertEqual(part.kwargs["byte_range"], (0, 65535, len(full)))

    def test_damaged_tail_of_slash_download(self):
        full = b"x" * 65536 + b"end"
        with TemporaryDirectory() as folder, patch.object(
            cnb, "download", side_effect=[full, full[:65536] + b"bad"]
        ):
            with self.assertRaises(ValueError):
                cnb.verify_website(self.target, full, Path(folder))


class ReaderChecks(unittest.TestCase):
    def test_consistent_decoded_names_and_contents(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            with ZipFile(root / "example.apk", "w") as archive:
                archive.writestr("assets/wiki-reader/rapp-reader.js.bin", b"code")
                archive.writestr("assets/wiki-reader/rcampus/rindex.html.bin", b"body")
                archive.writestr("other.bin", b"ignore")
            a = r2.reader(root / "example.apk", root / "reader")
            self.assertEqual(a, r2.reader(root / "example.apk"))
            self.assertEqual(len(a), 2)
            self.assertEqual((root / "reader/campus/index.html").read_bytes(), b"body")

    def test_invalid_path_is_rejected_before_extraction(self):
        for invalid in ("r../routside.bin", "r./rpage.bin", "rD:/rpage.bin", "rdir\\rpage.bin"):
            with self.subTest(invalid), TemporaryDirectory() as folder:
                root = Path(folder)
                with ZipFile(root / "example.apk", "w") as archive:
                    archive.writestr("assets/wiki-reader/" + invalid, b"unused")
                with self.assertRaises(ValueError):
                    r2.reader(root / "example.apk", root / "reader")
                self.assertFalse((root / "outside").exists())


if __name__ == "__main__":
    unittest.main()
