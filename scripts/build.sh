#!/bin/sh
set -eu
SDK_ROOT=${CONNECTIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}
KEY_PATH=${CONNECTIQ_KEY:-}
if [ -z "$KEY_PATH" ] || [ ! -f "$KEY_PATH" ]; then
  echo 'Set CONNECTIQ_KEY to the path of your developer key outside this repository.' >&2
  exit 2
fi
mkdir -p build .private/test-artifacts
stage=$(mktemp -d "${TMPDIR:-/tmp}/batterylab-build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT HUP INT TERM
"$SDK_ROOT/bin/monkeyc" -f monkey.jungle -d instinct2 -y "$KEY_PATH" -o "$stage/BatteryLab-production.prg" "$@"
mv "$stage/BatteryLab-production.prg" "$stage/BatteryLab-production.prg.debug.xml" build/
