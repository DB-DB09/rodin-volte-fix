#!/system/bin/sh
# Runs early in boot, so wait until persistent properties are loaded.
(
  until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
  PATH=$PATH:/data/adb/ksu/bin:/data/adb/magisk:/data/adb/ap/bin
  for s in 0 1; do
    for k in enable plmn; do
      p=persist.radio.midvoltecfg$s.$k
      [ -n "$(getprop $p)" ] || continue
      resetprop -p --delete $p 2>/dev/null
      # Without resetprop the property can't be deleted, so turn it off.
      if [ $k = enable ] && [ -n "$(getprop $p)" ]; then setprop $p 0; fi
    done
  done
  rm -f /data/adb/rodin_volte.conf
) &
