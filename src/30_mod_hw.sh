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
