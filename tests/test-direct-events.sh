#!/bin/bash
set -euo pipefail
script=$PWD/native-daily-v4.sh
matcher=$PWD/rtc-match-v4.awk
sh -n "$script"
t=$(mktemp -d)
trap 'rm -f -- "$t"/{date,ps,lipc-get-prop,lipc-set-prop,showlog,draw,calls,events,light,alarm,2026-12-03.png,2026-12-04.png,files.sha256,sleep,settled}; rm -f -- "$t"/{direct-test.sh,system,runtime/direct-owned,runtime/direct-slot,runtime/direct-day,runtime/direct-image/bg_ss00.png}; rm -f -- "$t"/{owner,proc/42/stat}; rmdir -- "$t/on" "$t/runtime/direct-image" "$t/runtime" "$t/proc/42" "$t/proc" "$t" 2>/dev/null || :' EXIT
mkdir "$t/on"
export FIX="$t" PATH="$t:$PATH"
export REALDATE=$(command -v date)
cat > "$t/date" <<'E'
#!/bin/bash
if [[ "$*" == '+%s' ]]; then
  read -r n < "$FIX/calls" || n=0
  echo $((n+1)) > "$FIX/calls"
  if [[ "$MODE" == success && "$n" -ge 7 ]]; then echo 1796313602; else echo 1796310000; fi
elif [[ "$*" == '+%Y-%m-%d' ]]; then
  read -r n < "$FIX/calls" || n=0
  if [[ "$MODE" == ko_midnight || ( "$MODE" == success && "$n" -ge 7 ) ]]; then echo 2026-12-04; else echo 2026-12-03; fi
elif [[ "$*" == *%y%m%d* ]]; then echo 261203:160002
else "$REALDATE" "$@"; fi
E
cat > "$t/ps" <<'E'
#!/bin/bash
if [[ "$MODE" == koreader || "$MODE" == ko_midnight ]]; then echo '123 luajit reader.lua'; else echo '123 native'; fi
E
cat > "$t/lipc-get-prop" <<'E'
#!/bin/bash
case "$2" in
 battLevel) echo 75;;
 state)
  read -r n < "$FIX/calls" || n=0
  if [[ "$MODE" == unlock && -f "$FIX/settled" ]]; then echo active; elif [[ "$MODE" == settling && ! -f "$FIX/settled" ]]; then echo active; elif [[ "$MODE" == success && "$n" -ge 7 ]]; then echo screenSaver; else echo readyToSuspend; fi;;
esac
E
cat > "$t/lipc-set-prop" <<'E'
#!/bin/bash
[[ "$1" == -i && "$3" == rtcWakeup && "$4" == 3600 ]] || exit 4
echo queued
E
cat > "$t/showlog" <<'E'
#!/bin/bash
echo '261204:000002 powerd[123]:wakeup:from=SUSPENDED,reason = unknown.POWERD_WAKEUP_REASON_RTC'
E
cat > "$t/draw" <<'E'
#!/bin/bash
[[ "$1" == -f && "$2" == -g && -f "$3" ]]
E
cat > "$t/sleep" <<'E'
#!/bin/bash
if [[ "$MODE" == settling || "$MODE" == unlock ]]; then touch "$FIX/settled"; fi
E
chmod +x "$t"/{date,ps,lipc-get-prop,lipc-set-prop,showlog,draw,sleep}
printf a > "$t/2026-12-03.png"; printf b > "$t/2026-12-04.png"
(cd "$t"; for f in 2026-12-03.png 2026-12-04.png; do sha256sum < "$f" | awk -v file="$f" '{ print $1 "  " file }'; done > files.sha256)
printf 'goingToScreenSaver\nreadyToSuspend\nreadyToSuspend\nwakeupFromSuspend\n' > "$t/events"
echo 0 > "$t/light"; : > "$t/alarm"
test_case() {
  export MODE="$1"; echo 0 > "$t/calls"
  sh "$script" events "$t/on" "$t" "$t/light" "$t/alarm" "$t/draw" "$matcher" < "$t/events"
}
mkdir -p "$t/runtime/direct-image"
ln -s "$t/runtime/direct-image" "$t/system"
sed -e 's|^ko_owner=.*|ko_owner="$FIX/owner"|' -e 's|^proc_root=.*|proc_root="$FIX/proc"|' -e 's|^lease=.*|lease="$FIX/runtime"|' -e 's|^route_sys=.*|route_sys="$FIX/system"|' -e 's|^    i=$(stat -c|    i=$(stat -L -c|' -e 's|j=$(stat -c|j=$(stat -L -c|' "$script" > "$t/direct-test.sh"
old_script=$script
script="$t/direct-test.sh"
touch "$t/runtime/direct-owned"
echo bg_ss00.png > "$t/runtime/direct-slot"
echo 2026-12-03 > "$t/runtime/direct-day"
cp "$t/2026-12-03.png" "$t/runtime/direct-image/bg_ss00.png"
result=$(test_case success)
echo "$result"
! grep -q 'mode=first\|mode=settle\|mode=lock' <<< "$result"
grep -q 'drawn=2026-12-04.png mode=wake' <<< "$result"
grep -q 'direct_source_updated=2026-12-04' <<< "$result"
cmp "$t/2026-12-04.png" "$t/runtime/direct-image/bg_ss00.png"
grep -q 'daily_queued_epoch=1796313600' <<< "$result"
echo 'PASS integrated direct mode: ordinary lock does not paint; midnight switches stock asset then draws while locked'
echo 2026-12-03 > "$t/runtime/direct-day"
cp "$t/2026-12-03.png" "$t/runtime/direct-image/bg_ss00.png"
result=$(test_case ko_midnight)
grep -q 'direct_source_updated=2026-12-04' <<< "$result"
grep -q 'koreader_active' <<< "$result"
! grep -q 'drawn=\|daily_queued_epoch=' <<< "$result"
cmp "$t/2026-12-04.png" "$t/runtime/direct-image/bg_ss00.png"
echo 'PASS KOReader owns lock: native updates only its future stock asset, no drawing or RTC write'

mkdir -p "$t/proc/42"
printf '42 (lua reader) S %s%s\n' "$(printf '0 %.0s' {1..18})" 987 > "$t/proc/42/stat"
printf '42 987\n' > "$t/owner"
result=$(test_case foreign)
grep -q 'koreader_active' <<< "$result"
! grep -q 'drawn=\|daily_queued_epoch=' <<< "$result"
printf '42 988\n' > "$t/owner"
echo 1796309000 > "$t/alarm"
result=$(test_case foreign)
! grep -q 'koreader_active' <<< "$result"
grep -q 'foreign_alarm_preserved' <<< "$result"
echo 'PASS live KOReader claim overrides misleading ps, recycled/stale PID does not'
