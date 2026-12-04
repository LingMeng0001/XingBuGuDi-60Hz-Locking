#!/system/bin/sh

D=${0%/*}
[ "$D" = "$0" ] && D=.
D=$(cd "$D" 2>/dev/null && pwd) || D=/data/adb/modules/planetprefs
[ -f "$D/module.prop" ] || D=/data/adb/modules/planetprefs

ENGINE="$D/lib/core/v1/service.sh"
[ -f "$ENGINE" ] || exit 0

exec sh "$ENGINE" "$D"