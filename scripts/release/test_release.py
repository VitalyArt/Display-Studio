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
