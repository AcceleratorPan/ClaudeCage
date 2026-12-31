FROM ghcr.io/sagernet/sing-box:v1.14.10
RUN apk add --no-cache socat jq nftables haproxy
COPY gateway.json gateway.sh desktop.cfg /
RUN sed -i 's/\r$//' /gateway.sh
ENTRYPOINT ["/bin/sh", "/gateway.sh"]
