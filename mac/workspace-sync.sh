#!/bin/bash
set -eu
[ -n "${CAGE_WORKSPACE:-}" ] || exit 0
base="${CAGE_HOME:-$HOME/.local/share/claudecage}"
export UNISON="$base/sync"
label=local.claudecage.workspace
job="gui/$(id -u)/$label"
sync_args=("$base/bin/unison" workspace -root "$CAGE_WORKSPACE" -sshcmd "$UNISON/workspace-server.sh" -clientHostName desktop -silent)
case "$1" in
  start)
    if ! launchctl print "$job" >/dev/null 2>&1; then
      mkdir -p "$UNISON"
      install -m 700 "$(dirname "$0")/workspace-server.sh" "$UNISON/"
      install -m 600 "$(dirname "$0")/workspace.prf" "$UNISON/"
      launchctl submit -l "$label" -e "$UNISON/errors.log" -- /usr/bin/env "UNISON=$UNISON" "CAGE_HOME=$base" "DATA_VOLUME=${DATA_VOLUME:-desktop_config}" "${sync_args[@]}" -repeat 15
    fi
    ;;
  stop)
    if launchctl print "$job" >/dev/null 2>&1; then
      launchctl remove "$label"
      if ! "${sync_args[@]}"; then
        echo "Workspace 同步尚有未完成的改动。两端文件会保留。" >&2
      fi
    fi
    ;;
esac
