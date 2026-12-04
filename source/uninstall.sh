#!/system/bin/sh

MODDIR=${0%/*}
[ "$MODDIR" = "$0" ] && MODDIR=/data/adb/modules/planetprefs

pkill -f "lib/core/v1/service.sh" 2>/dev/null
pkill -f "lib/core/v1/watchdog.sh" 2>/dev/null

rm -f /data/local/tmp/planetprefs_svc.pid
rm -f /data/local/tmp/planetprefs_watchdog.pid
rm -f /data/local/tmp/planetprefs_wd_ps
rm -f /data/local/tmp/planetprefs_beat
rm -f "$MODDIR/disable" 2>/dev/null

exit 0