"""Build the Pages snapshot from complete published releases, preserving both channels."""
import json
import subprocess
from pathlib import Path
from xml.etree import ElementTree as ET
from identity import resolve

repo = "VitalyArt/Display-Studio"


def snapshot(releases):
    channels = {}
    for release in releases:
        if release["draft"]:
            continue
        tag = release["tag_name"]
        if tag.startswith("android-v"):
            continue
        data = resolve({"RELEASE_TAG": tag})
        channel = data["channel"]
        if release["prerelease"] != (channel == "beta"):
            raise ValueError("Tag and release type disagree")
        if channel in channels:
            continue
        names = {a["name"]: a["browser_download_url"] for a in release["assets"]}
        files = {k: names[data["base"] + suffix] for k, suffix in
                 [("mac", "-arm64.dmg"), ("x64", "-linux-x86_64.tar.gz"), ("arm", "-linux-arm64.tar.gz")]}
        apk = data["base"] + "-android.apk"
        if apk in names:
            files["android"] = names[apk]
        for arch in ("amd64", "arm64"):
            package = data["base"] + "-linux-" + arch + ".deb"
            if package in names:
                files["deb_" + arch] = names[package]
        files.update(version=tag, checksum=names["SHA256SUMS"], feed=names[channel + ".xml"])
        if not all(url.startswith(f"https://github.com/{repo}/releases/download/{tag}/")
                   for key, url in files.items() if key != "version"):
            raise ValueError("Unexpected asset URL")
        channels[channel] = files
    return channels


if __name__ == "__main__":
    raw = subprocess.check_output(["gh", "api", "--paginate", "--slurp", f"repos/{repo}/releases"])
    channels = snapshot([r for page in json.loads(raw) for r in page])
    folder = Path("site/updates")
    folder.mkdir(exist_ok=True)
    for name, files in channels.items():
        target = folder / (name + ".xml")
        subprocess.run(["curl", "--retry", "3", "-fsSL", files["feed"], "-o", target], check=True)
        item = ET.parse(target).find("./channel/item/enclosure")
        if item is None or item.get("url") != files["mac"] or b"edSignature" not in target.read_bytes():
            raise ValueError("Invalid feed")
    Path("site/releases.json").write_text(json.dumps(channels))
