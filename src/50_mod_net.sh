# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Module 3: Network Stack, Global & China 3-ISP Dual-Stack TCP 80 Latency,
#           NextTrace 9-Route Return Path Analysis & Global Throughput Benchmark
# ==============================================================================

NET_MOD_VERSION="v2026.12.28"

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
    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        local b_st="" b_ip=""
        IFS='|' read -r b_st _ b_ip <<<"$(resolve_outbound_binding "$stack")"
        if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
            printf '|100\n'
            return 0
        fi
    fi

    local target_host="$host"
    if [[ -z "$RAW_PROXY" ]]; then
        if [[ "$stack" == "4" ]]; then
            if [[ ! "$host" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && command -v getent >/dev/null 2>&1; then
                target_host=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
            fi
        else
            if [[ "$host" != *:* ]] && command -v getent >/dev/null 2>&1; then
                target_host=$(getent ahostsv6 "$host" 2>/dev/null | awk '$1 ~ /:/ && $1 !~ /^::ffff:/ {print $1; exit}')
            fi
        fi
        if [[ -z "$target_host" ]]; then
            printf '|100\n'
            return 0
        fi
    fi

    local url_target="http://${target_host}:${tcp_port}"
    [[ "$target_host" == *:* && "$target_host" != \[* ]] && url_target="http://[${target_host}]:${tcp_port}"
    local -a px_proto_args=(--http0.9)
    if [[ -n "$RAW_PROXY" && "$tcp_port" == "443" ]]; then
        url_target="https://${target_host}:443"
        [[ "$target_host" == *:* && "$target_host" != \[* ]] && url_target="https://[${target_host}]:443"
        px_proto_args=(-k)
    fi

    local ok=0 sum_ms="0" i t_out t_base t_end rc
    for ((i = 1; i <= count; i++)); do
        rc=0; t_base="0"; t_end="0"
        if [[ -n "$RAW_PROXY" ]]; then
            t_out=$(LC_ALL=C curl_s "$stack" "$url_target" "${px_proto_args[@]}" --no-keepalive \
                -H "Connection: close" -o /dev/null -s \
                --connect-timeout 2.2 --max-time 3.4 -w '%{time_pretransfer} %{time_starttransfer}' 2>/dev/null) || rc=$?
        else
            t_out=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${stack}" --no-keepalive \
                -H "Connection: close" -o /dev/null -s \
                --connect-timeout 1.0 --max-time 1.3 -w '%{time_namelookup} %{time_connect}' "$url_target" 2>/dev/null) || rc=$?
        fi
        IFS=' ' read -r t_base t_end <<<"$t_out"
        local tcp_sample_ok=0
        if [[ -n "$RAW_PROXY" ]]; then
            [[ "$rc" -ne 6 && "$rc" -ne 7 && "$rc" -ne 28 ]] && tcp_sample_ok=1
        else
            # On direct TCP probes, libcurl populates time_connect > 0 only after SYN/SYN-ACK succeeds,
            # even if a slow HTTP response or non-HTTP daemon later triggers --max-time (rc == 28).
            [[ "$rc" -ne 6 && "$rc" -ne 7 ]] && tcp_sample_ok=1
        fi
        if ((tcp_sample_ok == 1)) && \
           LC_ALL=C awk -v d="${t_base:-0}" -v c="${t_end:-0}" 'BEGIN { exit !(c + 0 > 0.000001 && d + 0 >= 0 && (c - d) >= -0.001) }'; then
            ((ok++))
            sum_ms=$(LC_ALL=C awk -v s="$sum_ms" -v d="${t_base:-0}" -v c="${t_end:-0}" 'BEGIN {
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

    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        local b_st="" b_ip=""
        IFS='|' read -r b_st _ b_ip <<<"$(resolve_outbound_binding "$fam")"
        if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
            printf '|100\n'
            return 0
        fi
    fi

    local ip_target="$host"
    if [[ -z "$RAW_PROXY" ]]; then
        if [[ "$fam" == "4" && ! "$host" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && command -v getent >/dev/null 2>&1; then
            local resolved
            resolved=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 {print $1}')
            [[ -n "$resolved" ]] && ip_target="$resolved"
        elif [[ "$fam" == "6" && "$host" != *:* ]] && command -v getent >/dev/null 2>&1; then
            local resolved6
            resolved6=$(getent ahostsv6 "$host" 2>/dev/null | awk '$1 ~ /:/ && $1 !~ /^::ffff:/ {print $1; exit}')
            if [[ -z "$resolved6" ]]; then
                printf '|100\n'
                return 0
            fi
            ip_target="$resolved6"
        fi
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
    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        local b_st="" b_ip=""
        IFS='|' read -r b_st _ b_ip <<<"$(resolve_outbound_binding "$fam")"
        if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
            return 1
        fi
    fi
    local url_h="$host"
    [[ "$host" == *:* && "$host" != \[* ]] && url_h="[${host}]"
    local t_out t_dns="0" t_conn="0" http_rc=0
    if [[ -n "$RAW_PROXY" ]]; then
        local px_url="http://${url_h}:${port}"
        local -a px_p_args=(--http0.9)
        if [[ "$port" == "443" ]]; then
            px_url="https://${url_h}:443"
            px_p_args=(-k)
        fi
        t_out=$(LC_ALL=C curl_s "$fam" "$px_url" "${px_p_args[@]}" -o /dev/null -s \
            --connect-timeout 2.0 --max-time 3.0 -w '%{time_pretransfer} %{time_starttransfer}' 2>/dev/null) || http_rc=$?
    else
        t_out=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -o /dev/null -s \
            --connect-timeout 1.4 --max-time 1.7 -w '%{time_namelookup} %{time_connect}' "http://${url_h}:${port}" 2>/dev/null) || http_rc=$?
    fi
    IFS=' ' read -r t_dns t_conn <<<"$t_out"
    local tcp_port_ok=0
    if [[ -n "$RAW_PROXY" ]]; then
        [[ "$http_rc" -ne 6 && "$http_rc" -ne 7 && "$http_rc" -ne 28 ]] && tcp_port_ok=1
    else
        [[ "$http_rc" -ne 6 && "$http_rc" -ne 7 ]] && tcp_port_ok=1
    fi
    if ((tcp_port_ok == 1)) && \
       LC_ALL=C awk -v d="${t_dns:-0}" -v c="${t_conn:-0}" 'BEGIN { exit !(c + 0 > 0.000001 && d + 0 >= 0 && (c - d) >= -0.001) }'; then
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
        if (a ~ /^(4811|4812|4813|4815|4816|4835|4842|4847|17638|17799|23724|38283|58461|58519|58539|58540|58541|58542|58543|58563|134762|134764|134770|137690|137693)$/) return "CT"
        if (a == "9929") return "9929"
        if (a == "10099") return "CUG"
        if (a == "4837") return "4837"
        if (a ~ /^(4808|17621|17622|17623|17633|17816|17964|134542|134543|135061|136958|138421|140979)$/) return "CU"
        if (a == "58807") return "CMIN2"
        if (a == "58453") return "CMI"
        if (a == "9808") return "CMNET"
        if (a ~ /^(9394|24138|24400|24444|24445|24446|24547|56040|56041|56042|56044|56045|56046|56047|56048|134810|138407)$/) return "CMCC"
        if (a == "4538") return "CERNET"
        if (a == "41378") return "Kirino"
        if (a == "25820") return "IT7"
        if (a == "54574") return "DMIT"
        if (a == "3214") return "xTom"
        if (a == "51847") return "Nearoute"
        if (a == "137409") return "GSL"
        if (a == "53667") return "FranTech"
        if (a == "36352") return "ColoCrossing"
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
    function is_cmin2_ip(addr,   o) {
        # AS58807 (CMIN2) exclusively announces 223.120.128.0/17 & 223.118.32.0/24 (disjoint from AS58453 CMI 223.120.0.0/17)
        if (split(addr, o, ".") != 4) return 0
        if (o[1] == "223" && o[2] == "120" && (o[3] + 0) >= 128) return 1
        if (o[1] == "223" && o[2] == "118" && (o[3] + 0) == 32) return 1
        return 0
    }
    function is_ctgnet_ip(addr,   o, o3) {
        # AS23764 (CTGNet) European/APAC peering subnets (disjoint from AS4134/AS4809)
        if (split(addr, o, ".") != 4) return 0
        o3 = o[3] + 0
        if (o[1] == "5" && o[2] == "154" && (o3 == 130 || (o3 >= 144 && o3 <= 147) || (o3 >= 154 && o3 <= 159))) return 1
        if (o[1] == "203" && o[2] == "20" && (o3 >= 136 && o3 <= 143)) return 1
        if (o[1] == "202" && o[2] == "55" && ((o3 >= 1 && o3 <= 20) || o3 == 30)) return 1
        return 0
    }
    BEGIN {
        has_5943 = 0; first_5943 = 999; has_20297 = 0; first_20297 = 999
        has_4809 = 0; has_23764 = 0; has_4134 = 0
        has_9929 = 0; has_10099 = 0; has_4837 = 0
        has_58807 = 0; has_58453 = 0; has_9808 = 0
        has_sb = 0; has_iij = 0; has_cn_hop = 0
        last_ms = ""; n_chain = 0; valid_hops = 0
    }
    $1 ~ /^[0-9]+$/ {
        hop = $1 + 0
        ip = $2
        if (ip != "" && ip != "*") valid_hops++
        ms = $4
        asn = $5
        sub(/^AS/, "", asn)
        cntry = $6
        prov = $7
        lbl = $9 " " $10
        llbl = tolower(lbl)
        if (ms ~ /^[0-9]+(\.[0-9]+)?$/ && ms + 0 > 0) {
            v_ms = ms + 0
            if (v_ms < 0.01) v_ms = 0.01
            if (v_ms < 0.995) last_ms = sprintf("%.2fms", v_ms)
            else if (v_ms < 9.95) last_ms = sprintf("%.1fms", v_ms)
            else last_ms = sprintf("%.0fms", v_ms)
        }

        is_cmin2_pfx = (asn == "" && is_cmin2_ip(ip))
        is_ctg_pfx   = (asn == "" && is_ctgnet_ip(ip))

        if (ip ~ /^59\.43\./) { has_5943 = 1; has_cn_hop = 1; if (hop < first_5943) first_5943 = hop }
        else if (ip ~ /^202\.97\./) { has_20297 = 1; has_cn_hop = 1; if (hop < first_20297) first_20297 = hop }
        else if (ip ~ /^218\.105\.|^210\.51\./ && (asn == "" || asn == "9929")) { has_9929 = 1; has_cn_hop = 1 }
        else if (ip ~ /^219\.158\./) { has_4837 = 1; has_cn_hop = 1 }
        else if (is_cmin2_pfx) { has_58807 = 1; has_cn_hop = 1 }
        else if (ip ~ /^223\.118\.|^223\.119\.|^223\.120\.|^223\.121\./ && asn != "58807") { has_58453 = 1; has_cn_hop = 1 }

        if (asn == "4809" || llbl ~ /cn2/) { has_4809 = 1; has_cn_hop = 1 }
        if (asn == "23764" || is_ctg_pfx || llbl ~ /(ctgnet|chinatelecomglobal)/) { has_23764 = 1; has_cn_hop = 1 }
        if (asn == "4134") { has_4134 = 1; has_cn_hop = 1 }
        if (asn == "9929") { has_9929 = 1; has_cn_hop = 1 }
        if (asn == "10099") { has_10099 = 1; has_cn_hop = 1 }
        if (asn == "4837") { has_4837 = 1; has_cn_hop = 1 }
        if (asn == "58807" || is_cmin2_pfx || llbl ~ /cmin2/) { has_58807 = 1; has_cn_hop = 1 }
        if (asn == "58453") { has_58453 = 1; has_cn_hop = 1 }
        if (asn == "9808") { has_9808 = 1; has_cn_hop = 1 }
        if (asn == "17676") has_sb = 1
        if (asn == "2497") has_iij = 1

        ctag = asn_tag(asn)
        if (ctag == "" && (is_ctg_pfx || llbl ~ /(ctgnet|chinatelecomglobal)/)) ctag = "CTGNet"
        if (ctag == "" && (is_cmin2_pfx || llbl ~ /cmin2/)) ctag = "CMIN2"
        if (ctag == "" && ip ~ /^59\.43\./) ctag = "CN2"
        if (ctag == "" && ip ~ /^202\.97\./) ctag = "163"
        if (ctag == "" && ip ~ /^218\.105\./) ctag = "9929"
        if (ctag == "" && ip ~ /^219\.158\./) ctag = "4837"
        if (ctag == "" && ip ~ /^223\.(118|119|120|121)\./) ctag = "CMI"
        is_cn_geo = (cntry == "CN" || cntry == "中国" || tolower(cntry) == "china" || \
            prov ~ /(北京|上海|广东|天津|重庆|河北|山西|辽宁|吉林|黑龙江|江苏|浙江|安徽|福建|江西|山东|河南|湖北|湖南|海南|四川|贵州|云南|陕西|甘肃|青海|内蒙古|广西|西藏|宁夏|新疆)/)
        if (ctag == "" && is_cn_geo) {
            if (llbl ~ /(chinaunicom|china unicom|联通)/) ctag = "CU"
            else if (llbl ~ /(chinamobile|china mobile|10086\.cn|移动)/) ctag = "CMCC"
            else if (llbl ~ /(chinatelecom|china telecom|电信)/) ctag = "CT"
        }
        if (ctag ~ /^(CN2|CTGNet|163|CT|9929|CUG|4837|CU|CMIN2|CMI|CMNET|CMCC|CERNET)$/) has_cn_hop = 1
        if (is_cn_geo || llbl ~ /(chinatelecom|china telecom|chinaunicom|china unicom|chinamobile|china mobile|cernet)/) {
            has_cn_hop = 1
        }
        if (ctag != "" && (n_chain == 0 || chain[n_chain] != ctag)) {
            chain[++n_chain] = ctag
        }
    }
    END {
        if (valid_hops == 0) {
            printf "fail|%s|-|-\n", (LANG_C == "en" ? "Unreach" : "路由不可达")
            exit
        }
        tier = "std"; badge = "Direct"
        if (ISP == "CM") {
            if (has_58807) {
                tier = "gia"; badge = "CMIN2"
            } else if (has_5943 || has_4809) {
                tier = "gia"; badge = "CN2->CM"
            } else if (has_23764) {
                tier = "gia"; badge = "CTGNet->CM"
            } else if (has_9929) {
                tier = "gia"; badge = "9929->CM"
            } else if (has_58453 || has_9808) {
                tier = "std"; badge = (LANG_C == "en" ? "CMI" : "CMI 骨干")
            } else if (has_sb) {
                tier = "mid"; badge = "SoftBank"
            } else if (has_iij) {
                tier = "mid"; badge = "IIJ"
            } else if (has_cn_hop) {
                tier = "std"; badge = (LANG_C == "en" ? "CM Direct" : "移动直连")
            } else {
                tier = "fail"; badge = (LANG_C == "en" ? "Incomplete" : "路由不完整")
            }
        } else if (ISP == "CU") {
            if (has_9929) {
                tier = "gia"; badge = "CUII 9929"
            } else if (has_5943 || has_4809) {
                tier = "gia"; badge = "CN2->CU"
            } else if (has_23764) {
                tier = "gia"; badge = "CTGNet->CU"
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
            } else if (has_cn_hop) {
                tier = "std"; badge = (LANG_C == "en" ? "CU Direct" : "联通直连")
            } else {
                tier = "fail"; badge = (LANG_C == "en" ? "Incomplete" : "路由不完整")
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
            } else if (has_cn_hop) {
                tier = "std"; badge = (LANG_C == "en" ? "CT Direct" : "电信直连")
            } else {
                tier = "fail"; badge = (LANG_C == "en" ? "Incomplete" : "路由不完整")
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
            target_ip=$(getent ahostsv6 "$host" 2>/dev/null | awk '$1 ~ /:/ && $1 !~ /^::ffff:/ {print $1; exit}')
        fi
        if [[ -z "$target_ip" ]]; then
            classify_cn_return_route "$isp" </dev/null >"${out_prefix}.sum"
            return 0
        fi
    fi

    local b_st="none" b_dev="" b_ip=""
    if [[ -n "$USE_NIC" ]]; then
        IFS='|' read -r b_st b_dev b_ip <<<"$(resolve_outbound_binding "$fam")"
        if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
            classify_cn_return_route "$isp" </dev/null >"${out_prefix}.sum"
            return 0
        fi
    fi

    local raw_out=""
    if [[ -n "$nt_bin" ]]; then
        local -a nt_args=(-"$fam" -n -M -C -q 1 -m 22 --raw)
        if [[ "$b_st" == "ok" ]]; then
            if is_valid_ipv4 "$USE_NIC" || is_valid_ipv6 "$USE_NIC"; then
                [[ -n "$b_dev" ]] && nt_args+=(-d "$b_dev")
                [[ -n "$b_ip" ]] && nt_args+=(-s "$b_ip")
            elif [[ -n "$b_dev" ]]; then
                nt_args+=(-d "$b_dev")
            fi
        fi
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
        local -a tr_args=(-"$fam" -n -q 1 -w 1 -m 22)
        if [[ "$b_st" == "ok" ]]; then
            [[ -n "$b_dev" ]] && tr_args+=(-i "$b_dev")
            if is_valid_ipv4 "$USE_NIC" || is_valid_ipv6 "$USE_NIC"; then
                [[ -n "$b_ip" ]] && tr_args+=(-s "$b_ip")
            fi
        fi
        raw_out=$(LC_ALL=C timeout 14 traceroute "${tr_args[@]}" "$target_ip" 2>/dev/null | awk '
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
# Populate _IPERF_BIND_ARGS=(-B <ip> [--bind-dev <dev>]) for -i <iface|ip>; returns 1 on stack mismatch
_prepare_iperf3_bind_args() {
    local iperf_bin="$1" fam="$2"
    _IPERF_BIND_ARGS=()
    [[ -z "$USE_NIC" ]] && return 0
    local b_st="" b_dev="" b_ip=""
    IFS='|' read -r b_st b_dev b_ip <<<"$(resolve_outbound_binding "$fam")"
    if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
        return 1
    fi
    [[ -n "$b_ip" ]] && _IPERF_BIND_ARGS+=(-B "$b_ip")
    if [[ -n "$b_dev" && -n "$iperf_bin" ]] && "$iperf_bin" --help 2>&1 | grep -q -- '--bind-dev'; then
        _IPERF_BIND_ARGS+=(--bind-dev "$b_dev")
    fi
    return 0
}

run_iperf3_single_endpoint() {
    local iperf_bin="$1" host="$2" port_lo="$3" port_hi="$4" threads="$5" dur="${6:-4}" fam="${7:-4}" known_rtt="${8:-}"
    local -a _IPERF_BIND_ARGS=()
    _prepare_iperf3_bind_args "$iperf_bin" "$fam" || return 1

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

    # 1. Send (Server -> Remote)
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a ip_args=(-"$fam" -c "$host" -p "$port" -P "$threads" -t "$dur" --connect-timeout 2500 -J "${_IPERF_BIND_ARGS[@]}")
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
            if LC_ALL=C awk -v v="${up_mbps:-0}" 'BEGIN { exit !(v + 0 > 0.1) }'; then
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
        local -a ip_args=(-"$fam" -c "$host" -p "$port" -P "$threads" -t "$dur" -R --connect-timeout 2500 -J "${_IPERF_BIND_ARGS[@]}")
        j_out=$(timeout $((dur + 8)) "$iperf_bin" "${ip_args[@]}" 2>/dev/null || true)
        if [[ -n "$j_out" && "$j_out" != *"\"error\""* && "$j_out" == *"\"end\""* ]]; then
            IFS=$'\t' read -r down_mbps bytes_dn < <(
                jq -r '[
                    ((.end.sum_received.bits_per_second // .end.sum_sent.bits_per_second // 0) / 1000000.0),
                    (.end.sum_received.bytes // 0)
                ] | @tsv' <<<"$j_out" 2>/dev/null
            )
            if LC_ALL=C awk -v v="${down_mbps:-0}" 'BEGIN { exit !(v + 0 > 0.1) }'; then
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
    tot_b=$(LC_ALL=C awk -v a="${bytes_up:-0}" -v b="${bytes_dn:-0}" 'BEGIN { printf "%.0f", a + b }')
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
    local ep h lo hi ep_rate res ep_idx=0 partial_res=""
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
            local r_up="0" r_dn="0"
            IFS='|' read -r r_up r_dn _ <<<"$res"
            if LC_ALL=C awk -v u="${r_up:-0}" -v d="${r_dn:-0}" 'BEGIN { exit !(u + 0 > 0.1 && d + 0 > 0.1) }'; then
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

# Native Single-Thread HTTP Fallback via Cloudflare Anycast (when all TCP iperf3 ports blocked or via -x proxy)
run_cloudflare_single_thread_fallback() {
    local fam="${1:-4}"
    local dl_raw="" ul_raw="" dl_code="000" dl_bps="0" dl_sz="0" ul_code="000" ul_bps="0" ul_sz="0"
    local lat_ms="" up_file="$WORK_ROOT/.cf_up_payload.bin"
    lat_ms=$(probe_tcp_port_ms "speed.cloudflare.com" 443 "$fam" || echo "-")
    # Cloudflare __down enforces a strict <100,000,000-byte single-request limit (bytes=100000000 returns HTTP 403)
    if [[ -n "$RAW_PROXY" ]]; then
        dl_raw=$(LC_ALL=C curl_s "$fam" "https://speed.cloudflare.com/__down?bytes=50000000" \
            -o /dev/null -s --connect-timeout 4 --max-time 10 -w '%{http_code} %{speed_download} %{size_download}' 2>/dev/null || true)
    else
        dl_raw=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -o /dev/null -s \
            --connect-timeout 3 --max-time 8 -w '%{http_code} %{speed_download} %{size_download}' \
            "https://speed.cloudflare.com/__down?bytes=50000000" 2>/dev/null || true)
    fi
    IFS=' ' read -r dl_code dl_bps dl_sz <<<"$dl_raw"
    if [[ "$dl_code" != "200" ]] || ! LC_ALL=C awk -v s="${dl_sz:-0}" 'BEGIN { exit !(s + 0 > 0) }'; then
        dl_bps="0"; dl_sz="0"
    fi

    dd if=/dev/zero of="$up_file" bs=1M count=16 status=none 2>/dev/null || true
    if [[ -n "$RAW_PROXY" ]]; then
        ul_raw=$(LC_ALL=C curl_s "$fam" "https://speed.cloudflare.com/__up" \
            -H "Expect:" -o /dev/null -s --connect-timeout 4 --max-time 10 -X POST --data-binary "@$up_file" \
            -w '%{http_code} %{speed_upload} %{size_upload}' 2>/dev/null || true)
    else
        ul_raw=$(LC_ALL=C curl_q ${USE_NIC:+--interface "$USE_NIC"} -"${fam}" -H "Expect:" -o /dev/null -s \
            --connect-timeout 3 --max-time 8 -X POST --data-binary "@$up_file" \
            -w '%{http_code} %{speed_upload} %{size_upload}' \
            "https://speed.cloudflare.com/__up" 2>/dev/null || true)
    fi
    rm -f "$up_file" 2>/dev/null || true
    IFS=' ' read -r ul_code ul_bps ul_sz <<<"$ul_raw"
    if [[ "$ul_code" != "200" ]] || ! LC_ALL=C awk -v s="${ul_sz:-0}" 'BEGIN { exit !(s + 0 > 0) }'; then
        ul_bps="0"; ul_sz="0"
    fi

    local dl_m ul_m tot_b
    dl_m=$(LC_ALL=C awk -v b="${dl_bps:-0}" 'BEGIN { printf "%.1f", (b * 8.0) / 1000000.0 }')
    ul_m=$(LC_ALL=C awk -v b="${ul_bps:-0}" 'BEGIN { printf "%.1f", (b * 8.0) / 1000000.0 }')
    tot_b=$(LC_ALL=C awk -v d="${dl_sz:-0}" -v u="${ul_sz:-0}" 'BEGIN { printf "%.0f", (d + 0) + (u + 0) }')
    printf '%s|%s|%s|-|%s\n' "$ul_m" "$dl_m" "$lat_ms" "${tot_b:-66000000}"
}

# Read total external NIC RX+TX bytes from /proc/net/dev (scoped to target_nic when specified)
read_netdev_rx_tx() {
    local target_nic="${1:-}"
    [[ -r /proc/net/dev ]] || { echo "0 0"; return 0; }
    LC_ALL=C awk -v TNIC="$target_nic" -F'[: \t]+' '
    NR > 2 {
        sub(/^[ \t]+/, "", $0)
        split($0, f, /[: \t]+/)
        nic = f[1]
        if (TNIC != "") {
            if (nic != TNIC) next
        } else {
            if (nic == "lo" || nic ~ /^(docker|veth|br-|virbr)/) next
        }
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
    if [[ -n "$USE_NIC" ]]; then
        local b_st="" b_ip=""
        IFS='|' read -r b_st _ b_ip <<<"$(resolve_outbound_binding "$fam")"
        if [[ "$b_st" == "mismatch" ]] || [[ "$b_st" == "ok" && -z "$b_ip" ]]; then
            echo "|na"
            return 0
        fi
    fi

    [[ "$if_mtu" =~ ^[0-9]+$ ]] || if_mtu=1500
    local cap_mtu=$if_mtu
    ((cap_mtu > 1500)) && cap_mtu=1500

    local hdr=28 t1="1.1.1.1" t2="8.8.8.8" min_mtu=576
    if [[ "$fam" == "6" ]]; then
        hdr=48
        t1="2606:4700:4700::1111"
        t2="2001:4860:4860::8888"
        min_mtu=1280
    fi
    if ((cap_mtu < min_mtu)); then
        echo "|na"
        return 0
    fi

    local min_pay=$((min_mtu - hdr)) dst="" cand
    for cand in "$t1" "$t2"; do
        local -a b_args=(-"$fam" -n -c 1 -W 1 -M "do" -s "$min_pay")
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
    if ping "${t_args[@]}" "$dst" >/dev/null 2>&1 || ping "${t_args[@]}" "$dst" >/dev/null 2>&1; then
        printf '%d|ok\n' "$cap_mtu"
        return 0
    fi

    local lo=$min_pay hi=$((top_pay - 1)) best=$min_pay mid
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

# Pure classifier combining STUN NAT codes and QUIC/DNS protocol reachability
# Never reports overall UDP as "blocked" when QUIC/443 or DNS/53 succeeded (returns "stun_unreach" instead).
# Args: <stun4_nat> <stun6_nat> <q4_ok> <d4_ok> <s4_ok> <q6_ok> <d6_ok> <s6_ok>
resolve_udp_overall_nat_code() {
    local nat4="$1" nat6="$2" q4="${3:-0}" d4="${4:-0}" s4="${5:-0}" q6="${6:-0}" d6="${7:-0}" s6="${8:-0}"
    if [[ "$s4" == "1" && -n "$nat4" && "$nat4" != "na" && "$nat4" != "blocked" ]]; then
        printf '%s\n' "$nat4"
    elif [[ "$s6" == "1" && -n "$nat6" && "$nat6" != "na" && "$nat6" != "blocked" ]]; then
        printf '%s\n' "$nat6"
    elif [[ "$q4" == "1" || "$d4" == "1" || "$q6" == "1" || "$d6" == "1" ]]; then
        printf 'stun_unreach\n'
    else
        printf 'blocked\n'
    fi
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

    local bind4="" bind6="" b4_dev="" b6_dev="" b4_st="none" b6_st="none"
    if [[ -n "$USE_NIC" ]]; then
        IFS='|' read -r b4_st b4_dev bind4 <<<"$(resolve_outbound_binding 4)"
        IFS='|' read -r b6_st b6_dev bind6 <<<"$(resolve_outbound_binding 6)"
        if [[ "$b4_st" == "mismatch" ]] || [[ "$b4_st" == "ok" && -z "$bind4" ]]; then
            do_v4=0
        fi
        if [[ "$b6_st" == "mismatch" ]] || [[ "$b6_st" == "ok" && -z "$bind6" ]]; then
            do_v6=0
        fi
    fi

    if command -v python3 >/dev/null 2>&1; then
        python3 -B - "$do_v4" "$do_v6" "$bind4" "$bind6" "$b4_dev" "$b6_dev" >"$out_file" 2>/dev/null <<'PYEOF' || true
import os, socket, struct, sys, time

do_v4 = int(sys.argv[1]) if len(sys.argv) > 1 else 1
do_v6 = int(sys.argv[2]) if len(sys.argv) > 2 else 0
bind4 = sys.argv[3] if len(sys.argv) > 3 else ""
bind6 = sys.argv[4] if len(sys.argv) > 4 else ""
dev4 = sys.argv[5] if len(sys.argv) > 5 else ""
dev6 = sys.argv[6] if len(sys.argv) > 6 else ""
MAGIC = 0x2112A442

def make_sock(fam, bind_ip, bind_dev="", timeout=0.65):
    s = socket.socket(fam, socket.SOCK_DGRAM)
    s.settimeout(timeout)
    if bind_dev:
        try:
            s.setsockopt(socket.SOL_SOCKET, 25, bind_dev.encode("utf-8") + b"\x00")
        except Exception:
            pass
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

def probe_quic(fam, targets, bind_ip, bind_dev=""):
    for host in targets:
        s = None
        try:
            s = make_sock(fam, bind_ip, bind_dev, 0.75)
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

def probe_dns(fam, targets, bind_ip, bind_dev=""):
    for host in targets:
        s = None
        try:
            s = make_sock(fam, bind_ip, bind_dev, 0.75)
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
nat4_code = "na"
nat6_code = "na"
q4_ok = d4_ok = q6_ok = d6_ok = False
stun4_3478_ok, stun4_any_ok, stun4_ms = 0, 0, 0.0
stun6_3478_ok, stun6_any_ok, stun6_ms = 0, 0, 0.0
if do_v4:
    stun_hosts_3478 = [
        ("stun.sipgate.net", 3478),
        ("stun.hot-chilli.net", 3478),
        ("stun.cloudflare.com", 3478),
    ]
    stun_hosts_alt = [
        ("stun.l.google.com", 19302),
        ("stun.nextcloud.com", 443),
    ]
    s4 = make_sock(socket.AF_INET, bind4, dev4, 0.60)
    if not bind4:
        s4.bind(("0.0.0.0", 0))
    candidates = []
    seen_ips = set()

    def collect_stun_v4(host_list, max_cands=2):
        global stun4_3478_ok
        for h, p in host_list:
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
                    if p == 3478:
                        stun4_3478_ok = 1
                    candidates.append((dst, res))
                    if len(candidates) >= max_cands:
                        return

    collect_stun_v4(stun_hosts_3478, 2)
    if len(candidates) < 2:
        collect_stun_v4(stun_hosts_alt, 2)

    if candidates:
        stun4_any_ok = 1
        chosen_idx = 0
        for idx_c, (c_dst, c_res) in enumerate(candidates):
            c_alt = c_res.get("other")
            if c_alt and is_public_v4(c_alt[0]) and c_alt[0] != c_dst[0] and c_alt[1] != c_dst[1]:
                chosen_idx = idx_c
                break
        chosen_dst, r1 = candidates[chosen_idx]
        stun4_ms = r1["rtt"]
        map1 = r1["mapped"]
        alt = r1["other"]
        if alt and not is_public_v4(alt[0]):
            alt = None
        has_rfc5780_alt = bool(alt and alt[0] != chosen_dst[0] and alt[1] != chosen_dst[1])
        lip = get_local_ip_for(socket.AF_INET, chosen_dst[0], bind4)
        is_pub = (lip == map1[0])

        # Test II: Unsolicited reply from DIFFERENT public IP and DIFFERENT port (RFC 5780 CR=0x06)
        r2 = stun_exchange(s4, chosen_dst, 0x06, tries=2, timeout=0.45)
        cr_diff_ip = bool(r2 and r2.get("src") and r2["src"][0] != chosen_dst[0] and r2["src"][1] != chosen_dst[1])
        if cr_diff_ip:
            nat4_code = "open" if is_pub else "nat1"
        elif is_pub:
            # Only classify stateful firewall when server explicitly advertised OTHER-ADDRESS/CHANGED-ADDRESS
            # and the alternate-IP reply timed out (if server ignored CR and replied from chosen_dst, filtering is unknown).
            if has_rfc5780_alt and r2 is None:
                nat4_code = "fw"
            else:
                nat4_code = "stun_ok"
        else:
            # Test I-alt: Compare external mapped IP:Port from SAME socket to a second distinct public IP
            alt_dst = None
            if alt and alt[0] != chosen_dst[0]:
                alt_dst = alt
            else:
                for c_dst, _ in candidates:
                    if c_dst[0] != chosen_dst[0]:
                        alt_dst = c_dst
                        break
            r1_alt = stun_exchange(s4, alt_dst, 0, tries=2, timeout=0.45) if alt_dst else None
            if r1_alt and r1_alt["mapped"]:
                if r1_alt["mapped"] != map1:
                    nat4_code = "nat4"
                else:
                    r3 = stun_exchange(s4, chosen_dst, 0x02, tries=2, timeout=0.45)
                    cr_diff_port = bool(r3 and r3.get("src") and r3["src"][1] != chosen_dst[1])
                    if cr_diff_port:
                        nat4_code = "nat2"
                    elif has_rfc5780_alt and r2 is None and r3 is None:
                        nat4_code = "nat3"
                    else:
                        nat4_code = "stun_ok"
            else:
                nat4_code = "stun_ok"
    try:
        s4.close()
    except Exception:
        pass

    q4_ok, q4_ms = probe_quic(socket.AF_INET, ["1.1.1.1", "8.8.8.8"], bind4, dev4)
    d4_ok, d4_ms = probe_dns(socket.AF_INET, ["1.1.1.1", "8.8.8.8"], bind4, dev4)
    out["quic_v4_ok"] = 1 if q4_ok else 0
    out["quic_v4_ms"] = fmt_ms(q4_ok, q4_ms)
    out["dns_v4_ok"] = 1 if d4_ok else 0
    out["dns_v4_ms"] = fmt_ms(d4_ok, d4_ms)
    out["stun_v4_ok"] = stun4_3478_ok
    out["stun_any_v4_ok"] = stun4_any_ok
    out["stun_v4_ms"] = fmt_ms(bool(stun4_any_ok), stun4_ms)

if do_v6:
    for h, p in [("stun.cloudflare.com", 3478), ("stun.sipgate.net", 3478), ("stun.l.google.com", 19302)]:
        s6 = None
        try:
            infos = socket.getaddrinfo(h, p, socket.AF_INET6, socket.SOCK_DGRAM)
            if not infos:
                continue
            s6 = make_sock(socket.AF_INET6, bind6, dev6, 0.60)
            r6 = stun_exchange(s6, infos[0][4][:2], 0, tries=2, timeout=0.50)
            if r6 and r6["mapped"]:
                if p == 3478:
                    stun6_3478_ok = 1
                stun6_any_ok = 1
                stun6_ms = r6["rtt"]
                lip6 = get_local_ip_for(socket.AF_INET6, infos[0][4][0], bind6)
                nat6_code = "open6" if lip6 == r6["mapped"][0] else "nat_detected"
                break
        except Exception:
            pass
        finally:
            if s6:
                try: s6.close()
                except Exception: pass
    q6_ok, q6_ms = probe_quic(socket.AF_INET6, ["2606:4700:4700::1111", "2001:4860:4860::8888"], bind6, dev6)
    d6_ok, d6_ms = probe_dns(socket.AF_INET6, ["2606:4700:4700::1111", "2001:4860:4860::8888"], bind6, dev6)
    out["quic_v6_ok"] = 1 if q6_ok else 0
    out["quic_v6_ms"] = fmt_ms(q6_ok, q6_ms)
    out["dns_v6_ok"] = 1 if d6_ok else 0
    out["dns_v6_ms"] = fmt_ms(d6_ok, d6_ms)
    out["stun_v6_ok"] = stun6_3478_ok
    out["stun_any_v6_ok"] = stun6_any_ok
    out["stun_v6_ms"] = fmt_ms(bool(stun6_any_ok), stun6_ms)

if not do_v4 and not do_v6:
    nat_code = "untested"
elif stun4_any_ok and nat4_code not in ("na", "blocked"):
    nat_code = nat4_code
elif stun6_any_ok and nat6_code not in ("na", "blocked"):
    nat_code = nat6_code
elif q4_ok or d4_ok or q6_ok or d6_ok:
    nat_code = "stun_unreach"
else:
    nat_code = "blocked"

out["nat_code"] = nat_code
for k, v in out.items():
    print(f"{k}={v}")
PYEOF
        [[ -s "$out_file" ]] && return 0
    fi

    # Tier 2 pure-Bash /dev/udp fallback (when python3 is absent on minimal containers, unbound direct IPv4 only)
    if ((do_v4 == 1)) && [[ -z "$USE_NIC" ]]; then
        local d4=0 q4=0 s4=0
        if timeout 2 bash -c 'exec 3<>/dev/udp/1.1.1.1/53 && printf "\x12\x34\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x03one\x03one\x03one\x03one\x00\x00\x01\x00\x01" >&3 && head -c 4 <&3 | wc -c' 2>/dev/null | grep -q '4'; then
            d4=1
        fi
        if timeout 2 bash -c 'exec 3<>/dev/udp/1.1.1.1/443 && { printf "\xc0\x1a\x2a\x3a\x4a\x0812345678\x0887654321"; head -c 1178 /dev/zero; } >&3 && head -c 5 <&3 | wc -c' 2>/dev/null | grep -q '5'; then
            q4=1
        fi
        if timeout 2 bash -c 'exec 3<>/dev/udp/stun.cloudflare.com/3478 && printf "\x00\x01\x00\x00\x21\x12\xa4\x42123456789012" >&3 && head -c 8 <&3 | wc -c' 2>/dev/null | grep -q '8'; then
            s4=1
        fi
        local fb_nat
        fb_nat=$(resolve_udp_overall_nat_code "$( ((s4 == 1)) && echo "stun_ok" || echo "" )" "" "$q4" "$d4" "$s4" 0 0 0)
        {
            printf 'nat_code=%s\n' "$fb_nat"
            printf 'quic_v4_ok=%d\n' "$q4"
            printf 'dns_v4_ok=%d\n' "$d4"
            printf 'stun_v4_ok=%d\n' "$s4"
        } >"$out_file"
        return 0
    fi

    # Neither Python UDP sockets nor unbound IPv4 /dev/udp could execute (e.g. IPv6-only or -i bound without python3)
    printf 'nat_code=untested\n' >"$out_file"
}

# ==============================================================================
# Cross-Continental 200Mbps Quantitative UDP Stream Runner (iperf3 -u -b 200M -l 1200)
# Measures receiver-confirmed UDP Throughput, RFC 3550 Jitter (ms) & Packet Loss (%)
# Output: tx_mbps|rx_mbps|avg_jitter_ms|tx_loss_pct|rx_loss_pct|ok_rx
# ==============================================================================
run_iperf3_udp_single_endpoint() {
    local iperf_bin="$1" host="$2" port_lo="$3" port_hi="$4" rate="${5:-200M}" dur="${6:-3}" fam="${7:-4}"
    local -a _IPERF_BIND_ARGS=()
    _prepare_iperf3_bind_args "$iperf_bin" "$fam" || return 1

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

    local tx_mbps="0" tx_jit="0" tx_loss="0" tx_pkts="0" ok_tx=0
    local rx_mbps="0" rx_jit="0" rx_loss="0" rx_pkts="0" ok_rx=0
    local attempt port j_out

    # 1. Outbound 200Mbps UDP Stream (Server -> Remote)
    local u_rc=0
    for ((attempt = 0; attempt < max_tries; attempt++)); do
        port=$((port_lo + (base_off + attempt) % span))
        local -a u_args=(-"$fam" -c "$host" -p "$port" -u -b "$rate" -l 1200 -t "$dur" --connect-timeout 2200 -J "${_IPERF_BIND_ARGS[@]}")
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
            if LC_ALL=C awk -v p="${tx_pkts:-0}" -v m="${tx_mbps:-0}" 'BEGIN { exit !(p + 0 >= 20 && m + 0 > 0.1) }'; then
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
        local -a u_args=(-"$fam" -c "$host" -p "$port" -u -b "$rate" -l 1200 -t "$dur" -R --connect-timeout 2200 -J "${_IPERF_BIND_ARGS[@]}")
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
            if LC_ALL=C awk -v p="${rx_pkts:-0}" -v m="${rx_mbps:-0}" 'BEGIN { exit !(p + 0 >= 20 && m + 0 > 0.1) }'; then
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
    avg_jit=$(LC_ALL=C awk -v jt="$tx_jit" -v jr="$rx_jit" -v ot="$ok_tx" -v orx="$ok_rx" 'BEGIN {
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
    local def_nic="" bound_nic="" nic_mtu="" tcp_cc="" qdisc="" tcp_fo="" rmem_max="" wmem_max=""
    if command -v ip >/dev/null 2>&1; then
        def_nic=$(ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
        [[ -z "$def_nic" ]] && def_nic=$(ip -6 route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
    fi
    if [[ -n "$USE_NIC" ]]; then
        if [[ -d "/sys/class/net/$USE_NIC" ]]; then
            bound_nic="$USE_NIC"
        else
            local _bs _bd
            IFS='|' read -r _bs _bd _ <<<"$(resolve_outbound_binding 4)"
            [[ "$_bs" != "ok" || -z "$_bd" ]] && IFS='|' read -r _bs _bd _ <<<"$(resolve_outbound_binding 6)"
            [[ -n "$_bd" && -d "/sys/class/net/$_bd" ]] && bound_nic="$_bd"
        fi
        [[ -n "$bound_nic" ]] && def_nic="$bound_nic"
    fi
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
    if [[ $SKIP_TRACE -eq 0 && -z "$RAW_PROXY" && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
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

        local sh_ct_t="" sh_cu_t="" sh_cm_t="" sh_ct_b="" sh_cu_b="" sh_cm_b=""
        [[ -f "$dir/tr_sh_ct.sum" ]] && IFS='|' read -r sh_ct_t sh_ct_b _ _ <"$dir/tr_sh_ct.sum"
        [[ -f "$dir/tr_sh_cu.sum" ]] && IFS='|' read -r sh_cu_t sh_cu_b _ _ <"$dir/tr_sh_cu.sum"
        [[ -f "$dir/tr_sh_cm.sum" ]] && IFS='|' read -r sh_cm_t sh_cm_b _ _ <"$dir/tr_sh_cm.sum"
        [[ "$sh_ct_t" == "fail" ]] && sh_ct_b=""
        [[ "$sh_cu_t" == "fail" ]] && sh_cu_b=""
        [[ "$sh_cm_t" == "fail" ]] && sh_cm_b=""
        if [[ -n "$sh_ct_b" || -n "$sh_cu_b" || -n "$sh_cm_b" ]]; then
            SUMMARY_PILLS_PLAIN+="${SUMMARY_PILLS_PLAIN:+ · }${sh_ct_b:-CT}/${sh_cu_b:-CU}/${sh_cm_b:-CM}"
        fi
    fi

    # ---------------- Stage 3: Global Throughput Benchmark (Dual-Stack Nearest 8T + Shuffled Global 1T) ----------------
    local rx0=0 tx0=0 rx1=0 tx1=0
    read -r rx0 tx0 < <(read_netdev_rx_tx "$bound_nic")

    local do_sp4=0 do_sp6=0
    [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && do_sp4=1
    [[ $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && do_sp6=1
    local sp_fam="4"
    ((do_sp4 == 0 && do_sp6 == 1)) && sp_fam="6"

    local peak4_lbl="" peak4_up="" peak4_dn="" peak4_ms="" peak4_retr="-" peak4_key=""
    local peak6_lbl="" peak6_up="" peak6_dn="" peak6_ms="" peak6_retr="-" peak6_key=""

    if [[ $SKIP_SPEED -eq 0 && ( $do_sp4 -eq 1 || $do_sp6 -eq 1 ) ]]; then
        local iperf_bin="" st_bin=""
        if [[ -z "$RAW_PROXY" ]]; then
            iperf_bin=$(resolve_iperf3_bin 2>/dev/null || true)
            st_bin=$(resolve_speedtest_go_bin 2>/dev/null || true)
        fi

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
        if [[ -z "$RAW_PROXY" ]]; then
            for p_ent in "${IPERF_POOL[@]}"; do
                [[ -z "$p_ent" ]] && continue
                IFS='|' read -r p_key p_cn p_en p_eps <<<"$p_ent"
                p_shuf=$(shuffle_endpoints_spec "$p_eps")
                ((do_sp4 == 1)) && _prerank_hub_family 4 "$p_key" "$p_cn" "$p_en" "$p_shuf" "$dir/ip4_rtt_${p_key}" &
                ((do_sp6 == 1)) && _prerank_hub_family 6 "$p_key" "$p_cn" "$p_en" "$p_shuf" "$dir/ip6_rtt_${p_key}" &
            done
            wait
        fi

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
            local -a st_bind_args=()
            local can_run_st=1
            if [[ -n "$USE_NIC" ]]; then
                local st_bst="" st_bip=""
                IFS='|' read -r st_bst _ st_bip <<<"$(resolve_outbound_binding 4)"
                if [[ "$st_bst" == "ok" && -n "$st_bip" ]] && "$st_bin" --help 2>&1 | grep -q -- '--interface'; then
                    st_bind_args=(--interface="$st_bip")
                else
                    can_run_st=0
                fi
            fi
            if ((can_run_st == 1)); then
                local pk_j
                pk_j=$(HOME="$WORK_ROOT/home" timeout 28 "$st_bin" "${st_bind_args[@]}" -t 8 --json --ua="$UA_CHROME" 2>/dev/null | grep -E '^\{.*"servers"' | tail -n 1 || true)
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

    read -r rx1 tx1 < <(read_netdev_rx_tx "$bound_nic")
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
        if [[ $SKIP_TRACE -eq 0 && -z "$RAW_PROXY" && ( $HAS_V4 -eq 1 || $HAS_V6 -eq 1 ) ]]; then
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
                [[ "$tr_tier" == "fail" ]] && b_bg="$Back_Red"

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
        local nat_code q4_ok q6_ok d4_ok d6_ok s4_ok s6_ok sa4_ok sa6_ok q4_ms s4_ms q6_ms s6_ms stun_ms_disp="" quic_ms_disp=""
        nat_code=$(kv_get "$dir/udp_proto.kv" "nat_code")
        q4_ok=$(kv_get "$dir/udp_proto.kv" "quic_v4_ok")
        q6_ok=$(kv_get "$dir/udp_proto.kv" "quic_v6_ok")
        d4_ok=$(kv_get "$dir/udp_proto.kv" "dns_v4_ok")
        d6_ok=$(kv_get "$dir/udp_proto.kv" "dns_v6_ok")
        s4_ok=$(kv_get "$dir/udp_proto.kv" "stun_v4_ok")
        s6_ok=$(kv_get "$dir/udp_proto.kv" "stun_v6_ok")
        sa4_ok=$(kv_get "$dir/udp_proto.kv" "stun_any_v4_ok")
        sa6_ok=$(kv_get "$dir/udp_proto.kv" "stun_any_v6_ok")
        q4_ms=$(kv_get "$dir/udp_proto.kv" "quic_v4_ms")
        s4_ms=$(kv_get "$dir/udp_proto.kv" "stun_v4_ms")
        q6_ms=$(kv_get "$dir/udp_proto.kv" "quic_v6_ms")
        s6_ms=$(kv_get "$dir/udp_proto.kv" "stun_v6_ms")
        [[ "$s4_ok" == "1" || "$sa4_ok" == "1" ]] && stun_ms_disp="$s4_ms"
        [[ -z "$stun_ms_disp" && ( "$s6_ok" == "1" || "$sa6_ok" == "1" ) ]] && stun_ms_disp="$s6_ms"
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
                stun_ok)
                    nat_bg="$Back_Cyan"
                    ((cn)) && nat_lbl="STUN 连通 (过滤未知)" || nat_lbl="STUN OK (Filter Unk)" ;;
                nat_detected)
                    nat_bg="$Back_Cyan"
                    ((cn)) && nat_lbl="IPv6 NAT 连通" || nat_lbl="IPv6 NAT Reachable" ;;
                stun_unreach)
                    nat_bg="$Back_Yellow"
                    ((cn)) && nat_lbl="STUN 受限 (UDP正常)" || nat_lbl="STUN Filtered (UDP OK)" ;;
                untested)
                    nat_bg="$Back_Yellow"
                    ((cn)) && nat_lbl="未检测 (缺Python)" || nat_lbl="Untested (No Py3)" ;;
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
                if [[ "$nat_code" == "untested" ]]; then
                    bg="$Back_Yellow"; ((cn)) && tag="未测" || tag="N/A"
                elif ((need4 == 1 && need6 == 1)); then
                    if [[ "$ok4" == "1" && "$ok6" == "1" ]]; then
                        bg="$Back_Green"; tag="v4/v6"
                    elif [[ "$ok4" == "1" ]]; then
                        bg="$Back_Yellow"; tag="v4"
                    elif [[ "$ok6" == "1" ]]; then
                        bg="$Back_Yellow"; tag="v6"
                    elif [[ -z "$ok4" && -z "$ok6" ]]; then
                        bg="$Back_Yellow"; ((cn)) && tag="未测" || tag="N/A"
                    else
                        bg="$Back_Red"; ((cn)) && tag="阻断" || tag="Fail"
                    fi
                elif ((need4 == 1)); then
                    if [[ "$ok4" == "1" ]]; then
                        bg="$Back_Green"; tag="v4"
                    elif [[ -z "$ok4" ]]; then
                        bg="$Back_Yellow"; ((cn)) && tag="未测" || tag="N/A"
                    else
                        bg="$Back_Red"; ((cn)) && tag="阻断" || tag="Fail"
                    fi
                else
                    if [[ "$ok6" == "1" ]]; then
                        bg="$Back_Green"; tag="v6"
                    elif [[ -z "$ok6" ]]; then
                        bg="$Back_Yellow"; ((cn)) && tag="未测" || tag="N/A"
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
            _udp_proto_pill "QUIC/443" "$q4_ok" "$q6_ok"
            _udp_proto_pill "STUN/3478" "$s4_ok" "$s6_ok"
            _udp_proto_pill "DNS/53" "$d4_ok" "$d6_ok"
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
                    LC_ALL=C awk -v j="${ujit:-0}" 'BEGIN { exit !(j+0 >= 5.0 && j+0 < 20.0) }' && j_col="$Font_Yellow"
                    LC_ALL=C awk -v j="${ujit:-0}" 'BEGIN { exit !(j+0 >= 20.0) }' && j_col="$Font_Red"

                    if [[ "$uok_tx" == "1" && "$uok_rx" == "1" ]]; then
                        loss_d=$(LC_ALL=C awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN {
                            if (a+0 < 0.05 && b+0 < 0.05) printf "0.0%%"
                            else printf "%.1f%%/%.1f%%", a+0, b+0
                        }')
                    elif [[ "$uok_tx" == "1" ]]; then
                        loss_d=$(LC_ALL=C awk -v a="${ul_tx:-0}" 'BEGIN { printf "%.1f%%", a+0 }')
                    else
                        loss_d=$(LC_ALL=C awk -v b="${ul_rx:-0}" 'BEGIN { printf "%.1f%%", b+0 }')
                    fi
                    l_col="$Font_Green"
                    LC_ALL=C awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN { m=(a+0 > b+0 ? a+0 : b+0); exit !(m >= 1.0 && m < 10.0) }' && l_col="$Font_Yellow"
                    LC_ALL=C awk -v a="${ul_tx:-0}" -v b="${ul_rx:-0}" 'BEGIN { m=(a+0 > b+0 ? a+0 : b+0); exit !(m >= 10.0) }' && l_col="$Font_Red"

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
        render_report_svg "Server DeepProbe · Network & Throughput" "$(svg_output_target_path net)" 1 <<<"$report_body" || exit $?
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
        sp_global_json=$(LC_ALL=C awk -F'|' '
        function jesc(s, r){r=s;gsub(/\\/,"\\\\",r);gsub(/"/,"\\\"",r);return r}
        BEGIN{printf "["}
        NF>=5{if(n++>0)printf ","; printf "{\"location\":\"%s\",\"mode\":\"1T\",\"sendMbps\":%.1f,\"recvMbps\":%.1f,\"latencyMs\":\"%s\",\"retransmits\":\"%s\"}", jesc($1), $2+0, $3+0, jesc($4), jesc($5)}
        END{printf "]"}' "$dir/st_global.list")
    fi

    local udp_stream_json="[]"
    if [[ -s "$dir/udp_stream.list" ]]; then
        udp_stream_json=$(LC_ALL=C awk -F'|' '
        function jesc(s, r){r=s;gsub(/\\/,"\\\\",r);gsub(/"/,"\\\"",r);return r}
        BEGIN{printf "["}
        NF>=8{
            if(n++>0) printf ","
            printf "{\"location\":\"%s\",\"targetMbps\":200,\"sendMbps\":%s,\"recvMbps\":%s,\"jitterMs\":%.2f,\"sendLossPct\":%s,\"recvLossPct\":%s}", \
                jesc($1), ($7=="1" ? sprintf("%.1f",$2+0) : "null"), ($8=="1" ? sprintf("%.1f",$3+0) : "null"), $4+0, ($7=="1" ? sprintf("%.2f",$5+0) : "null"), ($8=="1" ? sprintf("%.2f",$6+0) : "null")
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
                quic443: { ipv4: (if $q4=="" then null else ($q4=="1") end), ipv6: (if $q6=="" then null else ($q6=="1") end) },
                stun3478: { ipv4: (if $s4=="" then null else ($s4=="1") end), ipv6: (if $s6=="" then null else ($s6=="1") end) },
                dns53: { ipv4: (if $d4=="" then null else ($d4=="1") end), ipv6: (if $d6=="" then null else ($d6=="1") end) },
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
