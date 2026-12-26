#!/bin/bash
# Runs module/service.sh against fake Android commands and a fake clock. No phone needed.
cd "$(dirname "$0")/.." || exit 1
SVC=$PWD/module/service.sh; fail=0
sim() ( # $1 scenario -> event log
  S=$1; T=0; P0=0; P1=0; exec 3>&1
  getprop() { case $1 in
    sys.boot_completed) echo 1 ;;
    persist.radio.midvoltecfg0.enable) echo $P0 ;;
    persist.radio.midvoltecfg1.enable) echo $P1 ;;
    gsm.sim.operator.numeric) case $S in
      late) [ $T -ge 100 ] && echo 42833,42888 || echo , ;;
      empty1) echo ,42888 ;;
      unlisted) echo 42899,31026 ;;
      swap) [ $T -ge 200 ] && echo 42899 || echo 42833 ;;
      reinsert) if [ $T -ge 200 ] && [ $T -lt 260 ]; then echo; else echo 42833; fi ;;
      *) echo 42833,42888 ;; esac ;;
  esac; }
  pidof() { case $S:$1 in
    rild:mtkfusionrild) [ $T -ge 200 ] && echo 900 || echo 500 ;;
    phone:com.android.phone) [ $T -ge 200 ] && echo 901 || echo 501 ;;
    *) echo 500 ;; esac; }
  setprop() { case $1 in *cfg0.enable) P0=$2 ;; *cfg1.enable) P1=$2 ;; esac; echo "$T set $1=$2" >&3; }
  log() { echo "$T log $3" >&3; }
  service() {
    if [ $S = rild ] && [ $T -ge 200 ] && [ $T -lt 260 ]; then echo "Service $2: not found"; return 0; fi
    if [ $1 = check ]; then echo "Service $2: found"; return 0; fi
    if [ $S = callerr ] && [ $T -lt 100 ]; then echo 'Result: Parcel(Error: 0xffffffffffffffb6 "Not a data message")'; return 0; fi
    echo "$T sent ${2##*/} ${13}" >&3; echo 'Result: Parcel(NULL)'; }
  app_process() { if [ $S = nosub ] && [ $T -lt 90 ]; then echo "no active subscription"; return 2; fi
    if [ "$4" = clear ]; then echo "$T clear $3" >&3; echo "override cleared"; else echo "$T cc $3" >&3; echo "override applied: x"; fi; }
  sleep() { T=$((T + $1)); [ $T -gt 900 ] && exit 0; }
  . "$SVC"
)
has() { if grep -qE -- "$2" <<<"$OUT"; then echo "ok   $S: $1"; else echo "FAIL $S: $1"; fail=1; fi; }
hasnt() { if grep -qE -- "$2" <<<"$OUT"; then echo "FAIL $S: $1"; fail=1; else echo "ok   $S: $1"; fi; }
count() { n=$(grep -cE -- "$3" <<<"$OUT"); if [ "$n" = "$2" ]; then echo "ok   $S: $1"; else echo "FAIL $S: $1 (got $n)"; fail=1; fi; }
run() { S=$1; OUT=$(sim "$1" 2>&1); [ -n "$V" ] && echo "$OUT"; hasnt "no shell errors" 'line [0-9]+:'; }

run normal;   has "radio gets the operator code" 'sent slot1 42833'; count "each slot applied exactly twice" 4 ' applied plmn='
run empty1;   has "SIM 2 stays in slot 2" 'slot2: applied plmn=42888'; hasnt "slot 1 untouched" 'slot1'
run late;     has "applied once SIMs load" '^1[0-9][0-9] log slot1: applied'
run nosub;    has "failure logged" 'carrier config failed'; count "recovers" 4 ' applied plmn='
run callerr;  has "radio error logged" 'radio call failed'; count "recovers" 4 ' applied plmn='
run rild;     has "waits for radio" 'not ready'; has "re-applied after restart" '^(2[6-9]|[3-9][0-9])[0-9] log slot1: applied'
run phone;    has "re-applied after phone app restart" '^2[2-9][0-9] log slot1: applied'
run unlisted; hasnt "nothing sent" ' (sent|cc|clear) '
run swap;     has "old override cleared" ' clear 0'; has "property turned off" 'cfg0.enable=0'; hasnt "new SIM not enabled" 'sent slot1 42899'
run reinsert; has "re-applied after SIM returns" '^2[6-9][0-9] log slot1: applied'
exit $fail
