#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/../../.."
summit_capture_device="${SUMMIT_CAPTURE_DEVICE:-CB6C4176-7084-429D-8599-7D69179D8C58}"
summit_capture_run="$(mktemp -d /tmp/summit-app-store.XXXXXX)"
xcrun simctl boot "$summit_capture_device" 2>/dev/null || true
xcrun simctl bootstatus "$summit_capture_device" -b
xcrun simctl status_bar "$summit_capture_device" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState discharging --batteryLevel 100
xcodebuild -project summit.xcodeproj -scheme 'Summit Screenshots' -configuration Screenshots \
  -destination "platform=iOS Simulator,id=$summit_capture_device" -parallel-testing-enabled NO \
  -derivedDataPath "$summit_capture_run/build" -resultBundlePath "$summit_capture_run/tests.xcresult" \
  CODE_SIGNING_ALLOWED=NO test -only-testing:summitTests -only-testing:summitUITests/AppStoreCaptureTests
xcrun xcresulttool export attachments --path "$summit_capture_run/tests.xcresult" --output-path "$summit_capture_run/attachments"
python3 marketing/app-store/tooling/collect_captures.py "$summit_capture_run/attachments" marketing/app-store/captures
printf 'Capture results: %s\n' "$summit_capture_run"
