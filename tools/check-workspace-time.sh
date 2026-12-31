#!/bin/bash
# Keep both replicas and the Unison archive outside the user's workspace.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
export UNISON="$tmp/state"
mkdir "$UNISON" "$tmp/mac" "$tmp/vm"
cp mac/workspace.prf "$UNISON/test.prf"
unison="${CAGE_HOME:-$HOME/.local/share/goldcage}/bin/unison"
sync_pair() { "$unison" test -root "$tmp/mac" -root "$tmp/vm" -silent; }
same_time() { [[ -f "$1" && -f "$2" && ! "$1" -ot "$2" && ! "$1" -nt "$2" ]]; }

printf A >"$tmp/mac/old"
printf B >"$tmp/vm/ahead"
TZ=Asia/Shanghai touch -t 200101010001.23 "$tmp/mac/old"
TZ=Asia/Tokyo touch -t 203701012259.56 "$tmp/vm/ahead"
sync_pair
same_time "$tmp/mac/old" "$tmp/vm/old"
same_time "$tmp/mac/ahead" "$tmp/vm/ahead"

# A same-size edit can retain the old timestamp.
printf C >"$tmp/mac/old"
touch -r "$tmp/vm/old" "$tmp/mac/old"
sync_pair
test "$(cat "$tmp/vm/old")" = C
same_time "$tmp/mac/old" "$tmp/vm/old"

# Legacy migration must neither follow a link nor retime differing content.
printf D >"$tmp/vm/ahead"
touch "$tmp/vm/old" "$tmp/vm/ahead" "$tmp/outside"
touch -r "$tmp/vm/ahead" "$tmp/different"
touch -r "$tmp/outside" "$tmp/reference"
ln -s ../outside "$tmp/vm/link"
touch -t 200101010000 "$tmp/mac/link"
helper="$PWD/mac/workspace-time.py"
COPYFILE_DISABLE=1 tar -C "$tmp/mac" -cf - . | (cd "$tmp/vm" && python3 "$helper")
same_time "$tmp/mac/old" "$tmp/vm/old"
same_time "$tmp/different" "$tmp/vm/ahead"
same_time "$tmp/reference" "$tmp/outside"
