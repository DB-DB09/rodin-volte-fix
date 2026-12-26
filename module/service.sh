#!/system/bin/sh
# Runs only after boot has completed.
MODDIR=${0%/*}
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done

########## VoLTE / VoWiFi ##########
IFACE=vendor.mediatek.hardware.mtkradioex.modem.IMtkRadioExModem
CC_KEYS="carrier_volte_available_bool=true carrier_wfc_ims_available_bool=true carrier_default_wfc_ims_enabled_bool=true editable_wfc_mode_bool=true"

apply_slot() { # $1 slot index (0/1), $2 plmn
  n=$(( $1 + 1 ))
  setprop persist.radio.midvoltecfg$1.plmn "$2"
  setprop persist.radio.midvoltecfg$1.enable 1
  service call $IFACE/slot$n 11 i32 $((7000 + n)) i32 5 \
    s16 MIPC_SET_MDVC_STATE s16 1 s16 "$2" s16 "" s16 "" i32 0 >/dev/null 2>&1
  CLASSPATH=$MODDIR/ccoverride.dex app_process /system/bin CcOverride $1 $CC_KEYS >/dev/null 2>&1
  log -t MdvcVolte "applied slot$n plmn=$2 (rc=$?)"
}

apply_operator() {
  case "$2" in
    [0-9][0-9][0-9][0-9][0-9]|[0-9][0-9][0-9][0-9][0-9][0-9])
      apply_slot "$1" "$2"
      ;;
  esac
}

apply_all() {
  operators="$1"
  # Split explicitly so an empty first SIM stays in slot 0.
  apply_operator 0 "${operators%%,*}"
  case "$operators" in
    *,*) second=${operators#*,}; apply_operator 1 "${second%%,*}" ;;
  esac
}

sleep 15
operators="$(getprop gsm.sim.operator.numeric)"
radio_pid="$(pidof mtkfusionrild)"
apply_all "$operators"
# Repeat once for carrier config updates during boot.
sleep 60
operators="$(getprop gsm.sim.operator.numeric)"
radio_pid="$(pidof mtkfusionrild)"
apply_all "$operators"

while true; do
  sleep 15
  new_pid="$(pidof mtkfusionrild)"
  [ -n "$new_pid" ] || continue
  new_operators="$(getprop gsm.sim.operator.numeric)"
  if [ "$new_pid" != "$radio_pid" ] || [ "$new_operators" != "$operators" ]; then
    apply_all "$new_operators"
    radio_pid=$new_pid
    operators=$new_operators
  fi
done
