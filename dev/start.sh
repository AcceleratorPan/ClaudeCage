#!/bin/bash
set -eu
install -d -m 755 /run/sshd
if [ ! -f /run/ssh_host_ed25519_key ]; then
    ssh-keygen -q -t ed25519 -N '' -f /run/ssh_host_ed25519_key
fi
printf 'dev %s\n' "$(cat /run/ssh_host_ed25519_key.pub)" >/run/console/known_hosts
ln -snf "/usr/share/zoneinfo/$(cat /run/client/timezone)" /etc/localtime
cp /run/client/timezone /etc/timezone
cd /home/dev
if [ "$WITH_CLAUDE" = 1 ] && [ ! -x .local/bin/claude ]; then
    # Keep the terminal available during the first download.
    runuser -u dev -- /usr/local/bin/update-code </dev/null &
fi
exec socat UNIX-LISTEN:/run/console/shell,unlink-early,mode=600,user=dev,fork \
    EXEC:'/usr/sbin/sshd -i -e -f /etc/dev/sshd_config'
