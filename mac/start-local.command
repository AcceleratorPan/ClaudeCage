#!/bin/bash
set -eu
export CAGE_HOME="${CAGE_HOME:-$HOME/.local/share/claudecage}"
export LIMA_HOME="$CAGE_HOME/vms"
lima="$CAGE_HOME/bin/limactl"
if [ "$("$lima" list cage --format '{{.Status}}')" != Running ]; then
  "$lima" start --tty=false cage
fi
"$lima" shell --workdir "${CAGE_VM_DIR:-/opt/claudecage}" cage -- sudo docker compose up -d --no-build --pull never
"$(dirname "$0")/workspace-sync.sh" start
url="http://127.0.0.1:${DESKTOP_PORT:-3000}/"
for ((i=0; i<60; i++)); do
  if curl -q --noproxy '*' -fs --max-time 2 "$url" >/dev/null; then
    echo "$url"
    [ "${NO_BROWSER:-0}" = 1 ] || open "$url"
    exit 0
  fi
  sleep 1
done
echo "本地桌面未就绪" >&2
exit 1
