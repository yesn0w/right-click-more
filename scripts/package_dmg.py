#!/usr/bin/env python3
# C7: Package the signed Release app, an /Applications drop link and a bilingual drag-to-install background into a DMG.
import argparse
import hashlib
import os
from pathlib import Path
import plistlib
import re
import shutil
import struct
import subprocess
import tempfile

WINDOW_LEFT = 220
WINDOW_BOTTOM_COCOA = 340
WINDOW_WIDTH = 600
WINDOW_HEIGHT = 360
TITLEBAR_HEIGHT = 28
APP_POSITION = (158, 166)
APPLICATIONS_POSITION = (442, 166)
ICON_SIZE = 112.0
TEXT_SIZE = 13.0
HFS_EPOCH_OFFSET = 2082844800

# C7: Render 1x and 2x Retina DMG background art with an arrow and bilingual Chinese-and-English drag prompt.
BACKGROUND_SWIFT = r"""
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
let pointW: CGFloat = 600
let pointH: CGFloat = 360

func topY(_ y: CGFloat) -> CGFloat {
    return pointH - y
}

for scale in [1, 2] {
    let pixelW = Int(pointW) * scale
    let pixelH = Int(pointH) * scale
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelW,
        pixelsHigh: pixelH,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fputs("Failed to allocate bitmap representation.\n", stderr)
        exit(1)
    }

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        fputs("Failed to create graphics context.\n", stderr)
        exit(1)
    }
    NSGraphicsContext.current = nsCtx
    let cg = nsCtx.cgContext
    cg.scaleBy(x: CGFloat(scale), y: CGFloat(scale))

    let canvasRect = NSRect(x: 0, y: 0, width: pointW, height: pointH)
    let bgTop = NSColor(srgbRed: 0.961, green: 0.971, blue: 0.988, alpha: 1.0)
    let bgBottom = NSColor(srgbRed: 0.914, green: 0.933, blue: 0.965, alpha: 1.0)
    NSGradient(starting: bgBottom, ending: bgTop)?.draw(in: canvasRect, angle: 90)

    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let glowColors = [
        CGColor(srgbRed: 0.11, green: 0.52, blue: 0.96, alpha: 0.08),
        CGColor(srgbRed: 0.11, green: 0.52, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let radial = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: 300, y: topY(172))
        cg.drawRadialGradient(radial, startCenter: center, startRadius: 0, endCenter: center, endRadius: 230, options: [])
    }

    let cardRect = NSRect(x: 48, y: topY(52 + 256), width: 504, height: 256)
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 24, yRadius: 24)
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -5),
        blur: 18,
        color: CGColor(srgbRed: 0.08, green: 0.16, blue: 0.30, alpha: 0.07)
    )
    NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.80).setFill()
    cardPath.fill()
    cg.restoreGState()

    NSColor(srgbRed: 0.08, green: 0.18, blue: 0.35, alpha: 0.08).setStroke()
    cardPath.lineWidth = 1.0
    cardPath.stroke()

    let arrowY = topY(168)
    let shaftStart: CGFloat = 260
    let shaftEnd: CGFloat = 335
    let tipX: CGFloat = 338
    let headBackX: CGFloat = 325.5
    let headHalfH: CGFloat = 9.5

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -1), blur: 7, color: CGColor(srgbRed: 0.08, green: 0.49, blue: 0.90, alpha: 0.22))

    cg.saveGState()
    cg.move(to: CGPoint(x: shaftStart, y: arrowY))
    cg.addLine(to: CGPoint(x: shaftEnd, y: arrowY))
    cg.setLineWidth(3.5)
    cg.setLineCap(.round)
    cg.replacePathWithStrokedPath()
    cg.clip()
    let shaftColors = [
        CGColor(srgbRed: 0.11, green: 0.52, blue: 0.95, alpha: 0.28),
        CGColor(srgbRed: 0.08, green: 0.48, blue: 0.90, alpha: 1.0)
    ] as CFArray
    if let shaftGrad = CGGradient(colorsSpace: colorSpace, colors: shaftColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            shaftGrad,
            start: CGPoint(x: shaftStart - 2, y: arrowY),
            end: CGPoint(x: tipX, y: arrowY),
            options: []
        )
    }
    cg.restoreGState()

    cg.setStrokeColor(CGColor(srgbRed: 0.08, green: 0.48, blue: 0.90, alpha: 1.0))
    cg.setLineWidth(3.5)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.move(to: CGPoint(x: headBackX, y: arrowY + headHalfH))
    cg.addLine(to: CGPoint(x: tipX, y: arrowY))
    cg.addLine(to: CGPoint(x: headBackX, y: arrowY - headHalfH))
    cg.strokePath()
    cg.restoreGState()

    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center

    let zhFont = NSFont(name: "PingFangSC-Semibold", size: 16.5) ?? NSFont.systemFont(ofSize: 16.5, weight: .semibold)
    let zhAttrs: [NSAttributedString.Key: Any] = [
        .font: zhFont,
        .foregroundColor: NSColor(srgbRed: 0.11, green: 0.15, blue: 0.22, alpha: 0.95),
        .kern: 1.2,
        .paragraphStyle: paragraph
    ]
    let zhText = NSAttributedString(string: "拖入", attributes: zhAttrs)
    let zhSize = zhText.size()
    zhText.draw(in: NSRect(x: (pointW - 160) / 2, y: topY(134) - zhSize.height / 2, width: 160, height: zhSize.height + 4))

    let enFont = NSFont.systemFont(ofSize: 12.5, weight: .medium)
    let enAttrs: [NSAttributedString.Key: Any] = [
        .font: enFont,
        .foregroundColor: NSColor(srgbRed: 0.35, green: 0.41, blue: 0.50, alpha: 0.90),
        .kern: 0.2,
        .paragraphStyle: paragraph
    ]
    let enText = NSAttributedString(string: "Drag to install", attributes: enAttrs)
    let enSize = enText.size()
    enText.draw(in: NSRect(x: (pointW - 160) / 2, y: topY(201) - enSize.height / 2, width: 160, height: enSize.height + 4))

    NSGraphicsContext.restoreGraphicsState()
    rep.size = NSSize(width: pointW, height: pointH)

    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG.\n", stderr)
        exit(1)
    }
    try png.write(to: outDir.appendingPathComponent("bg_\(scale)x.png"))
}
"""


def directory_size_bytes(directory: Path) -> int:
    total = 0
    for root_dir, _, files in os.walk(directory, followlinks=False):
        base = Path(root_dir)
        for name in files:
            path = base / name
            if not path.is_symlink():
                total += path.stat().st_size
    return total


def build_background_tiff(work_dir: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["/usr/bin/swift", "-", str(work_dir)], input=BACKGROUND_SWIFT, text=True, check=True)
    subprocess.run(
        [
            "/usr/bin/tiffutil",
            "-cathidpicheck",
            str(work_dir / "bg_1x.png"),
            str(work_dir / "bg_2x.png"),
            "-out",
            str(destination),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
    )


def pascal_string(text: str, capacity: int) -> bytes:
    encoded = text.encode("utf-8")[: capacity - 1]
    return bytes([len(encoded)]) + encoded + b"\x00" * (capacity - 1 - len(encoded))


def alias_tag(tag: int, payload: bytes) -> bytes:
    padded = payload + (b"\x00" if len(payload) % 2 else b"")
    return struct.pack(">hH", tag, len(payload)) + padded


def build_hfs_background_alias(volume_name: str, vol_ctime_unix: float, file_name: str,
                               file_cnid: int, file_ctime_unix: float) -> bytes:
    # C7: Encode a clean Carbon Alias v2 pointing to /.background.tiff on the HFS+ installer volume.
    vol_hfs_time = int(vol_ctime_unix) + HFS_EPOCH_OFFSET
    file_hfs_time = int(file_ctime_unix) + HFS_EPOCH_OFFSET

    tags = b"".join([
        alias_tag(0, volume_name.encode("utf-8")),
        alias_tag(16, struct.pack(">HIH", 0, vol_hfs_time, 0)),
        alias_tag(17, struct.pack(">HIH", 0, file_hfs_time, 0)),
        alias_tag(2, f"{volume_name}:{file_name}".encode("utf-8")),
        alias_tag(14, struct.pack(">H", len(file_name)) + file_name.encode("utf-16be")),
        alias_tag(15, struct.pack(">H", len(volume_name)) + volume_name.encode("utf-16be")),
        alias_tag(18, f"/{file_name}".encode("utf-8")),
        alias_tag(19, f"/Volumes/{volume_name}".encode("utf-8")),
        struct.pack(">hH", -1, 0),
    ])

    total_size = 150 + len(tags)
    header = struct.pack(
        ">4sHhh28sI2shI64sII4s4shhIH10s",
        b"\x00\x00\x00\x00",
        total_size,
        2,
        0,
        pascal_string(volume_name, 28),
        vol_hfs_time,
        b"H+",
        0,
        2,
        pascal_string(file_name, 64),
        file_cnid,
        file_hfs_time,
        b"\x00\x00\x00\x00",
        b"\x00\x00\x00\x00",
        -1,
        -1,
        0,
        0,
        b"\x00" * 10,
    )
    return header + tags


def encode_ds_record(filename: str, code: str, dtype: str, value: bytes) -> bytes:
    utf16 = filename.encode("utf-16be")
    head = struct.pack(">I", len(filename)) + utf16 + code.encode("ascii") + dtype.encode("ascii")
    if dtype == "blob":
        return head + struct.pack(">I", len(value)) + value
    return head + value


def build_ds_store(volume_name: str, app_name: str, mount_point: Path, bg_filename: str) -> bytes:
    # C7: Build a deterministic Finder .DS_Store with Icon View, Retina background and drag-to-install icon layout.
    vol_stat = mount_point.stat()
    bg_stat = (mount_point / bg_filename).stat()
    alias_bytes = build_hfs_background_alias(
        volume_name=volume_name,
        vol_ctime_unix=getattr(vol_stat, "st_birthtime", vol_stat.st_ctime),
        file_name=bg_filename,
        file_cnid=bg_stat.st_ino,
        file_ctime_unix=getattr(bg_stat, "st_birthtime", bg_stat.st_ctime),
    )

    outer_height = WINDOW_HEIGHT + TITLEBAR_HEIGHT
    bwsp = plistlib.dumps({
        "ContainerShowSidebar": False,
        "PreviewPaneVisibility": False,
        "ShowPathbar": False,
        "ShowSidebar": False,
        "ShowStatusBar": False,
        "ShowTabView": False,
        "ShowToolbar": False,
        "SidebarWidth": 180,
        "WindowBounds": f"{{{{{WINDOW_LEFT}, {WINDOW_BOTTOM_COCOA}}}, {{{WINDOW_WIDTH}, {outer_height}}}}}",
    }, fmt=plistlib.FMT_BINARY)

    icvp = plistlib.dumps({
        "arrangeBy": "none",
        "backgroundColorBlue": 0.976,
        "backgroundColorGreen": 0.953,
        "backgroundColorRed": 0.937,
        "backgroundImageAlias": alias_bytes,
        "backgroundType": 2,
        "gridOffsetX": 0.0,
        "gridOffsetY": 0.0,
        "gridSpacing": 100.0,
        "iconSize": ICON_SIZE,
        "labelOnBottom": True,
        "scrollPositionX": 0.0,
        "scrollPositionY": 0.0,
        "showIconPreview": False,
        "showItemInfo": False,
        "textSize": TEXT_SIZE,
        "viewOptionsVersion": 1,
    }, fmt=plistlib.FMT_BINARY)

    def iloc(pos: tuple[int, int]) -> bytes:
        return struct.pack(">II6s2s", pos[0], pos[1], b"\xff" * 6, b"\x00\x00")

    entries = [
        (".", "bwsp", "blob", bwsp),
        (".", "icvl", "type", b"icnv"),
        (".", "icvp", "blob", icvp),
        (".", "vSrn", "long", struct.pack(">I", 1)),
        ("Applications", "Iloc", "blob", iloc(APPLICATIONS_POSITION)),
        (app_name, "Iloc", "blob", iloc(APP_POSITION)),
    ]
    entries.sort(key=lambda item: (item[0].lower(), item[1]))

    leaf_payload = struct.pack(">II", 0, len(entries)) + b"".join(
        encode_ds_record(fn, code, dtype, val) for fn, code, dtype, val in entries
    )
    if len(leaf_payload) > 8192:
        raise RuntimeError(".DS_Store leaf node exceeded 8192 bytes.")
    leaf_block = leaf_payload.ljust(8192, b"\x00")

    dsdb_block = struct.pack(">IIIII", 2, 0, len(entries), 1, 0x1000).ljust(32, b"\x00")

    addrs = [0] * 256
    addrs[0] = 0x800 | 11
    addrs[1] = 0x20 | 5
    addrs[2] = 0x2000 | 13

    toc = struct.pack(">IB4sI", 1, 4, b"DSDB", 1)
    used_buckets = {0, 1, 2, 3, 4, 5, 11, 13, 31}
    freelists = []
    for power in range(32):
        if power in used_buckets:
            freelists.append(struct.pack(">I", 0))
        else:
            freelists.append(struct.pack(">II", 1, 1 << power))

    root_payload = (
        struct.pack(">II", 3, 0)
        + struct.pack(">256I", *addrs)
        + toc
        + b"".join(freelists)
    )
    root_block = root_payload.ljust(2048, b"\x00")

    arena = bytearray(16384)
    arena[0:32] = struct.pack(">4sIII16s", b"Bud1", 0x800, 0x800, 0x800, b"\x00" * 16)
    arena[0x20:0x40] = dsdb_block
    arena[0x800:0x1000] = root_block
    arena[0x2000:0x4000] = leaf_block
    return struct.pack(">I", 1) + bytes(arena)


parser = argparse.ArgumentParser()
parser.add_argument("--derived-data-path", type=Path, default=Path("build/DerivedData"),
                    help="Xcode derived data directory, relative to the repository or absolute")
parser.add_argument("--app-path", type=Path, default=None,
                    help="Signed Release app bundle path; defaults to <derived-data-path>/Build/Products/Release/Right Click More.app")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
if args.app_path is not None:
    app = args.app_path.expanduser()
    app = (root / app).resolve() if not app.is_absolute() else app.resolve()
else:
    derived_data = args.derived_data_path.expanduser()
    if not derived_data.is_absolute():
        derived_data = root / derived_data
    app = derived_data.resolve() / "Build/Products/Release/Right Click More.app"
print(f"Source: {app}", flush=True)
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
for actual, name in ((info, "App-Info.plist"), (extension_info, "Finder-Info.plist")):
    expected = plistlib.loads((root / "Config" / name).read_bytes())
    for key in ("CFBundleShortVersionString", "CFBundleVersion", "LSUIElement"):
        if actual.get(key) != expected.get(key):
            raise SystemExit(f"Stale or incompatible build: {name} {key}={actual.get(key)!r}, "
                             f"expected {expected.get(key)!r}. Rebuild or select --derived-data-path.")
if not (app / "Contents/Resources/AppIcon.icns").is_file():
    raise SystemExit("AppIcon.icns is missing from the Release app.")
print(f"Version: {version} (build {info['CFBundleVersion']})", flush=True)
subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
output = root / "build/releases"
output.mkdir(parents=True, exist_ok=True)
dmg = output / f"RightClickMore-{version}-arm64.dmg"
if dmg.exists():
    raise SystemExit(f"Refusing to replace existing package: {dmg}")

volume_name = f"Right Click More {version}"
bg_filename = ".background.tiff"
with tempfile.TemporaryDirectory(prefix="rcm-dmg-") as temporary:
    work = Path(temporary)
    work.chmod(0o755)
    stage = work / "stage"
    stage.mkdir(mode=0o755)
    stage.chmod(0o755)
    # C7: Stage only the app bundle, a link to /Applications and the hidden Retina background image.
    subprocess.run(["ditto", str(app), str(stage / app.name)], check=True)
    os.symlink("/Applications", stage / "Applications")
    bg_path = stage / bg_filename
    build_background_tiff(work, bg_path)
    bg_path.chmod(0o644)
    subprocess.run(["/usr/bin/chflags", "hidden", str(bg_path)], check=True)

    rw_dmg = work / "writable.dmg"
    size_mb = max(32, directory_size_bytes(stage) // (1024 * 1024) + 24)
    subprocess.run(
        [
            "hdiutil", "create",
            "-volname", volume_name,
            "-srcfolder", str(stage),
            "-megabytes", str(size_mb),
            "-format", "UDRW",
            "-fs", "HFS+",
            str(rw_dmg),
        ],
        check=True,
    )

    attached = subprocess.run(
        ["hdiutil", "attach", "-readwrite", "-noverify", "-noautoopen", "-plist", str(rw_dmg)],
        check=True,
        capture_output=True,
    )
    entities = plistlib.loads(attached.stdout).get("system-entities", [])
    mount_point = None
    device = None
    for entity in entities:
        if "mount-point" in entity:
            mount_point = Path(entity["mount-point"])
            device = entity["dev-entry"]
            break
    if mount_point is None or device is None:
        raise SystemExit("Failed to mount temporary writable DMG.")

    # C6: Always detach the temporary writable volume cleanly.
    try:
        mount_point.chmod(0o755)
        ds_bytes = build_ds_store(volume_name, app.name, mount_point, bg_filename)
        ds_file = mount_point / ".DS_Store"
        ds_file.write_bytes(ds_bytes)
        ds_file.chmod(0o644)
        shutil.rmtree(mount_point / ".Trashes", ignore_errors=True)
        subprocess.run(["/bin/sync"], check=True)
    finally:
        detached = subprocess.run(["hdiutil", "detach", device], capture_output=True)
        if detached.returncode != 0:
            subprocess.run(["hdiutil", "detach", "-force", device], check=True)

    subprocess.run(
        ["hdiutil", "convert", str(rw_dmg), "-format", "UDZO", "-imagekey", "zlib-level=9", "-o", str(dmg)],
        check=True,
    )

subprocess.run(["hdiutil", "verify", str(dmg)], check=True)
digest = hashlib.sha256(dmg.read_bytes()).hexdigest()
checksum = dmg.with_suffix(".dmg.sha256")
checksum.write_text(f"{digest}  {dmg.name}\n")
print(f"Package: {dmg}\nSHA-256: {digest}")
