#!/usr/bin/env python3
"""Check production S2 model/views with isolated data, optionally with production entitlements."""
import argparse
import json
from pathlib import Path
import plistlib
import shutil
import subprocess

from check_fixture import check_fixture

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--derived-data-path', default='build/S2DerivedData')
parser.add_argument('--interactive', action='store_true')
parser.add_argument('--signed-group', '--sandbox', dest='signed_group', action='store_true', help='Use production App Group entitlements')
parser.add_argument('--open-office', action='store_true', help='Open protected Office views in current default apps')
args = parser.parse_args()
derived = Path(args.derived_data_path)
if not derived.is_absolute():
    derived = ROOT / derived
products = derived / 'Build/Products/Debug'
output = ROOT / 'build/evidence/s2-app-check'
output.mkdir(parents=True, exist_ok=True)
bundle = output / ('Right Click More S2 Group Check.app' if args.signed_group else 'Right Click More S2 Check.app')
executable = bundle / 'Contents/MacOS/S2Check'
executable.parent.mkdir(parents=True, exist_ok=True)
resources = bundle / 'Contents/Resources'
resources.mkdir(exist_ok=True)
shutil.copytree(ROOT / "Sources/RightClickMoreCore/Resources/en.lproj", resources / "en.lproj", dirs_exist_ok=True)
shutil.copytree(ROOT / 'Sources/RightClickMoreCore/Resources/BlankDocuments', resources / 'BlankDocuments', dirs_exist_ok=True)
source = (ROOT / 'App/RightClickMoreApp.swift').read_text()
start = source.index('@main struct RightClickMoreApp: App {')
end = source.index('@MainActor final class AppDelegate')
delegate = output / 'AppDelegateUnderTest.swift'
delegate.write_text(source[:start] + source[end:])
info = {'CFBundleIdentifier': 'com.yesn0w.rightclickmore.s2-' + ('group-check' if args.signed_group else 'check'),
        'CFBundleName': 'Right Click More S2 Check', 'CFBundleExecutable': 'S2Check', 'CFBundlePackageType': 'APPL',
        'LSUIElement': True, 'NSHighResolutionCapable': True}
(bundle / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
command = ['xcrun', 'swiftc', '-target', 'arm64-apple-macos15.0', '-parse-as-library', '-I', str(products),
           '-L', str(products), '-lRightClickMoreCore']
command += [str(path) for path in sorted((ROOT / 'App').glob('*.swift')) if path.name != 'RightClickMoreApp.swift']
command += [str(delegate), str(ROOT / 'Tests/RightClickMoreAppChecks/S2Check.swift'), '-o', str(executable)]
with (output / 'build.log').open('w') as log:
    subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, check=True)
sign = ['codesign', '--force', '--sign', 'Apple Development: 东旭 张 (XDHFKZ3NWR)']
if args.signed_group:
    sign += ['--entitlements', str(ROOT / 'Config/App.entitlements')]
subprocess.run(sign + [str(bundle)], check=True)
evidence_names = ("app.log", "light.png", "dark-minimum-template.png")
with check_fixture(output, evidence_names) as fixture:
    command = [str(executable), str(fixture)]
    if args.signed_group:
        command += ['--signed-group']
    if args.interactive or args.open_office:
        command += ['--interactive']
        print("Close any external test documents or terminal tabs/windows, then quit the check app "
              "from its menu bar item to remove the temporary data.", flush=True)
    if args.open_office:
        command += ['--open-office']
    print('Running ' + str(bundle), flush=True)
    with (fixture / 'app.log').open('w') as log:
        subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, check=True)
    log_text = (fixture / 'app.log').read_text()
    for line in log_text.splitlines():
        if line.startswith('{'):
            result = json.loads(line)
            print(json.dumps(result, ensure_ascii=False, indent=2))
            (output / ('latest-group.json' if args.signed_group else 'latest.json')).write_text(json.dumps(result, indent=2))
