#!/bin/sh
# Native Kindle mode, opt-in via KUAL; never modifies system startup.
set -eu
export LC_ALL=C
base=/mnt/us/extensions/calendar-native-control
lease=/tmp/z-calendar-native-control-v4
legacy=/tmp/z-calendar-native-control-v1
svc=com.lab126.powerd
light=/sys/class/backlight/bl/actual_brightness
alarm=/sys/class/rtc/rtc0/wakealarm
draw=/usr/sbin/eips
data="$base/date-pack-ten"
logfile="$base/daily-result-v4.txt"
self="$base/native-daily-v4.sh"
opt_in="$base/native-at-boot"
direct_opt="$base/native-use-direct"
route_sys=/usr/share/blanket/screensaver
route_stock=/mnt/us/linkss/screensavers
route_link=/mnt/us/linkss
route_dir="$lease/direct-image"
preview_runtime=/tmp/z-calendar-direct-preview-v1
log() { printf '%s %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*"; }
ko_owner=/tmp/z-calendar-ko-owner-v171
proc_root=/proc
ko_claim_live() {
    [ -f "$ko_owner" ] && [ ! -L "$ko_owner" ] || return 1
    read -r ko_pid ko_start ko_extra < "$ko_owner" || return 1
    case "$ko_pid:$ko_start" in :*|*:|*[!0-9:]*|0:*|1:*) return 1;; esac
    [ -z "$ko_extra" ] && [ -r "$proc_root/$ko_pid/stat" ] || return 1
    ko_actual=$(awk '{sub(/^.*[)] /,""); if ($1!="Z" && $1!="X") print $20; exit}' "$proc_root/$ko_pid/stat" 2>/dev/null) || return 1
    [ "$ko_actual" = "$ko_start" ]
}
ko_closed() {
    ! ko_claim_live || return 1
    processes=$(ps) || return 1
    printf '%s\n' "$processes" | awk '
        /koreader[.]sh([[:space:]]|$)/ || (/luajit/ && /reader[.]lua([[:space:]]|$)/) { found=1 }
        END { exit found ? 1 : 0 }'
}
has_opt_in() { [ -d "$opt_in" ] && [ ! -L "$opt_in" ]; }
preflight() {
    [ -x "$draw" ] && [ -r "$light" ] && [ -r "$alarm" ] && ko_closed || return 1
    [ -f "$data/files.sha256" ] && [ ! -L "$data/files.sha256" ] || return 1
    checked=$(sha256sum < "$data/files.sha256" | awk 'NR==1{print $1}')
    [ "$checked" = 578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423 ] || return 1
    day=$(TZ=UTC-8 date +%Y-%m-%d) || return 1
    case "$day" in 20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) return 1;; esac
    file=$(awk -v d="$day" 'BEGIN{if(d>="2026-12-01")print (d>"2036-11-30"?"expiry":d) ".png"}')
    [ -n "$file" ] && [ -f "$data/$file" ] && [ ! -L "$data/$file" ] || return 1
    expected=$(awk -v f="$file" '$2==f {v=$1;n++} END{if(n==1 && length(v)==64)print v;else exit 1}' "$data/files.sha256") || return 1
    actual=$(sha256sum < "$data/$file" | awk 'NR==1{print $1}')
    [ "$actual" = "$expected" ] || return 1
    lipc-get-prop "$svc" state >/dev/null 2>&1
}
same_dir() {
    local i j
    i=$(stat -c '%d:%i' "$1" 2>/dev/null) &&
      j=$(stat -c '%d:%i' "$2" 2>/dev/null) && [ -n "$i" ] && [ "$i" = "$j" ]
}
direct_install() {
    [ ! -d "$preview_runtime" ] && [ ! -f "$route_link/cover" ] &&
      [ ! -f "$route_link/last" ] && [ ! -f "$route_link/beta" ] &&
      [ -f "$route_link/mounted_ss" ] && same_dir "$route_stock" "$route_sys" || return 1
    set -- "$route_sys"/*.png
    [ "$#" -eq 1 ] && [ -f "$1" ] && [ ! -L "$1" ] || return 1
    slot=${1##*/}
    case "$slot" in bg_ss[0-9]*.png|bg_medium_ss[0-9]*.png|bg_small_ss[0-9]*.png|bg_large_ss[0-9]*.png) ;; *) return 1;; esac
    mkdir "$route_dir" || return 1
    printf '%s\n' "$slot" > "$lease/direct-slot" || return 1
    cp "$data/$file" "$route_dir/$slot" || return 1
    [ "$(sha256sum < "$route_dir/$slot" | awk 'NR==1{print $1}')" = "$expected" ] || return 1
    same_dir "$route_stock" "$route_sys" || return 1
    mount --bind "$route_dir" "$route_sys" || return 1
    same_dir "$route_dir" "$route_sys" || return 1
    : > "$lease/direct-owned" || return 1
    printf '%s\n' "$day" > "$lease/direct-day" || return 1
    log "direct_source_ready=$day"
}
direct_remove() {
    [ -d "$route_dir" ] || return 0
    if same_dir "$route_dir" "$route_sys"; then
        umount "$route_sys" || return 1
        same_dir "$route_stock" "$route_sys" || log direct_original_route_changed
    elif [ -f "$lease/direct-owned" ] && ! same_dir "$route_stock" "$route_sys"; then
        # Never unmount a foreign top layer.
        return 1
    fi
    for item in "$route_dir"/bg_*.png; do [ ! -f "$item" ] || rm -f "$item"; done
    rm -f "$lease/direct-slot" "$lease/direct-day" "$lease/direct-owned" "$lease/direct-stage"
    rmdir "$route_dir"
}
case "${1:-}" in
  enable|enable-direct|restore)
    mode=$1
    if [ "$mode" = restore ] && ! has_opt_in; then exit 0; fi
    for c in timeout nohup showlog lipc-get-prop lipc-set-prop lipc-wait-event awk sha256sum mkfifo tr; do
      command -v "$c" >/dev/null || { log "missing_dependency=$c" >> "$logfile"; exit 1; }
    done
    preflight || { log "${mode}_preflight_failed" >> "$logfile"; exit 1; }
    [ ! -d "$preview_runtime" ] || { log exit_direct_preview_first >> "$logfile"; exit 1; }
    [ ! -d "$legacy/on" ] || { log legacy_calendar_still_enabled >> "$logfile"; exit 1; }
    mkdir "$lease" 2>/dev/null || { log current_lease_busy >> "$logfile"; exit 1; }
    if [ "$mode" = enable-direct ]; then
        if [ ! -d "$direct_opt" ] && ! mkdir "$direct_opt"; then rmdir "$lease"; exit 1; fi
    elif [ "$mode" = enable ] && [ -d "$direct_opt" ]; then
        if ! rmdir "$direct_opt"; then rmdir "$lease"; exit 1; fi
    fi
    if [ "$mode" != restore ] && ! has_opt_in; then
        if ! mkdir "$opt_in"; then rmdir "$lease"; exit 1; fi
    fi
    if ! has_opt_in; then rmdir "$lease"; exit 1; fi
    mkdir "$lease/on" || { log guard_create_failed >> "$logfile"; rmdir "$lease"; exit 1; }
    nohup /bin/sh "$self" run "$mode" </dev/null >>"$logfile" 2>&1 &
    exit 0;;
  disable)
    if has_opt_in; then rmdir "$opt_in" || exit 1; fi
    if [ -d "$direct_opt" ]; then rmdir "$direct_opt" || exit 1; fi
    rmdir "$legacy/on" 2>/dev/null || :
    rmdir "$lease/dual-ready-v17" "$lease/on" 2>/dev/null || :
    pid=$(cat "$lease/worker.pid" 2>/dev/null || :)
    case "$pid" in ''|0|1|*[!0-9]*) exit 0;; esac
    expected_enable=$(printf '/bin/sh\n%s\nrun\nenable' "$self")
    expected_direct=$(printf '/bin/sh\n%s\nrun\nenable-direct' "$self")
    expected_restore=$(printf '/bin/sh\n%s\nrun\nrestore' "$self")
    current=$(tr '\000' '\n' < "/proc/$pid/cmdline" 2>/dev/null || :)
    if [ "$current" = "$expected_enable" ] || [ "$current" = "$expected_restore" ] || [ "$current" = "$expected_direct" ]; then
      kill -TERM "$pid" 2>/dev/null || :
    fi
    exit 0;;
  run)
    listener= worker=
    clean() {
      rmdir "$lease/dual-ready-v17" "$lease/on" 2>/dev/null || :
      [ -z "$worker" ] || kill -TERM "$worker" 2>/dev/null || :
      [ -z "$listener" ] || kill -TERM "$listener" 2>/dev/null || :
      [ -z "$worker" ] || wait "$worker" 2>/dev/null || :
      [ -z "$listener" ] || wait "$listener" 2>/dev/null || :
      if ! direct_remove; then log direct_recovery_requires_restart; fi
      rm -f "$lease/worker.pid" "$lease/events"
      rmdir "$lease" 2>/dev/null || :
    }
    trap clean EXIT
    trap 'exit 0' HUP TERM INT
    origin=${2:-}
    case "$origin" in enable|enable-direct|restore) ;; *) exit 64;; esac
    [ -d "$lease/on" ] && has_opt_in || exit 0
    printf '%s\n' "$$" > "$lease/worker.pid"
    [ -d "$lease/on" ] && has_opt_in || exit 0
    preflight || { log startup_preflight_failed; exit 1; }
    mkfifo "$lease/events" || { log fifo_create_failed; exit 1; }
    if [ -d "$direct_opt" ]; then
        direct_install || { log direct_source_unavailable; exit 1; }
    fi
    log "native_daily_started origin=$origin"
    lipc-wait-event -m "$svc" goingToScreenSaver,readyToSuspend,wakeupFromSuspend,outOfScreenSaver > "$lease/events" 2>&1 &
    listener=$!
    /bin/sh "$self" events "$lease/on" "$data" "$light" "$alarm" "$draw" "$base/rtc-match-v4.awk" < "$lease/events" &
    worker=$!
    if [ -d "$direct_opt" ]; then
        # Published only after verified stock bind and creation of both event processes.
        mkdir "$lease/dual-ready-v17" || { log dual_guard_create_failed; exit 1; }
    fi
    wait "$worker" || :
    log native_daily_stopped
    exit 0;;
  events) shift;;
  *) exit 64;;
esac
[ "$#" -eq 6 ] || exit 64
guard=$1; data=$2; light=$3; alarm=$4; draw=$5; matcher=$6
safe() {
    [ -d "$guard" ] && ko_closed || return 1
    level=$(lipc-get-prop "$svc" battLevel 2>/dev/null) || return 1
    case "$level" in [0-9]|[0-9][0-9]|100) ;; *) return 1;; esac
    [ "$level" -ge 25 ] && [ "$(cat "$light" 2>/dev/null)" = 0 ] || return 1
    state=$(lipc-get-prop "$svc" state 2>/dev/null) || return 1
    case "$1:$state" in first:screenSaver|first:readyToSuspend|settle:screenSaver|settle:readyToSuspend|lock:readyToSuspend|wake:screenSaver) return 0;; *) return 1;; esac
}
asset() {
    case "$1" in 20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) return 1;; esac
    f=$(awk -v d="$1" 'BEGIN{if(d>="2026-12-01")print (d>"2036-11-30"?"expiry":d) ".png"}')
    [ -n "$f" ] || return 1
    image="$data/$f"
    [ -f "$image" ] && [ ! -L "$image" ] || return 1
    expected=$(awk -v f="$f" '$2==f {v=$1;n++} END{if(n==1 && length(v)==64)print v;else exit 1}' "$data/files.sha256") || return 1
    actual=$(sha256sum < "$image" | awk 'NR==1{print $1}')
    [ "$actual" = "$expected" ] || return 1
}
paint() {
    asset "$1" && safe "$2" || return 1
    timeout 5 "$draw" -f -g "$image" || return 1
    log "drawn=$f mode=$2 frontlight_after=$(cat "$light" 2>/dev/null || echo unknown)"
}
use_direct() { [ -f "$lease/direct-owned" ]; }
publish_direct() {
    local day_now="$1" slot
    [ -d "$guard" ] && same_dir "$route_dir" "$route_sys" || return 1
    [ "$(cat "$lease/direct-day" 2>/dev/null)" != "$day_now" ] || return 0
    slot=$(cat "$lease/direct-slot") || return 1
    case "$slot" in bg_ss[0-9]*.png|bg_medium_ss[0-9]*.png|bg_small_ss[0-9]*.png|bg_large_ss[0-9]*.png) ;; *) return 1;; esac
    asset "$day_now" || return 1
    cp "$image" "$lease/direct-stage" || return 1
    [ "$(sha256sum < "$lease/direct-stage" | awk 'NR==1{print $1}')" = "$expected" ] || return 1
    [ -d "$guard" ] && same_dir "$route_dir" "$route_sys" || return 1
    mv -f "$lease/direct-stage" "$route_dir/$slot" || return 1
    printf '%s\n' "$day_now" > "$lease/direct-day" || return 1
    log "direct_source_updated=$day_now"
}
first_frame() {
    # The lock event can arrive before the display transition settles.
    # Probe only during this bounded transition; never poll during standby.
    log "lock_enter state=$(lipc-get-prop "$svc" state 2>/dev/null || echo unknown) frontlight=$(cat "$light" 2>/dev/null || echo unknown)"
    for step in 1 2 3 4; do
        [ -d "$guard" ] && ko_closed || return 1
        if safe first && paint "$(TZ=UTC-8 date +%Y-%m-%d)" first; then return 0; fi
        [ "$step" -eq 4 ] || sleep 1
    done
    log "lock_first_deferred state=$(lipc-get-prop "$svc" state 2>/dev/null || echo unknown) frontlight=$(cat "$light" 2>/dev/null || echo unknown)"
    return 1
}
locked=no
target=0
owned=0
tries=0
done_day=
while IFS= read -r event; do
    [ -d "$guard" ] || { log disabled; exit 0; }
    if ! ko_closed; then
        locked=no; done_day=; target=0; tries=0; owned=0
        # Maintain tomorrow's native stock asset while KOReader is open.
        # Never paint or touch the alarm from this branch.
        if use_direct; then
            today=$(TZ=UTC-8 date +%Y-%m-%d)
            publish_direct "$today" || { log direct_source_reverted; exit 1; }
        fi
        log koreader_active
        continue
    fi
    now=$(date +%s)
    case "$now" in ''|*[!0-9]*) exit 1;; esac
    case "$event" in
      goingToScreenSaver*)
        locked=yes; done_day=; target=0; tries=0
        if use_direct; then
            today=$(TZ=UTC-8 date +%Y-%m-%d)
            start_day=$(cat "$lease/direct-day") || exit 1
            publish_direct "$today" || { log direct_source_reverted; exit 1; }
            # Normal locks are wholly rendered by the stock UI.
            if [ "$start_day" = "$today" ]; then done_day=$today; fi
        elif first_frame; then
            # The stock screen can finish painting just after the early
            # frame. Reassert once, only while still locked and dark.
            sleep 1
            today=$(TZ=UTC-8 date +%Y-%m-%d)
            if paint "$today" settle; then done_day=$today; fi
        fi
        ;;
      outOfScreenSaver*) locked=no; done_day=; target=0; tries=0;;
      readyToSuspend*)
        [ "$locked" = yes ] && safe lock || continue
        today=$(TZ=UTC-8 date +%Y-%m-%d)
        if [ "$done_day" != "$today" ]; then
            if use_direct; then
                publish_direct "$today" || { log direct_source_reverted; exit 1; }
            fi
            if ! paint "$today" lock; then log "skip_image=$today"; continue; fi
            done_day=$today
        fi
        now=$(date +%s)
        shifted=$((now + 28800))
        midnight=$(((shifted / 86400 + 1) * 86400 - 28800))
        due=$midnight
        [ "$((due - now))" -ge 120 ] || due=$((now + 122))
        # Keep the chosen deadline across repeated Ready events.
        if [ "$target" -gt 0 ] && [ "$target" -ge "$((now - 30))" ]; then due=$target; fi
        # Never schedule outside the asset range; last usable wake is 2036-11-30 Beijing.
        [ "$midnight" -le 2111587200 ] || { log end_of_pack_no_alarm; continue; }
        # Retry only on demonstrated Ready events, against the same fixed deadline.
        if [ "$target" -ne "$due" ]; then target=$due; tries=0; fi
        [ "$tries" -lt 32 ] || continue
        safe lock || continue
        current=$(cat "$alarm" 2>/dev/null) || { log alarm_unreadable; continue; }
        case "$current" in
          ''|0) ;;
          *) if [ "$owned" -gt 0 ] && [ "$current" = "$owned" ]; then
                 log "existing_own_alarm=$current"
             else
                 log foreign_alarm_preserved
             fi
             continue;;
        esac
        now=$(date +%s)
        delay=$((due - now))
        [ "$delay" -ge 120 ] && [ "$delay" -le 86400 ] || continue
        tries=$((tries+1))
        if timeout 3 lipc-set-prop -i "$svc" rtcWakeup "$delay"; then
            owned=$due
            log "daily_queued_epoch=$target try=$tries delay=$delay readback=$(cat "$alarm" 2>/dev/null || echo unreadable)"
        else
            [ "$owned" -eq "$target" ] || owned=0
            log "schedule_failed try=$tries"
        fi
        ;;
      wakeupFromSuspend*)
        [ "$locked" = yes ] && [ "$target" -gt 0 ] && [ "$owned" = "$target" ] || continue
        delta=$((now - target))
        if [ "$delta" -lt -30 ]; then tries=0; log early_wake_no_draw; continue; fi
        target_now=$target
        target=0
        [ "$delta" -le 30 ] || { log late_wake_no_draw; continue; }
        anchor=$(date -u '+%y%m%d:%H%M%S')
        sleep 5
        if ! timeout 8 showlog 2>/dev/null |
            grep -E 'powerd\[[0-9]+\].*:wakeup:from=SUSPENDED,reason' | tail -16 |
            awk -v wake_utc="$anchor" -f "$matcher"; then
            log rtc_reason_unconfirmed
            continue
        fi
        remaining=$((target_now - $(date +%s)))
        if [ "$remaining" -gt 0 ] && [ "$remaining" -le 30 ]; then sleep "$remaining"; fi
        [ "$(date +%s)" -ge "$target_now" ] || continue
        today=$(TZ=UTC-8 date +%Y-%m-%d)
        if use_direct; then
            publish_direct "$today" || { log direct_source_reverted; exit 1; }
        fi
        if [ "$done_day" != "$today" ] && paint "$today" wake; then
            done_day=$today
            log daily_wake_updated
        else
            log daily_wake_kept_image
        fi
        ;;
    esac
done
