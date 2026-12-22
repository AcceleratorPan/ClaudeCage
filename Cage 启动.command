#!/bin/bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
if [ -x "$dir/mac/start.command" ]; then
  exec "$dir/mac/start.command" "$@"
fi
cd "${CAGE_HOME:-$HOME/.local/share/claudecage}/mac"
exec ./start-local.command "$@"
