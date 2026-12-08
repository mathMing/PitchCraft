#!/bin/zsh
set -euo pipefail

if [ -d "/Applications/Xcode.app/Contents/Developer" ]; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT_DIR/Docs/screenshots"
BUNDLE_ID="com.pitchcraft.app"
DERIVED_DATA="${DERIVED_DATA:-$ROOT_DIR/.derivedData}"

if [ -z "${UDID:-}" ]; then
  UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
data = json.load(sys.stdin)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if d.get("isAvailable"):
            candidates.append((d.get("name", ""), d.get("udid", "")))
for name, udid in candidates:
    if "iPhone 16 Pro" in name and "Max" not in name:
        print(udid)
        sys.exit(0)
for name, udid in candidates:
    if "iPhone" in name:
        print(udid)
        sys.exit(0)
sys.exit(1)
')"
fi

APP_PATH="${APP_PATH:-$DERIVED_DATA/Build/Products/Debug-iphonesimulator/PitchCraft.app}"
if [ ! -d "$APP_PATH" ]; then
  echo "Building PitchCraft.app into $DERIVED_DATA..."
  xcodebuild -project "$ROOT_DIR/PitchCraft.xcodeproj" \
    -scheme PitchCraft \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    build
fi

mkdir -p "$OUT_DIR"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

xcrun simctl status_bar "$UDID" override \
  --time "9:41" \
  --dataNetwork wifi \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode active \
  --cellularBars 4 \
  --batteryState charged \
  --batteryLevel 100

xcrun simctl install "$UDID" "$APP_PATH"
xcrun simctl ui "$UDID" content_size large

capture() {
  local filename="$1"
  local appearance="$2"
  shift 2
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl ui "$UDID" appearance "$appearance"
  sleep 1.0
  xcrun simctl launch "$UDID" "$BUNDLE_ID" "$@" >/dev/null
  sleep 3.5
  xcrun simctl io "$UDID" screenshot "$OUT_DIR/$filename"
  echo "Captured $filename"
}

capture "01_hub_light.png" light -launchScreen hub
capture "02_hub_dark.png" dark -launchScreen hub

xcrun simctl ui "$UDID" content_size accessibility-large
sleep 0.8
capture "03_hub_large_type.png" light -launchScreen hub
xcrun simctl ui "$UDID" content_size large

capture "04_chapter1_resonance_gate.png" light -launchScreen chapter1 -demoActive
capture "05_chapter2_bridge_active.png" dark -launchScreen chapter2 -demoActive
capture "06_chapter_complete_postcard.png" light -launchScreen complete
capture "07_vocal_calibration.png" light -launchScreen calibration
capture "08_ai_harmony_studio.png" light -launchScreen sandbox
capture "09_ocarina_hardware_lab.png" light -launchScreen hardware

xcrun simctl ui "$UDID" appearance light
xcrun simctl ui "$UDID" content_size large
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
echo "All 9 screenshots captured cleanly in $OUT_DIR"
