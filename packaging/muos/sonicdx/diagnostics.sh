#!/bin/bash
# Sourced only for debug sessions. No root, external network or hardware writes.
sonic_debug_sample() {
    local pid="$1" file="$2" ticks hz last_ticks="" last_time="" now line rest cpu rss peak threads avail temp freq path v
    local -a fields
    hz=$(getconf CLK_TCK 2>/dev/null) || hz=0
    [[ "$hz" =~ ^[0-9]+$ ]] || hz=0
    printf 'utc,uptime_s,pid,cpu_ticks,cpu_pct_one_core,rss_kib,peak_rss_kib,threads,mem_available_kib,max_temp_millideg,max_cpu_khz\n' > "$file" || return
    while [[ -r "/proc/$pid/stat" && -r "/proc/$pid/status" ]]; do
        IFS= read -r line < "/proc/$pid/stat" || break
        rest=${line##*) }
        read -r -a fields <<< "$rest"
        [[ ${#fields[@]} -ge 13 && "${fields[0]}" != Z ]] || break
        ticks=$((fields[11]+fields[12]))
        read -r now _ < /proc/uptime || break
        cpu=NA
        if [[ -n "$last_ticks" && $hz -gt 0 ]]; then
            cpu=$(awk -v t="$ticks" -v p="$last_ticks" -v n="$now" -v l="$last_time" -v h="$hz" 'BEGIN { if(n>l && t>=p) printf "%.1f",100*(t-p)/(h*(n-l)); else print "NA" }')
        fi
        last_ticks=$ticks; last_time=$now
        read -r rss peak threads < <(awk 'BEGIN{r=p=t="NA"} /^VmRSS:/{r=$2} /^VmHWM:/{p=$2} /^Threads:/{t=$2} END{print r,p,t}' "/proc/$pid/status" 2>/dev/null)
        avail=$(awk '/^MemAvailable:/{print $2;found=1} END{if(!found) print "NA"}' /proc/meminfo 2>/dev/null)
        temp=NA; freq=NA
        for path in /sys/class/thermal/thermal_zone*/temp; do
            [[ -r "$path" ]] || continue
            read -r v < "$path" || continue
            [[ "$v" =~ ^-?[0-9]+$ ]] || continue
            [[ "$temp" == NA || "$v" -gt "$temp" ]] && temp=$v
        done
        for path in /sys/devices/system/cpu/cpufreq/policy*/scaling_cur_freq; do
            [[ -r "$path" ]] || continue
            read -r v < "$path" || continue
            [[ "$v" =~ ^[0-9]+$ ]] || continue
            [[ "$freq" == NA || "$v" -gt "$freq" ]] && freq=$v
        done
        printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' "$(date -u +%FT%TZ)" "$now" "$pid" "$ticks" "$cpu" "${rss:-NA}" "${peak:-NA}" "${threads:-NA}" "${avail:-NA}" "$temp" "$freq" >> "$file" || break
        sleep 5
    done
}
sonic_debug_run() {
    local game_pid monitor_pid rc stats="$GAMEDIR/stats.csv"
    if [[ -f "$stats" ]]; then mv -f -- "$stats" "$GAMEDIR/stats.previous.csv" || return 2; fi
    if [[ "${SONIC_DIAGNOSTICS_TRACE:-1}" == 1 ]]; then
        printf '[debug] guest thread traces enabled; process stats every 5 s\n'
        export GCRT_TRACE_GUEST_THREADS=1
    else
        printf '[performance] process stats every 5 s; guest thread traces disabled\n'
        unset GCRT_TRACE_GUEST_THREADS
    fi
    # Keep SDL/PortMaster in the foreground launcher process group. Only the
    # monitor is additional; forward termination to the exact child.
    "$@" <&0 &
    game_pid=$!
    sonic_debug_sample "$game_pid" "$stats" &
    monitor_pid=$!
    trap 'kill -TERM "$game_pid" 2>/dev/null || true' TERM
    trap 'kill -INT "$game_pid" 2>/dev/null || true' INT
    wait "$game_pid"; rc=$?
    if kill -0 "$game_pid" 2>/dev/null; then wait "$game_pid"; rc=$?; fi
    kill "$monitor_pid" 2>/dev/null || true
    wait "$monitor_pid" 2>/dev/null || true
    trap - TERM INT
    return "$rc"
}
