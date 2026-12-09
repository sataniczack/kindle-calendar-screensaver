#!/bin/bash
set -euo pipefail
script=$PWD/native-daily-v4.sh
matcher=$PWD/rtc-match-v4.awk
sh -n "$script"
t=$(mktemp -d)
trap 'rm -f -- "$t"/{date,ps,lipc-get-prop,lipc-set-prop,showlog,draw,calls,events,light,alarm,2026-12-03.png,2026-12-04.png,files.sha256,sleep,settled}; rmdir -- "$t/on" "$t" 2>/dev/null || :' EXIT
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
  if [[ "$MODE" == success && "$n" -ge 7 ]]; then echo 2026-12-04; else echo 2026-12-03; fi
elif [[ "$*" == *%y%m%d* ]]; then echo 261203:160002
else "$REALDATE" "$@"; fi
E
cat > "$t/ps" <<'E'
#!/bin/bash
if [[ "$MODE" == koreader ]]; then echo '123 luajit reader.lua'; else echo '123 native'; fi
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
result=$(test_case success)
echo "$result"
grep -q 'drawn=2026-12-03.png mode=first' <<< "$result"
grep -q 'drawn=2026-12-03.png mode=settle' <<< "$result"
! grep -q 'drawn=2026-12-03.png mode=lock' <<< "$result"
[[ $(grep -c 'daily_queued_epoch=1796313600' <<< "$result") -eq 2 ]]
grep -q 'drawn=2026-12-04.png mode=wake' <<< "$result"
result=$(test_case settling)
grep -q 'lock_enter state=active' <<< "$result"
grep -q 'drawn=2026-12-03.png mode=first' <<< "$result"
rm -f -- "$t/settled"
result=$(test_case unlock)
grep -q 'drawn=2026-12-03.png mode=first' <<< "$result"
! grep -q 'mode=settle\|mode=lock\|daily_queued_epoch=' <<< "$result"
echo 1796309000 > "$t/alarm"
result=$(test_case foreign)
grep -q 'foreign_alarm_preserved' <<< "$result"
! grep -q 'daily_queued_epoch=' <<< "$result"
: > "$t/alarm"; echo 1 > "$t/light"
result=$(test_case light)
! grep -q 'drawn=\|daily_queued_epoch=' <<< "$result"
result=$(test_case koreader)
grep -q 'koreader_active' <<< "$result"
echo 'PASS native: daily target, duplicate Ready, confirmed Beijing RTC, image swap, foreign alarm, frontlight and KOReader guard'
