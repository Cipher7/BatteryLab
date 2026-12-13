#!/bin/sh
set -eu
SDK_ROOT=${CONNECTIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}
KEY_PATH=${CONNECTIQ_KEY:-}
if [ -z "$KEY_PATH" ] || [ ! -f "$KEY_PATH" ]; then
  echo 'Set CONNECTIQ_KEY to the path of your developer key outside this repository.' >&2
  exit 2
fi
mkdir -p .private/test-artifacts
"$SDK_ROOT/bin/monkeyc" -f test.jungle -d instinct2 -y "$KEY_PATH" -l 0 -t -o .private/test-artifacts/BatteryLab-tests.prg
set +e
"$SDK_ROOT/bin/monkeydo" .private/test-artifacts/BatteryLab-tests.prg instinct2 -t > .private/test-artifacts/test-output.log 2>&1
RUNNER_STATUS=$?
set -e
cat .private/test-artifacts/test-output.log
if grep -q '^PASSED (passed=' .private/test-artifacts/test-output.log; then
  exit 0
fi
if [ "$RUNNER_STATUS" -eq 0 ]; then exit 1; fi
exit "$RUNNER_STATUS"
