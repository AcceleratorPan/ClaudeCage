#!/bin/bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
if [ -x "$dir/mac/stop.command" ]; then
  exec "$dir/mac/stop.command" "$@"
fi
cd "${CAGE_HOME:-$HOME/.local/share/claudecage}/mac"
exec ./stop-local.command "$@"
