#!/usr/bin/env python3
"""Install a verified local S0 build, preserving any previous app as a ZIP backup."""
import argparse
import ctypes
from datetime import datetime
import os
from pathlib import Path
import platform
import plistlib
import re
import subprocess
import tempfile
import signal

parser = argparse.ArgumentParser()
parser.add_argument("--launch", action="store_true")
parser.add_argument("--configuration", choices=("Debug", "Release"), default="Debug")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
source = root / "build/DerivedData/Build/Products" / args.configuration / "Right Click More.app"
target = Path.home() / "Applications/Right Click More.app"
expected_id = "com.yesn0w.rightclickmore"

if platform.mac_ver()[0].split(".")[:2] != ["15", "7"]:
    raise SystemExit("This local S0 installer is only validated for macOS 15.7.x.")

def bundle_id(app):
    with (app / "Contents/Info.plist").open("rb") as stream:
        return plistlib.load(stream)["CFBundleIdentifier"]

if not source.is_dir() or bundle_id(source) != expected_id:
    raise SystemExit("Build the RightClickMore scheme first; expected app bundle is missing.")
subprocess.run(["codesign", "--verify", "--deep", "--strict", str(source)], check=True)
target.parent.mkdir(parents=True, exist_ok=True)
if target.exists():
    if bundle_id(target) != expected_id:
        raise SystemExit("The existing app at the destination has a different identifier; leaving it untouched.")
    executable = str(target / "Contents/MacOS/Right Click More")
    if subprocess.run(["pgrep", "-f", re.escape(executable)], stdout=subprocess.DEVNULL).returncode == 0:
        raise SystemExit("Quit Right Click More before replacing this local build.")
    backups = Path.home() / "Library/Application Support/RightClickMore/BuildBackups"
    backups.mkdir(parents=True, exist_ok=True)
    archive = backups / (datetime.now().strftime("%Y%m%d-%H%M%S") + ".zip")
    subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(target), str(archive)], check=True)
    print(f"Previous app backup: {archive}")

with tempfile.TemporaryDirectory(prefix=".rcm-install-", dir=target.parent) as temporary:
    staged = Path(temporary) / target.name
    subprocess.run(["ditto", str(source), str(staged)], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(staged)], check=True)
    if target.exists():
        # Only stop this installed extension, never Finder or other extensions.
        extension = target / "Contents/PlugIns/RightClickMoreFinder.appex/Contents/MacOS/RightClickMoreFinder"
        matched = subprocess.run(["pgrep", "-f", "^" + re.escape(str(extension)) + "( |$)"],
                                 capture_output=True, text=True)
        for value in matched.stdout.split():
            try:
                os.kill(int(value), signal.SIGTERM)
            except ProcessLookupError:
                pass
        # Atomic exchange keeps a valid app at the fixed path throughout replacement.
        libc = ctypes.CDLL("/usr/lib/libSystem.B.dylib", use_errno=True)
        rename_swap = libc.renamex_np
        rename_swap.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint]
        rename_swap.restype = ctypes.c_int
        if rename_swap(bytes(staged), bytes(target), 0x00000002) != 0:  # RENAME_SWAP
            raise OSError(ctypes.get_errno(), "Atomic app replacement failed; previous app is intact")
    else:
        staged.rename(target)
print(f"Installed: {target}")
if args.launch:
    subprocess.run(["open", str(target)], check=True)
