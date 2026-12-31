#!/bin/bash
# Use two temporary replicas. Never load the real SSH root or synchronization state.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
export UNISON="$tmp/state"
mkdir "$UNISON" "$tmp/mac" "$tmp/vm"
sed '/^root =/d' mac/workspace.prf >"$UNISON/test.prf"
unison="${CAGE_HOME:-$HOME/.local/share/goldcage}/bin/unison"
sync_pair() { "$unison" test -root "$tmp/mac" -root "$tmp/vm" -silent; }

printf A >"$tmp/mac/old"
printf B >"$tmp/vm/ahead"
touch -t 200101010000 "$tmp/mac/old"
touch -t 203701010000 "$tmp/vm/ahead"
touch "$tmp/start"
sync_pair
touch "$tmp/end"
for file in "$tmp/vm/old" "$tmp/mac/ahead"; do
  [[ -f "$file" && ! "$file" -ot "$tmp/start" && ! "$file" -nt "$tmp/end" ]]
done

# A same-size edit can retain the old timestamp.
printf C >"$tmp/mac/old"
touch -t 200101010000 "$tmp/mac/old"
sync_pair
test "$(cat "$tmp/vm/old")" = C
