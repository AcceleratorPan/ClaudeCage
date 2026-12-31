FROM debian:trixie-slim

RUN set -eu; \
    apt-get -o Acquire::Retries=3 update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates curl git locales openssh-server procps python3 socat sudo tzdata; \
    rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_*; \
    sed -i 's/^# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen; locale-gen; \
    useradd -m -u 1000 -s /bin/bash dev; \
    echo 'dev ALL=(ALL:ALL) NOPASSWD: ALL' >/etc/sudoers.d/dev; chmod 440 /etc/sudoers.d/dev; \
    echo 'export PATH="$HOME/.local/bin:$PATH"' >>/home/dev/.bashrc

ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en
COPY start.sh sshd_config /etc/dev/
COPY --chmod=755 update-code /usr/local/bin/
RUN sed -i 's/\r$//' /etc/dev/* /usr/local/bin/update-code
ENTRYPOINT ["/bin/bash", "/etc/dev/start.sh"]
