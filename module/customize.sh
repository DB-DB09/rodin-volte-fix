# Sourced by the KernelSU/Magisk installer.
found=0
for p in ro.product.vendor.device ro.product.odm.device ro.product.device ro.product.system.device ro.build.product; do
  [ "$(getprop $p)" = rodin ] && found=1
done
[ "$found" = 1 ] || abort "! This module is only for the Poco X7 Pro (rodin)"

CONF=/data/adb/rodin_volte.conf
if [ -f "$CONF" ]; then
  ui_print "- Keeping your carrier list: $CONF"
else
  cp "$MODPATH/rodin_volte.conf.default" "$CONF"
  ui_print "- Carrier list: $CONF"
fi
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
