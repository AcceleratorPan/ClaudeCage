#!/bin/bash
# One foreground run. Start and stop never launch the synchronizer.
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)"
export CAGE_HOME="${CAGE_HOME:-$HOME/.local/share/goldcage}"
workspace="${CAGE_WORKSPACE:-$HOME/Downloads/claude-workspace}"

if [ -f "$dir/../compose.yaml" ]; then
  # Docker Desktop uses an isolated helper for both replicas, never the dev container.
  ENV_FILE="$dir/../.env"
  . "$dir/lib-dirs.sh"
  volume="${DATA_VOLUME:-$(get_env DATA_VOLUME || true)}"
  volume="${volume:-claudebox-home}"
  [[ "$volume" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || exit 1
  docker volume inspect "$volume" >/dev/null
  state="$volume-workspace-state"
  # Never recreate a missing replica as an empty directory after the first sync.
  if ! docker volume inspect "$state" >/dev/null 2>&1; then mkdir -p "$workspace"; fi
  docker image inspect local/workspace-sync:1 >/dev/null 2>&1 ||
    docker build -t local/workspace-sync:1 - < "$dir/workspace.Dockerfile"
  sync=(docker run --rm --pull never --network none --hostname files
    --read-only --cap-drop ALL --security-opt no-new-privileges
    --mount "type=volume,src=$volume,dst=/files,volume-subpath=Workspace"
    --mount "type=bind,src=$workspace,dst=/mac" -v "$state:/state"
    -v "$dir/workspace.prf:/state/workspace.prf:ro"
    local/workspace-sync:1 workspace -root /mac -root /files)
else
  export LIMA_HOME="$CAGE_HOME/vms"
  lima="$CAGE_HOME/bin/limactl"
  if [ "$("$lima" list cage --format '{{.Status}}')" != Running ]; then
    echo "请先启动 Cage，再双击同步。" >&2
    exit 1
  fi
  if [ -z "${DATA_VOLUME:-}" ]; then
    DATA_VOLUME=$("$lima" shell --workdir "${CAGE_VM_DIR:-/opt/goldcage}" cage -- sudo -n sed -n 's/^DATA_VOLUME=//p' .env)
  fi
  export DATA_VOLUME
  export UNISON="$CAGE_HOME/sync"
  mkdir -p "$UNISON"
  if launchctl print "gui/$(id -u)/local.goldcage.workspace" >/dev/null 2>&1; then
    launchctl remove local.goldcage.workspace
  fi
  if [ ! -f "$UNISON/workspace.prf" ]; then mkdir -p "$workspace"; fi
  if grep -qs '^times = false$' "$UNISON/workspace.prf"; then
    "$dir/workspace-server.sh" --align-times "$workspace"
  fi
  install -m 700 "$dir/workspace-server.sh" "$UNISON/"
  install -m 600 "$dir/workspace.prf" "$UNISON/"
  sync=("$CAGE_HOME/bin/unison" workspace -root ssh://files//files -root "$workspace"
    -sshcmd "$UNISON/workspace-server.sh" -clientHostName desktop)
fi

echo "正在同步 $workspace 与 ~/Workspace"
if "${sync[@]}" -terse; then
  echo "同步完成。"
else
  result=$?
  echo "部分文件未同步。冲突文件将保留两端版本。" >&2
  exit "$result"
fi
