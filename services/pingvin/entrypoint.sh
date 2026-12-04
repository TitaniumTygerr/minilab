#!/bin/sh
# Waits for the cloudflared tunnel URL, writes it as Pingvin's App URL in
# $CONFIG_FILE, then runs the original entrypoint. Starts anyway after TIMEOUT s.

TUNNEL_URL="http://cloudflared:20241/quicktunnel"
TIMEOUT=120

i=0
hostname=""
while [ -z "$hostname" ] && [ "$i" -lt "$TIMEOUT" ]; do
  hostname=$(wget -qO- -T 5 "$TUNNEL_URL" 2>/dev/null |
    sed -n 's/.*"hostname": *"\([^"]*\)".*/\1/p')
  [ -n "$hostname" ] || sleep 1
  i=$((i + 1))
done

if [ -n "$hostname" ]; then
  printf 'general:\n  appUrl: https://%s\n' "$hostname" >"$CONFIG_FILE"
  echo "[minilab] App URL → https://$hostname"
else
  echo "[minilab] no tunnel URL after ${TIMEOUT}s"
fi

caddy run --adapter caddyfile --config /minilab/Caddyfile.public &

cd /opt/app && exec sh ./scripts/docker/entrypoint.sh
