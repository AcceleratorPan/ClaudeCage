#!/bin/bash
set -eu
export CAGE_HOME="${CAGE_HOME:-$HOME/.local/share/claudecage}"
export LIMA_HOME="$CAGE_HOME/vms"
lima="$CAGE_HOME/bin/limactl"
"$(dirname "$0")/workspace-sync.sh" stop
if [ "$("$lima" list cage --format '{{.Status}}')" = Running ]; then
  "$lima" shell --workdir "${CAGE_VM_DIR:-/opt/claudecage}" cage -- sudo docker compose stop
  "$lima" stop cage
fi
