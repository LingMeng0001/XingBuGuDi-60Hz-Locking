#!/system/bin/sh

MODDIR="$1"
if [ ! -f "$MODDIR/module.prop" ]; then
  MODDIR=${0%/*}
  _d="$MODDIR"
  while [ "$_d" != "/" ] && [ ! -f "$_d/module.prop" ]; do _d=$(dirname "$_d"); done
  [ -f "$_d/module.prop" ] && MODDIR="$_d"
fi
[ -f "$MODDIR/module.prop" ] || MODDIR=/data/adb/modules/planetprefs
MODDIR=$(cd "$MODDIR" 2>/dev/null && pwd) || MODDIR=/data/adb/modules/planetprefs

ENVDIR="$MODDIR/lib/core/v1"
[ -f "$ENVDIR/service.sh" ] || ENVDIR="$MODDIR"

CONF="$MODDIR/config.conf"
if [ -f "$CONF" ]; then
  . "$CONF"
else
  PKG="com.miHoYo.Planet"
  GAME_DIR="/storage/emulated/0/游戏/星布谷地"
  PREFS_NAME="com.miHoYo.Planet.v2.playerprefs.xml"
  SRC_REL="assets/prefs.xml"
  INTERVAL_REPLACE=300
  STEP=5
  INTERVAL_IDLE=10
  DELAY_AFTER_EXIT=5
  LOG=/data/local/tmp/planetprefs.log
  LOGMAX=262144
  BEAT=/data/local/tmp/planetprefs_beat
  SVC_LOCK=/data/local/tmp/planetprefs_svc.pid
  WDLOCK=/data/local/tmp/planetprefs_watchdog.pid
  WDLOG=/data/local/tmp/planetprefs_watchdog.log
  DISABLE_FLAG_REL="disable"
  WD_CHECK=30
  WD_STALE=150
  BACKUP_ENABLE=0
  BACKUP_DIR="/storage/emulated/0/游戏/星布谷地/自动备份"
  BACKUP_KEEP=5
fi

SRC="$MODDIR/$SRC_REL"
DST="$GAME_DIR/$PREFS_NAME"
DISABLE_FLAG="$MODDIR/$DISABLE_FLAG_REL"

log() { echo "[$(date '+%m-%d %H:%M:%S')] $*" >> "$LOG"; }

log_rotate() {
  [ -f "$LOG" ] || return 0
  SZ=$(wc -c < "$LOG" 2>/dev/null)
  if [ "${SZ:-0}" -gt "${LOGMAX:-262144}" ] 2>/dev/null; then
    mv -f "$LOG" "$LOG.old" 2>/dev/null
  fi
}

beat() { date +%s > "$BEAT" 2>/dev/null; }

SDK=$(getprop ro.build.version.sdk 2>/dev/null)
[ -n "$SDK" ] || SDK=0
ANDROID_V=$(getprop ro.build.version.release 2>/dev/null)
[ -n "$ANDROID_V" ] || ANDROID_V="unknown"

HAS_PIDOF=0
command -v pidof >/dev/null 2>&1 && HAS_PIDOF=1

acquire_lock() {
  if [ -f "$SVC_LOCK" ]; then
    O=$(cat "$SVC_LOCK" 2>/dev/null)
    if [ -n "$O" ] && [ -d "/proc/$O" ]; then
      OARGS=$(tr '\0' ' ' < "/proc/$O/cmdline" 2>/dev/null)
      case "$OARGS" in
        *planetprefs*|*lib/core/v1/service.sh*) return 1 ;;
      esac
    fi
  fi
  echo $$ > "$SVC_LOCK"
  return 0
}

game_running() {
  if [ "$HAS_PIDOF" = "1" ]; then
    [ -n "$(pidof "$PKG" 2>/dev/null)" ]
  else
    ps -A 2>/dev/null | awk -v p="$PKG" '$NF == p || $0 ~ p {found=1} END{exit !found}'
  fi
}

do_replace() {
  [ -f "$DISABLE_FLAG" ] && return 0
  [ ! -f "$SRC" ] && { log "ERR src missing"; return 1; }
  [ ! -d "$GAME_DIR" ] && { log "ERR game dir missing"; return 1; }

  if [ "$BACKUP_ENABLE" = "1" ] && [ -f "$DST" ]; then
    mkdir -p "$BACKUP_DIR" 2>/dev/null
    TS=$(date '+%Y%m%d%H%M%S')
    cp -f "$DST" "$BACKUP_DIR/$PREFS_NAME.$TS" 2>/dev/null
    N=$(ls -1 "$BACKUP_DIR" 2>/dev/null | wc -l)
    if [ "$N" -gt "$BACKUP_KEEP" ] 2>/dev/null; then
      ls -1t "$BACKUP_DIR" 2>/dev/null | tail -n +$((BACKUP_KEEP + 1)) | while read f; do
        rm -f "$BACKUP_DIR/$f" 2>/dev/null
      done
    fi
  fi

  tmp="$DST.pptmp"
  if ! cp -f "$SRC" "$tmp" 2>/dev/null; then
    rm -f "$tmp" 2>/dev/null
    log "ERR copy tmp failed"
    return 1
  fi

  if [ -f "$DST" ]; then
    chown --reference="$DST" "$tmp" 2>/dev/null
    chmod --reference="$DST" "$tmp" 2>/dev/null
  else
    chmod 660 "$tmp" 2>/dev/null
  fi

  if mv -f "$tmp" "$DST" 2>/dev/null; then
    log "OK replaced"
    return 0
  fi

  rm -f "$tmp" 2>/dev/null
  log "ERR mv failed"
  return 1
}

start_watchdog() {
  [ -f "$ENVDIR/watchdog.sh" ] || return 0
  O=$(cat "$WDLOCK" 2>/dev/null)
  if [ -n "$O" ] && [ -d "/proc/$O" ]; then return 0; fi
  setsid nohup sh "$ENVDIR/watchdog.sh" "$MODDIR" >/dev/null 2>&1 </dev/null &
}

log_rotate

if ! acquire_lock; then
  log "another instance running, exit"
  exit 0
fi

log "engine start pid=$$ sdk=$SDK"

if [ ! -f "$SRC" ]; then
  log "FATAL src missing: $SRC"
  exit 1
fi

start_watchdog
beat

while true; do
  beat
  log_rotate

  if [ -f "$DISABLE_FLAG" ]; then
    sleep "$INTERVAL_IDLE"
    continue
  fi

  if ! game_running; then
    sleep "$INTERVAL_IDLE"
    continue
  fi

  log "game started"
  do_replace
  beat

  elapsed=0
  exited=0
  while [ "$elapsed" -lt "$INTERVAL_REPLACE" ]; do
    sleep "$STEP"
    beat
    elapsed=$((elapsed + STEP))
    if ! game_running; then
      exited=1
      break
    fi
  done

  if [ "$exited" -eq 1 ]; then
    log "game exited, wait ${DELAY_AFTER_EXIT}s"
    sleep "$DELAY_AFTER_EXIT"
    beat
    if ! game_running; then
      do_replace
    fi
    continue
  fi

  if game_running; then
    do_replace
  else
    log "game exited, wait ${DELAY_AFTER_EXIT}s"
    sleep "$DELAY_AFTER_EXIT"
    beat
    if ! game_running; then
      do_replace
    fi
  fi
done