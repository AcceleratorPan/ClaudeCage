#!/bin/bash
# Check the shipped configuration without starting an instance or touching user data.
set -euo pipefail
cd "$(dirname "$0")/.."
export BOX_HOSTNAME=test HOST_SSH_PORT=0 DESKTOP_IMAGE=
for region in los_angeles new_york singapore tokyo seoul; do
  BOX_REGION=$region docker compose --env-file .env.example config --format json |
    jq -e --arg name "$region" '
      .services as $s |
      .name == "goldcage" and
      $s.relay.image == "goldcage-bridge:4" and
      $s.net.network_mode == "none" and
      $s.net.sysctls["net.ipv6.conf.all.disable_ipv6"] == "1" and
      $s.desktop.network_mode == "service:net" and
      $s.desktop.build.args.WITH_CLAUDE == "1" and
      $s.dev.environment.WITH_CLAUDE == "1" and
      $s.app.image == $s.desktop.image and
      $s.appnet.network_mode == "none" and
      $s.appnet.command == ["dev-gateway"] and
      $s.appnet.environment.SSH_PORT == "0" and
      $s.app.network_mode == "service:appnet" and
      $s.app.user == "1000:1000" and $s.app.cap_drop == ["ALL"] and
      ($s.app.security_opt | index("no-new-privileges:true") != null) and
      ([$s.app.volumes[] | .target] | sort) ==
        ["/config","/config/Workspace","/etc/resolv.conf","/opt/updates","/tmp/.X11-unix"] and
      all($s.app.volumes[]; .type == "volume" and
        (if .target == "/config" then .source == "data" and .volume.subpath == ".app"
         elif .target == "/config/Workspace" then .source == "data" and .volume.subpath == "Workspace"
         else .read_only == true end)) and
      $s.devnet.network_mode == "none" and
      $s.devnet.command == ["dev-gateway"] and
      $s.devnet.environment.SSH_PORT == "0" and
      $s.dev.network_mode == "service:devnet" and
      ($s.dev.cap_drop | index("NET_RAW") != null) and
      ($s.dev.cap_add == null and ($s.dev.privileged | not)) and
      (.volumes["dev-home"].external == true) and
      ([$s.dev.volumes[] | .target] | sort) ==
        ["/etc/hosts","/etc/resolv.conf","/home/dev","/home/dev/Workspace","/run/client","/run/console"] and
      all($s.dev.volumes[]; .type == "volume" and
        (if .target == "/home/dev/Workspace" then .source == "data" and .volume.subpath == "Workspace"
         elif .target == "/home/dev" then .source == "dev-home"
         elif .target == "/run/console" then .source == "console"
         else .source == "client" and .read_only == true end)) and
      $s.desktop.environment.SELKIES_ENABLE_CLIPBOARD == "out" and
      $s.desktop.environment.SELKIES_CLIPBOARD_SEAMLESS == "true|locked" and
      $s.desktop.environment.SELKIES_CLIPBOARD_RECEIVE == "true|locked" and
      $s.desktop.environment.SELKIES_CLIPBOARD_SEND == "false|locked" and
      $s.desktop.environment.SELKIES_COMMAND_ENABLED == "false" and
      ($s.desktop.cap_drop | index("NET_RAW") != null) and
      $s.relay.ports[0].host_ip == "127.0.0.1" and
      $s.relay.environment.SSH_PORT == "0" and
      $s.desktop.build.target == $name and
      $s.desktop.image == ("goldcage-desktop:" + $name)' >/dev/null
  profile=$(sed -n "/ AS $region$/,/^$/p" desktop/Dockerfile)
  [[ "$profile" == *"RUN box-region en-US,en"* && "$profile" == *" us "* ]]
  case "$region" in
    tokyo) [[ "$profile" == *"ja-JP,ja mozc us"* && "$profile" == *LC_MONETARY=ja_JP.UTF-8* ]] ;;
    seoul) [[ "$profile" == *"ko-KR,ko hangul us"* ]] ;;
  esac
  if [ "$region" = singapore ]; then
    [[ "$profile" == *zh-SG* && "$profile" == *fcitx5-pinyin* ]]
  else
    [[ "$profile" != *zh-* && "$profile" != *fcitx5-pinyin* ]]
  fi
done
grep -q 'LANG=en_US.UTF-8 LANGUAGE=en_US:en' desktop/Dockerfile
grep -q '^Name=keyboard-\$layout$' desktop/root/custom-cont-init.d/30-user-setup
! grep -q 'ExtensionInstallForcelist' desktop/root/usr/local/bin/box-browser
jq -e '
  (.outbounds | length) == 1 and .outbounds[0].type == "socks" and
  .route.final == .outbounds[0].tag and
  .dns.servers == [{"type":"https","server":"1.1.1.1","tag":"cloudflare","detour":.route.final}] and
  .route.rules[0] == {"port":53,"action":"hijack-dns"} and
  .route.rules[1] == {"network":"udp","action":"reject"}' proxy/gateway.json >/dev/null
