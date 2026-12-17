#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd -P)"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
export SDKROOT="$SDK"

cd "$ROOT"

echo "Building VODKALauncher (release)..."
swift build -c release --disable-sandbox

BIN_PATH="$(swift build -c release --show-bin-path)/VODKALauncher"
if [ ! -x "$BIN_PATH" ]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

APP_NAME="VODKA Launcher"
APP_DIR="$ROOT/build/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/VODKALauncher"
chmod +x "$MACOS_DIR/VODKALauncher"

# Generate crisp app icon (.icns)
TMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_ICON_DIR"' EXIT
MASTER_PNG="$TMP_ICON_DIR/icon_1024.png"
ICONSET="$TMP_ICON_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"

swift -sdk "$SDK" - "$MASTER_PNG" <<'SWIFT'
import AppKit
import Foundation

let outPath = CommandLine.arguments[1]
let size: CGFloat = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let rect = NSRect(x: 44, y: 44, width: size - 88, height: size - 88)
let bgPath = NSBezierPath(roundedRect: rect, xRadius: 210, yRadius: 210)
let bgGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.16, alpha: 1.0),
    NSColor(calibratedRed: 0.10, green: 0.15, blue: 0.28, alpha: 1.0),
    NSColor(calibratedRed: 0.04, green: 0.06, blue: 0.11, alpha: 1.0)
])!
bgGrad.draw(in: bgPath, angle: -55)

NSColor(calibratedRed: 0.35, green: 0.72, blue: 1.0, alpha: 0.32).setStroke()
bgPath.lineWidth = 10
bgPath.stroke()

// Subtle inner glow ring
let ringRect = rect.insetBy(dx: 92, dy: 92)
let ringPath = NSBezierPath(ovalIn: ringRect)
NSColor(calibratedRed: 0.20, green: 0.65, blue: 1.0, alpha: 0.14).setStroke()
ringPath.lineWidth = 18
ringPath.stroke()

// Bold stylized V emblem
let vPath = NSBezierPath()
vPath.move(to: NSPoint(x: 270, y: 735))
vPath.line(to: NSPoint(x: 410, y: 735))
vPath.line(to: NSPoint(x: 512, y: 445))
vPath.line(to: NSPoint(x: 614, y: 735))
vPath.line(to: NSPoint(x: 754, y: 735))
vPath.line(to: NSPoint(x: 566, y: 275))
vPath.line(to: NSPoint(x: 458, y: 275))
vPath.close()

let vGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.42, green: 0.90, blue: 1.0, alpha: 1.0),
    NSColor(calibratedRed: 0.20, green: 0.56, blue: 1.0, alpha: 1.0)
])!
vGrad.draw(in: vPath, angle: -90)

NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else {
    exit(1)
}
try data.write(to: URL(fileURLWithPath: outPath))
SWIFT

for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$MASTER_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  sz2=$((sz * 2))
  sips -z "$sz2" "$sz2" "$MASTER_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$RES_DIR/AppIcon.icns"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>VODKALauncher</string>
  <key>CFBundleIdentifier</key>
  <string>local.vodka.launcher</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>VODKA Launcher</string>
  <key>CFBundleDisplayName</key>
  <string>VODKA Launcher</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSAppSleepDisabled</key>
  <true/>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_DIR"
touch "$APP_DIR"
echo "Built: $APP_DIR"
