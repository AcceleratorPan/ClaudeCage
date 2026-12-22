#!/bin/bash
set -eu
# The client supplies ssh-style arguments. Only run the fixed file service.
volume=${DATA_VOLUME:-desktop_config}
[[ "$volume" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || exit 1
exec /usr/bin/ssh -T -F "${CAGE_HOME:-$HOME/.local/share/claudecage}/vms/cage/ssh.config" -o BatchMode=yes lima-cage \
  sudo -n docker run --rm -i --pull never --network none --hostname files \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  --mount type=volume,src="$volume",dst=/files,volume-subpath=Workspace \
  -v workspace_state:/state local/workspace-sync:1 -server
