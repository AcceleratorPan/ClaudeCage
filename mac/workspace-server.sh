#!/bin/bash
set -euo pipefail
# Unison supplies SSH-style arguments. Only run the fixed, offline file service.
volume=${DATA_VOLUME:-desktop_config}
[[ "$volume" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || exit 1
server=(/usr/bin/ssh -T -F "${CAGE_HOME:-$HOME/.local/share/goldcage}/vms/cage/ssh.config" -o BatchMode=yes lima-cage
  sudo -n docker run --rm -i --pull never --network none --hostname files
  --read-only --cap-drop ALL --security-opt no-new-privileges
  --mount type=volume,src="$volume",dst=/files,volume-subpath=Workspace)
if [ "${1:-}" = --align-times ]; then
  # Stream the trusted helper first, then regular files. No extraction or temporary copies.
  helper="$(dirname "$0")/workspace-time.py"
  size=$(wc -c <"$helper")
  {
    cat "$helper"
    COPYFILE_DISABLE=1 /usr/bin/tar --format pax --no-xattrs -C "$2" -cf - \
      --exclude=.DS_Store --exclude='._*' --exclude={.AppleDouble,.Spotlight-V100,.Trashes,.fseventsd,.TemporaryItems,.DocumentRevisions-V100} \
      --exclude={.git,.ssh,.gnupg,.bash_history,.zsh_history} .
  } | "${server[@]}" --workdir /files --entrypoint python3 local/workspace-sync:1 -c "'import sys;exec(sys.stdin.buffer.read($size))'"
  exit
fi
exec "${server[@]}" -v workspace_state:/state local/workspace-sync:1 -server
