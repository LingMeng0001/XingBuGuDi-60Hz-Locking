#!/system/bin/sh

SKIPUNZIP=0

ui_print "- Installing Xing Bu Gu Di 60Hz Locking"

for f in "assets/prefs.xml" "lib/core/v1/service.sh" "lib/core/v1/watchdog.sh" "config.conf"; do
  if [ ! -f "$MODPATH/$f" ]; then
    ui_print "! missing $f"
    abort "! module incomplete"
  fi
done

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/customize.sh" 0 0 0755
set_perm "$MODPATH/lib/core/v1/service.sh" 0 0 0755
set_perm "$MODPATH/lib/core/v1/watchdog.sh" 0 0 0755
set_perm "$MODPATH/config.conf" 0 0 0644
set_perm "$MODPATH/assets/prefs.xml" 0 0 0644

ui_print "- permissions applied"
ui_print "- target: /storage/emulated/0/游戏/星布谷地/"
ui_print "- reboot to activate"