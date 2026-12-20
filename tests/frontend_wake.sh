#!/system/bin/sh
# Android smoke test: sh frontend_wake.sh /path/to/dropcache_body.sh
# Run as adb shell. Use temporary files, never start the worker or change memory.
[ "$(id -u)" = 2000 ] && [ -f "$1" ] || exit 1
tmp=$(mktemp -d /data/local/tmp/frontend.XXXXXX) || exit 1
fail() { echo "FAIL: $*" >&2; exit 1; }
trap 'stop_frontend; rm -f "$tmp"/{body,conf,log,.aynram-wake,.aynram-wake-plus,other}; rmdir "$tmp"' EXIT
sed -e '/^main "\$@"/,$d' -e 's|^  files=/data/user/0/.*|  files=$tmp|' "$1" > "$tmp/body" || exit 1
. "$tmp/body"
CONF=$tmp/conf
LOG=$tmp/log
LOGMAX=65536
start_frontend
[ -z "$frontend_pid" ] || fail "enabled by default"
echo 'FRONTEND=../bad' > "$CONF"
read_config
[ -z "$FRONTEND" ] || fail "invalid package accepted"
echo 'FRONTEND=com.example.frontend' > "$CONF"
read_config
[ "$FRONTEND" = com.example.frontend ] || fail "package ignored"

for PLUS in 0 1; do
  start_frontend
  [ -n "$frontend_pid" ] || fail "listener missing"
  basic=.aynram-wake
  plus=.aynram-wake-plus
  if [ "$PLUS" = 1 ]; then right=$plus; wrong=$basic; else right=$basic; wrong=$plus; fi
  # An active sleep must run to completion even with a matching event.
  ( sleep 0.4; : > "$tmp/$right" ) &
  sleep 1 || fail "active sleep interrupted"
  ( sleep 0.2; : > "$tmp/$right" ) &
  if sleep 5.000 2>/dev/null; then fail "no wake"; fi
  # A wrong marker must leave an idle sleep alone, including after the retries.
  sleep 1.5
  ( sleep 0.2; : > "$tmp/other"; : > "$tmp/$wrong" ) &
  sleep 1.000 || fail "wrong mode"
  stop_frontend
  echo "PASS $right"
done
