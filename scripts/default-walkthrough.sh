#!/usr/bin/env bash
set -euo pipefail

: "${APK_PATH:?APK_PATH is required}"
: "${PACKAGE_NAME:?PACKAGE_NAME is required}"
: "${LAUNCH_ACTIVITY:=.MainActivity}"

mkdir -p visual-qa ui-dumps

adb install -r "$APK_PATH"
adb shell pm clear "$PACKAGE_NAME"
adb shell am start -W -n "$PACKAGE_NAME/$LAUNCH_ACTIVITY"
sleep 3

adb exec-out screencap -p > visual-qa/01-launch.png

# `uiautomator dump` exits 0 but writes nothing when the screen is still
# animating ("null root node returned by UiTestAutomationBridge"), after which
# `adb pull` fails and `set -e` throws away a run that has already spent a
# quarter of an hour booting an emulator. The screenshot is the deliverable,
# so retry, verify the file exists on the device rather than trusting the exit
# status, and degrade to a warning instead of failing the run.
for attempt in 1 2 3; do
  adb shell 'rm -f /sdcard/window.xml' >/dev/null 2>&1 || true
  adb shell uiautomator dump /sdcard/window.xml >/dev/null 2>&1 || true
  if adb shell 'test -f /sdcard/window.xml' >/dev/null 2>&1 &&
    adb pull /sdcard/window.xml ui-dumps/01-launch.xml >/dev/null 2>&1; then
    break
  fi
  if [ "$attempt" = 3 ]; then
    echo "warning: no UI hierarchy captured (screen never went idle)" >&2
  fi
  sleep 2
done

echo "Captured launch screenshot."
