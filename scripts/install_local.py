#!/usr/bin/env python3
"""Install a verified local S0 build, preserving any previous app as a ZIP backup."""
import argparse
import ctypes
from datetime import datetime
import hashlib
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
parser.add_argument("--derived-data-path", type=Path, default=Path("build/DerivedData"),
                    help="Xcode derived data directory, relative to the repository or absolute")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
derived_data = args.derived_data_path.expanduser()
if not derived_data.is_absolute():
    derived_data = root / derived_data
source = derived_data.resolve() / "Build/Products" / args.configuration / "Right Click More.app"
target = Path.home() / "Applications/Right Click More.app"
expected_id = "com.yesn0w.rightclickmore"

platform_requirement = "Local installation requires a Mac with Apple silicon running macOS 15.0 or later."
macos_major = platform.mac_ver()[0].partition(".")[0]
if platform.system() != "Darwin" or not macos_major.isdecimal() or int(macos_major) < 15:
    raise SystemExit(platform_requirement)
arm64 = subprocess.run(["/usr/sbin/sysctl", "-in", "hw.optional.arm64"], capture_output=True, text=True)
if arm64.returncode != 0 or arm64.stdout.strip() != "1":
    raise SystemExit(platform_requirement)

def bundle_info(app):
    with (app / "Contents/Info.plist").open("rb") as stream:
        return plistlib.load(stream)

def validate_build(app):
    for bundle, config, identifier in (
        (app, "App-Info.plist", expected_id),
        (app / "Contents/PlugIns/RightClickMoreFinder.appex", "Finder-Info.plist", expected_id + ".finder"),
    ):
        info = bundle_info(bundle)
        expected = plistlib.loads((root / "Config" / config).read_bytes())
        if info.get("CFBundleIdentifier") != identifier:
            raise SystemExit(f"Unexpected bundle identifier: {bundle}")
        for key in ("CFBundleShortVersionString", "CFBundleVersion", "LSUIElement"):
            if info.get(key) != expected.get(key):
                raise SystemExit(f"Stale or incompatible build at {bundle}: {key}={info.get(key)!r}, "
                                 f"expected {expected.get(key)!r}. Rebuild or select --derived-data-path.")
    if not (app / "Contents/Resources/AppIcon.icns").is_file():
        raise SystemExit(f"AppIcon.icns is missing: {app}")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)

def manifest(app):
    return {str(path.relative_to(app)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in app.rglob("*") if path.is_file()}

print(f"Source: {source}", flush=True)
print(f"Destination: {target}", flush=True)
if not source.is_dir():
    raise SystemExit("Build the RightClickMore scheme first; expected app bundle is missing.")
if source.resolve() == target.resolve():
    raise SystemExit("The build source must differ from the installation destination.")
validate_build(source)
source_info = bundle_info(source)
print(f"Version: {source_info['CFBundleShortVersionString']} (build {source_info['CFBundleVersion']})", flush=True)
source_manifest = manifest(source)
target.parent.mkdir(parents=True, exist_ok=True)
if target.exists():
    if bundle_info(target).get("CFBundleIdentifier") != expected_id:
        raise SystemExit("The existing app at the destination has a different identifier; leaving it untouched.")
    executable = str(target / "Contents/MacOS/Right Click More")
    if subprocess.run(["pgrep", "-f", "^" + re.escape(executable) + "$"], stdout=subprocess.DEVNULL).returncode == 0:
        raise SystemExit("Quit Right Click More before replacing this local build.")
    backups = Path.home() / "Library/Application Support/RightClickMore/BuildBackups"
    backups.mkdir(parents=True, exist_ok=True)
    archive = backups / (datetime.now().strftime("%Y%m%d-%H%M%S-%f") + ".zip")
    subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(target), str(archive)], check=True)
    print(f"Previous app backup: {archive}", flush=True)

with tempfile.TemporaryDirectory(prefix=".rcm-install-", dir=target.parent) as temporary:
    staged = Path(temporary) / target.name
    subprocess.run(["ditto", str(source), str(staged)], check=True)
    validate_build(staged)
    if manifest(staged) != source_manifest:
        raise SystemExit("Staged files differ from the build; existing installation is intact.")
    exchanged = False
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
        exchanged = True
    else:
        staged.rename(target)
    try:
        validate_build(target)
        if manifest(target) != source_manifest:
            raise RuntimeError("Installed files differ from the verified build.")
    except (Exception, SystemExit):
        if exchanged:
            if rename_swap(bytes(staged), bytes(target), 0x00000002) != 0:
                raise OSError(ctypes.get_errno(), f"Restore failed; recover the previous app from {archive}")
            print("Installation verification failed; previous app restored.", flush=True)
        raise
print(f"Installed and verified: {target}", flush=True)
if args.launch:
    subprocess.run(["open", str(target)], check=True)
