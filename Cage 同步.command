#!/bin/bash
set -eu
dir="$(cd "$(dirname "$0")" && pwd)"
if [ -x "$dir/mac/workspace-sync.sh" ]; then
  exec "$dir/mac/workspace-sync.sh"
fi
exec "${CAGE_HOME:-$HOME/.local/share/goldcage}/mac/workspace-sync.sh"
