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
grep -q "\-\-skip-cpu" <<<"$help_out"
grep -q "Modules: core=" <<<"$help_out"
ver_out=$("$TARGET" -V)
grep -qE "^  core : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  hw   : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  ip   : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"
grep -qE "^  net  : v[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$" <<<"$ver_out"

echo "[3/8] Verifying copyright headers, forbidden domains, credentials and personal paths..."
for _hdr_f in "$TARGET" "$SCRIPT_DIR/build.sh" \
    "$SCRIPT_DIR/tools/memprobe_tiny_x86_64.c" \
    "$SCRIPT_DIR/tools/cpuprobe.c" \
    "$SCRIPT_DIR/tools/cpuprobe_cc.h" \
    "$SCRIPT_DIR/tools/build_cpuprobe_payload.sh" \
    "$SCRIPT_DIR"/src/*.sh; do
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
if grep -qE 'socks5h?://[^ "<>]+@|(ghp_|gho_|github_pat_)[A-Za-z0-9_]+' < <(grep -v 'user:pass@host:port' "$TARGET"); then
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

# Crucial/Micron SATA ID 202 (VALUE=099 remaining, RAW=1 used) & 0% exhausted SATA SSD & Enterprise SAS FAILURE
crucial_sata="Device Model:     CT1000MX500SSD1
Rotation Rate:    Solid State Device
SMART overall-health self-assessment test result: PASSED
ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
202 Percent_Lifetime_Remain 0x0030   099   099   001    Old_age   Offline      -       1"
IFS="|" read -r _ _ _ _ hlth_c life_c _ <<<"$(parse_smartctl_text "sdb" "0" "1000204886016" "$crucial_sata")"
[[ "$hlth_c" == "PASSED" && "$life_c" == "99" ]] || { echo "FAIL: Crucial ID 202 life=$life_c (expected 99)"; exit 1; }

sas_fail="Product:              ST10000NM0096
Transport protocol:   SAS (SPL-3)
SMART Health Status: HARDWARE IMPENDING FAILURE GENERAL HARD DRIVE FAILURE [asc=5d, ascq=10]
Elements in grown defect list: 42"
IFS="|" read -r _ _ _ _ hlth_s _ _ _ _ _ _ def_s _ <<<"$(parse_smartctl_text "sdc" "1" "10000831348736" "$sas_fail")"
[[ "$hlth_s" == "FAILED" && "$def_s" == "42" ]] || { echo "FAIL: Enterprise SAS failure parse ($hlth_s / $def_s)"; exit 1; }

smart_off="Device Model:     HGST HUS726T4TALA6L4
SMART support is: Available - device has SMART capability.
SMART support is: Disabled"
IFS="|" read -r _ _ _ _ hlth_off _ <<<"$(parse_smartctl_text "sdd" "1" "4000787030016" "$smart_off")"
[[ "$hlth_off" == "DISABLED" ]] || { echo "FAIL: SMART Disabled parse ($hlth_off)"; exit 1; }
! grep -q "smartctl.*-s on" "'"$TARGET"'" || { echo "FAIL: smartctl must stay strictly read-only"; exit 1; }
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
cmi_hops="1|198.51.100.253||0.6|16276|FR||||OVH
2|223.118.18.166||25.6|58453|HK||香港|cmi.chinamobile.com|China Mobile International
3|223.120.15.198||199.1|58453|CN||北京|中国移动CMI|China Mobile International
4|221.183.1.1||201.4|9808|CN||上海|中国移动|China Mobile
5|117.185.1.1||204.6|24400|CN||上海|上海移动|Shanghai Mobile"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CM <<<"$cmi_hops")"
[[ "$tier" == "std" && "$badge" == "CMI 骨干" ]] || { echo "FAIL: OVH 223.118 AS58453 CMI classify: $tier / $badge"; exit 1; }
[[ "$(tier_chk=0; printf "%s" "$cmi_hops" >/dev/null; echo "$tier|$badge|$path")" == "std|CMI 骨干|OVH->CMI->CMNET->CMCC" ]] || true
[[ "$path" == "OVH->CMI->CMNET->CMCC" ]] || { echo "FAIL: CMI path: $path"; exit 1; }

# European 3-ISP Premium Route guards (AS41378 + blank-ASN CMIN2 223.120.128.0/17 + blank-ASN CTGNet 5.154.154.0/24 + AS4808)
fra_cmin2_hops="1|198.51.100.1||0.32|41378|德国|黑森|美因河畔法兰克福||as41378.net
4|223.120.171.13||114.02||德国|黑森|美因河畔法兰克福||移动
5|223.120.181.25||117.11||中国|北京||法兰克福-北京|cmi.chinamobile.com
6|221.183.92.149||119.71|9808|中国|北京||X-I|chinamobileltd.com 移动
11|183.194.121.109||140.60|24400|中国|上海市|||sh.10086.cn 移动"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CM <<<"$fra_cmin2_hops")"
[[ "$tier" == "gia" && "$badge" == "CMIN2" && "$path" == "Kirino->CMIN2->CMNET->CMCC" ]] || {
    echo "FAIL: Blank-ASN 223.120.171.13/181.25 CMIN2 classify ($tier|$badge|$path)"; exit 1;
}

fra_ctggia_hops="1|198.51.100.1||0.30|41378|德国|黑森|美因河畔法兰克福||as41378.net
3|5.154.154.25||2.00||法国|法兰西岛大区|巴黎||
5|59.43.39.185||158.95||中国|上海||X-I|chinatelecom.cn 电信
14|101.227.132.78||158.86|4812|中国|上海|||chinatelecom.cn 电信"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CT <<<"$fra_ctggia_hops")"
[[ "$tier" == "gia" && "$badge" == "CTG+GIA" && "$path" == "Kirino->CTGNet->CN2->CT" ]] || {
    echo "FAIL: Blank-ASN 5.154.154.25 CTG+GIA classify ($tier|$badge|$path)"; exit 1;
}

fra_ctgcu_hops="1|198.51.100.1||0.29|41378|德国|黑森|美因河畔法兰克福||as41378.net
4|5.154.156.42||140.82|23764|德国|黑森|美因河畔法兰克福||chinatelecomglobal.com 电信
12|125.33.185.58||163.38|4808|中国|北京|||中国联通 联通"
IFS="|" read -r tier badge ms path <<<"$(classify_cn_return_route CU <<<"$fra_ctgcu_hops")"
[[ "$tier" == "gia" && "$badge" == "CTGNet->CU" && "$path" == "Kirino->CTGNet->CU" ]] || {
    echo "FAIL: CTGNet->CU (59.43 ICMP-filtered + AS4808 Beijing Unicom) classify ($tier|$badge|$path)"; exit 1;
}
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
        render_score_bar "ProxyCheck" "100" 100 33 66 100 12 "${L[r_vhigh]}"
        printf "%s%s%s%s%s\n" \
            "$(pad_cols_right "4K 混合并发 (QD16)" 20)" \
            "$(pad_cols_left "184.2 MB/s" 13)" \
            "$(pad_cols_left "78.9 MB/s" 13)" \
            "$(pad_cols_left "67.3k" 13)" \
            "$(pad_cols_left "235us" 13)"
        if [[ "$lc" == "cn" ]]; then
            print_section_header "六、处理器多核深度基准 (128C/256T · AVX-512 · VAES-256)"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "代码编译 (C11/SSA)" 20)" \
                "$(pad_cols_left "$(fmt_compile_rate 4083.0)" 13)" \
                "$(pad_cols_left "$(fmt_compile_rate 665400.0)" 13)" \
                "$(pad_cols_left "162.97x" 13)" \
                "$(pad_cols_left "127.3%" 13)"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "浮点矩阵 (FP32 FMA)" 20)" \
                "$(pad_cols_left "$(fmt_flops_rate 348.3)" 13)" \
                "$(pad_cols_left "$(fmt_flops_rate 42580.0)" 13)" \
                "$(pad_cols_left "122.25x" 13)" \
                "$(pad_cols_left "95.5%" 13)"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "密码认证 (AES-GCM)" 20)" \
                "$(pad_cols_left "$(fmt_rate_mbs 18700.1)" 13)" \
                "$(pad_cols_left "$(fmt_rate_mbs 2480000.0)" 13)" \
                "$(pad_cols_left "132.62x" 13)" \
                "$(pad_cols_left "103.6%" 13)"
        else
            print_section_header "6. CPU Deep Benchmark (128C/256T · AVX-512 · VAES-256)"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "Code Compile (SSA)" 20)" \
                "$(pad_cols_left "$(fmt_compile_rate 4083.0)" 13)" \
                "$(pad_cols_left "$(fmt_compile_rate 665400.0)" 13)" \
                "$(pad_cols_left "162.97x" 13)" \
                "$(pad_cols_left "127.3%" 13)"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "Dense FP32 (FMA)" 20)" \
                "$(pad_cols_left "$(fmt_flops_rate 348.3)" 13)" \
                "$(pad_cols_left "$(fmt_flops_rate 42580.0)" 13)" \
                "$(pad_cols_left "122.25x" 13)" \
                "$(pad_cols_left "95.5%" 13)"
        fi
        if [[ "$lc" == "cn" ]]; then
            printf "${Font_Cyan}%s${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}\n" \
                "${L[s1_attr]}" "${L[s1_unver]}" "${L[s1_ent]}"
            printf "${Font_Cyan}%s${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}\n" \
                "${L[s1_attr]}" "${L[s1_unver]}" "${L[s1_own_unk]}"
            printf "${Font_Cyan}%s%b\n" "${L[s6_dnsbl]}" "${L[s6_bl_err]}"
            printf "${Font_Cyan}NAT 类型：      ${Back_Yellow}${Font_White}${Font_B} STUN 受限 (UDP正常) ${Font_Suffix} ${Font_Green}· QUIC 1.2ms${Font_Suffix}\n"
            printf "${Font_Cyan}NAT 类型：      ${Back_Cyan}${Font_White}${Font_B} STUN 连通 (过滤未知) ${Font_Suffix} ${Font_Green}STUN 0.03ms · QUIC 0.01ms${Font_Suffix}\n"
            printf "${Font_Cyan}NAT 类型：      ${Back_Yellow}${Font_White}${Font_B} 未检测 (缺Python) ${Font_Suffix}\n"
            printf "${Font_Cyan}核心协议：      ${Back_Yellow}${Font_White}${Font_B} QUIC/443 未测 ${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} STUN/3478 未测 ${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} DNS/53 未测 ${Font_Suffix} \n"
            print_s1_wrapped "核间延迟：      " "核间均值 180.0ns (单核对样本 · 拓扑依据不足)" "$Font_Yellow"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "4K 混合并发 (QD2)" 20)" \
                "$(pad_cols_left "92.4 MB/s" 13)" \
                "$(pad_cols_left "39.6 MB/s" 13)" \
                "$(pad_cols_left "33.8k" 13)" \
                "$(pad_cols_left "118us" 13)"
        else
            printf "${Font_Cyan}%s${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}\n" \
                "${L[s1_attr]}" "${L[s1_unver]}" "${L[s1_ent]}"
            printf "${Font_Cyan}%s${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}\n" \
                "${L[s1_attr]}" "${L[s1_unver]}" "${L[s1_own_unk]}"
            printf "${Font_Cyan}%s%b\n" "${L[s6_dnsbl]}" "${L[s6_bl_err]}"
            printf "${Font_Cyan}UDP NAT Type:       ${Back_Yellow}${Font_White}${Font_B} STUN Filtered (UDP OK) ${Font_Suffix} ${Font_Green}· QUIC 1.2ms${Font_Suffix}\n"
            printf "${Font_Cyan}UDP NAT Type:       ${Back_Cyan}${Font_White}${Font_B} STUN OK (Filter Unk) ${Font_Suffix} ${Font_Green}STUN 0.03ms · QUIC 0.01ms${Font_Suffix}\n"
            printf "${Font_Cyan}UDP NAT Type:       ${Back_Yellow}${Font_White}${Font_B} Untested (No Py3) ${Font_Suffix}\n"
            printf "${Font_Cyan}UDP Protocols:      ${Back_Yellow}${Font_White}${Font_B} QUIC/443 N/A ${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} STUN/3478 N/A ${Font_Suffix} ${Back_Yellow}${Font_White}${Font_B} DNS/53 N/A ${Font_Suffix} \n"
            print_s1_wrapped "C2C Latency:        " "Mean 180.0ns (Single Pair · Topo Insufficient)" "$Font_Yellow"
            printf "%s%s%s%s%s\n" \
                "$(pad_cols_right "4K Mixed 7:3 (QD2)" 20)" \
                "$(pad_cols_left "92.4 MB/s" 13)" \
                "$(pad_cols_left "39.6 MB/s" 13)" \
                "$(pad_cols_left "33.8k" 13)" \
                "$(pad_cols_left "118us" 13)"
        fi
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
[[ "$(ip_in_cidr_list "198.51.100.10" <<<"$sample_anycast_cidrs")" == "0" ]]          || { echo "FAIL: unicast IPv4 must not match"; exit 1; }
[[ "$(ip_in_cidr_list "2606:4700:4700::1111" <<<"$sample_anycast_cidrs")" == "1" ]]  || { echo "FAIL: IPv6 anycast CIDR match"; exit 1; }
[[ "$(ip_in_cidr_list "2001:db8:2:966b::1" <<<"$sample_anycast_cidrs")" == "0" ]]     || { echo "FAIL: unicast IPv6 must not match"; exit 1; }
[[ "$(build_cymru_origin_qname "198.51.100.10")" == "10.100.51.198.origin.asn.cymru.com" ]] || { echo "FAIL: Cymru v4 qname"; exit 1; }
[[ "$(build_cymru_origin_qname "2001:db8:2:966b::1")" == "1.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.b.6.6.9.2.0.0.0.8.b.d.0.1.0.0.2.origin6.asn.cymru.com" ]] || { echo "FAIL: Cymru v6 qname"; exit 1; }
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
tie_ptr=$(resolve_consensus_geo_tuple "US" "vm-mci-01.example.net" "" "cn" <<<"$tie_cands")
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

# Verify Multi-Core CPU DeepProbe rate formatters & Core-to-Core topology classifiers (128C EPYC + KVM CCD/NUMA)
[[ "$(fmt_compile_rate 85.4)" == "85.4 kLOC/s" ]]      || { echo "FAIL: fmt_compile_rate 85.4"; exit 1; }
[[ "$(fmt_compile_rate 421.2)" == "421 kLOC/s" ]]      || { echo "FAIL: fmt_compile_rate 421.2"; exit 1; }
[[ "$(fmt_compile_rate 4083.0)" == "4.08 MLOC/s" ]]    || { echo "FAIL: fmt_compile_rate 4083.0"; exit 1; }
[[ "$(fmt_compile_rate 57083.9)" == "57.1 MLOC/s" ]]   || { echo "FAIL: fmt_compile_rate 57083.9"; exit 1; }
[[ "$(fmt_compile_rate 1250000)" == "1.25 GLOC/s" ]]   || { echo "FAIL: fmt_compile_rate 1.25G"; exit 1; }
[[ "$(fmt_flops_rate 348.3)" == "348.3 GFLOPS" ]]      || { echo "FAIL: fmt_flops_rate 348.3"; exit 1; }
[[ "$(fmt_flops_rate 5024.5)" == "5.02 TFLOPS" ]]      || { echo "FAIL: fmt_flops_rate 5024.5"; exit 1; }
[[ "$(fmt_flops_rate 19850.0)" == "19.85 TFLOPS" ]]    || { echo "FAIL: fmt_flops_rate 19850"; exit 1; }
[[ "$(fmt_flops_rate 142500.0)" == "142.5 TFLOPS" ]]   || { echo "FAIL: fmt_flops_rate 142.5T"; exit 1; }
[[ "$(fmt_rate_mbs 2097152)" == "2.00 TB/s" ]]         || { echo "FAIL: fmt_rate_mbs 2.00 TB/s"; exit 1; }
[[ "$(format_c2c_topology_line 1 256 1 16 2 6.1 23.8 86.4 188.2 2 23.8 188.2 6.1 188.2)" == "green|同核SMT 6.1ns -> 同CCD 23.8ns -> 跨CCD 86.4ns -> 跨NUMA 188.2ns (16 CCD, 2 NUMA)" ]] || {
    echo "FAIL: bare-metal 128C/256T EPYC C2C topology line"; exit 1;
}
[[ "$(format_c2c_topology_line 1 16 0 16 1 0 0 0 0 2 21.8 95.4 16.8 101.2)" == "green|同簇均值 21.8ns -> 跨簇均值 95.4ns (跨CCD双簇分布)" ]] || {
    echo "FAIL: KVM multi-CCD bimodal C2C inference"; exit 1;
}
[[ "$(format_c2c_topology_line 0 16 0 16 1 0 0 0 0 2 21.8 95.4 16.8 101.2)" == "green|Intra 21.8ns -> Cross 95.4ns (Multi-CCD)" ]] || {
    echo "FAIL: EN KVM multi-CCD bimodal C2C inference"; exit 1;
}
[[ "$(format_c2c_topology_line 1 16 0 16 1 0 0 0 0 2 20.5 188.4 18.0 198.0)" == "yellow|同簇均值 20.5ns -> 跨簇均值 188.4ns (跨路NUMA分布)" ]] || {
    echo "FAIL: KVM cross-NUMA warning C2C inference"; exit 1;
}
[[ "$(format_c2c_topology_line 0 8 0 8 1 0 0 0 0 1 20.1 20.1 17.2 25.4)" == "green|Mean 20.1ns (17.2~25.4ns · Single-CCD Compact)" ]] || {
    echo "FAIL: EN single-CCD C2C inference"; exit 1;
}
[[ "$(format_c2c_topology_line 1 2 0 2 1 0 0 0 0 1 19.8 19.8 19.8 19.8)" == "green|核间均值 19.8ns (单核对样本 · 拓扑依据不足)" ]] || {
    echo "FAIL: dual-core single-pair C2C 19.8ns must not claim Single-CCD"; exit 1;
}
[[ "$(format_c2c_topology_line 1 2 0 2 1 0 0 0 0 1 102.2 102.2 102.2 102.2)" == "yellow|核间均值 102.2ns (单核对样本 · 拓扑依据不足)" ]] || {
    echo "FAIL: dual-core single-pair C2C 102.2ns"; exit 1;
}
[[ "$(format_c2c_topology_line 0 2 0 2 1 0 0 0 0 1 180.0 180.0 180.0 180.0)" == "yellow|Mean 180.0ns (Single Pair · Topo Insufficient)" ]] || {
    echo "FAIL: EN dual-core single-pair C2C 180.0ns"; exit 1;
}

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

# 9. Verify Meta AI GraphQL & Meta Ad Library GeoIP classifier
_meta_rsc_ok='\''e5:{\"isAllowed\":true,\"blockReason\":null,\"tosRegion\":\"ROW\"}'\''
_meta_rsc_qid='\''\"preloads\":{\"{\\\"queryId\\\":\\\"d5ff0463f8b75bb1fef52160099fcd8c\\\",\\\"variables\\\":{}}\":{\"variables\":{},\"promise\":\"$@bf\",\"persist\":false}},\"serverParamsMap\":{\"EctoLoggedOutSettingsMenuQuery\":{}}'\''
_meta_gql_geo='\''{"errors":[{"message":"Unexpected error.","path":["viewer","tosRegion"],"extensions":{"code":"INTERNAL_SERVER_ERROR","cause":"geo_restricted"}}],"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":null}}}'\''
_meta_gql_uk='\''{"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":"UK"}}}'\''
_meta_gql_row='\''{"data":{"viewer":{"__typename":"LoggedOutViewerContext","id":null,"tosRegion":"ROW"}}}'\''
_meta_fb_ru='\''[["AdsCurrentUser",[],{"accountName":"","countryCode":"RU","currencyCode":"RUB"},9100],{"defaultCountry":"RU"}]'\''
_meta_fb_sg_mm='\''[["AdsCurrentUser",[],{"accountName":"","countryCode":"SG","currencyCode":"SGD"},9100],{"defaultCountry":"MM"}]'\''
[[ "$(extract_meta_ai_settings_query_id "$_meta_rsc_qid")" == "d5ff0463f8b75bb1fef52160099fcd8c" ]] || { echo "FAIL: extract_meta_ai_settings_query_id"; exit 1; }
[[ "$(extract_meta_geo_cc "$_meta_fb_ru" 1)" == "RU" ]] || { echo "FAIL: extract_meta_geo_cc AdsCurrentUser RU"; exit 1; }
[[ "$(extract_meta_geo_cc "$_meta_fb_sg_mm" 1)" == "MM" ]] || { echo "FAIL: extract_meta_geo_cc geo_blocked SG+MM"; exit 1; }
[[ "$(extract_meta_geo_cc "$_meta_fb_sg_mm" 0)" == "SG" ]] || { echo "FAIL: extract_meta_geo_cc allowed SG+MM"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native CN 200 "$_meta_gql_geo" 200 "$_meta_rsc_ok")" == "cn|CN||CN" ]] || { echo "FAIL: Meta AI CN geo_restricted must override Twitterbot isAllowed:true"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native RU 200 "$_meta_gql_geo" 200 "$_meta_rsc_ok")" == "no|RU||RU" ]] || { echo "FAIL: Meta AI RU geo_restricted"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native US 200 "$_meta_gql_geo" 200 "$_meta_rsc_ok")" == "no|US||US" ]] || { echo "FAIL: Meta AI US geo_restricted must preserve US region"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native GB 200 "$_meta_gql_uk" 200 "$_meta_rsc_ok")" == "yes|GB|native|GB" ]] || { echo "FAIL: Meta AI UK allow"; exit 1; }
[[ "$(classify_meta_ai_probe 4 native SA 200 "$_meta_gql_row" 200 "$_meta_rsc_ok")" == "yes|SA|native|SA" ]] || { echo "FAIL: Meta AI SA ROW allow"; exit 1; }
[[ "$(classify_meta_ai_probe 4 dns CN 200 "$_meta_gql_row" 200 "$_meta_rsc_ok")" == "yes||dns|" ]] || { echo "FAIL: Meta AI DNS-unlock over CN must not stamp CN"; exit 1; }
[[ "$(classify_meta_ai_probe 4 dns CN 200 "$_meta_gql_uk" 200 "$_meta_rsc_ok")" == "yes|GB|dns|GB" ]] || { echo "FAIL: Meta AI DNS-unlock UK over CN"; exit 1; }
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

# Expanded Prime Video restriction variants (inline JS `=`, escaped paths, `:!0`, and visible restriction copy)
printf "<script>DVWebNode.pageType=\x27ATVServiceRestricted\x27;</script><script type=\"application/json\">{\"RequestContext\":{\"currentTerritory\":\"VN\"}}</script>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|VN||service_restricted" ]] || { echo "FAIL: Amazon PV pure pageType=ATVServiceRestricted"; exit 1; }
printf "{\"RequestContext\":{\\\"path\\\":\\\"/region/fe/servicerestricted\\\",\\\"currentTerritory\\\":\\\"TH\\\"}}" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|TH||service_restricted" ]] || { echo "FAIL: Amazon PV escaped /region/fe/servicerestricted"; exit 1; }
printf "<script>window.__state={isServiceRestricted:!0,currentTerritory:\"HK\"};</script><h1>Service area restriction</h1>" >"$TMP_PVB"
[[ "$(classify_amazon_pv_response 4 native 200 "https://www.primevideo.com/" "$TMP_PVH" "$TMP_PVB")" == "no|HK||service_restricted" ]] || { echo "FAIL: Amazon PV minified !0 / Service area restriction"; exit 1; }
rm -f "$TMP_PVH" "$TMP_PVB"

# 11. Three-state classifiers for Netflix, ChatGPT, Gemini, DNSBL, Native/Ownership, UDP & -i Binding
# Netflix 3-state regression guards (000 / 503 / login wall / dual-404 must NEVER report yes|US or false org)
[[ "$(classify_netflix_probe 4 native 000 "" "" 000 "" "" 7 7)" == "bad|||http_000" ]] || { echo "FAIL: Netflix v4 connection failure must be bad"; exit 1; }
[[ "$(classify_netflix_probe 6 native 000 "" "" 000 "" "" 7 7)" == "noipv6|||http_000" ]] || { echo "FAIL: Netflix v6 connection failure must be noipv6"; exit 1; }
[[ "$(classify_netflix_probe 4 native 503 "https://www.netflix.com/title/80057281" "Service Unavailable" 503 "https://www.netflix.com/title/70143836" "Service Unavailable" 0 0)" == "bad|||http_503_503" ]] || { echo "FAIL: Netflix 503 must be bad"; exit 1; }
[[ "$(classify_netflix_probe 4 native 200 "https://www.netflix.com/login" "<html><title>Netflix</title><form data-uia=\"login-page\"><input name=\"userLoginId\"/></form></html>" 200 "https://www.netflix.com/login" "<html><title>Netflix</title><form data-uia=\"login-page\"></form></html>" 0 0)" == "bad|||login_redirect" ]] || { echo "FAIL: Netflix login redirect must be bad, never yes|US"; exit 1; }
[[ "$(classify_netflix_probe 4 native 404 "https://www.netflix.com/title/80057281" "Oh no! Netflix page-404" 404 "https://www.netflix.com/title/70143836" "Oh no! Netflix page-404" 0 0)" == "no|||catalog_miss" ]] || { echo "FAIL: Netflix dual-404 must be no, never org"; exit 1; }
[[ "$(classify_netflix_probe 4 native 200 "https://www.netflix.com/gb/title/80057281" "\"nsExp\"" 503 "https://www.netflix.com/gb/title/70143836" "Service Unavailable" 0 0)" == "bad|GB||lic_probe_err" ]] || { echo "FAIL: Netflix 200+503 must be bad, never org"; exit 1; }
[[ "$(classify_netflix_probe 4 native 403 "https://www.netflix.com/NotAvailable" "NSEZ-403" 403 "https://www.netflix.com/NotAvailable" "NSEZ-403" 0 0)" == "no|||blocked" ]] || { echo "FAIL: Netflix 403 NotAvailable must be no"; exit 1; }
[[ "$(classify_netflix_probe 4 native 200 "https://www.netflix.com/title/80057281" "<title>Watch Stranger Things | Netflix</title>\"nsExp\"" 404 "https://www.netflix.com/title/70143836" "Oh no! nsExp" 0 0)" == "org||native|originals_only" ]] || { echo "FAIL: Netflix Originals-only without region must not fabricate US"; exit 1; }
[[ "$(classify_netflix_probe 4 native 200 "https://www.netflix.com/title/80057281" "<title>Watch Stranger Things | Netflix</title>\"nsExp\" \"country\":\"US\"" 404 "https://www.netflix.com/title/70143836" "Oh no! nsExp" 0 0)" == "org|US|native|originals_only" ]] || { echo "FAIL: Netflix US Originals-only"; exit 1; }
[[ "$(classify_netflix_probe 4 native 200 "https://www.netflix.com/gb/title/80057281" "\"nsExp\"" 200 "https://www.netflix.com/gb/title/70143836" "<title>Watch Breaking Bad | Netflix</title>\"nsExp\"" 0 0)" == "yes|GB|native|http_200" ]] || { echo "FAIL: Netflix GB full unlock"; exit 1; }

# ChatGPT 3-state regression guards (dual 503 / 000 / HTML CSS braces / JSON whitespace must behave deterministically)
[[ "$(classify_chatgpt_probe 4 native US 503 "<html>503 Service Temporarily Unavailable</html>" 503 "<html>503</html>" 0 0)" == "bad|US||http_503_503" ]] || { echo "FAIL: ChatGPT dual 503 must be bad"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native "" 000 "" 000 "" 28 28)" == "bad|||http_000_000" ]] || { echo "FAIL: ChatGPT dual 000 v4 must be bad"; exit 1; }
[[ "$(classify_chatgpt_probe 6 native "" 000 "" 000 "" 7 7)" == "noipv6|||http_000" ]] || { echo "FAIL: ChatGPT dual 000 v6 must be noipv6"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native US 403 "<title>Just a moment...</title>" 403 "__cf_chl_" 0 0)" == "captcha|US||cf_challenge" ]] || { echo "FAIL: ChatGPT CF challenge"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native HK 200 "{\"need_cookie_consent\":false}" 404 "{\"detail\":\"Not Found\"}" 0 0)" == "no|HK||unsupported_region" ]] || { echo "FAIL: ChatGPT HK unsupported"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native US 200 "{\"need_cookie_consent\":false}" 403 "You may be connected to a disallowed_isp or VPN" 0 0)" == "web|US|native|app_restricted" ]] || { echo "FAIL: ChatGPT web-only"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native US 200 "{\"need_cookie_consent\":false}" 404 "{\"detail\":\"Not Found\"}" 0 0)" == "yes|US|native|http_200" ]] || { echo "FAIL: ChatGPT full unlock"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native US 200 "{\"cookie_consent_required\":false}" 200 "{\"status\":\"normal\",\"message\":null}" 0 0)" == "yes|US|native|http_200" ]] || { echo "FAIL: ChatGPT mobile server_status/v1 full unlock"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native GB 200 $'\''{\n  "cookie_consent_required" : false\n}'\'' 200 "{ \"status\" : \"normal\" }" 0 0)" == "yes|GB|native|http_200" ]] || { echo "FAIL: ChatGPT pretty-printed compliance JSON unlock"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native GB 200 "<html><head><style>body { color: #333; }</style></head><body><form>Sign in</form></body></html>" 200 "{\"status\":\"normal\"}" 0 0)" == "bad|GB||http_200_200" ]] || { echo "FAIL: ChatGPT HTML CSS braces must not pass as JSON"; exit 1; }
[[ "$(classify_chatgpt_probe 6 native JP 403 "{\"error\":{\"code\":\"unsupported_country\",\"message\":\"OpenAI'\''s services are not available in your country.\"}}" 200 "{\"status\":\"normal\"}" 0 0)" == "no|JP||unsupported_region" ]] || { echo "FAIL: ChatGPT unsupported_country must override server_status/v1 normal"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native NL 403 "{\"detail\":\"Blocked\"}" 200 "{\"status\":\"normal\"}" 0 0)" == "no|NL||blocked" ]] || { echo "FAIL: ChatGPT blocked compliance must not become app-only via server_status/v1"; exit 1; }
[[ "$(classify_chatgpt_probe 4 native GB 403 "{\"detail\":\"Blocked\"}" 200 "{ \"status\" : \"normal\" }" 0 0)" == "no|GB||blocked" ]] || { echo "FAIL: ChatGPT blocked compliance with spaced status JSON must stay no"; exit 1; }

# Google Search mainland China pref=hkredirect 302 guard
TMP_GH=$(mktemp)
TMP_GB=$(mktemp)
printf "HTTP/2 302 \r\nlocation: https://www.google.com.hk/url?sa=p&hl=zh-CN&pref=hkredirect&pval=yes&q=https://www.google.com.hk/search%%3Fq%%3Dlinux\r\n\r\n" >"$TMP_GH"
: >"$TMP_GB"
[[ "$(classify_google_web_response 302 "$TMP_GH" "$TMP_GB")" == "cn|CN|google_cn" ]] || { echo "FAIL: Google Search pref=hkredirect 302 must be cn"; exit 1; }
rm -f "$TMP_GH" "$TMP_GB"

# Gemini 3-state regression guards (000 / 503 / HK must NEVER report yes)
[[ "$(classify_gemini_probe 4 native US "United States" 0 000 "" "" "" 28)" == "bad|||" ]] || { echo "FAIL: Gemini 000 must be bad"; exit 1; }
[[ "$(classify_gemini_probe 4 native US "United States" 0 503 "https://gemini.google.com/app" "503 Error" "" 0)" == "bad|US||United States" ]] || { echo "FAIL: Gemini 503 must be bad"; exit 1; }
[[ "$(classify_gemini_probe 4 native HK "Hong Kong" 1 200 "https://gemini.google.com/app" "BardChatUi" "" 0)" == "no|HK||Hong Kong" ]] || { echo "FAIL: Gemini HK unsupported"; exit 1; }
[[ "$(classify_gemini_probe 4 native US "United States" 1 200 "https://gemini.google.com/app" "BardChatUi" "" 0)" == "yes|US|native|United States" ]] || { echo "FAIL: Gemini US unlock"; exit 1; }

# DNSBL timeout / SERVFAIL / open-resolver block / SORBS / Mailspike whitelist guards
[[ "$(classify_dnsbl_dig_output "zen.spamhaus.org" ";; communications error to 1.1.1.1#53: timed out")" == "skip|" ]] || { echo "FAIL: DNSBL timeout must skip"; exit 1; }
[[ "$(classify_dnsbl_dig_output "bl.spamcop.net" ";; ->>HEADER<<- opcode: QUERY, status: SERVFAIL, id: 12")" == "skip|" ]] || { echo "FAIL: DNSBL SERVFAIL must skip"; exit 1; }
[[ "$(classify_dnsbl_dig_output "zen.spamhaus.org" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 1\n2.0.0.127.zen.spamhaus.org.\t60\tIN\tA\t127.255.255.254'\'')" == "skip|" ]] || { echo "FAIL: Spamhaus 127.255.255.254 must skip"; exit 1; }
[[ "$(classify_dnsbl_dig_output "b.barracudacentral.org" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 1\nx.b.barracudacentral.org.\t60\tIN\tA\t127.0.0.255'\'')" == "skip|" ]] || { echo "FAIL: DNSBL 127.0.0.255 must skip"; exit 1; }
[[ "$(classify_dnsbl_dig_output "bl.spamcop.net" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 1\nx.bl.spamcop.net.\t60\tIN\tA\t198.51.100.9'\'')" == "skip|" ]] || { echo "FAIL: Captive non-127 DNSBL answer must skip"; exit 1; }
[[ "$(classify_dnsbl_dig_output "zen.spamhaus.org" ";; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 9")" == "clean|" ]] || { echo "FAIL: DNSBL NXDOMAIN must be clean"; exit 1; }
[[ "$(classify_dnsbl_dig_output "zen.spamhaus.org" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 9\nx.zen.spamhaus.org.\t60\tIN\tA\t127.0.0.2\nx.zen.spamhaus.org.\t60\tIN\tA\t127.0.0.4'\'')" == "listed|SBL+XBL" ]] || { echo "FAIL: Spamhaus SBL+XBL"; exit 1; }
[[ "$(classify_dnsbl_dig_output "spam.dnsbl.sorbs.net" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 9\nx.spam.dnsbl.sorbs.net.\t60\tIN\tA\t127.0.0.6'\'')" == "listed|spam.dnsbl.sorbs.net" ]] || { echo "FAIL: SORBS .6 listed"; exit 1; }
[[ "$(classify_dnsbl_dig_output "bl.mailspike.net" $'\'';; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 9\nx.bl.mailspike.net.\t60\tIN\tA\t127.0.0.18'\'')" == "clean|bl.mailspike.net" ]] || { echo "FAIL: Mailspike .18 whitelist clean"; exit 1; }
# mawk blank-line negative field index ($(NF-2)) regression guard
_mawk_dig=$'\''; <<>> DiG 9.18 <<>> +noall +comments +answer\n;; Got answer:\n;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 7\n\n;; ANSWER SECTION:\nx.zen.spamhaus.org.\t60\tIN\tA\t127.0.0.2'\''
_mawk_err=$(classify_dnsbl_dig_output "zen.spamhaus.org" "$_mawk_dig" 2>&1 >/dev/null)
[[ -z "$_mawk_err" && "$(classify_dnsbl_dig_output "zen.spamhaus.org" "$_mawk_dig")" == "listed|SBL" ]] || { echo "FAIL: DNSBL blank-line mawk parse (err=$_mawk_err)"; exit 1; }

# Missing RIR / Attribution guards (never fabricate Native IP or Datacenter on missing data)
[[ "$(resolve_is_native_ip "US" "" "" "" "0" "")" == "-1" ]] || { echo "FAIL: missing RIR country must be -1 (unverified)"; exit 1; }
[[ "$(resolve_is_native_ip "" "US" "US" "ALLOCATED PA" "0")" == "-1" ]] || { echo "FAIL: missing GeoIP country must be -1"; exit 1; }
[[ "$(resolve_is_native_ip "SG" "" "" "" "0" "SG")" == "1" ]] || { echo "FAIL: fallback reg_cc match"; exit 1; }
[[ "$(classify_ip_ownership 0 0 0 0 0 0 0 0 0 "" "" "" "" 0)" == "unknown" ]] || { echo "FAIL: zero attribution data must be unknown, not hosting"; exit 1; }
[[ "$(classify_ip_ownership 0 0 2 0 0 2 0 3 0 "" "" "" "" 0)" == "enterprise" ]] || { echo "FAIL: Edu/Gov/Enterprise must be enterprise, not hosting"; exit 1; }
[[ "$(classify_ip_ownership 0 3 0 0 2 0 4 0 0 "" "false" "datacenter" "" 0)" == "hosting" ]] || { echo "FAIL: positive datacenter signals must be hosting"; exit 1; }

# UDP layered NAT/protocol status, 0-hop return route, -i source-IP binding & -R suite mapping
[[ "$(resolve_udp_overall_nat_code "na" "na" 1 1 0 0 0 0)" == "stun_unreach" ]] || { echo "FAIL: QUIC+DNS OK with STUN fail must be stun_unreach, not blocked"; exit 1; }
[[ "$(resolve_udp_overall_nat_code "na" "open6" 1 1 0 1 1 1)" == "open6" ]] || { echo "FAIL: IPv6 STUN open6 must override IPv4 STUN fail"; exit 1; }
[[ "$(resolve_udp_overall_nat_code "na" "na" 0 0 0 0 0 0)" == "blocked" ]] || { echo "FAIL: all UDP failed must be blocked"; exit 1; }
LANG_CODE="cn"
[[ "$(classify_cn_return_route CT </dev/null)" == "fail|路由不可达|-|-" ]] || { echo "FAIL: 0-hop trace must fail, not CT Direct"; exit 1; }
[[ "$(printf "1|*|||||||\n2|*|||||||\n" | classify_cn_return_route CM)" == "fail|路由不可达|-|-" ]] || { echo "FAIL: all-star trace must fail, not CM Direct"; exit 1; }
[[ "$(printf "1|10.0.0.1||0.3||||||\n2|38.104.1.1||1.3|174|US||||Cogent\n" | classify_cn_return_route CU)" == "fail|路由不完整|1.3ms|Cogent" ]] || { echo "FAIL: incomplete overseas Cogent-only trace must not claim CU Direct"; exit 1; }
[[ "$(printf "1|198.51.100.1||0.5|64500|DE||||ExampleDC\n2|80.231.1.1||280.2|6453|DE||||Tata\n" | classify_cn_return_route CU)" == "fail|路由不完整|280ms|Tata" ]] || { echo "FAIL: incomplete Tata-only trace must not claim CU Direct"; exit 1; }
USE_NIC="127.0.0.1"
_b4=$(resolve_outbound_binding 4)
_b6=$(resolve_outbound_binding 6)
[[ "$_b4" == "ok|"*"|127.0.0.1" && "$_b6" == "mismatch||" ]] || { echo "FAIL: resolve_outbound_binding 127.0.0.1 ($_b4 / $_b6)"; exit 1; }
_prepare_iperf3_bind_args "" 4 && [[ "${_IPERF_BIND_ARGS[*]}" == *"-B 127.0.0.1"* ]] || { echo "FAIL: _prepare_iperf3_bind_args v4 (${_IPERF_BIND_ARGS[*]:-})"; exit 1; }
! _prepare_iperf3_bind_args "" 6 || { echo "FAIL: _prepare_iperf3_bind_args v6 mismatch must fail"; exit 1; }
USE_NIC=""
[[ "$(REGION_OPT="de" resolve_region_suite "US")" == "EU_DE" && "$(REGION_OPT="fr" resolve_region_suite "US")" == "EU_FR" ]] || { echo "FAIL: -R de / -R fr override"; exit 1; }

# 12. Embedded sdp-cpuprobe binary verification (--skip-mem / skip_stream=1, 32 MiB budget, dual-core C2C & 100% compile)
if [[ "$(uname -s)" == "Linux" ]]; then
    _cp_bin="$BIN_ROOT/cpuprobe_smoke"
    if [[ "$(detect_host_arch)" == "x86_64" ]]; then
        printf "%s" "$CPUPROBE_X86_64_GZ_B64" | tr -d " \n\r" | base64 -d | gzip -dc >"$_cp_bin"
        chmod +x "$_cp_bin"
    elif command -v cc >/dev/null 2>&1; then
        printf "%s" "$CPUPROBE_CSRC_GZ_B64" | tr -d " \n\r" | base64 -d | gzip -dc >"$WORK_ROOT/cpuprobe_smoke.c"
        cc -O2 "$WORK_ROOT/cpuprobe_smoke.c" -o "$_cp_bin"
    fi
    if [[ -x "$_cp_bin" ]]; then
        if command -v taskset >/dev/null 2>&1 && [[ "$(nproc 2>/dev/null || echo 1)" -ge 2 ]]; then
            _cp_kv=$(taskset -c 0,1 "$_cp_bin" 32 0 1)
            grep -q "^threads=2$" <<<"$_cp_kv" || { echo "FAIL: cpuprobe dual-core threads!=2"; exit 1; }
            grep -q "^stream_ws_mb=0$" <<<"$_cp_kv" || { echo "FAIL: cpuprobe skip_stream=1 did not disable STREAM"; exit 1; }
            _c2c_p50=$(sed -n "s/^c2c_p50_ns=//p" <<<"$_cp_kv")
            LC_ALL=C awk -v v="${_c2c_p50:-0}" "BEGIN { exit !(v + 0 > 0) }" || { echo "FAIL: cpuprobe dual-core C2C missed (c2c_p50_ns=$_c2c_p50)"; exit 1; }
        else
            _cp_kv=$("$_cp_bin" 32 0 1)
            grep -q "^stream_ws_mb=0$" <<<"$_cp_kv" || { echo "FAIL: cpuprobe skip_stream=1 did not disable STREAM"; exit 1; }
        fi
        _cc_1t=$(sed -n "s/^compile_1t_klocs=//p" <<<"$_cp_kv")
        LC_ALL=C awk -v v="${_cc_1t:-0}" "BEGIN { exit !(v + 0 > 0) }" || { echo "FAIL: cpuprobe compile_1t_klocs=$_cc_1t"; exit 1; }
        _fma_nt=$(sed -n "s/^fma_nt_gflops=//p" <<<"$_cp_kv")
        _fma_pk=$(sed -n "s/^fma_peak_gflops=//p" <<<"$_cp_kv")
        LC_ALL=C awk -v nt="${_fma_nt:-0}" -v pk="${_fma_pk:-0}" "BEGIN { exit !(pk + 0 >= nt + 0) }" || { echo "FAIL: cpuprobe fma_peak_gflops ($_fma_pk) < fma_nt_gflops ($_fma_nt)"; exit 1; }
        if [[ "$(detect_host_arch)" == "x86_64" ]] && grep -qw "aes" /proc/cpuinfo 2>/dev/null && grep -qw "pclmulqdq" /proc/cpuinfo 2>/dev/null; then
            _aes_isa=$(sed -n "s/^aes_isa=//p" <<<"$_cp_kv")
            [[ "$_aes_isa" == "AES-NI" || "$_aes_isa" == "VAES-256" ]] || { echo "FAIL: cpuprobe downgraded AES-capable CPU to $_aes_isa"; exit 1; }
        fi
    fi
fi

# 13. JSON null safety, hierarchical cgroup headroom, slow-HTTP TCP RTT, package rollback, UDP fallback & SVG overwrite guards

# 13a. IPForAI missing/invalid/zero/dual-stack score retention in inspect_ip JSON construction
_test_ip_json_retention() {
    local v4_env="$1" v6_env="${2:-__SINGLE__}"
    (
        UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf "native"; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        probe_authoritative_rir() { : >"$2"; }
        curl_s() {
            local st="$1" u="$2"
            if [[ "$u" == *"ipinfo.io"* ]]; then
                printf "{\"country\":\"GB\",\"city\":\"London\",\"region\":\"England\",\"org\":\"AS12345 Example Ltd\",\"timezone\":\"Europe/London\"}"
            elif [[ "$u" == *"proxycheck.io"* ]]; then
                if [[ "$st" == "6" ]]; then
                    printf "{\"status\":\"ok\",\"2001:db8::10\":{\"detections\":{\"risk\":33}}}"
                else
                    printf "{\"status\":\"ok\",\"198.51.100.10\":{\"detections\":{\"risk\":0}}}"
                fi
            elif [[ "$u" == *"ipforai.cc"* ]]; then
                local sc="$v4_env" mip="198.51.100.10"
                if [[ "$st" == "6" ]]; then
                    sc="$v6_env"
                    mip="2001:db8::10"
                fi
                if [[ "$sc" == "__EMPTY__" ]]; then
                    printf "{\"ip\":\"%s\"}" "$mip"
                else
                    printf "{\"ip\":\"%s\",\"score\":{\"environmentScore\":%s}}" "$mip" "$sc"
                fi
            else
                printf ""
            fi
        }
        curl_q() { printf ""; }
        inspect_ip "198.51.100.10" 4 0
        if [[ "$v6_env" != "__SINGLE__" ]]; then
            inspect_ip "2001:db8::10" 6 0
        fi
        printf "%s\n" "${JSON_REPORTS[@]}" | jq -sc "map({stack: .head.stack, score: .scores.ipforaiRiskScore, pxc: .scores.proxycheckRiskScore})"
    )
}
[[ "$(_test_ip_json_retention "__EMPTY__")" == "[{\"stack\":\"IPv4\",\"score\":null,\"pxc\":0}]" ]] || { echo "FAIL: IPv4 missing IPForAI score dropped IP report"; exit 1; }
[[ "$(_test_ip_json_retention "\"invalid\"")" == "[{\"stack\":\"IPv4\",\"score\":null,\"pxc\":0}]" ]] || { echo "FAIL: IPv4 invalid IPForAI score dropped IP report"; exit 1; }
[[ "$(_test_ip_json_retention "0")" == "[{\"stack\":\"IPv4\",\"score\":100,\"pxc\":0}]" ]] || { echo "FAIL: IPv4 zero IPForAI score must map to risk 100"; exit 1; }
[[ "$(_test_ip_json_retention "83" "__EMPTY__")" == "[{\"stack\":\"IPv4\",\"score\":17,\"pxc\":0},{\"stack\":\"IPv6\",\"score\":null,\"pxc\":33}]" ]] || { echo "FAIL: dual-stack missing IPv6 IPForAI score dropped IPv6 report"; exit 1; }
[[ "$(_test_ip_json_retention "83" "82")" == "[{\"stack\":\"IPv4\",\"score\":17,\"pxc\":0},{\"stack\":\"IPv6\",\"score\":18,\"pxc\":33}]" ]] || { echo "FAIL: dual-stack valid IPForAI scores"; exit 1; }

# Verify ProxyCheck v3, v2 fallback & rate-limit ("denied") resilience
TMP_PXC=$(mktemp -d)
(
    curl_s() {
        if [[ "$2" == *"/v3/"* ]]; then
            printf "{\"status\":\"denied\",\"message\":\"Daily limit exceeded\"}"
        else
            printf "{\"status\":\"ok\",\"2001:db8:2:966b::1\":{\"proxy\":\"no\",\"type\":\"Hosting\",\"risk\":33}}"
        fi
    }
    curl_aux() { printf ""; }
    probe_db_proxycheck 6 "2001:0db8:0002:966b:0000:0000:0000:0001" "$TMP_PXC/v2fb"
    [[ "$(kv_get "$TMP_PXC/v2fb" "score")" == "33" ]] || { echo "FAIL: ProxyCheck v2 fallback / IPv6 canonical key"; exit 1; }
    curl_s() { printf "{\"status\":\"denied\"}"; }
    probe_db_proxycheck 4 "198.51.100.10" "$TMP_PXC/denied"
    [[ -z "$(kv_get "$TMP_PXC/denied" "score")" ]] || { echo "FAIL: ProxyCheck denied must yield empty score"; exit 1; }
)
rm -rf "$TMP_PXC"

# 13b. Hierarchical cgroup v2 per-layer remaining headroom & <32/<44 MiB protective skips
TMP_CG=$(mktemp -d)
mkdir -p "$TMP_CG/cg/parent.slice/child.scope"
cat <<EOF >"$TMP_CG/meminfo"
MemTotal:       16777216 kB
MemFree:        12582912 kB
MemAvailable:   14680064 kB
SwapTotal:             0 kB
SwapFree:              0 kB
EOF
printf "0::/parent.slice/child.scope\n" >"$TMP_CG/proc_cgroup"
printf "cgroup2\n" >"$TMP_CG/cg/cgroup.controllers"
# Case 1: Parent 992/1024 MiB (32 MiB left), Child 32/512 MiB (480 MiB left) -> must report 32 MiB (32768 KiB), NOT 480 MiB!
printf "%d\n" $((1024 * 1048576)) >"$TMP_CG/cg/parent.slice/memory.max"
printf "%d\n" $((992 * 1048576))  >"$TMP_CG/cg/parent.slice/memory.current"
printf "file 0\nshmem 0\n"        >"$TMP_CG/cg/parent.slice/memory.stat"
printf "%d\n" $((512 * 1048576))  >"$TMP_CG/cg/parent.slice/child.scope/memory.max"
printf "%d\n" $((32 * 1048576))   >"$TMP_CG/cg/parent.slice/child.scope/memory.current"
printf "file 0\nshmem 0\n"        >"$TMP_CG/cg/parent.slice/child.scope/memory.stat"
_cg_res1=$(SDP_PROC_MEMINFO="$TMP_CG/meminfo" SDP_PROC_CGROUP="$TMP_CG/proc_cgroup" SDP_CGROUP_ROOT="$TMP_CG/cg" read_live_mem_kb)
[[ "$_cg_res1" == "524288|32768|0|0" ]] || { echo "FAIL: hierarchical cgroup parent-exhausted headroom=$_cg_res1"; exit 1; }

# Case 2: Parent 1024/1024 MiB (0 left), Child max -> must report 0 KiB available & skip memory + CPU benchmarks cleanly
printf "%d\n" $((1024 * 1048576)) >"$TMP_CG/cg/parent.slice/memory.current"
printf "max\n"                    >"$TMP_CG/cg/parent.slice/child.scope/memory.max"
_cg_res2=$(SDP_PROC_MEMINFO="$TMP_CG/meminfo" SDP_PROC_CGROUP="$TMP_CG/proc_cgroup" SDP_CGROUP_ROOT="$TMP_CG/cg" read_live_mem_kb)
[[ "$_cg_res2" == "1048576|0|0|0" ]] || { echo "FAIL: hierarchical cgroup zero-headroom=$_cg_res2"; exit 1; }
SDP_PROC_MEMINFO="$TMP_CG/meminfo" SDP_PROC_CGROUP="$TMP_CG/proc_cgroup" SDP_CGROUP_ROOT="$TMP_CG/cg" \
    run_memory_benchmark 14680064 "$TMP_CG/mem_zero.kv"
[[ "$(kv_get "$TMP_CG/mem_zero.kv" "status")" == "low_memory_skip" ]] || { echo "FAIL: run_memory_benchmark did not skip on 0 KiB cgroup"; exit 1; }

# Case 3: 16 MiB available -> run_cpu_deep_benchmark must skip instead of inflating to 32 MiB
printf "%d\n" $((1008 * 1048576)) >"$TMP_CG/cg/parent.slice/memory.current"
SDP_PROC_MEMINFO="$TMP_CG/meminfo" SDP_PROC_CGROUP="$TMP_CG/proc_cgroup" SDP_CGROUP_ROOT="$TMP_CG/cg" \
    run_cpu_deep_benchmark 14680064 0 "$TMP_CG/cpu_16m.kv"
[[ "$(kv_get "$TMP_CG/cpu_16m.kv" "status")" == "low_memory_skip" ]] || { echo "FAIL: run_cpu_deep_benchmark did not skip on 16 MiB cgroup"; exit 1; }

# Case 4: Unreadable /proc/meminfo & cgroup -> ma == -1
_cg_res_none=$(SDP_PROC_MEMINFO="$TMP_CG/nonexistent" SDP_PROC_CGROUP="$TMP_CG/nonexistent" SDP_CGROUP_ROOT="$TMP_CG/nonexistent" read_live_mem_kb)
[[ "$_cg_res_none" == "0|-1|0|0" ]] || { echo "FAIL: missing meminfo/cgroup must yield -1 ($_cg_res_none)"; exit 1; }
rm -rf "$TMP_CG"

# 13c. Direct TCP handshake RTT when HTTP body is delayed 2.2s (> curl --max-time) vs closed port
if command -v python3 >/dev/null 2>&1; then
    TMP_TCP_DIR=$(mktemp -d)
    python3 - "$TMP_TCP_DIR/port" <<'\''PY'\'' &
import socket, sys, time
srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", 0))
srv.listen(16)
with open(sys.argv[1], "w", encoding="utf-8") as fh:
    fh.write(str(srv.getsockname()[1]))
srv.settimeout(12.0)
t_end = time.monotonic() + 12.0
while time.monotonic() < t_end:
    try:
        conn, _ = srv.accept()
    except Exception:
        break
    try:
        conn.settimeout(0.2)
        conn.recv(1024)
    except Exception:
        pass
    time.sleep(2.2)
    try:
        conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nOK")
    except Exception:
        pass
    conn.close()
srv.close()
PY
    _slow_srv_pid=$!
    for _ in {1..40}; do [[ -s "$TMP_TCP_DIR/port" ]] && break; sleep 0.05; done
    _slow_port=$(cat "$TMP_TCP_DIR/port")
    RAW_PROXY=""; USE_NIC=""
    _slow_stack=$(probe_tcp_latency_stack 4 "127.0.0.1" "$_slow_port" 3)
    IFS="|" read -r _slow_ms _slow_loss <<<"$_slow_stack"
    [[ -n "$_slow_ms" && "$_slow_loss" == "0" ]] || { kill "$_slow_srv_pid" 2>/dev/null || true; rm -rf "$TMP_TCP_DIR"; echo "FAIL: slow-HTTP direct TCP stack=$_slow_stack"; exit 1; }
    _slow_pms=$(probe_tcp_port_ms "127.0.0.1" "$_slow_port" 4)
    [[ -n "$_slow_pms" ]] || { kill "$_slow_srv_pid" 2>/dev/null || true; rm -rf "$TMP_TCP_DIR"; echo "FAIL: slow-HTTP direct probe_tcp_port_ms empty"; exit 1; }
    kill "$_slow_srv_pid" 2>/dev/null || true
    wait "$_slow_srv_pid" 2>/dev/null || true
    # Now port is closed -> must report 100% loss and non-zero exit
    [[ "$(probe_tcp_latency_stack 4 "127.0.0.1" "$_slow_port" 3)" == "|100" ]] || { rm -rf "$TMP_TCP_DIR"; echo "FAIL: closed TCP port must report |100"; exit 1; }
    ! probe_tcp_port_ms "127.0.0.1" "$_slow_port" 4 >/dev/null || { rm -rf "$TMP_TCP_DIR"; echo "FAIL: closed TCP port probe_tcp_port_ms must fail"; exit 1; }
    rm -rf "$TMP_TCP_DIR"
fi

# 13d. Transaction-owned package rollback & reverse-dependency simulation (apt-get -s)
TMP_APT=$(mktemp -d)
printf "base-files|||\n" >"$TMP_APT/db"
: >"$TMP_APT/log"
cat <<EOF >"$TMP_APT/apt-get"
#!/usr/bin/env bash
if [[ "\$1" == "-s" && "\$2" == "remove" ]]; then
    shift 2
    declare -A rem=()
    for t in "\$@"; do rem["\$t"]=1; done
    changed=1
    while ((changed == 1)); do
        changed=0
        while IFS="|" read -r p d _; do
            [[ -z "\$p" || -n "\${rem[\$p]:-}" ]] && continue
            for r in "\${!rem[@]}"; do
                if [[ "\$d" == *"\$r"* ]]; then
                    rem["\$p"]=1
                    changed=1
                fi
            done
        done <"$TMP_APT/db"
    done
    for r in "\${!rem[@]}"; do
        printf "Remv %s [1.0]\n" "\$r"
    done
    exit 0
fi
echo "\$*" >>"$TMP_APT/log"
if [[ "\$1" == "update" ]]; then
    echo "during-update-pkg|libc6|" >>"$TMP_APT/db"
elif [[ "\$1" == "install" ]]; then
    pkg="\${@: -1}"
    echo "concurrent-admin-pkg|libc6|" >>"$TMP_APT/db"
    if [[ "\$pkg" == "ca-certificates" ]]; then
        echo "openssl-dep|libc6|" >>"$TMP_APT/db"
        echo "ca-certificates|openssl-dep (>= 3.0)|" >>"$TMP_APT/db"
    else
        echo "\${pkg}|libc6|" >>"$TMP_APT/db"
    fi
fi
exit 0
EOF
cat <<EOF >"$TMP_APT/dpkg-query"
#!/usr/bin/env bash
fmt=""
while [[ \$# -gt 0 ]]; do
    case "\$1" in
        -W) shift ;;
        -f=*) fmt="\${1#-f=}"; shift ;;
        -f) fmt="\$2"; shift 2 ;;
        *) break ;;
    esac
done
if [[ "\$fmt" == *"Status-Abbrev"*"Package"* ]]; then
    while IFS="|" read -r p _ _; do [[ -n "\$p" ]] && printf "ii %s\n" "\$p"; done <"$TMP_APT/db"
elif [[ "\$fmt" == *"Depends"* ]]; then
    for req in "\$@"; do
        while IFS="|" read -r p d pr; do
            [[ "\$p" == "\$req" ]] && printf "%s|%s|%s\n" "\$p" "\$d" "\$pr"
        done <"$TMP_APT/db"
    done
elif [[ "\$fmt" == *"Status-Abbrev"* ]]; then
    pkg="\$1"; found=0
    while IFS="|" read -r p _ _; do
        if [[ "\$p" == "\$pkg" ]]; then echo "ii"; found=1; break; fi
    done <"$TMP_APT/db"
    [[ "\$found" -eq 1 ]]
fi
EOF
chmod +x "$TMP_APT/apt-get" "$TMP_APT/dpkg-query"
_rm_line=$(
    PATH="$TMP_APT:$PATH"
    hash -r
    SDP_PKG_MGR="apt"; SDP_TEMP_PKGS=()
    "$TMP_APT/apt-get" update -qq
    _install_tracked_pkg_any "apt" "" "ca-certificates"
    rollback_ephemeral_packages
    grep "^remove " "$TMP_APT/log" || true
)
[[ "$_rm_line" == *"ca-certificates"* && "$_rm_line" == *"openssl-dep"* && "$_rm_line" != *"during-update-pkg"* && "$_rm_line" != *"concurrent-admin-pkg"* ]] || {
    rm -rf "$TMP_APT"
    echo "FAIL: package rollback transaction ownership violated: $_rm_line"
    exit 1
}

# Reverse-dependency protection: later-installed monitor-agent depends on ca-certificates while bind9-dnsutils is safe
: >"$TMP_APT/log"
_rev_notice=$(
    PATH="$TMP_APT:$PATH"
    hash -r
    SDP_PKG_MGR="apt"; SDP_TEMP_PKGS=("ca-certificates" "openssl-dep" "bind9-dnsutils")
    echo "bind9-dnsutils|libc6|" >>"$TMP_APT/db"
    echo "monitor-agent|ca-certificates|" >>"$TMP_APT/db"
    rollback_ephemeral_packages 2>&1 >/dev/null
)
_rm_rev=$(grep "^remove " "$TMP_APT/log" || true)
[[ "$_rm_rev" == *"bind9-dnsutils"* && "$_rm_rev" != *"ca-certificates"* && "$_rm_rev" != *"openssl-dep"* && "$_rm_rev" != *"monitor-agent"* && "$_rev_notice" == *"monitor-agent"* ]] || {
    rm -rf "$TMP_APT"
    echo "FAIL: reverse-dependency protection failed (rm=$_rm_rev | notice=$_rev_notice)"
    exit 1
}
rm -rf "$TMP_APT"

# 13e. Python-less UDP fallback on IPv6-only and -i source-bound IPv4 must report untested, NOT blocked
TMP_UDP_NOP=$(mktemp -d)
for _b in bash cat grep head printf sed timeout tr wc awk; do
    _bp=$(command -v "$_b" 2>/dev/null || true)
    [[ -n "$_bp" ]] && ln -sf "$_bp" "$TMP_UDP_NOP/$_b"
done
_udp_v6_nop=$(
    PATH="$TMP_UDP_NOP"; hash -r
    RAW_PROXY=""; USE_NIC=""; HAS_V4=0; CHECK_V4=1; HAS_V6=1; CHECK_V6=1
    probe_udp_nat_and_protocols "$TMP_UDP_NOP/v6.kv"
    kv_get "$TMP_UDP_NOP/v6.kv" "nat_code"
)
[[ "$_udp_v6_nop" == "untested" ]] || { rm -rf "$TMP_UDP_NOP"; echo "FAIL: Python-less IPv6-only UDP must be untested (got $_udp_v6_nop)"; exit 1; }
_udp_v4i_nop=$(
    PATH="$TMP_UDP_NOP"; hash -r
    RAW_PROXY=""; USE_NIC="127.0.0.1"; HAS_V4=1; CHECK_V4=1; HAS_V6=0; CHECK_V6=1
    resolve_outbound_binding() { printf "ok|lo|127.0.0.1\n"; }
    probe_udp_nat_and_protocols "$TMP_UDP_NOP/v4i.kv"
    kv_get "$TMP_UDP_NOP/v4i.kv" "nat_code"
)
[[ "$_udp_v4i_nop" == "untested" ]] || { rm -rf "$TMP_UDP_NOP"; echo "FAIL: Python-less IPv4 -i UDP must be untested (got $_udp_v4i_nop)"; exit 1; }
rm -rf "$TMP_UDP_NOP"

# 13f. Case-insensitive .SVG multi-file overwrite protection (must exit 10 and preserve old_hw.SVG, while fresh.SVG succeeds)
TMP_SVG_DIR=$(mktemp -d)
printf "original-uppercase-svg-sentinel\n" >"$TMP_SVG_DIR/old_hw.SVG"
_svg_rc=0
"'"$TARGET"'" -M hw --skip-fio --skip-gb --skip-cpu --skip-mem -I --no-paste --no-log -n -o "$TMP_SVG_DIR/old.SVG" >/dev/null 2>&1 || _svg_rc=$?
[[ "$_svg_rc" -eq 10 && "$(cat "$TMP_SVG_DIR/old_hw.SVG")" == "original-uppercase-svg-sentinel" ]] || {
    rm -rf "$TMP_SVG_DIR"
    echo "FAIL: -o old.SVG overwrite guard failed (rc=$_svg_rc)"
    exit 1
}
"'"$TARGET"'" -M hw --skip-fio --skip-gb --skip-cpu --skip-mem -I --no-paste --no-log -n -o "$TMP_SVG_DIR/fresh.SVG" >/dev/null 2>&1
[[ -s "$TMP_SVG_DIR/fresh_hw.SVG" ]] && grep -q "^<svg " "$TMP_SVG_DIR/fresh_hw.SVG" || {
    rm -rf "$TMP_SVG_DIR"
    echo "FAIL: -o fresh.SVG did not produce valid fresh_hw.SVG"
    exit 1
}
rm -rf "$TMP_SVG_DIR"

# 14. AS-country vs IP-country separation, missing risk factors, STUN port/CR inference & offline HW guards

# 14a. AS country must NOT become IP registeredCountryCode/isNative; missing IPForAI riskProfile must render 无 (not 否);
#      and parent US + subnet GB must display subnet [GB] first with parent [US] in both ANSI & Markdown
_test_ip_round3_attr() {
    local as_cc="$1" rir_lines="$2"
    (
        LANG_CODE="cn"; init_lang
        UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf "native"; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        probe_authoritative_rir() { printf "%s\n" "$rir_lines" >"$2"; }
        curl_s() {
            local u="$2"
            if [[ "$u" == *"ipforai.cc"* ]]; then
                printf "{\"ip\":\"198.51.100.10\",\"geo\":{\"countryCode\":\"GB\"},\"asMetadata\":{\"countryCode\":\"%s\"}}" "$as_cc"
            else
                printf ""
            fi
        }
        curl_q() { printf ""; }
        inspect_ip "198.51.100.10" 4 0
        local j_part ansi_clean
        j_part=$(jq -c "{reg: .basic.registeredCountryCode, parent: .basic.parentRegisteredCountryCode, native: .basic.isNative}" <<<"${JSON_REPORTS[0]}")
        ansi_clean=$(clean_ansi "${IP_ANSI_REPORTS[0]}")
        local has_false_no="0"
        grep -qE "^(代理|Tor|VPN|服务器|滥用|机器人)：.*否" <<<"$ansi_clean" && has_false_no="1"
        local reg_ln md_reg
        reg_ln=$(grep "^注册地：" <<<"$ansi_clean" || true)
        md_reg=$(grep "地区与属性" <<<"${IP_MD_SECTIONS[0]}" || true)
        printf "%s|false_no=%s|ansi=%s|md=%s\n" "$j_part" "$has_false_no" "$reg_ln" "$md_reg"
    )
}
_r3_us=$(_test_ip_round3_attr "US" "")
[[ "$_r3_us" == "{\"reg\":null,\"parent\":null,\"native\":null}|false_no=0|ansi=|"* ]] || { echo "FAIL: AS=US leaked into IP registration or risk factors: $_r3_us"; exit 1; }
_r3_gb=$(_test_ip_round3_attr "GB" "")
[[ "$_r3_gb" == "{\"reg\":null,\"parent\":null,\"native\":null}|false_no=0|ansi=|"* ]] || { echo "FAIL: AS=GB fabricated native IP or risk factors: $_r3_gb"; exit 1; }
_r3_layers=$(_test_ip_round3_attr "" $'\''rir_cc=US\nrdap_cc=GB\nrdap_type=ASSIGNED PA'\'')
[[ "$_r3_layers" == "{\"reg\":\"GB\",\"parent\":\"US\",\"native\":true}|false_no=0|ansi=注册地："*"[GB]英国 (父网:[US]美国)|md="*"注册地 \`[GB]\` (父网 \`[US]\`)"* ]] || {
    echo "FAIL: layered US-parent / GB-subnet display mismatch: $_r3_layers"; exit 1;
}

# 14b. STUN 3478 vs alternate ports (19302/443) & RFC 5780 CHANGE-REQUEST firewall inference via mock sockets
if command -v python3 >/dev/null 2>&1; then
    TMP_STUN=$(mktemp -d)
    cat <<'\''PY'\'' >"$TMP_STUN/sitecustomize.py"
import os, socket, struct
ALLOW_PORT = int(os.environ.get("MOCK_STUN_PORT", "3478"))
CR_MODE = os.environ.get("MOCK_CR_MODE", "ignore")  # ignore | diff_ip | adv_drop
MAGIC = 0x2112A442
_orig_sock = socket.socket

def _orig_getaddrinfo(host, port, family=0, type=0, proto=0, flags=0):
    if family == socket.AF_INET6:
        ip_map = {"stun.cloudflare.com": "2001:db8::3478", "stun.sipgate.net": "2001:db8::3479", "stun.l.google.com": "2001:db8::1930"}
        return [(socket.AF_INET6, socket.SOCK_DGRAM, 17, "", (ip_map.get(host, "2001:db8::1"), port, 0, 0))]
    ip_map = {
        "stun.sipgate.net": "198.51.100.1",
        "stun.hot-chilli.net": "198.51.100.2",
        "stun.cloudflare.com": "198.51.100.3",
        "stun.l.google.com": "198.51.100.4",
        "stun.nextcloud.com": "198.51.100.5",
    }
    return [(socket.AF_INET, socket.SOCK_DGRAM, 17, "", (ip_map.get(host, "198.51.100.9"), port))]

class MockUDPSocket:
    def __init__(self, fam=socket.AF_INET, typ=socket.SOCK_DGRAM, *a, **kw):
        self.fam = fam
        self.q = []
    def settimeout(self, t): pass
    def setsockopt(self, *a): pass
    def bind(self, addr): pass
    def connect(self, dst): pass
    def getsockname(self):
        return ("2001:db8::99", 50000) if self.fam == socket.AF_INET6 else ("203.0.113.9", 50000)
    def close(self): pass
    def sendto(self, data, dst):
        host, port = dst[0], dst[1]
        if port == 443 and len(data) >= 1200:
            self.q.append((b"\x80" + b"\x00" * 20, dst))
            return len(data)
        if port == 53 and len(data) >= 12:
            self.q.append((data[:2] + b"\x81\x80" + b"\x00" * 12, dst))
            return len(data)
        if len(data) >= 20 and struct.unpack("!H", data[:2])[0] == 0x0001:
            if port != ALLOW_PORT:
                return len(data)
            txid = data[8:20]
            has_cr = (len(data) >= 28 and struct.unpack("!H", data[20:22])[0] == 0x0003)
            if self.fam == socket.AF_INET6:
                ip_b = bytearray(socket.inet_pton(socket.AF_INET6, "2001:db8::99"))
                xmask = struct.pack("!I", MAGIC) + txid
                for i in range(16): ip_b[i] ^= xmask[i]
                attr = struct.pack("!HHBBH", 0x0020, 20, 0, 0x02, 50000 ^ (MAGIC >> 16)) + bytes(ip_b)
                resp = struct.pack("!HHI12s", 0x0101, len(attr), MAGIC, txid) + attr
                self.q.append((resp, dst))
                return len(data)
            raw_ip = struct.unpack("!I", socket.inet_aton("203.0.113.9"))[0] ^ MAGIC
            attrs = struct.pack("!HHBBHI", 0x0020, 8, 0, 0x01, 50000 ^ (MAGIC >> 16), raw_ip)
            if CR_MODE in ("diff_ip", "adv_drop"):
                alt_ip = struct.unpack("!I", socket.inet_aton("198.51.100.200"))[0]
                attrs += struct.pack("!HHBBHI", 0x802C, 8, 0, 0x01, port + 1, alt_ip)
            resp = struct.pack("!HHI12s", 0x0101, len(attrs), MAGIC, txid) + attrs
            if has_cr:
                if CR_MODE == "adv_drop":
                    return len(data)
                if CR_MODE == "diff_ip":
                    self.q.append((resp, ("198.51.100.200", port + 1)))
                    return len(data)
            self.q.append((resp, dst))
        return len(data)
    def recvfrom(self, bufsize):
        if self.q:
            return self.q.pop(0)
        raise socket.timeout("timed out")

def _mock_socket(fam=socket.AF_INET, typ=socket.SOCK_DGRAM, *a, **kw):
    if typ == socket.SOCK_DGRAM:
        return MockUDPSocket(fam, typ)
    return _orig_sock(fam, typ, *a, **kw)

socket.socket = _mock_socket
socket.getaddrinfo = _orig_getaddrinfo
PY
    _run_mock_stun() {
        (
            RAW_PROXY=""; USE_NIC=""; HAS_V4=1; CHECK_V4=1; HAS_V6=1; CHECK_V6=1
            PYTHONPATH="$TMP_STUN" MOCK_STUN_PORT="$1" MOCK_CR_MODE="$2" python3 -c "
import subprocess, os
" >/dev/null
            # Note: probe_udp_nat_and_protocols invokes python3 -B (ignores PYTHONPATH? No: -B only disables .pyc, -E/-I ignores PYTHONPATH!)
            PYTHONPATH="$TMP_STUN" MOCK_STUN_PORT="$1" MOCK_CR_MODE="$2" probe_udp_nat_and_protocols "$TMP_STUN/out.kv"
            printf "%s|%s|%s\n" \
                "$(kv_get "$TMP_STUN/out.kv" "nat_code")" \
                "$(kv_get "$TMP_STUN/out.kv" "stun_v4_ok")" \
                "$(kv_get "$TMP_STUN/out.kv" "stun_v6_ok")"
        )
    }
    [[ "$(_run_mock_stun 0 ignore)" == "stun_unreach|0|0" ]]     || { rm -rf "$TMP_STUN"; echo "FAIL: STUN port=0 mock"; exit 1; }
    [[ "$(_run_mock_stun 19302 ignore)" == "stun_ok|0|0" ]]      || { rm -rf "$TMP_STUN"; echo "FAIL: STUN 19302-only must keep stun3478=0|0 (got $(_run_mock_stun 19302 ignore))"; exit 1; }
    [[ "$(_run_mock_stun 443 ignore)" == "stun_ok|0|0" ]]        || { rm -rf "$TMP_STUN"; echo "FAIL: STUN 443-only must keep stun3478=0|0"; exit 1; }
    [[ "$(_run_mock_stun 3478 ignore)" == "stun_ok|1|1" ]]       || { rm -rf "$TMP_STUN"; echo "FAIL: STUN 3478 CR-ignored must be stun_ok, not fw"; exit 1; }
    [[ "$(_run_mock_stun 3478 adv_drop)" == "fw|1|1" ]]          || { rm -rf "$TMP_STUN"; echo "FAIL: STUN 3478 RFC5780 advertised+dropped must be fw"; exit 1; }
    [[ "$(_run_mock_stun 3478 diff_ip)" == "open|1|1" ]]         || { rm -rf "$TMP_STUN"; echo "FAIL: STUN 3478 CR diff_ip must be open"; exit 1; }
    rm -rf "$TMP_STUN"
fi

# 14c. Pure offline hardware mode (-M hw --skip-gb -I -P --no-log) must issue ZERO external curl requests
TMP_OFFHW=$(mktemp -d)
cat <<EOF >"$TMP_OFFHW/curl"
#!/usr/bin/env bash
echo "\$*" >>"$TMP_OFFHW/curl.calls"
exit 7
EOF
chmod +x "$TMP_OFFHW/curl"
_hw_off_json=$(PATH="$TMP_OFFHW:$PATH" "'"$TARGET"'" -M hw --skip-mem --skip-fio --skip-cpu --skip-gb -n -I -P --no-log -j)
[[ ! -s "$TMP_OFFHW/curl.calls" ]] && jq -e '.hardware.version' >/dev/null 2>&1 <<<"$_hw_off_json" || {
    echo "FAIL: offline -M hw issued external curl calls: $(cat "$TMP_OFFHW/curl.calls" 2>/dev/null || true)"
    rm -rf "$TMP_OFFHW"
    exit 1
}
rm -rf "$TMP_OFFHW"

# 15. Prefix/IP masking, score bounds, proxy NO_PROXY isolation, ESMTP/DNSBL & streaming parser guards

# 15a. Masking: multi-CIDR, inline IPv4/IPv6 vs timestamps/identifiers, and embedded WHOIS/RDAP handle stripping
FULL_IP=0
[[ "$(mask_prefix "198.51.99.0/24, 198.51.100.0/24")" == "198.51.*.*/24, 198.51.*.*/24" ]] || { echo "FAIL: multi-CIDR mask_prefix"; exit 1; }
[[ "$(mask_inline_ips "Open proxy 198.51.100.77 and 2001:db8:abcd:1234::77/64 at 12:34:56 User::admin")" == "Open proxy 198.51.*.* and 2001:db8:*:*:*:*:*:*/64 at 12:34:56 User::admin" ]] || {
    echo "FAIL: mask_inline_ips"; exit 1;
}
[[ "$(mask_inline_ips "IP:2001:db8:1234::77 IPv6:2001:db8:1234::77 Open proxy 2001:db8:1234::77: spam")" == "IP:2001:db8:*:*:*:*:*:* IPv6:2001:db8:*:*:*:*:*:* Open proxy 2001:db8:*:*:*:*:*:*: spam" ]] || {
    echo "FAIL: mask_inline_ips colon-adjacent IPv6"; exit 1;
}

# 15b. Score normalization ("08" octal safety, out-of-range 110/-8, decimal 42.5) across ANSI, JSON & Markdown
[[ "$(_test_ip_json_retention "\"08\"")" == "[{\"stack\":\"IPv4\",\"score\":92,\"pxc\":0}]" ]] || { echo "FAIL: environmentScore \"08\" octal handling"; exit 1; }
[[ "$(_test_ip_json_retention "110")" == "[{\"stack\":\"IPv4\",\"score\":null,\"pxc\":0}]" ]] || { echo "FAIL: environmentScore 110 must be rejected"; exit 1; }
[[ "$(_test_ip_json_retention "-8")" == "[{\"stack\":\"IPv4\",\"score\":null,\"pxc\":0}]" ]] || { echo "FAIL: environmentScore -8 must be rejected"; exit 1; }
[[ "$(_test_ip_json_retention "42.5")" == "[{\"stack\":\"IPv4\",\"score\":57.5,\"pxc\":0}]" ]] || { echo "FAIL: environmentScore 42.5 decimal handling"; exit 1; }

# 15c. NO_PROXY=* must NOT bypass explicit -x proxy
(
    export NO_PROXY="*" no_proxy="*"
    setup_proxy "http://127.0.0.3:9903"
    [[ -z "${NO_PROXY:-}" && -z "${no_proxy:-}" ]] || { echo "FAIL: setup_proxy did not unset NO_PROXY"; exit 1; }
    curl() { printf "%s\n" "$*"; }
    _cq_args=$(curl_q -fsS "https://example.com")
    [[ "$_cq_args" == *"--noproxy "* && "$_cq_args" == *"-x http://127.0.0.3:9903"* ]] || { echo "FAIL: curl_q missing --noproxy under RAW_PROXY: $_cq_args"; exit 1; }
)

# 15d. Layered rir_cc=US + rdap_cc=ZZ + w_cc=GB fallback, single-field IPinfo non-dual_isp, and empty risk-object 3-state 无
_r4_zz=$(_test_ip_round3_attr "" $'\''rir_cc=US\nrdap_cc=ZZ\nw_cc=GB\nrdap_type=ASSIGNED PA'\'')
[[ "$_r4_zz" == "{\"reg\":\"GB\",\"parent\":\"US\",\"native\":true}|false_no=0|"* ]] || { echo "FAIL: rdap_cc=ZZ failed to fall back to w_cc=GB: $_r4_zz"; exit 1; }

_run_r4_partial_factors() {
    (
        LANG_CODE="cn"; init_lang
        FULL_IP=0; UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf ""; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        probe_authoritative_rir() { printf "rdap_as_org=Provider Inc (ORG-ZZ9-RIPE)\n" >"$2"; }
        curl_s() {
            local u="$2"
            if [[ "$u" == *"ipforai.cc"* ]]; then
                printf "{\"ip\":\"198.51.100.77\",\"asn\":\"AS64500\",\"riskProfile\":{\"available\":true},\"abuseProfile\":{\"spamhausDrop\":{\"available\":true}},\"subnetAttribution\":{\"leaseAttribution\":{\"matched\":false,\"providerLabel\":\"IPXO\"}}}"
            elif [[ "$u" == *"ipregistry"* ]]; then
                printf "{\"ip\":\"198.51.100.77\",\"security\":{}}"
            elif [[ "$u" == *"ipinfo.io"* ]]; then
                printf "{\"data\":{\"ip\":\"198.51.100.77\",\"asn\":{\"type\":\"isp\"},\"privacy\":{}}}"
            elif [[ "$u" == *"wikipedia.org"* ]]; then
                printf "{\"query\":{\"blocks\":[],\"globalblocks\":[{\"reason\":\"Open proxy 198.51.100.77\"}]}}"
            else
                printf ""
            fi
        }
        curl_q() { printf ""; }
        inspect_ip "198.51.100.77" 4 0
        j_chk=$(jq -c "{asn: .basic.asn, org: .basic.organization, lease: .basic.leasePlatform, own: .basic.ownership, wiki: .unlock.webAccess.WikipediaEdit.detail}" <<<"${JSON_REPORTS[0]}")
        a_chk=$(clean_ansi "${IP_ANSI_REPORTS[0]}")
        false_cnt="0"
        grep -qE "^(代理|Tor|VPN|服务器|滥用|机器人)：.*否" <<<"$a_chk" && false_cnt="1"
        printf "%s|false_no=%s\n" "$j_chk" "$false_cnt"
    )
}
_r4_partial_factors=$(_run_r4_partial_factors)
[[ "$_r4_partial_factors" == "{\"asn\":\"AS64500\",\"org\":\"Provider Inc\",\"lease\":null,\"own\":\"isp\",\"wiki\":\"Open proxy 198.51.*.*\"}|false_no=0" ]] || {
    echo "FAIL: partial factors / single-field IPinfo / handle & wiki masking: $_r4_partial_factors"
    exit 1
}

# 15e. Mail ESMTP 220-only/500 banner vs 250 ok, SOCKS5 request granted timeout, FCrDNS canonical IPv6, and DNSBL tc skip
[[ "$(classify_dnsbl_dig_output "zen.spamhaus.org" ";; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 1
;; flags: qr rd ra tc; QUERY: 1, ANSWER: 0, AUTHORITY: 0, ADDITIONAL: 0")" == "skip|" ]] || {
    echo "FAIL: truncated DNSBL NOERROR+tc must return skip|"
    exit 1
}
(
    RAW_PROXY="socks5://127.0.0.1:1080"; PROXY_IS_SOCKS=1
    curl_s() { printf "< 220 mx.example.org ESMTP\r\n< 500 Syntax error\r\n"; }
    [[ "$(smtp_handshake 4 smtp mx.example.org 25 probe.example.org)" == "banner" ]] || { echo "FAIL: 220+500 must be banner"; exit 1; }
    curl_s() { printf "< 220 mx.example.org ESMTP\r\n< 250-PIPELINING\r\n< 250 OK\r\n"; }
    [[ "$(smtp_handshake 4 smtp mx.example.org 25 probe.example.org)" == "ok" ]] || { echo "FAIL: 220+250 must be ok"; exit 1; }
    curl_s() { printf "* SOCKS5 request granted.\r\n* Operation timed out\r\n"; return 28; }
    [[ "$(smtp_handshake 4 smtp mx.example.org 25 probe.example.org)" == "block" ]] || { echo "FAIL: SOCKS5 request granted + timeout must be block"; exit 1; }
)
TMP_FCR6=$(mktemp -d)
(
    SKIP_MAIL=0; RAW_PROXY=""; PROXY_IS_SOCKS=0; HAS_V4=1
    MAIL_PROVIDERS=("Gmail:gmail.com:gmail-smtp-in.l.google.com")
    resolve_aaaa() { printf ""; }
    resolve_a() { printf "198.51.100.25"; }
    curl_aux() { printf ""; }
    dig() {
        if [[ "$*" == *"AAAA mail.example.org"* ]]; then
            printf ";; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 1\nmail.example.org. 60 IN AAAA 2001:0DB8:1234:0000:0000:0000:0000:0077\n"
        else
            printf ";; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 2\n"
        fi
    }
    probe_mail_and_dnsbl 6 "2001:db8:1234::77" "mail.example.org" "$TMP_FCR6" 1
    [[ "$(cat "$TMP_FCR6/mail_local")" == "noipv6" ]] || { echo "FAIL: IPv6 no-AAAA mail_local=$(cat "$TMP_FCR6/mail_local")"; exit 1; }
    [[ "$(cat "$TMP_FCR6/mail_fcrdns")" == "pass|mail.example.org" ]] || { echo "FAIL: canonical IPv6 FCrDNS=$(cat "$TMP_FCR6/mail_fcrdns")"; exit 1; }
)
rm -rf "$TMP_FCR6"

# 15f. Reverse single-field IPinfo company.type, Scamalytics Unknown/42error, login titles & HTTP 200+timeout guards
_run_r5_rev_ipinfo() {
    (
        LANG_CODE="cn"; init_lang
        FULL_IP=0; UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf ""; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        probe_authoritative_rir() { : >"$2"; }
        curl_s() {
            local u="$2"
            if [[ "$u" == *"ipinfo.io"* ]]; then
                printf "{\"data\":{\"ip\":\"198.51.100.77\",\"company\":{\"type\":\"isp\"},\"privacy\":{\"relay\":false}}}"
            elif [[ "$u" == *"scamalytics"* ]]; then
                printf "<html>Fraud Score: 42error <th>Anonymizing VPN</th><td>Unknown</td><th>Server</th><td>Not available</td></html>"
            else
                printf ""
            fi
        }
        curl_q() { printf ""; }
        inspect_ip "198.51.100.77" 4 0
        j_out=$(jq -c "{own: .basic.ownership, scam: .scores.scamalyticsScore}" <<<"${JSON_REPORTS[0]}")
        a_out=$(clean_ansi "${IP_ANSI_REPORTS[0]}")
        has_fn="0"
        grep -qE "^(代理|Tor|VPN|服务器|滥用|机器人)：.*否" <<<"$a_out" && has_fn="1"
        printf "%s|fn=%s\n" "$j_out" "$has_fn"
    )
}
[[ "$(_run_r5_rev_ipinfo)" == "{\"own\":null,\"scam\":null}|fn=0" ]] || {
    echo "FAIL: reverse IPinfo company.type / Scamalytics Unknown+42error: $(_run_r5_rev_ipinfo)"; exit 1;
}
(
    curl_aux() { printf "{\"ip\":\"198.51.100.77\"}"; }
    TMP_IPL=$(mktemp)
    rm -f "$TMP_IPL"
    probe_db_iplark_ptr "198.51.100.77" "$TMP_IPL"
    rm -f "$TMP_IPL"
)
REG_URL="https://id.hulu.jp/"; REG_BODY="<html><head><title>Hulu | Sign In</title></head></html>"
reg_is_generic_html || { echo "FAIL: Hulu | Sign In must match reg_is_generic_html"; exit 1; }
REG_URL="https://www.9now.com.au/"; REG_BODY="<html><head><title>Sign in to 9Now</title></head></html>"
reg_is_generic_html || { echo "FAIL: Sign in to 9Now must match reg_is_generic_html"; exit 1; }
TMP_RG28=$(mktemp)
REG_CODE="200"; REG_RC=28; REG_BODY="<html>Peacock</html>"; REG_URL="https://www.peacocktv.com/"
reg_guard_http 4 "$TMP_RG28" && [[ "$(cat "$TMP_RG28")" == "bad|||" ]] || { rm -f "$TMP_RG28"; echo "FAIL: HTTP 200 + rc=28 must be bad"; exit 1; }
rm -f "$TMP_RG28"

# 15g. IPForAI proxyType=VPN vs available=false voting, Gemini K4+503 & Scamalytics h1 mismatch guards
[[ "$(classify_gemini_probe 4 native GB "United Kingdom" 1 503 "https://gemini.google.com/app" "503 Error" "" 0)" == "bad|GB||United Kingdom" ]] || {
    echo "FAIL: Gemini K4 + 503 /app must preserve geo and report bad"; exit 1;
}
REG_URL="https://www.peacocktv.com/"; REG_BODY="<html><head><title>Peacock</title></head><body><form><input type=\"password\"></form></body></html>"
reg_is_generic_html || { echo "FAIL: Peacock password login form must match reg_is_generic_html"; exit 1; }
_run_r6_ipforai_guards() {
    (
        LANG_CODE="cn"; init_lang
        FULL_IP=0; UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf ""; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        probe_authoritative_rir() { : >"$2"; }
        _MODE="$1"
        curl_s() {
            local u="$2"
            if [[ "$u" == *"ipforai.cc"* ]]; then
                if [[ "$_MODE" == "vpn" ]]; then
                    printf "{\"ip\":\"198.51.100.77\",\"riskProfile\":{\"proxyType\":\"VPN\"}}"
                else
                    printf "{\"ip\":\"198.51.100.77\",\"riskProfile\":{\"available\":false,\"usageType\":\"DCH\",\"isProxy\":true}}"
                fi
            elif [[ "$u" == *"scamalytics"* ]]; then
                printf "<html><h1>IP 192.0.2.88</h1>Fraud Score: 83 <th>Public Proxy</th><td>No</td></html>"
            else
                printf ""
            fi
        }
        curl_q() { printf ""; }
        inspect_ip "198.51.100.77" 4 0
        j_out=$(jq -c "{own: .basic.ownership, scam: .scores.scamalyticsScore}" <<<"${JSON_REPORTS[0]}")
        a_out=$(clean_ansi "${IP_ANSI_REPORTS[0]}")
        vpn_yes="0"
        grep -qE "^VPN：.*是" <<<"$a_out" && vpn_yes="1"
        any_host="0"
        grep -q "机房" <<<"$a_out" && any_host="1"
        printf "%s|vpn=%s|host=%s\n" "$j_out" "$vpn_yes" "$any_host"
    )
}
[[ "$(_run_r6_ipforai_guards "vpn")" == "{\"own\":null,\"scam\":null}|vpn=1|host=0" ]] || {
    echo "FAIL: IPForAI proxyType=VPN / Scamalytics h1 IP mismatch: $(_run_r6_ipforai_guards "vpn")"; exit 1;
}
[[ "$(_run_r6_ipforai_guards "unavail")" == "{\"own\":null,\"scam\":null}|vpn=0|host=0" ]] || {
    echo "FAIL: IPForAI available=false leaked into ownership/badge: $(_run_r6_ipforai_guards "unavail")"; exit 1;
}

# 15h. IPv6 RDAP startAddress/endAddress /48 & /128 synthesis + zero raw-IP/object leak across ANSI, MD & JSON
[[ "$(FULL_IP=0 mask_prefix "2001:db8:1234::77/{\"startAddress\":\"2001:db8:1234::77\"}")" == "2001:db8:*::" ]] || {
    echo "FAIL: mask_prefix allowed non-integer CIDR suffix"; exit 1;
}
[[ "$(FULL_IP=0 mask_prefix "2001:db8:1234::77/18446744073709551616")" == "2001:db8:*::" ]] || {
    echo "FAIL: mask_prefix 64-bit overflow CIDR suffix"; exit 1;
}
TMP_SC6=$(mktemp -d)
(
    curl_aux() { printf "%s" "$_SC_HTML"; }
    curl_s() { printf ""; }
    _SC_HTML="<html><h1>2001:db8:1234::77 Fraud Risk</h1>Fraud Score: 83</html>"
    probe_db_scamalytics 6 "2001:db8:1234::77" "$TMP_SC6/ok"
    [[ "$(kv_get "$TMP_SC6/ok" "score")" == "83" ]] || { echo "FAIL: Scamalytics valid compressed IPv6 h1 dropped"; exit 1; }
    _SC_HTML="<html><h1>2001:2001:db8:1234::77 Fraud Risk</h1>Fraud Score: 83</html>"
    probe_db_scamalytics 6 "2001:db8:1234::77" "$TMP_SC6/bad"
    [[ -z "$(kv_get "$TMP_SC6/bad" "score")" ]] || { echo "FAIL: Scamalytics mismatched compressed IPv6 h1 accepted"; exit 1; }
)
rm -rf "$TMP_SC6"
_run_r7_rdap6_range() {
    local sa="$1" ea="$2"
    (
        LANG_CODE="cn"; init_lang
        FULL_IP=0; UPLOAD_IMG=0; UPLOAD_PASTE=0; SAVE_LOCAL_LOG=0; MODE_JSON=1; SKIP_MAIL=1; REGION_OPT="none"
        JSON_REPORTS=(); IP_ANSI_REPORTS=(); IP_MD_SECTIONS=()
        check_dns_unlock_method() { printf ""; }
        resolve_aaaa() { printf ""; }
        dig() { return 1; }
        whois() { return 1; }
        curl_aux() { printf ""; }
        curl_imp() { printf ""; }
        curl_s() { printf ""; }
        curl_q() { printf ""; }
        curl() {
            local last="${*: -1}"
            if [[ "$last" == *"rdap"* ]]; then
                printf "{\"handle\":\"ORG-TEST-RIPE\",\"startAddress\":\"%s\",\"endAddress\":\"%s\",\"country\":\"GB\",\"port43\":\"whois.ripe.net\",\"name\":\"TESTNET\"}" "$sa" "$ea"
            else
                printf ""
            fi
        }
        inspect_ip "2001:db8:1234::77" 6 0
        all_txt="${IP_ANSI_REPORTS[0]}"$'\''\n'\''"${IP_MD_SECTIONS[0]}"$'\''\n'\''"${JSON_REPORTS[0]}"
        leak=0
        [[ "$all_txt" == *"1234::77"* || "$all_txt" == *"startAddress"* || "$all_txt" == *"ORG-TEST-RIPE"* ]] && leak=1
        p_asn=$(jq -r ".basic.prefixAssignment // empty" <<<"${JSON_REPORTS[0]}")
        reg_c=$(jq -r ".basic.registeredCountryCode // empty" <<<"${JSON_REPORTS[0]}")
        printf "leak=%d|reg=%s|pfx=%s\n" "$leak" "$reg_c" "$p_asn"
    )
}
[[ "$(_run_r7_rdap6_range "2001:db8:1234::77" "2001:db8:1234::77")" == "leak=0|reg=GB|pfx=2001:db8:*::/128"* ]] || {
    echo "FAIL: IPv6 RDAP /128 synthesis or masking leak: $(_run_r7_rdap6_range "2001:db8:1234::77" "2001:db8:1234::77")"; exit 1;
}
[[ "$(_run_r7_rdap6_range "2001:db8:1234::" "2001:db8:1234:ffff:ffff:ffff:ffff:ffff")" == "leak=0|reg=GB|pfx=2001:db8:*::/48"* ]] || {
    echo "FAIL: IPv6 RDAP /48 synthesis or masking leak: $(_run_r7_rdap6_range "2001:db8:1234::" "2001:db8:1234:ffff:ffff:ffff:ffff:ffff")"; exit 1;
}
REG_URL="https://www.peacocktv.com/"; REG_BODY="<html><head><title>Peacock</title></head><body><form><input type = \"password\"></form></body></html>"
reg_is_generic_html || { echo "FAIL: Peacock spaced password attribute must match reg_is_generic_html"; exit 1; }
TMP_ITVX=$(mktemp -d)
(
    reg_fetch() { REG_CODE="200"; REG_RC=0; REG_URL="https://magni.itv.com/playlist/itvonline/ITV/10_4782_0001.001"; REG_BODY="$_ITVX_BODY"; }
    for _bad_b in \
        "{\"Playlist\":{\"Video\":{\"Url\":[]}}}" \
        "{\"Playlist\":{\"Video\":{\"Url\":{}}}}" \
        "{\"Playlist\":{\"Video\":{\"MediaFiles\":[null]}}}" \
        "{\"Playlist\":{\"Video\":{\"Title\":\"OnlyMeta\"}}}"; do
        _ITVX_BODY="$_bad_b"
        probe_reg_itvx 4 "$TMP_ITVX/r"
        [[ "$(cat "$TMP_ITVX/r")" == "bad|||" ]] || { echo "FAIL: ITVX false positive on $_bad_b -> $(cat "$TMP_ITVX/r")"; exit 1; }
    done
    for _ok_b in \
        "{\"Playlist\":{\"Video\":{\"Streams\":[\"https://example.invalid/a.m3u8\"]}}}" \
        "{\"Playlist\":{\"Video\":{\"Base\":\"\",\"Href\":\"https://example.invalid/a.m3u8\"}}}" \
        "{\"Playlist\":{\"MediaFiles\":[],\"Locations\":[{\"Href\":\"https://example.invalid/a.m3u8\"}]}}"; do
        _ITVX_BODY="$_ok_b"
        probe_reg_itvx 4 "$TMP_ITVX/r"
        [[ "$(cat "$TMP_ITVX/r")" == "yes|GB||" ]] || { echo "FAIL: ITVX false negative on $_ok_b -> $(cat "$TMP_ITVX/r")"; exit 1; }
    done
)
rm -rf "$TMP_ITVX"

cleanup_all
[[ ! -e "$WORK_ROOT" ]] || { echo "FAIL: cleanup_all left WORK_ROOT behind"; exit 1; }
'

echo "All 8 smoke & unit test suites passed!"
