#!/bin/bash
# Check the shipped configuration without starting an instance or touching user data.
set -euo pipefail
cd "$(dirname "$0")/.."
export BOX_HOSTNAME=test HOST_SSH_PORT=0 DESKTOP_IMAGE=
for region in los_angeles new_york singapore tokyo seoul; do
  BOX_REGION=$region docker compose --env-file .env.example config --format json |
    jq -e --arg name "$region" '
      .services as $s |
      $s.net.network_mode == "none" and
      $s.net.sysctls["net.ipv6.conf.all.disable_ipv6"] == "1" and
      $s.desktop.network_mode == "service:net" and
      ($s.desktop.cap_drop | index("NET_RAW") != null) and
      $s.relay.ports[0].host_ip == "127.0.0.1" and
      $s.relay.environment.SSH_PORT == "0" and
      $s.desktop.build.target == $name and
      $s.desktop.image == ("claudecage-desktop:" + $name)' >/dev/null
  profile=$(sed -n "/ AS $region$/,/^$/p" desktop/Dockerfile)
  if [ "$region" = tokyo ]; then
    [[ "$profile" == *"LANGUAGE=en_US:en "* && "$profile" == *en-US,en,ja-JP,ja* && "$profile" == *"mozc us"* && "$profile" == *LC_MONETARY=ja_JP.UTF-8* ]]
  fi
  if [ "$region" = singapore ]; then
    [[ "$profile" == *zh-SG* && "$profile" == *fcitx5-pinyin* ]]
  else
    [[ "$profile" != *zh-* && "$profile" != *fcitx5-pinyin* ]]
  fi
done
jq -e '
  (.outbounds | length) == 1 and .outbounds[0].type == "socks" and
  .route.final == .outbounds[0].tag and
  .dns.servers == [{"type":"https","server":"1.1.1.1","tag":"cloudflare","detour":.route.final}] and
  .route.rules[0] == {"port":53,"action":"hijack-dns"} and
  .route.rules[1] == {"network":"udp","action":"reject"}' proxy/gateway.json >/dev/null
