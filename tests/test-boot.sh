#!/bin/bash
set -euo pipefail
src=$PWD/native-daily-v4.sh
sh -n "$src"
sh -n linkss-hook.sh
d=$(mktemp -d); trap 'rm -rf -- "$d"' EXIT
export F="$d" PATH="$d/bin:$PATH"
mkdir "$d/bin" "$d/base" "$d/base/date-pack-ten"
sed -e 's|^base=.*|base="$F/base"|' -e 's|^lease=.*|lease="$F/lease"|' -e 's|^legacy=.*|legacy="$F/legacy"|' \
    -e 's|^light=.*|light="$F/light"|' -e 's|^alarm=.*|alarm="$F/alarm"|' \
    -e 's|^draw=.*|draw="$F/bin/draw"|' "$src" > "$d/fixture.sh"
i=578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423
h=ac76b5e37f441d265a36ba167c9e2758b7883a41c528508ac01148c49c34b074
printf '%s  2026-12-05.png\n' "$h" > "$d/base/date-pack-ten/files.sha256"
printf good > "$d/base/date-pack-ten/2026-12-05.png"
: > "$d/alarm"; echo 0 > "$d/light"
cat > "$d/bin/date" <<'E'
#!/bin/bash
if [[ "$*" == '+%Y-%m-%d' ]]; then echo 2026-12-05; else echo 2026-12-05T12:00:00Z; fi
E
cat > "$d/bin/sha256sum" <<'E'
#!/bin/bash
v=$(cat)
case "$v" in
  *2026-12-05.png) echo '578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423  -';;
  good) echo 'ac76b5e37f441d265a36ba167c9e2758b7883a41c528508ac01148c49c34b074  -';;
  *) echo '0000000000000000000000000000000000000000000000000000000000000000  -';;
esac
E
cat > "$d/bin/nohup" <<'E'
#!/bin/bash
echo "$*" >> "$F/launches"
E
for cmd in draw lipc-get-prop lipc-set-prop lipc-wait-event showlog mkfifo; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$cmd"; done
chmod +x "$d/bin/"*
launch() {
  sh "$d/fixture.sh" "$1" || { cat "$d/base/daily-result-v4.txt" >&2 || :; return 1; }
  for tries in 1 2 3 4 5; do [ -e "$d/launches" ] && break; sleep .1; done
}
sh "$d/fixture.sh" restore
[ ! -e "$d/lease" ] && [ ! -e "$d/launches" ]
mkdir "$d/legacy" "$d/legacy/on"
if sh "$d/fixture.sh" enable; then exit 1; fi
grep -q legacy_calendar_still_enabled "$d/base/daily-result-v4.txt"
[ ! -e "$d/lease" ]
rmdir "$d/legacy/on"
# Keep the inactive legacy directory present.
launch enable
[ -d "$d/base/native-at-boot" ] && [ -d "$d/lease/on" ]
for tries in 1 2 3 4 5; do [ -s "$d/launches" ] && break; sleep .1; done
[ "$(wc -l < "$d/launches")" = 1 ]
if sh "$d/fixture.sh" restore; then exit 1; fi
[ "$(wc -l < "$d/launches")" = 1 ]
rmdir "$d/lease/on" "$d/lease"
printf damaged > "$d/base/date-pack-ten/2026-12-05.png"
if sh "$d/fixture.sh" restore; then exit 1; fi
[ ! -e "$d/lease" ]
grep -q restore_preflight_failed "$d/base/daily-result-v4.txt"
printf good > "$d/base/date-pack-ten/2026-12-05.png"
launch restore
for tries in 1 2 3 4 5; do grep -q 'run restore' "$d/launches" && break; sleep .1; done
[ "$(wc -l < "$d/launches")" = 2 ]
grep -q 'run restore' "$d/launches"
sh "$d/fixture.sh" disable
[ ! -e "$d/base/native-at-boot" ] && [ ! -e "$d/lease/on" ]
rmdir "$d/lease"
sh "$d/fixture.sh" restore
[ ! -e "$d/lease" ]
echo 'PASS native opt-in, duplicate guard, corrupt image fail-closed, reboot restore and disabled stay-off'
