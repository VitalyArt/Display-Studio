"""Sign the exact DMG and channel feed. Never pass the key on the command line."""
import os
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET
from identity import resolve

ns = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", ns)


def sign(*args):
    key = os.environ.get("SPARKLE_PRIVATE_KEY")
    options = ["--ed-key-file", "-"] if key else ["--account", "VitalyArt.DisplayStudio"]
    if not key and os.environ.get("CI"):
        raise RuntimeError("Missing signing key")
    return subprocess.check_output(["build/Sparkle/bin/sign_update", *options, *args],
                                   input=key, text=True).strip()


def main():
    data = resolve()
    if not data["tag"]:
        raise ValueError("Release tag required")
    folder = Path("release")
    dmg = folder / (data["base"] + "-arm64.dmg")
    signature = sign("-p", dmg)
    sign("--verify", dmg, signature)
    subprocess.run(["swift", "scripts/release/verify.swift", dmg, signature], check=True)
    root = ET.Element("rss", version="2.0")
    channel = ET.SubElement(root, "channel")
    ET.SubElement(channel, "title").text = "Display Studio"
    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = data["version"]
    for name, value in [("version", data["build"]), ("shortVersionString", data["version"]),
                        ("minimumSystemVersion", "14.0"), ("hardwareRequirements", "arm64")]:
        ET.SubElement(item, f"{{{ns}}}{name}").text = value
    url = f'https://github.com/VitalyArt/Display-Studio/releases/download/{data["tag"]}/{dmg.name}'
    ET.SubElement(item, "enclosure", {"url": url, "type": "application/octet-stream",
                  "length": str(dmg.stat().st_size), f"{{{ns}}}edSignature": signature})
    feed = folder / (data["channel"] + ".xml")
    ET.ElementTree(root).write(feed, encoding="utf-8", xml_declaration=True)
    sign(feed)
    sign("--verify", feed)


if __name__ == "__main__":
    main()
