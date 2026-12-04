#!/system/bin/sh

MODDIR="$1"
if [ ! -f "$MODDIR/module.prop" ]; then
  _d=${0%/*}
  while [ "$_d" != "/" ] && [ ! -f "$_d/module.prop" ]; do _d=$(dirname "$_d"); done
  [ -f "$_d/module.prop" ] && MODDIR="$_d"
fi
[ -f "$MODDIR/module.prop" ] || MODDIR=/data/adb/modules/planetprefs

ENVDIR="$MODDIR/lib/core/v1"
[ -f "$ENVDIR/service.sh" ] || ENVDIR="$MODDIR"

CONF="$MODDIR/config.conf"
if [ -f "$CONF" ]; then
  . "$CONF"
else
  BEAT=/data/local/tmp/planetprefs_beat
  WDLOCK=/data/local/tmp/planetprefs_watchdog.pid
  WDLOG=/data/local/tmp/planetprefs_watchdog.log
  WD_CHECK=30
  WD_STALE=150
fi

PSA=/data/local/tmp/planetprefs_wd_ps
STALE="${WD_STALE:-150}"
CHECK="${WD_CHECK:-30}"

wdlog() { echo "[$(date '+%m-%d %H:%M:%S')] $*" >> "$WDLOG"; }

if [ -f "$WDLOCK" ]; then
  O=$(cat "$WDLOCK" 2>/dev/null)
  if [ -n "$O" ] && [ -d "/proc/$O" ]; then
    timeout 5 ps -A -o PID,ARGS > "$PSA" 2>/dev/null
    if awk -v p="$O" '$1 == p && /watchdog\.sh/ {found=1} END{exit !found}' "$PSA" 2>/dev/null; then
      exit 0
    fi
  fi
fi
echo $$ > "$WDLOCK"

if [ -f "$WDLOG" ]; then
  SZ=$(wc -c < "$WDLOG" 2>/dev/null)
  if [ "${SZ:-0}" -gt 262144 ] 2>/dev/null; then
    mv -f "$WDLOG" "$WDLOG.old" 2>/dev/null
  fi
fi

wdlog "watchdog start pid=$$"

start_main() {
  [ -f "$ENVDIR/service.sh" ] || return 1
  rm -f "$SVC_LOCK" 2>/dev/null
  setsid nohup sh "$ENVDIR/service.sh" "$MODDIR" >/dev/null 2>&1 </dev/null &
  wdlog "engine restarted"
}

while true; do
  sleep "$CHECK"
  echo $$ > "$WDLOCK" 2>/dev/null

  timeout 5 ps -A -o PID,ARGS > "$PSA" 2>/dev/null
  MP=$(awk '/lib\/core\/v1\/service\.sh/ {print $1; exit}' "$PSA" 2>/dev/null)

  if [ -z "$MP" ]; then
    for _p in $(awk '/service\.sh/ {print $1}' "$PSA" 2>/dev/null); do
      [ "$_p" = "$$" ] && continue
      _cw=$(readlink "/proc/$_p/cwd" 2>/dev/null)
      { [ "$_cw" = "$MODDIR" ] || [ "$_cw" = "$ENVDIR" ]; } && { MP="$_p"; break; }
    done
  fi

  if [ -z "$MP" ]; then
    wdlog "engine missing, restart"
    start_main
    continue
  fi

  if [ -f "$BEAT" ]; then
    MT=$(stat -c %Y "$BEAT" 2>/dev/null)
    NOW=$(date +%s)
    if [ -n "$MT" ]; then
      AGE=$((NOW - MT))
      if [ "$AGE" -gt "$STALE" ]; then
        wdlog "heartbeat stale ${AGE}s, kill $MP"
        kill -9 "$MP" 2>/dev/null
        sleep 3
        start_main
      fi
    fi
  fi
done