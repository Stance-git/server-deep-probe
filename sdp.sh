#!/usr/bin/env bash
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Server DeepProbe (sdp.sh) — Comprehensive Server Deep Inspection & Benchmark
# Modules:
#   1. Hardware, Bare-Metal SMART Telemetry, Memory, FIO & Geekbench 5
#   2. Dual-Stack IP Quality, RIR/BGP, Multi-DB Risk, Streaming/AI & Mail/DNSBL
#   3. Global/China Latency, NextTrace 9-Route Backtrace & 10Gbps+ Speedtest
# ==============================================================================

SCRIPT_NAME="Server DeepProbe"
CORE_VERSION="v2026.12.27"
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
SDP_PRE_PKGS=""
SDP_TEMP_PKGS=()
APT_LISTS_WAS_EMPTY=0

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

# Read live memory & swap headroom in KiB (clamped to cgroup v1/v2 container limits & compatible with old kernels)
# Output: mem_tot_kb|mem_avail_kb|swap_tot_kb|swap_free_kb
read_live_mem_kb() {
    local mt=0 ma=0 mf=0 mb=0 mc=0 msr=0 st=0 sf=0 k v _
    if [[ -r /proc/meminfo ]]; then
        while read -r k v _; do
            case "$k" in
                MemTotal:)     mt=$v ;;
                MemAvailable:) ma=$v ;;
                MemFree:)      mf=$v ;;
                Buffers:)      mb=$v ;;
                Cached:)       mc=$v ;;
                SReclaimable:) msr=$v ;;
                SwapTotal:)    st=$v ;;
                SwapFree:)     sf=$v ;;
            esac
        done </proc/meminfo
    fi
    if ((ma <= 0 && mt > 0)); then
        ma=$((mf + mb + mc + msr))
        ((ma > mt)) && ma=$mt
    fi

    # Clamp against cgroup v2 / v1 container memory limits (prevents /proc/meminfo host-RAM illusion in LXC/Docker)
    local cg2_dir="" cg_sub=""
    if [[ -r /proc/self/cgroup ]]; then
        cg_sub=$(awk -F: '$1 == "0" {print $3; exit}' /proc/self/cgroup 2>/dev/null || true)
    fi
    if [[ -n "$cg_sub" && -r "/sys/fs/cgroup${cg_sub%/}/memory.max" ]]; then
        cg2_dir="/sys/fs/cgroup${cg_sub%/}"
    elif [[ -r /sys/fs/cgroup/memory.max ]]; then
        cg2_dir="/sys/fs/cgroup"
    fi

    if [[ -n "$cg2_dir" ]]; then
        local cmax="" ccur=0 cfile=0 swmax=""
        cmax=$(cat "$cg2_dir/memory.max" 2>/dev/null || true)
        if [[ "$cmax" =~ ^[0-9]+$ ]] && ((cmax > 0 && (mt == 0 || cmax / 1024 < mt))); then
            local cg_lim_kb=$((cmax / 1024))
            [[ -r "$cg2_dir/memory.current" ]] && ccur=$(cat "$cg2_dir/memory.current" 2>/dev/null || echo 0)
            [[ -r "$cg2_dir/memory.stat" ]] && cfile=$(awk '$1 == "file" {print $2; exit}' "$cg2_dir/memory.stat" 2>/dev/null || echo 0)
            [[ "$ccur" =~ ^[0-9]+$ ]] || ccur=0
            [[ "$cfile" =~ ^[0-9]+$ ]] || cfile=0
            local cg_anon_kb=$(((ccur > cfile ? ccur - cfile : 0) / 1024))
            local cg_av_kb=$((cg_lim_kb > cg_anon_kb ? cg_lim_kb - cg_anon_kb : 0))
            mt=$cg_lim_kb
            ((cg_av_kb < ma || ma == 0)) && ma=$cg_av_kb
        fi
        if [[ -r "$cg2_dir/memory.swap.max" ]]; then
            swmax=$(cat "$cg2_dir/memory.swap.max" 2>/dev/null || true)
            if [[ "$swmax" == "0" ]]; then
                st=0; sf=0
            elif [[ "$swmax" =~ ^[0-9]+$ ]] && ((swmax / 1024 < sf)); then
                local sw_lim_kb=$((swmax / 1024))
                local sw_cur_b=0
                [[ -r "$cg2_dir/memory.swap.current" ]] && sw_cur_b=$(cat "$cg2_dir/memory.swap.current" 2>/dev/null || echo 0)
                [[ "$sw_cur_b" =~ ^[0-9]+$ ]] || sw_cur_b=0
                st=$sw_lim_kb
                sf=$((sw_lim_kb > sw_cur_b / 1024 ? sw_lim_kb - sw_cur_b / 1024 : 0))
            fi
        fi
    elif [[ -r /sys/fs/cgroup/memory/memory.limit_in_bytes ]]; then
        local c1max="" c1cur=0 c1cache=0
        c1max=$(cat /sys/fs/cgroup/memory/memory.limit_in_bytes 2>/dev/null || true)
        if [[ "$c1max" =~ ^[0-9]+$ ]] && ((c1max > 0 && c1max < 9000000000000000 && (mt == 0 || c1max / 1024 < mt))); then
            local cg1_lim_kb=$((c1max / 1024))
            [[ -r /sys/fs/cgroup/memory/memory.usage_in_bytes ]] && c1cur=$(cat /sys/fs/cgroup/memory/memory.usage_in_bytes 2>/dev/null || echo 0)
            [[ -r /sys/fs/cgroup/memory/memory.stat ]] && c1cache=$(awk '$1 == "cache" {print $2; exit}' /sys/fs/cgroup/memory/memory.stat 2>/dev/null || echo 0)
            [[ "$c1cur" =~ ^[0-9]+$ ]] || c1cur=0
            [[ "$c1cache" =~ ^[0-9]+$ ]] || c1cache=0
            local cg1_anon_kb=$(((c1cur > c1cache ? c1cur - c1cache : 0) / 1024))
            local cg1_av_kb=$((cg1_lim_kb > cg1_anon_kb ? cg1_lim_kb - cg1_anon_kb : 0))
            mt=$cg1_lim_kb
            ((cg1_av_kb < ma || ma == 0)) && ma=$cg1_av_kb
        fi
    fi

    printf '%s|%s|%s|%s\n' "${mt:-0}" "${ma:-0}" "${st:-0}" "${sf:-0}"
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
        ps -eo pid=,ppid= 2>/dev/null | awk -v r="$root_pid" -v s="$cur_self" '$2 == r && $1 != s {print $1}'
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
        L[s1_dual_isp]=" Dual-ISP Residential "
        L[s1_isp]=" Residential ISP "
        L[s1_single_host]=" Single-ISP Hosting "
        L[s1_hosting]=" Datacenter / Cloud "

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
        L[s6_p25_no]="${Font_Red}Blocked (Outbound Timeout/Refused)${Font_Suffix}"
        L[s6_p25_rej]="${Font_Yellow}Port Open, Policy/RBL Rejected (421/554)${Font_Suffix}"
        L[s6_p25_px_no]="${Font_Red}Blocked (Proxy or Remote Node Restricts Port 25)${Font_Suffix}"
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
        L[s1_dual_isp]=" 双ISP家宽 "
        L[s1_isp]=" 家宽ISP "
        L[s1_single_host]=" 单ISP托管 "
        L[s1_hosting]=" 机房/云托管 "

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
        L[s6_p25_no]="${Font_Red}阻断（出站连接超时/拒绝）${Font_Suffix}"
        L[s6_p25_rej]="${Font_Yellow}端口连通，但被远端邮局策略拒收 (421/554)${Font_Suffix}"
        L[s6_p25_px_no]="${Font_Red}不可达（代理或远端节点阻断 25 端口）${Font_Suffix}"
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

# ============================ MODULE: 10_ui_svg.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Core 72-Column Formatting, Badges, ISO Tables, Vector SVG Renderer,
# Lossless PNG Uploader, Cloud Markdown Paste Engine & OSC 52 Clipboard
# ==============================================================================

# Section 2 badges: 10 display columns (1 space + 8-col colored block + 1 space)
type_badge() {
    local kind="${1,,}"
    if [[ "$LANG_CODE" == "en" ]]; then
        case "$kind" in
            isp|residential|lineisp|consumer*|fixed_broadband|isp_network)
                printf " ${Back_Green}${Font_White}${Font_B}  ISP   ${Font_Suffix} " ;;
            mobile|wireless|mob|cellular|mobile_carrier)
                printf " ${Back_Green}${Font_White}${Font_B} Mobile ${Font_Suffix} " ;;
            proxy|vpn*|tor*|residential_proxy|datacenter_proxy|public_proxy|web_proxy)
                printf " ${Back_Red}${Font_White}${Font_B} Proxy  ${Font_Suffix} " ;;
            hosting|dch|datacenter*|server|public_cloud|cloud)
                printf " ${Back_Red}${Font_White}${Font_B}Hosting ${Font_Suffix} " ;;
            cdn|content*)
                printf " ${Back_Red}${Font_White}${Font_B}  CDN   ${Font_Suffix} " ;;
            spider|ses|crawler|bot*)
                printf " ${Back_Red}${Font_White}${Font_B} Spider ${Font_Suffix} " ;;
            business|com|commercial|corporate|business_broadband)
                printf " ${Back_Yellow}${Font_White}${Font_B}Business${Font_Suffix} " ;;
            education|edu|educational)
                printf " ${Back_Yellow}${Font_White}${Font_B}  Edu   ${Font_Suffix} " ;;
            government|gov)
                printf " ${Back_Yellow}${Font_White}${Font_B}  Gov   ${Font_Suffix} " ;;
            banking)
                printf " ${Back_Yellow}${Font_White}${Font_B}Banking ${Font_Suffix} " ;;
            organization|org)
                printf " ${Back_Yellow}${Font_White}${Font_B}  Org   ${Font_Suffix} " ;;
            ""|null|unknown|na)
                printf " ${Font_D}%s${Font_Suffix} " "$(center_ascii "-" 8)" ;;
            *)
                printf " ${Back_Yellow}${Font_White}${Font_B} Other  ${Font_Suffix} " ;;
        esac
    else
        case "$kind" in
            isp|residential|lineisp|consumer*|fixed_broadband|isp_network)
                printf " ${Back_Green}${Font_White}${Font_B}  家宽  ${Font_Suffix} " ;;
            mobile|wireless|mob|cellular|mobile_carrier)
                printf " ${Back_Green}${Font_White}${Font_B}  手机  ${Font_Suffix} " ;;
            residential_proxy)
                printf " ${Back_Red}${Font_White}${Font_B}家宽代理${Font_Suffix} " ;;
            proxy|vpn*|tor*|datacenter_proxy|public_proxy|web_proxy)
                printf " ${Back_Red}${Font_White}${Font_B}  代理  ${Font_Suffix} " ;;
            hosting|dch|datacenter*|server|public_cloud|cloud)
                printf " ${Back_Red}${Font_White}${Font_B}  机房  ${Font_Suffix} " ;;
            cdn|content*)
                printf " ${Back_Red}${Font_White}${Font_B}  CDN   ${Font_Suffix} " ;;
            spider|ses|crawler|bot*)
                printf " ${Back_Red}${Font_White}${Font_B}  蜘蛛  ${Font_Suffix} " ;;
            business|com|commercial|corporate|business_broadband)
                printf " ${Back_Yellow}${Font_White}${Font_B}  商业  ${Font_Suffix} " ;;
            education|edu|educational)
                printf " ${Back_Yellow}${Font_White}${Font_B}  教育  ${Font_Suffix} " ;;
            government|gov)
                printf " ${Back_Yellow}${Font_White}${Font_B}  政府  ${Font_Suffix} " ;;
            banking)
                printf " ${Back_Yellow}${Font_White}${Font_B}  银行  ${Font_Suffix} " ;;
            organization|org)
                printf " ${Back_Yellow}${Font_White}${Font_B}  组织  ${Font_Suffix} " ;;
            ""|null|unknown|na)
                printf " ${Font_D}%s${Font_Suffix} " "$(center_ascii "-" 8)" ;;
            *)
                printf " ${Back_Yellow}${Font_White}${Font_B}  其他  ${Font_Suffix} " ;;
        esac
    fi
}

# Section 5 badges: 9 display columns (8-col colored block + 1 trailing space)
media_badge() {
    local st="$1"
    if [[ "$LANG_CODE" == "en" ]]; then
        case "$st" in
            yes)     printf "${Back_Green}${Font_White}  Yes   ${Font_Suffix} " ;;
            pass)    printf "${Back_Green}${Font_White} Clean  ${Font_Suffix} " ;;
            no)      printf "${Back_Red}${Font_White} Block  ${Font_Suffix} " ;;
            bad)     printf "${Back_Red}${Font_White} Failed ${Font_Suffix} " ;;
            cn)      printf "${Back_Red}${Font_White} China  ${Font_Suffix} " ;;
            noprem)  printf "${Back_Red}${Font_White}NoPrem. ${Font_Suffix} " ;;
            org)     printf "${Back_Yellow}${Font_White}NF.Only ${Font_Suffix} " ;;
            web)     printf "${Back_Yellow}${Font_White}WebOnly ${Font_Suffix} " ;;
            app)     printf "${Back_Yellow}${Font_White}APPOnly ${Font_Suffix} " ;;
            idc)     printf "${Back_Yellow}${Font_White}  IDC   ${Font_Suffix} " ;;
            limited) printf "${Back_Yellow}${Font_White}Limited ${Font_Suffix} " ;;
            captcha) printf "${Back_Yellow}${Font_White}CAPTCHA ${Font_Suffix} " ;;
            ro_edit) printf "${Back_Yellow}${Font_White}EditBlk ${Font_Suffix} " ;;
            pending) printf "${Back_Yellow}${Font_White}Pending ${Font_Suffix} " ;;
            noipv6)  printf "${Back_Yellow}${Font_White}No IPv6 ${Font_Suffix} " ;;
            native)  printf "${Back_Green}${Font_White} Native ${Font_Suffix} " ;;
            dns)     printf "${Back_Yellow}${Font_White} ViaDNS ${Font_Suffix} " ;;
            *)       printf "${Font_D}%s${Font_Suffix} " "$(center_ascii "-" 8)" ;;
        esac
    else
        case "$st" in
            yes)     printf "${Back_Green}${Font_White}  解锁  ${Font_Suffix} " ;;
            pass)    printf "${Back_Green}${Font_White}  直通  ${Font_Suffix} " ;;
            no)      printf "${Back_Red}${Font_White}  屏蔽  ${Font_Suffix} " ;;
            bad)     printf "${Back_Red}${Font_White}  失败  ${Font_Suffix} " ;;
            cn)      printf "${Back_Red}${Font_White}  中国  ${Font_Suffix} " ;;
            noprem)  printf "${Back_Red}${Font_White} 禁会员 ${Font_Suffix} " ;;
            org)     printf "${Back_Yellow}${Font_White} 仅自制 ${Font_Suffix} " ;;
            web)     printf "${Back_Yellow}${Font_White} 仅网页 ${Font_Suffix} " ;;
            app)     printf "${Back_Yellow}${Font_White} 仅APP  ${Font_Suffix} " ;;
            idc)     printf "${Back_Yellow}${Font_White}  机房  ${Font_Suffix} " ;;
            limited) printf "${Back_Yellow}${Font_White} 受约束 ${Font_Suffix} " ;;
            captcha) printf "${Back_Yellow}${Font_White} 需验证 ${Font_Suffix} " ;;
            ro_edit) printf "${Back_Yellow}${Font_White} 禁编辑 ${Font_Suffix} " ;;
            pending) printf "${Back_Yellow}${Font_White} 待支持 ${Font_Suffix} " ;;
            noipv6)  printf "${Back_Yellow}${Font_White} 无IPv6 ${Font_Suffix} " ;;
            native)  printf "${Back_Green}${Font_White}  原生  ${Font_Suffix} " ;;
            dns)     printf "${Back_Yellow}${Font_White}  DNS   ${Font_Suffix} " ;;
            *)       printf "${Font_D}%s${Font_Suffix} " "$(center_ascii "-" 8)" ;;
        esac
    fi
}

# Center ASCII string inside W columns
center_ascii() {
    local txt="$1" width="$2"
    local len=${#txt}
    if ((len >= width)); then
        printf "%s" "${txt:0:width}"
        return
    fi
    local left=$(((width - len) / 2))
    local right=$((width - len - left))
    printf "%*s%s%*s" "$left" "" "$txt" "$right" ""
}

fmt_region_cell() {
    local reg="$1"
    if [[ -z "$reg" || "$reg" == "null" || "$reg" == "-" ]]; then
        printf "${Font_Suffix}${Font_D}%s${Font_Suffix}${Font_Green} " "$(center_ascii "-" 8)"
        return
    fi
    local tag="[$reg]"
    printf "%s " "$(center_ascii "$tag" 8)"
}

clean_ansi() {
    printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*[a-zA-Z]//g; s/\\\\033\\[[0-9;]*m//g; s/^[[:space:]]+//; s/[[:space:]]+$//'
}

# Terminal display width (ASCII/Latin=1, combining=0, CJK/Fullwidth=2)
display_width() {
    local expanded
    expanded=$(printf '%b' "$1")
    LC_ALL=C awk '
    BEGIN {
        for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
    }
    function char_step(s, idx, slen,   b1, b2, b3) {
        b1 = ord[substr(s, idx, 1)] + 0
        if (b1 < 32 || b1 == 127) { STEP_LEN = 1; STEP_W = (b1 == 9 ? 1 : 0); return }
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
        idx = 1
        while (idx <= slen) {
            b1 = ord[substr(s, idx, 1)] + 0
            if (b1 == 27 && substr(s, idx + 1, 1) == "[") {
                j = idx + 2
                while (j <= slen) {
                    ch = substr(s, j, 1)
                    if ((ch >= "0" && ch <= "9") || ch == ";") j++
                    else break
                }
                idx = j + 1
                continue
            }
            char_step(s, idx, slen)
            total += STEP_W
            idx += STEP_LEN
        }
    }
    END { print total + 0 }' <<<"$expanded"
}

# Pad or truncate UTF-8/ANSI text to exact display width (right-padded with spaces)
pad_cols_right() {
    local txt="$1" target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w < target_w)); then
        printf "%b%*s" "$txt" "$((target_w - cur_w))" ""
    else
        printf "%b" "$txt"
    fi
}

# Left-pad UTF-8/ANSI text to exact display width
pad_cols_left() {
    local txt="$1" target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w < target_w)); then
        printf "%*s%b" "$((target_w - cur_w))" "" "$txt"
    else
        printf "%b" "$txt"
    fi
}

# Center UTF-8/ANSI text inside exact display width
center_cols() {
    local txt="$1" target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w >= target_w)); then
        printf "%b" "$txt"
        return
    fi
    local left=$(((target_w - cur_w) / 2))
    local right=$((target_w - cur_w - left))
    printf "%*s%b%*s" "$left" "" "$txt" "$right" ""
}

center_line_72() {
    local text="$1"
    local w
    w=$(display_width "$text")
    local pad=$(((72 - w) / 2))
    ((pad < 0)) && pad=0
    printf "%*s%b\n" "$pad" "" "$text"
}

wrap_text_cols() {
    local max_w="${1:-48}" text="$2"
    LC_ALL=C awk -v MAX_W="$max_w" '
    BEGIN {
        for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
    }
    function char_step(s, idx, slen,   b1, b2, b3) {
        b1 = ord[substr(s, idx, 1)] + 0
        if (b1 < 32 || b1 == 127) { STEP_LEN = 1; STEP_W = (b1 == 9 ? 1 : 0); return }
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
        gsub(/\r$/, "", s)
        slen = length(s)
        n = 0
        idx = 1
        while (idx <= slen) {
            char_step(s, idx, slen)
            n++
            ch[n] = substr(s, idx, STEP_LEN)
            w[n] = STEP_W
            idx += STEP_LEN
        }
        if (n == 0) { print ""; next }

        pos = 1
        while (pos <= n) {
            cur_w = 0
            end_i = pos - 1
            last_sp = 0
            last_open = 0
            last_brk = 0
            for (k = pos; k <= n; k++) {
                if (cur_w + w[k] > MAX_W) break
                cur_w += w[k]
                end_i = k
                if (ch[k] == " ") last_sp = k
                else if (ch[k] == "(" || ch[k] == "[" || ch[k] == "（") last_open = k
                else if (ch[k] == "," || ch[k] == "/" || ch[k] == "-" || ch[k] == ":" || ch[k] == "·" || ch[k] == "，" || ch[k] == "、") last_brk = k
            }
            if (end_i < pos) end_i = pos
            if (end_i < n) {
                if (last_sp > pos) {
                    cut = last_sp - 1
                    next_pos = last_sp + 1
                } else if (last_open > pos && (last_open - pos) >= 6) {
                    cut = last_open - 1
                    next_pos = last_open
                } else if (last_brk >= pos && (last_brk - pos) >= 6) {
                    cut = last_brk
                    next_pos = last_brk + 1
                } else {
                    cut = end_i
                    next_pos = end_i + 1
                }
            } else {
                cut = end_i
                next_pos = n + 1
            }
            out = ""
            for (k = pos; k <= cut; k++) out = out ch[k]
            sub(/[[:space:]]+$/, "", out)
            print out
            pos = next_pos
            while (pos <= n && ch[pos] == " ") pos++
        }
    }' <<<"$text"
}

print_section_header() {
    local title="$1"
    local tw rule_w i rule=""
    tw=$(display_width "$title")
    rule_w=$((72 - tw - 1))
    ((rule_w < 2)) && rule_w=2
    for ((i = 0; i < rule_w; i++)); do
        rule+="─"
    done
    printf "${Font_White}${Font_B}%s${Font_Suffix} ${Font_D}%s${Font_Suffix}\n" "$title" "$rule"
}

print_sub_divider() {
    local indent="${1:-0}"
    local rule_w=$((72 - indent))
    ((rule_w < 4)) && rule_w=4
    local i rule=""
    for ((i = 0; i < rule_w; i++)); do rule+="─"; done
    if ((indent > 0)); then
        printf "%*s${Font_D}%s${Font_Suffix}\n" "$indent" "" "$rule"
    else
        printf "${Font_D}%s${Font_Suffix}\n" "$rule"
    fi
}

print_s1_wrapped() {
    local label="$1" text="$2" color="$3" cont_ind="${4:-}" hl_arrow="${5:-0}"
    [[ -z "$text" ]] && return 0
    local pad_w=16
    [[ "$LANG_CODE" == "en" ]] && pad_w=20
    if [[ -n "$label" ]]; then
        pad_w=$(display_width "$label")
    fi
    local max_w=$((72 - pad_w))
    local lead_ind=""
    if [[ "$text" =~ ^([[:space:]]+)(.*)$ ]]; then
        lead_ind="${BASH_REMATCH[1]}"
        text="${BASH_REMATCH[2]}"
        [[ -z "$cont_ind" ]] && cont_ind="$lead_ind"
    fi
    local lead_w=${#lead_ind}
    local cont_w=${#cont_ind}
    local max_ind_w=$((lead_w > cont_w ? lead_w : cont_w))
    local eff_w=$((max_w - max_ind_w))
    ((eff_w < 16)) && eff_w=16
    local arrow_ansi="${Font_Yellow}${Font_B}->${Font_Suffix}${color}"
    local first=1 line out_line
    while IFS= read -r line; do
        if [[ $first -eq 1 ]]; then
            if [[ -n "$label" ]]; then
                printf "${Font_Cyan}%s${Font_Suffix}" "$label"
            else
                printf "%*s" "$pad_w" ""
            fi
            out_line="${lead_ind}${line}"
            first=0
        else
            printf "%*s" "$pad_w" ""
            out_line="${cont_ind}${line}"
        fi
        if [[ "$hl_arrow" == "1" && "$out_line" == *"->"* ]]; then
            local rest="$out_line" seg
            printf "%b" "$color"
            while [[ "$rest" == *"->"* ]]; do
                seg="${rest%%->*}"
                seg="${seg//${Font_Suffix}/${Font_Suffix}${color}}"
                printf "%s%b" "$seg" "$arrow_ansi"
                rest="${rest#*->}"
            done
            rest="${rest//${Font_Suffix}/${Font_Suffix}${color}}"
            printf "%s%b\n" "$rest" "$Font_Suffix"
        else
            out_line="${out_line//${Font_Suffix}/${Font_Suffix}${color}}"
            printf "%b%s%b\n" "$color" "$out_line" "$Font_Suffix"
        fi
    done < <(wrap_text_cols "$eff_w" "$text")
}

generate_dms() {
    local lat="$1" lon="$2"
    if [[ -z "$lat" || "$lat" == "null" || -z "$lon" || "$lon" == "null" ]]; then
        echo ""
        return
    fi
    awk -v lat="$lat" -v lon="$lon" '
    function to_dms(v, pos, neg,   dir, d, m_full, m, s) {
        if (v == "" || v !~ /^-?[0-9]+(\.[0-9]+)?$/) return ""
        dir = (v < 0) ? neg : pos
        if (v < 0) v = -v
        d = int(v)
        m_full = (v - d) * 60
        m = int(m_full)
        s = int((m_full - m) * 60 + 0.5)
        if (s >= 60) { s -= 60; m += 1 }
        if (m >= 60) { m -= 60; d += 1 }
        return sprintf("%d°%d′%d″%s", d, m, s, dir)
    }
    BEGIN {
        lo = to_dms(lon, "E", "W")
        la = to_dms(lat, "N", "S")
        if (lo != "" && la != "") printf "%s, %s", lo, la
    }'
}

mask_serial() {
    local s="$1"
    if [[ -z "$s" || $FULL_IP -eq 1 ]]; then
        printf '%s' "$s"
        return
    fi
    local len=${#s}
    if ((len <= 4)); then
        printf '****'
    elif ((len <= 8)); then
        printf '%s****%s' "${s:0:2}" "${s: -2}"
    else
        local mid=$((len - 6))
        ((mid > 8)) && mid=8
        local stars
        stars=$(printf '%*s' "$mid" '' | tr ' ' '*')
        printf '%s%s%s' "${s:0:3}" "$stars" "${s: -3}"
    fi
}

mask_fs_path() {
    local p="$1"
    if [[ -z "$p" || "$p" == "/" || $FULL_IP -eq 1 ]]; then
        printf '%s' "$p"
        return
    fi
    local IFS='/'
    local out="" seg slen
    for seg in $p; do
        [[ -z "$seg" ]] && continue
        slen=${#seg}
        if ((slen <= 2)); then
            out+="/${seg}"
        else
            out+="/${seg:0:1}***${seg: -1}"
        fi
    done
    printf '%s' "${out:-/}"
}

# Risk score bar (Green -> Yellow -> Red; lower = better)
render_score_bar() {
    local label="$1" disp_txt="$2" val="$3" p3="$4" p4="$5" p5="$6" lbl_w="$7" risk_txt="$8"
    local lbl_pad=$((16 - lbl_w))
    ((lbl_pad < 1)) && lbl_pad=1

    local bar_len
    if ((val >= p4)); then
        local denom=$((p5 - p4))
        ((denom <= 0)) && denom=1
        bar_len=$((33 + 14 * (val - p4) / denom))
    elif ((val >= p3)); then
        local denom=$((p4 - p3))
        ((denom <= 0)) && denom=1
        bar_len=$((17 + 15 * (val - p3) / denom))
    elif ((val >= 0)); then
        ((p3 <= 0)) && p3=1
        bar_len=$((3 + 13 * val / p3))
    else
        bar_len=3
    fi
    local txt_len=${#disp_txt}
    ((bar_len < txt_len + 2)) && bar_len=$((txt_len + 2))
    ((bar_len > 47)) && bar_len=47

    local pad_len=$((bar_len - txt_len - 1))
    ((pad_len < 0)) && pad_len=0
    local bar_str
    bar_str="$(printf '%*s' "$pad_len" '')${disp_txt}|"

    local t_green="${bar_str:0:16}"
    local t_yellow="" t_red=""
    ((bar_len > 16)) && t_yellow="${bar_str:16:16}"
    ((bar_len > 32)) && t_red="${bar_str:32:bar_len-32}"

    printf "${Font_Cyan}%s${L[s3_colon]}${Font_Suffix}%*s${Font_White}${Font_B}${Back_Green}%s${Back_Yellow}%s${Back_Red}%s${Font_Suffix} %b\n" \
        "$label" "$lbl_pad" "" "$t_green" "$t_yellow" "$t_red" "$risk_txt"
}

# Performance score bar (Red -> Yellow -> Green; strict 16+16+16=48 col grid aligned with legend)
render_perf_bar() {
    local label="$1" val="$2" p_low="$3" p_mid="$4" p_high="$5" tier_txt="$6"
    local lbl_w
    lbl_w=$(display_width "$label")
    local pad_w=16
    local lbl_pad=$((pad_w - lbl_w))
    ((lbl_pad < 0)) && lbl_pad=0

    local bar_len
    if ((val >= p_mid)); then
        local denom=$((p_high - p_mid))
        ((denom <= 0)) && denom=1
        bar_len=$((33 + 14 * (val - p_mid) / denom))
    elif ((val >= p_low)); then
        local denom=$((p_mid - p_low))
        ((denom <= 0)) && denom=1
        bar_len=$((17 + 15 * (val - p_low) / denom))
    elif ((val > 0)); then
        ((p_low <= 0)) && p_low=1
        bar_len=$((4 + 12 * val / p_low))
    else
        bar_len=4
    fi
    local disp_txt="$val"
    local txt_len=${#disp_txt}
    ((bar_len < txt_len + 2)) && bar_len=$((txt_len + 2))
    ((bar_len > 47)) && bar_len=47

    local pad_len=$((bar_len - txt_len - 1))
    ((pad_len < 0)) && pad_len=0
    local bar_str
    bar_str="$(printf '%*s' "$pad_len" '')${disp_txt}|"

    local t_red="${bar_str:0:16}"
    local t_yellow="" t_green=""
    ((bar_len > 16)) && t_yellow="${bar_str:16:16}"
    ((bar_len > 32)) && t_green="${bar_str:32:bar_len-32}"

    printf "${Font_Cyan}%s${Font_Suffix}%*s${Font_White}${Font_B}${Back_Red}%s${Back_Yellow}%s${Back_Green}%s${Font_Suffix} %b\n" \
        "$label" "$lbl_pad" "" "$t_red" "$t_yellow" "$t_green" "$tier_txt"
}

kv_get() {
    local file="$1" key="$2"
    [[ -f "$file" ]] || return 0
    sed -n "s/^${key}=//p" "$file" | head -n 1
}

# ----------------------------- Country Lookup Tables --------------------------
_match_country_iso2_token() {
    local raw="$1"
    raw=$(printf '%s' "$raw" | sed -E "s/’/'/g; s/^[[:space:]]+//; s/[[:space:]]+$//")
    local key="${raw,,}"
    case "$key" in
        "usa"|"united states"|"united states of america"|"u.s."|"u.s.a."|"us") echo "US" ;;
        "uk"|"united kingdom"|"great britain"|"england"|"scotland"|"wales"|"northern ireland") echo "GB" ;;
        "japan") echo "JP" ;;
        "china"|"people's republic of china"|"prc"|"mainland china") echo "CN" ;;
        "hong kong"|"hong kong sar"|"hong kong sar china") echo "HK" ;;
        "macao"|"macau"|"macao sar"|"macao sar china") echo "MO" ;;
        "taiwan"|"chinese taipei") echo "TW" ;;
        "singapore") echo "SG" ;;
        "south korea"|"republic of korea"|"korea") echo "KR" ;;
        "north korea"|"democratic people's republic of korea"|"dprk") echo "KP" ;;
        "germany") echo "DE" ;;
        "france") echo "FR" ;;
        "netherlands"|"the netherlands"|"holland") echo "NL" ;;
        "canada") echo "CA" ;;
        "australia") echo "AU" ;;
        "new zealand") echo "NZ" ;;
        "india") echo "IN" ;;
        "russia"|"russian federation") echo "RU" ;;
        "belarus") echo "BY" ;;
        "ukraine") echo "UA" ;;
        "italy") echo "IT" ;;
        "spain") echo "ES" ;;
        "switzerland") echo "CH" ;;
        "austria") echo "AT" ;;
        "sweden") echo "SE" ;;
        "norway") echo "NO" ;;
        "finland") echo "FI" ;;
        "denmark") echo "DK" ;;
        "ireland") echo "IE" ;;
        "belgium") echo "BE" ;;
        "luxembourg") echo "LU" ;;
        "portugal") echo "PT" ;;
        "poland") echo "PL" ;;
        "czechia"|"czech republic") echo "CZ" ;;
        "romania") echo "RO" ;;
        "hungary") echo "HU" ;;
        "bulgaria") echo "BG" ;;
        "greece") echo "GR" ;;
        "turkey"|"türkiye"|"turkiye") echo "TR" ;;
        "israel") echo "IL" ;;
        "uae"|"united arab emirates") echo "AE" ;;
        "saudi arabia") echo "SA" ;;
        "iran") echo "IR" ;;
        "iraq") echo "IQ" ;;
        "syria") echo "SY" ;;
        "cuba") echo "CU" ;;
        "qatar") echo "QA" ;;
        "kuwait") echo "KW" ;;
        "bahrain") echo "BH" ;;
        "oman") echo "OM" ;;
        "jordan") echo "JO" ;;
        "lebanon") echo "LB" ;;
        "yemen") echo "YE" ;;
        "palestine"|"palestinian territories") echo "PS" ;;
        "afghanistan") echo "AF" ;;
        "thailand") echo "TH" ;;
        "vietnam"|"viet nam") echo "VN" ;;
        "malaysia") echo "MY" ;;
        "indonesia") echo "ID" ;;
        "philippines"|"the philippines") echo "PH" ;;
        "cambodia") echo "KH" ;;
        "myanmar"|"burma"|"myanmar (burma)") echo "MM" ;;
        "laos") echo "LA" ;;
        "brunei") echo "BN" ;;
        "timor-leste"|"east timor") echo "TL" ;;
        "bangladesh") echo "BD" ;;
        "pakistan") echo "PK" ;;
        "sri lanka") echo "LK" ;;
        "nepal") echo "NP" ;;
        "bhutan") echo "BT" ;;
        "maldives") echo "MV" ;;
        "kazakhstan") echo "KZ" ;;
        "uzbekistan") echo "UZ" ;;
        "kyrgyzstan") echo "KG" ;;
        "tajikistan") echo "TJ" ;;
        "turkmenistan") echo "TM" ;;
        "mongolia") echo "MN" ;;
        "brazil") echo "BR" ;;
        "argentina") echo "AR" ;;
        "chile") echo "CL" ;;
        "mexico") echo "MX" ;;
        "colombia") echo "CO" ;;
        "peru") echo "PE" ;;
        "venezuela") echo "VE" ;;
        "uruguay") echo "UY" ;;
        "paraguay") echo "PY" ;;
        "bolivia") echo "BO" ;;
        "ecuador") echo "EC" ;;
        "costa rica") echo "CR" ;;
        "panama") echo "PA" ;;
        "dominican republic") echo "DO" ;;
        "puerto rico") echo "PR" ;;
        "guatemala") echo "GT" ;;
        "el salvador") echo "SV" ;;
        "honduras") echo "HN" ;;
        "nicaragua") echo "NI" ;;
        "jamaica") echo "JM" ;;
        "bahamas"|"the bahamas") echo "BS" ;;
        "barbados") echo "BB" ;;
        "trinidad and tobago"|"trinidad & tobago") echo "TT" ;;
        "cayman islands") echo "KY" ;;
        "bermuda") echo "BM" ;;
        "curaçao"|"curacao") echo "CW" ;;
        "aruba") echo "AW" ;;
        "u.s. virgin islands") echo "VI" ;;
        "british virgin islands") echo "VG" ;;
        "south africa") echo "ZA" ;;
        "egypt") echo "EG" ;;
        "nigeria") echo "NG" ;;
        "kenya") echo "KE" ;;
        "morocco") echo "MA" ;;
        "tunisia") echo "TN" ;;
        "algeria") echo "DZ" ;;
        "libya") echo "LY" ;;
        "sudan") echo "SD" ;;
        "south sudan") echo "SS" ;;
        "ethiopia") echo "ET" ;;
        "tanzania") echo "TZ" ;;
        "uganda") echo "UG" ;;
        "ghana") echo "GH" ;;
        "senegal") echo "SN" ;;
        "côte d'ivoire"|"cote d'ivoire"|"ivory coast") echo "CI" ;;
        "cameroon") echo "CM" ;;
        "angola") echo "AO" ;;
        "mozambique") echo "MZ" ;;
        "zambia") echo "ZM" ;;
        "zimbabwe") echo "ZW" ;;
        "botswana") echo "BW" ;;
        "namibia") echo "NA" ;;
        "mauritius") echo "MU" ;;
        "madagascar") echo "MG" ;;
        "rwanda") echo "RW" ;;
        "congo - kinshasa"|"democratic republic of the congo"|"dr congo"|"drc") echo "CD" ;;
        "congo - brazzaville"|"republic of the congo") echo "CG" ;;
        "somalia") echo "SO" ;;
        "mali") echo "ML" ;;
        "seychelles") echo "SC" ;;
        "réunion"|"reunion") echo "RE" ;;
        "iceland") echo "IS" ;;
        "estonia") echo "EE" ;;
        "latvia") echo "LV" ;;
        "lithuania") echo "LT" ;;
        "slovakia") echo "SK" ;;
        "slovenia") echo "SI" ;;
        "croatia") echo "HR" ;;
        "serbia") echo "RS" ;;
        "bosnia and herzegovina"|"bosnia & herzegovina") echo "BA" ;;
        "montenegro") echo "ME" ;;
        "north macedonia"|"macedonia") echo "MK" ;;
        "albania") echo "AL" ;;
        "kosovo") echo "XK" ;;
        "moldova") echo "MD" ;;
        "georgia") echo "GE" ;;
        "armenia") echo "AM" ;;
        "azerbaijan") echo "AZ" ;;
        "cyprus") echo "CY" ;;
        "malta") echo "MT" ;;
        "monaco") echo "MC" ;;
        "liechtenstein") echo "LI" ;;
        "andorra") echo "AD" ;;
        "san marino") echo "SM" ;;
        "vatican city") echo "VA" ;;
        "gibraltar") echo "GI" ;;
        "isle of man") echo "IM" ;;
        "jersey") echo "JE" ;;
        "guernsey") echo "GG" ;;
        "faroe islands") echo "FO" ;;
        "greenland") echo "GL" ;;
        "åland islands"|"aland islands") echo "AX" ;;
        "guam") echo "GU" ;;
        "northern mariana islands") echo "MP" ;;
        "fiji") echo "FJ" ;;
        "papua new guinea") echo "PG" ;;
        "new caledonia") echo "NC" ;;
        "french polynesia") echo "PF" ;;
        "samoa") echo "WS" ;;
        "tonga") echo "TO" ;;
        "vanuatu") echo "VU" ;;
        "antarctica") echo "AQ" ;;
        *)
            if [[ ${#raw} -eq 2 && "$raw" =~ ^[A-Za-z]{2}$ ]]; then
                echo "${raw^^}"
            else
                echo ""
            fi
            ;;
    esac
}

country_name_to_iso2() {
    local full="$1" cand res="" stripped=""
    [[ -z "$full" ]] && { echo ""; return; }
    cand="${full##*, }"
    res=$(_match_country_iso2_token "$cand")
    if [[ -z "$res" && "$cand" == *" - "* ]]; then
        res=$(_match_country_iso2_token "${cand##* - }")
    fi
    if [[ -z "$res" ]]; then
        stripped=$(printf '%s' "$cand" | sed -E 's/^[0-9-]+[[:space:]]+//; s/[[:space:]]+[0-9-]+$//')
        [[ "$stripped" != "$cand" ]] && res=$(_match_country_iso2_token "$stripped")
    fi
    if [[ -z "$res" && "$stripped" == *" - "* ]]; then
        res=$(_match_country_iso2_token "${stripped##* - }")
    fi
    echo "$res"
}

iso3_to_iso2() {
    case "${1^^}" in
        ABW) echo "AW" ;; AFG) echo "AF" ;; AGO) echo "AO" ;; AIA) echo "AI" ;; ALA) echo "AX" ;;
        ALB) echo "AL" ;; AND) echo "AD" ;; ARE) echo "AE" ;; ARG) echo "AR" ;; ARM) echo "AM" ;;
        ASM) echo "AS" ;; ATA) echo "AQ" ;; ATF) echo "TF" ;; ATG) echo "AG" ;; AUS) echo "AU" ;;
        AUT) echo "AT" ;; AZE) echo "AZ" ;; BDI) echo "BI" ;; BEL) echo "BE" ;; BEN) echo "BJ" ;;
        BES) echo "BQ" ;; BFA) echo "BF" ;; BGD) echo "BD" ;; BGR) echo "BG" ;; BHR) echo "BH" ;;
        BHS) echo "BS" ;; BIH) echo "BA" ;; BLM) echo "BL" ;; BLR) echo "BY" ;; BLZ) echo "BZ" ;;
        BMU) echo "BM" ;; BOL) echo "BO" ;; BRA) echo "BR" ;; BRB) echo "BB" ;; BRN) echo "BN" ;;
        BTN) echo "BT" ;; BVT) echo "BV" ;; BWA) echo "BW" ;; CAF) echo "CF" ;; CAN) echo "CA" ;;
        CCK) echo "CC" ;; CHE) echo "CH" ;; CHL) echo "CL" ;; CHN) echo "CN" ;; CIV) echo "CI" ;;
        CMR) echo "CM" ;; COD) echo "CD" ;; COG) echo "CG" ;; COK) echo "CK" ;; COL) echo "CO" ;;
        COM) echo "KM" ;; CPV) echo "CV" ;; CRI) echo "CR" ;; CUB) echo "CU" ;; CUW) echo "CW" ;;
        CXR) echo "CX" ;; CYM) echo "KY" ;; CYP) echo "CY" ;; CZE) echo "CZ" ;; DEU) echo "DE" ;;
        DJI) echo "DJ" ;; DMA) echo "DM" ;; DNK) echo "DK" ;; DOM) echo "DO" ;; DZA) echo "DZ" ;;
        ECU) echo "EC" ;; EGY) echo "EG" ;; ERI) echo "ER" ;; ESH) echo "EH" ;; ESP) echo "ES" ;;
        EST) echo "EE" ;; ETH) echo "ET" ;; FIN) echo "FI" ;; FJI) echo "FJ" ;; FLK) echo "FK" ;;
        FRA) echo "FR" ;; FRO) echo "FO" ;; FSM) echo "FM" ;; GAB) echo "GA" ;; GBR) echo "GB" ;;
        GEO) echo "GE" ;; GGY) echo "GG" ;; GHA) echo "GH" ;; GIB) echo "GI" ;; GIN) echo "GN" ;;
        GLP) echo "GP" ;; GMB) echo "GM" ;; GNB) echo "GW" ;; GNQ) echo "GQ" ;; GRC) echo "GR" ;;
        GRD) echo "GD" ;; GRL) echo "GL" ;; GTM) echo "GT" ;; GUF) echo "GF" ;; GUM) echo "GU" ;;
        GUY) echo "GY" ;; HKG) echo "HK" ;; HMD) echo "HM" ;; HND) echo "HN" ;; HRV) echo "HR" ;;
        HTI) echo "HT" ;; HUN) echo "HU" ;; IDN) echo "ID" ;; IMN) echo "IM" ;; IND) echo "IN" ;;
        IOT) echo "IO" ;; IRL) echo "IE" ;; IRN) echo "IR" ;; IRQ) echo "IQ" ;; ISL) echo "IS" ;;
        ISR) echo "IL" ;; ITA) echo "IT" ;; JAM) echo "JM" ;; JEY) echo "JE" ;; JOR) echo "JO" ;;
        JPN) echo "JP" ;; KAZ) echo "KZ" ;; KEN) echo "KE" ;; KGZ) echo "KG" ;; KHM) echo "KH" ;;
        KIR) echo "KI" ;; KNA) echo "KN" ;; KOR) echo "KR" ;; KWT) echo "KW" ;; LAO) echo "LA" ;;
        LBN) echo "LB" ;; LBR) echo "LR" ;; LBY) echo "LY" ;; LCA) echo "LC" ;; LIE) echo "LI" ;;
        LKA) echo "LK" ;; LSO) echo "LS" ;; LTU) echo "LT" ;; LUX) echo "LU" ;; LVA) echo "LV" ;;
        MAC) echo "MO" ;; MAF) echo "MF" ;; MAR) echo "MA" ;; MCO) echo "MC" ;; MDA) echo "MD" ;;
        MDG) echo "MG" ;; MDV) echo "MV" ;; MEX) echo "MX" ;; MHL) echo "MH" ;; MKD) echo "MK" ;;
        MLI) echo "ML" ;; MLT) echo "MT" ;; MMR) echo "MM" ;; MNE) echo "ME" ;; MNG) echo "MN" ;;
        MNP) echo "MP" ;; MOZ) echo "MZ" ;; MRT) echo "MR" ;; MSR) echo "MS" ;; MTQ) echo "MQ" ;;
        MUS) echo "MU" ;; MWI) echo "MW" ;; MYS) echo "MY" ;; MYT) echo "YT" ;; NAM) echo "NA" ;;
        NCL) echo "NC" ;; NER) echo "NE" ;; NFK) echo "NF" ;; NGA) echo "NG" ;; NIC) echo "NI" ;;
        NIU) echo "NU" ;; NLD) echo "NL" ;; NOR) echo "NO" ;; NPL) echo "NP" ;; NRU) echo "NR" ;;
        NZL) echo "NZ" ;; OMN) echo "OM" ;; PAK) echo "PK" ;; PAN) echo "PA" ;; PCN) echo "PN" ;;
        PER) echo "PE" ;; PHL) echo "PH" ;; PLW) echo "PW" ;; PNG) echo "PG" ;; POL) echo "PL" ;;
        PRI) echo "PR" ;; PRK) echo "KP" ;; PRT) echo "PT" ;; PRY) echo "PY" ;; PSE) echo "PS" ;;
        PYF) echo "PF" ;; QAT) echo "QA" ;; REU) echo "RE" ;; ROU) echo "RO" ;; RUS) echo "RU" ;;
        RWA) echo "RW" ;; SAU) echo "SA" ;; SDN) echo "SD" ;; SEN) echo "SN" ;; SGP) echo "SG" ;;
        SGS) echo "GS" ;; SHN) echo "SH" ;; SJM) echo "SJ" ;; SLB) echo "SB" ;; SLE) echo "SL" ;;
        SLV) echo "SV" ;; SMR) echo "SM" ;; SOM) echo "SO" ;; SPM) echo "PM" ;; SRB) echo "RS" ;;
        SSD) echo "SS" ;; STP) echo "ST" ;; SUR) echo "SR" ;; SVK) echo "SK" ;; SVN) echo "SI" ;;
        SWE) echo "SE" ;; SWZ) echo "SZ" ;; SXM) echo "SX" ;; SYC) echo "SC" ;; SYR) echo "SY" ;;
        TCA) echo "TC" ;; TCD) echo "TD" ;; TGO) echo "TG" ;; THA) echo "TH" ;; TJK) echo "TJ" ;;
        TKL) echo "TK" ;; TKM) echo "TM" ;; TLS) echo "TL" ;; TON) echo "TO" ;; TTO) echo "TT" ;;
        TUN) echo "TN" ;; TUR) echo "TR" ;; TUV) echo "TV" ;; TWN) echo "TW" ;; TZA) echo "TZ" ;;
        UGA) echo "UG" ;; UKR) echo "UA" ;; UMI) echo "UM" ;; URY) echo "UY" ;; USA) echo "US" ;;
        UZB) echo "UZ" ;; VAT) echo "VA" ;; VCT) echo "VC" ;; VEN) echo "VE" ;; VGB) echo "VG" ;;
        VIR) echo "VI" ;; VNM) echo "VN" ;; VUT) echo "VU" ;; WLF) echo "WF" ;; WSM) echo "WS" ;;
        XKX) echo "XK" ;; YEM) echo "YE" ;; ZAF) echo "ZA" ;; ZMB) echo "ZM" ;; ZWE) echo "ZW" ;;
        *) echo "" ;;
    esac
}

iso2_to_display_name() {
    local cc="${1^^}"
    if [[ "$LANG_CODE" == "en" ]]; then
        case "$cc" in
            US) echo "United States" ;; GB) echo "United Kingdom" ;; JP) echo "Japan" ;;
            CN) echo "China" ;; HK) echo "Hong Kong" ;; MO) echo "Macau" ;; TW) echo "Taiwan" ;;
            SG) echo "Singapore" ;; KR) echo "South Korea" ;; KP) echo "North Korea" ;;
            DE) echo "Germany" ;; FR) echo "France" ;; NL) echo "Netherlands" ;; CA) echo "Canada" ;;
            AU) echo "Australia" ;; NZ) echo "New Zealand" ;; IN) echo "India" ;;
            RU) echo "Russia" ;; BY) echo "Belarus" ;; UA) echo "Ukraine" ;;
            IT) echo "Italy" ;; ES) echo "Spain" ;; CH) echo "Switzerland" ;; AT) echo "Austria" ;;
            SE) echo "Sweden" ;; NO) echo "Norway" ;; FI) echo "Finland" ;; DK) echo "Denmark" ;;
            IE) echo "Ireland" ;; BE) echo "Belgium" ;; PL) echo "Poland" ;; LU) echo "Luxembourg" ;;
            PT) echo "Portugal" ;; CZ) echo "Czechia" ;; RO) echo "Romania" ;; HU) echo "Hungary" ;;
            BG) echo "Bulgaria" ;; GR) echo "Greece" ;; SK) echo "Slovakia" ;; SI) echo "Slovenia" ;;
            HR) echo "Croatia" ;; RS) echo "Serbia" ;; BA) echo "Bosnia & Herzegovina" ;;
            ME) echo "Montenegro" ;; MK) echo "North Macedonia" ;; AL) echo "Albania" ;; XK) echo "Kosovo" ;;
            EE) echo "Estonia" ;; LV) echo "Latvia" ;; LT) echo "Lithuania" ;; IS) echo "Iceland" ;;
            CY) echo "Cyprus" ;; MT) echo "Malta" ;; MC) echo "Monaco" ;; LI) echo "Liechtenstein" ;;
            AD) echo "Andorra" ;; SM) echo "San Marino" ;; VA) echo "Vatican City" ;;
            GI) echo "Gibraltar" ;; IM) echo "Isle of Man" ;; JE) echo "Jersey" ;; GG) echo "Guernsey" ;;
            FO) echo "Faroe Islands" ;; GL) echo "Greenland" ;; AX) echo "Aland Islands" ;;
            MD) echo "Moldova" ;; GE) echo "Georgia" ;; AM) echo "Armenia" ;; AZ) echo "Azerbaijan" ;;
            KZ) echo "Kazakhstan" ;; UZ) echo "Uzbekistan" ;; KG) echo "Kyrgyzstan" ;;
            TJ) echo "Tajikistan" ;; TM) echo "Turkmenistan" ;; MN) echo "Mongolia" ;;
            TR) echo "Turkey" ;; IL) echo "Israel" ;; AE) echo "UAE" ;; SA) echo "Saudi Arabia" ;;
            QA) echo "Qatar" ;; KW) echo "Kuwait" ;; BH) echo "Bahrain" ;; OM) echo "Oman" ;;
            JO) echo "Jordan" ;; LB) echo "Lebanon" ;; IQ) echo "Iraq" ;; YE) echo "Yemen" ;;
            PS) echo "Palestine" ;; AF) echo "Afghanistan" ;;
            IR) echo "Iran" ;; SY) echo "Syria" ;; CU) echo "Cuba" ;;
            TH) echo "Thailand" ;; VN) echo "Vietnam" ;; MY) echo "Malaysia" ;; ID) echo "Indonesia" ;;
            PH) echo "Philippines" ;; KH) echo "Cambodia" ;; MM) echo "Myanmar" ;; LA) echo "Laos" ;;
            BN) echo "Brunei" ;; TL) echo "Timor-Leste" ;;
            PK) echo "Pakistan" ;; BD) echo "Bangladesh" ;; LK) echo "Sri Lanka" ;; NP) echo "Nepal" ;;
            BT) echo "Bhutan" ;; MV) echo "Maldives" ;;
            BR) echo "Brazil" ;; AR) echo "Argentina" ;; MX) echo "Mexico" ;;
            CO) echo "Colombia" ;; CL) echo "Chile" ;; PE) echo "Peru" ;;
            VE) echo "Venezuela" ;; UY) echo "Uruguay" ;; PY) echo "Paraguay" ;;
            BO) echo "Bolivia" ;; EC) echo "Ecuador" ;; CR) echo "Costa Rica" ;; PA) echo "Panama" ;;
            DO) echo "Dominican Republic" ;; PR) echo "Puerto Rico" ;; GT) echo "Guatemala" ;;
            SV) echo "El Salvador" ;; HN) echo "Honduras" ;; NI) echo "Nicaragua" ;;
            JM) echo "Jamaica" ;; BS) echo "Bahamas" ;; BB) echo "Barbados" ;; TT) echo "Trinidad & Tobago" ;;
            KY) echo "Cayman Islands" ;; BM) echo "Bermuda" ;; CW) echo "Curacao" ;; AW) echo "Aruba" ;;
            VI) echo "U.S. Virgin Islands" ;; VG) echo "British Virgin Islands" ;;
            GU) echo "Guam" ;; MP) echo "Northern Mariana Islands" ;; FJ) echo "Fiji" ;;
            PG) echo "Papua New Guinea" ;; NC) echo "New Caledonia" ;; PF) echo "French Polynesia" ;;
            WS) echo "Samoa" ;; TO) echo "Tonga" ;; VU) echo "Vanuatu" ;;
            ZA) echo "South Africa" ;; EG) echo "Egypt" ;; NG) echo "Nigeria" ;;
            KE) echo "Kenya" ;; MA) echo "Morocco" ;; TN) echo "Tunisia" ;; DZ) echo "Algeria" ;;
            LY) echo "Libya" ;; SD) echo "Sudan" ;; SS) echo "South Sudan" ;; ET) echo "Ethiopia" ;;
            TZ) echo "Tanzania" ;; UG) echo "Uganda" ;; GH) echo "Ghana" ;; SN) echo "Senegal" ;;
            CI) echo "Cote d'Ivoire" ;; CM) echo "Cameroon" ;; AO) echo "Angola" ;; MZ) echo "Mozambique" ;;
            ZM) echo "Zambia" ;; ZW) echo "Zimbabwe" ;; BW) echo "Botswana" ;; NA) echo "Namibia" ;;
            MU) echo "Mauritius" ;; MG) echo "Madagascar" ;; RW) echo "Rwanda" ;;
            CD) echo "DR Congo" ;; CG) echo "Republic of the Congo" ;;
            SO) echo "Somalia" ;; ML) echo "Mali" ;; SC) echo "Seychelles" ;; RE) echo "Reunion" ;;
            AQ) echo "Antarctica" ;; EU) echo "European Union" ;;
            *) echo "$cc" ;;
        esac
    else
        case "$cc" in
            US) echo "美国" ;; GB) echo "英国" ;; JP) echo "日本" ;;
            CN) echo "中国" ;; HK) echo "中国香港" ;; MO) echo "中国澳门" ;; TW) echo "中国台湾" ;;
            SG) echo "新加坡" ;; KR) echo "韩国" ;; KP) echo "朝鲜" ;;
            DE) echo "德国" ;; FR) echo "法国" ;; NL) echo "荷兰" ;; CA) echo "加拿大" ;;
            AU) echo "澳大利亚" ;; NZ) echo "新西兰" ;; IN) echo "印度" ;;
            RU) echo "俄罗斯" ;; BY) echo "白俄罗斯" ;; UA) echo "乌克兰" ;;
            IT) echo "意大利" ;; ES) echo "西班牙" ;; CH) echo "瑞士" ;; AT) echo "奥地利" ;;
            SE) echo "瑞典" ;; NO) echo "挪威" ;; FI) echo "芬兰" ;; DK) echo "丹麦" ;;
            IE) echo "爱尔兰" ;; BE) echo "比利时" ;; PL) echo "波兰" ;; LU) echo "卢森堡" ;;
            PT) echo "葡萄牙" ;; CZ) echo "捷克" ;; RO) echo "罗马尼亚" ;; HU) echo "匈牙利" ;;
            BG) echo "保加利亚" ;; GR) echo "希腊" ;; SK) echo "斯洛伐克" ;; SI) echo "斯洛文尼亚" ;;
            HR) echo "克罗地亚" ;; RS) echo "塞尔维亚" ;; BA) echo "波黑" ;;
            ME) echo "黑山" ;; MK) echo "北马其顿" ;; AL) echo "阿尔巴尼亚" ;; XK) echo "科索沃" ;;
            EE) echo "爱沙尼亚" ;; LV) echo "拉脱维亚" ;; LT) echo "立陶宛" ;; IS) echo "冰岛" ;;
            CY) echo "塞浦路斯" ;; MT) echo "马耳他" ;; MC) echo "摩纳哥" ;; LI) echo "列支敦士登" ;;
            AD) echo "安道尔" ;; SM) echo "圣马力诺" ;; VA) echo "梵蒂冈" ;;
            GI) echo "直布罗陀" ;; IM) echo "马恩岛" ;; JE) echo "泽西岛" ;; GG) echo "根西岛" ;;
            FO) echo "法罗群岛" ;; GL) echo "格陵兰" ;; AX) echo "奥兰群岛" ;;
            MD) echo "摩尔多瓦" ;; GE) echo "格鲁吉亚" ;; AM) echo "亚美尼亚" ;; AZ) echo "阿塞拜疆" ;;
            KZ) echo "哈萨克斯坦" ;; UZ) echo "乌兹别克斯坦" ;; KG) echo "吉尔吉斯斯坦" ;;
            TJ) echo "塔吉克斯坦" ;; TM) echo "土库曼斯坦" ;; MN) echo "蒙古" ;;
            TR) echo "土耳其" ;; IL) echo "以色列" ;; AE) echo "阿联酋" ;; SA) echo "沙特阿拉伯" ;;
            QA) echo "卡塔尔" ;; KW) echo "科威特" ;; BH) echo "巴林" ;; OM) echo "阿曼" ;;
            JO) echo "约旦" ;; LB) echo "黎巴嫩" ;; IQ) echo "伊拉克" ;; YE) echo "也门" ;;
            PS) echo "巴勒斯坦" ;; AF) echo "阿富汗" ;;
            IR) echo "伊朗" ;; SY) echo "叙利亚" ;; CU) echo "古巴" ;;
            TH) echo "泰国" ;; VN) echo "越南" ;; MY) echo "马来西亚" ;; ID) echo "印度尼西亚" ;;
            PH) echo "菲律宾" ;; KH) echo "柬埔寨" ;; MM) echo "缅甸" ;; LA) echo "老挝" ;;
            BN) echo "文莱" ;; TL) echo "东帝汶" ;;
            PK) echo "巴基斯坦" ;; BD) echo "孟加拉国" ;; LK) echo "斯里兰卡" ;; NP) echo "尼泊尔" ;;
            BT) echo "不丹" ;; MV) echo "马尔代夫" ;;
            BR) echo "巴西" ;; AR) echo "阿根廷" ;; MX) echo "墨西哥" ;;
            CO) echo "哥伦比亚" ;; CL) echo "智利" ;; PE) echo "秘鲁" ;;
            VE) echo "委内瑞拉" ;; UY) echo "乌拉圭" ;; PY) echo "巴拉圭" ;;
            BO) echo "玻利维亚" ;; EC) echo "厄瓜多尔" ;; CR) echo "哥斯达黎加" ;; PA) echo "巴拿马" ;;
            DO) echo "多米尼加" ;; PR) echo "波多黎各" ;; GT) echo "危地马拉" ;;
            SV) echo "萨尔瓦多" ;; HN) echo "洪都拉斯" ;; NI) echo "尼加拉瓜" ;;
            JM) echo "牙买加" ;; BS) echo "巴哈马" ;; BB) echo "巴巴多斯" ;; TT) echo "特立尼达和多巴哥" ;;
            KY) echo "开曼群岛" ;; BM) echo "百慕大" ;; CW) echo "库拉索" ;; AW) echo "阿鲁巴" ;;
            VI) echo "美属维尔京群岛" ;; VG) echo "英属维尔京群岛" ;;
            GU) echo "关岛" ;; MP) echo "北马里亚纳群岛" ;; FJ) echo "斐济" ;;
            PG) echo "巴布亚新几内亚" ;; NC) echo "新喀里多尼亚" ;; PF) echo "法属波利尼西亚" ;;
            WS) echo "萨摩亚" ;; TO) echo "汤加" ;; VU) echo "瓦努阿图" ;;
            ZA) echo "南非" ;; EG) echo "埃及" ;; NG) echo "尼日利亚" ;;
            KE) echo "肯尼亚" ;; MA) echo "摩洛哥" ;; TN) echo "突尼斯" ;; DZ) echo "阿尔及利亚" ;;
            LY) echo "利比亚" ;; SD) echo "苏丹" ;; SS) echo "南苏丹" ;; ET) echo "埃塞俄比亚" ;;
            TZ) echo "坦桑尼亚" ;; UG) echo "乌干达" ;; GH) echo "加纳" ;; SN) echo "塞内加尔" ;;
            CI) echo "科特迪瓦" ;; CM) echo "喀麦隆" ;; AO) echo "安哥拉" ;; MZ) echo "莫桑比克" ;;
            ZM) echo "赞比亚" ;; ZW) echo "津巴布韦" ;; BW) echo "博茨瓦纳" ;; NA) echo "纳米比亚" ;;
            MU) echo "毛里求斯" ;; MG) echo "马达加斯加" ;; RW) echo "卢旺达" ;;
            CD) echo "刚果(金)" ;; CG) echo "刚果(布)" ;;
            SO) echo "索马里" ;; ML) echo "马里" ;; SC) echo "塞舌尔" ;; RE) echo "留尼汪" ;;
            AQ) echo "南极洲" ;; EU) echo "欧盟" ;;
            *) echo "$cc" ;;
        esac
    fi
}

# ----------------------------- Network & Stack Wrapper ------------------------
setup_proxy() {
    local p="$1"
    RAW_PROXY="$p"
    if [[ "$p" =~ ^socks5h://(.*)$ ]]; then
        PROXY_IS_SOCKS=1
        PROXY_LOCAL="socks5://${BASH_REMATCH[1]}"
        PROXY_REMOTE="socks5h://${BASH_REMATCH[1]}"
    elif [[ "$p" =~ ^socks5://(.*)$ ]]; then
        PROXY_IS_SOCKS=1
        PROXY_LOCAL="socks5://${BASH_REMATCH[1]}"
        PROXY_REMOTE="socks5h://${BASH_REMATCH[1]}"
    else
        PROXY_IS_SOCKS=0
        PROXY_LOCAL="$p"
        PROXY_REMOTE="$p"
    fi
}

resolve_aaaa() {
    local host="$1" ip=""
    if command -v dig >/dev/null 2>&1; then
        ip=$(dig +short +time=2 +tries=1 AAAA "$host" 2>/dev/null | grep -E '^[0-9a-fA-F:]+$' | grep ':' | head -n 1)
        if [[ -z "$ip" && "$host" == "www.reddit.com" ]]; then
            ip=$(dig +short +time=2 +tries=1 AAAA reddit.com 2>/dev/null | grep -E '^[0-9a-fA-F:]+$' | grep ':' | head -n 1)
            [[ -z "$ip" ]] && ip=$(dig +short +time=2 +tries=1 AAAA dualstack.reddit.map.fastly.net 2>/dev/null | grep -E '^[0-9a-fA-F:]+$' | grep ':' | head -n 1)
        fi
    fi
    if [[ -z "$ip" ]] && command -v getent >/dev/null 2>&1; then
        ip=$(getent ahostsv6 "$host" 2>/dev/null | awk '$1 ~ /:/ && $1 !~ /^::ffff:/ {print $1; exit}')
    fi
    printf '%s' "$ip"
}

curl_q() {
    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        curl -q -A "$UA_CHROME" --noproxy '*' "$@"
    else
        curl -q -A "$UA_CHROME" "$@"
    fi
}

curl_aux() {
    local out=""
    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        out=$(curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" "$@" 2>/dev/null || true)
    fi
    if [[ -z "$out" ]]; then
        out=$(curl -q -A "$UA_CHROME" "$@" 2>/dev/null || true)
    fi
    printf '%s' "$out"
}

curl_s() {
    local stack="$1"
    local url="$2"
    shift 2

    local -a args=()
    [[ -n "$USE_NIC" ]] && args+=(--interface "$USE_NIC")

    if [[ -z "$RAW_PROXY" ]]; then
        args+=("-$stack")
        curl_q "${args[@]}" "$@" "$url"
        return $?
    fi

    if [[ $PROXY_IS_SOCKS -eq 1 ]]; then
        if [[ "$stack" == "4" ]]; then
            args+=(-4 -x "$PROXY_LOCAL")
            curl_q "${args[@]}" "$@" "$url"
            return $?
        else
            local proto_stripped="${url#*://}"
            local hostport="${proto_stripped%%/*}"
            hostport="${hostport%%\?*}"
            local host="$hostport"
            local port="443"
            [[ "$url" == http://* ]] && port="80"
            if [[ "$hostport" =~ ^\[([^\]]+)\]:([0-9]+)$ ]]; then
                host="${BASH_REMATCH[1]}"
                port="${BASH_REMATCH[2]}"
            elif [[ "$hostport" =~ ^\[([^\]]+)\]$ ]]; then
                host="${BASH_REMATCH[1]}"
            elif [[ "$hostport" == *:* ]]; then
                host="${hostport%%:*}"
                port="${hostport##*:}"
            fi

            if [[ "$host" == *:* ]]; then
                args+=(-x "$PROXY_REMOTE")
                curl_q "${args[@]}" "$@" "$url"
                return $?
            fi

            local aaaa
            aaaa=$(resolve_aaaa "$host")
            if [[ -z "$aaaa" ]]; then
                return 6
            fi
            args+=(-x "$PROXY_LOCAL" --resolve "${host}:${port}:[${aaaa}]")
            curl_q "${args[@]}" "$@" "$url"
            return $?
        fi
    else
        args+=(-x "$PROXY_REMOTE")
        curl_q "${args[@]}" "$@" "$url"
        return $?
    fi
}

is_valid_ipv4() {
    local ip="$1"
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    local IFS='.'
    read -r -a octets <<<"$ip"
    for o in "${octets[@]}"; do
        ((o >= 0 && o <= 255)) || return 1
    done
    return 0
}

is_valid_ipv6() {
    local ip="$1"
    [[ "$ip" == *:* && "$ip" =~ ^[0-9a-fA-F:]+$ ]] || return 1
    return 0
}

detect_egress_ips() {
    IPV4=""
    IPV6=""
    HAS_V4=0
    HAS_V6=0

    if [[ $CHECK_V4 -eq 1 ]]; then
        local -a v4_apis=(
            "https://iplark.com/ipapi/public/ip"
            "https://v4-probe.ipforai.cc/api/ip-profile/echo"
            "https://ipv4.icanhazip.com"
            "https://api.ipify.org"
            "https://ipinfo.io/ip"
        )
        local resp cand
        for api in "${v4_apis[@]}"; do
            if [[ -n "$RAW_PROXY" && $PROXY_IS_SOCKS -eq 1 ]]; then
                resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -4 -x "$PROXY_LOCAL" -fsS --max-time 4 "$api" 2>/dev/null || true)
            elif [[ -n "$RAW_PROXY" ]]; then
                resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsS --max-time 4 "$api" 2>/dev/null || true)
            else
                resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -4 -fsS --max-time 3 "$api" 2>/dev/null || true)
            fi
            if [[ "$resp" == *"{"* ]]; then
                cand=$(printf '%s' "$resp" | jq -r '.ip // empty' 2>/dev/null || true)
            else
                cand=$(printf '%s' "$resp" | tr -d '[:space:]')
            fi
            if is_valid_ipv4 "$cand"; then
                IPV4="$cand"
                HAS_V4=1
                break
            fi
        done
    fi

    if [[ $CHECK_V6 -eq 1 ]]; then
        local -a v6_apis=(
            "https://6.iplark.com/ip"
            "https://ipv6.icanhazip.com"
            "https://api6.ipify.org"
            "https://v6.ipinfo.io/ip"
        )
        local resp cand
        for api in "${v6_apis[@]}"; do
            if [[ -n "$RAW_PROXY" ]]; then
                resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsS --max-time 4 "$api" 2>/dev/null || true)
            else
                resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -6 -fsS --max-time 3 "$api" 2>/dev/null || true)
            fi
            cand=$(printf '%s' "$resp" | tr -d '[:space:]')
            if is_valid_ipv6 "$cand"; then
                IPV6="$cand"
                HAS_V6=1
                break
            fi
        done
    fi
}

mask_ip() {
    local ip="$1"
    if [[ "$ip" == *:* ]]; then
        awk -F: '{
            g1 = ($1 != "" ? $1 : "0")
            g2 = ($2 != "" ? $2 : "0")
            printf "%s:%s:*:*:*:*:*:*", g1, g2
        }' <<<"$ip"
    else
        IFS='.' read -r a b _ _ <<<"$ip"
        printf "%s.%s.*.*" "$a" "$b"
    fi
}

mask_prefix() {
    local pfx="$1"
    if [[ -z "$pfx" || $FULL_IP -eq 1 ]]; then
        printf '%s' "$pfx"
        return
    fi
    local mask_part="" addr_part="$pfx"
    if [[ "$pfx" == */* ]]; then
        addr_part="${pfx%%/*}"
        mask_part="/${pfx#*/}"
    fi
    if [[ "$addr_part" == *:* ]]; then
        local plen="${pfx#*/}"
        if [[ "$pfx" == */* && "$plen" =~ ^[0-9]+$ ]] && ((plen <= 32)); then
            awk -F: -v m="$mask_part" '{
                g1 = ($1 != "" ? $1 : "0")
                g2 = ($2 != "" ? $2 : "0")
                printf "%s:%s::%s", g1, g2, m
            }' <<<"$addr_part"
        else
            awk -F: -v m="$mask_part" '{
                g1 = ($1 != "" ? $1 : "0")
                g2 = ($2 != "" ? $2 : "0")
                printf "%s:%s:*::%s", g1, g2, m
            }' <<<"$addr_part"
        fi
    elif [[ "$addr_part" =~ ^([0-9]+)\.([0-9]+)\.[0-9]+\.[0-9]+[[:space:]]*-[[:space:]]*([0-9]+)\.([0-9]+)\.[0-9]+\.[0-9]+$ ]]; then
        printf "%s.%s.*.* - %s.%s.*.*" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[4]}"
    elif [[ "$addr_part" =~ ^([0-9]+)\.([0-9]+)\. ]]; then
        printf "%s.%s.*.*%s" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "$mask_part"
    else
        printf '%s' "$pfx"
    fi
}

# ----------------------------- Dependencies -----------------------------------
_pkg_is_installed() {
    local mgr="$1" pkg="$2"
    case "$mgr" in
        apt)    dpkg -s "$pkg" >/dev/null 2>&1 ;;
        dnf|yum|zypper) rpm -q "$pkg" >/dev/null 2>&1 ;;
        apk)    apk info -e "$pkg" >/dev/null 2>&1 ;;
        pacman) pacman -Qi "$pkg" >/dev/null 2>&1 ;;
        *)      return 1 ;;
    esac
}

_install_tracked_pkg_any() {
    local mgr="$1" sudo_cmd="$2"; shift 2
    local cand
    for cand in "$@"; do
        [[ -z "$cand" ]] && continue
        if _pkg_is_installed "$mgr" "$cand"; then
            return 0
        fi
        local ok=0
        case "$mgr" in
            apt)
                DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get install -y -qq --no-install-recommends "$cand" >/dev/null 2>&1 && ok=1 ;;
            dnf)
                $sudo_cmd dnf install -y -q "$cand" >/dev/null 2>&1 && ok=1 ;;
            yum)
                $sudo_cmd yum install -y -q "$cand" >/dev/null 2>&1 && ok=1 ;;
            apk)
                $sudo_cmd apk add --no-cache -q "$cand" >/dev/null 2>&1 && ok=1 ;;
            pacman)
                $sudo_cmd pacman -S --noconfirm --needed "$cand" >/dev/null 2>&1 && ok=1 ;;
            zypper)
                $sudo_cmd zypper --non-interactive install --no-recommends "$cand" >/dev/null 2>&1 && ok=1 ;;
        esac
        if ((ok == 1)); then
            SDP_TEMP_PKGS+=("$cand")
            hash -r 2>/dev/null || true
            return 0
        fi
    done
    return 1
}

_snapshot_installed_pkgs() {
    local mgr="$1"
    case "$mgr" in
        apt)            dpkg-query -W -f='${Package}\n' 2>/dev/null | LC_ALL=C sort -u ;;
        dnf|yum|zypper) rpm -qa --qf '%{NAME}\n' 2>/dev/null | LC_ALL=C sort -u ;;
        apk)            apk info 2>/dev/null | LC_ALL=C sort -u ;;
        pacman)         pacman -Qq 2>/dev/null | LC_ALL=C sort -u ;;
    esac
}

rollback_ephemeral_packages() {
    ((${#SDP_TEMP_PKGS[@]} > 0)) || return 0
    [[ -n "$SDP_PKG_MGR" ]] || return 0
    local sudo_cmd=""
    if [[ $(id -u) -ne 0 ]]; then
        sudo -n true 2>/dev/null || return 0
        sudo_cmd="sudo"
    fi
    local -a rm_pkgs=()
    if [[ -n "$SDP_PRE_PKGS" ]]; then
        local cur_pkgs
        cur_pkgs=$(_snapshot_installed_pkgs "$SDP_PKG_MGR")
        if [[ -n "$cur_pkgs" ]]; then
            mapfile -t rm_pkgs < <(LC_ALL=C comm -13 <(printf '%s\n' "$SDP_PRE_PKGS") <(printf '%s\n' "$cur_pkgs") 2>/dev/null || true)
        fi
    fi
    ((${#rm_pkgs[@]} == 0)) && rm_pkgs=("${SDP_TEMP_PKGS[@]}")

    case "$SDP_PKG_MGR" in
        apt)
            DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get purge -y -qq --auto-remove \
                -o APT::AutoRemove::SuggestsImportant=false \
                -o APT::AutoRemove::RecommendsImportant=false \
                "${rm_pkgs[@]}" >/dev/null 2>&1 || true
            $sudo_cmd apt-get clean >/dev/null 2>&1 || true
            if [[ $APT_LISTS_WAS_EMPTY -eq 1 && -d /var/lib/apt/lists ]]; then
                find /var/lib/apt/lists -maxdepth 1 -type f -delete >/dev/null 2>&1 || true
            fi ;;
        dnf)
            $sudo_cmd dnf remove -y -q "${rm_pkgs[@]}" >/dev/null 2>&1 || true ;;
        yum)
            $sudo_cmd yum remove -y -q "${rm_pkgs[@]}" >/dev/null 2>&1 || true ;;
        apk)
            $sudo_cmd apk del -q "${rm_pkgs[@]}" >/dev/null 2>&1 || true ;;
        pacman)
            $sudo_cmd pacman -Rns --noconfirm "${rm_pkgs[@]}" >/dev/null 2>&1 || true ;;
        zypper)
            $sudo_cmd zypper --non-interactive rm -u "${rm_pkgs[@]}" >/dev/null 2>&1 || true ;;
    esac
    SDP_TEMP_PKGS=()
    SDP_PRE_PKGS=""
}

ensure_dependencies() {
    # Step 1: Zero-host-pollution ephemeral runtime bootstrap into $BIN_ROOT
    bootstrap_ephemeral_ca_bundle || true
    command -v curl >/dev/null 2>&1 || resolve_ephemeral_curl_bin || true
    command -v jq >/dev/null 2>&1   || resolve_ephemeral_jq_bin || true
    if [[ $RUN_MOD_IP -eq 1 ]]; then
        command -v dig >/dev/null 2>&1 || install_ephemeral_dig_shim || true
    fi

    [[ $MODE_NO_DEP -eq 1 && $MODE_YES_DEP -eq 0 ]] && return 0

    local need_curl=0 need_jq=0 need_tar=0 need_gzip=0 need_ca=0 need_dig=0 need_ping=0
    command -v curl >/dev/null 2>&1 || need_curl=1
    command -v jq >/dev/null 2>&1   || need_jq=1
    command -v tar >/dev/null 2>&1  || need_tar=1
    command -v gzip >/dev/null 2>&1 || need_gzip=1
    [[ -z "$SDP_CA_BUNDLE" ]]       && need_ca=1
    if [[ $RUN_MOD_IP -eq 1 ]] && ! command -v dig >/dev/null 2>&1; then
        need_dig=1
    fi
    if [[ $RUN_MOD_NET -eq 1 ]] && ! command -v ping >/dev/null 2>&1; then
        need_ping=1
    fi

    if ((need_curl + need_jq + need_tar + need_gzip + need_ca + need_dig + need_ping == 0)); then
        return 0
    fi

    # Step 2: If non-root without passwordless sudo, proceed with native fallbacks as long as curl & jq are ready
    local can_pkg=0 sudo_cmd=""
    if [[ $(id -u) -eq 0 ]]; then
        can_pkg=1
    elif sudo -n true 2>/dev/null; then
        can_pkg=1
        sudo_cmd="sudo"
    fi
    if ((can_pkg == 0)); then
        if ! command -v curl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
            echo -e "${Font_Red}${Font_B}${L[err_dep]}${Font_Suffix}" >&2
            exit 3
        fi
        return 0
    fi

    # Detect active package manager directly (works on custom/derivative OS IDs)
    local mgr=""
    if command -v apt-get >/dev/null 2>&1; then
        mgr="apt"
    elif command -v dnf >/dev/null 2>&1; then
        mgr="dnf"
    elif command -v yum >/dev/null 2>&1; then
        mgr="yum"
    elif command -v apk >/dev/null 2>&1; then
        mgr="apk"
    elif command -v pacman >/dev/null 2>&1; then
        mgr="pacman"
    elif command -v zypper >/dev/null 2>&1; then
        mgr="zypper"
    fi

    if [[ -n "$mgr" ]]; then
        SDP_PKG_MGR="$mgr"
        SDP_PRE_PKGS=$(_snapshot_installed_pkgs "$mgr")
        if [[ "$mgr" == "apt" ]]; then
            local existing_lists=0
            if [[ -d /var/lib/apt/lists ]]; then
                existing_lists=$(find /var/lib/apt/lists -maxdepth 1 -type f 2>/dev/null | wc -l | tr -d ' ')
            fi
            ((existing_lists == 0)) && APT_LISTS_WAS_EMPTY=1
            DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get update -qq >/dev/null 2>&1 || true
        elif [[ "$mgr" == "pacman" ]]; then
            $sudo_cmd pacman -Sy --noconfirm >/dev/null 2>&1 || true
        fi

        local pkg_curl="curl" pkg_jq="jq" pkg_tar="tar" pkg_gzip="gzip" pkg_ca="ca-certificates"
        ((need_ca))   && _install_tracked_pkg_any "$mgr" "$sudo_cmd" "$pkg_ca" || true
        ((need_curl)) && _install_tracked_pkg_any "$mgr" "$sudo_cmd" "$pkg_curl" || true
        ((need_jq))   && _install_tracked_pkg_any "$mgr" "$sudo_cmd" "$pkg_jq" || true
        ((need_tar))  && _install_tracked_pkg_any "$mgr" "$sudo_cmd" "$pkg_tar" || true
        ((need_gzip)) && _install_tracked_pkg_any "$mgr" "$sudo_cmd" "$pkg_gzip" || true
        if ((need_dig)); then
            case "$mgr" in
                apt)            _install_tracked_pkg_any "$mgr" "$sudo_cmd" "bind9-dnsutils" "dnsutils" || true ;;
                dnf|yum|zypper) _install_tracked_pkg_any "$mgr" "$sudo_cmd" "bind-utils" || true ;;
                apk)            _install_tracked_pkg_any "$mgr" "$sudo_cmd" "bind-tools" || true ;;
                pacman)         _install_tracked_pkg_any "$mgr" "$sudo_cmd" "bind" || true ;;
            esac
        fi
        if ((need_ping)); then
            case "$mgr" in
                apt)            _install_tracked_pkg_any "$mgr" "$sudo_cmd" "iputils-ping" "inetutils-ping" || true ;;
                dnf|yum|apk|pacman|zypper) _install_tracked_pkg_any "$mgr" "$sudo_cmd" "iputils" || true ;;
            esac
        fi

        # Retry ephemeral static jq/ca bootstrap in case curl was just installed above
        bootstrap_ephemeral_ca_bundle || true
        command -v jq >/dev/null 2>&1 || resolve_ephemeral_jq_bin || true
    elif [[ "$(uname)" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
        local pkg_c="curl" pkg_j="jq"
        ((need_curl)) && { brew install "$pkg_c" >/dev/null 2>&1 || true; }
        ((need_jq))   && { brew install "$pkg_j" >/dev/null 2>&1 || true; }
        ((need_tar))  && { brew install gnu-tar >/dev/null 2>&1 || true; }
    fi

    if ! command -v curl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
        echo -e "${Font_Red}${Font_B}${L[err_dep]}${Font_Suffix}" >&2
        exit 3
    fi
}

# ==============================================================================
# Zero-Dependency ANSI-to-SVG Renderer & Multi-Host Lossless PNG Uploader
# ==============================================================================
render_report_svg() {
    local win_title="$1" out_svg="$2"
    LC_ALL=C awk -v TITLE="$win_title" '
    BEGIN {
        for (i = 1; i < 256; i++) {
            ord[sprintf("%c", i)] = i
        }
        CELL_W = 8.4
        ROW_H = 22
        PAD_X = 24
        PAD_TOP = 50
        PAD_BOT = 20
        OUTER_M = 12
        MAX_COLS = 72
        HLINE_CH = sprintf("%c%c%c", 226, 148, 128)
        FF = "ui-monospace, JetBrains Mono, Fira Code, Cascadia Mono, SF Mono, Menlo, Consolas, Liberation Mono, PingFang SC, Hiragino Sans GB, Microsoft YaHei, Noto Sans CJK SC, monospace"
        n_lines = 0
        clip_id = 0
    }
    function xml_esc(s,   r) {
        r = s
        gsub(/&/, "\\&amp;", r)
        gsub(/</, "\\&lt;", r)
        gsub(/>/, "\\&gt;", r)
        gsub(/"/, "\\&quot;", r)
        return r
    }
    function char_step(s, idx, slen,   b1, b2, b3) {
        b1 = ord[substr(s, idx, 1)] + 0
        if (b1 < 32 || b1 == 127) { STEP_LEN = 1; STEP_W = (b1 == 9 ? 1 : 0); return }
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
    function line_cols(s,   slen, idx, col, b1, j, ch) {
        slen = length(s)
        idx = 1; col = 0
        while (idx <= slen) {
            b1 = ord[substr(s, idx, 1)] + 0
            if (b1 == 27 && substr(s, idx + 1, 1) == "[") {
                j = idx + 2
                while (j <= slen) {
                    ch = substr(s, j, 1)
                    if ((ch >= "0" && ch <= "9") || ch == ";") j++
                    else break
                }
                idx = j + 1
                continue
            }
            char_step(s, idx, slen)
            col += STEP_W
            idx += STEP_LEN
        }
        return col
    }
    {
        line = $0
        gsub(/\r$/, "", line)
        lines[++n_lines] = line
    }
    END {
        while (n_lines > 0 && lines[n_lines] ~ /^[[:space:]]*$/) {
            n_lines--
        }
        eff_cols = MAX_COLS
        for (ln = 1; ln <= n_lines; ln++) {
            lc = line_cols(lines[ln])
            if (lc > eff_cols) eff_cols = lc
        }
        card_w = int(PAD_X * 2 + eff_cols * CELL_W + 0.5)
        card_h = PAD_TOP + n_lines * ROW_H + PAD_BOT
        svg_w = card_w + OUTER_M * 2
        svg_h = card_h + OUTER_M * 2

        printf "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">\n", svg_w, svg_h, svg_w, svg_h
        printf "<rect width=\"%d\" height=\"%d\" fill=\"#0b0f19\"/>\n", svg_w, svg_h
        printf "<rect x=\"%d\" y=\"%d\" width=\"%d\" height=\"%d\" rx=\"10\" ry=\"10\" fill=\"#111827\" stroke=\"#1f2937\" stroke-width=\"1\"/>\n", OUTER_M, OUTER_M, card_w, card_h
        printf "<path d=\"M %d %d Q %d %d %d %d L %d %d Q %d %d %d %d L %d %d L %d %d Z\" fill=\"#182235\"/>\n", \
            OUTER_M, OUTER_M + 10, OUTER_M, OUTER_M, OUTER_M + 10, OUTER_M, \
            OUTER_M + card_w - 10, OUTER_M, OUTER_M + card_w, OUTER_M, OUTER_M + card_w, OUTER_M + 10, \
            OUTER_M + card_w, OUTER_M + 34, OUTER_M, OUTER_M + 34
        printf "<line x1=\"%d\" y1=\"%d\" x2=\"%d\" y2=\"%d\" stroke=\"#1f2937\" stroke-width=\"1\"/>\n", OUTER_M, OUTER_M + 34, OUTER_M + card_w, OUTER_M + 34
        printf "<circle cx=\"%d\" cy=\"%d\" r=\"5.5\" fill=\"#ff5f56\"/>\n", OUTER_M + 20, OUTER_M + 17
        printf "<circle cx=\"%d\" cy=\"%d\" r=\"5.5\" fill=\"#ffbd2e\"/>\n", OUTER_M + 38, OUTER_M + 17
        printf "<circle cx=\"%d\" cy=\"%d\" r=\"5.5\" fill=\"#27c93f\"/>\n", OUTER_M + 56, OUTER_M + 17
        if (TITLE != "") {
            printf "<text x=\"%.1f\" y=\"%d\" font-family=\"%s\" font-size=\"12\" fill=\"#94a3b8\" text-anchor=\"middle\">%s</text>\n", \
                OUTER_M + card_w / 2.0, OUTER_M + 21, FF, xml_esc(TITLE)
        }

        base_x = OUTER_M + PAD_X
        hdr_end = 0
        if (n_lines >= 4 && lines[1] ~ /^#+$/) {
            for (hln = 2; hln <= 8 && hln <= n_lines; hln++) {
                if (lines[hln] ~ /^#+$/) { hdr_end = hln; break }
            }
        }
        if (hdr_end > 2) {
            hy = OUTER_M + PAD_TOP + 12.0
            hh = (hdr_end - 1) * ROW_H - 1.5
            printf "<rect x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"%.1f\" rx=\"7\" ry=\"7\" fill=\"#162033\" stroke=\"#26354d\" stroke-width=\"1\"/>\n", \
                base_x - 8.0, hy, eff_cols * CELL_W + 16.0, hh
        }

        for (ln = 1; ln <= n_lines; ln++) {
            if (hdr_end > 2 && (ln == 1 || ln == hdr_end)) continue
            s = lines[ln]
            row_y = OUTER_M + PAD_TOP + (ln - 1) * ROW_H
            if (s ~ /^=+$/) {
                printf "<line x1=\"%.1f\" y1=\"%.1f\" x2=\"%.1f\" y2=\"%.1f\" stroke=\"#26354d\" stroke-width=\"1.2\"/>\n", \
                    base_x, row_y + 10.5, base_x + eff_cols * CELL_W, row_y + 10.5
                continue
            }
            slen = length(s)
            n_ch = 0
            col = 0
            fg = ""; bg = ""; bold = 0; dim = 0; italic = 0

            idx = 1
            while (idx <= slen) {
                b1 = ord[substr(s, idx, 1)]
                if (b1 == 27 && substr(s, idx + 1, 1) == "[") {
                    j = idx + 2
                    seq = ""
                    while (j <= slen) {
                        ch = substr(s, j, 1)
                        if ((ch >= "0" && ch <= "9") || ch == ";") {
                            seq = seq ch
                            j++
                        } else {
                            break
                        }
                    }
                    end_c = (j <= slen ? substr(s, j, 1) : "")
                    if (end_c == "m") {
                        if (seq == "" || seq == "0") {
                            fg = ""; bg = ""; bold = 0; dim = 0; italic = 0
                        } else {
                            np = split(seq, parts, ";")
                            for (p = 1; p <= np; p++) {
                                code = parts[p] + 0
                                if (code == 0) { fg = ""; bg = ""; bold = 0; dim = 0; italic = 0 }
                                else if (code == 1) bold = 1
                                else if (code == 2) dim = 1
                                else if (code == 3) italic = 1
                                else if (code == 31) fg = "#f87171"
                                else if (code == 32) fg = "#34d399"
                                else if (code == 33) fg = "#fbbf24"
                                else if (code == 34) fg = "#60a5fa"
                                else if (code == 35) fg = "#c084fc"
                                else if (code == 36) fg = "#38bdf8"
                                else if (code == 37) fg = "#f8fafc"
                                else if (code == 41) bg = "#dc2626"
                                else if (code == 42) bg = "#059669"
                                else if (code == 43) bg = "#d97706"
                                else if (code == 44) bg = "#2563eb"
                                else if (code == 45) bg = "#7c3aed"
                                else if (code == 46) bg = "#0284c7"
                            }
                        }
                    }
                    idx = j + 1
                    continue
                }

                char_step(s, idx, slen)
                blen = STEP_LEN
                cw = STEP_W

                n_ch++
                c_ch[n_ch] = substr(s, idx, blen)
                c_col[n_ch] = col
                c_w[n_ch] = cw
                c_fg[n_ch] = fg
                c_bg[n_ch] = bg
                c_b[n_ch] = bold
                c_d[n_ch] = dim
                c_i[n_ch] = italic
                col += cw
                idx += blen
            }

            row_y = OUTER_M + PAD_TOP + (ln - 1) * ROW_H
            text_y = row_y + 15.5

            if (hdr_end > 2 && ln > 1 && ln < hdr_end) {
                h1 = 1
                while (h1 <= n_ch && c_ch[h1] == " ") h1++
                h2 = n_ch
                while (h2 >= h1 && c_ch[h2] == " ") h2--
                if (h1 <= h2) {
                    printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\" text-anchor=\"middle\" xml:space=\"preserve\">", \
                        OUTER_M + card_w / 2.0, text_y, FF
                    hk = h1
                    while (hk <= h2) {
                        hfg = (c_fg[hk] != "" ? c_fg[hk] : "#e2e8f0")
                        hb = c_b[hk]
                        htok = ""
                        while (hk <= h2 && (c_fg[hk] != "" ? c_fg[hk] : "#e2e8f0") == hfg && c_b[hk] == hb) {
                            htok = htok c_ch[hk]
                            hk++
                        }
                        hw_attr = (hb ? " font-weight=\"700\"" : "")
                        printf "<tspan fill=\"%s\"%s>%s</tspan>", hfg, hw_attr, xml_esc(htok)
                    }
                    printf "</text>\n"
                }
                continue
            }

            k = 1
            while (k <= n_ch) {
                if (c_bg[k] == "") { k++; continue }
                sa = k
                n_segs = 0
                while (k <= n_ch && c_bg[k] != "") {
                    cur_bg = c_bg[k]
                    n_segs++
                    seg_a[n_segs] = k
                    seg_bg[n_segs] = cur_bg
                    while (k <= n_ch && c_bg[k] == cur_bg) k++
                    seg_b[n_segs] = k - 1
                }
                sb = k - 1
                is_bar = (n_segs > 1 || c_ch[sb] == "|")

                if (is_bar) {
                    bar_x = base_x + c_col[sa] * CELL_W
                    bar_w = (c_col[sb] + c_w[sb] - c_col[sa]) * CELL_W
                    if (n_segs == 1) {
                        printf "<rect x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"17\" rx=\"3.0\" ry=\"3.0\" fill=\"%s\"/>\n", \
                            bar_x, row_y + 2.5, bar_w, seg_bg[1]
                    } else {
                        clip_id++
                        printf "<clipPath id=\"bclip%d\"><rect x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"17\" rx=\"3.0\" ry=\"3.0\"/></clipPath>\n", \
                            clip_id, bar_x, row_y + 2.5, bar_w
                        printf "<g clip-path=\"url(#bclip%d)\">\n", clip_id
                        for (sg = 1; sg <= n_segs; sg++) {
                            rx_x = base_x + c_col[seg_a[sg]] * CELL_W
                            rx_w = (c_col[seg_b[sg]] + c_w[seg_b[sg]] - c_col[seg_a[sg]]) * CELL_W
                            if (sg < n_segs) rx_w += 0.4
                            printf "<rect x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"17\" fill=\"%s\"/>\n", \
                                rx_x, row_y + 2.5, rx_w, seg_bg[sg]
                        }
                        printf "</g>\n"
                    }
                    t = sa
                    while (t <= sb) {
                        if (c_ch[t] == " ") { t++; continue }
                        ts = t
                        tok = ""
                        while (t <= sb && c_ch[t] != " ") {
                            tok = tok c_ch[t]
                            t++
                        }
                        te = t - 1
                        tfg = (c_fg[ts] != "" ? c_fg[ts] : "#f8fafc")
                        w_attr = (c_b[ts] ? " font-weight=\"700\"" : "")
                        i_attr = (c_i[ts] ? " font-style=\"italic\"" : "")
                        if (c_ch[te] == "|") {
                            tx = base_x + (c_col[te] + c_w[te]) * CELL_W - 1.0
                            anc = " text-anchor=\"end\""
                        } else if (ts == sa) {
                            tx = base_x + c_col[ts] * CELL_W + 2.0
                            anc = ""
                        } else if (te == sb) {
                            tx = base_x + (c_col[te] + c_w[te]) * CELL_W - 2.0
                            anc = " text-anchor=\"end\""
                        } else {
                            tx = base_x + (c_col[ts] + c_col[te] + c_w[te]) / 2.0 * CELL_W
                            anc = " text-anchor=\"middle\""
                        }
                        printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\"%s%s fill=\"%s\"%s>%s</text>\n", \
                            tx, text_y, FF, w_attr, i_attr, tfg, anc, xml_esc(tok)
                    }
                } else {
                    rx_x = base_x + c_col[sa] * CELL_W
                    rx_w = (c_col[sb] + c_w[sb] - c_col[sa]) * CELL_W
                    printf "<rect x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"17\" rx=\"3.5\" ry=\"3.5\" fill=\"%s\"/>\n", \
                        rx_x, row_y + 2.5, rx_w, seg_bg[1]
                    t1 = sa
                    while (t1 <= sb && c_ch[t1] == " ") t1++
                    t2 = sb
                    while (t2 >= t1 && c_ch[t2] == " ") t2--
                    if (t1 <= t2) {
                        tok = ""
                        for (t = t1; t <= t2; t++) tok = tok c_ch[t]
                        tfg = (c_fg[t1] != "" ? c_fg[t1] : "#f8fafc")
                        i_attr = (c_i[t1] ? " font-style=\"italic\"" : "")
                        printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\" font-weight=\"700\"%s fill=\"%s\" text-anchor=\"middle\">%s</text>\n", \
                            rx_x + rx_w / 2.0, text_y, FF, i_attr, tfg, xml_esc(tok)
                    }
                }
            }

            first_ic = 0
            for (q = 1; q <= n_ch; q++) {
                if (c_bg[q] == "" && c_i[q] == 1) { first_ic = q; break }
            }
            if (first_ic > 0) {
                ic_col = c_col[first_ic]
                ic_fg = (c_fg[first_ic] != "" ? c_fg[first_ic] : "#38bdf8")
                if (ic_col == 9 || ic_col == 11) {
                    stride = (ic_col == 9 ? 9 : 10)
                    cw_box = (ic_col == 9 ? 8 : 10)
                    max_m = (ic_col == 9 ? 6 : 5)
                    for (m = 0; m <= max_m; m++) {
                        cs = ic_col + stride * m
                        ce = cs + cw_box
                        q1 = 0; q2 = 0
                        for (q = first_ic; q <= n_ch; q++) {
                            if (c_bg[q] == "" && c_i[q] == 1 && c_col[q] >= cs && c_col[q] < ce && c_ch[q] != " ") {
                                if (q1 == 0) q1 = q
                                q2 = q
                            }
                        }
                        if (q1 > 0) {
                            tok = ""
                            for (q = q1; q <= q2; q++) tok = tok c_ch[q]
                            printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\" font-style=\"italic\" fill=\"%s\" text-anchor=\"middle\">%s</text>\n", \
                                base_x + (cs + cw_box / 2.0) * CELL_W, text_y, FF, ic_fg, xml_esc(tok)
                        }
                    }
                } else {
                    q = first_ic
                    while (q <= n_ch) {
                        if (c_bg[q] != "" || c_i[q] == 0 || c_ch[q] == " ") { q++; continue }
                        qs = q; tok = ""
                        while (q <= n_ch && c_bg[q] == "" && c_i[q] == 1 && c_ch[q] != " ") {
                            tok = tok c_ch[q]; q++
                        }
                        qe = q - 1
                        printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\" font-style=\"italic\" fill=\"%s\" text-anchor=\"middle\">%s</text>\n", \
                            base_x + (c_col[qs] + c_col[qe] + c_w[qe]) / 2.0 * CELL_W, text_y, FF, ic_fg, xml_esc(tok)
                    }
                }
            }

            k = 1
            while (k <= n_ch) {
                if (c_bg[k] != "" || c_i[k] != 0 || c_ch[k] == " ") { k++; continue }
                ts = k
                orig_fg = c_fg[k]
                tb = c_b[k]; td = c_d[k]
                tok = ""
                te = k
                while (k <= n_ch && c_bg[k] == "" && c_i[k] == 0 && c_fg[k] == orig_fg && c_b[k] == tb && c_d[k] == td) {
                    if (c_ch[k] == " ") {
                        if (k + 1 <= n_ch && c_ch[k + 1] != " " && c_bg[k + 1] == "" && c_i[k + 1] == 0 && c_fg[k + 1] == orig_fg && c_b[k + 1] == tb && c_d[k + 1] == td) {
                            tok = tok " "
                            k++
                            continue
                        } else {
                            break
                        }
                    }
                    tok = tok c_ch[k]
                    te = k
                    k++
                }
                sc = c_col[ts]
                ec = c_col[te] + c_w[te]
                tmp_hl = tok
                gsub(HLINE_CH, "", tmp_hl)
                if (length(tok) >= 6 && tmp_hl == "") {
                    lx1 = base_x + sc * CELL_W + (sc > 9 ? -10.0 : 2.0)
                    printf "<line x1=\"%.1f\" y1=\"%.1f\" x2=\"%.1f\" y2=\"%.1f\" stroke=\"%s\" stroke-width=\"1.2\"/>\n", \
                        lx1, row_y + 10.5, base_x + ec * CELL_W, row_y + 10.5, (sc == 9 ? "#1f2937" : "#28374e")
                    continue
                }
                if (tok ~ /^#+$/ || tok ~ /^=+$/) {
                    tfg = "#475569"
                } else if (td) {
                    tfg = "#64748b"
                } else if (orig_fg != "") {
                    tfg = orig_fg
                } else {
                    tfg = "#e2e8f0"
                }
                w_attr = (tb ? " font-weight=\"700\"" : "")
                is_cell_tok = (tok == "是" || tok == "否" || tok == "无" || tok == "Yes" || tok == "No" || tok == "N/A" || tok == "-" ||
                               (tok ~ /^\[[A-Z0-9]{2,3}\]$/ && ts >= 3 && c_ch[ts - 1] == " " && c_ch[ts - 2] == " "))
                if (is_cell_tok) {
                    tx = base_x + (sc + ec) / 2.0 * CELL_W
                    anc = " text-anchor=\"middle\""
                } else {
                    tx = base_x + sc * CELL_W
                    anc = ""
                }
                printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\"%s fill=\"%s\"%s>%s</text>\n", \
                    tx, text_y, FF, w_attr, tfg, anc, xml_esc(tok)
            }
        }
        printf "</svg>\n"
    }' >"$out_svg"
}

upload_report_image() {
    local svg_path="$1"
    [[ -s "$svg_path" ]] || { rm -f "$svg_path"; return 0; }

    local png_path="${svg_path%.svg}.png"
    local pv_api="https://api.pixelvault.dev/v1/images"
    local fi_api="https://freeimage.host/api/1/upload?key=6d207e02198a847aa98d0a2a901485a5"
    local bee_api="https://beeimg.com/api/upload/file/json/"
    local pomf_api="https://pomf2.lain.la/upload.php"
    local -a net_args=()
    if [[ -n "$RAW_PROXY" ]]; then
        [[ -n "$USE_NIC" ]] && net_args+=(--interface "$USE_NIC")
        net_args+=(-x "$PROXY_REMOTE")
    elif [[ -n "$USE_NIC" ]]; then
        net_args=(--noproxy '*' --interface "$USE_NIC")
    fi

    _img_curl() {
        local out=""
        if ((${#net_args[@]} > 0)); then
            out=$(curl -q -A "$UA_CHROME" "${net_args[@]}" "$@" 2>/dev/null || true)
        fi
        if [[ -z "$out" ]]; then
            out=$(curl -q -A "$UA_CHROME" "$@" 2>/dev/null || true)
        fi
        printf '%s' "$out"
    }

    local pv_resp pv_id="" pv_url="" pv_del=""
    pv_resp=$(_img_curl -fsS --max-time 18 -F "file=@${svg_path};type=image/svg+xml" "$pv_api")
    if [[ -n "$pv_resp" ]]; then
        pv_id=$(jq -r '.data.id // empty' <<<"$pv_resp" 2>/dev/null || true)
        pv_url=$(jq -r '.data.url // empty' <<<"$pv_resp" 2>/dev/null || true)
        pv_del=$(jq -r '.data.delete_token // empty' <<<"$pv_resp" 2>/dev/null || true)
    fi

    local png_ok=0
    if [[ "$pv_url" =~ ^https://[^[:space:]]+$ ]]; then
        local enc_url wsrv_url png_hdr=""
        enc_url=$(jq -rn --arg u "$pv_url" '$u|@uri' 2>/dev/null || true)
        wsrv_url="https://wsrv.nl/?url=${enc_url}&output=png"
        if ((${#net_args[@]} > 0)); then
            curl -q -A "$UA_CHROME" "${net_args[@]}" -fsS --max-time 22 "$wsrv_url" -o "$png_path" 2>/dev/null || true
        fi
        if [[ ! -s "$png_path" ]]; then
            curl -q -A "$UA_CHROME" -fsS --max-time 22 "$wsrv_url" -o "$png_path" 2>/dev/null || true
        fi
        if [[ -s "$png_path" ]]; then
            png_hdr=$(od -An -N4 -tx1 "$png_path" 2>/dev/null | tr -d ' \n' || true)
            [[ "$png_hdr" == "89504e47" ]] && png_ok=1
        fi
    fi

    local img_url=""
    if [[ $png_ok -eq 1 ]]; then
        local resp cand=""
        resp=$(_img_curl -fsS --max-time 22 -F "source=@${png_path};type=image/png" "$fi_api")
        if [[ -n "$resp" ]]; then
            cand=$(jq -r 'if .status_code == 200 then (.image.url // empty) else empty end' <<<"$resp" 2>/dev/null || true)
            [[ "$cand" =~ ^https://[^[:space:]]+$ ]] && img_url="$cand"
        fi

        if [[ -z "$img_url" ]]; then
            resp=$(_img_curl -fsS --max-time 22 -F "file=@${png_path};type=image/png" "$bee_api")
            if [[ -n "$resp" ]]; then
                cand=$(jq -r '.files.url // empty' <<<"$resp" 2>/dev/null || true)
                [[ "$cand" == //* ]] && cand="https:${cand}"
                [[ "$cand" =~ ^https://[^[:space:]]+$ ]] && img_url="$cand"
            fi
        fi

        if [[ -z "$img_url" ]]; then
            resp=$(_img_curl -fsS --max-time 22 -F "files[]=@${png_path};type=image/png" "$pomf_api")
            if [[ -n "$resp" ]]; then
                cand=$(jq -r 'if .success == true then (.files[0].url // empty) else empty end' <<<"$resp" 2>/dev/null || true)
                [[ "$cand" =~ ^https://[^[:space:]]+$ ]] && img_url="$cand"
            fi
        fi
    fi

    if [[ "$img_url" =~ ^https://[^[:space:]]+$ ]]; then
        if [[ -n "$pv_id" && -n "$pv_del" ]]; then
            curl -q -A "$UA_CHROME" -fsS --max-time 8 -X DELETE -H "Authorization: Bearer ${pv_del}" \
                "${pv_api}/${pv_id}" >/dev/null 2>&1 || true
        fi
    elif [[ "$pv_url" =~ ^https://[^[:space:]]+$ ]]; then
        img_url="$pv_url"
    fi

    rm -f "$svg_path" "$png_path"
    if [[ "$img_url" =~ ^https://[^[:space:]]+$ ]]; then
        printf '%s' "$img_url"
    fi
}

# ==============================================================================
# Trusted Cloud Markdown Paste Uploader & OSC 52 SSH Clipboard Engine
# Failover chain: pastes.dev (lucko/Cloudflare) -> dpaste.org (365d) -> paste.rs
# Optional: GitHub Secret Gist (--gist + GITHUB_TOKEN)
# ==============================================================================
upload_markdown_paste() {
    local md_file="$1"
    [[ -s "$md_file" ]] || return 0

    local -a net_args=()
    if [[ -n "$RAW_PROXY" ]]; then
        [[ -n "$USE_NIC" ]] && net_args+=(--interface "$USE_NIC")
        net_args+=(-x "$PROXY_REMOTE")
    elif [[ -n "$USE_NIC" ]]; then
        net_args=(--noproxy '*' --interface "$USE_NIC")
    fi

    _paste_curl() {
        local ua="$1"; shift
        local out=""
        if ((${#net_args[@]} > 0)); then
            out=$(curl -q -A "$ua" "${net_args[@]}" "$@" 2>/dev/null || true)
        fi
        if [[ -z "$out" ]]; then
            out=$(curl -q -A "$ua" "$@" 2>/dev/null || true)
        fi
        printf '%s' "$out"
    }

    # 1. Primary: pastes.dev (VS Code Monaco dark UI + 1-click Copy + Raw endpoint)
    local resp key=""
    resp=$(_paste_curl "$UA_PASTE" -fsS --max-time 15 -X POST \
        -H "Content-Type: text/markdown; charset=utf-8" \
        --data-binary "@${md_file}" "https://api.pastes.dev/post")
    if [[ -n "$resp" ]]; then
        key=$(jq -r '.key // empty' <<<"$resp" 2>/dev/null || true)
        if [[ "$key" =~ ^[A-Za-z0-9_-]{4,64}$ ]]; then
            PASTE_PROVIDER="pastes.dev"
            PASTE_VIEW_URL="https://pastes.dev/${key}"
            PASTE_RAW_URL="https://api.pastes.dev/${key}"
        fi
    fi

    # 2. Failover 1: dpaste.org (365-day retention, Markdown syntax highlighting + 1-click copy)
    if [[ -z "$PASTE_VIEW_URL" ]]; then
        resp=$(_paste_curl "$UA_CHROME" -fsS --max-time 15 \
            -F "format=url" \
            -F "syntax=markdown" \
            -F "expiry_days=365" \
            -F "content=<${md_file}" \
            "https://dpaste.org/api/")
        resp=$(printf '%s' "$resp" | tr -d '[:space:]"')
        if [[ "$resp" =~ ^https://dpaste\.org/[A-Za-z0-9]+$ ]]; then
            PASTE_PROVIDER="dpaste.org"
            PASTE_VIEW_URL="$resp"
            PASTE_RAW_URL="${resp}/raw"
        fi
    fi

    # 3. Failover 2: paste.rs (Rust community minimalist pastebin, .md renders HTML)
    if [[ -z "$PASTE_VIEW_URL" ]]; then
        resp=$(_paste_curl "$UA_CHROME" -fsS --max-time 15 \
            --data-binary "@${md_file}" "https://paste.rs/")
        resp=$(printf '%s' "$resp" | tr -d '[:space:]')
        if [[ "$resp" =~ ^https://paste\.rs/[A-Za-z0-9_-]+$ ]]; then
            PASTE_PROVIDER="paste.rs"
            PASTE_VIEW_URL="${resp}.md"
            PASTE_RAW_URL="$resp"
        fi
    fi

    # 4. Optional GitHub Secret Gist (--gist with GITHUB_TOKEN)
    if [[ $UPLOAD_GIST -eq 1 && -n "${GITHUB_TOKEN:-}" ]]; then
        local gist_payload gist_resp
        gist_payload=$(jq -Rs '{
            description: "Server DeepProbe Benchmark Report",
            public: false,
            files: { "ServerDeepProbe-Report.md": { content: . } }
        }' <"$md_file" 2>/dev/null || true)
        if [[ -n "$gist_payload" ]]; then
            gist_resp=$(_paste_curl "$UA_PASTE" -fsS --max-time 15 -X POST \
                -H "Accept: application/vnd.github+json" \
                -H "Authorization: Bearer ${GITHUB_TOKEN}" \
                --data "$gist_payload" "https://api.github.com/gists")
            GIST_URL=$(jq -r '.html_url // empty' <<<"$gist_resp" 2>/dev/null || true)
        fi
    fi
}

# ============================ MODULE: 20_runtime_bins.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Ephemeral Runtime Binary Manager ($BIN_ROOT) & Dual-Track Fallbacks
# Primary mirror: GitHub Repo Release (Stance-git/server-deep-probe @ deps-v1)
# Fallback mirror: Official upstream releases
# Leaves zero files in /usr/bin or /usr/local/bin.
# ==============================================================================

REPO_DEPS_MIRROR_BASE="https://github.com/Stance-git/server-deep-probe/releases/download/deps-v1"
PREFETCH_BINS_PID=""
SDP_CA_BUNDLE=""

init_ephemeral_workspace() {
    local live_avail_kb=0 tmp_fs="" tmp_free_kb=0
    IFS='|' read -r _ live_avail_kb _ _ <<<"$(read_live_mem_kb)"
    if [[ -d /tmp ]]; then
        read -r _ tmp_fs tmp_free_kb _ < <(df -PTk /tmp 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
    fi
    [[ "$tmp_free_kb" =~ ^[0-9]+$ ]] || tmp_free_kb=0

    # On low-RAM hosts (<2 GiB available) where /tmp is tmpfs/ramfs (or /tmp has <1 GiB free),
    # place WORK_ROOT on real disk (/var/tmp or $ORIG_HOME) so ~280 MB of extracted tools never eat physical RAM.
    WORK_ROOT=""
    if [[ "$tmp_fs" =~ ^(tmpfs|ramfs|devtmpfs)$ ]] && (( (live_avail_kb > 0 && live_avail_kb < 2097152) || tmp_free_kb < 1048576 )); then
        local d_cand d_fs d_kb
        for d_cand in "/var/tmp" "${ORIG_HOME:-}"; do
            [[ -n "$d_cand" && -d "$d_cand" && -w "$d_cand" ]] || continue
            read -r _ d_fs d_kb _ < <(df -PTk "$d_cand" 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
            if [[ ! "$d_fs" =~ ^(tmpfs|ramfs|devtmpfs)$ && "$d_kb" =~ ^[0-9]+$ ]] && ((d_kb >= 524288)); then
                WORK_ROOT=$(mktemp -d "${d_cand}/.sdp_work.XXXXXX" 2>/dev/null || true)
                [[ -n "$WORK_ROOT" ]] && break
            fi
        done
    fi
    if [[ -z "$WORK_ROOT" ]]; then
        WORK_ROOT=$(mktemp -d 2>/dev/null || mktemp -d -t sdp.XXXXXX)
    fi

    BIN_ROOT="$WORK_ROOT/bin"
    mkdir -p "$BIN_ROOT" "$WORK_ROOT/home" "$WORK_ROOT/cache" "$WORK_ROOT/config" "$WORK_ROOT/tmp"

    # Guard against hardened workspace mounted with 'noexec': test executing a tiny shell stub
    local probe_exec="$BIN_ROOT/.exec_test"
    printf '#!/bin/sh\nexit 0\n' >"$probe_exec"
    chmod +x "$probe_exec" 2>/dev/null || true
    if ! "$probe_exec" >/dev/null 2>&1; then
        local alt_dir="" cand_base
        for cand_base in "/var/tmp" "/dev/shm" "${ORIG_HOME:-/tmp}" "/tmp"; do
            if [[ -d "$cand_base" && -w "$cand_base" ]]; then
                alt_dir=$(mktemp -d "${cand_base}/.sdp_bin.XXXXXX" 2>/dev/null || true)
                if [[ -n "$alt_dir" ]]; then
                    printf '#!/bin/sh\nexit 0\n' >"$alt_dir/.exec_test"
                    chmod +x "$alt_dir/.exec_test" 2>/dev/null || true
                    if "$alt_dir/.exec_test" >/dev/null 2>&1; then
                        rm -f "$alt_dir/.exec_test"
                        BIN_ROOT="$alt_dir"
                        break
                    fi
                    rm -rf "$alt_dir"
                    alt_dir=""
                fi
            fi
        done
    fi
    rm -f "$probe_exec" 2>/dev/null || true

    # Isolate PATH, temp sockets, XDG caches & OpenSSL RANDFILE strictly inside $WORK_ROOT
    export PATH="$BIN_ROOT:$PATH"
    export TMPDIR="$WORK_ROOT/tmp"
    export XDG_CACHE_HOME="$WORK_ROOT/cache"
    export XDG_CONFIG_HOME="$WORK_ROOT/config"
    export RANDFILE="$WORK_ROOT/.rnd"
}

# Universal bootstrap downloader that works BEFORE curl exists (curl -> wget -> python3)
_bootstrap_raw_fetch() {
    local url="$1" dest="$2" max_t="${3:-45}" allow_insec="${4:-0}"
    rm -f "$dest" 2>/dev/null || true
    if command -v curl >/dev/null 2>&1; then
        local -a c_extra=()
        ((allow_insec == 1)) && c_extra+=(-k)
        if curl -q -A "$UA_CHROME" "${c_extra[@]}" -fsSL --connect-timeout 6 --max-time "$max_t" "$url" -o "$dest" 2>/dev/null && [[ -s "$dest" ]]; then
            return 0
        fi
    fi
    if command -v wget >/dev/null 2>&1; then
        local -a w_extra=()
        ((allow_insec == 1)) && w_extra+=(--no-check-certificate)
        if wget -q "${w_extra[@]}" -U "$UA_CHROME" -T "$max_t" -O "$dest" "$url" 2>/dev/null && [[ -s "$dest" ]] || \
           wget -q -O "$dest" "$url" 2>/dev/null && [[ -s "$dest" ]]; then
            return 0
        fi
    fi
    if command -v python3 >/dev/null 2>&1; then
        if python3 -B - "$url" "$dest" "$max_t" "$UA_CHROME" "$allow_insec" 2>/dev/null <<'PY' && [[ -s "$dest" ]]; then
import ssl, sys, urllib.request
url, dest, t, ua, insec = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], int(sys.argv[5])
ctx = ssl._create_unverified_context() if insec else ssl.create_default_context()
req = urllib.request.Request(url, headers={"User-Agent": ua})
with urllib.request.urlopen(req, timeout=t, context=ctx) as r, open(dest, "wb") as f:
    f.write(r.read())
PY
            return 0
        fi
    fi
    rm -f "$dest" 2>/dev/null || true
    return 1
}

# Ensure a valid TLS CA bundle exists (exports CURL_CA_BUNDLE into $WORK_ROOT/cacert.pem on bare containers lacking ca-certificates)
bootstrap_ephemeral_ca_bundle() {
    local ca_p
    for ca_p in \
        "/etc/ssl/certs/ca-certificates.crt" \
        "/etc/pki/tls/certs/ca-bundle.crt" \
        "/etc/ssl/cert.pem" \
        "/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem" \
        "/etc/ssl/ca-bundle.pem"; do
        if [[ -s "$ca_p" ]]; then
            SDP_CA_BUNDLE="$ca_p"
            return 0
        fi
    done
    local eph_ca="$WORK_ROOT/cacert.pem"
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/cacert.pem" "$eph_ca" 20 1 || \
       _bootstrap_raw_fetch "https://curl.se/ca/cacert.pem" "$eph_ca" 25 1; then
        if grep -q "BEGIN CERTIFICATE" "$eph_ca" 2>/dev/null; then
            SDP_CA_BUNDLE="$eph_ca"
            export CURL_CA_BUNDLE="$eph_ca"
            export SSL_CERT_FILE="$eph_ca"
            return 0
        fi
    fi
    rm -f "$eph_ca" 2>/dev/null || true
    return 1
}

# Bootstrap ephemeral static curl into $BIN_ROOT/curl (zero host package needed if wget or python3 exists)
resolve_ephemeral_curl_bin() {
    command -v curl >/dev/null 2>&1 && return 0
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch mirror_fn="" up_url="" is_txz=0
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)
            mirror_fn="curl_linux_amd64"
            up_url="https://github.com/moparisthebest/static-curl/releases/download/v8.21.0/curl-amd64" ;;
        aarch64)
            mirror_fn="curl_linux_arm64"
            up_url="https://github.com/stunnel/static-curl/releases/download/8.24.0/curl-linux-aarch64-musl-8.24.0.tar.xz"
            is_txz=1 ;;
        *)
            return 1 ;;
    esac
    local bin="$BIN_ROOT/curl" tmp_dl="$BIN_ROOT/.curl_dl.$$"
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/${mirror_fn}" "$tmp_dl" 40 0; then
        chmod +x "$tmp_dl" 2>/dev/null || true
        if "$tmp_dl" --version >/dev/null 2>&1; then
            mv -f "$tmp_dl" "$bin"
            [[ -n "$SDP_CA_BUNDLE" ]] && export CURL_CA_BUNDLE="$SDP_CA_BUNDLE"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    if _bootstrap_raw_fetch "$up_url" "$tmp_dl" 45 0; then
        if ((is_txz == 1)); then
            tar -xJf "$tmp_dl" -C "$BIN_ROOT" "curl" 2>/dev/null || true
            rm -f "$tmp_dl" 2>/dev/null || true
        else
            mv -f "$tmp_dl" "$bin" 2>/dev/null || true
        fi
        chmod +x "$bin" 2>/dev/null || true
        if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
            [[ -n "$SDP_CA_BUNDLE" ]] && export CURL_CA_BUNDLE="$SDP_CA_BUNDLE"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    rm -f "$tmp_dl" "$bin" 2>/dev/null || true
    return 1
}

# Bootstrap ephemeral static jq into $BIN_ROOT/jq (zero host package needed)
resolve_ephemeral_jq_bin() {
    command -v jq >/dev/null 2>&1 && return 0
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch mirror_fn="" up_url=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)
            mirror_fn="jq_linux_amd64"
            up_url="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-amd64" ;;
        aarch64)
            mirror_fn="jq_linux_arm64"
            up_url="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-arm64" ;;
        *)
            return 1 ;;
    esac
    local bin="$BIN_ROOT/jq" tmp_dl="$BIN_ROOT/.jq_dl.$$"
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/${mirror_fn}" "$tmp_dl" 35 0 || \
       _bootstrap_raw_fetch "$up_url" "$tmp_dl" 40 0; then
        chmod +x "$tmp_dl" 2>/dev/null || true
        if "$tmp_dl" --version >/dev/null 2>&1; then
            mv -f "$tmp_dl" "$bin"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    rm -f "$tmp_dl" "$bin" 2>/dev/null || true
    return 1
}

# Pure-Python3 RFC 1035 DNS resolver shim in $BIN_ROOT/dig when dnsutils/bind-utils is absent
install_ephemeral_dig_shim() {
    command -v dig >/dev/null 2>&1 && return 0
    command -v python3 >/dev/null 2>&1 || return 1
    local shim="$BIN_ROOT/dig"
    cat <<'PYEOF' >"$shim"
#!/usr/bin/env python3
import os, random, socket, struct, sys

QTYPES = {"A": 1, "NS": 2, "CNAME": 5, "PTR": 12, "MX": 15, "TXT": 16, "AAAA": 28}

def enc_name(name):
    out = b""
    for lbl in name.strip(".").split("."):
        if not lbl:
            continue
        b = lbl.encode("idna")
        out += struct.pack("!B", len(b)) + b
    return out + b"\x00"

def dec_name(buf, off):
    labels, jumped, orig_end, seen = [], False, off, set()
    while off < len(buf):
        if off in seen:
            break
        seen.add(off)
        ln = buf[off]
        if ln == 0:
            off += 1
            if not jumped:
                orig_end = off
            break
        if (ln & 0xC0) == 0xC0:
            if off + 1 >= len(buf):
                break
            ptr = ((ln & 0x3F) << 8) | buf[off + 1]
            if not jumped:
                orig_end = off + 2
                jumped = True
            off = ptr
        else:
            off += 1
            labels.append(buf[off:off + ln].decode("ascii", "replace"))
            off += ln
            if not jumped:
                orig_end = off
    return (".".join(labels) + "." if labels else "."), orig_end

def get_resolvers(explicit_ns):
    if explicit_ns:
        return [explicit_ns]
    ns = []
    try:
        with open("/etc/resolv.conf", "r", encoding="utf-8", errors="ignore") as f:
            for ln in f:
                ln = ln.split("#", 1)[0].strip()
                if ln.startswith("nameserver"):
                    parts = ln.split()
                    if len(parts) >= 2:
                        ns.append(parts[1])
    except Exception:
        pass
    return ns or ["1.1.1.1", "8.8.8.8"]

def query_once(server, qname, qtype, timeout_s):
    txid = random.randint(1, 65534)
    pkt = struct.pack("!HHHHHH", txid, 0x0100, 1, 0, 0, 0) + enc_name(qname) + struct.pack("!HH", qtype, 1)
    infos = socket.getaddrinfo(server, 53, socket.AF_UNSPEC, socket.SOCK_DGRAM)
    for fam, _, _, _, sockaddr in infos[:2]:
        s = socket.socket(fam, socket.SOCK_DGRAM)
        s.settimeout(timeout_s)
        try:
            s.sendto(pkt, sockaddr)
            resp, _ = s.recvfrom(4096)
            if len(resp) >= 12 and struct.unpack("!H", resp[:2])[0] == txid:
                flags = struct.unpack("!H", resp[2:4])[0]
                if flags & 0x0200:  # TC truncated -> retry over TCP
                    st = socket.socket(fam, socket.SOCK_STREAM)
                    st.settimeout(timeout_s)
                    try:
                        st.connect(sockaddr)
                        st.sendall(struct.pack("!H", len(pkt)) + pkt)
                        rl_b = st.recv(2)
                        if len(rl_b) == 2:
                            need = struct.unpack("!H", rl_b)[0]
                            rbuf = b""
                            while len(rbuf) < need:
                                ch = st.recv(need - len(rbuf))
                                if not ch:
                                    break
                                rbuf += ch
                            if len(rbuf) >= 12:
                                resp = rbuf
                    finally:
                        st.close()
                return resp
        except Exception:
            pass
        finally:
            s.close()
    return None

def main():
    ns, qname, qtype_s, timeout_s, tries = None, None, "A", 2.0, 1
    for arg in sys.argv[1:]:
        if arg.startswith("@"):
            ns = arg[1:]
        elif arg.startswith("+time="):
            try: timeout_s = max(0.5, float(arg.split("=", 1)[1]))
            except Exception: pass
        elif arg.startswith("+tries="):
            try: tries = max(1, int(arg.split("=", 1)[1]))
            except Exception: pass
        elif arg.startswith("+") or arg.startswith("-"):
            continue
        elif arg.upper() in QTYPES:
            qtype_s = arg.upper()
        elif qname is None:
            qname = arg
    if not qname:
        return 0
    qtype = QTYPES.get(qtype_s, 1)
    resp = None
    for srv in get_resolvers(ns):
        for _ in range(tries):
            try:
                resp = query_once(srv, qname, qtype, timeout_s)
            except Exception:
                resp = None
            if resp:
                break
        if resp:
            break
    if not resp or len(resp) < 12:
        return 0
    _, flags, qd, an, _, _ = struct.unpack("!HHHHHH", resp[:12])
    if (flags & 0x000F) != 0 or an == 0:
        return 0
    off = 12
    for _ in range(qd):
        _, off = dec_name(resp, off)
        off += 4
    for _ in range(an):
        if off >= len(resp):
            break
        _, off = dec_name(resp, off)
        if off + 10 > len(resp):
            break
        rtype, _, _, rdlen = struct.unpack("!HHIH", resp[off:off + 10])
        off += 10
        rdata = resp[off:off + rdlen]
        r_off = off
        off += rdlen
        if rtype != qtype:
            continue
        if rtype == 1 and len(rdata) == 4:
            print(socket.inet_ntop(socket.AF_INET, rdata))
        elif rtype == 28 and len(rdata) == 16:
            print(socket.inet_ntop(socket.AF_INET6, rdata))
        elif rtype == 15 and len(rdata) >= 3:
            pref = struct.unpack("!H", rdata[:2])[0]
            mx_h, _ = dec_name(resp, r_off + 2)
            print(f"{pref} {mx_h}")
        elif rtype in (2, 5, 12):
            nm, _ = dec_name(resp, r_off)
            print(nm)
        elif rtype == 16:
            p, parts = 0, []
            while p < len(rdata):
                tl = rdata[p]; p += 1
                parts.append(rdata[p:p + tl].decode("utf-8", "replace"))
                p += tl
            print('"' + "".join(parts) + '"')
    return 0

if __name__ == "__main__":
    sys.exit(main())
PYEOF
    chmod +x "$shim" 2>/dev/null || true
    hash -r 2>/dev/null || true
    command -v dig >/dev/null 2>&1
}

detect_host_arch() {
    local raw_arch bitness
    raw_arch=$(uname -m 2>/dev/null || echo "unknown")
    bitness=$(getconf LONG_BIT 2>/dev/null || echo "64")
    case "$raw_arch" in
        x86_64|amd64)
            if [[ "$bitness" == "32" ]]; then echo "i386"; else echo "x86_64"; fi ;;
        i386|i486|i586|i686)
            echo "i386" ;;
        aarch64|arm64)
            if [[ "$bitness" == "32" ]]; then echo "armv7"; else echo "aarch64"; fi ;;
        armv7*|armv8l|armhf|arm*)
            echo "armv7" ;;
        riscv64)
            echo "riscv64" ;;
        *)
            echo "$raw_arch" ;;
    esac
}

# Download single URL using Chrome UA (no retries on fast-fail mode for instant 404 mirror failover)
_fetch_single_url() {
    local url="$1" dest="$2" max_t="${3:-60}" retries="${4:-2}"
    local tmp_dl="${dest}.dl.${BASHPID:-$$}"
    local ok=0
    local -a r_args=()
    ((retries > 0)) && r_args=(--retry "$retries")

    if [[ -n "$RAW_PROXY" ]]; then
        if curl -q -A "$UA_CHROME" ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" \
            -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    elif [[ -n "$USE_NIC" ]]; then
        if curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" \
            -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    fi
    if [[ $ok -eq 0 ]]; then
        if curl -q -A "$UA_CHROME" -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    fi
    if [[ $ok -eq 1 ]]; then
        mv -f "$tmp_dl" "$dest" 2>/dev/null || cp -f "$tmp_dl" "$dest" 2>/dev/null || true
        rm -f "$tmp_dl" 2>/dev/null || true
        [[ -s "$dest" ]] && return 0
    fi
    rm -f "$tmp_dl" 2>/dev/null || true
    return 1
}

# Download asset trying self-hosted GitHub repo release mirror FIRST, then official upstream fallback
fetch_runtime_asset_mirror() {
    local mirror_name="$1" upstream_url="$2" dest="$3" max_t="${4:-60}"
    if [[ -n "$mirror_name" ]]; then
        if _fetch_single_url "${REPO_DEPS_MIRROR_BASE}/${mirror_name}" "$dest" "$max_t" 0; then
            return 0
        fi
    fi
    if [[ -n "$upstream_url" ]]; then
        if _fetch_single_url "$upstream_url" "$dest" "$max_t" 2; then
            return 0
        fi
    fi
    return 1
}

fetch_runtime_asset() {
    local url="$1" dest="$2" max_t="${3:-60}"
    _fetch_single_url "$url" "$dest" "$max_t" 2
}

_wait_prefetch_lock() {
    local lock_file="$1"
    local spins=0
    while [[ -f "$lock_file" ]] && ((spins < 600)); do
        sleep 0.2 2>/dev/null || sleep 1
        spins=$((spins + 1))
    done
}

# 1. FIO static binary resolver (repo deps-v1 mirror -> YABS upstream -> native dd fallback)
resolve_fio_bin() {
    if command -v fio >/dev/null 2>&1; then
        command -v fio
        return 0
    fi
    local bin="$BIN_ROOT/fio" lock="$BIN_ROOT/.lock_fio"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch yabs_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  yabs_arch="x64";     mirror_fn="fio_x64" ;;
        aarch64) yabs_arch="aarch64"; mirror_fn="fio_aarch64" ;;
        armv7)   yabs_arch="arm" ;;
        i386)    yabs_arch="x86" ;;
        riscv64) yabs_arch="riscv64" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/masonr/yet-another-bench-script/releases/download/fio-3.43/fio_${yabs_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 2. iperf3 static binary resolver (repo deps-v1 mirror -> YABS upstream -> Cloudflare HTTP fallback)
resolve_iperf3_bin() {
    if command -v iperf3 >/dev/null 2>&1; then
        command -v iperf3
        return 0
    fi
    local bin="$BIN_ROOT/iperf3" lock="$BIN_ROOT/.lock_iperf3"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch yabs_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  yabs_arch="x64";     mirror_fn="iperf3_x64" ;;
        aarch64) yabs_arch="aarch64"; mirror_fn="iperf3_aarch64" ;;
        armv7)   yabs_arch="arm" ;;
        i386)    yabs_arch="x86" ;;
        riscv64) yabs_arch="riscv64" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/masonr/yet-another-bench-script/releases/download/iperf3-3.22.2/iperf3_${yabs_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 3. NextTrace static binary resolver (repo deps-v1 mirror -> NTrace-core upstream -> traceroute fallback)
resolve_nexttrace_bin() {
    if command -v nexttrace >/dev/null 2>&1; then
        command -v nexttrace
        return 0
    fi
    local bin="$BIN_ROOT/nexttrace" lock="$BIN_ROOT/.lock_nexttrace"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch nt_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  nt_arch="amd64"; mirror_fn="nexttrace_linux_amd64" ;;
        aarch64) nt_arch="arm64"; mirror_fn="nexttrace_linux_arm64" ;;
        armv7)   nt_arch="armv7" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/nxtrace/NTrace-core/releases/latest/download/nexttrace_linux_${nt_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 4. speedtest-go static binary resolver (repo deps-v1 mirror -> showwin upstream)
resolve_speedtest_go_bin() {
    if command -v speedtest-go >/dev/null 2>&1; then
        command -v speedtest-go
        return 0
    fi
    local bin="$BIN_ROOT/speedtest-go" lock="$BIN_ROOT/.lock_stgo"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch st_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  st_arch="x86_64"; mirror_fn="speedtest-go_1.8.3_Linux_x86_64.tar.gz" ;;
        aarch64) st_arch="arm64";  mirror_fn="speedtest-go_1.8.3_Linux_arm64.tar.gz" ;;
        i386)    st_arch="i386" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tgz="$BIN_ROOT/speedtest-go.${BASHPID:-$$}.tar.gz"
    local url="https://github.com/showwin/speedtest-go/releases/download/v1.8.3/speedtest-go_1.8.3_Linux_${st_arch}.tar.gz"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tgz" 45; then
        tar -xzf "$tgz" -C "$BIN_ROOT" speedtest-go 2>/dev/null || tar -xzf "$tgz" -C "$BIN_ROOT" 2>/dev/null || true
        rm -f "$tgz" "$lock" 2>/dev/null || true
        chmod +x "$bin" 2>/dev/null || true
        if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tgz" "$bin" "$lock" 2>/dev/null || true
    return 1
}

# 5. smartctl static binary resolver (repo deps-v1 mirror -> upstream)
resolve_smartctl_bin() {
    if command -v smartctl >/dev/null 2>&1; then
        command -v smartctl
        return 0
    fi
    if [[ -x /usr/sbin/smartctl ]]; then
        echo "/usr/sbin/smartctl"
        return 0
    fi
    local bin="$BIN_ROOT/smartctl" lock="$BIN_ROOT/.lock_smartctl"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" && $(id -u) -eq 0 ]] || return 1
    local arch
    arch=$(detect_host_arch)
    if [[ "$arch" == "x86_64" ]]; then
        : >"$lock"
        local tmp_b="${bin}.tmp.${BASHPID:-$$}"
        local url="https://github.com/Aniverse/inexistence-files/raw/master/binary/amd64/smartctl"
        if fetch_runtime_asset_mirror "smartctl_amd64" "$url" "$tmp_b" 35; then
            chmod +x "$tmp_b" 2>/dev/null || true
            if "$tmp_b" --version >/dev/null 2>&1; then
                mv -f "$tmp_b" "$bin" 2>/dev/null || true
                rm -f "$lock" 2>/dev/null || true
                echo "$bin"
                return 0
            fi
        fi
        rm -f "$tmp_b" "$lock" 2>/dev/null || true
    fi
    return 1
}

# 6. Geekbench 5.5.1 ephemeral binary resolver (repo deps-v1 mirror -> cdn.geekbench.com fallback)
resolve_gb5_bin() {
    if command -v geekbench5 >/dev/null 2>&1; then
        command -v geekbench5
        return 0
    fi
    local gb_dir="$BIN_ROOT/gb5" lock="$BIN_ROOT/.lock_gb5"
    _wait_prefetch_lock "$lock"
    if [[ -x "$gb_dir/geekbench5" ]]; then
        echo "$gb_dir/geekbench5"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch pkg=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  pkg="Geekbench-5.5.1-Linux.tar.gz" ;;
        aarch64) pkg="Geekbench-5.5.1-LinuxARMPreview.tar.gz" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_dir="$BIN_ROOT/gb5.tmp.${BASHPID:-$$}"
    mkdir -p "$tmp_dir"
    local tgz="$BIN_ROOT/${pkg}.${BASHPID:-$$}"
    local url="https://cdn.geekbench.com/${pkg}"
    if fetch_runtime_asset_mirror "$pkg" "$url" "$tgz" 120; then
        if ! tar -xzf "$tgz" --strip-components=1 -C "$tmp_dir" 2>/dev/null; then
            tar -xzf "$tgz" -C "$tmp_dir" 2>/dev/null || true
            local sub_d
            for sub_d in "$tmp_dir"/Geekbench-*; do
                [[ -d "$sub_d" ]] && mv -f "$sub_d"/* "$tmp_dir"/ 2>/dev/null || true
            done
        fi
        rm -f "$tgz" 2>/dev/null || true
        chmod +x "$tmp_dir/geekbench5" "$tmp_dir"/geekbench_* 2>/dev/null || true
        if [[ -x "$tmp_dir/geekbench5" ]]; then
            rm -rf "$gb_dir" 2>/dev/null || true
            mv -f "$tmp_dir" "$gb_dir" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$gb_dir/geekbench5"
            return 0
        fi
    fi
    rm -rf "$tgz" "$tmp_dir" "$lock" 2>/dev/null || true
    return 1
}

# Non-blocking background prefetcher: downloads missing runtime tools in parallel
# while early hardware/system inspection runs, eliminating serial download stalls.
prefetch_runtime_bins_async() {
    [[ "$(uname -s)" == "Linux" ]] || return 0
    local live_av=0 live_sw=0
    IFS='|' read -r _ live_av _ live_sw <<<"$(read_live_mem_kb)"
    local headroom_kb=$((live_av + live_sw))
    (
        if [[ $RUN_MOD_HW -eq 1 ]]; then
            [[ $SKIP_FIO -eq 0 ]] && ! command -v fio >/dev/null 2>&1 && resolve_fio_bin >/dev/null 2>&1 &
            # Only prefetch 100MB GB5 archive before swap guard when >= 1.35 GiB RAM+Swap is already free;
            # on low-RAM hosts, run_gb5_benchmark mounts ephemeral swap FIRST before downloading/extracting GB5!
            if [[ $SKIP_GB5 -eq 0 ]] && ((headroom_kb >= 1415577)) && ! command -v geekbench5 >/dev/null 2>&1; then
                resolve_gb5_bin >/dev/null 2>&1 &
            fi
        fi
        if [[ $RUN_MOD_NET -eq 1 ]]; then
            [[ $SKIP_TRACE -eq 0 ]] && ! command -v nexttrace >/dev/null 2>&1 && resolve_nexttrace_bin >/dev/null 2>&1 &
            [[ $SKIP_SPEED -eq 0 ]] && ! command -v iperf3 >/dev/null 2>&1 && resolve_iperf3_bin >/dev/null 2>&1 &
        fi
        wait
    ) >/dev/null 2>&1 &
    PREFETCH_BINS_PID=$!
}

# ============================ MODULE: 30_mod_hw.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Module 1: Hardware, Bare-Metal SMART & DMI Telemetry, DRAM Benchmark,
#           FIO Multi-Block Disk I/O & Geekbench 5 CPU Benchmark
# ==============================================================================

HW_MOD_VERSION="v2026.12.25"

# Embedded freestanding Linux x86_64 DRAM + Cache Ladder + Wakeup Jitter probe (tools/memprobe_tiny_x86_64.c)
MEMPROBE_X86_64_GZ_B64='
H4sIAAAAAAACA+1bfWxb1RV/L3ZSpw19bimlQKHZ9sYaaar8WLURrUBe6qBz6XUXROimLoC6sIhM
EZVShxSU0XRuwVfW0wL7UATTBJqQqkqI/IEiJ6WtHbdpGmBz06aEVdAAAeyGFENpkn5Q79z7/Bw7
TfpFYNPkG/ndj9z7fr97f/eed86Ls6WC3psny5KV8qS7JVFzlol6Waq9zJXugm13Sna82iWb6GuX
MlNZVl6curWVS04z49X8jLqFZ+V/u1nKyjPHCTyLj6ssKy9ONVu5Ne7+j72PFkhXnpxSLuVSLuVS
LuVSLuVSLuVSLuVSLuXS/0+CwCoVDK/qAN9wIjYfW2prVyjLtolfKssk/Zf6Ov1BverBB2DrZ06M
vn1J+ekmCKxzwPZ+7+NKR54B0ZYzhU012mjGyFqr4Iu5wKCvSuDrlkHZEwLjx5Ae9MQHYFQkgNWr
fmAjcFdijiQ13Ux239B835bOJ3/2dwh/tAjY+xAesRHt9MitcMCt+lvwrrv4m4A9eHGIzk28s971
fWyo0A4GCzHXkuRAKImpy8Ynkk9YDxgtSUWSKDsNd13AQlO+NlqhjV16HBitfBBsPcuHKM/8A5sJ
2+fZPqZsewHLsD2kbHuON3bd+l79L577quKH2pgWIp3r17/yCv+QoJmvXw97h//6p02v37rh64yF
oiwO4XgR1eLA+iD84U2g9RE2QMKjtxBtgLITRHmtH9ghYFX7JdC+APkCYW+S8cOUVe93EHbYo73J
i05qLJV5YQm2gdxNGN3n4N20sIct3cerTsKq9i0BX8gOpYMNz1CjWYXgMHLYKwsiF3CVgon333hh
87qVC3FhSNfOB80f0pkq7KR19SpIfS/8nNrq1UrcH8BOaAczhb+KorKsDMf3gi9sx+1RTHHZWARY
+ZCY3vrYWmOpk2q9WMQ9Uj4Bpe82RImvRxakUZq6KpML2KrUSghau4aWnCByCBXb8tM9tzfNJb4L
Zcr2KpQUArh9OmVrxiQoDc+ryuNzV14LUZbApQ7hrgalok/rh/EvgLnVVgvMeCBZoY3qXbzK96F4
QUTraIpC+EQetVGkgfs8Y4qttcrnIWAxXCNlY2/W3M38lLLRhZ/NTlwFGbUprlWO/BM/B6D0UMOH
WAifUp6uUp3Etx/ljeJdYrXKpvcc+Jv9eO/uWuUocuGLYTHhLGjJQdh6xpr/1zh/L86fsliXmDgb
NxdAzPcgKO7J+bal5luh9eudYq5ZqzxynbKMH0CJ+M6WeXXKPgV2Eti7p+AVcUu+xE7cSvdp7gHs
042ce6eSg5JDKXJPdOKUusxx1ap/Oj4vwdZzSezQpIPv3Bbl2Z1FkhTkr/qgNALKvREIDy3Cs41H
krD9JHyygIQ/s4/cXqENBz+1hFby4w+fTyb1N7jV0PfwV5P6bv6O71JHn7JPuNUIpayGaTKeKPTg
ed++Ckn0uNWkSztWwW3IMFYSLm0Us5gLL0MuvkN6pdRWCVmFoFVo54UZ0Pfwd49pqzUt/u8LBf6g
q0ILUTTey7ESRUy7agHssAp+KaVKKwSa1VbS9fZbZiLjHxJ2DvetDQz788COghwiJRHwJQuVZ192
CIDlLiEOrekzGnD3TKwxiubjw2IlydjHHU8mcdvi1o3LZf7NSSjtaRwxymXdF3EZT9l83XnQVt7j
LoIVEKBq2yS+219tB6jppjXHe9x2aOYc2zzyOeSVSQqNIp7lkm60fzgF3xkkt23OdOQG1xh0fpIY
3p9knT+30rHA4uf2V5r8lA6qtiLJ1T32eSsmKUGbL+zS/UU2w31jHqf7krFZhrY0vZeQ6xUxrC64
HMM0wcvzy2LlNn6FjDw1hwUpj3wWfM1qL0LW5U8HGbUg75CnN8GtSkfpVPk+Uzqq1aQJPxfhdf/S
PN1wXz89eDuC19uvCZzb/5nwE1eKH+T4ttnDT5j4sSvFDyH+xrxZxx+6Unw/4j8up/D1ICfgqenV
DTAZVAkGc2dgUIv6zzXxT8h+EMs/yuEHdaMsE3+14bYhfqXA70vhn+H4OxC/TUrh7zHn32OsRfRe
RC9A9ObCS84/G3/CxI8a98q6UXVHHnKQkQM+UpCGjPYCnykcfq6YKdSgb3RAyRe2Xkvik2brPu6k
/vohvVp/SH9YfyTCHVxBC91Q9UckaB321HMM2AQZH8IrP9LoQz3vkY/RkkFfyOW3a7yZvQPsS0Cv
A3wThU1RdjS+lBvpyTt2Wne8Ki9o0v8LkfEP8GqalFXPg5yEkgkTn/+SRbPwdRaNL73wzQlYOfom
iI/X6fB5MxvIwo/f9vUszD7T/x0S8x+afv5DhB2Zgn9+lvFjAj82PX6MXDT/c7OKD2xQrP/g9Os/
COjNZ+F/7yx35KrVNr0zzeIb+d8J/jxjiYv2f7nfXsjb2VHK+ojwTpHAvyh6am3x5We+IYvJ+V8T
fsEE+nOzsADZ+FnrPwN+/ORYMolueH4/d9O4h0yNKnUJGijhiQGLmj5niVtdouTrnT8Qm+wdbUx4
wqaTzKKUjSn5oo+oYOglOmDHb6kPMVokdCA9LMy9ar8YMiX4g7rmlJceQE8/yIlrY8DQxIvbZfYe
473R4Ju9sQeURMHmVl1dxS/PkXD9oDQKSnk3LpsDI+iFj0wkIRg5vbz6j92nl/NYCYQPlUfY/RO0
lCKf7b9Dq+oxKh3ibE1K5AnMpcIEzuC/oPmHAEyAL4bB8DlSenBTETCFP04ahz0YTeLB8bB5GIk4
YOuFIbx346skEGxBF5IE2gfn4wKlT7Cw9l6cCz+PCT5xP98U3AJjS9rjW6TyAylcvjWGvcVocPEK
O4v1Mr8Xn1zlLj/65vFnvzJDjhaJhxzFZsjhiPtPJZO78sQR2Jj/NBIgRpB/owFtfS0oj4/s4t9u
4KWPRMSo1I/iZ3jG/Yud3sXPIYwH38IHqRPz95Sew35lQWUCSg80HidG+3l0j/ROHkVB5w2rzCCZ
7LJeV0w9D73uwGLwnbRDOFYEWi+wbvO1RBRjMtw94fgtoOEm6sVoLULGvyCGvTXgZOvsboZBalxu
3I0q2vUARoFRvF8Azgdc4p1D+IMCCH9iwyW+TuLMPtYDLZwZ3t2GUVwB+s/5UpB/wSNT37UB+raE
6sqNpy/aru7UdsUNHeP+eSUvJYIt22678ufffYEqvH+gamDmCw3QAZNC/1QKCAp7uZjEaONfeBGS
oXaf77WLs4chnyDG2z61tOTNIREoEy2MslNGVec1WrDWS+sfMfW/R+ivCP2b115O/8Dd1yI/u1Oo
v9dUPm3fZ9I/Yup/z0X6O69J/8G0/kPB6MLr/yv6S45p9N8xvf7t36n+yTlc/6Qs9O/7X9IfmU3R
X8q7Fv170/pHg4+xwu9Q/0qhP39/BWuMRe1C6bT6fiEzbzsurLhSfyxDc+5/oXZR09AfiaT0O6L0
9KF+gPp1Nx7nkpkm24NR1aRsVIuvMVb6Z0Ev1xqjqH2m+FAPlJ/XAwvxAWoXInGxuFC09FDjR6sD
bvt5IarQz5svaaGp/iUGd0JDipHtl1PWj1rvFilfyKD7L46r9l+vTj++Z4KW05JADtC5u/ypjwf+
vPcod1qwMQSyyGOp+hAYi1ogeGxlxzt/eP+W1SD3c9cFXYJwbDH/m0Idf9fGb2h2b08NH8S66X/x
4TjIdCLEuBsJ2wd1EZMGhrpQMihef4Is8l5ev3jUYmCR9Itv96SjhqftUXzKZHgx1WqIaIcoujLt
tCTE3bJKsd0o+mhiMqsXLO55/eyLJ7Mmwx0pDDc4XDNySLs7GP782/R2TMdmiMdqk/4Qj8+QRTCz
S4yi+5TZZYBaHpPZIcFdLY50mPtN4RHe7cXMDsn48RPJZO6vc7mUS7mUS99+kqfUeRwv0opNj23y
Nng3/EZa4f3tZq+0omHjoxu8G2YLd14KO/3d/PT/AZhZ+vv/qVQ2ZfyC1PiFVkP6/wFS85jS3zkl
52Nt0/AqTo2/6TLr9B9GC8yTQDEAAA==
'

# Format MiB size into clean MiB / GiB label (e.g. 512MiB, 8.0GiB)
fmt_fio_size_mb() {
    local mb="${1:-0}"
    LC_ALL=C awk -v m="$mb" 'BEGIN {
        if (m + 0 <= 0) exit
        if (m + 0 >= 1024) printf "%.1fGiB", (m + 0) / 1024.0
        else printf "%.0fMiB", m + 0
    }'
}

# Format bytes into human-readable IEC units (B/KB/MB/GB/TB/PB)
fmt_iec_bytes() {
    local b="${1:-0}"
    awk -v b="$b" 'BEGIN {
        if (b + 0 <= 0) { printf "0 B"; exit }
        split("B KiB MiB GiB TiB PiB", u, " ")
        i = 1; v = b + 0
        while (v >= 1024 && i < 6) { v /= 1024; i++ }
        if (i == 1) printf "%.0f %s", v, u[i]
        else if (v >= 100) printf "%.0f %s", v, u[i]
        else printf "%.1f %s", v, u[i]
    }'
}

# Format decimal bytes (for storage manufacturers / TBW)
fmt_dec_bytes() {
    local b="${1:-0}"
    awk -v b="$b" 'BEGIN {
        if (b + 0 <= 0) { printf ""; exit }
        tb = 1000.0 * 1000.0 * 1000.0 * 1000.0
        gb = 1000.0 * 1000.0 * 1000.0
        pb = tb * 1000.0
        v = b + 0
        if (v >= pb) printf "%.2f PB", v / pb
        else if (v >= tb) printf "%.1f TB", v / tb
        else printf "%.0f GB", v / gb
    }'
}

# Format MB/s into clean MB/s or GB/s
fmt_rate_mbs() {
    local mbs="${1:-0}"
    awk -v m="$mbs" 'BEGIN {
        v = m + 0
        if (v <= 0) { printf "-"; exit }
        if (v >= 10240) printf "%.1f GB/s", v / 1024.0
        else if (v >= 1024) printf "%.2f GB/s", v / 1024.0
        else printf "%.1f MB/s", v
    }'
}

# Format KB/s into clean MB/s or GB/s
fmt_rate_kbs() {
    local kbs="${1:-0}"
    awk -v k="$kbs" 'BEGIN {
        v = k + 0
        if (v <= 0) { printf "-"; exit }
        if (v >= 1048576) printf "%.2f GB/s", v / 1048576.0
        else if (v >= 1024) printf "%.1f MB/s", v / 1024.0
        else printf "%.0f KB/s", v
    }'
}

# Format IOPS nicely (e.g., 850, 46.2k, 1.15M)
fmt_iops() {
    local io="${1:-0}"
    awk -v x="$io" 'BEGIN {
        v = x + 0
        if (v <= 0) { printf "-"; exit }
        if (v >= 1000000) printf "%.2fM", v / 1000000.0
        else if (v >= 10000) printf "%.1fk", v / 1000.0
        else if (v >= 1000) printf "%.2fk", v / 1000.0
        else printf "%.0f", v
    }'
}

# Clean DMI placeholder garbage strings
clean_dmi_str() {
    local s="$1"
    s=$(printf '%s' "$s" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/ /g')
    case "${s,,}" in
        ""|"none"|"null"|"n/a"|"unknown"|"not specified"|"to be filled by o.e.m."*|"default string"*|"system product name"*|"system manufacturer"*|"base board"*|"000000"*|"123456"*|"empty"|"unspecified")
            echo "" ;;
        *)
            printf '%s' "$s" ;;
    esac
}

# Read current max CPU temperature in Celsius from sysfs hwmon/thermal (returns empty if unavailable)
read_cpu_temp_c() {
    local max_c=0 t raw name
    for hw in /sys/class/hwmon/hwmon*; do
        [[ -d "$hw" ]] || continue
        name=""
        [[ -r "$hw/name" ]] && name=$(cat "$hw/name" 2>/dev/null || true)
        case "$name" in
            coretemp|k10temp|zenpower|cpu_thermal|soc_thermal|acpitz|atk0110|nct*|it87*)
                for tf in "$hw"/temp*_input; do
                    [[ -r "$tf" ]] || continue
                    raw=$(cat "$tf" 2>/dev/null || echo 0)
                    if [[ "$raw" =~ ^[0-9]+$ ]] && ((raw >= 10000 && raw <= 125000)); then
                        t=$((raw / 1000))
                        ((t > max_c)) && max_c=$t
                    fi
                done ;;
        esac
    done
    if ((max_c == 0)); then
        for tz in /sys/class/thermal/thermal_zone*; do
            [[ -r "$tz/temp" && -r "$tz/type" ]] || continue
            name=$(cat "$tz/type" 2>/dev/null || true)
            case "${name,,}" in
                *x86_pkg*|*cpu*|*soc*|*core*)
                    raw=$(cat "$tz/temp" 2>/dev/null || echo 0)
                    if [[ "$raw" =~ ^[0-9]+$ ]] && ((raw >= 10000 && raw <= 125000)); then
                        t=$((raw / 1000))
                        ((t > max_c)) && max_c=$t
                    fi ;;
            esac
        done
    fi
    ((max_c > 0)) && echo "$max_c" || echo ""
}

# Sample /proc/stat for CPU steal % over two snapshots (takes ~0.25s)
sample_cpu_steal_pct() {
    [[ -r /proc/stat ]] || { echo ""; return 0; }
    local l1 l2
    l1=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' /proc/stat 2>/dev/null || true)
    sleep 0.25 2>/dev/null || sleep 1
    l2=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' /proc/stat 2>/dev/null || true)
    calc_steal_delta "$l1" "$l2"
}

calc_steal_delta() {
    local l1="$1" l2="$2"
    awk -v a="$l1" -v b="$l2" 'BEGIN {
        n1 = split(a, x, " "); n2 = split(b, y, " ")
        if (n1 < 8 || n2 < 8) exit
        tot = 0
        for (i = 1; i <= 8; i++) {
            d = (y[i] + 0) - (x[i] + 0)
            if (d > 0) tot += d
        }
        st = (y[8] + 0) - (x[8] + 0)
        if (st < 0) st = 0
        if (tot > 0) printf "%.1f", (st * 100.0) / tot
        else printf "0.0"
    }'
}

read_cgroup_throttled_count() {
    local v=""
    if [[ -r /sys/fs/cgroup/cpu.stat ]]; then
        v=$(awk '/^nr_throttled[ \t]/ {print $2; exit}' /sys/fs/cgroup/cpu.stat 2>/dev/null || true)
    elif [[ -r /sys/fs/cgroup/cpu/cpu.stat ]]; then
        v=$(awk '/^nr_throttled[ \t]/ {print $2; exit}' /sys/fs/cgroup/cpu/cpu.stat 2>/dev/null || true)
    fi
    [[ "$v" =~ ^[0-9]+$ ]] && echo "$v" || echo "0"
}

read_thermal_throttle_events() {
    local tot=0 f v
    for f in /sys/devices/system/cpu/cpu0/thermal_throttle/package_throttle_count \
             /sys/devices/system/cpu/cpu0/thermal_throttle/core_throttle_count; do
        [[ -r "$f" ]] || continue
        v=$(cat "$f" 2>/dev/null || echo 0)
        [[ "$v" =~ ^[0-9]+$ ]] && tot=$((tot + v))
    done
    echo "$tot"
}

read_avg_cpu_mhz() {
    local sum=0 cnt=0 f v
    for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do
        [[ -r "$f" ]] || continue
        v=$(cat "$f" 2>/dev/null || echo 0)
        if [[ "$v" =~ ^[0-9]+$ ]] && ((v >= 100000)); then
            sum=$((sum + v / 1000))
            cnt=$((cnt + 1))
        fi
    done
    if ((cnt > 0)); then
        echo $((sum / cnt))
        return 0
    fi
    if [[ -r /proc/cpuinfo ]]; then
        awk -F: '/^cpu MHz/ {s += $2; n++} END {if (n > 0 && s/n >= 100) printf "%.0f\n", s / n}' /proc/cpuinfo 2>/dev/null || true
    fi
}

read_rapl_pkg_energy_uj() {
    local sum=0 d base v nm
    for d in /sys/class/powercap/intel-rapl:*; do
        [[ -d "$d" && -r "$d/energy_uj" ]] || continue
        base="${d##*/}"
        # Count ONLY top-level package domains (intel-rapl:0, intel-rapl:1), never subzones (intel-rapl:0:0)
        [[ "$base" =~ ^intel-rapl:[0-9]+$ ]] || continue
        nm=$(cat "$d/name" 2>/dev/null || echo "package")
        [[ "${nm,,}" == *"dram"* || "${nm,,}" == *"psys"* ]] && continue
        v=$(cat "$d/energy_uj" 2>/dev/null || echo 0)
        [[ "$v" =~ ^[0-9]+$ ]] && sum=$((sum + v))
    done
    ((sum > 0)) && echo "$sum" || echo ""
}

read_clocksource_and_mitigations() {
    local out_file="$1"
    local clk="" tot=0 safe=0 vuln=0 f line
    [[ -r /sys/devices/system/clocksource/clocksource0/current_clocksource ]] && \
        clk=$(tr -d ' \n\r' </sys/devices/system/clocksource/clocksource0/current_clocksource 2>/dev/null || true)
    for f in /sys/devices/system/cpu/vulnerabilities/*; do
        [[ -r "$f" ]] || continue
        tot=$((tot + 1))
        line=$(cat "$f" 2>/dev/null || true)
        if [[ "${line,,}" == *"vulnerable"* ]]; then
            vuln=$((vuln + 1))
        else
            safe=$((safe + 1))
        fi
    done
    {
        printf 'clocksource=%s\n' "$clk"
        printf 'mit_total=%d\n' "$tot"
        printf 'mit_safe=%d\n' "$safe"
        printf 'mit_vuln=%d\n' "$vuln"
    } >"$out_file"
}

# Read PCIe negotiated vs max link speed/width & AER hardware error count for a sysfs device
# Output: pcie_summary|is_downgraded|aer_errors
read_pci_link_info() {
    local dev_path="$1"
    local real_p
    real_p=$(readlink -f "$dev_path" 2>/dev/null || true)
    [[ -n "$real_p" && -d "$real_p" ]] || { echo "|0|0"; return 0; }

    local p="$real_p" step=0
    while ((step < 3)); do
        [[ -r "$p/current_link_speed" && -r "$p/current_link_width" ]] && break
        p=$(dirname "$p")
        [[ "$p" == "/" || "$p" == "/sys/devices" ]] && break
        step=$((step + 1))
    done
    [[ -r "$p/current_link_speed" && -r "$p/current_link_width" ]] || { echo "|0|0"; return 0; }

    local cs cw ms mw aer_err=0 af
    cs=$(cat "$p/current_link_speed" 2>/dev/null || true)
    cw=$(tr -d ' \n\r' <"$p/current_link_width" 2>/dev/null || true)
    ms=$(cat "$p/max_link_speed" 2>/dev/null || true)
    mw=$(tr -d ' \n\r' <"$p/max_link_width" 2>/dev/null || true)

    for af in "$p/aer_dev_fatal" "$p/aer_dev_nonfatal"; do
        if [[ -r "$af" ]]; then
            local e_cnt
            e_cnt=$(awk '/^TOTAL_ERR_/ {s+=$2; got=1} !/^TOTAL_ERR_/ && NF>=2 {v+=$2} END {print (got ? s : v)+0}' "$af" 2>/dev/null || echo 0)
            [[ "$e_cnt" =~ ^[0-9]+$ ]] && aer_err=$((aer_err + e_cnt))
        fi
    done

    LC_ALL=C awk -v cs="$cs" -v cw="$cw" -v ms="$ms" -v mw="$mw" -v aer="$aer_err" -v lang="$LANG_CODE" '
    function gt_to_gen(s,   v) {
        if (match(s, /[0-9]+(\.[0-9]+)?/)) {
            v = substr(s, RSTART, RLENGTH) + 0
            if (v >= 60) return "6.0"
            if (v >= 30) return "5.0"
            if (v >= 15) return "4.0"
            if (v >= 7.5) return "3.0"
            if (v >= 4.5) return "2.0"
            if (v >= 2.0) return "1.0"
        }
        return ""
    }
    BEGIN {
        cg = gt_to_gen(cs); mg = gt_to_gen(ms)
        cwn = cw + 0; mwn = mw + 0
        if (cg == "" || cwn <= 0) { printf "|0|%d\n", aer + 0; exit }
        down = 0
        lbl = sprintf("PCIe %s x%d", cg, cwn)
        if ((mg != "" && mg + 0 > cg + 0) || (mwn > 0 && mwn > cwn)) {
            down = 1
            if (mg != "" && mwn > 0) {
                lbl = lbl sprintf(lang == "en" ? " (Max %s x%d)" : " (上限%s x%d)", mg, mwn)
            }
        }
        printf "%s|%d|%d\n", lbl, down, aer + 0
    }'
}

# Cross-validate Virtualization vs True Bare-Metal Dedicated Server (catches stealth VMs with -hypervisor!)
detect_platform_and_virt() {
    local out_file="$1"
    local virt_raw="" is_dedicated=0 is_container=0 virt_label="" stealth_vm=0

    if command -v systemd-detect-virt >/dev/null 2>&1; then
        virt_raw=$(systemd-detect-virt 2>/dev/null || true)
        [[ "$virt_raw" == "none" ]] && virt_raw=""
    fi
    if [[ -z "$virt_raw" ]]; then
        if [[ -f /.dockerenv ]]; then
            virt_raw="docker"
        elif [[ -f /run/.containerenv ]]; then
            virt_raw="podman"
        elif [[ -d /proc/vz && ! -d /proc/bc ]]; then
            virt_raw="openvz"
        elif grep -qaE 'lxc|kubepods|docker|containerd' /proc/1/cgroup 2>/dev/null; then
            virt_raw="lxc"
        elif [[ -r /sys/hypervisor/type ]]; then
            virt_raw=$(cat /sys/hypervisor/type 2>/dev/null || true)
        fi
    fi

    # DMI & PCI & Block device signature scan (detects Stealth KVM / VMware / Cloud instances)
    local dmi_sys="" dmi_prod="" dmi_board_v="" dmi_board_n="" dmi_bios_v="" dmi_bios_ver="" dmi_bios_date=""
    [[ -r /sys/class/dmi/id/sys_vendor ]] && dmi_sys=$(clean_dmi_str "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)")
    [[ -r /sys/class/dmi/id/product_name ]] && dmi_prod=$(clean_dmi_str "$(cat /sys/class/dmi/id/product_name 2>/dev/null)")
    [[ -r /sys/class/dmi/id/board_vendor ]] && dmi_board_v=$(clean_dmi_str "$(cat /sys/class/dmi/id/board_vendor 2>/dev/null)")
    [[ -r /sys/class/dmi/id/board_name ]] && dmi_board_n=$(clean_dmi_str "$(cat /sys/class/dmi/id/board_name 2>/dev/null)")
    [[ -r /sys/class/dmi/id/bios_vendor ]] && dmi_bios_v=$(clean_dmi_str "$(cat /sys/class/dmi/id/bios_vendor 2>/dev/null)")
    [[ -r /sys/class/dmi/id/bios_version ]] && dmi_bios_ver=$(clean_dmi_str "$(cat /sys/class/dmi/id/bios_version 2>/dev/null)")
    [[ -r /sys/class/dmi/id/bios_date ]] && dmi_bios_date=$(clean_dmi_str "$(cat /sys/class/dmi/id/bios_date 2>/dev/null)")

    local pci_dump="" blk_dump="" cpu_hv=0
    command -v lspci >/dev/null 2>&1 && pci_dump=$(lspci 2>/dev/null || true)
    blk_dump=$(cat /sys/block/*/device/vendor /sys/block/*/device/model 2>/dev/null | tr '\n' ' ' || true)
    grep -qiw 'hypervisor' /proc/cpuinfo 2>/dev/null && cpu_hv=1

    local hw_sig="${dmi_sys} ${dmi_prod} ${dmi_board_v} ${dmi_board_n} ${dmi_bios_v} ${pci_dump} ${blk_dump}"
    local hw_sig_lc="${hw_sig,,}"

    if [[ -z "$virt_raw" ]]; then
        if [[ "$hw_sig_lc" == *"vmware"* ]]; then
            virt_raw="vmware"; [[ $cpu_hv -eq 0 ]] && stealth_vm=1
        elif [[ "$hw_sig_lc" == *"qemu"* || "$hw_sig_lc" == *"virtio"* || "$hw_sig_lc" == *"bochs"* || "$hw_sig_lc" == *"seabios"* || "$hw_sig_lc" == *"red hat"* || "$hw_sig_lc" == *"nutanix"* || "$hw_sig_lc" == *"proxmox"* ]]; then
            virt_raw="kvm"; [[ $cpu_hv -eq 0 ]] && stealth_vm=1
        elif [[ "$hw_sig_lc" == *"virtualbox"* || "$hw_sig_lc" == *"innotek"* ]]; then
            virt_raw="oracle"; [[ $cpu_hv -eq 0 ]] && stealth_vm=1
        elif [[ "$hw_sig_lc" == *"microsoft corporation"* && "$hw_sig_lc" == *"virtual"* ]]; then
            virt_raw="microsoft"; [[ $cpu_hv -eq 0 ]] && stealth_vm=1
        elif [[ "$hw_sig_lc" == *"xen"* ]]; then
            virt_raw="xen"
        elif [[ "$hw_sig_lc" == *"google compute engine"* ]]; then
            virt_raw="kvm-gcp"
        elif [[ "$hw_sig_lc" == *"amazon ec2"* ]]; then
            virt_raw="kvm-aws"
        elif [[ "$hw_sig_lc" == *"digitalocean"* || "$hw_sig_lc" == *"vultr"* || "$hw_sig_lc" == *"linode"* || "$hw_sig_lc" == *"hetzner vserver"* || "$hw_sig_lc" == *"openstack"* || "$hw_sig_lc" == *"alibaba cloud ecs"* ]]; then
            virt_raw="kvm"; [[ $cpu_hv -eq 0 ]] && stealth_vm=1
        elif [[ $cpu_hv -eq 1 ]]; then
            virt_raw="kvm"
        fi
    fi

    case "${virt_raw,,}" in
        "")
            is_dedicated=1
            if [[ "$LANG_CODE" == "en" ]]; then
                virt_label="Bare-Metal"
            else
                virt_label="独立物理服务器"
            fi ;;
        docker|podman|lxc*|openvz|systemd-nspawn|wsl)
            is_container=1
            virt_label="${virt_raw^^} Container"
            [[ "$LANG_CODE" == "cn" ]] && virt_label="${virt_raw^^} 容器" ;;
        kvm-gcp) virt_label="KVM (Google Cloud)" ;;
        kvm-aws) virt_label="KVM (AWS Nitro)" ;;
        kvm|qemu)
            if [[ $stealth_vm -eq 1 ]]; then
                virt_label="KVM (CPUID Hidden)"
            else
                virt_label="KVM"
            fi ;;
        vmware)
            if [[ $stealth_vm -eq 1 ]]; then
                virt_label="VMware (CPUID Hidden)"
            else
                virt_label="VMware ESXi"
            fi ;;
        microsoft|hyperv) virt_label="Hyper-V" ;;
        xen*) virt_label="Xen" ;;
        oracle|virtualbox) virt_label="VirtualBox" ;;
        *) virt_label="${virt_raw^^}" ;;
    esac

    # Overselling / VM isolation signals
    local balloon=0 ksm=0 cg_quota=""
    if lsmod 2>/dev/null | grep -q '^virtio_balloon' || compgen -G '/sys/bus/virtio/drivers/virtio_balloon/virtio*' >/dev/null 2>&1; then
        balloon=1
    fi
    if [[ -r /sys/kernel/mm/ksm/run ]] && [[ "$(cat /sys/kernel/mm/ksm/run 2>/dev/null)" == "1" ]]; then
        ksm=1
    fi
    if [[ -r /sys/fs/cgroup/cpu.max ]]; then
        local cmax cper
        read -r cmax cper </sys/fs/cgroup/cpu.max 2>/dev/null || true
        if [[ "$cmax" =~ ^[0-9]+$ && "$cper" =~ ^[0-9]+$ ]] && ((cper > 0)); then
            cg_quota=$(awk -v q="$cmax" -v p="$cper" 'BEGIN { printf "%.2f vCPU", q / p }')
        fi
    elif [[ -r /sys/fs/cgroup/cpu/cpu.cfs_quota_us ]]; then
        local cq cp
        cq=$(cat /sys/fs/cgroup/cpu/cpu.cfs_quota_us 2>/dev/null || echo -1)
        cp=$(cat /sys/fs/cgroup/cpu/cpu.cfs_period_us 2>/dev/null || echo 100000)
        if [[ "$cq" =~ ^[0-9]+$ ]] && ((cq > 0 && cp > 0)); then
            cg_quota=$(awk -v q="$cq" -v p="$cp" 'BEGIN { printf "%.2f vCPU", q / p }')
        fi
    fi

    # IPMI / BMC check for Dedicated Servers
    local has_ipmi=0
    if [[ -e /dev/ipmi0 || -e /dev/ipmi/0 || -d /sys/class/ipmi/ipmi0 ]]; then
        has_ipmi=1
    elif [[ $is_dedicated -eq 1 && $(id -u) -eq 0 ]] && command -v dmidecode >/dev/null 2>&1; then
        dmidecode -t 38 2>/dev/null | grep -qi "IPMI Device Information" && has_ipmi=1
    fi

    local board_str="" bios_str=""
    if [[ -n "$dmi_board_v" || -n "$dmi_board_n" ]]; then
        board_str="${dmi_board_v}${dmi_board_n:+ $dmi_board_n}"
    fi
    if [[ -n "$dmi_sys" || -n "$dmi_prod" ]]; then
        local sys_str="${dmi_sys}${dmi_prod:+ $dmi_prod}"
        if [[ -z "$board_str" ]]; then
            board_str="$sys_str"
        elif [[ "${sys_str,,}" != "${board_str,,}" && "${board_str,,}" != *"${dmi_prod,,}"* && -n "$dmi_prod" ]]; then
            board_str="${sys_str} (${board_str})"
        fi
    fi
    if [[ -n "$dmi_bios_v" || -n "$dmi_bios_ver" ]]; then
        bios_str="${dmi_bios_v}${dmi_bios_ver:+ $dmi_bios_ver}${dmi_bios_date:+ ($dmi_bios_date)}"
    fi

    {
        printf 'is_dedicated=%s\n' "$is_dedicated"
        printf 'is_container=%s\n' "$is_container"
        printf 'virt_raw=%s\n' "$virt_raw"
        printf 'virt_label=%s\n' "$virt_label"
        printf 'board_str=%s\n' "$board_str"
        printf 'bios_str=%s\n' "$bios_str"
        printf 'has_ipmi=%s\n' "$has_ipmi"
        printf 'balloon=%s\n' "$balloon"
        printf 'ksm=%s\n' "$ksm"
        printf 'cg_quota=%s\n' "$cg_quota"
    } >"$out_file"
}

# Collect Dedicated Server Physical NICs, Max vs Negotiated Speed, Media, PCIe, Optical DOM & Link Errors
# Separates BMC Virtual USB NICs (cdc_ether / rndis_host) from real physical PCIe NICs.
collect_physical_nics() {
    local out_file="$1" bmc_out_file="${2:-}"
    : >"$out_file"
    [[ -n "$bmc_out_file" ]] && : >"$bmc_out_file"
    local net_path nic dev_real pci_addr pci_desc="" drv="" speed="" duplex="" oper=""
    for net_path in /sys/class/net/*; do
        [[ -d "$net_path" ]] || continue
        nic="${net_path##*/}"
        case "$nic" in
            lo|docker*|veth*|br-*|virbr*|wg*|tun*|tap*|sit*|ip6tnl*|tailscale*|zt*|flannel*|cni*|cali*|bond*|team*|vlan*)
                continue ;;
        esac
        [[ -e "$net_path/device" ]] || continue
        dev_real=$(readlink -f "$net_path/device" 2>/dev/null || true)
        drv=""
        [[ -L "$net_path/device/driver" ]] && drv=$(basename "$(readlink -f "$net_path/device/driver" 2>/dev/null || true)")
        [[ -z "$drv" && -r "$net_path/device/uevent" ]] && drv=$(awk -F= '/^DRIVER=/{print $2; exit}' "$net_path/device/uevent" 2>/dev/null || true)

        oper=$(cat "$net_path/operstate" 2>/dev/null || echo "unknown")

        # Separate BMC USB virtual management NICs (ASPEED/iDRAC/iLO cdc_ether / rndis_host)
        if [[ "$dev_real" == *"/usb"* && "$drv" =~ ^(cdc_ether|rndis_host|cdc_subset|cdc_ncm|usbnet|zaurus)$ ]]; then
            [[ -n "$bmc_out_file" ]] && printf '%s|%s|%s\n' "$nic" "$drv" "$oper" >>"$bmc_out_file"
            continue
        fi

        speed=$(cat "$net_path/speed" 2>/dev/null || echo "")
        duplex=$(cat "$net_path/duplex" 2>/dev/null || echo "")
        [[ "$speed" =~ ^[0-9]+$ ]] || speed=""
        ((speed <= 0 || speed >= 655350)) 2>/dev/null && speed=""

        pci_desc=""
        if command -v lspci >/dev/null 2>&1; then
            pci_addr="${dev_real##*/}"
            if [[ "$pci_addr" =~ ^[0-9a-fA-F]{4}:([0-9a-fA-F]{2}:[0-9a-fA-F]{2}\.[0-9a-fA-F])$ ]]; then
                pci_desc=$(lspci -s "${BASH_REMATCH[1]}" 2>/dev/null | sed -E 's/^[0-9a-fA-F:.]+[[:space:]]+[^:]+:[[:space:]]+//; s/Intel Corporation //g; s/Mellanox Technologies //g; s/Broadcom Inc\. and subsidiaries //g; s/Ethernet [Cc]ontroller:? //g; s/\(rev [0-9a-fA-F]+\)//g; s/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//')
            fi
        fi
        [[ -z "$pci_desc" ]] && pci_desc="${drv:-NIC}"

        # Hardware max supported speed & media port via ethtool (with PCI model fallback)
        local max_mbps=0 media_code="" eth_txt=""
        if command -v ethtool >/dev/null 2>&1; then
            eth_txt=$(LC_ALL=C ethtool "$nic" 2>/dev/null || true)
            if [[ -n "$eth_txt" ]]; then
                read -r max_mbps media_code < <(awk '
                BEGIN { in_sup = 0; mx = 0; med = "" }
                /Supported link modes:/ { in_sup = 1 }
                in_sup && /Supported pause frame|Supports auto-negotiation|Advertised link modes:/ { in_sup = 0 }
                in_sup {
                    line = $0
                    while (match(line, /[0-9]+base/)) {
                        v = substr(line, RSTART, RLENGTH - 4) + 0
                        if (v > mx) mx = v
                        line = substr(line, RSTART + RLENGTH)
                    }
                }
                /^[ \t]*Port:/ {
                    p = tolower($0)
                    if (p ~ /fibre|fiber/) med = "FIBRE"
                    else if (p ~ /direct attach/) med = "DAC"
                    else if (p ~ /twisted pair|tp/) med = "TP"
                }
                END { printf "%d %s\n", mx + 0, med }' <<<"$eth_txt")
            fi
        fi
        if ((max_mbps <= 0)); then
            local pd_lc="${pci_desc,,}"
            if [[ "$pd_lc" =~ 100g|connectx-6|connectx-5.*100 ]]; then max_mbps=100000
            elif [[ "$pd_lc" =~ 40g|xl710 ]]; then max_mbps=40000
            elif [[ "$pd_lc" =~ 25g|xxv710|connectx-4[[:space:]]lx|e810-xxv ]]; then max_mbps=25000
            elif [[ "$pd_lc" =~ 10-gigabit|10gbe|10g[[:space:]]|x550|x540|x520|82599|x710|connectx-3|sfc9 ]]; then max_mbps=10000
            elif [[ "$pd_lc" =~ 2\.5g|i225|i226|rtl8125 ]]; then max_mbps=2500
            elif [[ "$pd_lc" =~ gigabit|i210|i211|i350|8257[0-9]|rtl8111|rtl8168|e1000 ]]; then max_mbps=1000
            fi
        fi

        local spd_fmt="" max_fmt=""
        if [[ -n "$speed" ]]; then
            if ((speed >= 1000)); then
                spd_fmt="$(awk -v s="$speed" 'BEGIN { if (s % 1000 == 0) printf "%dGbps", s/1000; else printf "%.1fGbps", s/1000.0 }')"
            else
                spd_fmt="${speed}Mbps"
            fi
            [[ -n "$duplex" && "$duplex" != "unknown" ]] && spd_fmt+=" ${duplex^}"
        else
            spd_fmt="${oper}"
        fi
        if ((max_mbps >= 1000)); then
            max_fmt="$(awk -v s="$max_mbps" 'BEGIN { if (s % 1000 == 0) printf "%dGbps", s/1000; else printf "%.1fGbps", s/1000.0 }')"
        elif ((max_mbps > 0)); then
            max_fmt="${max_mbps}Mbps"
        fi

        local spd_capped=0
        if [[ -n "$speed" ]] && ((max_mbps > speed)); then
            spd_capped=1
        fi

        # PCIe link speed/width + queues + physical link error counters
        local pcie_info pcie_str="" pcie_down=0 aer_err=0 q_cnt=0
        pcie_info=$(read_pci_link_info "$net_path/device")
        IFS='|' read -r pcie_str pcie_down aer_err <<<"$pcie_info"
        if [[ -d "$net_path/queues" ]]; then
            q_cnt=$(find "$net_path/queues" -maxdepth 1 -type d -name 'rx-*' 2>/dev/null | wc -l)
        fi

        local rx_crc=0 rx_frm=0 rx_fifo=0 tx_carr=0 flaps=0
        [[ -r "$net_path/statistics/rx_crc_errors" ]] && rx_crc=$(cat "$net_path/statistics/rx_crc_errors" 2>/dev/null || echo 0)
        [[ -r "$net_path/statistics/rx_frame_errors" ]] && rx_frm=$(cat "$net_path/statistics/rx_frame_errors" 2>/dev/null || echo 0)
        [[ -r "$net_path/statistics/rx_fifo_errors" ]] && rx_fifo=$(cat "$net_path/statistics/rx_fifo_errors" 2>/dev/null || echo 0)
        [[ -r "$net_path/statistics/tx_carrier_errors" ]] && tx_carr=$(cat "$net_path/statistics/tx_carrier_errors" 2>/dev/null || echo 0)
        [[ -r "$net_path/carrier_changes" ]] && flaps=$(cat "$net_path/carrier_changes" 2>/dev/null || echo 0)
        local link_errs=$((rx_crc + rx_frm + rx_fifo + tx_carr + aer_err))

        # Optical SFP+/SFP28/QSFP28 DOM diagnostics via ethtool -m (when optical/DAC module plugged in)
        local dom_str=""
        if [[ "$oper" == "up" || "$media_code" == "FIBRE" || "$media_code" == "DAC" ]] && command -v ethtool >/dev/null 2>&1; then
            local dom_raw
            dom_raw=$(LC_ALL=C timeout 2 ethtool -m "$nic" 2>/dev/null || true)
            if [[ -n "$dom_raw" && "$dom_raw" == *"Vendor"* ]]; then
                dom_str=$(awk -F: '
                function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);gsub(/[ \t]+/," ",s);return s}
                /^[ \t]*Vendor name[ \t]*$/ || /^[ \t]*Vendor name[ \t]*:/ { vn = trim($2) }
                /^[ \t]*Vendor PN[ \t]*:/ { vpn = trim($2) }
                /^[ \t]*Module temperature[ \t]*:/ {
                    if (match($2, /-?[0-9]+(\.[0-9]+)?[ \t]*degrees C/)) {
                        t = substr($2, RSTART, RLENGTH); sub(/[ \t]*degrees.*/, "", t); mt = sprintf("%.0f°C", t+0)
                    }
                }
                /^[ \t]*Laser bias|Laser output power[ \t]*:/ {
                    if ($1 ~ /output power/ && match($0, /-?[0-9]+\.[0-9]+[ \t]*dBm/)) {
                        tx = substr($0, RSTART, RLENGTH); gsub(/[ \t]+/, "", tx)
                    }
                }
                /^[ \t]*Receiver signal average optical power[ \t]*:/ {
                    if (match($0, /-?[0-9]+\.[0-9]+[ \t]*dBm/)) {
                        rx = substr($0, RSTART, RLENGTH); gsub(/[ \t]+/, "", rx)
                    }
                }
                END {
                    s = vn (vpn != "" ? " " vpn : "")
                    gsub(/^[ \t]+|[ \t]+$/, "", s)
                    if (mt != "") s = (s != "" ? s " · " : "") mt
                    if (tx != "" || rx != "") s = (s != "" ? s " · " : "") "TX " (tx != "" ? tx : "-") " / RX " (rx != "" ? rx : "-")
                    print s
                }' <<<"$dom_raw")
            fi
        fi

        printf '%s|%s|%s|%s|%s|%d|%s|%s|%d|%s|%d|%d|%d|%s\n' \
            "$nic" "$pci_desc" "$spd_fmt" "$oper" "$max_fmt" "$spd_capped" "$media_code" \
            "$pcie_str" "$pcie_down" "$drv" "$q_cnt" "$link_errs" "$flaps" "$dom_str" >>"$out_file"
    done
}

# Collect Dedicated Server PSU Redundancy & IPMI Local Sensor Health (STRICTLY NO BMC IP/MAC!)
collect_ipmi_bmc_health() {
    local is_dedicated="$1" has_ipmi="$2" bmc_nic_file="$3" out_file="$4"
    : >"$out_file"
    [[ "$is_dedicated" == "1" ]] || return 0

    local bmc_usb="" psu_str="" fan_str="" inlet_c=""
    if [[ -s "$bmc_nic_file" ]]; then
        bmc_usb=$(awk -F'|' 'NR==1 {printf "%s (%s)", $1, $2}' "$bmc_nic_file")
    fi

    if [[ $(id -u) -eq 0 ]] && command -v dmidecode >/dev/null 2>&1; then
        local dmi_psu
        dmi_psu=$(LC_ALL=C dmidecode -t 39 2>/dev/null || true)
        if [[ -n "$dmi_psu" && "$dmi_psu" == *"System Power Supply"* ]]; then
            psu_str=$(awk -v lang="$LANG_CODE" '
            function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);return s}
            /^System Power Supply/ { if (in_p) flush(); in_p=1; pr=""; st=""; watts=""; red=""; next }
            /^Handle / && in_p { flush(); in_p=0 }
            in_p && /^[ \t]*Status:/ { v=trim(substr($0,index($0,":")+1)); pr=v }
            in_p && /^[ \t]*Max Power Capacity:/ {
                v=trim(substr($0,index($0,":")+1))
                if (match(v, /^[0-9]+[ \t]*W/)) watts=substr(v,RSTART,RLENGTH)
                gsub(/[ \t]+/, "", watts)
            }
            in_p && /^[ \t]*Redundant:/ { red=trim(substr($0,index($0,":")+1)) }
            function flush() {
                if (tolower(pr) ~ /not present|empty/) { missing++; return }
                if (pr == "" && watts == "") return
                ok_cnt++
                if (watts != "" && psu_w == "") psu_w = watts
                if (tolower(pr) ~ /critical|fail|degrad/) bad++
                if (tolower(red) == "yes") is_red = 1
            }
            END {
                if (in_p) flush()
                if (ok_cnt <= 0) exit
                if (lang == "en") {
                    s = sprintf("%dx PSU%s", ok_cnt, (psu_w != "" ? " (" psu_w ")" : ""))
                    if (bad > 0 || missing > 0) s = s " [Degraded/Fault]"
                    else if (is_red || ok_cnt >= 2) s = s " [Redundant OK]"
                } else {
                    s = sprintf("%d× PSU 在位%s", ok_cnt, (psu_w != "" ? " (" psu_w ")" : ""))
                    if (bad > 0 || missing > 0) s = s " [掉电/告警]"
                    else if (is_red || ok_cnt >= 2) s = s " [冗余正常]"
                }
                print s
            }' <<<"$dmi_psu")
        fi
    fi

    if [[ "$has_ipmi" == "1" && $(id -u) -eq 0 ]] && command -v ipmitool >/dev/null 2>&1; then
        local sdr_out
        sdr_out=$(LC_ALL=C timeout 3 ipmitool sdr 2>/dev/null || true)
        if [[ -n "$sdr_out" ]]; then
            IFS='|' read -r fan_str inlet_c ipmi_psu < <(awk -F'|' -v lang="$LANG_CODE" '
            function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);return s}
            NF >= 3 {
                nm = trim($1); val = trim($2); st = tolower(trim($3))
                lnm = tolower(nm)
                if (lnm ~ /fan/ && val ~ /RPM/) {
                    fans_on++
                    if (st ~ /cr|nr/) fans_bad++
                } else if ((lnm ~ /inlet|ambient|system temp|mb temp/) && inlet == "" && match(val, /[0-9]+(\.[0-9]+)?[ \t]*degrees C/)) {
                    t = substr(val, RSTART, RLENGTH); sub(/[ \t]*degrees.*/, "", t)
                    inlet = sprintf("%.0f°C", t + 0)
                } else if (lnm ~ /^(ps[0-9]|psu|pwr)/ && st != "ns" && val != "disabled") {
                    psu_n++
                    if (st ~ /cr|nr|nc/) psu_bad++
                }
            }
            END {
                fs = ""
                if (fans_on > 0) {
                    if (lang == "en") fs = sprintf("%d Fans OK%s", fans_on, (fans_bad > 0 ? " (" fans_bad " Alert)" : ""))
                    else fs = sprintf("风扇 %d路正常%s", fans_on, (fans_bad > 0 ? " (" fans_bad "告警)" : ""))
                }
                ps = ""
                if (psu_n > 0) {
                    if (lang == "en") ps = sprintf("%dx PSU %s", psu_n, (psu_bad > 0 ? "Alert" : "OK"))
                    else ps = sprintf("%d× PSU %s", psu_n, (psu_bad > 0 ? "告警" : "正常"))
                }
                printf "%s|%s|%s\n", fs, inlet, ps
            }' <<<"$sdr_out")
            [[ -z "$psu_str" && -n "${ipmi_psu:-}" ]] && psu_str="$ipmi_psu"
        fi
    fi

    {
        printf 'bmc_usb=%s\n' "$bmc_usb"
        printf 'psu_str=%s\n' "$psu_str"
        printf 'fan_str=%s\n' "$fan_str"
        printf 'inlet_c=%s\n' "$inlet_c"
    } >"$out_file"
}

# Collect Bare-Metal Physical Memory DIMM, Channel Topology, Frequency Downgrade & EDAC Error Counts
collect_dimm_topology() {
    local is_dedicated="$1" out_file="$2"
    local ecc_type="" slots_used=0 slots_total=0 channels_used=0 freq_note="" dimm_summary=""
    local edac_present=0 edac_ce=0 edac_ue=0

    if [[ -d /sys/devices/system/edac/mc/mc0 ]]; then
        edac_present=1
        ecc_type="ECC (EDAC)"
        local cf
        for cf in /sys/devices/system/edac/mc/mc*/ce_count; do
            [[ -r "$cf" ]] || continue
            local cv
            cv=$(cat "$cf" 2>/dev/null || echo 0)
            [[ "$cv" =~ ^[0-9]+$ ]] && edac_ce=$((edac_ce + cv))
        done
        for cf in /sys/devices/system/edac/mc/mc*/ue_count; do
            [[ -r "$cf" ]] || continue
            local uv
            uv=$(cat "$cf" 2>/dev/null || echo 0)
            [[ "$uv" =~ ^[0-9]+$ ]] && edac_ue=$((edac_ue + uv))
        done
    fi

    if [[ $is_dedicated -eq 1 && $(id -u) -eq 0 ]] && command -v dmidecode >/dev/null 2>&1; then
        local dmi_mem
        dmi_mem=$(LC_ALL=C dmidecode -t 16,17 2>/dev/null || true)
        if [[ -n "$dmi_mem" ]]; then
            local raw_ecc
            raw_ecc=$(awk -F: '/Error Correction Type:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); if ($2 != "" && $2 != "Unknown") {print $2; exit}}' <<<"$dmi_mem")
            [[ -n "$raw_ecc" ]] && ecc_type="$raw_ecc"

            IFS='|' read -r slots_used slots_total channels_used freq_note dimm_summary < <(awk -v lang="$LANG_CODE" '
            function trim(s) { gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s); return s }
            /^Memory Device$/ {
                if (in_dev) flush_dev()
                in_dev = 1; sz = ""; tp = ""; spd = ""; cspd = ""; mfg = ""; loc = ""; bloc = ""
                next
            }
            /^Handle / && in_dev {
                flush_dev(); in_dev = 0
            }
            in_dev && /^[ \t]*Size:/ { sz = trim(substr($0, index($0, ":") + 1)) }
            in_dev && /^[ \t]*Locator:/ && $0 !~ /Bank Locator/ { loc = trim(substr($0, index($0, ":") + 1)) }
            in_dev && /^[ \t]*Bank Locator:/ { bloc = trim(substr($0, index($0, ":") + 1)) }
            in_dev && /^[ \t]*Type:/ && $0 !~ /Type Detail/ && $0 !~ /Error Correction/ {
                tp = trim(substr($0, index($0, ":") + 1))
            }
            in_dev && /^[ \t]*Configured Memory Speed:/ {
                v = trim(substr($0, index($0, ":") + 1))
                if (v ~ /^[0-9]+/) cspd = v
            }
            in_dev && /^[ \t]*Speed:/ {
                v = trim(substr($0, index($0, ":") + 1))
                if (v ~ /^[0-9]+/) spd = v
            }
            in_dev && /^[ \t]*Manufacturer:/ {
                v = trim(substr($0, index($0, ":") + 1))
                if (tolower(v) !~ /^(unknown|not specified|no dimm|empty|0000|to be filled)/) mfg = v
            }
            function chan_key(l, b,   s, k) {
                s = toupper(l " " b)
                if (match(s, /CHANNEL[ _-]*[A-P0-9]/)) return substr(s, RSTART, RLENGTH)
                if (match(s, /CH[ _-]*[A-P0-9]/)) return substr(s, RSTART, RLENGTH)
                if (match(s, /DIMM[ _-]*[A-P]/)) return substr(s, RSTART, RLENGTH)
                if (match(s, /[A-H][0-9]$/)) return substr(s, RSTART, 1)
                return ""
            }
            function flush_dev(   spec, eff_spd, rn, cn, ck) {
                tot++
                if (sz == "" || tolower(sz) ~ /^(no module|none|empty|not installed)/) return
                used++
                ck = chan_key(loc, bloc)
                if (ck != "" && !(ck in seen_ch)) { seen_ch[ck] = 1; n_ch++ }
                eff_spd = (cspd != "" ? cspd : spd)
                sub(/ MT\/s/, "MT/s", eff_spd); sub(/ MHz/, "MHz", eff_spd)
                rn = spd + 0; cn = cspd + 0
                if (rn > 0 && cn > 0 && cn < rn) {
                    fnote = (lang == "en" ? sprintf("Downclocked %d->%dMT/s", rn, cn) : sprintf("降频 %d->%dMT/s", rn, cn))
                }
                spec = sz
                if (tp != "" && tolower(tp) != "unknown") spec = spec " " tp
                if (eff_spd != "") spec = spec " " eff_spd
                if (mfg != "") spec = spec " " mfg
                if (!(spec in cnt)) order[++n_ord] = spec
                cnt[spec]++
            }
            END {
                if (in_dev) flush_dev()
                out = ""
                for (i = 1; i <= n_ord; i++) {
                    k = order[i]
                    if (out != "") out = out "; "
                    out = out sprintf("%dx %s", cnt[k], k)
                }
                printf "%d|%d|%d|%s|%s\n", used + 0, tot + 0, n_ch + 0, fnote, out
            }' <<<"$dmi_mem")
        fi
    fi

    {
        printf 'ecc_type=%s\n' "$ecc_type"
        printf 'slots_used=%s\n' "$slots_used"
        printf 'slots_total=%s\n' "$slots_total"
        printf 'channels_used=%s\n' "$channels_used"
        printf 'freq_note=%s\n' "$freq_note"
        printf 'edac_present=%s\n' "$edac_present"
        printf 'edac_ce=%s\n' "$edac_ce"
        printf 'edac_ue=%s\n' "$edac_ue"
        printf 'dimm_summary=%s\n' "$dimm_summary"
    } >"$out_file"
}

# Parse a single smartctl -a output (supports NVMe, SATA SSD, SATA HDD & Enterprise SAS!)
# Emits: media|model|cap|serial|health|life_pct|temp_c|poh|cycles|read_bytes|write_bytes|defects|extra
parse_smartctl_text() {
    local dev_hint="$1" rota_hint="$2" size_hint="$3" raw_txt="$4"
    LC_ALL=C awk -v DEV="$dev_hint" -v ROTA="$rota_hint" -v SZH="$size_hint" '
    function trim(s) { gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s); gsub(/[ \t]+/, " ", s); return s }
    function strip_comma(s,   r) { r = s; gsub(/,/, "", r); return r }
    BEGIN {
        media = ""; model = ""; cap = ""; serial = ""; health = ""
        life = ""; temp = ""; poh = ""; cycles = ""
        r_bytes = 0; w_bytes = 0; defects = 0; extra = ""
        sect_sz = 512; is_nvme = 0; is_sas = 0; in_ata_tbl = 0
        if (DEV ~ /nvme/) { is_nvme = 1; media = "NVMe" }
    }
    /SMART\/Health Information \(NVMe Log/ || /Total NVM Capacity:/ || /NVMe Version:/ {
        is_nvme = 1; media = "NVMe"
    }
    /Transport protocol:[ \t]*SAS/ {
        is_sas = 1
    }
    /^(Device Model|Model Number|Product):/ {
        v = trim(substr($0, index($0, ":") + 1))
        if (v != "" && model == "") model = v
    }
    /^Vendor:/ {
        vend = trim(substr($0, index($0, ":") + 1))
    }
    /^Serial [Nn]umber:/ {
        serial = trim(substr($0, index($0, ":") + 1))
    }
    /^(Total NVM Capacity|User Capacity):/ {
        if (match($0, /\[[^]]+\]/)) {
            cap = trim(substr($0, RSTART + 1, RLENGTH - 2))
        }
    }
    /^Sector Sizes?:/ {
        if (match($0, /[0-9]+ bytes logical/)) {
            s_tok = substr($0, RSTART, RLENGTH)
            sub(/ bytes.*/, "", s_tok)
            if (s_tok + 0 > 0) sect_sz = s_tok + 0
        }
    }
    /^Rotation Rate:/ {
        v = trim(substr($0, index($0, ":") + 1))
        if (tolower(v) ~ /solid state/) {
            if (!is_nvme) media = (is_sas ? "SAS-SSD" : "SSD")
        } else if (match(v, /[0-9]+/)) {
            rpm = substr(v, RSTART, RLENGTH) "RPM"
            if (!is_nvme) media = (is_sas ? "SAS-HDD" : "HDD")
            extra = rpm
        }
    }
    /^SATA Version is:/ {
        if (match($0, /[0-9]+\.[0-9]+ Gb\/s/)) {
            sata_spd = substr($0, RSTART, RLENGTH)
            if (extra == "") extra = "SATA " sata_spd
        }
    }
    /SMART overall-health self-assessment test result:|SMART Health Status:/ {
        u = toupper($0)
        if (u ~ /PASSED|OK/) health = "PASSED"
        else if (u ~ /FAILED/) health = "FAILED"
    }
    # NVMe fields
    is_nvme && /^Temperature:/ {
        if (match($0, /[0-9]+[ \t]*Celsius/)) {
            t_s = substr($0, RSTART, RLENGTH); sub(/[^0-9].*/, "", t_s); temp = t_s
        }
    }
    is_nvme && /^Percentage Used:/ {
        if (match($0, /[0-9]+%/)) {
            pu = substr($0, RSTART, RLENGTH - 1) + 0
            rem = 100 - pu
            if (rem < 0) rem = 0
            life = rem
        }
    }
    is_nvme && /^Power Cycles:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v ~ /^[0-9]+/) { sub(/[^0-9].*/, "", v); cycles = v }
    }
    is_nvme && /^Power On Hours:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v ~ /^[0-9]+/) { sub(/[^0-9].*/, "", v); poh = v }
    }
    is_nvme && /^Data Units Read:/ {
        line = $0; sub(/\[.*/, "", line)
        v = strip_comma(trim(substr(line, index(line, ":") + 1)))
        if (v + 0 > 0) r_bytes = (v + 0) * 512000.0
    }
    is_nvme && /^Data Units Written:/ {
        line = $0; sub(/\[.*/, "", line)
        v = strip_comma(trim(substr(line, index(line, ":") + 1)))
        if (v + 0 > 0) w_bytes = (v + 0) * 512000.0
    }
    is_nvme && /^Media and Data Integrity Errors:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v + 0 > 0) defects += (v + 0)
    }
    is_nvme && /^Available Spare:/ {
        if (match($0, /[0-9]+%/)) {
            sp = substr($0, RSTART, RLENGTH - 1) + 0
            nvme_spare = sp
        }
    }
    is_nvme && /^Unsafe Shutdowns:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v + 0 > 0) nvme_unsafe = v + 0
    }
    is_nvme && /^(Warning|Critical)[ \t]+Comp\.[ \t]+Temp\.[ \t]+Time:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v + 0 > 0) nvme_hot_min += (v + 0)
    }
    # SAS fields
    !is_nvme && /^Current Drive Temperature:/ {
        if (match($0, /[0-9]+[ \t]*C/)) {
            t_s = substr($0, RSTART, RLENGTH); sub(/[^0-9].*/, "", t_s); if (temp == "") temp = t_s
        }
    }
    !is_nvme && /Accumulated power on time, hours:minutes/ {
        v = trim(substr($0, index($0, "minutes") + 7))
        sub(/^[: \t]+/, "", v)
        if (match(v, /^[0-9]+/)) poh = substr(v, RSTART, RLENGTH)
    }
    !is_nvme && /Accumulated start-stop cycles:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v ~ /^[0-9]+$/) cycles = v
    }
    !is_nvme && /Elements in grown defect list:/ {
        v = strip_comma(trim(substr($0, index($0, ":") + 1)))
        if (v + 0 > 0) defects += (v + 0)
    }
    !is_nvme && /^(read|write):/ && NF >= 8 {
        # SAS Error counter log: read/write: ... Gigabytes_processed ($7) Uncorrected_errors ($8)
        gb_proc = $(NF - 1) + 0
        unc_err = $NF + 0
        if ($1 == "read:" && gb_proc > 0 && r_bytes == 0) r_bytes = gb_proc * 1000000000.0
        if ($1 == "write:" && gb_proc > 0 && w_bytes == 0) w_bytes = gb_proc * 1000000000.0
        if (unc_err > 0) defects += unc_err
    }
    # ATA SMART table
    /^ID# ATTRIBUTE_NAME/ { in_ata_tbl = 1; next }
    in_ata_tbl && NF == 0 { in_ata_tbl = 0 }
    in_ata_tbl && $1 ~ /^[0-9]+$/ && NF >= 10 {
        id = $1 + 0
        aname = $2
        val_norm = $4 + 0
        raw_str = $10
        raw_num_s = raw_str
        sub(/[^0-9].*/, "", raw_num_s)
        raw_num = raw_num_s + 0

        if (id == 9 && poh == "") poh = raw_num
        else if (id == 12 && cycles == "") cycles = raw_num
        else if ((id == 194 || id == 190) && temp == "" && raw_num > 0 && raw_num < 120) temp = raw_num
        else if (id == 5 || id == 197 || id == 198) {
            if (raw_num > 0 && raw_num < 1000000) defects += raw_num
        }
        else if (id == 187 && tolower(aname) ~ /uncorrect/) {
            if (raw_num > 0 && raw_num < 1000000) defects += raw_num
        }
        # SATA SSD Remaining Life % (Normalized VALUE vs RAW vendor awareness!)
        else if (id == 233 && tolower(aname) ~ /wearout|life/) {
            if (val_norm >= 1 && val_norm <= 100) life = val_norm
        }
        else if ((id == 169 || id == 202 || id == 231) && life == "") {
            if (raw_num >= 1 && raw_num <= 100 && tolower(aname) ~ /remain|life/) life = raw_num
            else if (val_norm >= 1 && val_norm <= 100) life = val_norm
        }
        else if ((id == 173 || id == 177) && life == "" && tolower(aname) ~ /wear/) {
            if (val_norm >= 1 && val_norm <= 100) life = val_norm
        }
        # SATA SSD Host Writes / Reads (32MiB Intel vs GiB vs 512B LBA)
        if (id == 241 || id == 225 || id == 246) {
            mult = sect_sz
            al = tolower(aname)
            if (al ~ /32mib/) mult = 33554432.0
            else if (al ~ /gib|gb/) mult = 1073741824.0
            else if (al ~ /mib|mb/) mult = 1048576.0
            else if (id == 225 && al !~ /lba/) mult = 33554432.0
            if (raw_num > 0 && (w_bytes == 0 || id == 241)) w_bytes = raw_num * mult
        }
        if (id == 242 || id == 247) {
            mult = sect_sz
            al = tolower(aname)
            if (al ~ /32mib/) mult = 33554432.0
            else if (al ~ /gib|gb/) mult = 1073741824.0
            else if (al ~ /mib|mb/) mult = 1048576.0
            if (raw_num > 0) r_bytes = raw_num * mult
        }
    }
    END {
        if (vend != "" && model != "" && index(tolower(model), tolower(vend)) == 0 && vend != "ATA") {
            model = vend " " model
        }
        if (media == "") {
            if (ROTA == "1") media = (is_sas ? "SAS-HDD" : "HDD")
            else media = (is_sas ? "SAS-SSD" : "SSD")
        }
        if (is_nvme) {
            if (nvme_spare != "" && nvme_spare + 0 < 100) {
                extra = (extra != "" ? extra " · " : "") "Spare:" nvme_spare "%"
            }
            if (nvme_hot_min + 0 > 0) {
                extra = (extra != "" ? extra " · " : "") "Hot:" nvme_hot_min "m"
            }
            if (nvme_unsafe + 0 > 0) {
                extra = (extra != "" ? extra " · " : "") "Unsafe:" nvme_unsafe
            }
        }
        printf "%s|%s|%s|%s|%s|%s|%s|%s|%s|%.0f|%.0f|%d|%s\n", \
            media, model, cap, serial, health, life, temp, poh, cycles, r_bytes, w_bytes, defects, extra
    }' <<<"$raw_txt"
}

# Enumerate physical/virtual kernel disk devices (lsblk primary -> pure /sys/block fallback when util-linux is absent)
_list_kernel_disks() {
    local got=0
    if command -v lsblk >/dev/null 2>&1; then
        local out
        out=$(lsblk -dn -o NAME,ROTA,SIZE,TYPE -b 2>/dev/null | awk '$4=="disk" && $3+0 >= 67108864 {print $1, $2, $3}')
        if [[ -n "$out" ]]; then
            printf '%s\n' "$out"
            got=1
        fi
    fi
    if ((got == 0)) && [[ -d /sys/block ]]; then
        local sb bname sectors rota sz_b
        for sb in /sys/block/*; do
            [[ -d "$sb" ]] || continue
            bname="${sb##*/}"
            case "$bname" in
                loop*|ram*|zram*|sr*|fd*|zd*|dm-*|md*|nbd*) continue ;;
            esac
            [[ -r "$sb/size" ]] || continue
            sectors=$(cat "$sb/size" 2>/dev/null || echo 0)
            [[ "$sectors" =~ ^[0-9]+$ ]] || continue
            sz_b=$((sectors * 512))
            ((sz_b >= 67108864)) || continue
            rota=0
            [[ -r "$sb/queue/rotational" ]] && rota=$(cat "$sb/queue/rotational" 2>/dev/null || echo 0)
            [[ "$rota" =~ ^[01]$ ]] || rota=0
            printf '%s %s %s\n' "$bname" "$rota" "$sz_b"
        done
    fi
}
# Classify block device media type accurately, preventing virtual block devices
# (e.g. QEMU HARDDISK / VirtIO-SCSI / VMware PVSCSI / Hyper-V StorVSC / GCP / OCI with rotational=1)
# from being falsely labeled as physical spinning HDDs.
# Args: <bname> <rota> <vendor_model_str> <sysfs_dev_realpath>
classify_disk_media_type() {
    local bname="$1" rota="${2:-0}" full_m="${3:-}" dev_path="${4:-}"
    local ml="${full_m,,}" pl="${dev_path,,}"
    if [[ "$bname" == vd* || "$ml" == *"virtio"* ]]; then
        printf 'VirtIO'
    elif [[ "$bname" == sd* && "$pl" == *"/virtio"* ]]; then
        printf 'VirtIO-SCSI'
    elif [[ "$bname" == xvd* || "$pl" =~ (vmbus|hv_storvsc|vmw_pvscsi|/xen) ]] || \
         [[ "$ml" =~ (qemu|vmware|virtual|vbox|virtualbox|msft|hyper-v|xen|bochs|persistentdisk|blockvolume|linode|google) ]]; then
        printf 'vDisk'
    elif [[ "$bname" == nvme* ]]; then
        printf 'NVMe'
    elif [[ "$rota" == "1" ]]; then
        printf 'HDD'
    else
        printf 'SSD'
    fi
}

# Collect all physical drives & SMART health (penetrates Direct NVMe/SATA/SAS + MegaRAID / HP SmartArray)
collect_disks_smart() {
    local is_dedicated="$1" out_file="$2"
    : >"$out_file"

    local smart_bin=""
    if command -v smartctl >/dev/null 2>&1 || [[ $is_dedicated -eq 1 ]]; then
        smart_bin=$(resolve_smartctl_bin 2>/dev/null || true)
    fi

    declare -A seen_serials=()
    local name rota size_b dev model_sys vend_sys cap_fmt parsed dev_realpath

    # 1. Standard kernel block devices (NVMe / SATA / SAS / VirtIO)
    while read -r name rota size_b; do
        [[ -z "$name" ]] && continue
        case "$name" in
            loop*|ram*|zram*|sr*|fd*|zd*|dm-*|md*) continue ;;
        esac
        dev="/dev/$name"
        cap_fmt=$(fmt_dec_bytes "$size_b")
        [[ -z "$cap_fmt" ]] && cap_fmt=$(fmt_iec_bytes "$size_b")

        dev_realpath=""
        [[ -e "/sys/block/$name/device" ]] && dev_realpath=$(readlink -f "/sys/block/$name/device" 2>/dev/null || true)

        local nvme_pcie=""
        if [[ "$name" == nvme* && -e "/sys/block/$name/device" ]]; then
            IFS='|' read -r nvme_pcie _ _ <<<"$(read_pci_link_info "/sys/block/$name/device")"
        fi

        model_sys=""
        vend_sys=""
        [[ -r "/sys/block/$name/device/vendor" ]] && vend_sys=$(clean_dmi_str "$(cat "/sys/block/$name/device/vendor" 2>/dev/null)")
        [[ -r "/sys/block/$name/device/model" ]] && model_sys=$(clean_dmi_str "$(cat "/sys/block/$name/device/model" 2>/dev/null)")
        [[ "$vend_sys" == "ATA" ]] && vend_sys=""
        if [[ -n "$vend_sys" && -n "$model_sys" && "${model_sys,,}" == "${vend_sys,,}"* ]]; then
            vend_sys=""
        fi
        local full_m="${vend_sys}${vend_sys:+ }${model_sys}"
        full_m=$(printf '%s' "$full_m" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
        local pre_media
        pre_media=$(classify_disk_media_type "$name" "$rota" "$full_m" "$dev_realpath")

        if [[ -n "$smart_bin" && $(id -u) -eq 0 && ! "$pre_media" =~ ^(VirtIO|VirtIO-SCSI|vDisk)$ ]]; then
            local s_txt
            s_txt=$("$smart_bin" -a "$dev" 2>/dev/null || true)
            # OVH and several bare-metal providers ship drives with ATA SMART Disabled by default; enable it cleanly
            if [[ -n "$s_txt" ]] && grep -qiE 'SMART support is:[[:space:]]*Disabled|SMART Disabled\. Use option -s' <<<"$s_txt"; then
                s_txt=$("$smart_bin" -s on -a "$dev" 2>/dev/null || printf '%s' "$s_txt")
            fi
            # Skip pure virtual QEMU/VirtIO/VMware/Hyper-V/VBox/GCP/OCI block stubs or hardware RAID logical volumes
            if [[ -n "$s_txt" ]] && ! grep -qiE 'QEMU|VirtIO|VBOX HARDDISK|VirtualBox|VMware|Virtual [SD]|Virtual disk|Msft|PersistentDisk|BlockVolume|Xen|Bochs|LOGICAL VOLUME|VIRTUAL DRIVE|PERC H[0-9]|MR9[0-9]{3}' <<<"$s_txt"; then
                parsed=$(parse_smartctl_text "$name" "$rota" "$size_b" "$s_txt")
                local p_media p_model p_cap p_ser p_hlth p_life p_tmp p_poh p_cyc p_rb p_wb p_def p_ext
                IFS='|' read -r p_media p_model p_cap p_ser p_hlth p_life p_tmp p_poh p_cyc p_rb p_wb p_def p_ext <<<"$parsed"
                if [[ -n "$p_model" || -n "$p_poh" || -n "$p_hlth" ]]; then
                    if [[ -n "$p_ser" ]]; then
                        [[ -n "${seen_serials[$p_ser]:-}" ]] && continue
                        seen_serials["$p_ser"]=1
                    fi
                    [[ -z "$p_cap" ]] && p_cap="$cap_fmt"
                    if [[ -n "$nvme_pcie" ]]; then
                        p_ext="${nvme_pcie}${p_ext:+ · $p_ext}"
                    fi
                    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
                        "$name" "$p_media" "${p_model:-Disk}" "$p_cap" "$p_ser" "$p_hlth" \
                        "$p_life" "$p_tmp" "$p_poh" "$p_cyc" "$p_rb" "$p_wb" "$p_def" "$p_ext" >>"$out_file"
                    continue
                fi
            fi
        fi

        # Fallback to sysfs & bus-aware classification when smartctl is unavailable or device is virtual
        printf '%s|%s|%s|%s|||||||0|0|0|%s\n' "$name" "$pre_media" "${full_m:-Virtual Disk}" "$cap_fmt" "$nvme_pcie" >>"$out_file"
    done < <(_list_kernel_disks)

    # 2. Hardware RAID Controller Passthrough (MegaRAID / HP SmartArray cciss via smartctl --scan-open)
    if [[ $is_dedicated -eq 1 && -n "$smart_bin" && $(id -u) -eq 0 ]]; then
        local scan_dev scan_dtype s_txt parsed
        while read -r scan_dev _ scan_dtype _; do
            [[ -n "$scan_dev" && "$scan_dtype" =~ ^(megaraid|cciss|sat\+megaraid|aacraid|areca), ]] || continue
            s_txt=$("$smart_bin" -a -d "$scan_dtype" "$scan_dev" 2>/dev/null || true)
            [[ -n "$s_txt" ]] || continue
            parsed=$(parse_smartctl_text "$scan_dtype" "0" "0" "$s_txt")
            local p_media p_model p_cap p_ser p_hlth p_life p_tmp p_poh p_cyc p_rb p_wb p_def p_ext
            IFS='|' read -r p_media p_model p_cap p_ser p_hlth p_life p_tmp p_poh p_cyc p_rb p_wb p_def p_ext <<<"$parsed"
            [[ -z "$p_model" && -z "$p_poh" ]] && continue
            if [[ -n "$p_ser" ]]; then
                [[ -n "${seen_serials[$p_ser]:-}" ]] && continue
                seen_serials["$p_ser"]=1
            fi
            printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
                "$scan_dtype" "$p_media" "${p_model:-RAID Disk}" "$p_cap" "$p_ser" "$p_hlth" \
                "$p_life" "$p_tmp" "$p_poh" "$p_cyc" "$p_rb" "$p_wb" "$p_def" "$p_ext" >>"$out_file"
        done < <("$smart_bin" --scan-open 2>/dev/null | awk '!/^#/ && NF>=3 {print $1, $2, $3, $4}')
    fi
}

# ==============================================================================
# DRAM Bandwidth, L1/L2/L3/DRAM Cache Latency Ladder & vCPU Wakeup Jitter Probe
# Cascade: Embedded freestanding x86_64 ELF -> cc/gcc ANSI C -> sysbench -> python3
# ==============================================================================
run_memory_benchmark() {
    local avail_kb="$1" out_file="$2"
    local live_av=0
    IFS='|' read -r _ live_av _ _ <<<"$(read_live_mem_kb)"
    ((live_av > 0)) && avail_kb=$live_av

    # Adaptive physical RAM working set (2 buffers = 2 * mb total RAM touched; penetrates large L3 caches & KSM/Zswap)
    local mb=128
    if ((avail_kb > 0 && avail_kb < 131072)); then
        mb=16
    elif ((avail_kb > 0 && avail_kb < 262144)); then
        mb=32
    elif ((avail_kb > 0 && avail_kb < 524288)); then
        mb=64
    elif ((avail_kb >= 8388608)); then
        mb=1024
    elif ((avail_kb >= 4194304)); then
        mb=512
    elif ((avail_kb >= 1572864)); then
        mb=256
    fi

    local res="" method=""
    local arch
    arch=$(detect_host_arch)

    # Tier 1: Embedded zero-dependency freestanding x86_64 static ELF
    if [[ "$arch" == "x86_64" && "$(uname -s)" == "Linux" ]]; then
        local mbin="$BIN_ROOT/memprobe_x64"
        printf '%s' "$MEMPROBE_X86_64_GZ_B64" | tr -d ' \n\r' | base64 -d 2>/dev/null | gzip -dc >"$mbin" 2>/dev/null || true
        chmod +x "$mbin" 2>/dev/null || true
        if [[ -x "$mbin" ]]; then
            res=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; exec "$mbin" "$mb") 2>/dev/null || true )
            if [[ "$res" =~ ^[0-9]+(\.[0-9]+)?(\|[0-9]+(\.[0-9]+)?){3,8}$ ]]; then
                method="native-elf"
            else
                res=""
            fi
        fi
        rm -f "$mbin" 2>/dev/null || true
    fi

    # Tier 2: Portable ANSI C compiled on-the-fly via gcc/cc (aarch64, riscv64, armv7, etc.)
    if [[ -z "$res" ]] && { command -v gcc >/dev/null 2>&1 || command -v cc >/dev/null 2>&1; }; then
        local cc_bin="cc"
        command -v gcc >/dev/null 2>&1 && cc_bin="gcc"
        local csrc="$WORK_ROOT/memprobe.c" cbin="$BIN_ROOT/memprobe_cc"
        cat <<'CEOF' >"$csrc"
#define _POSIX_C_SOURCE 200112L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static uint64_t now_ns(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (uint64_t)t.tv_sec*1000000000ULL+(uint64_t)t.tv_nsec;}
static double chase(uint64_t*a,uint32_t*pm,size_t sp,size_t st,volatile uint64_t*sk){
    size_t nn=sp/64; if(nn<16||!pm) return 0.0;
    for(size_t i=0;i<nn;i++) pm[i]=(uint32_t)i;
    uint64_t r=0x9E3779B97F4A7C15ULL^(uint64_t)sp;
    for(size_t i=nn-1;i>0;i--){r^=r>>12;r^=r<<25;r^=r>>27;size_t j=(size_t)((r*0x2545F4914F6CDD1DULL)%i);uint32_t t=pm[i];pm[i]=pm[j];pm[j]=t;}
    for(size_t i=0;i<nn-1;i++) a[(size_t)pm[i]*8]=(uint64_t)pm[i+1]*8;
    a[(size_t)pm[nn-1]*8]=(uint64_t)pm[0]*8;
    size_t ix=0; for(size_t w=0;w<nn;w++) ix=(size_t)a[ix];
    size_t lp=st/8; if(lp<1) lp=1;
    uint64_t t0=now_ns();
    for(size_t s=0;s<lp;s++){ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];ix=(size_t)a[ix];}
    uint64_t dt=now_ns()-t0; *sk^=ix; return (double)dt/(double)(lp*8);
}
static int cmp_d(const void*x,const void*y){double a=*(const double*)x,b=*(const double*)y;return (a>b)-(a<b);}
int main(int c,char**v){
    size_t mb=(c>1&&atol(v[1])>=16&&atol(v[1])<=2048)?(size_t)atol(v[1]):128,b=mb*1048576ULL,w=b/8;
    uint64_t *a=malloc(b),*d=malloc(b); if(!a||!d) return 1;
    uint64_t rng=0x9E3779B97F4A7C15ULL^(uint64_t)b;
    for(size_t i=0;i<w;i+=4){
        rng^=rng>>12;rng^=rng<<25;rng^=rng>>27;
        uint64_t r1=rng*0x2545F4914F6CDD1DULL,r2=r1^((uint64_t)i*0xBF58476D1CE4E5B9ULL);
        a[i]=r1;a[i+1]=~r2;a[i+2]=r1^0xA5A55A5AA5A55A5AULL;a[i+3]=r2+(uint64_t)i;
        d[i]=~r1;d[i+1]=r2;d[i+2]=r2^0x5A5AA5A55A5AA5A5ULL;d[i+3]=r1+(uint64_t)i;
    }
    uint64_t t0=now_ns(),dt=0; size_t p=0;
    do{volatile uint64_t*q=a;uint64_t x=0x123456789ABCDEF0ULL+p*0x9E3779B97F4A7C15ULL;for(size_t i=0;i<w;i+=4){uint64_t m=x^(uint64_t)i;q[i]=m;q[i+1]=~m;q[i+2]=m+0x55AA55AA55AA55AAULL;q[i+3]=m^0xAA55AA55AA55AA55ULL;}p++;dt=now_ns()-t0;}while(dt<650000000ULL&&p<64);
    double wm=(mb*p*1e9)/(dt?dt:1);
    t0=now_ns();p=0;volatile uint64_t sk=0;
    do{uint64_t s0=0,s1=0,s2=0,s3=0;for(size_t i=0;i<w;i+=4){s0+=a[i];s1+=a[i+1];s2+=a[i+2];s3+=a[i+3];}sk^=(s0+s1+s2+s3);p++;dt=now_ns()-t0;}while(dt<650000000ULL&&p<64);
    double rm=(mb*p*1e9)/(dt?dt:1);
    t0=now_ns();p=0;
    do{memcpy(d,a,b);a[p%w]^=sk;p++;dt=now_ns()-t0;}while(dt<650000000ULL&&p<64);
    double cm=(mb*p*1e9)/(dt?dt:1);
    size_t dmb=(mb>=256?256:(mb>=128?128:(mb>=64?64:mb))),l3mb=mb>=8?8:mb,nn=(dmb*1048576ULL)/64;
    uint32_t*pm=malloc(nn*4);
    double l1=chase(a,pm,16384ULL,16000000ULL,&sk);
    double l2=chase(a,pm,262144ULL,10000000ULL,&sk);
    double l3=chase(a,pm,l3mb*1048576ULL,5000000ULL,&sk);
    double dr=chase(a,pm,dmb*1048576ULL,4500000ULL,&sk);
    free(pm);
    double jt[480]; size_t jc=0; struct timespec rq={0,500000L};
    for(size_t k=0;k<484;k++){uint64_t s=now_ns();nanosleep(&rq,NULL);uint64_t e=now_ns()-s;if(k>=4)jt[jc++]=(e>500000ULL?(e-500000ULL):0ULL)/1000.0;}
    qsort(jt,jc,sizeof(double),cmp_d);
    printf("%.1f|%.1f|%.1f|%.1f|%.1f|%.1f|%.1f|%.1f|%.1f\n",wm,rm,cm,dr,l1,l2,l3,jt[jc/2],jt[(jc*99)/100]);
    free(a);free(d);return 0;
}
CEOF
        if "$cc_bin" -O3 "$csrc" -o "$cbin" 2>/dev/null && [[ -x "$cbin" ]]; then
            res=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; exec "$cbin" "$mb") 2>/dev/null || true )
            [[ "$res" == *"|"* ]] && method="native-cc" || res=""
        fi
        rm -f "$csrc" "$cbin" 2>/dev/null || true
    fi

    # Tier 3: Host sysbench memory if installed
    if [[ -z "$res" ]] && command -v sysbench >/dev/null 2>&1; then
        local sb_w sb_r sb_l out
        out=$(sysbench memory --memory-block-size=1M --memory-total-size=64G --memory-oper=write --memory-access-mode=seq --time=2 run 2>/dev/null || true)
        sb_w=$(awk -F'[()]' '/MiB\/sec/ {split($2,a," "); print a[1]; exit}' <<<"$out")
        out=$(sysbench memory --memory-block-size=1M --memory-total-size=64G --memory-oper=read --memory-access-mode=seq --time=2 run 2>/dev/null || true)
        sb_r=$(awk -F'[()]' '/MiB\/sec/ {split($2,a," "); print a[1]; exit}' <<<"$out")
        out=$(sysbench memory --memory-block-size=64 --memory-total-size=64G --memory-oper=read --memory-access-mode=rnd --time=2 run 2>/dev/null || true)
        sb_l=$(awk '/total time:/ {gsub(/s/,"",$3); t=$3} /total number of events:/ {n=$5} END {if (t>0 && n>0) printf "%.1f", (t/n)*1e9}' <<<"$out")
        if [[ -n "$sb_w" && -n "$sb_r" ]]; then
            res="${sb_w}|${sb_r}|${sb_w}|${sb_l:-0}|0.0|0.0|0.0|0.0|0.0"
            method="sysbench"
        fi
    fi

    # Tier 4: Python3 ctypes libc SIMD memset/memmove + wakeup jitter fallback
    if [[ -z "$res" ]] && command -v python3 >/dev/null 2>&1; then
        res=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; exec python3 -B - "$mb") 2>/dev/null <<'PYEOF' || true
import ctypes, os, sys, time
mb = int(sys.argv[1]) if len(sys.argv) > 1 else 64
sz = mb * 1024 * 1024
a = (ctypes.c_char * sz)()
b = (ctypes.c_char * sz)()
pa, pb = ctypes.addressof(a), ctypes.addressof(b)
seed = os.urandom(65536)
ps = ctypes.c_char_p(seed)
for off in range(0, sz, 65536):
    chunk = min(65536, sz - off)
    ctypes.memmove(pa + off, ps, chunk)
    ctypes.memmove(pb + off, ps, chunk)
    a[off] = off & 0xff
    b[off] = (off ^ 0xa5) & 0xff
t0 = time.monotonic(); p = 0
while time.monotonic() - t0 < 0.6 and p < 64:
    ctypes.memset(pa, (p + 0x5a) & 0xff, sz); p += 1
wm = (mb * p) / max(time.monotonic() - t0, 1e-6)
t0 = time.monotonic(); p = 0
while time.monotonic() - t0 < 0.6 and p < 64:
    ctypes.memmove(pb, pa, sz); p += 1
cm = (mb * p) / max(time.monotonic() - t0, 1e-6)
jt = []
for k in range(304):
    s = time.monotonic_ns()
    time.sleep(0.0005)
    ov = max(0, (time.monotonic_ns() - s) - 500000) / 1000.0
    if k >= 4:
        jt.append(ov)
jt.sort()
p50 = jt[len(jt)//2] if jt else 0.0
p99 = jt[(len(jt)*99)//100] if jt else 0.0
print(f"{wm:.1f}|{cm * 1.15:.1f}|{cm:.1f}|0.0|0.0|0.0|0.0|{p50:.1f}|{p99:.1f}")
PYEOF
        )
        [[ "$res" == *"|"* ]] && method="python3-ctypes" || res=""
    fi

    local w_mbs="" r_mbs="" c_mbs="" lat_ns="" l1_ns="" l2_ns="" l3_ns="" jit_p50="" jit_p99=""
    if [[ -n "$res" ]]; then
        IFS='|' read -r w_mbs r_mbs c_mbs lat_ns l1_ns l2_ns l3_ns jit_p50 jit_p99 <<<"$res"
    fi
    {
        printf 'method=%s\n' "$method"
        printf 'buffer_mb=%s\n' "$mb"
        printf 'working_set_mb=%s\n' "$((mb * 2))"
        printf 'write_mbs=%s\n' "$w_mbs"
        printf 'read_mbs=%s\n' "$r_mbs"
        printf 'copy_mbs=%s\n' "$c_mbs"
        printf 'latency_ns=%s\n' "$lat_ns"
        printf 'l1_ns=%s\n' "$l1_ns"
        printf 'l2_ns=%s\n' "$l2_ns"
        printf 'l3_ns=%s\n' "$l3_ns"
        printf 'jit_p50_us=%s\n' "$jit_p50"
        printf 'jit_p99_us=%s\n' "$jit_p99"
    } >"$out_file"
}

# Inspect underlying block device queue attributes (TRIM/Discard & I/O Scheduler)
inspect_block_queue_features() {
    local part_dev="$1"
    local pk="" bname="" trim_ok=-1 sched=""
    if [[ "$part_dev" == /dev/* ]] && command -v lsblk >/dev/null 2>&1; then
        pk=$(lsblk -ndo PKNAME "$part_dev" 2>/dev/null | head -n 1 || true)
    fi
    if [[ -z "$pk" && "$part_dev" == /dev/* ]]; then
        bname="${part_dev#/dev/}"
        if [[ "$bname" =~ ^(nvme[0-9]+n[0-9]+)p[0-9]+$ ]]; then
            pk="${BASH_REMATCH[1]}"
        elif [[ "$bname" =~ ^([a-z]+)([0-9]+)$ && "${BASH_REMATCH[1]}" != "md" && "${BASH_REMATCH[1]}" != "dm" ]]; then
            pk="${BASH_REMATCH[1]}"
        else
            pk="$bname"
        fi
    fi
    if [[ -n "$pk" && ! -d "/sys/block/$pk/queue" && -d "/sys/block/$bname/queue" ]]; then
        pk="$bname"
    fi
    if [[ -n "$pk" && -d "/sys/block/$pk" ]]; then
        local qdir="/sys/block/$pk/queue"
        if [[ -r "$qdir/discard_granularity" ]]; then
            local dg
            dg=$(cat "$qdir/discard_granularity" 2>/dev/null || echo 0)
            if [[ "$dg" =~ ^[0-9]+$ ]] && ((dg > 0)); then
                trim_ok=1
            else
                trim_ok=0
            fi
        fi
        if [[ -r "$qdir/scheduler" ]]; then
            sched=$(awk '{for(i=1;i<=NF;i++) if($i ~ /^\[.*\]$/){gsub(/\[|\]/,"",$i); print $i; exit}}' "$qdir/scheduler" 2>/dev/null || true)
            [[ -z "$sched" ]] && sched=$(tr -d ' \n\r' <"$qdir/scheduler" 2>/dev/null || true)
        fi
    fi
    printf '%s|%s\n' "$trim_ok" "$sched"
}

# ==============================================================================
# Multi-Disk Deduplicated FIO 4-Scenario Disk I/O Benchmark (Up to 8 GiB Real-Disk Commit)
#   - Deduplicates mounted partitions by underlying physical leaf block device(s) / ZFS pool
#   - Adaptive file sizing up to 8 GiB (>= 14 GiB free + fast write pre-probe)
#   - Double HDD / Stone-Disk protection (SMART/sysfs pre-check + 1s write-speed circuit breaker)
#   - Enforces --end_fsync=1 on write workloads & Btrfs NOCOW (+C) for true disk commit speed
# ==============================================================================

# Compute adaptive FIO test file size (MiB) from free KiB, HDD flag, pre-probe write MB/s, live RAM KiB & O_DIRECT flag
compute_adaptive_fio_size_mb() {
    local avail_kb="${1:-0}" is_hdd="${2:-0}" probe_w_mbs="${3:-0}" live_ram_kb="${4:-0}" direct_flag="${5:-1}"
    [[ "$avail_kb" =~ ^[0-9]+$ ]] || avail_kb=0
    [[ "$live_ram_kb" =~ ^[0-9]+$ ]] || live_ram_kb=0

    # When O_DIRECT is unavailable on low-RAM containers (<384 MiB free), keep buffered file at 256 MiB to prevent PageCache OOM
    if [[ "$direct_flag" == "0" ]] && ((live_ram_kb > 0 && live_ram_kb < 393216)); then
        printf '256'
        return 0
    fi

    # Physical HDD protection: never allocate multi-GiB files on spinning rust
    if [[ "$is_hdd" == "1" ]]; then
        if ((avail_kb >= 1572864)) && LC_ALL=C awk -v w="${probe_w_mbs:-0}" 'BEGIN { exit !(w + 0 >= 90.0) }'; then
            printf '512'
        else
            printf '256'
        fi
        return 0
    fi

    # Practical free-space ceiling (~55-60% max ratio with >= 1.2 - 6.0 GiB guaranteed free headroom)
    local space_cap=256
    if ((avail_kb >= 14680064)); then
        space_cap=8192
    elif ((avail_kb >= 7864320)); then
        space_cap=4096
    elif ((avail_kb >= 4194304)); then
        space_cap=2048
    elif ((avail_kb >= 2306867)); then
        space_cap=1024
    elif ((avail_kb >= 1153433)); then
        space_cap=512
    fi

    # Speed-gated ceiling from 1s real-commit pre-probe (prevents 60s file-layout stalls on stone-disk VPSes)
    local speed_cap="$space_cap"
    if LC_ALL=C awk -v w="${probe_w_mbs:-0}" 'BEGIN { exit !(w + 0 > 0) }'; then
        speed_cap=$(LC_ALL=C awk -v w="$probe_w_mbs" 'BEGIN {
            v = w + 0
            if (v < 70.0) print 256
            else if (v < 140.0) print 1024
            else if (v < 300.0) print 2048
            else if (v < 700.0) print 4096
            else print 8192
        }')
    fi

    if ((speed_cap < space_cap)); then
        printf '%d' "$speed_cap"
    else
        printf '%d' "$space_cap"
    fi
}

# Resolve underlying physical leaf block device(s) & HDD flag for a mounted partition/dataset
# Output: storage_group_key|media_tag|is_hdd(0|1)
_resolve_mount_storage_group() {
    local part_dev="$1" part_fs="$2" disks_file="${3:-}"
    if [[ "$part_fs" == "zfs" && "$part_dev" != /dev/* ]]; then
        local pool="${part_dev%%/*}"
        printf 'zfs:%s|ZFS|0\n' "${pool:-zfs}"
        return 0
    fi
    if [[ "$part_dev" != /dev/* ]]; then
        printf 'fs:%s|%s|0\n' "${part_fs:-fs}" "${part_fs^^}"
        return 0
    fi

    local real_dev kname
    real_dev=$(readlink -f "$part_dev" 2>/dev/null || printf '%s' "$part_dev")
    kname="${real_dev#/dev/}"

    # Walk /sys/class/block/<kname>/slaves recursively to leaf disks (handles LVM dm-*, LUKS, mdadm)
    local -a queue=("$kname") leaves=()
    local -A visited=()
    local cur sl sname pk
    while ((${#queue[@]} > 0)); do
        cur="${queue[0]}"
        queue=("${queue[@]:1}")
        [[ -z "$cur" || -n "${visited[$cur]:-}" ]] && continue
        visited["$cur"]=1

        local has_slave=0
        if [[ -d "/sys/class/block/$cur/slaves" ]]; then
            for sl in "/sys/class/block/$cur/slaves"/*; do
                [[ -e "$sl" ]] || continue
                sname="${sl##*/}"
                queue+=("$sname")
                has_slave=1
            done
        fi
        ((has_slave == 1)) && continue

        # Strip partition suffix to base kernel disk
        pk=""
        if [[ -r "/sys/class/block/$cur/partition" ]]; then
            local pdir
            pdir=$(readlink -f "/sys/class/block/$cur" 2>/dev/null || true)
            pdir="${pdir%/*}"
            pk="${pdir##*/}"
        fi
        if [[ -z "$pk" || ! -d "/sys/block/$pk" ]]; then
            if [[ "$cur" =~ ^(nvme[0-9]+n[0-9]+)p[0-9]+$ ]]; then
                pk="${BASH_REMATCH[1]}"
            elif [[ "$cur" =~ ^(mmcblk[0-9]+)p[0-9]+$ ]]; then
                pk="${BASH_REMATCH[1]}"
            elif [[ "$cur" =~ ^([a-z]+)([0-9]+)$ && "${BASH_REMATCH[1]}" != "md" && "${BASH_REMATCH[1]}" != "dm" ]]; then
                pk="${BASH_REMATCH[1]}"
            else
                pk="$cur"
            fi
        fi
        leaves+=("$pk")
    done

    ((${#leaves[@]} == 0)) && leaves=("$kname")
    local -a sorted_leaves=()
    mapfile -t sorted_leaves < <(printf '%s\n' "${leaves[@]}" | LC_ALL=C sort -u)

    local grp_key="" is_hdd=0 media_tag="" lf d_med
    for lf in "${sorted_leaves[@]}"; do
        grp_key+="${grp_key:++}${lf}"
        d_med=""
        if [[ -n "$disks_file" && -s "$disks_file" ]]; then
            d_med=$(awk -F'|' -v d="$lf" '$1 == d {print $2; exit}' "$disks_file")
        fi
        if [[ -z "$d_med" && -d "/sys/block/$lf" ]]; then
            local lr=0 lv="" lm="" lp=""
            [[ -r "/sys/block/$lf/queue/rotational" ]] && lr=$(cat "/sys/block/$lf/queue/rotational" 2>/dev/null || echo 0)
            [[ -r "/sys/block/$lf/device/vendor" ]] && lv=$(clean_dmi_str "$(cat "/sys/block/$lf/device/vendor" 2>/dev/null)")
            [[ -r "/sys/block/$lf/device/model" ]] && lm=$(clean_dmi_str "$(cat "/sys/block/$lf/device/model" 2>/dev/null)")
            [[ -e "/sys/block/$lf/device" ]] && lp=$(readlink -f "/sys/block/$lf/device" 2>/dev/null || true)
            d_med=$(classify_disk_media_type "$lf" "$lr" "${lv}${lv:+ }${lm}" "$lp")
        fi
        [[ "$d_med" == "HDD" || "$d_med" == "SAS-HDD" ]] && is_hdd=1
        [[ -z "$media_tag" && -n "$d_med" ]] && media_tag="$d_med"
    done
    ((${#sorted_leaves[@]} > 1)) && media_tag="RAID${media_tag:+/$media_tag}"
    printf '%s|%s|%d\n' "${grp_key:-$kname}" "${media_tag:-Disk}" "$is_hdd"
}

# Discover up to 4 independent physical disk / storage-pool benchmark targets (primary system disk first)
# Output lines: test_dir|part_dev|part_fs|avail_kb|part_mnt|grp_key|media_tag|is_hdd
discover_fio_targets() {
    local disks_file="${1:-}"
    local -a targets=()
    local -A used_leaves=()

    _mark_group_leaves() {
        local gk="$1" tok
        gk="${gk#zfs:}"; gk="${gk#fs:}"
        local IFS='+'
        for tok in $gk; do
            [[ -n "$tok" ]] && used_leaves["$tok"]=1
        done
    }
    _group_overlaps() {
        local gk="$1" tok
        if [[ "$gk" == zfs:* || "$gk" == fs:* ]]; then
            [[ -n "${used_leaves[$gk]:-}" ]] && return 0 || return 1
        fi
        local IFS='+'
        for tok in $gk; do
            [[ -n "$tok" && -n "${used_leaves[$tok]:-}" ]] && return 0
        done
        return 1
    }

    # 1. Primary target (system/workspace real disk)
    local p_dir="" p_dev="" p_fs="" p_kb=0 p_mnt="" cand_d c_dev c_fs c_kb c_mnt
    for cand_d in "$WORK_ROOT" "/var/tmp" "${ORIG_HOME:-}" "/"; do
        [[ -n "$cand_d" && -d "$cand_d" && -w "$cand_d" ]] || continue
        read -r c_dev c_fs c_kb c_mnt < <(df -PTk "$cand_d" 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
        [[ "$c_kb" =~ ^[0-9]+$ ]] || c_kb=0
        if [[ ! "$c_fs" =~ ^(tmpfs|ramfs|devtmpfs|squashfs|iso9660|proc|sysfs)$ ]] && ((c_kb >= 200000)); then
            p_dir="$cand_d"; p_dev="$c_dev"; p_fs="$c_fs"; p_kb="$c_kb"; p_mnt="$c_mnt"
            break
        fi
    done
    if [[ -z "$p_dir" ]]; then
        read -r p_dev p_fs p_kb p_mnt < <(df -PTk "$WORK_ROOT" 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
        [[ "$p_kb" =~ ^[0-9]+$ ]] || p_kb=0
        p_dir="$WORK_ROOT"
    fi
    local p_grp p_med p_hdd
    IFS='|' read -r p_grp p_med p_hdd <<<"$(_resolve_mount_storage_group "$p_dev" "$p_fs" "$disks_file")"
    targets+=("${p_dir}|${p_dev}|${p_fs}|${p_kb}|${p_mnt}|${p_grp}|${p_med}|${p_hdd}")
    if [[ "$p_grp" == zfs:* || "$p_grp" == fs:* ]]; then
        used_leaves["$p_grp"]=1
    else
        _mark_group_leaves "$p_grp"
    fi

    # 2. Additional mounted local persistent disks/pools (deduplicated by physical leaf drives, sorted by free space desc)
    local -A rw_mounts=()
    if [[ -r /proc/mounts ]]; then
        local m_pt m_opts _
        while read -r _ m_pt _ m_opts _; do
            [[ ",${m_opts}," == *",rw,"* ]] && rw_mounts["$m_pt"]=1
        done </proc/mounts
    fi

    local -a extra_cands=()
    while IFS='|' read -r c_kb c_dev c_fs c_mnt; do
        [[ -n "$c_mnt" && "$c_kb" =~ ^[0-9]+$ ]] || continue
        ((c_kb >= 524288)) || continue
        [[ "$c_fs" =~ ^(ext2|ext3|ext4|xfs|btrfs|zfs|f2fs|jfs|ntfs|exfat|vfat)$ ]] || continue
        case "$c_mnt" in
            /boot|/boot/*|/efi|/efi/*|/snap/*|/run/*|/proc/*|/sys/*|/dev/*|*/docker/*|*/containerd/*|*/kubelet/*) continue ;;
        esac
        if ((${#rw_mounts[@]} > 0)) && [[ -z "${rw_mounts[$c_mnt]:-}" ]]; then
            continue
        fi
        [[ -d "$c_mnt" && -w "$c_mnt" ]] || continue
        extra_cands+=("${c_kb}|${c_dev}|${c_fs}|${c_mnt}")
    done < <(df -PTk 2>/dev/null | awk 'NR>1 && NF>=7 {print $5 "|" $1 "|" $2 "|" $7}' | LC_ALL=C sort -t'|' -k1,1nr)

    local ec e_grp e_med e_hdd t_dir
    for ec in "${extra_cands[@]}"; do
        ((${#targets[@]} >= 4)) && break
        IFS='|' read -r c_kb c_dev c_fs c_mnt <<<"$ec"
        IFS='|' read -r e_grp e_med e_hdd <<<"$(_resolve_mount_storage_group "$c_dev" "$c_fs" "$disks_file")"
        _group_overlaps "$e_grp" && continue
        t_dir="$c_mnt"
        if [[ "$c_mnt" == "/" && -d "/var/tmp" && -w "/var/tmp" ]]; then
            local vt_mnt
            vt_mnt=$(df -PTk /var/tmp 2>/dev/null | awk 'NR==2 {print $7}')
            [[ "$vt_mnt" == "/" ]] && t_dir="/var/tmp"
        fi
        targets+=("${t_dir}|${c_dev}|${c_fs}|${c_kb}|${c_mnt}|${e_grp}|${e_med}|${e_hdd}")
        if [[ "$e_grp" == zfs:* || "$e_grp" == fs:* ]]; then
            used_leaves["$e_grp"]=1
        else
            _mark_group_leaves "$e_grp"
        fi
    done

    printf '%s\n' "${targets[@]}"
}

run_fio_single_target() {
    local test_dir="$1" part_dev="$2" part_fs="$3" free_kb="$4" part_mnt="$5" grp_key="$6" media_tag="$7" is_hdd="$8" out_file="$9"
    [[ "$free_kb" =~ ^[0-9]+$ ]] || free_kb=0

    local trim_ok="-1" io_sched=""
    IFS='|' read -r trim_ok io_sched <<<"$(inspect_block_queue_features "$part_dev")"

    if ((free_kb < 200000)); then
        {
            printf 'engine=skipped\n'
            printf 'reason=low_disk_space\n'
            printf 'partition=%s\n' "$part_dev"
            printf 'disk_group=%s\n' "$grp_key"
            printf 'media_tag=%s\n' "$media_tag"
            printf 'is_hdd=%s\n' "$is_hdd"
            printf 'fstype=%s\n' "$part_fs"
            printf 'mount=%s\n' "$part_mnt"
            printf 'trim_ok=%s\n' "$trim_ok"
            printf 'io_sched=%s\n' "$io_sched"
        } >"$out_file"
        return 0
    fi

    local live_fio_av=0
    IFS='|' read -r _ live_fio_av _ _ <<<"$(read_live_mem_kb)"

    local fio_bin=""
    fio_bin=$(resolve_fio_bin 2>/dev/null || true)

    if [[ -n "$fio_bin" ]]; then
        local tf="${test_dir%/}/.sdp_fio_$$_${RANDOM}.tmp"
        ACTIVE_TEMP_FILES+=("$tf")
        : >"$tf" 2>/dev/null || true
        if [[ "$part_fs" == "btrfs" ]] && command -v chattr >/dev/null 2>&1; then
            chattr +C "$tf" 2>/dev/null || true
        fi

        local io_eng="libaio"
        local qd_mix=16 qd_seq=8
        if ((live_fio_av > 0 && live_fio_av < 262144)); then
            qd_mix=4; qd_seq=2
        fi
        if ! "$fio_bin" --enghelp 2>/dev/null | grep -qw "libaio"; then
            io_eng="psync"
            qd_mix=1; qd_seq=1
        fi

        # 1-second O_DIRECT + Real-Commit Write Speed Pre-Probe (gates 8 GiB expansion & catches stone-disk HDD mothers)
        local direct_flag=1 probe_mb=128 probe_out="" probe_w_kbs=0 probe_w_mbs="0"
        ((is_hdd == 1 || free_kb < 524288)) && probe_mb=64
        probe_out=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; HOME="$WORK_ROOT/home" exec "$fio_bin" \
            --name=preprobe --filename="$tf" --ioengine="$io_eng" --rw=write --bs=1m --iodepth=4 \
            --size="${probe_mb}M" --runtime=1 --time_based --end_fsync=1 --direct=1 \
            --output-format=json) 2>/dev/null || true )
        if [[ -n "$probe_out" && "$probe_out" == *"\"jobs\""* ]]; then
            probe_w_kbs=$(jq -r '(.jobs[0].write.bw // 0)' <<<"$probe_out" 2>/dev/null || echo 0)
        fi
        if ! LC_ALL=C awk -v k="${probe_w_kbs:-0}" 'BEGIN { exit !(k + 0 > 0) }'; then
            direct_flag=0
            rm -f "$tf" 2>/dev/null || true
            : >"$tf" 2>/dev/null || true
            [[ "$part_fs" == "btrfs" ]] && command -v chattr >/dev/null 2>&1 && chattr +C "$tf" 2>/dev/null || true
            probe_out=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; HOME="$WORK_ROOT/home" exec "$fio_bin" \
                --name=preprobe --filename="$tf" --ioengine="$io_eng" --rw=write --bs=1m --iodepth=2 \
                --size="${probe_mb}M" --runtime=1 --time_based --end_fsync=1 --direct=0 \
                --output-format=json) 2>/dev/null || true )
            if [[ -n "$probe_out" && "$probe_out" == *"\"jobs\""* ]]; then
                probe_w_kbs=$(jq -r '(.jobs[0].write.bw // 0)' <<<"$probe_out" 2>/dev/null || echo 0)
            fi
        fi
        probe_w_mbs=$(LC_ALL=C awk -v k="${probe_w_kbs:-0}" 'BEGIN { printf "%.1f", (k + 0) / 1024.0 }')
        rm -f "$tf" 2>/dev/null || true

        local size_mb
        size_mb=$(compute_adaptive_fio_size_mb "$free_kb" "$is_hdd" "$probe_w_mbs" "$live_fio_av" "$direct_flag")

        : >"$tf" 2>/dev/null || true
        if [[ "$part_fs" == "btrfs" ]] && command -v chattr >/dev/null 2>&1; then
            chattr +C "$tf" 2>/dev/null || true
        fi

        local rt_4k=4 rt_seq=4
        if ((is_hdd == 1 || size_mb <= 256)); then
            rt_4k=3; rt_seq=3
        elif ((size_mb >= 2048)); then
            rt_4k=4; rt_seq=5
        fi

        local fio_ok=0 burst_qos=0 burst_peak="" burst_floor=""
        {
            printf 'engine=fio\n'
            printf 'partition=%s\n' "$part_dev"
            printf 'disk_group=%s\n' "$grp_key"
            printf 'media_tag=%s\n' "$media_tag"
            printf 'is_hdd=%s\n' "$is_hdd"
            printf 'fstype=%s\n' "$part_fs"
            printf 'mount=%s\n' "$part_mnt"
            printf 'size_mb=%s\n' "$size_mb"
            printf 'probe_write_mbs=%s\n' "$probe_w_mbs"
            printf 'direct=%s\n' "$direct_flag"
            printf 'trim_ok=%s\n' "$trim_ok"
            printf 'io_sched=%s\n' "$io_sched"
        } >"$out_file"

        # Execute seq1m_qd8 first so $tf is sequentially laid out across the full ${size_mb}M span with
        # non-zero LFSR pseudo-random data once, then reused by r4k_qd1, w4k_qd1 & rw4k_qd16!
        local -a fio_specs=(
            "seq1m_qd8|rw|1m|${qd_seq}|1|50|${size_mb}|${rt_seq}|1"
            "r4k_qd1|randread|4k|1|1|0|${size_mb}|${rt_4k}|0"
            "w4k_qd1|randwrite|4k|1|1|0|${size_mb}|${rt_4k}|1"
            "rw4k_qd16|randrw|4k|${qd_mix}|1|70|${size_mb}|${rt_4k}|1"
        )
        local spec sc_key sc_rw sc_bs sc_qd sc_nj sc_mix sc_mb sc_rt sc_fsync
        local j_out r_kbs w_kbs r_iops w_iops r_lat_us w_lat_us imax imin isamp
        for spec in "${fio_specs[@]}"; do
            IFS='|' read -r sc_key sc_rw sc_bs sc_qd sc_nj sc_mix sc_mb sc_rt sc_fsync <<<"$spec"
            local -a f_args=(
                --name="$sc_key" --ioengine="$io_eng" --rw="$sc_rw"
                --bs="$sc_bs" --iodepth="$sc_qd" --numjobs="$sc_nj"
                --size="${sc_mb}M" --runtime="$sc_rt" --time_based --overwrite=1
                --end_fsync="$sc_fsync" --refill_buffers=1
                --gtod_reduce=0 --direct="$direct_flag" --iopsavgtime=500
                --filename="$tf" --group_reporting --output-format=json
            )
            ((sc_mix > 0)) && f_args+=(--rwmixread="$sc_mix")

            j_out=$( (echo 600 >/proc/self/oom_score_adj 2>/dev/null || true; HOME="$WORK_ROOT/home" exec "$fio_bin" "${f_args[@]}") 2>/dev/null || true )
            if [[ -n "$j_out" && "$j_out" == *"\"jobs\""* ]]; then
                IFS=$'\t' read -r r_kbs r_iops r_lat_us w_kbs w_iops w_lat_us imax imin isamp < <(
                    jq -r '.jobs[0] | [
                        (.read.bw // 0),
                        (.read.iops // 0),
                        ((.read.clat_ns.mean // .read.lat_ns.mean // 0) / 1000.0),
                        (.write.bw // 0),
                        (.write.iops // 0),
                        (((.write.clat_ns.mean // .write.lat_ns.mean // 0) + (.sync.lat_ns.mean // 0)) / 1000.0),
                        ((.read.iops_max // 0) + (.write.iops_max // 0)),
                        ((.read.iops_min // 0) + (.write.iops_min // 0)),
                        ((.read.iops_samples // 0) + (.write.iops_samples // 0))
                    ] | @tsv' <<<"$j_out" 2>/dev/null
                )
                if awk -v r="${r_kbs:-0}" -v w="${w_kbs:-0}" 'BEGIN { exit !(r + 0 > 0 || w + 0 > 0) }'; then
                    fio_ok=1
                    {
                        printf '%s_r_kbs=%s\n' "$sc_key" "$r_kbs"
                        printf '%s_r_iops=%s\n' "$sc_key" "$r_iops"
                        printf '%s_r_lat_us=%s\n' "$sc_key" "$r_lat_us"
                        printf '%s_w_kbs=%s\n' "$sc_key" "$w_kbs"
                        printf '%s_w_iops=%s\n' "$sc_key" "$w_iops"
                        printf '%s_w_lat_us=%s\n' "$sc_key" "$w_lat_us"
                    } >>"$out_file"
                    if [[ "$sc_key" == "rw4k_qd16" ]] && awk -v mx="${imax:-0}" -v mn="${imin:-0}" -v sp="${isamp:-0}" \
                        'BEGIN { exit !(sp + 0 >= 6 && mx + 0 >= 600 && mn + 0 > 0 && mn + 0 < mx * 0.35) }'; then
                        burst_qos=1
                        burst_peak="$imax"
                        burst_floor="$imin"
                    fi
                fi
            fi
        done
        rm -f "$tf" 2>/dev/null || true
        if [[ $fio_ok -eq 1 ]]; then
            {
                printf 'burst_qos=%d\n' "$burst_qos"
                printf 'burst_peak_iops=%s\n' "$burst_peak"
                printf 'burst_floor_iops=%s\n' "$burst_floor"
            } >>"$out_file"
            return 0
        fi
    fi

    # Native dd Sequential Read/Write Fallback (immediately deletes temp file)
    local dd_size_mb
    dd_size_mb=$(compute_adaptive_fio_size_mb "$free_kb" "$is_hdd" "200" "$live_fio_av" "0")
    local cnt=$((dd_size_mb > 1024 ? 1024 : dd_size_mb))
    local tf="${test_dir%/}/.sdp_dd_$$_${RANDOM}.tmp"
    ACTIVE_TEMP_FILES+=("$tf")
    local t0 t1 w_mbs="" r_mbs=""
    t0=$(awk '{print $1}' /proc/uptime 2>/dev/null || date +%s)
    if dd if=/dev/urandom of="$tf" bs=1M count="$cnt" conv=fdatasync status=none 2>/dev/null || \
       dd if=/dev/zero of="$tf" bs=1M count="$cnt" conv=fdatasync status=none 2>/dev/null; then
        t1=$(awk '{print $1}' /proc/uptime 2>/dev/null || date +%s)
        w_mbs=$(awk -v mb="$cnt" -v a="$t0" -v b="$t1" 'BEGIN { dt = b - a; if (dt < 0.01) dt = 0.01; printf "%.1f", mb / dt }')
        t0=$(awk '{print $1}' /proc/uptime 2>/dev/null || date +%s)
        if dd if="$tf" of=/dev/null bs=1M count="$cnt" iflag=direct status=none 2>/dev/null || \
           dd if="$tf" of=/dev/null bs=1M count="$cnt" status=none 2>/dev/null; then
            t1=$(awk '{print $1}' /proc/uptime 2>/dev/null || date +%s)
            r_mbs=$(awk -v mb="$cnt" -v a="$t0" -v b="$t1" 'BEGIN { dt = b - a; if (dt < 0.01) dt = 0.01; printf "%.1f", mb / dt }')
        fi
    fi
    rm -f "$tf" 2>/dev/null || true
    {
        printf 'engine=dd\n'
        printf 'partition=%s\n' "$part_dev"
        printf 'disk_group=%s\n' "$grp_key"
        printf 'media_tag=%s\n' "$media_tag"
        printf 'is_hdd=%s\n' "$is_hdd"
        printf 'fstype=%s\n' "$part_fs"
        printf 'mount=%s\n' "$part_mnt"
        printf 'size_mb=%s\n' "$cnt"
        printf 'trim_ok=%s\n' "$trim_ok"
        printf 'io_sched=%s\n' "$io_sched"
        printf 'dd_write_mbs=%s\n' "$w_mbs"
        printf 'dd_read_mbs=%s\n' "$r_mbs"
    } >"$out_file"
}

run_fio_or_dd_benchmark() {
    local primary_out="$1" disks_file="${2:-}"
    local out_dir="${primary_out%/*}"
    local -a targets=()
    mapfile -t targets < <(discover_fio_targets "$disks_file")
    local idx=0 t_line t_dir t_dev t_fs t_kb t_mnt t_grp t_med t_hdd kv_f
    for t_line in "${targets[@]}"; do
        [[ -z "$t_line" ]] && continue
        ((idx++))
        IFS='|' read -r t_dir t_dev t_fs t_kb t_mnt t_grp t_med t_hdd <<<"$t_line"
        kv_f="${out_dir}/fio_${idx}.kv"
        run_fio_single_target "$t_dir" "$t_dev" "$t_fs" "$t_kb" "$t_mnt" "$t_grp" "$t_med" "$t_hdd" "$kv_f"
        if ((idx == 1)); then
            cp -f "$kv_f" "$primary_out"
        fi
    done
    printf '%d\n' "$idx" >"${out_dir}/fio_count"
}

# ==============================================================================
# Geekbench 5 CPU Benchmark + 3-Tier Non-Mutually-Exclusive Score Parser
# Fixes the classic GB5 missing-score bug via:
#   1) ${url}.csv structured read (with retry backoff while Geekbench indexes)
#   2) ${url} HTML multi-line DOM fallback (<div class='score'> + sub-workloads)
#   3) Guaranteed URL & Claim URL preservation + low-RAM ephemeral swap guard
# ==============================================================================

# Parse Geekbench 5 CSV text (from https://browser.geekbench.com/v5/cpu/<id>.csv)
# Writes single_score, multi_score, and sub_<idx>=Mode|Workload|Score|Desc to $out_file
parse_gb5_csv_text() {
    local csv_txt="$1" out_file="$2"
    [[ -n "$csv_txt" ]] || return 1
    LC_ALL=C awk '
    function trim(s) { gsub(/^[ \t\r\n"]+|[" \t\r\n]+$/, "", s); return s }
    BEGIN { FS = ","; single = ""; multi = ""; section = ""; n_sub = 0 }
    {
        gsub(/\r$/, "", $0)
        k = trim($1)
        v2 = trim($2)
        v3 = trim($3)
        kl = tolower(k)
        if (kl == "single-core" || kl == "single-core score" || kl == "single core") {
            if (v2 ~ /^[0-9]+$/) { single = v2; section = "S"; next }
        }
        if (kl == "multi-core" || kl == "multi-core score" || kl == "multi core") {
            if (v2 ~ /^[0-9]+$/) { multi = v2; section = "M"; next }
        }
        if (kl ~ /^single-core performance/) { section = "S"; next }
        if (kl ~ /^multi-core performance/) { section = "M"; next }
        if (section != "" && k != "" && kl !~ /^(workload|benchmark|cryptography|integer|floating point|score|system)/ && v2 ~ /^[0-9]+$/) {
            n_sub++
            subs[n_sub] = sprintf("%s|%s|%s|%s", section, k, v2, v3)
        }
    }
    END {
        if (single == "" && multi == "") exit 1
        printf "single=%s\n", single
        printf "multi=%s\n", multi
        printf "sub_count=%d\n", n_sub
        for (i = 1; i <= n_sub; i++) printf "sub_%d=%s\n", i, subs[i]
    }' <<<"$csv_txt" >"$out_file"
}

# Parse Geekbench 5 HTML text (fallback when .csv returns HTML/404/redirect)
parse_gb5_html_text() {
    local html_txt="$1" out_file="$2"
    [[ -n "$html_txt" ]] || return 1
    # Normalize closing tags onto separate lines so both minified and multi-line HTML parse identically
    printf '%s\n' "$html_txt" | sed -E 's/<\/(td|h3|div)>/<\/\1>\n/g' | LC_ALL=C awk '
    function strip_tags(s,   r) {
        r = s; gsub(/<[^>]+>/, " ", r); gsub(/&amp;/, "\\&", r)
        gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", r); gsub(/[ \t]+/, " ", r)
        return r
    }
    BEGIN { n_sc = 0; mode = ""; in_name = 0; in_score = 0; cur_name = ""; n_sub = 0 }
    {
        gsub(/\r$/, "", $0)
        line = $0
        rest = line
        while (match(rest, /<div[ \t]+class=['\''"]score['\''"][^>]*>[ \t]*[0-9]+[ \t]*<\/div>/)) {
            frag = substr(rest, RSTART, RLENGTH)
            gsub(/[^0-9]/, "", frag)
            if (frag != "" && n_sc < 2) scores[++n_sc] = frag
            rest = substr(rest, RSTART + RLENGTH)
        }
        if (line ~ /Single-Core Performance/) { mode = "S" }
        if (line ~ /Multi-Core Performance/)  { mode = "M" }
        if (mode != "") {
            if (line ~ /<td[ \t]+class=['\''"]name['\''"]/) {
                pos = index(line, "<td")
                name_buf = substr(line, pos)
                if (name_buf ~ /<\/td>/) {
                    cur_name = strip_tags(name_buf)
                    in_name = 0
                } else {
                    in_name = 1
                }
                next
            }
            if (in_name) {
                name_buf = name_buf " " line
                if (line ~ /<\/td>/) {
                    cur_name = strip_tags(name_buf)
                    in_name = 0
                }
                next
            }
            if (cur_name != "" && line ~ /<td[ \t]+class=['\''"]score['\''"]/) {
                pos = index(line, "<td")
                sc_buf = substr(line, pos)
                if (sc_buf ~ /<\/td>/) {
                    flush_sub(sc_buf)
                    in_score = 0; cur_name = ""
                } else {
                    in_score = 1
                }
                next
            }
            if (in_score) {
                sc_buf = sc_buf " " line
                if (line ~ /<\/td>/) {
                    flush_sub(sc_buf)
                    in_score = 0; cur_name = ""
                }
                next
            }
        }
    }
    function flush_sub(buf,   desc, clean_b, sc_v) {
        desc = ""
        if (match(buf, /<span[ \t]+class=['\''"]description['\''"][^>]*>[^<]*<\/span>/)) {
            desc = strip_tags(substr(buf, RSTART, RLENGTH))
            sub(/<span[ \t]+class=['\''"]description['\''"][^>]*>[^<]*<\/span>/, "", buf)
        }
        clean_b = strip_tags(buf)
        if (match(clean_b, /^[0-9]+/)) {
            sc_v = substr(clean_b, RSTART, RLENGTH)
            n_sub++
            subs[n_sub] = sprintf("%s|%s|%s|%s", mode, cur_name, sc_v, desc)
        }
    }
    END {
        if (n_sc < 1) exit 1
        printf "single=%s\n", scores[1]
        printf "multi=%s\n", (n_sc >= 2 ? scores[2] : "")
        printf "sub_count=%d\n", n_sub
        for (i = 1; i <= n_sub; i++) printf "sub_%d=%s\n", i, subs[i]
    }' >"$out_file"
}

fetch_and_parse_gb5_url() {
    local gb_url="$1" out_file="$2"
    [[ -n "$gb_url" ]] || return 1

    local -a delays=(0 2 3 5)
    local attempt wait_s csv_body="" html_body=""
    local tmp_p="$WORK_ROOT/gb5_parse.tmp"

    # Stage 1: Try ${gb_url}.csv immediately, then with progressive indexing backoff
    for attempt in 0 1 2 3; do
        wait_s="${delays[$attempt]}"
        ((wait_s > 0)) && sleep "$wait_s"
        csv_body=$(curl_aux -fsSL --max-time 12 "${gb_url}.csv")
        if [[ -n "$csv_body" ]] && parse_gb5_csv_text "$csv_body" "$tmp_p"; then
            local s_val m_val
            s_val=$(kv_get "$tmp_p" "single")
            m_val=$(kv_get "$tmp_p" "multi")
            if [[ "$s_val" =~ ^[0-9]+$ && "$m_val" =~ ^[0-9]+$ ]]; then
                echo "source=csv" >>"$tmp_p"
                mv "$tmp_p" "$out_file"
                return 0
            fi
        fi

        # Stage 2 (Non-exclusive immediate fallback on same attempt if CSV wasn't served): Fetch HTML page
        html_body=$(curl_aux -fsSL --max-time 12 "$gb_url")
        if [[ -n "$html_body" ]] && parse_gb5_html_text "$html_body" "$tmp_p"; then
            local s_val m_val
            s_val=$(kv_get "$tmp_p" "single")
            m_val=$(kv_get "$tmp_p" "multi")
            if [[ "$s_val" =~ ^[0-9]+$ && "$m_val" =~ ^[0-9]+$ ]]; then
                echo "source=html" >>"$tmp_p"
                mv "$tmp_p" "$out_file"
                return 0
            fi
        fi
    done

    rm -f "$tmp_p" 2>/dev/null || true
    return 1
}

# Mount an ephemeral swapfile on a real disk filesystem (supports ext4/xfs/btrfs CoW-off, fast 1MB swapon capability probe)
_setup_ephemeral_gb5_swap() {
    command -v mkswap >/dev/null 2>&1 && command -v swapon >/dev/null 2>&1 || return 1
    local swap_dir="" swap_fs="" swap_free_kb=0 cand c_fs c_kb
    for cand in "$WORK_ROOT" "/var/tmp" "${ORIG_HOME:-}" "/"; do
        [[ -n "$cand" && -d "$cand" && -w "$cand" ]] || continue
        read -r _ c_fs c_kb _ < <(df -PTk "$cand" 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
        if [[ ! "$c_fs" =~ ^(tmpfs|ramfs|devtmpfs|overlay|zfs|nfs.*|cifs|smb.*|9p)$ && "$c_kb" =~ ^[0-9]+$ ]] && ((c_kb >= 1048576)); then
            swap_dir="$cand"; swap_fs="$c_fs"; swap_free_kb="$c_kb"
            break
        fi
    done
    [[ -n "$swap_dir" ]] || return 1

    local swap_mb=768
    if ((swap_free_kb >= 2621440)); then
        swap_mb=1536
    elif ((swap_free_kb >= 1572864)); then
        swap_mb=1024
    fi

    EPHEMERAL_SWAP_FILE="${swap_dir%/}/.sdp_gb5_$$.swap"
    _prep_swap_path() {
        rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        if [[ "$swap_fs" == "btrfs" ]]; then
            : >"$EPHEMERAL_SWAP_FILE" 2>/dev/null || return 1
            command -v chattr >/dev/null 2>&1 && chattr +C "$EPHEMERAL_SWAP_FILE" >/dev/null 2>&1 || true
        fi
        chmod 600 "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
    }

    # Fast 1 MiB swapon capability probe (~4ms) before allocating 768-1536 MiB on disk
    local alloc_mode=""
    if command -v fallocate >/dev/null 2>&1 && _prep_swap_path && \
       fallocate -l 1M "$EPHEMERAL_SWAP_FILE" 2>/dev/null && \
       mkswap "$EPHEMERAL_SWAP_FILE" >/dev/null 2>&1 && \
       swapon "$EPHEMERAL_SWAP_FILE" 2>/dev/null; then
        swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        alloc_mode="fallocate"
    elif _prep_swap_path && \
         dd if=/dev/zero of="$EPHEMERAL_SWAP_FILE" bs=1M count=1 status=none 2>/dev/null && \
         mkswap "$EPHEMERAL_SWAP_FILE" >/dev/null 2>&1 && \
         swapon "$EPHEMERAL_SWAP_FILE" 2>/dev/null; then
        swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        alloc_mode="dd"
    else
        rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        EPHEMERAL_SWAP_FILE=""
        return 1
    fi

    if _prep_swap_path; then
        local alloc_ok=0
        if [[ "$alloc_mode" == "fallocate" ]]; then
            fallocate -l "${swap_mb}M" "$EPHEMERAL_SWAP_FILE" 2>/dev/null && alloc_ok=1
        else
            dd if=/dev/zero of="$EPHEMERAL_SWAP_FILE" bs=1M count="$swap_mb" status=none 2>/dev/null && alloc_ok=1
        fi
        if ((alloc_ok == 1)) && chmod 600 "$EPHEMERAL_SWAP_FILE" 2>/dev/null && \
           mkswap "$EPHEMERAL_SWAP_FILE" >/dev/null 2>&1 && \
           swapon "$EPHEMERAL_SWAP_FILE" 2>/dev/null; then
            return 0
        fi
    fi
    rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
    EPHEMERAL_SWAP_FILE=""
    return 1
}

run_gb5_benchmark() {
    local avail_mem_kb="$1" swap_free_kb="$2" is_container="$3" out_file="$4"
    local arch
    arch=$(detect_host_arch)
    if [[ "$arch" != "x86_64" && "$arch" != "aarch64" ]]; then
        {
            printf 'status=unsupported_arch\n'
            printf 'arch=%s\n' "$arch"
        } >"$out_file"
        return 0
    fi

    # Refresh live memory + swap headroom right before GB5 starts
    local live_av=0 live_sw=0
    IFS='|' read -r _ live_av _ live_sw <<<"$(read_live_mem_kb)"
    ((live_av > 0)) && avail_mem_kb=$live_av
    swap_free_kb=$live_sw

    # Ephemeral swap guard if RAM + Swap < 1.37 GiB (prevents Linux OOM kill during GB5)
    local total_headroom_kb=$((avail_mem_kb + swap_free_kb))
    local swap_created=0
    if [[ $ENABLE_TEMP_SWAP -eq 1 && $(id -u) -eq 0 ]] && ((total_headroom_kb < 1433600)); then
        if _setup_ephemeral_gb5_swap; then
            swap_created=1
        fi
    fi

    # Re-verify total virtual memory headroom after swap attempt; protectively skip on <350 MiB unswappable containers
    IFS='|' read -r _ live_av _ live_sw <<<"$(read_live_mem_kb)"
    if ((live_av + live_sw > 0 && live_av + live_sw < 358400)); then
        if [[ $swap_created -eq 1 && -n "$EPHEMERAL_SWAP_FILE" ]]; then
            swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
            rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
            EPHEMERAL_SWAP_FILE=""
        fi
        printf 'status=low_memory_skip\n' >"$out_file"
        return 0
    fi

    local gb_bin=""
    gb_bin=$(resolve_gb5_bin 2>/dev/null || true)
    if [[ -z "$gb_bin" ]]; then
        if [[ $swap_created -eq 1 && -n "$EPHEMERAL_SWAP_FILE" ]]; then
            swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
            rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
            EPHEMERAL_SWAP_FILE=""
        fi
        local fail_reason="download_failed"
        [[ $HAS_V4 -eq 0 && -z "$RAW_PROXY" ]] && fail_reason="ipv4_required"
        printf 'status=%s\n' "$fail_reason" >"$out_file"
        return 0
    fi

    # Snapshot CPU steal, cgroup throttling & thermal throttle counters BEFORE full load
    local stat_t0="" cg_th0=0 th_ev0=0
    [[ -r /proc/stat ]] && stat_t0=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' /proc/stat 2>/dev/null || true)
    cg_th0=$(read_cgroup_throttled_count)
    th_ev0=$(read_thermal_throttle_events)

    # Track peak CPU package temperature, RAPL package power (W) & sustained load MHz in background
    local mon_log="$WORK_ROOT/gb5_mon.kv"
    (
        local mx_t=0 mx_w="0.0" mhz_sum=0 mhz_n=0
        local prev_e="" prev_up="" cur_t cur_e cur_up cur_mhz
        prev_e=$(read_rapl_pkg_energy_uj)
        [[ -r /proc/uptime ]] && prev_up=$(awk '{print $1}' /proc/uptime 2>/dev/null || true)
        while true; do
            sleep 2
            cur_t=$(read_cpu_temp_c)
            [[ "$cur_t" =~ ^[0-9]+$ ]] && ((cur_t > mx_t)) && mx_t=$cur_t

            cur_mhz=$(read_avg_cpu_mhz)
            if [[ "$cur_mhz" =~ ^[0-9]+$ ]] && ((cur_mhz >= 200)); then
                mhz_sum=$((mhz_sum + cur_mhz))
                mhz_n=$((mhz_n + 1))
            fi

            cur_e=$(read_rapl_pkg_energy_uj)
            [[ -r /proc/uptime ]] && cur_up=$(awk '{print $1}' /proc/uptime 2>/dev/null || true)
            if [[ -n "$prev_e" && -n "$cur_e" && -n "$prev_up" && -n "$cur_up" ]]; then
                mx_w=$(awk -v e0="$prev_e" -v e1="$cur_e" -v t0="$prev_up" -v t1="$cur_up" -v old="$mx_w" 'BEGIN {
                    dt = t1 - t0
                    de = e1 - e0
                    if (dt >= 0.5 && de > 0) {
                        w = de / (dt * 1000000.0)
                        if (w > 1.0 && w < 1200.0 && w > old + 0) { printf "%.1f", w; exit }
                    }
                    printf "%s", old
                }')
            fi
            prev_e="$cur_e"
            prev_up="$cur_up"

            {
                ((mx_t > 0)) && printf 'peak_temp=%d\n' "$mx_t"
                awk -v w="$mx_w" 'BEGIN { if (w + 0 > 1.0) printf "peak_watts=%.1f\n", w + 0 }'
                ((mhz_n > 0)) && printf 'load_avg_mhz=%d\n' "$((mhz_sum / mhz_n))"
            } >"${mon_log}.tmp" && mv "${mon_log}.tmp" "$mon_log" 2>/dev/null || true
        done
    ) &
    local temp_pid=$!
    GB5_MON_PID="$temp_pid"

    local gb_raw_log="$WORK_ROOT/gb5_stdout.log"
    local gb_rc=0
    (
        echo 800 >/proc/self/oom_score_adj 2>/dev/null || true
        HOME="$WORK_ROOT/home" TMPDIR="$WORK_ROOT/tmp" LC_ALL=C exec "$gb_bin" --cpu --upload
    ) >"$gb_raw_log" 2>&1 || gb_rc=$?

    kill "$temp_pid" 2>/dev/null || true
    wait "$temp_pid" 2>/dev/null || true
    GB5_MON_PID=""

    local stat_t1="" cg_th1=0 th_ev1=0 load_steal="" cg_th_delta=0 th_ev_delta=0
    [[ -r /proc/stat ]] && stat_t1=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' /proc/stat 2>/dev/null || true)
    [[ -n "$stat_t0" && -n "$stat_t1" ]] && load_steal=$(calc_steal_delta "$stat_t0" "$stat_t1")
    cg_th1=$(read_cgroup_throttled_count)
    th_ev1=$(read_thermal_throttle_events)
    ((cg_th1 > cg_th0)) && cg_th_delta=$((cg_th1 - cg_th0))
    ((th_ev1 > th_ev0)) && th_ev_delta=$((th_ev1 - th_ev0))

    if [[ $swap_created -eq 1 && -n "$EPHEMERAL_SWAP_FILE" ]]; then
        swapoff "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        rm -f "$EPHEMERAL_SWAP_FILE" 2>/dev/null || true
        EPHEMERAL_SWAP_FILE=""
    fi
    # Free ~240 MB of extracted ephemeral GB5 binaries immediately after benchmark completes
    [[ -n "$BIN_ROOT" && "$gb_bin" == "$BIN_ROOT/gb5/"* ]] && rm -rf "$BIN_ROOT/gb5" 2>/dev/null || true

    local gb_url="" gb_claim=""
    gb_url=$(grep -oE 'https://browser\.geekbench\.com/v5/cpu/[0-9]+' "$gb_raw_log" 2>/dev/null | head -n 1 || true)
    gb_claim=$(grep -oE 'https://browser\.geekbench\.com/v5/cpu/[0-9]+/claim\?key=[A-Za-z0-9_-]+' "$gb_raw_log" 2>/dev/null | head -n 1 || true)

    local peak_temp="" peak_watts="" load_avg_mhz=""
    if [[ -f "$mon_log" ]]; then
        peak_temp=$(kv_get "$mon_log" "peak_temp")
        peak_watts=$(kv_get "$mon_log" "peak_watts")
        load_avg_mhz=$(kv_get "$mon_log" "load_avg_mhz")
    fi

    if [[ -z "$gb_url" ]]; then
        local err_reason="exec_failed"
        ((gb_rc == 137)) && err_reason="oom_killed"
        [[ $HAS_V4 -eq 0 && -z "$RAW_PROXY" ]] && err_reason="ipv4_upload_required"
        {
            printf 'status=%s\n' "$err_reason"
            printf 'exit_code=%s\n' "$gb_rc"
            printf 'peak_temp=%s\n' "$peak_temp"
            printf 'peak_watts=%s\n' "$peak_watts"
            printf 'load_avg_mhz=%s\n' "$load_avg_mhz"
            printf 'load_steal_pct=%s\n' "$load_steal"
            printf 'cg_throttled_delta=%d\n' "$cg_th_delta"
            printf 'thermal_throttle_delta=%d\n' "$th_ev_delta"
        } >"$out_file"
        return 0
    fi

    local parsed_f="$WORK_ROOT/gb5_parsed.kv"
    if fetch_and_parse_gb5_url "$gb_url" "$parsed_f"; then
        {
            printf 'status=ok\n'
            printf 'url=%s\n' "$gb_url"
            printf 'claim_url=%s\n' "$gb_claim"
            printf 'temp_swap=%s\n' "$swap_created"
            printf 'peak_temp=%s\n' "$peak_temp"
            printf 'peak_watts=%s\n' "$peak_watts"
            printf 'load_avg_mhz=%s\n' "$load_avg_mhz"
            printf 'load_steal_pct=%s\n' "$load_steal"
            printf 'cg_throttled_delta=%d\n' "$cg_th_delta"
            printf 'thermal_throttle_delta=%d\n' "$th_ev_delta"
            cat "$parsed_f"
        } >"$out_file"
    else
        {
            printf 'status=url_only\n'
            printf 'url=%s\n' "$gb_url"
            printf 'claim_url=%s\n' "$gb_claim"
            printf 'temp_swap=%s\n' "$swap_created"
            printf 'peak_temp=%s\n' "$peak_temp"
            printf 'peak_watts=%s\n' "$peak_watts"
            printf 'load_avg_mhz=%s\n' "$load_avg_mhz"
            printf 'load_steal_pct=%s\n' "$load_steal"
            printf 'cg_throttled_delta=%d\n' "$cg_th_delta"
            printf 'thermal_throttle_delta=%d\n' "$th_ev_delta"
        } >"$out_file"
    fi
}

# Resolve the processor chip's native factory physical core & thread count (e.g. EPYC 7K62 -> 48|96, Gold 6248 -> 20|40)
# Layers: 1) Bare-metal SMBIOS Type 4 Core/Thread Count -> 2) Built-in Server/Desktop SKU Table -> 3) AMD "N-Core Processor" string -> 4) Bare-metal per-socket fallback
resolve_cpu_native_spec() {
    local raw_model="$1" is_ded="${2:-0}" os_cores="${3:-0}" os_threads="${4:-0}" os_socks="${5:-1}"
    [[ -z "$raw_model" ]] && { echo "|"; return 0; }
    if [[ "${raw_model,,}" =~ (qemu|common[[:space:]]+kvm|virtual[[:space:]]+cpu|common[[:space:]]+32-bit|^kvm|^unknown$) ]]; then
        echo "|"
        return 0
    fi

    # Layer 1: Bare-metal SMBIOS Type 4 hardware register (accurate even if HT is disabled in BIOS)
    if [[ "$is_ded" == "1" && $(id -u) -eq 0 ]] && command -v dmidecode >/dev/null 2>&1; then
        local dmi_spec
        dmi_spec=$(LC_ALL=C dmidecode -t processor 2>/dev/null | awk '
            /^Handle / { if (pop && cc > 0 && tc >= cc) { printf "%d|%d\n", cc, tc; found=1; exit }; pop=0; cc=0; tc=0 }
            /Status:.*Populated/ { pop=1 }
            /^[ \t]*Core Count:[ \t]*[0-9]+/ { sub(/.*Core Count:[ \t]*/, ""); cc=$1+0 }
            /^[ \t]*Thread Count:[ \t]*[0-9]+/ { sub(/.*Thread Count:[ \t]*/, ""); tc=$1+0 }
            END { if (!found && pop && cc > 0 && tc >= cc) printf "%d|%d\n", cc, tc }
        ')
        if [[ "$dmi_spec" =~ ^[0-9]+\|[0-9]+$ ]]; then
            printf '%s\n' "$dmi_spec"
            return 0
        fi
    fi

    # Layer 2 & 3: Built-in Server/Desktop SKU Spec Dictionary + AMD "N-Core Processor" brand parser
    local spec
    spec=$(LC_ALL=C awk -v raw="$raw_model" '
    function out(c, t) { printf "%d|%d\n", c, t; matched = 1; exit }
    BEGIN {
        matched = 0
        u = toupper(raw)
        gsub(/\(R\)|\(TM\)|CPU|PROCESSOR|@.*/, " ", u)
        gsub(/[ \t]+/, " ", u)
        gsub(/^ | $/, "", u)

        # --- Intel Xeon E3 & Xeon E-21xx/22xx/23xx/24xx & Xeon 63xxP ---
        if (u ~ /E3-122[05]/) out(4, 4)
        if (u ~ /E3-12(30|31|40|41|45|46|65L|70|71|75|76|80|81|85|86)/) out(4, 8)
        if (u ~ /E-2[1234]24/) out(4, 4)
        if (u ~ /E-2[1234](34|44|74)/) out(4, 8)
        if (u ~ /E-2[1234](26|36)/) { if (u ~ /E-2[12]26/) out(6, 6); else out(6, 12) }
        if (u ~ /E-2[123](46|76|86)/) out(6, 12)
        if (u ~ /E-2[1234](78|88)/) out(8, 16)

        # --- Intel Xeon D ---
        if (u ~ /D-152[01]/) out(4, 8)
        if (u ~ /D-154[01]|D-214[16]/) out(8, 16)
        if (u ~ /D-1587|D-218[37]/) out(16, 32)
        if (u ~ /D-2796/) out(20, 40)

        # --- Intel Xeon E5 v1-v4 ---
        if (u ~ /E5-1620/) out(4, 8)
        if (u ~ /E5-1650/) out(6, 12)
        if (u ~ /E5-1660/) { if (u ~ /V[34]/) out(8, 16); else out(6, 12) }
        if (u ~ /E5-260[39]/) { if (u ~ /2609 V4/) out(8, 8); else if (u ~ /V[34]/) out(6, 6); else out(4, 4) }
        if (u ~ /E5-2620/) { if (u ~ /V4/) out(8, 16); else out(6, 12) }
        if (u ~ /E5-2630/) { if (u ~ /V4/) out(10, 20); else if (u ~ /V3/) out(8, 16); else out(6, 12) }
        if (u ~ /E5-2640/) { if (u ~ /V4/) out(10, 20); else if (u ~ /V[23]/) out(8, 16); else out(6, 12) }
        if (u ~ /E5-2650/) { if (u ~ /V4/) out(12, 24); else if (u ~ /V3/) out(10, 20); else out(8, 16) }
        if (u ~ /E5-2660/) { if (u ~ /V4/) out(14, 28); else if (u ~ /V[23]/) out(10, 20); else out(8, 16) }
        if (u ~ /E5-2667/) { if (u ~ /V[234]/) out(8, 16); else out(6, 12) }
        if (u ~ /E5-2670/) { if (u ~ /V3/) out(12, 24); else if (u ~ /V2/) out(10, 20); else out(8, 16) }
        if (u ~ /E5-267[368] V3/) out(12, 24)
        if (u ~ /E5-2673 V4/) out(20, 40)
        if (u ~ /E5-2680/) { if (u ~ /V4/) out(14, 28); else if (u ~ /V3/) out(12, 24); else if (u ~ /V2/) out(10, 20); else out(8, 16) }
        if (u ~ /E5-268[23] V4/) out(16, 32)
        if (u ~ /E5-2686 V4/) out(18, 36)
        if (u ~ /E5-2690/) { if (u ~ /V4/) out(14, 28); else if (u ~ /V3/) out(12, 24); else if (u ~ /V2/) out(10, 20); else out(8, 16) }
        if (u ~ /E5-269[57] V2/) out(12, 24)
        if (u ~ /E5-269[57] V3/) out(14, 28)
        if (u ~ /E5-2695 V4|E5-2697 V4|E5-2698 V3/) out(18, 36)
        if (u ~ /E5-2698 V4/) out(20, 40)
        if (u ~ /E5-269[69] V3/) out(18, 36)
        if (u ~ /E5-269[69] V4/) out(22, 44)

        # --- Intel Xeon Scalable Bronze / Silver / Gold / Platinum ---
        if (u ~ /BRONZE 3[12]04/) out(6, 6)
        if (u ~ /BRONZE 3[12]06/) out(8, 8)
        if (u ~ /SILVER (4108|4110|4208|4309Y)/) out(8, 16)
        if (u ~ /SILVER (4114|4210|4410T)/) out(10, 20)
        if (u ~ /SILVER (4116|4214|4310|4410Y)/) out(12, 24)
        if (u ~ /SILVER (4216|4314|4514Y)/) out(16, 32)
        if (u ~ /SILVER 4316/) out(20, 40)
        if (u ~ /GOLD (5118|5217|6126|6136|6246)/) { if (u ~ /5217/) out(8, 16); else out(12, 24) }
        if (u ~ /GOLD (5120|6132)/) out(14, 28)
        if (u ~ /GOLD (5218|6130|6226R|6242|6326)/) out(16, 32)
        if (u ~ /GOLD (5220|6140|6150|6240)/) out(18, 36)
        if (u ~ /GOLD (5218R|6133|6138|6148|6230|6248|6330)/) { if (u ~ /6248R/) out(24, 48); else if (u ~ /6230R/) out(26, 52); else if (u ~ /6330/) out(28, 56); else out(20, 40) }
        if (u ~ /GOLD (6152|6238)/) out(22, 44)
        if (u ~ /GOLD (5220R|5318Y|5418Y|6240R|6248R|6252|6342)/) out(24, 48)
        if (u ~ /GOLD (6230R)/) out(26, 52)
        if (u ~ /GOLD (6258R|6330|6348)/) out(28, 56)
        if (u ~ /GOLD (6338|6430|6438|6530)/) out(32, 64)
        if (u ~ /PLATINUM (8124M|8175M)/) { if (u ~ /8124M/) out(18, 36); else out(24, 48) }
        if (u ~ /PLATINUM (8160|8168|8259CL|8260|8268|8272CL|8275CL)/) { if (u ~ /8272CL/) out(26, 52); else out(24, 48) }
        if (u ~ /PLATINUM (8171M|8176|8180|8280)/) { if (u ~ /8171M/) out(26, 52); else out(28, 56) }
        if (u ~ /PLATINUM (8352Y|8358|8369B|8375C)/) out(32, 64)
        if (u ~ /PLATINUM (8360Y)/) out(36, 72)
        if (u ~ /PLATINUM (8380)/) out(40, 80)
        if (u ~ /PLATINUM (8457C|8468|8488C|8558)/) out(48, 96)
        if (u ~ /PLATINUM (8470)/) out(52, 104)
        if (u ~ /PLATINUM (8480|8580)/) { if (u ~ /8580/) out(60, 120); else out(56, 112) }
        if (u ~ /PLATINUM 8592/) out(64, 128)

        # --- Intel Core (Gen 6-14 Hybrid & Core Ultra 200) & Intel N/Atom ---
        if (u ~ /(^| )N(95|97|100|150)( |$)|J4125|C3558/) out(4, 4)
        if (u ~ /(^| )N30[05]( |$)|C3758/) out(8, 8)
        if (u ~ /I5-[89][456]00/) out(6, 6)
        if (u ~ /I5-(10400|11400|12400)/) out(6, 12)
        if (u ~ /I5-(12600K|13400|14400)/) out(10, 16)
        if (u ~ /I5-(13500|13600K|14500|14600K)/) out(14, 20)
        if (u ~ /I7-7700/) out(4, 8)
        if (u ~ /I7-8700/) out(6, 12)
        if (u ~ /I7-9700/) out(8, 8)
        if (u ~ /I7-(10700|11700)/) out(8, 16)
        if (u ~ /I7-12700/) out(12, 20)
        if (u ~ /I7-13700/) out(16, 24)
        if (u ~ /I7-14700/) out(20, 28)
        if (u ~ /I9-9900|I9-11900/) out(8, 16)
        if (u ~ /I9-10(850|900)/) out(10, 20)
        if (u ~ /I9-12900/) out(16, 24)
        if (u ~ /I9-(13900|14900)/) out(24, 32)
        if (u ~ /ULTRA 9 285/) out(24, 24)
        if (u ~ /ULTRA 7 265/) out(20, 20)
        if (u ~ /ULTRA 5 245/) out(14, 14)

        # --- AMD Ryzen & EPYC Explicit SKUs ---
        if (u ~ /RYZEN 5 3500/) out(6, 6)
        if (u ~ /RYZEN 5 [1234579]600|RYZEN 5 5500|RYZEN 5 7500F|EPYC 4244P/) out(6, 12)
        if (u ~ /RYZEN 7 ([123579]700|[123579]800)|EPYC (4344P|4364P|7232P|7252|7262|7F32)/) out(8, 16)
        if (u ~ /RYZEN 9 ([3579]900)|EPYC (4464P|4484PX|7272)/) out(12, 24)
        if (u ~ /RYZEN 9 ([3579]950)|EPYC (4564P|4584PX|7281|7282|7302|7313|7343|9124)/) out(16, 32)
        if (u ~ /EPYC (7351|7352|7401|7402|7413|7443|9224|9254)/) out(24, 48)
        if (u ~ /EPYC (7451|7452|7501|7502|7513|7542|7543|9334|9354|9374F)/) out(32, 64)
        if (u ~ /EPYC (7551|7552|7642|7643|7K62|7R32|9454|9474F)/) out(48, 96)
        if (u ~ /EPYC (7662|7702|7713|7742|7763|7773X|7B12|7B13|7R13|7T83|7V12|7V13|7Y83|9534|9554)/) out(64, 128)
        if (u ~ /EPYC (9634)/) out(84, 168)
        if (u ~ /EPYC (9654|9684X)/) out(96, 192)
        if (u ~ /EPYC (9754)/) out(128, 256)

        # --- ARM Server Chips ---
        if (u ~ /ALTRA Q64|GRAVITON[23]( |$)/) out(64, 64)
        if (u ~ /ALTRA Q80/) out(80, 80)
        if (u ~ /GRAVITON4/) out(96, 96)
        if (u ~ /ALTRA MAX M128/) out(128, 128)

        # --- Layer 3: AMD Raw "N-Core Processor" Brand String Fallback ---
        if (match(raw, /[0-9]+-[Cc]ore [Pp]rocessor/)) {
            s = substr(raw, RSTART, RLENGTH)
            sub(/[^0-9].*/, "", s)
            nc = s + 0
            if (nc > 0) out(nc, nc * 2)
        }
    }')
    if [[ "$spec" =~ ^[0-9]+\|[0-9]+$ ]]; then
        printf '%s\n' "$spec"
        return 0
    fi

    # Layer 4: Bare-metal per-socket fallback when running directly on physical hardware
    if [[ "$is_ded" == "1" ]] && ((os_cores > 0 && os_threads >= os_cores)); then
        local sk=$((os_socks > 0 ? os_socks : 1))
        printf '%d|%d\n' $((os_cores / sk)) $((os_threads / sk))
        return 0
    fi
    echo "|"
}

# ==============================================================================
# Full Module 1 Runner: Hardware + Dedicated SMART + Memory + FIO + GB5
# Generates Terminal Output, Lossless Dark-Card PNG #1, HW_JSON & HW_MD_SECTION
# ==============================================================================
# Normalize L3 cache string on VMs where hypervisors (QEMU/KVM/Proxmox) expose each vCPU
# as a separate 1-core virtual socket (Socket(s)=N, Core(s) per socket=1) and duplicate the
# host package L3 cache across all N virtual sockets (e.g. Ryzen 9950X 64 MiB * 16 = "1 GiB (16 instances)").
# Never divides bare-metal multi-socket servers or single-socket multi-CCD VMs.
normalize_vm_l3_cache() {
    local raw_l3="$1" is_ded="${2:-0}" spc="${3:-1}" cps="${4:-1}" sys_idx3_raw="${5:-}"
    local clean_l3
    clean_l3=$(LC_ALL=C awk '{
        s = $0
        gsub(/^[ \t]+|\([^)]*\)/, "", s)
        gsub(/[ \t]+$/, "", s)
        print s
    }' <<<"$raw_l3")
    if [[ -z "$clean_l3" ]] || [[ "$is_ded" == "1" ]] || ! [[ "$spc" =~ ^[0-9]+$ ]] || ((spc <= 1)); then
        printf '%s' "$clean_l3"
        return 0
    fi
    [[ "$cps" =~ ^[0-9]+$ ]] || cps=1
    LC_ALL=C awk -v RAW="$raw_l3" -v CLEAN="$clean_l3" -v SPC="$spc" -v CPS="$cps" -v SYS3="$sys_idx3_raw" '
    function to_kib(str,   val, u) {
        if (match(str, /^[ \t]*[0-9]+(\.[0-9]+)?/)) {
            val = substr(str, RSTART, RLENGTH) + 0
            u = tolower(substr(str, RSTART + RLENGTH))
            gsub(/^[ \t]+|[ \t]+$/, "", u)
            if (u ~ /^g/) return val * 1048576.0
            if (u ~ /^m/) return val * 1024.0
            if (u ~ /^k/ || u == "") return val
            if (u ~ /^b/) return val / 1024.0
        }
        return 0
    }
    function fmt_kib(k,   m, g) {
        if (k >= 1048576 && (k % 1048576 == 0)) return sprintf("%d GiB", k / 1048576)
        if (k >= 1048576) {
            g = k / 1048576.0
            return (int(g * 10 + 0.5) % 10 == 0) ? sprintf("%.0f GiB", g) : sprintf("%.1f GiB", g)
        }
        if (k >= 1024) {
            m = k / 1024.0
            return (int(m * 10 + 0.5) % 10 == 0) ? sprintf("%.0f MiB", m) : sprintf("%.1f MiB", m)
        }
        return sprintf("%.0f KiB", k)
    }
    BEGIN {
        inst = 0
        if (match(RAW, /\([0-9]+[ \t]+instances?\)/)) {
            s_in = substr(RAW, RSTART + 1, RLENGTH - 2)
            sub(/[ \t]+.*/, "", s_in)
            inst = s_in + 0
        }
        tot_k = to_kib(CLEAN)
        sys_k = to_kib(SYS3)
        if (tot_k <= 0) { printf "%s", CLEAN; exit }

        divide_n = 0
        if (inst > 1 && inst == SPC && CPS <= 2 && (tot_k / inst) >= 4096) {
            divide_n = inst
        } else if (inst == 0 && CPS == 1 && sys_k >= 4096 && int((tot_k / sys_k) + 0.5) == SPC) {
            divide_n = SPC
        }

        if (divide_n > 1) {
            per_k = int((tot_k / divide_n) + 0.5)
            printf "%s", fmt_kib(per_k)
        } else {
            printf "%s", CLEAN
        }
    }'
}

run_module_hardware() {
    local dir="$WORK_ROOT/mod_hw"
    mkdir -p "$dir"
    local tag_lbl="HW"
    [[ "$LANG_CODE" == "cn" ]] && tag_lbl="硬件体检"

    # ---------------- Stage 1: System, CPU, DMI & SMART ----------------
    start_spinner "$tag_lbl" "${L[prog_hw_sys]}" 10

    local idle_temp
    idle_temp=$(read_cpu_temp_c)

    detect_platform_and_virt "$dir/virt.kv"
    local is_dedicated is_container virt_label board_str bios_str has_ipmi balloon ksm cg_quota
    is_dedicated=$(kv_get "$dir/virt.kv" "is_dedicated")
    is_container=$(kv_get "$dir/virt.kv" "is_container")
    virt_label=$(kv_get "$dir/virt.kv" "virt_label")
    board_str=$(kv_get "$dir/virt.kv" "board_str")
    bios_str=$(kv_get "$dir/virt.kv" "bios_str")
    has_ipmi=$(kv_get "$dir/virt.kv" "has_ipmi")
    balloon=$(kv_get "$dir/virt.kv" "balloon")
    ksm=$(kv_get "$dir/virt.kv" "ksm")
    cg_quota=$(kv_get "$dir/virt.kv" "cg_quota")

    local steal_pct
    steal_pct=$(sample_cpu_steal_pct)
    read_clocksource_and_mitigations "$dir/clk_mit.kv"
    local clk_src mit_tot mit_safe mit_vuln
    clk_src=$(kv_get "$dir/clk_mit.kv" "clocksource")
    mit_tot=$(kv_get "$dir/clk_mit.kv" "mit_total")
    mit_safe=$(kv_get "$dir/clk_mit.kv" "mit_safe")
    mit_vuln=$(kv_get "$dir/clk_mit.kv" "mit_vuln")

    # OS, Kernel, TCP CC, Uptime, Load
    local os_pretty="" kernel_ver arch_raw tcp_cc="" qdisc="" uptime_str="" load_str=""
    if [[ -r /etc/os-release ]]; then
        os_pretty=$(awk -F= '/^PRETTY_NAME=/{gsub(/^"|"$/, "", $2); print $2; exit}' /etc/os-release 2>/dev/null || true)
    fi
    [[ -z "$os_pretty" ]] && os_pretty="$(uname -s) $(uname -r)"
    kernel_ver=$(uname -r 2>/dev/null || echo "unknown")
    arch_raw=$(uname -m 2>/dev/null || echo "unknown")
    [[ -r /proc/sys/net/ipv4/tcp_congestion_control ]] && tcp_cc=$(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null || true)
    [[ -r /proc/sys/net/core/default_qdisc ]] && qdisc=$(cat /proc/sys/net/core/default_qdisc 2>/dev/null || true)
    if [[ -r /proc/uptime ]]; then
        uptime_str=$(awk -v lang="$LANG_CODE" '{
            s = int($1); d = int(s / 86400); h = int((s % 86400) / 3600); m = int((s % 3600) / 60)
            if (lang == "en") {
                if (d > 0) printf "%dd %dh %dm", d, h, m
                else printf "%dh %dm", h, m
            } else {
                if (d > 0) printf "%d天 %d小时 %d分", d, h, m
                else printf "%d小时 %d分", h, m
            }
        }' /proc/uptime)
    fi
    [[ -r /proc/loadavg ]] && load_str=$(awk '{printf "%s, %s, %s", $1, $2, $3}' /proc/loadavg)

    # CPU Info
    local raw_cpu_model="" cpu_model="" cpu_threads=0 cpu_cores=0 cpu_sockets=0 cpu_mhz="" cpu_max_mhz="" l2_cache="" l3_cache="" cpu_flags=""
    if command -v lscpu >/dev/null 2>&1; then
        local lsc
        lsc=$(LC_ALL=C lscpu 2>/dev/null || true)
        raw_cpu_model=$(awk -F: '/^Model name:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit}' <<<"$lsc")
        cpu_threads=$(awk -F: '/^CPU\(s\):/ {gsub(/[^0-9]/, "", $2); print $2; exit}' <<<"$lsc")
        local cps spc
        cps=$(awk -F: '/^Core\(s\) per socket:/ {gsub(/[^0-9]/, "", $2); print $2; exit}' <<<"$lsc")
        spc=$(awk -F: '/^Socket\(s\):/ {gsub(/[^0-9]/, "", $2); print $2; exit}' <<<"$lsc")
        if [[ "$cps" =~ ^[0-9]+$ && "$spc" =~ ^[0-9]+$ ]] && ((cps > 0 && spc > 0)); then
            cpu_sockets=$spc
            cpu_cores=$((cps * spc))
        fi
        cpu_max_mhz=$(awk -F: '/^CPU max MHz:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); printf "%.0f", $2; exit}' <<<"$lsc")
        cpu_mhz=$(awk -F: '/^CPU MHz:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); printf "%.0f", $2; exit}' <<<"$lsc")
        local raw_l3_line="" sys_idx3_sz=""
        l2_cache=$(awk -F: '/^L2 cache:/ {gsub(/^[ \t]+|\([^)]*\)/, "", $2); gsub(/[ \t]+$/, "", $2); print $2; exit}' <<<"$lsc")
        raw_l3_line=$(awk -F: '/^L3 cache:/ {sub(/^[^:]+:[ \t]*/, "", $0); print $0; exit}' <<<"$lsc")
        [[ -r /sys/devices/system/cpu/cpu0/cache/index3/size ]] && \
            sys_idx3_sz=$(cat /sys/devices/system/cpu/cpu0/cache/index3/size 2>/dev/null || true)
        [[ -n "$raw_l3_line" ]] && l3_cache=$(normalize_vm_l3_cache "$raw_l3_line" "$is_dedicated" "${spc:-1}" "${cps:-1}" "$sys_idx3_sz")
        cpu_flags=$(awk -F: '/^Flags:/ {print tolower($2); exit}' <<<"$lsc")
    fi
    if [[ -r /proc/cpuinfo ]]; then
        [[ -z "$raw_cpu_model" ]] && raw_cpu_model=$(awk -F: '/^(model name|Processor|Hardware|cpu model)[ \t]*:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); if ($2 != "") {print $2; exit}}' /proc/cpuinfo)
        if [[ ! "$cpu_threads" =~ ^[0-9]+$ ]] || ((cpu_threads == 0)); then
            cpu_threads=$(grep -c '^processor[[:space:]]*:' /proc/cpuinfo 2>/dev/null || echo 1)
        fi
        [[ -z "$cpu_mhz" ]] && cpu_mhz=$(awk -F: '/^cpu MHz/ {printf "%.0f", $2; exit}' /proc/cpuinfo)
        [[ -z "$l3_cache" ]] && l3_cache=$(awk -F: '/^cache size/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit}' /proc/cpuinfo)
        [[ -z "$cpu_flags" ]] && cpu_flags=$(awk -F: '/^(flags|Features)[ \t]*:/ {print tolower($2); exit}' /proc/cpuinfo)
    fi
    [[ -z "$cpu_max_mhz" && -r /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq ]] && \
        cpu_max_mhz=$(awk '{printf "%.0f", $1 / 1000.0}' /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null || true)
    cpu_model=$(printf '%s' "$raw_cpu_model" | sed -E 's/\(R\)|\(TM\)|\(tm\)//g; s/[[:space:]]+CPU[[:space:]]+@/ @/g; s/[[:space:]]+[0-9]+-Core Processor//g; s/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//')
    ((cpu_cores <= 0)) && cpu_cores=$cpu_threads

    local cpu_nat_c="" cpu_nat_t=""
    IFS='|' read -r cpu_nat_c cpu_nat_t <<<"$(resolve_cpu_native_spec "$raw_cpu_model" "$is_dedicated" "$cpu_cores" "$cpu_threads" "$cpu_sockets")"

    # CPU Feature flags
    local f_virt=0 f_aes=0 f_avx2=0 f_avx512=0 f_sha=0 f_neon=0 f_sve=0
    [[ " $cpu_flags " =~ [[:space:]](vmx|svm)[[:space:]] ]] && f_virt=1
    [[ " $cpu_flags " =~ [[:space:]](aes|pmull)[[:space:]] ]] && f_aes=1
    [[ " $cpu_flags " =~ [[:space:]]avx2[[:space:]] ]] && f_avx2=1
    [[ " $cpu_flags " =~ [[:space:]]avx512f[[:space:]] ]] && f_avx512=1
    [[ " $cpu_flags " =~ [[:space:]](sha_ni|sha1|sha2)[[:space:]] ]] && f_sha=1
    [[ " $cpu_flags " =~ [[:space:]](asimd|neon)[[:space:]] ]] && f_neon=1
    [[ " $cpu_flags " =~ [[:space:]]sve[[:space:]] ]] && f_sve=1

    # Memory & Swap totals (supports old kernels / OpenVZ lacking MemAvailable)
    local mem_tot_kb=0 mem_avail_kb=0 swap_tot_kb=0 swap_free_kb=0
    IFS='|' read -r mem_tot_kb mem_avail_kb swap_tot_kb swap_free_kb <<<"$(read_live_mem_kb)"
    local mem_used_kb=$((mem_tot_kb > mem_avail_kb ? mem_tot_kb - mem_avail_kb : 0))
    local swap_used_kb=$((swap_tot_kb > swap_free_kb ? swap_tot_kb - swap_free_kb : 0))
    local mem_pct=0
    ((mem_tot_kb > 0)) && mem_pct=$((mem_used_kb * 100 / mem_tot_kb))

    collect_dimm_topology "$is_dedicated" "$dir/dimm.kv"
    collect_physical_nics "$dir/nics.list" "$dir/bmc_nics.list"
    collect_ipmi_bmc_health "$is_dedicated" "$has_ipmi" "$dir/bmc_nics.list" "$dir/bmc.kv"
    collect_disks_smart "$is_dedicated" "$dir/disks.list"

    # GPU Detection (discrete GPUs or Bare-Metal GPUs)
    local gpu_str=""
    if command -v nvidia-smi >/dev/null 2>&1; then
        gpu_str=$(nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>/dev/null | head -n 2 | awk -F',' '{gsub(/^[ \t]+|[ \t]+$/,"",$1); gsub(/^[ \t]+|[ \t]+$/,"",$2); gsub(/^[ \t]+|[ \t]+$/,"",$3); printf "%s (%s, Driver %s) ", $1, $2, $3}' | sed 's/[[:space:]]*$//')
    elif command -v lspci >/dev/null 2>&1; then
        gpu_str=$(lspci 2>/dev/null | grep -iE 'VGA compatible controller|3D controller|Display controller' | grep -viE 'QEMU|Virtio|bochs|1234:1111|Cirrus|VMware SVGA|VMware|Microsoft Basic|ASPEED|Matrox G200|Red Hat' | sed -E 's/^[^:]+: [^:]+: //; s/\(rev [^)]+\)//g; s/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//' | paste -sd '; ' -)
        if [[ -z "$gpu_str" && $is_dedicated -eq 1 ]]; then
            gpu_str=$(lspci 2>/dev/null | grep -iE 'VGA compatible controller|3D controller|Display controller' | sed -E 's/^[^:]+: [^:]+: //; s/\(rev [^)]+\)//g; s/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//' | head -n 1)
        fi
    fi

    # Total real filesystem disk usage + Software/Hardware RAID summary
    local fs_tot_b=0 fs_used_b=0 fs_pct=0
    read -r fs_tot_b fs_used_b fs_pct < <(df -B1 -P 2>/dev/null | awk '
        BEGIN {
            skip["tmpfs"]=1; skip["devtmpfs"]=1; skip["udev"]=1; skip["overlay"]=1
            skip["shm"]=1; skip["squashfs"]=1; skip["iso9660"]=1
        }
        NR > 1 && $1 ~ /^\// {
            if ($1 in seen) next
            seen[$1] = 1
            T += $2; U += $3
        }
        END {
            pct = (T > 0 ? int(U * 100 / T) : 0)
            printf "%.0f %.0f %d\n", T + 0, U + 0, pct
        }')

    local raid_summary="" raid_degraded=0
    if [[ -r /proc/mdstat ]] && grep -q '^md[0-9]' /proc/mdstat 2>/dev/null; then
        IFS='|' read -r raid_degraded raid_summary < <(awk -v lang="$LANG_CODE" '
            /^md[0-9]+[ \t]*:[ \t]*active/ {
                if (cur_md != "") flush_md()
                cur_md = $1; cur_lvl = toupper($4); cur_devs = ""; cur_state = ""
                for (i = 5; i <= NF; i++) {
                    d = $i; sub(/\[[0-9]+\].*/, "", d)
                    cur_devs = (cur_devs == "" ? d : cur_devs "+" d)
                }
                next
            }
            cur_md != "" && /\[[U_]+\]/ {
                if (match($0, /\[[U_]+\]/)) {
                    cur_state = substr($0, RSTART, RLENGTH)
                    if (cur_state ~ /_/) deg = 1
                }
            }
            cur_md != "" && NF == 0 { flush_md(); cur_md = "" }
            function flush_md(   st_lbl) {
                st_lbl = cur_state
                if (cur_state ~ /_/) st_lbl = (lang == "en" ? "DEGRADED " : "降级 ") cur_state
                if (out != "") out = out "; "
                out = out sprintf("%s (%s: %s%s)", cur_md, cur_lvl, cur_devs, (st_lbl != "" ? " " st_lbl : ""))
            }
            END {
                if (cur_md != "") flush_md()
                printf "%d|%s\n", deg + 0, out
            }' /proc/mdstat)
    fi
    if command -v lspci >/dev/null 2>&1; then
        local hw_raid
        hw_raid=$(lspci 2>/dev/null | grep -i 'RAID bus controller' | sed -E 's/^[^:]+: [^:]+: //; s/\(rev [^)]+\)//g; s/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//' | head -n 1 || true)
        if [[ -n "$hw_raid" ]]; then
            [[ -n "$raid_summary" ]] && raid_summary="${hw_raid} · ${raid_summary}" || raid_summary="$hw_raid"
        fi
    fi
    if command -v zpool >/dev/null 2>&1; then
        local zp
        zp=$(zpool list -H -o name,size,health 2>/dev/null | awk '{printf "ZFS:%s(%s,%s) ", $1, $2, $3}' | sed 's/[[:space:]]*$//' || true)
        if [[ -n "$zp" ]]; then
            [[ "$zp" =~ DEGRADED|FAULTED ]] && raid_degraded=1
            raid_summary="${raid_summary:+${raid_summary}; }${zp}"
        fi
    fi

    # ---------------- Stage 2: Memory Benchmark ----------------
    if [[ $SKIP_MEMBENCH -eq 0 ]]; then
        start_spinner "$tag_lbl" "${L[prog_hw_mem]}" 28
        run_memory_benchmark "$mem_avail_kb" "$dir/membench.kv"
    fi

    # ---------------- Stage 3: FIO Disk Benchmark (Multi-Disk Deduplicated & Up to 8GiB) ----------------
    if [[ $SKIP_FIO -eq 0 ]]; then
        start_spinner "$tag_lbl" "${L[prog_hw_fio]}" 48
        run_fio_or_dd_benchmark "$dir/fio.kv" "$dir/disks.list"
    fi

    # ---------------- Stage 4: Geekbench 5 CPU Benchmark ----------------
    if [[ $SKIP_GB5 -eq 0 ]]; then
        start_spinner "$tag_lbl" "${L[prog_hw_gb5]}" 72
        run_gb5_benchmark "$mem_avail_kb" "$swap_free_kb" "$is_container" "$dir/gb5.kv"
    fi
    stop_spinner

    local peak_temp
    peak_temp=$(kv_get "$dir/gb5.kv" "peak_temp")
    if [[ -z "$peak_temp" ]]; then
        peak_temp=$(read_cpu_temp_c)
    fi

    # Extract parsed values for rendering
    local mem_w mem_r mem_c mem_lat mem_l1 mem_l2 mem_l3 jit_p50 jit_p99 mem_ws_mb mem_ws_lbl=""
    local ecc_type slots_u slots_t chan_u freq_note edac_on edac_ce edac_ue dimm_sum
    mem_w=$(kv_get "$dir/membench.kv" "write_mbs")
    mem_r=$(kv_get "$dir/membench.kv" "read_mbs")
    mem_c=$(kv_get "$dir/membench.kv" "copy_mbs")
    mem_lat=$(kv_get "$dir/membench.kv" "latency_ns")
    mem_l1=$(kv_get "$dir/membench.kv" "l1_ns")
    mem_l2=$(kv_get "$dir/membench.kv" "l2_ns")
    mem_l3=$(kv_get "$dir/membench.kv" "l3_ns")
    jit_p50=$(kv_get "$dir/membench.kv" "jit_p50_us")
    jit_p99=$(kv_get "$dir/membench.kv" "jit_p99_us")
    mem_ws_mb=$(kv_get "$dir/membench.kv" "working_set_mb")
    [[ "$mem_ws_mb" =~ ^[0-9]+$ ]] && ((mem_ws_mb > 0)) && mem_ws_lbl=$(fmt_fio_size_mb "$mem_ws_mb")

    ecc_type=$(kv_get "$dir/dimm.kv" "ecc_type")
    slots_u=$(kv_get "$dir/dimm.kv" "slots_used")
    slots_t=$(kv_get "$dir/dimm.kv" "slots_total")
    chan_u=$(kv_get "$dir/dimm.kv" "channels_used")
    freq_note=$(kv_get "$dir/dimm.kv" "freq_note")
    edac_on=$(kv_get "$dir/dimm.kv" "edac_present")
    edac_ce=$(kv_get "$dir/dimm.kv" "edac_ce")
    edac_ue=$(kv_get "$dir/dimm.kv" "edac_ue")
    dimm_sum=$(kv_get "$dir/dimm.kv" "dimm_summary")

    local bmc_usb psu_str fan_str inlet_c
    bmc_usb=$(kv_get "$dir/bmc.kv" "bmc_usb")
    psu_str=$(kv_get "$dir/bmc.kv" "psu_str")
    fan_str=$(kv_get "$dir/bmc.kv" "fan_str")
    inlet_c=$(kv_get "$dir/bmc.kv" "inlet_c")

    local gb_st gb_url gb_claim gb_single gb_multi gb_src peak_watts load_mhz load_steal cg_th_delta th_ev_delta
    gb_st=$(kv_get "$dir/gb5.kv" "status")
    gb_url=$(kv_get "$dir/gb5.kv" "url")
    gb_claim=$(kv_get "$dir/gb5.kv" "claim_url")
    gb_single=$(kv_get "$dir/gb5.kv" "single")
    gb_multi=$(kv_get "$dir/gb5.kv" "multi")
    gb_src=$(kv_get "$dir/gb5.kv" "source")
    peak_watts=$(kv_get "$dir/gb5.kv" "peak_watts")
    load_mhz=$(kv_get "$dir/gb5.kv" "load_avg_mhz")
    load_steal=$(kv_get "$dir/gb5.kv" "load_steal_pct")
    cg_th_delta=$(kv_get "$dir/gb5.kv" "cg_throttled_delta")
    th_ev_delta=$(kv_get "$dir/gb5.kv" "thermal_throttle_delta")

    local fio_eng fio_fs fio_mnt fio_sz fio_trim fio_sched fio_cnt=0
    fio_eng=$(kv_get "$dir/fio.kv" "engine")
    fio_fs=$(kv_get "$dir/fio.kv" "fstype")
    fio_mnt=$(mask_fs_path "$(kv_get "$dir/fio.kv" "mount")")
    fio_sz=$(kv_get "$dir/fio.kv" "size_mb")
    fio_trim=$(kv_get "$dir/fio.kv" "trim_ok")
    fio_sched=$(kv_get "$dir/fio.kv" "io_sched")
    [[ -f "$dir/fio_count" ]] && fio_cnt=$(cat "$dir/fio_count" 2>/dev/null || echo 1)
    [[ "$fio_cnt" =~ ^[0-9]+$ ]] || fio_cnt=1

    # Build top summary pill tag for unified Markdown overview
    local virt_short="VPS"
    [[ $is_dedicated -eq 1 ]] && virt_short="Dedicated"
    [[ $is_container -eq 1 ]] && virt_short="Container"
    [[ "$virt_label" == KVM* ]] && virt_short="KVM"
    SUMMARY_PILLS_PLAIN="${virt_short} · ${cpu_model:-CPU} (${cpu_threads}T) · RAM $(fmt_iec_bytes $((mem_tot_kb * 1024)))"
    [[ "$gb_single" =~ ^[0-9]+$ ]] && SUMMARY_PILLS_PLAIN+=" · GB5 ${gb_single}/${gb_multi}"

    # ---------------- Build 72-Col ANSI Report ----------------
    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0

    local cpu_model_disp="${cpu_model:-Unknown CPU}"
    if [[ "$cpu_nat_c" =~ ^[0-9]+$ && "$cpu_nat_t" =~ ^[0-9]+$ ]] && ((cpu_nat_c > 0)); then
        if [[ $is_dedicated -eq 1 ]] && ((cpu_sockets > 1)); then
            if ((cn)); then
                cpu_model_disp="${cpu_sockets}x ${cpu_model_disp} (单颗${cpu_nat_c}核${cpu_nat_t}线程)"
            else
                cpu_model_disp="${cpu_sockets}x ${cpu_model_disp} (${cpu_nat_c}C/${cpu_nat_t}T each)"
            fi
        else
            if ((cn)); then
                cpu_model_disp="${cpu_model_disp} (${cpu_nat_c}核${cpu_nat_t}线程)"
            else
                cpu_model_disp="${cpu_model_disp} (${cpu_nat_c}C/${cpu_nat_t}T)"
            fi
        fi
    fi

    local topo_str
    if [[ $is_dedicated -eq 1 ]]; then
        topo_str="${cpu_cores} Cores / ${cpu_threads} Threads"
        ((cn)) && topo_str="${cpu_cores} 物理核 / ${cpu_threads} 线程"
        ((cpu_sockets > 1)) && topo_str="${cpu_sockets} Sockets · ${topo_str}"
    else
        topo_str="${cpu_threads} vCPU"
    fi
    if [[ -n "$cpu_max_mhz" && "$cpu_max_mhz" != "0" ]]; then
        topo_str+=" · Max ${cpu_max_mhz} MHz"
    elif [[ -n "$cpu_mhz" && "$cpu_mhz" != "0" ]]; then
        topo_str+=" · ${cpu_mhz} MHz"
    fi
    local cache_str=""
    [[ -n "$l2_cache" ]] && cache_str="L2 ${l2_cache}"
    if [[ -n "$l3_cache" ]]; then
        [[ -n "$cache_str" ]] && cache_str+=" / L3 ${l3_cache}" || cache_str="L3 ${l3_cache}"
    fi

    local mem_line swap_line fs_line
    mem_line="$(fmt_iec_bytes $((mem_used_kb * 1024))) / $(fmt_iec_bytes $((mem_tot_kb * 1024))) (${mem_pct}%)"
    if ((swap_tot_kb > 0)); then
        swap_line="$(fmt_iec_bytes $((swap_used_kb * 1024))) / $(fmt_iec_bytes $((swap_tot_kb * 1024)))"
    else
        ((cn)) && swap_line="未启用" || swap_line="Disabled"
    fi
    fs_line="$(fmt_iec_bytes "$fs_used_b") / $(fmt_iec_bytes "$fs_tot_b") (${fs_pct}%)"
    [[ -n "$fio_fs" ]] && fs_line+=" · ${fio_fs}${fio_mnt:+ ($fio_mnt)}"

    local report
    report=$(
        printf '%72s\n' '' | tr ' ' '#'
        center_line_72 "${Font_B}${Font_White}${L[hw_head_title]}${Font_Suffix}"
        center_line_72 "${L[head_time]}  $(mod_ver_tag "$HW_MOD_VERSION")"
        [[ -n "$PROJECT_URL" ]] && center_line_72 "${L[head_repo_lbl]}${Font_Cyan}${PROJECT_URL}${Font_Suffix}"
        printf '%72s\n' '' | tr ' ' '#'

        # Section 1: System Information
        local clk_col="$Font_Green"
        [[ "$clk_src" =~ ^(hpet|acpi_pm|jiffies)$ ]] && clk_col="$Font_Yellow"
        [[ "${mit_vuln:-0}" -gt 0 ]] 2>/dev/null && clk_col="$Font_Yellow"

        if ((cn)); then
            print_section_header "一、系统信息"
            print_s1_wrapped "操作系统：      " "${os_pretty} (${arch_raw})" "$Font_Green"
            print_s1_wrapped "内核与拥塞：    " "Linux ${kernel_ver} · TCP ${tcp_cc:-unknown}${qdisc:+ + $qdisc}" "$Font_Green"
            if [[ -n "$clk_src" || "${mit_tot:-0}" -gt 0 ]]; then
                local cm_txt=""
                [[ -n "$clk_src" ]] && cm_txt="时钟源 ${clk_src}"
                if ((mit_tot > 0)); then
                    [[ -n "$cm_txt" ]] && cm_txt+=" · "
                    cm_txt+="漏洞缓解 ${mit_safe}/${mit_tot}"
                    ((mit_vuln > 0)) && cm_txt+=" (${mit_vuln}项未启用)"
                fi
                if [[ $is_dedicated -eq 1 && -n "$jit_p99" && "$jit_p99" != "0.0" ]]; then
                    cm_txt+=" · 调度唤醒 ${jit_p50}/${jit_p99}us"
                fi
                print_s1_wrapped "时钟与安全：    " "$cm_txt" "$clk_col"
            fi
            [[ -n "$uptime_str" ]] && print_s1_wrapped "运行与负载：    " "${uptime_str}${load_str:+ · 负载 $load_str}" "$Font_Green"
            printf "${Font_Cyan}平台架构：      ${Font_Suffix}"
            if [[ $is_dedicated -eq 1 ]]; then
                printf "${Back_Green}${Font_White}${Font_B} 独立物理服务器 ${Font_Suffix}"
                if [[ $has_ipmi -eq 1 ]]; then
                    printf " ${Back_Cyan}${Font_White}${Font_B} IPMI/BMC ${Font_Suffix}"
                fi
                printf "\n"
                [[ -n "$board_str" ]] && print_s1_wrapped "主板型号：      " "$board_str" "$Font_Green"
                [[ -n "$bios_str" ]] && print_s1_wrapped "BIOS 版本：     " "$bios_str" "$Font_Green"
                if [[ -n "$psu_str" || -n "$fan_str" || -n "$inlet_c" || -n "$bmc_usb" ]]; then
                    local oob_txt="" oob_col="$Font_Green"
                    [[ -n "$psu_str" ]] && oob_txt="$psu_str"
                    [[ -n "$fan_str" ]] && oob_txt="${oob_txt:+${oob_txt} · }${fan_str}"
                    [[ -n "$inlet_c" ]] && oob_txt="${oob_txt:+${oob_txt} · }进风 ${inlet_c}"
                    [[ -n "$bmc_usb" ]] && oob_txt="${oob_txt:+${oob_txt} · }BMC虚拟口 ${bmc_usb}"
                    [[ "$oob_txt" == *"告警"* ]] && oob_col="$Font_Yellow"
                    print_s1_wrapped "带外与电源：    " "$oob_txt" "$oob_col"
                fi
            else
                if [[ $is_container -eq 1 ]]; then
                    printf "${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}\n" "$virt_label"
                else
                    printf "${Back_Cyan}${Font_White}${Font_B} %s ${Font_Suffix}\n" "$virt_label"
                fi
                local ov_txt="Balloon:"
                [[ $balloon -eq 1 ]] && ov_txt+="开启" || ov_txt+="关闭"
                ov_txt+=" · KSM:"
                [[ $ksm -eq 1 ]] && ov_txt+="开启" || ov_txt+="关闭"
                [[ -n "$cg_quota" ]] && ov_txt+=" · Quota:${cg_quota}"
                local ov_col="$Font_Green"
                [[ $ksm -eq 1 ]] && ov_col="$Font_Yellow"
                print_s1_wrapped "虚拟化特征：    " "$ov_txt" "$ov_col"

                local ct_txt="待机Steal ${steal_pct:-0.0}%"
                [[ -n "$load_steal" ]] && ct_txt+=" · 满载Steal ${load_steal}%"
                ct_txt+=" · 限流 ${cg_th_delta:-0}次"
                if [[ -n "$jit_p99" && "$jit_p99" != "0.0" ]]; then
                    ct_txt+=" · 唤醒P50/P99 ${jit_p50}/${jit_p99}us"
                fi
                local ct_col="$Font_Green"
                if awk -v s1="${steal_pct:-0}" -v s2="${load_steal:-0}" -v j="${jit_p99:-0}" \
                    'BEGIN { exit !(s1+0 >= 5.0 || s2+0 >= 5.0 || j+0 >= 2500.0) }'; then
                    ct_col="$Font_Red"
                elif awk -v s1="${steal_pct:-0}" -v s2="${load_steal:-0}" -v j="${jit_p99:-0}" -v th="${cg_th_delta:-0}" \
                    'BEGIN { exit !(s1+0 >= 1.5 || s2+0 >= 1.5 || j+0 >= 800.0 || th+0 > 0) }'; then
                    ct_col="$Font_Yellow"
                fi
                print_s1_wrapped "争抢与调度：    " "$ct_txt" "$ct_col"
            fi
            if [[ -s "$dir/nics.list" && $is_dedicated -eq 1 ]]; then
                local n_idx=0 n_name n_desc n_spd n_oper n_max n_cap n_med n_pcie n_pdown n_drv n_q n_err n_flaps n_dom
                while IFS='|' read -r n_name n_desc n_spd n_oper n_max n_cap n_med n_pcie n_pdown n_drv n_q n_err n_flaps n_dom; do
                    [[ -z "$n_name" ]] && continue
                    n_idx=$((n_idx + 1))
                    local n_lbl="" med_zh="" spd_tag="" hw_tail="" n_col="$Font_Green"
                    ((n_idx == 1)) && n_lbl="物理网卡：      "
                    [[ "$n_med" == "TP" ]] && med_zh="电口"
                    [[ "$n_med" == "FIBRE" ]] && med_zh="光口"
                    [[ "$n_med" == "DAC" ]] && med_zh="DAC"
                    if [[ "$n_cap" == "1" && -n "$n_max" ]]; then
                        spd_tag="${n_spd} · 上限${n_max}${med_zh:+ $med_zh}"
                    elif [[ "$n_oper" != "up" && -n "$n_max" ]]; then
                        spd_tag="${n_spd} · ${n_max}${med_zh:+ $med_zh}"
                    else
                        spd_tag="${n_spd}${med_zh:+ $med_zh}"
                    fi
                    hw_tail="$n_desc"
                    [[ -n "$n_pcie" ]] && hw_tail+=" · ${n_pcie}"
                    if [[ -n "$n_drv" ]]; then
                        hw_tail+=" · ${n_drv}$([[ "${n_q:-0}" -gt 0 ]] && printf "(%sQ)" "$n_q" || true)"
                    fi
                    if [[ "${n_err:-0}" -gt 0 ]] 2>/dev/null; then
                        hw_tail+=" · 错包:${n_err}"
                        n_col="$Font_Yellow"
                    fi
                    if [[ "${n_flaps:-0}" -gt 5 ]] 2>/dev/null; then
                        hw_tail+=" · 闪断:${n_flaps}"
                        n_col="$Font_Yellow"
                    fi
                    [[ "$n_pdown" == "1" ]] && n_col="$Font_Yellow"
                    print_s1_wrapped "$n_lbl" "${n_name} [${spd_tag}] ${hw_tail}" "$n_col"
                    [[ -n "$n_dom" ]] && print_s1_wrapped "" "光模块: ${n_dom}" "$Font_Green"
                done <"$dir/nics.list"
            fi
            [[ -n "$gpu_str" ]] && print_s1_wrapped "图形设备：      " "$gpu_str" "$Font_Green"
        else
            print_section_header "1. System Information"
            print_s1_wrapped "OS & Arch:          " "${os_pretty} (${arch_raw})" "$Font_Green"
            print_s1_wrapped "Kernel & TCP:       " "Linux ${kernel_ver} · ${tcp_cc:-unknown}${qdisc:+ + $qdisc}" "$Font_Green"
            if [[ -n "$clk_src" || "${mit_tot:-0}" -gt 0 ]]; then
                local cm_txt=""
                [[ -n "$clk_src" ]] && cm_txt="Clock ${clk_src}"
                if ((mit_tot > 0)); then
                    [[ -n "$cm_txt" ]] && cm_txt+=" · "
                    cm_txt+="Mitigations ${mit_safe}/${mit_tot}"
                    ((mit_vuln > 0)) && cm_txt+=" (${mit_vuln} off)"
                fi
                if [[ $is_dedicated -eq 1 && -n "$jit_p99" && "$jit_p99" != "0.0" ]]; then
                    cm_txt+=" · Wakeup ${jit_p50}/${jit_p99}us"
                fi
                print_s1_wrapped "Clock & Security:   " "$cm_txt" "$clk_col"
            fi
            [[ -n "$uptime_str" ]] && print_s1_wrapped "Uptime & Load:      " "${uptime_str}${load_str:+ · Load $load_str}" "$Font_Green"
            printf "${Font_Cyan}Platform:           ${Font_Suffix}"
            if [[ $is_dedicated -eq 1 ]]; then
                printf "${Back_Green}${Font_White}${Font_B} Bare-Metal ${Font_Suffix}"
                [[ $has_ipmi -eq 1 ]] && printf " ${Back_Cyan}${Font_White}${Font_B} IPMI/BMC ${Font_Suffix}"
                printf "\n"
                [[ -n "$board_str" ]] && print_s1_wrapped "Motherboard:        " "$board_str" "$Font_Green"
                [[ -n "$bios_str" ]] && print_s1_wrapped "BIOS Version:       " "$bios_str" "$Font_Green"
                if [[ -n "$psu_str" || -n "$fan_str" || -n "$inlet_c" || -n "$bmc_usb" ]]; then
                    local oob_txt=""
                    [[ -n "$psu_str" ]] && oob_txt="$psu_str"
                    [[ -n "$fan_str" ]] && oob_txt="${oob_txt:+${oob_txt} · }${fan_str}"
                    [[ -n "$inlet_c" ]] && oob_txt="${oob_txt:+${oob_txt} · }Inlet ${inlet_c}"
                    [[ -n "$bmc_usb" ]] && oob_txt="${oob_txt:+${oob_txt} · }BMC-USB ${bmc_usb}"
                    print_s1_wrapped "BMC & Power:        " "$oob_txt" "$Font_Green"
                fi
            else
                printf "${Back_Cyan}${Font_White}${Font_B} %s ${Font_Suffix}\n" "$virt_label"
                local ov_txt
                ov_txt="Balloon:$([[ $balloon -eq 1 ]] && echo On || echo Off) · KSM:$([[ $ksm -eq 1 ]] && echo On || echo Off)${cg_quota:+ · Quota:$cg_quota}"
                print_s1_wrapped "VM Features:        " "$ov_txt" "$Font_Green"

                local ct_txt="IdleSteal ${steal_pct:-0.0}%${load_steal:+ · LoadSteal ${load_steal}%} · Throttled ${cg_th_delta:-0}"
                [[ -n "$jit_p99" && "$jit_p99" != "0.0" ]] && ct_txt+=" · Jitter ${jit_p50}/${jit_p99}us"
                print_s1_wrapped "vCPU Contention:    " "$ct_txt" "$Font_Green"
            fi
            if [[ -s "$dir/nics.list" && $is_dedicated -eq 1 ]]; then
                local n_idx=0 n_name n_desc n_spd n_oper n_max n_cap n_med n_pcie n_pdown n_drv n_q n_err n_flaps n_dom
                while IFS='|' read -r n_name n_desc n_spd n_oper n_max n_cap n_med n_pcie n_pdown n_drv n_q n_err n_flaps n_dom; do
                    [[ -z "$n_name" ]] && continue
                    n_idx=$((n_idx + 1))
                    local n_lbl="" spd_tag="" hw_tail="" n_col="$Font_Green"
                    ((n_idx == 1)) && n_lbl="Physical NICs:      "
                    if [[ "$n_cap" == "1" && -n "$n_max" ]]; then
                        spd_tag="${n_spd} · Max ${n_max}${n_med:+ $n_med}"
                    elif [[ "$n_oper" != "up" && -n "$n_max" ]]; then
                        spd_tag="${n_spd} · ${n_max}${n_med:+ $n_med}"
                    else
                        spd_tag="${n_spd}${n_med:+ $n_med}"
                    fi
                    hw_tail="${n_desc}${n_pcie:+ · $n_pcie}${n_drv:+ · $n_drv}"
                    [[ "${n_err:-0}" -gt 0 ]] 2>/dev/null && { hw_tail+=" · Err:${n_err}"; n_col="$Font_Yellow"; }
                    [[ "$n_pdown" == "1" ]] && n_col="$Font_Yellow"
                    print_s1_wrapped "$n_lbl" "${n_name} [${spd_tag}] ${hw_tail}" "$n_col"
                    [[ -n "$n_dom" ]] && print_s1_wrapped "" "Transceiver: ${n_dom}" "$Font_Green"
                done <"$dir/nics.list"
            fi
            [[ -n "$gpu_str" ]] && print_s1_wrapped "GPU Device:         " "$gpu_str" "$Font_Green"
        fi

        # Section 2: Processor
        if ((cn)); then
            print_section_header "二、处理器"
            print_s1_wrapped "处理器型号：    " "$cpu_model_disp" "$Font_Green"
            print_s1_wrapped "核心与缓存：    " "${topo_str}${cache_str:+ · $cache_str}" "$Font_Green"
            printf "${Font_Cyan}指令集扩展：    ${Font_Suffix}"
        else
            print_section_header "2. Processor"
            print_s1_wrapped "CPU Model:          " "$cpu_model_disp" "$Font_Green"
            print_s1_wrapped "Topology & Cache:   " "${topo_str}${cache_str:+ · $cache_str}" "$Font_Green"
            printf "${Font_Cyan}ISA Extensions:     ${Font_Suffix}"
        fi
        _isa_pill() {
            local on="$1" txt="$2"
            if [[ "$on" == "1" ]]; then
                printf "${Back_Green}${Font_White}${Font_B} %s ${Font_Suffix} " "$txt"
            else
                printf "${Back_Red}${Font_White}${Font_B} %s ${Font_Suffix} " "$txt"
            fi
        }
        if [[ "$arch_raw" =~ ^(aarch64|arm) ]]; then
            _isa_pill "$f_neon" "NEON"
            _isa_pill "$f_aes" "AES"
            _isa_pill "$f_sha" "SHA"
            _isa_pill "$f_sve" "SVE"
        else
            _isa_pill "$f_virt" "VT-x/SVM"
            _isa_pill "$f_aes" "AES-NI"
            _isa_pill "$f_avx2" "AVX2"
            _isa_pill "$f_avx512" "AVX512"
            _isa_pill "$f_sha" "SHA"
        fi
        printf "\n"
        if [[ -n "$idle_temp" || -n "$peak_temp" || -n "$peak_watts" || "${th_ev_delta:-0}" -gt 0 ]]; then
            local t_disp=""
            if [[ -n "$idle_temp" || -n "$peak_temp" ]]; then
                t_disp="${idle_temp:-$peak_temp}°C"
                if [[ -n "$idle_temp" && -n "$peak_temp" && "$peak_temp" != "$idle_temp" ]]; then
                    if ((cn)); then
                        t_disp="待机 ${idle_temp}°C / 满载 ${peak_temp}°C"
                    else
                        t_disp="Idle ${idle_temp}°C / Load ${peak_temp}°C"
                    fi
                fi
            fi
            if [[ -n "$peak_watts" ]]; then
                if ((cn)); then
                    t_disp="${t_disp:+${t_disp} · }满载功耗 ${peak_watts}W"
                else
                    t_disp="${t_disp:+${t_disp} · }Load Power ${peak_watts}W"
                fi
            fi
            if [[ "${th_ev_delta:-0}" -gt 0 ]] 2>/dev/null; then
                if ((cn)); then
                    t_disp="${t_disp:+${t_disp} · }过热降频 ${th_ev_delta}次"
                else
                    t_disp="${t_disp:+${t_disp} · }Thermal Throttle ${th_ev_delta}x"
                fi
            fi
            local t_col="$Font_Green"
            [[ "${peak_temp:-0}" -ge 85 ]] 2>/dev/null && t_col="$Font_Red"
            [[ "${peak_temp:-0}" -ge 75 && "${peak_temp:-0}" -lt 85 ]] 2>/dev/null && t_col="$Font_Yellow"
            [[ "${th_ev_delta:-0}" -gt 0 ]] 2>/dev/null && t_col="$Font_Red"
            if [[ -n "$t_disp" ]]; then
                if ((cn)); then
                    print_s1_wrapped "温度与功耗：    " "$t_disp" "$t_col"
                else
                    print_s1_wrapped "Temp & Power:       " "$t_disp" "$t_col"
                fi
            fi
        fi

        # Section 3: Memory & DRAM Benchmark
        if ((cn)); then
            print_section_header "三、内存与吞吐基准${mem_ws_lbl:+ (实测 $mem_ws_lbl)}"
            print_s1_wrapped "物理内存：      " "${mem_line} · Swap: ${swap_line}" "$Font_Green"
            if [[ $is_dedicated -eq 1 && ( -n "$ecc_type" || -n "$dimm_sum" ) ]]; then
                printf "${Font_Cyan}内存校验：      ${Font_Suffix}"
                if [[ "${ecc_type,,}" == *"ecc"* ]]; then
                    printf "${Back_Green}${Font_White}${Font_B} %s ${Font_Suffix}" "$ecc_type"
                elif [[ -n "$ecc_type" ]]; then
                    printf "${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}" "$ecc_type"
                fi
                if ((slots_t > 0)); then
                    printf " ${Font_Green}%s/%s槽${Font_Suffix}" "$slots_u" "$slots_t"
                fi
                if ((chan_u > 0)); then
                    local ch_col="$Font_Green"
                    ((slots_u >= 2 && chan_u == 1)) && ch_col="$Font_Yellow"
                    printf " ${ch_col}· %s通道${Font_Suffix}" "$chan_u"
                fi
                if [[ "$edac_on" == "1" ]]; then
                    local ed_col="$Font_Green"
                    ((edac_ce > 0)) && ed_col="$Font_Yellow"
                    ((edac_ue > 0)) && ed_col="$Font_Red"
                    printf " ${ed_col}· CE:%s/UE:%s${Font_Suffix}" "${edac_ce:-0}" "${edac_ue:-0}"
                fi
                printf "\n"
                if [[ -n "$dimm_sum" ]]; then
                    local dm_col="$Font_Green"
                    [[ -n "$freq_note" ]] && dm_col="$Font_Yellow"
                    print_s1_wrapped "内存插槽：      " "${dimm_sum}${freq_note:+ ($freq_note)}" "$dm_col"
                fi
            fi
            if [[ -n "$mem_r" || -n "$mem_w" ]]; then
                local mb_str
                mb_str="读 $(fmt_rate_mbs "$mem_r") · 写 $(fmt_rate_mbs "$mem_w") · 拷贝 $(fmt_rate_mbs "$mem_c")"
                if [[ -z "$mem_l1" || "$mem_l1" == "0.0" || "$mem_l1" == "0" ]]; then
                    [[ -n "$mem_lat" && "$mem_lat" != "0.0" && "$mem_lat" != "0" ]] && mb_str+=" · 延迟 ${mem_lat}ns"
                fi
                print_s1_wrapped "内存读写：      " "$mb_str" "${Font_Green}${Font_B}"
                if [[ -n "$mem_l1" && "$mem_l1" != "0.0" && "$mem_l1" != "0" && -n "$mem_lat" ]]; then
                    print_s1_wrapped "缓存延迟：      " "L1 ${mem_l1}ns -> L2 ${mem_l2}ns -> L3 ${mem_l3}ns -> DRAM ${mem_lat}ns" "$Font_Green" "" 1
                fi
            fi
        else
            print_section_header "3. Memory & DRAM Benchmark${mem_ws_lbl:+ ($mem_ws_lbl)}"
            print_s1_wrapped "RAM & Swap:         " "${mem_line} · Swap: ${swap_line}" "$Font_Green"
            if [[ $is_dedicated -eq 1 && ( -n "$ecc_type" || -n "$dimm_sum" ) ]]; then
                printf "${Font_Cyan}ECC & Channels:     ${Font_Suffix}"
                if [[ "${ecc_type,,}" == *"ecc"* ]]; then
                    printf "${Back_Green}${Font_White}${Font_B} %s ${Font_Suffix}" "$ecc_type"
                elif [[ -n "$ecc_type" ]]; then
                    printf "${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}" "$ecc_type"
                fi
                ((slots_t > 0)) && printf " ${Font_Green}%s/%s Slots${Font_Suffix}" "$slots_u" "$slots_t"
                ((chan_u > 0)) && printf " ${Font_Green}· %s-Ch${Font_Suffix}" "$chan_u"
                [[ "$edac_on" == "1" ]] && printf " ${Font_Green}· CE:%s/UE:%s${Font_Suffix}" "${edac_ce:-0}" "${edac_ue:-0}"
                printf "\n"
                [[ -n "$dimm_sum" ]] && print_s1_wrapped "DIMM Modules:       " "${dimm_sum}${freq_note:+ ($freq_note)}" "$Font_Green"
            fi
            if [[ -n "$mem_r" || -n "$mem_w" ]]; then
                local mb_str
                mb_str="Read $(fmt_rate_mbs "$mem_r") · Write $(fmt_rate_mbs "$mem_w") · Copy $(fmt_rate_mbs "$mem_c")"
                if [[ -z "$mem_l1" || "$mem_l1" == "0.0" || "$mem_l1" == "0" ]]; then
                    [[ -n "$mem_lat" && "$mem_lat" != "0.0" && "$mem_lat" != "0" ]] && mb_str+=" · ${mem_lat}ns"
                fi
                print_s1_wrapped "DRAM Throughput:    " "$mb_str" "${Font_Green}${Font_B}"
                if [[ -n "$mem_l1" && "$mem_l1" != "0.0" && "$mem_l1" != "0" && -n "$mem_lat" ]]; then
                    print_s1_wrapped "Latency Ladder:     " "L1 ${mem_l1}ns -> L2 ${mem_l2}ns -> L3 ${mem_l3}ns -> DRAM ${mem_lat}ns" "$Font_Green" "" 1
                fi
            fi
        fi

        # Section 4: Storage & SMART
        local q_meta=""
        if [[ "$fio_trim" == "1" ]]; then
            ((cn)) && q_meta="TRIM:开启" || q_meta="TRIM:On"
        elif [[ "$fio_trim" == "0" ]]; then
            ((cn)) && q_meta="TRIM:未启用" || q_meta="TRIM:Off"
        fi
        if [[ -n "$fio_sched" && "$fio_sched" != "none" ]]; then
            q_meta="${q_meta:+${q_meta} · }${fio_sched}"
        elif [[ "$fio_sched" == "none" ]]; then
            q_meta="${q_meta:+${q_meta} · }sched:none"
        fi

        if ((cn)); then
            print_section_header "四、存储与 SMART"
            print_s1_wrapped "文件系统：      " "${fs_line}${q_meta:+ · $q_meta}" "$Font_Green"
            if [[ -n "$raid_summary" ]]; then
                local rd_col="$Font_Green"
                [[ "$raid_degraded" == "1" ]] && rd_col="$Font_Red"
                print_s1_wrapped "阵列状态：      " "$raid_summary" "$rd_col"
            fi
        else
            print_section_header "4. Storage & SMART"
            print_s1_wrapped "Filesystem:         " "${fs_line}${q_meta:+ · $q_meta}" "$Font_Green"
            if [[ -n "$raid_summary" ]]; then
                local rd_col="$Font_Green"
                [[ "$raid_degraded" == "1" ]] && rd_col="$Font_Red"
                print_s1_wrapped "RAID / Pool:        " "$raid_summary" "$rd_col"
            fi
        fi

        if [[ -s "$dir/disks.list" ]]; then
            local d_idx=0 d_dev d_med d_mod d_cap d_ser d_hlth d_life d_tmp d_poh d_cyc d_rb d_wb d_def d_ext
            while IFS='|' read -r d_dev d_med d_mod d_cap d_ser d_hlth d_life d_tmp d_poh d_cyc d_rb d_wb d_def d_ext; do
                [[ -z "$d_dev" ]] && continue
                ((d_idx++))
                local ser_m=""
                [[ -n "$d_ser" ]] && ser_m=$(mask_serial "$d_ser")
                local d_head="[#${d_idx} ${d_med}] ${d_mod}${d_cap:+ · $d_cap}${d_ext:+ · $d_ext}${ser_m:+ · SN:$ser_m}"
                if ((cn)); then
                    print_s1_wrapped "$(pad_cols_right "磁盘 #${d_idx}：" 16)" "$d_head" "$Font_Green"
                else
                    print_s1_wrapped "$(pad_cols_right "Drive #${d_idx}:" 20)" "$d_head" "$Font_Green"
                fi
                # Print SMART health/POH/TBW sub-row whenever real SMART metrics exist
                if [[ -n "$d_hlth" || -n "$d_poh" || "${d_wb:-0}" != "0" || -n "$d_life" ]]; then
                    local pad_s=16
                    ((cn == 0)) && pad_s=20
                    printf "%*s" "$pad_s" ""
                    if [[ "$d_hlth" == "PASSED" ]]; then
                        printf "${Back_Green}${Font_White}${Font_B} PASSED ${Font_Suffix}"
                    elif [[ "$d_hlth" == "FAILED" ]]; then
                        printf "${Back_Red}${Font_White}${Font_B} FAILED ${Font_Suffix}"
                    fi
                    if [[ -n "$d_life" ]]; then
                        local lf_c="$Font_Green"
                        ((d_life < 50)) 2>/dev/null && lf_c="$Font_Red"
                        ((d_life >= 50 && d_life < 80)) 2>/dev/null && lf_c="$Font_Yellow"
                        if ((cn)); then
                            printf " ${lf_c}寿命:%s%%${Font_Suffix}" "$d_life"
                        else
                            printf " ${lf_c}Life:%s%%${Font_Suffix}" "$d_life"
                        fi
                    fi
                    if [[ -n "$d_tmp" ]]; then
                        local tc="$Font_Green"
                        ((d_tmp >= 60)) 2>/dev/null && tc="$Font_Red"
                        ((d_tmp >= 48 && d_tmp < 60)) 2>/dev/null && tc="$Font_Yellow"
                        printf " ${tc}%s°C${Font_Suffix}" "$d_tmp"
                    fi
                    if [[ "${d_def:-0}" =~ ^[0-9]+$ ]] && ((d_def > 0)); then
                        if ((cn)); then
                            printf " ${Back_Red}${Font_White}${Font_B} 坏道:%s ${Font_Suffix}" "$d_def"
                        else
                            printf " ${Back_Red}${Font_White}${Font_B} Defects:%s ${Font_Suffix}" "$d_def"
                        fi
                    else
                        if ((cn)); then
                            printf " ${Font_Green}0坏道${Font_Suffix}"
                        else
                            printf " ${Font_Green}0-Defect${Font_Suffix}"
                        fi
                    fi
                    printf "\n"

                    local usage_parts=""
                    if [[ "$d_poh" =~ ^[0-9]+$ ]]; then
                        local yrs
                        yrs=$(awk -v h="$d_poh" 'BEGIN { if (h >= 8760) printf "%.1fy", h/8760.0; else printf "%dd", int(h/24) }')
                        if ((cn)); then
                            yrs=$(awk -v h="$d_poh" 'BEGIN { if (h >= 8760) printf "%.1f年", h/8760.0; else printf "%d天", int(h/24) }')
                            usage_parts="通电 ${d_poh}h (${yrs})${d_cyc:+/${d_cyc}次}"
                        else
                            usage_parts="POH ${d_poh}h (${yrs})${d_cyc:+/${d_cyc}x}"
                        fi
                    fi
                    local r_str="" w_str=""
                    [[ "${d_rb:-0}" != "0" ]] && r_str=$(fmt_dec_bytes "$d_rb")
                    [[ "${d_wb:-0}" != "0" ]] && w_str=$(fmt_dec_bytes "$d_wb")
                    if [[ -n "$r_str" || -n "$w_str" ]]; then
                        [[ -n "$usage_parts" ]] && usage_parts+=" · "
                        if ((cn)); then
                            usage_parts+="读 ${r_str:--} / 写 ${w_str:--}"
                        else
                            usage_parts+="R ${r_str:--} / W ${w_str:--}"
                        fi
                    fi
                    [[ -n "$usage_parts" ]] && print_s1_wrapped "" "$usage_parts" "$Font_Green"
                fi
            done <"$dir/disks.list"
        fi

        # Section 5: Multi-Disk Deduplicated FIO 4-Scenario Disk I/O Benchmark (20 + 13 + 13 + 13 + 13 = 72 cols)
        if [[ $SKIP_FIO -eq 0 ]]; then
            local fio_sz_lbl=""
            [[ -n "$fio_sz" ]] && fio_sz_lbl=$(fmt_fio_size_mb "$fio_sz")
            if ((fio_cnt > 1)); then
                if ((cn)); then
                    print_section_header "五、磁盘 I/O 基准 (${fio_eng^^} · ${fio_cnt}块独立盘)"
                else
                    print_section_header "5. Disk I/O Benchmark (${fio_eng^^} · ${fio_cnt} Disks)"
                fi
            else
                if ((cn)); then
                    print_section_header "五、磁盘 I/O 基准 (${fio_eng^^}${fio_sz_lbl:+ · ${fio_sz_lbl}})"
                else
                    print_section_header "5. Disk I/O Benchmark (${fio_eng^^}${fio_sz_lbl:+ · ${fio_sz_lbl}})"
                fi
            fi

            local f_idx=1
            ((fio_cnt < 1)) && fio_cnt=1
            for ((f_idx = 1; f_idx <= fio_cnt; f_idx++)); do
                local t_kv="$dir/fio_${f_idx}.kv"
                [[ -f "$t_kv" ]] || t_kv="$dir/fio.kv"
                local t_eng t_grp t_med t_fs t_mnt t_sz t_sz_lbl t_burst t_bpeak t_bfloor
                t_eng=$(kv_get "$t_kv" "engine")
                t_grp=$(kv_get "$t_kv" "disk_group")
                t_med=$(kv_get "$t_kv" "media_tag")
                t_fs=$(kv_get "$t_kv" "fstype")
                t_mnt=$(mask_fs_path "$(kv_get "$t_kv" "mount")")
                t_sz=$(kv_get "$t_kv" "size_mb")
                t_sz_lbl=$(fmt_fio_size_mb "${t_sz:-0}")
                t_burst=$(kv_get "$t_kv" "burst_qos")
                t_bpeak=$(kv_get "$t_kv" "burst_peak_iops")
                t_bfloor=$(kv_get "$t_kv" "burst_floor_iops")

                ((f_idx > 1)) && print_sub_divider 0
                if ((fio_cnt > 1)); then
                    local t_title="[#${f_idx} ${t_grp:-disk}${t_med:+ · $t_med}] ${t_mnt:-/}${t_fs:+ ($t_fs)}${t_sz_lbl:+ · 测试文件 $t_sz_lbl}"
                    ((cn == 0)) && t_title="[#${f_idx} ${t_grp:-disk}${t_med:+ · $t_med}] ${t_mnt:-/}${t_fs:+ ($t_fs)}${t_sz_lbl:+ · File $t_sz_lbl}"
                    if ((cn)); then
                        print_s1_wrapped "测试目标：      " "$t_title" "$Font_Yellow"
                    else
                        print_s1_wrapped "Target Disk:        " "$t_title" "$Font_Yellow"
                    fi
                fi

                if [[ "$t_eng" == "fio" ]]; then
                    if ((cn)); then
                        printf "${Font_Cyan}${Font_I}%s%s%s%s%s${Font_Suffix}\n" \
                            "$(pad_cols_right "测试项目" 20)" \
                            "$(pad_cols_left "读取速度" 13)" \
                            "$(pad_cols_left "写入速度" 13)" \
                            "$(pad_cols_left "总 IOPS" 13)" \
                            "$(pad_cols_left "平均延迟" 13)"
                    else
                        printf "${Font_Cyan}${Font_I}%s%s%s%s%s${Font_Suffix}\n" \
                            "$(pad_cols_right "Workload" 20)" \
                            "$(pad_cols_left "Read BW" 13)" \
                            "$(pad_cols_left "Write BW" 13)" \
                            "$(pad_cols_left "Total IOPS" 13)" \
                            "$(pad_cols_left "Latency" 13)"
                    fi
                    local -a fio_rows=(
                        "r4k_qd1|4K 单线程读 (QD1)|4K RandRead (QD1)|R"
                        "w4k_qd1|4K 单线程写 (QD1)|4K RandWrite (QD1)|W"
                        "rw4k_qd16|4K 混合并发 (QD16)|4K Mix 7:3 (QD16)|RW"
                        "seq1m_qd8|1M 顺序读写 (QD8)|1M SeqRW (QD8)|RW"
                    )
                    local frow fk fzh fen fmode rk wk ri wi rl wl r_disp w_disp iops_tot lat_s lat_col
                    for frow in "${fio_rows[@]}"; do
                        IFS='|' read -r fk fzh fen fmode <<<"$frow"
                        rk=$(kv_get "$t_kv" "${fk}_r_kbs")
                        wk=$(kv_get "$t_kv" "${fk}_w_kbs")
                        ri=$(kv_get "$t_kv" "${fk}_r_iops")
                        wi=$(kv_get "$t_kv" "${fk}_w_iops")
                        rl=$(kv_get "$t_kv" "${fk}_r_lat_us")
                        wl=$(kv_get "$t_kv" "${fk}_w_lat_us")
                        [[ -z "$rk" && -z "$wk" ]] && continue
                        if [[ "$fmode" == "R" ]]; then
                            r_disp="$(fmt_rate_kbs "$rk")"; w_disp="-"
                            iops_tot="$(fmt_iops "$ri")"
                            lat_s=$(awk -v m="${rl:-0}" 'BEGIN{if(m<=0)printf "-";else if(m>=1000)printf "%.2fms",m/1000.0;else printf "%.0fus",m}')
                        elif [[ "$fmode" == "W" ]]; then
                            r_disp="-"; w_disp="$(fmt_rate_kbs "$wk")"
                            iops_tot="$(fmt_iops "$wi")"
                            lat_s=$(awk -v m="${wl:-0}" 'BEGIN{if(m<=0)printf "-";else if(m>=1000)printf "%.2fms",m/1000.0;else printf "%.0fus",m}')
                        else
                            r_disp="$(fmt_rate_kbs "$rk")"; w_disp="$(fmt_rate_kbs "$wk")"
                            iops_tot="$(fmt_iops "$(awk -v a="${ri:-0}" -v b="${wi:-0}" 'BEGIN{printf "%.1f",a+b}')")"
                            lat_s=$(awk -v a="${rl:-0}" -v b="${wl:-0}" 'BEGIN{m=(a+b)/2.0;if(m<=0)printf "-";else if(m>=1000)printf "%.2fms",m/1000.0;else printf "%.0fus",m}')
                        fi
                        lat_col="$Font_Green"
                        [[ "$lat_s" == *ms ]] && awk -v s="${lat_s%ms}" 'BEGIN{exit !(s+0 >= 10.0)}' && lat_col="$Font_Yellow"
                        printf "${Font_Cyan}%s${Font_Green}%s%s${Font_B}%s${Font_Suffix}${lat_col}%s${Font_Suffix}\n" \
                            "$(pad_cols_right "$( ((cn)) && echo "$fzh" || echo "$fen" )" 20)" \
                            "$(pad_cols_left "$r_disp" 13)" \
                            "$(pad_cols_left "$w_disp" 13)" \
                            "$(pad_cols_left "$iops_tot" 13)" \
                            "$(pad_cols_left "$lat_s" 13)"
                    done
                    if [[ "$t_burst" == "1" ]]; then
                        if ((cn)); then
                            print_s1_wrapped "限速检测：      " "触发突发积分桶限速 (峰值 $(fmt_iops "$t_bpeak") -> 谷值 $(fmt_iops "$t_bfloor") IOPS)" "$Font_Yellow"
                        else
                            print_s1_wrapped "Burst QoS:          " "Burst-bucket throttle ($(fmt_iops "$t_bpeak") -> $(fmt_iops "$t_bfloor") IOPS)" "$Font_Yellow"
                        fi
                    fi
                elif [[ "$t_eng" == "dd" ]]; then
                    local dw dr
                    dw=$(kv_get "$t_kv" "dd_write_mbs")
                    dr=$(kv_get "$t_kv" "dd_read_mbs")
                    if ((cn)); then
                        print_s1_wrapped "顺序读写 (dd)： " "读取 $(fmt_rate_mbs "$dr") · 写入 $(fmt_rate_mbs "$dw")" "$Font_Green"
                    else
                        print_s1_wrapped "Sequential dd:      " "Read $(fmt_rate_mbs "$dr") · Write $(fmt_rate_mbs "$dw")" "$Font_Green"
                    fi
                else
                    if ((cn)); then
                        print_s1_wrapped "测试状态：      " "跳过 (可用空间 <200MB)" "$Font_Yellow"
                    else
                        print_s1_wrapped "Status:             " "Skipped (<200MB free)" "$Font_Yellow"
                    fi
                fi
            done
        fi

        # Section 6: Geekbench 5 (Strict 16 + 48 col pixel-aligned blocks & objective tiers)
        if [[ $SKIP_GB5 -eq 0 ]]; then
            if ((cn)); then
                print_section_header "六、Geekbench 5"
            else
                print_section_header "6. Geekbench 5"
            fi
            if [[ "$gb_single" =~ ^[0-9]+$ && "$gb_multi" =~ ^[0-9]+$ ]]; then
                local s_tier m_tier gb_ratio=""
                if ((gb_single > 0)); then
                    gb_ratio=$(awk -v s="$gb_single" -v m="$gb_multi" 'BEGIN { printf "%.2fx", m / s }')
                fi
                if ((cn)); then
                    printf "${Font_Cyan}性能档位：      ${Font_White}${Font_B}${Back_Red}      入门      ${Back_Yellow}      主流      ${Back_Green}      旗舰      ${Font_Suffix}\n"
                    if ((gb_single < 600)); then
                        s_tier="${Font_Red}${Font_B}老旧${Font_Suffix}"
                    elif ((gb_single < 900)); then
                        s_tier="${Font_Red}${Font_B}基础${Font_Suffix}"
                    elif ((gb_single < 1250)); then
                        s_tier="${Font_Yellow}${Font_B}主流${Font_Suffix}"
                    elif ((gb_single < 1600)); then
                        s_tier="${Font_Yellow}${Font_B}优良${Font_Suffix}"
                    elif ((gb_single < 2100)); then
                        s_tier="${Font_Green}${Font_B}高端${Font_Suffix}"
                    else
                        s_tier="${Font_Green}${Font_B}旗舰${Font_Suffix}"
                    fi
                    if ((gb_multi < 1500)); then
                        m_tier="${Font_Red}${Font_B}轻量${Font_Suffix}"
                    elif ((gb_multi < 3000)); then
                        m_tier="${Font_Red}${Font_B}基础${Font_Suffix}"
                    elif ((gb_multi < 6000)); then
                        m_tier="${Font_Yellow}${Font_B}常规${Font_Suffix}"
                    elif ((gb_multi < 10000)); then
                        m_tier="${Font_Yellow}${Font_B}中高${Font_Suffix}"
                    elif ((gb_multi < 16000)); then
                        m_tier="${Font_Green}${Font_B}高算力${Font_Suffix}"
                    else
                        m_tier="${Font_Green}${Font_B}重型${Font_Suffix}"
                    fi
                    render_perf_bar "单核得分：" "$gb_single" 900 1600 2600 "$s_tier"
                    render_perf_bar "多核得分：" "$gb_multi" 3000 10000 24000 "$m_tier"
                    [[ -n "$gb_ratio" ]] && print_s1_wrapped "多核倍率：      " "${gb_ratio} (${cpu_cores}核 ${cpu_threads}线程${load_mhz:+ · 满载均频 ${load_mhz} MHz})" "$Font_Green"
                    [[ -n "$gb_url" ]] && print_s1_wrapped "验证链接：      " "$gb_url" "$Font_Green"
                else
                    printf "${Font_Cyan}Tier Scale:     ${Font_White}${Font_B}${Back_Red}     Entry      ${Back_Yellow}   Mainstream   ${Back_Green}    Flagship    ${Font_Suffix}\n"
                    if ((gb_single < 600)); then
                        s_tier="${Font_Red}${Font_B}Old${Font_Suffix}"
                    elif ((gb_single < 900)); then
                        s_tier="${Font_Red}${Font_B}Base${Font_Suffix}"
                    elif ((gb_single < 1250)); then
                        s_tier="${Font_Yellow}${Font_B}Mid${Font_Suffix}"
                    elif ((gb_single < 1600)); then
                        s_tier="${Font_Yellow}${Font_B}Good${Font_Suffix}"
                    elif ((gb_single < 2100)); then
                        s_tier="${Font_Green}${Font_B}High${Font_Suffix}"
                    else
                        s_tier="${Font_Green}${Font_B}Elite${Font_Suffix}"
                    fi
                    if ((gb_multi < 1500)); then
                        m_tier="${Font_Red}${Font_B}Light${Font_Suffix}"
                    elif ((gb_multi < 3000)); then
                        m_tier="${Font_Red}${Font_B}Base${Font_Suffix}"
                    elif ((gb_multi < 6000)); then
                        m_tier="${Font_Yellow}${Font_B}Std${Font_Suffix}"
                    elif ((gb_multi < 10000)); then
                        m_tier="${Font_Yellow}${Font_B}Good${Font_Suffix}"
                    elif ((gb_multi < 16000)); then
                        m_tier="${Font_Green}${Font_B}High${Font_Suffix}"
                    else
                        m_tier="${Font_Green}${Font_B}Heavy${Font_Suffix}"
                    fi
                    render_perf_bar "Single-Core:" "$gb_single" 900 1600 2600 "$s_tier"
                    render_perf_bar "Multi-Core:" "$gb_multi" 3000 10000 24000 "$m_tier"
                    [[ -n "$gb_ratio" ]] && print_s1_wrapped "Multi Scaling:      " "${gb_ratio} (${cpu_cores}C/${cpu_threads}T${load_mhz:+ · Load ${load_mhz} MHz})" "$Font_Green"
                    [[ -n "$gb_url" ]] && print_s1_wrapped "Result URL:         " "$gb_url" "$Font_Green"
                fi
            elif [[ -n "$gb_url" ]]; then
                if ((cn)); then
                    print_s1_wrapped "验证链接：      " "$gb_url" "$Font_Green"
                else
                    print_s1_wrapped "Result URL:         " "$gb_url" "$Font_Green"
                fi
            else
                local gb_msg="失败 ($gb_st)"
                [[ "$gb_st" == "ipv4_required" || "$gb_st" == "ipv4_upload_required" ]] && \
                    gb_msg="跳过 (需 IPv4 或代理)"
                [[ "$gb_st" == "oom_killed" ]] && gb_msg="失败 (内存不足)"
                [[ "$gb_st" == "low_memory_skip" ]] && gb_msg="跳过 (可用内存 <350MiB 且禁挂 Swap)"
                if ((cn == 0)); then
                    gb_msg="Skipped / Failed (${gb_st})"
                    [[ "$gb_st" == "low_memory_skip" ]] && gb_msg="Skipped (<350MiB usable RAM & swap blocked)"
                    [[ "$gb_st" == "oom_killed" ]] && gb_msg="Failed (OOM Killed)"
                fi
                if ((cn)); then
                    print_s1_wrapped "测试状态：      " "$gb_msg" "$Font_Yellow"
                else
                    print_s1_wrapped "Status:             " "$gb_msg" "$Font_Yellow"
                fi
            fi
        fi

        printf '%72s\n' '' | tr ' ' '='
    )

    local report_body="$report"
    if [[ $UPLOAD_IMG -eq 1 ]]; then
        start_spinner "$tag_lbl" "${L[prog_img]}" 92
        local tmp_svg="$dir/report_hw.svg"
        render_report_svg "Server DeepProbe · Hardware & Benchmark" "$tmp_svg" <<<"$report_body"
        HW_IMG_URL=$(upload_report_image "$tmp_svg")
        rm -f "$tmp_svg" "${tmp_svg%.svg}.png" 2>/dev/null || true
        stop_spinner
        if [[ -n "$HW_IMG_URL" ]]; then
            report+=$'\n'"$(printf "${Font_Cyan}%s${Font_Green}%s${Font_Suffix}" "${L[img_url]}" "$HW_IMG_URL")"
        fi
    fi

    HW_ANSI_REPORT="$report"
    if [[ $MODE_JSON -eq 0 ]]; then
        printf "%s\n\n" "$report"
    fi

    if [[ $MODE_OUTPUT -eq 1 && "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]]; then
        local svg_ext="${OUTPUT_FILE##*.}"
        local svg_base="${OUTPUT_FILE%.*}"
        render_report_svg "Server DeepProbe · Hardware & Benchmark" "${svg_base}_hw.${svg_ext}" <<<"$report_body"
    fi

    # ---------------- Build Structured HW_JSON ----------------
    local disks_json="[]"
    if [[ -s "$dir/disks.list" ]]; then
        disks_json=$(awk -F'|' -v full="$FULL_IP" '
        function jesc(s,   r) { r = s; gsub(/\\/, "\\\\", r); gsub(/"/, "\\\"", r); return r }
        function mser(s,   l) {
            if (s == "" || full == 1) return s
            l = length(s)
            if (l <= 4) return "****"
            return substr(s, 1, 3) "******" substr(s, l - 2)
        }
        BEGIN { printf "[" }
        NF >= 4 {
            if (n++ > 0) printf ","
            printf "{\"device\":\"%s\",\"media\":\"%s\",\"model\":\"%s\",\"capacity\":\"%s\",\"serial\":%s,\"health\":%s,\"lifePct\":%s,\"tempC\":%s,\"powerOnHours\":%s,\"powerCycles\":%s,\"readBytes\":%s,\"writeBytes\":%s,\"defects\":%d}", \
                jesc($1), jesc($2), jesc($3), jesc($4), \
                ($5 == "" ? "null" : "\"" jesc(mser($5)) "\""), \
                ($6 == "" ? "null" : "\"" jesc($6) "\""), \
                ($7 ~ /^[0-9]+$/ ? $7 : "null"), \
                ($8 ~ /^[0-9]+$/ ? $8 : "null"), \
                ($9 ~ /^[0-9]+$/ ? $9 : "null"), \
                ($10 ~ /^[0-9]+$/ ? $10 : "null"), \
                ($11 ~ /^[0-9]+$/ ? $11 : "0"), \
                ($12 ~ /^[0-9]+$/ ? $12 : "0"), \
                ($13 + 0)
        }
        END { printf "]" }' "$dir/disks.list")
    fi

    _build_single_fio_json() {
        local f_kv="$1"
        local f_eng
        f_eng=$(kv_get "$f_kv" "engine")
        if [[ "$f_eng" == "fio" ]]; then
            jq -cn \
                --arg part "$(kv_get "$f_kv" "partition")" \
                --arg grp "$(kv_get "$f_kv" "disk_group")" \
                --arg med "$(kv_get "$f_kv" "media_tag")" \
                --arg fs "$(kv_get "$f_kv" "fstype")" \
                --arg mnt "$(mask_fs_path "$(kv_get "$f_kv" "mount")")" \
                --arg sz "$(kv_get "$f_kv" "size_mb")" \
                --arg trim "$(kv_get "$f_kv" "trim_ok")" \
                --arg sched "$(kv_get "$f_kv" "io_sched")" \
                --arg burst "$(kv_get "$f_kv" "burst_qos")" \
                --arg r_qd1 "$(kv_get "$f_kv" "r4k_qd1_r_kbs")" --arg ri_qd1 "$(kv_get "$f_kv" "r4k_qd1_r_iops")" --arg rl_qd1 "$(kv_get "$f_kv" "r4k_qd1_r_lat_us")" \
                --arg w_qd1 "$(kv_get "$f_kv" "w4k_qd1_w_kbs")" --arg wi_qd1 "$(kv_get "$f_kv" "w4k_qd1_w_iops")" --arg wl_qd1 "$(kv_get "$f_kv" "w4k_qd1_w_lat_us")" \
                --arg r_q16 "$(kv_get "$f_kv" "rw4k_qd16_r_kbs")" --arg w_q16 "$(kv_get "$f_kv" "rw4k_qd16_w_kbs")" --arg ri_q16 "$(kv_get "$f_kv" "rw4k_qd16_r_iops")" --arg wi_q16 "$(kv_get "$f_kv" "rw4k_qd16_w_iops")" \
                --arg r_1m "$(kv_get "$f_kv" "seq1m_qd8_r_kbs")" --arg w_1m "$(kv_get "$f_kv" "seq1m_qd8_w_kbs")" --arg ri_1m "$(kv_get "$f_kv" "seq1m_qd8_r_iops")" --arg wi_1m "$(kv_get "$f_kv" "seq1m_qd8_w_iops")" \
                '{
                    engine: "fio", partition: $part, diskGroup: (if $grp=="" then null else $grp end),
                    mediaTag: (if $med=="" then null else $med end), filesystem: $fs,
                    mount: (if $mnt=="" then null else $mnt end), fileSizeMB: ($sz|tonumber? // null),
                    trimSupported: (if $trim=="1" then true elif $trim=="0" then false else null end),
                    scheduler: (if $sched=="" then null else $sched end),
                    burstBucketThrottled: ($burst == "1"),
                    workloads: {
                        "randread_4k_qd1":     { readKBps: ($r_qd1|tonumber? // 0), readIOPS: ($ri_qd1|tonumber? // 0), latencyUs: ($rl_qd1|tonumber? // 0) },
                        "randwrite_4k_qd1":    { writeKBps: ($w_qd1|tonumber? // 0), writeIOPS: ($wi_qd1|tonumber? // 0), latencyUs: ($wl_qd1|tonumber? // 0) },
                        "randrw_70_30_4k_qd16":{ readKBps: ($r_q16|tonumber? // 0), writeKBps: ($w_q16|tonumber? // 0), readIOPS: ($ri_q16|tonumber? // 0), writeIOPS: ($wi_q16|tonumber? // 0) },
                        "seqrw_1m_qd8":        { readKBps: ($r_1m|tonumber? // 0),  writeKBps: ($w_1m|tonumber? // 0),  readIOPS: ($ri_1m|tonumber? // 0),  writeIOPS: ($wi_1m|tonumber? // 0) }
                    }
                }'
        elif [[ "$f_eng" == "dd" ]]; then
            jq -cn \
                --arg part "$(kv_get "$f_kv" "partition")" \
                --arg grp "$(kv_get "$f_kv" "disk_group")" \
                --arg sz "$(kv_get "$f_kv" "size_mb")" \
                --arg dw "$(kv_get "$f_kv" "dd_write_mbs")" \
                --arg dr "$(kv_get "$f_kv" "dd_read_mbs")" \
                '{ engine: "dd", partition: $part, diskGroup: (if $grp=="" then null else $grp end), fileSizeMB: ($sz|tonumber? // null), readMBps: ($dr|tonumber? // null), writeMBps: ($dw|tonumber? // null) }'
        else
            printf 'null'
        fi
    }

    local fio_json="null" fio_arr_json="[]"
    if [[ $SKIP_FIO -eq 0 ]]; then
        fio_json=$(_build_single_fio_json "$dir/fio.kv")
        fio_arr_json=$(
            local f_i first_j=1 item_j
            printf "["
            for ((f_i = 1; f_i <= fio_cnt; f_i++)); do
                [[ -f "$dir/fio_${f_i}.kv" ]] || continue
                item_j=$(_build_single_fio_json "$dir/fio_${f_i}.kv")
                [[ "$item_j" == "null" || -z "$item_j" ]] && continue
                [[ $first_j -eq 1 ]] && first_j=0 || printf ","
                printf "%s" "$item_j"
            done
            printf "]"
        )
    fi

    HW_JSON=$(jq -cn \
        --arg ver "$HW_MOD_VERSION" \
        --arg img "$HW_IMG_URL" \
        --arg os "$os_pretty" \
        --arg arch "$arch_raw" \
        --arg kernel "$kernel_ver" \
        --arg tcp "${tcp_cc}${qdisc:++$qdisc}" \
        --arg clk "$clk_src" \
        --arg virt "$virt_label" \
        --argjson dedicated "$is_dedicated" \
        --arg board "$board_str" \
        --arg bios "$bios_str" \
        --argjson ipmi "$has_ipmi" \
        --arg steal "$steal_pct" \
        --arg lsteal "$load_steal" \
        --arg cg_th "${cg_th_delta:-0}" \
        --arg jp50 "$jit_p50" --arg jp99 "$jit_p99" \
        --arg cpu "$cpu_model" \
        --arg nat_c "$cpu_nat_c" \
        --arg nat_t "$cpu_nat_t" \
        --argjson cores "$cpu_cores" \
        --argjson threads "$cpu_threads" \
        --arg idle_t "$idle_temp" \
        --arg peak_t "$peak_temp" \
        --arg peak_w "$peak_watts" \
        --arg load_m "$load_mhz" \
        --argjson mem_tot_kb "$mem_tot_kb" \
        --argjson swap_tot_kb "$swap_tot_kb" \
        --arg ecc "$ecc_type" \
        --arg dimm "$dimm_sum" \
        --arg mw "$mem_w" --arg mr "$mem_r" --arg mc "$mem_c" --arg ml "$mem_lat" --arg mws "$mem_ws_mb" \
        --arg ml1 "$mem_l1" --arg ml2 "$mem_l2" --arg ml3 "$mem_l3" \
        --arg raid "$raid_summary" \
        --argjson disks "$disks_json" \
        --argjson fio "$fio_json" \
        --argjson fio_arr "$fio_arr_json" \
        --arg gb_s "$gb_single" --arg gb_m "$gb_multi" --arg gb_u "$gb_url" --arg gb_src "$gb_src" \
        '{
            version: $ver,
            imageUrl: (if $img=="" then null else $img end),
            system: {
                os: $os, arch: $arch, kernel: $kernel, tcpStack: $tcp,
                clocksource: (if $clk=="" then null else $clk end),
                virtualization: $virt, isDedicated: ($dedicated == 1),
                board: (if $board=="" then null else $board end),
                bios: (if $bios=="" then null else $bios end),
                hasIpmi: ($ipmi == 1),
                stealPct: ($steal|tonumber? // null),
                loadStealPct: ($lsteal|tonumber? // null),
                cgroupThrottledDelta: ($cg_th|tonumber? // 0),
                wakeupJitterUs: { p50: ($jp50|tonumber? // null), p99: ($jp99|tonumber? // null) }
            },
            cpu: {
                model: $cpu,
                nativeCores: ($nat_c|tonumber? // null),
                nativeThreads: ($nat_t|tonumber? // null),
                physicalCores: $cores, threads: $threads,
                idleTempC: ($idle_t|tonumber? // null), peakTempC: ($peak_t|tonumber? // null),
                peakPowerWatts: ($peak_w|tonumber? // null),
                sustainedLoadMHz: ($load_m|tonumber? // null)
            },
            memory: {
                totalKB: $mem_tot_kb, swapTotalKB: $swap_tot_kb,
                ecc: (if $ecc=="" then null else $ecc end),
                dimmSummary: (if $dimm=="" then null else $dimm end),
                benchmark: {
                    workingSetMB: ($mws|tonumber? // null),
                    readMBps: ($mr|tonumber? // null),
                    writeMBps: ($mw|tonumber? // null),
                    copyMBps: ($mc|tonumber? // null),
                    latencyNs: ($ml|tonumber? // null),
                    l1LatencyNs: ($ml1|tonumber? // null),
                    l2LatencyNs: ($ml2|tonumber? // null),
                    l3LatencyNs: ($ml3|tonumber? // null)
                }
            },
            storage: {
                raid: (if $raid=="" then null else $raid end),
                disks: $disks,
                benchmark: $fio,
                benchmarks: $fio_arr
            },
            geekbench5: {
                singleCore: ($gb_s|tonumber? // null),
                multiCore: ($gb_m|tonumber? // null),
                scalingRatio: (if ($gb_s|tonumber? // 0) > 0 and ($gb_m|tonumber? // 0) > 0 then ((($gb_m|tonumber) / ($gb_s|tonumber)) * 100 | round / 100) else null end),
                url: (if $gb_u=="" then null else $gb_u end),
                parseSource: (if $gb_src=="" then null else $gb_src end)
            }
        }')

    # ---------------- Build Rich Markdown Fragment (HW_MD_SECTION) ----------------
    HW_MD_SECTION=$(
        if ((cn)); then
            printf "## 一、硬件规格与基准性能 (Hardware & Benchmarks)\n\n"
            [[ -n "$HW_IMG_URL" ]] && printf "![硬件与基准性能报告](%s)\n\n" "$HW_IMG_URL"
            printf "### 1.1 系统与硬件概览\n\n"
            printf "| 项目 | 检测结果 |\n| :--- | :--- |\n"
            printf "| **平台类型** | \`%s\`%s |\n" "$virt_label" "$([[ $has_ipmi -eq 1 ]] && echo " · \`IPMI/BMC\`" || true)"
            if [[ $is_dedicated -eq 1 ]]; then
                [[ -n "$board_str" ]] && printf "| **主板 / 机型** | \`%s\` |\n" "$board_str"
                [[ -n "$bios_str" ]] && printf "| **BIOS 固件** | \`%s\` |\n" "$bios_str"
            fi
            printf "| **操作系统** | \`%s (%s)\` · Kernel \`%s\` |\n" "$os_pretty" "$arch_raw" "$kernel_ver"
            printf "| **网络拥塞控制** | \`%s\` |\n" "${tcp_cc:-unknown}${qdisc:+ + $qdisc}"
            printf "| **处理器 (CPU)** | \`%s\` (%s) |\n" "${cpu_model:-Unknown}" "$topo_str"
            [[ -n "$idle_temp" || -n "$peak_temp" ]] && printf "| **CPU 温度范围** | \`%s°C -> %s°C\` |\n" "${idle_temp:-?}" "${peak_temp:-${idle_temp:-?}}"
            printf "| **内存 / Swap** | \`%s\` / Swap \`%s\` |\n" "$mem_line" "$swap_line"
            if [[ $is_dedicated -eq 1 && ( -n "$ecc_type" || -n "$dimm_sum" ) ]]; then
                printf "| **物理内存插槽** | \`%s\`%s |\n" "${ecc_type:-DIMM}" "${dimm_sum:+ · $dimm_sum}"
            fi
            if [[ -n "$mem_r" || -n "$mem_w" ]]; then
                printf "| **内存带宽实测** | 读取 **%s** · 写入 **%s** · 拷贝 **%s**%s |\n" \
                    "$(fmt_rate_mbs "$mem_r")" "$(fmt_rate_mbs "$mem_w")" "$(fmt_rate_mbs "$mem_c")" \
                    "$([[ -n "$mem_lat" && "$mem_lat" != "0.0" && "$mem_lat" != "0" ]] && printf " · 随机延迟 **%s ns**" "$mem_lat" || true)"
            fi
            printf "| **存储空间** | \`%s\`%s |\n" "$fs_line" "${raid_summary:+ · RAID: \`$raid_summary\`}"
            [[ -n "$gpu_str" ]] && printf "| **GPU 加速卡** | \`%s\` |\n" "$gpu_str"
            if [[ $is_dedicated -eq 0 && -n "$steal_pct" ]]; then
                printf "| **虚拟化隔离** | Balloon: \`%s\` · KSM: \`%s\` · Steal: \`%s%%\`%s |\n" \
                    "$([[ $balloon -eq 1 ]] && echo 开启 || echo 关闭)" \
                    "$([[ $ksm -eq 1 ]] && echo 开启 || echo 关闭)" \
                    "$steal_pct" "${cg_quota:+ · Quota: \`$cg_quota\`}"
            fi
            printf "\n"
        else
            printf "## 1. Hardware & System Benchmarks\n\n"
            [[ -n "$HW_IMG_URL" ]] && printf "![Hardware & Benchmark Report](%s)\n\n" "$HW_IMG_URL"
            printf "### 1.1 System & Hardware Summary\n\n"
            printf "| Metric | Value |\n| :--- | :--- |\n"
            printf "| **Platform** | \`%s\` |\n" "$virt_label"
            [[ $is_dedicated -eq 1 && -n "$board_str" ]] && printf "| **Board / Server** | \`%s\` |\n" "$board_str"
            printf "| **OS & Kernel** | \`%s (%s)\` · \`%s\` |\n" "$os_pretty" "$arch_raw" "$kernel_ver"
            printf "| **CPU** | \`%s\` (%s) |\n" "${cpu_model:-Unknown}" "$topo_str"
            printf "| **RAM / Swap** | \`%s\` / Swap \`%s\` |\n" "$mem_line" "$swap_line"
            if [[ -n "$mem_r" || -n "$mem_w" ]]; then
                printf "| **DRAM Benchmark** | Read **%s** · Write **%s** · Copy **%s**%s |\n" \
                    "$(fmt_rate_mbs "$mem_r")" "$(fmt_rate_mbs "$mem_w")" "$(fmt_rate_mbs "$mem_c")" \
                    "$([[ -n "$mem_lat" && "$mem_lat" != "0.0" && "$mem_lat" != "0" ]] && printf " · Latency **%s ns**" "$mem_lat" || true)"
            fi
            printf "| **Storage** | \`%s\`%s |\n\n" "$fs_line" "${raid_summary:+ · RAID: \`$raid_summary\`}"
        fi

        # Physical Disks SMART Table in Markdown (when SMART telemetry or multiple drives exist)
        if [[ -s "$dir/disks.list" ]]; then
            local has_smart_md=0
            awk -F'|' '$6 != "" || $9 != "" || $12+0 > 0 { found=1 } END { exit !found }' "$dir/disks.list" && has_smart_md=1
            if [[ $has_smart_md -eq 1 || $is_dedicated -eq 1 ]]; then
                if ((cn)); then
                    printf "### 1.2 物理硬盘健康度与累计读写 (SMART)\n\n"
                    printf "| 盘位 | 介质 | 型号 | 容量 | 健康度 / 寿命 | 温度 | 通电时间 (次数) | 累计读 / 写 | 坏道/异常 |\n"
                    printf "| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |\n"
                else
                    printf "### 1.2 Physical Drive SMART Health\n\n"
                    printf "| Drive | Media | Model | Capacity | Health / Life | Temp | Power-On (Cycles) | Total R / W | Defects |\n"
                    printf "| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |\n"
                fi
                local d_dev d_med d_mod d_cap d_ser d_hlth d_life d_tmp d_poh d_cyc d_rb d_wb d_def d_ext
                while IFS='|' read -r d_dev d_med d_mod d_cap d_ser d_hlth d_life d_tmp d_poh d_cyc d_rb d_wb d_def d_ext; do
                    [[ -z "$d_dev" ]] && continue
                    local hl_md="${d_hlth:--}"
                    [[ "$d_hlth" == "PASSED" ]] && hl_md="✅ PASSED"
                    [[ "$d_hlth" == "FAILED" ]] && hl_md="❌ FAILED"
                    [[ -n "$d_life" ]] && hl_md+=" (${d_life}%)"
                    local poh_md="${d_poh:+-}"
                    [[ "$d_poh" =~ ^[0-9]+$ ]] && poh_md="${d_poh}h${d_cyc:+ (${d_cyc}x)}"
                    local rw_md="-"
                    if [[ "${d_rb:-0}" != "0" || "${d_wb:-0}" != "0" ]]; then
                        local rs ws
                        rs=$(fmt_dec_bytes "${d_rb:-0}")
                        ws=$(fmt_dec_bytes "${d_wb:-0}")
                        rw_md="${rs:--} / ${ws:--}"
                    fi
                    local def_md="✅ 0"
                    [[ "${d_def:-0}" =~ ^[0-9]+$ ]] && ((d_def > 0)) && def_md="⚠️ ${d_def}"
                    printf "| \`%s\` | \`%s\` | %s | %s | %s | %s | %s | %s | %s |\n" \
                        "$d_dev" "$d_med" "${d_mod:--}" "${d_cap:--}" "$hl_md" "${d_tmp:+${d_tmp}°C}" "${poh_md:--}" "$rw_md" "$def_md"
                done <"$dir/disks.list"
                printf "\n"
            fi
        fi

        # FIO Markdown Table (for -I offline fallback)
        if [[ $SKIP_FIO -eq 0 && "$fio_eng" == "fio" ]]; then
            if ((cn)); then
                printf "### 1.3 FIO 磁盘 I/O 基准 (%s MB)\n\n" "${fio_sz:-512}"
                printf "| 测试项目 | 读取速度 | 写入速度 | 总 IOPS | 平均延迟 |\n"
                printf "| :--- | :---: | :---: | :---: | :---: |\n"
            else
                printf "### 1.3 FIO Disk I/O Benchmark (%s MB)\n\n" "${fio_sz:-512}"
                printf "| Workload | Read BW | Write BW | Total IOPS | Latency |\n"
                printf "| :--- | :---: | :---: | :---: | :---: |\n"
            fi
            local -a md_fio_rows=(
                "r4k_qd1|4K 单线程读 (QD1)|4K RandRead (QD1)|R"
                "w4k_qd1|4K 单线程写 (QD1)|4K RandWrite (QD1)|W"
                "rw4k_qd16|4K 混合并发 (QD16)|4K Mix 7:3 (QD16)|RW"
                "seq1m_qd8|1M 顺序读写 (QD8)|1M SeqRW (QD8)|RW"
            )
            local frow fk fzh fen fmode rk wk ri wi rl wl r_d w_d io_d lat_s
            for frow in "${md_fio_rows[@]}"; do
                IFS='|' read -r fk fzh fen fmode <<<"$frow"
                rk=$(kv_get "$dir/fio.kv" "${fk}_r_kbs")
                wk=$(kv_get "$dir/fio.kv" "${fk}_w_kbs")
                ri=$(kv_get "$dir/fio.kv" "${fk}_r_iops")
                wi=$(kv_get "$dir/fio.kv" "${fk}_w_iops")
                rl=$(kv_get "$dir/fio.kv" "${fk}_r_lat_us")
                wl=$(kv_get "$dir/fio.kv" "${fk}_w_lat_us")
                [[ -z "$rk" && -z "$wk" ]] && continue
                if [[ "$fmode" == "R" ]]; then
                    r_d="$(fmt_rate_kbs "$rk")"; w_d="-"; io_d="$(fmt_iops "$ri")"
                    lat_s=$(awk -v m="${rl:-0}" 'BEGIN{if(m<=0)printf "-";else if(m>=1000)printf "%.2f ms",m/1000.0;else printf "%.0f µs",m}')
                elif [[ "$fmode" == "W" ]]; then
                    r_d="-"; w_d="$(fmt_rate_kbs "$wk")"; io_d="$(fmt_iops "$wi")"
                    lat_s=$(awk -v m="${wl:-0}" 'BEGIN{if(m<=0)printf "-";else if(m>=1000)printf "%.2f ms",m/1000.0;else printf "%.0f µs",m}')
                else
                    r_d="$(fmt_rate_kbs "$rk")"; w_d="$(fmt_rate_kbs "$wk")"
                    io_d="$(fmt_iops "$(awk -v a="${ri:-0}" -v b="${wi:-0}" 'BEGIN{printf "%.1f",a+b}')")"
                    lat_s=$(awk -v a="${rl:-0}" -v b="${wl:-0}" 'BEGIN{m=(a+b)/2.0;if(m<=0)printf "-";else if(m>=1000)printf "%.2f ms",m/1000.0;else printf "%.0f µs",m}')
                fi
                printf "| **%s** | %s | %s | **%s** | %s |\n" \
                    "$( ((cn)) && echo "$fzh" || echo "$fen" )" "$r_d" "$w_d" "$io_d" "$lat_s"
            done
            printf "\n"
        fi

        # Geekbench 5 Markdown Table + Collapsible 21 Sub-Workloads
        if [[ $SKIP_GB5 -eq 0 && ( -n "$gb_single" || -n "$gb_url" ) ]]; then
            if ((cn)); then
                printf "### 1.4 Geekbench 5 处理器基准跑分\n\n"
                printf "| 单核得分 (Single-Core) | 多核得分 (Multi-Core) | 官方核验链接 |\n"
                printf "| :---: | :---: | :--- |\n"
                printf "| **%s** | **%s** | %s |\n\n" \
                    "${gb_single:--}" "${gb_multi:--}" "${gb_url:+[查看 Geekbench 官方报告]($gb_url)}"
            else
                printf "### 1.4 Geekbench 5 CPU Benchmark\n\n"
                printf "| Single-Core | Multi-Core | Verification Link |\n"
                printf "| :---: | :---: | :--- |\n"
                printf "| **%s** | **%s** | %s |\n\n" \
                    "${gb_single:--}" "${gb_multi:--}" "${gb_url:+[Geekbench Browser]($gb_url)}"
            fi
            local sub_cnt
            sub_cnt=$(kv_get "$dir/gb5.kv" "sub_count")
            if [[ "$sub_cnt" =~ ^[0-9]+$ ]] && ((sub_cnt > 0)); then
                if ((cn)); then
                    printf "<details>\n<summary>点击展开 Geekbench 5 子项跑分明细 (%d 项)</summary>\n\n" "$sub_cnt"
                    printf "| 模式 | 子测试项目 | 得分 | 吞吐率 |\n| :---: | :--- | :---: | :--- |\n"
                else
                    printf "<details>\n<summary>Geekbench 5 Sub-Workload Breakdown (%d items)</summary>\n\n" "$sub_cnt"
                    printf "| Mode | Workload | Score | Throughput |\n| :---: | :--- | :---: | :--- |\n"
                fi
                local si s_row s_md s_wk s_sc s_ds
                for ((si = 1; si <= sub_cnt; si++)); do
                    s_row=$(kv_get "$dir/gb5.kv" "sub_${si}")
                    [[ -z "$s_row" ]] && continue
                    IFS='|' read -r s_md s_wk s_sc s_ds <<<"$s_row"
                    printf "| %s | %s | **%s** | %s |\n" \
                        "$([[ "$s_md" == "S" ]] && echo "Single" || echo "Multi")" "$s_wk" "$s_sc" "${s_ds:--}"
                done
                printf "\n</details>\n\n"
            fi
        fi
    )
}

# ============================ MODULE: 40_mod_ip.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Module 2: Full Dual-Stack IP Quality, RIR/BGP History, Multi-DB Risk Matrix,
#           Global/AI/Regional Streaming Unlock & Port 25/FCrDNS/DNSBL Suite
#           (Synchronized from ip-quality/ip.sh)
# ==============================================================================

IP_MOD_VERSION="v2026.12.28"

# ----------------------------- DNS Unlock Method Check ------------------------
check_dns_unlock_method() {
    local domain="$1"
    if [[ -n "$RAW_PROXY" ]] || ! command -v dig >/dev/null 2>&1; then
        echo "native"
        return
    fi
    local sub="test${RANDOM}${RANDOM}.${domain}"
    local rand_ans
    rand_ans=$(dig +short +time=1 +tries=1 "$sub" A 2>/dev/null | grep -E '^[0-9]+\.' | head -n 1)
    if [[ -n "$rand_ans" ]]; then
        # Exclude domains with official authoritative wildcard DNS (e.g. *.www.reddit.com -> Fastly)
        local pub_rand
        pub_rand=$(dig +short +time=1 +tries=1 @1.1.1.1 "$sub" A 2>/dev/null | grep -E '^[0-9]+\.' | head -n 1)
        [[ -z "$pub_rand" ]] && pub_rand=$(dig +short +time=1 +tries=1 @8.8.8.8 "$sub" A 2>/dev/null | grep -E '^[0-9]+\.' | head -n 1)
        if [[ -z "$pub_rand" ]]; then
            echo "dns"
            return
        fi
    fi
    local ip_ans
    ip_ans=$(dig +short +time=1 +tries=1 "$domain" A 2>/dev/null | grep -E '^[0-9]+\.' | head -n 1)
    if [[ "$ip_ans" =~ ^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[0-1])\.|198\.1[89]\.) ]]; then
        echo "dns"
        return
    fi
    echo "native"
}

# ==============================================================================
# Stage 1: Multi-Source IP Quality Databases (Parallel)
# ==============================================================================

probe_db_ippure() {
    local stack="$1" ip="$2" out="$3"
    local resp
    resp=$(curl_s "$stack" "https://my.ippure.com/v1/info" -fsS --max-time 8 \
        -H "Origin: https://ippure.com" -H "Referer: https://ippure.com/" 2>/dev/null || true)
    if [[ -z "$resp" ]] || ! jq -e . >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    local r_ip asn org cc country region city tz lat lon post score is_res
    r_ip=$(jq -r '.ip // empty' <<<"$resp")
    # Ensure response matches target IP
    [[ -n "$r_ip" && "${r_ip,,}" != "${ip,,}" ]] && return 0
    asn=$(jq -r '.asn // empty' <<<"$resp")
    org=$(jq -r '.asOrganization // empty' <<<"$resp")
    cc=$(jq -r '.countryCode // empty' <<<"$resp")
    country=$(jq -r '.country // empty' <<<"$resp")
    region=$(jq -r '.region // empty' <<<"$resp")
    city=$(jq -r '.city // empty' <<<"$resp")
    tz=$(jq -r '.timezone // empty' <<<"$resp")
    lat=$(jq -r '.latitude // empty' <<<"$resp")
    lon=$(jq -r '.longitude // empty' <<<"$resp")
    post=$(jq -r '.postalCode // empty' <<<"$resp")
    score=$(jq -r '.fraudScore // empty' <<<"$resp")
    is_res=$(jq -r 'if .isResidential == null then "" else (.isResidential|tostring) end' <<<"$resp")

    local utype="" srv=""
    if [[ "$is_res" == "true" ]]; then
        utype="isp"
        srv="false"
    elif [[ "$is_res" == "false" ]]; then
        utype="hosting"
        srv="true"
    fi

    cat <<EOF >"$out"
asn=$asn
org=$org
cc=$cc
country=$country
region=$region
city=$city
tz=$tz
lat=$lat
lon=$lon
post=$post
score=$score
is_res=$is_res
utype=$utype
srv=$srv
EOF
}

probe_db_ipforai() {
    local stack="$1" ip="$2" out="$3"
    local resp
    resp=$(curl_s "$stack" "https://ipforai.cc/api/ip-profile?ip=${ip}" -fsS --max-time 10 2>/dev/null || true)
    if [[ -z "$resp" || "$resp" != *"{"* ]]; then
        resp=$(curl_aux -fsS --max-time 10 "https://ipforai.cc/api/ip-profile?ip=${ip}")
    fi
    if [[ -z "$resp" ]] || ! jq -e '.ip' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi

    jq -r '
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n]"; " ")) end;
        "asn=" + s(.asn.asn),
        "org=" + s(.asn.asName),
        "as_org=" + s(.asMetadata.description // .ownershipProfile.asnEntity.name // .asn.asName // .peeringdbMetadata.name),
        "rdap_org=" + (s(.rdapProfile.orgName) | sub("[[:space:]]+(?i:administrator|admin|abuse|noc|technical|tech|contact|role|manager)$"; "")),
        "rdap_pfx=" + s(.rdapProfile.prefix),
        "cc=" + s(.geo.countryCode),
        "reg_cc=" + s(.geo.registeredCountryCode // .rdapProfile.countryCode // .asMetadata.countryCode),
        "country_en=" + s(.geo.countryName),
        "country_zh=" + s(.geo.countryNameZh),
        "region_en=" + s(.geo.region),
        "region_zh=" + s(.geo.regionNameZh),
        "city_en=" + s(.geo.city),
        "city_zh=" + s(.geo.cityNameZh),
        "lat=" + s(.geo.latitude),
        "lon=" + s(.geo.longitude),
        "post=" + s(.geo.zipCode),
        "tz=" + s(.geo.timezone),
        "ptr=" + s(.rdnsProfile.hostname),
        "net_type=" + s(.networkProfile.ipType),
        "access_type=" + s(.accessProfile.accessType),
        "as_cat=" + s(.asMetadata.category // .peeringdbMetadata.category // .ownershipProfile.asnEntity.category),
        "dual_isp=" + s(.ownershipProfile.dualIspStatus),
        "px_is_proxy=" + s(.riskProfile.isProxy),
        "px_type=" + s(.riskProfile.proxyType),
        "px_usage=" + s(.riskProfile.usageType),
        "px_threat=" + s(.riskProfile.threat),
        "px_risk=" + s(.riskProfile.riskLevel),
        "env_score=" + s(.score.environmentScore),
        "env_label=" + s(.score.levelLabel),
        "sub_org=" + s(.ownershipProfile.subnetEntity.name),
        "sub_pfx=" + s(.ownershipProfile.subnetEntity.prefix),
        "sub_cat_en=" + s(.ownershipProfile.subnetEntity.category),
        "sub_cat_zh=" + s(.ownershipProfile.subnetEntity.categoryLabel),
        "sub_src=" + s(.ownershipProfile.subnetEntity.source),
        "lease_matched=" + s(.ownershipProfile.leaseMarket.matched),
        "lease_name=" + s(.ownershipProfile.leaseMarket.providerLabel // .ownershipProfile.leaseMarket.provider),
        "lease_mnt=" + s(.ownershipProfile.leaseMarket.evidence),
        "lease_pfx=" + s(.ownershipProfile.leaseMarket.prefix),
        "as_reg=" + s(.asMetadata.registered),
        "sh_drop=" + s(.abuseProfile.spamhausDrop.matched),
        "claude_policy=" + s([.products.products[]? | select(.serviceId=="claude") | .regionPolicyStatus][0]),
        "chatgpt_policy=" + s([.products.products[]? | select(.serviceId=="chatgpt") | .regionPolicyStatus][0])
    ' <<<"$resp" >"$out"
}

# Pure-AWK IPv4/IPv6 CIDR containment matcher (zero Python3 dependency; mawk/gawk safe)
# Reads CIDR prefixes from stdin (one per line), outputs "1" if target_ip matches any prefix else "0"
ip_in_cidr_list() {
    local target_ip="$1"
    LC_ALL=C awk -v TIP="$target_ip" '
    function hex2val(h,   i, c, v, p) {
        v = 0
        h = tolower(h)
        for (i = 1; i <= length(h); i++) {
            c = substr(h, i, 1)
            p = index("0123456789abcdef", c)
            if (p == 0) return -1
            v = v * 16 + (p - 1)
        }
        return v
    }
    function v4_to_u32(s,   n, a, i, v) {
        n = split(s, a, ".")
        if (n != 4) return -1
        v = 0
        for (i = 1; i <= 4; i++) {
            if (a[i] !~ /^[0-9]+$/) return -1
            if (a[i] + 0 < 0 || a[i] + 0 > 255) return -1
            v = v * 256 + (a[i] + 0)
        }
        return v
    }
    function v6_to_bin(s, out,   pos, left_s, right_s, nl, nr, la, ra, i, z, idx, g, b, k, v) {
        sub(/%.*/, "", s)
        pos = index(s, "::")
        idx = 0
        if (pos > 0) {
            left_s = substr(s, 1, pos - 1)
            right_s = substr(s, pos + 2)
            nl = (left_s == "" ? 0 : split(left_s, la, ":"))
            nr = (right_s == "" ? 0 : split(right_s, ra, ":"))
            z = 8 - nl - nr
            if (z < 1) return 0
            for (i = 1; i <= nl; i++) g[++idx] = la[i]
            for (i = 1; i <= z; i++)  g[++idx] = "0"
            for (i = 1; i <= nr; i++) g[++idx] = ra[i]
        } else {
            idx = split(s, g, ":")
        }
        if (idx != 8) return 0
        b = ""
        for (i = 1; i <= 8; i++) {
            v = hex2val(g[i])
            if (v < 0 || v > 65535) return 0
            for (k = 32768; k >= 1; k = int(k / 2)) {
                if (v >= k) { b = b "1"; v -= k } else { b = b "0" }
            }
        }
        out[1] = b
        return 1
    }
    BEGIN {
        is_v6 = (index(TIP, ":") > 0 ? 1 : 0)
        ok_t = 0
        if (is_v6) {
            ok_t = v6_to_bin(TIP, tb)
            tbin = tb[1]
        } else {
            tu32 = v4_to_u32(TIP)
            ok_t = (tu32 >= 0 ? 1 : 0)
        }
        hit = 0
    }
    ok_t && !hit {
        line = $0
        sub(/#.*/, "", line)
        gsub(/^[ \t\r]+|[ \t\r]+$/, "", line)
        if (line == "") next
        slash = index(line, "/")
        if (slash <= 0) next
        net = substr(line, 1, slash - 1)
        plen = substr(line, slash + 1) + 0
        if (is_v6) {
            if (index(net, ":") == 0 || plen < 0 || plen > 128) next
            if (v6_to_bin(net, nb)) {
                if (substr(tbin, 1, plen) == substr(nb[1], 1, plen)) { hit = 1; exit }
            }
        } else {
            if (index(net, ":") > 0 || plen < 0 || plen > 32) next
            nu32 = v4_to_u32(net)
            if (nu32 < 0) next
            if (plen == 0) { hit = 1; exit }
            div = 2 ^ (32 - plen)
            if (int(tu32 / div) == int(nu32 / div)) { hit = 1; exit }
        }
    }
    END { print (hit ? "1" : "0") }'
}

# Build Team Cymru RIR delegation DNS TXT query domain (origin.asn.cymru.com / origin6.asn.cymru.com)
build_cymru_origin_qname() {
    local target_ip="$1"
    LC_ALL=C awk -v TIP="$target_ip" '
    BEGIN {
        sub(/%.*/, "", TIP)
        if (index(TIP, ":") > 0) {
            pos = index(TIP, "::")
            idx = 0
            if (pos > 0) {
                ls = substr(TIP, 1, pos - 1)
                rs = substr(TIP, pos + 2)
                nl = (ls == "" ? 0 : split(ls, la, ":"))
                nr = (rs == "" ? 0 : split(rs, ra, ":"))
                z = 8 - nl - nr
                if (z < 1) exit
                for (i = 1; i <= nl; i++) g[++idx] = la[i]
                for (i = 1; i <= z; i++)  g[++idx] = "0"
                for (i = 1; i <= nr; i++) g[++idx] = ra[i]
            } else {
                idx = split(TIP, g, ":")
            }
            if (idx != 8) exit
            hex32 = ""
            for (i = 1; i <= 8; i++) {
                h = tolower(g[i])
                if (h !~ /^[0-9a-f]+$/ || length(h) > 4) exit
                while (length(h) < 4) h = "0" h
                hex32 = hex32 h
            }
            out = ""
            for (i = 32; i >= 1; i--) {
                out = out substr(hex32, i, 1) "."
            }
            print out "origin6.asn.cymru.com"
        } else {
            n = split(TIP, a, ".")
            if (n != 4) exit
            for (i = 1; i <= 4; i++) {
                if (a[i] !~ /^[0-9]+$/ || a[i] + 0 > 255) exit
            }
            printf "%s.%s.%s.%s.origin.asn.cymru.com\n", a[4], a[3], a[2], a[1]
        }
    }'
}

# Majority-vote physical GeoIP country across primary registries (excludes IPPure/IPForAI)
resolve_consensus_geo_cc() {
    local fallback_cc="$1"
    shift
    local best_cc="" best_cnt=0 tok
    local -A counts=()
    local -a order=()
    for tok in "$@"; do
        tok="${tok^^}"
        [[ "$tok" =~ ^[A-Z]{2}$ ]] || continue
        [[ "$tok" =~ ^(EU|AP|ZZ|XX)$ ]] && continue
        if [[ -z "${counts[$tok]:-}" ]]; then
            counts[$tok]=0
            order+=("$tok")
        fi
        counts[$tok]=$((counts[$tok] + 1))
    done
    for tok in "${order[@]}"; do
        if ((counts[$tok] > best_cnt)); then
            best_cnt=${counts[$tok]}
            best_cc="$tok"
        fi
    done
    if [[ -n "$best_cc" ]]; then
        printf '%s' "$best_cc"
    else
        printf '%s' "${fallback_cc^^}"
    fi
}

# Match target IPv4/IPv6 against an RFC 8805 Geofeed CSV stream (longest-prefix match)
# Output: cc|region|city|postal
resolve_rfc8805_geofeed_entry() {
    local target_ip="$1"
    LC_ALL=C awk -v TIP="$target_ip" '
    function trim(s) { gsub(/^[ \t\r"]+|[" \t\r]+$/, "", s); return s }
    function hex2val(h,   i, c, v, p) {
        v = 0; h = tolower(h)
        for (i = 1; i <= length(h); i++) {
            c = substr(h, i, 1)
            p = index("0123456789abcdef", c)
            if (p == 0) return -1
            v = v * 16 + (p - 1)
        }
        return v
    }
    function v4_to_u32(s,   n, a, i, v) {
        n = split(s, a, ".")
        if (n != 4) return -1
        v = 0
        for (i = 1; i <= 4; i++) {
            if (a[i] !~ /^[0-9]+$/) return -1
            if (a[i] + 0 < 0 || a[i] + 0 > 255) return -1
            v = v * 256 + (a[i] + 0)
        }
        return v
    }
    function v6_to_bin(s, out,   pos, ls, rs, nl, nr, la, ra, i, z, idx, g, b, k, v) {
        sub(/%.*/, "", s)
        pos = index(s, "::"); idx = 0
        if (pos > 0) {
            ls = substr(s, 1, pos - 1); rs = substr(s, pos + 2)
            nl = (ls == "" ? 0 : split(ls, la, ":"))
            nr = (rs == "" ? 0 : split(rs, ra, ":"))
            z = 8 - nl - nr
            if (z < 1) return 0
            for (i = 1; i <= nl; i++) g[++idx] = la[i]
            for (i = 1; i <= z; i++)  g[++idx] = "0"
            for (i = 1; i <= nr; i++) g[++idx] = ra[i]
        } else {
            idx = split(s, g, ":")
        }
        if (idx != 8) return 0
        b = ""
        for (i = 1; i <= 8; i++) {
            v = hex2val(g[i])
            if (v < 0 || v > 65535) return 0
            for (k = 32768; k >= 1; k = int(k / 2)) {
                if (v >= k) { b = b "1"; v -= k } else { b = b "0" }
            }
        }
        out[1] = b
        return 1
    }
    BEGIN {
        is_v6 = (index(TIP, ":") > 0 ? 1 : 0)
        ok_t = (is_v6 ? v6_to_bin(TIP, tb) : ((tu32 = v4_to_u32(TIP)) >= 0))
        if (is_v6 && ok_t) tbin = tb[1]
        best_plen = -1; best_out = ""
    }
    ok_t {
        line = $0
        sub(/#.*/, "", line)
        gsub(/\r$/, "", line)
        if (line ~ /^[ \t]*$/) next
        nf = split(line, f, ",")
        if (nf < 2) next
        pfx = trim(f[1])
        slash = index(pfx, "/")
        if (slash <= 0) next
        net = substr(pfx, 1, slash - 1)
        plen = substr(pfx, slash + 1) + 0
        matched = 0
        if (is_v6) {
            if (index(net, ":") > 0 && plen >= 0 && plen <= 128 && plen >= best_plen) {
                if (v6_to_bin(net, nb) && substr(tbin, 1, plen) == substr(nb[1], 1, plen)) matched = 1
            }
        } else {
            if (index(net, ":") == 0 && plen >= 0 && plen <= 32 && plen >= best_plen) {
                nu32 = v4_to_u32(net)
                if (nu32 >= 0) {
                    if (plen == 0) matched = 1
                    else {
                        div = 2 ^ (32 - plen)
                        if (int(tu32 / div) == int(nu32 / div)) matched = 1
                    }
                }
            }
        }
        if (matched) {
            cc = toupper(trim(f[2]))
            reg = (nf >= 3 ? trim(f[3]) : "")
            sub(/^[A-Za-z][A-Za-z]-/, "", reg)
            cty = (nf >= 4 ? trim(f[4]) : "")
            pst = (nf >= 5 ? trim(f[5]) : "")
            if (cc != "" || cty != "") {
                best_plen = plen
                best_out = cc "|" reg "|" cty "|" pst
            }
        }
    }
    END { if (best_out != "") print best_out }'
}

# Translate common US states / global hosting regions & datacenter cities to Chinese when winning GeoIP source is English
translate_geo_region_zh() {
    local r="$1"
    case "${r,,}" in
        "alabama"|"al") echo "亚拉巴马州" ;;
        "alaska"|"ak") echo "阿拉斯加州" ;;
        "arizona"|"az") echo "亚利桑那州" ;;
        "arkansas"|"ar") echo "阿肯色州" ;;
        "california"|"ca") echo "加利福尼亚州" ;;
        "colorado"|"co") echo "科罗拉多州" ;;
        "connecticut"|"ct") echo "康涅狄格州" ;;
        "delaware"|"de") echo "特拉华州" ;;
        "district of columbia"|"washington, d.c."|"dc") echo "华盛顿哥伦比亚特区" ;;
        "florida"|"fl") echo "佛罗里达州" ;;
        "georgia"|"ga") echo "佐治亚州" ;;
        "hawaii"|"hi") echo "夏威夷州" ;;
        "idaho"|"id") echo "爱达荷州" ;;
        "illinois"|"il") echo "伊利诺伊州" ;;
        "indiana"|"in") echo "印第安纳州" ;;
        "iowa"|"ia") echo "艾奥瓦州" ;;
        "kansas"|"ks") echo "堪萨斯州" ;;
        "kentucky"|"ky") echo "肯塔基州" ;;
        "louisiana"|"la") echo "路易斯安那州" ;;
        "maine"|"me") echo "缅因州" ;;
        "maryland"|"md") echo "马里兰州" ;;
        "massachusetts"|"ma") echo "马萨诸塞州" ;;
        "michigan"|"mi") echo "密歇根州" ;;
        "minnesota"|"mn") echo "明尼苏达州" ;;
        "mississippi"|"ms") echo "密西西比州" ;;
        "missouri"|"mo") echo "密苏里州" ;;
        "montana"|"mt") echo "蒙大拿州" ;;
        "nebraska"|"ne") echo "内布拉斯加州" ;;
        "nevada"|"nv") echo "内华达州" ;;
        "new hampshire"|"nh") echo "新罕布什尔州" ;;
        "new jersey"|"nj") echo "新泽西州" ;;
        "new mexico"|"nm") echo "新墨西哥州" ;;
        "new york"|"ny") echo "纽约州" ;;
        "north carolina"|"nc") echo "北卡罗来纳州" ;;
        "north dakota"|"nd") echo "北达科他州" ;;
        "ohio"|"oh") echo "俄亥俄州" ;;
        "oklahoma"|"ok") echo "俄克拉荷马州" ;;
        "oregon"|"or") echo "俄勒冈州" ;;
        "pennsylvania"|"pa") echo "宾夕法尼亚州" ;;
        "rhode island"|"ri") echo "罗得岛州" ;;
        "south carolina"|"sc") echo "南卡罗来纳州" ;;
        "south dakota"|"sd") echo "南达科他州" ;;
        "tennessee"|"tn") echo "田纳西州" ;;
        "texas"|"tx") echo "得克萨斯州" ;;
        "utah"|"ut") echo "犹他州" ;;
        "vermont"|"vt") echo "佛蒙特州" ;;
        "virginia"|"va") echo "弗吉尼亚州" ;;
        "washington"|"wa") echo "华盛顿州" ;;
        "west virginia"|"wv") echo "西弗吉尼亚州" ;;
        "wisconsin"|"wi") echo "威斯康星州" ;;
        "wyoming"|"wy") echo "怀俄明州" ;;
        "ontario") echo "安大略省" ;;
        "quebec"|"québec") echo "魁北克省" ;;
        "british columbia") echo "不列颠哥伦比亚省" ;;
        "england") echo "英格兰" ;;
        "scotland") echo "苏格兰" ;;
        "hesse"|"hessen") echo "黑森州" ;;
        "bavaria"|"bayern") echo "巴伐利亚州" ;;
        "north rhine-westphalia"|"nordrhein-westfalen") echo "北莱茵-威斯特法伦州" ;;
        "north holland"|"noord-holland") echo "北荷兰省" ;;
        "south holland"|"zuid-holland") echo "南荷兰省" ;;
        "ile-de-france"|"île-de-france") echo "法兰西岛" ;;
        "hauts-de-france") echo "上法兰西大区" ;;
        "grand est") echo "大东部大区" ;;
        "provence-alpes-cote d'azur"|"provence-alpes-côte d'azur") echo "普罗旺斯-阿尔卑斯-蓝色海岸" ;;
        "saxony"|"sachsen") echo "萨克森州" ;;
        "zurich"|"zürich") echo "苏黎世州" ;;
        "vienna"|"wien") echo "维也纳" ;;
        "tokyo") echo "东京都" ;;
        "osaka") echo "大阪府" ;;
        "seoul") echo "首尔特别市" ;;
        "new south wales") echo "新南威尔士州" ;;
        "victoria") echo "维多利亚州" ;;
        "hong kong") echo "香港" ;;
        "singapore") echo "新加坡" ;;
        "taipei"|"taipei city") echo "台北市" ;;
        *) printf '%s' "$r" ;;
    esac
}

translate_geo_city_zh() {
    local c="$1"
    case "${c,,}" in
        "kansas city"|"north kansas city") echo "堪萨斯城" ;;
        "st. louis"|"saint louis"|"st louis") echo "圣路易斯" ;;
        "seattle") echo "西雅图" ;;
        "spokane") echo "斯波坎" ;;
        "portland") echo "波特兰" ;;
        "hillsboro") echo "希尔斯伯勒" ;;
        "los angeles") echo "洛杉矶" ;;
        "san jose") echo "圣何塞" ;;
        "san francisco") echo "旧金山" ;;
        "santa clara") echo "圣克拉拉" ;;
        "fremont") echo "弗里蒙特" ;;
        "san diego") echo "圣迭戈" ;;
        "sacramento") echo "萨克拉门托" ;;
        "las vegas") echo "拉斯维加斯" ;;
        "phoenix") echo "凤凰城" ;;
        "salt lake city") echo "盐湖城" ;;
        "denver") echo "丹佛" ;;
        "dallas") echo "达拉斯" ;;
        "houston") echo "休斯敦" ;;
        "austin") echo "奥斯汀" ;;
        "san antonio") echo "圣安东尼奥" ;;
        "chicago") echo "芝加哥" ;;
        "minneapolis") echo "明尼阿波利斯" ;;
        "detroit") echo "底特律" ;;
        "columbus") echo "哥伦布" ;;
        "cleveland") echo "克利夫兰" ;;
        "indianapolis") echo "印第安纳波利斯" ;;
        "nashville") echo "纳什维尔" ;;
        "atlanta") echo "亚特兰大" ;;
        "miami") echo "迈阿密" ;;
        "tampa") echo "坦帕" ;;
        "orlando") echo "奥兰多" ;;
        "jacksonville") echo "杰克逊维尔" ;;
        "charlotte") echo "夏洛特" ;;
        "raleigh") echo "罗利" ;;
        "ashburn") echo "阿什本" ;;
        "reston") echo "雷斯顿" ;;
        "manassas") echo "马纳萨斯" ;;
        "norfolk") echo "诺福克" ;;
        "washington"|"washington, d.c.") echo "华盛顿" ;;
        "baltimore") echo "巴尔的摩" ;;
        "philadelphia") echo "费城" ;;
        "pittsburgh") echo "匹兹堡" ;;
        "new york"|"new york city") echo "纽约" ;;
        "buffalo") echo "布法罗" ;;
        "secaucus") echo "锡考克斯" ;;
        "newark") echo "纽瓦克" ;;
        "piscataway") echo "皮斯卡塔韦" ;;
        "clifton") echo "克利夫顿" ;;
        "boston") echo "波士顿" ;;
        "toronto") echo "多伦多" ;;
        "montreal"|"montréal") echo "蒙特利尔" ;;
        "vancouver") echo "温哥华" ;;
        "london") echo "伦敦" ;;
        "manchester") echo "曼彻斯特" ;;
        "coventry") echo "考文垂" ;;
        "amsterdam") echo "阿姆斯特丹" ;;
        "rotterdam") echo "鹿特丹" ;;
        "frankfurt"|"frankfurt am main") echo "法兰克福" ;;
        "nuremberg"|"nürnberg") echo "纽伦堡" ;;
        "falkenstein") echo "法尔肯施泰因" ;;
        "munich"|"münchen") echo "慕尼黑" ;;
        "berlin") echo "柏林" ;;
        "dusseldorf"|"düsseldorf") echo "杜塞尔多夫" ;;
        "paris") echo "巴黎" ;;
        "roubaix") echo "鲁贝" ;;
        "gravelines") echo "格拉沃利讷" ;;
        "strasbourg") echo "斯特拉斯堡" ;;
        "marseille") echo "马赛" ;;
        "zurich"|"zürich") echo "苏黎世" ;;
        "geneva"|"genève") echo "日内瓦" ;;
        "vienna"|"wien") echo "维也纳" ;;
        "milan"|"milano") echo "米兰" ;;
        "rome"|"roma") echo "罗马" ;;
        "madrid") echo "马德里" ;;
        "barcelona") echo "巴塞罗那" ;;
        "lisbon"|"lisboa") echo "里斯本" ;;
        "brussels"|"bruxelles") echo "布鲁塞尔" ;;
        "luxembourg") echo "卢森堡" ;;
        "dublin") echo "都柏林" ;;
        "stockholm") echo "斯德哥尔摩" ;;
        "oslo") echo "奥斯陆" ;;
        "helsinki") echo "赫尔辛基" ;;
        "copenhagen") echo "哥本哈根" ;;
        "warsaw"|"warszawa") echo "华沙" ;;
        "prague"|"praha") echo "布拉格" ;;
        "bucharest") echo "布加勒斯特" ;;
        "budapest") echo "布达佩斯" ;;
        "sofia") echo "索非亚" ;;
        "istanbul") echo "伊斯坦布尔" ;;
        "moscow") echo "莫斯科" ;;
        "dubai") echo "迪拜" ;;
        "mumbai") echo "孟买" ;;
        "pune") echo "浦那" ;;
        "chennai") echo "金奈" ;;
        "bengaluru"|"bangalore") echo "班加罗尔" ;;
        "singapore") echo "新加坡" ;;
        "kuala lumpur") echo "吉隆坡" ;;
        "bangkok") echo "曼谷" ;;
        "jakarta") echo "雅加达" ;;
        "manila") echo "马尼拉" ;;
        "ho chi minh city") echo "胡志明市" ;;
        "hanoi") echo "河内" ;;
        "hong kong"|"central") echo "香港" ;;
        "taipei") echo "台北" ;;
        "taichung") echo "台中" ;;
        "kaohsiung") echo "高雄" ;;
        "tokyo") echo "东京" ;;
        "osaka") echo "大阪" ;;
        "seoul") echo "首尔" ;;
        "sydney") echo "悉尼" ;;
        "melbourne") echo "墨尔本" ;;
        "auckland") echo "奥克兰" ;;
        "sao paulo"|"são paulo") echo "圣保罗" ;;
        "santiago") echo "圣地亚哥" ;;
        "mexico city") echo "墨西哥城" ;;
        "johannesburg") echo "约翰内斯堡" ;;
        *) printf '%s' "$c" ;;
    esac
}

# Resolve a single ATOMIC geolocation tuple across up to 7 GeoIP databases + RFC 8805 Geofeed + PTR hints.
# Never mixes city/state from one DB with postal code/coordinates/timezone from a conflicting DB.
# Input stdin lines: source|weight|cc|region_en|city_en|post|lat|lon|tz|region_zh|city_zh
# Args: <consensus_cc> <ptr_host> <gf_tuple: cc|reg|city|post> <lang_code>
# Output: region_disp|city_disp|post|lat|lon|tz
resolve_consensus_geo_tuple() {
    local target_cc="$1" ptr_host="$2" gf_tuple="$3" lang_c="${4:-cn}"
    local raw_res
    raw_res=$(LC_ALL=C awk -F'|' -v TCC="${target_cc^^}" -v PTR="${ptr_host,,}" -v GF="$gf_tuple" '
    function norm_city(s,   r) {
        r = tolower(s)
        sub(/[ \t]+am[ \t]+main$/, "", r)
        sub(/^new york city$/, "newyork", r)
        sub(/^saint[ \t]+/, "st ", r)
        sub(/^st\.[ \t]*/, "st ", r)
        gsub(/[^a-z0-9]/, "", r)
        return r
    }
    function is_num_coord(la, lo,   a, o) {
        if (la !~ /^-?[0-9]+(\.[0-9]+)?$/ || lo !~ /^-?[0-9]+(\.[0-9]+)?$/) return 0
        a = la + 0; o = lo + 0
        if (a < -90 || a > 90 || o < -180 || o > 180) return 0
        if (a > -0.01 && a < 0.01 && o > -0.01 && o < 0.01) return 0
        return 1
    }
    function close_coords(la1, lo1, la2, lo2, max_deg,   dlat, ml, c, dlon) {
        if (!is_num_coord(la1, lo1) || !is_num_coord(la2, lo2)) return 0
        dlat = (la1 + 0) - (la2 + 0)
        if (dlat < 0) dlat = -dlat
        if (dlat > max_deg) return 0
        ml = ((la1 + 0) + (la2 + 0)) * 0.5
        if (ml < 0) ml = -ml
        c = 1.0 - (ml / 90.0) * 0.45
        dlon = ((lo1 + 0) - (lo2 + 0)) * c
        if (dlon < 0) dlon = -dlon
        return ((dlat * dlat + dlon * dlon) <= (max_deg * max_deg))
    }
    function ptr_matches_city(ptr, nc) {
        if (ptr == "" || nc == "") return 0
        if (index(ptr, nc) > 0 && length(nc) >= 4) return 1
        if (nc == "kansascity" && ptr ~ /(^|[^a-z])(mci|mkc)([^a-z]|$)/) return 1
        if (nc == "seattle" && ptr ~ /(^|[^a-z])sea([^a-z]|$)/) return 1
        if (nc == "losangeles" && ptr ~ /(^|[^a-z])lax([^a-z]|$)/) return 1
        if (nc == "sanjose" && ptr ~ /(^|[^a-z])sjc([^a-z]|$)/) return 1
        if (nc == "sanfrancisco" && ptr ~ /(^|[^a-z])sfo([^a-z]|$)/) return 1
        if (nc == "dallas" && ptr ~ /(^|[^a-z])(dfw|dal)([^a-z]|$)/) return 1
        if (nc == "chicago" && ptr ~ /(^|[^a-z])(ord|chi)([^a-z]|$)/) return 1
        if (nc == "ashburn" && ptr ~ /(^|[^a-z])(iad|ash|wdc)([^a-z]|$)/) return 1
        if ((nc == "newyork" || nc == "secaucus" || nc == "newark") && ptr ~ /(^|[^a-z])(nyc|ewr|jfk|lga)([^a-z]|$)/) return 1
        if (nc == "miami" && ptr ~ /(^|[^a-z])mia([^a-z]|$)/) return 1
        if (nc == "atlanta" && ptr ~ /(^|[^a-z])atl([^a-z]|$)/) return 1
        if (nc == "phoenix" && ptr ~ /(^|[^a-z])phx([^a-z]|$)/) return 1
        if (nc == "denver" && ptr ~ /(^|[^a-z])den([^a-z]|$)/) return 1
        if (nc == "saltlakecity" && ptr ~ /(^|[^a-z])slc([^a-z]|$)/) return 1
        if (nc == "frankfurt" && ptr ~ /(^|[^a-z])fra([^a-z]|$)/) return 1
        if (nc == "amsterdam" && ptr ~ /(^|[^a-z])ams([^a-z]|$)/) return 1
        if (nc == "london" && ptr ~ /(^|[^a-z])(lon|lhr)([^a-z]|$)/) return 1
        if (nc == "paris" && ptr ~ /(^|[^a-z])(par|cdg)([^a-z]|$)/) return 1
        if (nc == "zurich" && ptr ~ /(^|[^a-z])zrh([^a-z]|$)/) return 1
        if (nc == "vienna" && ptr ~ /(^|[^a-z])vie([^a-z]|$)/) return 1
        if (nc == "tokyo" && ptr ~ /(^|[^a-z])(tyo|nrt|hnd)([^a-z]|$)/) return 1
        if (nc == "osaka" && ptr ~ /(^|[^a-z])(osa|kix)([^a-z]|$)/) return 1
        if (nc == "hongkong" && ptr ~ /(^|[^a-z])hkg([^a-z]|$)/) return 1
        if (nc == "taipei" && ptr ~ /(^|[^a-z])tpe([^a-z]|$)/) return 1
        if (nc == "singapore" && ptr ~ /(^|[^a-z])(sin|sgp)([^a-z]|$)/) return 1
        if (nc == "sydney" && ptr ~ /(^|[^a-z])syd([^a-z]|$)/) return 1
        return 0
    }
    BEGIN {
        n = 0; has_tcc = 0; has_city = 0
        gf_cc = ""; gf_reg = ""; gf_city = ""; gf_post = ""; gf_nc = ""
        if (GF != "") {
            ng = split(GF, ga, "|")
            gf_cc = toupper(ga[1])
            gf_reg = (ng >= 2 ? ga[2] : "")
            gf_city = (ng >= 3 ? ga[3] : "")
            gf_post = (ng >= 4 ? ga[4] : "")
            if (TCC != "" && gf_cc != "" && gf_cc != TCC) {
                gf_cc = ""; gf_reg = ""; gf_city = ""; gf_post = ""
            }
            gf_nc = norm_city(gf_city)
        }
    }
    NF >= 8 {
        c_cc = toupper($3)
        c_reg = $4; c_cty = $5; c_pst = $6; c_lat = $7; c_lon = $8; c_tz = $9
        c_rzh = (NF >= 10 ? $10 : ""); c_czh = (NF >= 11 ? $11 : "")
        if (c_cty == "" && !is_num_coord(c_lat, c_lon)) next
        n++
        src[n] = $1; wt[n] = ($2 + 0 > 0 ? $2 + 0 : 1.0)
        cc[n] = c_cc; reg[n] = c_reg; cty[n] = c_cty; nc[n] = norm_city(c_cty)
        pst[n] = c_pst; lat[n] = c_lat; lon[n] = c_lon; tz[n] = c_tz
        rzh[n] = c_rzh; czh[n] = c_czh
        if (TCC != "" && c_cc == TCC) {
            has_tcc = 1
            if (nc[n] != "") has_city = 1
        } else if (TCC == "" && nc[n] != "") {
            has_city = 1
        }
    }
    END {
        m = 0
        for (i = 1; i <= n; i++) {
            if (has_tcc && cc[i] != TCC) continue
            if (has_city && nc[i] == "") continue
            valid[++m] = i
        }
        if (m == 0) {
            if (gf_city != "") printf "%s|%s|%s|||%s|%s|\n", gf_reg, gf_city, gf_post, "", ""
            exit
        }

        n_cl = 0
        for (k = 1; k <= m; k++) {
            i = valid[k]
            placed = 0
            for (c = 1; c <= n_cl; c++) {
                rep = cl_rep[c]
                if ((nc[i] != "" && nc[i] == nc[rep]) || close_coords(lat[i], lon[i], lat[rep], lon[rep], 0.58)) {
                    cl_id[k] = c
                    cl_score[c] += wt[i]
                    placed = 1
                    break
                }
            }
            if (!placed) {
                n_cl++
                cl_rep[n_cl] = i
                cl_id[k] = n_cl
                cl_score[n_cl] = wt[i]
            }
        }

        best_c = 1; best_sc = -1; gf_matched_c = 0
        for (c = 1; c <= n_cl; c++) {
            rep = cl_rep[c]
            if (gf_nc != "" && nc[rep] == gf_nc) {
                cl_score[c] += 3.5
                gf_matched_c = c
            }
            if (ptr_matches_city(PTR, nc[rep])) {
                cl_score[c] += 1.5
            }
            if (cl_score[c] > best_sc) {
                best_sc = cl_score[c]
                best_c = c
            }
        }

        if (gf_city != "" && gf_matched_c == 0 && best_sc < 3.0) {
            printf "%s|%s|%s|||||\n", gf_reg, gf_city, gf_post
            exit
        }

        # Pick highest-weight anchor inside the winning cluster (preferring full city+coords)
        anc = 0; anc_w = -1
        for (k = 1; k <= m; k++) {
            if (cl_id[k] != best_c) continue
            i = valid[k]
            eff_w = wt[i] + (is_num_coord(lat[i], lon[i]) ? 0.25 : 0) + (tz[i] != "" ? 0.1 : 0)
            if (eff_w > anc_w) { anc_w = eff_w; anc = i }
        }
        if (anc == 0) anc = cl_rep[best_c]

        o_reg = reg[anc]; o_cty = cty[anc]; o_pst = pst[anc]
        o_lat = (is_num_coord(lat[anc], lon[anc]) ? lat[anc] : "")
        o_lon = (is_num_coord(lat[anc], lon[anc]) ? lon[anc] : "")
        o_tz  = tz[anc]
        o_rzh = rzh[anc]; o_czh = czh[anc]

        if (best_c == gf_matched_c && gf_post != "" && o_pst == "") o_pst = gf_post

        # Fill any missing attributes STRICTLY from members inside the SAME winning cluster
        for (k = 1; k <= m; k++) {
            if (cl_id[k] != best_c) continue
            i = valid[k]
            if (o_reg == "" && reg[i] != "") o_reg = reg[i]
            if (o_cty == "" && cty[i] != "") o_cty = cty[i]
            if (o_pst == "" && pst[i] != "") o_pst = pst[i]
            if (o_lat == "" && is_num_coord(lat[i], lon[i])) { o_lat = lat[i]; o_lon = lon[i] }
            if (o_tz  == "" && tz[i] != "")  o_tz = tz[i]
            if (o_rzh == "" && rzh[i] != "") o_rzh = rzh[i]
            if (o_czh == "" && czh[i] != "") o_czh = czh[i]
        }
        printf "%s|%s|%s|%s|%s|%s|%s|%s\n", o_reg, o_cty, o_pst, o_lat, o_lon, o_tz, o_rzh, o_czh
    }')

    local o_reg="" o_cty="" o_pst="" o_lat="" o_lon="" o_tz="" o_rzh="" o_czh=""
    IFS='|' read -r o_reg o_cty o_pst o_lat o_lon o_tz o_rzh o_czh <<<"$raw_res"
    local disp_reg="$o_reg" disp_cty="$o_cty"
    if [[ "$lang_c" == "cn" ]]; then
        if [[ -n "$o_rzh" ]]; then
            disp_reg="$o_rzh"
        elif [[ -n "$o_reg" ]]; then
            disp_reg=$(translate_geo_region_zh "$o_reg")
        fi
        if [[ -n "$o_czh" ]]; then
            disp_cty="$o_czh"
        elif [[ -n "$o_cty" ]]; then
            disp_cty=$(translate_geo_city_zh "$o_cty")
        fi
    fi
    printf '%s|%s|%s|%s|%s|%s\n' "$disp_reg" "$disp_cty" "$o_pst" "$o_lat" "$o_lon" "$o_tz"
}

# Determine Native IP (1) vs Broadcast/Anycast IP (0) strictly from authoritative
# 5-RIR delegation/RDAP/WHOIS records, active BGP Anycast prefix tables, and
# primary GeoIP consensus — zero reliance on third-party broadcast flags (e.g. IPPure/IPForAI).
# Args: <actual_cc> <rir_cc> <sub_reg_cc> <auth_status_chk> <bgp_anycast>
resolve_is_native_ip() {
    local _cc="$1" _rir_cc="$2" _sub_cc="$3" _auth_st="$4" _bgp_any="$5"

    if [[ "${_auth_st^^}" == *"ANYCAST"* || "$_bgp_any" == "1" ]]; then
        printf '0'
        return 0
    fi
    # Longest-prefix authoritative RIR registration wins: an officially registered child subnet
    # (RDAP/WHOIS inetnum/inet6num country) overrides parent LIR corporate headquarters country
    # (e.g. a US-incorporated LIR assigning a GB RIPE subnet physically routed in GB).
    local _eff_reg_cc="${_sub_cc:-$_rir_cc}"
    if [[ -n "$_eff_reg_cc" && -n "$_cc" && "$_eff_reg_cc" != "$_cc" ]]; then
        printf '0'
        return 0
    fi
    printf '1'
}

probe_authoritative_rir() {
    local ip="$1" out="$2"
    local sub_dir="${out}_tmp"
    mkdir -p "$sub_dir"

    rir_fetch() {
        local url="$1" tm="${2:-10}" res=""
        if [[ -n "${RAW_PROXY:-}" && -n "${PROXY_REMOTE:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        elif [[ -n "${USE_NIC:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        fi
        if [[ -z "$res" || "$res" != *"{"* ]]; then
            res=$(curl -q -A "$UA_CHROME" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        fi
        [[ -n "$res" && "$res" == *"{"* ]] && printf '%s' "$res" || true
    }

    rir_fetch_raw() {
        local url="$1" tm="${2:-5}" res=""
        if [[ -n "${RAW_PROXY:-}" && -n "${PROXY_REMOTE:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        elif [[ -n "${USE_NIC:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        fi
        if [[ -z "$res" ]]; then
            res=$(curl -q -A "$UA_CHROME" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        fi
        [[ -n "$res" ]] && printf '%s' "$res" || true
    }

    # Wave 1: Query official RIPE NCC RIS/RIR/WHOIS/History, 5-RIR RDAP, RIR DNS mirror & BGP Anycast table in parallel
    (
        rir_fetch "https://stat.ripe.net/data/network-info/data.json?resource=${ip}" 10 >"$sub_dir/net_raw"
    ) &
    (
        rir_fetch "https://stat.ripe.net/data/rir/data.json?resource=${ip}&lod=2" 10 >"$sub_dir/rir_raw"
    ) &
    (
        rir_fetch "https://stat.ripe.net/data/allocation-history/data.json?resource=${ip}" 10 >"$sub_dir/alloc_raw"
    ) &
    (
        rir_fetch "https://stat.ripe.net/data/whois/data.json?resource=${ip}" 10 >"$sub_dir/whois_raw"
    ) &
    (
        rir_fetch "https://stat.ripe.net/data/routing-history/data.json?resource=${ip}&starttime=2015-01-01" 14 >"$sub_dir/rhist_raw"
    ) &
    (
        local rdap_ip=""
        rdap_ip=$(rir_fetch "https://rdap.arin.net/registry/ip/${ip}" 10)
        if [[ -z "$rdap_ip" ]]; then
            rdap_ip=$(rir_fetch "https://rdap.db.ripe.net/ip/${ip}" 8)
        fi
        [[ -n "$rdap_ip" ]] && printf '%s' "$rdap_ip" >"$sub_dir/rdap_ip_raw"
    ) &
    (
        local ac_url="https://raw.githubusercontent.com/bgptools/anycast-prefixes/master/anycatch-v4-prefixes.txt"
        [[ "$ip" == *:* ]] && ac_url="https://raw.githubusercontent.com/bgptools/anycast-prefixes/master/anycatch-v6-prefixes.txt"
        local ac_list=""
        ac_list=$(rir_fetch_raw "$ac_url" 5)
        if [[ -n "$ac_list" ]]; then
            ip_in_cidr_list "$ip" <<<"$ac_list" >"$sub_dir/bgp_anycast"
        fi
    ) &
    if command -v dig >/dev/null 2>&1; then
        (
            local oq
            oq=$(build_cymru_origin_qname "$ip")
            if [[ -n "$oq" ]]; then
                dig +short +time=2 +tries=1 TXT "$oq" >"$sub_dir/cymru_orig_raw" 2>/dev/null || true
            fi
        ) &
    fi
    wait

    local bgp_pfx="" cur_asn=""
    if [[ -s "$sub_dir/net_raw" ]]; then
        bgp_pfx=$(jq -r '.data.prefix // empty' <"$sub_dir/net_raw" 2>/dev/null || true)
        cur_asn=$(jq -r '.data.asns[0] // empty' <"$sub_dir/net_raw" 2>/dev/null || true)
    fi
    if [[ -z "$cur_asn" && -s "$sub_dir/whois_raw" ]]; then
        cur_asn=$(jq -r '[.data.irr_records[]?[]? | select((.key|ascii_downcase)=="origin") | (.value|tostring|sub("^(?i:AS)";""))][0] // empty' <"$sub_dir/whois_raw" 2>/dev/null || true)
    fi

    # Extract chronological BGP hops covering the exact IP
    local raw_hops="[]"
    if [[ -s "$sub_dir/rhist_raw" ]]; then
        raw_hops=$(jq -c --arg q "$ip" '
            def ym(s):
                if (s | length) >= 7 then
                    ((s[0:4] | tonumber? // 0) * 12 + (s[5:7] | tonumber? // 0))
                else 0 end;
            ($q | contains(":")) as $is_v6 |
            (if $is_v6 then 24 else 11 end) as $min_plen |
            (if $is_v6 then 64 else 24 end) as $max_plen |
            (if $is_v6 then 8 else 15 end) as $min_peers |
            [ (.data.by_origin // [])[] |
              .origin as $asn |
              .prefixes[] |
              .prefix as $pfx |
              ((.prefix | split("/")[1] // "0") | tonumber? // 0) as $plen |
              select($plen >= $min_plen and $plen <= $max_plen) |
              [ .timelines[]? | select((.full_peers_seeing // 0) >= $min_peers) |
                { s: (.starttime[0:7] // ""), e: (.endtime[0:7] // "") } |
                select(.s != "" and .e != "")
              ] | sort_by(.s, .e) |
              reduce .[] as $t ([];
                if (length > 0 and (ym($t.s) - ym(.[-1].e)) <= 1) then
                    .[-1].e = (if $t.e > .[-1].e then $t.e else .[-1].e end)
                else . + [$t] end
              ) | .[] | { asn: $asn, pfx: $pfx, plen: $plen, start: .s, end: .e }
            ] | sort_by(.start, .plen, .end)
            | reduce .[] as $item ([];
                if (length > 0 and .[-1].asn == $item.asn) then
                    (if $item.end > .[-1].end or ($item.end == .[-1].end and $item.plen >= .[-1].plen) then
                        .[-1].pfx = $item.pfx | .[-1].plen = $item.plen
                     else . end) |
                    .[-1].end = (if $item.end > .[-1].end then $item.end else .[-1].end end)
                else . + [$item] end
              )
            | . as $arr |
              [ range(0; $arr | length) as $i |
                $arr[$i] as $cur |
                ([ $arr[($i + 1):][] | select(.plen > $cur.plen) | .start ][0] // null) as $child_s |
                (if ($i + 1) < ($arr | length) then $arr[$i + 1].start else null end) as $next_s |
                (if $child_s != null and $cur.end > $child_s then
                    (if $child_s < $cur.start then $cur.start else $child_s end)
                 elif $next_s != null and $cur.plen == $arr[$i + 1].plen and $cur.end > $next_s then
                    $next_s
                 else $cur.end end) as $clamped_end |
                ($cur + { end: (if $clamped_end < $cur.start then $cur.start else $clamped_end end) })
              ]
            | reduce .[] as $item ([];
                if (length > 0 and .[-1].asn == $item.asn) then
                    (if $item.end > .[-1].end or ($item.end == .[-1].end and $item.plen >= .[-1].plen) then
                        .[-1].pfx = $item.pfx | .[-1].plen = $item.plen
                     else . end) |
                    .[-1].end = (if $item.end > .[-1].end then $item.end else .[-1].end end)
                else . + [$item] end
              )
            | (if length > 6 then .[-6:] else . end)
        ' <"$sub_dir/rhist_raw" 2>/dev/null || echo "[]")
    fi

    local csv_asns
    csv_asns=$(jq -r --arg ca "$cur_asn" '([.[].asn] + (if $ca != "" then [$ca] else [] end)) | unique | join(",")' <<<"$raw_hops" 2>/dev/null || true)

    # Wave 2: Query official RIPE AS-Names, DNS RIR TXT mirror, & 5-RIR authoritative RDAP autnum in parallel
    if [[ -n "$csv_asns" ]]; then
        (
            rir_fetch "https://stat.ripe.net/data/as-names/data.json?resource=${csv_asns}" 12 >"$sub_dir/asnames_raw"
        ) &
        if command -v dig >/dev/null 2>&1; then
            (
                local -a asn_list=() q_domains=()
                local a_it
                IFS=',' read -r -a asn_list <<<"$csv_asns"
                for a_it in "${asn_list[@]}"; do
                    [[ "$a_it" =~ ^[0-9]+$ ]] && q_domains+=("AS${a_it}.asn.cymru.com")
                done
                if ((${#q_domains[@]} > 0)); then
                    dig +short +time=2 +tries=2 TXT "${q_domains[@]}" >"$sub_dir/cymru_raw" 2>/dev/null || true
                fi
            ) &
        fi
    fi
    if [[ -n "$cur_asn" ]]; then
        (
            local rdap_as=""
            rdap_as=$(rir_fetch "https://rdap.arin.net/registry/autnum/${cur_asn}" 10)
            if [[ -z "$rdap_as" ]]; then
                rdap_as=$(rir_fetch "https://rdap.db.ripe.net/autnum/${cur_asn}" 8)
            fi
            [[ -n "$rdap_as" ]] && printf '%s' "$rdap_as" >"$sub_dir/rdap_as_raw"
        ) &
    fi
    wait

    # 1. Primary RIR Delegation & Earliest Allocation Date (data/rir + allocation-history)
    local rir_name="" rir_cc="" rir_date_1="" rir_pfx_1="" alloc_rir="" alloc_date="" alloc_pfx=""
    if [[ -s "$sub_dir/rir_raw" ]]; then
        IFS='|' read -r rir_name rir_cc rir_date_1 rir_pfx_1 < <(
            jq -r '
                (.data.rirs // []) as $r |
                if ($r | length) > 0 then
                    (($r[0].rir // "") | sub(" NCC$"; "")) as $rn |
                    (($r[0].country // "") | ascii_upcase) as $rc |
                    ([ $r[]?.registration // "" | select(length >= 10 and (startswith("1970") | not) and (startswith("0001") | not)) | .[0:10] ] | sort | .[0] // "") as $rd |
                    ($r[0].resource // "") as $rp |
                    "\($rn)|\($rc)|\($rd)|\($rp)"
                else "" end
            ' <"$sub_dir/rir_raw" 2>/dev/null || true
        )
    fi
    if [[ -s "$sub_dir/alloc_raw" ]]; then
        IFS='|' read -r alloc_rir alloc_date alloc_pfx < <(
            jq -r '
                (.data.results // {}) | to_entries | map(select(.key != "IANA")) |
                if length > 0 then
                    .[0] as $e |
                    ([$e.value[]?.timelines[]?.starttime // "" | select(length >= 10 and (startswith("1970") | not)) | .[0:10]] | sort | .[0] // "") as $dt |
                    ($e.value[0]?.resource // "") as $ap |
                    "\($e.key | sub(" NCC$"; ""))|\($dt)|\($ap)"
                else "" end
            ' <"$sub_dir/alloc_raw" 2>/dev/null || true
        )
    fi
    local cymru_asn="" cymru_pfx="" cymru_cc="" cymru_rir="" cymru_date=""
    if [[ -s "$sub_dir/cymru_orig_raw" ]]; then
        IFS='|' read -r cymru_asn cymru_pfx cymru_cc cymru_rir cymru_date < <(
            LC_ALL=C awk -F'\\|' '
            {
                gsub(/^[" \t]+|[" \t\r]+$/, "", $0)
                n = split($0, f, "\\|")
                if (n < 3) next
                for (i = 1; i <= n; i++) gsub(/^[ \t]+|[ \t]+$/, "", f[i])
                split(f[2], pf, "/")
                plen = (pf[2] ~ /^[0-9]+$/ ? pf[2] + 0 : -1)
                if (plen > best_plen) {
                    best_plen = plen
                    split(f[1], as_arr, " ")
                    asn = as_arr[1]
                    pfx = f[2]
                    cc = toupper(f[3])
                    rir = tolower(f[4])
                    if (rir == "ripencc") rir = "RIPE"
                    else if (rir != "") rir = toupper(rir)
                    dt = (n >= 5 && f[5] ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/ && f[5] !~ /^1970/ ? f[5] : "")
                }
            }
            BEGIN { best_plen = -2 }
            END { if (best_plen >= -1) printf "%s|%s|%s|%s|%s\n", asn, pfx, cc, rir, dt }' <"$sub_dir/cymru_orig_raw"
        )
    fi
    [[ -z "$cur_asn" && "$cymru_asn" =~ ^[0-9]+$ ]] && cur_asn="$cymru_asn"
    [[ -z "$bgp_pfx" && -n "$cymru_pfx" ]] && bgp_pfx="$cymru_pfx"
    [[ -z "$rir_cc" && "$cymru_cc" =~ ^[A-Z]{2}$ ]] && rir_cc="$cymru_cc"

    local final_rir="${rir_name:-${alloc_rir:-$cymru_rir}}"
    local final_rir_pfx="${rir_pfx_1:-${alloc_pfx:-$cymru_pfx}}"
    local final_rir_date="$rir_date_1"
    if [[ -z "$final_rir_date" || ( -n "$alloc_date" && "$alloc_date" < "$final_rir_date" ) ]]; then
        final_rir_date="$alloc_date"
    fi
    [[ -z "$final_rir_date" && -n "$cymru_date" ]] && final_rir_date="$cymru_date"

    # 2. Parse authoritative 5-RIR RDAP autnum
    if [[ -s "$sub_dir/rdap_as_raw" ]]; then
        jq -r '
            def clean(x): if x == null then "" else (x|tostring|gsub("[\r\n]"; " ")|sub("^[[:space:]]+";"")|sub("[[:space:]]+$";"")) end;
            def is_mnt(s): (s | test("(-MNT$|-NMC$|^MNT-|^MAINT-|^IRT-|^RIPE-NCC|^APNIC-HM|^ARIN-)"; "i"));
            def strip_role(s):
                clean(s)
                | sub("([[:space:]]*-[[:space:]]*|[[:space:]]+)(?i:RIPE NCC Role Handle|RIPE Admin|APNIC Admin|ARIN Admin|Role Handle|NOC Contact|Network Team|Technical Contact|Admin Contact|Abuse Contact|Administrator|Admin|NOC|Abuse|Role|Contact|Manager)$"; "")
                | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"");
            def all_ents: [ .. | objects | select(has("roles") and (.roles | type == "array")) ];
            (all_ents) as $ents |
            ([ $ents[] | select((.roles | index("registrant")) or ((.handle // "") | test("^ORG-"; "i"))) |
               .handle as $h |
               ([.vcardArray[1][]? | select(.[0]=="fn") | .[3]][0] // "") as $fn |
               select($fn != "" and (is_mnt($fn) | not) and (is_mnt($h // "") | not) and ($fn != ($h // ""))) |
               strip_role($fn)
             ][0] // "") as $t1 |
            ([ $ents[] | select((.roles | index("administrative")) or (.roles | index("technical"))) |
               ([.vcardArray[1][]? | select(.[0]=="fn") | .[3]][0] // "") as $fn |
               select($fn != "" and (is_mnt($fn) | not)) |
               strip_role($fn)
             ][0] // "") as $t2 |
            ([ $ents[] | select(.roles | index("registrant")) | (.handle // "") | ascii_upcase | select(. != "" and (. | startswith("RIPE-NCC") | not)) ] | unique | join(",")) as $mnts |
            ([ .events[]? | select(.eventAction == "registration") | .eventDate[0:10] ][0] // "") as $reg |
            "rdap_as_org=" + (if $t1 != "" then $t1 else $t2 end),
            "rdap_as_mnts=" + $mnts,
            "as_reg=" + $reg
        ' <"$sub_dir/rdap_as_raw" >"$sub_dir/rdap_as" 2>/dev/null || true
    fi

    # 3. Parse authoritative 5-RIR RDAP ip (inetnum / inet6num / NetRange)
    if [[ -s "$sub_dir/rdap_ip_raw" ]]; then
        jq -r --arg qip "$ip" '
            def clean(x): if x == null then "" else (x|tostring|gsub("[\r\n]"; " ")|sub("^[[:space:]]+";"")|sub("[[:space:]]+$";"")) end;
            def is_mnt(s): (s | test("(-MNT$|-NMC$|^MNT-|^MAINT-|^IRT-|^RIPE-NCC|^APNIC-HM|^ARIN-)"; "i"));
            def strip_role(s):
                clean(s)
                | sub("([[:space:]]*-[[:space:]]*|[[:space:]]+)(?i:RIPE NCC Role Handle|RIPE Admin|APNIC Admin|ARIN Admin|Role Handle|NOC Contact|Network Team|Technical Contact|Admin Contact|Abuse Contact|Administrator|Admin|NOC|Abuse|Role|Contact|Manager)$"; "")
                | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"");
            def ip4_int(s):
                (s | split(".") | map(tonumber? // -1)) as $o |
                if ($o | length) == 4 and ($o | all(. >= 0 and . <= 255)) then
                    ((($o[0] * 256 + $o[1]) * 256 + $o[2]) * 256 + $o[3])
                else -1 end;
            def match_cidr(cidrs; target):
                (ip4_int(target)) as $tv |
                if $tv >= 0 then
                    ([ cidrs[]? | select(.v4prefix != null and .length != null) |
                       (ip4_int(.v4prefix)) as $sv |
                       (pow(2; 32 - (.length | tonumber))) as $sz |
                       select($sv >= 0 and $tv >= $sv and $tv < ($sv + $sz)) |
                       "\(.v4prefix)/\(.length)"
                     ][0] // ([cidrs[]? | select(.v4prefix != null) | "\(.v4prefix)/\(.length)"][0] // ""))
                else
                    ([ cidrs[]? | select(.v6prefix != null and .length != null) | "\(.v6prefix)/\(.length)" ][0] // "")
                end;
            def all_ents: [ .. | objects | select(has("roles") and (.roles | type == "array")) ];
            ((.port43 // "") | ascii_downcase) as $p43 |
            (if ($p43 | contains("ripe")) then "RIPE"
             elif ($p43 | contains("apnic")) then "APNIC"
             elif ($p43 | contains("arin")) then "ARIN"
             elif ($p43 | contains("lacnic")) then "LACNIC"
             elif ($p43 | contains("afrinic")) then "AFRINIC"
             else "" end) as $rrir |
            (all_ents) as $ents |
            ([ $ents[] | select((.roles | index("registrant")) or ((.handle // "") | test("^ORG-"; "i"))) |
               .handle as $h |
               ([.vcardArray[1][]? | select(.[0]=="fn") | .[3]][0] // "") as $fn |
               select($fn != "" and (is_mnt($fn) | not) and (is_mnt($h // "") | not) and ($fn != ($h // "")) and (($fn|ascii_downcase) != "private customer")) |
               strip_role($fn)
             ][0] // "") as $t1 |
            ([ $ents[] | select((.roles | index("administrative")) or (.roles | index("technical"))) |
               .handle as $h |
               ([.vcardArray[1][]? | select(.[0]=="fn") | .[3]][0] // "") as $fn |
               select($fn != "" and (is_mnt($fn) | not) and ($fn != ($h // "")) and (($fn|ascii_downcase) != "private customer")) |
               strip_role($fn)
             ][0] // "") as $t2 |
            ([ $ents[] | (.handle // "") | ascii_upcase | select(. != "" and (. | startswith("RIPE-NCC") | not)) ] | unique | join(",")) as $mnts |
            ([ .events[]? | select(.eventAction == "registration") | .eventDate[0:10] | select(startswith("1970") | not) ][0] // "") as $reg_d |
            ([ .events[]? | select(.eventAction == "last changed") | .eventDate[0:10] | select(startswith("1970") | not) ][0] // "") as $chg_d |
            "rdap_rir=" + $rrir,
            "rdap_pfx=" + match_cidr(.cidr0_cidrs // []; $qip),
            "rdap_name=" + clean(.name),
            "rdap_type=" + clean(.type),
            "rdap_cc=" + (clean(.country) | ascii_upcase | if length == 2 then . else "" end),
            "rdap_org_strict=" + $t1,
            "rdap_org_admin=" + $t2,
            "rdap_ip_mnts=" + $mnts,
            "rdap_reg_date=" + $reg_d,
            "rdap_chg_date=" + $chg_d
        ' <"$sub_dir/rdap_ip_raw" >"$sub_dir/rdap_ip" 2>/dev/null || true
    fi

    # 4. Parse authoritative RIR WHOIS & active-origin IRR route objects + Leasing Marketplaces
    if [[ -s "$sub_dir/whois_raw" ]]; then
        jq -r --arg ca "$cur_asn" '
            def clean(x):
                if x == null then ""
                else (x|tostring|gsub("&amp;"; "&")|gsub("[\r\n]"; " ")|sub("^[[:space:]]+";"")|sub("[[:space:]]+$";""))
                end;
            def detect_lease(m):
                (m | ascii_downcase) as $ml |
                if ($ml | test("netutils-mnt|ipxo|maint-as834")) then "IPXO"
                elif ($ml | test("larus-mnt|mnt-larus|maint-larus")) then "LARUS"
                elif ($ml | test("interlir")) then "InterLIR"
                elif ($ml | test("heficed|kronos-mnt")) then "Heficed"
                elif ($ml | test("brander-mnt|brandergroup")) then "Brander Group"
                elif ($ml | test("hilco-mnt|ipv4global")) then "IPv4.Global"
                elif ($ml | test("daintycloud|alphainfo")) then "AlphaInfo"
                else "" end;
            (.data.records // []) as $all_recs |
            ([ $all_recs[] | select(any(.[]; (.key|ascii_downcase) as $k | $k=="inetnum" or $k=="inet6num" or $k=="netrange" or $k=="cidr")) ]) as $net_recs |
            (if ($net_recs|length) > 0 then $net_recs[-1] elif ($all_recs|length) > 0 then $all_recs[-1] else [] end) as $last |
            ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="cidr" or $k=="inetnum" or $k=="inet6num") | .value | select(contains("/")) ][0] // "") as $wpfx |
            ([ $last[]? | select((.key|ascii_downcase)=="netname") | .value ][0]) as $wnet |
            ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="org-name" or $k=="organization" or $k=="custname" or $k=="owner") | clean(.value) | sub("[[:space:]]+\\([A-Z0-9-]+\\)$"; "") ][0]) as $worg_strict |
            ([ $last[]? | select((.key|ascii_downcase)=="descr") | .value ][0]) as $wdescr |
            ([ $last[]? | select((.key|ascii_downcase)=="country") | clean(.value) | ascii_upcase | select(length == 2) ][0]) as $wcc |
            ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="status" or $k=="nettype") | .value ][0]) as $wstatus |
            ([ $last[]? | select((.key|ascii_downcase)=="mnt-by") | .value | select(test("^(RIPE-NCC|APNIC-HM|ARIN|LACNIC|AFRINIC)"; "i") | not) ][0]) as $wmnt |
            ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="created" or $k=="regdate" or $k=="last-modified" or $k=="updated") | clean(.value) | select(startswith("1970") | not) ][0]) as $wdt |
            ([ (.data.irr_records // [])[] |
               ([ .[]? | select((.key|ascii_downcase)=="origin") | (.value|tostring|sub("^(?i:AS)";"")) ][0] // "") as $orig |
               select($ca == "" or $orig == $ca)
             ]) as $active_irr |
            ([ $active_irr[]?[]? | select((.key|ascii_downcase)=="descr") | clean(.value) | select(test("^(?i:autogen|end user|customer|proxy-registered)"; "i") | not) ][0] // "") as $irr_descr |
            ([ ($last[]? | select((.key|ascii_downcase) as $k | $k=="mnt-by" or $k=="remarks" or $k=="geofeed") | {p: $wpfx, m: clean(.value)}),
               ($active_irr[]? |
                 ([.[]? | select((.key|ascii_downcase) as $k | $k=="route" or $k=="route6") | clean(.value)][0] // "") as $rp |
                 .[]? | select((.key|ascii_downcase) as $k | $k=="mnt-by" or $k=="remarks") | {p: $rp, m: clean(.value)})
             ] | map(. + {l: detect_lease(.m)}) | map(select(.l != "")) | .[0] // null) as $lease |
            ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="geofeed" or $k=="remarks") | clean(.value) | capture("(?<u0>https://[A-Za-z0-9._~:/?#\\[\\]@!$&()*+,;=%-]+\\.(?:csv|txt))"; "i") | .u0 ][0] // "") as $wgf |
            "w_pfx=" + clean($wpfx),
            "w_netname=" + clean($wnet),
            "w_org_strict=" + clean($worg_strict),
            "w_descr=" + clean($wdescr),
            "w_cc=" + clean($wcc),
            "w_status=" + clean($wstatus),
            "w_mnt=" + clean($wmnt),
            "w_date=" + (clean($wdt) | if length >= 10 then .[0:10] elif length >= 7 then .[0:7] else . end),
            "w_geofeed=" + $wgf,
            "irr_descr=" + $irr_descr,
            "auth_lease_matched=" + (if $lease != null then "true" else "" end),
            "auth_lease_name=" + (if $lease != null then $lease.l else "" end),
            "auth_lease_mnt=" + (if $lease != null then $lease.m else "" end),
            "auth_lease_pfx=" + (if $lease != null then $lease.p else "" end)
        ' <"$sub_dir/whois_raw" >"$sub_dir/whois" 2>/dev/null || true
    fi

    # 5. Format BGP Routing History with merged RIPE AS-Names + DNS RIR TXT + RDAP fallback
    local ripe_names_json="{}" cymru_names_json="{}" rdap_cur_org="" names_json="{}"
    if [[ -s "$sub_dir/asnames_raw" ]]; then
        ripe_names_json=$(jq -c '.data.names // {}' <"$sub_dir/asnames_raw" 2>/dev/null || echo "{}")
    fi
    if [[ -s "$sub_dir/cymru_raw" ]]; then
        cymru_names_json=$(jq -Rn '
            [ inputs
              | gsub("^\"|\"$"; "")
              | split("|")
              | select(length >= 5)
              | (.[0] | gsub("[[:space:]]+"; "")) as $k
              | (.[4] | sub("^[[:space:]]+"; "") | sub("[[:space:]]+$"; "") | sub(",[[:space:]]*[A-Z]{2}$"; "")) as $v
              | select(($k | test("^[0-9]+$")) and $v != "")
              | { ($k): $v }
            ] | add // {}
        ' <"$sub_dir/cymru_raw" 2>/dev/null || echo "{}")
    fi
    if [[ -f "$sub_dir/rdap_as" ]]; then
        rdap_cur_org=$(sed -n 's/^rdap_as_org=//p' "$sub_dir/rdap_as" | head -n 1)
    fi
    names_json=$(jq -cn \
        --argjson r "$ripe_names_json" \
        --argjson c "$cymru_names_json" \
        --arg ca "$cur_asn" \
        --arg ro "$rdap_cur_org" '
        (($r | keys) + ($c | keys) + (if $ca != "" and $ro != "" then [$ca] else [] end) | unique) as $ks |
        reduce $ks[] as $k ({};
            ($r[$k] // "") as $rv |
            ($c[$k] // "") as $cv |
            . + { ($k): (
                if ($cv != "" and ($cv | contains(" - ")) and (($rv | contains(" - ")) | not)) then $cv
                elif $rv != "" then $rv
                elif $cv != "" then $cv
                elif ($k == $ca and $ro != "") then $ro
                else "" end
            ) }
        )
    ' 2>/dev/null || echo "$ripe_names_json")

    local cur_ym
    cur_ym=$(date -u +%Y-%m)
    jq -r --argjson names "$names_json" --arg ca "$cur_asn" --arg cym "$cur_ym" '
        def ym(s):
            if (s | length) >= 7 then
                ((s[0:4] | tonumber? // 0) * 12 + (s[5:7] | tonumber? // 0))
            else 0 end;
        def full_clean(raw):
            if raw == null or raw == "" then ""
            else
                (raw | index(" - ")) as $idx |
                (if $idx != null then raw[($idx + 3):]
                 else (raw
                       | sub("^([A-Za-z0-9]+(-[A-Za-z0-9]+)+|AS[A-Za-z0-9_-]+)[[:space:]]+"; "")
                       | (if test("^[A-Z0-9_]{8,}[[:space:]]+[A-Z][a-z]") then sub("^[A-Z0-9_]{8,}[[:space:]]+"; "") else . end))
                 end)
            end
            | sub("^[[:space:]]+"; "") | sub("[[:space:]]+$"; "")
            | (if test("^([A-Za-z0-9&]+),[[:space:]]+\\1\\b") then sub("^[A-Za-z0-9&]+,[[:space:]]+"; "") else . end);
        def trim_words(s; max_l):
            if (s | length) <= max_l then s
            else
                (s | sub(",?[[:space:]]+(?i:Services|Solutions|Communications|Communication|Telecommunications|Telecom|Internet|Holdings|Holding|Network|Networks|Technology|Technologies|Systems)$"; "") | sub("[[:space:]]+$"; "")) as $s1 |
                if ($s1 != s and ($s1 | length) >= 3) then trim_words($s1; max_l)
                elif (s | length) > max_l then (s[0:(max_l - 1)] | sub("[[:space:]]+$"; "")) + ".."
                else s end
            end;
        def short_clean(raw; max_l):
            full_clean(raw)
            | (if test("^.+[[:space:]]+(?i:trading as|d/b/a|dba)[[:space:]]+.+$") then sub("^.+?[[:space:]]+(?i:trading as|d/b/a|dba)[[:space:]]+"; "") else . end)
            | sub(",?[[:space:]]+(?i:LLC|Ltd|Limited|Inc|Incorporated|Corp|Corporation|GmbH|AG|A/S|AB|Oy|S\\.A\\.|S\\.r\\.l\\.|SAS|B\\.V\\.|Pte|Pty|Co|PLC)\\.?$"; "")
            | sub(",?[[:space:]]+(?i:LLC|Ltd|Limited|Inc|Corp|Co)\\.?$"; "")
            | sub("[[:space:]]+$"; "")
            | trim_words(.; max_l);
        def fmt_span(s; e):
            (s | sub("-"; ".")) as $s2 |
            if (ym($cym) - ym(e)) <= 0 then ($s2 + "~__NOW__")
            elif s == e then $s2
            else ($s2 + "~" + (e | sub("-"; ".")))
            end;
        def span_disp_w(sp):
            if (sp | endswith("__NOW__")) then ((sp | sub("__NOW__"; "xxxx")) | length)
            else (sp | length) end;
        (if $ca != "" and ($names[$ca] // "") != "" then "ripe_as_org=" + full_clean($names[$ca]) else empty end),
        (if length > 0 then
            "bgp_hops_data=" + (
                map(
                    fmt_span(.start; .end) as $sp |
                    (("AS" + .asn) | length) as $aw |
                    (39 - $aw - span_disp_w($sp)) as $mxl |
                    (if $mxl < 10 then 10 elif $mxl > 18 then 18 else $mxl end) as $cap |
                    short_clean($names[.asn] // ""; $cap) as $oname |
                    (.pfx // "") + "|" +
                    "AS" + .asn +
                    (if $oname != "" then " [" + $oname + "]" else "" end) +
                    " (" + $sp + ")"
                ) | join(";")
            )
         else empty end)
    ' <<<"$raw_hops" >"$sub_dir/bgp" 2>/dev/null || true

    local gf_url="" gf_tuple="" gf_re='^https://[A-Za-z0-9._~:/?#@!$&()*+,;=%-]+$'
    [[ -f "$sub_dir/whois" ]] && gf_url=$(sed -n 's/^w_geofeed=//p' "$sub_dir/whois" | head -n 1)
    if [[ "$gf_url" =~ $gf_re ]]; then
        local gf_csv
        gf_csv=$(curl_aux -fsSL --max-time 3 -r 0-262143 "$gf_url" 2>/dev/null || true)
        if [[ -n "$gf_csv" ]] && declare -F resolve_rfc8805_geofeed_entry >/dev/null 2>&1; then
            gf_tuple=$(resolve_rfc8805_geofeed_entry "$ip" <<<"$gf_csv" || true)
        fi
    fi

    {
        echo "auth_asn=$cur_asn"
        echo "bgp_pfx=$bgp_pfx"
        echo "rir=$final_rir"
        echo "rir_pfx=$final_rir_pfx"
        echo "rir_date=$final_rir_date"
        echo "rir_cc=$rir_cc"
        echo "bgp_anycast=$(cat "$sub_dir/bgp_anycast" 2>/dev/null || echo 0)"
        [[ -n "$gf_tuple" ]] && echo "gf_tuple=$gf_tuple"
        [[ -f "$sub_dir/rdap_as" ]] && cat "$sub_dir/rdap_as"
        [[ -f "$sub_dir/rdap_ip" ]] && cat "$sub_dir/rdap_ip"
        [[ -f "$sub_dir/whois" ]] && cat "$sub_dir/whois"
        [[ -f "$sub_dir/bgp" ]] && cat "$sub_dir/bgp"
    } >"$out"
    rm -rf "$sub_dir"
}

probe_db_iplark_ptr() {
    local ip="$1" out="$2"
    local resp ptr
    resp=$(curl_aux -fsS --max-time 5 "https://iplark.com/ipapi/public/ptr?ip=${ip}")
    if [[ -n "$resp" ]] && jq -e . >/dev/null 2>&1 <<<"$resp"; then
        ptr=$(jq -r '.rdns // empty' <<<"$resp")
        [[ -n "$ptr" && "$ptr" != "null" && "$ptr" != "$ip" ]] && echo "ptr=$ptr" >"$out"
    fi
}

probe_db_ipregistry() {
    local stack="$1" ip="$2" out="$3"
    local key="sb69ksjcajfs4c"
    local html
    html=$(curl_aux -fsSL --max-time 5 -A "$UA_CHROME" "https://ipregistry.co")
    if [[ "$html" =~ apiKey=\"([a-zA-Z0-9]+)\" ]]; then
        key="${BASH_REMATCH[1]}"
    fi
    local resp
    resp=$(curl_s "$stack" "https://api.ipregistry.co/${ip}?hostname=true&key=${key}" \
        -fsS --compressed --max-time 8 -A "$UA_CHROME" \
        -H "Origin: https://ipregistry.co" -H "Referer: https://ipregistry.co/" 2>/dev/null || true)
    if [[ -z "$resp" ]]; then
        resp=$(curl_aux -fsS --compressed --max-time 8 -A "$UA_CHROME" \
            -H "Origin: https://ipregistry.co" -H "Referer: https://ipregistry.co/" \
            "https://api.ipregistry.co/${ip}?hostname=true&key=${key}")
    fi
    if [[ -z "$resp" ]] || ! jq -e '.ip' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        "utype=" + (.connection.type // ""),
        "ctype=" + (.company.type // ""),
        "cc=" + (.location.country.code // ""),
        "region=" + s(.location.region.name),
        "city=" + s(.location.city),
        "post=" + s(.location.postal),
        "lat=" + b(.location.latitude),
        "lon=" + b(.location.longitude),
        "tz=" + s(.time_zone.id),
        "ptr=" + (.hostname // ""),
        "proxy=" + b(.security.is_proxy or .security.is_residential_proxy),
        "tor=" + b(.security.is_tor or .security.is_tor_exit),
        "vpn=" + b(.security.is_vpn),
        "srv=" + b(.security.is_cloud_provider),
        "abuse=" + b(.security.is_abuser or .security.is_attacker or .security.is_threat)
    ' <<<"$resp" >"$out"
}

probe_db_scamalytics() {
    local stack="$1" ip="$2" out="$3"
    local html
    html=$(curl_aux -fsSL --max-time 8 -A "$UA_CHROME" "https://scamalytics.com/ip/${ip}")
    if [[ -z "$html" ]]; then
        html=$(curl_s "$stack" "https://scamalytics.com/ip/${ip}" -fsSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    fi
    if [[ -n "$html" && "$html" == *"Fraud Score"* ]]; then
        local score cc vpn tor srv pub_px web_px bot ext_bl proxy="false"
        score=$(printf '%s' "$html" | grep -oE '"score"[[:space:]]*:[[:space:]]*"[0-9]+"' | head -n 1 | grep -oE '[0-9]+')
        [[ -z "$score" ]] && score=$(printf '%s' "$html" | grep -oE 'Fraud Score:[[:space:]]*[0-9]+' | head -n 1 | grep -oE '[0-9]+')
        cc=$(printf '%s' "$html" | awk '/<th>Country Code<\/th>/{getline; gsub(/<[^>]+>|[[:space:]]/, ""); print; exit}')

        extract_scam_row() {
            local label="$1"
            local val
            val=$(printf '%s' "$html" | awk -v lbl="$label" '$0 ~ "<th>"lbl"</th>" {getline; if ($0 ~ />Yes</) print "true"; else if ($0 ~ />No</) print "false"; exit}')
            printf '%s' "$val"
        }
        vpn=$(extract_scam_row "Anonymizing VPN")
        tor=$(extract_scam_row "Tor Exit Node")
        srv=$(extract_scam_row "Server")
        pub_px=$(extract_scam_row "Public Proxy")
        web_px=$(extract_scam_row "Web Proxy")
        bot=$(extract_scam_row "Search Engine Robot")
        if [[ "$pub_px" == "true" || "$web_px" == "true" ]]; then
            proxy="true"
        elif [[ "$pub_px" == "false" && "$web_px" == "false" ]]; then
            proxy="false"
        else
            proxy=""
        fi
        ext_bl=""
        if [[ "$html" =~ \"is_blacklisted_external\"[[:space:]]*:[[:space:]]*(true|false) ]]; then
            ext_bl="${BASH_REMATCH[1]}"
        fi
        cat <<EOF >"$out"
score=$score
cc=$cc
proxy=$proxy
tor=$tor
vpn=$vpn
srv=$srv
abuse=$ext_bl
bot=$bot
EOF
        return 0
    fi
}

probe_db_ipinfo() {
    local stack="$1" ip="$2" out="$3"
    local resp
    resp=$(curl_s "$stack" "https://ipinfo.io/widget/demo/${ip}" -fsS --max-time 6 \
        -A "$UA_CHROME" -H "Referer: https://ipinfo.io/" 2>/dev/null || true)
    if [[ -z "$resp" ]] || ! jq -e '.data.ip' >/dev/null 2>&1 <<<"$resp"; then
        resp=$(curl_aux -fsS --max-time 6 -A "$UA_CHROME" -H "Referer: https://ipinfo.io/" \
            "https://ipinfo.io/widget/demo/${ip}")
    fi
    if [[ -z "$resp" ]] || ! jq -e '.data.ip' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        .data as $d |
        (($d.loc // "") | split(",")) as $ll |
        ($d.asn.type // "") as $at |
        ($d.company.type // $at) as $ct |
        "cc=" + ($d.country // ""),
        "region=" + s($d.region),
        "city=" + s($d.city),
        "post=" + s($d.postal),
        "lat=" + (if ($ll|length) >= 2 then ($ll[0]|gsub("[[:space:]]";"")) else "" end),
        "lon=" + (if ($ll|length) >= 2 then ($ll[1]|gsub("[[:space:]]";"")) else "" end),
        "tz=" + s($d.timezone),
        "ctype=" + $ct,
        "utype=" + (
            if $d.privacy.tor == true then "tor"
            elif $d.privacy.vpn == true then "vpn"
            elif ($d.privacy.proxy == true or $d.privacy.relay == true) then "proxy"
            elif $d.privacy.hosting == true then "hosting"
            else $at end
        ),
        "proxy=" + b(($d.privacy.proxy == true) or ($d.privacy.relay == true)),
        "tor=" + b($d.privacy.tor),
        "vpn=" + b($d.privacy.vpn),
        "srv=" + b($d.privacy.hosting)
    ' <<<"$resp" >"$out"
}

probe_db_ipwhois() {
    local stack="$1" ip="$2" out="$3"
    local raw decoded
    raw=$(curl_aux -fsSL --max-time 8 -A "$UA_CHROME" \
        -H "Referer: https://ipwhois.io/" \
        -H "Sec-Fetch-Dest: empty" -H "Sec-Fetch-Mode: cors" -H "Sec-Fetch-Site: same-origin" \
        "https://ipwhois.io/documentation?do=live_demo&ip=${ip}&lang=en")
    [[ -z "$raw" ]] && return 0
    decoded=$(jq -r '.html // empty' <<<"$raw" 2>/dev/null | base64 -d 2>/dev/null | \
        sed -E 's/<\/?span[^>]*>//g; s/<[^>]+>[^<]*<\/[^>]+>//g; s/^([[:space:]]*)([a-z_]+)[[:space:]]*\{/\1"\2": {/g' || true)
    if [[ -z "$decoded" ]] || ! jq -e '.success' >/dev/null 2>&1 <<<"$decoded"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        "cc=" + (.country_code // ""),
        "region=" + s(.region),
        "city=" + s(.city),
        "post=" + s(.postal),
        "lat=" + b(.latitude),
        "lon=" + b(.longitude),
        "tz=" + (if (.timezone | type) == "object" then s(.timezone.id) else s(.timezone) end),
        "proxy=" + b(.security.proxy),
        "tor=" + b(.security.tor),
        "vpn=" + b(.security.vpn),
        "srv=" + b(.security.hosting)
    ' <<<"$decoded" >"$out"
}

probe_db_ipquery() {
    local ip="$1" out="$2"
    local resp
    resp=$(curl_aux -fsS --max-time 8 "https://api.ipquery.io/${ip}")
    if [[ -z "$resp" ]] || ! jq -e '.ip' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        "cc=" + (.location.country_code // ""),
        "region=" + s(.location.state),
        "city=" + s(.location.city),
        "post=" + s(.location.zipcode),
        "lat=" + b(.location.latitude),
        "lon=" + b(.location.longitude),
        "tz=" + s(.location.timezone),
        "score=" + b(.risk.risk_score),
        "proxy=" + b(.risk.is_proxy),
        "tor=" + b(.risk.is_tor),
        "vpn=" + b(.risk.is_vpn),
        "srv=" + b(.risk.is_datacenter),
        "mobile=" + b(.risk.is_mobile),
        "ctype=" + (if .risk.is_datacenter == true then "hosting" elif .risk.is_mobile == true then "mobile" else "isp" end)
    ' <<<"$resp" >"$out"
}

probe_db_ipapi_com() {
    local ip="$1" out="$2"
    local resp
    resp=$(curl_aux -fsS --max-time 6 "http://ip-api.com/json/${ip}?fields=66846719")
    if [[ -z "$resp" ]] || ! jq -e '.status == "success"' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        "cc=" + (.countryCode // ""),
        "region=" + s(.regionName),
        "city=" + s(.city),
        "post=" + s(.zip),
        "lat=" + b(.lat),
        "lon=" + b(.lon),
        "tz=" + s(.timezone),
        "ptr=" + (.reverse // ""),
        "proxy=" + b(.proxy),
        "srv=" + b(.hosting),
        "mobile=" + b(.mobile),
        "utype=" + (if .hosting == true then "hosting" elif .mobile == true then "mobile" else "isp" end)
    ' <<<"$resp" >"$out"
}

# ==============================================================================
# Stage 2: Global Streaming, Social & AI Unlock Probes (Parallel)
# Output format per probe file: status|region|method|extra
# ==============================================================================

write_media_res() {
    local out="$1" st="$2" reg="${3:-}" mth="${4:-}" ext="${5:-}"
    printf "%s|%s|%s|%s\n" "$st" "$reg" "$mth" "$ext" >"$out"
}

probe_media_tiktok() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "tiktok.com")
    local body reg
    body=$(curl_s "$stack" "https://www.tiktok.com/" -fsSL --max-time 10 -A "$UA_CHROME" 2>/dev/null || true)
    [[ "$body" == *"Please wait..."* || -z "$body" ]] && \
        body=$(curl_s "$stack" "https://www.tiktok.com/explore" -fsSL --max-time 10 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    reg=$(printf '%s' "$body" | grep -oE '"region":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4)
    if [[ -n "$reg" ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
        return
    fi
    body=$(curl_s "$stack" "https://www.tiktok.com/" -fsSL --compressed --max-time 10 -A "$UA_CHROME" \
        -H "Accept-Language: en" 2>/dev/null || true)
    reg=$(printf '%s' "$body" | grep -oE '"region":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4)
    if [[ -n "$reg" ]]; then
        write_media_res "$out" "idc" "$reg" "$mth"
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_media_disney() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "disneyplus.com")
    local auth="Bearer ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84"
    local dev_resp assertion
    dev_resp=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/devices" -fsS --max-time 10 \
        -A "$UA_CHROME" -X POST -H "authorization: $auth" \
        -H "content-type: application/json; charset=UTF-8" \
        -d '{"deviceFamily":"browser","applicationRuntime":"chrome","deviceProfile":"windows","attributes":{}}' 2>/dev/null || true)
    if [[ -z "$dev_resp" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$dev_resp" == *"403 ERROR"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    assertion=$(jq -r '.assertion // empty' <<<"$dev_resp" 2>/dev/null || true)
    if [[ -z "$assertion" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local tok_body="grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Atoken-exchange&latitude=0&longitude=0&platform=browser&subject_token=${assertion}&subject_token_type=urn%3Abamtech%3Aparams%3Aoauth%3Atoken-type%3Adevice"
    local tok_resp
    tok_resp=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/token" -sS --max-time 10 \
        -A "$UA_CHROME" -X POST -H "authorization: $auth" -d "$tok_body" 2>/dev/null || true)
    if [[ "$tok_resp" == *"forbidden-location"* || "$tok_resp" == *"403 ERROR"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local refresh_tok
    refresh_tok=$(jq -r '.refresh_token // empty' <<<"$tok_resp" 2>/dev/null || true)
    if [[ -z "$refresh_tok" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local gql_payload
    gql_payload=$(printf '{"query":"mutation refreshToken($input: RefreshTokenInput!) { refreshToken(refreshToken: $input) { activeSession { sessionId } } }","variables":{"input":{"refreshToken":"%s"}}}' "$refresh_tok")
    local gql_resp
    gql_resp=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/graph/v1/device/graphql" -sSL --max-time 10 \
        -A "$UA_CHROME" -X POST \
        -H "authorization: ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/json" \
        -d "$gql_payload" 2>/dev/null || true)
    local reg sup
    reg=$(jq -r '.extensions.sdk.session.location.countryCode // empty' <<<"$gql_resp" 2>/dev/null || true)
    sup=$(jq -r 'if .extensions.sdk.session.inSupportedLocation == null then "" else (.extensions.sdk.session.inSupportedLocation|tostring) end' <<<"$gql_resp" 2>/dev/null || true)
    local eff_url
    eff_url=$(curl_s "$stack" "https://www.disneyplus.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{url_effective}' 2>/dev/null || true)

    if [[ "$reg" == "JP" ]]; then
        write_media_res "$out" "yes" "JP" "$mth"
    elif [[ -n "$reg" && "$eff_url" == *"unavailable"* ]]; then
        write_media_res "$out" "no" "$reg" ""
    elif [[ -n "$reg" && "$sup" == "true" ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif [[ -n "$reg" && "$sup" == "false" ]]; then
        write_media_res "$out" "pending" "$reg" "$mth"
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_media_netflix() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.netflix.com")
    local r1 r2
    r1=$(curl_s "$stack" "https://www.netflix.com/title/81280792" -sL --max-time 10 -A "$UA_CHROME" -w "\n_URL_:%{url_effective}" 2>/dev/null || true)
    r2=$(curl_s "$stack" "https://www.netflix.com/title/70143836" -sL --max-time 10 -A "$UA_CHROME" -w "\n_URL_:%{url_effective}" 2>/dev/null || true)
    if [[ -z "$r1" && -z "$r2" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local reg
    reg=$(printf '%s' "$r2" | sed -n 's/.*"id":"\([A-Za-z-]*\)".*"countryName".*/\1/p' | head -n 1)
    [[ -z "$reg" ]] && reg=$(printf '%s' "$r1" | sed -n 's/.*"id":"\([A-Za-z-]*\)".*"countryName".*/\1/p' | head -n 1)
    if [[ -z "$reg" ]]; then
        reg=$(printf '%s\n%s' "$r1" "$r2" | sed -n 's|.*_URL_:https://www\.netflix\.com/\([a-z][a-z]\)\([-/].*\)\?$|\1|p' | head -n 1)
    fi
    reg="${reg^^}"
    [[ "$reg" == "TITLE" ]] && reg="US"

    local oh1=0 oh2=0
    [[ "$r1" == *"Oh no!"* || "$r1" == *"Not Available"* ]] && oh1=1
    [[ "$r2" == *"Oh no!"* || "$r2" == *"Not Available"* ]] && oh2=1

    if [[ $oh1 -eq 1 && $oh2 -eq 1 ]]; then
        if [[ "$r1" == *"nsExp"* || -n "$reg" ]]; then
            write_media_res "$out" "org" "${reg:-US}" "$mth"
        else
            write_media_res "$out" "no" "" ""
        fi
    elif [[ $oh1 -eq 0 || $oh2 -eq 0 ]]; then
        write_media_res "$out" "yes" "${reg:-US}" "$mth"
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_media_youtube() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.youtube.com")
    local body
    body=$(curl_s "$stack" "https://www.youtube.com/premium" -sSL --max-time 10 -A "$UA_CHROME" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -b "CONSENT=YES+cb.20220301-11-p0.en+FX+700" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi

    if [[ "$body" == *"www.google.cn"* ]]; then
        write_media_res "$out" "cn" "CN" ""
        return
    fi
    local reg
    reg=$(printf '%s' "$body" | grep -oE '"(INNERTUBE_CONTEXT_GL|contentRegion)":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4)
    if [[ "$body" == *"google.com/sorry"* || "$body" == *"g-recaptcha"* ]]; then
        write_media_res "$out" "captcha" "$reg" ""
    elif [[ "$body" == *"Premium is not available in your country"* ]]; then
        write_media_res "$out" "noprem" "$reg" ""
    elif [[ "$body" == *"ad-free"* || "$body" == *"YouTube Premium"* ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# Pure classifier for Amazon Prime Video storefront HTTP response (returns: status|region|method|detail)
# Handles DVWebNode/Fogg ATVServiceRestricted roadblocks (/servicerestricted), legacy isServiceRestricted,
# sanctioned/suspended territories, Amazon bot CAPTCHA / AWS WAF challenges, CloudFront 5xx, and off-site redirects.
classify_amazon_pv_response() {
    local stack="$1" mth="$2" code="${3:-000}" eff_url="$4" hdr_f="$5" body_f="$6"

    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && printf 'noipv6|||http_000\n' || printf 'bad|||http_000\n'
        return 0
    fi

    local last_hdr="" waf_act=""
    if [[ -n "$hdr_f" && -f "$hdr_f" ]]; then
        last_hdr=$(extract_last_http_headers "$hdr_f")
        if [[ -n "$last_hdr" ]]; then
            waf_act=$(LC_ALL=C awk 'tolower($1)=="x-amzn-waf-action:" { sub(/^[^:]+:[ \t]*/, "", $0); print tolower($0); exit }' <<<"$last_hdr")
        fi
    fi

    # Guard against captive portals / transparent MITM redirects leaving Prime Video & Amazon domains
    if [[ -n "$eff_url" ]]; then
        local eff_lc="${eff_url,,}"
        if ! [[ "$eff_lc" =~ ^https?://([^/?#]+\.)?(primevideo\.com|amazon\.[a-z.]+)([/:?#]|$) ]]; then
            printf 'bad|||offsite_redirect\n'
            return 0
        fi
    fi

    # Extract territory from RequestContext (present on both storefront and ATVServiceRestricted pages)
    local reg=""
    if [[ -n "$body_f" && -s "$body_f" ]]; then
        reg=$(LC_ALL=C grep -oE '\\?"currentTerritory\\?"[[:space:]]*:[[:space:]]*\\?"[A-Za-z]{2}\\?"' "$body_f" 2>/dev/null \
            | head -n 1 | grep -oE '[A-Za-z]{2}\\?"$' | tr -d '\\"' || true)
        reg="${reg^^}"
        [[ "$reg" == "UK" ]] && reg="GB"
        [[ "$reg" =~ ^(XX|ZZ|EU|AP)$ ]] && reg=""
    fi

    # 1. Amazon automated-access CAPTCHA / AWS WAF JS or CAPTCHA challenge
    if [[ "$waf_act" == *"captcha"* || "$waf_act" == *"challenge"* || "$code" == "202" || "$code" == "429" ]] || \
       { [[ -n "$body_f" && -s "$body_f" ]] && LC_ALL=C grep -qiE 'api-services-support@amazon\.com|/errors/validateCaptcha|opfcaptcha\.amazon\.com|awsWafCookieDomainList|gokuProps' "$body_f" 2>/dev/null; }; then
        printf 'captcha|%s||amazon_waf\n' "$reg"
        return 0
    fi

    # 2. Explicit AWS WAF / HTTP geo or IP hard block
    if [[ "$waf_act" == *"block"* || "$code" == "403" || "$code" == "451" ]]; then
        if [[ "$reg" == "CN" ]]; then
            printf 'cn|CN||http_%s\n' "$code"
        else
            printf 'no|%s||http_%s\n' "$reg" "$code"
        fi
        return 0
    fi

    # 3. Service-restricted roadblock:
    #    - Followed URL path segment /servicerestricted (e.g. /servicerestricted or /region/eu/ServiceRestricted)
    #    - Modern DVWebNode/Fogg pageType ATVServiceRestricted / route service-restricted-roadblock
    #    - Legacy "isServiceRestricted": true
    local is_restricted=0
    if [[ -n "$eff_url" ]]; then
        local url_no_q="${eff_url%%\?*}"
        url_no_q="${url_no_q%%#*}"
        local path_only="${url_no_q#*://}"
        if [[ "$path_only" == */* ]]; then
            path_only="/${path_only#*/}"
        else
            path_only="/"
        fi
        if [[ "${path_only,,}" =~ (^|/)servicerestricted(/|$) ]] && [[ "$code" =~ ^2[0-9]{2}$ ]]; then
            is_restricted=1
        fi
    fi
    if ((is_restricted == 0)) && [[ -n "$body_f" && -s "$body_f" ]]; then
        if LC_ALL=C grep -qE "pageType['\"\\\\[:space:]:]+ATVServiceRestricted|\"name\"[[:space:]]*:[[:space:]]*\"service-restricted-roadblock\"|\"path\"[[:space:]]*:[[:space:]]*\"(/hp/video)?/servicerestricted\"|\\\\?\"isServiceRestricted\\\\?\"[[:space:]]*:[[:space:]]*true([^A-Za-z0-9_]|$)" "$body_f" 2>/dev/null; then
            is_restricted=1
        fi
    fi
    if ((is_restricted == 1)); then
        if [[ "$reg" == "CN" ]]; then
            printf 'cn|CN||service_restricted\n'
        else
            printf 'no|%s||service_restricted\n' "$reg"
        fi
        return 0
    fi

    # 4. Transient upstream / CloudFront 5xx or non-200 errors (e.g. 503 Website Temporarily Unavailable)
    if [[ "$code" != "200" || ! -s "$body_f" ]]; then
        printf 'bad|%s||http_%s\n' "$reg" "$code"
        return 0
    fi

    # 5. Embargoed / officially suspended Prime Video territories guard
    case "$reg" in
        CN)
            printf 'cn|CN||restricted_territory\n'
            return 0 ;;
        CU|IR|KP|SY|RU|BY)
            printf 'no|%s||restricted_territory\n' "$reg"
            return 0 ;;
    esac

    if [[ -n "$reg" ]]; then
        printf 'yes|%s|%s|http_200\n' "$reg" "$mth"
        return 0
    fi

    if LC_ALL=C grep -qiE 'Website Temporarily Unavailable|Service Unavailable' "$body_f" 2>/dev/null; then
        printf 'bad|||pv_unavailable\n'
    elif LC_ALL=C grep -qiE 'dv-web-global-store-data|DVWebNode|primevideo' "$body_f" 2>/dev/null; then
        printf 'no|||missing_territory\n'
    else
        printf 'bad|||unrecognized_200\n'
    fi
}

probe_media_amazon() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.primevideo.com")" ]]; then
        write_media_res "$out" "noipv6" "" "" "no_aaaa"
        return 0
    fi
    local mth
    mth=$(check_dns_unlock_method "www.primevideo.com")

    local hdr_f="${out}.h" body_f="${out}.b"
    local meta="" code="" eff_url="" rc=0
    for _ in 1 2; do
        rm -f "$hdr_f" "$body_f"
        rc=0
        meta=$(curl_s "$stack" "https://www.primevideo.com/" \
            -sSL --compressed -o "$body_f" -D "$hdr_f" --max-time 10 -A "$UA_CHROME" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -H "Sec-CH-UA: $SEC_CH_UA" \
            -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
            -H "Sec-CH-UA-Mobile: ?0" \
            -H "Sec-CH-UA-Platform: \"Windows\"" \
            -H "Upgrade-Insecure-Requests: 1" \
            -H "Sec-Fetch-Dest: document" \
            -H "Sec-Fetch-Mode: navigate" \
            -H "Sec-Fetch-Site: none" \
            -H "Sec-Fetch-User: ?1" \
            -w "%{http_code}|%{url_effective}" 2>/dev/null) || rc=$?
        code="${meta%%|*}"
        eff_url=""
        [[ "$meta" == *"|"* ]] && eff_url="${meta#*|}"
        if [[ -n "$code" && "$code" != "000" && ! "$code" =~ ^5[0-9]{2}$ ]]; then
            break
        fi
        if [[ -s "$body_f" ]] && LC_ALL=C grep -qiE 'api-services-support@amazon\.com|/errors/validateCaptcha|opfcaptcha\.amazon\.com' "$body_f" 2>/dev/null; then
            break
        fi
        [[ "$stack" == "6" && $rc -eq 6 ]] && break
    done

    local st="" reg="" out_mth="" det=""
    if [[ ( -z "$code" || "$code" == "000" ) && "$stack" == "6" && $rc -eq 6 ]]; then
        st="noipv6"; reg=""; out_mth=""; det="no_aaaa"
    else
        IFS='|' read -r st reg out_mth det <<<"$(classify_amazon_pv_response "$stack" "$mth" "$code" "$eff_url" "$hdr_f" "$body_f")"
    fi
    rm -f "$hdr_f" "$body_f"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$det"
}

probe_media_spotify() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.spotify.com")
    local res code eff_url
    res=$(curl_s "$stack" "https://www.spotify.com/signup" -sL -o /dev/null --max-time 10 -A "$UA_CHROME" \
        -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"
    eff_url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$eff_url" == *"why-not-available"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local reg=""
    if [[ "$eff_url" =~ spotify\.com/([a-z]{2})(-[a-z]{2,4})?/signup ]]; then
        reg="${BASH_REMATCH[1]^^}"
        [[ "$reg" == "UK" ]] && reg="GB"
        [[ "$reg" == "IN" && "$eff_url" == *"/int/"* ]] && reg=""
    fi
    if [[ "$eff_url" == *"/int/signup"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "${reg:-US}" "$mth"
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_media_reddit() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.reddit.com")
    local -a extra_res=()
    if [[ "$stack" == "6" && -z "$RAW_PROXY" ]] && command -v dig >/dev/null 2>&1; then
        local v6_ip
        v6_ip=$(dig +short +time=2 AAAA reddit.com 2>/dev/null | grep ':' | head -n 1)
        [[ -z "$v6_ip" ]] && v6_ip=$(dig +short +time=2 AAAA dualstack.reddit.map.fastly.net 2>/dev/null | grep ':' | head -n 1)
        if [[ -n "$v6_ip" ]]; then
            extra_res=(--resolve "www.reddit.com:443:[${v6_ip}]")
        fi
    fi

    # Use TLS 1.3 + HTTP/2 matching Chrome 159 JA4 fingerprint so Fastly does not false-flag clean IPs
    local home_c chat_resp chat_c html reg=""
    home_c=$(curl_s "$stack" "https://www.reddit.com/" -sSL -o /dev/null --http2 --tlsv1.3 --max-time 8 \
        "${extra_res[@]}" -A "$UA_CHROME" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none" -H "Sec-Fetch-User: ?1" \
        -w '%{http_code}' 2>/dev/null || true)
    if [[ -z "$home_c" || "$home_c" == "000" ]]; then
        home_c=$(curl_s "$stack" "https://www.reddit.com/" -sSL -o /dev/null --max-time 8 \
            "${extra_res[@]}" -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null || true)
    fi

    chat_resp=$(curl_s "$stack" "https://www.reddit.com/svc/shreddit/reddit-chat" -sSL --http2 --tlsv1.3 --compressed --max-time 8 \
        "${extra_res[@]}" -A "$UA_CHROME" \
        -H "Accept: */*" -H "Accept-Language: en-US,en;q=0.9" \
        -H "Referer: https://www.reddit.com/" -H "Origin: https://www.reddit.com" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: empty" -H "Sec-Fetch-Mode: cors" -H "Sec-Fetch-Site: same-origin" \
        -w "\n%{http_code}" 2>/dev/null || true)
    chat_c=$(printf '%s' "$chat_resp" | tail -n 1 | tr -d '\r')
    if [[ -z "$chat_c" || "$chat_c" == "000" ]]; then
        chat_resp=$(curl_s "$stack" "https://www.reddit.com/svc/shreddit/reddit-chat" -sSL --compressed --max-time 8 \
            "${extra_res[@]}" -A "$UA_CHROME" -H "Referer: https://www.reddit.com/" -w "\n%{http_code}" 2>/dev/null || true)
        chat_c=$(printf '%s' "$chat_resp" | tail -n 1 | tr -d '\r')
    fi
    html=$(printf '%s' "$chat_resp" | sed '$d')
    reg=$(printf '%s' "$html" | grep -oE 'country="[A-Z]{2}"' | head -n 1 | cut -d'"' -f2)

    if [[ "$home_c" == "200" && "$chat_c" == "200" ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif [[ "$home_c" == "200" && "$chat_c" != "403" && "$chat_c" != "429" ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif [[ "$home_c" == "200" || "$chat_c" == "200" ]]; then
        write_media_res "$out" "limited" "$reg" "$mth"
    elif [[ "$home_c" == "403" || "$chat_c" == "403" || "$home_c" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$home_c" == "429" || "$chat_c" == "429" ]]; then
        write_media_res "$out" "limited" "$reg" "$mth"
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# ----------------------------- AI & Search Probes -----------------------------
probe_ai_chatgpt() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "chatgpt.com")
    local r1 r2 trace cc
    r1=$(curl_s "$stack" "https://api.openai.com/compliance/cookie_requirements" -sS --max-time 10 \
        -A "$UA_CHROME" -H "authorization: Bearer null" \
        -H "origin: https://platform.openai.com" -H "referer: https://platform.openai.com/" 2>/dev/null || true)
    r2=$(curl_s "$stack" "https://ios.chat.openai.com/" -sS --max-time 10 -A "$UA_CHROME" 2>/dev/null || true)
    trace=$(curl_s "$stack" "https://chatgpt.com/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1)

    if [[ -z "$r1" && -z "$r2" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi

    local blk_web=0 blk_app=0
    [[ "$r1" == *"unsupported_country"* || "$r1" == *"not available in your country"* ]] && blk_web=1
    [[ "$r2" == *"VPN"* || "$r2" == *"unsupported_country"* || "$r2" == *"disallowed_isp"* ]] && blk_app=1

    # Known OpenAI unsupported regions fallback if API returned empty
    case "$cc" in
        CN|HK|MO|RU|BY|IR|KP|SY|CU) blk_web=1; blk_app=1 ;;
    esac

    if [[ $blk_web -eq 0 && $blk_app -eq 0 ]]; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ $blk_web -eq 0 && $blk_app -eq 1 ]]; then
        write_media_res "$out" "web" "$cc" "$mth"
    elif [[ $blk_web -eq 1 && $blk_app -eq 0 ]]; then
        write_media_res "$out" "app" "$cc" "$mth"
    else
        [[ "$cc" == "CN" ]] && write_media_res "$out" "cn" "CN" "" || write_media_res "$out" "no" "$cc" ""
    fi
}

probe_ai_claude() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "claude.ai")
    local api_res api_code web_url trace cc
    api_res=$(curl_s "$stack" "https://api.anthropic.com/v1/messages" -sS --max-time 8 -A "$UA_CHROME" -w "\n%{http_code}" 2>/dev/null || true)
    api_code=$(printf '%s' "$api_res" | tail -n 1 | tr -d '\r')
    web_url=$(curl_s "$stack" "https://claude.ai/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{url_effective}' 2>/dev/null || true)
    trace=$(curl_s "$stack" "https://claude.ai/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1)

    if [[ -z "$api_code" || "$api_code" == "000" ]] && [[ -z "$cc" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$web_url" == *"app-unavailable-in-region"* || "$api_res" == *"forbidden"* && "$api_code" == "403" ]]; then
        [[ "$cc" == "CN" ]] && write_media_res "$out" "cn" "CN" "" || write_media_res "$out" "no" "$cc" ""
        return
    fi
    case "$cc" in
        CN) write_media_res "$out" "cn" "CN" ""; return ;;
        HK|MO|RU|BY|IR|KP|SY|CU) write_media_res "$out" "no" "$cc" ""; return ;;
    esac
    if [[ "$api_code" == "405" || "$api_code" == "401" || "$api_code" == "400" ]]; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ "$api_code" == "403" ]]; then
        write_media_res "$out" "no" "$cc" ""
    else
        write_media_res "$out" "bad" "$cc" ""
    fi
}

probe_ai_gemini() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "gemini.google.com")
    local consent_ck="CONSENT=YES+cb.20220301-11-p0.en+FX+700"
    local k4_f="${out}.k4" app_f="${out}.app"

    (
        curl_s "$stack" "https://gemini.google.com/_/BardChatUi/data/batchexecute?rpcids=K4WWud&hl=en" \
            -sS --max-time 10 -A "$UA_CHROME" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -b "$consent_ck" \
            --data-urlencode 'f.req=[[["K4WWud","[[0],[\"en-US\"]]",null,"generic"]]]' >"$k4_f" 2>/dev/null || true
    ) &
    (
        curl_s "$stack" "https://gemini.google.com/app?hl=en" \
            -sSL --max-time 10 -A "$UA_CHROME" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -b "$consent_ck" \
            -w "\n_CODE_:%{http_code}|_URL_:%{url_effective}" >"$app_f" 2>/dev/null || true
    ) &
    wait

    local raw="" app_raw="" kline="" loc_str="" cc="" a3="" app_meta="" app_code="" app_url=""
    [[ -f "$k4_f" ]] && raw=$(cat "$k4_f")
    [[ -f "$app_f" ]] && app_raw=$(cat "$app_f")
    rm -f "$k4_f" "$app_f"

    if [[ -n "$raw" ]]; then
        kline=$(printf '%s\n' "$raw" | grep '"K4WWud"' | head -n 1)
        if [[ -n "$kline" ]]; then
            loc_str=$(printf '%s' "$kline" | jq -r '.[] | select(.[0]=="wrb.fr" and .[1]=="K4WWud") | .[2] | fromjson | .[0][0] // empty' 2>/dev/null | head -n 1 || true)
            if [[ -z "$loc_str" ]]; then
                loc_str=$(printf '%s' "$kline" | sed -n 's/.*\[\[\\"\([^\\"]*\)\\",\\"SWML_DESCRIPTION.*/\1/p' | head -n 1)
            fi
        fi
    fi

    if [[ -n "$app_raw" ]]; then
        app_meta=$(printf '%s\n' "$app_raw" | grep '^_CODE_:' | tail -n 1 | tr -d '\r')
        if [[ "$app_meta" =~ ^_CODE_:([0-9]+)\|_URL_:(.*)$ ]]; then
            app_code="${BASH_REMATCH[1]}"
            app_url="${BASH_REMATCH[2]}"
        fi
        a3=$(printf '%s' "$app_raw" | grep -oE ',2,1,200,"[A-Z]{3}"' | head -n 1 | cut -d'"' -f2)
    fi

    local cc_loc="" cc_a3=""
    [[ -n "$loc_str" ]] && cc_loc=$(country_name_to_iso2 "$loc_str")
    [[ -n "$a3" ]] && cc_a3=$(iso3_to_iso2 "$a3")
    cc="${cc_loc:-$cc_a3}"

    if [[ -z "$loc_str" && -z "$cc" ]]; then
        local g_home g_foot
        g_home=$(curl_s "$stack" "https://www.google.com/?hl=en" -sSL --max-time 6 -A "$UA_CHROME" \
            -H "Accept-Language: en-US,en;q=0.9" -b "$consent_ck" 2>/dev/null || true)
        g_foot=$(printf '%s' "$g_home" | sed -n 's/.*class="[^"]*O3yKUb[^"]*"[^>]*>[[:space:]]*\([^<]*\)[[:space:]]*<.*/\1/p' | head -n 1)
        if [[ -n "$g_foot" ]]; then
            loc_str="$g_foot"
            cc=$(country_name_to_iso2 "$loc_str")
        fi
    fi

    loc_str=$(printf '%s' "$loc_str" | tr -d '\r\n' | tr '|' '/' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    if [[ -z "$loc_str" && -n "$cc" ]]; then
        loc_str=$(LANG_CODE="en" iso2_to_display_name "$cc")
    fi

    if [[ -z "$loc_str" && ( -z "$app_code" || "$app_code" == "000" ) ]]; then
        write_media_res "$out" "bad" "" "" ""
        return
    fi

    if [[ "$cc" == "CN" || "$app_url" == *"google.cn"* ]]; then
        write_media_res "$out" "cn" "CN" "" "$loc_str"
    elif [[ "$app_url" == *"google.com/sorry"* || "$raw" == *"google.com/sorry"* || "$app_code" == "429" ]]; then
        write_media_res "$out" "captcha" "$cc" "" "$loc_str"
    elif [[ "$app_url" == *"/faq"* || "$app_url" == *"unavailable"* || "$app_url" == *"support.google.com"* || "$app_code" == "403" || "$app_code" == "451" ]]; then
        write_media_res "$out" "no" "$cc" "" "$loc_str"
    else
        case "$cc" in
            MO|RU|BY|IR|KP|SY|CU)
                write_media_res "$out" "no" "$cc" "" "$loc_str" ;;
            *)
                if [[ -n "$loc_str" || "$app_code" == "200" ]]; then
                    write_media_res "$out" "yes" "$cc" "$mth" "$loc_str"
                else
                    write_media_res "$out" "bad" "$cc" "" "$loc_str"
                fi
                ;;
        esac
    fi
}

probe_ai_grok() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "grok.com")
    local api_code trace cc
    api_code=$(curl_s "$stack" "https://api.x.ai/v1/models" -sS -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null || true)
    trace=$(curl_s "$stack" "https://grok.com/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1)

    if [[ -z "$api_code" || "$api_code" == "000" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    case "$cc" in
        CN) write_media_res "$out" "cn" "CN" ""; return ;;
        RU|BY|IR|KP|SY|CU) write_media_res "$out" "no" "$cc" ""; return ;;
    esac
    if [[ "$api_code" == "401" || "$api_code" == "200" || "$api_code" == "400" ]]; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ "$api_code" == "403" ]]; then
        write_media_res "$out" "no" "$cc" ""
    else
        write_media_res "$out" "limited" "$cc" "$mth"
    fi
}

# Extract live persisted queryId for EctoLoggedOutSettingsMenuQuery from www.meta.ai RSC HTML
extract_meta_ai_settings_query_id() {
    local html="$1"
    local qid=""
    if [[ -n "$html" ]]; then
        qid=$(printf '%s' "$html" \
            | grep -oE 'queryId\\*":\\*"[0-9a-f]{32}.{0,260}EctoLoggedOutSettingsMenuQuery' \
            | head -n 1 | grep -oE '[0-9a-f]{32}' | head -n 1 || true)
    fi
    printf '%s' "$qid"
}

# Pure classifier for Meta AI unlock & Meta Geo probe (returns: st|reg|mth|ext)
# Prefers real-browser POST /api/graphql (viewer.tosRegion / extensions.cause=geo_restricted)
# over Twitterbot/1.0 homepage SSR, because crawler UAs bypass Meta's backend geo-restriction
# check and can report isAllowed:true + tosRegion:ROW even on CN-tagged / geo-blocked IPs.
classify_meta_ai_probe() {
    local stack="$1" mth="$2" ig_cc="$3" gql_code="$4" gql_body="$5" ai_code="$6" ai_body="$7"

    local gql_verdict="unknown" gql_tos_cc="" gql_cause="" gql_vtype="" gql_tos=""
    if [[ "$gql_code" == "429" ]]; then
        gql_verdict="limited"
    elif [[ "$gql_code" == "200" && -n "$gql_body" ]]; then
        local gql_parsed=""
        gql_parsed=$(jq -r '
            def clean(x): (x // "" | tostring | gsub("[|\r\n]"; ""));
            [
                clean((.errors // []) | map(.extensions.cause // .extensions.code // .code // "") | join(",")),
                clean(.data.viewer.__typename),
                clean(.data.viewer.tosRegion)
            ] | join("|")
        ' <<<"$gql_body" 2>/dev/null || true)
        IFS='|' read -r gql_cause gql_vtype gql_tos <<<"$gql_parsed"
        local gql_cause_lc="${gql_cause,,}" gql_body_lc="${gql_body,,}"
        if [[ "$gql_cause_lc" == *"geo_restricted"* || "$gql_cause_lc" == *"geo_blocked"* || \
              "$gql_cause_lc" == *"country_blocked"* || "$gql_cause_lc" == *"region_blocked"* || \
              "$gql_body_lc" == *'"cause":"geo_restricted"'* || "$gql_body_lc" == *'"cause": "geo_restricted"'* ]]; then
            gql_verdict="geo_blocked"
        elif [[ -n "$gql_vtype" && "$gql_tos" =~ ^[A-Z]{2,3}$ ]]; then
            gql_verdict="allowed"
            gql_tos_cc="$gql_tos"
            [[ "$gql_tos_cc" == "UK" ]] && gql_tos_cc="GB"
            [[ "$gql_tos_cc" == "EU" || "$gql_tos_cc" == "ROW" ]] && gql_tos_cc=""
        fi
    fi

    local ssr_allowed="" ssr_tos_cc="" ssr_geo_blocked=0
    if [[ -n "$ai_body" ]]; then
        ssr_allowed=$(printf '%s' "$ai_body" | grep -oE '\\?"isAllowed\\?":(true|false)' | head -n 1 | grep -oE '(true|false)' || true)
        ssr_tos_cc=$(printf '%s' "$ai_body" | grep -oE '\\?"isAllowed\\?":(true|false),\\?"blockReason\\?":[^,]+,\\?"tosRegion\\?":\\?"[A-Z]{2,3}\\?"' | head -n 1 | grep -oE '[A-Z]{2,3}\\?"$' | tr -d '\\"' || true)
        [[ "$ssr_tos_cc" == "UK" ]] && ssr_tos_cc="GB"
        [[ "$ssr_tos_cc" == "EU" || "$ssr_tos_cc" == "ROW" ]] && ssr_tos_cc=""
        if [[ "$ssr_allowed" == "false" || "$ai_body" == *"AbraGeoBlockedErrorRoot"* || "${ai_body,,}" == *"not yet available in your country"* ]]; then
            ssr_geo_blocked=1
        fi
    fi

    local tos_cc="${gql_tos_cc:-$ssr_tos_cc}"
    local meta_cc=""
    if [[ "$gql_verdict" == "allowed" ]]; then
        if [[ -n "$gql_tos_cc" ]]; then
            meta_cc="$gql_tos_cc"
        elif [[ -n "$ig_cc" ]]; then
            # Never stamp an unsupported/CN direct-IP Instagram country onto an unlocked Meta AI row
            # (e.g. DNS-unlocked www.meta.ai over a CN/sanctioned egress IP)
            case "$ig_cc" in
                CN|MO|RU|BY|IR|KP|SY|CU) meta_cc="" ;;
                *) meta_cc="$ig_cc" ;;
            esac
        else
            meta_cc="$ssr_tos_cc"
        fi
        printf 'yes|%s|%s|%s\n' "$meta_cc" "$mth" "$meta_cc"
        return 0
    fi

    meta_cc="${ig_cc:-$tos_cc}"

    if [[ "$gql_verdict" == "geo_blocked" ]]; then
        if [[ "$meta_cc" == "CN" ]]; then
            printf 'cn|CN||CN\n'
        else
            printf 'no|%s||%s\n' "$meta_cc" "$meta_cc"
        fi
        return 0
    fi

    if [[ "$gql_verdict" == "limited" ]]; then
        printf 'limited|%s||%s\n' "$meta_cc" "$meta_cc"
        return 0
    fi

    # Fallback when real-browser /api/graphql could not return a decisive verdict
    if [[ ( -z "$gql_code" || "$gql_code" == "000" ) && ( -z "$ai_code" || "$ai_code" == "000" ) ]]; then
        if [[ "$stack" == "6" && -z "$meta_cc" ]]; then
            printf 'noipv6|||\n'
        else
            printf 'bad|%s||%s\n' "$meta_cc" "$meta_cc"
        fi
        return 0
    fi

    if ((ssr_geo_blocked == 1)); then
        if [[ "$meta_cc" == "CN" ]]; then
            printf 'cn|CN||CN\n'
        else
            printf 'no|%s||%s\n' "$meta_cc" "$meta_cc"
        fi
        return 0
    fi

    # Never let crawler-UA SSR isAllowed:true override confirmed Meta GeoIP CN or sanctioned regions
    if [[ "$meta_cc" == "CN" ]]; then
        printf 'cn|CN||CN\n'
        return 0
    fi
    case "$meta_cc" in
        MO|RU|BY|IR|KP|SY|CU)
            printf 'no|%s||%s\n' "$meta_cc" "$meta_cc"
            return 0 ;;
    esac

    if [[ "$ssr_allowed" == "true" ]]; then
        [[ -n "$ssr_tos_cc" ]] && meta_cc="$ssr_tos_cc"
        printf 'yes|%s|%s|%s\n' "$meta_cc" "$mth" "$meta_cc"
    elif [[ "$ai_code" == "200" && ( "$ai_body" == *"KadabraRootContainer"* || "$ai_body" == *"AbraRoot"* ) ]]; then
        printf 'yes|%s|%s|%s\n' "$meta_cc" "$mth" "$meta_cc"
    elif [[ "$ai_code" == "403" || "$ai_code" == "451" || "$gql_code" == "403" || "$gql_code" == "451" ]]; then
        printf 'no|%s||%s\n' "$meta_cc" "$meta_cc"
    elif [[ "$ai_code" == "429" ]]; then
        printf 'limited|%s||%s\n' "$meta_cc" "$meta_cc"
    else
        printf 'bad|%s||%s\n' "$meta_cc" "$meta_cc"
    fi
}

probe_ai_meta() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.meta.ai")
    local default_qid="d5ff0463f8b75bb1fef52160099fcd8c"
    local gql_f="${out}.gql" ai_f="${out}.ai" ig_f="${out}.ig"

    _fetch_meta_ai_graphql() {
        local qid="$1" dst="$2"
        curl_s "$stack" "https://www.meta.ai/api/graphql" -sS --max-time 10 -A "$UA_CHROME" \
            -H "Content-Type: application/json" \
            -H "Accept: application/json" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -H "Origin: https://www.meta.ai" \
            -H "Referer: https://www.meta.ai/" \
            -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
            -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
            -H "Sec-Fetch-Dest: empty" -H "Sec-Fetch-Mode: cors" -H "Sec-Fetch-Site: same-origin" \
            -d "{\"doc_id\":\"${qid}\",\"variables\":{}}" \
            -w "\n%{http_code}" >"$dst" 2>/dev/null || true
    }

    (
        _fetch_meta_ai_graphql "$default_qid" "$gql_f"
    ) &
    (
        curl_s "$stack" "https://www.meta.ai/" -sSL --max-time 10 -A "Twitterbot/1.0" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -w "\n%{http_code}" >"$ai_f" 2>/dev/null || true
    ) &
    (
        curl_s "$stack" "https://www.instagram.com/" -sSL --max-time 10 -A "$UA_CHROME" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
            -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
            -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none" >"$ig_f" 2>/dev/null || true
    ) &
    wait

    local gql_resp="" resp="" ig_body="" gql_code="" gql_body="" code="" body="" ig_cc=""
    [[ -f "$gql_f" ]] && gql_resp=$(cat "$gql_f")
    [[ -f "$ai_f" ]] && resp=$(cat "$ai_f")
    [[ -f "$ig_f" ]] && ig_body=$(cat "$ig_f")
    rm -f "$gql_f" "$ai_f" "$ig_f"

    if [[ -n "$ig_body" ]]; then
        ig_cc=$(printf '%s' "$ig_body" | sed -n 's/.*"PolarisSiteData",\[\],{[^}]*"country_code":"\([A-Z]\{2\}\)".*/\1/p' | head -n 1)
    fi

    if [[ -n "$resp" ]]; then
        code=$(printf '%s' "$resp" | tail -n 1 | tr -d '\r')
        body=$(printf '%s' "$resp" | sed '$d')
    fi

    if [[ -n "$gql_resp" ]]; then
        gql_code=$(printf '%s' "$gql_resp" | tail -n 1 | tr -d '\r')
        gql_body=$(printf '%s' "$gql_resp" | sed '$d')
    fi

    # Self-heal if Meta ever rotates the persisted EctoLoggedOutSettingsMenuQuery doc_id
    if [[ "$gql_code" == "400" || ( "$gql_code" == "200" && "$gql_body" != *"LoggedOutViewerContext"* && "${gql_body,,}" != *"geo_restricted"* ) ]]; then
        local fresh_qid=""
        fresh_qid=$(extract_meta_ai_settings_query_id "$body")
        if [[ -n "$fresh_qid" && "$fresh_qid" != "$default_qid" ]]; then
            local retry_f="${out}.gql2"
            _fetch_meta_ai_graphql "$fresh_qid" "$retry_f"
            if [[ -f "$retry_f" ]]; then
                gql_resp=$(cat "$retry_f")
                rm -f "$retry_f"
                if [[ -n "$gql_resp" ]]; then
                    gql_code=$(printf '%s' "$gql_resp" | tail -n 1 | tr -d '\r')
                    gql_body=$(printf '%s' "$gql_resp" | sed '$d')
                fi
            fi
        fi
    fi

    local verdict="" st="" reg="" out_mth="" ext=""
    verdict=$(classify_meta_ai_probe "$stack" "$mth" "$ig_cc" "$gql_code" "$gql_body" "$code" "$body")
    IFS='|' read -r st reg out_mth ext <<<"$verdict"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$ext"
}

# ==============================================================================
# Stage 2B: Passive, Single-Shot Search & High-Sensitivity Web Access Probes
# Strictly passive HTTP status / official API checks (zero CAPTCHA/Turnstile interaction,
# zero repeated/advanced search queries that could degrade IP reputation).
# ==============================================================================

# Extract only the final HTTP response header block from curl -D output
# (strips intermediate HTTP proxy "200 Connection established" blocks and CRs)
extract_last_http_headers() {
    local hdr_file="$1"
    [[ -f "$hdr_file" ]] || return 0
    LC_ALL=C awk '
    /^HTTP\/[0-9.]+[ \t]+[0-9]+/ {
        gsub(/\r$/, "", $0)
        block = $0 "\n"
        next
    }
    {
        gsub(/\r$/, "", $0)
        block = block $0 "\n"
    }
    END { printf "%s", block }' "$hdr_file"
}

# Pure classifier for passive Google Search HTTP response (status|reg|detail)
# Avoids false positives from minified JS containing indexOf("/sorry/index") on 200 pages,
# and rejects unverified 301/302 redirects (e.g. consent.google.com, google.cn, captive portals).
classify_google_web_response() {
    local code="${1:-000}" hdr_f="$2" body_f="$3"
    local last_hdr="" loc_hdr="" sorry_hdr=0 reg=""
    last_hdr=$(extract_last_http_headers "$hdr_f")
    if [[ -n "$last_hdr" ]]; then
        loc_hdr=$(LC_ALL=C awk 'tolower($1)=="location:" { sub(/^[^:]+:[ \t]*/, "", $0); print; exit }' <<<"$last_hdr")
        grep -qiE '^x-sorry-redirect:' <<<"$last_hdr" && sorry_hdr=1
    fi

    if [[ -s "$body_f" ]]; then
        local foot="" html_cc=""
        foot=$(sed -n 's/.*class="[^"]*O3yKUb[^"]*"[^>]*>[[:space:]]*\([^<]*\)[[:space:]]*<.*/\1/p' "$body_f" 2>/dev/null | head -n 1)
        [[ -n "$foot" ]] && reg=$(country_name_to_iso2 "$foot")
        if [[ -z "$reg" ]]; then
            html_cc=$(LC_ALL=C sed -n 's/.*<html[^>]*[[:space:]]lang="[A-Za-z]\{2,3\}-\([A-Za-z]\{2\}\)"[^>]*>.*/\1/p' "$body_f" 2>/dev/null | head -n 1)
            [[ "$html_cc" =~ ^[A-Za-z]{2}$ ]] && reg="${html_cc^^}"
        fi
    fi
    if [[ -z "$reg" && "$loc_hdr" =~ [\?\&]gl=([A-Za-z]{2})([^A-Za-z]|$) ]]; then
        reg="${BASH_REMATCH[1]^^}"
    fi
    [[ "$reg" == "UK" ]] && reg="GB"
    [[ "$reg" =~ ^(ZZ|XX|EU|AP)$ ]] && reg=""

    local loc_lc="${loc_hdr,,}"
    if [[ "$code" == "429" || $sorry_hdr -eq 1 || "$loc_lc" == *"/sorry/"* || "$loc_lc" == *"/sorry?"* ]] || \
       { [[ -s "$body_f" ]] && grep -qiE 'id="captcha-form"|class="g-recaptcha"|action="[^"]*/sorry/|unusual traffic from your computer|<title>[[:space:]]*Sorry\.\.\.' "$body_f" 2>/dev/null; }; then
        printf 'captcha|%s|google_sorry\n' "$reg"
        return 0
    fi

    if [[ "$loc_lc" =~ ^https?://([^/]+\.)?(google\.cn|g\.cn)(/|\?|$) ]] || \
       { [[ "$code" != "200" && -s "$body_f" ]] && grep -qiF 'www.google.cn' "$body_f" 2>/dev/null; }; then
        printf 'cn|CN|google_cn\n'
        return 0
    fi

    if [[ "$code" == "403" || "$code" == "451" || "$loc_lc" == *"support.google.com"*"blocked"* || "$loc_lc" == *"/unavailable"* ]]; then
        printf 'no|%s|http_%s\n' "$reg" "$code"
        return 0
    fi

    if [[ "$code" =~ ^30[12378]$ ]]; then
        if [[ "$loc_lc" == *"consent.google."* ]]; then
            printf 'consent|%s|consent_redirect\n' "$reg"
            return 0
        fi
        if [[ "$loc_lc" =~ ^(/search\?|https?://www\.google\.[a-z.]+/(search\?|webhp|\?|$)) ]]; then
            printf 'redir|%s|%s\n' "$reg" "$loc_hdr"
            return 0
        fi
        printf 'bad|%s|http_%s\n' "$reg" "$code"
        return 0
    fi

    if [[ "$code" == "200" && -s "$body_f" ]] && \
       grep -qiE '<title>[^<]*Google|httpservice/retry/enablejs|name="q"|id="search"' "$body_f" 2>/dev/null; then
        printf 'pass|%s|http_200\n' "$reg"
        return 0
    fi

    printf 'bad|%s|http_%s\n' "$reg" "${code:-000}"
}

probe_web_google_search() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.google.com")" ]]; then
        write_media_res "$out" "noipv6" "" "" "no_aaaa"
        return 0
    fi
    local g_cookies="CONSENT=YES+; SOCS=CAISHAgBEhJnd3NfMjAyNDA1MTUtMF9SQzIaAmVuIAEaBgiAo_2xBg"
    local hdr_f="${out}.h" body_f="${out}.b" code="" rc=0
    code=$(curl_s "$stack" "https://www.google.com/search?q=linux&hl=en" \
        -sS -o "$body_f" -D "$hdr_f" --max-time 7 -A "$UA_CHROME" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -H "Sec-CH-UA: $SEC_CH_UA" \
        -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" \
        -H "Sec-CH-UA-Platform: \"Windows\"" \
        -H "Upgrade-Insecure-Requests: 1" \
        -H "Sec-Fetch-Dest: document" \
        -H "Sec-Fetch-Mode: navigate" \
        -H "Sec-Fetch-Site: none" \
        -H "Sec-Fetch-User: ?1" \
        -b "$g_cookies" \
        -w "%{http_code}" 2>/dev/null) || rc=$?

    local st="" reg="" det=""
    IFS='|' read -r st reg det <<<"$(classify_google_web_response "$code" "$hdr_f" "$body_f")"

    # Follow at most one same-origin canonical search redirect (never solving challenges)
    if [[ "$st" == "redir" && -n "$det" ]]; then
        local next_url="$det"
        [[ "$next_url" == /* ]] && next_url="https://www.google.com${next_url}"
        rm -f "$hdr_f" "$body_f"
        rc=0
        code=$(curl_s "$stack" "$next_url" \
            -sS -o "$body_f" -D "$hdr_f" --max-time 7 -A "$UA_CHROME" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -H "Sec-CH-UA: $SEC_CH_UA" \
            -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
            -H "Sec-CH-UA-Mobile: ?0" \
            -H "Sec-CH-UA-Platform: \"Windows\"" \
            -H "Upgrade-Insecure-Requests: 1" \
            -H "Sec-Fetch-Dest: document" \
            -H "Sec-Fetch-Mode: navigate" \
            -H "Sec-Fetch-Site: none" \
            -H "Sec-Fetch-User: ?1" \
            -b "$g_cookies" \
            -w "%{http_code}" 2>/dev/null) || rc=$?
        local reg2=""
        IFS='|' read -r st reg2 det <<<"$(classify_google_web_response "$code" "$hdr_f" "$body_f")"
        [[ -n "$reg2" ]] && reg="$reg2"
    fi
    rm -f "$hdr_f" "$body_f"

    if [[ "$st" == "redir" || "$st" == "consent" ]]; then
        st="bad"
    fi
    if [[ "$st" == "bad" && "$stack" == "6" && "$rc" -eq 6 ]]; then
        write_media_res "$out" "noipv6" "" "" "no_aaaa"
    else
        write_media_res "$out" "$st" "$reg" "" "$det"
    fi
}

# Pure classifier for a single passive Cloudflare WAF endpoint response (verdict|colo|detail)
# Distinguishes genuine Cloudflare edge challenges (cf-mitigated: challenge / Turnstile) and
# Cloudflare IP/ASN bans (error code: 1005/1006/1020) from non-Cloudflare or origin 5xx/redirect responses.
classify_cf_waf_response() {
    local code="${1:-000}" hdr_f="$2" body_f="$3"
    local last_hdr="" cf_mit="" srv_hdr="" cf_ray="" colo="" is_cf=0
    last_hdr=$(extract_last_http_headers "$hdr_f")
    if [[ -n "$last_hdr" ]]; then
        cf_mit=$(LC_ALL=C awk 'tolower($1)=="cf-mitigated:" { sub(/^[^:]+:[ \t]*/, "", $0); print tolower($0); exit }' <<<"$last_hdr")
        srv_hdr=$(LC_ALL=C awk 'tolower($1)=="server:" { sub(/^[^:]+:[ \t]*/, "", $0); print tolower($0); exit }' <<<"$last_hdr")
        cf_ray=$(LC_ALL=C awk 'tolower($1)=="cf-ray:" { sub(/^[^:]+:[ \t]*/, "", $0); print; exit }' <<<"$last_hdr")
    fi
    if [[ "$cf_ray" == *-* ]]; then
        colo="${cf_ray##*-}"
        [[ "$colo" =~ ^[A-Z]{3}$ ]] || colo=""
    fi
    [[ "$srv_hdr" == *"cloudflare"* || -n "$cf_ray" || -n "$cf_mit" ]] && is_cf=1

    if [[ "$cf_mit" == *"challenge"* ]]; then
        printf 'challenge|%s|cf_mitigated\n' "$colo"
        return 0
    fi
    if [[ "$cf_mit" == *"block"* ]]; then
        printf 'block|%s|cf_mitigated_block\n' "$colo"
        return 0
    fi
    if ((is_cf == 1)); then
        if [[ "$code" == "403" && -s "$body_f" ]] && \
           grep -qiE 'error[[:space:]]+(code:[[:space:]]*)?10(05|06|07|08|09|10|15|20)|Sorry,[[:space:]]+you[[:space:]]+have[[:space:]]+been[[:space:]]+blocked|cf-error-details|banned your IP address|banned the Autonomous System Number|Access denied.*Cloudflare Ray ID' "$body_f" 2>/dev/null; then
            printf 'block|%s|cf_block_403\n' "$colo"
            return 0
        fi
        if [[ "$code" == "429" ]] || \
           { [[ -s "$body_f" ]] && grep -qiE '<title>[[:space:]]*(Just a moment\.\.\.|请稍候\.\.\.|Attention Required! \| Cloudflare)[[:space:]]*</title>' "$body_f" 2>/dev/null; } || \
           { [[ "$code" =~ ^(403|503)$ && -s "$body_f" ]] && grep -qiE '/cdn-cgi/challenge-platform/h/[^"'\''<> ]*/orchestrate/|__cf_chl_' "$body_f" 2>/dev/null; }; then
            printf 'challenge|%s|cf_challenge_%s\n' "$colo" "$code"
            return 0
        fi
        if [[ "$code" =~ ^(200|204)$ ]]; then
            printf 'pass|%s|http_%s\n' "$colo" "$code"
            return 0
        fi
    fi
    printf 'err|%s|http_%s\n' "$colo" "${code:-000}"
}

# Quorum aggregator across 5 independent Tier-1 dual-stack Cloudflare WAF zones (status|loc|method|detail)
# Flags >= 2/5 mitigations (challenge + block combined), tolerates 1/5 single-site ruleset drift when >= 2 pass,
# and never fakes pass solely from cdn-cgi/trace when WAF targets fail.
aggregate_cf_waf_quorum() {
    local cf_loc="$1" cf_colo="$2"
    shift 2
    local n_pass=0 n_chal=0 n_blk=0 n_hit=0 item v c _
    for item in "$@"; do
        [[ -z "$item" ]] && continue
        IFS='|' read -r v c _ <<<"$item"
        [[ -z "$cf_colo" && -n "$c" ]] && cf_colo="$c"
        case "$v" in
            pass)      ((n_pass++)) ;;
            challenge) ((n_chal++)) ;;
            block)     ((n_blk++)) ;;
        esac
    done
    n_hit=$((n_chal + n_blk))

    if ((n_hit >= 2)); then
        if ((n_blk > n_chal)); then
            printf 'no|%s||%s\n' "$cf_loc" "${cf_colo:-cf_blocked}"
        else
            printf 'captcha|%s||%s\n' "$cf_loc" "${cf_colo:-cf_challenge}"
        fi
    elif ((n_hit == 1 && n_pass <= 1)); then
        if ((n_blk == 1 && n_pass == 0)); then
            printf 'no|%s||%s\n' "$cf_loc" "${cf_colo:-cf_blocked}"
        else
            printf 'captcha|%s||%s\n' "$cf_loc" "${cf_colo:-cf_challenge}"
        fi
    elif ((n_pass >= 1)); then
        printf 'pass|%s||%s\n' "$cf_loc" "${cf_colo:-http_200}"
    else
        printf 'bad|||http_000\n'
    fi
}

probe_web_cloudflare_edge() {
    local stack="$1" out="$2"
    local -a cf_targets=(
        "https://www.patreon.com/"
        "https://www.kickstarter.com/"
        "https://www.perplexity.ai/"
        "https://www.capterra.com/"
        "https://www.pexels.com/"
    )
    local -a comp_arg=() tls_args=()
    curl_q --compressed -V >/dev/null 2>&1 && comp_arg=(--compressed)
    # Normalize TLS ciphers/curves + HTTP/1.1 across OpenSSL 1.1.1/3.0/3.5 & old nghttp2 builds
    # so Cloudflare measures pure IP/ASN threat reputation rather than host libcurl version.
    local c_ver=""
    c_ver=$(curl_q -V 2>/dev/null || true)
    curl_q --http1.1 -V >/dev/null 2>&1 && tls_args+=(--http1.1)
    if [[ "$c_ver" == *"OpenSSL/"* || "$c_ver" == *"BoringSSL"* || "$c_ver" == *"LibreSSL/"* ]]; then
        local ciph12="ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305:ECDHE-RSA-AES128-SHA:ECDHE-RSA-AES256-SHA:AES128-GCM-SHA256:AES256-GCM-SHA384:AES128-SHA:AES256-SHA"
        local ciph13="TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256"
        curl_q --ciphers "$ciph12" -V >/dev/null 2>&1 && tls_args+=(--ciphers "$ciph12")
        curl_q --curves "X25519:P-256:P-384" -V >/dev/null 2>&1 && tls_args+=(--curves "X25519:P-256:P-384")
        if [[ "$c_ver" == *"OpenSSL/"* || "$c_ver" == *"BoringSSL"* ]]; then
            curl_q --tls13-ciphers "$ciph13" -V >/dev/null 2>&1 && tls_args+=(--tls13-ciphers "$ciph13")
        fi
    fi

    local trace_f="${out}.tr" idx
    (
        curl_s "$stack" "https://www.cloudflare.com/cdn-cgi/trace" \
            -fsS --max-time 5 -A "$UA_CHROME" >"$trace_f" 2>/dev/null || true
    ) &
    for idx in "${!cf_targets[@]}"; do
        (
            local t_url="${cf_targets[$idx]}"
            local h_f="${out}.h${idx}" b_f="${out}.b${idx}" r_f="${out}.r${idx}" t_code="" t_rc=0
            t_code=$(curl_s "$stack" "$t_url" \
                "${comp_arg[@]}" "${tls_args[@]}" -sS -o "$b_f" -D "$h_f" --max-time 8 -A "$UA_CHROME" \
                -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8" \
                -H "Accept-Language: en-US,en;q=0.9" \
                -H "Sec-CH-UA: $SEC_CH_UA" \
                -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
                -H "Sec-CH-UA-Mobile: ?0" \
                -H "Sec-CH-UA-Platform: \"Windows\"" \
                -H "Upgrade-Insecure-Requests: 1" \
                -H "Sec-Fetch-Dest: document" \
                -H "Sec-Fetch-Mode: navigate" \
                -H "Sec-Fetch-Site: none" \
                -H "Sec-Fetch-User: ?1" \
                -w "%{http_code}" 2>/dev/null) || t_rc=$?
            printf '%s|%d\n' "$(classify_cf_waf_response "$t_code" "$h_f" "$b_f")" "$t_rc" >"$r_f"
            rm -f "$h_f" "$b_f"
        ) &
    done
    wait

    local cf_loc="" cf_colo=""
    if [[ -s "$trace_f" ]]; then
        cf_loc=$(sed -n 's/^loc=//p' "$trace_f" | head -n 1 | tr -d '\r')
        cf_colo=$(sed -n 's/^colo=//p' "$trace_f" | head -n 1 | tr -d '\r')
    fi
    rm -f "$trace_f"

    local -a verdicts=()
    local unreach6_fails=0 total_t=${#cf_targets[@]}
    for idx in "${!cf_targets[@]}"; do
        local r_f="${out}.r${idx}"
        if [[ -f "$r_f" ]]; then
            local v_part c_part d_part rc_part
            IFS='|' read -r v_part c_part d_part rc_part <"$r_f"
            verdicts+=("${v_part}|${c_part}|${d_part}")
            [[ "$rc_part" =~ ^(6|7)$ ]] && ((unreach6_fails++))
            rm -f "$r_f"
        fi
    done

    local agg_st="" agg_loc="" agg_mth="" agg_det=""
    IFS='|' read -r agg_st agg_loc agg_mth agg_det <<<"$(aggregate_cf_waf_quorum "$cf_loc" "$cf_colo" "${verdicts[@]}")"
    if [[ "$agg_st" == "bad" && "$stack" == "6" && -z "$cf_loc" && $unreach6_fails -eq $total_t ]]; then
        write_media_res "$out" "noipv6" "" "" "no_ipv6"
    else
        write_media_res "$out" "$agg_st" "$agg_loc" "$agg_mth" "$agg_det"
    fi
}

probe_web_wikipedia_block() {
    local stack="$1" ip="$2" out="$3"
    local resp=""
    resp=$(curl_s "$stack" "https://en.wikipedia.org/w/api.php?action=query&list=blocks|globalblocks&bkip=${ip}&bgip=${ip}&bgprop=target|reason|range&format=json" \
        -fsS --max-time 7 -A "$UA_PASTE" 2>/dev/null || true)
    if [[ -z "$resp" ]] || ! jq -e '.query' >/dev/null 2>&1 <<<"$resp"; then
        resp=$(curl_aux -fsS --max-time 7 -A "$UA_PASTE" \
            "https://en.wikipedia.org/w/api.php?action=query&list=blocks|globalblocks&bkip=${ip}&bgip=${ip}&bgprop=target|reason|range&format=json" 2>/dev/null || true)
    fi
    if [[ -z "$resp" ]] || ! jq -e '.query' >/dev/null 2>&1 <<<"$resp"; then
        write_media_res "$out" "bad" "" "" ""
        return 0
    fi
    local blk_cnt=0 reason=""
    IFS=$'\t' read -r blk_cnt reason < <(
        jq -r '[
            ((.query.blocks // [] | length) + (.query.globalblocks // [] | length)),
            ((.query.globalblocks[0].reason // .query.blocks[0].reason // "") | gsub("[\r\n|\t]"; " "))
        ] | @tsv' <<<"$resp" 2>/dev/null || echo "0"
    )
    if [[ "$blk_cnt" =~ ^[0-9]+$ ]] && ((blk_cnt > 0)); then
        write_media_res "$out" "ro_edit" "" "" "${reason:0:64}"
    else
        write_media_res "$out" "pass" "" "" "unblocked"
    fi
}

# ==============================================================================
# Stage 3: Smart Regional Streaming Unlock Probes (Repaired & Curated)
# ==============================================================================

probe_reg_hbomax() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.max.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp code
    resp=$(curl_s "$stack" "https://www.max.com/" -sLi --max-time 10 -A "$UA_CHROME" -w "\n_CODE_:%{http_code}|_URL_:%{url_effective}" 2>/dev/null || true)
    code=$(printf '%s' "$resp" | sed -n 's/^_CODE_:\([0-9]*\)|.*/\1/p' | tail -n 1)
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    local reg
    reg=$(printf '%s' "$resp" | grep -oE 'countryCode=[A-Z]{2}' | head -n 1 | cut -d= -f2 || true)
    if [[ "$resp" == *"geo-availability"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ -n "$reg" && "$code" == "200" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_peacock() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.peacocktv.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local res code url
    res=$(curl_s "$stack" "https://www.peacocktv.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"unavailable"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_paramount() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.paramountplus.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local res code url
    res=$(curl_s "$stack" "https://www.paramountplus.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    local seg
    seg=$(awk -F'/' '{print toupper($4)}' <<<"$url")
    if [[ "$seg" == "INTL" || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_hulu_us() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.hulu.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp meta code="" url="" body rc=0
    resp=$(curl_s "$stack" "https://www.hulu.com/welcome" -sSL --compressed --max-time 8 -A "$UA_CHROME" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc=$?
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r')
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        url="${BASH_REMATCH[2]}"
    fi
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" && $rc -eq 6 ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"disneyplus.com"* || "$code" == "403" || "$code" == "451" || "$body" == *"Hulu is available only in the U.S."* || "$body" == *"Reference #"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]] && [[ "$body" == *"hulustream"* || "$body" == *"Disney+"* || "$body" == *"Free Trial"* ]]; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_fubo() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "api.fubo.tv")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp
    resp=$(curl_s "$stack" "https://api.fubo.tv/v3/location" -sS --max-time 8 -A "$UA_CHROME" \
        -H "origin: https://www.fubo.tv" -H "referer: https://www.fubo.tv/" 2>/dev/null || true)
    if [[ -z "$resp" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    local cc allowed
    cc=$(jq -r '.country_code2 // empty' <<<"$resp" 2>/dev/null || true)
    allowed=$(jq -r 'if .network_allowed == null then "" else (.network_allowed|tostring) end' <<<"$resp" 2>/dev/null || true)
    if [[ "$resp" == *"NO_SERVICE_IN_COUNTRY"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    case "$cc" in
        US|CA|ES|FR)
            if [[ "$allowed" == "false" ]]; then
                write_media_res "$out" "idc" "$cc" ""
            else
                write_media_res "$out" "yes" "$cc" ""
            fi
            ;;
        *)
            write_media_res "$out" "no" "" ""
            ;;
    esac
}

probe_reg_tubi() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "tubitv.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp meta code="" url="" body cc
    resp=$(curl_s "$stack" "https://tubitv.com/" -sSL --compressed --max-time 8 -A "$UA_CHROME" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null || true)
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        url="${BASH_REMATCH[2]}"
    fi
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"gdpr.tubi.tv"* || "$url" == *"unavailable"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        cc=$(printf '%s' "$body" | grep -oE '"country":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
        write_media_res "$out" "yes" "${cc:-US}" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_sling() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.sling.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local res code url
    res=$(curl_s "$stack" "https://www.sling.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"geo-block"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

# JP Regional Checks
probe_reg_abema() {
    local stack="$1" out="$2"
    local resp
    resp=$(curl_s "$stack" "https://api.abema.io/v1/ip/check?device=android" -sSL --max-time 8 -A "$UA_ANDROID" 2>/dev/null || true)
    if [[ -z "$resp" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$resp" == *"anonymous_ip"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local cc
    cc=$(jq -r '.isoCountryCode // empty' <<<"$resp" 2>/dev/null || true)
    if [[ "$cc" == "JP" ]]; then
        write_media_res "$out" "yes" "JP" ""
    elif [[ -n "$cc" ]]; then
        write_media_res "$out" "limited" "$cc" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_dmmtv() {
    local stack="$1" out="$2"
    local resp
    resp=$(curl_s "$stack" "https://api.beacon.dmm.com/v1/streaming/start" -sS --max-time 8 -A "$UA_CHROME" \
        -X POST -H "Content-Type: application/json" \
        -d '{"player_name":"dmmtv_browser","player_version":"0.0.0","content_type_detail":"VOD_SVOD","content_id":"11uvjcm4fw2wdu7drtd1epnvz","purchase_product_id":null}' 2>/dev/null || true)
    if [[ -z "$resp" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$resp" == *"FOREIGN"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$resp" == *"UNAUTHORIZED"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_hulujp() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "id.hulu.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp meta code="" url="" body
    resp=$(curl_s "$stack" "https://id.hulu.jp/" -sSL --compressed --max-time 8 -A "$UA_CHROME" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: ja,en-US;q=0.9,en;q=0.8" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null || true)
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        url="${BASH_REMATCH[2]}"
    fi
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"restrict"* || "$code" == "403" || "$code" == "451" || "$body" == *"ご利用いただけません"* || "$body" == *"Reference #"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" && "${body,,}" == *"hulu"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_tver() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "platform-api.tver.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local r1 uid tok r2 ep r3 proj vref mid sinfo skey target_id r5
    r1=$(curl_s "$stack" "https://platform-api.tver.jp/v2/api/platform_users/browser/create" -sS --max-time 8 -A "$UA_CHROME" \
        -H "content-type: application/x-www-form-urlencoded" -H "origin: https://s.tver.jp" -H "referer: https://s.tver.jp/" \
        --data-raw "device_type=pc" 2>/dev/null || true)
    uid=$(jq -r '.result.platform_uid // empty' <<<"$r1" 2>/dev/null || true)
    tok=$(jq -r '.result.platform_token // empty' <<<"$r1" 2>/dev/null || true)
    if [[ -z "$uid" || -z "$tok" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    r2=$(curl_s "$stack" "https://platform-api.tver.jp/service/api/v1/callNewerDetail/drama?platform_uid=${uid}&platform_token=${tok}" \
        -sS --max-time 8 -A "$UA_CHROME" -H "origin: https://tver.jp" -H "referer: https://tver.jp/" -H "x-tver-platform-type: web" 2>/dev/null || true)
    ep=$(jq -r '.result.contents.contents[0].content.id // empty' <<<"$r2" 2>/dev/null || true)
    if [[ -z "$ep" ]]; then
        ep=$(jq -r '.. | objects | select(.type? == "episode") | .content.id? // empty' <<<"$r2" 2>/dev/null | grep -E '^ep[a-z0-9]+' | head -n 1 || true)
    fi
    if [[ -z "$ep" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    r3=$(curl_s "$stack" "https://statics.tver.jp/content/episode/${ep}.json" -sS --max-time 6 -A "$UA_CHROME" -H "referer: https://tver.jp/" 2>/dev/null || true)
    proj=$(jq -r '.streaks.projectID // empty' <<<"$r3" 2>/dev/null || true)
    vref=$(jq -r '.streaks.videoRefID // empty' <<<"$r3" 2>/dev/null || true)
    mid=$(jq -r '.streaks.mediaID // empty' <<<"$r3" 2>/dev/null || true)
    if [[ -z "$proj" || ( -z "$vref" && -z "$mid" ) ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    sinfo=$(curl_s "$stack" "https://player.tver.jp/player/streaks_info_v2.json" -sS --max-time 6 -A "$UA_CHROME" -H "referer: https://tver.jp/" 2>/dev/null || true)
    skey=$(jq -r --arg p "$proj" '.[$p].api_key.key01 // empty' <<<"$sinfo" 2>/dev/null || true)
    if [[ -z "$skey" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ -n "$vref" ]]; then
        [[ "$vref" == ref:* ]] && target_id="$vref" || target_id="ref:${vref}"
    else
        target_id="$mid"
    fi
    r5=$(curl_s "$stack" "https://playback.api.streaks.jp/v1/projects/${proj}/medias/${target_id}" -sS --max-time 8 -A "$UA_CHROME" \
        -H "X-Streaks-Api-Key: ${skey}" -H "Origin: https://tver.jp" -H "Referer: https://tver.jp/" 2>/dev/null || true)
    if [[ -z "$r5" ]]; then
        write_media_res "$out" "bad" "" ""
    elif [[ "$r5" == *"GEO_RESTRICTED"* || "$r5" == *"COUNTRY_NOT_ALLOWED"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$r5" == *'"sources"'* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_niconico() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.nicovideo.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local body
    body=$(curl_s "$stack" "https://www.nicovideo.jp/watch/so23017073" -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"DOMESTIC_VIDEO"* || "$body" == *"FORBIDDEN"* || "$body" == *"同じ地域"* || "$body" == *"notAllowedCountry"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"accessRightKey"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_radiko() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://radiko.jp/area" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *'class="OUT"'* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "${body^^}" == *"JAPAN"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_rakuten_jp() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://api-live.tv.rakuten.co.jp/v1/contents/387878/playinfo?device_id=2" \
        -sS --max-time 8 -A "$UA_CHROME" \
        -H "origin: https://live.tv.rakuten.co.jp" -H "referer: https://live.tv.rakuten.co.jp/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"IS_FOREIGN"* || "$body" == *"NotDomesticException"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"in_vod"* || "$body" == *"status"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

# TW / HK / SG / KR Regional Checks
probe_reg_bili_tw() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://api.bilibili.com/pgc/player/web/playurl?avid=50762638&cid=100279344&qn=0&type=&otype=json&ep_id=268176&fourk=1&fnver=0&fnval=16&module=bangumi" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$code" == "0" ]]; then
        write_media_res "$out" "yes" "TW" ""
    elif [[ "$code" == "-10403" ]]; then
        write_media_res "$out" "no" "" ""
    else
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_bili_hkmctw() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://api.bilibili.com/pgc/player/web/playurl?avid=18281381&cid=29892777&qn=0&type=&otype=json&ep_id=183799&fourk=1&fnver=0&fnval=16&module=bangumi" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$code" == "0" ]]; then
        write_media_res "$out" "yes" "HK" ""
    elif [[ "$code" == "-10403" ]]; then
        write_media_res "$out" "no" "" ""
    else
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_bili_cn() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://api.bilibili.com/pgc/player/web/playurl?avid=82846771&qn=0&type=&otype=json&ep_id=307247&fourk=1&fnver=0&fnval=16&module=bangumi" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$code" == "0" ]]; then
        write_media_res "$out" "yes" "CN" ""
    elif [[ "$code" == "-10403" ]]; then
        write_media_res "$out" "no" "" ""
    else
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_kktv() {
    local stack="$1" out="$2"
    local body cc allowed
    body=$(curl_s "$stack" "https://api.kktv.me/v3/ipcheck" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    cc=$(jq -r '.data.country // empty' <<<"$body" 2>/dev/null || true)
    allowed=$(jq -r 'if .data.is_allowed == null then "" else (.data.is_allowed|tostring) end' <<<"$body" 2>/dev/null || true)
    if [[ "$allowed" == "true" ]]; then
        write_media_res "$out" "yes" "${cc:-TW}" ""
    elif [[ "$cc" == "TW" && "$allowed" == "false" ]]; then
        write_media_res "$out" "idc" "TW" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_hami() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://hamivideo.hinet.net/api/play.do?id=OTT_VOD_0000249064&freeProduct=1" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    case "$code" in
        "06001-107") write_media_res "$out" "yes" "TW" "" ;;
        "06001-106") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_4gtv() {
    local stack="$1" out="$2"
    local body data
    body=$(curl_s "$stack" "https://api2.4gtv.tv/Web/IsTaiwanArea" --tlsv1.3 -sS --max-time 8 -A "$UA_CHROME" \
        -H "origin: https://www.4gtv.tv" -H "referer: https://www.4gtv.tv/" 2>/dev/null || true)
    data=$(jq -r '.Data // empty' <<<"$body" 2>/dev/null || true)
    case "$data" in
        "Y") write_media_res "$out" "yes" "TW" "" ;;
        "N") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_catchplay() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://sunapi.catchplay.com/geo" -sS --max-time 8 -A "$UA_CHROME" \
        -H "authorization: Basic NTQ3MzM0NDgtYTU3Yi00MjU2LWE4MTEtMzdlYzNkNjJmM2E0Ok90QzR3elJRR2hLQ01sSDc2VEoy" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    case "$code" in
        "0") write_media_res "$out" "yes" "$(jq -r '.isoCode // empty' <<<"$body" 2>/dev/null)" "" ;;
        "100016") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_litv() {
    local stack="$1" out="$2"
    local uuid="11111111-2222-4333-8444-555555555555"
    [[ -r /proc/sys/kernel/random/uuid ]] && uuid=$(cat /proc/sys/kernel/random/uuid)
    local body
    body=$(curl_s "$stack" "https://www.litv.tv/api/get-urls-no-auth" -sS --max-time 8 -A "$UA_CHROME" \
        -H "content-type: application/json" -H "origin: https://www.litv.tv" \
        -H "referer: https://www.litv.tv/drama/watch/VOD00328856" \
        --data-raw "{\"AssetId\":\"vod70810-000001M001_1500K\",\"MediaType\":\"vod\",\"puid\":\"${uuid}\"}" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"AssetURLs"* || "$body" == *"42000075"* ]]; then
        write_media_res "$out" "yes" "TW" ""
    elif [[ "$body" == *"42000087"* ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_mytvsuper() {
    local stack="$1" out="$2"
    local body cc sup
    body=$(curl_s "$stack" "https://www.mytvsuper.com/api/auth/getSession/self/" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    cc=$(jq -r '.country_code // empty' <<<"$body" 2>/dev/null || true)
    sup=$(jq -r 'if .supported_country == null then "" else (.supported_country|tostring) end' <<<"$body" 2>/dev/null || true)
    if [[ "$cc" == "HK" || "$sup" == "true" ]]; then
        write_media_res "$out" "yes" "HK" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_viutv() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://api.viu.now.com/p8/3/getLiveURL" -sS --max-time 8 -A "$UA_CHROME" \
        -X POST -H "Content-Type: application/json" \
        -d '{"callerReferenceNo":"20210726112323","contentId":"099","contentType":"Channel","channelno":"099","mode":"prod","deviceId":"29b3cb117a635d5b56","deviceType":"ANDROID_WEB"}' 2>/dev/null || true)
    code=$(jq -r '.responseCode // empty' <<<"$body" 2>/dev/null || true)
    case "$code" in
        "SUCCESS") write_media_res "$out" "yes" "HK" "" ;;
        "GEO_CHECK_FAIL") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_viucom() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://www.viu.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    local reg
    reg=$(awk -F'/' '{print toupper($5)}' <<<"$url")
    if [[ "$reg" == "NO-SERVICE" || "$url" == *"no-service"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" && ${#reg} -eq 2 ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_bglobal() {
    local stack="$1" out="$2"
    local body code
    body=$(curl_s "$stack" "https://api.bilibili.tv/intl/gateway/web/playurl?s_locale=en_US&platform=web&ep_id=347666" -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    code=$(jq -r '.code // empty' <<<"$body" 2>/dev/null || true)
    case "$code" in
        "0") write_media_res "$out" "yes" "SEA" "" ;;
        "10003003"|"10004001") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_mewatch() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://cdn.mewatch.sg/api/items/97098/videos?delivery=stream%2Cprogressive&ff=idp%2Cldp%2Crpt%2Ccd&lang=en&resolution=External&segments=all" \
        -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *'"code":8002'* || "$body" == *"not permitted"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "${body,,}" == *"stream"* ]]; then
        write_media_res "$out" "yes" "SG" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_iqiyi() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.iq.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local hdrs reg
    hdrs=$(curl_s "$stack" "https://www.iq.com/" -sSL -D - -o /dev/null --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    reg=$(printf '%s' "$hdrs" | grep -oE 'mod=[a-z]+' | head -n 1 | cut -d= -f2 | tr '[:lower:]' '[:upper:]' || true)
    [[ "$reg" == "NTW" ]] && reg="TW"
    if [[ -n "$reg" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_wavve() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://apis.wavve.com/fz/streaming?device=pc&partner=pooq&apikey=E5F3E0D30947AA5440556471321BB6D9&credential=none&service=wavve&pooqzone=none&region=kor&drm=pr&targetage=all&contentid=MV_C3001_C300000012559&contenttype=movie&hdr=sdr&videocodec=avc&audiocodec=ac3&issurround=n&format=normal&withinsubtitle=n&action=dash&protocol=dash&quality=auto&deviceModelId=Windows%2010&guid=1a8e9c88-6a3b-11ed-8584-eed06ef80652&lastplayid=none&authtype=cookie&isabr=y&ishevc=n" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"warning_kr"* || "$body" == *"warning_en"* || "$body" == *"403 Forbidden"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"playurl"* || "$body" == *"resultcode"* ]]; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_navertv() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "creatorhub-api.naver.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local body hcode err
    body=$(curl_s "$stack" "https://creatorhub-api.naver.com/api/v9.0/clipviewer/card?userInteraction=true&seedType=SPECIFIC&seedMediaId=D5F6002B12B06B813F71A4FF41F6242F3596&serviceType=NAVER_TV&mediaType=SHORT_FORM" \
        -sS --max-time 8 -A "$UA_CHROME" \
        -H "Origin: https://m.naver.com" -H "Referer: https://m.naver.com/" -H "x-creator-hub-sid: clip" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    hcode=$(jq -r '.header.code // empty' <<<"$body" 2>/dev/null || true)
    err=$(jq -r '.body.card.content.error.errorCode // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$err" == "COUNTRY_LOCK" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$hcode" == "0" && -z "$err" ]]; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# GB & EU Regional Checks
# Repaired BBC iPlayer check (supports CMAF vs-cmaf-push-uk as well as legacy vs-hls-push-uk)
probe_reg_bbc() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://open.live.bbc.co.uk/mediaselector/6/select/version/2.0/mediaset/pc/vpid/bbc_one_london/format/json/jsfunc/JS_callbacks0" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"geolocation"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" =~ vs-(cmaf|hls)-push-uk|ak-uk-live|limelight-uk-live ]]; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_itvx() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://magni.itv.com/playlist/itvonline/ITV/10_4782_0001.001" \
        -sSL --max-time 8 -A "$UA_CHROME" \
        -H "Accept: application/vnd.itv.vod.playlist.v2+json" \
        -H "Content-Type: application/json" \
        -H "Origin: https://www.itv.com" -H "Referer: https://www.itv.com/" \
        --data-raw '{"user":{"entitlements":[]},"device":{"manufacturer":"Chrome","model":"136.0.0.0","os":{"name":"Windows","version":"10","type":"desktop"}},"client":{"version":"4.1","id":"browser","supportsAdPods":true,"service":"itv.x","appversion":"2.237.0"},"variantAvailability":{"player":"dash","featureset":{"min":["mpeg-dash","widevine","outband-webvtt","hd","single-track"],"max":["mpeg-dash","widevine","outband-webvtt","hd","single-track"]},"platformTag":"dotcom"}}' 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${body,,}" == *"outside of allowed geographic"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *'"Playlist"'* ]]; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_channel4() {
    local stack="$1" out="$2"
    local code
    code=$(curl_s "$stack" "https://www.channel4.com/simulcast/channels/C4" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null || true)
    case "$code" in
        "200") write_media_res "$out" "yes" "GB" "" ;;
        "403"|"451") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_zdf() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "api.zdf.de")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local ptmd m3u8 code
    ptmd=$(curl_s "$stack" "https://api.zdf.de/tmd/2/ngplayer_2_5/live/ptmd/247onAir-201" \
        -sS --max-time 8 -A "$UA_CHROME" \
        -H "Api-Auth: Bearer 20c238b5345eb428d01ae5c748c5076f033dfcc7" 2>/dev/null || true)
    if [[ -z "$ptmd" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$ptmd" == *"notAllowed"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    m3u8=$(jq -r '.. | .uri? // empty' <<<"$ptmd" 2>/dev/null | grep '/de/.*\.m3u8' | head -n 1 || true)
    [[ -z "$m3u8" ]] && m3u8=$(jq -r '.. | .uri? // empty' <<<"$ptmd" 2>/dev/null | grep '\.m3u8' | head -n 1 || true)
    if [[ -z "$m3u8" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    code=$(curl_s "$stack" "$m3u8" -sSL -o /dev/null --max-time 6 -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null || true)
    case "$code" in
        "200") write_media_res "$out" "yes" "DE" "" ;;
        "403"|"451") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_molotov() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "fapi.molotov.tv")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local body res
    body=$(curl_s "$stack" "https://fapi.molotov.tv/v1/open-europe/is-france" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    res=$(jq -r 'if .is_france == null then "" else (.is_france|tostring) end' <<<"$body" 2>/dev/null || true)
    case "$res" in
        "true") write_media_res "$out" "yes" "FR" "" ;;
        "false") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_skyshowtime() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.skyshowtime.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp meta code="" url="" body reg
    resp=$(curl_s "$stack" "https://www.skyshowtime.com/" -sSL --compressed --max-time 8 -A "$UA_CHROME" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null || true)
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        url="${BASH_REMATCH[2]}"
    fi
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    reg=$(printf '%s' "$body" | grep -oE '"territory":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"where-can-i-stream"* || "$code" == "403" || "$code" == "451" || -z "$reg" || "$reg" == "XX" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

# Additional Verified Regional Probes (UK Sky/NOW, Channel 5, Discovery+, Pluto TV, US, JP, TW, HK, KR, EU, AU/NZ)
probe_reg_sky_uk() {
    local stack="$1" out="$2"
    local body st reg
    body=$(curl_s "$stack" "https://ovp.nowtv.com/ls/localisation" -sS --max-time 8 -A "$UA_CHROME" \
        -H "x-skyott-appnamespace: NOWUK" \
        -H "x-skyott-proposition: NOWOTT" \
        -H "x-skyott-provider: NOWTV" \
        -H "x-skyott-territory: GB" \
        -H "x-skyott-device: COMPUTER" \
        -H "x-skyott-platform: PC" \
        -H "x-skyott-language: en" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    st=$(jq -r '.territoryAvailabilityStatus // empty' <<<"$body" 2>/dev/null || true)
    reg=$(jq -r '.headers."x-skyott-activeterritory" // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$st" == "AVAILABLE" ]]; then
        [[ -z "$reg" || "$reg" == "XX" ]] && reg="GB"
        write_media_res "$out" "yes" "$reg" ""
    elif [[ "$st" == "UNAVAILABLE" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_channel5() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://www.channel5.com/api/fe-config" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"geo-restriction"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_discovery() {
    local stack="$1" out="$2"
    local body realm cc
    body=$(curl_s "$stack" "https://global-prod.disco-api.com/bootstrapInfo" -sS --max-time 8 -A "$UA_CHROME" \
        -H "origin: https://www.discoveryplus.com" -H "referer: https://www.discoveryplus.com/" \
        -H "x-disco-client: WEB:UNKNOWN:dplus_us:2.46.0" \
        -H "x-disco-params: bid=dplus,hn=www.discoveryplus.com" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    realm=$(jq -r '.data.attributes.realm // empty' <<<"$body" 2>/dev/null || true)
    cc=$(jq -r '.data.attributes.mainTerritoryCode // empty' <<<"$body" 2>/dev/null | tr '[:lower:]' '[:upper:]')
    if [[ "$realm" == "dplusapac" || -z "$cc" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "yes" "$cc" ""
    fi
}

probe_reg_plutotv() {
    local stack="$1" out="$2"
    local res code url seg
    res=$(curl_s "$stack" "https://pluto.tv/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"plutotv-is-not-available"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        seg=$(awk -F'/' '{print toupper($4)}' <<<"$url")
        [[ "$seg" == "GB_IE" ]] && seg="GB"
        [[ "$seg" == "GSA" ]] && seg="DE"
        [[ "$seg" == "LATAM" ]] && seg="MX"
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_amcplus() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://www.amcplus.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"geographic-restriction"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_philo() {
    local stack="$1" out="$2"
    local body st cc
    body=$(curl_s "$stack" "https://content-us-east-2-fastly-b.www.philo.com/geo" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    st=$(jq -r '.status // empty' <<<"$body" 2>/dev/null || true)
    cc=$(jq -r '.country // empty' <<<"$body" 2>/dev/null || true)
    case "$st" in
        "SUCCESS") write_media_res "$out" "yes" "${cc:-US}" "" ;;
        "FAIL")    write_media_res "$out" "no" "" "" ;;
        *)         write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_britbox() {
    local stack="$1" out="$2"
    local res code url seg
    res=$(curl_s "$stack" "https://www.britbox.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" =~ locationnotsupported|locationnotvalidated|britbox\.co\.uk || "$code" == "403" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        seg=$(awk -F'/' '{print toupper($4)}' <<<"$url")
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_lemino() {
    local stack="$1" out="$2"
    local code
    code=$(curl_s "$stack" "https://if.lemino.docomo.ne.jp/v1/user/delivery/watch/ready" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" \
        -w '%{http_code}' -H "content-type: application/json" -H "origin: https://lemino.docomo.ne.jp" -H "referer: https://lemino.docomo.ne.jp/" \
        -H "x-service-token: f365771afd91452fa279863f240c233d" -H "x-trace-id: 556db33f-d739-4a82-84df-dd509a8aa179" \
        --data-raw '{"inflow_flows":[null,"crid://plala.iptvf.jp/group/b100ce3"],"play_type":1,"key_download_only":null,"quality":null,"groupcast":null,"avail_status":"1","terminal_type":3,"test_account":0,"content_list":[{"kind":"main","service_id":null,"cid":"00lm78dz30","lid":"a0lsa6kum1","crid":"crid://plala.iptvf.jp/vod/0000000000_00lm78dymn","preview":0,"trailer":0,"auto_play":0,"stop_position":0}]}' 2>/dev/null || true)
    case "$code" in
        "200") write_media_res "$out" "yes" "JP" "" ;;
        "403"|"451") write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_fod() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://geocontrol1.stream.ne.jp/fod-geo/check.xml?time=1624504256" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *'TYPE="true"'* ]]; then
        write_media_res "$out" "yes" "JP" ""
    elif [[ "$body" == *'TYPE="false"'* ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_telasa() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.telasa.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local wcode body
    wcode=$(curl_s "$stack" "https://www.telasa.jp/" -sSL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null || true)
    if [[ -z "$wcode" || "$wcode" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    elif [[ "$wcode" == "403" || "$wcode" == "451" || "$wcode" != "200" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    body=$(curl_s "$stack" "https://api-videopass-anon.kddi-video.com/v1/playback/system_status" \
        -sS --max-time 8 -A "$UA_CHROME" -H "X-Device-ID: d36f8e6b-e344-4f5e-9a55-90aeb3403799" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"IPLocationNotAllowed"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *'"type":"OK"'* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_dmm() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://www.dmm.co.jp/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"/en/"* || "$url" == *"foreign"* || "$code" == "403" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_myvideo() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "www.myvideo.net.tw")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local res code url
    res=$(curl_s "$stack" "https://www.myvideo.net.tw/login.do" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${url,,}" =~ serviceareablock|outside-service-area || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "TW" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_nowtv() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "webtvapi.now.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local body code
    body=$(curl_s "$stack" "https://webtvapi.now.com/10/7/getLiveURL" -sS --max-time 8 -A "$UA_CHROME" \
        -X POST -H "Content-Type: application/json" -H "Origin: https://nowplayer.now.com" -H "Referer: https://nowplayer.now.com/" \
        --data-raw '{"contentId":"630","contentType":"Channel","pin":"","deviceName":"Browser","deviceId":"w-678913af-3998-3998-3998-39983998","deviceType":"WEB","callerReferenceNo":"20261223151500"}' 2>/dev/null || true)
    code=$(jq -r '.responseCode // empty' <<<"$body" 2>/dev/null || true)
    case "$code" in
        "SUCCESS"|"NEED_SUB"|"NOT_LOGIN") write_media_res "$out" "yes" "HK" "" ;;
        "GEO_CHECK_FAIL")                 write_media_res "$out" "no" "" "" ;;
        *) [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_tvbanywhere() {
    local stack="$1" out="$2"
    local body allow cc
    body=$(curl_s "$stack" "https://uapisfm.tvbanywhere.com.sg/geoip/check/platform/android" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    allow=$(jq -r 'if .allow_in_this_country == null then "" else (.allow_in_this_country|tostring) end' <<<"$body" 2>/dev/null || true)
    cc=$(jq -r '.country // empty' <<<"$body" 2>/dev/null || true)
    case "$allow" in
        "true")  write_media_res "$out" "yes" "$cc" "" ;;
        "false") write_media_res "$out" "no" "" "" ;;
        *)       write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_tving() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://api.tving.com/v2a/media/stream/info?apiKey=1e7952d0917d6aab1f0293a063697610&mediaCode=RV60891248" \
        -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${body,,}" == *"available in south korea"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"vod_type"* ]]; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_kbs() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "cfpwwwapi.kbs.co.kr")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local body ret surl
    body=$(curl_s "$stack" "https://cfpwwwapi.kbs.co.kr/api/v1/landing/live/channel_code/11" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    ret=$(jq -r '.ret // empty' <<<"$body" 2>/dev/null || true)
    surl=$(jq -r '.channel_item[0].service_url // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$surl" == http* ]]; then
        write_media_res "$out" "yes" "KR" ""
    elif [[ "$ret" == "0" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_soop() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://vod.sooplive.co.kr/player/97464151" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$url" == *"sooplive.com"* || "$code" == "403" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$url" == *"sooplive.co.kr"* && "$code" == "200" ]]; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_joyn() {
    local stack="$1" out="$2"
    local auth_resp tok body
    auth_resp=$(curl_s "$stack" "https://auth.joyn.de/auth/anonymous" -sS --max-time 6 -A "$UA_CHROME" \
        -X POST -H "Content-Type: application/json" \
        -d '{"client_id":"b74b9f27-a994-4c45-b7eb-5b81b1c856e7","client_name":"web","anon_device_id":"b74b9f27-a994-4c45-b7eb-5b81b1c856e7"}' 2>/dev/null || true)
    tok=$(jq -r '.access_token // empty' <<<"$auth_resp" 2>/dev/null || true)
    if [[ -z "$tok" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    body=$(curl_s "$stack" "https://api.joyn.de/content/entitlement-token" -sS --max-time 6 -A "$UA_CHROME" \
        -H "x-api-key: 36lp1t4wto5uu2i2nk57ywy9on1ns5yg" -H "content-type: application/json" \
        -H "authorization: Bearer ${tok}" -d '{"content_id":"daserste-de-hd","content_type":"LIVE"}' 2>/dev/null || true)
    if [[ "$body" == *"ENT_AssetNotAvailableInCountry"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"entitlement_token"* ]]; then
        write_media_res "$out" "yes" "DE" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_sky_de() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://edge.api.brightcove.com/playback/v1/accounts/1050888051001/videos/6247131490001" \
        -sS --max-time 8 -A "$UA_CHROME" -H "Origin: https://www.sky.de" \
        -H "Accept: application/json;pk=BCpkADawqM0OXCLe4eIkpyuir8Ssf3kIQAM62a1KMa4-1_vTOWQIxoHHD4-oL-dPmlp-rLoS-WIAcaAMKuZVMR57QY4uLAmP4Ov3V416hHbqr0GNNtzVXamJ6d4-rA3Xi98W-8wtypdEyjGEZNepUCt3D7UdMthbsG-Ean3V4cafT4nZX03st5HlyK1chp51SfA-vKcAOhHZ4_Oa9TTN61tEH6YqML9PWGyKrbuN5myICcGsFzP3R2aOF8c5rPCHT2ZAiG7MoavHx8WMjhfB0QdBr2fphX24CSpUKlcjEnQJnBiA1AdLg9iyReWrAdQylX4Eyhw5OwKiCGJznfgY6BDtbUmeq1I9r9RfmhP5bfxVGjILSEFZgXbMqGOvYdrdare0aW2fTCxeHdHt0vyKOWTC6CS1lrGJF2sFPKn1T1csjVR8s4MODqCBY1PTbHY4A9aZ-2MDJUVJDkOK52hGej6aXE5b9N9_xOT2B9wbXL1B1ZB4JLjeAdBuVtaUOJ44N0aCd8Ns0o02E1APxucQqrjnEociLFNB0Bobe1nkGt3PS74IQcs-eBvWYSpolldMH6TKLu8JqgdnM4WIp3FZtTWJRADgAmvF9tVDUG9pcJoRx_CZ4im-rn-AzN3FeOQrM4rTlU3Q8YhSmyEIoxYYqsFDwbFlhsAcvqQkgaElYtuciCL5i3U8N4W9rIhPhQJzsPafmLdWxBP_FXicyek25GHFdQzCiT8nf1o860Jv2cHQ4xUNcnP-9blIkLy9JmuB2RgUXOHzWsrLGGW6hq9wLUtqwEoxcEAAcNJgmoC0k8HE-Ga-NHXng6EFWnqiOg_mZ_MDd7gmHrrKLkQV" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$body" == *"CLIENT_GEO"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"account_id"* ]]; then
        write_media_res "$out" "yes" "DE" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_canalplus() {
    local stack="$1" out="$2"
    local res code url
    res=$(curl_s "$stack" "https://boutique-tunnel.canalplus.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}|%{url_effective}' 2>/dev/null || true)
    code="${res%%|*}"; url="${res#*|}"
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${url,,}" =~ othercountry|other-country-blocking || "$code" == "403" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "200" ]]; then
        write_media_res "$out" "yes" "FR" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_arte() {
    local stack="$1" out="$2"
    local body n_streams
    body=$(curl_s "$stack" "https://api.arte.tv/api/player/v2/config/de/LIVE" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    n_streams=$(jq -r '(.data.attributes.streams // []) | length' <<<"$body" 2>/dev/null || echo "0")
    if [[ "$n_streams" =~ ^[1-9] ]]; then
        write_media_res "$out" "yes" "EU" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_raiplay() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://mediapolisvod.rai.it/relinker/relinkerServlet.htm?cont=VxXwi7UcqjApssSlashbjsAghviAeeqqEEqualeeqqEEqual&output=64" \
        -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${body,,}" == *"video_no_available"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$body" == *"<Mediapolis"* ]]; then
        write_media_res "$out" "yes" "IT" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_binge() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$(resolve_aaaa "startup.core.indazn.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local resp code="" body allowed cc
    resp=$(curl_s "$stack" "https://startup.core.indazn.com/v1/main/web?Platform=web&LandingPageKey=generic&Languages=en-AU&Brand=binge" \
        --http1.1 -sS --max-time 8 -A "$UA_CHROME" \
        -H "Accept: application/json" -H "Origin: https://binge.com.au" -H "Referer: https://binge.com.au/" \
        -H "X-BRAND: binge" -H "x-dazn-marco: true" \
        -w "\n_CODE_:%{http_code}" 2>/dev/null || true)
    code=$(printf '%s\n' "$resp" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    body=$(printf '%s' "$resp" | sed '/^_CODE_:/d')
    if [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    allowed=$(jq -r 'if .Region.isAllowed == null then "" else (.Region.isAllowed|tostring) end' <<<"$body" 2>/dev/null || true)
    cc=$(jq -r '.Region.GeolocatedCountry // .Region.Country // empty' <<<"$body" 2>/dev/null | tr '[:lower:]' '[:upper:]')
    if [[ "$allowed" == "true" ]]; then
        write_media_res "$out" "yes" "${cc:-AU}" ""
    elif [[ "$allowed" == "false" || "$code" == "403" || "$code" == "451" || "$body" == *"132986"* ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_sbs() {
    local stack="$1" out="$2"
    local body cc
    body=$(curl_s "$stack" "https://www.sbs.com.au/api/v3/network?context=odwebsite" -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    cc=$(jq -r '.get.response.country_code // empty' <<<"$body" 2>/dev/null || true)
    if [[ "$cc" == "AU" ]]; then
        write_media_res "$out" "yes" "AU" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_abciview() {
    local stack="$1" out="$2"
    local body playable
    body=$(curl_s "$stack" "https://api.iview.abc.net.au/v2/show/abc-kids-live-stream/video/LS1604H001S00?embed=highlightVideo,selectedSeries" \
        -sS --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    playable=$(jq -r 'if ._embedded.selectedVideo.playable == null then (.playable // "") else ._embedded.selectedVideo.playable end | tostring' <<<"$body" 2>/dev/null || true)
    if [[ "${body,,}" == *"unavailable outside australia"* || "$playable" == "false" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$playable" == "true" ]]; then
        write_media_res "$out" "yes" "AU" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_9now() {
    local stack="$1" out="$2"
    local body
    body=$(curl_s "$stack" "https://login.nine.com.au" -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "${body,,}" == *"geoblock"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "${body,,}" == *"log in to"* ]]; then
        write_media_res "$out" "yes" "AU" ""
    else
        write_media_res "$out" "no" "" ""
    fi
}

probe_reg_10play() {
    local stack="$1" out="$2"
    local body allow
    body=$(curl_s "$stack" "https://e410fasadvz.global.ssl.fastly.net/geo" -sSL --max-time 8 -A "$UA_CHROME" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        [[ "$stack" == "6" ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    allow=$(jq -r 'if .allow == null then "" else (.allow|tostring) end' <<<"$body" 2>/dev/null || true)
    case "$allow" in
        "true")  write_media_res "$out" "yes" "AU" "" ;;
        "false") write_media_res "$out" "no" "" "" ;;
        *)       write_media_res "$out" "bad" "" "" ;;
    esac
}

# Map ISO-2 country code to Smart Regional Unlock Suite
resolve_region_suite() {
    local cc="${1^^}"
    if [[ "$REGION_OPT" != "auto" ]]; then
        case "${REGION_OPT,,}" in
            none|off|skip) echo "NONE" ;;
            us|na|ca) echo "US" ;;
            jp) echo "JP" ;;
            tw) echo "TW" ;;
            hk|mo) echo "HK" ;;
            sg|sea|my|th|id|vn|ph) echo "SG" ;;
            kr) echo "KR" ;;
            gb|uk) echo "GB" ;;
            de|fr|eu|nl|it|es|ch|at|se) echo "EU_${cc:-DE}" ;;
            au|nz|oce) echo "AU" ;;
            cn) echo "CN" ;;
            *) echo "US" ;;
        esac
        return
    fi

    case "$cc" in
        US|CA|MX) echo "US" ;;
        JP) echo "JP" ;;
        TW) echo "TW" ;;
        HK|MO) echo "HK" ;;
        SG|MY|TH|ID|VN|PH) echo "SG" ;;
        KR) echo "KR" ;;
        GB) echo "GB" ;;
        DE|AT|CH) echo "EU_DE" ;;
        FR|BE|LU) echo "EU_FR" ;;
        NL|IT|ES|PT|SE|NO|FI|DK|IE|PL|CZ|RO|HU|BG|GR|UA) echo "EU_GEN" ;;
        AU|NZ) echo "AU" ;;
        CN) echo "CN" ;;
        *) echo "GEN" ;;
    esac
}

run_regional_suite() {
    local stack="$1" suite="$2" dir="$3"
    REG_KEYS=()
    REG_LABELS=()
    REG_SUITE_TITLE=""

    reg_domain_for_key() {
        case "$1" in
            hbomax)    echo "www.max.com" ;;
            hulu_us)   echo "www.hulu.com" ;;
            peacock)   echo "www.peacocktv.com" ;;
            paramount) echo "www.paramountplus.com" ;;
            discovery) echo "global-prod.disco-api.com" ;;
            amcplus)   echo "www.amcplus.com" ;;
            sling)     echo "www.sling.com" ;;
            fubo)      echo "api.fubo.tv" ;;
            tubi)      echo "tubitv.com" ;;
            plutotv)   echo "pluto.tv" ;;
            philo)     echo "www.philo.com" ;;
            britbox)   echo "www.britbox.com" ;;
            abema)     echo "api.abema.io" ;;
            dmmtv)     echo "api.beacon.dmm.com" ;;
            dmm)       echo "www.dmm.co.jp" ;;
            hulujp)    echo "id.hulu.jp" ;;
            tver)      echo "playback.api.streaks.jp" ;;
            lemino)    echo "if.lemino.docomo.ne.jp" ;;
            fod)       echo "geocontrol1.stream.ne.jp" ;;
            telasa)    echo "www.telasa.jp" ;;
            niconico)  echo "www.nicovideo.jp" ;;
            radiko)    echo "radiko.jp" ;;
            rakutenjp) echo "api-live.tv.rakuten.co.jp" ;;
            bilitw|bilihk|bilicn) echo "api.bilibili.com" ;;
            kktv)      echo "api.kktv.me" ;;
            litv)      echo "www.litv.tv" ;;
            myvideo)   echo "www.myvideo.net.tw" ;;
            hami)      echo "hamivideo.hinet.net" ;;
            fgtv)      echo "api2.4gtv.tv" ;;
            catchplay) echo "sunapi.catchplay.com" ;;
            iqiyi)     echo "www.iq.com" ;;
            viucom)    echo "www.viu.com" ;;
            viutv)     echo "api.viu.now.com" ;;
            mytvsuper) echo "www.mytvsuper.com" ;;
            nowtv)     echo "webtvapi.now.com" ;;
            tvbany)    echo "uapisfm.tvbanywhere.com.sg" ;;
            bglobal)   echo "api.bilibili.tv" ;;
            mewatch)   echo "cdn.mewatch.sg" ;;
            wavve)     echo "apis.wavve.com" ;;
            tving)     echo "api.tving.com" ;;
            kbs)       echo "cfpwwwapi.kbs.co.kr" ;;
            navertv)   echo "creatorhub-api.naver.com" ;;
            soop)      echo "vod.sooplive.co.kr" ;;
            bbc)       echo "open.live.bbc.co.uk" ;;
            itvx)      echo "magni.itv.com" ;;
            channel4)  echo "www.channel4.com" ;;
            channel5)  echo "www.channel5.com" ;;
            skyuk)     echo "ovp.nowtv.com" ;;
            zdf)       echo "api.zdf.de" ;;
            joyn)      echo "api.joyn.de" ;;
            skyde)     echo "sky.de" ;;
            arte)      echo "api.arte.tv" ;;
            skyshow)   echo "www.skyshowtime.com" ;;
            canalplus) echo "boutique-tunnel.canalplus.com" ;;
            molotov)   echo "fapi.molotov.tv" ;;
            raiplay)   echo "mediapolisvod.rai.it" ;;
            binge)     echo "startup.core.indazn.com" ;;
            sbs)       echo "www.sbs.com.au" ;;
            abciview)  echo "api.iview.abc.net.au" ;;
            ninenow)   echo "login.nine.com.au" ;;
            tenplay)   echo "10play.com.au" ;;
            *)         echo "" ;;
        esac
    }

    add_reg_item() {
        local k="$1" lbl="$2" fn="$3"
        local dom
        dom=$(reg_domain_for_key "$k")
        REG_KEYS+=("$k")
        REG_LABELS+=("$lbl")
        (
            "$fn" "$stack" "$dir/reg_$k"
            if [[ -n "$dom" && -f "$dir/reg_$k" ]]; then
                local st reg mth ext
                IFS='|' read -r st reg mth ext <"$dir/reg_$k"
                if [[ -z "$mth" && "$st" =~ ^(yes|org|web|app|idc|limited|cn|noprem)$ ]]; then
                    mth=$(check_dns_unlock_method "$dom")
                    write_media_res "$dir/reg_$k" "$st" "$reg" "$mth" "$ext"
                fi
            fi
        ) &
    }

    case "$suite" in
        NONE)
            return 0 ;;
        US)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="North America (US/CA)" || REG_SUITE_TITLE="北美区 (US/CA)"
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "hulu_us" "Hulu" probe_reg_hulu_us
            add_reg_item "peacock" "Peacock" probe_reg_peacock
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "amcplus" "AMC+" probe_reg_amcplus
            add_reg_item "sling" "Sling TV" probe_reg_sling
            add_reg_item "fubo" "Fubo TV" probe_reg_fubo
            add_reg_item "tubi" "Tubi TV" probe_reg_tubi
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            add_reg_item "philo" "Philo" probe_reg_philo
            add_reg_item "britbox" "BritBox" probe_reg_britbox
            ;;
        JP)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Japan (JP)" || REG_SUITE_TITLE="日本区 (JP)"
            add_reg_item "abema" "AbemaTV" probe_reg_abema
            add_reg_item "dmmtv" "DMM TV" probe_reg_dmmtv
            add_reg_item "dmm" "DMM" probe_reg_dmm
            add_reg_item "hulujp" "Hulu JP" probe_reg_hulujp
            add_reg_item "tver" "TVer" probe_reg_tver
            add_reg_item "lemino" "Lemino" probe_reg_lemino
            add_reg_item "fod" "FOD" probe_reg_fod
            add_reg_item "telasa" "Telasa" probe_reg_telasa
            add_reg_item "niconico" "Niconico" probe_reg_niconico
            add_reg_item "radiko" "Radiko" probe_reg_radiko
            add_reg_item "rakutenjp" "Rakuten" probe_reg_rakuten_jp
            ;;
        TW)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Taiwan (TW)" || REG_SUITE_TITLE="台湾区 (TW)"
            add_reg_item "bilitw" "BiliTW" probe_reg_bili_tw
            add_reg_item "kktv" "KKTV" probe_reg_kktv
            add_reg_item "litv" "LiTV" probe_reg_litv
            add_reg_item "myvideo" "MyVideo" probe_reg_myvideo
            add_reg_item "hami" "HamiVid" probe_reg_hami
            add_reg_item "fgtv" "4GTV" probe_reg_4gtv
            add_reg_item "catchplay" "CatchPly" probe_reg_catchplay
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "iqiyi" "iQIYI" probe_reg_iqiyi
            ;;
        HK)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Hong Kong / Macau (HK/MO)" || REG_SUITE_TITLE="港澳区 (HK/MO)"
            add_reg_item "bilihk" "BiliHK" probe_reg_bili_hkmctw
            add_reg_item "viucom" "Viu.com" probe_reg_viucom
            add_reg_item "viutv" "Viu.TV" probe_reg_viutv
            add_reg_item "mytvsuper" "MyTVSupr" probe_reg_mytvsuper
            add_reg_item "nowtv" "Now TV" probe_reg_nowtv
            add_reg_item "tvbany" "TVBAny+" probe_reg_tvbanywhere
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "iqiyi" "iQIYI" probe_reg_iqiyi
            ;;
        SG)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Southeast Asia (SG/SEA)" || REG_SUITE_TITLE="东南亚区 (SG/SEA)"
            add_reg_item "bglobal" "B-Global" probe_reg_bglobal
            add_reg_item "mewatch" "MeWatch" probe_reg_mewatch
            add_reg_item "viucom" "Viu.com" probe_reg_viucom
            add_reg_item "catchplay" "CatchPly" probe_reg_catchplay
            add_reg_item "tvbany" "TVBAny+" probe_reg_tvbanywhere
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "iqiyi" "iQIYI" probe_reg_iqiyi
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            ;;
        KR)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="South Korea (KR)" || REG_SUITE_TITLE="韩国区 (KR)"
            add_reg_item "wavve" "Wavve" probe_reg_wavve
            add_reg_item "tving" "Tving" probe_reg_tving
            add_reg_item "kbs" "KBS" probe_reg_kbs
            add_reg_item "navertv" "NaverTV" probe_reg_navertv
            add_reg_item "soop" "SOOP" probe_reg_soop
            add_reg_item "iqiyi" "iQIYI" probe_reg_iqiyi
            ;;
        GB)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="United Kingdom (GB)" || REG_SUITE_TITLE="英国区 (GB)"
            add_reg_item "bbc" "BBCiPlyr" probe_reg_bbc
            add_reg_item "itvx" "ITVX" probe_reg_itvx
            add_reg_item "channel4" "Channel4" probe_reg_channel4
            add_reg_item "channel5" "Channel5" probe_reg_channel5
            add_reg_item "skyuk" "Sky/NOW" probe_reg_sky_uk
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            ;;
        EU_DE)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Europe / DACH (DE/AT/CH)" || REG_SUITE_TITLE="欧洲德语区 (DE/AT/CH)"
            add_reg_item "zdf" "ZDF" probe_reg_zdf
            add_reg_item "joyn" "Joyn" probe_reg_joyn
            add_reg_item "skyde" "Sky DE" probe_reg_sky_de
            add_reg_item "arte" "ARTE" probe_reg_arte
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "skyshow" "SkyShow" probe_reg_skyshowtime
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            ;;
        EU_FR)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Europe / France (FR)" || REG_SUITE_TITLE="欧洲法语区 (FR)"
            add_reg_item "canalplus" "Canal+" probe_reg_canalplus
            add_reg_item "molotov" "Molotov" probe_reg_molotov
            add_reg_item "arte" "ARTE" probe_reg_arte
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            ;;
        EU_*)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Europe (EU)" || REG_SUITE_TITLE="欧洲区 (EU)"
            add_reg_item "skyshow" "SkyShow" probe_reg_skyshowtime
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "arte" "ARTE" probe_reg_arte
            add_reg_item "raiplay" "RaiPlay" probe_reg_raiplay
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            ;;
        AU)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Oceania (AU/NZ)" || REG_SUITE_TITLE="大洋洲区 (AU/NZ)"
            add_reg_item "binge" "Binge" probe_reg_binge
            add_reg_item "sbs" "SBS AU" probe_reg_sbs
            add_reg_item "abciview" "ABCiView" probe_reg_abciview
            add_reg_item "ninenow" "9Now" probe_reg_9now
            add_reg_item "tenplay" "10 play" probe_reg_10play
            add_reg_item "britbox" "BritBox" probe_reg_britbox
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "tvbany" "TVBAny+" probe_reg_tvbanywhere
            ;;
        CN)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="Mainland China (CN)" || REG_SUITE_TITLE="中国大陆区 (CN)"
            add_reg_item "bilicn" "BiliCN" probe_reg_bili_cn
            ;;
        *)
            [[ "$LANG_CODE" == "en" ]] && REG_SUITE_TITLE="International" || REG_SUITE_TITLE="通用跨区"
            add_reg_item "hbomax" "HBO Max" probe_reg_hbomax
            add_reg_item "discovery" "Discover" probe_reg_discovery
            add_reg_item "paramount" "Paramnt+" probe_reg_paramount
            add_reg_item "plutotv" "Pluto TV" probe_reg_plutotv
            add_reg_item "tvbany" "TVBAny+" probe_reg_tvbanywhere
            ;;
    esac
    wait
}

# ==============================================================================
# Stage 4: Mail Port 25 & Parallel DNSBL Blacklist Check
# ==============================================================================
DNSBL_SERVERS=(
    "zen.spamhaus.org"
    "bl.spamcop.net"
    "b.barracudacentral.org"
    "dnsbl.sorbs.net"
    "spam.dnsbl.sorbs.net"
    "cbl.abuseat.org"
    "dnsbl.dronebl.org"
    "psbl.surriel.com"
    "bl.blocklist.de"
    "dnsbl-1.uceprotect.net"
    "dnsbl-2.uceprotect.net"
    "dnsbl-3.uceprotect.net"
    "db.wpbl.info"
    "ix.dnsbl.manitu.net"
    "all.s5h.net"
    "bl.0spam.org"
    "rbl.interserver.net"
    "ubl.unsubscore.com"
    "dnsbl.spfbl.net"
    "bl.nordspam.com"
    "black.junkemailfilter.com"
    "truncate.gbudb.net"
    "rbl.efnetrbl.org"
    "tor.dan.me.uk"
    "bl.spameatingmonkey.net"
    "backscatter.spameatingmonkey.net"
    "dnsbl.justspam.org"
    "rbl.abuse.ro"
    "bl.mailspike.net"
    "z.mailspike.net"
    "bl.score.senderscore.com"
    "korea.services.net"
    "rbl.megarbl.net"
    "dnsbl.zapbl.net"
    "bl.suomispam.net"
    "bl.fmb.la"
)

# RFC 5782-verified IPv6-capable DNSBL zones (tested against ::ffff:127.0.0.2 test vector)
DNSBL_SERVERS_V6=(
    "zen.spamhaus.org"
    "bl.spamcop.net"
    "b.barracudacentral.org"
    "dnsbl.dronebl.org"
    "bl.blocklist.de"
    "dnsbl-1.uceprotect.net"
    "dnsbl-3.uceprotect.net"
    "all.s5h.net"
    "rbl.interserver.net"
    "dnsbl.spfbl.net"
    "bl.nordspam.com"
    "black.junkemailfilter.com"
    "bl.ipv6.spameatingmonkey.net"
    "dnsbl.justspam.org"
    "rbl.abuse.ro"
    "z.mailspike.net"
    "dnsbl.zapbl.net"
)

MAIL_PROVIDERS=(
    "Gmail:gmail.com:gmail-smtp-in.l.google.com"
    "Outlook:outlook.com:outlook-com.olc.protection.outlook.com"
    "Yahoo:yahoo.com:mta5.am0.yahoodns.net"
    "Apple:icloud.com:mx01.mail.icloud.com"
    "Proton:proton.me:mail.protonmail.ch"
    "Fastmail:fastmail.com:in1-smtp.messagingengine.com"
    "GMX:gmx.com:mx00.emig.gmx.net"
    "MailRU:mail.ru:mxs.mail.ru"
    "QQ:qq.com:mx3.qq.com"
    "163:163.com:163mx01.mxmail.netease.com"
)

# Real non-intrusive ESMTP handshake via curl smtp:// (ephemeral source port, respects greet-pause, zero nc needed)
smtp_handshake() {
    local stack="$1" proto="$2" host="$3" port="$4" ehlo="$5"
    local out_txt
    out_txt=$(curl_s "$stack" "${proto}://${host}:${port}/${ehlo}" -v --connect-timeout 4 --max-time 6 -X "NOOP" 2>&1 || true)

    # Pure Bash /dev/tcp fallback if local curl lacks smtp protocol support (direct mode only)
    if [[ "$out_txt" == *"Protocol"*"not supported"* && -z "$RAW_PROXY" && "$proto" == "smtp" ]]; then
        out_txt=$(timeout 5 bash -c "
            exec 3<>/dev/tcp/${host}/${port} 2>/dev/null || exit 1
            IFS= read -r -t 3 b <&3 || true
            echo \"< \$b\"
            printf 'EHLO %s\r\nQUIT\r\n' '${ehlo}' >&3
            while IFS= read -r -t 2 ln <&3; do
                echo \"< \$ln\"
                [[ \"\$ln\" =~ ^[245][0-9][0-9][[:space:]] ]] && break
            done
            exec 3>&-
        " 2>/dev/null || true)
    fi

    if [[ "$out_txt" =~ \<[[:space:]]250([-[:space:]]) ]]; then
        echo "ok"
    elif [[ "$out_txt" =~ \<[[:space:]](421|450|451|452|550|553|554)([-[:space:]]) ]]; then
        echo "reject"
    elif [[ "$out_txt" =~ \<[[:space:]]220([-[:space:]]) ]]; then
        echo "ok"
    elif [[ "${out_txt,,}" =~ (socks5|not\ allowed\ by\ ruleset|proxy\ CONNECT\ aborted|received\ HTTP\ code\ 403\ from\ proxy) ]]; then
        echo "proxy_deny"
    else
        echo "block"
    fi
}

probe_mail_and_dnsbl() {
    local stack="$1" ip="$2" ptr="$3" dir="$4"
    if [[ $SKIP_MAIL -eq 1 ]]; then
        echo "skip" >"$dir/mail_local"
        return 0
    fi

    local ehlo_host="mail-probe.example.org"
    if [[ -n "$ptr" && "$ptr" =~ ^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        ehlo_host="${ptr%.}"
    fi

    # Record local :25 inbound listener status (informational only — NEVER blocks outbound testing!)
    if [[ -z "$RAW_PROXY" ]] && command -v ss >/dev/null 2>&1; then
        if ss -tln 2>/dev/null | grep -qE '(:25|\.25)[[:space:]]'; then
            echo "1" >"$dir/mail_listen"
        fi
    fi

    # 1. Outbound Port 25 MX Delivery & Submission Ports (587/465)
    # Works in direct mode AND via SOCKS5 proxy; skipped only for HTTP/HTTPS proxy
    if [[ -n "$RAW_PROXY" && $PROXY_IS_SOCKS -eq 0 ]]; then
        echo "http_proxy" >"$dir/mail_local"
    else
        local entry
        for entry in "${MAIL_PROVIDERS[@]}"; do
            local name dom fb_mx
            IFS=':' read -r name dom fb_mx <<<"$entry"
            (
                local mx=""
                if command -v dig >/dev/null 2>&1; then
                    mx=$(dig +short +time=2 +tries=1 MX "$dom" 2>/dev/null | sort -n | awk 'NR==1{print $2}')
                    mx="${mx%.}"
                fi
                [[ -z "$mx" ]] && mx="$fb_mx"
                local st="block"
                if [[ -n "$mx" ]]; then
                    st=$(smtp_handshake "$stack" "smtp" "$mx" "25" "$ehlo_host")
                fi
                echo "$st" >"$dir/smtp_$name"
            ) &
        done
    fi

    # 2. Mail rDNS / FCrDNS (Forward-Confirmed reverse DNS) validation
    (
        if [[ -z "$ptr" ]]; then
            echo "missing|" >"$dir/mail_fcrdns"
        else
            local clean_ptr="${ptr%.}" fwd_ips="" matched=0 is_dyn=0
            if [[ "${clean_ptr,,}" =~ (dynamic|dhcp|pool|broadband|adsl|cable|pppoe|in-addr\.arpa|ip6\.arpa) ]]; then
                is_dyn=1
            fi
            if command -v dig >/dev/null 2>&1; then
                if [[ "$stack" == "6" ]]; then
                    fwd_ips=$(dig +short +time=2 +tries=1 AAAA "$clean_ptr" 2>/dev/null || true)
                else
                    fwd_ips=$(dig +short +time=2 +tries=1 A "$clean_ptr" 2>/dev/null || true)
                fi
            elif command -v getent >/dev/null 2>&1; then
                fwd_ips=$(getent ahosts "$clean_ptr" 2>/dev/null | awk '{print $1}' || true)
            fi
            local fip
            for fip in $fwd_ips; do
                if [[ "${fip,,}" == "${ip,,}" ]]; then
                    matched=1
                    break
                fi
            done
            if [[ $matched -eq 1 && $is_dyn -eq 0 ]]; then
                echo "pass|$clean_ptr" >"$dir/mail_fcrdns"
            elif [[ $matched -eq 1 && $is_dyn -eq 1 ]]; then
                echo "dyn|$clean_ptr" >"$dir/mail_fcrdns"
            elif [[ $is_dyn -eq 1 ]]; then
                echo "mismatch_dyn|$clean_ptr" >"$dir/mail_fcrdns"
            else
                echo "mismatch|$clean_ptr" >"$dir/mail_fcrdns"
            fi
        fi
    ) &

    # 3. External Mail IP Reputation Websites & Authoritative DNSBL (Dual-Stack IPv4 + IPv6)
    local rev_ip=""
    local -a active_dnsbls=()
    if [[ "$stack" == "4" ]]; then
        rev_ip=$(awk -F. '{printf "%s.%s.%s.%s", $4, $3, $2, $1}' <<<"$ip")
        active_dnsbls=("${DNSBL_SERVERS[@]}")
    elif [[ "$stack" == "6" ]]; then
        local cym_q6
        cym_q6=$(build_cymru_origin_qname "$ip")
        rev_ip="${cym_q6%.origin6.asn.cymru.com}"
        active_dnsbls=("${DNSBL_SERVERS_V6[@]}")
    fi

    if [[ -n "$rev_ip" ]]; then
        # 3a. MXToolbox Cloud Blacklist API (~60 mail RBLs; supports IPv4 & IPv6)
        (
            local mxt_tok mxt_html ok_cnt list_cnt list_names
            mxt_tok=$(curl_aux -4 -fsS --max-time 4 "https://mxtoolbox.com/api/v1/user" -A "$UA_CHROME" | jq -r '.TempAuthKey // empty' 2>/dev/null || true)
            if [[ -n "$mxt_tok" ]]; then
                mxt_html=$(curl_aux -4 -fsS --max-time 7 -G "https://mxtoolbox.com/api/v1/Lookup" \
                    --data-urlencode "command=blacklist" \
                    --data-urlencode "argument=${ip}" \
                    --data-urlencode "resultIndex=1" \
                    --data-urlencode "disableRhsbl=true" \
                    --data-urlencode "format=2" \
                    -H "TempAuthorization: $mxt_tok" -A "$UA_CHROME" | jq -r '.HTML_Value // empty' 2>/dev/null || true)
                if [[ -n "$mxt_html" ]]; then
                    ok_cnt=$(printf '%s' "$mxt_html" | grep -oE 'alt=.Status Ok.' | wc -l | tr -d ' ')
                    list_cnt=$(printf '%s' "$mxt_html" | grep -o '&nbsp;LISTED</td>' | wc -l | tr -d ' ')
                    list_names=$(printf '%s' "$mxt_html" | grep -oE '&nbsp;LISTED</td><td[^>]*><span class="bld_name">[^<]+' | sed -E 's/.*>//' | paste -sd ',' - || true)
                    local tot=$((ok_cnt + list_cnt))
                    if ((tot > 0)); then
                        echo "${list_cnt}|${tot}|${list_names}" >"$dir/web_mxtoolbox"
                    fi
                fi
            fi
        ) &

        # 3b. Blocklist.de Abuse/Mail Server Attack API (supports IPv4 & IPv6)
        (
            local blde att rep
            blde=$(curl_aux -4 -fsS --max-time 5 -G "https://api.blocklist.de/api.php" --data-urlencode "ip=${ip}")
            if [[ "$blde" == *"attacks:"* ]]; then
                att=$(printf '%s' "$blde" | grep -oE 'attacks:[[:space:]]*[0-9]+' | grep -oE '[0-9]+' | head -n 1)
                rep=$(printf '%s' "$blde" | grep -oE 'reports:[[:space:]]*[0-9]+' | grep -oE '[0-9]+' | head -n 1)
                echo "${att:-0}|${rep:-0}" >"$dir/web_blocklistde"
            fi
        ) &

        # 3c. StopForumSpam API (supports IPv4 & IPv6)
        (
            local sfs app freq
            sfs=$(curl_aux -4 -fsS --max-time 5 -G "https://api.stopforumspam.org/api" --data-urlencode "ip=${ip}" --data-urlencode "json=")
            if [[ -n "$sfs" && "$sfs" == *'"success":1'* ]]; then
                app=$(jq -r '.ip.appears // 0' <<<"$sfs" 2>/dev/null || echo "0")
                freq=$(jq -r '.ip.frequency // 0' <<<"$sfs" 2>/dev/null || echo "0")
                echo "${app}|${freq}" >"$dir/web_sfs"
            fi
        ) &

        # 3d. Spamhaus Direct Authoritative NS Query (bypasses 8.8.8.8/1.1.1.1 open-resolver block) + RFC 5782 DNSBLs
        if command -v dig >/dev/null 2>&1; then
            (
                local sh_ans
                sh_ans=$(dig +short +time=2 +tries=1 @a.gns.spamhaus.org "${rev_ip}.zen.spamhaus.org" A 2>/dev/null | grep -E '^127\.0\.0\.' | tr '\n' ',' | sed 's/,$//' || true)
                if [[ -z "$sh_ans" ]]; then
                    echo "clean|" >"$dir/web_spamhaus"
                    echo "clean|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org"
                else
                    local -a tags=()
                    local is_sbl_xbl=0
                    [[ "$sh_ans" == *"127.0.0.2"* ]] && { tags+=("SBL"); is_sbl_xbl=1; }
                    [[ "$sh_ans" == *"127.0.0.3"* ]] && { tags+=("CSS"); is_sbl_xbl=1; }
                    [[ "$sh_ans" =~ 127\.0\.0\.[4-7] ]] && { tags+=("XBL"); is_sbl_xbl=1; }
                    [[ "$sh_ans" =~ 127\.0\.0\.1[01] ]] && tags+=("PBL")
                    local tag_str
                    tag_str=$(IFS='+'; echo "${tags[*]}")
                    if [[ $is_sbl_xbl -eq 1 ]]; then
                        echo "listed|${tag_str:-ZEN}" >"$dir/web_spamhaus"
                        echo "listed|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org"
                    else
                        echo "pbl|${tag_str:-PBL}" >"$dir/web_spamhaus"
                        echo "marked|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org"
                    fi
                fi
            ) &

            local bl
            for bl in "${active_dnsbls[@]}"; do
                bl="${bl// /}"
                [[ -z "$bl" || "$bl" == "zen.spamhaus.org" ]] && continue
                (
                    local ans
                    ans=$(dig +short +time=2 +tries=1 "${rev_ip}.${bl}" A 2>/dev/null | head -n 1)
                    if [[ "$ans" =~ ^127\.255\.255\. ]]; then
                        : # Open resolver query refused — omit from active count
                    elif [[ -z "$ans" ]]; then
                        echo "clean|$bl" >"$dir/bl_${bl}"
                    elif [[ "$ans" == "127.0.0.2" ]]; then
                        echo "listed|$bl" >"$dir/bl_${bl}"
                    elif [[ "$ans" =~ ^127\. ]]; then
                        echo "marked|$bl" >"$dir/bl_${bl}"
                    else
                        echo "clean|$bl" >"$dir/bl_${bl}"
                    fi
                ) &
            done
        fi
    fi
    wait

    # Summarize overall Port 25 outbound status from MX handshake results
    if [[ ! -f "$dir/mail_local" ]]; then
        local n_ok=0 n_rej=0 n_px=0 entry name st
        for entry in "${MAIL_PROVIDERS[@]}"; do
            name="${entry%%:*}"
            st=""
            [[ -f "$dir/smtp_$name" ]] && st=$(cat "$dir/smtp_$name")
            case "$st" in
                ok)         ((n_ok++)) ;;
                reject)     ((n_rej++)) ;;
                proxy_deny) ((n_px++)) ;;
            esac
        done
        if ((n_ok > 0)); then
            echo "ok" >"$dir/mail_local"
        elif ((n_rej > 0)); then
            echo "reject" >"$dir/mail_local"
        elif ((n_px > 0)) && [[ -n "$RAW_PROXY" ]]; then
            echo "proxy_deny" >"$dir/mail_local"
        else
            echo "block" >"$dir/mail_local"
        fi
    fi
}

# ==============================================================================
# Score Bar Renderer (xykt/IPQuality Visual Style)

inspect_ip() {
    local ip="$1" stack="$2" quiet_buf="${3:-0}"
    local dir="$WORK_ROOT/run_v${stack}"
    mkdir -p "$dir"

    local ip_masked ip_disp
    ip_masked=$(mask_ip "$ip")
    if [[ $FULL_IP -eq 1 ]]; then
        ip_disp="$ip"
    else
        ip_disp="$ip_masked"
    fi

    # ---------------- Stage 1 + 2 (Concurrent): Databases, RIR & Global Media/AI ----------------
    ((quiet_buf == 0)) && start_spinner "$ip_disp" "${L[prog_db]}" 25
    probe_db_ippure "$stack" "$ip" "$dir/ippure" &
    probe_db_ipforai "$stack" "$ip" "$dir/ipforai" &
    probe_db_iplark_ptr "$ip" "$dir/iplark" &
    probe_db_ipregistry "$stack" "$ip" "$dir/ipregistry" &
    probe_db_scamalytics "$stack" "$ip" "$dir/scamalytics" &
    probe_db_ipinfo "$stack" "$ip" "$dir/ipinfo" &
    probe_db_ipwhois "$stack" "$ip" "$dir/ipwhois" &
    probe_db_ipquery "$ip" "$dir/ipquery" &
    probe_db_ipapi_com "$ip" "$dir/ipapicom" &
    probe_authoritative_rir "$ip" "$dir/pfxhist" &

    probe_media_tiktok "$stack" "$dir/m_tiktok" &
    probe_media_disney "$stack" "$dir/m_disney" &
    probe_media_netflix "$stack" "$dir/m_netflix" &
    probe_media_youtube "$stack" "$dir/m_youtube" &
    probe_media_amazon "$stack" "$dir/m_amazon" &
    probe_media_spotify "$stack" "$dir/m_spotify" &
    probe_media_reddit "$stack" "$dir/m_reddit" &

    probe_ai_chatgpt "$stack" "$dir/a_chatgpt" &
    probe_ai_claude "$stack" "$dir/a_claude" &
    probe_ai_gemini "$stack" "$dir/a_gemini" &
    probe_ai_grok "$stack" "$dir/a_grok" &
    probe_ai_meta "$stack" "$dir/a_meta" &

    probe_web_google_search "$stack" "$dir/w_google" &
    probe_web_cloudflare_edge "$stack" "$dir/w_cf" &
    probe_web_wikipedia_block "$stack" "$ip" "$dir/w_wiki" &
    wait

    # Determine consensus Country Code for Smart Regional Unlock & PTR for SMTP/FCrDNS
    local fb_cc="" cc_primary=""
    fb_cc=$(kv_get "$dir/ipforai" "cc")
    [[ -z "$fb_cc" ]] && fb_cc=$(kv_get "$dir/ippure" "cc")
    cc_primary=$(resolve_consensus_geo_cc "$fb_cc" \
        "$(kv_get "$dir/ipinfo" "cc")" \
        "$(kv_get "$dir/ipregistry" "cc")" \
        "$(kv_get "$dir/scamalytics" "cc")" \
        "$(kv_get "$dir/ipwhois" "cc")" \
        "$(kv_get "$dir/ipapicom" "cc")" \
        "$(kv_get "$dir/ipquery" "cc")")

    local suite
    suite=$(resolve_region_suite "$cc_primary")

    local ptr
    ptr=$(kv_get "$dir/ipforai" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/iplark" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/ipregistry" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/ipapicom" "ptr")

    # ---------------- Stage 3 + 4 (Concurrent): Smart Regional Unlock + Mail & DNSBL ----------------
    local mail_pid=""
    if [[ $SKIP_MAIL -eq 0 ]]; then
        ((quiet_buf == 0)) && start_spinner "$ip_disp" "${L[prog_mail]}" 78
        probe_mail_and_dnsbl "$stack" "$ip" "$ptr" "$dir" &
        mail_pid=$!
    fi

    if [[ "$suite" != "NONE" ]]; then
        ((quiet_buf == 0 && SKIP_MAIL == 1)) && start_spinner "$ip_disp" "${L[prog_reg]} ($cc_primary)" 72
        run_regional_suite "$stack" "$suite" "$dir"
    else
        REG_KEYS=()
        REG_LABELS=()
        REG_SUITE_TITLE=""
    fi

    [[ -n "$mail_pid" ]] && { wait "$mail_pid" 2>/dev/null || true; }
    ((quiet_buf == 0)) && stop_spinner

    # ---------------- Aggregate Basic Info ----------------
    local asn org lat lon post tz cc reg_cc city_str country_name reg_name dms map_url
    local geo_c1 geo_c2 geo_r1 geo_r2 geo_co
    geo_c1=$(kv_get "$dir/ipforai" "city_en")
    geo_c2=$(kv_get "$dir/ippure" "city")
    geo_r1=$(kv_get "$dir/ipforai" "region_en")
    geo_r2=$(kv_get "$dir/ippure" "region")
    geo_co=$(kv_get "$dir/ipforai" "country_en")

    local ip_oct3=""
    if [[ "$ip" =~ ^[0-9]+\.[0-9]+\.([0-9]+)\. ]]; then
        ip_oct3="${BASH_REMATCH[1]}"
    fi

    is_bad_org_name() {
        local raw_v="$1"
        local v="${raw_v,,}"
        v=$(printf '%s' "$v" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
        [[ ${#v} -lt 2 || "$v" =~ ^(null|unknown|-|as|asn|n/a|na|none|nil|tbd|private|reserved|as-?[0-9]+)$ ]] && return 0
        [[ -n "$geo_c1" && "$v" == "${geo_c1,,}" ]] && return 0
        [[ -n "$geo_c2" && "$v" == "${geo_c2,,}" ]] && return 0
        [[ -n "$geo_r1" && "$v" == "${geo_r1,,}" ]] && return 0
        [[ -n "$geo_r2" && "$v" == "${geo_r2,,}" ]] && return 0
        [[ -n "$geo_co" && "$v" == "${geo_co,,}" ]] && return 0
        # Reject single-token WHOIS handles (e.g. ORG-XX-123, NET1) or strings leaking the masked 3rd octet
        if [[ $FULL_IP -eq 0 ]]; then
            [[ "$raw_v" =~ ^[A-Za-z0-9]+(-[A-Za-z0-9]+)+$ ]] && return 0
            [[ -n "$ip_oct3" && "$raw_v" =~ (^|[^0-9])${ip_oct3}([^0-9]|$) ]] && return 0
        fi
        case "$v" in
            tokyo|osaka|hong\ kong|singapore|london|frankfurt|amsterdam|seoul|taipei|sydney|paris|new\ york|los\ angeles|san\ jose|dallas|chicago|miami|seattle|customer|customer\ prefix|end\ user|end-user|allocated*|assigned*|subnet|static|dynamic|broadband|proxy-registered*)
                return 0 ;;
        esac
        return 1
    }

    asn=$(kv_get "$dir/pfxhist" "auth_asn")
    [[ -z "$asn" ]] && asn=$(kv_get "$dir/ipforai" "asn")
    [[ -z "$asn" ]] && asn=$(kv_get "$dir/ippure" "asn")
    org=""
    local rdap_as_org ripe_as_org org_cand
    rdap_as_org=$(kv_get "$dir/pfxhist" "rdap_as_org")
    ripe_as_org=$(kv_get "$dir/pfxhist" "ripe_as_org")
    for org_cand in \
        "$rdap_as_org" \
        "$ripe_as_org" \
        "$(kv_get "$dir/ipforai" "as_org")" \
        "$(kv_get "$dir/ippure" "org")" \
        "$(kv_get "$dir/ipforai" "org")"; do
        if ! is_bad_org_name "$org_cand"; then
            org="$org_cand"
            break
        fi
    done

    cc="$cc_primary"
    local rir_cc rdap_cc w_cc sub_reg_cc reg_disp=""
    rir_cc=$(kv_get "$dir/pfxhist" "rir_cc")
    rdap_cc=$(kv_get "$dir/pfxhist" "rdap_cc")
    w_cc=$(kv_get "$dir/pfxhist" "w_cc")
    sub_reg_cc="${rdap_cc:-$w_cc}"
    [[ "$sub_reg_cc" == "EU" || "$sub_reg_cc" == "ZZ" ]] && sub_reg_cc=""
    if [[ "$rir_cc" == "EU" || "$rir_cc" == "ZZ" ]]; then
        rir_cc="$sub_reg_cc"
    fi
    reg_cc="${rir_cc:-$sub_reg_cc}"
    [[ -z "$reg_cc" ]] && reg_cc=$(kv_get "$dir/ipforai" "reg_cc")
    [[ -z "$reg_cc" ]] && reg_cc="$cc"

    local region_disp="" city_disp="" geo_tuple=""
    geo_tuple=$(
        {
            printf 'ipinfo|1.4|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ipinfo" "cc")" "$(kv_get "$dir/ipinfo" "region")" "$(kv_get "$dir/ipinfo" "city")" \
                "$(kv_get "$dir/ipinfo" "post")" "$(kv_get "$dir/ipinfo" "lat")" "$(kv_get "$dir/ipinfo" "lon")" "$(kv_get "$dir/ipinfo" "tz")"
            printf 'ipregistry|1.3|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ipregistry" "cc")" "$(kv_get "$dir/ipregistry" "region")" "$(kv_get "$dir/ipregistry" "city")" \
                "$(kv_get "$dir/ipregistry" "post")" "$(kv_get "$dir/ipregistry" "lat")" "$(kv_get "$dir/ipregistry" "lon")" "$(kv_get "$dir/ipregistry" "tz")"
            printf 'ippure|1.2|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ippure" "cc")" "$(kv_get "$dir/ippure" "region")" "$(kv_get "$dir/ippure" "city")" \
                "$(kv_get "$dir/ippure" "post")" "$(kv_get "$dir/ippure" "lat")" "$(kv_get "$dir/ippure" "lon")" "$(kv_get "$dir/ippure" "tz")"
            printf 'ipapicom|1.1|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ipapicom" "cc")" "$(kv_get "$dir/ipapicom" "region")" "$(kv_get "$dir/ipapicom" "city")" \
                "$(kv_get "$dir/ipapicom" "post")" "$(kv_get "$dir/ipapicom" "lat")" "$(kv_get "$dir/ipapicom" "lon")" "$(kv_get "$dir/ipapicom" "tz")"
            printf 'ipquery|1.0|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ipquery" "cc")" "$(kv_get "$dir/ipquery" "region")" "$(kv_get "$dir/ipquery" "city")" \
                "$(kv_get "$dir/ipquery" "post")" "$(kv_get "$dir/ipquery" "lat")" "$(kv_get "$dir/ipquery" "lon")" "$(kv_get "$dir/ipquery" "tz")"
            printf 'ipwhois|1.0|%s|%s|%s|%s|%s|%s|%s||\n' \
                "$(kv_get "$dir/ipwhois" "cc")" "$(kv_get "$dir/ipwhois" "region")" "$(kv_get "$dir/ipwhois" "city")" \
                "$(kv_get "$dir/ipwhois" "post")" "$(kv_get "$dir/ipwhois" "lat")" "$(kv_get "$dir/ipwhois" "lon")" "$(kv_get "$dir/ipwhois" "tz")"
            printf 'ipforai|1.0|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
                "$(kv_get "$dir/ipforai" "cc")" "$(kv_get "$dir/ipforai" "region_en")" "$(kv_get "$dir/ipforai" "city_en")" \
                "$(kv_get "$dir/ipforai" "post")" "$(kv_get "$dir/ipforai" "lat")" "$(kv_get "$dir/ipforai" "lon")" "$(kv_get "$dir/ipforai" "tz")" \
                "$(kv_get "$dir/ipforai" "region_zh")" "$(kv_get "$dir/ipforai" "city_zh")"
        } | resolve_consensus_geo_tuple "$cc" "$ptr" "$(kv_get "$dir/pfxhist" "gf_tuple")" "$LANG_CODE"
    )
    IFS='|' read -r region_disp city_disp post lat lon tz <<<"$geo_tuple"

    local ai_cc_chk
    ai_cc_chk=$(kv_get "$dir/ipforai" "cc")
    if [[ "$LANG_CODE" == "cn" ]]; then
        [[ "${ai_cc_chk^^}" == "${cc^^}" ]] && country_name=$(kv_get "$dir/ipforai" "country_zh")
        [[ -z "$country_name" && -n "$cc" ]] && country_name=$(iso2_to_display_name "$cc")
    else
        [[ "${ai_cc_chk^^}" == "${cc^^}" ]] && country_name=$(kv_get "$dir/ipforai" "country_en")
        [[ -z "$country_name" && -n "$cc" ]] && country_name=$(iso2_to_display_name "$cc")
    fi
    [[ -n "$reg_cc" ]] && reg_name=$(iso2_to_display_name "$reg_cc")
    if [[ -n "$reg_cc" ]]; then
        reg_disp="[${reg_cc}]${reg_name}"
        if [[ -n "$rir_cc" && -n "$sub_reg_cc" && "$rir_cc" != "$sub_reg_cc" ]]; then
            local sub_reg_name
            sub_reg_name=$(iso2_to_display_name "$sub_reg_cc")
            if [[ "$LANG_CODE" == "cn" ]]; then
                reg_disp="[${rir_cc}]${reg_name} (子网:[${sub_reg_cc}]${sub_reg_name})"
            else
                reg_disp="[${rir_cc}]${reg_name} (Sub:[${sub_reg_cc}]${sub_reg_name})"
            fi
        fi
    fi

    city_str=""
    [[ -n "$region_disp" ]] && city_str="$region_disp"
    if [[ -n "$city_disp" && "$city_disp" != "$region_disp" ]]; then
        [[ -n "$city_str" ]] && city_str+=", "
        city_str+="$city_disp"
    fi
    if [[ -n "$post" ]]; then
        [[ -n "$city_str" ]] && city_str+=", "
        city_str+="$post"
    fi

    dms=$(generate_dms "$lat" "$lon")
    map_url=""
    [[ -n "$lat" && -n "$lon" ]] && map_url="https://maps.google.com/?q=${lat},${lon}"

    # Google & Meta Geo
    local gem_cc="" gem_loc="" meta_cc="" meta_name=""
    if [[ -f "$dir/a_gemini" ]]; then
        IFS='|' read -r _ gem_cc _ gem_loc <"$dir/a_gemini"
    fi
    if [[ -z "$gem_loc" && -f "$dir/m_youtube" ]]; then
        local yt_st="" yt_cc=""
        IFS='|' read -r yt_st yt_cc _ _ <"$dir/m_youtube"
        if [[ "$yt_st" == "cn" || -n "$yt_cc" ]]; then
            gem_cc="${yt_cc:-CN}"
            gem_loc="$(LANG_CODE="en" iso2_to_display_name "$gem_cc") (YouTube)"
        fi
    fi
    if [[ -f "$dir/a_meta" ]]; then
        IFS='|' read -r _ meta_cc _ _ <"$dir/a_meta"
        [[ -n "$meta_cc" ]] && meta_name=$(iso2_to_display_name "$meta_cc")
    fi
    # Backfill Google Search region from real-time Google Geo on the same stack when SearchGuard omits O3yKUb (e.g. US)
    if [[ -n "$gem_cc" && "$gem_cc" =~ ^[A-Z]{2}$ && -f "$dir/w_google" ]]; then
        local wg_st="" wg_reg="" wg_mth="" wg_ext=""
        IFS='|' read -r wg_st wg_reg wg_mth wg_ext <"$dir/w_google"
        if [[ -z "$wg_reg" && ( "$wg_st" == "pass" || "$wg_st" == "captcha" || "$wg_st" == "no" ) ]]; then
            write_media_res "$dir/w_google" "$wg_st" "$gem_cc" "$wg_mth" "$wg_ext"
        fi
    fi

    # Native vs Broadcast (Strictly authoritative 5-RIR delegation/RDAP/WHOIS + active BGP Anycast table;
    # zero reliance on third-party broadcast flags such as IPPure or IPForAI)
    local auth_status_chk bgp_anycast actual_geo_cc is_native=1
    auth_status_chk="$(kv_get "$dir/pfxhist" "rdap_type") $(kv_get "$dir/pfxhist" "w_status") $(kv_get "$dir/pfxhist" "rdap_name") $(kv_get "$dir/pfxhist" "w_netname")"
    bgp_anycast=$(kv_get "$dir/pfxhist" "bgp_anycast")
    actual_geo_cc=$(resolve_consensus_geo_cc "$cc" \
        "$(kv_get "$dir/ipinfo" "cc")" \
        "$(kv_get "$dir/ipregistry" "cc")" \
        "$(kv_get "$dir/scamalytics" "cc")" \
        "$(kv_get "$dir/ipwhois" "cc")" \
        "$(kv_get "$dir/ipapicom" "cc")" \
        "$(kv_get "$dir/ipquery" "cc")")
    is_native=$(resolve_is_native_ip "$actual_geo_cc" "$rir_cc" "$sub_reg_cc" "$auth_status_chk" "${bgp_anycast:-0}")

    local dual_isp ippure_res net_type
    dual_isp=$(kv_get "$dir/ipforai" "dual_isp")
    ippure_res=$(kv_get "$dir/ippure" "is_res")
    net_type=$(kv_get "$dir/ipforai" "net_type")

    # Pre-extract multi-DB usage/company types & server risk flags for cross-validated ownership voting
    local u_ippure u_ipforai u_ipreg raw_px_usage u_px u_ipinfo u_ipapi
    u_ippure=$(kv_get "$dir/ippure" "utype")
    u_ipforai=$(kv_get "$dir/ipforai" "access_type")
    [[ -z "$u_ipforai" || "$u_ipforai" == "unknown" ]] && u_ipforai=$(kv_get "$dir/ipforai" "net_type")
    [[ "$net_type" == *"_proxy"* ]] && u_ipforai="$net_type"
    u_ipreg=$(kv_get "$dir/ipregistry" "utype")
    raw_px_usage=$(kv_get "$dir/ipforai" "px_usage")
    u_px="$raw_px_usage"
    [[ -z "$u_px" ]] && u_px=$(kv_get "$dir/ipforai" "as_cat")
    u_ipinfo=$(kv_get "$dir/ipinfo" "utype")
    u_ipapi=$(kv_get "$dir/ipapicom" "utype")

    local c_ipforai c_ipreg c_ipinfo c_ipq
    c_ipforai=$(kv_get "$dir/ipforai" "as_cat")
    c_ipreg=$(kv_get "$dir/ipregistry" "ctype")
    c_ipinfo=$(kv_get "$dir/ipinfo" "ctype")
    c_ipq=$(kv_get "$dir/ipquery" "ctype")

    local ai_px_num ai_px_type ai_threat ai_proxy="false" ai_tor="false" ai_vpn="false" ai_srv="false" ai_abuse="false" ai_bot="false"
    ai_px_num=$(kv_get "$dir/ipforai" "px_is_proxy")
    ai_px_type=$(kv_get "$dir/ipforai" "px_type")
    ai_threat=$(kv_get "$dir/ipforai" "px_threat")
    if [[ -z "$(kv_get "$dir/ipforai" "cc")" ]]; then
        ai_proxy=""; ai_tor=""; ai_vpn=""; ai_srv=""; ai_abuse=""; ai_bot=""
    else
        [[ "$ai_px_num" != "0" && -n "$ai_px_num" ]] && ai_proxy="true"
        [[ "$ai_px_type" == "TOR" || "$net_type" == "tor_exit" ]] && ai_tor="true"
        [[ "$ai_px_type" == "VPN" || "$net_type" == "vpn_proxy" ]] && ai_vpn="true"
        [[ "$ai_px_type" == "DCH" || "$u_ipforai" == "datacenter"* || "$u_ipforai" == "public_cloud" ]] && ai_srv="true"
        [[ -n "$ai_threat" && "$ai_threat" != "-" ]] && ai_abuse="true"
        [[ "$ai_px_type" == "SES" || "$net_type" == *"crawler"* ]] && ai_bot="true"
    fi

    local res_use_votes=0 host_use_votes=0 com_isp_votes=0 com_host_votes=0 srv_yes_votes=0 srv_no_votes=0 u_tok c_tok s_tok
    _is_isp_type() {
        case "${1,,}" in
            isp|residential|lineisp|consumer*|fixed_broadband|isp_network|mobile|wireless|mob|cellular|mobile_carrier) return 0 ;;
            *) return 1 ;;
        esac
    }
    _is_host_type() {
        case "${1,,}" in
            hosting|dch|datacenter*|server|public_cloud|cloud|cdn|content*|spider|ses|crawler|bot*|proxy|vpn*|tor*|*_proxy) return 0 ;;
            *) return 1 ;;
        esac
    }
    for u_tok in "$u_ippure" "$u_ipforai" "$u_ipreg" "$raw_px_usage" "$u_ipinfo" "$u_ipapi"; do
        if _is_isp_type "$u_tok"; then
            ((res_use_votes++))
        elif _is_host_type "$u_tok"; then
            ((host_use_votes++))
        fi
    done
    for c_tok in "$u_ippure" "$c_ipforai" "$c_ipreg" "$c_ipforai" "$c_ipinfo" "$c_ipq"; do
        if _is_isp_type "$c_tok"; then
            ((com_isp_votes++))
        elif _is_host_type "$c_tok"; then
            ((com_host_votes++))
        fi
    done
    local dual_pair_hits=0
    _is_isp_type "$u_ipinfo" && _is_isp_type "$c_ipinfo" && ((dual_pair_hits++))
    _is_isp_type "$u_ipreg" && _is_isp_type "$c_ipreg" && ((dual_pair_hits++))

    for s_tok in \
        "$ai_srv" \
        "$(kv_get "$dir/ipregistry" "srv")" \
        "$(kv_get "$dir/scamalytics" "srv")" \
        "$(kv_get "$dir/ipwhois" "srv")" \
        "$(kv_get "$dir/ipinfo" "srv")" \
        "$(kv_get "$dir/ipquery" "srv")" \
        "$(kv_get "$dir/ipapicom" "srv")"; do
        if [[ "$s_tok" == "true" ]]; then
            ((srv_yes_votes++))
        elif [[ "$s_tok" == "false" ]]; then
            ((srv_no_votes++))
        fi
    done

    # L2 Subnet Organization / Leasing Platform & Prefix History
    local rdap_rir rdap_pfx rdap_type rdap_org_strict rdap_org_admin rdap_ip_mnts rdap_as_mnts rdap_reg_date
    local bgp_pfx w_pfx w_netname w_org_strict w_descr w_status w_mnt w_date irr_descr rir rir_pfx_raw rir_date bgp_hops_data as_reg
    local auth_lease_matched auth_lease_name auth_lease_mnt auth_lease_pfx
    local sub_org sub_pfx sub_cat sub_src lease_matched lease_name lease_mnt lease_pfx

    rdap_rir=$(kv_get "$dir/pfxhist" "rdap_rir")
    rdap_pfx=$(kv_get "$dir/pfxhist" "rdap_pfx")
    rdap_type=$(kv_get "$dir/pfxhist" "rdap_type")
    rdap_org_strict=$(kv_get "$dir/pfxhist" "rdap_org_strict")
    rdap_org_admin=$(kv_get "$dir/pfxhist" "rdap_org_admin")
    rdap_ip_mnts=$(kv_get "$dir/pfxhist" "rdap_ip_mnts")
    rdap_as_mnts=$(kv_get "$dir/pfxhist" "rdap_as_mnts")
    rdap_reg_date=$(kv_get "$dir/pfxhist" "rdap_reg_date")
    as_reg=$(kv_get "$dir/pfxhist" "as_reg")
    [[ -z "$as_reg" ]] && as_reg=$(kv_get "$dir/ipforai" "as_reg")

    bgp_pfx=$(kv_get "$dir/pfxhist" "bgp_pfx")
    w_pfx=$(kv_get "$dir/pfxhist" "w_pfx")
    w_netname=$(kv_get "$dir/pfxhist" "w_netname")
    w_org_strict=$(kv_get "$dir/pfxhist" "w_org_strict")
    w_descr=$(kv_get "$dir/pfxhist" "w_descr")
    w_status=$(kv_get "$dir/pfxhist" "w_status")
    w_mnt=$(kv_get "$dir/pfxhist" "w_mnt")
    w_date=$(kv_get "$dir/pfxhist" "w_date")
    irr_descr=$(kv_get "$dir/pfxhist" "irr_descr")
    rir=$(kv_get "$dir/pfxhist" "rir")
    rir_pfx_raw=$(kv_get "$dir/pfxhist" "rir_pfx")
    rir_date=$(kv_get "$dir/pfxhist" "rir_date")
    bgp_hops_data=$(kv_get "$dir/pfxhist" "bgp_hops_data")
    bgp_hops_data="${bgp_hops_data//__NOW__/${L[s1_now_tag]}}"

    auth_lease_matched=$(kv_get "$dir/pfxhist" "auth_lease_matched")
    auth_lease_name=$(kv_get "$dir/pfxhist" "auth_lease_name")
    auth_lease_mnt=$(kv_get "$dir/pfxhist" "auth_lease_mnt")
    auth_lease_pfx=$(kv_get "$dir/pfxhist" "auth_lease_pfx")

    sub_org=$(kv_get "$dir/ipforai" "sub_org")
    sub_pfx=$(kv_get "$dir/ipforai" "sub_pfx")
    if [[ "$LANG_CODE" == "cn" ]]; then
        sub_cat=$(kv_get "$dir/ipforai" "sub_cat_zh")
    else
        sub_cat=$(kv_get "$dir/ipforai" "sub_cat_en")
    fi
    sub_src=$(kv_get "$dir/ipforai" "sub_src")

    if [[ "$auth_lease_matched" == "true" && -n "$auth_lease_name" ]]; then
        lease_matched="true"
        lease_name="$auth_lease_name"
        lease_mnt="$auth_lease_mnt"
        lease_pfx="$auth_lease_pfx"
    else
        lease_matched=$(kv_get "$dir/ipforai" "lease_matched")
        lease_name=$(kv_get "$dir/ipforai" "lease_name")
        lease_mnt=$(kv_get "$dir/ipforai" "lease_mnt")
        lease_pfx=$(kv_get "$dir/ipforai" "lease_pfx")
    fi

    local has_res_signal=0 is_majority_host=0 ownership_attr="hosting"
    if ((res_use_votes > 0)) || [[ "$ippure_res" == "true" || "$net_type" == "consumer_isp_likely" ]]; then
        has_res_signal=1
    fi
    if ((host_use_votes > res_use_votes)) || \
       ((host_use_votes == res_use_votes && host_use_votes > 0 && com_host_votes > com_isp_votes)) || \
       ((srv_yes_votes > 0 && srv_yes_votes >= srv_no_votes && host_use_votes >= 1)) || \
       [[ "$lease_matched" == "true" && ( $host_use_votes -ge 1 || $com_host_votes -ge 1 || $srv_yes_votes -ge 1 ) ]]; then
        is_majority_host=1
    fi
    if [[ "$lease_matched" != "true" && $is_majority_host -eq 0 ]] && ((com_isp_votes > com_host_votes)) && \
       { [[ "$dual_isp" == "dual_isp" ]] || { [[ -z "$dual_isp" ]] && ((dual_pair_hits >= 2 || (dual_pair_hits >= 1 && res_use_votes > host_use_votes))); }; }; then
        ownership_attr="dual_isp"
    elif [[ $has_res_signal -eq 1 && $is_majority_host -eq 0 ]] && ((res_use_votes > host_use_votes || srv_no_votes > srv_yes_votes)); then
        ownership_attr="isp"
    elif [[ "$dual_isp" == "single_isp_hosting" ]] || { [[ "$lease_matched" == "true" ]] && _is_isp_type "$c_ipforai"; }; then
        ownership_attr="single_isp_hosting"
    else
        ownership_attr="hosting"
    fi

    local shared_mnt_org=""
    if [[ -n "$rdap_as_org" && -n "$rdap_ip_mnts" && -n "$rdap_as_mnts" ]]; then
        local -a ip_m_arr=()
        local im
        IFS=',' read -r -a ip_m_arr <<<"$rdap_ip_mnts"
        for im in "${ip_m_arr[@]}"; do
            if [[ -n "$im" && ",${rdap_as_mnts}," == *",${im},"* ]]; then
                shared_mnt_org="$rdap_as_org"
                break
            fi
        done
    fi

    local l2_pfx_raw="${rdap_pfx:-${w_pfx:-${auth_lease_pfx:-${bgp_pfx:-${sub_pfx:-$lease_pfx}}}}}"
    local l2_pfx
    l2_pfx=$(mask_prefix "$l2_pfx_raw")
    local l2_org="" l2_cand
    for l2_cand in "$rdap_org_strict" "$w_org_strict" "$w_descr" "$shared_mnt_org" "$rdap_org_admin" "$irr_descr" "$sub_org"; do
        if ! is_bad_org_name "$l2_cand"; then
            l2_org="$l2_cand"
            break
        fi
    done
    if [[ $FULL_IP -eq 0 && -n "$l2_org" ]]; then
        l2_org=$(printf '%s' "$l2_org" | sed -E 's/([0-9]{1,3}\.[0-9]{1,3})\.[0-9]{1,3}\.[0-9]{1,3}/\1.*.*/g')
    fi
    [[ -z "$org" && "$lease_matched" != "true" && -n "$l2_org" ]] && org="$l2_org"

    local l2_meta="" eff_rir="${rdap_rir:-$rir}" auth_st="${rdap_type:-$w_status}" st_lbl=""
    if [[ -n "$auth_st" ]]; then
        case "${auth_st^^}" in
            *SUB-ALLOCATED*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="二级划拨" || st_lbl="Sub-Allocated" ;;
            *ASSIGNED*PI*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="独立指派" || st_lbl="Assigned-PI" ;;
            *ANYCAST*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="任播指派" || st_lbl="Anycast" ;;
            *NON-PORTABLE*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="非便携分配" || st_lbl="Non-Portable" ;;
            *ASSIGNED*|*ASSIGNMENT*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="终端指派" || st_lbl="Assigned" ;;
            *ALLOCATED*|*ALLOCATION*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="一级分配" || st_lbl="Allocated" ;;
            *LEGACY*)
                [[ "$LANG_CODE" == "cn" ]] && st_lbl="历史遗留段" || st_lbl="Legacy" ;;
        esac
    fi
    if [[ -n "$st_lbl" && -n "$eff_rir" ]]; then
        l2_meta="${st_lbl}/${eff_rir}"
    elif [[ -n "$st_lbl" ]]; then
        l2_meta="$st_lbl"
    elif [[ -n "$sub_cat" && -n "$sub_src" ]]; then
        l2_meta="${sub_cat}/${sub_src^^}"
    elif [[ $FULL_IP -eq 1 ]]; then
        if [[ -n "$w_netname" && -n "$w_mnt" && "${w_mnt,,}" != "${lease_mnt,,}" ]]; then
            l2_meta="${w_netname} · ${w_mnt}"
        elif [[ -n "$w_netname" ]]; then
            l2_meta="${w_netname}"
        elif [[ -n "$w_mnt" && "${w_mnt,,}" != "${lease_mnt,,}" ]]; then
            l2_meta="${w_mnt}"
        fi
    fi

    local s1_pad_w=16
    [[ "$LANG_CODE" == "en" ]] && s1_pad_w=20
    local s1_val_w=$((72 - s1_pad_w))

    local l2_base="" l2_plain=""
    [[ -n "$l2_pfx" ]] && l2_base="$l2_pfx"
    if [[ -n "$l2_org" ]]; then
        [[ -n "$l2_base" ]] && l2_base+=" · "
        l2_base+="$l2_org"
    fi
    if [[ -n "$l2_meta" && "$l2_meta" != "$l2_org" ]]; then
        l2_base+=" (${l2_meta})"
    fi
    l2_plain="$l2_base"
    local lease_tag_txt=""
    if [[ "$lease_matched" == "true" && -n "$lease_name" ]]; then
        if [[ $FULL_IP -eq 1 && -n "$lease_mnt" ]]; then
            lease_tag_txt="${L[s1_lease_tag]}: ${lease_name} · ${lease_mnt}"
            if (($(display_width " ${lease_tag_txt} ") > s1_val_w)); then
                lease_tag_txt="${L[s1_lease_tag]}: ${lease_name}"
            fi
        else
            lease_tag_txt="${L[s1_lease_tag]}: ${lease_name}"
        fi
        if (($(display_width " ${lease_tag_txt} ") > s1_val_w)); then
            lease_tag_txt="$(wrap_text_cols $((s1_val_w - 4)) "$lease_tag_txt" | head -n 1).."
        fi
        [[ -n "$l2_plain" ]] && l2_plain+=" [${lease_tag_txt}]" || l2_plain="[${lease_tag_txt}]"
    fi

    # Build Prefix History with masked RIR/WHOIS/BGP subnets & 48-col wrapped lines
    local rir_pfx_disp=""
    [[ -n "$rir_pfx_raw" ]] && rir_pfx_disp=$(mask_prefix "$rir_pfx_raw")
    local sub_upd_date="$w_date"
    if [[ -n "$rdap_reg_date" && ( -z "$sub_upd_date" || "$rdap_reg_date" > "$sub_upd_date" ) ]]; then
        sub_upd_date="$rdap_reg_date"
    fi
    local alloc_line="" sub_upd_line="" hist_plain=""
    if [[ -n "$eff_rir" && -n "$rir_date" ]]; then
        if [[ -n "$rir_pfx_disp" ]]; then
            alloc_line="${eff_rir}${L[s1_alloc_tag]} ${rir_pfx_disp} (${rir_date})"
        else
            alloc_line="${eff_rir}${L[s1_alloc_tag]}(${rir_date})"
        fi
    elif [[ -n "$sub_upd_date" ]]; then
        alloc_line="WHOIS${l2_pfx:+ $l2_pfx} (${sub_upd_date})"
    elif [[ -n "$as_reg" && ${#as_reg} -ge 7 ]]; then
        alloc_line="ASN(${as_reg:0:7})"
    fi

    if [[ -n "$eff_rir" && -n "$rir_date" && -n "$sub_upd_date" && "$sub_upd_date" > "$rir_date" ]]; then
        if [[ "$LANG_CODE" == "cn" ]]; then
            sub_upd_line="子网更新${l2_pfx:+ $l2_pfx} (${sub_upd_date})"
        else
            sub_upd_line="Sub-Update${l2_pfx:+ $l2_pfx} (${sub_upd_date})"
        fi
    elif [[ -n "$eff_rir" && -n "$rir_date" && -n "$l2_pfx" && -n "$rir_pfx_disp" && "$l2_pfx" != "$rir_pfx_disp" ]]; then
        if [[ "$LANG_CODE" == "cn" ]]; then
            sub_upd_line="子网划拨 ${l2_pfx}${sub_upd_date:+ ($sub_upd_date)}"
        else
            sub_upd_line="Sub-Prefix ${l2_pfx}${sub_upd_date:+ ($sub_upd_date)}"
        fi
    fi

    local -a hist_lines=() plain_bgp_parts=()
    if [[ -n "$alloc_line" && -n "$sub_upd_line" ]] && (($(display_width "${alloc_line} · ${sub_upd_line}") <= s1_val_w)); then
        hist_lines+=("${alloc_line} · ${sub_upd_line}")
        hist_plain="${alloc_line} · ${sub_upd_line}"
    else
        [[ -n "$alloc_line" ]] && { hist_lines+=("$alloc_line"); hist_plain="$alloc_line"; }
        if [[ -n "$sub_upd_line" ]]; then
            hist_lines+=("$sub_upd_line")
            [[ -n "$hist_plain" ]] && hist_plain+=" · ${sub_upd_line}" || hist_plain="$sub_upd_line"
        fi
    fi

    if [[ -n "$bgp_hops_data" ]]; then
        local -a raw_hop_entries=()
        IFS=';' read -r -a raw_hop_entries <<<"$bgp_hops_data"
        local last_mpfx="" hop_idx=0 h_entry raw_hp hop_txt mpfx
        for h_entry in "${raw_hop_entries[@]}"; do
            [[ -z "$h_entry" ]] && continue
            raw_hp="${h_entry%%|*}"
            hop_txt="${h_entry#*|}"
            mpfx=""
            [[ -n "$raw_hp" ]] && mpfx=$(mask_prefix "$raw_hp")
            [[ -z "$mpfx" ]] && mpfx="${l2_pfx:-$rir_pfx_disp}"
            if [[ -n "$mpfx" && "$mpfx" != "$last_mpfx" ]]; then
                if [[ "$LANG_CODE" == "cn" ]]; then
                    hist_lines+=("__SUB__:路由子网 ${mpfx}：")
                else
                    hist_lines+=("__SUB__:BGP Subnet ${mpfx}:")
                fi
                last_mpfx="$mpfx"
            fi
            if ((hop_idx == 0)); then
                [[ -n "$last_mpfx" ]] && hist_lines+=("  ${hop_txt}") || hist_lines+=("${hop_txt}")
            else
                [[ -n "$last_mpfx" ]] && hist_lines+=("  -> ${hop_txt}") || hist_lines+=("-> ${hop_txt}")
            fi
            plain_bgp_parts+=("${mpfx:+[$mpfx] }${hop_txt}")
            ((hop_idx++))
        done
    fi

    if ((${#plain_bgp_parts[@]} > 0)); then
        local joined_hops
        joined_hops=$(printf '%s -> ' "${plain_bgp_parts[@]}")
        joined_hops="${joined_hops% -> }"
        [[ -n "$hist_plain" ]] && hist_plain+=" | "
        hist_plain+="$joined_hops"
    fi

    # ---------------- Build ANSI Report ----------------
    local report
    report=$(
        # Header
        printf '%72s\n' '' | tr ' ' '#'
        local head_lbl="${L[head_title]}"
        if (($(display_width "${head_lbl}${ip_disp} (IPv${stack})") > 72)); then
            head_lbl="${L[head_title_short]}"
        fi
        center_line_72 "${Font_B}${head_lbl}${Font_Cyan}${ip_disp} (IPv${stack})${Font_Suffix}"
        center_line_72 "${L[head_time]}  $(mod_ver_tag "$IP_MOD_VERSION")"
        if [[ -n "$PROJECT_URL" ]]; then
            center_line_72 "${L[head_repo_lbl]}${Font_Cyan}${PROJECT_URL}${Font_Suffix}"
        fi
        printf '%72s\n' '' | tr ' ' '#'

        # Section 1: Basic Information
        print_section_header "${L[s1_title]}"
        if [[ -n "$asn" ]]; then
            printf "${Font_Cyan}%s${Font_Green}AS%s${Font_Suffix}\n" "${L[s1_asn]}" "$asn"
            [[ -n "$org" ]] && print_s1_wrapped "${L[s1_org]}" "$org" "$Font_Green"
        else
            printf "${Font_Cyan}%s${Font_Yellow}%s${Font_Suffix}\n" "${L[s1_asn]}" "${L[s1_noasn]}"
        fi
        if [[ -n "$l2_base" || -n "$lease_tag_txt" ]]; then
            local l2_org_full="${l2_org}${l2_meta:+ ($l2_meta)}"
            local l2_w badge_w=0 pfx_w=0
            l2_w=$(display_width "$l2_base")
            [[ -n "$l2_pfx" ]] && pfx_w=$(display_width "$l2_pfx")
            [[ -n "$lease_tag_txt" ]] && badge_w=$(display_width " ${lease_tag_txt} ")
            if [[ -n "$l2_base" && -n "$lease_tag_txt" ]]; then
                if ((l2_w + 1 + badge_w <= s1_val_w)); then
                    printf "${Font_Cyan}%s${Font_Green}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}\n" \
                        "${L[s1_l2]}" "$l2_base" "$lease_tag_txt"
                elif [[ -n "$l2_pfx" && -n "$l2_org_full" ]] && ((pfx_w + 1 + badge_w <= s1_val_w)); then
                    printf "${Font_Cyan}%s${Font_Green}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}\n" \
                        "${L[s1_l2]}" "$l2_pfx" "$lease_tag_txt"
                    print_s1_wrapped "" "$l2_org_full" "$Font_Green"
                else
                    print_s1_wrapped "${L[s1_l2]}" "$l2_base" "$Font_Green"
                    printf "%*s${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}\n" "$s1_pad_w" "" "$lease_tag_txt"
                fi
            elif [[ -n "$l2_base" ]]; then
                if [[ -n "$l2_pfx" && -n "$l2_org_full" ]] && ((l2_w > s1_val_w)); then
                    print_s1_wrapped "${L[s1_l2]}" "$l2_pfx" "$Font_Green"
                    print_s1_wrapped "" "$l2_org_full" "$Font_Green"
                else
                    print_s1_wrapped "${L[s1_l2]}" "$l2_base" "$Font_Green"
                fi
            else
                printf "${Font_Cyan}%s${Back_Yellow}${Font_White}${Font_B} %s ${Font_Suffix}\n" "${L[s1_l2]}" "$lease_tag_txt"
            fi
        fi
        if ((${#hist_lines[@]} > 0)); then
            local h_idx hl_raw h_lbl
            for ((h_idx = 0; h_idx < ${#hist_lines[@]}; h_idx++)); do
                hl_raw="${hist_lines[h_idx]}"
                h_lbl=""
                ((h_idx == 0)) && h_lbl="${L[s1_hist]}"
                if [[ "$hl_raw" == __SUB__:* ]]; then
                    print_s1_wrapped "$h_lbl" "${hl_raw#__SUB__:}" "$Font_Green"
                else
                    print_s1_wrapped "$h_lbl" "$hl_raw" "$Font_Green" "" 1
                fi
            done
        fi
        [[ -n "$reg_disp" ]] && print_s1_wrapped "${L[s1_reg]}" "$reg_disp" "$Font_Green"
        [[ -n "$cc" ]] && print_s1_wrapped "${L[s1_country]}" "[${cc}]${country_name}" "$Font_Green"
        if [[ -n "$gem_loc" ]]; then
            if [[ "$gem_cc" == "CN" && "$cc" != "CN" ]]; then
                print_s1_wrapped "${L[s1_ggeo]}" "[${gem_cc}] ${gem_loc}" "${Font_Red}${Font_B}"
            elif [[ -n "$gem_cc" && -n "$cc" && "$gem_cc" != "$cc" ]]; then
                case "$gem_cc" in
                    CN|MO|RU|BY|IR|KP|SY|CU)
                        print_s1_wrapped "${L[s1_ggeo]}" "[${gem_cc}] ${gem_loc}" "${Font_Red}${Font_B}" ;;
                    *)
                        print_s1_wrapped "${L[s1_ggeo]}" "[${gem_cc}] ${gem_loc}" "$Font_Yellow" ;;
                esac
            else
                print_s1_wrapped "${L[s1_ggeo]}" "[${gem_cc:-?}] ${gem_loc}" "$Font_Green"
            fi
        fi
        if [[ -n "$meta_cc" ]]; then
            if [[ "$meta_cc" == "CN" && "$cc" != "CN" ]]; then
                print_s1_wrapped "${L[s1_mgeo]}" "[${meta_cc}]${meta_name}" "${Font_Red}${Font_B}"
            elif [[ -n "$cc" && "$meta_cc" != "$cc" ]]; then
                case "$meta_cc" in
                    CN|HK|MO|RU|BY|IR|KP|SY|CU)
                        print_s1_wrapped "${L[s1_mgeo]}" "[${meta_cc}]${meta_name}" "${Font_Red}${Font_B}" ;;
                    *)
                        print_s1_wrapped "${L[s1_mgeo]}" "[${meta_cc}]${meta_name}" "$Font_Yellow" ;;
                esac
            else
                print_s1_wrapped "${L[s1_mgeo]}" "[${meta_cc}]${meta_name}" "$Font_Green"
            fi
        fi
        [[ -n "$city_str" ]] && print_s1_wrapped "${L[s1_city]}" "$city_str" "$Font_Green"
        [[ -n "$tz" ]] && print_s1_wrapped "${L[s1_tz]}" "$tz" "$Font_Green"
        [[ -n "$dms" ]] && print_s1_wrapped "${L[s1_loc]}" "$dms" "$Font_Green"
        [[ -n "$map_url" ]] && print_s1_wrapped "${L[s1_map]}" "$map_url" "$Font_Green"

        # IP Attributes Badges
        printf "${Font_Cyan}%s${Font_Suffix}" "${L[s1_attr]}"
        if [[ $is_native -eq 1 ]]; then
            printf "${Back_Green}${Font_White}${Font_B}%s${Font_Suffix} " "${L[s1_native]}"
        else
            printf "${Back_Red}${Font_White}${Font_B}%s${Font_Suffix} " "${L[s1_bcast]}"
        fi
        case "$ownership_attr" in
            dual_isp)           printf "${Back_Green}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_dual_isp]}" ;;
            isp)                printf "${Back_Green}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_isp]}" ;;
            single_isp_hosting) printf "${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_single_host]}" ;;
            *)                  printf "${Back_Red}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_hosting]}" ;;
        esac
        printf "\n"

        # Section 2: IP Type Attributes (11-col label + 6 * 10-col cells = 71 cols)
        print_section_header "${L[s2_title]}"
        printf "${Font_Cyan}%s${Font_I}%s%s%s%s%s%s${Font_Suffix}\n" \
            "${L[s2_db]}" \
            "$(center_ascii "IPPure" 10)" \
            "$(center_ascii "IPForAI" 10)" \
            "$(center_ascii "ipregistry" 10)" \
            "$(center_ascii "IP2Proxy" 10)" \
            "$(center_ascii "IPinfo" 10)" \
            "$(center_ascii "ip-api" 10)"
        printf "${Font_Cyan}%s${Font_Suffix}%b%b%b%b%b%b\n" \
            "${L[s2_use]}" \
            "$(type_badge "$u_ippure")" \
            "$(type_badge "$u_ipforai")" \
            "$(type_badge "$u_ipreg")" \
            "$(type_badge "$u_px")" \
            "$(type_badge "$u_ipinfo")" \
            "$(type_badge "$u_ipapi")"
        printf "${Font_Cyan}%s${Font_Suffix}%b%b%b%b%b%b\n" \
            "${L[s2_com]}" \
            "$(type_badge "$u_ippure")" \
            "$(type_badge "$c_ipforai")" \
            "$(type_badge "$c_ipreg")" \
            "$(type_badge "$c_ipforai")" \
            "$(type_badge "$c_ipinfo")" \
            "$(type_badge "$c_ipq")"

        # Section 3: Risk Score
        print_section_header "${L[s3_title]}"
        printf "%b\n" "${L[s3_range]}"

        local s_ippure s_scam s_env s_ipq
        s_ippure=$(kv_get "$dir/ippure" "score")
        if [[ "$s_ippure" =~ ^[0-9]+$ ]]; then
            local r_lbl="${L[r_low]}"
            ((s_ippure < 10)) && r_lbl="${L[r_vlow]}"
            ((s_ippure >= 25 && s_ippure < 55)) && r_lbl="${L[r_med]}"
            ((s_ippure >= 55 && s_ippure < 80)) && r_lbl="${L[r_high]}"
            ((s_ippure >= 80)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "IPPure" "$s_ippure" "$s_ippure" 25 55 100 8 "$r_lbl"
        fi

        s_scam=$(kv_get "$dir/scamalytics" "score")
        if [[ "$s_scam" =~ ^[0-9]+$ ]]; then
            local r_lbl="${L[r_low]}"
            ((s_scam < 10)) && r_lbl="${L[r_vlow]}"
            ((s_scam >= 20 && s_scam < 60)) && r_lbl="${L[r_med]}"
            ((s_scam >= 60 && s_scam < 90)) && r_lbl="${L[r_high]}"
            ((s_scam >= 90)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "Scamalytics" "$s_scam" "$s_scam" 20 60 100 13 "$r_lbl"
        fi

        s_env=$(kv_get "$dir/ipforai" "env_score")
        if [[ "$s_env" =~ ^[0-9]+$ ]]; then
            local s_risk=$((100 - s_env))
            ((s_risk < 0)) && s_risk=0
            local r_lbl="${L[r_low]}"
            ((s_risk <= 10)) && r_lbl="${L[r_vlow]}"
            ((s_risk >= 20 && s_risk <= 50)) && r_lbl="${L[r_med]}"
            ((s_risk > 50 && s_risk < 80)) && r_lbl="${L[r_high]}"
            ((s_risk >= 80)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "IPForAI" "$s_risk" "$s_risk" 20 55 100 9 "$r_lbl"
        fi

        s_ipq=$(kv_get "$dir/ipquery" "score")
        if [[ "$s_ipq" =~ ^[0-9]+$ ]]; then
            local r_lbl="${L[r_low]}"
            ((s_ipq == 0)) && r_lbl="${L[r_vlow]}"
            ((s_ipq >= 25 && s_ipq < 65)) && r_lbl="${L[r_med]}"
            ((s_ipq >= 65 && s_ipq < 85)) && r_lbl="${L[r_high]}"
            ((s_ipq >= 85)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "IPQuery" "$s_ipq" "$s_ipq" 25 65 100 9 "$r_lbl"
        fi

        # Section 4: Risk Factors (8-col label + 7 multi-factor DBs = 72 cols)
        local -a f_names=("IPForAI" "ipregistry" "Scamalytics" "IPWHOIS" "IPinfo" "IPQuery" "ip-api")
        local -a f_widths=(8 11 12 9 8 8 8)

        print_factor_row() {
            local row_lbl="$1"
            shift
            local -a vals=("$@")
            printf "${Font_Cyan}%s${Font_Suffix}" "$row_lbl"
            local i w v cell_w=4 pad_l pad_r
            for ((i = 0; i < 7; i++)); do
                w=${f_widths[i]}
                v="${vals[i]}"
                pad_l=$(((w - cell_w) / 2))
                pad_r=$((w - cell_w - pad_l))
                printf "%*s" "$pad_l" ""
                if [[ "$v" == "true" ]]; then
                    printf "%b" "${L[f_yes]}"
                elif [[ "$v" == "false" ]]; then
                    printf "%b" "${L[f_no]}"
                elif [[ ${#v} -eq 2 ]]; then
                    printf "${Font_Green}[%s]${Font_Suffix}" "$v"
                else
                    printf "%b" "${L[f_na]}"
                fi
                printf "%*s" "$pad_r" ""
            done
            printf "\n"
        }

        print_section_header "${L[s4_title]}"
        printf "${Font_Cyan}%s${Font_I}" "${L[s4_db]}"
        local idx
        for ((idx = 0; idx < 7; idx++)); do
            printf "%s" "$(center_ascii "${f_names[idx]}" "${f_widths[idx]}")"
        done
        printf "${Font_Suffix}\n"

        print_factor_row "${L[s4_cc]}" \
            "$(kv_get "$dir/ipforai" "cc")" "$(kv_get "$dir/ipregistry" "cc")" \
            "$(kv_get "$dir/scamalytics" "cc")" "$(kv_get "$dir/ipwhois" "cc")" "$(kv_get "$dir/ipinfo" "cc")" \
            "$(kv_get "$dir/ipquery" "cc")" "$(kv_get "$dir/ipapicom" "cc")"
        print_factor_row "${L[s4_proxy]}" \
            "$ai_proxy" "$(kv_get "$dir/ipregistry" "proxy")" \
            "$(kv_get "$dir/scamalytics" "proxy")" "$(kv_get "$dir/ipwhois" "proxy")" "$(kv_get "$dir/ipinfo" "proxy")" \
            "$(kv_get "$dir/ipquery" "proxy")" "$(kv_get "$dir/ipapicom" "proxy")"
        print_factor_row "${L[s4_tor]}" \
            "$ai_tor" "$(kv_get "$dir/ipregistry" "tor")" \
            "$(kv_get "$dir/scamalytics" "tor")" "$(kv_get "$dir/ipwhois" "tor")" "$(kv_get "$dir/ipinfo" "tor")" \
            "$(kv_get "$dir/ipquery" "tor")" ""
        print_factor_row "${L[s4_vpn]}" \
            "$ai_vpn" "$(kv_get "$dir/ipregistry" "vpn")" \
            "$(kv_get "$dir/scamalytics" "vpn")" "$(kv_get "$dir/ipwhois" "vpn")" "$(kv_get "$dir/ipinfo" "vpn")" \
            "$(kv_get "$dir/ipquery" "vpn")" ""
        print_factor_row "${L[s4_srv]}" \
            "$ai_srv" "$(kv_get "$dir/ipregistry" "srv")" \
            "$(kv_get "$dir/scamalytics" "srv")" "$(kv_get "$dir/ipwhois" "srv")" "$(kv_get "$dir/ipinfo" "srv")" \
            "$(kv_get "$dir/ipquery" "srv")" "$(kv_get "$dir/ipapicom" "srv")"
        print_factor_row "${L[s4_abuse]}" \
            "$ai_abuse" "$(kv_get "$dir/ipregistry" "abuse")" \
            "$(kv_get "$dir/scamalytics" "abuse")" "" "" "" ""
        print_factor_row "${L[s4_bot]}" \
            "$ai_bot" "" \
            "$(kv_get "$dir/scamalytics" "bot")" "" "" "" ""

        # Section 5: Streaming & AI Services Unlock Check
        render_media_matrix() {
            local show_method="$1" prefix="$2"
            shift 2
            # Remaining args: pairs of "file_key:DisplayLabel"
            local -a items=("$@")
            local total=${#items[@]}
            local offset=0
            while ((offset < total)); do
                if ((offset > 0)); then
                    local sub_rule="" sr_i
                    for ((sr_i = 0; sr_i < 62; sr_i++)); do sub_rule+="─"; done
                    printf "%9s${Font_D}%s${Font_Suffix}\n" "" "$sub_rule"
                fi
                local -a chunk=("${items[@]:offset:7}")
                printf "${Font_Cyan}%s${Font_I}" "${L[s5_svc]}"
                local it lbl
                for it in "${chunk[@]}"; do
                    lbl="${it#*:}"
                    printf "%s " "$(center_ascii "$lbl" 8)"
                done
                printf "${Font_Suffix}\n"

                printf "${Font_Cyan}%s${Font_Suffix}" "${L[s5_st]}"
                for it in "${chunk[@]}"; do
                    local fk="${it%%:*}" st="bad"
                    [[ -f "$dir/${prefix}${fk}" ]] && IFS='|' read -r st _ _ _ <"$dir/${prefix}${fk}"
                    media_badge "$st"
                done
                printf "\n"

                printf "${Font_Cyan}%s${Font_Green}" "${L[s5_loc]}"
                for it in "${chunk[@]}"; do
                    local fk="${it%%:*}" st="" reg=""
                    [[ -f "$dir/${prefix}${fk}" ]] && IFS='|' read -r st reg _ _ <"$dir/${prefix}${fk}"
                    if [[ "$st" == "cn" ]]; then
                        printf "${Font_Red}%s${Font_Green}" "$(fmt_region_cell "CN")"
                    else
                        fmt_region_cell "$reg"
                    fi
                done
                printf "${Font_Suffix}\n"

                if [[ "$show_method" == "1" ]]; then
                    printf "${Font_Cyan}%s${Font_Suffix}" "${L[s5_type]}"
                    for it in "${chunk[@]}"; do
                        local fk="${it%%:*}" mth=""
                        [[ -f "$dir/${prefix}${fk}" ]] && IFS='|' read -r _ _ mth _ <"$dir/${prefix}${fk}"
                        media_badge "$mth"
                    done
                    printf "\n"
                fi
                offset=$((offset + 7))
            done
        }

        print_section_header "${L[s5_title]}"
        printf "${Font_Cyan}${Font_B}%s${Font_Suffix}\n" "${L[s5_global]}"
        render_media_matrix 1 "m_" \
            "tiktok:TikTok" "disney:Disney+" "netflix:Netflix" "youtube:YouTube" \
            "amazon:AmazonPV" "spotify:Spotify" "reddit:Reddit"

        printf "${Font_Cyan}${Font_B}%s${Font_Suffix}\n" "${L[s5_ai]}"
        render_media_matrix 1 "a_" \
            "chatgpt:ChatGPT" "claude:Claude" "gemini:Gemini" "grok:Grok" "meta:MetaAI"

        printf "${Font_Cyan}${Font_B}%s${Font_Suffix}\n" "${L[s5_web]}"
        render_media_matrix 0 "w_" \
            "google:Google" "cf:CF-WAF" "wiki:WikiEdit"

        if ((${#REG_KEYS[@]} > 0)); then
            printf "${Font_Cyan}${Font_B}%s%s]${Font_Suffix}\n" "${L[s5_reg_prefix]}" "$REG_SUITE_TITLE"
            local -a reg_pairs=()
            local r_i
            for ((r_i = 0; r_i < ${#REG_KEYS[@]}; r_i++)); do
                reg_pairs+=("${REG_KEYS[r_i]}:${REG_LABELS[r_i]}")
            done
            render_media_matrix 1 "reg_" "${reg_pairs[@]}"
        fi

        # Section 6: Email Connectivity & Multi-Site Mail IP Reputation (omitted cleanly when skipped)
        if [[ $SKIP_MAIL -eq 0 ]]; then
            local s6_body
            s6_body=$(
                local s6_pad_w=16
                [[ "$LANG_CODE" == "en" ]] && s6_pad_w=20
                local s6_max_w=$((72 - s6_pad_w))

                local mail_st="block" listen_note="" p25_txt=""
                [[ -f "$dir/mail_local" ]] && mail_st=$(cat "$dir/mail_local")
                [[ -f "$dir/mail_listen" ]] && listen_note="${L[s6_p25_listen]}"

                if [[ "$mail_st" != "http_proxy" && "$mail_st" != "skip" ]]; then
                    case "$mail_st" in
                        "ok")         p25_txt="${L[s6_p25_ok]}" ;;
                        "reject")     p25_txt="${L[s6_p25_rej]}" ;;
                        "proxy_deny") p25_txt="${L[s6_p25_px_no]}"; listen_note="" ;;
                        *)            p25_txt="${L[s6_p25_no]}" ;;
                    esac
                    if [[ -n "$listen_note" ]] && (($(display_width "$p25_txt") + $(display_width "$listen_note") > s6_max_w)); then
                        printf "${Font_Cyan}%s${Font_Suffix}%b\n%*s%b\n" "${L[s6_p25]}" "$p25_txt" "$s6_pad_w" "" "${listen_note# }"
                    else
                        printf "${Font_Cyan}%s${Font_Suffix}%b%b\n" "${L[s6_p25]}" "$p25_txt" "$listen_note"
                    fi

                    # Direct MX port 25 matrix
                    local any_mx_conn=0 entry name st
                    for entry in "${MAIL_PROVIDERS[@]}"; do
                        name="${entry%%:*}"
                        st=""
                        [[ -f "$dir/smtp_$name" ]] && st=$(cat "$dir/smtp_$name")
                        [[ "$st" == "ok" || "$st" == "reject" ]] && any_mx_conn=1
                    done
                    if [[ $any_mx_conn -eq 1 ]]; then
                        printf "${Font_Cyan}%s${Font_Suffix}" "${L[s6_conn]}"
                        local mx_cur_w=0 mx_bw mx_badge
                        for entry in "${MAIL_PROVIDERS[@]}"; do
                            name="${entry%%:*}"
                            st="block"
                            [[ -f "$dir/smtp_$name" ]] && st=$(cat "$dir/smtp_$name")
                            mx_bw=$((${#name} + 1))
                            case "$st" in
                                ok)     mx_badge="+${Back_Green}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
                                reject) mx_badge="!${Back_Yellow}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
                                *)      mx_badge="-${Back_Red}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
                            esac
                            if ((mx_cur_w > 0 && mx_cur_w + 1 + mx_bw > s6_max_w)); then
                                printf "\n%*s" "$s6_pad_w" ""
                                mx_cur_w=0
                            elif ((mx_cur_w > 0)); then
                                printf " "
                                ((mx_cur_w += 1))
                            fi
                            printf "%b" "$mx_badge"
                            ((mx_cur_w += mx_bw))
                        done
                        printf "\n"
                    else
                        printf "${Font_Cyan}%s%b${Font_Suffix}\n" "${L[s6_conn]}" "${L[s6_unreach]}"
                    fi
                fi

                # FCrDNS / rDNS validation line (result only, never exposes raw PTR hostname)
                if [[ "$mail_st" != "skip" && -f "$dir/mail_fcrdns" ]]; then
                    local fc_st
                    IFS='|' read -r fc_st _ <"$dir/mail_fcrdns"
                    printf "${Font_Cyan}%s${Font_Suffix}" "${L[s6_rdns]}"
                    if [[ "$LANG_CODE" == "en" ]]; then
                        case "$fc_st" in
                            pass)         printf "${Font_Green}Pass (FCrDNS forward & reverse verified)${Font_Suffix}\n" ;;
                            dyn)          printf "${Font_Yellow}Generic/Dynamic PTR (FCrDNS OK, spam risk)${Font_Suffix}\n" ;;
                            mismatch_dyn) printf "${Font_Yellow}Generic PTR & Forward Mismatch${Font_Suffix}\n" ;;
                            mismatch)     printf "${Font_Yellow}Unverified (PTR exists, forward A/AAAA mismatch)${Font_Suffix}\n" ;;
                            *)            printf "${Font_Red}Missing PTR (Direct Port 25 mail likely rejected)${Font_Suffix}\n" ;;
                        esac
                    else
                        case "$fc_st" in
                            pass)         printf "${Font_Green}通过（PTR 正反向解析闭环）${Font_Suffix}\n" ;;
                            dyn)          printf "${Font_Yellow}受限（正反向闭环，但属动态/泛解析特征）${Font_Suffix}\n" ;;
                            mismatch_dyn) printf "${Font_Yellow}未闭环（泛解析特征且正向未指回本 IP）${Font_Suffix}\n" ;;
                            mismatch)     printf "${Font_Yellow}未闭环（存在 PTR 记录，但正向未指回本 IP）${Font_Suffix}\n" ;;
                            *)            printf "${Font_Red}缺失（无 PTR 记录，Gmail/Outlook 直投易拒收）${Font_Suffix}\n" ;;
                        esac
                    fi
                fi

                # Multi-Website Mail IP Reputation Summary & DNSBL Matrix (72-col wrapped, Dual-Stack)
                if [[ "$mail_st" != "skip" ]]; then
                    local -a web_badges=() web_widths=()
                    add_web_badge() {
                        local bg="$1" txt="$2"
                        web_badges+=("${bg}${Font_White}${Font_B} ${txt} ${Font_Suffix}")
                        web_widths+=("$((${#txt} + 2))")
                    }

                    local sh_drop
                    sh_drop=$(kv_get "$dir/ipforai" "sh_drop")
                    if [[ "$sh_drop" == "true" ]]; then
                        add_web_badge "$Back_Red" "Spamhaus:DROP"
                    elif [[ -f "$dir/web_spamhaus" ]]; then
                        local sh_st sh_tag
                        IFS='|' read -r sh_st sh_tag <"$dir/web_spamhaus"
                        case "$sh_st" in
                            clean)  add_web_badge "$Back_Green" "Spamhaus:OK" ;;
                            pbl)    add_web_badge "$Back_Yellow" "Spamhaus:${sh_tag}" ;;
                            listed) add_web_badge "$Back_Red" "Spamhaus:${sh_tag}" ;;
                        esac
                    fi
                    if [[ -f "$dir/web_blocklistde" ]]; then
                        local b_r
                        IFS='|' read -r _ b_r <"$dir/web_blocklistde"
                        if [[ "${b_r:-0}" == "0" ]]; then
                            add_web_badge "$Back_Green" "Blocklist.de:0"
                        else
                            add_web_badge "$Back_Red" "Blocklist.de:${b_r}"
                        fi
                    fi
                    if [[ -f "$dir/web_sfs" ]]; then
                        local s_ap s_fr
                        IFS='|' read -r s_ap s_fr <"$dir/web_sfs"
                        if [[ "${s_ap:-0}" == "0" ]]; then
                            add_web_badge "$Back_Green" "StopForumSpam:0"
                        else
                            add_web_badge "$Back_Red" "StopForumSpam:${s_fr}"
                        fi
                    fi
                    if [[ -f "$dir/web_mxtoolbox" ]]; then
                        local m_l m_t m_names
                        IFS='|' read -r m_l m_t m_names <"$dir/web_mxtoolbox"
                        if [[ "$m_l" == "0" ]]; then
                            add_web_badge "$Back_Green" "MXToolbox:0/${m_t}"
                        else
                            local m_txt="MXToolbox:${m_l}/${m_t}"
                            if [[ -n "$m_names" ]]; then
                                local -a mn_arr=()
                                IFS=',' read -r -a mn_arr <<<"$m_names"
                                local m_kept="" m_idx m_rem cand_txt
                                for ((m_idx = 0; m_idx < ${#mn_arr[@]}; m_idx++)); do
                                    m_rem=$((${#mn_arr[@]} - m_idx))
                                    local next_part="${m_kept:+${m_kept},}${mn_arr[m_idx]}"
                                    local tail_tag=""
                                    ((m_rem > 1)) && tail_tag=",+$((m_rem - 1))"
                                    cand_txt="MXToolbox:${m_l}/${m_t}(${next_part}${tail_tag})"
                                    if ((${#cand_txt} + 2 <= s6_max_w)); then
                                        m_kept="$next_part"
                                    else
                                        break
                                    fi
                                done
                                local used_cnt=0
                                if [[ -n "$m_kept" ]]; then
                                    local tmp_c="${m_kept//[^,]/}"
                                    used_cnt=$((${#tmp_c} + 1))
                                fi
                                local left_cnt=$((${#mn_arr[@]} - used_cnt))
                                if ((used_cnt > 0 && left_cnt > 0)); then
                                    m_txt="MXToolbox:${m_l}/${m_t}(${m_kept},+${left_cnt})"
                                elif ((used_cnt > 0)); then
                                    m_txt="MXToolbox:${m_l}/${m_t}(${m_kept})"
                                fi
                            fi
                            add_web_badge "$Back_Red" "$m_txt"
                        fi
                    fi
                    if ((${#web_badges[@]} > 0)); then
                        printf "${Font_Cyan}%s${Font_Suffix}" "${L[s6_webs]}"
                        local wb_i wb_cur_w=0 wb_w
                        for ((wb_i = 0; wb_i < ${#web_badges[@]}; wb_i++)); do
                            wb_w=${web_widths[wb_i]}
                            if ((wb_cur_w > 0 && wb_cur_w + 1 + wb_w > s6_max_w)); then
                                printf "\n%*s" "$s6_pad_w" ""
                                wb_cur_w=0
                            elif ((wb_cur_w > 0)); then
                                printf " "
                                ((wb_cur_w += 1))
                            fi
                            printf "%b" "${web_badges[wb_i]}"
                            ((wb_cur_w += wb_w))
                        done
                        printf "\n"
                    fi

                    local bl_t=0 bl_c=0 bl_m=0 bl_b=0
                    local -a bl_hits=()
                    local bf bst bname
                    for bf in "$dir"/bl_*; do
                        [[ -f "$bf" ]] || continue
                        ((bl_t++))
                        IFS='|' read -r bst bname <"$bf"
                        case "$bst" in
                            clean)  ((bl_c++)) ;;
                            marked) ((bl_m++)) ;;
                            listed) ((bl_b++)); bl_hits+=("$bname") ;;
                        esac
                    done
                    if ((bl_t > 0)); then
                        printf "${Font_Cyan}%s%b%d${Font_Suffix}   %b%d${Font_Suffix}   %b%d${Font_Suffix}   %b%d${Font_Suffix}\n" \
                            "${L[s6_dnsbl]}" "${L[s6_bl_total]}" "$bl_t" "${L[s6_bl_clean]}" "$bl_c" \
                            "${L[s6_bl_mark]}" "$bl_m" "${L[s6_bl_hit]}" "$bl_b"
                        if ((${#bl_hits[@]} > 0)); then
                            printf "${Font_Cyan}%s${Font_Red}" "${L[s6_bl_hits_lbl]}"
                            local hit_i hit_cur_w=0 hit_item hit_sep
                            for ((hit_i = 0; hit_i < ${#bl_hits[@]}; hit_i++)); do
                                hit_item="${bl_hits[hit_i]}"
                                hit_sep=""
                                ((hit_i < ${#bl_hits[@]} - 1)) && hit_sep=","
                                if ((hit_cur_w > 0 && hit_cur_w + 2 + ${#hit_item} + ${#hit_sep} > s6_max_w)); then
                                    printf "\n%*s" "$s6_pad_w" ""
                                    hit_cur_w=0
                                elif ((hit_cur_w > 0)); then
                                    printf "  "
                                    ((hit_cur_w += 2))
                                fi
                                printf "%s%s" "$hit_item" "$hit_sep"
                                ((hit_cur_w += ${#hit_item} + ${#hit_sep}))
                            done
                            printf "${Font_Suffix}\n"
                        fi
                    fi
                fi
            )
            if [[ -n "$s6_body" ]]; then
                print_section_header "${L[s6_title]}"
                printf "%s\n" "$s6_body"
            fi
        fi

        printf '%72s\n' '' | tr ' ' '='
    )

    [[ -z "$PRIMARY_CC" && -n "$cc" ]] && PRIMARY_CC="$cc"

    # ---------------- Ephemeral Per-Stack SVG->PNG Generation & Upload ----------------
    local report_body="$report"
    local img_url=""
    if [[ $UPLOAD_IMG -eq 1 ]]; then
        ((quiet_buf == 0)) && start_spinner "$ip_disp" "${L[prog_img]}" 96
        local tmp_svg="$dir/report_v${stack}.svg"
        render_report_svg "Server DeepProbe · IPv${stack} · ${ip_disp}" "$tmp_svg" <<<"$report_body"
        img_url=$(upload_report_image "$tmp_svg")
        rm -f "$tmp_svg" "${tmp_svg%.svg}.png" 2>/dev/null || true
        ((quiet_buf == 0)) && stop_spinner
        if [[ -n "$img_url" ]]; then
            report+=$'\n'"$(printf "${Font_Cyan}%s${Font_Green}%s${Font_Suffix}" "${L[img_url]}" "$img_url")"
        fi
    fi
    if [[ "$stack" == "4" ]]; then
        IP4_IMG_URL="$img_url"
    else
        IP6_IMG_URL="$img_url"
    fi

    # ---------------- Build Structured JSON ----------------
    local json_obj
    json_obj=$(
        build_media_json() {
            local prefix="$1"; shift
            local -a pairs=("$@")
            local first=1 it fk lbl st reg mth ext
            printf "{"
            for it in "${pairs[@]}"; do
                fk="${it%%:*}"; lbl="${it#*:}"
                st=""; reg=""; mth=""; ext=""
                [[ -f "$dir/${prefix}${fk}" ]] && IFS='|' read -r st reg mth ext <"$dir/${prefix}${fk}"
                [[ $first -eq 1 ]] && first=0 || printf ","
                jq -cn --arg k "$lbl" --arg st "$st" --arg reg "$reg" --arg mth "$mth" --arg ext "$ext" \
                    '{($k): {status: $st, region: (if $reg=="" then null else $reg end), method: (if $mth=="" then null else $mth end), detail: (if $ext=="" then null else $ext end)}}' | sed 's/^{//;s/}$//'
            done
            printf "}"
        }

        local g_json a_json w_json r_json="{}"
        g_json=$(build_media_json "m_" "tiktok:TikTok" "disney:DisneyPlus" "netflix:Netflix" "youtube:YouTube" "amazon:AmazonPrimeVideo" "spotify:Spotify" "reddit:Reddit")
        a_json=$(build_media_json "a_" "chatgpt:ChatGPT" "claude:Claude" "gemini:Gemini" "grok:Grok" "meta:MetaAI")
        w_json=$(build_media_json "w_" "google:GoogleSearch" "cf:CloudflareWAF" "wiki:WikipediaEdit")
        if ((${#REG_KEYS[@]} > 0)); then
            local -a r_pairs=() i
            for ((i = 0; i < ${#REG_KEYS[@]}; i++)); do
                r_pairs+=("${REG_KEYS[i]}:${REG_LABELS[i]}")
            done
            r_json=$(build_media_json "reg_" "${r_pairs[@]}")
        fi

        local bl_t=0 bl_c=0 bl_m=0 bl_b=0 bf bst
        for bf in "$dir"/bl_*; do
            [[ -f "$bf" ]] || continue
            ((bl_t++))
            IFS='|' read -r bst _ <"$bf"
            case "$bst" in clean) ((bl_c++)) ;; marked) ((bl_m++)) ;; listed) ((bl_b++)) ;; esac
        done

        jq -cn \
            --arg ver "$IP_MOD_VERSION" \
            --arg project_url "$PROJECT_URL" \
            --arg time "${L[head_time_raw]}" \
            --arg ip "$ip_disp" \
            --arg stack "IPv${stack}" \
            --arg img_url "$img_url" \
            --arg asn "$asn" \
            --arg org "$org" \
            --arg prefix_assign "$l2_plain" \
            --arg lease_platform "$lease_name" \
            --arg prefix_history "$hist_plain" \
            --arg city "$city_str" \
            --arg cc "$cc" \
            --arg reg_cc "$reg_cc" \
            --arg tz "$tz" \
            --arg ggeo "$gem_loc" \
            --arg gcc "$gem_cc" \
            --arg mcc "$meta_cc" \
            --arg mcountry "$meta_name" \
            --argjson native "$([[ $is_native -eq 1 ]] && echo true || echo false)" \
            --arg ownership "$ownership_attr" \
            --argjson skip_mail "$SKIP_MAIL" \
            --arg s_ippure "$(kv_get "$dir/ippure" "score")" \
            --arg s_scam "$(kv_get "$dir/scamalytics" "score")" \
            --arg s_ipforai_env "$(kv_get "$dir/ipforai" "env_score")" \
            --arg s_ipquery "$(kv_get "$dir/ipquery" "score")" \
            --arg reg_suite "$suite" \
            --arg mail_p25 "$([[ -f "$dir/mail_local" ]] && cat "$dir/mail_local" || echo "")" \
            --arg mail_fcrdns "$([[ -f "$dir/mail_fcrdns" ]] && cut -d'|' -f1 <"$dir/mail_fcrdns" || echo "")" \
            --argjson global_media "$g_json" \
            --argjson ai_services "$a_json" \
            --argjson web_access "$w_json" \
            --argjson regional_media "$r_json" \
            --argjson bl_total "$bl_t" \
            --argjson bl_clean "$bl_c" \
            --argjson bl_marked "$bl_m" \
            --argjson bl_listed "$bl_b" \
            '{
                head: ({ version: $ver } + (if $project_url=="" then {} else { projectUrl: $project_url } end) + { time: $time, ip: $ip, stack: $stack, imageUrl: (if $img_url=="" then null else $img_url end) }),
                basic: {
                    asn: (if $asn=="" then null else ("AS"+$asn) end),
                    organization: (if $org=="" then null else $org end),
                    prefixAssignment: (if $prefix_assign=="" then null else $prefix_assign end),
                    leasePlatform: (if $lease_platform=="" then null else $lease_platform end),
                    prefixHistory: (if $prefix_history=="" then null else $prefix_history end),
                    city: (if $city=="" then null else $city end),
                    countryCode: (if $cc=="" then null else $cc end),
                    registeredCountryCode: (if $reg_cc=="" then null else $reg_cc end),
                    timezone: (if $tz=="" then null else $tz end),
                    googleGeo: (if $ggeo=="" then null else { location: $ggeo, countryCode: $gcc } end),
                    metaGeo: (if $mcc=="" then null else { countryCode: $mcc, country: $mcountry } end),
                    isNative: $native,
                    ownership: (if $ownership=="" then null else $ownership end)
                },
                scores: {
                    ippureFraudScore: (if $s_ippure=="" then null else ($s_ippure|tonumber) end),
                    scamalyticsScore: (if $s_scam=="" then null else ($s_scam|tonumber) end),
                    ipforaiRiskScore: (if $s_ipforai_env=="" then null else ([0, (100 - ($s_ipforai_env|tonumber))] | max) end),
                    ipqueryRiskScore: (if $s_ipquery=="" then null else ($s_ipquery|tonumber) end)
                },
                unlock: {
                    global: $global_media,
                    ai: $ai_services,
                    webAccess: $web_access,
                    regionalSuite: (if $reg_suite=="NONE" then null else $reg_suite end),
                    regional: (if $reg_suite=="NONE" then null else $regional_media end)
                },
                mail: (if $skip_mail == 1 then null else {
                    port25Outbound: (if ($mail_p25=="" or $mail_p25=="skip" or $mail_p25=="http_proxy") then null else $mail_p25 end),
                    fcrdns: (if $mail_fcrdns=="" then null else $mail_fcrdns end),
                    dnsbl: (if $bl_total == 0 then null else {
                        checked: $bl_total,
                        clean: $bl_clean,
                        marked: $bl_marked,
                        listed: $bl_listed
                    } end)
                } end)
            }'
    )
    if [[ $MODE_OUTPUT -eq 1 && "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]]; then
        local svg_ext="${OUTPUT_FILE##*.}"
        local svg_base="${OUTPUT_FILE%.*}"
        render_report_svg "Server DeepProbe · IPv${stack} · ${ip_disp}" "${svg_base}_ip_v${stack}.${svg_ext}" <<<"$report_body"
    fi

    if ((quiet_buf == 0)); then
        JSON_REPORTS+=("$json_obj")
        IP_ANSI_REPORTS+=("$report")
        if [[ $MODE_JSON -eq 0 ]]; then
            printf "%s\n\n" "$report"
        fi
    fi

    # ---------------- Build Rich Markdown Fragment for IPv4/IPv6 ----------------
    _md_unlock_status() {
        local st="$1" reg="$2" mth="$3"
        local tag=""
        if [[ "$LANG_CODE" == "en" ]]; then
            case "$st" in
                yes)     tag="✅ Yes" ;;
                pass)    tag="✅ Clean" ;;
                no)      tag="❌ Blocked" ;;
                cn)      tag="❌ China" ;;
                noprem)  tag="❌ NoPrem" ;;
                org)     tag="⚠️ Originals" ;;
                web)     tag="⚠️ WebOnly" ;;
                app)     tag="⚠️ AppOnly" ;;
                idc)     tag="⚠️ IDC" ;;
                captcha) tag="⚠️ CAPTCHA" ;;
                ro_edit) tag="⚠️ EditBlocked" ;;
                noipv6)  tag="➖ NoIPv6" ;;
                *)       tag="❌ Failed" ;;
            esac
        else
            case "$st" in
                yes)     tag="✅ 解锁" ;;
                pass)    tag="✅ 直通" ;;
                no)      tag="❌ 屏蔽" ;;
                cn)      tag="❌ 送中" ;;
                noprem)  tag="❌ 禁会员" ;;
                org)     tag="⚠️ 仅自制" ;;
                web)     tag="⚠️ 仅网页" ;;
                app)     tag="⚠️ 仅APP" ;;
                idc)     tag="⚠️ 机房受限" ;;
                captcha) tag="⚠️ 需验证" ;;
                ro_edit) tag="⚠️ 禁编辑" ;;
                noipv6)  tag="➖ 无IPv6" ;;
                *)       tag="❌ 失败" ;;
            esac
        fi
        [[ -n "$reg" && "$reg" != "-" && "$reg" != "null" ]] && tag+=" \`[${reg}]\`"
        [[ "$mth" == "dns" ]] && tag+=" *(DNS)*"
        printf '%s' "$tag"
    }

    local ip_md
    ip_md=$(
        local cn=1
        [[ "$LANG_CODE" == "en" ]] && cn=0
        local nat_md own_md
        if ((cn)); then
            [[ $is_native -eq 1 ]] && nat_md="原生 IP" || nat_md="广播 IP"
            case "$ownership_attr" in
                dual_isp)           own_md="双 ISP 家宽" ;;
                isp)                own_md="家宽 ISP" ;;
                single_isp_hosting) own_md="单 ISP 托管" ;;
                *)                  own_md="机房 / 云托管" ;;
            esac
            printf "### IPv%s 质量与流媒体/AI 解锁（\`%s\`）\n\n" "$stack" "$ip_disp"
            [[ -n "$img_url" ]] && printf "![IPv%s 质量与解锁报告](%s)\n\n" "$stack" "$img_url"
            printf "| 基础与风控维度 | 检测结果 |\n| :--- | :--- |\n"
            printf "| **ASN / 组织** | \`%s\` · %s |\n" "${asn:+AS$asn}" "${org:-未知}"
            [[ -n "$l2_plain" ]] && printf "| **网段归属** | \`%s\`%s |\n" "$l2_plain" "${lease_name:+ · 租赁平台: \`$lease_name\`}"
            printf "| **地区与属性** | 注册地 \`[%s]\` / 使用地 \`[%s] %s\` · **%s · %s** |\n" "${reg_cc:--}" "${cc:--}" "${country_name:-}" "$nat_md" "$own_md"
            if [[ -n "$gem_loc" || -n "$meta_cc" ]]; then
                printf "| **Google / Meta 定位** | Google: \`[%s] %s\` · Meta: \`[%s] %s\` |\n" "${gem_cc:-?}" "${gem_loc:--}" "${meta_cc:-?}" "${meta_name:--}"
            fi
        else
            [[ $is_native -eq 1 ]] && nat_md="Native IP" || nat_md="Broadcast IP"
            own_md="$ownership_attr"
            printf "### IPv%s Quality & Unlock Report (\`%s\`)\n\n" "$stack" "$ip_disp"
            [[ -n "$img_url" ]] && printf "![IPv%s Quality Report](%s)\n\n" "$stack" "$img_url"
            printf "| Attribute | Value |\n| :--- | :--- |\n"
            printf "| **ASN / Org** | \`%s\` · %s |\n" "${asn:+AS$asn}" "${org:-Unknown}"
            printf "| **Geo & Type** | Reg \`[%s]\` / Geo \`[%s] %s\` · **%s · %s** |\n" "${reg_cc:--}" "${cc:--}" "${country_name:-}" "$nat_md" "$own_md"
        fi

        local s_ip1 s_sc1 s_env1 s_iq1 s_ai_r=""
        s_ip1=$(kv_get "$dir/ippure" "score")
        s_sc1=$(kv_get "$dir/scamalytics" "score")
        s_env1=$(kv_get "$dir/ipforai" "env_score")
        s_iq1=$(kv_get "$dir/ipquery" "score")
        if [[ "$s_env1" =~ ^[0-9]+$ ]]; then
            s_ai_r=$((100 - s_env1))
            ((s_ai_r < 0)) && s_ai_r=0
        fi
        if ((cn)); then
            printf "| **多源风险评分** | IPPure: \`%s\` · Scamalytics: \`%s\` · IPForAI: \`%s\` · IPQuery: \`%s\` |\n" \
                "${s_ip1:-N/A}" "${s_sc1:-N/A}" "${s_ai_r:-N/A}" "${s_iq1:-N/A}"
        else
            printf "| **Risk Scores** | IPPure: \`%s\` · Scamalytics: \`%s\` · IPForAI: \`%s\` · IPQuery: \`%s\` |\n" \
                "${s_ip1:-N/A}" "${s_sc1:-N/A}" "${s_ai_r:-N/A}" "${s_iq1:-N/A}"
        fi

        if [[ $SKIP_MAIL -eq 0 ]]; then
            local mp25="" mfcr="" bl_t=0 bl_b=0 bf bst
            [[ -f "$dir/mail_local" ]] && mp25=$(cat "$dir/mail_local")
            [[ -f "$dir/mail_fcrdns" ]] && mfcr=$(cut -d'|' -f1 <"$dir/mail_fcrdns")
            for bf in "$dir"/bl_*; do
                [[ -f "$bf" ]] || continue
                ((bl_t++))
                IFS='|' read -r bst _ <"$bf"
                [[ "$bst" == "listed" ]] && ((bl_b++))
            done
            if ((cn)); then
                printf "| **邮局与黑名单** | 25端口: \`%s\` · FCrDNS: \`%s\`%s |\n" \
                    "${mp25:-N/A}" "${mfcr:-N/A}" "$( ((bl_t > 0)) && printf " · DNSBL命中: \`%d / %d\`" "$bl_b" "$bl_t" || true )"
            else
                printf "| **Mail & DNSBL** | Port 25: \`%s\` · FCrDNS: \`%s\`%s |\n" \
                    "${mp25:-N/A}" "${mfcr:-N/A}" "$( ((bl_t > 0)) && printf " · DNSBL Listed: \`%d / %d\`" "$bl_b" "$bl_t" || true )"
            fi
        fi
        printf "\n"

        # Streaming & AI Unlock compact table
        if ((cn)); then
            printf "| 类别 | 服务解锁状态 |\n| :--- | :--- |\n"
        else
            printf "| Category | Unlock Results |\n| :--- | :--- |\n"
        fi
        local -a g_items=("tiktok:TikTok" "disney:Disney+" "netflix:Netflix" "youtube:YouTube" "amazon:PrimeVideo" "spotify:Spotify" "reddit:Reddit")
        local row_parts="" it fk lbl st reg mth
        for it in "${g_items[@]}"; do
            fk="${it%%:*}"; lbl="${it#*:}"; st="bad"; reg=""; mth=""
            [[ -f "$dir/m_${fk}" ]] && IFS='|' read -r st reg mth _ <"$dir/m_${fk}"
            [[ -n "$row_parts" ]] && row_parts+=" · "
            row_parts+="**${lbl}**: $(_md_unlock_status "$st" "$reg" "$mth")"
        done
        if ((cn)); then
            printf "| **跨国流媒体** | %s |\n" "$row_parts"
        else
            printf "| **Global Media** | %s |\n" "$row_parts"
        fi

        local -a a_items=("chatgpt:ChatGPT" "claude:Claude" "gemini:Gemini" "grok:Grok" "meta:MetaAI")
        row_parts=""
        for it in "${a_items[@]}"; do
            fk="${it%%:*}"; lbl="${it#*:}"; st="bad"; reg=""; mth=""
            [[ -f "$dir/a_${fk}" ]] && IFS='|' read -r st reg mth _ <"$dir/a_${fk}"
            [[ -n "$row_parts" ]] && row_parts+=" · "
            row_parts+="**${lbl}**: $(_md_unlock_status "$st" "$reg" "$mth")"
        done
        if ((cn)); then
            printf "| **AI 服务** | %s |\n" "$row_parts"
        else
            printf "| **AI Services** | %s |\n" "$row_parts"
        fi

        local -a w_items=("google:Google" "cf:CF-WAF" "wiki:WikiEdit")
        row_parts=""
        for it in "${w_items[@]}"; do
            fk="${it%%:*}"; lbl="${it#*:}"; st="bad"; reg=""; mth=""
            [[ -f "$dir/w_${fk}" ]] && IFS='|' read -r st reg mth _ <"$dir/w_${fk}"
            [[ -n "$row_parts" ]] && row_parts+=" · "
            row_parts+="**${lbl}**: $(_md_unlock_status "$st" "$reg" "$mth")"
        done
        if ((cn)); then
            printf "| **搜索与站点风控** | %s |\n" "$row_parts"
        else
            printf "| **Search & Web Access** | %s |\n" "$row_parts"
        fi

        if ((${#REG_KEYS[@]} > 0)); then
            row_parts=""
            local ri
            for ((ri = 0; ri < ${#REG_KEYS[@]}; ri++)); do
                fk="${REG_KEYS[ri]}"; lbl="${REG_LABELS[ri]}"; st="bad"; reg=""; mth=""
                [[ -f "$dir/reg_${fk}" ]] && IFS='|' read -r st reg mth _ <"$dir/reg_${fk}"
                [[ -n "$row_parts" ]] && row_parts+=" · "
                row_parts+="**${lbl}**: $(_md_unlock_status "$st" "$reg" "$mth")"
            done
            if ((cn)); then
                printf "| **地区流媒体 (%s)** | %s |\n" "$REG_SUITE_TITLE" "$row_parts"
            else
                printf "| **Regional (%s)** | %s |\n" "$REG_SUITE_TITLE" "$row_parts"
            fi
        fi
        printf "\n"
    )
    if ((quiet_buf == 1)); then
        printf '%s' "$img_url" >"$dir/out.img"
        printf '%s' "$cc" >"$dir/out.cc"
        printf '%s' "$json_obj" >"$dir/out.json"
        printf '%s' "$report" >"$dir/out.ansi"
        printf '%s' "$ip_md" >"$dir/out.md"
        return 0
    fi
    IP_MD_SECTIONS+=("$ip_md")
}

run_module_ip() {
    local ip_live_av=0
    IFS='|' read -r _ ip_live_av _ _ <<<"$(read_live_mem_kb)"
    # Run IPv4 and IPv6 concurrently when >= 384 MiB RAM is free; fall back to sequential on ultra-low-RAM (<384 MiB) boxes
    if [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 && $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && ((ip_live_av == 0 || ip_live_av >= 393216)); then
        local tag_lbl="IPv4 + IPv6"
        [[ "$LANG_CODE" == "cn" ]] && tag_lbl="双栈 IP 质量"
        start_spinner "$tag_lbl" "${L[prog_db]}" 45
        inspect_ip "$IPV4" 4 1 &
        local pid4=$!
        inspect_ip "$IPV6" 6 1 &
        local pid6=$!
        wait "$pid4" 2>/dev/null || true
        wait "$pid6" 2>/dev/null || true
        stop_spinner

        local st d_st st_img st_cc st_json st_ansi st_md
        for st in 4 6; do
            d_st="$WORK_ROOT/run_v${st}"
            [[ -f "$d_st/out.ansi" ]] || continue
            st_img=$(cat "$d_st/out.img" 2>/dev/null || true)
            st_cc=$(cat "$d_st/out.cc" 2>/dev/null || true)
            st_json=$(cat "$d_st/out.json" 2>/dev/null || true)
            st_ansi=$(cat "$d_st/out.ansi" 2>/dev/null || true)
            st_md=$(cat "$d_st/out.md" 2>/dev/null || true)
            if [[ "$st" == "4" ]]; then
                IP4_IMG_URL="$st_img"
            else
                IP6_IMG_URL="$st_img"
            fi
            [[ -z "$PRIMARY_CC" && -n "$st_cc" ]] && PRIMARY_CC="$st_cc"
            [[ -n "$st_json" ]] && JSON_REPORTS+=("$st_json")
            [[ -n "$st_ansi" ]] && IP_ANSI_REPORTS+=("$st_ansi")
            if [[ $MODE_JSON -eq 0 && -n "$st_ansi" ]]; then
                printf "%s\n\n" "$st_ansi"
            fi
            [[ -n "$st_md" ]] && IP_MD_SECTIONS+=("$st_md")
        done
        return 0
    fi
    [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && inspect_ip "$IPV4" 4 0
    [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && inspect_ip "$IPV6" 6 0
    return 0
}

# ============================ MODULE: 50_mod_net.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Module 3: Network Stack, Global & China 3-ISP Dual-Stack TCP 80 Latency,
#           NextTrace 9-Route Return Path Analysis & Global Throughput Benchmark
# ==============================================================================

NET_MOD_VERSION="v2026.12.25"

# Format Mbps nicely (e.g. 845 Mbps, 9.42 Gbps, or -)
fmt_mbps() {
    local mbps="${1:-}"
    awk -v m="$mbps" 'BEGIN {
        if (m == "" || m == "-" || m + 0 <= 0) { printf "-"; exit }
        v = m + 0
        if (v >= 10000) printf "%.1f Gbps", v / 1000.0
        else if (v >= 1000) printf "%.2f Gbps", v / 1000.0
        else if (v >= 100) printf "%.0f Mbps", v
        else printf "%.1f Mbps", v
    }'
}

# Normalize positive millisecond value preserving sub-millisecond 0.xx precision
# (<1ms -> 2 decimals e.g. 0.24, >=1ms -> 1 decimal e.g. 6.5; invalid/<=0 -> empty)
fmt_ms_val() {
    local ms="${1:-}"
    LC_ALL=C awk -v m="$ms" 'BEGIN {
        if (m == "" || m == "-" || m !~ /^[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$/ || m + 0 <= 0) exit
        v = m + 0
        if (v < 0.01) v = 0.01
        if (v < 0.995) printf "%.2f", v
        else printf "%.1f", v
    }'
}

# Format millisecond latency token with "ms" suffix (never rounds 0.xx ms down to 0ms)
# (<1ms -> 0.xxms, 1..9.9ms -> x.xms, >=10ms -> xxms; invalid/<=0 -> -)
fmt_lat_ms() {
    local ms="${1:-}"
    LC_ALL=C awk -v m="$ms" 'BEGIN {
        if (m == "" || m == "-" || m !~ /^[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$/ || m + 0 <= 0) { printf "-"; exit }
        v = m + 0
        if (v < 0.01) v = 0.01
        if (v < 0.995) printf "%.2fms", v
        else if (v < 9.95) printf "%.1fms", v
        else printf "%.0fms", v
    }'
}

# Format TCP retransmit count compactly and uniformly (<10k exact, 10k..99.9k -> xx.xk, >=100k -> xxxk, >=1M -> x.xxM)
fmt_retr_num() {
    local r="${1:--}"
    if [[ "$r" =~ ^[0-9]+$ ]]; then
        LC_ALL=C awk -v x="$r" 'BEGIN {
            if (x >= 1000000) printf "%.2fM", x / 1000000.0
            else if (x >= 100000) printf "%.0fk", x / 1000.0
            else if (x >= 10000) printf "%.1fk", x / 1000.0
            else printf "%d", x
        }'
    else
        printf '%s' "$r"
    fi
}

# Order already-shuffled candidate endpoints of a single city hub by measured RTT:
# Keeps all low-RTT local-tier endpoints (within min_rtt + 2.5ms and 1.5x*min_rtt + 1.0ms)
# in their incoming shuffled order for load spreading, pushes tromboning/detour endpoints
# (e.g. Leaseweb London routing via Amsterdam at 8ms vs local London 1.2ms) behind them sorted by RTT,
# and appends unreached endpoints as last-resort fallbacks.
# Stdin lines: idx|rtt_or_empty|endpoint_spec
# Output: chosen_rtt|ordered_endpoints_spec (empty if 0 endpoints reachable)
order_hub_endpoints_by_rtt() {
    LC_ALL=C awk -F'|' '
    NF >= 3 {
        idx = $1 + 0
        rtt = $2
        ep = $3
        for (k = 4; k <= NF; k++) ep = ep "|" $k
        n++
        a_idx[n] = idx
        a_ep[n] = ep
        if (rtt ~ /^[0-9]+(\.[0-9]+)?$/ && rtt + 0 > 0) {
            v = rtt + 0
            a_ok[n] = 1
            a_rtt[n] = v
            a_rtts[n] = rtt
            if (!has_ok || v < min_rtt) {
                min_rtt = v
                has_ok = 1
            }
        } else {
            a_ok[n] = 0
            a_rtt[n] = 999999
        }
    }
    END {
        if (!has_ok) exit
        # Preserve incoming shuffled index order first
        for (i = 1; i <= n; i++) {
            for (j = i + 1; j <= n; j++) {
                if (a_idx[j] < a_idx[i]) {
                    t = a_idx[i]; a_idx[i] = a_idx[j]; a_idx[j] = t
                    t = a_ep[i];  a_ep[i]  = a_ep[j];  a_ep[j]  = t
                    t = a_ok[i];  a_ok[i]  = a_ok[j];  a_ok[j]  = t
                    t = a_rtt[i]; a_rtt[i] = a_rtt[j]; a_rtt[j] = t
                    t = a_rtts[i]; a_rtts[i] = a_rtts[j]; a_rtts[j] = t
                }
            }
        }
        lim1 = min_rtt + 2.5
        lim2 = min_rtt * 1.5 + 1.0
        thresh = (lim1 < lim2 ? lim1 : lim2)

        chosen_rtt = ""
        ordered = ""
        n2 = 0
        for (i = 1; i <= n; i++) {
            if (a_ok[i] && a_rtt[i] <= thresh) {
                if (chosen_rtt == "") chosen_rtt = a_rtts[i]
                ordered = (ordered == "" ? a_ep[i] : ordered ";" a_ep[i])
            } else if (a_ok[i]) {
                n2++
                b_rtt[n2] = a_rtt[i]
                b_rtts[n2] = a_rtts[i]
                b_ep[n2] = a_ep[i]
            }
        }
        for (i = 1; i <= n2; i++) {
            for (j = i + 1; j <= n2; j++) {
                if (b_rtt[j] < b_rtt[i]) {
                    t = b_rtt[i];  b_rtt[i]  = b_rtt[j];  b_rtt[j]  = t
                    t = b_rtts[i]; b_rtts[i] = b_rtts[j]; b_rtts[j] = t
                    t = b_ep[i];   b_ep[i]   = b_ep[j];   b_ep[j]   = t
                }
            }
            if (chosen_rtt == "") chosen_rtt = b_rtts[i]
            ordered = (ordered == "" ? b_ep[i] : ordered ";" b_ep[i])
        }
        for (i = 1; i <= n; i++) {
            if (!a_ok[i]) {
                ordered = (ordered == "" ? a_ep[i] : ordered ";" a_ep[i])
            }
        }
        if (chosen_rtt != "" && ordered != "") {
            printf "%s|%s\n", chosen_rtt, ordered
        }
    }'
}

# Pure TCP handshake latency & packet loss probe across N samples (IPv4 or IPv6)
# Args: <stack: 4|6> <host> <port> <count>
# Output: avg_ms|loss_pct
probe_tcp_latency_stack() {
    local stack="$1" host="$2" tcp_port="${3:-80}" count="${4:-10}"
    local target_host="$host"
    if [[ -z "$RAW_PROXY" ]]; then
        if [[ "$stack" == "4" ]]; then
            if [[ ! "$host" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && command -v getent >/dev/null 2>&1; then
                target_host=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
            fi
        else
            if [[ "$host" != *:* ]] && command -v getent >/dev/null 2>&1; then
                target_host=$(getent ahostsv6 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
            fi
        fi
        if [[ -z "$target_host" ]]; then
            printf '|100\n'
            return 0
        fi
    fi

    local url_target="http://${target_host}:${tcp_port}"
    [[ "$target_host" == *:* && "$target_host" != \[* ]] && url_target="http://[${target_host}]:${tcp_port}"

    local ok=0 sum_ms="0" i t_out t_dns t_conn rc
    for ((i = 1; i <= count; i++)); do
        rc=0; t_dns="0"; t_conn="0"
        t_out=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${stack}" --no-keepalive \
            -H "Connection: close" -o /dev/null -s \
            --connect-timeout 1.0 --max-time 1.3 -w '%{time_namelookup} %{time_connect}' "$url_target" 2>/dev/null) || rc=$?
        IFS=' ' read -r t_dns t_conn <<<"$t_out"
        if [[ "$rc" -ne 6 && "$rc" -ne 7 ]] && \
           LC_ALL=C awk -v d="${t_dns:-0}" -v c="${t_conn:-0}" 'BEGIN { exit !(c + 0 > 0.000001 && (c - d) >= -0.001) }'; then
            ((ok++))
            sum_ms=$(LC_ALL=C awk -v s="$sum_ms" -v d="${t_dns:-0}" -v c="${t_conn:-0}" 'BEGIN {
                rtt = (c - d) * 1000.0
                if (rtt < 0.01) rtt = 0.01
                printf "%.4f", s + rtt
            }')
        elif ((i == 3 && ok == 0)); then
            # Fast abort if first 3 consecutive probes all fail/timeout on an unreachable stack/port
            break
        fi
    done

    if ((ok > 0)); then
        local avg_tcp loss_tcp
        avg_tcp=$(LC_ALL=C awk -v s="$sum_ms" -v n="$ok" 'BEGIN {
            v = s / n
            if (v < 0.01) v = 0.01
            if (v < 0.995) printf "%.2f", v
            else printf "%.1f", v
        }')
        loss_tcp=$(((count - ok) * 100 / count))
        printf '%s|%s\n' "$avg_tcp" "$loss_tcp"
        return 0
    fi

    printf '|100\n'
    return 0
}

# Measure latency & packet loss to global hub (ICMP ping preferred; falls back to TCP handshake)
# Args: <host> <tcp_port> <count>
# Output: avg_ms|loss_pct
probe_host_latency() {
    local host="$1" tcp_port="${2:-80}" count="${3:-10}"
    local fam="4"
    [[ $HAS_V4 -eq 0 && $HAS_V6 -eq 1 ]] && fam="6"

    local ip_target="$host"
    if [[ "$fam" == "4" && ! "$host" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && command -v getent >/dev/null 2>&1; then
        local resolved
        resolved=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
        [[ -n "$resolved" ]] && ip_target="$resolved"
    elif [[ "$fam" == "6" && "$host" != *:* ]] && command -v getent >/dev/null 2>&1; then
        local resolved6
        resolved6=$(getent ahostsv6 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
        [[ -n "$resolved6" ]] && ip_target="$resolved6"
    fi

    if command -v ping >/dev/null 2>&1 && [[ -z "$RAW_PROXY" && -n "$ip_target" ]]; then
        local p_out loss="" avg=""
        local -a p_args=(-"$fam" -n -c "$count" -i 0.15 -W 1)
        [[ -n "$USE_NIC" ]] && p_args+=(-I "$USE_NIC")
        p_out=$(LC_ALL=C ping "${p_args[@]}" "$ip_target" 2>/dev/null || true)
        loss=$(awk -F',' '/packet loss/ {for(i=1;i<=NF;i++) if($i ~ /loss/){gsub(/[^0-9.]/,"",$i); print int($i+0.5); exit}}' <<<"$p_out")
        avg=$(LC_ALL=C awk '/^(rtt|round-trip).*=/ {
            sub(/^.*=[ \t]*/, "", $0)
            split($0, f, "/")
            if (f[2] ~ /^[0-9]+(\.[0-9]+)?$/) {
                v = f[2] + 0
                if (v < 0.01) v = 0.01
                if (v < 0.995) printf "%.2f", v
                else printf "%.1f", v
            }
            exit
        }' <<<"$p_out")
        if [[ -n "$avg" && "${loss:-100}" != "100" ]]; then
            # Cross-verify non-zero ICMP packet loss against TCP handshakes to filter out
            # router/edge ICMP CoPP rate-limiting (e.g. Leaseweb speedtest nodes policing 150ms ping bursts).
            if [[ "${loss:-0}" =~ ^[0-9]+$ ]] && ((loss > 0)); then
                local tcp_chk="" tcp_avg="" tcp_loss=""
                tcp_chk=$(probe_tcp_latency_stack "$fam" "$host" "$tcp_port" "$count")
                IFS='|' read -r tcp_avg tcp_loss <<<"$tcp_chk"
                if [[ -n "$tcp_avg" && "$tcp_loss" =~ ^[0-9]+$ ]] && ((tcp_loss < loss)); then
                    loss="$tcp_loss"
                fi
            fi
            printf '%s|%s\n' "$avg" "${loss:-0}"
            return 0
        fi
    fi

    probe_tcp_latency_stack "$fam" "$host" "$tcp_port" "$count"
}

# Fast 1.4s TCP port reachability & pure SYN/SYN-ACK handshake RTT check (excludes DNS lookup latency)
probe_tcp_port_ms() {
    local host="$1" port="$2" fam="${3:-4}"
    local url_h="$host"
    [[ "$host" == *:* && "$host" != \[* ]] && url_h="[${host}]"
    local t_out t_dns="0" t_conn="0" http_rc=0
    t_out=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -o /dev/null -s \
        --connect-timeout 1.4 --max-time 1.7 -w '%{time_namelookup} %{time_connect}' "http://${url_h}:${port}" 2>/dev/null) || http_rc=$?
    IFS=' ' read -r t_dns t_conn <<<"$t_out"
    if [[ "$http_rc" -ne 6 && "$http_rc" -ne 7 ]] && \
       LC_ALL=C awk -v d="${t_dns:-0}" -v c="${t_conn:-0}" 'BEGIN { exit !(c + 0 > 0.000001 && (c - d) >= -0.001) }'; then
        LC_ALL=C awk -v d="${t_dns:-0}" -v c="${t_conn:-0}" 'BEGIN {
            rtt = (c - d) * 1000.0
            if (rtt < 0.01) rtt = 0.01
            if (rtt < 0.995) printf "%.2f", rtt
            else printf "%.1f", rtt
        }'
        return 0
    fi
    return 1
}

# Qualitative China 3-ISP Return Route Classifier
# Input stdin: pipe-delimited raw hop lines (hop|ip|ptr|ms|asn|country|prov|city|label|org...)
# Args: <target_isp: CT|CU|CM>
# Output: tier_code|tier_badge_text|last_ms|transit_path_summary
classify_cn_return_route() {
    local target_isp="$1"
    LC_ALL=C awk -F'|' -v ISP="$target_isp" -v LANG_C="$LANG_CODE" '
    function asn_tag(a) {
        sub(/^AS/, "", a)
        if (a == "4809") return "CN2"
        if (a == "23764") return "CTGNet"
        if (a == "4134") return "163"
        if (a ~ /^(4811|4812|4813|4816|4835|4847|17638|23724)$/) return "CT"
        if (a == "9929") return "9929"
        if (a == "10099") return "CUG"
        if (a == "4837") return "4837"
        if (a ~ /^(17621|17622|17623|17816)$/) return "CU"
        if (a == "58807") return "CMIN2"
        if (a == "58453") return "CMI"
        if (a == "9808") return "CMNET"
        if (a ~ /^(24400|24444|24445|24547|56040|56041|56042|56044|56046|56047|56048)$/) return "CMCC"
        if (a == "4538") return "CERNET"
        if (a == "174") return "Cogent"
        if (a == "1299") return "Arelion"
        if (a == "2914") return "NTT"
        if (a == "3356") return "Lumen"
        if (a == "3257") return "GTT"
        if (a == "3491") return "PCCW"
        if (a == "4637") return "Telstra"
        if (a == "6453") return "Tata"
        if (a == "6939") return "HE"
        if (a == "6461") return "Zayo"
        if (a == "7018") return "AT&T"
        if (a == "1239") return "Sprint"
        if (a == "5511") return "Orange"
        if (a == "6762") return "Sparkle"
        if (a == "6830") return "Liberty"
        if (a == "3320") return "DTAG"
        if (a == "1273") return "Vodafone"
        if (a == "17676") return "SoftBank"
        if (a == "2497") return "IIJ"
        if (a == "2516") return "KDDI"
        if (a == "9269") return "HKBN"
        if (a == "9304") return "HGC"
        if (a == "45102") return "Alibaba"
        if (a == "132203" || a == "45090") return "Tencent"
        if (a == "13335") return "Cloudflare"
        if (a == "16276") return "OVH"
        if (a == "24940") return "Hetzner"
        if (a == "60068") return "CDN77"
        if (a == "9009") return "M247"
        if (a == "20473") return "Choopa"
        return ""
    }
    BEGIN {
        has_5943 = 0; first_5943 = 999; has_20297 = 0; first_20297 = 999
        has_4809 = 0; has_23764 = 0; has_4134 = 0
        has_9929 = 0; has_10099 = 0; has_4837 = 0
        has_58807 = 0; has_58453 = 0; has_9808 = 0
        has_sb = 0; has_iij = 0
        last_ms = ""; n_chain = 0
    }
    $1 ~ /^[0-9]+$/ {
        hop = $1 + 0
        ip = $2
        ms = $4
        asn = $5
        sub(/^AS/, "", asn)
        lbl = $9 " " $10
        llbl = tolower(lbl)
        if (ms ~ /^[0-9]+(\.[0-9]+)?$/ && ms + 0 > 0) {
            v_ms = ms + 0
            if (v_ms < 0.01) v_ms = 0.01
            if (v_ms < 0.995) last_ms = sprintf("%.2fms", v_ms)
            else if (v_ms < 9.95) last_ms = sprintf("%.1fms", v_ms)
            else last_ms = sprintf("%.0fms", v_ms)
        }

        if (ip ~ /^59\.43\./) { has_5943 = 1; if (hop < first_5943) first_5943 = hop }
        else if (ip ~ /^202\.97\./) { has_20297 = 1; if (hop < first_20297) first_20297 = hop }
        else if (ip ~ /^218\.105\.|^210\.51\./ && (asn == "" || asn == "9929")) { has_9929 = 1 }
        else if (ip ~ /^219\.158\./) { has_4837 = 1 }
        else if (ip ~ /^223\.118\.|^223\.119\.|^223\.120\.|^223\.121\./ && asn != "58807") { has_58453 = 1 }

        if (asn == "4809" || llbl ~ /cn2/) has_4809 = 1
        if (asn == "23764" || llbl ~ /ctgnet/) has_23764 = 1
        if (asn == "4134") has_4134 = 1
        if (asn == "9929") has_9929 = 1
        if (asn == "10099") has_10099 = 1
        if (asn == "4837") has_4837 = 1
        if (asn == "58807" || llbl ~ /cmin2/) has_58807 = 1
        if (asn == "58453") has_58453 = 1
        if (asn == "9808") has_9808 = 1
        if (asn == "17676") has_sb = 1
        if (asn == "2497") has_iij = 1

        ctag = asn_tag(asn)
        if (ctag == "" && ip ~ /^59\.43\./) ctag = "CN2"
        if (ctag == "" && ip ~ /^202\.97\./) ctag = "163"
        if (ctag == "" && ip ~ /^218\.105\./) ctag = "9929"
        if (ctag == "" && ip ~ /^219\.158\./) ctag = "4837"
        if (ctag == "" && ip ~ /^223\.(118|119|120|121)\./) ctag = "CMI"
        if (ctag != "" && (n_chain == 0 || chain[n_chain] != ctag)) {
            chain[++n_chain] = ctag
        }
    }
    END {
        tier = "std"; badge = "Direct"
        if (ISP == "CM") {
            if (has_58807) {
                tier = "gia"; badge = "CMIN2"
            } else if (has_5943 || has_4809) {
                tier = "gia"; badge = "CN2->CM"
            } else if (has_9929) {
                tier = "gia"; badge = "9929->CM"
            } else if (has_58453 || has_9808) {
                tier = "std"; badge = (LANG_C == "en" ? "CMI" : "CMI 骨干")
            } else if (has_sb) {
                tier = "mid"; badge = "SoftBank"
            } else if (has_iij) {
                tier = "mid"; badge = "IIJ"
            } else {
                tier = "std"; badge = (LANG_C == "en" ? "CM Direct" : "移动直连")
            }
        } else if (ISP == "CU") {
            if (has_9929) {
                tier = "gia"; badge = "CUII 9929"
            } else if (has_5943 || has_4809) {
                tier = "gia"; badge = "CN2->CU"
            } else if (has_58807) {
                tier = "gia"; badge = "CMIN2->CU"
            } else if (has_10099 && has_4837) {
                tier = "mid"; badge = "CUG+4837"
            } else if (has_10099) {
                tier = "mid"; badge = "CUG 10099"
            } else if (has_4837) {
                tier = "std"; badge = (LANG_C == "en" ? "CU 4837" : "4837 骨干")
            } else if (has_sb) {
                tier = "mid"; badge = "SoftBank"
            } else if (has_iij) {
                tier = "mid"; badge = "IIJ"
            } else {
                tier = "std"; badge = (LANG_C == "en" ? "CU Direct" : "联通直连")
            }
        } else {
            if (has_23764 && (has_5943 || has_4809)) {
                tier = "gia"; badge = "CTG+GIA"
            } else if (has_5943 || has_4809) {
                if (has_20297 && first_20297 < first_5943) {
                    tier = "gt"; badge = "CN2 GT"
                } else {
                    tier = "gia"; badge = "CN2 GIA"
                }
            } else if (has_23764) {
                tier = "gia"; badge = "CTGNet"
            } else if (has_9929) {
                tier = "gia"; badge = "9929->CT"
            } else if (has_58807) {
                tier = "gia"; badge = "CMIN2->CT"
            } else if (has_4134 || has_20297) {
                tier = "std"; badge = (LANG_C == "en" ? "CT 163" : "163 骨干")
            } else if (has_sb) {
                tier = "mid"; badge = "SoftBank"
            } else if (has_iij) {
                tier = "mid"; badge = "IIJ"
            } else {
                tier = "std"; badge = (LANG_C == "en" ? "CT Direct" : "电信直连")
            }
        }

        path_s = ""
        for (i = 1; i <= n_chain; i++) {
            path_s = (path_s == "" ? chain[i] : path_s "->" chain[i])
        }
        if (path_s == "") path_s = "-"
        printf "%s|%s|%s|%s\n", tier, badge, (last_ms == "" ? "-" : last_ms), path_s
    }'
}

# Execute single return-route trace using NextTrace (or native traceroute fallback)
run_single_return_trace() {
    local nt_bin="$1" host="$2" fallback_ip="$3" isp="$4" out_prefix="$5"
    local fam="4" target_ip=""
    if [[ $HAS_V4 -eq 1 ]]; then
        if command -v getent >/dev/null 2>&1; then
            target_ip=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
        fi
        [[ -z "$target_ip" ]] && target_ip="$fallback_ip"
    else
        fam="6"
        if command -v getent >/dev/null 2>&1; then
            target_ip=$(getent ahostsv6 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
        fi
        [[ -z "$target_ip" ]] && return 0
    fi

    local raw_out=""
    if [[ -n "$nt_bin" ]]; then
        local -a nt_args=(-"$fam" -n -M -C -q 1 -m 22 --raw)
        [[ -n "$USE_NIC" ]] && nt_args+=(-s "$USE_NIC")
        raw_out=$(HOME="$WORK_ROOT/home" timeout 14 "$nt_bin" "${nt_args[@]}" "$target_ip" 2>/dev/null || true)
        local valid_hops
        valid_hops=$(awk -F'|' '$1 ~ /^[0-9]+$/ && $2 != "*" && $2 != "" {c++} END {print c+0}' <<<"$raw_out")
        if ((valid_hops < 3)); then
            local tcp_out
            tcp_out=$(HOME="$WORK_ROOT/home" timeout 14 "$nt_bin" "${nt_args[@]}" -T -p 80 "$target_ip" 2>/dev/null || true)
            local tcp_hops
            tcp_hops=$(awk -F'|' '$1 ~ /^[0-9]+$/ && $2 != "*" && $2 != "" {c++} END {print c+0}' <<<"$tcp_out")
            ((tcp_hops > valid_hops)) && raw_out="$tcp_out"
        fi
    elif command -v traceroute >/dev/null 2>&1; then
        raw_out=$(LC_ALL=C timeout 14 traceroute -"$fam" -n -q 1 -w 1 -m 22 "$target_ip" 2>/dev/null | awk '
            $1 ~ /^[0-9]+$/ {
                hop = $1; ip = $2; ms = ""
                for (i = 3; i <= NF; i++) if ($i ~ /^[0-9.]+$/ && $(i+1) == "ms") { ms = $i; break }
                printf "%s|%s||%s||||||\n", hop, ip, ms
            }' || true)
    fi

    local clean_hops
    clean_hops=$(awk -F'|' '$1 ~ /^[0-9]+$/ { print }' <<<"$raw_out")
    printf '%s\n' "$clean_hops" >"${out_prefix}.raw"
    classify_cn_return_route "$isp" <<<"$clean_hops" >"${out_prefix}.sum"

    awk -F'|' '
    $1 ~ /^[0-9]+$/ {
        hop = $1; ip = $2
        if (ip == "*" || ip == "") {
            printf "%2d  *\n", hop
            next
        }
        ms = ($4 != "" ? $4 "ms" : "-")
        asn = ($5 != "" ? "AS" $5 : "-")
        sub(/^ASAS/, "AS", asn)
        geo = $6
        if ($7 != "" && $7 != $6) geo = geo " " $7
        if ($8 != "" && $8 != $7) geo = geo " " $8
        org = ($9 != "" ? $9 : $10)
        gsub(/^[ \t]+|[ \t]+$/, "", geo)
        gsub(/^[ \t]+|[ \t]+$/, "", org)
        printf "%2d  %-16s  %8s  %-9s  %s%s\n", hop, ip, ms, asn, geo, (org != "" ? " [" org "]" : "")
    }' <<<"$clean_hops" >"${out_prefix}.pretty"
}

# ==============================================================================
# iperf3 Runner (Supports -P 8 Multi-Thread & -P 1 Strict Single-Thread)
# Supports primary/backup endpoints ("host1:lo1:hi1;host2:lo2:hi2") + port-hopping
# Output: up_mbps|down_mbps|ping_ms|retr|total_bytes
# ==============================================================================
run_iperf3_single_endpoint() {
    local iperf_bin="$1" host="$2" port_lo="$3" port_hi="$4" threads="$5" dur="${6:-4}" fam="${7:-4}" known_rtt="${8:-}"
    local ping_ms="$known_rtt"
    if [[ -z "$ping_ms" ]]; then
        ping_ms=$(probe_tcp_port_ms "$host" "$port_lo" "$fam" || true)
        if [[ -z "$ping_ms" ]]; then
            ping_ms=$(probe_tcp_port_ms "$host" "$port_hi" "$fam" || true)
            [[ -z "$ping_ms" ]] && return 1
        fi
    fi

    local span=$((port_hi - port_lo + 1))
    ((span < 1)) && span=1

    local up_mbps="" down_mbps="" up_retr=0 bytes_up=0 bytes_dn=0 send_min_rtt_us=0
    local attempt port j_out ok_send=0 ok_recv=0 base_off=$((RANDOM % span))
    local max_tries=5
    ((span < max_tries)) && max_tries="$span"

    local bind_ip=""
    if [[ -n "$USE_NIC" ]]; then
        bind_ip=$(ip -"${fam}" -o addr show dev "$USE_NIC" 2>/dev/null | awk 'NR==1{sub(/\/.*/,"",$4);print $4}')
    fi

    # 1. Send (Server -> Remote)
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a ip_args=(-"$fam" -c "$host" -p "$port" -P "$threads" -t "$dur" --connect-timeout 2500 -J)
        [[ -n "$bind_ip" ]] && ip_args+=(-B "$bind_ip")
        j_out=$(timeout $((dur + 8)) "$iperf_bin" "${ip_args[@]}" 2>/dev/null || true)
        if [[ -n "$j_out" && "$j_out" != *"\"error\""* && "$j_out" == *"\"end\""* ]]; then
            IFS=$'\t' read -r up_mbps up_retr bytes_up send_min_rtt_us < <(
                jq -r '[
                    ((.end.sum_received.bits_per_second // .end.sum_sent.bits_per_second // 0) / 1000000.0),
                    (.end.sum_sent.retransmits // 0),
                    (.end.sum_sent.bytes // 0),
                    (([.end.streams[]?.sender.min_rtt // empty | numbers | select(. > 0 and . < 5000000)] | min) // 0)
                ] | @tsv' <<<"$j_out" 2>/dev/null
            )
            if awk -v v="${up_mbps:-0}" 'BEGIN { exit !(v + 0 > 0.1) }'; then
                ok_send=1
                break
            fi
        fi
        sleep 0.25
    done

    # 2. Receive (-R: Remote -> Server)
    base_off=$(((base_off + 2) % span))
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a ip_args=(-"$fam" -c "$host" -p "$port" -P "$threads" -t "$dur" -R --connect-timeout 2500 -J)
        [[ -n "$bind_ip" ]] && ip_args+=(-B "$bind_ip")
        j_out=$(timeout $((dur + 8)) "$iperf_bin" "${ip_args[@]}" 2>/dev/null || true)
        if [[ -n "$j_out" && "$j_out" != *"\"error\""* && "$j_out" == *"\"end\""* ]]; then
            IFS=$'\t' read -r down_mbps bytes_dn < <(
                jq -r '[
                    ((.end.sum_received.bits_per_second // .end.sum_sent.bits_per_second // 0) / 1000000.0),
                    (.end.sum_received.bytes // 0)
                ] | @tsv' <<<"$j_out" 2>/dev/null
            )
            if awk -v v="${down_mbps:-0}" 'BEGIN { exit !(v + 0 > 0.1) }'; then
                ok_recv=1
                break
            fi
        fi
        sleep 0.25
    done

    [[ $ok_send -eq 0 && $ok_recv -eq 0 ]] && return 1
    if [[ $ok_send -eq 1 ]] && [[ "${send_min_rtt_us:-0}" =~ ^[0-9]+(\.[0-9]+)?$ ]] && \
       LC_ALL=C awk -v u="${send_min_rtt_us:-0}" 'BEGIN { exit !(u + 0 > 0) }'; then
        ping_ms=$(LC_ALL=C awk -v p="${ping_ms:-}" -v u="$send_min_rtt_us" 'BEGIN {
            km = (u + 0) / 1000.0
            if (p != "" && p != "-" && p + 0 > 0 && p + 0 < km) v = p + 0
            else v = km
            if (v < 0.01) v = 0.01
            if (v < 0.995) printf "%.2f", v
            else printf "%.1f", v
        }')
    else
        ping_ms=$(fmt_ms_val "${ping_ms:-}")
    fi
    [[ -z "$ping_ms" ]] && ping_ms="-"
    local tot_b
    tot_b=$(awk -v a="${bytes_up:-0}" -v b="${bytes_dn:-0}" 'BEGIN { printf "%.0f", a + b }')
    printf '%s|%s|%s|%s|%s\n' "${up_mbps:-0}" "${down_mbps:-0}" "$ping_ms" "${up_retr:-0}" "$tot_b"
    return 0
}

# Pure-Bash Fisher-Yates shuffler for semicolon-delimited endpoint lists (spreads load across providers)
shuffle_endpoints_spec() {
    local spec="$1"
    local -a raw_arr=() arr=()
    IFS=';' read -r -a raw_arr <<<"$spec"
    local item
    for item in "${raw_arr[@]}"; do
        [[ -n "$item" ]] && arr+=("$item")
    done
    local n=${#arr[@]} i j tmp
    for ((i = n - 1; i > 0; i--)); do
        j=$((RANDOM % (i + 1)))
        tmp="${arr[i]}"
        arr[i]="${arr[j]}"
        arr[j]="$tmp"
    done
    local out=""
    for item in "${arr[@]}"; do
        out+="${out:+;}${item}"
    done
    printf '%s' "$out"
}

# Pure-Bash array shuffler (prints shuffled tokens one per line)
shuffle_tokens() {
    local -a arr=("$@")
    local n=${#arr[@]} i j tmp
    for ((i = n - 1; i > 0; i--)); do
        j=$((RANDOM % (i + 1)))
        tmp="${arr[i]}"
        arr[i]="${arr[j]}"
        arr[j]="$tmp"
    done
    ((${#arr[@]} > 0)) && printf '%s\n' "${arr[@]}"
}

run_iperf3_endpoints_chain() {
    local iperf_bin="$1" endpoints_spec="$2" threads="$3" dur="${4:-4}" fam="${5:-4}" known_rtt="${6:-}"
    local -a eps_arr=()
    IFS=';' read -r -a eps_arr <<<"$endpoints_spec"
    local ep h lo hi ep_rate res ep_idx=0
    for ep in "${eps_arr[@]}"; do
        [[ -z "$ep" ]] && continue
        IFS=':' read -r h lo hi ep_rate <<<"$ep"
        [[ -z "$h" || -z "$lo" ]] && continue
        [[ -z "$hi" ]] && hi="$lo"
        local pass_rtt=""
        ((ep_idx == 0)) && pass_rtt="$known_rtt"
        ((ep_idx++))
        res=$(run_iperf3_single_endpoint "$iperf_bin" "$h" "$lo" "$hi" "$threads" "$dur" "$fam" "$pass_rtt" || true)
        if [[ -n "$res" ]]; then
            printf '%s|%s\n' "$res" "${ep_rate:-10G}"
            return 0
        fi
    done
    return 1
}

# Native Single-Thread HTTP Fallback via Cloudflare Anycast (when all TCP iperf3 ports blocked)
run_cloudflare_single_thread_fallback() {
    local fam="${1:-4}"
    local dl_bps ul_bps lat_ms="" up_file="$WORK_ROOT/.cf_up_payload.bin"
    lat_ms=$(probe_tcp_port_ms "speed.cloudflare.com" 443 "$fam" || echo "-")
    dl_bps=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -o /dev/null -s \
        --connect-timeout 3 --max-time 8 -w '%{speed_download}' \
        "https://speed.cloudflare.com/__down?bytes=100000000" 2>/dev/null || echo 0)
    dd if=/dev/zero of="$up_file" bs=1M count=16 status=none 2>/dev/null || true
    ul_bps=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -H "Expect:" -o /dev/null -s \
        --connect-timeout 3 --max-time 8 -X POST --data-binary "@$up_file" -w '%{speed_upload}' \
        "https://speed.cloudflare.com/__up" 2>/dev/null || echo 0)
    rm -f "$up_file" 2>/dev/null || true
    local dl_m ul_m
    dl_m=$(awk -v b="${dl_bps:-0}" 'BEGIN { printf "%.1f", (b * 8.0) / 1000000.0 }')
    ul_m=$(awk -v b="${ul_bps:-0}" 'BEGIN { printf "%.1f", (b * 8.0) / 1000000.0 }')
    printf '%s|%s|%s|-|116000000\n' "$ul_m" "$dl_m" "$lat_ms"
}

# Read total external NIC RX+TX bytes from /proc/net/dev
read_netdev_rx_tx() {
    [[ -r /proc/net/dev ]] || { echo "0 0"; return 0; }
    awk -F'[: \t]+' '
    NR > 2 {
        sub(/^[ \t]+/, "", $0)
        split($0, f, /[: \t]+/)
        nic = f[1]
        if (nic == "lo" || nic ~ /^(docker|veth|br-|virbr)/) next
        rx += f[2] + 0
        tx += f[10] + 0
    }
    END { printf "%.0f %.0f\n", rx + 0, tx + 0 }' /proc/net/dev
}

# ==============================================================================
# Dual-Stack Unfragmented Path MTU Blackhole Detector (DF / Don't Fragment)
# Args: <fam: 4|6> <nic_mtu>
# Output: pmtu_int|status (ok | clamped | na)
# ==============================================================================
probe_path_mtu_stack() {
    local fam="$1" if_mtu="${2:-1500}"
    if ! command -v ping >/dev/null 2>&1 || [[ -n "$RAW_PROXY" ]]; then
        echo "|na"
        return 0
    fi
    [[ "$if_mtu" =~ ^[0-9]+$ ]] || if_mtu=1500
    local cap_mtu=$if_mtu
    ((cap_mtu > 1500 || cap_mtu < 1280)) && cap_mtu=1500

    local hdr=28 t1="1.1.1.1" t2="8.8.8.8" min_mtu=576
    if [[ "$fam" == "6" ]]; then
        hdr=48
        t1="2606:4700:4700::1111"
        t2="2001:4860:4860::8888"
        min_mtu=1280
    fi

    local dst="" cand
    for cand in "$t1" "$t2"; do
        local -a b_args=(-"$fam" -n -c 1 -W 1 -M "do" -s 56)
        [[ -n "$USE_NIC" ]] && b_args+=(-I "$USE_NIC")
        if ping "${b_args[@]}" "$cand" >/dev/null 2>&1; then
            dst="$cand"
            break
        fi
    done
    if [[ -z "$dst" ]]; then
        echo "|na"
        return 0
    fi

    local top_pay=$((cap_mtu - hdr))
    local -a t_args=(-"$fam" -n -c 1 -W 1 -M "do" -s "$top_pay")
    [[ -n "$USE_NIC" ]] && t_args+=(-I "$USE_NIC")
    if ping "${t_args[@]}" "$dst" >/dev/null 2>&1; then
        printf '%d|ok\n' "$cap_mtu"
        return 0
    fi

    local lo=$((min_mtu - hdr)) hi=$((top_pay - 1)) best=$((min_mtu - hdr)) mid
    while ((lo <= hi)); do
        mid=$(((lo + hi) / 2))
        local -a m_args=(-"$fam" -n -c 1 -W 1 -M "do" -s "$mid")
        [[ -n "$USE_NIC" ]] && m_args+=(-I "$USE_NIC")
        if ping "${m_args[@]}" "$dst" >/dev/null 2>&1; then
            best=$mid
            lo=$((mid + 1))
        else
            hi=$((mid - 1))
        fi
    done
    printf '%d|clamped\n' "$((best + hdr))"
}

# ==============================================================================
# RFC 5780 STUN NAT Behavior/Filtering Discovery + Dual-Stack Core UDP Protocols
# Probes: STUN NAT Type (Open / UDP-FW / NAT1 / NAT2 / NAT3 / NAT4 / Blocked),
#         QUIC/HTTP3 UDP 443 (1200B RFC 9000 Version Negotiation),
#         STUN UDP 3478, and DNS UDP 53 across IPv4 & IPv6.
# ==============================================================================
probe_udp_nat_and_protocols() {
    local out_file="$1"
    local do_v4=0 do_v6=0
    [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && do_v4=1
    [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && do_v6=1

    if [[ -n "$RAW_PROXY" ]]; then
        printf 'nat_code=proxy_skip\n' >"$out_file"
        return 0
    fi

    local bind4="" bind6=""
    if [[ -n "$USE_NIC" ]] && command -v ip >/dev/null 2>&1; then
        bind4=$(ip -4 -o addr show dev "$USE_NIC" 2>/dev/null | awk 'NR==1{sub(/\/.*/,"",$4);print $4}')
        bind6=$(ip -6 -o addr show dev "$USE_NIC" scope global 2>/dev/null | awk 'NR==1{sub(/\/.*/,"",$4);print $4}')
    fi

    if command -v python3 >/dev/null 2>&1; then
        python3 -B - "$do_v4" "$do_v6" "$bind4" "$bind6" >"$out_file" 2>/dev/null <<'PYEOF' || true
import os, socket, struct, sys, time

do_v4 = int(sys.argv[1]) if len(sys.argv) > 1 else 1
do_v6 = int(sys.argv[2]) if len(sys.argv) > 2 else 0
bind4 = sys.argv[3] if len(sys.argv) > 3 else ""
bind6 = sys.argv[4] if len(sys.argv) > 4 else ""
MAGIC = 0x2112A442

def make_sock(fam, bind_ip, timeout=0.65):
    s = socket.socket(fam, socket.SOCK_DGRAM)
    s.settimeout(timeout)
    if bind_ip:
        s.bind((bind_ip, 0))
    return s

def build_stun_req(change_flags=0):
    txid = os.urandom(12)
    attrs = b""
    if change_flags:
        attrs = struct.pack("!HHI", 0x0003, 4, change_flags)
    hdr = struct.pack("!HHI12s", 0x0001, len(attrs), MAGIC, txid)
    return hdr + attrs, txid

def parse_stun_resp(data, req_txid):
    if len(data) < 20:
        return None
    mtype, mlen, cookie, txid = struct.unpack("!HHI12s", data[:20])
    if txid != req_txid or (mtype & 0x0110) != 0x0100:
        return None
    pos = 20
    end = min(len(data), 20 + mlen)
    mapped = None
    xor_mapped = None
    other = None
    while pos + 4 <= end:
        atype, alen = struct.unpack("!HH", data[pos:pos+4])
        aval = data[pos+4:pos+4+alen]
        pos += 4 + ((alen + 3) & ~3)
        if atype in (0x0001, 0x0020, 0x802C, 0x0005) and len(aval) >= 8:
            fam = aval[1]
            port = struct.unpack("!H", aval[2:4])[0]
            if fam == 0x01:
                raw_ip = struct.unpack("!I", aval[4:8])[0]
                if atype == 0x0020:
                    port ^= (MAGIC >> 16)
                    raw_ip ^= MAGIC
                ip_s = socket.inet_ntoa(struct.pack("!I", raw_ip))
                if atype == 0x0020:
                    xor_mapped = (ip_s, port)
                elif atype == 0x0001:
                    mapped = (ip_s, port)
                else:
                    other = (ip_s, port)
            elif fam == 0x02 and len(aval) >= 20 and atype in (0x0020, 0x0001):
                ip_b = bytearray(aval[4:20])
                if atype == 0x0020:
                    port ^= (MAGIC >> 16)
                    xmask = struct.pack("!I", MAGIC) + req_txid
                    for i in range(16):
                        ip_b[i] ^= xmask[i]
                ip_s = socket.inet_ntop(socket.AF_INET6, bytes(ip_b))
                if atype == 0x0020:
                    xor_mapped = (ip_s, port)
                else:
                    mapped = (ip_s, port)
    return {"mapped": xor_mapped or mapped, "other": other}

def is_public_v4(ip_s):
    try:
        o = [int(x) for x in ip_s.split(".")]
        if len(o) != 4:
            return False
        if o[0] in (0, 10, 127) or o[0] >= 224:
            return False
        if o[0] == 172 and 16 <= o[1] <= 31:
            return False
        if o[0] == 192 and o[1] == 168:
            return False
        if o[0] == 169 and o[1] == 254:
            return False
        if o[0] == 100 and 64 <= o[1] <= 127:
            return False
        return True
    except Exception:
        return False

def stun_exchange(sock, dst, change_flags=0, tries=2, timeout=0.50):
    sock.settimeout(timeout)
    pkt, txid = build_stun_req(change_flags)
    for _ in range(tries):
        t0 = time.monotonic()
        try:
            sock.sendto(pkt, dst)
            while True:
                data, src = sock.recvfrom(2048)
                rtt = (time.monotonic() - t0) * 1000.0
                res = parse_stun_resp(data, txid)
                if res and res["mapped"]:
                    res["rtt"] = rtt
                    res["src"] = src
                    return res
        except Exception:
            pass
    return None

def get_local_ip_for(fam, dst_ip, bind_ip):
    if bind_ip:
        return bind_ip
    try:
        d = socket.socket(fam, socket.SOCK_DGRAM)
        d.connect((dst_ip, 3478))
        lip = d.getsockname()[0]
        d.close()
        return lip
    except Exception:
        return ""

def probe_quic(fam, targets, bind_ip):
    for host in targets:
        s = None
        try:
            s = make_sock(fam, bind_ip, 0.75)
            dcid = os.urandom(8)
            scid = os.urandom(8)
            pkt = b"\xc0\x1a\x2a\x3a\x4a\x08" + dcid + b"\x08" + scid
            pkt += b"\x00" * (1200 - len(pkt))
            for _ in range(2):
                t0 = time.monotonic()
                s.sendto(pkt, (host, 443))
                try:
                    resp, _ = s.recvfrom(2048)
                    rtt = (time.monotonic() - t0) * 1000.0
                    if len(resp) >= 15 and (resp[0] & 0x80) != 0:
                        s.close()
                        return True, rtt
                except socket.timeout:
                    continue
        except Exception:
            pass
        finally:
            if s:
                try: s.close()
                except Exception: pass
    return False, 0.0

def probe_dns(fam, targets, bind_ip):
    for host in targets:
        s = None
        try:
            s = make_sock(fam, bind_ip, 0.75)
            txid = os.urandom(2)
            qtype = 28 if fam == socket.AF_INET6 else 1
            pkt = txid + b"\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x03one\x03one\x03one\x03one\x00" + struct.pack("!HH", qtype, 1)
            for _ in range(2):
                t0 = time.monotonic()
                s.sendto(pkt, (host, 53))
                try:
                    resp, _ = s.recvfrom(1024)
                    rtt = (time.monotonic() - t0) * 1000.0
                    if len(resp) >= 12 and resp[:2] == txid and (resp[2] & 0x80) != 0:
                        s.close()
                        return True, rtt
                except socket.timeout:
                    continue
        except Exception:
            pass
        finally:
            if s:
                try: s.close()
                except Exception: pass
    return False, 0.0

def fmt_ms(ok, val):
    if not ok or val <= 0:
        return "0.0"
    v = max(val, 0.01)
    return f"{v:.2f}" if v < 0.995 else f"{v:.1f}"

out = {}
nat_code = "na"
stun4_ok, stun4_ms = 0, 0.0
if do_v4:
    stun_hosts = [
        ("stun.sipgate.net", 3478),
        ("stun.nextcloud.com", 443),
        ("stun.hot-chilli.net", 3478),
        ("stun.cloudflare.com", 3478),
    ]
    s4 = make_sock(socket.AF_INET, bind4, 0.60)
    if not bind4:
        s4.bind(("0.0.0.0", 0))
    candidates = []
    seen_ips = set()
    for h, p in stun_hosts:
        try:
            infos = socket.getaddrinfo(h, p, socket.AF_INET, socket.SOCK_DGRAM)
        except Exception:
            continue
        for info in infos[:2]:
            dst = info[4]
            if dst[0] in seen_ips or not is_public_v4(dst[0]):
                continue
            seen_ips.add(dst[0])
            res = stun_exchange(s4, dst, 0, tries=2, timeout=0.45)
            if res and res["mapped"]:
                candidates.append((dst, res))
                if len(candidates) >= 2:
                    break
        if len(candidates) >= 2:
            break

    if not candidates:
        nat_code = "blocked"
    else:
        chosen_dst, r1 = candidates[0]
        stun4_ok = 1
        stun4_ms = r1["rtt"]
        map1 = r1["mapped"]
        alt = r1["other"]
        if alt and not is_public_v4(alt[0]):
            alt = None
        lip = get_local_ip_for(socket.AF_INET, chosen_dst[0], bind4)
        is_pub = (lip == map1[0])

        # Test II: Unsolicited reply from DIFFERENT public IP and DIFFERENT port (RFC 5780 CR=0x06)
        r2 = stun_exchange(s4, chosen_dst, 0x06, tries=2, timeout=0.45)
        cr_diff_ip = bool(r2 and r2.get("src") and r2["src"][0] != chosen_dst[0] and r2["src"][1] != chosen_dst[1])
        if cr_diff_ip:
            nat_code = "open" if is_pub else "nat1"
        elif is_pub:
            nat_code = "fw"
        else:
            # Test I-alt: Compare external mapped IP:Port from SAME socket to a second distinct public IP
            alt_dst = None
            if alt and alt[0] != chosen_dst[0]:
                alt_dst = alt
            elif len(candidates) >= 2:
                alt_dst = candidates[1][0]
            r1_alt = stun_exchange(s4, alt_dst, 0, tries=2, timeout=0.45) if alt_dst else None
            if r1_alt and r1_alt["mapped"] and r1_alt["mapped"] != map1:
                nat_code = "nat4"
            else:
                r3 = stun_exchange(s4, chosen_dst, 0x02, tries=2, timeout=0.45)
                cr_diff_port = bool(r3 and r3.get("src") and r3["src"][1] != chosen_dst[1])
                nat_code = "nat2" if cr_diff_port else "nat3"
    try:
        s4.close()
    except Exception:
        pass

    q4_ok, q4_ms = probe_quic(socket.AF_INET, ["1.1.1.1", "8.8.8.8"], bind4)
    d4_ok, d4_ms = probe_dns(socket.AF_INET, ["1.1.1.1", "8.8.8.8"], bind4)
    out["quic_v4_ok"] = 1 if q4_ok else 0
    out["quic_v4_ms"] = fmt_ms(q4_ok, q4_ms)
    out["dns_v4_ok"] = 1 if d4_ok else 0
    out["dns_v4_ms"] = fmt_ms(d4_ok, d4_ms)
    out["stun_v4_ok"] = stun4_ok
    out["stun_v4_ms"] = fmt_ms(bool(stun4_ok), stun4_ms)

if do_v6:
    stun6_ok, stun6_ms = 0, 0.0
    for h, p in [("stun.cloudflare.com", 3478), ("stun.sipgate.net", 3478)]:
        s6 = None
        try:
            infos = socket.getaddrinfo(h, p, socket.AF_INET6, socket.SOCK_DGRAM)
            if not infos:
                continue
            s6 = make_sock(socket.AF_INET6, bind6, 0.60)
            r6 = stun_exchange(s6, infos[0][4][:2], 0, tries=2, timeout=0.50)
            if r6 and r6["mapped"]:
                stun6_ok = 1
                stun6_ms = r6["rtt"]
                if nat_code == "na":
                    lip6 = get_local_ip_for(socket.AF_INET6, infos[0][4][0], bind6)
                    nat_code = "open6" if lip6 == r6["mapped"][0] else "nat_detected"
                break
        except Exception:
            pass
        finally:
            if s6:
                try: s6.close()
                except Exception: pass
    if nat_code == "na":
        nat_code = "blocked"
    q6_ok, q6_ms = probe_quic(socket.AF_INET6, ["2606:4700:4700::1111", "2001:4860:4860::8888"], bind6)
    d6_ok, d6_ms = probe_dns(socket.AF_INET6, ["2606:4700:4700::1111", "2001:4860:4860::8888"], bind6)
    out["quic_v6_ok"] = 1 if q6_ok else 0
    out["quic_v6_ms"] = fmt_ms(q6_ok, q6_ms)
    out["dns_v6_ok"] = 1 if d6_ok else 0
    out["dns_v6_ms"] = fmt_ms(d6_ok, d6_ms)
    out["stun_v6_ok"] = stun6_ok
    out["stun_v6_ms"] = fmt_ms(bool(stun6_ok), stun6_ms)

out["nat_code"] = nat_code
for k, v in out.items():
    print(f"{k}={v}")
PYEOF
        [[ -s "$out_file" ]] && return 0
    fi

    # Tier 2 pure-Bash /dev/udp fallback (when python3 is absent on minimal containers)
    local d4=0 q4=0 s4=0
    if ((do_v4 == 1)); then
        if timeout 2 bash -c 'exec 3<>/dev/udp/1.1.1.1/53 && printf "\x12\x34\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x03one\x03one\x03one\x03one\x00\x00\x01\x00\x01" >&3 && head -c 4 <&3 | wc -c' 2>/dev/null | grep -q '4'; then
            d4=1
        fi
        if timeout 2 bash -c 'exec 3<>/dev/udp/1.1.1.1/443 && { printf "\xc0\x1a\x2a\x3a\x4a\x0812345678\x0887654321"; head -c 1178 /dev/zero; } >&3 && head -c 5 <&3 | wc -c' 2>/dev/null | grep -q '5'; then
            q4=1
        fi
        if timeout 2 bash -c 'exec 3<>/dev/udp/stun.cloudflare.com/3478 && printf "\x00\x01\x00\x00\x21\x12\xa4\x42123456789012" >&3 && head -c 8 <&3 | wc -c' 2>/dev/null | grep -q '8'; then
            s4=1
        fi
    fi
    {
        printf 'nat_code=%s\n' "$( ((s4 == 1)) && echo "stun_ok" || echo "blocked" )"
        printf 'quic_v4_ok=%d\n' "$q4"
        printf 'dns_v4_ok=%d\n' "$d4"
        printf 'stun_v4_ok=%d\n' "$s4"
    } >"$out_file"
}

# ==============================================================================
# Cross-Continental 200Mbps Quantitative UDP Stream Runner (iperf3 -u -b 200M -l 1200)
# Measures receiver-confirmed UDP Throughput, RFC 3550 Jitter (ms) & Packet Loss (%)
# Output: tx_mbps|rx_mbps|avg_jitter_ms|tx_loss_pct|rx_loss_pct|ok_rx
# ==============================================================================
run_iperf3_udp_single_endpoint() {
    local iperf_bin="$1" host="$2" port_lo="$3" port_hi="$4" rate="${5:-200M}" dur="${6:-3}" fam="${7:-4}"
    # Fast-skip IPv4-only literals or non-AAAA hostnames when testing IPv6 (-6)
    if [[ "$fam" == "6" ]]; then
        [[ "$host" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && return 1
        [[ -z "$RAW_PROXY" && "$host" != *:* && -z "$(resolve_aaaa "$host")" ]] && return 1
    fi
    local ping_ms=""
    ping_ms=$(probe_tcp_port_ms "$host" "$port_lo" "$fam" || probe_tcp_port_ms "$host" "$port_hi" "$fam" || true)
    [[ -z "$ping_ms" ]] && return 1

    local span=$((port_hi - port_lo + 1))
    ((span < 1)) && span=1
    local max_tries=7
    ((span < max_tries)) && max_tries="$span"
    local base_off=$((RANDOM % span))

    local bind_ip=""
    if [[ -n "$USE_NIC" ]]; then
        bind_ip=$(ip -"${fam}" -o addr show dev "$USE_NIC" 2>/dev/null | awk 'NR==1{sub(/\/.*/,"",$4);print $4}')
    fi

    local tx_mbps="0" tx_jit="0" tx_loss="0" tx_pkts="0" ok_tx=0
    local rx_mbps="0" rx_jit="0" rx_loss="0" rx_pkts="0" ok_rx=0
    local attempt port j_out

    # 1. Outbound 200Mbps UDP Stream (Server -> Remote)
    local u_rc=0
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a u_args=(-"$fam" -c "$host" -p "$port" -u -b "$rate" -l 1200 -t "$dur" --connect-timeout 2200 -J)
        [[ -n "$bind_ip" ]] && u_args+=(-B "$bind_ip")
        u_rc=0
        j_out=$(timeout $((dur + 4)) "$iperf_bin" "${u_args[@]}" 2>/dev/null) || u_rc=$?
        if [[ -n "$j_out" && "$j_out" != *"\"error\""* && "$j_out" == *"\"end\""* ]]; then
            IFS=$'\t' read -r tx_mbps tx_jit tx_loss tx_pkts < <(
                jq -r '[
                    ((.end.sum_received.bits_per_second // (if (.end.sum.packets // 0) > 0 then ((.end.sum.bits_per_second // 0) * (((.end.sum.packets // 0) - (.end.sum.lost_packets // 0)) / (.end.sum.packets // 1))) else 0 end)) / 1000000.0),
                    (.end.sum_received.jitter_ms // .end.sum.jitter_ms // 0),
                    (.end.sum_received.lost_percent // .end.sum.lost_percent // 0),
                    (.end.sum_received.packets // .end.sum.packets // 0)
                ] | @tsv' <<<"$j_out" 2>/dev/null
            )
            if awk -v p="${tx_pkts:-0}" -v m="${tx_mbps:-0}" 'BEGIN { exit !(p + 0 >= 20 && m + 0 > 0.1) }'; then
                ok_tx=1
                break
            fi
        fi
        # Abort immediately ONLY on true UDP datagram blackhole/timeout (rc=124); hop across ports on busy or transient systemd socket respawn
        if ((u_rc == 124)); then
            break
        fi
        sleep 0.2
    done

    # Fast failover if outbound UDP stream was rejected/busy/blackholed on this server
    [[ $ok_tx -eq 0 ]] && return 1

    # 2. Inbound 200Mbps UDP Stream (-R: Remote -> Server)
    base_off=$(((base_off + 3) % span))
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a u_args=(-"$fam" -c "$host" -p "$port" -u -b "$rate" -l 1200 -t "$dur" -R --connect-timeout 2200 -J)
        [[ -n "$bind_ip" ]] && u_args+=(-B "$bind_ip")
        u_rc=0
        j_out=$(timeout $((dur + 4)) "$iperf_bin" "${u_args[@]}" 2>/dev/null) || u_rc=$?
        if [[ -n "$j_out" && "$j_out" != *"\"error\""* && "$j_out" == *"\"end\""* ]]; then
            IFS=$'\t' read -r rx_mbps rx_jit rx_loss rx_pkts < <(
                jq -r '[
                    ((.end.sum_received.bits_per_second // (if (.end.sum.packets // 0) > 0 then ((.end.sum.bits_per_second // 0) * (((.end.sum.packets // 0) - (.end.sum.lost_packets // 0)) / (.end.sum.packets // 1))) else 0 end)) / 1000000.0),
                    (.end.sum_received.jitter_ms // .end.sum.jitter_ms // 0),
                    (.end.sum_received.lost_percent // .end.sum.lost_percent // 0),
                    (.end.sum_received.packets // .end.sum.packets // 0)
                ] | @tsv' <<<"$j_out" 2>/dev/null
            )
            if awk -v p="${rx_pkts:-0}" -v m="${rx_mbps:-0}" 'BEGIN { exit !(p + 0 >= 20 && m + 0 > 0.1) }'; then
                ok_rx=1
                break
            fi
        fi
        if ((u_rc == 124)); then
            break
        fi
        sleep 0.2
    done

    [[ $ok_tx -eq 0 && $ok_rx -eq 0 ]] && return 1
    local avg_jit
    avg_jit=$(awk -v jt="$tx_jit" -v jr="$rx_jit" -v ot="$ok_tx" -v orx="$ok_rx" 'BEGIN {
        n = ot + orx
        if (n <= 0) { printf "0.00"; exit }
        s = (ot ? jt + 0 : 0) + (orx ? jr + 0 : 0)
        printf "%.2f", s / n
    }')
    printf '%s|%s|%s|%s|%s|%d|%d\n' "${tx_mbps:-0}" "${rx_mbps:-0}" "$avg_jit" "${tx_loss:-0}" "${rx_loss:-0}" "$ok_tx" "$ok_rx"
    return 0
}

# Build ordered candidate city list for a UDP regional slot (shuffles cities per run;
# for Slot 4 gives Hong Kong, China [3 cities shuffled], and Turkey equal 1/3 primary weight with automatic intra-slot failover)
build_udp_slot_candidates() {
    local slot_id="$1"
    case "$slot_id" in
        eu)
            shuffle_tokens \
                "lon|英国 · 伦敦|UK · London|lon.speedtest.clouvider.net:5200:5209:10G;iperf.as42831.net:5300:5340:10G;spd-uksrv.hostkey.com:5201:5209:10G;speedtest2.lightningfibre.net.uk:4000:4007:10G" \
                "ams|荷兰 · 阿姆斯特丹|NL · Amsterdam|ams.speedtest.clouvider.net:5200:5209:10G;ping-ams1.online.net:5201:5209:10G;spd-nlsrv.hostkey.com:5201:5209:10G;speedtest.netone.nl:5201:5201:10G" \
                "fra|德国 · 法兰克福|DE · Frankfurt|fra.speedtest.clouvider.net:5200:5209:10G;spd-desrv.hostkey.com:5201:5209:10G;speedtest.ip-projects.de:5201:5201:10G" \
                "par|法国 · 巴黎|FR · Paris|iperf3.moji.fr:5200:5240:100G;ping.online.net:5201:5209:100G;perf1.moji1.sapi.net:5200:5209:40G;speedtest.milkywan.fr:9200:9240:40G" \
                "vie|奥地利 · 维也纳|AT · Vienna|iperf3-vie-at.alwyzon.net:5201:5210:200G" \
                "mil|意大利 · 米兰|IT · Milan|185.152.46.33:5200:5209:10G;195.32.110.29:5200:5209:10G"
            ;;
        na_ec)
            shuffle_tokens \
                "nyc|美国 · 纽约|US · New York|spd-uswb.hostkey.com:5201:5209:10G" \
                "ash|美国 · 阿什本|US · Ashburn|ash.speedtest.clouvider.net:5200:5209:10G" \
                "atl|美国 · 亚特兰大|US · Atlanta|atl.speedtest.clouvider.net:5200:5209:10G" \
                "dal|美国 · 达拉斯|US · Dallas|dal.speedtest.clouvider.net:5200:5209:10G" \
                "mci|美国 · 堪萨斯城|US · Kansas City|speedtest.nocix.net:5201:5205:200G"
            ;;
        na_w)
            shuffle_tokens \
                "lax|美国 · 洛杉矶|US · Los Angeles|la.speedtest.clouvider.net:5200:5209:10G" \
                "phx|美国 · 凤凰城|US · Phoenix|phx.speedtest.clouvider.net:5200:5209:10G"
            ;;
        ap_ea)
            local reg_k
            while IFS= read -r reg_k; do
                case "$reg_k" in
                    hk)
                        printf '%s\n' "hkg|中国香港|HK · Hong Kong|lg-hkg.fdcservers.net:5201:5202:10G"
                        ;;
                    cn)
                        shuffle_tokens \
                            "ctu|中国 · 成都|CN · Chengdu|116.169.118.91:5201:5220:10G" \
                            "ngb|中国 · 宁波|CN · Ningbo|122.228.230.122:5201:5220:10G" \
                            "cgo|中国 · 郑州|CN · Zhengzhou|123.53.44.221:5201:5220:10G"
                        ;;
                    tr)
                        printf '%s\n' "ist|土耳其·伊斯坦布尔|TR · Istanbul|spd-tr.hostkey.com:5201:5209:10G"
                        ;;
                esac
            done < <(shuffle_tokens "hk" "cn" "tr")
            ;;
    esac
}

run_iperf3_udp_chain() {
    local iperf_bin="$1" endpoints_spec="$2" rate="${3:-200M}" dur="${4:-3}" fam="${5:-4}"
    local -a eps_arr=()
    IFS=';' read -r -a eps_arr <<<"$endpoints_spec"
    local ep h lo hi ep_rate res partial_res=""
    for ep in "${eps_arr[@]}"; do
        [[ -z "$ep" ]] && continue
        IFS=':' read -r h lo hi ep_rate <<<"$ep"
        [[ -z "$h" || -z "$lo" ]] && continue
        [[ -z "$hi" ]] && hi="$lo"
        res=$(run_iperf3_udp_single_endpoint "$iperf_bin" "$h" "$lo" "$hi" "$rate" "$dur" "$fam" || true)
        if [[ -n "$res" ]]; then
            local o_tx=0 o_rx=0
            IFS='|' read -r _ _ _ _ _ o_tx o_rx <<<"$res"
            if [[ "$o_tx" == "1" && "$o_rx" == "1" ]]; then
                printf '%s|%s\n' "$res" "${ep_rate:-10G}"
                return 0
            fi
            [[ -z "$partial_res" ]] && partial_res="${res}|${ep_rate:-10G}"
        fi
    done
    if [[ -n "$partial_res" ]]; then
        printf '%s\n' "$partial_res"
        return 0
    fi
    return 1
}

# ==============================================================================
# Full Module 3 Runner: Network Stack + Dual-Stack TCP 80 Latency + NextTrace + Global Speedtest
# ==============================================================================
run_module_network() {
    local dir="$WORK_ROOT/mod_net"
    mkdir -p "$dir"
    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0
    local tag_lbl="NET"
    ((cn)) && tag_lbl="网络评测"
    local lat_samples=10

    # ---------------- Local Stack Metadata ----------------
    local def_nic="" nic_mtu="" tcp_cc="" qdisc="" tcp_fo="" rmem_max="" wmem_max=""
    if command -v ip >/dev/null 2>&1; then
        def_nic=$(ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
        [[ -z "$def_nic" ]] && def_nic=$(ip -6 route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
    fi
    [[ -n "$USE_NIC" && -d "/sys/class/net/$USE_NIC" ]] && def_nic="$USE_NIC"
    [[ -n "$def_nic" && -r "/sys/class/net/$def_nic/mtu" ]] && nic_mtu=$(cat "/sys/class/net/$def_nic/mtu" 2>/dev/null || true)
    [[ -r /proc/sys/net/ipv4/tcp_congestion_control ]] && tcp_cc=$(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null || true)
    [[ -r /proc/sys/net/core/default_qdisc ]] && qdisc=$(cat /proc/sys/net/core/default_qdisc 2>/dev/null || true)
    [[ -r /proc/sys/net/ipv4/tcp_fastopen ]] && tcp_fo=$(cat /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null || true)
    [[ -r /proc/sys/net/core/rmem_max ]] && rmem_max=$(fmt_iec_bytes "$(cat /proc/sys/net/core/rmem_max 2>/dev/null || echo 0)")
    [[ -r /proc/sys/net/core/wmem_max ]] && wmem_max=$(fmt_iec_bytes "$(cat /proc/sys/net/core/wmem_max 2>/dev/null || echo 0)")

    # ---------------- Stage 1: Global 9-Hub & China 3-ISP Dual-Stack TCP 80 Latency ----------------
    start_spinner "$tag_lbl" "${L[prog_net_lat]}" 15

    local -a GLOBAL_HUBS=(
        "hkg|香港 HKG|HKG HongKong|speedtest.hkg12.hk.leaseweb.net|80"
        "tyo|东京 TYO|TYO Tokyo|speedtest.tyo11.jp.leaseweb.net|80"
        "sin|新加坡 SIN|SIN Singapore|speedtest.sin1.sg.leaseweb.net|80"
        "ind|印度 PNQ|PNQ India|69.48.236.198|30001"
        "syd|悉尼 SYD|SYD Sydney|speedtest.syd12.au.leaseweb.net|5201"
        "fra|法兰克福 FRA|FRA Frankfurt|speedtest.fra1.de.leaseweb.net|5201"
        "ams|阿姆斯特丹 AMS|AMS Amsterdam|iperf-ams-nl.eranium.net|5201"
        "lax|洛杉矶 LAX|LAX LosAngeles|la.speedtest.clouvider.net|80"
        "nyc|纽约 NYC|NYC NewYork|nyc.speedtest.clouvider.net|80"
    )
    local h_entry h_key h_cn h_en h_host h_port
    for h_entry in "${GLOBAL_HUBS[@]}"; do
        IFS='|' read -r h_key h_cn h_en h_host h_port <<<"$h_entry"
        probe_host_latency "$h_host" "$h_port" "$lat_samples" >"$dir/glat_${h_key}" &
    done

        # Beijing / Shanghai / Guangzhou 3-ISP Dual-Stack TCP Latency (*.818198.xyz)
    local -a CN_CITIES=("bj:北京:Beijing" "sh:上海:Shanghai" "gz:广州:Guangzhou")
    local -a CN_ISPS=("ct:telecom" "cu:unicom" "cm:mobile")
    local c_ent c_code isp_ent isp_k isp_sub
    for c_ent in "${CN_CITIES[@]}"; do
        c_code="${c_ent%%:*}"
        for isp_ent in "${CN_ISPS[@]}"; do
            isp_k="${isp_ent%%:*}"
            isp_sub="${isp_ent#*:}"
            if [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]]; then
                probe_tcp_latency_stack 4 "${c_code}.${isp_sub}.818198.xyz" 80 "$lat_samples" >"$dir/cnlat4_${c_code}_${isp_k}" &
            fi
            if [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]]; then
                probe_tcp_latency_stack 6 "${c_code}.${isp_sub}.818198.xyz" 80 "$lat_samples" >"$dir/cnlat6_${c_code}_${isp_k}" &
            fi
        done
    done
    # Concurrent Dual-Stack Path MTU Blackhole Probe (DF)
    [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && probe_path_mtu_stack 4 "${nic_mtu:-1500}" >"$dir/pmtu4" &
    [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && probe_path_mtu_stack 6 "${nic_mtu:-1500}" >"$dir/pmtu6" &
    wait

    local pmtu4="" pmtu4_st="na" pmtu6="" pmtu6_st="na"
    [[ -f "$dir/pmtu4" ]] && IFS='|' read -r pmtu4 pmtu4_st <"$dir/pmtu4"
    [[ -f "$dir/pmtu6" ]] && IFS='|' read -r pmtu6 pmtu6_st <"$dir/pmtu6"

    # ---------------- Stage 2: NextTrace 9-Route China Return Analysis ----------------
    local nt_bin=""
    if [[ $SKIP_TRACE -eq 0 && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
        start_spinner "$tag_lbl" "${L[prog_net_tr]}" 40
        nt_bin=$(resolve_nexttrace_bin 2>/dev/null || true)

        local -a TRACE_TARGETS=(
            "bj_ct|北京电信|Beijing CT|bj.telecom.818198.xyz|49.7.37.74|CT"
            "bj_cu|北京联通|Beijing CU|bj.unicom.818198.xyz|111.206.209.44|CU"
            "bj_cm|北京移动|Beijing CM|bj.mobile.818198.xyz|112.34.111.194|CM"
            "sh_ct|上海电信|Shanghai CT|sh.telecom.818198.xyz|101.227.132.78|CT"
            "sh_cu|上海联通|Shanghai CU|sh.unicom.818198.xyz|157.255.202.74|CU"
            "sh_cm|上海移动|Shanghai CM|sh.mobile.818198.xyz|117.185.24.177|CM"
            "gz_ct|广州电信|Guangzhou CT|gz.telecom.818198.xyz|59.42.21.20|CT"
            "gz_cu|广州联通|Guangzhou CU|gz.unicom.818198.xyz|163.177.46.8|CU"
            "gz_cm|广州移动|Guangzhou CM|gz.mobile.818198.xyz|120.241.149.217|CM"
        )
        local t_idx=0 t_ent t_key t_host t_fb t_isp
        for t_ent in "${TRACE_TARGETS[@]}"; do
            IFS='|' read -r t_key _ _ t_host t_fb t_isp <<<"$t_ent"
            run_single_return_trace "$nt_bin" "$t_host" "$t_fb" "$t_isp" "$dir/tr_${t_key}" &
            ((t_idx++))
            if ((t_idx % 5 == 0)); then
                wait
            fi
        done
        wait

        local sh_ct_b="" sh_cu_b="" sh_cm_b=""
        [[ -f "$dir/tr_sh_ct.sum" ]] && IFS='|' read -r _ sh_ct_b _ _ <"$dir/tr_sh_ct.sum"
        [[ -f "$dir/tr_sh_cu.sum" ]] && IFS='|' read -r _ sh_cu_b _ _ <"$dir/tr_sh_cu.sum"
        [[ -f "$dir/tr_sh_cm.sum" ]] && IFS='|' read -r _ sh_cm_b _ _ <"$dir/tr_sh_cm.sum"
        if [[ -n "$sh_ct_b" || -n "$sh_cu_b" || -n "$sh_cm_b" ]]; then
            SUMMARY_PILLS_PLAIN+="${SUMMARY_PILLS_PLAIN:+ · }${sh_ct_b:-CT}/${sh_cu_b:-CU}/${sh_cm_b:-CM}"
        fi
    fi

    # ---------------- Stage 3: Global Throughput Benchmark (Dual-Stack Nearest 8T + Shuffled Global 1T) ----------------
    local rx0=0 tx0=0 rx1=0 tx1=0
    read -r rx0 tx0 < <(read_netdev_rx_tx)

    local do_sp4=0 do_sp6=0
    [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && do_sp4=1
    [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && do_sp6=1
    local sp_fam="4"
    ((do_sp4 == 0 && do_sp6 == 1)) && sp_fam="6"

    local peak4_lbl="" peak4_up="" peak4_dn="" peak4_ms="" peak4_retr="-" peak4_key=""
    local peak6_lbl="" peak6_up="" peak6_dn="" peak6_ms="" peak6_retr="-" peak6_key=""

    if [[ $SKIP_SPEED -eq 0 && ( $do_sp4 -eq 1 || $do_sp6 -eq 1 ) ]]; then
        local iperf_bin="" st_bin=""
        iperf_bin=$(resolve_iperf3_bin 2>/dev/null || true)
        st_bin=$(resolve_speedtest_go_bin 2>/dev/null || true)

        # Multi-provider 10G-200G global pool (~45 multi-port servers across 22 hubs; shuffled per run to prevent congestion)
        local -a IPERF_POOL=(
            "fra|德国 · 法兰克福|DE · Frankfurt|speedtest.fra1.de.leaseweb.net:5201:5210:10G;fra.speedtest.clouvider.net:5200:5209:10G;spd-desrv.hostkey.com:5201:5209:10G;speedtest.level66.services:5201:5205:10G"
            "ams|荷兰 · 阿姆斯特丹|NL · Amsterdam|iperf-ams-nl.eranium.net:5201:5210:100G;speedtest.ams1.nl.leaseweb.net:5201:5210:10G;speedtest.ams2.nl.leaseweb.net:5201:5210:10G;ams.speedtest.clouvider.net:5200:5209:10G;ping-ams1.online.net:5201:5209:10G;spd-nlsrv.hostkey.com:5201:5209:10G;iperf.worldstream.nl:5201:5205:10G"
            "lon|英国 · 伦敦|UK · London|lon.speedtest.clouvider.net:5200:5209:10G;speedtest.lon12.uk.leaseweb.net:5201:5210:10G;speedtest.lon1.uk.leaseweb.net:5202:5210:10G;iperf.as42831.net:5300:5340:10G;spd-uksrv.hostkey.com:5201:5209:10G"
            "par|法国 · 巴黎|FR · Paris|iperf3.moji.fr:5200:5240:100G;ping.online.net:5201:5209:100G;iperf.online.net:5201:5209:100G;perf1.moji1.sapi.net:5200:5209:40G;speedtest.milkywan.fr:9200:9240:40G"
            "vie|奥地利 · 维也纳|AT · Vienna|iperf3-vie-at.alwyzon.net:5201:5210:200G"
            "zrh|瑞士 · 苏黎世|CH · Zurich|t5.cscs.ch:5201:5203:100G;speedtest.init7.net:5201:5204:20G"
            "nyc|美国 · 纽约|US · New York|speedtest.nyc1.us.leaseweb.net:5201:5210:10G;nyc.speedtest.clouvider.net:5200:5209:10G;spd-uswb.hostkey.com:5201:5209:10G"
            "ash|美国 · 阿什本|US · Ashburn|speedtest.wdc2.us.leaseweb.net:5201:5210:10G;ash.speedtest.clouvider.net:5200:5209:10G"
            "atl|美国 · 亚特兰大|US · Atlanta|atl.speedtest.clouvider.net:5200:5209:10G;speedtest.mia11.us.leaseweb.net:5201:5210:10G"
            "dal|美国 · 达拉斯|US · Dallas|speedtest.dal13.us.leaseweb.net:5201:5210:10G;dal.speedtest.clouvider.net:5200:5209:10G"
            "chi|美国 · 芝加哥|US · Chicago|speedtest.chi11.us.leaseweb.net:5201:5210:10G"
            "mci|美国 · 堪萨斯城|US · Kansas City|speedtest.nocix.net:5201:5205:200G"
            "lax|美国 · 洛杉矶|US · Los Angeles|speedtest.lax12.us.leaseweb.net:5201:5210:10G;la.speedtest.clouvider.net:5200:5209:10G"
            "sfo|美国 · 旧金山|US · San Francisco|speedtest.sfo12.us.leaseweb.net:5201:5210:10G;148.230.59.38:30002:30009:10G"
            "sea|美国 · 西雅图|US · Seattle|speedtest.sea11.us.leaseweb.net:5201:5210:10G"
            "phx|美国 · 凤凰城|US · Phoenix|phx.speedtest.clouvider.net:5200:5209:10G;speedtest.phx1.us.leaseweb.net:5201:5210:10G"
            "tyo|日本 · 东京|JP · Tokyo|speedtest.tyo11.jp.leaseweb.net:5201:5210:10G"
            "hkg|中国香港|HK · Hong Kong|speedtest.hkg12.hk.leaseweb.net:5201:5210:10G"
            "tpe|中国台湾|TW · Taipei|189.25.98.63:30001:30009:10G"
            "sin|新加坡|SG · Singapore|speedtest.sin1.sg.leaseweb.net:5201:5210:10G;176.23.128.102:30002:30009:10G"
            "ind|印度 · 浦那|IN · Pune|69.48.236.198:30001:30009:10G"
            "syd|澳大利亚 · 悉尼|AU · Sydney|speedtest.syd12.au.leaseweb.net:5201:5210:10G"
        )

        # Shuffle providers inside every hub & pre-rank concurrently across IPv4 and IPv6
        start_spinner "$tag_lbl" "${L[prog_net_pk]}" 60
        _prerank_hub_family() {
            local fam="$1" key="$2" cn_n="$3" en_n="$4" shuf_eps="$5" out_f="$6"
            local -a eps_arr=()
            IFS=';' read -r -a eps_arr <<<"$shuf_eps"
            local e_idx ep
            for e_idx in "${!eps_arr[@]}"; do
                ep="${eps_arr[$e_idx]}"
                [[ -z "$ep" ]] && continue
                (
                    local eh="" elo="" ehi="" emid="" ertt=""
                    IFS=':' read -r eh elo ehi _ <<<"$ep"
                    ertt=$(probe_tcp_port_ms "$eh" "$elo" "$fam" || true)
                    if [[ -z "$ertt" && -n "$ehi" && "$ehi" != "$elo" ]]; then
                        if [[ "$elo" =~ ^[0-9]+$ && "$ehi" =~ ^[0-9]+$ ]] && ((ehi > elo + 1)); then
                            emid=$(((elo + ehi) / 2))
                            ertt=$(probe_tcp_port_ms "$eh" "$emid" "$fam" || true)
                        fi
                        [[ -z "$ertt" ]] && ertt=$(probe_tcp_port_ms "$eh" "$ehi" "$fam" || true)
                    fi
                    printf '%d|%s|%s\n' "$e_idx" "$ertt" "$ep" >"${out_f}.p${e_idx}"
                ) &
            done
            wait

            local rank_line="" best_rtt="" ordered=""
            if compgen -G "${out_f}.p*" >/dev/null 2>&1; then
                rank_line=$(cat "${out_f}".p* 2>/dev/null | order_hub_endpoints_by_rtt)
                rm -f "${out_f}".p* 2>/dev/null || true
            fi
            if [[ -n "$rank_line" ]]; then
                IFS='|' read -r best_rtt ordered <<<"$rank_line"
                if [[ -n "$best_rtt" && -n "$ordered" ]]; then
                    LC_ALL=C printf '%09.2f|%s|%s|%s|%s\n' "$best_rtt" "$key" "$cn_n" "$en_n" "$ordered" >"$out_f"
                fi
            fi
        }

        local p_ent p_key p_cn p_en p_eps p_shuf
        for p_ent in "${IPERF_POOL[@]}"; do
            [[ -z "$p_ent" ]] && continue
            IFS='|' read -r p_key p_cn p_en p_eps <<<"$p_ent"
            p_shuf=$(shuffle_endpoints_spec "$p_eps")
            ((do_sp4 == 1)) && _prerank_hub_family 4 "$p_key" "$p_cn" "$p_en" "$p_shuf" "$dir/ip4_rtt_${p_key}" &
            ((do_sp6 == 1)) && _prerank_hub_family 6 "$p_key" "$p_cn" "$p_en" "$p_shuf" "$dir/ip6_rtt_${p_key}" &
        done
        wait

        local ranked4="$dir/iperf4_ranked.list" ranked6="$dir/iperf6_ranked.list"
        ((do_sp4 == 1)) && { LC_ALL=C sort -t'|' -k1,1n "$dir"/ip4_rtt_* >"$ranked4" 2>/dev/null || true; }
        ((do_sp6 == 1)) && { LC_ALL=C sort -t'|' -k1,1n "$dir"/ip6_rtt_* >"$ranked6" 2>/dev/null || true; }

        # Step A1: Nearest IPv4 Node Multi-Thread (IPv4 8T)
        if ((do_sp4 == 1)) && [[ -n "$iperf_bin" && -s "$ranked4" ]]; then
            local r_raw_rtt r_rtt r_key r_cn r_en r_eps pk_res pk_rate=""
            while IFS='|' read -r r_raw_rtt r_key r_cn r_en r_eps; do
                [[ -z "$r_eps" ]] && continue
                r_rtt=$(fmt_ms_val "${r_raw_rtt:-}")
                pk_res=$(run_iperf3_endpoints_chain "$iperf_bin" "$r_eps" 8 4 4 "$r_rtt" || true)
                if [[ -n "$pk_res" ]]; then
                    IFS='|' read -r peak4_up peak4_dn peak4_ms peak4_retr _ pk_rate <<<"$pk_res"
                    peak4_key="$r_key"
                    ((cn)) && peak4_lbl="${r_cn}${pk_rate:+ $pk_rate}" || peak4_lbl="${r_en}${pk_rate:+ $pk_rate}"
                    break
                fi
            done <"$ranked4"
        fi
        if ((do_sp4 == 1)) && [[ -z "$peak4_up" && -n "$st_bin" ]]; then
            local pk_j
            pk_j=$(HOME="$WORK_ROOT/home" timeout 28 "$st_bin" -t 8 --json --ua="$UA_CHROME" 2>/dev/null | grep -E '^\{.*"servers"' | tail -n 1 || true)
            if [[ -n "$pk_j" ]]; then
                IFS=$'\t' read -r peak4_lbl peak4_up peak4_dn peak4_ms < <(
                    jq -r '.servers[0] | [
                        (.name // "Nearest"),
                        ((.ul_speed // 0) * 8.0 / 1000000.0),
                        ((.dl_speed // 0) * 8.0 / 1000000.0),
                        ((.latency // 0) / 1000000.0)
                    ] | @tsv' <<<"$pk_j" 2>/dev/null
                )
                peak4_ms=$(fmt_ms_val "$peak4_ms")
                [[ -z "$peak4_ms" ]] && peak4_ms="-"
                peak4_retr="-"
            fi
        fi

        # Step A2: Nearest IPv6 Node Multi-Thread (IPv6 8T)
        if ((do_sp6 == 1)) && [[ -n "$iperf_bin" && -s "$ranked6" ]]; then
            local r_raw_rtt r_rtt r_key r_cn r_en r_eps pk_res pk_rate=""
            while IFS='|' read -r r_raw_rtt r_key r_cn r_en r_eps; do
                [[ -z "$r_eps" ]] && continue
                r_rtt=$(fmt_ms_val "${r_raw_rtt:-}")
                pk_res=$(run_iperf3_endpoints_chain "$iperf_bin" "$r_eps" 8 4 6 "$r_rtt" || true)
                if [[ -n "$pk_res" ]]; then
                    IFS='|' read -r peak6_up peak6_dn peak6_ms peak6_retr _ pk_rate <<<"$pk_res"
                    peak6_key="$r_key"
                    ((cn)) && peak6_lbl="${r_cn}${pk_rate:+ $pk_rate}" || peak6_lbl="${r_en}${pk_rate:+ $pk_rate}"
                    break
                fi
            done <"$ranked6"
        fi

        # Step B: Global Representative Hubs Strict Single-Thread (-P 1) with Randomized Regional & Provider Spread
        start_spinner "$tag_lbl" "${L[prog_net_st]}" 78
        : >"$dir/st_global.list"
        local g_cnt=0
        local ranked_st="$ranked4"
        ((sp_fam == 6)) && ranked_st="$ranked6"

        if [[ -n "$iperf_bin" && -s "$ranked_st" ]]; then
            # Pick randomized offload hubs per region, never repeating hubs already shown in IPv4/IPv6 8T
            local -a target_keys=()
            local cand_k eu_added=0
            for cand_k in "fra" "ams"; do
                [[ "$cand_k" == "$peak4_key" || "$cand_k" == "$peak6_key" ]] && continue
                if grep -q "|${cand_k}|" "$ranked_st" 2>/dev/null; then
                    target_keys+=("$cand_k")
                    ((eu_added++))
                fi
            done
            local eu_need=$((3 - eu_added))
            ((eu_need < 1)) && eu_need=1
            while IFS= read -r cand_k; do
                [[ "$cand_k" == "$peak4_key" || "$cand_k" == "$peak6_key" ]] && continue
                if grep -q "|${cand_k}|" "$ranked_st" 2>/dev/null; then
                    target_keys+=("$cand_k")
                    ((--eu_need <= 0)) && break
                fi
            done < <(shuffle_tokens "lon" "par" "vie" "zrh")

            while IFS= read -r cand_k; do
                [[ "$cand_k" == "$peak4_key" || "$cand_k" == "$peak6_key" ]] && continue
                if grep -q "|${cand_k}|" "$ranked_st" 2>/dev/null; then target_keys+=("$cand_k"); break; fi
            done < <(shuffle_tokens "nyc" "ash" "atl" "dal" "chi" "mci")

            while IFS= read -r cand_k; do
                [[ "$cand_k" == "$peak4_key" || "$cand_k" == "$peak6_key" ]] && continue
                if grep -q "|${cand_k}|" "$ranked_st" 2>/dev/null; then target_keys+=("$cand_k"); break; fi
            done < <(shuffle_tokens "lax" "sfo" "sea" "phx")

            local ap_k ap_skipped=0
            for ap_k in "tyo" "hkg" "sin" "ind" "syd"; do
                if [[ "$ap_k" == "$peak4_key" || "$ap_k" == "$peak6_key" ]]; then
                    ap_skipped=1
                    continue
                fi
                target_keys+=("$ap_k")
            done
            if ((ap_skipped == 1)) && [[ "tpe" != "$peak4_key" && "tpe" != "$peak6_key" ]]; then
                target_keys+=("tpe")
            fi

            local tk line_m r_raw_rtt r_rtt r_cn r_en r_eps st_res
            for tk in "${target_keys[@]}"; do
                [[ "$tk" == "$peak4_key" || "$tk" == "$peak6_key" ]] && continue
                line_m=$(awk -F'|' -v k="$tk" '$2 == k {print; exit}' "$ranked_st")
                [[ -z "$line_m" ]] && continue
                IFS='|' read -r r_raw_rtt _ r_cn r_en r_eps <<<"$line_m"
                r_rtt=$(fmt_ms_val "${r_raw_rtt:-}")
                st_res=$(run_iperf3_endpoints_chain "$iperf_bin" "$r_eps" 1 3 "$sp_fam" "$r_rtt" || true)
                if [[ -n "$st_res" ]]; then
                    local s_up s_dn s_ms s_rt _ s_rate="" s_loc=""
                    IFS='|' read -r s_up s_dn s_ms s_rt _ s_rate <<<"$st_res"
                    ((cn)) && s_loc="${r_cn}${s_rate:+ $s_rate}" || s_loc="${r_en}${s_rate:+ $s_rate}"
                    printf '%s|%s|%s|%s|%s\n' "$s_loc" "$s_up" "$s_dn" "$s_ms" "${s_rt:-0}" >>"$dir/st_global.list"
                    ((g_cnt++))
                fi
            done
        fi
        if ((g_cnt < 2)); then
            local cf_res cf_up cf_dn cf_ms
            cf_res=$(run_cloudflare_single_thread_fallback "$sp_fam")
            IFS='|' read -r cf_up cf_dn cf_ms _ _ <<<"$cf_res"
            printf '%s|%s|%s|%s|%s\n' "Cloudflare Anycast" "$cf_up" "$cf_dn" "$cf_ms" "-" >>"$dir/st_global.list"
        fi
    fi

    # ---------------- Stage 4: STUN NAT, QUIC/DNS/STUN UDP & 200Mbps UDP Stream ----------------
    start_spinner "$tag_lbl" "${L[prog_net_udp]}" 88
    probe_udp_nat_and_protocols "$dir/udp_proto.kv"
    : >"$dir/udp_stream.list"
    local udp_stream_blocked=0
    if [[ $SKIP_SPEED -eq 0 && -z "$RAW_PROXY" && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
        local udp_iperf_bin=""
        udp_iperf_bin=$(resolve_iperf3_bin 2>/dev/null || true)
        if [[ -n "$udp_iperf_bin" && "$(kv_get "$dir/udp_proto.kv" "nat_code")" != "blocked" ]]; then
            local -a UDP_SLOTS=("eu" "na_ec" "na_w" "ap_ea")
            local u_slot u_ent u_cn u_en u_eps u_shuf u_res slot_ok=0 udp_ok_cnt=0 udp_fail_streak=0
            for u_slot in "${UDP_SLOTS[@]}"; do
                slot_ok=0
                while IFS= read -r u_ent; do
                    [[ -z "$u_ent" ]] && continue
                    IFS='|' read -r _ u_cn u_en u_eps <<<"$u_ent"
                    u_shuf=$(shuffle_endpoints_spec "$u_eps")
                    u_res=$(run_iperf3_udp_chain "$udp_iperf_bin" "$u_shuf" "200M" 3 "$sp_fam" || true)
                    if [[ -n "$u_res" ]]; then
                        local utx urx ujit ul_tx ul_rx uok_tx uok_rx u_rate="" u_loc=""
                        IFS='|' read -r utx urx ujit ul_tx ul_rx uok_tx uok_rx u_rate <<<"$u_res"
                        ((cn)) && u_loc="${u_cn}${u_rate:+ $u_rate}" || u_loc="${u_en}${u_rate:+ $u_rate}"
                        printf '%s|%s|%s|%s|%s|%s|%s|%s\n' \
                            "$u_loc" \
                            "$utx" "$urx" "$ujit" "$ul_tx" "$ul_rx" "$uok_tx" "$uok_rx" >>"$dir/udp_stream.list"
                        slot_ok=1
                        break
                    fi
                done < <(build_udp_slot_candidates "$u_slot")

                if ((slot_ok == 1)); then
                    udp_ok_cnt=$((udp_ok_cnt + 1))
                    udp_fail_streak=0
                else
                    udp_fail_streak=$((udp_fail_streak + 1))
                    # Circuit breaker: if 2 distinct multi-city regional slots fail completely while 0 succeeded, local upstream blocks high-rate UDP
                    if ((udp_ok_cnt == 0 && udp_fail_streak >= 2)); then
                        udp_stream_blocked=1
                        break
                    fi
                fi
            done
        fi
    fi
    stop_spinner

    read -r rx1 tx1 < <(read_netdev_rx_tx)
    local d_rx=$((rx1 > rx0 ? rx1 - rx0 : 0))
    local d_tx=$((tx1 > tx0 ? tx1 - tx0 : 0))
    local d_tot=$((d_rx + d_tx))

    # ---------------- Render 72-Col ANSI Network Card ----------------
    _fmt_lat_token() {
        local ms="$1" loss="$2" lbl_w="${3:-12}"
        if [[ -z "$ms" || "$loss" == "100" ]]; then
            printf "${Font_Red}Timeout${Font_Suffix}"
            return
        fi
        local col="$Font_Green"
        LC_ALL=C awk -v m="$ms" 'BEGIN { exit !(m + 0 >= 80 && m + 0 < 180) }' && col="$Font_Yellow"
        LC_ALL=C awk -v m="$ms" 'BEGIN { exit !(m + 0 >= 180) }' && col="$Font_Cyan"
        ((loss > 0)) 2>/dev/null && col="$Font_Red"
        local ms_txt
        ms_txt=$(fmt_lat_ms "$ms")
        if ((loss > 0)) 2>/dev/null; then
            local tok_plain="${ms_txt}(${loss}%)"
            if ((lbl_w + 1 + ${#tok_plain} > 23)); then
                ms_txt=$(LC_ALL=C awk -v m="$ms" -v lw="$lbl_w" -v ls="$loss" 'BEGIN {
                    v = m + 0
                    if (v < 0.995) {
                        if (lw >= 14 && ls + 0 >= 10) printf "<1ms"
                        else if (v < 0.05) printf "<0.1ms"
                        else printf "%.1fms", v
                    } else {
                        printf "%.0fms", v
                    }
                }')
            fi
            printf "${col}%s(%d%%)${Font_Suffix}" "$ms_txt" "$loss"
        else
            printf "${col}%s${Font_Suffix}" "$ms_txt"
        fi
    }

    _render_cn_tcp_matrix() {
        local fam="$1"
        local stack_lbl="IPv${fam}"
        if ((cn)); then
            printf "${Font_Cyan}${Font_I}%s%s%s%s${Font_Suffix}\n" \
                "$(pad_cols_right "地区 (${stack_lbl})" 14)" \
                "$(pad_cols_right "中国电信 (CT)" 19)" \
                "$(pad_cols_right "中国联通 (CU)" 19)" \
                "$(pad_cols_right "中国移动 (CM)" 20)"
        else
            printf "${Font_Cyan}${Font_I}%s%s%s%s${Font_Suffix}\n" \
                "$(pad_cols_right "City (${stack_lbl})" 14)" \
                "$(pad_cols_right "Telecom (CT)" 19)" \
                "$(pad_cols_right "Unicom (CU)" 19)" \
                "$(pad_cols_right "Mobile (CM)" 20)"
        fi
        local c_ent pv_c pv_zh pv_en ispk
        for c_ent in "${CN_CITIES[@]}"; do
            IFS=':' read -r pv_c pv_zh pv_en <<<"$c_ent"
            local r_lbl="$pv_zh"
            ((cn == 0)) && r_lbl="$pv_en"
            printf "${Font_Cyan}%s${Font_Suffix}" "$(pad_cols_right "$r_lbl" 14)"
            local k_idx=0
            for ispk in ct cu cm; do
                ((k_idx++))
                local cms="" closs="100" tok
                [[ -f "$dir/cnlat${fam}_${pv_c}_${ispk}" ]] && IFS='|' read -r cms closs <"$dir/cnlat${fam}_${pv_c}_${ispk}"
                if [[ -z "$cms" || "$closs" == "100" ]]; then
                    tok="${Font_Red}Timeout (100%)${Font_Suffix}"
                else
                    local lcol="$Font_Green"
                    ((closs > 0)) 2>/dev/null && lcol="$Font_Yellow"
                    ((closs >= 20)) 2>/dev/null && lcol="$Font_Red"
                    tok="${lcol}${cms}ms (${closs}%)${Font_Suffix}"
                fi
                if ((k_idx < 3)); then
                    pad_cols_right "$tok" 19
                else
                    printf "%b\n" "$tok"
                fi
            done
        done
    }

    local report
    report=$(
        printf '%72s\n' '' | tr ' ' '#'
        center_line_72 "${Font_B}${Font_White}${L[net_head_title]}${Font_Suffix}"
        center_line_72 "${L[head_time]}  $(mod_ver_tag "$NET_MOD_VERSION")"
        [[ -n "$PROJECT_URL" ]] && center_line_72 "${L[head_repo_lbl]}${Font_Cyan}${PROJECT_URL}${Font_Suffix}"
        printf '%72s\n' '' | tr ' ' '#'

        # Section 1: Network Stack, Path MTU & Global 9-Hub Latency (with probe count)
        local stack_mode="IPv4 + IPv6"
        [[ $HAS_V4 -eq 1 && $HAS_V6 -eq 0 ]] && stack_mode="IPv4 Only"
        [[ $HAS_V4 -eq 0 && $HAS_V6 -eq 1 ]] && stack_mode="IPv6 Only"
        local pmtu_txt="" pmtu_col="$Font_Green"
        if [[ -n "$pmtu4" || -n "$pmtu6" ]]; then
            local p4_s="" p6_s=""
            if [[ -n "$pmtu4" ]]; then
                p4_s="IPv4 ${pmtu4}"
                [[ "$pmtu4_st" == "clamped" ]] && { p4_s+=" (限缩)"; pmtu_col="$Font_Yellow"; }
            fi
            if [[ -n "$pmtu6" ]]; then
                p6_s="IPv6 ${pmtu6}"
                [[ "$pmtu6_st" == "clamped" ]] && { p6_s+=" (限缩)"; pmtu_col="$Font_Yellow"; }
            fi
            if ((cn == 0)); then
                p4_s="${p4_s/ (限缩)/ (Clamped)}"
                p6_s="${p6_s/ (限缩)/ (Clamped)}"
            fi
            pmtu_txt="${p4_s}${p4_s:+${p6_s:+ · }}${p6_s}"
            if [[ "$pmtu_col" == "$Font_Green" ]]; then
                ((cn)) && pmtu_txt+=" (无分片黑洞)" || pmtu_txt+=" (DF Clean)"
            fi
        fi

        if ((cn)); then
            print_section_header "一、网络协议栈与国际延迟 (${lat_samples}次探测)"
            print_s1_wrapped "出站接口：      " "${def_nic:-eth0}${nic_mtu:+ (MTU $nic_mtu)} · ${stack_mode}" "$Font_Green"
            [[ -n "$pmtu_txt" ]] && print_s1_wrapped "路径 MTU：      " "$pmtu_txt" "$pmtu_col"
            print_s1_wrapped "TCP 拥塞控制：  " "${tcp_cc:-unknown}${qdisc:+ + $qdisc}${tcp_fo:+ · TFO:$tcp_fo}${rmem_max:+ · Buf:$rmem_max/$wmem_max}" "$Font_Green"
        else
            print_section_header "1. Network Stack & Global Latency (${lat_samples} Probes)"
            print_s1_wrapped "Egress & Stack:     " "${def_nic:-eth0}${nic_mtu:+ (MTU $nic_mtu)} · ${stack_mode}" "$Font_Green"
            [[ -n "$pmtu_txt" ]] && print_s1_wrapped "Path MTU (DF):      " "$pmtu_txt" "$pmtu_col"
            print_s1_wrapped "TCP Congestion:     " "${tcp_cc:-unknown}${qdisc:+ + $qdisc}${tcp_fo:+ · TFO:$tcp_fo}${rmem_max:+ · Buf:$rmem_max/$wmem_max}" "$Font_Green"
        fi

        # 3x3 Global Hub Matrix (3 * 24 cols = 72 cols)
        local g_idx=0 g_row=""
        for h_entry in "${GLOBAL_HUBS[@]}"; do
            IFS='|' read -r h_key h_cn h_en _ _ <<<"$h_entry"
            local gms="" gloss="100"
            [[ -f "$dir/glat_${h_key}" ]] && IFS='|' read -r gms gloss <"$dir/glat_${h_key}"
            local glbl="$h_cn" glbl_w
            ((cn == 0)) && glbl="$h_en"
            glbl_w=$(display_width "$glbl")
            local cell_txt
            cell_txt="${Font_Cyan}${glbl}${Font_Suffix} $(_fmt_lat_token "$gms" "${gloss:-0}" "$glbl_w")"
            ((g_idx++))
            if ((g_idx % 3 != 0)); then
                g_row+="$(pad_cols_right "$cell_txt" 24)"
            else
                printf "%s%b\n" "$g_row" "$cell_txt"
                g_row=""
            fi
        done

        # Section 2: China Mainland 3-ISP Dual-Stack TCP Latency Matrix
        if ((cn)); then
            print_section_header "二、中国大陆三网延迟 (TCP · ${lat_samples}次探测)"
        else
            print_section_header "2. China 3-ISP Latency (TCP · ${lat_samples} Probes)"
        fi
        local printed_v4_mat=0
        if [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]]; then
            _render_cn_tcp_matrix 4
            printed_v4_mat=1
        fi
        if [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]]; then
            [[ $printed_v4_mat -eq 1 ]] && print_sub_divider 0
            _render_cn_tcp_matrix 6
        fi

        # Section 3: NextTrace 9-Route China Return Analysis
        if [[ $SKIP_TRACE -eq 0 && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
            if ((cn)); then
                print_section_header "三、三网回程路由 (NextTrace)"
            else
                print_section_header "3. China 3-ISP Return Routes (NextTrace)"
            fi
            local -a TR_LIST=(
                "bj_ct|北京电信|Beijing CT" "bj_cu|北京联通|Beijing CU" "bj_cm|北京移动|Beijing CM"
                "sh_ct|上海电信|Shanghai CT" "sh_cu|上海联通|Shanghai CU" "sh_cm|上海移动|Shanghai CM"
                "gz_ct|广州电信|Guangzhou CT" "gz_cu|广州联通|Guangzhou CU" "gz_cm|广州移动|Guangzhou CM"
            )
            local tr_it tk tzh ten tr_tier tr_badge tr_ms tr_path
            for tr_it in "${TR_LIST[@]}"; do
                IFS='|' read -r tk tzh ten <<<"$tr_it"
                tr_tier="std"; tr_badge="-"; tr_ms="-"; tr_path="-"
                [[ -f "$dir/tr_${tk}.sum" ]] && IFS='|' read -r tr_tier tr_badge tr_ms tr_path <"$dir/tr_${tk}.sum"
                local t_lbl="$tzh"
                ((cn == 0)) && t_lbl="$ten"
                local b_bg="$Back_Blue"
                [[ "$tr_tier" == "gia" ]] && b_bg="$Back_Green"
                [[ "$tr_tier" == "mid" || "$tr_tier" == "gt" ]] && b_bg="$Back_Yellow"

                # Layout: Target(11) + Badge(11+1sp=12) + RTT(8) + Path(<=41) = 72 cols
                local badge_pad
                badge_pad=$(center_cols "$tr_badge" 11)
                local p_first=1 p_line
                while IFS= read -r p_line; do
                    if ((p_first)); then
                        printf "${Font_Cyan}%s${Font_Suffix}${b_bg}${Font_White}${Font_B}%s${Font_Suffix} ${Font_Green}%s${Font_Suffix} ${Font_Green}%s${Font_Suffix}\n" \
                            "$(pad_cols_right "$t_lbl" 11)" "$badge_pad" "$(pad_cols_right "$tr_ms" 7)" "$p_line"
                        p_first=0
                    else
                        printf "%31s${Font_Green}%s${Font_Suffix}\n" "" "$p_line"
                    fi
                done < <(wrap_text_cols 40 "$tr_path")
            done
        fi

        # Section 4: Standardized Global Network Speedtest (23 + 8 + 12 + 12 + 8 + 9 = 72 cols)
        if [[ $SKIP_SPEED -eq 0 && ( -n "$peak4_up" || -n "$peak6_up" || -s "$dir/st_global.list" ) ]]; then
            if ((cn)); then
                print_section_header "四、国际网络测速"
                printf "${Font_Cyan}${Font_I}%s%s%s%s%s%s${Font_Suffix}\n" \
                    "$(pad_cols_right "测试节点" 23)" \
                    "$(pad_cols_right "模式" 8)" \
                    "$(pad_cols_left "↑ 发送速度" 12)" \
                    "$(pad_cols_left "↓ 接收速度" 12)" \
                    "$(pad_cols_left "延迟" 8)" \
                    "$(pad_cols_left "重传" 9)"
            else
                print_section_header "4. Global Network Speedtest"
                printf "${Font_Cyan}${Font_I}%s%s%s%s%s%s${Font_Suffix}\n" \
                    "$(pad_cols_right "Location" 23)" \
                    "$(pad_cols_right "Mode" 8)" \
                    "$(pad_cols_left "↑ Send" 12)" \
                    "$(pad_cols_left "↓ Recv" 12)" \
                    "$(pad_cols_left "Latency" 8)" \
                    "$(pad_cols_left "Retr" 9)"
            fi

            # 1) Nearest IPv4 & IPv6 Multi-Thread (8T) Rows
            _print_peak_row() {
                local plbl="$1" pmode="$2" pup="$3" pdn="$4" pms="$5" pretr="$6"
                local pk_loc pms_s
                pk_loc=$(wrap_text_cols 22 "$plbl" | head -n 1)
                pms_s=$(fmt_lat_ms "$pms")
                printf "${Font_Yellow}${Font_B}%s%s${Font_Green}%s%s${Font_Suffix}${Font_Green}%s%s${Font_Suffix}\n" \
                    "$(pad_cols_right "$pk_loc" 23)" \
                    "$(pad_cols_right "$pmode" 8)" \
                    "$(pad_cols_left "$(fmt_mbps "$pup")" 12)" \
                    "$(pad_cols_left "$(fmt_mbps "$pdn")" 12)" \
                    "$(pad_cols_left "$pms_s" 8)" \
                    "$(pad_cols_left "$(fmt_retr_num "${pretr:--}")" 9)"
            }
            if [[ -n "$peak4_up" || -n "$peak6_up" ]]; then
                [[ -n "$peak4_up" ]] && _print_peak_row "$peak4_lbl" "IPv4 8T" "$peak4_up" "$peak4_dn" "$peak4_ms" "$peak4_retr"
                [[ -n "$peak6_up" ]] && _print_peak_row "$peak6_lbl" "IPv6 8T" "$peak6_up" "$peak6_dn" "$peak6_ms" "$peak6_retr"
                [[ -s "$dir/st_global.list" ]] && print_sub_divider 0
            fi

            # 2) Remaining Global Core Hubs Strict Single-Thread (1T) Rows
            if [[ -s "$dir/st_global.list" ]]; then
                local sn sup sdn sms sret s_lbl s_mode r_col ms_d
                ((cn)) && s_mode="单线程" || s_mode="Single"
                while IFS='|' read -r sn sup sdn sms sret; do
                    [[ -z "$sn" ]] && continue
                    s_lbl=$(wrap_text_cols 22 "$sn" | head -n 1)
                    ms_d=$(fmt_lat_ms "$sms")
                    r_col="$Font_Green"
                    [[ "$sret" =~ ^[0-9]+$ ]] && ((sret >= 100)) && r_col="$Font_Yellow"
                    printf "${Font_Cyan}%s${Font_Green}%s%s%s%s${r_col}%s${Font_Suffix}\n" \
                        "$(pad_cols_right "$s_lbl" 23)" \
                        "$(pad_cols_right "$s_mode" 8)" \
                        "$(pad_cols_left "$(fmt_mbps "$sup")" 12)" \
                        "$(pad_cols_left "$(fmt_mbps "$sdn")" 12)" \
                        "$(pad_cols_left "$ms_d" 8)" \
                        "$(pad_cols_left "$(fmt_retr_num "${sret:--}")" 9)"
                done <"$dir/st_global.list"
            fi
        fi

        # Section 5: UDP NAT Type, Core UDP Protocols & 200Mbps UDP Stream Quality
        local nat_code q4_ok q6_ok d4_ok d6_ok s4_ok s6_ok q4_ms s4_ms q6_ms s6_ms stun_ms_disp="" quic_ms_disp=""
        nat_code=$(kv_get "$dir/udp_proto.kv" "nat_code")
        q4_ok=$(kv_get "$dir/udp_proto.kv" "quic_v4_ok")
        q6_ok=$(kv_get "$dir/udp_proto.kv" "quic_v6_ok")
        d4_ok=$(kv_get "$dir/udp_proto.kv" "dns_v4_ok")
        d6_ok=$(kv_get "$dir/udp_proto.kv" "dns_v6_ok")
        s4_ok=$(kv_get "$dir/udp_proto.kv" "stun_v4_ok")
        s6_ok=$(kv_get "$dir/udp_proto.kv" "stun_v6_ok")
        q4_ms=$(kv_get "$dir/udp_proto.kv" "quic_v4_ms")
        s4_ms=$(kv_get "$dir/udp_proto.kv" "stun_v4_ms")
        q6_ms=$(kv_get "$dir/udp_proto.kv" "quic_v6_ms")
        s6_ms=$(kv_get "$dir/udp_proto.kv" "stun_v6_ms")
        [[ "$s4_ok" == "1" ]] && stun_ms_disp="$s4_ms"
        [[ -z "$stun_ms_disp" && "$s6_ok" == "1" ]] && stun_ms_disp="$s6_ms"
        [[ "$q4_ok" == "1" ]] && quic_ms_disp="$q4_ms"
        [[ -z "$quic_ms_disp" && "$q6_ok" == "1" ]] && quic_ms_disp="$q6_ms"

        if [[ -n "$nat_code" && "$nat_code" != "proxy_skip" ]]; then
            if ((cn)); then
                print_section_header "五、UDP 协议连通与传输质量 (200Mbps)"
                printf "${Font_Cyan}NAT 类型：      ${Font_Suffix}"
            else
                print_section_header "5. UDP Connectivity & Stream Quality (200Mbps)"
                printf "${Font_Cyan}UDP NAT Type:       ${Font_Suffix}"
            fi

            local nat_bg="$Back_Green" nat_lbl="Open Internet"
            case "$nat_code" in
                open)
                    nat_bg="$Back_Green"
                    ((cn)) && nat_lbl="公网直通 (Open)" || nat_lbl="Open Internet" ;;
                open6)
                    nat_bg="$Back_Green"
                    ((cn)) && nat_lbl="IPv6 公网直通" || nat_lbl="IPv6 Open" ;;
                fw)
                    nat_bg="$Back_Cyan"
                    ((cn)) && nat_lbl="公网状态过滤" || nat_lbl="UDP Firewall" ;;
                nat1)
                    nat_bg="$Back_Green"
                    ((cn)) && nat_lbl="NAT1 全锥型" || nat_lbl="Full Cone NAT1" ;;
                nat2)
                    nat_bg="$Back_Cyan"
                    ((cn)) && nat_lbl="NAT2 受限锥型" || nat_lbl="Restricted NAT2" ;;
                nat3)
                    nat_bg="$Back_Yellow"
                    ((cn)) && nat_lbl="NAT3 端口受限" || nat_lbl="Port-Restr NAT3" ;;
                nat4)
                    nat_bg="$Back_Red"
                    ((cn)) && nat_lbl="NAT4 对称型" || nat_lbl="Symmetric NAT4" ;;
                stun_ok|nat_detected)
                    nat_bg="$Back_Cyan"
                    ((cn)) && nat_lbl="STUN 连通" || nat_lbl="STUN Reachable" ;;
                *)
                    nat_bg="$Back_Red"
                    ((cn)) && nat_lbl="UDP 阻断" || nat_lbl="UDP Blocked" ;;
            esac
            printf "${nat_bg}${Font_White}${Font_B} %s ${Font_Suffix}" "$nat_lbl"
            if [[ -n "$stun_ms_disp" && "$stun_ms_disp" != "0.0" ]]; then
                printf " ${Font_Green}STUN %s${Font_Suffix}" "$(fmt_lat_ms "$stun_ms_disp")"
            fi
            if [[ -n "$quic_ms_disp" && "$quic_ms_disp" != "0.0" ]]; then
                printf " ${Font_Green}· QUIC %s${Font_Suffix}" "$(fmt_lat_ms "$quic_ms_disp")"
            fi
            printf "\n"

            _udp_proto_pill() {
                local title="$1" ok4="$2" ok6="$3"
                local need4=0 need6=0
                [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && need4=1
                [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && need6=1
                local bg="$Back_Green" tag=""
                if ((need4 == 1 && need6 == 1)); then
                    if [[ "$ok4" == "1" && "$ok6" == "1" ]]; then
                        bg="$Back_Green"; tag="v4/v6"
                    elif [[ "$ok4" == "1" ]]; then
                        bg="$Back_Yellow"; tag="v4"
                    elif [[ "$ok6" == "1" ]]; then
                        bg="$Back_Yellow"; tag="v6"
                    else
                        bg="$Back_Red"; ((cn)) && tag="阻断" || tag="Fail"
                    fi
                elif ((need4 == 1)); then
                    if [[ "$ok4" == "1" ]]; then
                        bg="$Back_Green"; tag="v4"
                    else
                        bg="$Back_Red"; ((cn)) && tag="阻断" || tag="Fail"
                    fi
                else
                    if [[ "$ok6" == "1" ]]; then
                        bg="$Back_Green"; tag="v6"
                    else
                        bg="$Back_Red"; ((cn)) && tag="阻断" || tag="Fail"
                    fi
                fi
                printf "${bg}${Font_White}${Font_B} %s %s ${Font_Suffix} " "$title" "$tag"
            }

            if ((cn)); then
                printf "${Font_Cyan}核心协议：      ${Font_Suffix}"
            else
                printf "${Font_Cyan}UDP Protocols:      ${Font_Suffix}"
            fi
            _udp_proto_pill "QUIC/443" "${q4_ok:-0}" "${q6_ok:-0}"
            _udp_proto_pill "STUN/3478" "${s4_ok:-0}" "${s6_ok:-0}"
            _udp_proto_pill "DNS/53" "${d4_ok:-0}" "${d6_ok:-0}"
            printf "\n"

            # 200Mbps Quantitative UDP Stream Table (23 + 12 + 12 + 12 + 13 = 72 cols)
            if [[ -s "$dir/udp_stream.list" ]]; then
                print_sub_divider 0
                if ((cn)); then
                    printf "${Font_Cyan}${Font_I}%s%s%s%s%s${Font_Suffix}\n" \
                        "$(pad_cols_right "测试节点" 23)" \
                        "$(pad_cols_left "↑ 发送实达" 12)" \
                        "$(pad_cols_left "↓ 接收实达" 12)" \
                        "$(pad_cols_left "平均抖动" 12)" \
                        "$(pad_cols_left "丢包率" 13)"
                else
                    printf "${Font_Cyan}${Font_I}%s%s%s%s%s${Font_Suffix}\n" \
                        "$(pad_cols_right "Location" 23)" \
                        "$(pad_cols_left "↑ UDP Send" 12)" \
                        "$(pad_cols_left "↓ UDP Recv" 12)" \
                        "$(pad_cols_left "Jitter" 12)" \
                        "$(pad_cols_left "Loss (↑/↓)" 13)"
                fi
                local un utx urx ujit ul_tx ul_rx uok_tx uok_rx u_lbl tx_d rx_d jit_d loss_d j_col l_col
                while IFS='|' read -r un utx urx ujit ul_tx ul_rx uok_tx uok_rx; do
                    [[ -z "$un" ]] && continue
                    u_lbl=$(wrap_text_cols 22 "$un" | head -n 1)
                    [[ "$uok_tx" == "1" ]] && tx_d="$(fmt_mbps "$utx")" || tx_d="-"
                    [[ "$uok_rx" == "1" ]] && rx_d="$(fmt_mbps "$urx")" || rx_d="-"
                    jit_d="${ujit}ms"
                    j_col="$Font_Green"
                    awk -v j="${ujit:-0}" 'BEGIN { exit !(j+0 >= 5.0 && j+0 < 20.0) }' && j_col="$Font_Yellow"
                    awk -v j="${ujit:-0}" 'BEGIN { exit !(j+0 >= 20.0) }' && j_col="$Font_Red"

                    if [[ "$uok_tx" == "1" && "$uok_rx" == "1" ]]; then
                        loss_d=$(awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN {
                            if (a+0 < 0.05 && b+0 < 0.05) printf "0.0%%"
                            else printf "%.1f%%/%.1f%%", a+0, b+0
                        }')
                    elif [[ "$uok_tx" == "1" ]]; then
                        loss_d=$(awk -v a="${ul_tx:-0}" 'BEGIN { printf "%.1f%%", a+0 }')
                    else
                        loss_d=$(awk -v b="${ul_rx:-0}" 'BEGIN { printf "%.1f%%", b+0 }')
                    fi
                    l_col="$Font_Green"
                    awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN { m=(a+0 > b+0 ? a+0 : b+0); exit !(m >= 1.0 && m < 10.0) }' && l_col="$Font_Yellow"
                    awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN { m=(a+0 > b+0 ? a+0 : b+0); exit !(m >= 10.0) }' && l_col="$Font_Red"

                    printf "${Font_Cyan}%s${Font_Green}%s%s${j_col}%s${Font_Suffix}${l_col}%s${Font_Suffix}\n" \
                        "$(pad_cols_right "$u_lbl" 23)" \
                        "$(pad_cols_left "$tx_d" 12)" \
                        "$(pad_cols_left "$rx_d" 12)" \
                        "$(pad_cols_left "$jit_d" 12)" \
                        "$(pad_cols_left "$loss_d" 13)"
                done <"$dir/udp_stream.list"
            elif [[ $SKIP_SPEED -eq 0 && $udp_stream_blocked -eq 1 ]]; then
                if ((cn)); then
                    print_s1_wrapped "UDP 测速流：    " "机房或上联防火墙限制高频 UDP 端口 (5200-5210)" "$Font_Yellow"
                else
                    print_s1_wrapped "UDP Stream:         " "High-rate UDP ports (5200-5210) filtered upstream" "$Font_Yellow"
                fi
            fi
        fi

        if [[ $SKIP_SPEED -eq 0 ]] && ((d_tot > 1048576)); then
            print_sub_divider 0
            if ((cn)); then
                print_s1_wrapped "测试流量：      " "发送 $(fmt_iec_bytes "$d_tx") · 接收 $(fmt_iec_bytes "$d_rx") · 合计 $(fmt_iec_bytes "$d_tot")" "$Font_Green"
            else
                print_s1_wrapped "Traffic Used:       " "TX $(fmt_iec_bytes "$d_tx") · RX $(fmt_iec_bytes "$d_rx") · Total $(fmt_iec_bytes "$d_tot")" "$Font_Green"
            fi
        fi

        printf '%72s\n' '' | tr ' ' '='
    )

    local report_body="$report"
    if [[ $UPLOAD_IMG -eq 1 ]]; then
        start_spinner "$tag_lbl" "${L[prog_img]}" 95
        local tmp_svg="$dir/report_net.svg"
        render_report_svg "Server DeepProbe · Network & Throughput" "$tmp_svg" <<<"$report_body"
        NET_IMG_URL=$(upload_report_image "$tmp_svg")
        rm -f "$tmp_svg" "${tmp_svg%.svg}.png" 2>/dev/null || true
        stop_spinner
        if [[ -n "$NET_IMG_URL" ]]; then
            report+=$'\n'"$(printf "${Font_Cyan}%s${Font_Green}%s${Font_Suffix}" "${L[img_url]}" "$NET_IMG_URL")"
        fi
    fi

    NET_ANSI_REPORT="$report"
    if [[ $MODE_JSON -eq 0 ]]; then
        printf "%s\n\n" "$report"
    fi

    if [[ $MODE_OUTPUT -eq 1 && "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]]; then
        local svg_ext="${OUTPUT_FILE##*.}"
        local svg_base="${OUTPUT_FILE%.*}"
        render_report_svg "Server DeepProbe · Network & Throughput" "${svg_base}_net.${svg_ext}" <<<"$report_body"
    fi

    # ---------------- Build Structured NET_JSON ----------------
    local cn_tcp_json="[]"
    cn_tcp_json=$(
        local first=1 fam c_ent pv_c pv_zh pv_en ispk ms ls
        printf "["
        for fam in 4 6; do
            for c_ent in "${CN_CITIES[@]}"; do
                IFS=':' read -r pv_c pv_zh pv_en <<<"$c_ent"
                for ispk in ct cu cm; do
                    [[ -f "$dir/cnlat${fam}_${pv_c}_${ispk}" ]] || continue
                    IFS='|' read -r ms ls <"$dir/cnlat${fam}_${pv_c}_${ispk}"
                    [[ $first -eq 1 ]] && first=0 || printf ","
                    jq -cn --arg st "IPv${fam}" --arg city "$pv_zh" --arg isp "${ispk^^}" \
                        --arg ms "$ms" --arg ls "${ls:-100}" --argjson n "$lat_samples" \
                        '{stack: $st, city: $city, isp: $isp, protocol: "TCP", probes: $n, latencyMs: ($ms|tonumber? // null), lossPct: ($ls|tonumber? // 100)}'
                done
            done
        done
        printf "]"
    )

    local routes_json="[]"
    if [[ $SKIP_TRACE -eq 0 && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
        routes_json=$(
            local first=1 tr_it tk tzh ten tr_tier tr_badge tr_ms tr_path
            printf "["
            for tr_it in \
                "bj_ct|北京电信|Beijing CT" "bj_cu|北京联通|Beijing CU" "bj_cm|北京移动|Beijing CM" \
                "sh_ct|上海电信|Shanghai CT" "sh_cu|上海联通|Shanghai CU" "sh_cm|上海移动|Shanghai CM" \
                "gz_ct|广州电信|Guangzhou CT" "gz_cu|广州联通|Guangzhou CU" "gz_cm|广州移动|Guangzhou CM"; do
                IFS='|' read -r tk tzh ten <<<"$tr_it"
                [[ -f "$dir/tr_${tk}.sum" ]] || continue
                IFS='|' read -r tr_tier tr_badge tr_ms tr_path <"$dir/tr_${tk}.sum"
                [[ $first -eq 1 ]] && first=0 || printf ","
                jq -cn --arg k "$tk" --arg n "$tzh" --arg tier "$tr_tier" --arg b "$tr_badge" --arg ms "$tr_ms" --arg p "$tr_path" \
                    '{key: $k, target: $n, tier: $tier, badge: $b, latency: $ms, path: $p}'
            done
            printf "]"
        )
    fi

    local sp_global_json="[]"
    if [[ -s "$dir/st_global.list" ]]; then
        sp_global_json=$(awk -F'|' '
        function jesc(s, r){r=s;gsub(/\\/,"\\\\",r);gsub(/"/,"\\\"",r);return r}
        BEGIN{printf "["}
        NF>=5{if(n++>0)printf ","; printf "{\"location\":\"%s\",\"mode\":\"1T\",\"sendMbps\":%.1f,\"recvMbps\":%.1f,\"latencyMs\":\"%s\",\"retransmits\":\"%s\"}", jesc($1), $2+0, $3+0, jesc($4), jesc($5)}
        END{printf "]"}' "$dir/st_global.list")
    fi

    local udp_stream_json="[]"
    if [[ -s "$dir/udp_stream.list" ]]; then
        udp_stream_json=$(awk -F'|' '
        function jesc(s, r){r=s;gsub(/\\/,"\\\\",r);gsub(/"/,"\\\"",r);return r}
        BEGIN{printf "["}
        NF>=8{
            if(n++>0) printf ","
            printf "{\"location\":\"%s\",\"targetMbps\":200,\"sendMbps\":%s,\"recvMbps\":%s,\"jitterMs\":%.2f,\"sendLossPct\":%.2f,\"recvLossPct\":%.2f}", \
                jesc($1), ($7=="1" ? sprintf("%.1f",$2+0) : "null"), ($8=="1" ? sprintf("%.1f",$3+0) : "null"), $4+0, $5+0, $6+0
        }
        END{printf "]"}' "$dir/udp_stream.list")
    fi

    NET_JSON=$(jq -cn \
        --arg ver "$NET_MOD_VERSION" \
        --arg img "$NET_IMG_URL" \
        --arg nic "${def_nic:-eth0}" \
        --arg mtu "${nic_mtu:-}" \
        --arg pmtu4 "${pmtu4:-}" --arg pmtu6 "${pmtu6:-}" \
        --arg tcp "${tcp_cc}${qdisc:++$qdisc}" \
        --argjson probes "$lat_samples" \
        --arg nat "$(kv_get "$dir/udp_proto.kv" "nat_code")" \
        --arg q4 "$(kv_get "$dir/udp_proto.kv" "quic_v4_ok")" --arg q6 "$(kv_get "$dir/udp_proto.kv" "quic_v6_ok")" \
        --arg s4 "$(kv_get "$dir/udp_proto.kv" "stun_v4_ok")" --arg s6 "$(kv_get "$dir/udp_proto.kv" "stun_v6_ok")" \
        --arg d4 "$(kv_get "$dir/udp_proto.kv" "dns_v4_ok")" --arg d6 "$(kv_get "$dir/udp_proto.kv" "dns_v6_ok")" \
        --arg pk4_n "$peak4_lbl" --arg pk4_u "$peak4_up" --arg pk4_d "$peak4_dn" --arg pk4_m "$peak4_ms" --arg pk4_r "$peak4_retr" \
        --arg pk6_n "$peak6_lbl" --arg pk6_u "$peak6_up" --arg pk6_d "$peak6_dn" --arg pk6_m "$peak6_ms" --arg pk6_r "$peak6_retr" \
        --argjson cn_lat "$cn_tcp_json" \
        --argjson routes "$routes_json" \
        --argjson sp_global "$sp_global_json" \
        --argjson udp_streams "$udp_stream_json" \
        --argjson tx_b "$d_tx" --argjson rx_b "$d_rx" \
        '{
            version: $ver,
            imageUrl: (if $img=="" then null else $img end),
            stack: {
                interface: $nic,
                interfaceMtu: ($mtu|tonumber? // null),
                pathMtuV4: ($pmtu4|tonumber? // null),
                pathMtuV6: ($pmtu6|tonumber? // null),
                tcpCongestion: $tcp,
                latencyProbes: $probes
            },
            chinaTcpLatency: $cn_lat,
            returnRoutes: $routes,
            speedtest: {
                nearestIpv4Multi8T: (if $pk4_u=="" then null else { location: $pk4_n, sendMbps: ($pk4_u|tonumber? // 0), recvMbps: ($pk4_d|tonumber? // 0), latencyMs: ($pk4_m|tonumber? // null), retransmits: $pk4_r } end),
                nearestIpv6Multi8T: (if $pk6_u=="" then null else { location: $pk6_n, sendMbps: ($pk6_u|tonumber? // 0), recvMbps: ($pk6_d|tonumber? // 0), latencyMs: ($pk6_m|tonumber? // null), retransmits: $pk6_r } end),
                globalSingleThread1T: $sp_global,
                trafficBytes: { tx: $tx_b, rx: $rx_b, total: ($tx_b + $rx_b) }
            },
            udp: {
                natType: (if $nat=="" then null else $nat end),
                quic443: { ipv4: ($q4=="1"), ipv6: ($q6=="1") },
                stun3478: { ipv4: ($s4=="1"), ipv6: ($s6=="1") },
                dns53: { ipv4: ($d4=="1"), ipv6: ($d6=="1") },
                stream200Mbps: $udp_streams
            }
        }')

    # Minimal offline text fallback fragment (used ONLY when -I --no-img disables PNG generation)
    NET_MD_SECTION=$(
        if ((cn)); then
            printf "## 三、网络质量与吞吐报告\n\n"
        else
            printf "## 3. Network & Throughput Report\n\n"
        fi
        if [[ -s "$dir/st_global.list" || -n "$peak4_up" || -n "$peak6_up" ]]; then
            printf "| Location | Mode | ↑ Send | ↓ Recv | Latency | Retr |\n| :--- | :---: | :---: | :---: | :---: | :---: |\n"
            [[ -n "$peak4_up" ]] && printf "| **%s** | \`IPv4 8T\` | **%s** | **%s** | \`%s\` | \`%s\` |\n" \
                "$peak4_lbl" "$(fmt_mbps "$peak4_up")" "$(fmt_mbps "$peak4_dn")" "$(fmt_lat_ms "$peak4_ms")" "$(fmt_retr_num "$peak4_retr")"
            [[ -n "$peak6_up" ]] && printf "| **%s** | \`IPv6 8T\` | **%s** | **%s** | \`%s\` | \`%s\` |\n" \
                "$peak6_lbl" "$(fmt_mbps "$peak6_up")" "$(fmt_mbps "$peak6_dn")" "$(fmt_lat_ms "$peak6_ms")" "$(fmt_retr_num "$peak6_retr")"
            if [[ -s "$dir/st_global.list" ]]; then
                local sn sup sdn sms srt
                while IFS='|' read -r sn sup sdn sms srt; do
                    [[ -z "$sn" ]] && continue
                    printf "| %s | \`1T\` | **%s** | **%s** | \`%s\` | \`%s\` |\n" \
                        "$sn" "$(fmt_mbps "$sup")" "$(fmt_mbps "$sdn")" "$(fmt_lat_ms "$sms")" "$(fmt_retr_num "$srt")"
                done <"$dir/st_global.list"
            fi
            printf "\n"
        fi
    )
}

# ============================ MODULE: 90_share_main.sh ============================
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Unified Markdown Report Assembler (:::: tabs / ::: tab-item), Cloud Paste Share,
# Terminal Share Box, Combined JSON/File Export, CLI Parser & Main Entrypoint
# ==============================================================================

assemble_unified_markdown() {
    local out_md="$1"
    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0

    # Horizontal tabs format (:::: tabs / ::: tab-item) with plain ![](https://...) images
    local -a tab_items=()
    if ((cn)); then
        [[ -n "$HW_IMG_URL" ]]  && tab_items+=("硬件基准|$HW_IMG_URL")
        [[ -n "$IP4_IMG_URL" ]] && tab_items+=("IPv4 质量|$IP4_IMG_URL")
        [[ -n "$IP6_IMG_URL" ]] && tab_items+=("IPv6 质量|$IP6_IMG_URL")
        [[ -n "$NET_IMG_URL" ]] && tab_items+=("网络测速|$NET_IMG_URL")
    else
        [[ -n "$HW_IMG_URL" ]]  && tab_items+=("Hardware|$HW_IMG_URL")
        [[ -n "$IP4_IMG_URL" ]] && tab_items+=("IPv4|$IP4_IMG_URL")
        [[ -n "$IP6_IMG_URL" ]] && tab_items+=("IPv6|$IP6_IMG_URL")
        [[ -n "$NET_IMG_URL" ]] && tab_items+=("Network|$NET_IMG_URL")
    fi

    if ((${#tab_items[@]} > 0)); then
        {
            printf ":::: tabs\n"
            local idx=0 item t_lbl t_url
            for item in "${tab_items[@]}"; do
                ((++idx))
                t_lbl="${item%%|*}"
                t_url="${item#*|}"
                ((idx > 1)) && printf "\n"
                printf "::: tab-item %s\n" "$t_lbl"
                printf "![](%s)\n" "$t_url"
                printf ":::\n"
            done
            printf "::::\n"
        } >"$out_md"
        return 0
    fi

    # Fallback ONLY when -I (--no-img) disabled image generation
    {
        [[ -n "$HW_MD_SECTION" ]] && printf "%s\n" "$HW_MD_SECTION"
        if ((${#IP_MD_SECTIONS[@]} > 0)); then
            local sec
            for sec in "${IP_MD_SECTIONS[@]}"; do printf "%s\n" "$sec"; done
        fi
        [[ -n "$NET_MD_SECTION" ]] && printf "%s\n" "$NET_MD_SECTION"
    } >"$out_md"
}

fmt_duration_sec() {
    local sec="${1:-0}" cn_mode="${2:-1}"
    ((sec < 0)) && sec=0
    if ((sec < 60)); then
        printf '%ds' "$sec"
    elif ((cn_mode)); then
        printf '%d分%02d秒' $((sec / 60)) $((sec % 60))
    else
        printf '%dm%02ds' $((sec / 60)) $((sec % 60))
    fi
}

build_active_versions_line() {
    local parts=""
    [[ $RUN_MOD_HW -eq 1 ]]  && parts+="hw:${HW_MOD_VERSION} · "
    [[ $RUN_MOD_IP -eq 1 ]]  && parts+="ip:${IP_MOD_VERSION} · "
    [[ $RUN_MOD_NET -eq 1 ]] && parts+="net:${NET_MOD_VERSION} · "
    parts="${parts% · }"
    [[ -z "$parts" ]] && parts="core:${CORE_VERSION}"
    printf '%s' "$parts"
}

build_elapsed_summary_line() {
    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0
    local parts=""
    if ((cn)); then
        [[ $RUN_MOD_HW -eq 1 ]]  && parts+="硬件 ${TIME_HW_S}s · "
        [[ $RUN_MOD_IP -eq 1 ]]  && parts+="IP ${TIME_IP_S}s · "
        [[ $RUN_MOD_NET -eq 1 ]] && parts+="网络 ${TIME_NET_S}s · "
        parts+="总计 $(fmt_duration_sec "$TIME_TOTAL_S" 1)"
    else
        [[ $RUN_MOD_HW -eq 1 ]]  && parts+="HW ${TIME_HW_S}s · "
        [[ $RUN_MOD_IP -eq 1 ]]  && parts+="IP ${TIME_IP_S}s · "
        [[ $RUN_MOD_NET -eq 1 ]] && parts+="NET ${TIME_NET_S}s · "
        parts+="Total $(fmt_duration_sec "$TIME_TOTAL_S" 0)"
    fi
    printf '%s' "$parts"
}

append_local_history_record() {
    local md_file="$1"
    [[ $SAVE_LOCAL_LOG -eq 1 ]] || return 0
    local cwd_dir="${PWD:-.}"
    [[ -d "$cwd_dir" && -w "$cwd_dir" ]] || return 0
    local log_path="${cwd_dir%/}/$LOCAL_LOG_FILE"
    if [[ -e "$log_path" && ! -w "$log_path" ]]; then
        return 0
    fi

    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0
    local elapsed_str
    elapsed_str=$(build_elapsed_summary_line)

    {
        if [[ ! -s "$log_path" ]]; then
            if ((cn)); then
                printf "# Server DeepProbe 本地测试记录\n\n"
            else
                printf "# Server DeepProbe Local Benchmark History\n\n"
            fi
        fi
        printf "## %s (%s)\n\n" "${L[head_time_raw]}" "$(build_active_versions_line)"
        if ((cn)); then
            [[ -n "$SUMMARY_PILLS_PLAIN" ]] && printf -- "- **测试摘要**：%s\n" "$SUMMARY_PILLS_PLAIN"
            printf -- "- **测试耗时**：%s\n" "$elapsed_str"
            if [[ -n "$PASTE_VIEW_URL" ]]; then
                printf -- "- **MD 分享链接**：%s%s\n" "$PASTE_VIEW_URL" "${PASTE_RAW_URL:+ （Raw: $PASTE_RAW_URL）}"
            fi
            [[ -n "$GIST_URL" ]] && printf -- "- **GitHub Gist**：%s\n" "$GIST_URL"
            local cards=""
            [[ -n "$HW_IMG_URL" ]]  && cards+="[硬件基准]($HW_IMG_URL) "
            [[ -n "$IP4_IMG_URL" ]] && cards+="[IPv4 质量]($IP4_IMG_URL) "
            [[ -n "$IP6_IMG_URL" ]] && cards+="[IPv6 质量]($IP6_IMG_URL) "
            [[ -n "$NET_IMG_URL" ]] && cards+="[网络测速]($NET_IMG_URL) "
            [[ -n "$cards" ]] && printf -- "- **模块图片**：%s\n" "${cards% }"
        else
            [[ -n "$SUMMARY_PILLS_PLAIN" ]] && printf -- "- **Summary**: %s\n" "$SUMMARY_PILLS_PLAIN"
            printf -- "- **Elapsed Time**: %s\n" "$elapsed_str"
            if [[ -n "$PASTE_VIEW_URL" ]]; then
                printf -- "- **MD Share Link**: %s%s\n" "$PASTE_VIEW_URL" "${PASTE_RAW_URL:+ (Raw: $PASTE_RAW_URL)}"
            fi
            [[ -n "$GIST_URL" ]] && printf -- "- **GitHub Gist**: %s\n" "$GIST_URL"
            local cards=""
            [[ -n "$HW_IMG_URL" ]]  && cards+="[Hardware]($HW_IMG_URL) "
            [[ -n "$IP4_IMG_URL" ]] && cards+="[IPv4]($IP4_IMG_URL) "
            [[ -n "$IP6_IMG_URL" ]] && cards+="[IPv6]($IP6_IMG_URL) "
            [[ -n "$NET_IMG_URL" ]] && cards+="[Network]($NET_IMG_URL) "
            [[ -n "$cards" ]] && printf -- "- **Report Cards**: %s\n" "${cards% }"
        fi
        if [[ -s "$md_file" ]]; then
            printf "\n\`\`\`\`\`markdown\n"
            cat "$md_file"
            printf "\`\`\`\`\`\n"
        fi
        printf "\n---\n\n"
    } >>"$log_path" 2>/dev/null && APPENDED_LOG_PATH="./$LOCAL_LOG_FILE"
    return 0
}

print_share_summary_box() {
    [[ $MODE_JSON -eq 1 ]] && return 0
    local cn=1
    [[ "$LANG_CODE" == "en" ]] && cn=0
    local elapsed_str
    elapsed_str=$(build_elapsed_summary_line)

    printf '%72s\n' '' | tr ' ' '='
    if ((cn)); then
        center_line_72 "${Font_B}${Font_White}SERVER DEEPPROBE · 报告与分享链接${Font_Suffix}"
    else
        center_line_72 "${Font_B}${Font_White}SERVER DEEPPROBE · REPORT & SHARE LINKS${Font_Suffix}"
    fi
    print_sub_divider 0

    if ((cn)); then
        [[ -n "$HW_IMG_URL" ]]  && printf "${Font_Cyan}硬件基准图片：  ${Font_Green}%s${Font_Suffix}\n" "$HW_IMG_URL"
        [[ -n "$IP4_IMG_URL" ]] && printf "${Font_Cyan}IPv4质量图片：  ${Font_Green}%s${Font_Suffix}\n" "$IP4_IMG_URL"
        [[ -n "$IP6_IMG_URL" ]] && printf "${Font_Cyan}IPv6质量图片：  ${Font_Green}%s${Font_Suffix}\n" "$IP6_IMG_URL"
        [[ -n "$NET_IMG_URL" ]] && printf "${Font_Cyan}网络测速图片：  ${Font_Green}%s${Font_Suffix}\n" "$NET_IMG_URL"
        if [[ -n "$PASTE_VIEW_URL" ]]; then
            printf "${Font_Cyan}MD 分享链接：   ${Font_Yellow}${Font_B}%s${Font_Suffix}\n" "$PASTE_VIEW_URL"
            [[ -n "$PASTE_RAW_URL" ]] && printf "${Font_Cyan}MD 原始直链：   ${Font_Green}%s${Font_Suffix}\n" "$PASTE_RAW_URL"
        fi
        [[ -n "$GIST_URL" ]] && printf "${Font_Cyan}GitHub Gist：   ${Font_Green}%s${Font_Suffix}\n" "$GIST_URL"
        printf "${Font_Cyan}测试耗时：      ${Font_Green}%s${Font_Suffix}\n" "$elapsed_str"
        if [[ -n "$APPENDED_LOG_PATH" ]]; then
            printf "${Font_Cyan}本地测试记录：  ${Font_Green}%s${Font_Suffix}\n" "$APPENDED_LOG_PATH"
        fi
        if [[ $MODE_OUTPUT -eq 1 ]]; then
            printf "${Font_Cyan}本地输出文件：  ${Font_Green}%s${Font_Suffix}\n" "$OUTPUT_FILE"
        fi
    else
        [[ -n "$HW_IMG_URL" ]]  && printf "${Font_Cyan}Hardware Image:     ${Font_Green}%s${Font_Suffix}\n" "$HW_IMG_URL"
        [[ -n "$IP4_IMG_URL" ]] && printf "${Font_Cyan}IPv4 Quality Image: ${Font_Green}%s${Font_Suffix}\n" "$IP4_IMG_URL"
        [[ -n "$IP6_IMG_URL" ]] && printf "${Font_Cyan}IPv6 Quality Image: ${Font_Green}%s${Font_Suffix}\n" "$IP6_IMG_URL"
        [[ -n "$NET_IMG_URL" ]] && printf "${Font_Cyan}Network Image:      ${Font_Green}%s${Font_Suffix}\n" "$NET_IMG_URL"
        if [[ -n "$PASTE_VIEW_URL" ]]; then
            printf "${Font_Cyan}MD Share Link:      ${Font_Yellow}${Font_B}%s${Font_Suffix}\n" "$PASTE_VIEW_URL"
            [[ -n "$PASTE_RAW_URL" ]] && printf "${Font_Cyan}MD Raw Link:        ${Font_Green}%s${Font_Suffix}\n" "$PASTE_RAW_URL"
        fi
        [[ -n "$GIST_URL" ]] && printf "${Font_Cyan}GitHub Gist:        ${Font_Green}%s${Font_Suffix}\n" "$GIST_URL"
        printf "${Font_Cyan}Elapsed Time:       ${Font_Green}%s${Font_Suffix}\n" "$elapsed_str"
        if [[ -n "$APPENDED_LOG_PATH" ]]; then
            printf "${Font_Cyan}History File:       ${Font_Green}%s${Font_Suffix}\n" "$APPENDED_LOG_PATH"
        fi
        if [[ $MODE_OUTPUT -eq 1 ]]; then
            printf "${Font_Cyan}Output File:        ${Font_Green}%s${Font_Suffix}\n" "$OUTPUT_FILE"
        fi
    fi
    printf '%72s\n' '' | tr ' ' '='
}

parse_module_selector() {
    local spec="${1,,}"
    if [[ "$spec" == "all" || -z "$spec" ]]; then
        RUN_MOD_HW=1; RUN_MOD_IP=1; RUN_MOD_NET=1
        return 0
    fi
    RUN_MOD_HW=0; RUN_MOD_IP=0; RUN_MOD_NET=0
    local IFS=',' tok
    for tok in $spec; do
        case "$tok" in
            hw|hardware|sys) RUN_MOD_HW=1 ;;
            ip|ipq|unlock)   RUN_MOD_IP=1 ;;
            net|network|spd) RUN_MOD_NET=1 ;;
            *)
                init_lang
                echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
                exit 1 ;;
        esac
    done
    if ((RUN_MOD_HW + RUN_MOD_IP + RUN_MOD_NET == 0)); then
        init_lang
        echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
        exit 1
    fi
}

parse_args() {
    local -a args=()
    local arg
    for arg in "$@"; do
        case "$arg" in
            --no-img|--no-image) UPLOAD_IMG=0 ;;
            --no-paste)          UPLOAD_PASTE=0 ;;
            --no-log|--no-history) SAVE_LOCAL_LOG=0 ;;
            --keep-deps)         KEEP_INSTALLED_DEPS=1 ;;
            --gist)              UPLOAD_GIST=1 ;;
            --no-swap)           ENABLE_TEMP_SWAP=0 ;;
            --skip-gb|--no-gb)   SKIP_GB5=1 ;;
            --skip-fio|--no-fio) SKIP_FIO=1 ;;
            --skip-mem|--no-mem) SKIP_MEMBENCH=1 ;;
            --skip-speed)        SKIP_SPEED=1 ;;
            --skip-trace)        SKIP_TRACE=1 ;;
            --version)           show_versions ;;
            --help)              show_help ;;
            *)                   args+=("$arg") ;;
        esac
    done
    OPTIND=1
    while getopts ":46fhi:jl:no:x:yEGIM:PR:SV" opt "${args[@]}"; do
        case "$opt" in
            4)
                if [[ $CHECK_V4 -eq 0 ]]; then init_lang; echo -e "${Font_Red}${L[err_param]}${Font_Suffix}" >&2; exit 4; fi
                CHECK_V6=0 ;;
            6)
                if [[ $CHECK_V6 -eq 0 ]]; then init_lang; echo -e "${Font_Red}${L[err_param]}${Font_Suffix}" >&2; exit 6; fi
                CHECK_V4=0 ;;
            f) FULL_IP=1 ;;
            h) show_help ;;
            i) USE_NIC="$OPTARG" ;;
            j) MODE_JSON=1 ;;
            l)
                case "${OPTARG,,}" in
                    cn|zh*) LANG_CODE="cn" ;;
                    *)      LANG_CODE="en" ;;
                esac ;;
            n) MODE_NO_DEP=1 ;;
            o)
                MODE_OUTPUT=1
                OUTPUT_FILE="$OPTARG" ;;
            x) setup_proxy "$OPTARG" ;;
            y) MODE_YES_DEP=1 ;;
            E) LANG_CODE="en" ;;
            G) SKIP_GB5=1 ;;
            I) UPLOAD_IMG=0 ;;
            M) parse_module_selector "$OPTARG" ;;
            P) UPLOAD_PASTE=0 ;;
            R) REGION_OPT="$OPTARG" ;;
            S) SKIP_MAIL=1 ;;
            V) show_versions ;;
            *)
                init_lang
                echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
                exit 1 ;;
        esac
    done
}

main() {
    SCRIPT_START_TS=$SECONDS
    parse_args "$@"
    init_lang

    if [[ $MODE_OUTPUT -eq 1 ]]; then
        if [[ -e "$OUTPUT_FILE" ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_out_exists]}${Font_Suffix}" >&2
            exit 10
        fi
        if ! touch "$OUTPUT_FILE" 2>/dev/null; then
            echo -e "${Font_Red}${Font_B}${L[err_out_write]}${Font_Suffix}" >&2
            exit 11
        fi
        # Remove empty placeholder if SVG mode splits into *_hw.svg / *_ip_v4.svg / *_net.svg
        if [[ "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]]; then
            rm -f "$OUTPUT_FILE"
        else
            _OUTPUT_CREATED=1
        fi
    fi

    init_ephemeral_workspace
    ensure_dependencies

    detect_egress_ips

    if [[ $RUN_MOD_IP -eq 1 || $RUN_MOD_NET -eq 1 ]]; then
        if [[ -n "$USE_NIC" && $HAS_V4 -eq 0 && $HAS_V6 -eq 0 ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_nic]}${Font_Suffix}" >&2
            exit 7
        fi
        if [[ -n "$RAW_PROXY" && $HAS_V4 -eq 0 && $HAS_V6 -eq 0 ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_proxy]}${Font_Suffix}" >&2
            exit 8
        fi
        if [[ $CHECK_V4 -eq 1 && $CHECK_V6 -eq 0 && $HAS_V4 -eq 0 ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_v4]}${Font_Suffix}" >&2
            exit 40
        fi
        if [[ $CHECK_V6 -eq 1 && $CHECK_V4 -eq 0 && $HAS_V6 -eq 0 ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_v6]}${Font_Suffix}" >&2
            exit 60
        fi
        if [[ $HAS_V4 -eq 0 && $HAS_V6 -eq 0 ]]; then
            echo -e "${Font_Red}${Font_B}${L[err_net]}${Font_Suffix}" >&2
            exit 1
        fi
    fi

    # Non-blocking background prefetch of static benchmark tools while telemetry/IP probes run
    prefetch_runtime_bins_async

    # ---------------- Execute Selected Modules ----------------
    local _t0
    if [[ $RUN_MOD_HW -eq 1 ]]; then
        _t0=$SECONDS
        run_module_hardware
        TIME_HW_S=$((SECONDS - _t0))
    fi
    if [[ $RUN_MOD_IP -eq 1 ]]; then
        _t0=$SECONDS
        run_module_ip
        TIME_IP_S=$((SECONDS - _t0))
    fi
    if [[ $RUN_MOD_NET -eq 1 ]]; then
        _t0=$SECONDS
        run_module_network
        TIME_NET_S=$((SECONDS - _t0))
    fi

    # ---------------- Assemble & Upload Unified Markdown Report ----------------
    local md_file="$WORK_ROOT/ServerDeepProbe-Report.md"
    assemble_unified_markdown "$md_file"

    if [[ $UPLOAD_PASTE -eq 1 ]]; then
        local p_lbl="SHARE"
        [[ "$LANG_CODE" == "cn" ]] && p_lbl="报告分享"
        start_spinner "$p_lbl" "${L[prog_paste]}" 98
        upload_markdown_paste "$md_file"
        stop_spinner
    fi

    TIME_TOTAL_S=$((SECONDS - SCRIPT_START_TS))
    append_local_history_record "$md_file"
    print_share_summary_box

    # ---------------- Write Local File Exports (-o) ----------------
    if [[ $MODE_OUTPUT -eq 1 ]]; then
        case "$OUTPUT_FILE" in
            *.[mM][dD])
                cp "$md_file" "$OUTPUT_FILE" ;;
            *.[aA][nN][sS][iI])
                {
                    [[ -n "$HW_ANSI_REPORT" ]] && printf "%s\n\n" "$HW_ANSI_REPORT"
                    for r in "${IP_ANSI_REPORTS[@]}"; do printf "%s\n\n" "$r"; done
                    [[ -n "$NET_ANSI_REPORT" ]] && printf "%s\n\n" "$NET_ANSI_REPORT"
                } >"$OUTPUT_FILE" ;;
            *.[jJ][sS][oO][nN]|*.[sS][vV][gG])
                : ;;
            *)
                {
                    [[ -n "$HW_ANSI_REPORT" ]] && printf "%s\n\n" "$HW_ANSI_REPORT"
                    for r in "${IP_ANSI_REPORTS[@]}"; do printf "%s\n\n" "$r"; done
                    [[ -n "$NET_ANSI_REPORT" ]] && printf "%s\n\n" "$NET_ANSI_REPORT"
                } | sed -E $'s/\x1b\\[[0-9;]*[a-zA-Z]//g' >"$OUTPUT_FILE" ;;
        esac
    fi

    # ---------------- Combined JSON Output (-j or -o *.json) ----------------
    if [[ $MODE_JSON -eq 1 || ( $MODE_OUTPUT -eq 1 && "$OUTPUT_FILE" =~ \.[jJ][sS][oO][nN]$ ) ]]; then
        local ip_arr_json="[]"
        if ((${#JSON_REPORTS[@]} > 0)); then
            ip_arr_json=$(printf '%s\n' "${JSON_REPORTS[@]}" | jq -s '.')
        fi
        local combined_json
        combined_json=$(jq -cn \
            --arg name "$SCRIPT_NAME" \
            --arg core_ver "$CORE_VERSION" \
            --arg hw_ver "$HW_MOD_VERSION" \
            --arg ip_ver "$IP_MOD_VERSION" \
            --arg net_ver "$NET_MOD_VERSION" \
            --arg url "$PROJECT_URL" \
            --arg time "${L[head_time_raw]}" \
            --arg hw_img "$HW_IMG_URL" \
            --arg ip4_img "$IP4_IMG_URL" \
            --arg ip6_img "$IP6_IMG_URL" \
            --arg net_img "$NET_IMG_URL" \
            --arg paste_view "$PASTE_VIEW_URL" \
            --arg paste_raw "$PASTE_RAW_URL" \
            --arg paste_prov "$PASTE_PROVIDER" \
            --arg gist "$GIST_URL" \
            --argjson t_hw "$TIME_HW_S" \
            --argjson t_ip "$TIME_IP_S" \
            --argjson t_net "$TIME_NET_S" \
            --argjson t_tot "$TIME_TOTAL_S" \
            --argjson hw "$HW_JSON" \
            --argjson ip "$ip_arr_json" \
            --argjson net "$NET_JSON" \
            '{
                head: {
                    name: $name,
                    coreVersion: $core_ver,
                    moduleVersions: {
                        hw: $hw_ver,
                        ip: $ip_ver,
                        net: $net_ver
                    },
                    projectUrl: $url,
                    time: $time,
                    elapsedSeconds: {
                        hardware: $t_hw,
                        ip: $t_ip,
                        network: $t_net,
                        total: $t_tot
                    }
                },
                share: {
                    markdownViewUrl: (if $paste_view=="" then null else $paste_view end),
                    markdownRawUrl: (if $paste_raw=="" then null else $paste_raw end),
                    pasteProvider: (if $paste_prov=="" then null else $paste_prov end),
                    gistUrl: (if $gist=="" then null else $gist end),
                    images: {
                        hardware: (if $hw_img=="" then null else $hw_img end),
                        ipv4: (if $ip4_img=="" then null else $ip4_img end),
                        ipv6: (if $ip6_img=="" then null else $ip6_img end),
                        network: (if $net_img=="" then null else $net_img end)
                    }
                },
                hardware: $hw,
                ip: $ip,
                network: $net
            }')
        [[ $MODE_JSON -eq 1 ]] && printf "%s\n" "$combined_json"
        if [[ $MODE_OUTPUT -eq 1 && "$OUTPUT_FILE" =~ \.[jJ][sS][oO][nN]$ ]]; then
            printf "%s\n" "$combined_json" >"$OUTPUT_FILE"
        fi
    fi
}

main "$@"
