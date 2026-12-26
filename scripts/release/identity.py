"""Single source of release metadata for local builds and Actions."""
import os
import plistlib
import re
import subprocess
import sys
from pathlib import Path


def resolve(env=None):
    env = os.environ if env is None else env
    ref = env.get("GITHUB_REF_NAME") if env.get("GITHUB_REF_TYPE") == "tag" else ""
    tag = env.get("RELEASE_TAG") or ref
    if tag:
        if ref and ref != tag:
            raise ValueError("Tag mismatch")
        if not re.fullmatch(r"v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-beta\.[1-9]\d*)?", tag):
            raise ValueError("Expected vX.Y.Z or vX.Y.Z-beta.N")
        version = tag[1:]
    else:
        sha = env.get("GITHUB_SHA") or subprocess.run(
            ["git", "rev-parse", "--verify", "HEAD"], capture_output=True, text=True
        ).stdout.strip() or "local"
        version = "0.1.0+dev." + sha[:8]
    channel = "beta" if "-" in version or not tag else "stable"
    return dict(version=version, build=str(4 + int(env.get("GITHUB_RUN_NUMBER", "1"))),
                tag=tag, channel=channel, base="Display-Studio-v" + version)


if __name__ == "__main__":
    data = resolve()
    if sys.argv[1:] == ["--plist"]:
        info = plistlib.loads(Path("macos/Info.plist").read_bytes())
        info.update(CFBundleVersion=data["build"], DisplayVersion=data["version"],
                    CFBundleShortVersionString=re.split("[-+]", data["version"])[0],
                    SUFeedURL="https://vitalyart.github.io/Display-Studio/updates/" + data["channel"] + ".xml",
                    SUEnableAutomaticChecks=bool(data["tag"]))
        Path("build/Display Studio.app/Contents/Info.plist").write_bytes(plistlib.dumps(info))
    else:
        print(data[sys.argv[1] if len(sys.argv) > 1 else "version"])
