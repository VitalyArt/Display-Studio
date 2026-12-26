import unittest
from identity import resolve
from pages import snapshot


class Versions(unittest.TestCase):
    def test_channels(self):
        for tag, channel in [("v0.1.0-beta.1", "beta"), ("v0.1.0-beta.2", "beta"), ("v0.1.0", "stable")]:
            data = resolve({"GITHUB_REF_TYPE": "tag", "GITHUB_REF_NAME": tag, "GITHUB_RUN_NUMBER": "9"})
            self.assertEqual((data["version"], data["channel"], data["build"]), (tag[1:], channel, "13"))
        self.assertIn("+dev.01234567", resolve({"GITHUB_SHA": "0123456789"})["version"])

    def test_refuse_malformed(self):
        for tag in ["v1", "beta", "v1.0.0-beta.0", "v01.2.3", "v1.0.0-rc.1"]:
            with self.assertRaises(ValueError):
                resolve({"RELEASE_TAG": tag})

    def test_site(self):
        self.assertEqual(snapshot([{"draft": True}]), {})
        with self.assertRaises(KeyError):
            snapshot([dict(draft=False, prerelease=True, tag_name="v0.1.0-beta.1", assets=[])])

    def test_android_release_has_no_desktop_feed(self):
        self.assertEqual(snapshot([dict(draft=False, tag_name="android-v0.1.0-beta.1")]), {})

    def test_both_channels(self):
        def release(tag, channel):
            prefix = "Display-Studio-" + tag
            names = [prefix + ending for ending in
                     ("-arm64.dmg", "-linux-x86_64.tar.gz", "-linux-arm64.tar.gz")]
            if channel == "beta":
                names.append(prefix + "-android.apk")
                names.extend([prefix + "-linux-" + arch + ".deb" for arch in ("amd64", "arm64")])
            names.extend(["SHA256SUMS", channel + ".xml"])
            url = "https://github.com/VitalyArt/Display-Studio/releases/download/" + tag + "/"
            return dict(tag_name=tag, draft=False, prerelease=channel == "beta",
                        assets=[dict(name=n, browser_download_url=url + n) for n in names])
        data = snapshot([release("v0.1.1-beta.1", "beta"), release("v0.1.0", "stable")])
        self.assertIn("v0.1.0/", data["stable"]["mac"])
        self.assertIn("v0.1.1-beta.1/", data["beta"]["mac"])
        self.assertNotIn("android", data["stable"])
        self.assertTrue(data["beta"]["android"].endswith("/Display-Studio-v0.1.1-beta.1-android.apk"))
        self.assertNotIn("deb_amd64", data["stable"])
        for arch in ("amd64", "arm64"):
            self.assertTrue(data["beta"]["deb_" + arch].endswith("-linux-" + arch + ".deb"))
