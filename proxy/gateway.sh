#!/bin/sh
set -eu

port() {
    case "$1" in ''|*[!0-9]*) return 1 ;; esac
    [ "$1" -gt 0 ] && [ "$1" -le 65535 ]
}

# Only this process has a Docker bridge. No destination is supplied by the desktop.
if [ "$1" = relay ]; then
    if jq -e '.offline == true' /upstream.json >/dev/null; then
        exec socat TCP4-LISTEN:3000,reuseaddr,fork UNIX-CONNECT:/links/desktop
    fi
    host=$(jq -er '.outbounds[0].server' /upstream.json)
    proxy=$(jq -er '.outbounds[0].server_port' /upstream.json)
    port "$proxy"
    if [ "$host" != host.docker.internal ]; then
        case "$host" in *[!0-9.]*) exit 1 ;; esac
        echo "$host" | awk -F. 'NF!=4 {exit 1} {for(i=1;i<=4;i++) if ($i !~ /^[0-9]+$/ || $i>255) exit 1}'
    fi
    socat UNIX-LISTEN:/links/proxy,unlink-early,fork "TCP4:$host:$proxy,connect-timeout=10" &
    if [ "$SSH_PORT" != 0 ]; then
        port "$SSH_PORT"
        socat UNIX-LISTEN:/links/ssh,unlink-early,fork "TCP4:host.docker.internal:$SSH_PORT,connect-timeout=5" &
    fi
    exec socat TCP4-LISTEN:3000,reuseaddr,fork UNIX-CONNECT:/links/desktop
fi

# The shared namespace has only loopback and tun0. Only sing-box can mark sockets.
nft -f - <<RULES
table ip cage {
    chain output {
        type filter hook output priority filter; policy accept;
        # Only the host-facing Unix socket proxy can open desktop connections.
        oifname "lo" tcp dport { 3000, 3001, 3002 } meta skuid != $(id -u haproxy) reject with tcp reset
        ip daddr 127.0.0.1 tcp dport 1080 meta mark != 1080 drop
    }
}
RULES
haproxy -f /desktop.cfg &
socat TCP4-LISTEN:1080,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/links/proxy &
if [ "$SSH_PORT" != 0 ]; then
    port "$SSH_PORT"
    socat TCP4-LISTEN:2222,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/links/ssh &
fi
# Older instances can keep credentials, never their routing rules or DNS overrides.
umask 077
jq --slurpfile src /upstream.json '
    .outbounds[0] += ($src[0].outbounds[0] | {username, password} | with_entries(select(.value != null)))
' /gateway.json >/run/gateway.json
# Keep the namespace and local desktop alive if just the TUN process exits.
trap 'kill "$pid" 2>/dev/null || true; exit 0' TERM INT
while :; do
    sing-box run -c /run/gateway.json &
    pid=$!
    wait "$pid" || :
    sleep 1
done
