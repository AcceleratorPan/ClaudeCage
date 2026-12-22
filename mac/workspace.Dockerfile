FROM lscr.io/linuxserver/webtop:debian-xfce
RUN printf 'deb https://deb.debian.org/debian trixie main\n' >/etc/apt/sources.list && rm -f /etc/apt/sources.list.d/nodesource.sources && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends unison && rm -rf /var/lib/apt/lists/* && install -d -o 1000 -g 1000 -m 700 /state
USER 1000:1000
ENV HOME=/state UNISON=/state LANG=C.UTF-8
ENTRYPOINT ["/usr/bin/unison"]
