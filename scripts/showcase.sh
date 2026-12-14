#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
case ${1:-normal} in
  normal|charging|insight|learning|capture) ;;
  *) echo "Usage: sh scripts/showcase.sh [normal|charging|insight|learning|capture]" >&2; exit 2 ;;
esac
if [ -z "${CONNECTIQ_KEY:-}" ] && [ -r .private/test-artifacts/phase8-env.sh ]; then
  . .private/test-artifacts/phase8-env.sh
fi
export CONNECTIQ_SDK=${CONNECTIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}
if [ ! -f "${CONNECTIQ_KEY:-}" ]; then
  echo 'Set CONNECTIQ_KEY to the existing developer signing key path.' >&2
  exit 2
fi
export CONNECTIQ_KEY
if [ "$#" -eq 0 ]; then set -- normal; fi
exec python3 scripts/showcase/run.py "$@"
