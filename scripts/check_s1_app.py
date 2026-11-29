#!/usr/bin/env python3
"""Check production S1 model/views in a separately bundled app with isolated data."""
import argparse
import plistlib
from pathlib import Path
import re
import shutil
import subprocess

from check_fixture import check_fixture

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--derived-data-path", default="build/S1DerivedData")
parser.add_argument("--interactive", action="store_true", help="Keep the app open for visual and lifecycle checks")
args = parser.parse_args()
derived = Path(args.derived_data_path)
if not derived.is_absolute():
    derived = ROOT / derived
products = derived / "Build/Products/Debug"
if not (products / "libRightClickMoreCore.a").is_file():
    parser.error("Build the Debug Xcode scheme in the selected Derived Data directory first.")
output = ROOT / "build/evidence/s1-app-check"
bundle = output / "Right Click More S1 Check.app"
executable = bundle / "Contents/MacOS/S1Check"
if executable.exists() and subprocess.run(["pgrep", "-f", "^" + re.escape(str(executable))],
                                         stdout=subprocess.DEVNULL).returncode == 0:
    parser.error("The isolated check app is already running; quit it before rebuilding.")
executable.parent.mkdir(parents=True, exist_ok=True)
resources = bundle / "Contents/Resources"
resources.mkdir(exist_ok=True)
shutil.copytree(ROOT / "Sources/RightClickMoreCore/Resources/en.lproj", resources / "en.lproj", dirs_exist_ok=True)
source = (ROOT / "App/RightClickMoreApp.swift").read_text()
start = source.index("@main struct RightClickMoreApp: App {")
end = source.index("@MainActor final class AppDelegate")
delegate = output / "AppDelegateUnderTest.swift"
delegate.write_text(source[:start] + source[end:])
info = {"CFBundleIdentifier": "com.yesn0w.rightclickmore.s1-check", "CFBundleName": "Right Click More S1 Check",
        "CFBundleDisplayName": "Right Click More S1 Check", "CFBundleExecutable": "S1Check", "CFBundlePackageType": "APPL",
        "LSUIElement": True, "LSMultipleInstancesProhibited": True, "NSHighResolutionCapable": True}
icon = products / "Right Click More.app/Contents/Resources/AppIcon.icns"
if icon.is_file():
    shutil.copy2(icon, resources / "AppIcon.icns")
    info["CFBundleIconFile"] = "AppIcon"
(bundle / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
app_sources = ["AppModel", "PermissionCoordinator", "TerminalAdapter", "FinderPresenter", "SettingsView", "MenuBarMouseImage"]
command = ["xcrun", "swiftc", "-target", "arm64-apple-macos15.5", "-parse-as-library", "-I", str(products),
           "-L", str(products), "-lRightClickMoreCore"]
command += [str(ROOT / f"App/{name}.swift") for name in app_sources]
command += [str(delegate), str(ROOT / "Tests/RightClickMoreAppChecks/S1Check.swift"), "-o", str(executable)]
with (output / "build.log").open("w") as log:
    subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, check=True)
subprocess.run(["codesign", "--force", "--sign", "Apple Development: 东旭 张 (XDHFKZ3NWR)", str(bundle)], check=True)
evidence_names = ("app.log", "model-checks.json", "core-baseline.json", "keyboard-check.txt", "reopen-check.txt")
with check_fixture(output, evidence_names) as fixture:
    if args.interactive:
        print("Control file accepts: light, dark, minimum, normal, keyboard, reopen, quit", flush=True)
    with (fixture / "app.log").open("w") as log:
        subprocess.run([str(executable), str(fixture)] + (["--interactive"] if args.interactive else []),
                       stdout=log, stderr=subprocess.STDOUT, check=True)
    print((fixture / "model-checks.json").read_text())
    print((fixture / "core-baseline.json").read_text())
