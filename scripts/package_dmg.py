#!/usr/bin/env python3
"""Package only the signed Release app and installation instructions into a DMG."""
import hashlib
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
app = root / "build/DerivedData/Build/Products/Release/Right Click More.app"
if not app.is_dir():
    raise SystemExit("Build the Release configuration before packaging.")
info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
version = info["CFBundleShortVersionString"]
if info["CFBundleIdentifier"] != "com.yesn0w.rightclickmore" or not re.fullmatch(r"\d+\.\d+\.\d+", version):
    raise SystemExit("Unexpected app identity or version.")
extension = app / "Contents/PlugIns/RightClickMoreFinder.appex"
extension_info = plistlib.loads((extension / "Contents/Info.plist").read_bytes())
if (extension_info["CFBundleIdentifier"] != "com.yesn0w.rightclickmore.finder"
        or extension_info["CFBundleShortVersionString"] != version
        or extension_info["CFBundleVersion"] != info["CFBundleVersion"]):
    raise SystemExit("App and extension identities or versions do not match.")
subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
output = root / "build/releases"
output.mkdir(parents=True, exist_ok=True)
dmg = output / f"RightClickMore-{version}-arm64.dmg"
if dmg.exists():
    raise SystemExit(f"Refusing to replace existing package: {dmg}")
with tempfile.TemporaryDirectory(prefix="rcm-dmg-") as temporary:
    stage = Path(temporary)
    subprocess.run(["ditto", str(app), str(stage / app.name)], check=True)
    shutil.copyfile(root / "docs/INSTALL.zh-CN.txt", stage / "安装说明.txt")
    subprocess.run(["hdiutil", "create", "-volname", f"Right Click More {version}",
                    "-srcfolder", str(stage), "-format", "UDZO", "-fs", "HFS+", str(dmg)], check=True)
subprocess.run(["hdiutil", "verify", str(dmg)], check=True)
digest = hashlib.sha256(dmg.read_bytes()).hexdigest()
checksum = dmg.with_suffix(".dmg.sha256")
checksum.write_text(f"{digest}  {dmg.name}\n")
print(f"Package: {dmg}\nSHA-256: {digest}")
