#!/usr/bin/env bash
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Smoke, Static & Unit Verification Suite for Server DeepProbe (sdp.sh)
# Safe to commit and run in CI (zero credentials, zero destructive actions).
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$SCRIPT_DIR/sdp.sh"

echo "[1/8] Rebuilding standalone sdp.sh from modular src/*.sh..."
"$SCRIPT_DIR/build.sh"

echo "[2/8] Checking CLI --help (-h) and independent module --version (-V)..."
help_out=$("$TARGET" -h)
grep -q "SERVER DEEPPROBE" <<<"$help_out"
grep -q "\-M <hw,ip,net>" <<<"$help_out"
grep -q "\-\-no-paste" <<<"$help_out"
grep -q "\-\-no-log" <<<"$help_out"
grep -q "Modules: core=" <<<"$help_out"
ver_out=$("$TARGET" -V)
grep -qE "^  core : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  hw   : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  ip   : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  net  : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"

echo "[3/8] Verifying copyright headers, forbidden domains, credentials and personal paths..."
for _hdr_f in "$TARGET" "$SCRIPT_DIR/build.sh" "$SCRIPT_DIR/tools/memprobe_tiny_x86_64.c" "$SCRIPT_DIR"/src/*.sh; do
    _hdr_top=$(head -n 15 "$_hdr_f")
    if ! grep -qF "Copyright (c) 2026 Stance-git" <<<"$_hdr_top" || \
       ! grep -qF "SPDX-License-Identifier: AGPL-3.0-only" <<<"$_hdr_top"; then
        echo "FAIL: Missing copyright or SPDX license header in $_hdr_f!" >&2
        exit 1
    fi
done
if grep -qF "check.place" "$TARGET" "$SCRIPT_DIR"/src/*.sh; then
    echo "FAIL: Found forbidden third-party endpoint check.place in $SCRIPT_DIR!" >&2
    exit 1
fi
if grep -qiE "duckduckgo|DuckGo|w_ddg|uztelecom" "$TARGET" "$SCRIPT_DIR"/src/*.sh "$SCRIPT_DIR/README.md" "$SCRIPT_DIR/README_EN.md"; then
    echo "FAIL: Found residual DuckDuckGo/DuckGo/uztelecom reference in $SCRIPT_DIR!" >&2
    exit 1
fi
if grep -v 'user:pass@host:port' "$TARGET" | grep -qE 'socks5h?://[^ "<>]+@|(ghp_|gho_|github_pat_)[A-Za-z0-9_]+'; then
    echo "FAIL: Found hardcoded credentials or token in $TARGET!" >&2
    exit 1
fi
if grep -qE '/root/|/home/[A-Za-z0-9._-]+/' "$TARGET"; then
    echo "FAIL: Found hardcoded local home path in $TARGET!" >&2
    exit 1
fi

echo "[4/8] Verifying runtime curl calls use -q and explicit User-Agent (-A)..."
if grep -nE '(^|[[:space:](])curl[[:space:]]' "$TARGET" | grep -vE '^[0-9]+:[[:space:]]*#|curl -q -A|command -v curl|install.*curl|apk add.*curl|pacman.*curl|brew install.*curl'; then
    echo "FAIL: Found runtime curl call missing -q or -A in $TARGET!" >&2
    exit 1
fi

echo "[5/8] Unit-testing Geekbench 5 CSV & HTML score parsers..."
bash -c '
set -euo pipefail
TMP_LIB=$(mktemp)
TMP_OUT=$(mktemp)
sed "\$d" "'"$TARGET"'" >"$TMP_LIB"
# shellcheck disable=SC1090
source "$TMP_LIB"
trap "cleanup_all; rm -f \"$TMP_LIB\" \"$TMP_OUT\"" EXIT

sample_csv="Benchmark,Score,Description
Single-Core,1485,
Multi-Core,8920,
Single-Core Performance,,
AES-XTS,1950,3.25 GB/sec
SQLite,1410,48.2 Krows/sec
Multi-Core Performance,,
AES-XTS,11200,18.6 GB/sec"

parse_gb5_csv_text "$sample_csv" "$TMP_OUT"
[[ "$(kv_get "$TMP_OUT" "single")" == "1485" ]] || { echo "FAIL: GB5 CSV single"; exit 1; }
[[ "$(kv_get "$TMP_OUT" "multi")" == "8920" ]]  || { echo "FAIL: GB5 CSV multi"; exit 1; }
[[ "$(kv_get "$TMP_OUT" "sub_count")" == "3" ]] || { echo "FAIL: GB5 CSV sub_count"; exit 1; }

sample_html="<html><body>
<div class=\"score\">1512</div>
<div class='\''score'\''>9340</div>
<h3>Single-Core Performance</h3>
<table><tr><td class='\''name'\''>AES-XTS</td><td class='\''score'\''>2010 <span class='\''description'\''>3.41 GB/sec</span></td></tr></table>
</body></html>"

parse_gb5_html_text "$sample_html" "$TMP_OUT"
[[ "$(kv_get "$TMP_OUT" "single")" == "1512" ]] || { echo "FAIL: GB5 HTML single"; exit 1; }
[[ "$(kv_get "$TMP_OUT" "multi")" == "9340" ]]  || { echo "FAIL: GB5 HTML multi"; exit 1; }
[[ "$(kv_get "$TMP_OUT" "sub_count")" == "1" ]] || { echo "FAIL: GB5 HTML sub_count"; exit 1; }
'

echo "[6/8] Unit-testing Enterprise SATA (Intel 32MiB & ID 233), NVMe & SAS SMART parser..."
bash -c '
set -euo pipefail
TMP_LIB=$(mktemp)
sed "\$d" "'"$TARGET"'" >"$TMP_LIB"
# shellcheck disable=SC1090
source "$TMP_LIB"
trap "cleanup_all; rm -f \"$TMP_LIB\"" EXIT

# Intel Enterprise SATA SSD (ID 233 VALUE=98 RAW=0, ID 225/241 Host_Writes_32MiB)
intel_sata="Device Model:     INTEL SSDSC2BB480G7
Serial Number:    PHWA712300ABCDEF
User Capacity:    480,103,981,056 bytes [480 GB]
Rotation Rate:    Solid State Device
SATA Version is:  SATA 3.1, 6.0 Gb/s (current: 6.0 Gb/s)
SMART overall-health self-assessment test result: PASSED
ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
  5 Reallocated_Sector_Ct   0x0032   100   100   000    Old_age   Always       -       0
  9 Power_On_Hours          0x0032   100   100   000    Old_age   Always       -       26400
 12 Power_Cycle_Count       0x0032   100   100   000    Old_age   Always       -       19
194 Temperature_Celsius     0x0022   100   100   000    Old_age   Always       -       31 (Min/Max 18/44)
233 Media_Wearout_Indicator 0x0032   098   098   000    Old_age   Always       -       0
241 Host_Writes_32MiB       0x0032   100   100   000    Old_age   Always       -       1048576
242 Host_Reads_32MiB        0x0032   100   100   000    Old_age   Always       -       524288"

res=$(parse_smartctl_text "sda" "0" "480103981056" "$intel_sata")
IFS="|" read -r med mod cap ser hlth life tmp poh cyc rb wb def ext <<<"$res"
[[ "$med" == "SSD" ]] || { echo "FAIL: Intel media=$med"; exit 1; }
[[ "$hlth" == "PASSED" ]] || { echo "FAIL: Intel health=$hlth"; exit 1; }
[[ "$life" == "98" ]] || { echo "FAIL: Intel ID233 life=$life (expected 98)"; exit 1; }
[[ "$poh" == "26400" ]] || { echo "FAIL: Intel POH=$poh"; exit 1; }
[[ "$tmp" == "31" ]] || { echo "FAIL: Intel temp=$tmp"; exit 1; }
[[ "$(fmt_dec_bytes "$wb")" == "35.2 TB" ]] || { echo "FAIL: Intel 32MiB write=$(fmt_dec_bytes "$wb")"; exit 1; }
[[ "$def" == "0" ]] || { echo "FAIL: Intel defects=$def"; exit 1; }

# Enterprise NVMe deep SMART attributes (Available Spare, Warning Temp Time, Unsafe Shutdowns)
nvme_smart="Model Number:                       SAMSUNG MZQL21T9HCJR-00A07
Serial Number:                      S64GNE0R901234
Total NVM Capacity:                 1,920,383,410,176 [1.92 TB]
SMART overall-health self-assessment test result: PASSED
SMART/Health Information (NVMe Log 0x02)
Temperature:                        36 Celsius
Available Spare:                    97%
Percentage Used:                    4%
Data Units Read:                    12,500,000 [6.40 TB]
Data Units Written:                 25,000,000 [12.8 TB]
Power Cycles:                       14
Power On Hours:                     8420
Unsafe Shutdowns:                   3
Media and Data Integrity Errors:    0
Warning  Comp. Temp. Time:          12"

res_nv=$(parse_smartctl_text "nvme0n1" "0" "1920383410176" "$nvme_smart")
IFS="|" read -r med _ _ _ hlth life tmp poh _ _ _ def ext <<<"$res_nv"
[[ "$med" == "NVMe" && "$hlth" == "PASSED" && "$life" == "96" && "$tmp" == "36" && "$poh" == "8420" && "$def" == "0" ]] || {
    echo "FAIL: NVMe parse=$res_nv"; exit 1;
}
[[ "$ext" == *"Spare:97%"* && "$ext" == *"Hot:12m"* && "$ext" == *"Unsafe:3"* ]] || {
    echo "FAIL: NVMe extra=$ext"; exit 1;
}
'

echo "[7/8] Unit-testing NextTrace China 3-ISP Return Route Classifier..."
bash -c '
set -euo pipefail
TMP_LIB=$(mktemp)
sed "\$d" "'"$TARGET"'" >"$TMP_LIB"
# shellcheck disable=SC1090
source "$TMP_LIB"
trap "cleanup_all; rm -f \"$TMP_LIB\"" EXIT

LANG_CODE="cn"
gia_hops="1|10.0.0.1||0.4||||||
2|2914_ip||1.5|2914|US||||NTT
3|59.43.182.1||135.2|4809|CN||上海|中国电信CN2|Chinatelecom
4|101.95.1.1||138.8|4812|CN||上海|中国电信|Chinatelecom"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CT <<<"$gia_hops")"
[[ "$tier" == "gia" && "$badge" == "CN2 GIA" ]] || { echo "FAIL: GIA classify: $tier / $badge"; exit 1; }
[[ "$path" == "NTT->CN2->CT" ]] || { echo "FAIL: GIA path: $path"; exit 1; }

cuii_hops="1|10.0.0.1||0.3||||||
2|218.105.2.1||142.0|9929|CN||上海|中国联通9929|"
IFS="|" read -r tier badge _ _ <<<"$(classify_cn_return_route CU <<<"$cuii_hops")"
[[ "$tier" == "gia" && "$badge" == "CUII 9929" ]] || { echo "FAIL: 9929 classify: $tier / $badge"; exit 1; }

cmin2_hops="1|10.0.0.1||0.3||||||
2|223.118.10.1||148.0|58807|CN||广东|中国移动CMIN2|"
IFS="|" read -r tier badge _ _ <<<"$(classify_cn_return_route CM <<<"$cmin2_hops")"
[[ "$tier" == "gia" && "$badge" == "CMIN2" ]] || { echo "FAIL: CMIN2 classify: $tier / $badge"; exit 1; }

# Regression guard for mawk & OVH 223.118.18.0/24 (AS58453 CMI peering, NOT AS58807 CMIN2!)
cmi_hops="1|5.196.83.253||0.6|16276|FR||||OVH
2|223.118.18.166||25.6|58453|HK||香港|cmi.chinamobile.com|China Mobile International
3|223.120.15.198||199.1|58453|CN||北京|中国移动CMI|China Mobile International
4|221.183.1.1||201.4|9808|CN||上海|中国移动|China Mobile
5|117.185.1.1||204.6|24400|CN||上海|上海移动|Shanghai Mobile"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CM <<<"$cmi_hops")"
[[ "$tier" == "std" && "$badge" == "CMI 骨干" ]] || { echo "FAIL: OVH 223.118 AS58453 CMI classify: $tier / $badge"; exit 1; }
[[ "$path" == "OVH->CMI->CMNET->CMCC" ]] || { echo "FAIL: CMI path: $path"; exit 1; }
'

echo "[8/8] Verifying strict <= 72-column layout across HW, IP & NET cards (CN & EN)..."
bash -c '
set -euo pipefail
TMP_LIB=$(mktemp)
sed "\$d" "'"$TARGET"'" >"$TMP_LIB"
# shellcheck disable=SC1090
source "$TMP_LIB"
trap "cleanup_all; rm -f \"$TMP_LIB\"" EXIT

for lc in cn en; do
    LANG_CODE="$lc"
    init_lang
    sample=$(
        printf "%72s\n" "" | tr " " "#"
        center_line_72 "${Font_B}${L[hw_head_title]}${Font_Suffix}"
        center_line_72 "${L[head_time]}  $(mod_ver_tag "$HW_MOD_VERSION")"
        printf "%72s\n" "" | tr " " "#"
        if [[ "$lc" == "cn" ]]; then
            printf "${Font_Cyan}性能档位：      ${Font_White}${Font_B}${Back_Red}      入门      ${Back_Yellow}      主流      ${Back_Green}      旗舰      ${Font_Suffix}\n"
        else
            printf "${Font_Cyan}Tier Scale:     ${Font_White}${Font_B}${Back_Red}     Entry      ${Back_Yellow}   Mainstream   ${Back_Green}    Flagship    ${Font_Suffix}\n"
        fi
        render_perf_bar "单核得分：" "1377" 900 1600 2600 "${Font_Yellow}${Font_B}优良${Font_Suffix}"
        render_perf_bar "多核得分：" "14200" 3000 10000 24000 "${Font_Green}${Font_B}高算力${Font_Suffix}"
        render_score_bar "Scamalytics" "100" 100 20 60 100 13 "${L[r_vhigh]}"
        printf "%s%s%s%s%s\n" \
            "$(pad_cols_right "4K 混合并发 (QD16)" 20)" \
            "$(pad_cols_left "184.2 MB/s" 13)" \
            "$(pad_cols_left "78.9 MB/s" 13)" \
            "$(pad_cols_left "67.3k" 13)" \
            "$(pad_cols_left "235us" 13)"
        printf "%s%s%s%s%s\n" \
            "$(pad_cols_right "土耳其·伊斯坦布尔 10G" 23)" \
            "$(pad_cols_left "199 Mbps" 12)" \
            "$(pad_cols_left "198 Mbps" 12)" \
            "$(pad_cols_left "0.04ms" 12)" \
            "$(pad_cols_left "0.0%/0.2%" 13)"
        printf "%s%s%s%s%s%s\n" \
            "$(pad_cols_right "荷兰 · 阿姆斯特丹 100G" 23)" \
            "$(pad_cols_right "IPv4 8T" 8)" \
            "$(pad_cols_left "9.42 Gbps" 12)" \
            "$(pad_cols_left "9.38 Gbps" 12)" \
            "$(pad_cols_left "$(fmt_lat_ms 0.24)" 8)" \
            "$(pad_cols_left "0" 9)"
        printf "%s%s%s%s%s%s\n" \
            "$(pad_cols_right "法国 · 巴黎 100G" 23)" \
            "$(pad_cols_right "IPv6 8T" 8)" \
            "$(pad_cols_left "8.91 Gbps" 12)" \
            "$(pad_cols_left "9.12 Gbps" 12)" \
            "$(pad_cols_left "$(fmt_lat_ms 4.2)" 8)" \
            "$(pad_cols_left "12" 9)"
    )
    while IFS= read -r ln; do
        w=$(display_width "$ln")
        if ((w > 72)); then
            echo "FAIL [$lc]: line width $w > 72: $(clean_ansi "$ln")" >&2
            exit 1
        fi
    done <<<"$sample"
done

# Verify :::: tabs / ::: tab-item Markdown output with plain ![](https://...) images
TMP_MD=$(mktemp)
LANG_CODE="cn"
HW_IMG_URL="https://example.com/hw.png"
IP4_IMG_URL="https://example.com/v4.png"
IP6_IMG_URL="https://example.com/v6.png"
NET_IMG_URL="https://example.com/net.png"
assemble_unified_markdown "$TMP_MD"
grep -q "^:::: tabs$" "$TMP_MD" || { echo "FAIL: missing :::: tabs"; rm -f "$TMP_MD"; exit 1; }
grep -q "^::: tab-item 硬件基准$" "$TMP_MD" || { echo "FAIL: missing ::: tab-item 硬件基准"; rm -f "$TMP_MD"; exit 1; }
grep -Fq "![](https://example.com/hw.png)" "$TMP_MD" || { echo "FAIL: image must be plain ![](url)"; rm -f "$TMP_MD"; exit 1; }
grep -q "^::::$" "$TMP_MD" || { echo "FAIL: missing closing ::::"; rm -f "$TMP_MD"; exit 1; }

# Verify local history log append (./sdp_history.md) & --no-log suppression in isolated temp dir
TMP_HIST_DIR=$(mktemp -d)
(
    cd "$TMP_HIST_DIR"
    SAVE_LOCAL_LOG=1
    RUN_MOD_HW=1; RUN_MOD_IP=1; RUN_MOD_NET=1
    TIME_HW_S=88; TIME_IP_S=16; TIME_NET_S=59; TIME_TOTAL_S=164
    PASTE_VIEW_URL="https://pastes.dev/TEST12345"
    PASTE_RAW_URL="https://api.pastes.dev/TEST12345"
    append_local_history_record "$TMP_MD"
    [[ -f "$TMP_HIST_DIR/sdp_history.md" ]] || { echo "FAIL: sdp_history.md not created"; exit 1; }
    grep -Fq "硬件 88s · IP 16s · 网络 59s · 总计 2分44秒" "$TMP_HIST_DIR/sdp_history.md" || { echo "FAIL: elapsed summary missing in sdp_history.md"; exit 1; }
    grep -Fq "https://pastes.dev/TEST12345" "$TMP_HIST_DIR/sdp_history.md" || { echo "FAIL: paste link missing in sdp_history.md"; exit 1; }
    grep -Fq ":::: tabs" "$TMP_HIST_DIR/sdp_history.md" || { echo "FAIL: tabs block missing in sdp_history.md"; exit 1; }
)
rm -rf "$TMP_HIST_DIR" "$TMP_MD"

# Verify ephemeral dig shim (when dnsutils is missing) & /sys/block fallback (when lsblk is missing)
init_ephemeral_workspace
[[ -d "$WORK_ROOT" && -d "$BIN_ROOT" ]] || { echo "FAIL: init_ephemeral_workspace"; exit 1; }
PY_BIN=$(command -v python3)
CHMOD_BIN=$(command -v chmod)
CAT_BIN=$(command -v cat)
ln -sf "$PY_BIN" "$BIN_ROOT/python3"
ln -sf "$CHMOD_BIN" "$BIN_ROOT/chmod"
ln -sf "$CAT_BIN" "$BIN_ROOT/cat"
OLD_PATH="$PATH"
PATH="$BIN_ROOT"
hash -r
install_ephemeral_dig_shim
[[ -x "$BIN_ROOT/dig" ]] || { echo "FAIL: dig shim was not created"; exit 1; }
"$PY_BIN" -B -c "import ast, sys; ast.parse(open(sys.argv[1], encoding=\"utf-8\").read())" "$BIN_ROOT/dig"
PATH="$OLD_PATH"
hash -r
_list_kernel_disks >/dev/null

# Verify CPU native physical core/thread resolver & endpoint shuffler
[[ "$(resolve_cpu_native_spec "AMD Ryzen 9 9950X 16-Core Processor" 0 16 16 1)" == "16|32" ]] || { echo "FAIL: 9950X spec"; exit 1; }
[[ "$(resolve_cpu_native_spec "AMD EPYC 7K62 48-Core Processor" 0 1 1 1)" == "48|96" ]] || { echo "FAIL: 7K62 spec"; exit 1; }
[[ "$(resolve_cpu_native_spec "Intel(R) Xeon(R) Gold 6248 CPU @ 2.50GHz" 0 3 3 1)" == "20|40" ]] || { echo "FAIL: Gold 6248 spec"; exit 1; }
[[ "$(resolve_cpu_native_spec "Intel(R) Xeon(R) E-2274G CPU @ 4.00GHz" 0 4 8 1)" == "4|8" ]] || { echo "FAIL: E-2274G spec"; exit 1; }
[[ "$(resolve_cpu_native_spec "13th Gen Intel(R) Core(TM) i9-13900K" 0 4 4 1)" == "24|32" ]] || { echo "FAIL: 13900K hybrid spec"; exit 1; }
[[ "$(resolve_cpu_native_spec "QEMU Virtual CPU version 2.5+" 0 2 2 1)" == "|" ]] || { echo "FAIL: QEMU virtual guard"; exit 1; }
shuf_res=$(shuffle_endpoints_spec "a:1:2:10G;b:3:4:100G;c:5:6:200G")
[[ "$shuf_res" == *"a:1:2:10G"* && "$shuf_res" == *"b:3:4:100G"* && "$shuf_res" == *"c:5:6:200G"* ]] || { echo "FAIL: shuffle_endpoints_spec=$shuf_res"; exit 1; }
rtt_mock=$(
    curl_q() { printf "0.025000 0.031500"; return 1; }
    IFS=";"
    probe_tcp_port_ms "example.com" 5201 4
)
[[ "$rtt_mock" == "6.5" ]] || { echo "FAIL: probe_tcp_port_ms DNS subtraction / IFS safety=$rtt_mock"; exit 1; }

# Verify sub-millisecond (0.xx ms) latency preservation & formatting (never rounds 0.xx ms to 0ms)
rtt_subms=$(
    curl_q() { printf "0.001000 0.001242"; return 1; }
    probe_tcp_port_ms "example.com" 5201 4
)
[[ "$rtt_subms" == "0.24" ]] || { echo "FAIL: probe_tcp_port_ms 0.24ms=$rtt_subms"; exit 1; }
rtt_ultrafast=$(
    curl_q() { printf "0.000010 0.000042"; return 1; }
    probe_tcp_port_ms "127.0.0.1" 5201 4
)
[[ "$rtt_ultrafast" == "0.03" ]] || { echo "FAIL: probe_tcp_port_ms <50us=$rtt_ultrafast"; exit 1; }
[[ "$(fmt_lat_ms "0.004")" == "0.01ms" ]] || { echo "FAIL: fmt_lat_ms 0.004=$(fmt_lat_ms "0.004")"; exit 1; }
[[ "$(fmt_lat_ms "0.04")" == "0.04ms" ]]  || { echo "FAIL: fmt_lat_ms 0.04=$(fmt_lat_ms "0.04")"; exit 1; }
[[ "$(fmt_lat_ms "0.24")" == "0.24ms" ]]  || { echo "FAIL: fmt_lat_ms 0.24=$(fmt_lat_ms "0.24")"; exit 1; }
[[ "$(fmt_lat_ms "0.49")" == "0.49ms" ]]  || { echo "FAIL: fmt_lat_ms 0.49=$(fmt_lat_ms "0.49")"; exit 1; }
[[ "$(fmt_lat_ms "0.996")" == "1.0ms" ]]  || { echo "FAIL: fmt_lat_ms 0.996=$(fmt_lat_ms "0.996")"; exit 1; }
[[ "$(fmt_lat_ms "4.26")" == "4.3ms" ]]   || { echo "FAIL: fmt_lat_ms 4.26=$(fmt_lat_ms "4.26")"; exit 1; }
[[ "$(fmt_lat_ms "9.96")" == "10ms" ]]    || { echo "FAIL: fmt_lat_ms 9.96=$(fmt_lat_ms "9.96")"; exit 1; }
[[ "$(fmt_lat_ms "138.6")" == "139ms" ]]  || { echo "FAIL: fmt_lat_ms 138.6=$(fmt_lat_ms "138.6")"; exit 1; }
[[ "$(fmt_lat_ms "4e-02")" == "0.04ms" ]] || { echo "FAIL: fmt_lat_ms sci=$(fmt_lat_ms "4e-02")"; exit 1; }
[[ "$(fmt_lat_ms "-")" == "-" ]]          || { echo "FAIL: fmt_lat_ms dash=$(fmt_lat_ms "-")"; exit 1; }
[[ "$(fmt_ms_val "000000.24")" == "0.24" ]] || { echo "FAIL: fmt_ms_val 000000.24=$(fmt_ms_val "000000.24")"; exit 1; }
subms_tr="1|10.0.0.1||0.35|4809|CN||上海|中国电信CN2|Chinatelecom"
IFS="|" read -r _ _ tr_sub_ms _ <<<"$(classify_cn_return_route CT <<<"$subms_tr")"
[[ "$tr_sub_ms" == "0.35ms" ]] || { echo "FAIL: classify_cn_return_route sub-ms=$tr_sub_ms"; exit 1; }

# Verify pure RIR + BGP Anycast Native/Broadcast IP resolver (zero third-party IPPure/IPForAI reliance)
sample_anycast_cidrs="1.1.1.0/24
8.8.8.0/24
104.16.0.0/13
2606:4700:4700::/48"
[[ "$(ip_in_cidr_list "8.8.8.8" <<<"$sample_anycast_cidrs")" == "1" ]]               || { echo "FAIL: 8.8.8.8 CIDR match"; exit 1; }
[[ "$(ip_in_cidr_list "104.16.132.229" <<<"$sample_anycast_cidrs")" == "1" ]]        || { echo "FAIL: 104.16/13 CIDR match"; exit 1; }
[[ "$(ip_in_cidr_list "5.196.83.10" <<<"$sample_anycast_cidrs")" == "0" ]]           || { echo "FAIL: OVH unicast must not match"; exit 1; }
[[ "$(ip_in_cidr_list "2606:4700:4700::1111" <<<"$sample_anycast_cidrs")" == "1" ]]  || { echo "FAIL: IPv6 anycast CIDR match"; exit 1; }
[[ "$(ip_in_cidr_list "2001:41d0:2:966b::1" <<<"$sample_anycast_cidrs")" == "0" ]]   || { echo "FAIL: OVH IPv6 unicast must not match"; exit 1; }
[[ "$(build_cymru_origin_qname "5.196.83.10")" == "10.83.196.5.origin.asn.cymru.com" ]] || { echo "FAIL: Cymru v4 qname"; exit 1; }
[[ "$(build_cymru_origin_qname "2001:41d0:2:966b::1")" == "1.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.b.6.6.9.2.0.0.0.0.d.1.4.1.0.0.2.origin6.asn.cymru.com" ]] || { echo "FAIL: Cymru v6 qname"; exit 1; }
[[ "$(resolve_consensus_geo_cc "US" "FR" "BE" "FR" "FR")" == "FR" ]]                 || { echo "FAIL: GeoIP consensus vote"; exit 1; }
[[ "$(resolve_is_native_ip "FR" "FR" "FR" "ALLOCATED PA FR-OVH" "0")" == "1" ]]      || { echo "FAIL: OVH FR must be native"; exit 1; }
[[ "$(resolve_is_native_ip "US" "US" "US" "ALLOCATED GOGL" "1")" == "0" ]]           || { echo "FAIL: BGP Anycast must be broadcast"; exit 1; }
[[ "$(resolve_is_native_ip "FR" "FR" "FR" "ASSIGNED ANYCAST" "0")" == "0" ]]         || { echo "FAIL: RIR ANYCAST must be broadcast"; exit 1; }
[[ "$(resolve_is_native_ip "HK" "US" "US" "ALLOCATED PA" "0")" == "0" ]]             || { echo "FAIL: cross-country BGP broadcast"; exit 1; }
[[ "$(resolve_is_native_ip "JP" "HK" "SG" "ALLOCATED PA" "0")" == "0" ]]             || { echo "FAIL: subnet country mismatch"; exit 1; }

# Verify 7-DB Atomic City/Region/Postal/Coords/Timezone Consensus (no Seattle + 64106 Kansas City stitching!)
kc_candidates="ipinfo|1.4|US|Missouri|Kansas City|64106|39.0997|-94.5786|America/Chicago||
ipregistry|1.3|US|Missouri|Kansas City|64106|39.0997|-94.5786|America/Chicago||
ippure|1.2|US|Missouri|Kansas City|64106|39.0997|-94.5786|America/Chicago||
ipforai|1.0|US|Washington|Seattle|98101|47.6061|-122.333|America/Los_Angeles|华盛顿州|西雅图"
kc_cn=$(resolve_consensus_geo_tuple "US" "" "" "cn" <<<"$kc_candidates")
[[ "$kc_cn" == "密苏里州|堪萨斯城|64106|39.0997|-94.5786|America/Chicago" ]] || { echo "FAIL: Kansas City CN consensus=$kc_cn"; exit 1; }
kc_en=$(resolve_consensus_geo_tuple "US" "" "" "en" <<<"$kc_candidates")
[[ "$kc_en" == "Missouri|Kansas City|64106|39.0997|-94.5786|America/Chicago" ]] || { echo "FAIL: Kansas City EN consensus=$kc_en"; exit 1; }

# Verify RFC 8805 Geofeed longest-prefix matcher & tie-break
sample_gf="# RFC 8805 Geofeed
65.110.0.0/16,US,US-WA,Seattle,98101
65.110.45.0/24,US,US-MO,Kansas City,64106"
[[ "$(resolve_rfc8805_geofeed_entry "65.110.45.10" <<<"$sample_gf")" == "US|MO|Kansas City|64106" ]] || { echo "FAIL: RFC 8805 Geofeed LPM"; exit 1; }
tie_cands="ipforai|1.0|US|Washington|Seattle|98101|47.6061|-122.333|America/Los_Angeles|华盛顿州|西雅图
ippure|1.0|US|Missouri|Kansas City|64106|39.0997|-94.5786|America/Chicago||"
tie_ptr=$(resolve_consensus_geo_tuple "US" "vm-mci-01.advinservers.com" "" "cn" <<<"$tie_cands")
[[ "$tie_ptr" == "密苏里州|堪萨斯城|64106|39.0997|-94.5786|America/Chicago" ]] || { echo "FAIL: PTR MCI tiebreak=$tie_ptr"; exit 1; }

# Verify Virtual Disk vs Physical HDD/SSD/NVMe classification (rotational=1 virtual SCSI must NOT be HDD!)
[[ "$(classify_disk_media_type "sda" "1" "QEMU HARDDISK" "/sys/devices/pci0000:00/0000:00:05.0/virtio2/host0/target0:0:0/0:0:0:0")" == "VirtIO-SCSI" ]] || { echo "FAIL: VirtIO-SCSI sda"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "QEMU HARDDISK" "/sys/devices/pci0000:00/0000:00:1f.2/ata1/host0")" == "vDisk" ]] || { echo "FAIL: QEMU ATA vDisk"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "VMware Virtual S" "/sys/devices/pci0000:00/0000:00:15.0/0000:03:00.0/host0")" == "vDisk" ]] || { echo "FAIL: VMware vDisk"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "Msft Virtual Disk" "/sys/devices/LNXSYSTM:00/vmbus/hv_storvsc")" == "vDisk" ]] || { echo "FAIL: Hyper-V vDisk"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "VBOX HARDDISK" "")" == "vDisk" ]] || { echo "FAIL: VBox vDisk"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "Google PersistentDisk" "")" == "vDisk" ]] || { echo "FAIL: GCP vDisk"; exit 1; }
[[ "$(classify_disk_media_type "vda" "1" "" "")" == "VirtIO" ]] || { echo "FAIL: vda VirtIO"; exit 1; }
[[ "$(classify_disk_media_type "sda" "1" "ST16000NM000J-2TW103" "/sys/devices/pci0000:00/ata1/host0")" == "HDD" ]] || { echo "FAIL: physical Seagate HDD"; exit 1; }
[[ "$(classify_disk_media_type "nvme0n1" "0" "SAMSUNG MZQL21T9HCJR" "")" == "NVMe" ]] || { echo "FAIL: physical NVMe"; exit 1; }

# Verify Adaptive Up-to-8GiB FIO Sizing & Double HDD / Stone-Disk Circuit Breaker
[[ "$(compute_adaptive_fio_size_mb 15728640 0 1800 4194304 1)" == "8192" ]] || { echo "FAIL: 15GiB free fast NVMe -> 8192MiB"; exit 1; }
[[ "$(compute_adaptive_fio_size_mb 9437184  0 1800 4194304 1)" == "4096" ]] || { echo "FAIL: 9GiB free fast NVMe -> 4096MiB"; exit 1; }
[[ "$(compute_adaptive_fio_size_mb 31457280 1 180  8388608 1)" == "512"  ]] || { echo "FAIL: physical HDD cap -> 512MiB"; exit 1; }
[[ "$(compute_adaptive_fio_size_mb 31457280 0 45   4194304 1)" == "256"  ]] || { echo "FAIL: hidden stone-disk mother -> 256MiB"; exit 1; }
[[ "$(compute_adaptive_fio_size_mb 31457280 0 220  4194304 1)" == "2048" ]] || { echo "FAIL: mid-speed SATA/cloud SSD -> 2048MiB"; exit 1; }
[[ "$(fmt_fio_size_mb 8192)" == "8.0GiB" && "$(fmt_fio_size_mb 512)" == "512MiB" ]] || { echo "FAIL: fmt_fio_size_mb"; exit 1; }

# Verify Google Search & Cloudflare WAF passive classifiers and quorum logic
TMP_WH=$(mktemp)
TMP_WB=$(mktemp)

# 1. Proxy CONNECT multi-block header stripping + SearchGuard enablejs 200 with <html lang="en-GB">
printf "HTTP/1.1 200 Connection established\r\nLocation: http://evil-proxy.local/sorry/\r\n\r\nHTTP/2 200 \r\nserver: gws\r\n\r\n" >"$TMP_WH"
printf "<!DOCTYPE html><html lang=\"en-GB\"><head><title>Google Search</title></head><body><meta content=\"0;url=/httpservice/retry/enablejs?sei=abc\" http-equiv=\"refresh\"></body></html>" >"$TMP_WB"
[[ "$(classify_google_web_response "200" "$TMP_WH" "$TMP_WB")" == "pass|GB|http_200" ]] || { echo "FAIL: Google enablejs en-GB"; exit 1; }

# 2. Normal 200 Google page whose JS bundle mentions indexOf("/sorry/index") must NOT false-positive as captcha
printf "HTTP/2 200 \r\nserver: gws\r\n\r\n" >"$TMP_WH"
printf "<html><head><title>Google</title><script>if(a.pathname.indexOf(\"/sorry/index\")>-1)reload();</script></head><body><div class=\"uU7dJb O3yKUb\">United States</div></body></html>" >"$TMP_WB"
[[ "$(classify_google_web_response "200" "$TMP_WH" "$TMP_WB")" == "pass|US|http_200" ]] || { echo "FAIL: Google JS /sorry/index false-positive guard"; exit 1; }

# 3. Google /sorry/ 302 redirect, 429 & captcha-form DOM
printf "HTTP/2 302 \r\nlocation: https://www.google.com/sorry/index?continue=https://www.google.com/search\r\n\r\n" >"$TMP_WH"
: >"$TMP_WB"
[[ "$(classify_google_web_response "302" "$TMP_WH" "$TMP_WB")" == "captcha||google_sorry" ]] || { echo "FAIL: Google 302 /sorry/"; exit 1; }
printf "HTTP/2 200 \r\nserver: gws\r\n\r\n" >"$TMP_WH"
printf "<html><body><form id=\"captcha-form\" action=\"index\"><div class=\"g-recaptcha\"></div></form></body></html>" >"$TMP_WB"
[[ "$(classify_google_web_response "200" "$TMP_WH" "$TMP_WB")" == "captcha||google_sorry" ]] || { echo "FAIL: Google captcha-form DOM"; exit 1; }

# 4. Google CN redirect, GDPR consent redirect & captive portal 200 guard
printf "HTTP/2 302 \r\nlocation: https://www.google.cn/\r\n\r\n" >"$TMP_WH"
: >"$TMP_WB"
[[ "$(classify_google_web_response "302" "$TMP_WH" "$TMP_WB")" == "cn|CN|google_cn" ]] || { echo "FAIL: Google CN redirect"; exit 1; }
printf "HTTP/2 302 \r\nlocation: https://consent.google.com/ml?continue=https://www.google.com/search&gl=DE\r\n\r\n" >"$TMP_WH"
: >"$TMP_WB"
[[ "$(classify_google_web_response "302" "$TMP_WH" "$TMP_WB")" == "consent|DE|consent_redirect" ]] || { echo "FAIL: Google consent redirect"; exit 1; }
printf "HTTP/1.1 200 OK\r\nServer: nginx\r\n\r\n" >"$TMP_WH"
printf "<html><body>Welcome to Hotel Wi-Fi Login Portal</body></html>" >"$TMP_WB"
[[ "$(classify_google_web_response "200" "$TMP_WH" "$TMP_WB")" == "bad||http_200" ]] || { echo "FAIL: Google captive portal 200 guard"; exit 1; }

# 5. Cloudflare WAF single-response classifier & 3-zone quorum aggregator
printf "HTTP/2 403 \r\nserver: cloudflare\r\ncf-mitigated: challenge\r\ncf-ray: 89abcdef-LHR\r\n\r\n" >"$TMP_WH"
printf "<html><head><title>Just a moment...</title></head></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "403" "$TMP_WH" "$TMP_WB")" == "challenge|LHR|cf_mitigated" ]] || { echo "FAIL: CF cf-mitigated challenge"; exit 1; }

printf "HTTP/2 403 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-NRT\r\n\r\n" >"$TMP_WH"
printf "<html><body>Error 1020 Access denied | Cloudflare Ray ID: 89abcdef</body></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "403" "$TMP_WH" "$TMP_WB")" == "block|NRT|cf_block_403" ]] || { echo "FAIL: CF Error 1020 block"; exit 1; }

printf "HTTP/2 403 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-ICN\r\n\r\n" >"$TMP_WH"
printf "error code: 1006" >"$TMP_WB"
[[ "$(classify_cf_waf_response "403" "$TMP_WH" "$TMP_WB")" == "block|ICN|cf_block_403" ]] || { echo "FAIL: CF plain error code: 1006 block"; exit 1; }

printf "HTTP/2 403 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-LAX\r\n\r\n" >"$TMP_WH"
printf "<html><head><title>Attention Required! | Cloudflare</title></head><body><h1>Sorry, you have been blocked</h1><script src=\"/cdn-cgi/challenge-platform/scripts/precursor/main.js\"></script></body></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "403" "$TMP_WH" "$TMP_WB")" == "block|LAX|cf_block_403" ]] || { echo "FAIL: CF Attention Required blocked HTML with precursor beacon"; exit 1; }

printf "HTTP/2 403 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-ORD\r\n\r\n" >"$TMP_WH"
printf "<html><head><title>Attention Required! | Cloudflare</title></head><body>Please complete the security check</body></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "403" "$TMP_WH" "$TMP_WB")" == "challenge|ORD|cf_challenge_403" ]] || { echo "FAIL: CF Attention Required interstitial without hard block"; exit 1; }

printf "HTTP/2 301 \r\nserver: cloudflare\r\nlocation: https://www.example.com/\r\ncf-ray: 89abcdef-SIN\r\n\r\n" >"$TMP_WH"
: >"$TMP_WB"
[[ "$(classify_cf_waf_response "301" "$TMP_WH" "$TMP_WB")" == "err|SIN|http_301" ]] || { echo "FAIL: CF unfollowed 301 edge redirect must abstain (err)"; exit 1; }

printf "HTTP/2 503 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-SIN\r\n\r\n" >"$TMP_WH"
printf "<html><body>503 Upstream Service Temporarily Unavailable</body></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "503" "$TMP_WH" "$TMP_WB")" == "err|SIN|http_503" ]] || { echo "FAIL: CF origin 503 must not be challenge"; exit 1; }

printf "HTTP/2 200 \r\nserver: cloudflare\r\ncf-ray: 89abcdef-HKG\r\n\r\n" >"$TMP_WH"
printf "<html><head><title>Online Courses | Udemy</title></head><body><script src=\"/cdn-cgi/challenge-platform/scripts/jsd/main.js\"></script><div class=\"cf-turnstile\"></div></body></html>" >"$TMP_WB"
[[ "$(classify_cf_waf_response "200" "$TMP_WH" "$TMP_WB")" == "pass|HKG|http_200" ]] || { echo "FAIL: CF 200 with jsd/precursor beacon must pass"; exit 1; }
rm -f "$TMP_WH" "$TMP_WB"

# Quorum must NEVER fake pass from cdn-cgi/trace when all WAF zones failed (IPv6 no-AAAA regression guard)
[[ "$(aggregate_cf_waf_quorum "GB" "LHR" "err||http_000" "err||http_000" "err||http_000")" == "bad|||http_000" ]] || { echo "FAIL: CF trace-only fake-pass guard"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "GB" "LHR" "pass|LHR|http_200" "pass|LHR|http_200" "challenge|LHR|cf_mitigated")" == "pass|GB||LHR" ]] || { echo "FAIL: CF 2/3 pass single-site JA3 guard"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "GB" "LHR" "pass|LHR|http_200" "challenge|LHR|cf_mitigated" "challenge|LHR|cf_mitigated")" == "captcha|GB||LHR" ]] || { echo "FAIL: CF 2/3 challenge quorum"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "KR" "ICN" "pass|ICN|http_200" "challenge|ICN|cf_mitigated" "block|ICN|cf_block_403")" == "captcha|KR||ICN" ]] || { echo "FAIL: CF mixed challenge+block quorum"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "KR" "ICN" "pass|ICN|http_200" "block|ICN|cf_block_403" "err||http_000")" == "captcha|KR||ICN" ]] || { echo "FAIL: CF 1-block 1-pass 1-err conservative captcha"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "GB" "LHR" "pass|LHR|http_200" "challenge|LHR|cf_mitigated" "err||http_503")" == "captcha|GB||LHR" ]] || { echo "FAIL: CF 1-1 tie conservative captcha"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "GB" "" "block|FRA|cf_block_403" "block|FRA|cf_block_403" "err||http_000")" == "no|GB||FRA" ]] || { echo "FAIL: CF block quorum + ray colo fallback"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "US" "DFW" "pass|DFW|http_200" "pass|DFW|http_200" "pass|DFW|http_200" "pass|DFW|http_200" "challenge|DFW|cf_mitigated")" == "pass|US||DFW" ]] || { echo "FAIL: CF 5-zone 1/5 single-site drift must pass"; exit 1; }
[[ "$(aggregate_cf_waf_quorum "US" "LAX" "challenge|LAX|cf_mitigated" "challenge|LAX|cf_mitigated" "pass|LAX|http_200" "pass|LAX|http_200" "pass|LAX|http_200")" == "captcha|US||LAX" ]] || { echo "FAIL: CF 5-zone >=2/5 challenge threshold"; exit 1; }
[[ "$UA_CHROME" == *"Chrome/159.0.0.0"* && "$SEC_CH_UA_FULL_VERSION" == "159.0.8154.117" && "$SEC_CH_UA_FULL_VERSION_LIST" == *"159.0.8154.117"* ]] || { echo "FAIL: Chrome 159 UA & full-version client-hint watermark"; exit 1; }

# 6. Narrow-terminal (40-col mobile SSH) spinner prefix truncation & non-wrapping guard
fit40=$(_fit_spinner_prefix "[网络评测]# 正在执行全球节点单线程测速 ..." 32)
fit40_w=$(display_width "$fit40")
((fit40_w <= 32)) || { echo "FAIL: _fit_spinner_prefix width=$fit40_w > 32 ($fit40)"; exit 1; }
if command -v python3 >/dev/null 2>&1; then
    python3 - "'"$SCRIPT_DIR/src/00_header.sh"'" <<'\''PY'\''
import os, pty, subprocess, sys
master, slave = pty.openpty()
rc = subprocess.call(
    ["timeout", "4", "bash", "-c", f"source {sys.argv[1]}; LANG_CODE=cn; init_lang; start_spinner T msg 15; (sleep 0.05) & wait; stop_spinner"],
    stdin=slave, stdout=slave, stderr=slave, close_fds=True
)
os.close(slave); os.close(master)
if rc != 0:
    raise SystemExit(f"FAIL: start_spinner + bare wait deadlocked (rc={rc})")
PY
fi

# 7. KVM virtual multi-socket L3 cache deduplication, hub RTT tier ordering, retransmit formatting & child-subnet native IP
[[ "$(normalize_vm_l3_cache "1 GiB (16 instances)" 0 16 1 "65536K")" == "64 MiB" ]] || { echo "FAIL: KVM 16-socket 9950X L3=$(normalize_vm_l3_cache "1 GiB (16 instances)" 0 16 1 "65536K")"; exit 1; }
[[ "$(normalize_vm_l3_cache "1024 MiB" 0 16 1 "65536K")" == "64 MiB" ]] || { echo "FAIL: KVM sysfs fallback L3"; exit 1; }
[[ "$(normalize_vm_l3_cache "64 MiB (2 instances)" 0 1 16 "32768K")" == "64 MiB" ]] || { echo "FAIL: 1-socket 2-CCD VM L3 must stay 64 MiB"; exit 1; }
[[ "$(normalize_vm_l3_cache "512 MiB (16 instances)" 1 2 64 "32768K")" == "512 MiB" ]] || { echo "FAIL: bare-metal 2-socket EPYC L3 must stay 512 MiB"; exit 1; }

hub_ord=$(printf "0|8.05|leaseweb-lon:5201:5210:10G\n1|1.30|as42831-lon:5300:5340:10G\n2||dead-lon:5201:5209:10G\n3|1.17|clouvider-lon:5200:5209:10G\n" | order_hub_endpoints_by_rtt)
[[ "$hub_ord" == "1.30|as42831-lon:5300:5340:10G;clouvider-lon:5200:5209:10G;leaseweb-lon:5201:5210:10G;dead-lon:5201:5209:10G" ]] || { echo "FAIL: order_hub_endpoints_by_rtt=$hub_ord"; exit 1; }

[[ "$(fmt_retr_num 62959)" == "63.0k" && "$(fmt_retr_num 281400)" == "281k" && "$(fmt_retr_num 1250000)" == "1.25M" && "$(fmt_retr_num 850)" == "850" ]] || { echo "FAIL: fmt_retr_num"; exit 1; }

[[ "$(resolve_is_native_ip "GB" "US" "GB" "ASSIGNED PA EXAMPLE-GB-SUB" "0")" == "1" ]] || { echo "FAIL: US LIR assigning GB RIPE subnet in GB must be native"; exit 1; }
[[ "$(resolve_is_native_ip "DE" "GB" "FR" "ASSIGNED PA" "0")" == "0" ]] || { echo "FAIL: child subnet country mismatch must be broadcast"; exit 1; }
[[ "$(resolve_is_native_ip "HK" "US" "" "ALLOCATED PA" "0")" == "0" ]] || { echo "FAIL: parent country mismatch without child subnet must be broadcast"; exit 1; }

# 8. Verify 4-slot UDP rotating pool candidate generator & <= 22-col label fit across all slots (CN & EN)
for _uslot in eu na_ec na_w ap_ea; do
    _ucands=$(build_udp_slot_candidates "$_uslot")
    [[ -n "$_ucands" ]] || { echo "FAIL: empty UDP slot $_uslot"; exit 1; }
    if [[ "$_uslot" == "ap_ea" ]]; then
        grep -q "^hkg|" <<<"$_ucands" && grep -q "^ist|" <<<"$_ucands" && grep -qE "^(ctu|ngb|cgo)\|" <<<"$_ucands" || {
            echo "FAIL: ap_ea slot missing HK/CN/TR candidates: $_ucands"; exit 1;
        }
    fi
    while IFS="|" read -r _ _ucn _uen _ueps; do
        [[ -z "$_ucn" ]] && continue
        _urate="${_ueps##*:}"
        _w_cn=$(display_width "${_ucn} ${_urate}")
        _w_en=$(display_width "${_uen} ${_urate}")
        ((_w_cn <= 22 && _w_en <= 22)) || { echo "FAIL: UDP label exceeds 22 cols: ${_ucn} ${_urate} ($_w_cn) / ${_uen} ${_urate} ($_w_en)"; exit 1; }
    done <<<"$_ucands"
done

# 9. Verify Meta AI real-browser GraphQL classifier & CN/crawler false-positive guards
_meta_rsc_ok='\''e5:{\"isAllowed\":true,\"blockReason\":null,\"tosRegion\":\"ROW\"}'\''
_meta_rsc_qid='\''\"preloads\":{\"{\\\"queryId\\\":\\\"d5ff0463f8b75bb1fef52160099fcd8c\\\",\\\"variables\\\":{}}\":{\"variables\":{},\"promise\":\"$@bf\",\"persist\":false}},\"serverParamsMap\":{\"EctoLoggedOutSettingsMenuQuery\":{}}'\''
_meta_gql_geo='\''{"errors":[{"message":"Unexpected error.","path":["viewer","tosRegion"],"extensions":{"code":"INTERNAL_SERVER_ERROR","cause":"geo_restricted"}}],"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":null}}}'\''
_meta_gql_uk='\''{"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":"UK"}}}'\''
_meta_gql_row='\''{"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":"ROW"}}}'\''
[[ "$(extract_meta_ai_settings_query_id "$_meta_rsc_qid")" == "d5ff0463f8b75bb1fef52160099fcd8c" ]] || { echo "FAIL: extract_meta_ai_settings_query_id"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native CN 200 "$_meta_gql_geo" 200 "$_meta_rsc_ok")" == "cn|CN||CN" ]] || { echo "FAIL: Meta AI CN geo_restricted must override Twitterbot isAllowed:true"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native RU 200 "$_meta_gql_geo" 200 "$_meta_rsc_ok")" == "no|RU||RU" ]] || { echo "FAIL: Meta AI RU geo_restricted"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native GB 200 "$_meta_gql_uk" 200 "$_meta_rsc_ok")" == "yes|GB|native|GB" ]] || { echo "FAIL: Meta AI UK allow"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native HK 200 "$_meta_gql_row" 200 "$_meta_rsc_ok")" == "yes|HK|native|HK" ]] || { echo "FAIL: Meta AI HK ROW allow"; exit 1; }
[[ "$(classify_meta_ai_probe 4 dns CN 200 "$_meta_gql_row" 200 "$_meta_rsc_ok")" == "yes||dns|" ]] || { echo "FAIL: Meta AI DNS-unlock over CN IG must not stamp CN"; exit 1; }
[[ "$(classify_meta_ai_probe 4 dns CN 200 "$_meta_gql_uk" 200 "$_meta_rsc_ok")" == "yes|GB|dns|GB" ]] || { echo "FAIL: Meta AI DNS-unlock UK over CN IG"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native CN 403 "" 200 "$_meta_rsc_ok")" == "cn|CN||CN" ]] || { echo "FAIL: Meta AI fallback must not let crawler SSR override CN"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native RU 403 "" 200 "$_meta_rsc_ok")" == "no|RU||RU" ]] || { echo "FAIL: Meta AI fallback must not let crawler SSR override RU"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native US 403 "" 200 "$_meta_rsc_ok")" == "yes|US|native|US" ]] || { echo "FAIL: Meta AI fallback US allow"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native US 429 "" 200 "$_meta_rsc_ok")" == "limited|US||US" ]] || { echo "FAIL: Meta AI GraphQL 429 limited"; exit 1; }
[[ "$(classify_meta_ai_probe 6 native "" 000 "" 000 "")" == "noipv6|||" ]] || { echo "FAIL: Meta AI IPv6 unreachable noipv6"; exit 1; }

# 10. Verify Amazon Prime Video classifier (DVWebNode/Fogg ATVServiceRestricted, CloudFront 503, WAF/CAPTCHA, territories)
TMP_PVH=$(mktemp)
TMP_PVB=$(mktemp)
printf "HTTP/2 200 \r\ncontent-type: text/html;charset=UTF-8\r\n\r\n" >"$TMP_PVH"
printf "<script>DVWebNode.pageType=\x27ATVHome\x27;</script><script id=\"dv-web-global-store-data\" type=\"application/json\">{\"RequestContext\":{\"recordTerritory\":\"GB\",\"currentTerritory\":\"GB\"}}</script>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "yes|GB|native|http_200" ]] || { echo "FAIL: Amazon PV GB storefront 200"; exit 1; }
[[ "$(classify_amazon_pv_response 4 dns 200 "https://www.primevideo.com/help?next=/servicerestricted" "$TMP_PVH" "$TMP_PVB")" == "yes|GB|dns|http_200" ]] || { echo "FAIL: Amazon PV query /servicerestricted false-positive guard"; exit 1; }
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/region/eu/ServiceRestricted?ref=atv" "$TMP_PVH" "$TMP_PVB")" == "no|GB||service_restricted" ]] || { echo "FAIL: Amazon PV /ServiceRestricted route must block despite currentTerritory"; exit 1; }

printf "<script>DVWebNode.pageType=\x27ATVServiceRestricted\x27;DVWebNode.subPageType=\x27ServiceRestricted\x27;</script><script type=\"application/json\">{\"route\":{\"name\":\"service-restricted-roadblock\"},\"RequestContext\":{\"path\":\"/hp/video/servicerestricted\",\"currentTerritory\":\"VN\"}}</script>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|VN||service_restricted" ]] || { echo "FAIL: Amazon PV inline ATVServiceRestricted VN"; exit 1; }

printf "<script>DVWebNode.pageType=\x27ATVServiceRestricted\x27;</script><script type=\"application/json\">{\"RequestContext\":{\"currentTerritory\":\"CN\"}}</script>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/servicerestricted" "$TMP_PVH" "$TMP_PVB")" == "cn|CN||service_restricted" ]] || { echo "FAIL: Amazon PV ATVServiceRestricted CN"; exit 1; }

printf "{\"isServiceRestricted\":true,\"currentTerritory\":\"RU\"}" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|RU||service_restricted" ]] || { echo "FAIL: Amazon PV legacy isServiceRestricted:true"; exit 1; }

printf "{\\\"isServiceRestricted\\\": false, \\\"currentTerritory\\\": \\\"uk\\\"}" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "yes|GB|native|http_200" ]] || { echo "FAIL: Amazon PV escaped currentTerritory UK->GB"; exit 1; }

printf "{\"RequestContext\":{\"currentTerritory\":\"RU\"}}" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|RU||restricted_territory" ]] || { echo "FAIL: Amazon PV suspended territory RU guard"; exit 1; }

printf "{\"RequestContext\":{\"currentTerritory\":\"CN\"}}" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "cn|CN||restricted_territory" ]] || { echo "FAIL: Amazon PV restricted territory CN guard"; exit 1; }

printf "HTTP/2 503 \r\nx-cache: Error from cloudfront\r\n\r\n" >"$TMP_PVH"
printf "<html><head><title>Website Temporarily Unavailable</title></head><body></body></html>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 503 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "bad|||http_503" ]] || { echo "FAIL: Amazon PV CloudFront 503 must be bad, not no"; exit 1; }

printf "HTTP/2 200 \r\n\r\n" >"$TMP_PVH"
printf "<html><body>To discuss automated access to Amazon data please contact api-services-support@amazon.com</body></html>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/errors/validateCaptcha" "$TMP_PVH" "$TMP_PVB")" == "captcha|||amazon_waf" ]] || { echo "FAIL: Amazon PV bot validateCaptcha"; exit 1; }

printf "HTTP/2 202 \r\nx-amzn-waf-action: challenge\r\n\r\n" >"$TMP_PVH"
printf "<html><script>window.gokuProps={};</script></html>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 202 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "captcha|||amazon_waf" ]] || { echo "FAIL: Amazon PV AWS WAF 202 challenge"; exit 1; }

printf "HTTP/2 403 \r\nx-amzn-waf-action: block\r\n\r\n" >"$TMP_PVH"
printf "Request blocked" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 403 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|||http_403" ]] || { echo "FAIL: Amazon PV AWS WAF 403 block"; exit 1; }

printf "HTTP/1.1 200 OK\r\n\r\n" >"$TMP_PVH"
printf "<html><body>Hotel Wi-Fi Login</body></html>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "http://portal.hotel.local/login" "$TMP_PVH" "$TMP_PVB")" == "bad|||offsite_redirect" ]] || { echo "FAIL: Amazon PV captive portal offsite guard"; exit 1; }
[[ "$(classify_amazon_pv_response 4 native 000 "" "$TMP_PVH" "$TMP_PVB")" == "bad|||http_000" ]] || { echo "FAIL: Amazon PV v4 000 network error"; exit 1; }
[[ "$(classify_amazon_pv_response 6 native 000 "" "$TMP_PVH" "$TMP_PVB")" == "noipv6|||http_000" ]] || { echo "FAIL: Amazon PV v6 000 noipv6"; exit 1; }
rm -f "$TMP_PVH" "$TMP_PVB"

cleanup_all
[[ ! -e "$WORK_ROOT" ]] || { echo "FAIL: cleanup_all left WORK_ROOT behind"; exit 1; }
'

echo "All 8 smoke & unit test suites passed!"
