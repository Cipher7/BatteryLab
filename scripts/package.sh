#!/bin/sh
set -eu
SDK_ROOT=${CONNECTIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}
KEY_PATH=${CONNECTIQ_KEY:-}
if [ -z "$KEY_PATH" ] || [ ! -f "$KEY_PATH" ]; then
  echo 'Set CONNECTIQ_KEY to the path of your developer key outside this repository.' >&2
  exit 2
fi
mkdir -p build
PROJECT_ROOT=$(pwd)
STAGE_DIR=$(mktemp -d "${TMPDIR:-/tmp}/batterylab-package.XXXXXXXX")
trap 'rm -rf "$STAGE_DIR"' EXIT HUP INT TERM
cp manifest.xml monkey.jungle "$STAGE_DIR/"
cp -R source resources "$STAGE_DIR/"
cd "$STAGE_DIR"
"$SDK_ROOT/bin/monkeyc" -f monkey.jungle -d instinct2 -y "$KEY_PATH" -o BatteryLab.iq -e -r -l 0 -w "$@"
mv BatteryLab.iq "$PROJECT_ROOT/build/"
