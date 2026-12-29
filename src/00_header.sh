#!/usr/bin/env bash
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Server DeepProbe (sdp.sh) — Comprehensive Server Deep Inspection & Benchmark
# Modules:
#   1. Hardware, Bare-Metal SMART Telemetry, Memory, FIO, CPU DeepProbe & GB5
#   2. Dual-Stack IP Quality, RIR/BGP, Multi-DB Risk, Streaming/AI & Mail/DNSBL
#   3. Global/China Latency, NextTrace 9-Route Backtrace & 10Gbps+ Speedtest
# ==============================================================================

SCRIPT_NAME="Server DeepProbe"
CORE_VERSION="v2026.12.28"
PROJECT_URL="https://github.com/Stance-git/server-deep-probe"

if ((BASH_VERSINFO[0] < 4)); then
    echo "ERROR: Bash 4.0 or higher is required!" >&2
    exit 1
fi

# ----------------------------- ANSI Styling -----------------------------------
Font_B="\033[1m"
Font_D="\033[2m"
Font_I="\033[3m"
Font_Red="\033[31m"
Font_Green="\033[32m"
Font_Yellow="\033[33m"
Font_Cyan="\033[36m"
Font_White="\033[37m"
Back_Red="\033[41m"
Back_Green="\033[42m"
Back_Yellow="\033[43m"
Back_Blue="\033[44m"
Back_Cyan="\033[46m"
Font_Suffix="\033[0m"
Font_LineClear="\033[2K"

# ----------------------------- Global State -----------------------------------
LANG_CODE="cn"
FULL_IP=0
MODE_JSON=0
MODE_OUTPUT=0
OUTPUT_FILE=""
_OUTPUT_CREATED=0
MODE_NO_DEP=0
MODE_YES_DEP=0
SKIP_MAIL=0
SKIP_CPUBENCH=0
SKIP_GB5=0
SKIP_FIO=0
SKIP_MEMBENCH=0
SKIP_SPEED=0
SKIP_TRACE=0
UPLOAD_IMG=1
UPLOAD_PASTE=1
UPLOAD_GIST=0
SAVE_LOCAL_LOG=1
LOCAL_LOG_FILE="sdp_history.md"
APPENDED_LOG_PATH=""
ENABLE_TEMP_SWAP=1
REGION_OPT="auto"

SCRIPT_START_TS=0
TIME_HW_S=0
TIME_IP_S=0
TIME_NET_S=0
TIME_TOTAL_S=0

RUN_MOD_HW=1
RUN_MOD_IP=1
RUN_MOD_NET=1

CHECK_V4=1
CHECK_V6=1
HAS_V4=0
HAS_V6=0
IPV4=""
IPV6=""
PRIMARY_CC=""
USE_NIC=""
RAW_PROXY=""
PROXY_LOCAL=""
PROXY_REMOTE=""
PROXY_IS_SOCKS=0

# W3C UA-Reduction compliant Chrome 159 UA + authentic GREASE permutation (seed=159)
# with specific non-integer full build version in Client Hints (159.0.8154.117).
UA_CHROME="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36"
UA_ANDROID="Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Mobile Safari/537.36"
UA_PASTE="ServerDeepProbe/${CORE_VERSION} (+https://github.com/Stance-git/server-deep-probe)"
SEC_CH_UA='"Google Chrome";v="159", "Not/A)Brand";v="8", "Chromium";v="159"'
SEC_CH_UA_FULL_VERSION="159.0.8154.117"
SEC_CH_UA_FULL_VERSION_LIST="\"Google Chrome\";v=\"${SEC_CH_UA_FULL_VERSION}\", \"Not/A)Brand\";v=\"8.0.0.0\", \"Chromium\";v=\"${SEC_CH_UA_FULL_VERSION}\""

MAIN_PID=$$
ORIG_HOME="${HOME:-}"
_CLEANUP_DONE=0
SPINNER_PID=""
GB5_MON_PID=""
WORK_ROOT=""
BIN_ROOT=""
EPHEMERAL_SWAP_FILE=""
ACTIVE_TEMP_FILES=()
KEEP_INSTALLED_DEPS=0
SDP_PKG_MGR=""
SDP_TEMP_PKGS=()

# Module Artifacts & Accumulators
HW_IMG_URL=""
IP4_IMG_URL=""
IP6_IMG_URL=""
NET_IMG_URL=""
PASTE_VIEW_URL=""
PASTE_RAW_URL=""
PASTE_PROVIDER=""
GIST_URL=""

HW_JSON="null"
NET_JSON="null"
JSON_REPORTS=()

HW_ANSI_REPORT=""
NET_ANSI_REPORT=""
IP_ANSI_REPORTS=()

HW_MD_SECTION=""
IP_MD_SECTIONS=()
NET_MD_SECTION=""
SUMMARY_PILLS_PLAIN=""

declare -A L

# Read live memory & swap headroom in KiB (clamped to every ancestor cgroup v1/v2 layer & compatible with old kernels)
# Output: mem_tot_kb|mem_avail_kb|swap_tot_kb|swap_free_kb  (mem_avail_kb = -1 only when no source yielded a reading; 0 when exhausted)
read_live_mem_kb() {
    local proc_mem="${SDP_PROC_MEMINFO:-/proc/meminfo}"
    local proc_cg="${SDP_PROC_CGROUP:-/proc/self/cgroup}"
    local cg_root="${SDP_CGROUP_ROOT:-/sys/fs/cgroup}"
    cg_root="${cg_root%/}"
    [[ -z "$cg_root" ]] && cg_root="/sys/fs/cgroup"

    local mt=0 ma=0 mf=0 mb=0 mc=0 msr=0 st=0 sf=0 k v _
    local have_mem=0 has_ma_field=0 have_sw=0
    if [[ -r "$proc_mem" ]]; then
        while read -r k v _; do
            case "$k" in
                MemTotal:)     mt=$v ;;
                MemAvailable:) ma=$v; has_ma_field=1 ;;
                MemFree:)      mf=$v ;;
                Buffers:)      mb=$v ;;
                Cached:)       mc=$v ;;
                SReclaimable:) msr=$v ;;
                SwapTotal:)    st=$v ;;
                SwapFree:)     sf=$v; have_sw=1 ;;
            esac
        done <"$proc_mem"
    fi
    if ((has_ma_field == 0 && mt > 0)); then
        ma=$((mf + mb + mc + msr))
        ((ma > mt)) && ma=$mt
    fi
    if ((mt > 0 || has_ma_field == 1)); then
        ((ma < 0)) && ma=0
        have_mem=1
    fi

    # Clamp against every ancestor cgroup v2 / v1 layer's own remaining headroom (prevents parent-slice exhaustion blind spots)
    local cg2_leaf="" cg_sub="" cg1_sub=""
    if [[ -r "$proc_cg" ]]; then
        cg_sub=$(awk -F: '$1 == "0" {print $3; exit}' "$proc_cg" 2>/dev/null || true)
        cg1_sub=$(awk -F: '("," $2 ",") ~ /,memory,/ {print $3; exit}' "$proc_cg" 2>/dev/null || true)
    fi
    if [[ -n "$cg_sub" && -d "${cg_root}${cg_sub%/}" ]]; then
        cg2_leaf="${cg_root}${cg_sub%/}"
    elif [[ -r "${cg_root}/memory.max" || -r "${cg_root}/cgroup.controllers" ]]; then
        cg2_leaf="$cg_root"
    fi

    if [[ -n "$cg2_leaf" ]]; then
        local walk="$cg2_leaf" sw_zero=0
        while [[ "$walk" == "$cg_root" || "$walk" == "${cg_root}/"* ]]; do
            if [[ -r "$walk/memory.max" ]]; then
                local v_max
                v_max=$(cat "$walk/memory.max" 2>/dev/null || true)
                if [[ "$v_max" =~ ^[0-9]+$ ]] && ((v_max > 0)); then
                    local cg_lim_kb=$((v_max / 1024))
                    local ccur=0 cfile=0 cshm=0
                    [[ -r "$walk/memory.current" ]] && ccur=$(cat "$walk/memory.current" 2>/dev/null || echo 0)
                    if [[ -r "$walk/memory.stat" ]]; then
                        read -r cfile cshm < <(awk '$1=="file"{f=$2} $1=="shmem"{s=$2} END{printf "%s %s\n", f+0, s+0}' "$walk/memory.stat" 2>/dev/null || echo "0 0")
                    fi
                    [[ "$ccur" =~ ^[0-9]+$ ]] || ccur=0
                    [[ "$cfile" =~ ^[0-9]+$ ]] || cfile=0
                    [[ "$cshm" =~ ^[0-9]+$ ]] || cshm=0
                    # Exclude unevictable shmem/tmpfs from reclaimable page-cache estimate at this exact cgroup layer
                    local evict_b=$((cfile > cshm ? cfile - cshm : 0))
                    local cg_used_b=$((ccur > evict_b ? ccur - evict_b : 0))
                    local cg_av_kb=$((v_max > cg_used_b ? (v_max - cg_used_b) / 1024 : 0))
                    ((mt == 0 || cg_lim_kb < mt)) && mt=$cg_lim_kb
                    if ((have_mem == 0 || cg_av_kb < ma)); then
                        ma=$cg_av_kb
                    fi
                    have_mem=1
                fi
            fi
            if [[ -r "$walk/memory.swap.max" ]]; then
                local v_sw
                v_sw=$(cat "$walk/memory.swap.max" 2>/dev/null || true)
                if [[ "$v_sw" == "0" ]]; then
                    sw_zero=1
                elif [[ "$v_sw" =~ ^[0-9]+$ ]]; then
                    local sw_lim_kb=$((v_sw / 1024))
                    local sw_cur_b=0
                    [[ -r "$walk/memory.swap.current" ]] && sw_cur_b=$(cat "$walk/memory.swap.current" 2>/dev/null || echo 0)
                    [[ "$sw_cur_b" =~ ^[0-9]+$ ]] || sw_cur_b=0
                    local sw_rem_kb=$((v_sw > sw_cur_b ? (v_sw - sw_cur_b) / 1024 : 0))
                    ((st == 0 || sw_lim_kb < st)) && st=$sw_lim_kb
                    if ((have_sw == 0 || sw_rem_kb < sf)); then
                        sf=$sw_rem_kb
                    fi
                    have_sw=1
                fi
            fi
            [[ "$walk" == "$cg_root" ]] && break
            walk="${walk%/*}"
            [[ -z "$walk" ]] && break
        done
        if ((sw_zero == 1)); then
            st=0; sf=0
        fi
    else
        local cg1_root="${cg_root}/memory"
        local cg1_dir="$cg1_root"
        [[ -n "$cg1_sub" && -d "${cg1_root}${cg1_sub%/}" ]] && cg1_dir="${cg1_root}${cg1_sub%/}"
        local walk1="$cg1_dir"
        while [[ "$walk1" == "$cg1_root" || "$walk1" == "${cg1_root}/"* ]]; do
            if [[ -r "$walk1/memory.limit_in_bytes" ]]; then
                local c1max="" c1hier="" c1cur=0 c1cache=0 c1shm=0
                c1max=$(cat "$walk1/memory.limit_in_bytes" 2>/dev/null || true)
                if [[ -r "$walk1/memory.stat" ]]; then
                    read -r c1cache c1shm c1hier < <(awk '
                        $1=="total_cache" || ($1=="cache" && !c){c=$2}
                        $1=="total_shmem" || ($1=="shmem" && !s){s=$2}
                        $1=="hierarchical_memory_limit"{h=$2}
                        END{printf "%s %s %s\n", c+0, s+0, h}
                    ' "$walk1/memory.stat" 2>/dev/null || echo "0 0 ")
                fi
                if [[ "$c1hier" =~ ^[0-9]+$ ]] && ((c1hier > 0)) && { ! [[ "$c1max" =~ ^[0-9]+$ ]] || ((c1hier < c1max)); }; then
                    c1max="$c1hier"
                fi
                if [[ "$c1max" =~ ^[0-9]+$ ]] && ((c1max > 0 && c1max < 9000000000000000)); then
                    local cg1_lim_kb=$((c1max / 1024))
                    [[ -r "$walk1/memory.usage_in_bytes" ]] && c1cur=$(cat "$walk1/memory.usage_in_bytes" 2>/dev/null || echo 0)
                    [[ "$c1cur" =~ ^[0-9]+$ ]] || c1cur=0
                    [[ "$c1cache" =~ ^[0-9]+$ ]] || c1cache=0
                    [[ "$c1shm" =~ ^[0-9]+$ ]] || c1shm=0
                    local ev1_b=$((c1cache > c1shm ? c1cache - c1shm : 0))
                    local cg1_used_b=$((c1cur > ev1_b ? c1cur - ev1_b : 0))
                    local cg1_av_kb=$((c1max > cg1_used_b ? (c1max - cg1_used_b) / 1024 : 0))
                    ((mt == 0 || cg1_lim_kb < mt)) && mt=$cg1_lim_kb
                    if ((have_mem == 0 || cg1_av_kb < ma)); then
                        ma=$cg1_av_kb
                    fi
                    have_mem=1
                fi
            fi
            [[ "$walk1" == "$cg1_root" ]] && break
            walk1="${walk1%/*}"
            [[ -z "$walk1" ]] && break
        done
    fi

    ((have_mem == 0)) && ma=-1
    printf '%s|%s|%s|%s\n' "${mt:-0}" "$ma" "${st:-0}" "${sf:-0}"
}

# Pure-Bash descendant PID collector via /proc/<pid>/stat (zero dependency on ps/pgrep)
_collect_descendant_pids() {
    local root_pid="$1"
    local cur_self="${BASHPID:-$$}"
    if [[ -d /proc ]]; then
        local -A children_map=()
        local p stat_line rest ppid
        for p in /proc/[0-9]*; do
            p="${p#/proc/}"
            [[ "$p" == "$cur_self" ]] && continue
            [[ -r "/proc/$p/stat" ]] || continue
            IFS= read -r stat_line <"/proc/$p/stat" 2>/dev/null || continue
            rest="${stat_line##*) }"
            ppid="${rest#* }"
            ppid="${ppid%% *}"
            [[ "$ppid" =~ ^[0-9]+$ ]] && children_map["$ppid"]+="$p "
        done
        local -a queue=("$root_pid") desc_list=()
        local q child
        while ((${#queue[@]} > 0)); do
            q="${queue[0]}"
            queue=("${queue[@]:1}")
            for child in ${children_map["$q"]:-}; do
                [[ "$child" == "$root_pid" || "$child" == "$cur_self" ]] && continue
                desc_list+=("$child")
                queue+=("$child")
            done
        done
        ((${#desc_list[@]} > 0)) && printf '%s\n' "${desc_list[@]}"
    elif command -v ps >/dev/null 2>&1; then
        ps -eo pid=,ppid= 2>/dev/null | awk -v r="$root_pid" -v s="$cur_self" '
            { p = $1 + 0; pp = $2 + 0; if (p > 0 && p != s) kids[pp] = kids[pp] " " p }
            END {
                q[1] = r + 0; qh = 1; qt = 1
                while (qh <= qt) {
                    cur = q[qh++]
                    n = split(kids[cur], arr, " ")
                    for (i = 1; i <= n; i++) {
                        c = arr[i] + 0
                        if (c > 0 && c != (r + 0) && c != (s + 0) && !seen[c]++) {
                            print c
                            q[++qt] = c
                        }
                    }
                }
            }'
    fi
}

# ----------------------------- Cleanup & Spinner ------------------------------
cleanup_all() {
    [[ $_CLEANUP_DONE -eq 1 ]] && return 0
    _CLEANUP_DONE=1
    stop_spinner

    # 1. Terminate tracked background helpers & any remaining descendant processes before unmounting/deleting files
    local kp
    for kp in "${PREFETCH_BINS_PID:-}" "${GB5_MON_PID:-}"; do
        [[ -n "$kp" ]] && kill -TERM "$kp" 2>/dev/null || true
    done
    local -a desc_pids=()
    mapfile -t desc_pids < <(_collect_descendant_pids "$MAIN_PID" 2>/dev/null || true)
    if ((${#desc_pids[@]} > 0)); then
        kill -TERM "${desc_pids[@]}" 2>/dev/null || true
        sleep 0.15 2>/dev/null || sleep 1
        kill -KILL "${desc_pids[@]}" 2>/dev/null || true
    fi

    # 2. Detach & remove ephemeral swapfile
    if [[ -n "$EPHEMERAL_SWAP_FILE" ]]; then
        swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        EPHEMERAL_SWAP_FILE=""
    fi

    # 3. Remove any registered external benchmark temp files (e.g. FIO/dd on /var/tmp)
    if ((${#ACTIVE_TEMP_FILES[@]} > 0)); then
        local tf_item
        for tf_item in "${ACTIVE_TEMP_FILES[@]}"; do
            [[ -n "$tf_item" ]] && rm -rf "$tf_item" 2>/dev/null || true
        done
        ACTIVE_TEMP_FILES=()
    fi

    # 4. Remove ephemeral runtime binary dir & workspace completely
    if [[ -n "$BIN_ROOT" && -d "$BIN_ROOT" && "$BIN_ROOT" != "$WORK_ROOT"* ]]; then
        rm -rf "$BIN_ROOT" 2>/dev/null || true
    fi
    if [[ -n "$WORK_ROOT" && -d "$WORK_ROOT" ]]; then
        rm -rf "$WORK_ROOT" 2>/dev/null || true
    fi
    if [[ ${_OUTPUT_CREATED:-0} -eq 1 && -n "${OUTPUT_FILE:-}" && -f "$OUTPUT_FILE" && ! -s "$OUTPUT_FILE" ]]; then
        rm -f "$OUTPUT_FILE" 2>/dev/null || true
    fi

    # 5. Roll back any temporary OS packages installed during this run
    if [[ $KEEP_INSTALLED_DEPS -eq 0 && ${#SDP_TEMP_PKGS[@]} -gt 0 ]] && declare -F rollback_ephemeral_packages >/dev/null 2>&1; then
        rollback_ephemeral_packages
    fi
}
trap 'cleanup_all' EXIT
trap 'cleanup_all; exit 130' INT TERM HUP

# Detect live terminal column width on stderr / controlling TTY (0 if unknown)
_detect_tty_cols() {
    local sz="" cols=""
    if sz=$(stty size <&2 2>/dev/null); then
        read -r _ cols <<<"$sz"
        if [[ "$cols" =~ ^[0-9]+$ ]] && ((cols > 0)); then
            printf '%s' "$cols"
            return 0
        fi
    fi
    if [[ -r /dev/tty ]] && sz=$(stty size </dev/tty 2>/dev/null); then
        read -r _ cols <<<"$sz"
        if [[ "$cols" =~ ^[0-9]+$ ]] && ((cols > 0)); then
            printf '%s' "$cols"
            return 0
        fi
    fi
    if [[ "${COLUMNS:-}" =~ ^[0-9]+$ ]] && ((COLUMNS > 0)); then
        printf '%s' "$COLUMNS"
        return 0
    fi
    printf '0'
}

# Fit "[tag]# msg" strictly inside max_cols display columns (CJK-aware, UTF-8 boundary safe)
# Prevents narrow SSH / mobile terminals (e.g. 40 cols) from auto-wrapping spinner frames onto new lines.
_fit_spinner_prefix() {
    local raw_prefix="$1" max_cols="${2:-0}"
    if ! [[ "$max_cols" =~ ^[0-9]+$ ]] || ((max_cols <= 0)); then
        printf '%s' "$raw_prefix"
        return 0
    fi
    LC_ALL=C awk -v MAXW="$max_cols" '
    BEGIN {
        for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
    }
    function char_step(s, idx, slen,   b1, b2, b3) {
        b1 = ord[substr(s, idx, 1)] + 0
        if (b1 < 32 || b1 == 127) { STEP_LEN = 1; STEP_W = 0; return }
        if (b1 < 128) { STEP_LEN = 1; STEP_W = 1; return }
        if (b1 >= 192 && b1 < 224) {
            STEP_LEN = (idx + 1 <= slen ? 2 : 1)
            b2 = (STEP_LEN == 2 ? ord[substr(s, idx + 1, 1)] + 0 : 0)
            STEP_W = (b1 == 204 || (b1 == 205 && b2 < 176)) ? 0 : 1
            return
        }
        if (b1 >= 224 && b1 < 240) {
            if (idx + 2 > slen) { STEP_LEN = 1; STEP_W = 1; return }
            STEP_LEN = 3
            b2 = ord[substr(s, idx + 1, 1)] + 0
            b3 = ord[substr(s, idx + 2, 1)] + 0
            if ((b1 == 226 && b2 == 128 && b3 >= 139 && b3 <= 143) ||
                (b1 == 239 && b2 == 184 && b3 <= 143) ||
                (b1 == 239 && b2 == 187 && b3 == 191)) { STEP_W = 0; return }
            if ((b1 == 225 && (b2 == 132 || (b2 == 133 && b3 <= 159))) ||
                (b1 == 226 && b2 >= 186) ||
                (b1 >= 227 && b1 <= 233) ||
                (b1 == 234 && (b2 <= 147 || b2 >= 176)) ||
                (b1 >= 235 && b1 <= 236) ||
                (b1 == 237 && b2 <= 158) ||
                (b1 == 239 && ((b2 >= 164 && b2 <= 171) ||
                               (b2 == 184 && b3 >= 144) ||
                               (b2 == 185 && b3 <= 175) ||
                               (b2 == 188 && b3 >= 129) ||
                               (b2 == 189 && b3 <= 160) ||
                               (b2 == 191 && b3 >= 160 && b3 <= 166)))) {
                STEP_W = 2; return
            }
            STEP_W = 1; return
        }
        if (b1 >= 240) {
            STEP_LEN = (idx + 3 <= slen ? 4 : 1)
            STEP_W = 2; return
        }
        STEP_LEN = 1; STEP_W = 1
    }
    {
        s = $0
        slen = length(s)
        idx = 1; tot = 0; n = 0
        while (idx <= slen) {
            char_step(s, idx, slen)
            n++
            c_str[n] = substr(s, idx, STEP_LEN)
            c_w[n] = STEP_W
            tot += STEP_W
            idx += STEP_LEN
        }
        if (tot <= MAXW) {
            printf "%s", s
            exit
        }
        if (MAXW <= 2) {
            printf "%s", substr("..", 1, (MAXW > 0 ? MAXW : 0))
            exit
        }
        lim = MAXW - 2
        cur = 0; out = ""
        for (k = 1; k <= n; k++) {
            if (cur + c_w[k] > lim) break
            out = out c_str[k]
            cur += c_w[k]
        }
        printf "%s..", out
        exit
    }' <<<"$raw_prefix"
}

start_spinner() {
    local tag_label="$1" msg="$2" pct="$3"
    stop_spinner
    [[ $MODE_JSON -eq 1 || ! -t 2 ]] && return 0
    (
        trap 'exit 0' TERM INT HUP
        local frames=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏")
        local idx=0 tick=0 cols=0 last_cols=-1
        local raw_pfx="[${tag_label}]# ${msg}" fit_pfx="[${tag_label}]# ${msg}"
        local sfx_reserve=8
        while kill -0 "$MAIN_PID" 2>/dev/null; do
            if ((tick % 10 == 0)); then
                cols=$(_detect_tty_cols)
                if [[ "$cols" != "$last_cols" ]]; then
                    last_cols="$cols"
                    if [[ "$cols" =~ ^[0-9]+$ ]] && ((cols > 0)); then
                        local max_pfx=$((cols - sfx_reserve))
                        ((max_pfx < 4)) && max_pfx=4
                        fit_pfx=$(_fit_spinner_prefix "$raw_pfx" "$max_pfx")
                    else
                        fit_pfx="$raw_pfx"
                    fi
                fi
            fi
            printf "\r\033[?7l${Font_LineClear}${Font_Cyan}${Font_B}%s ${frames[idx]} %02d%%${Font_Suffix}\033[?7h" \
                "$fit_pfx" "$pct" >&2
            idx=$(((idx + 1) % 10))
            tick=$((tick + 1))
            sleep 0.1 2>/dev/null || sleep 1
        done
    ) &
    SPINNER_PID=$!
    disown "$SPINNER_PID" 2>/dev/null || true
}

stop_spinner() {
    if [[ -n "$SPINNER_PID" ]]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        local _sp_w=0
        while kill -0 "$SPINNER_PID" 2>/dev/null && ((_sp_w < 15)); do
            sleep 0.02 2>/dev/null || break
            _sp_w=$((_sp_w + 1))
        done
        SPINNER_PID=""
        [[ $MODE_JSON -eq 0 && -t 2 ]] && printf "\r${Font_LineClear}\033[?7h" >&2
    fi
}

# ----------------------------- Language Strings -------------------------------
init_lang() {
    if [[ "$LANG_CODE" == "en" ]]; then
        L[err_param]="ERROR: Invalid or conflicting parameters!"
        L[err_dep]="ERROR: Missing required dependencies (curl, jq). Run as root or with -y."
        L[err_nic]="ERROR: Specified interface or source IP is unavailable!"
        L[err_proxy]="ERROR: Specified proxy is unreachable or not working!"
        L[err_out_exists]="ERROR: Output file already exists!"
        L[err_out_write]="ERROR: Output file is not writable!"
        L[err_v4]="ERROR: IPv4 connectivity is not available!"
        L[err_v6]="ERROR: IPv6 connectivity is not available!"
        L[err_net]="ERROR: No public IPv4 or IPv6 egress detected!"

        L[prog_hw_sys]="Collecting hardware & SMART telemetry ..."
        L[prog_hw_mem]="Running DRAM throughput & latency benchmark ..."
        L[prog_hw_fio]="Running FIO disk I/O benchmark ..."
        L[prog_hw_cpu]="Running multi-core CPU & topology deep benchmark ..."
        L[prog_hw_gb5]="Running Geekbench 5 CPU benchmark ..."
        L[prog_db]="Querying IP quality databases ..."
        L[prog_media]="Checking global streaming & AI services ..."
        L[prog_reg]="Checking regional streaming services ..."
        L[prog_mail]="Checking port 25 & DNSBL blacklists ..."
        L[prog_net_lat]="Probing global & China 3-ISP latency ..."
        L[prog_net_tr]="Tracing China 3-ISP return routes (NextTrace) ..."
        L[prog_net_pk]="Running nearest-node multi-thread speedtest ..."
        L[prog_net_st]="Running global single-thread speedtest ..."
        L[prog_net_udp]="Running STUN NAT, QUIC & 200Mbps UDP stream test ..."
        L[prog_img]="Generating lossless PNG report card ..."
        L[prog_paste]="Uploading Markdown share snippet ..."
        L[img_url]="Report Image: "

        L[head_ver]="Module Ver: $CORE_VERSION"
        L[head_time_raw]=$(date -u +"%Y-%m-%d %H:%M:%S UTC")
        L[head_time]="Report Time: ${L[head_time_raw]}"
        L[head_repo_lbl]="Project: "

        L[hw_head_title]="SERVER DEEPPROBE · HARDWARE & BENCHMARK REPORT"
        L[net_head_title]="SERVER DEEPPROBE · NETWORK & THROUGHPUT REPORT"
        L[head_title]="IP QUALITY & UNLOCK REPORT: "
        L[head_title_short]="IP QUALITY REPORT: "

        # IP Quality Section Strings
        L[s1_title]="1. Basic Information"
        L[s1_asn]="ASN:                "
        L[s1_noasn]="Not Assigned"
        L[s1_unkasn]="Unknown"
        L[s1_org]="Organization:       "
        L[s1_l2]="Prefix Assignment:  "
        L[s1_hist]="Prefix History:     "
        L[s1_lease_tag]="IP Lease"
        L[s1_alloc_tag]=" Alloc"
        L[s1_now_tag]="Now"
        L[s1_loc]="Coordinates:        "
        L[s1_map]="Map Link:           "
        L[s1_city]="City:               "
        L[s1_country]="Actual Region:      "
        L[s1_reg]="Registered Region:  "
        L[s1_tz]="Time Zone:          "
        L[s1_ggeo]="Google Geo:         "
        L[s1_mgeo]="Meta Geo:           "
        L[s1_attr]="IP Attributes:      "
        L[s1_native]=" Native IP "
        L[s1_bcast]=" Broadcast "
        L[s1_unver]=" Unverified "
        L[s1_dual_isp]=" Dual-ISP Residential "
        L[s1_isp]=" Residential ISP "
        L[s1_single_host]=" Single-ISP Hosting "
        L[s1_ent]=" Enterprise / Edu "
        L[s1_hosting]=" Datacenter / Cloud "
        L[s1_own_unk]=" Unknown Type "

        L[s2_title]="2. IP Type Attributes"
        L[s2_db]="Database:  "
        L[s2_use]="Usage:     "
        L[s2_com]="Company:   "

        L[s3_title]="3. Risk Score"
        L[s3_range]="${Font_Cyan}Levels:         ${Font_I}${Font_White}${Back_Green}VeryLow     Low ${Back_Yellow}     Medium     ${Back_Red} High   VeryHigh${Font_Suffix}"
        L[s3_colon]=": "
        L[r_vlow]="${Font_Green}${Font_B}VeryLow${Font_Suffix}"
        L[r_low]="${Font_Green}${Font_B}Low${Font_Suffix}"
        L[r_med]="${Font_Yellow}${Font_B}Medium${Font_Suffix}"
        L[r_elev]="${Font_Yellow}${Font_B}Elevated${Font_Suffix}"
        L[r_high]="${Font_Red}${Font_B}High${Font_Suffix}"
        L[r_vhigh]="${Font_Red}${Font_B}VeryHigh${Font_Suffix}"

        L[s4_title]="4. Risk Factors"
        L[s4_db]="DB:     "
        L[s4_cc]="Region: "
        L[s4_proxy]="Proxy:  "
        L[s4_tor]="Tor:    "
        L[s4_vpn]="VPN:    "
        L[s4_srv]="Server: "
        L[s4_abuse]="Abuser: "
        L[s4_bot]="Robot:  "
        L[f_yes]="${Font_Red}${Font_B}Yes ${Font_Suffix}"
        L[f_no]="${Font_Green}${Font_B} No ${Font_Suffix}"
        L[f_na]="${Font_D} N/A${Font_Suffix}"

        L[s5_title]="5. Streaming & AI Services Unlock Check"
        L[s5_global]="   [Global Streaming & Social]"
        L[s5_ai]="   [AI Services]"
        L[s5_web]="   [Search & Web Risk Access]"
        L[s5_reg_prefix]="   [Regional Streaming Auto-Check: "
        L[s5_svc]="Service: "
        L[s5_st]="Status:  "
        L[s5_loc]="Region:  "
        L[s5_type]="Method:  "

        L[s6_title]="6. Email Connectivity & Reputation Check"
        L[s6_p25]="Port 25 Outbound:   "
        L[s6_p25_ok]="${Font_Green}Available (ESMTP Handshake OK)${Font_Suffix}"
        L[s6_p25_banner]="${Font_Yellow}Port Open (220 Banner Only, EHLO Incomplete)${Font_Suffix}"
        L[s6_p25_no]="${Font_Red}Blocked (Outbound Timeout/Refused)${Font_Suffix}"
        L[s6_p25_rej]="${Font_Yellow}Port Open, Policy/RBL Rejected (421/554)${Font_Suffix}"
        L[s6_p25_px_no]="${Font_Red}Blocked (Proxy or Remote Node Restricts Port 25)${Font_Suffix}"
        L[s6_p25_no6]="${Font_D}Untested (Remote MX Lack IPv6 AAAA)${Font_Suffix}"
        L[s6_p25_dnserr]="${Font_Yellow}Untested (MX DNS Lookup Failed)${Font_Suffix}"
        L[s6_p25_listen]=" ${Font_D}[Local :25 listened; tested via ephemeral port]${Font_Suffix}"
        L[s6_rdns]="Mail rDNS/FCrDNS:   "
        L[s6_conn]="Direct MX Delivery: "
        L[s6_unreach]="${Font_Red}All Tested Remote MX Port 25 Unreachable${Font_Suffix}"
        L[s6_webs]="Mail Check Sites:   "
        L[s6_dnsbl]="DNSBL Matrix:       "
        L[s6_bl_total]="${Font_Cyan}Checked ${Font_B}"
        L[s6_bl_clean]="${Font_Green}Clean ${Font_B}"
        L[s6_bl_mark]="${Font_Yellow}Policy/Mark ${Font_B}"
        L[s6_bl_hit]="${Font_Red}Listed ${Font_B}"
        L[s6_bl_err]="${Font_Yellow}DNS Query Timeout / Unavailable${Font_Suffix}"
        L[s6_bl_hits_lbl]="Listed RBLs:        "
    else
        L[err_param]="错误：参数无效或存在冲突！"
        L[err_dep]="错误：缺少必要依赖 (curl, jq)，请使用 root 运行或添加 -y 自动安装！"
        L[err_nic]="错误：指定的网卡或出口 IP 无效或不可用！"
        L[err_proxy]="错误：指定的代理服务器无法连接或不可用！"
        L[err_out_exists]="错误：指定的输出文件已存在！"
        L[err_out_write]="错误：指定的输出文件路径不可写！"
        L[err_v4]="错误：IPv4 网络不可用！"
        L[err_v6]="错误：IPv6 网络不可用！"
        L[err_net]="错误：未能检测到可用的公网 IPv4 或 IPv6 出口！"

        L[prog_hw_sys]="正在采集硬件与 SMART 信息 ..."
        L[prog_hw_mem]="正在测试内存吞吐与延迟 ..."
        L[prog_hw_fio]="正在执行 FIO 磁盘 I/O 测试 ..."
        L[prog_hw_cpu]="正在执行处理器多核深度与拓扑基准测试 ..."
        L[prog_hw_gb5]="正在执行 Geekbench 5 测试 ..."
        L[prog_db]="正在查询多源 IP 质量数据库 ..."
        L[prog_media]="正在检测跨国流媒体及 AI 服务 ..."
        L[prog_reg]="正在检测地区流媒体解锁 ..."
        L[prog_mail]="正在检测邮局连通性及 DNSBL 黑名单 ..."
        L[prog_net_lat]="正在探测国际及中国大陆三网延迟 ..."
        L[prog_net_tr]="正在追踪三网回程路由 (NextTrace) ..."
        L[prog_net_pk]="正在执行就近节点多线程测速 ..."
        L[prog_net_st]="正在执行全球节点单线程测速 ..."
        L[prog_net_udp]="正在检测 STUN NAT、QUIC 及 200Mbps UDP 传输质量 ..."
        L[prog_img]="正在生成 PNG 报告图 ..."
        L[prog_paste]="正在上传 Markdown 分享链接 ..."
        L[img_url]="报告图片："

        L[head_ver]="模块版本：$CORE_VERSION"
        L[head_time_raw]=$(TZ="Asia/Shanghai" date +"%Y-%m-%d %H:%M:%S CST")
        L[head_time]="报告时间：${L[head_time_raw]}"
        L[head_repo_lbl]="项目地址："

        L[hw_head_title]="SERVER DEEPPROBE · 硬件与性能基准报告"
        L[net_head_title]="SERVER DEEPPROBE · 网络质量与吞吐报告"
        L[head_title]="IP质量与解锁体检报告："
        L[head_title_short]="IP质量报告："

        # IP Quality Section Strings
        L[s1_title]="一、基础信息"
        L[s1_asn]="自治系统号：    "
        L[s1_noasn]="未分配"
        L[s1_unkasn]="未知"
        L[s1_org]="组织：          "
        L[s1_l2]="网段归属：      "
        L[s1_hist]="网段历史：      "
        L[s1_lease_tag]="网段租赁"
        L[s1_alloc_tag]="分配"
        L[s1_now_tag]="至今"
        L[s1_loc]="坐标：          "
        L[s1_map]="地图：          "
        L[s1_city]="城市：          "
        L[s1_country]="使用地：        "
        L[s1_reg]="注册地：        "
        L[s1_tz]="时区：          "
        L[s1_ggeo]="Google定位：    "
        L[s1_mgeo]="Meta定位：      "
        L[s1_attr]="IP属性：        "
        L[s1_native]=" 原生IP "
        L[s1_bcast]=" 广播IP "
        L[s1_unver]=" 归属待验 "
        L[s1_dual_isp]=" 双ISP家宽 "
        L[s1_isp]=" 家宽ISP "
        L[s1_single_host]=" 单ISP托管 "
        L[s1_ent]=" 政企/教育网 "
        L[s1_hosting]=" 机房/云托管 "
        L[s1_own_unk]=" 类型未知 "

        L[s2_title]="二、IP类型属性"
        L[s2_db]="数据库：   "
        L[s2_use]="使用类型： "
        L[s2_com]="公司类型： "

        L[s3_title]="三、风险评分"
        L[s3_range]="${Font_Cyan}风险等级：      ${Font_I}${Font_White}${Back_Green}极低         低 ${Back_Yellow}      中等      ${Back_Red} 高         极高${Font_Suffix}"
        L[s3_colon]="："
        L[r_vlow]="${Font_Green}${Font_B}极低风险${Font_Suffix}"
        L[r_low]="${Font_Green}${Font_B}低风险${Font_Suffix}"
        L[r_med]="${Font_Yellow}${Font_B}中风险${Font_Suffix}"
        L[r_elev]="${Font_Yellow}${Font_B}较高风险${Font_Suffix}"
        L[r_high]="${Font_Red}${Font_B}高风险${Font_Suffix}"
        L[r_vhigh]="${Font_Red}${Font_B}极高风险${Font_Suffix}"

        L[s4_title]="四、风险因子"
        L[s4_db]="库：    "
        L[s4_cc]="地区：  "
        L[s4_proxy]="代理：  "
        L[s4_tor]="Tor：   "
        L[s4_vpn]="VPN：   "
        L[s4_srv]="服务器："
        L[s4_abuse]="滥用：  "
        L[s4_bot]="机器人："
        L[f_yes]="${Font_Red}${Font_B} 是 ${Font_Suffix}"
        L[f_no]="${Font_Green}${Font_B} 否 ${Font_Suffix}"
        L[f_na]="${Font_D} 无 ${Font_Suffix}"

        L[s5_title]="五、流媒体及AI服务解锁检测"
        L[s5_global]="   [跨国流媒体与社交平台]"
        L[s5_ai]="   [AI 服务]"
        L[s5_web]="   [搜索与站点风控准入]"
        L[s5_reg_prefix]="   [地区流媒体智能解锁："
        L[s5_svc]="服务商： "
        L[s5_st]="状态：   "
        L[s5_loc]="地区：   "
        L[s5_type]="方式：   "

        L[s6_title]="六、邮局连通性及邮件信誉检测"
        L[s6_p25]="25端口投递出站："
        L[s6_p25_ok]="${Font_Green}可用（ESMTP 握手正常）${Font_Suffix}"
        L[s6_p25_banner]="${Font_Yellow}端口连通（仅收到 220 欢迎语，EHLO 未完成）${Font_Suffix}"
        L[s6_p25_no]="${Font_Red}阻断（出站连接超时/拒绝）${Font_Suffix}"
        L[s6_p25_rej]="${Font_Yellow}端口连通，但被远端邮局策略拒收 (421/554)${Font_Suffix}"
        L[s6_p25_px_no]="${Font_Red}不可达（代理或远端节点阻断 25 端口）${Font_Suffix}"
        L[s6_p25_no6]="${Font_D}未测（测试邮局 MX 均无 IPv6 记录）${Font_Suffix}"
        L[s6_p25_dnserr]="${Font_Yellow}待验（MX 域名解析失败）${Font_Suffix}"
        L[s6_p25_listen]=" ${Font_D}[本机已监听25端口，通过临时源端口实测出站]${Font_Suffix}"
        L[s6_rdns]="邮局rDNS校验：  "
        L[s6_conn]="主流邮局直投：  "
        L[s6_unreach]="${Font_Red}所有测试邮局远端 25 端口均不可达${Font_Suffix}"
        L[s6_webs]="邮件检查平台：  "
        L[s6_dnsbl]="DNSBL黑名单库： "
        L[s6_bl_total]="${Font_Cyan}有效 ${Font_B}"
        L[s6_bl_clean]="${Font_Green}正常 ${Font_B}"
        L[s6_bl_mark]="${Font_Yellow}策略标记 ${Font_B}"
        L[s6_bl_hit]="${Font_Red}黑名单 ${Font_B}"
        L[s6_bl_err]="${Font_Yellow}DNS 查询超时或解析器不可用${Font_Suffix}"
        L[s6_bl_hits_lbl]="命中黑名单：    "
    fi
}

mod_ver_tag() {
    local v="${1:-$CORE_VERSION}"
    if [[ "$LANG_CODE" == "en" ]]; then
        printf 'Module Ver: %s' "$v"
    else
        printf '模块版本：%s' "$v"
    fi
}

show_versions() {
    cat <<EOF
$SCRIPT_NAME ($PROJECT_URL)
  core : $CORE_VERSION
  hw   : ${HW_MOD_VERSION:-$CORE_VERSION}
  ip   : ${IP_MOD_VERSION:-$CORE_VERSION}
  net  : ${NET_MOD_VERSION:-$CORE_VERSION}
EOF
    exit 0
}

show_help() {
    cat <<EOF
SERVER DEEPPROBE — HARDWARE, IP QUALITY & NETWORK BENCHMARK SUITE
Project: $PROJECT_URL
Modules: core=$CORE_VERSION | hw=${HW_MOD_VERSION:-$CORE_VERSION} | ip=${IP_MOD_VERSION:-$CORE_VERSION} | net=${NET_MOD_VERSION:-$CORE_VERSION}

Usage:
  bash sdp.sh [options]

Module & Mode Options:
  -M <hw,ip,net>       Select modules to run (default: all = hw,ip,net) / 选择运行模块
  -4                   Test IPv4 only / 仅测试 IPv4
  -6                   Test IPv6 only / 仅测试 IPv6
  -f                   Show full IP, prefix & hardware serials / 显示完整 IP、网段与硬件序列号
  -l <cn|en>           Specify report language (default: cn) / 指定报告语言
  -E                   Shortcut for English output (-l en) / 英文报告输出

Benchmark & Feature Toggles:
  --skip-cpu           Skip multi-core CPU deep benchmark / 跳过处理器多核深度基准测试
  -G, --skip-gb        Skip Geekbench 5 CPU benchmark / 跳过 Geekbench 5 测试
  --skip-fio           Skip FIO disk I/O benchmark / 跳过 FIO 磁盘 I/O 测试
  --skip-mem           Skip DRAM throughput & latency benchmark / 跳过内存基准测试
  --skip-speed         Skip network throughput speedtest / 跳过网络吞吐测速
  --skip-trace         Skip NextTrace return route trace / 跳过三网回程追踪
  --no-swap            Disable ephemeral swap guard for GB5 on <1.3GB RAM / 禁用低内存临时 Swap
  -R <region>          Regional unlock suite: auto (default), us, jp, tw, hk, sg, kr, gb, eu, au, cn, none
  -S                   Skip Port 25 SMTP & DNSBL checks / 跳过邮局与黑名单检测

Network & Sharing Options:
  -i <iface|ip>        Specify network interface or outbound IP / 指定检测网卡或出口 IP
  -x <proxy_url>       Specify HTTP/HTTPS/SOCKS5 proxy / 指定代理
  -I, --no-img         Disable PNG card image generation & upload / 关闭报告图片生成与上传
  -P, --no-paste       Disable Markdown report cloud paste upload / 关闭 Markdown 云端分享上传
  --no-log             Disable appending record to ./sdp_history.md / 不追加当前目录本地测试记录
  --gist               Also upload Markdown to GitHub Secret Gist (uses GITHUB_TOKEN)
  -j                   Output combined JSON report to stdout / 输出完整 JSON 结果
  -o <filepath>        Save report (.md / .json / .ansi / .svg / .txt) / 保存本地报告
  -n                   Skip dependency check / 跳过依赖检查
  -y                   Auto-install missing dependencies / 自动补齐缺失基础依赖
  --keep-deps          Keep newly installed OS packages after exit / 跑完保留临时安装的系统包
  -V, --version        Show independent module versions / 显示各模块独立版本号
  -h, --help           Show this help message / 显示帮助信息
EOF
    exit 0
}
