#!/bin/bash
# Exercise both launch paths with stubs. No VM or network required.
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
mkdir -p "$tmp/repo copy/mac" "$tmp/runtime/mac" "$tmp/Desktop"
export CAGE_HOME="$tmp/runtime"
for action in start stop; do
  if [ "$action" = start ]; then name="Cage 启动.command"; else name="Cage 关机.command"; fi
  for file in "$tmp/repo copy/mac/$action.command" "$tmp/runtime/mac/$action-local.command"; do
    printf '%s\n' '#!/bin/bash' 'echo "$(basename "$0") $*"' > "$file"
    chmod +x "$file"
  done
  cp "$name" "$tmp/repo copy/"
  cp "$name" "$tmp/Desktop/"
  test "$("$tmp/repo copy/$name" demo)" = "$action.command demo"
  test "$("$tmp/Desktop/$name")" = "$action-local.command "
done
for dir in "$tmp/repo copy" "$tmp/runtime"; do
  printf '%s\n' '#!/bin/bash' 'dirname "$(dirname "$0")"' >"$dir/mac/workspace-sync.sh"
  chmod +x "$dir/mac/workspace-sync.sh"
done
cp "Cage 同步.command" "$tmp/repo copy/"
cp "Cage 同步.command" "$tmp/Desktop/"
test "$("$tmp/repo copy/Cage 同步.command")" = "$tmp/repo copy"
test "$("$tmp/Desktop/Cage 同步.command")" = "$tmp/runtime"
