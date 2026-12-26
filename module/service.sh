#!/system/bin/sh
# Runs only after boot has completed.
MODDIR=${0%/*}
CONF=/data/adb/rodin_volte.conf
IFACE=vendor.mediatek.hardware.mtkradioex.modem.IMtkRadioExModem
CC_KEYS="carrier_volte_available_bool=true carrier_wfc_ims_available_bool=true carrier_default_wfc_ims_enabled_bool=true editable_wfc_mode_bool=true"
STEP=15     # seconds between checks
SETTLE=20   # radio and phone processes must be this old before we touch them
REPEAT=60   # apply a second time after this, in case carrier config reloads

say() { log -t MdvcVolte "$1"; }

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done

PLMNS="42833 42888"
[ -f "$CONF" ] && . "$CONF"

valid() { # MCC+MNC is 5 or 6 digits
  case "$1" in
    [0-9][0-9][0-9][0-9][0-9]|[0-9][0-9][0-9][0-9][0-9][0-9]) return 0 ;;
  esac
  return 1
}
listed() {
  case " $PLMNS " in *" all "*|*" $1 "*) return 0 ;; esac
  return 1
}

# Tell the radio to allow VoLTE. The call may be one-way, so success here means
# "delivered to the radio service", not "accepted by the modem".
send_mdvc() { # $1 slot index, $2 plmn
  n=$(( $1 + 1 ))
  case "$(service check $IFACE/slot$n 2>&1)" in
    *": found"*) ;;
    *) say "slot$n: radio service not ready"; return 1 ;;
  esac
  out="$(service call $IFACE/slot$n 11 i32 $((7000 + n)) i32 5 \
    s16 MIPC_SET_MDVC_STATE s16 1 s16 "$2" s16 "" s16 "" i32 0 2>&1)" \
    || { say "slot$n: radio call failed: $out"; return 1; }
  case "$out" in
    *Error*|*"does not exist"*|*"Parcel(f"*) say "slot$n: radio call failed: $out"; return 1 ;;
    *"Result: Parcel("*) return 0 ;;
  esac
  say "slot$n: unexpected radio reply: $out"
  return 1
}

carrier_config() { # $1 slot index, rest: key=value pairs, or "clear"
  out="$(CLASSPATH=$MODDIR/ccoverride.dex app_process /system/bin CcOverride "$@" 2>&1)"
  case "$out" in
    *"override applied"*|*"override cleared"*) return 0 ;;
  esac
  say "slot$(( $1 + 1 )): carrier config failed: $out"
  return 1
}

apply_slot() { # $1 slot index, $2 plmn
  setprop persist.radio.midvoltecfg$1.plmn "$2"
  setprop persist.radio.midvoltecfg$1.enable 1
  rc=0
  send_mdvc "$1" "$2" || rc=1
  eval "OVERRIDDEN$1=1"
  carrier_config "$1" $CC_KEYS || rc=1
  [ $rc = 0 ] && say "slot$(( $1 + 1 )): applied plmn=$2"
  return $rc
}

clear_slot() { # SIM isn't in the list: undo what an earlier SIM left in this slot
  [ "$(getprop persist.radio.midvoltecfg$1.enable)" = 1 ] && setprop persist.radio.midvoltecfg$1.enable 0
  eval "o=\$OVERRIDDEN$1"
  if [ "$o" = 1 ]; then
    carrier_config "$1" clear || return 1
    eval "OVERRIDDEN$1=0"
  fi
  say "slot$(( $1 + 1 )): plmn=$2 not in the carrier list, left alone"
}

# Work is redone whenever the SIM, radio process or phone process changes.
handle_slot() { # $1 slot index, $2 plmn
  valid "$2" || { eval "KEY$1="; return; }   # no SIM: start over when it returns
  key="$pids $2"
  eval "old=\$KEY$1 oks=\$OKS$1 fails=\$FAILS$1 next=\$NEXT$1"
  if [ "$key" != "$old" ]; then oks=0; fails=0; next=$now; fi
  if [ "$oks" -lt 2 ] && [ "$now" -ge "$next" ]; then
    if listed "$2"; then
      if apply_slot "$1" "$2"; then res=0; else res=1; fi
    else
      if clear_slot "$1" "$2"; then res=0; oks=1; else res=1; fi
    fi
    if [ $res = 0 ]; then
      oks=$((oks + 1)); fails=0; next=$((now + REPEAT))
    else
      # Retry after 15, 30, 60, 120, 240, then every 300 seconds.
      [ $fails -lt 5 ] && delay=$((15 << fails)) || delay=300
      fails=$((fails + 1)); next=$((now + delay))
    fi
  fi
  eval "KEY$1=\$key OKS$1=\$oks FAILS$1=\$fails NEXT$1=\$next"
}

now=0; stable=0; last_pids=""
while true; do
  sleep $STEP
  now=$((now + STEP))
  radio="$(pidof mtkfusionrild)"
  phone="$(pidof com.android.phone)"
  pids="$radio/$phone"
  if [ "$pids" != "$last_pids" ]; then last_pids=$pids; stable=$now; fi
  [ -n "$radio" ] && [ -n "$phone" ] || continue
  [ $((now - stable)) -ge $SETTLE ] || continue

  # Split explicitly so an empty first SIM stays in slot 0.
  operators="$(getprop gsm.sim.operator.numeric)"
  handle_slot 0 "${operators%%,*}"
  case "$operators" in
    *,*) second=${operators#*,}; handle_slot 1 "${second%%,*}" ;;
  esac
done
