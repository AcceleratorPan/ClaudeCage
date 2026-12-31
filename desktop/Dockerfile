# goldcage 桌面镜像：Debian + XFCE 桌面（Selkies 串流，浏览器访问）
# 预装：Claude 桌面版（官方 apt 源）、Google Chrome（arm64 无官方包时退回 Chromium）、
#       地区字体和输入法、gnome-keyring（保存 Claude 登录状态）、ssh 客户端、keysync 输入法模块
ARG BASE_IMAGE=lscr.io/linuxserver/webtop:debian-xfce

# --- 编译 keysync GTK 输入法模块（防丢字，原理见 keysync/im-keysync.c 开头注释）---
# 用同一个底座编译，保证和运行时的 GTK 版本一致；编译工具只留在这一阶段，不进最终镜像
FROM ${BASE_IMAGE} AS keysync
RUN set -eux; \
    retry() { n=0; until "$@"; do n=$((n+1)); [ "$n" -ge 3 ] && return 1; sleep 2; done; }; \
    retry apt-get update; \
    retry env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        gcc libc6-dev pkg-config libgtk-3-dev
COPY keysync/im-keysync.c /src/
RUN gcc -shared -fPIC -O2 -Wall -Werror -o /src/im-keysync.so /src/im-keysync.c \
        $(pkg-config --cflags --libs gtk+-3.0 x11)

FROM ${BASE_IMAGE} AS common

LABEL org.opencontainers.image.title="Desktop" \
      org.opencontainers.image.licenses="PolyForm-Noncommercial-1.0.0"

ARG WITH_CLAUDE=1
ARG CLAUDE_KEY_FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE

ENV GTK_IM_MODULE=keysync LANG=en_US.UTF-8 LANGUAGE=en_US:en

RUN set -eux; \
    sed -i '/^deb-src/d;s|http://deb.debian.org/|https://deb.debian.org/|g' /etc/apt/sources.list; \
    printf 'Acquire::Retries "5";\nAcquire::http::Pipeline-Depth "0";\n' > /etc/apt/apt.conf.d/80retries; \
    retry() { n=0; until "$@"; do n=$((n+1)); [ "$n" -ge 3 ] && return 1; sleep 2; done; }; \
    retry apt-get update; \
    retry env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        tzdata locales \
        ca-certificates curl gnupg sudo openssh-client jq procps iproute2 \
        fonts-liberation fonts-noto-color-emoji xdg-utils x11-xkb-utils openssl \
        gnome-keyring libsecret-1-0 libsecret-tools dbus-x11 xfce4-terminal \
        python3 xclip xdotool acl

RUN set -eux; \
    retry() { n=0; until "$@"; do n=$((n+1)); [ "$n" -ge 3 ] && return 1; sleep 2; done; }; \
    # --- Claude 桌面版官方 apt 源（校验签名指纹）---
    if [ "$WITH_CLAUDE" = 1 ]; then \
    retry curl -fsSLo /usr/share/keyrings/claude-desktop-archive-keyring.asc \
        https://downloads.claude.ai/claude-desktop/key.asc; \
    gpg --show-keys --with-colons /usr/share/keyrings/claude-desktop-archive-keyring.asc \
        | grep -q "fpr:::::::::${CLAUDE_KEY_FPR}:"; \
    echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
        > /etc/apt/sources.list.d/claude-desktop.list; \
    else touch /etc/cage-no-claude; fi; \
    \
    # --- Google Chrome 官方 apt 源 ---
    retry curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
        | gpg --dearmor -o /usr/share/keyrings/google-chrome.gpg; \
    echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
        > /etc/apt/sources.list.d/google-chrome.list; \
    \
    retry apt-get update; \
    # 不装推荐包：Cowork 需要的 QEMU/KVM 在容器里用不了
    if [ "$WITH_CLAUDE" = 1 ]; then retry env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends claude-desktop; fi; \
    retry env DEBIAN_FRONTEND=noninteractive apt-get install -y google-chrome-stable \
        || retry env DEBIAN_FRONTEND=noninteractive apt-get install -y chromium; \
    \
    # 固定、与真机无关的 machine-id
    echo "c1a0deb0c1a0deb0c1a0deb0c1a0deb0" > /etc/machine-id; \
    mkdir -p /var/lib/dbus; cp /etc/machine-id /var/lib/dbus/machine-id; \
    \
    apt-get clean; rm -rf /var/lib/apt/lists/*

# 桌面会话入口：底座原来的 startwm.sh 改名保留，由本仓库的 startwm.sh 先清理环境变量再调用它
RUN test -f /defaults/startwm.sh && mv /defaults/startwm.sh /defaults/startwm.base.sh

COPY root/ /
RUN find /custom-cont-init.d /usr/local/bin /defaults/startwm.sh -type f \
        -exec sed -i 's/\r$//' {} + -exec chmod 755 {} + \
    && useradd -u 1100 -U -M -d /config/.terminal -s /bin/bash terminal \
    && usermod -G users -s /usr/local/bin/box-shell abc \
    && echo /usr/local/bin/box-shell >> /etc/shells

# Keep browser scaling consistent across displays.
RUN perl -0pi -e 'BEGIN { local $/; open my $f, "<", "/usr/local/share/dpr-snippet.html" or die; $s = <$f> } s#<head>#<head>$s#' /usr/share/selkies/web/index.html \
    && grep -q '/\*dpr\*/' /usr/share/selkies/web/index.html

# Linux Chrome reads local CRX packages from its external extension directory.
COPY no-webrtc /tmp/no-webrtc
RUN set -eu; \
    browser=$(command -v google-chrome-stable || command -v chromium); \
    "$browser" --no-sandbox --disable-background-networking --headless --disable-gpu --pack-extension=/tmp/no-webrtc; \
    id=$(openssl rsa -in /tmp/no-webrtc.pem -pubout -outform DER | openssl dgst -sha256 -binary | od -An -tx1 -N16 | tr -d ' \n' | tr '0-9a-f' 'a-p'); \
    test "${#id}" = 32; \
    install -m 644 /tmp/no-webrtc.crx /usr/local/share/; \
    rm -rf /tmp/no-webrtc /tmp/no-webrtc.pem; \
    for dir in /opt/google/chrome/extensions /usr/share/google-chrome/extensions /usr/share/chromium/extensions; do \
        mkdir -p "$dir"; \
        echo '{"external_crx":"/usr/local/share/no-webrtc.crx","external_version":"1.0"}' > "$dir/$id.json"; \
    done

# All regions use the GTK text input path. Regional engines still handle normal typing.
COPY --from=keysync /src/im-keysync.so /tmp/im-keysync.so
RUN set -eux; \
    dir="$(ls -d /usr/lib/*/gtk-3.0/3.0.0/immodules | head -n1)"; \
    install -m 644 /tmp/im-keysync.so "$dir/im-keysync.so"; rm -f /tmp/im-keysync.so; \
    "$(ls /usr/lib/*/libgtk-3-0*/gtk-query-immodules-3.0 | head -n1)" --update-cache; \
    grep -q '"keysync"' "$dir/../immodules.cache"

FROM common AS tokyo
ENV TZ=Asia/Tokyo LC_MONETARY=ja_JP.UTF-8 LC_MEASUREMENT=ja_JP.UTF-8 LC_PAPER=ja_JP.UTF-8 \
    LC_ADDRESS=ja_JP.UTF-8 LC_TELEPHONE=ja_JP.UTF-8
RUN box-region en-US,en,ja-JP,ja mozc us "Carlito" fonts-crosextra-carlito fonts-crosextra-caladea fonts-ipafont-gothic fcitx5-mozc

FROM common AS seoul
ENV TZ=Asia/Seoul LC_MONETARY=ko_KR.UTF-8 LC_MEASUREMENT=ko_KR.UTF-8 LC_PAPER=ko_KR.UTF-8
RUN box-region en-US,en,ko-KR,ko hangul us "NanumGothic" fonts-nanum fcitx5-hangul

FROM common AS singapore
ENV TZ=Asia/Singapore LC_MONETARY=en_SG.UTF-8 LC_MEASUREMENT=en_SG.UTF-8 LC_PAPER=en_SG.UTF-8
RUN box-region en-US,en,en-SG,zh-SG pinyin us "Liberation Sans" fonts-noto-cjk fcitx5-pinyin

FROM common AS new_york
ENV TZ=America/New_York
RUN box-region en-US,en none us "Liberation Sans"

FROM common AS los_angeles
ENV TZ=America/Los_Angeles
RUN box-region en-US,en none us "Liberation Sans"
