#!/bin/sh
# Waits for the cloudflared tunnel URL, served by MiniGate, writes it as
# Pingvin's App URL in $CONFIG_FILE, then runs the original entrypoint. Starts
# anyway after TIMEOUT s.
# Pingvin only reads its App URL at startup, and the URL changes whenever
# cloudflared restarts on MiniGate. So this script stays PID 1 and exits as soon
# as the URL changes: Docker starts the container again with the new one.

TUNNEL_URL="http://mini.gate:20241/quicktunnel"
TIMEOUT=120
CHECK_EVERY=60

tunnel_hostname() {
  wget -qO- -T 5 "$TUNNEL_URL" 2>/dev/null |
    sed -n 's/.*"hostname": *"\([^"]*\)".*/\1/p'
}

i=0
hostname=""
while [ -z "$hostname" ] && [ "$i" -lt "$TIMEOUT" ]; do
  hostname=$(tunnel_hostname)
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

(cd /opt/app && exec sh ./scripts/docker/entrypoint.sh) &
app=$!
trap 'kill "$app"; wait "$app"; exit 0' TERM INT

while kill -0 "$app" 2>/dev/null; do
  sleep "$CHECK_EVERY" &
  wait $!
  current=$(tunnel_hostname)
  if [ -n "$current" ] && [ "$current" != "$hostname" ]; then
    echo "[minilab] tunnel URL changed to https://$current, restarting"
    kill "$app"
    wait "$app"
    exit 0
  fi
done
wait "$app"
