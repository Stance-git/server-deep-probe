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
    local domain="$1" stack="${2:-4}"
    if [[ -n "$RAW_PROXY" ]] || ! command -v dig >/dev/null 2>&1; then
        printf ''
        return
    fi
    local qtype="A" ip_re='^[0-9]+\.'
    if [[ "$stack" == "6" ]]; then
        qtype="AAAA"
        ip_re='^[0-9a-fA-F:]+:[0-9a-fA-F:]+$'
    fi
    local sub="test${RANDOM}${RANDOM}.${domain}"
    local rand_raw rand_ok=0 rand_ans=""
    rand_raw=$(dig +noall +comments +answer +time=1 +tries=1 "$sub" "$qtype" 2>/dev/null || true)
    if [[ "$rand_raw" =~ status:[[:space:]]*(NXDOMAIN|NOERROR) ]]; then
        rand_ok=1
        rand_ans=$(printf '%s\n' "$rand_raw" | awk -v qt="$qtype" 'NF>=5 && $(NF-2)=="IN" && $(NF-1)==qt {print $NF; exit}')
    fi
    if [[ -n "$rand_ans" && "$rand_ans" =~ $ip_re ]]; then
        # Exclude domains with official authoritative wildcard DNS (e.g. *.www.reddit.com -> Fastly)
        # Check ALL reachable public baseline resolvers and only report "dns" when >=1 answered and NONE returned a record.
        local -a pub_ns=("1.1.1.1" "8.8.8.8")
        if [[ "$stack" == "6" || ( ${HAS_V4:-1} -eq 0 && ${HAS_V6:-0} -eq 1 ) ]]; then
            pub_ns=("2606:4700:4700::1111" "2001:4860:4860::8888")
        fi
        local ns pub_out pub_ok=0 pub_has_rec=0
        for ns in "${pub_ns[@]}"; do
            pub_out=$(dig +noall +comments +answer +time=1 +tries=1 "@${ns}" "$sub" "$qtype" 2>/dev/null || true)
            if [[ "$pub_out" =~ status:[[:space:]]*(NXDOMAIN|NOERROR) ]]; then
                ((++pub_ok))
                if printf '%s\n' "$pub_out" | awk -v qt="$qtype" 'NF>=5 && $(NF-2)=="IN" && $(NF-1)==qt {found=1} END{exit !found}'; then
                    pub_has_rec=1
                    break
                fi
            fi
        done
        if ((pub_ok >= 1 && pub_has_rec == 0)); then
            echo "dns"
            return
        fi
    fi
    local dom_raw dom_ok=0 ip_ans=""
    dom_raw=$(dig +noall +comments +answer +time=1 +tries=1 "$domain" "$qtype" 2>/dev/null || true)
    if [[ "$dom_raw" =~ status:[[:space:]]*(NXDOMAIN|NOERROR) ]]; then
        dom_ok=1
        ip_ans=$(printf '%s\n' "$dom_raw" | awk -v qt="$qtype" 'NF>=5 && $(NF-2)=="IN" && $(NF-1)==qt {print $NF; exit}')
    fi
    if [[ "$qtype" == "A" && "$ip_ans" =~ ^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[0-1])\.|198\.1[89]\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.) ]]; then
        echo "dns"
        return
    elif [[ "$qtype" == "AAAA" && "${ip_ans,,}" =~ ^(fc|fd|fe[89ab]|64:ff9b:) ]]; then
        echo "dns"
        return
    fi
    if ((rand_ok == 0 && dom_ok == 0)); then
        printf ''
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
    # Ensure response canonically matches target IP (handles compressed vs uncompressed IPv6)
    same_canonical_ip "$r_ip" "$ip" || return 0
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
    local r_ip
    r_ip=$(jq -r '.ip // empty' <<<"$resp")
    same_canonical_ip "$r_ip" "$ip" || return 0

    jq -r '
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n]"; " ")) end;
        (if (.asn | type) == "object" then .asn.asn else .asn end) as $asn_v |
        (if (.asn | type) == "object" then .asn.asName else null end) as $asn_nm |
        "asn=" + s($asn_v),
        "org=" + s($asn_nm),
        "as_org=" + s(.asMetadata.description // .ownershipProfile.asnEntity.name // $asn_nm // .peeringdbMetadata.name),
        "rdap_org=" + (s(.rdapProfile.orgName) | sub("[[:space:]]+(?i:administrator|admin|abuse|noc|technical|tech|contact|role|manager)$"; "")),
        "rdap_pfx=" + s(.rdapProfile.prefix),
        "cc=" + s(.geo.countryCode),
        "reg_cc=" + s(.geo.registeredCountryCode // .rdapProfile.countryCode),
        "as_cc=" + s(.asMetadata.countryCode),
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
        "ptr=" + (if ((.rdnsProfile | type) == "object" and (.rdnsProfile.available != false)) then s(.rdnsProfile.hostname) else "" end),
        "ptr_checked=" + (if ((.rdnsProfile | type) == "object" and (.rdnsProfile.available != false) and ((.rdnsProfile.hasPtr == false) or ((.rdnsProfile | has("hostname")) and (.rdnsProfile.hasPtr != true) and ((.rdnsProfile.hostname | type) == "string" or .rdnsProfile.available == true)))) then "1" else "" end),
        "net_type=" + s(.networkProfile.ipType),
        "access_type=" + s(.accessProfile.accessType),
        "as_cat=" + s(.asMetadata.category // .peeringdbMetadata.category // .ownershipProfile.asnEntity.category),
        "dual_isp=" + s(.ownershipProfile.dualIspStatus),
        "px_avail=" + (if ((.riskProfile | type) == "object" and (.riskProfile.available | type) == "boolean") then (.riskProfile.available | tostring) else "" end),
        "px_is_proxy=" + s(.riskProfile.isProxy),
        "px_type=" + s(.riskProfile.proxyType),
        "px_usage=" + s(.riskProfile.usageType),
        "px_threat=" + s(.riskProfile.threat),
        "px_risk=" + s(.riskProfile.riskLevel),
        "ab_avail=" + s(if (.abuseProfile | type) == "object" then ((.abuseProfile.spamhausDrop.available == true) or (.abuseProfile.threatLists.available == true)) else "" end),
        "ab_hit=" + s(if (.abuseProfile | type) == "object" then (
            if (.abuseProfile.spamhausDrop.matched == true) or (.abuseProfile.threatLists.matched == true) then "true"
            elif (.abuseProfile.spamhausDrop.matched == false) or (.abuseProfile.threatLists.matched == false) then "false"
            else "" end
        ) else "" end),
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
        plen_s = substr(line, slash + 1)
        if (plen_s !~ /^[0-9]+$/) next
        plen = plen_s + 0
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
        plen_s = substr(pfx, slash + 1)
        if (plen_s !~ /^[0-9]+$/) next
        plen = plen_s + 0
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
            best_plen = plen
            if (cc != "" || cty != "") {
                best_out = cc "|" reg "|" cty "|" pst
            } else {
                # RFC 8805 Section 2.1.1.2: empty fields on a more-specific prefix suppress parent inheritance
                best_out = ""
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
        # Never allow a conflicting foreign-country tuple to pollute consensus_cc geolocation
        if (TCC != "" && c_cc != "" && c_cc != TCC) next
        n++
        src[n] = $1; wt[n] = ($2 + 0 > 0 ? $2 + 0 : 1.0)
        cc[n] = c_cc; reg[n] = c_reg; cty[n] = c_cty; nc[n] = norm_city(c_cty)
        nreg[n] = norm_city(c_reg)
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
                same_name = (nc[i] != "" && nc[i] == nc[rep])
                # Do not merge same-named cities in different states/provinces (e.g. Springfield IL vs Springfield MA)
                if (same_name && nreg[i] != "" && nreg[rep] != "" && nreg[i] != nreg[rep] && !close_coords(lat[i], lon[i], lat[rep], lon[rep], 0.58)) {
                    same_name = 0
                }
                if (same_name || close_coords(lat[i], lon[i], lat[rep], lon[rep], 0.58)) {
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

        if (best_c == gf_matched_c && gf_post != "" && o_pst == "" && (gf_nc == "" || gf_nc == nc[anc])) o_pst = gf_post

        # Fill missing attributes ONLY from members matching the anchor city (never mix Newark zh/postal into New York)
        for (k = 1; k <= m; k++) {
            if (cl_id[k] != best_c) continue
            i = valid[k]
            same_anc_city = (nc[anc] == "" || nc[i] == nc[anc])
            if (same_anc_city && (nreg[anc] == "" || nreg[i] == "" || nreg[i] == nreg[anc])) {
                if (o_reg == "" && reg[i] != "") o_reg = reg[i]
                if (o_cty == "" && cty[i] != "") o_cty = cty[i]
                if (o_pst == "" && pst[i] != "") o_pst = pst[i]
                if (o_rzh == "" && rzh[i] != "") o_rzh = rzh[i]
                if (o_czh == "" && czh[i] != "") o_czh = czh[i]
            }
            if (o_lat == "" && is_num_coord(lat[i], lon[i])) { o_lat = lat[i]; o_lon = lon[i] }
            if (o_tz  == "" && tz[i] != "")  o_tz = tz[i]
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

# Determine Native IP (1), Broadcast/Anycast IP (0), or Unverified (-1) strictly from
# authoritative 5-RIR delegation/RDAP/WHOIS records, active BGP Anycast prefix tables, and
# primary GeoIP consensus — never fabricates Native IP when registration or GeoIP data is missing.
# Args: <actual_cc> <rir_cc> <sub_reg_cc> <auth_status_chk> <bgp_anycast> [fallback_reg_cc]
resolve_is_native_ip() {
    local _cc="${1^^}" _rir_cc="${2^^}" _sub_cc="${3^^}" _auth_st="$4" _bgp_any="$5" _fb_reg="${6:-}"
    _fb_reg="${_fb_reg^^}"

    if [[ "${_auth_st^^}" == *"ANYCAST"* || "$_bgp_any" == "1" ]]; then
        printf '0'
        return 0
    fi
    [[ "$_sub_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && _sub_cc=""
    [[ "$_rir_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && _rir_cc=""
    [[ "$_fb_reg" =~ ^(EU|ZZ|XX|AP)$ ]] && _fb_reg=""
    [[ "$_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && _cc=""

    # Longest-prefix authoritative RIR registration wins: an officially registered child subnet
    # (RDAP/WHOIS inetnum/inet6num country) overrides parent LIR corporate headquarters country.
    local _eff_reg_cc="${_sub_cc:-${_rir_cc:-$_fb_reg}}"
    if [[ -z "$_eff_reg_cc" || -z "$_cc" ]]; then
        printf '%s' '-1'
        return 0
    fi
    if [[ "$_eff_reg_cc" != "$_cc" ]]; then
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
            res=$(curl -q -A "$UA_CHROME" --noproxy '' ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        elif [[ -n "${USE_NIC:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        else
            res=$(curl -q -A "$UA_CHROME" -fsSL --connect-timeout 4 --max-time "$tm" --retry 1 "$url" 2>/dev/null || true)
        fi
        [[ -n "$res" && "$res" == *"{"* ]] && printf '%s' "$res" || true
    }

    rir_fetch_raw() {
        local url="$1" tm="${2:-5}" res=""
        if [[ -n "${RAW_PROXY:-}" && -n "${PROXY_REMOTE:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" --noproxy '' ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        elif [[ -n "${USE_NIC:-}" ]]; then
            res=$(curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        else
            res=$(curl -q -A "$UA_CHROME" -fsSL --connect-timeout 3 --max-time "$tm" "$url" 2>/dev/null || true)
        fi
        [[ -n "$res" ]] && printf '%s' "$res" || true
    }

    _is_valid_rdap_obj() {
        local payload="$1"
        [[ -n "$payload" ]] && jq -e 'type == "object" and (has("errorCode") | not) and (has("handle") or has("startAddress") or has("endAddress") or has("startAutnum") or has("cidr0_cidrs") or has("port43") or has("entities"))' >/dev/null 2>&1 <<<"$payload"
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
        if ! _is_valid_rdap_obj "$rdap_ip"; then
            rdap_ip=$(rir_fetch "https://rdap.db.ripe.net/ip/${ip}" 8)
        fi
        _is_valid_rdap_obj "$rdap_ip" && printf '%s' "$rdap_ip" >"$sub_dir/rdap_ip_raw"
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

    local bgp_pfx="" cur_asn="" asn_confirmed_unassigned=0
    if [[ -s "$sub_dir/net_raw" ]]; then
        bgp_pfx=$(jq -r '.data.prefix // empty' <"$sub_dir/net_raw" 2>/dev/null || true)
        cur_asn=$(jq -r '.data.asns[0] // empty' <"$sub_dir/net_raw" 2>/dev/null || true)
        if [[ -z "$cur_asn" ]] && jq -e '.status == "ok" and (.data.asns | type == "array") and (.data.asns | length == 0)' <"$sub_dir/net_raw" >/dev/null 2>&1; then
            asn_confirmed_unassigned=1
        fi
    fi
    if [[ -z "$cur_asn" && -s "$sub_dir/whois_raw" ]]; then
        cur_asn=$(jq -r '[.data.irr_records[]?[]? | select((.key|ascii_downcase)=="origin") | (.value|tostring|sub("^(?i:AS)";""))][0] // empty' <"$sub_dir/whois_raw" 2>/dev/null || true)
    fi

    # Pre-parse Team Cymru DNS TXT before Wave 2 so Cymru-only ASNs still receive AS-name & RDAP autnum lookups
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
                    sub(/^[Aa][Ss]/, "", asn)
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
    cur_asn="${cur_asn#[Aa][Ss]}"
    [[ -z "$cur_asn" && "$cymru_asn" =~ ^[0-9]+$ ]] && cur_asn="$cymru_asn"
    [[ -n "$cur_asn" ]] && asn_confirmed_unassigned=0
    [[ -z "$bgp_pfx" && -n "$cymru_pfx" ]] && bgp_pfx="$cymru_pfx"

    # Extract chronological BGP hops covering the exact IP (preserving multi-month routing gaps)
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
              (.origin | tostring | sub("^(?i:AS)"; "")) as $asn |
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
                if (length > 0 and .[-1].asn == $item.asn and (ym($item.start) - ym(.[-1].end)) <= 1) then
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
                if (length > 0 and .[-1].asn == $item.asn and (ym($item.start) - ym(.[-1].end)) <= 1) then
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
            if ! _is_valid_rdap_obj "$rdap_as"; then
                rdap_as=$(rir_fetch "https://rdap.db.ripe.net/autnum/${cur_asn}" 8)
            fi
            _is_valid_rdap_obj "$rdap_as" && printf '%s' "$rdap_as" >"$sub_dir/rdap_as_raw"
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
                | sub("[[:space:]]+\\([A-Za-z0-9]+-[A-Za-z0-9-]+\\)$"; "")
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
                | sub("[[:space:]]+\\([A-Za-z0-9]+-[A-Za-z0-9-]+\\)$"; "")
                | sub("([[:space:]]*-[[:space:]]*|[[:space:]]+)(?i:RIPE NCC Role Handle|RIPE Admin|APNIC Admin|ARIN Admin|Role Handle|NOC Contact|Network Team|Technical Contact|Admin Contact|Abuse Contact|Administrator|Admin|NOC|Abuse|Role|Contact|Manager)$"; "")
                | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"");
            def ip4_int(s):
                (s | split(".") | map(tonumber? // -1)) as $o |
                if ($o | length) == 4 and ($o | all(. >= 0 and . <= 255)) then
                    ((($o[0] * 256 + $o[1]) * 256 + $o[2]) * 256 + $o[3])
                else -1 end;
            def hex_nibble(c):
                ("0123456789abcdef" | index(c));
            def hex4_bits(g):
                (("0000" + (g | ascii_downcase))[-4:]) as $h |
                [ range(0; 4) as $i | (hex_nibble($h[$i:($i+1)]) // 0) as $v |
                  ((($v / 8) | floor) % 2), ((($v / 4) | floor) % 2), ((($v / 2) | floor) % 2), ($v % 2)
                ] | map(tostring) | join("");
            def ip6_bits(s):
                (s | sub("%.*$"; "")) as $c |
                if ($c | contains(":")) | not then ""
                else
                    (if ($c | contains("::")) then
                        ($c | split("::")) as $p |
                        (if ($p[0] // "") == "" then [] else ($p[0] | split(":")) end) as $l |
                        (if ($p[1] // "") == "" then [] else ($p[1] | split(":")) end) as $r |
                        (8 - ($l | length) - ($r | length)) as $z |
                        if $z < 1 then [] else ($l + ([range(0; $z) | "0"]) + $r) end
                     else ($c | split(":")) end) as $gs |
                    if ($gs | length) == 8 then ($gs | map(hex4_bits(.)) | join("")) else "" end
                end;
            def range_to_v4_cidr($sa; $ea; $tv):
                (ip4_int($sa // "")) as $s1 |
                (ip4_int($ea // "")) as $s2 |
                if ($s1 >= 0 and $s2 >= $s1) then
                    if ($tv >= $s1 and $tv <= $s2) then
                        ($s2 - $s1 + 1) as $cnt |
                        ((($cnt | log) / (2 | log)) | round) as $lg |
                        if ($lg >= 0 and $lg <= 32 and (pow(2; $lg) == $cnt) and (($s1 % $cnt) == 0)) then
                            "\(($sa // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";""))/\(32 - $lg)"
                        else
                            "\(($sa // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"")) - \(($ea // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";""))"
                        end
                    else "__MISMATCH__" end
                else "" end;
            def range_to_v6_cidr($sa; $ea; $tb):
                (ip6_bits($sa // "")) as $sb1 |
                (ip6_bits($ea // "")) as $sb2 |
                if ($sb1 != "" and $sb2 != "") then
                    if ($tb != "" and $tb >= $sb1 and $tb <= $sb2) then
                        ([ range(0; 129) as $pl |
                           select(($sb1[0:$pl] == $sb2[0:$pl]) and
                                  ($pl == 128 or (($sb1[$pl:] | test("^0+$")) and ($sb2[$pl:] | test("^1+$"))))) |
                           $pl
                         ][0] // -1) as $pl6 |
                        if (($pl6 | type) == "number" and $pl6 >= 0) then
                            "\(($sa // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";""))/\($pl6)"
                        else
                            "\(($sa // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"")) - \(($ea // "") | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";""))"
                        end
                    else "__MISMATCH__" end
                else "" end;
            def match_cidr($cidrs; $target; $sa; $ea):
                ([ $cidrs[]? | select((.v4prefix != null or .v6prefix != null) and .length != null) ]) as $any_c |
                (ip4_int($target)) as $tv |
                if $tv >= 0 then
                    ([ $cidrs[]? | select(.v4prefix != null and .length != null) ]) as $v4c |
                    ([ $v4c[] |
                       (.length | tonumber? // -1) as $pl |
                       (ip4_int(.v4prefix)) as $sv |
                       select($pl >= 0 and $pl <= 32 and $sv >= 0) |
                       (pow(2; 32 - $pl)) as $sz |
                       select($tv >= $sv and $tv < ($sv + $sz)) |
                       { p: "\(.v4prefix)/\($pl)", l: $pl }
                     ] | sort_by(-.l)[0].p // null) as $hit4 |
                    if $hit4 != null then $hit4
                    elif ((($sa // "") | contains(":")) or (($ea // "") | contains(":"))) then "__MISMATCH__"
                    elif ($any_c | length) > 0 then
                        (range_to_v4_cidr($sa; $ea; $tv)) as $r4 |
                        if ($r4 != "" and $r4 != "__MISMATCH__") then $r4 else "__MISMATCH__" end
                    else range_to_v4_cidr($sa; $ea; $tv) end
                else
                    (ip6_bits($target)) as $tb |
                    ([ $cidrs[]? | select(.v6prefix != null and .length != null) ]) as $v6c |
                    ([ $v6c[] |
                       (.length | tonumber? // -1) as $pl |
                       (ip6_bits(.v6prefix)) as $sb |
                       select($tb != "" and $sb != "" and $pl >= 0 and $pl <= 128 and ($tb[0:$pl] == $sb[0:$pl])) |
                       { p: "\(.v6prefix)/\($pl)", l: $pl }
                     ] | sort_by(-.l)[0].p // null) as $hit6 |
                    if $hit6 != null then $hit6
                    elif ((ip4_int($sa // "") >= 0) or (ip4_int($ea // "") >= 0)) then "__MISMATCH__"
                    elif ($any_c | length) > 0 then
                        (range_to_v6_cidr($sa; $ea; $tb)) as $r6 |
                        if ($r6 != "" and $r6 != "__MISMATCH__") then $r6 else "__MISMATCH__" end
                    else range_to_v6_cidr($sa; $ea; $tb) end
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
            (match_cidr(.cidr0_cidrs // []; $qip; .startAddress; .endAddress)) as $rpfx |
            if $rpfx == "__MISMATCH__" then empty else
                "rdap_rir=" + $rrir,
                "rdap_pfx=" + $rpfx,
                "rdap_name=" + clean(.name),
                "rdap_type=" + clean(.type),
                "rdap_cc=" + (clean(.country) | ascii_upcase | if length == 2 then . else "" end),
                "rdap_org_strict=" + $t1,
                "rdap_org_admin=" + $t2,
                "rdap_ip_mnts=" + $mnts,
                "rdap_reg_date=" + $reg_d,
                "rdap_chg_date=" + $chg_d
            end
        ' <"$sub_dir/rdap_ip_raw" >"$sub_dir/rdap_ip" 2>/dev/null || true
    fi

    # 4. Parse authoritative RIR WHOIS & active-origin IRR route objects + Leasing Marketplaces
    if [[ -s "$sub_dir/whois_raw" ]]; then
        jq -r --arg ca "$cur_asn" --arg qip "$ip" '
            def clean(x):
                if x == null then ""
                else (x|tostring|gsub("&amp;"; "&")|gsub("[\r\n]"; " ")|sub("^[[:space:]]+";"")|sub("[[:space:]]+$";""))
                end;
            def detect_lease(m):
                (m | ascii_downcase) as $ml |
                if ($ml | test("netutils-mnt|ipxo|maint-as834([^0-9]|$)")) then "IPXO"
                elif ($ml | test("larus-mnt|mnt-larus|maint-larus")) then "LARUS"
                elif ($ml | test("interlir")) then "InterLIR"
                elif ($ml | test("heficed|kronos-mnt")) then "Heficed"
                elif ($ml | test("brander-mnt|brandergroup")) then "Brander Group"
                elif ($ml | test("hilco-mnt|ipv4global")) then "IPv4.Global"
                elif ($ml | test("daintycloud|alphainfo")) then "AlphaInfo"
                else "" end;
            def ip4_int(s):
                (s | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"") | split(".") | map(tonumber? // -1)) as $o |
                if ($o | length) == 4 and ($o | all(. >= 0 and . <= 255)) then
                    ((($o[0] * 256 + $o[1]) * 256 + $o[2]) * 256 + $o[3])
                else -1 end;
            def hex_nibble(c): ("0123456789abcdef" | index(c));
            def hex4_bits(g):
                (("0000" + (g | ascii_downcase))[-4:]) as $h |
                [ range(0; 4) as $i | (hex_nibble($h[$i:($i+1)]) // 0) as $v |
                  ((($v / 8) | floor) % 2), ((($v / 4) | floor) % 2), ((($v / 2) | floor) % 2), ($v % 2)
                ] | map(tostring) | join("");
            def ip6_bits(s):
                (s | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";"") | sub("%.*$"; "")) as $c |
                if ($c | contains(":")) | not then ""
                else
                    (if ($c | contains("::")) then
                        ($c | split("::")) as $p |
                        (if ($p[0] // "") == "" then [] else ($p[0] | split(":")) end) as $l |
                        (if ($p[1] // "") == "" then [] else ($p[1] | split(":")) end) as $r |
                        (8 - ($l | length) - ($r | length)) as $z |
                        if $z < 1 then [] else ($l + ([range(0; $z) | "0"]) + $r) end
                     else ($c | split(":")) end) as $gs |
                    if ($gs | length) == 8 then ($gs | map(hex4_bits(.)) | join("")) else "" end
                end;
            def match_one_spec(spec; tv; tb):
                (clean(spec)) as $sp |
                if ($sp | contains("/")) then
                    ($sp | split("/")) as $ab |
                    ($ab[1] | tonumber? // -1) as $pl |
                    if tv >= 0 and $pl >= 0 and $pl <= 32 then
                        (ip4_int($ab[0])) as $sv |
                        (pow(2; 32 - $pl)) as $sz |
                        if ($sv >= 0 and tv >= $sv and tv < ($sv + $sz)) then { p: "\($ab[0] | sub("^[[:space:]]+";""))/\($pl)", s: (1000 + $pl) } else null end
                    elif tb != "" and $pl >= 0 and $pl <= 128 then
                        (ip6_bits($ab[0])) as $sb |
                        if ($sb != "" and tb[0:$pl] == $sb[0:$pl]) then { p: "\($ab[0] | sub("^[[:space:]]+";""))/\($pl)", s: (1000 + $pl) } else null end
                    else null end
                elif (tv >= 0 and ($sp | contains("-"))) then
                    ($sp | split("-")) as $ab |
                    (ip4_int($ab[0])) as $s1 | (ip4_int($ab[1])) as $s2 |
                    if ($s1 >= 0 and $s2 >= $s1 and tv >= $s1 and tv <= $s2) then
                        ($s2 - $s1 + 1) as $cnt |
                        ((($cnt | log) / (2 | log)) | round) as $lg |
                        (if ($lg >= 0 and $lg <= 32 and (pow(2; $lg) == $cnt) and (($s1 % $cnt) == 0)) then
                            "\($ab[0] | sub("^[[:space:]]+";"") | sub("[[:space:]]+$";""))/\(32 - $lg)"
                         else $sp end) as $norm_p |
                        { p: $norm_p, s: (1000 + (32 - ((($cnt | log) / (2 | log))))) }
                    else null end
                else null end;
            def rec_match(rec; tv; tb):
                ([ rec[]? | select((.key|ascii_downcase) as $k | $k=="cidr" or $k=="inetnum" or $k=="inet6num" or $k=="netrange") |
                   (.value | tostring | split(","))[] | match_one_spec(.; tv; tb) | select(. != null)
                 ] | sort_by(-.s)[0] // null);
            (ip4_int($qip)) as $tv |
            (ip6_bits($qip)) as $tb |
            (.data.records // []) as $all_recs |
            ([ $all_recs[] | select(any(.[]; (.key|ascii_downcase) as $k | $k=="inetnum" or $k=="inet6num" or $k=="netrange" or $k=="cidr")) ]) as $net_recs |
            ([ range(0; $net_recs | length) as $idx |
               $net_recs[$idx] as $r |
               (rec_match($r; $tv; $tb)) as $m |
               { r: $r, idx: $idx, s: (if $m != null then $m.s else -1 end), mp: (if $m != null then $m.p else "" end) }
             ]) as $scored |
            (if ($scored | map(select(.s >= 0)) | length) > 0 then
                ($scored | map(select(.s >= 0)) | sort_by(.s, .idx)[-1])
             elif ($net_recs | length) == 0 and ($all_recs | length) > 0 then
                { r: $all_recs[-1], idx: 0, s: -1, mp: "" }
             else
                { r: [], idx: 0, s: -1, mp: "" }
             end) as $win |
            ($win.r) as $last |
            (if ($win.mp != "") then $win.mp
             else ([ $last[]? | select((.key|ascii_downcase) as $k | $k=="cidr" or $k=="inetnum" or $k=="inet6num") | .value | select(contains("/")) ][0] // "") end) as $wpfx |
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
            ([ $last[]? |
               (if ((.key|ascii_downcase) == "geofeed") then
                   (clean(.value) | capture("(?<u0>https://[A-Za-z0-9._~:/?#\\[\\]@!$&()*+,;=%-]+)"; "i") | .u0)
                elif ((.key|ascii_downcase) == "remarks") then
                   (clean(.value) | (capture("(?i:geofeed)[[:space:]:]+(?<u0>https://[A-Za-z0-9._~:/?#\\[\\]@!$&()*+,;=%-]+)") // capture("(?<u0>https://[A-Za-z0-9._~:/?#\\[\\]@!$&()*+,;=%-]+\\.(?:csv|txt))"; "i")) | .u0)
                else empty end)
             ][0] // "") as $wgf |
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
        echo "asn_unassigned=$asn_confirmed_unassigned"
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
    local resp r_ip ptr
    resp=$(curl_aux -fsS --max-time 5 "https://iplark.com/ipapi/public/ptr?ip=${ip}")
    if [[ -n "$resp" ]] && jq -e 'type == "object"' >/dev/null 2>&1 <<<"$resp"; then
        r_ip=$(jq -r '.ip // .query // .addr // empty' <<<"$resp")
        if [[ -n "$r_ip" ]] && ! same_canonical_ip "$r_ip" "$ip"; then
            return 0
        fi
        ptr=$(jq -r '.rdns // empty' <<<"$resp")
        if [[ -n "$ptr" && "$ptr" != "null" ]] && ! same_canonical_ip "$ptr" "$ip"; then
            printf 'ptr=%s\nptr_checked=1\n' "$ptr" >"$out"
        elif jq -e 'has("rdns")' >/dev/null 2>&1 <<<"$resp"; then
            printf 'ptr_checked=1\n' >"$out"
        fi
    fi
    return 0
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
    local r_ip
    r_ip=$(jq -r '.ip // empty' <<<"$resp")
    same_canonical_ip "$r_ip" "$ip" || return 0
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        def b1(v): if (v | type) == "boolean" then (v | tostring) else "" end;
        def bor(a; c):
            if (a == true or c == true) then "true"
            elif (a == false and c == false) then "false"
            else "" end;
        def bor3(a; c; d):
            if (a == true or c == true or d == true) then "true"
            elif (a == false and c == false and d == false) then "false"
            else "" end;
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
        "ptr_checked=" + (if has("hostname") then "1" else "" end),
        "proxy=" + bor(.security.is_proxy; .security.is_residential_proxy),
        "tor=" + bor(.security.is_tor; .security.is_tor_exit),
        "vpn=" + b1(.security.is_vpn),
        "srv=" + b1(.security.is_cloud_provider),
        "abuse=" + bor3(.security.is_abuser; .security.is_attacker; .security.is_threat)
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
        local score cc vpn tor srv pub_px web_px bot ext_bl proxy="" flat_html scam_ip=""
        flat_html=$(printf '%s' "$html" | tr '\r\n' '  ')
        scam_ip=$(printf '%s' "$flat_html" | sed -nE 's/.*"ip"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' | head -n 1)
        if [[ -z "$scam_ip" ]]; then
            local h1_txt h1_v4 h1_tok h1_cand
            h1_txt=$(printf '%s' "$flat_html" | sed -nE 's/.*<[hH]1[^>]*>(.*)<\/[hH]1>.*/\1/p' | sed -E 's/<[^>]+>/ /g' | head -n 1)
            h1_v4=$(printf '%s' "$h1_txt" | grep -oE '[0-9]{1,3}(\.[0-9]{1,3}){3}' | head -n 1 || true)
            if [[ -n "$h1_v4" && -n "$(canon_ip "$h1_v4")" ]]; then
                scam_ip="$h1_v4"
            else
                for h1_tok in $h1_txt; do
                    h1_cand=$(printf '%s' "$h1_tok" | sed -E 's/^[^A-Za-z0-9:]+//; s/^[Ii][Pp]([Vv][46])?://; s/^[^0-9A-Fa-f:]+//; s/[^0-9A-Fa-f:]+$//; s/([^:]):$/\1/')
                    if [[ -n "$(canon_ip "$h1_cand")" ]]; then
                        scam_ip="$h1_cand"
                        break
                    fi
                done
            fi
        fi
        if [[ -n "$scam_ip" ]] && ! same_canonical_ip "$scam_ip" "$ip"; then
            return 0
        fi
        score=$(printf '%s' "$flat_html" | sed -nE 's/.*"score"[[:space:]]*:[[:space:]]*"?([0-9]+(\.[0-9]+)?)"?([[:space:],}]|$).*/\1/p' | head -n 1)
        if [[ -z "$score" ]]; then
            score=$(printf '%s' "$flat_html" | sed -nE 's/.*Fraud Score:[[:space:]]*([0-9]+(\.[0-9]+)?)([^0-9A-Za-z._-]|$).*/\1/p' | head -n 1)
        fi
        score=$(norm_risk_score "$score")
        cc=$(printf '%s' "$flat_html" | sed -nE 's/.*<th>[[:space:]]*Country Code[[:space:]]*<\/th>[[:space:]]*<td[^>]*>[[:space:]]*([A-Za-z]{2})[[:space:]]*<\/td>.*/\1/p' | head -n 1 | tr '[:lower:]' '[:upper:]')

        extract_scam_row() {
            local label="$1" raw_td clean_td
            raw_td=$(printf '%s' "$flat_html" | sed -nE "s/.*<th>[[:space:]]*${label}[[:space:]]*<\\/th>[[:space:]]*<td[^>]*>([^<]*)<\\/td>.*/\\1/p" | head -n 1)
            clean_td=$(printf '%s' "${raw_td,,}" | sed -E 's/&nbsp;/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//')
            case "$clean_td" in
                yes|true) printf 'true' ;;
                no|false) printf 'false' ;;
                *)        printf '' ;;
            esac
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
        if [[ "$flat_html" =~ \"is_blacklisted_external\"[[:space:]]*:[[:space:]]*(true|false) ]]; then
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
    if [[ -z "$resp" ]] || ! jq -e '.data.ip or .country' >/dev/null 2>&1 <<<"$resp"; then
        resp=$(curl_aux -fsS --max-time 6 -A "$UA_CHROME" -H "Referer: https://ipinfo.io/" \
            "https://ipinfo.io/widget/demo/${ip}")
    fi
    if [[ -z "$resp" ]] || ! jq -e '.data.ip or .country' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    local r_ip
    r_ip=$(jq -r '.data.ip // .ip // empty' <<<"$resp")
    if [[ -n "$r_ip" ]] && ! same_canonical_ip "$r_ip" "$ip"; then
        return 0
    fi
    jq -r '
        def b(x): if x == null then "" else (x|tostring) end;
        def b1(x): if (x | type) == "boolean" then (x|tostring) else "" end;
        def s(x): if x == null then "" else (x|tostring|gsub("[\r\n|]"; " ")) end;
        (if (.data | type) == "object" then .data else . end) as $d |
        (($d.privacy | type) == "object") as $has_priv |
        (($d.loc // "") | split(",")) as $ll |
        (if ($d.asn | type) == "object" then ($d.asn.type // "") else "" end) as $at |
        (if ($d.company | type) == "object" then ($d.company.type // "") else "" end) as $ct |
        "cc=" + ($d.country // ""),
        "region=" + s($d.region),
        "city=" + s($d.city),
        "post=" + s($d.postal),
        "lat=" + (if ($ll|length) >= 2 then ($ll[0]|gsub("[[:space:]]";"")) else "" end),
        "lon=" + (if ($ll|length) >= 2 then ($ll[1]|gsub("[[:space:]]";"")) else "" end),
        "tz=" + s($d.timezone),
        "ctype=" + $ct,
        "utype=" + (
            if ($has_priv and $d.privacy.tor == true) then "tor"
            elif ($has_priv and $d.privacy.vpn == true) then "vpn"
            elif ($has_priv and ($d.privacy.proxy == true or $d.privacy.relay == true)) then "proxy"
            elif ($has_priv and $d.privacy.hosting == true) then "hosting"
            else $at end
        ),
        "proxy=" + (
            if ($has_priv | not) then ""
            elif ($d.privacy.proxy == true or $d.privacy.relay == true) then "true"
            elif ($d.privacy.proxy == false and $d.privacy.relay == false) then "false"
            else "" end
        ),
        "tor=" + (if $has_priv then b1($d.privacy.tor) else "" end),
        "vpn=" + (if $has_priv then b1($d.privacy.vpn) else "" end),
        "srv=" + (if $has_priv then b1($d.privacy.hosting) else "" end)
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
    local r_ip
    r_ip=$(jq -r '.ip // empty' <<<"$decoded")
    if [[ -n "$r_ip" ]] && ! same_canonical_ip "$r_ip" "$ip"; then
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
    local r_ip
    r_ip=$(jq -r '.ip // empty' <<<"$resp")
    same_canonical_ip "$r_ip" "$ip" || return 0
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
        "proxy=" + b(.risk.is_proxy),
        "tor=" + b(.risk.is_tor),
        "vpn=" + b(.risk.is_vpn),
        "srv=" + b(.risk.is_datacenter),
        "mobile=" + b(.risk.is_mobile),
        "ctype=" + (
            if (.risk | type) != "object" then ""
            elif .risk.is_datacenter == true then "hosting"
            elif .risk.is_mobile == true then "mobile"
            elif (.risk.is_vpn == true or .risk.is_proxy == true or .risk.is_tor == true) then "proxy"
            elif .risk.is_datacenter == false then "isp"
            else "" end
        )
    ' <<<"$resp" >"$out"
}

_extract_proxycheck_score() {
    local target_ip="$1" payload="$2"
    [[ -n "$payload" ]] || return 0
    jq -e '.status == "ok" or .status == "warning"' >/dev/null 2>&1 <<<"$payload" || return 0
    local target_c cand_k cand_v sc=""
    target_c=$(canon_ip "$target_ip")
    [[ -n "$target_c" ]] || return 0
    while IFS=$'\t' read -r cand_k cand_v; do
        [[ -z "$cand_k" ]] && continue
        if [[ "$(canon_ip "$cand_k")" == "$target_c" ]]; then
            sc=$(norm_risk_score "$cand_v")
            break
        fi
    done < <(
        jq -r '
            to_entries[]
            | select(.key != "status" and .key != "query_time" and .key != "message" and .key != "node" and (.value | type == "object"))
            | [.key, ((.value.detections.risk // .value.risk) // "" | tostring)]
            | @tsv
        ' <<<"$payload" 2>/dev/null || true
    )
    [[ -n "$sc" ]] && printf '%s' "$sc" || true
}

probe_db_proxycheck() {
    local stack="$1" ip="$2" out="$3"
    local resp="" sc=""
    resp=$(curl_s "$stack" "https://proxycheck.io/v3/${ip}" -fsS --max-time 7 -A "$UA_CHROME" 2>/dev/null || true)
    sc=$(_extract_proxycheck_score "$ip" "$resp")
    if [[ -z "$sc" ]]; then
        resp=$(curl_aux -fsS --max-time 7 -A "$UA_CHROME" "https://proxycheck.io/v3/${ip}")
        sc=$(_extract_proxycheck_score "$ip" "$resp")
    fi
    if [[ -z "$sc" ]]; then
        resp=$(curl_s "$stack" "https://proxycheck.io/v2/${ip}?vpn=3&asn=1&risk=2" -fsS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
        sc=$(_extract_proxycheck_score "$ip" "$resp")
    fi
    if [[ -z "$sc" ]]; then
        resp=$(curl_aux -fsS --max-time 6 -A "$UA_CHROME" "https://proxycheck.io/v2/${ip}?vpn=3&asn=1&risk=2")
        sc=$(_extract_proxycheck_score "$ip" "$resp")
    fi
    [[ -n "$sc" ]] && printf 'score=%s\n' "$sc" >"$out"
    return 0
}

probe_db_ipapi_com() {
    local ip="$1" out="$2"
    local resp
    resp=$(curl_aux -fsS --max-time 6 "http://ip-api.com/json/${ip}?fields=66846719")
    if [[ -z "$resp" ]] || ! jq -e '.status == "success"' >/dev/null 2>&1 <<<"$resp"; then
        return 0
    fi
    local r_ip
    r_ip=$(jq -r '.query // empty' <<<"$resp")
    if [[ -n "$r_ip" ]] && ! same_canonical_ip "$r_ip" "$ip"; then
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
        "ptr_checked=" + (if has("reverse") then "1" else "" end),
        "proxy=" + b(.proxy),
        "srv=" + b(.hosting),
        "mobile=" + b(.mobile),
        "utype=" + (
            if .hosting == true then "hosting"
            elif .proxy == true then "proxy"
            elif .mobile == true then "mobile"
            elif (.hosting == false and .proxy == false and .mobile == false) then "isp"
            else "" end
        )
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
    mth=$(check_dns_unlock_method "tiktok.com" "$stack")
    local resp meta code="" body reg="" rc=0
    resp=$(curl_s "$stack" "https://www.tiktok.com/" -sSL --max-time 10 -A "$UA_CHROME" \
        -w "\n_META_:%{http_code}" 2>/dev/null) || rc=$?
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    code="${meta#_META_:}"
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if ((rc == 28 || rc == 18)); then
        write_media_res "$out" "bad" "" ""
        return
    fi

    if [[ "$body" == *"Please wait..."* || -z "$body" || "$code" == "000" ]]; then
        rc=0
        resp=$(curl_s "$stack" "https://www.tiktok.com/explore" -sSL --max-time 10 -A "$UA_CHROME" \
            -w "\n_META_:%{http_code}" 2>/dev/null) || rc=$?
        meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
        code="${meta#_META_:}"
        body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    fi

    if [[ -z "$code" || "$code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$code" || "$code" == "000" ) && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$code" == "429" ]]; then
        write_media_res "$out" "limited" "" "$mth"
        return
    fi
    if [[ "$code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    if [[ "$code" == "200" ]]; then
        reg=$(printf '%s' "$body" | grep -oE '"region":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
        if [[ -n "$reg" ]]; then
            write_media_res "$out" "yes" "$reg" "$mth"
            return
        fi
    elif [[ "$code" != "200" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    rc=0
    resp=$(curl_s "$stack" "https://www.tiktok.com/" -sSL --compressed --max-time 10 -A "$UA_CHROME" \
        -H "Accept-Language: en" -w "\n_META_:%{http_code}" 2>/dev/null) || rc=$?
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    code="${meta#_META_:}"
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if ((rc == 28 || rc == 18)); then
        write_media_res "$out" "bad" "" ""
        return
    fi
    reg=""
    [[ "$code" == "200" ]] && reg=$(printf '%s' "$body" | grep -oE '"region":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
    if [[ "$code" == "200" && -n "$reg" ]]; then
        write_media_res "$out" "idc" "$reg" "$mth"
    elif [[ "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$code" == "429" ]]; then
        write_media_res "$out" "limited" "" "$mth"
    elif [[ "$code" == "200" ]] && [[ "${body,,}" == *"access denied"* || "${body,,}" == *"not available in your country"* || "${body,,}" == *"not available in your region"* ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_media_disney() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "disneyplus.com" "$stack")
    local auth="Bearer ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84"
    local dev_raw dev_code="" dev_resp assertion rc=0
    dev_raw=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/devices" -sS --max-time 10 \
        -A "$UA_CHROME" -X POST -H "authorization: $auth" \
        -H "content-type: application/json; charset=UTF-8" \
        -d '{"deviceFamily":"browser","applicationRuntime":"chrome","deviceProfile":"windows","attributes":{}}' \
        -w "\n_CODE_:%{http_code}" 2>/dev/null) || rc=$?
    dev_code=$(printf '%s\n' "$dev_raw" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    dev_resp=$(printf '%s' "$dev_raw" | sed '/^_CODE_:/d')
    if [[ -z "$dev_code" || "$dev_code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$dev_code" || "$dev_code" == "000" ) && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$dev_code" == "429" ]]; then
        write_media_res "$out" "limited" "" "$mth"
        return
    fi
    if [[ "$dev_code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$dev_code" == "403" || "$dev_code" == "451" || "$dev_resp" == *"403 ERROR"* || "$dev_resp" == *"forbidden-location"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    assertion=$(jq -r '.assertion // empty' <<<"$dev_resp" 2>/dev/null || true)
    if [[ -z "$assertion" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local tok_body="grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Atoken-exchange&latitude=0&longitude=0&platform=browser&subject_token=${assertion}&subject_token_type=urn%3Abamtech%3Aparams%3Aoauth%3Atoken-type%3Adevice"
    local tok_raw tok_code="" tok_resp tok_rc=0
    tok_raw=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/token" -sS --max-time 10 \
        -A "$UA_CHROME" -X POST -H "authorization: $auth" -d "$tok_body" \
        -w "\n_CODE_:%{http_code}" 2>/dev/null) || tok_rc=$?
    tok_code=$(printf '%s\n' "$tok_raw" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    tok_resp=$(printf '%s' "$tok_raw" | sed '/^_CODE_:/d')
    if [[ "$tok_code" == "429" && $tok_rc -ne 28 && $tok_rc -ne 18 ]]; then
        write_media_res "$out" "limited" "" "$mth"
        return
    fi
    if [[ -z "$tok_code" || "$tok_code" == "000" || "$tok_code" =~ ^5[0-9]{2}$ || $tok_rc -eq 28 || $tok_rc -eq 18 ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$tok_code" == "403" || "$tok_code" == "451" || "$tok_resp" == *"forbidden-location"* || "$tok_resp" == *"403 ERROR"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local refresh_tok
    refresh_tok=$(jq -r '.refresh_token // empty' <<<"$tok_resp" 2>/dev/null || true)
    if [[ -z "$refresh_tok" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local gql_payload
    gql_payload=$(printf '{"query":"mutation refreshToken($input: RefreshTokenInput!) { refreshToken(refreshToken: $input) { activeSession { sessionId } } }","variables":{"input":{"refreshToken":"%s"}}}' "$refresh_tok")
    local gql_raw gql_code="" gql_resp gql_rc=0
    gql_raw=$(curl_s "$stack" "https://disney.api.edge.bamgrid.com/graph/v1/device/graphql" -sSL --max-time 10 \
        -A "$UA_CHROME" -X POST \
        -H "authorization: ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/json" \
        -d "$gql_payload" -w "\n_CODE_:%{http_code}" 2>/dev/null) || gql_rc=$?
    gql_code=$(printf '%s\n' "$gql_raw" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    gql_resp=$(printf '%s' "$gql_raw" | sed '/^_CODE_:/d')
    if [[ -z "$gql_code" || "$gql_code" == "000" || "$gql_code" =~ ^5[0-9]{2}$ || $gql_rc -eq 28 || $gql_rc -eq 18 ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$gql_code" == "429" ]]; then
        write_media_res "$out" "limited" "" "$mth"
        return
    fi
    if [[ "$gql_code" == "403" || "$gql_code" == "451" || "$gql_resp" == *"forbidden-location"* ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    if [[ "$gql_code" != "200" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local reg sup
    reg=$(jq -r '.extensions.sdk.session.location.countryCode // empty' <<<"$gql_resp" 2>/dev/null || true)
    sup=$(jq -r 'if .extensions.sdk.session.inSupportedLocation == null then "" else (.extensions.sdk.session.inSupportedLocation|tostring) end' <<<"$gql_resp" 2>/dev/null || true)
    local eff_url
    eff_url=$(curl_s "$stack" "https://www.disneyplus.com/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{url_effective}' 2>/dev/null || true)

    if [[ -n "$reg" && "$eff_url" == *"unavailable"* ]]; then
        write_media_res "$out" "no" "$reg" ""
    elif [[ "$reg" == "JP" && "$sup" == "true" ]]; then
        write_media_res "$out" "yes" "JP" "$mth"
    elif [[ -n "$reg" && "$sup" == "true" ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif [[ -n "$reg" && "$sup" == "false" ]]; then
        write_media_res "$out" "pending" "$reg" "$mth"
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# Pure 3-state classifier for Netflix Original + Non-Original title responses (status|region|method|detail)
# Never defaults 000/5xx/captive-portal responses to unlocked US; requires positive HTTP 200 Netflix DOM evidence.
classify_netflix_probe() {
    local stack="$1" mth="$2" c1="${3:-000}" u1="$4" b1="$5" c2="${6:-000}" u2="$7" b2="$8" rc1="${9:-0}" rc2="${10:-0}"

    ((rc1 == 28 || rc1 == 18)) && c1="000"
    ((rc2 == 28 || rc2 == 18)) && c2="000"
    if [[ ( -z "$c1" || "$c1" == "000" ) && ( -z "$c2" || "$c2" == "000" ) ]]; then
        if [[ "$stack" == "6" && ( $rc1 -eq 6 || $rc1 -eq 7 || $rc1 -eq 0 ) && ( $rc2 -eq 6 || $rc2 -eq 7 || $rc2 -eq 0 ) ]]; then
            printf 'noipv6|||http_000\n'
        else
            printf 'bad|||http_000\n'
        fi
        return 0
    fi

    # Extract region from Netflix JSON context or localized redirect path (/gb/title/..., /jp-en/title/...)
    local reg=""
    reg=$(printf '%s\n%s' "$b2" "$b1" | sed -n 's/.*"id":"\([A-Za-z]\{2\}\)"[^}]*"countryName".*/\1/p' | head -n 1)
    if [[ -z "$reg" ]]; then
        reg=$(printf '%s\n%s' "$b2" "$b1" | grep -oE '"country"[[:space:]]*:[[:space:]]*"[A-Za-z]{2}"' | head -n 1 | grep -oE '[A-Za-z]{2}"$' | tr -d '"' || true)
    fi
    if [[ -z "$reg" ]]; then
        local cand_u
        for cand_u in "$u2" "$u1"; do
            if [[ "${cand_u,,}" =~ ^https?://(www\.)?netflix\.com/([a-z]{2})(-[a-z]+)?(/|$) ]]; then
                reg="${BASH_REMATCH[2]}"
                break
            fi
        done
    fi
    reg="${reg^^}"
    [[ "$reg" =~ ^(XX|ZZ|EU|AP)$ ]] && reg=""

    _nf_single_state() {
        local c="$1" u="$2" b="$3"
        [[ -z "$c" || "$c" == "000" ]] && { printf 'err'; return; }
        local ul="${u,,}" bl="${b,,}"
        if [[ -n "$u" ]] && ! [[ "$ul" =~ ^https?://([^/?#]+\.)?netflix\.com([/:?#]|$) ]]; then
            printf 'err'; return
        fi
        [[ "$c" == "429" ]] && { printf 'limited'; return; }
        [[ "$c" =~ ^5[0-9]{2}$ ]] && { printf 'err'; return; }
        if [[ "$c" == "403" || "$c" == "451" || "$ul" == *"notavailable"* || "$b" == *"NSEZ-403"* ]]; then
            printf 'hard_block'; return
        fi
        if [[ "$ul" =~ ^https?://([^/?#]+\.)?netflix\.com/([a-z]{2}(-[a-z]+)?/)?(login|signin)([/?#]|$) ]] || \
           [[ "$bl" == *'data-uia="login-page'* || "$bl" == *'data-uia="login-form'* || "$bl" == *'name="userloginid"'* || "$bl" == *'id="id_userloginid"'* ]]; then
            printf 'login'; return
        fi
        if [[ "$c" == "404" || "$b" == *"Oh no!"* || "$b" == *"Not Available"* || "$bl" == *"not available to watch"* || "$b" == *"page-404"* || "$b" == *"error-page"* ]]; then
            if [[ "$b" == *"netflix"* || "$b" == *"Netflix"* || "$b" == *"nsExp"* ]]; then
                printf 'title_miss'
            else
                printf 'err'
            fi
            return
        fi
        if [[ "$c" == "200" ]]; then
            if [[ -n "$u" ]] && ! [[ "$ul" =~ /(title|watch)/[0-9]+ ]]; then
                printf 'err'; return
            fi
            if [[ "$b" == *"nsExp"* || "$b" == *"reactContext"* || "$b" == *"netflix.com/watch"* || \
                  "$b" == *'"videoId"'* || "$b" == *'"titleId"'* || "$b" == *"Watch "* ]]; then
                printf 'ok'; return
            fi
        fi
        printf 'err'
    }

    local s1 s2
    s1=$(_nf_single_state "$c1" "$u1" "$b1")
    s2=$(_nf_single_state "$c2" "$u2" "$b2")

    if [[ "$s2" == "ok" ]]; then
        printf 'yes|%s|%s|http_200\n' "$reg" "$mth"
    elif [[ "$s1" == "ok" && ( "$s2" == "title_miss" || "$s2" == "hard_block" ) ]]; then
        printf 'org|%s|%s|originals_only\n' "$reg" "$mth"
    elif [[ "$s1" == "ok" && "$s2" == "limited" ]]; then
        printf 'limited|%s|%s|http_429\n' "$reg" "$mth"
    elif [[ "$s1" == "ok" && ( "$s2" == "err" || "$s2" == "login" ) ]]; then
        printf 'bad|%s||lic_probe_err\n' "$reg"
    elif [[ "$s1" == "title_miss" && "$s2" == "title_miss" ]]; then
        [[ "$reg" == "CN" ]] && printf 'cn|CN||catalog_miss\n' || printf 'no|%s||catalog_miss\n' "$reg"
    elif [[ "$s1" == "login" || "$s2" == "login" ]]; then
        printf 'bad|%s||login_redirect\n' "$reg"
    elif [[ "$s1" == "limited" || "$s2" == "limited" ]]; then
        printf 'limited|%s||http_429\n' "$reg"
    elif [[ "$s1" == "hard_block" || "$s2" == "hard_block" ]]; then
        [[ "$reg" == "CN" ]] && printf 'cn|CN||blocked\n' || printf 'no|%s||blocked\n' "$reg"
    else
        printf 'bad|%s||http_%s_%s\n' "$reg" "${c1:-000}" "${c2:-000}"
    fi
}

probe_media_netflix() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.netflix.com")" ]]; then
        write_media_res "$out" "noipv6" "" "" "no_aaaa"
        return 0
    fi
    local mth
    mth=$(check_dns_unlock_method "www.netflix.com" "$stack")
    local f1="${out}.1" f2="${out}.2" rc1_f="${out}.rc1" rc2_f="${out}.rc2"
    (
        local rc=0
        curl_s "$stack" "https://www.netflix.com/title/80057281" -sSL --compressed --max-time 10 \
            -A "$UA_CHROME" -H "Accept-Language: en-US,en;q=0.9" \
            -w "\n_META_:%{http_code}|%{url_effective}" >"$f1" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc1_f"
    ) &
    (
        local rc=0
        curl_s "$stack" "https://www.netflix.com/title/70143836" -sSL --compressed --max-time 10 \
            -A "$UA_CHROME" -H "Accept-Language: en-US,en;q=0.9" \
            -w "\n_META_:%{http_code}|%{url_effective}" >"$f2" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc2_f"
    ) &
    wait

    local raw1="" raw2="" m1="" m2="" c1="000" u1="" b1="" c2="000" u2="" b2="" rc1=0 rc2=0
    [[ -f "$f1" ]] && raw1=$(cat "$f1")
    [[ -f "$f2" ]] && raw2=$(cat "$f2")
    [[ -f "$rc1_f" ]] && rc1=$(cat "$rc1_f")
    [[ -f "$rc2_f" ]] && rc2=$(cat "$rc2_f")
    rm -f "$f1" "$f2" "$rc1_f" "$rc2_f"

    m1=$(printf '%s\n' "$raw1" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$m1" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        c1="${BASH_REMATCH[1]}"; u1="${BASH_REMATCH[2]}"
    fi
    b1=$(printf '%s' "$raw1" | sed '/^_META_:/d')

    m2=$(printf '%s\n' "$raw2" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$m2" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        c2="${BASH_REMATCH[1]}"; u2="${BASH_REMATCH[2]}"
    fi
    b2=$(printf '%s' "$raw2" | sed '/^_META_:/d')

    # Retry licensed non-original title once if Original succeeded (200) while licensed title hit transient 000/5xx
    if [[ "$c1" == "200" && ( "$c2" == "000" || "$c2" =~ ^5[0-9]{2}$ ) ]]; then
        rc2=0
        raw2=$(curl_s "$stack" "https://www.netflix.com/title/70143836" -sSL --compressed --max-time 8 \
            -A "$UA_CHROME" -H "Accept-Language: en-US,en;q=0.9" \
            -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc2=$?
        m2=$(printf '%s\n' "$raw2" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
        if [[ "$m2" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
            c2="${BASH_REMATCH[1]}"; u2="${BASH_REMATCH[2]}"
        fi
        b2=$(printf '%s' "$raw2" | sed '/^_META_:/d')
    fi

    local st="" reg="" out_mth="" det=""
    IFS='|' read -r st reg out_mth det <<<"$(classify_netflix_probe "$stack" "$mth" "$c1" "$u1" "$b1" "$c2" "$u2" "$b2" "$rc1" "$rc2")"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$det"
}

probe_media_youtube() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.youtube.com" "$stack")
    local yt_ck="CONSENT=YES+cb.20220301-11-p0.en+FX+700; SOCS=CAISHAgBEhJnd3NfMjAyNDA1MTUtMF9SQzIaAmVuIAEaBgiAo_2xBg"
    local resp meta code="" url="" body rc=0
    resp=$(curl_s "$stack" "https://www.youtube.com/premium" -sSL --max-time 10 -A "$UA_CHROME" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -b "$yt_ck" -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc=$?
    meta=$(printf '%s\n' "$resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        url="${BASH_REMATCH[2]}"
    else
        code="${meta#_META_:}"
    fi
    body=$(printf '%s' "$resp" | sed '/^_META_:/d')
    if [[ -z "$code" || "$code" == "000" || -z "$body" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$code" || "$code" == "000" ) && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local url_lc="${url,,}"
    if [[ -n "$url_lc" ]] && ! [[ "$url_lc" =~ ^https?://([^/?#]+\.)?(youtube\.com|google\.com|google\.cn)([/:?#]|$) ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$url_lc" == *"accounts.google."* || "$url_lc" == *"/servicelogin"* ]] || \
       grep -qiE '<title>[^<]*Sign in' <<<"$body"; then
        write_media_res "$out" "bad" "" ""
        return
    fi

    if [[ "$body" == *"www.google.cn"* || "$url_lc" == *"google.cn"* ]]; then
        write_media_res "$out" "cn" "CN" ""
        return
    fi
    local reg
    reg=$(printf '%s' "$body" | grep -oE '"(INNERTUBE_CONTEXT_GL|contentRegion)":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
    if [[ "$url_lc" == *"google.com/sorry"* || "$body" == *"google.com/sorry"* || "$body" == *"g-recaptcha"* ]]; then
        write_media_res "$out" "captcha" "$reg" ""
    elif [[ "$code" == "429" ]]; then
        write_media_res "$out" "limited" "$reg" ""
    elif [[ "$code" == "200" && "$body" == *"Premium is not available in your country"* ]]; then
        write_media_res "$out" "noprem" "$reg" ""
    elif [[ "$code" == "200" ]] && [[ "$body" == *"ytInitialData"* || "$body" == *"INNERTUBE_API_KEY"* || "$body" == *"ad-free"* ]] && \
         [[ "$body" == *"YouTube Premium"* || "$body" == *"ad-free"* ]]; then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif [[ "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "$reg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# Pure classifier for Amazon Prime Video storefront HTTP response (returns: status|region|method|detail)
# Handles DVWebNode/Fogg ATVServiceRestricted roadblocks (/servicerestricted), legacy isServiceRestricted,
# sanctioned/suspended territories, Amazon bot CAPTCHA / AWS WAF challenges, CloudFront 5xx, and off-site redirects.
classify_amazon_pv_response() {
    local stack="$1" mth="$2" code="${3:-000}" eff_url="$4" hdr_f="$5" body_f="$6" rc="${7:-6}"

    if [[ -z "$code" || "$code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$code" || "$code" == "000" ) && ( $rc -eq 6 || $rc -eq 7 ) ]] && printf 'noipv6|||http_000\n' || printf 'bad|||http_000\n'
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
        reg=$(LC_ALL=C grep -oE '\\?["'\'']?currentTerritory\\?["'\'']?[[:space:]]*:[[:space:]]*\\?["'\''][A-Za-z]{2}\\?["'\'']' "$body_f" 2>/dev/null \
            | head -n 1 | grep -oE '[A-Za-z]{2}\\?["'\'']$' | tr -d '\\"'\''' || true)
        reg="${reg^^}"
        [[ "$reg" == "UK" ]] && reg="GB"
        [[ "$reg" =~ ^(XX|ZZ|EU|AP)$ ]] && reg=""
    fi

    # 0. Upstream 5xx server error takes precedence over any residual body tokens
    if [[ "$code" =~ ^5[0-9]{2}$ ]]; then
        printf 'bad|%s||http_%s\n' "$reg" "$code"
        return 0
    fi

    # 1. Amazon automated-access CAPTCHA / AWS WAF JS or CAPTCHA challenge
    if [[ "$waf_act" == *"captcha"* || "$waf_act" == *"challenge"* || "$code" == "202" ]] || \
       { [[ -n "$body_f" && -s "$body_f" ]] && LC_ALL=C grep -qiE 'api-services-support@amazon\.com|/errors/validateCaptcha|opfcaptcha\.amazon\.com|awsWafCookieDomainList|gokuProps' "$body_f" 2>/dev/null; }; then
        printf 'captcha|%s||amazon_waf\n' "$reg"
        return 0
    fi
    if [[ "$code" == "429" ]]; then
        printf 'limited|%s||http_429\n' "$reg"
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
    #    - Followed URL path segment /servicerestricted or /service-restricted (e.g. /region/eu/ServiceRestricted)
    #    - Modern DVWebNode/Fogg pageType='ATVServiceRestricted' / subPageType='ServiceRestricted' / ATVGeoRestricted
    #    - Escaped or unescaped route name/path/template service-restricted(-roadblock) or /*/servicerestricted
    #    - Legacy isServiceRestricted / isGeoRestricted: true / !0 or explicit roadblock heading copy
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
        if [[ "${path_only,,}" =~ (^|/)(service[-_]?restricted|georestricted)(/|$) ]] && ! [[ "$code" =~ ^5[0-9]{2}$ ]]; then
            is_restricted=1
        fi
    fi
    if ((is_restricted == 0)) && [[ -n "$body_f" && -s "$body_f" ]]; then
        if LC_ALL=C grep -qiE "(sub)?pageType['\"\\\\=[:space:]:]+(ATV)?(Service|Geo)Restricted|\\\\?[\"']name\\\\?[\"'][[:space:]]*:[[:space:]]*\\\\?[\"']service-restricted(-roadblock)?\\\\?[\"']|\\\\?[\"']path\\\\?[\"'][[:space:]]*:[[:space:]]*\\\\?[\"'](/[a-z0-9/_-]+)?/service[-_]?restricted/?\\\\?[\"']|\\\\?[\"']template(Name)?\\\\?[\"'][[:space:]]*:[[:space:]]*\\\\?[\"'][^\"'\\\\]*service[-_]?restricted|\\\\?[\"']?(isServiceRestricted|isGeoRestricted|serviceRestricted)\\\\?[\"']?[[:space:]]*[:=][[:space:]]*(true|!0)([^A-Za-z0-9_]|$)|Service area restriction|Prime Video is not available in your (location|country|region)|This service is unavailable in your (country|region|location)|service-restricted-roadblock|atv-service-restricted" "$body_f" 2>/dev/null; then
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

    # 5. Maintenance / outage pages take precedence over residual territory context
    if LC_ALL=C grep -qiE 'Website Temporarily Unavailable|Service Unavailable' "$body_f" 2>/dev/null; then
        printf 'bad|||pv_unavailable\n'
        return 0
    fi

    # 6. Embargoed / officially suspended Prime Video territories guard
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

    printf 'bad|||missing_territory\n'
}

probe_media_amazon() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.primevideo.com")" ]]; then
        write_media_res "$out" "noipv6" "" "" "no_aaaa"
        return 0
    fi
    local mth
    mth=$(check_dns_unlock_method "www.primevideo.com" "$stack")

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
    if [[ ( -z "$code" || "$code" == "000" ) && "$stack" == "6" && ( $rc -eq 6 || $rc -eq 7 ) ]]; then
        st="noipv6"; reg=""; out_mth=""; det="no_aaaa"
    else
        IFS='|' read -r st reg out_mth det <<<"$(classify_amazon_pv_response "$stack" "$mth" "$code" "$eff_url" "$hdr_f" "$body_f" "$rc")"
    fi
    rm -f "$hdr_f" "$body_f"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$det"
}

probe_media_spotify() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.spotify.com" "$stack")
    local raw meta code="" eff_url="" body="" rc=0
    raw=$(curl_s "$stack" "https://www.spotify.com/signup" -sSL --compressed --max-time 10 -A "$UA_CHROME" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc=$?
    meta=$(printf '%s\n' "$raw" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        code="${BASH_REMATCH[1]}"
        eff_url="${BASH_REMATCH[2]}"
    fi
    body=$(printf '%s' "$raw" | sed '/^_META_:/d')
    if [[ -z "$code" || "$code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$code" || "$code" == "000" ) && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$code" == "429" ]]; then
        write_media_res "$out" "limited" "" "$mth"
        return
    fi
    if [[ "$code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    local eff_lc="${eff_url,,}"
    if [[ -n "$eff_lc" ]] && ! [[ "$eff_lc" =~ ^https?://([^/?#]+\.)?spotify\.com([/:?#]|$) ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$eff_lc" == *"why-not-available"* || "$eff_lc" == *"/int/signup"* || "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    local reg=""
    if [[ "$eff_lc" =~ spotify\.com/([a-z]{2})(-[a-z]{2,4})?/signup ]]; then
        reg="${BASH_REMATCH[1]^^}"
        [[ "$reg" == "UK" ]] && reg="GB"
        [[ "$reg" == "IN" && "$eff_lc" == *"/int/"* ]] && reg=""
    fi
    if [[ -z "$reg" && -n "$body" ]]; then
        reg=$(printf '%s' "$body" | grep -oiE '"(market|userCountry)"[[:space:]]*:[[:space:]]*"[A-Za-z]{2}"' | head -n 1 | grep -oE '[A-Za-z]{2}"$' | tr -d '"' | tr '[:lower:]' '[:upper:]' || true)
        [[ "$reg" == "UK" ]] && reg="GB"
        [[ "$reg" =~ ^(XX|ZZ|EU|AP)$ ]] && reg=""
    fi
    if [[ "$code" == "200" && "$eff_lc" == *"/signup"* ]] && [[ "${body,,}" == *"spotify"* ]] && \
       ! grep -qiE '(<title>|<title>[^<]*[^A-Za-z])(Sign[[:space:]-]*in|Log[[:space:]-]*in)(</title>|[^A-Za-z<][^<]*</title>)' <<<"$body"; then
        write_media_res "$out" "yes" "$reg" "$mth"
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_media_reddit() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "www.reddit.com" "$stack")
    local -a extra_res=()
    if [[ "$stack" == "6" && -z "$RAW_PROXY" ]]; then
        local v6_ip
        v6_ip=$(resolve_aaaa "www.reddit.com")
        if [[ -n "$v6_ip" ]]; then
            extra_res=(--resolve "www.reddit.com:443:[${v6_ip}]")
        fi
    fi

    # Use TLS 1.3 + HTTP/2 matching Chrome 159 JA4 fingerprint so Fastly does not false-flag clean IPs
    local home_raw home_meta home_c="" home_u="" home_b="" chat_resp chat_meta chat_c="" chat_u="" html reg="" rc_h=0 rc_c=0
    home_raw=$(curl_s "$stack" "https://www.reddit.com/" -sSL --http2 --tlsv1.3 --compressed --max-time 8 \
        "${extra_res[@]}" -A "$UA_CHROME" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none" -H "Sec-Fetch-User: ?1" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc_h=$?
    home_meta=$(printf '%s\n' "$home_raw" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$home_meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        home_c="${BASH_REMATCH[1]}"; home_u="${BASH_REMATCH[2]}"
    fi
    if [[ -z "$home_c" || "$home_c" == "000" ]]; then
        rc_h=0
        home_raw=$(curl_s "$stack" "https://www.reddit.com/" -sSL --compressed --max-time 8 \
            "${extra_res[@]}" -A "$UA_CHROME" -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc_h=$?
        home_meta=$(printf '%s\n' "$home_raw" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
        if [[ "$home_meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
            home_c="${BASH_REMATCH[1]}"; home_u="${BASH_REMATCH[2]}"
        fi
    fi
    home_b=$(printf '%s' "$home_raw" | sed '/^_META_:/d')

    chat_resp=$(curl_s "$stack" "https://www.reddit.com/svc/shreddit/reddit-chat" -sSL --http2 --tlsv1.3 --compressed --max-time 8 \
        "${extra_res[@]}" -A "$UA_CHROME" \
        -H "Accept: */*" -H "Accept-Language: en-US,en;q=0.9" \
        -H "Referer: https://www.reddit.com/" -H "Origin: https://www.reddit.com" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: empty" -H "Sec-Fetch-Mode: cors" -H "Sec-Fetch-Site: same-origin" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc_c=$?
    chat_meta=$(printf '%s\n' "$chat_resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$chat_meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        chat_c="${BASH_REMATCH[1]}"; chat_u="${BASH_REMATCH[2]}"
    fi
    if [[ -z "$chat_c" || "$chat_c" == "000" ]]; then
        rc_c=0
        chat_resp=$(curl_s "$stack" "https://www.reddit.com/svc/shreddit/reddit-chat" -sSL --compressed --max-time 8 \
            "${extra_res[@]}" -A "$UA_CHROME" -H "Referer: https://www.reddit.com/" -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || rc_c=$?
        chat_meta=$(printf '%s\n' "$chat_resp" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
        if [[ "$chat_meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
            chat_c="${BASH_REMATCH[1]}"; chat_u="${BASH_REMATCH[2]}"
        fi
    fi
    ((rc_h == 28 || rc_h == 18)) && home_c="000"
    ((rc_c == 28 || rc_c == 18)) && chat_c="000"
    html=$(printf '%s' "$chat_resp" | sed '/^_META_:/d')
    reg=$(printf '%s\n%s' "$html" "$home_b" | grep -oE 'country="[A-Z]{2}"' | head -n 1 | cut -d'"' -f2 || true)

    local home_ok=0 chat_ok=0
    if [[ "$home_c" == "200" ]] && { [[ -z "$home_u" ]] || [[ "${home_u,,}" =~ ^https?://([^/?#]+\.)?reddit\.com([/:?#]|$) ]]; } && \
       [[ "${home_b,,}" == *"shreddit"* || "${home_b,,}" == *"reddit"* ]] && ! [[ "${home_u,,}" == *"/login"* ]]; then
        home_ok=1
    fi
    if [[ "$chat_c" == "200" ]] && { [[ -z "$chat_u" ]] || [[ "${chat_u,,}" =~ ^https?://([^/?#]+\.)?reddit\.com([/:?#]|$) ]]; } && \
       [[ "${html,,}" == *"shreddit"* || "${html,,}" == *"reddit"* || -n "$reg" ]] && ! [[ "${chat_u,,}" == *"/login"* ]]; then
        chat_ok=1
    fi

    if ((home_ok == 1 && chat_ok == 1)); then
        write_media_res "$out" "yes" "$reg" "$mth"
    elif ((home_ok == 1 || chat_ok == 1)); then
        write_media_res "$out" "limited" "$reg" "$mth"
    elif [[ "$home_c" == "429" || "$chat_c" == "429" ]]; then
        write_media_res "$out" "limited" "$reg" "$mth"
    elif [[ "$home_c" == "403" || "$chat_c" == "403" || "$home_c" == "451" || "$chat_c" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ ( -z "$home_c" || "$home_c" == "000" ) && ( -z "$chat_c" || "$chat_c" == "000" ) && "$stack" == "6" && ( $rc_h -eq 6 || $rc_h -eq 7 ) ]]; then
        write_media_res "$out" "noipv6" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# ----------------------------- AI & Search Probes -----------------------------
# Pure 3-state classifier for ChatGPT Web Compliance API + iOS App Gateway (status|region|method|detail)
# Rejects HTTP 5xx / 000 / Cloudflare challenges instead of defaulting non-keyword error pages to yes.
classify_chatgpt_probe() {
    local stack="$1" mth="$2" cc="${3^^}" c1="${4:-000}" b1="$5" c2="${6:-000}" b2="$7" rc1="${8:-0}" rc2="${9:-0}"
    [[ "$cc" =~ ^(XX|ZZ|T1)$ ]] && cc=""

    _cgpt_ep_state() {
        local c="$1" b="$2" mode="$3"
        [[ -z "$c" || "$c" == "000" ]] && { printf 'err'; return; }
        local bl="${b,,}"
        if [[ "$c" =~ ^(403|503)$ ]] && [[ "$bl" == *"just a moment..."* || "$b" == *"__cf_chl_"* || "$b" == *"/cdn-cgi/challenge-platform/"* || "$bl" == *"attention required! | cloudflare"* ]]; then
            printf 'captcha'; return
        fi
        if [[ "$c" =~ ^5[0-9]{2}$ ]]; then
            printf 'err'; return
        fi
        if [[ "$bl" == *"unsupported_country"* || "$bl" == *"not available in your country"* || "$bl" == *"unable to load site"* || "$bl" == *"disallowed_isp"* || "$bl" == *"connected to a disallowed"* ]]; then
            printf 'block'; return
        fi
        if [[ "$mode" == "app" ]] && { [[ "$b" == *"VPN"* ]] || [[ "$bl" =~ something[[:space:]]+went[[:space:]]+wrong.*(vpn|proxy|isp) ]]; }; then
            printf 'block'; return
        fi
        if [[ "$c" == "429" || "$bl" == *'"rate_limit"'* || "$bl" == *"too many requests"* ]]; then
            printf 'limited'; return
        fi
        if [[ "$c" == "403" || "$c" == "451" ]]; then
            printf 'block'; return
        fi
        local b_trim="${b#"${b%%[![:space:]]*}"}"
        if [[ "$mode" == "web" ]]; then
            if [[ "$b_trim" == "{"* ]]; then
                if [[ "$c" == "200" ]] && jq -e 'type == "object" and ((has("cookie_consent_required") and (.cookie_consent_required | type == "boolean")) or (has("need_cookie_consent") and (.need_cookie_consent | type == "boolean")))' <<<"$b" >/dev/null 2>&1; then
                    printf 'ok'; return
                fi
                if [[ "$c" == "401" ]] && jq -e 'type == "object" and (has("error") or has("detail"))' <<<"$b" >/dev/null 2>&1; then
                    printf 'ok'; return
                fi
            fi
        else
            if [[ "$b_trim" == "{"* ]]; then
                local j_info="" j_ok="0" j_st="" j_err="" j_known="0"
                j_info=$(jq -r 'if type == "object" then [
                    "1",
                    (.status // "" | tostring | ascii_downcase),
                    ((.error.code // .code // .error.type // "") | tostring | ascii_downcase),
                    (if (has("status") or has("detail") or has("error") or has("message")) then "1" else "0" end)
                ] | join("|") else "0|||0" end' <<<"$b" 2>/dev/null || echo "0|||0")
                IFS='|' read -r j_ok j_st j_err j_known <<<"$j_info"
                if [[ "$j_st" == *"unsupported"* || "$j_st" == *"block"* || "$j_st" == *"disallow"* || \
                      "$j_err" == *"unsupported"* || "$j_err" == *"block"* || "$j_err" == *"disallow"* ]]; then
                    printf 'block'; return
                fi
                if [[ "$j_st" == *"maintenance"* || "$j_st" == *"outage"* ]]; then
                    printf 'err'; return
                fi
                if [[ "$c" =~ ^(200|401|404)$ && "$j_ok" == "1" && "$j_known" == "1" ]]; then
                    printf 'ok'; return
                fi
            elif [[ "$c" == "404" && "$bl" == *"not found"* && "$bl" != *"<html"* ]]; then
                printf 'ok'; return
            fi
        fi
        printf 'err'
    }

    ((rc1 == 28 || rc1 == 18)) && c1="000"
    ((rc2 == 28 || rc2 == 18)) && c2="000"
    local web_st app_st b1_lc="${b1,,}" b2_lc="${b2,,}" b2_status=""
    web_st=$(_cgpt_ep_state "$c1" "$b1" "web")
    app_st=$(_cgpt_ep_state "$c2" "$b2" "app")
    local b2_trim="${b2#"${b2%%[![:space:]]*}"}"
    if [[ "$b2_trim" == "{"* ]]; then
        b2_status=$(jq -r 'if type == "object" then (.status // "" | tostring | ascii_downcase) else "" end' <<<"$b2" 2>/dev/null || true)
    fi

    if [[ "$web_st" == "err" && "$app_st" == "err" ]]; then
        if [[ "$stack" == "6" && ( -z "$c1" || "$c1" == "000" ) && ( -z "$c2" || "$c2" == "000" ) && -z "$cc" && ( $rc1 -eq 6 || $rc1 -eq 7 || $rc1 -eq 0 ) ]]; then
            printf 'noipv6|||http_000\n'
        else
            printf 'bad|%s||http_%s_%s\n' "$cc" "${c1:-000}" "${c2:-000}"
        fi
        return 0
    fi

    if [[ "$b1_lc" == *"unsupported_country"* || "$b1_lc" == *"not available in your country"* || "$b1_lc" == *"unsupported_region"* || \
          "$b2_lc" == *"unsupported_country"* || "$b2_lc" == *"not available in your country"* || "$b2_lc" == *"unsupported_region"* ]]; then
        [[ "$cc" == "CN" ]] && printf 'cn|CN||unsupported_region\n' || printf 'no|%s||unsupported_region\n' "$cc"
        return 0
    fi

    case "$cc" in
        CN)
            printf 'cn|CN||unsupported_region\n'; return 0 ;;
        HK|MO|RU|BY|IR|KP|SY|CU)
            printf 'no|%s||unsupported_region\n' "$cc"; return 0 ;;
    esac

    if [[ "$web_st" == "ok" && "$app_st" == "ok" ]]; then
        printf 'yes|%s|%s|http_200\n' "$cc" "$mth"
    elif [[ "$web_st" == "ok" && ( "$app_st" == "block" || "$app_st" == "captcha" ) ]]; then
        printf 'web|%s|%s|app_restricted\n' "$cc" "$mth"
    elif [[ "$app_st" == "ok" && ( "$web_st" == "block" || "$web_st" == "captcha" ) ]]; then
        # server_status/v1 is a non-geo-gated pre-auth plane; do not let it override a blocked web compliance gate
        if [[ "$b2_status" == "normal" ]]; then
            if [[ "$web_st" == "captcha" ]]; then
                printf 'captcha|%s||cf_challenge\n' "$cc"
            else
                [[ "$cc" == "CN" ]] && printf 'cn|CN||blocked\n' || printf 'no|%s||blocked\n' "$cc"
            fi
        else
            printf 'app|%s|%s|web_restricted\n' "$cc" "$mth"
        fi
    elif [[ "$web_st" == "err" && "$app_st" == "ok" && "$b2_status" == "normal" ]]; then
        printf 'bad|%s||http_%s_%s\n' "$cc" "${c1:-000}" "${c2:-000}"
    elif [[ "$web_st" == "ok" || "$app_st" == "ok" ]]; then
        printf 'limited|%s|%s|partial_ok\n' "$cc" "$mth"
    elif [[ "$web_st" == "limited" || "$app_st" == "limited" ]]; then
        printf 'limited|%s||http_429\n' "$cc"
    elif [[ "$web_st" == "captcha" || "$app_st" == "captcha" ]]; then
        printf 'captcha|%s||cf_challenge\n' "$cc"
    else
        [[ "$cc" == "CN" ]] && printf 'cn|CN||blocked\n' || printf 'no|%s||blocked\n' "$cc"
    fi
}

probe_ai_chatgpt() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "chatgpt.com" "$stack")
    local ua_ios="ChatGPT/1.2024.352 (iOS 18.2; iPhone16,2; build 12345)"
    local f1="${out}.1" f2="${out}.2" ft="${out}.tr" rc1_f="${out}.rc1" rc2_f="${out}.rc2"
    (
        local rc=0
        curl_s "$stack" "https://api.openai.com/compliance/cookie_requirements" -sS --max-time 10 \
            -A "$UA_CHROME" -H "authorization: Bearer null" \
            -H "origin: https://platform.openai.com" -H "referer: https://platform.openai.com/" \
            -w "\n_CODE_:%{http_code}" >"$f1" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc1_f"
    ) &
    (
        local rc=0
        curl_s "$stack" "https://ios.chat.openai.com/public-api/mobile/server_status/v1" -sS --max-time 10 -A "$ua_ios" \
            -w "\n_CODE_:%{http_code}" >"$f2" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc2_f"
    ) &
    (
        curl_s "$stack" "https://chatgpt.com/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" >"$ft" 2>/dev/null || true
    ) &
    wait

    local raw1="" raw2="" trace="" c1="000" b1="" c2="000" b2="" cc="" rc1=0 rc2=0
    [[ -f "$f1" ]] && raw1=$(cat "$f1")
    [[ -f "$f2" ]] && raw2=$(cat "$f2")
    [[ -f "$ft" ]] && trace=$(cat "$ft")
    [[ -f "$rc1_f" ]] && rc1=$(cat "$rc1_f")
    [[ -f "$rc2_f" ]] && rc2=$(cat "$rc2_f")
    rm -f "$f1" "$f2" "$ft" "$rc1_f" "$rc2_f"

    c1=$(printf '%s\n' "$raw1" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    b1=$(printf '%s' "$raw1" | sed '/^_CODE_:/d')
    c2=$(printf '%s\n' "$raw2" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    b2=$(printf '%s' "$raw2" | sed '/^_CODE_:/d')
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1 | tr -d '\r')

    local st="" reg="" out_mth="" det=""
    IFS='|' read -r st reg out_mth det <<<"$(classify_chatgpt_probe "$stack" "$mth" "$cc" "$c1" "$b1" "$c2" "$b2" "$rc1" "$rc2")"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$det"
}

probe_ai_claude() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "claude.ai" "$stack")
    local api_res api_code api_body web_url trace cc rc=0
    api_res=$(curl_s "$stack" "https://api.anthropic.com/v1/messages" -sS --max-time 8 -A "$UA_CHROME" -w "\n_CODE_:%{http_code}" 2>/dev/null) || rc=$?
    api_code=$(printf '%s\n' "$api_res" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    api_body=$(printf '%s' "$api_res" | sed '/^_CODE_:/d')
    web_url=$(curl_s "$stack" "https://claude.ai/" -sL -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{url_effective}' 2>/dev/null || true)
    trace=$(curl_s "$stack" "https://claude.ai/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1 | tr -d '\r')
    cc="${cc^^}"
    [[ "$cc" =~ ^(XX|ZZ|T1)$ ]] && cc=""

    if [[ -z "$api_code" || "$api_code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$api_code" || "$api_code" == "000" ) && -z "$cc" && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "$cc" ""
        return
    fi
    if [[ "$api_code" == "429" ]]; then
        write_media_res "$out" "limited" "$cc" "$mth"
        return
    fi
    if [[ "$api_code" =~ ^(403|503)$ ]] && [[ "${api_body,,}" == *"just a moment..."* || "$api_body" == *"__cf_chl_"* || "$api_body" == *"/cdn-cgi/challenge-platform/"* ]]; then
        write_media_res "$out" "captcha" "$cc" ""
        return
    fi
    if [[ "$api_code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "$cc" ""
        return
    fi
    if [[ "$web_url" == *"app-unavailable-in-region"* ]] || { [[ "${api_body,,}" == *"forbidden"* ]] && [[ "$api_code" == "403" ]]; }; then
        [[ "$cc" == "CN" ]] && write_media_res "$out" "cn" "CN" "" || write_media_res "$out" "no" "$cc" ""
        return
    fi
    case "$cc" in
        CN) write_media_res "$out" "cn" "CN" ""; return ;;
        HK|MO|RU|BY|IR|KP|SY|CU) write_media_res "$out" "no" "$cc" ""; return ;;
    esac
    if [[ "$api_code" == "405" || "$api_code" == "401" || "$api_code" == "400" ]] && \
       jq -e 'type == "object" and (.type == "error" or (.error | type == "object")) and (((.error.type // "") | ascii_downcase) | IN("invalid_request_error", "authentication_error", "not_found_error", "method_not_allowed"))' <<<"$api_body" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ "$api_code" == "403" || "$api_code" == "451" ]]; then
        write_media_res "$out" "no" "$cc" ""
    else
        write_media_res "$out" "bad" "$cc" ""
    fi
}

# Pure 3-state classifier for Gemini batchexecute RPC + /app HTTP response (status|region|method|loc_str)
# Requires genuine gemini.google.com 200/RPC evidence; never lets google.com homepage footer fake unlock on 000/5xx.
classify_gemini_probe() {
    local stack="$1" mth="$2" cc="${3^^}" loc_str="$4" has_k4="${5:-0}" app_code="${6:-000}" app_url="$7" app_body="$8" raw_k4="$9" app_rc="${10:-0}"

    ((app_rc == 28 || app_rc == 18)) && app_code="000"
    if [[ -z "$app_code" || "$app_code" == "000" ]]; then
        if [[ "$has_k4" != "1" && "$stack" == "6" && ( $app_rc -eq 6 || $app_rc -eq 7 ) ]]; then
            printf 'noipv6|||\n'
        elif [[ "$has_k4" == "1" ]]; then
            printf 'bad|%s||%s\n' "$cc" "$loc_str"
        else
            printf 'bad|||\n'
        fi
        return 0
    fi

    if [[ "$app_code" =~ ^5[0-9]{2}$ ]]; then
        printf 'bad|%s||%s\n' "$cc" "$loc_str"
        return 0
    fi
    if [[ "$cc" == "CN" || "$app_url" == *"google.cn"* ]]; then
        printf 'cn|CN||%s\n' "$loc_str"
        return 0
    fi
    if [[ "$app_url" == *"google.com/sorry"* || "$raw_k4" == *"google.com/sorry"* || "$app_body" == *"g-recaptcha"* ]]; then
        printf 'captcha|%s||%s\n' "$cc" "$loc_str"
        return 0
    fi
    if [[ "$app_code" == "429" ]]; then
        printf 'limited|%s||%s\n' "$cc" "$loc_str"
        return 0
    fi
    if [[ "$app_url" == *"/faq"* || "$app_url" == *"unavailable"* || "$app_url" == *"support.google.com"* || \
          "$app_code" == "403" || "$app_code" == "451" || \
          "${app_body,,}" == *"gemini isn't currently supported in your country"* || \
          "${app_body,,}" == *"gemini is not currently supported in your country"* ]]; then
        printf 'no|%s||%s\n' "$cc" "$loc_str"
        return 0
    fi
    case "$cc" in
        HK|MO|RU|BY|IR|KP|SY|CU)
            printf 'no|%s||%s\n' "$cc" "$loc_str"
            return 0 ;;
    esac
    local app_url_lc="${app_url,,}"
    if [[ -n "$app_url_lc" ]] && ! [[ "$app_url_lc" =~ ^https?://([^/?#]+\.)?google\.com([/:?#]|$) ]]; then
        printf 'bad|||offsite_redirect\n'
        return 0
    fi
    if [[ "$app_url_lc" == *"accounts.google."* || "$app_url_lc" == *"/servicelogin"* ]] || \
       grep -qiE '<title>[^<]*Sign in' <<<"$app_body"; then
        if [[ "$has_k4" != "1" ]]; then
            printf 'bad|%s||%s\n' "$cc" "$loc_str"
            return 0
        fi
    fi

    local app_ok=0
    if [[ "$app_code" == "200" && "$app_url_lc" != *"consent.google."* && "$app_url_lc" != *"accounts.google."* ]] && \
       [[ "$app_body" == *"BardChatUi"* ]]; then
        app_ok=1
    fi
    if ((app_ok == 1)); then
        printf 'yes|%s|%s|%s\n' "$cc" "$mth" "$loc_str"
    else
        printf 'bad|%s||%s\n' "$cc" "$loc_str"
    fi
}

probe_ai_gemini() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "gemini.google.com" "$stack")
    local consent_ck="CONSENT=YES+cb.20220301-11-p0.en+FX+700; SOCS=CAISHAgBEhJnd3NfMjAyNDA1MTUtMF9SQzIaAmVuIAEaBgiAo_2xBg"
    local k4_f="${out}.k4" k4_rc_f="${out}.k4rc" app_f="${out}.app" rc_f="${out}.rc"

    (
        local krc=0
        curl_s "$stack" "https://gemini.google.com/_/BardChatUi/data/batchexecute?rpcids=K4WWud&hl=en" \
            -sS --max-time 10 -A "$UA_CHROME" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -b "$consent_ck" \
            --data-urlencode 'f.req=[[["K4WWud","[[0],[\"en-US\"]]",null,"generic"]]]' \
            -w "\n_CODE_:%{http_code}" >"$k4_f" 2>/dev/null || krc=$?
        printf '%d' "$krc" >"$k4_rc_f"
    ) &
    (
        local rc=0
        curl_s "$stack" "https://gemini.google.com/app?hl=en" \
            -sSL --max-time 10 -A "$UA_CHROME" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -b "$consent_ck" \
            -w "\n_CODE_:%{http_code}|_URL_:%{url_effective}" >"$app_f" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc_f"
    ) &
    wait

    local raw="" k4_code="" k4_body="" k4_rc=0 app_raw="" kline="" has_k4=0 loc_str="" cc="" a3="" app_meta="" app_code="000" app_url="" app_body="" app_rc=0
    [[ -f "$k4_f" ]] && raw=$(cat "$k4_f")
    [[ -f "$k4_rc_f" ]] && k4_rc=$(cat "$k4_rc_f")
    [[ -f "$app_f" ]] && app_raw=$(cat "$app_f")
    [[ -f "$rc_f" ]] && app_rc=$(cat "$rc_f")
    rm -f "$k4_f" "$k4_rc_f" "$app_f" "$rc_f"

    if [[ -n "$raw" ]] && ((k4_rc != 28 && k4_rc != 18)); then
        k4_code=$(printf '%s\n' "$raw" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
        k4_body=$(printf '%s' "$raw" | sed '/^_CODE_:/d')
        if [[ -z "$k4_code" || "$k4_code" == "200" ]]; then
            kline=$(printf '%s\n' "$k4_body" | grep '"K4WWud"' | head -n 1 || true)
            if [[ -n "$kline" ]]; then
                if jq -e '.[] | select(.[0]=="wrb.fr" and .[1]=="K4WWud" and (.[2] | type == "string") and ((.[2] | fromjson? | type) == "array") and ((.[2] | fromjson? | length) > 0))' <<<"$kline" >/dev/null 2>&1; then
                    has_k4=1
                    loc_str=$(printf '%s' "$kline" | jq -r '.[] | select(.[0]=="wrb.fr" and .[1]=="K4WWud") | .[2] | fromjson | .[0][0] // empty' 2>/dev/null | head -n 1 || true)
                    if [[ -z "$loc_str" ]]; then
                        loc_str=$(printf '%s' "$kline" | sed -n 's/.*\[\[\\"\([^\\"]*\)\\",\\"SWML_DESCRIPTION.*/\1/p' | head -n 1)
                    fi
                fi
            fi
        fi
    fi

    if [[ -n "$app_raw" ]]; then
        app_meta=$(printf '%s\n' "$app_raw" | grep '^_CODE_:' | tail -n 1 | tr -d '\r' || true)
        if [[ "$app_meta" =~ ^_CODE_:([0-9]+)\|_URL_:(.*)$ ]]; then
            app_code="${BASH_REMATCH[1]}"
            app_url="${BASH_REMATCH[2]}"
        fi
        app_body=$(printf '%s' "$app_raw" | sed '/^_CODE_:/d')
        [[ "$app_code" == "200" ]] && a3=$(printf '%s' "$app_body" | grep -oE ',2,1,200,"[A-Z]{3}"' | head -n 1 | cut -d'"' -f2 || true)
    fi

    local cc_loc="" cc_a3=""
    [[ -n "$loc_str" ]] && cc_loc=$(country_name_to_iso2 "$loc_str")
    [[ -n "$a3" ]] && cc_a3=$(iso3_to_iso2 "$a3")
    cc="${cc_loc:-$cc_a3}"

    # Only supplement missing geo display from google.com when gemini.google.com actually responded positively
    if [[ -z "$loc_str" && -z "$cc" ]] && [[ $has_k4 -eq 1 || ( "$app_code" == "200" && "$app_body" == *"BardChatUi"* ) ]]; then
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

    local st="" reg="" out_mth="" out_loc=""
    IFS='|' read -r st reg out_mth out_loc <<<"$(classify_gemini_probe "$stack" "$mth" "$cc" "$loc_str" "$has_k4" "$app_code" "$app_url" "$app_body" "$raw" "$app_rc")"
    write_media_res "$out" "$st" "$reg" "$out_mth" "$out_loc"
}

probe_ai_grok() {
    local stack="$1" out="$2"
    local mth
    mth=$(check_dns_unlock_method "grok.com" "$stack")
    local api_raw api_code="" api_body="" trace cc="" rc=0
    api_raw=$(curl_s "$stack" "https://api.x.ai/v1/models" -sS --max-time 8 -A "$UA_CHROME" -w "\n_CODE_:%{http_code}" 2>/dev/null) || rc=$?
    api_code=$(printf '%s\n' "$api_raw" | sed -n 's/^_CODE_:\([0-9]*\).*/\1/p' | tail -n 1)
    api_body=$(printf '%s' "$api_raw" | sed '/^_CODE_:/d')
    trace=$(curl_s "$stack" "https://grok.com/cdn-cgi/trace" -sS --max-time 6 -A "$UA_CHROME" 2>/dev/null || true)
    cc=$(printf '%s\n' "$trace" | sed -n 's/^loc=//p' | head -n 1 | tr -d '\r')
    cc="${cc^^}"
    [[ "$cc" =~ ^(XX|ZZ|T1)$ ]] && cc=""

    if [[ -z "$api_code" || "$api_code" == "000" || $rc -eq 28 || $rc -eq 18 ]]; then
        [[ "$stack" == "6" && ( -z "$api_code" || "$api_code" == "000" ) && -z "$cc" && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
        return
    fi
    if [[ "$api_code" == "429" ]]; then
        write_media_res "$out" "limited" "$cc" "$mth"
        return
    fi
    if [[ "$api_code" =~ ^(403|503)$ ]] && [[ "${api_body,,}" == *"just a moment..."* || "$api_body" == *"__cf_chl_"* || "$api_body" == *"/cdn-cgi/challenge-platform/"* ]]; then
        write_media_res "$out" "captcha" "$cc" ""
        return
    fi
    if [[ "$api_code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "$cc" ""
        return
    fi
    case "$cc" in
        CN) write_media_res "$out" "cn" "CN" ""; return ;;
        RU|BY|IR|KP|SY|CU) write_media_res "$out" "no" "$cc" ""; return ;;
    esac
    if [[ "$api_code" == "200" ]] && jq -e 'type == "object" and (.data | type) == "array"' <<<"$api_body" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ "$api_code" == "401" || "$api_code" == "400" ]] && \
         jq -e 'type == "object" and ((((.error | if type == "object" then (.message // .type // "") else (. // "") end) | tostring) + " " + ((.code // "") | tostring)) | ascii_downcase | (test("api[-_ ]?key|unauthorized|authentication|authorization|bearer|x-api-key|unauthenticated|missing credentials") and (test("unavailable|internal|gateway|timeout|50[0-9]|invalid parameter") | not)))' <<<"$api_body" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "$cc" "$mth"
    elif [[ "$api_code" == "403" || "$api_code" == "451" ]]; then
        write_media_res "$out" "no" "$cc" ""
    else
        write_media_res "$out" "bad" "$cc" ""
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

# Extract Meta GeoIP country code
extract_meta_geo_cc() {
    local html="$1" geo_blocked="${2:-0}"
    [[ -n "$html" ]] || return 0
    local ads_cc="" def_cc=""
    ads_cc=$(printf '%s' "$html" \
        | grep -oE '"AdsCurrentUser",\[\],\{[^}]*"countryCode":"[A-Z]{2}"' \
        | head -n 1 | grep -oE '[A-Z]{2}"$' | tr -d '"' || true)
    def_cc=$(printf '%s' "$html" \
        | grep -oE '"defaultCountry":"[A-Z]{2}"' \
        | head -n 1 | grep -oE '[A-Z]{2}"$' | tr -d '"' || true)
    if ((geo_blocked == 1)) && [[ -n "$def_cc" && "$def_cc" != "$ads_cc" ]]; then
        case "$def_cc" in
            CN|HK|MO|RU|BY|IR|KP|SY|CU|MM)
                case "$ads_cc" in
                    CN|HK|MO|RU|BY|IR|KP|SY|CU|MM) ;;
                    *) printf '%s' "$def_cc"; return 0 ;;
                esac ;;
        esac
    fi
    printf '%s' "${ads_cc:-$def_cc}"
}

# Pure classifier for Meta AI unlock & Meta Geo probe (returns: st|reg|mth|ext)
classify_meta_ai_probe() {
    local stack="$1" mth="$2" fb_cc="$3" gql_code="$4" gql_body="$5" ai_code="$6" ai_body="$7" rc1="${8:-6}" rc2="${9:-6}"

    ((rc1 == 28 || rc1 == 18)) && gql_code="000"
    ((rc2 == 28 || rc2 == 18)) && ai_code="000"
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

    local ssr_allowed="" ssr_tos_cc="" ssr_geo_blocked=0 ssr_reason=""
    if [[ "$ai_code" == "200" && -n "$ai_body" ]]; then
        ssr_allowed=$(printf '%s' "$ai_body" | grep -oE '\\?"isAllowed\\?":(true|false)' | head -n 1 | grep -oE '(true|false)' || true)
        ssr_reason=$(printf '%s' "$ai_body" | grep -oE '\\?"blockReason\\?":\\?"[A-Za-z0-9_]+\\?"' | head -n 1 | sed -E 's/.*://; s/[\\"]//g' || true)
        ssr_tos_cc=$(printf '%s' "$ai_body" | grep -oE '\\?"isAllowed\\?":(true|false),\\?"blockReason\\?":[^,]+,\\?"tosRegion\\?":\\?"[A-Z]{2,3}\\?"' | head -n 1 | grep -oE '[A-Z]{2,3}\\?"$' | tr -d '\\"' || true)
        [[ "$ssr_tos_cc" == "UK" ]] && ssr_tos_cc="GB"
        [[ "$ssr_tos_cc" == "EU" || "$ssr_tos_cc" == "ROW" ]] && ssr_tos_cc=""
        if [[ "$ai_body" == *"AbraGeoBlockedErrorRoot"* || "${ai_body,,}" == *"not yet available in your country"* ]]; then
            ssr_geo_blocked=1
        elif [[ "$ssr_allowed" == "false" ]] && ! [[ "${ssr_reason^^}" =~ ^(LOGIN_REQUIRED|AUTH_REQUIRED|UNAUTHENTICATED)$ ]]; then
            ssr_geo_blocked=1
        fi
    fi

    local tos_cc="${gql_tos_cc:-$ssr_tos_cc}"
    local meta_cc=""
    if [[ "$gql_verdict" == "allowed" ]]; then
        if [[ -n "$gql_tos_cc" ]]; then
            meta_cc="$gql_tos_cc"
        elif [[ -n "$fb_cc" ]]; then
            case "$fb_cc" in
                CN|MO|RU|BY|IR|KP|SY|CU|MM) meta_cc="" ;;
                *) meta_cc="$fb_cc" ;;
            esac
        else
            meta_cc="$ssr_tos_cc"
        fi
        printf 'yes|%s|%s|%s\n' "$meta_cc" "$mth" "$meta_cc"
        return 0
    fi

    meta_cc="${fb_cc:-$tos_cc}"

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

    if [[ ( -z "$gql_code" || "$gql_code" == "000" ) && ( -z "$ai_code" || "$ai_code" == "000" ) ]]; then
        if [[ "$stack" == "6" && -z "$meta_cc" && ( $rc1 -eq 6 || $rc1 -eq 7 ) && ( $rc2 -eq 6 || $rc2 -eq 7 ) ]]; then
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

    if [[ "$meta_cc" == "CN" ]]; then
        printf 'cn|CN||CN\n'
        return 0
    fi
    case "$meta_cc" in
        MO|RU|BY|IR|KP|SY|CU|MM)
            printf 'no|%s||%s\n' "$meta_cc" "$meta_cc"
            return 0 ;;
    esac

    if [[ "$ai_code" == "200" && "$ssr_allowed" == "true" ]]; then
        [[ -n "$ssr_tos_cc" ]] && meta_cc="$ssr_tos_cc"
        printf 'yes|%s|%s|%s\n' "$meta_cc" "$mth" "$meta_cc"
    elif [[ "$ai_code" == "200" && "$ssr_allowed" != "false" && ( "$ai_body" == *"KadabraRootContainer"* || "$ai_body" == *"AbraRoot"* ) ]]; then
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
    mth=$(check_dns_unlock_method "www.meta.ai" "$stack")
    local default_qid="d5ff0463f8b75bb1fef52160099fcd8c"
    local gql_f="${out}.gql" ai_f="${out}.ai" fb_f="${out}.fb" rc1_f="${out}.rc1" rc2_f="${out}.rc2"

    _fetch_meta_ai_graphql() {
        local qid="$1" dst="$2" rcf="${3:-}" rc=0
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
            -w "\n%{http_code}" >"$dst" 2>/dev/null || rc=$?
        [[ -n "$rcf" ]] && printf '%d' "$rc" >"$rcf"
        return 0
    }

    (
        _fetch_meta_ai_graphql "$default_qid" "$gql_f" "$rc1_f"
    ) &
    (
        local rc=0
        curl_s "$stack" "https://www.meta.ai/" -sSL --max-time 10 -A "Twitterbot/1.0" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" \
            -w "\n%{http_code}" >"$ai_f" 2>/dev/null || rc=$?
        printf '%d' "$rc" >"$rc2_f"
    ) &
    (
        curl_s "$stack" "https://www.facebook.com/ads/library/" -sSL --compressed --max-time 10 \
            -A "facebookexternalhit/1.1" \
            -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
            -H "Accept-Language: en-US,en;q=0.9" >"$fb_f" 2>/dev/null || true
    ) &
    wait

    local gql_resp="" resp="" fb_body="" gql_code="" gql_body="" code="" body="" fb_cc="" rc1=0 rc2=0
    [[ -f "$gql_f" ]] && gql_resp=$(cat "$gql_f")
    [[ -f "$ai_f" ]] && resp=$(cat "$ai_f")
    [[ -f "$fb_f" ]] && fb_body=$(cat "$fb_f")
    [[ -f "$rc1_f" ]] && rc1=$(cat "$rc1_f")
    [[ -f "$rc2_f" ]] && rc2=$(cat "$rc2_f")
    rm -f "$gql_f" "$ai_f" "$fb_f" "$rc1_f" "$rc2_f"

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

    local is_gql_blk=0
    if [[ "${gql_body,,}" == *"geo_restricted"* || "${gql_body,,}" == *"geo_blocked"* || \
          "${gql_body,,}" == *"country_blocked"* || "${gql_body,,}" == *"region_blocked"* ]]; then
        is_gql_blk=1
    fi
    fb_cc=$(extract_meta_geo_cc "$fb_body" "$is_gql_blk")

    local verdict="" st="" reg="" out_mth="" ext=""
    verdict=$(classify_meta_ai_probe "$stack" "$mth" "$fb_cc" "$gql_code" "$gql_body" "$code" "$body" "$rc1" "$rc2")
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
    if [[ $sorry_hdr -eq 1 || "$loc_lc" == *"/sorry/"* || "$loc_lc" == *"/sorry?"* ]] || \
       { [[ -s "$body_f" ]] && grep -qiE 'id="captcha-form"|class="g-recaptcha"|action="[^"]*/sorry/|unusual traffic from your computer|<title>[[:space:]]*Sorry\.\.\.' "$body_f" 2>/dev/null; }; then
        printf 'captcha|%s|google_sorry\n' "$reg"
        return 0
    fi
    if [[ "$code" == "429" ]]; then
        printf 'limited|%s|http_429\n' "$reg"
        return 0
    fi

    if [[ "$loc_lc" =~ ^https?://([^/]+\.)?(google\.cn|g\.cn)(/|\?|$) || "$loc_lc" == *"pref=hkredirect"* ]] || \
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

    if [[ "$code" == "200" && -s "$body_f" ]]; then
        if grep -qiE '<title>[[:space:]]*Sign in([[:space:]]*-[[:space:]]*Google Accounts)?[[:space:]]*</title>|accounts\.google\.com/ServiceLogin' "$body_f" 2>/dev/null; then
            printf 'bad|%s|google_login\n' "$reg"
            return 0
        fi
        if grep -qiE '<title>[^<]*Google|httpservice/retry/enablejs|name="q"|id="search"' "$body_f" 2>/dev/null; then
            printf 'pass|%s|http_200\n' "$reg"
            return 0
        fi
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

    if ((rc == 28 || rc == 18)); then
        rm -f "$hdr_f" "$body_f"
        write_media_res "$out" "bad" "" "" "http_timeout"
        return 0
    fi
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
        if ((rc == 28 || rc == 18)); then
            st="bad"; det="http_timeout"
        else
            local reg2=""
            IFS='|' read -r st reg2 det <<<"$(classify_google_web_response "$code" "$hdr_f" "$body_f")"
            [[ -n "$reg2" ]] && reg="$reg2"
        fi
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
    local n_total=$# n_pass=0 n_chal=0 n_blk=0 n_hit=0 item v c _
    for item in "$@"; do
        [[ -z "$item" ]] && continue
        IFS='|' read -r v c _ <<<"$item"
        [[ -z "$cf_colo" && -n "$c" ]] && cf_colo="$c"
        case "$v" in
            pass)      ((++n_pass)) ;;
            challenge) ((++n_chal)) ;;
            block)     ((++n_blk)) ;;
        esac
    done
    n_hit=$((n_chal + n_blk))

    # On 5-zone probes, a single responding zone with 4 transport errors lacks multi-site quorum
    if ((n_total >= 4 && (n_pass + n_hit) < 2)); then
        printf 'bad|||insufficient_quorum\n'
        return 0
    fi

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
            if ((t_rc == 28 || t_rc == 18)); then
                printf 'err||http_timeout|%d\n' "$t_rc" >"$r_f"
            else
                printf '%s|%d\n' "$(classify_cf_waf_response "$t_code" "$h_f" "$b_f")" "$t_rc" >"$r_f"
            fi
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
            [[ "$rc_part" =~ ^(6|7)$ ]] && ((++unreach6_fails))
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
    local wiki_url="https://en.wikipedia.org/w/api.php?action=query&list=blocks%7Cglobalblocks&bkip=${ip}&bgip=${ip}&bgprop=target%7Creason%7Crange&format=json"
    local resp="" rc=0
    resp=$(curl_s "$stack" "$wiki_url" \
        -fsS --max-time 7 -A "$UA_PASTE" 2>/dev/null) || rc=$?
    if ((rc == 28 || rc == 18)); then
        write_media_res "$out" "bad" "" "" ""
        return 0
    fi
    if [[ -z "$resp" ]] || ! jq -e '(.query.blocks | type == "array") and (.query.globalblocks | type == "array") and (.query.blocks | all(type == "object")) and (.query.globalblocks | all(type == "object"))' >/dev/null 2>&1 <<<"$resp"; then
        local rc_aux=0
        resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -fsS --max-time 7 -A "$UA_PASTE" \
            "$wiki_url" 2>/dev/null) || rc_aux=$?
        ((rc_aux == 28 || rc_aux == 18)) && resp=""
    fi
    if [[ -z "$resp" ]] || ! jq -e '(.query.blocks | type == "array") and (.query.globalblocks | type == "array") and (.query.blocks | all(type == "object")) and (.query.globalblocks | all(type == "object"))' >/dev/null 2>&1 <<<"$resp"; then
        [[ "$stack" == "6" && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" "" || write_media_res "$out" "bad" "" "" ""
        return 0
    fi
    local blk_cnt="" reason=""
    IFS=$'\t' read -r blk_cnt reason < <(
        jq -r '[
            ((.query.blocks | length) + (.query.globalblocks | length)),
            ((.query.globalblocks[0].reason // .query.blocks[0].reason // "") | gsub("[\r\n|\t]"; " "))
        ] | @tsv' <<<"$resp" 2>/dev/null || echo ""
    )
    if [[ ! "$blk_cnt" =~ ^[0-9]+$ ]]; then
        write_media_res "$out" "bad" "" "" ""
    elif ((blk_cnt > 0)); then
        reason=$(mask_inline_ips "$reason")
        write_media_res "$out" "ro_edit" "" "" "${reason:0:64}"
    else
        write_media_res "$out" "pass" "" "" "unblocked"
    fi
}

# ==============================================================================
# Stage 3: Smart Regional Streaming Unlock Probes (Repaired & Curated)
# ==============================================================================

reg_fetch() {
    local stack="$1" url="$2"
    shift 2
    REG_CODE="000"
    REG_URL=""
    REG_BODY=""
    REG_RC=0
    local raw="" meta=""
    raw=$(curl_s "$stack" "$url" -sS --max-time 8 -A "$UA_CHROME" "$@" \
        -w "\n_META_:%{http_code}|%{url_effective}" 2>/dev/null) || REG_RC=$?
    meta=$(printf '%s\n' "$raw" | grep '^_META_:' | tail -n 1 | tr -d '\r' || true)
    if [[ "$meta" =~ ^_META_:([0-9]+)\|(.*)$ ]]; then
        REG_CODE="${BASH_REMATCH[1]}"
        REG_URL="${BASH_REMATCH[2]}"
    fi
    REG_BODY=$(printf '%s' "$raw" | sed '/^_META_:/d')
}

reg_guard_http() {
    local stack="$1" out="$2" allow_3xx="${3:-0}"
    if ((REG_RC == 28 || REG_RC == 18)); then
        write_media_res "$out" "bad" "" ""
        return 0
    fi
    if [[ -z "$REG_CODE" || "$REG_CODE" == "000" ]]; then
        if [[ "$stack" == "6" && ( $REG_RC -eq 6 || $REG_RC -eq 7 ) ]]; then
            write_media_res "$out" "noipv6" "" ""
        else
            write_media_res "$out" "bad" "" ""
        fi
        return 0
    fi
    if [[ "$REG_CODE" == "429" ]]; then
        write_media_res "$out" "limited" "" ""
        return 0
    fi
    if [[ "$REG_CODE" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "" ""
        return 0
    fi
    if ((allow_3xx == 0)) && [[ "$REG_CODE" =~ ^30[0-9]$ ]]; then
        write_media_res "$out" "bad" "" ""
        return 0
    fi
    return 1
}

reg_url_on_domain() {
    local dom_re="$1" u="${REG_URL,,}"
    [[ -z "$u" ]] && return 0
    [[ "$u" =~ ^https?://([^/?#]+\.)?(${dom_re})([/:?#]|$) ]]
}

reg_is_generic_html() {
    local u="${REG_URL,,}" bl="${REG_BODY,,}"
    [[ "$bl" == "<html>maintenance</html>" || "$bl" == *"website temporarily unavailable"* || "$bl" == *"service temporarily unavailable"* ]] && return 0
    if [[ "$u" =~ /(login|signin)(/|\?|$) && "$u" != *"myvideo.net.tw/login"* && "$u" != *"id.hulu.jp"* ]]; then
        return 0
    fi
    if [[ "$u" != *"myvideo.net.tw/login"* && "$u" != *"id.hulu.jp"* ]] && \
       grep -qiE '<input[^>]*type[[:space:]]*=[[:space:]]*["'\'']?password["'\''[:space:]/>]' <<<"$REG_BODY"; then
        return 0
    fi
    grep -qiE '<title>[^<]*(Maintenance|Service Unavailable|Temporarily Unavailable|Error Page|50[0-9] |404 )[^<]*</title>' <<<"$REG_BODY" && return 0
    grep -qiE '(<title>|<title>[^<]*[^A-Za-z])(Sign[[:space:]-]*in|Log[[:space:]-]*in)(</title>|[^A-Za-z<][^<]*</title>)' <<<"$REG_BODY" && return 0
    return 1
}

probe_reg_hbomax() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.max.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 reg=""
    reg_fetch "$stack" "https://www.max.com/" -Li --max-time 10
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "max\.com|hbomax\.com" || { write_media_res "$out" "bad" "" ""; return; }
    reg=$(printf '%s' "$REG_BODY" | grep -oE 'countryCode=[A-Z]{2}' | head -n 1 | cut -d= -f2 || true)
    if [[ "$REG_URL" == *"geo-availability"* || "$REG_BODY" == *"geo-availability"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ -n "$reg" && "$REG_CODE" == "200" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_peacock() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.peacocktv.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.peacocktv.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "peacocktv\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"unavailable"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"peacock"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_paramount() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.paramountplus.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 seg=""
    reg_fetch "$stack" "https://www.paramountplus.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "paramountplus\.com" || { write_media_res "$out" "bad" "" ""; return; }
    seg=$(awk -F'/' '{print toupper($4)}' <<<"$REG_URL")
    if [[ "$seg" == "INTL" || "${REG_URL,,}" == *"intl"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"paramount"* ]] && ! reg_is_generic_html; then
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_hulu_us() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.hulu.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.hulu.com/welcome" -L --compressed \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none"
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_URL,,}" == *"disneyplus.com"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" || "$REG_BODY" == *"Hulu is available only in the U.S."* || "$REG_BODY" == *"Reference #"* ]]; then
        write_media_res "$out" "no" "" ""
    elif reg_url_on_domain "hulu\.com" && [[ "$REG_CODE" == "200" ]] && [[ "$REG_BODY" == *"hulustream"* || "$REG_BODY" == *"Disney+"* || "$REG_BODY" == *"Free Trial"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_fubo() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "api.fubo.tv")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc="" allowed=""
    reg_fetch "$stack" "https://api.fubo.tv/v3/location" \
        -H "origin: https://www.fubo.tv" -H "referer: https://www.fubo.tv/"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"NO_SERVICE_IN_COUNTRY"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    if [[ "$REG_CODE" != "200" ]] || ! jq -e 'type == "object" and has("country_code2")' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    cc=$(jq -r '.country_code2 // empty' <<<"$REG_BODY" 2>/dev/null || true)
    allowed=$(jq -r 'if .network_allowed == null then "" else (.network_allowed|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    case "$cc" in
        US|CA|ES|FR)
            if [[ "$allowed" == "false" ]]; then
                write_media_res "$out" "idc" "$cc" ""
            elif [[ "$allowed" == "true" ]]; then
                write_media_res "$out" "yes" "$cc" ""
            else
                write_media_res "$out" "bad" "" ""
            fi
            ;;
        [A-Z][A-Z])
            write_media_res "$out" "no" "" ""
            ;;
        *)
            write_media_res "$out" "bad" "" ""
            ;;
    esac
}

probe_reg_tubi() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "tubitv.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc=""
    reg_fetch "$stack" "https://tubitv.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_URL,,}" == *"gdpr.tubi.tv"* || "${REG_URL,,}" == *"unavailable"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    reg_url_on_domain "tubitv\.com|tubi\.tv" || { write_media_res "$out" "bad" "" ""; return; }
    cc=$(printf '%s' "$REG_BODY" | grep -oE '"country":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
    if [[ "$REG_CODE" == "200" ]] && [[ -n "$cc" || "${REG_BODY,,}" == *"tubitv"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "${cc:-US}" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_sling() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.sling.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.sling.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "sling\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"geo-block"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"sling"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# JP Regional Checks
probe_reg_abema() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc="" anon=""
    reg_fetch "$stack" "https://api.abema.io/v1/ip/check?device=android" -L -A "$UA_ANDROID"
    reg_guard_http "$stack" "$out" && return
    anon=$(jq -r 'if .anonymous_ip == true then "true" elif ((.error // .message // "") | tostring | ascii_downcase | contains("anonymous_ip")) then "true" else "" end' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$anon" == "true" || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    cc=$(jq -r '.isoCountryCode // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$cc" == "JP" ]]; then
        write_media_res "$out" "yes" "JP" ""
    elif [[ "$cc" =~ ^[A-Z]{2}$ ]]; then
        write_media_res "$out" "limited" "$cc" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_dmmtv() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 blk="" bst=""
    reg_fetch "$stack" "https://api.beacon.dmm.com/v1/streaming/start" \
        -X POST -H "Content-Type: application/json" \
        -d '{"player_name":"dmmtv_browser","player_version":"0.0.0","content_type_detail":"VOD_SVOD","content_id":"11uvjcm4fw2wdu7drtd1epnvz","purchase_product_id":null}'
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    if ! jq -e 'type == "object"' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    blk=$(jq -r 'if .is_blocked == null then "" else (.is_blocked|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    bst=$(jq -r '.block_status // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$bst" == *"FOREIGN"* || "$REG_BODY" == *'"FOREIGN"'* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && [[ "$blk" == "false" || "$bst" == "NONE" ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_hulujp() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "id.hulu.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://id.hulu.jp/" -L --compressed \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: ja,en-US;q=0.9,en;q=0.8" \
        -H "Sec-CH-UA: $SEC_CH_UA" -H "Sec-CH-UA-Full-Version-List: $SEC_CH_UA_FULL_VERSION_LIST" \
        -H "Sec-CH-UA-Mobile: ?0" -H 'Sec-CH-UA-Platform: "Windows"' \
        -H "Sec-Fetch-Dest: document" -H "Sec-Fetch-Mode: navigate" -H "Sec-Fetch-Site: none"
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "id\.hulu\.jp" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"restrict"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" || "$REG_BODY" == *"ご利用いただけません"* || "$REG_BODY" == *"海外からはご利用"* || "$REG_BODY" == *"Reference #"* || "${REG_BODY,,}" == *"not available in your region"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && [[ "${REG_BODY,,}" == *"hulu"* || "${REG_BODY,,}" == *"hjholdings"* || "$REG_BODY" == *"ログイン"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_tver() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "platform-api.tver.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 uid="" tok="" ep="" proj="" vref="" mid="" skey="" target_id=""
    reg_fetch "$stack" "https://platform-api.tver.jp/v2/api/platform_users/browser/create" \
        -H "content-type: application/x-www-form-urlencoded" -H "origin: https://s.tver.jp" -H "referer: https://s.tver.jp/" \
        --data-raw "device_type=pc"
    reg_guard_http "$stack" "$out" && return
    uid=$(jq -r '.result.platform_uid // empty' <<<"$REG_BODY" 2>/dev/null || true)
    tok=$(jq -r '.result.platform_token // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ -z "$uid" || -z "$tok" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    reg_fetch "$stack" "https://platform-api.tver.jp/service/api/v1/callNewerDetail/drama?platform_uid=${uid}&platform_token=${tok}" \
        -H "origin: https://tver.jp" -H "referer: https://tver.jp/" -H "x-tver-platform-type: web"
    reg_guard_http "$stack" "$out" && return
    ep=$(jq -r '.result.contents.contents[0].content.id // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ -z "$ep" ]]; then
        ep=$(jq -r '.. | objects | select(.type? == "episode") | .content.id? // empty' <<<"$REG_BODY" 2>/dev/null | grep -E '^ep[a-z0-9]+' | head -n 1 || true)
    fi
    [[ -n "$ep" ]] || { write_media_res "$out" "bad" "" ""; return; }

    reg_fetch "$stack" "https://statics.tver.jp/content/episode/${ep}.json" --max-time 6 -H "referer: https://tver.jp/"
    reg_guard_http "$stack" "$out" && return
    proj=$(jq -r '.streaks.projectID // empty' <<<"$REG_BODY" 2>/dev/null || true)
    vref=$(jq -r '.streaks.videoRefID // empty' <<<"$REG_BODY" 2>/dev/null || true)
    mid=$(jq -r '.streaks.mediaID // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ -z "$proj" || ( -z "$vref" && -z "$mid" ) ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    reg_fetch "$stack" "https://player.tver.jp/player/streaks_info_v2.json" --max-time 6 -H "referer: https://tver.jp/"
    reg_guard_http "$stack" "$out" && return
    skey=$(jq -r --arg p "$proj" '.[$p].api_key.key01 // empty' <<<"$REG_BODY" 2>/dev/null || true)
    [[ -n "$skey" ]] || { write_media_res "$out" "bad" "" ""; return; }

    if [[ -n "$vref" ]]; then
        [[ "$vref" == ref:* ]] && target_id="$vref" || target_id="ref:${vref}"
    else
        target_id="$mid"
    fi
    reg_fetch "$stack" "https://playback.api.streaks.jp/v1/projects/${proj}/medias/${target_id}" \
        -H "X-Streaks-Api-Key: ${skey}" -H "Origin: https://tver.jp" -H "Referer: https://tver.jp/"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"GEO_RESTRICTED"* || "$REG_BODY" == *"COUNTRY_NOT_ALLOWED"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '(.sources | type == "array") and (.sources | length > 0)' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_niconico() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.nicovideo.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.nicovideo.jp/watch/so23017073" -L
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "nicovideo\.jp" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "$REG_BODY" == *"DOMESTIC_VIDEO"* || "$REG_BODY" == *"FORBIDDEN"* || "$REG_BODY" == *"同じ地域"* || "$REG_BODY" == *"notAllowedCountry"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && grep -qE '(&quot;|")accessRightKey(&quot;|")[[:space:]]*:[[:space:]]*(&quot;|")[A-Za-z0-9._-]+' <<<"$REG_BODY"; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_radiko() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://radiko.jp/area"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *'class="OUT"'* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY^^}" == *"JAPAN"* ]]; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_rakuten_jp() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://api-live.tv.rakuten.co.jp/v1/contents/387878/playinfo?device_id=2" \
        -H "origin: https://live.tv.rakuten.co.jp" -H "referer: https://live.tv.rakuten.co.jp/"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"IS_FOREIGN"* || "$REG_BODY" == *"NotDomesticException"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e 'type == "object" and ((.in_vod // null) != null or ((.stream_name // "") != "") or ((.hls // "") != ""))' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# TW / HK / SG / KR Regional Checks
_probe_reg_bilibili_ep() {
    local stack="$1" out="$2" reg_lbl="$3" url="$4"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "$url" -L
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    code=$(jq -r '.code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$code" == "0" ]]; then
        write_media_res "$out" "yes" "$reg_lbl" ""
    elif [[ "$code" == "-10403" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_bili_tw() {
    _probe_reg_bilibili_ep "$1" "$2" "TW" "https://api.bilibili.com/pgc/player/web/playurl?avid=50762638&cid=100279344&qn=0&type=&otype=json&ep_id=268176&fourk=1&fnver=0&fnval=16&module=bangumi"
}

probe_reg_bili_hkmctw() {
    _probe_reg_bilibili_ep "$1" "$2" "HK" "https://api.bilibili.com/pgc/player/web/playurl?avid=18281381&cid=29892777&qn=0&type=&otype=json&ep_id=183799&fourk=1&fnver=0&fnval=16&module=bangumi"
}

probe_reg_bili_cn() {
    _probe_reg_bilibili_ep "$1" "$2" "CN" "https://api.bilibili.com/pgc/player/web/playurl?avid=82846771&qn=0&type=&otype=json&ep_id=307247&fourk=1&fnver=0&fnval=16&module=bangumi"
}

probe_reg_kktv() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc="" allowed=""
    reg_fetch "$stack" "https://api.kktv.me/v3/ipcheck"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    cc=$(jq -r '.data.country // empty' <<<"$REG_BODY" 2>/dev/null || true)
    allowed=$(jq -r 'if .data.is_allowed == null then "" else (.data.is_allowed|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$allowed" == "true" ]]; then
        write_media_res "$out" "yes" "${cc:-TW}" ""
    elif [[ "$cc" == "TW" && "$allowed" == "false" ]]; then
        write_media_res "$out" "idc" "TW" ""
    elif [[ "$allowed" == "false" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_hami() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "https://hamivideo.hinet.net/api/play.do?id=OTT_VOD_0000249064&freeProduct=1"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    code=$(jq -r '.code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$code" in
        "06001-107") write_media_res "$out" "yes" "TW" "" ;;
        "06001-106") write_media_res "$out" "no" "" "" ;;
        *)           write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_4gtv() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 data=""
    reg_fetch "$stack" "https://api2.4gtv.tv/Web/IsTaiwanArea" --tlsv1.3 \
        -H "origin: https://www.4gtv.tv" -H "referer: https://www.4gtv.tv/"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    data=$(jq -r '.Data // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$data" in
        "Y") write_media_res "$out" "yes" "TW" "" ;;
        "N") write_media_res "$out" "no" "" "" ;;
        *)   write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_catchplay() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "https://sunapi.catchplay.com/geo" \
        -H "authorization: Basic NTQ3MzM0NDgtYTU3Yi00MjU2LWE4MTEtMzdlYzNkNjJmM2E0Ok90QzR3elJRR2hLQ01sSDc2VEoy"
    reg_guard_http "$stack" "$out" && return
    code=$(jq -r '.code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$code" == "100016" || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$code" == "0" ]]; then
        write_media_res "$out" "yes" "$(jq -r '.isoCode // empty' <<<"$REG_BODY" 2>/dev/null)" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_litv() {
    local stack="$1" out="$2"
    local uuid="11111111-2222-4333-8444-555555555555"
    [[ -r /proc/sys/kernel/random/uuid ]] && uuid=$(cat /proc/sys/kernel/random/uuid)
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.litv.tv/api/get-urls" \
        -H "content-type: application/json" -H "origin: https://www.litv.tv" \
        -H "referer: https://www.litv.tv/channel/watch/4gtv-4gtv009" \
        --data-raw "{\"AssetId\":\"4gtv-4gtv009\",\"MediaType\":\"channel\",\"puid\":\"${uuid}\"}"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"42000087"* || "$REG_BODY" == *"OutsideRegionError"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && { [[ "$REG_BODY" == *"42000075"* ]] || jq -e '((.result.AssetURLs // .data.AssetURLs // .AssetURLs // []) | type == "array") and ((.result.AssetURLs // .data.AssetURLs // .AssetURLs // []) | length > 0)' <<<"$REG_BODY" >/dev/null 2>&1; }; then
        write_media_res "$out" "yes" "TW" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_mytvsuper() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc="" sup=""
    reg_fetch "$stack" "https://www.mytvsuper.com/api/auth/getSession/self/"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] && jq -e 'type == "object"' <<<"$REG_BODY" >/dev/null 2>&1 || { write_media_res "$out" "bad" "" ""; return; }
    cc=$(jq -r '.country_code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    sup=$(jq -r 'if .supported_country == null then "" else (.supported_country|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$sup" == "false" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$sup" == "true" || ( "$cc" == "HK" && -z "$sup" ) ]]; then
        write_media_res "$out" "yes" "HK" ""
    elif [[ -n "$cc" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_viutv() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "https://api.viu.now.com/p8/3/getLiveURL" \
        -X POST -H "Content-Type: application/json" \
        -d '{"callerReferenceNo":"20210726112323","contentId":"099","contentType":"Channel","channelno":"099","mode":"prod","deviceId":"29b3cb117a635d5b56","deviceType":"ANDROID_WEB"}'
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    code=$(jq -r '.responseCode // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$code" in
        "SUCCESS")        write_media_res "$out" "yes" "HK" "" ;;
        "GEO_CHECK_FAIL") write_media_res "$out" "no" "" "" ;;
        *)                write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_viucom() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 reg=""
    reg_fetch "$stack" "https://www.viu.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "viu\.com" || { write_media_res "$out" "bad" "" ""; return; }
    reg=$(awk -F'/' '{print toupper($5)}' <<<"$REG_URL")
    if [[ "$reg" == "NO-SERVICE" || "${REG_URL,,}" == *"no-service"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$reg" =~ ^[A-Z]{2}$ ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_bglobal() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "https://api.bilibili.tv/intl/gateway/web/playurl?s_locale=en_US&platform=web&ep_id=347666" -L
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    code=$(jq -r '.code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$code" in
        "0")                   write_media_res "$out" "yes" "SEA" "" ;;
        "10003003"|"10004001") write_media_res "$out" "no" "" "" ;;
        *)                     write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_mewatch() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://cdn.mewatch.sg/api/items/97098/videos?delivery=stream%2Cprogressive&ff=idp%2Cldp%2Crpt%2Ccd&lang=en&resolution=External&segments=all"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *'"code":8002'* || "${REG_BODY,,}" == *"not permitted"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '(type == "array" and length > 0 and ((.[0].delivery // "") != "" or ((.[0].url // "") | startswith("http")))) or (type == "object" and ((.delivery // "") != "" or ((.url // "") | startswith("http"))))' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "SG" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_iqiyi() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.iq.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local hdr_f="${out}.h" code="" rc=0 reg=""
    code=$(curl_s "$stack" "https://www.iq.com/" -sSL -D "$hdr_f" -o /dev/null --max-time 8 -A "$UA_CHROME" -w '%{http_code}' 2>/dev/null) || rc=$?
    if [[ -f "$hdr_f" ]]; then
        reg=$(grep -oE 'mod=[a-z]+' "$hdr_f" 2>/dev/null | tail -n 1 | cut -d= -f2 | tr '[:lower:]' '[:upper:]' || true)
        rm -f "$hdr_f"
    fi
    [[ "$reg" == "NTW" ]] && reg="TW"
    if ((rc == 28 || rc == 18)); then
        write_media_res "$out" "bad" "" ""
    elif [[ -z "$code" || "$code" == "000" ]]; then
        [[ "$stack" == "6" && ( $rc -eq 6 || $rc -eq 7 ) ]] && write_media_res "$out" "noipv6" "" "" || write_media_res "$out" "bad" "" ""
    elif [[ "$code" == "429" ]]; then
        write_media_res "$out" "limited" "$reg" ""
    elif [[ "$code" =~ ^5[0-9]{2}$ ]]; then
        write_media_res "$out" "bad" "$reg" ""
    elif [[ "$reg" == "CN" ]]; then
        write_media_res "$out" "cn" "CN" ""
    elif [[ "$code" == "403" || "$code" == "451" ]]; then
        write_media_res "$out" "no" "$reg" ""
    elif [[ "$code" == "200" && -n "$reg" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_wavve() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://apis.wavve.com/fz/streaming?device=pc&partner=pooq&apikey=E5F3E0D30947AA5440556471321BB6D9&credential=none&service=wavve&pooqzone=none&region=kor&drm=pr&targetage=all&contentid=MV_C3001_C300000012559&contenttype=movie&hdr=sdr&videocodec=avc&audiocodec=ac3&issurround=n&format=normal&withinsubtitle=n&action=dash&protocol=dash&quality=auto&deviceModelId=Windows%2010&guid=1a8e9c88-6a3b-11ed-8584-eed06ef80652&lastplayid=none&authtype=cookie&isabr=y&ishevc=n" -L
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"warning_kr"* || "$REG_BODY" == *"warning_en"* || "$REG_BODY" == *"403 Forbidden"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e 'type == "object" and (((.playurl // "") != "") or (.awscookie != null))' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_navertv() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "creatorhub-api.naver.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 hcode="" err="" has_content=""
    reg_fetch "$stack" "https://creatorhub-api.naver.com/api/v9.0/clipviewer/card?userInteraction=true&seedType=SPECIFIC&seedMediaId=D5F6002B12B06B813F71A4FF41F6242F3596&serviceType=NAVER_TV&mediaType=SHORT_FORM" \
        -H "Origin: https://m.naver.com" -H "Referer: https://m.naver.com/" -H "x-creator-hub-sid: clip"
    reg_guard_http "$stack" "$out" && return
    err=$(jq -r '.body.card.content.error.errorCode // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$err" == "COUNTRY_LOCK" || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    hcode=$(jq -r '.header.code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    has_content=$(jq -r 'if (.body.card.content | type) == "object" and ((.body.card.content | keys | length) > 0) then "1" else "0" end' <<<"$REG_BODY" 2>/dev/null || echo "0")
    if [[ "$hcode" == "0" && -z "$err" && "$has_content" == "1" ]]; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# GB & EU Regional Checks
probe_reg_bbc() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://open.live.bbc.co.uk/mediaselector/6/select/version/2.0/mediaset/pc/vpid/bbc_one_london/format/json/jsfunc/JS_callbacks0" -L
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_BODY,,}" == *"service error"* || "${REG_BODY,,}" == *"temporarily unavailable"* || "${REG_BODY,,}" == *"temporary geolocation"* ]]; then
        write_media_res "$out" "bad" "" ""
    elif [[ "$REG_BODY" == *'"geolocation"'* || "${REG_BODY,,}" == *"ukonly"* || "${REG_BODY,,}" == *"not available in your location"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$REG_BODY" =~ vs-(cmaf|hls)-push-uk|ak-uk-live|limelight-uk-live ]]; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_itvx() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://magni.itv.com/playlist/itvonline/ITV/10_4782_0001.001" -L \
        -H "Accept: application/vnd.itv.vod.playlist.v2+json" \
        -H "Content-Type: application/json" \
        -H "Origin: https://www.itv.com" -H "Referer: https://www.itv.com/" \
        --data-raw '{"user":{"entitlements":[]},"device":{"manufacturer":"Chrome","model":"136.0.0.0","os":{"name":"Windows","version":"10","type":"desktop"}},"client":{"version":"4.1","id":"browser","supportsAdPods":true,"service":"itv.x","appversion":"2.237.0"},"variantAvailability":{"player":"dash","featureset":{"min":["mpeg-dash","widevine","outband-webvtt","hd","single-track"],"max":["mpeg-dash","widevine","outband-webvtt","hd","single-track"]},"platformTag":"dotcom"}}'
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_BODY,,}" == *"outside of allowed geographic"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '
        def has_items:
            type == "array" and
            any(.[]; (type == "object" and length > 0) or (type == "string" and test("\\S")));
        def media:
            any((.MediaFiles, .Locations, .Streams); has_items);
        type == "object" and (
            .Playlist |
            if type == "array" then has_items
            elif type != "object" then false
            elif has("Video") then
                .Video |
                if type != "object" then false
                elif has("MediaFiles") or has("Locations") or has("Streams") then media
                else any((.Base, .Url, .Href, .Stream, .Manifest); type == "string" and test("\\S"))
                end
            else media end
        )
    ' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_channel4() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.channel4.com/simulcast/channels/C4" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "channel4\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && ! reg_is_generic_html && \
         { jq -e 'type == "object" and (has("slotInfo") or has("channel"))' <<<"$REG_BODY" >/dev/null 2>&1 || [[ "${REG_BODY,,}" == *"channel4"* || "${REG_BODY,,}" == *"channel 4"* ]]; }; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_zdf() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "api.zdf.de")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 m3u8=""
    reg_fetch "$stack" "https://api.zdf.de/tmd/2/ngplayer_2_5/live/ptmd/247onAir-201" \
        -H "Api-Auth: Bearer 20c238b5345eb428d01ae5c748c5076f033dfcc7"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"notAllowed"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    m3u8=$(jq -r '.. | .uri? // empty' <<<"$REG_BODY" 2>/dev/null | grep '/de/.*\.m3u8' | head -n 1 || true)
    [[ -z "$m3u8" ]] && m3u8=$(jq -r '.. | .uri? // empty' <<<"$REG_BODY" 2>/dev/null | grep '\.m3u8' | head -n 1 || true)
    [[ -n "$m3u8" ]] || { write_media_res "$out" "bad" "" ""; return; }

    reg_fetch "$stack" "$m3u8" -L --max-time 6
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$REG_BODY" == *"#EXTM3U"* ]]; then
        write_media_res "$out" "yes" "DE" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_molotov() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "fapi.molotov.tv")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 res=""
    reg_fetch "$stack" "https://fapi.molotov.tv/v1/open-europe/is-france"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    res=$(jq -r 'if .is_france == null then "" else (.is_france|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    case "$res" in
        "true")  write_media_res "$out" "yes" "FR" "" ;;
        "false") write_media_res "$out" "no" "" "" ;;
        *)       write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_skyshowtime() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.skyshowtime.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 reg=""
    reg_fetch "$stack" "https://www.skyshowtime.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "skyshowtime\.com" || { write_media_res "$out" "bad" "" ""; return; }
    reg=$(printf '%s' "$REG_BODY" | grep -oE '"territory":"[A-Z]{2}"' | head -n 1 | cut -d'"' -f4 || true)
    if [[ "${REG_URL,,}" == *"where-can-i-stream"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" || "$reg" == "XX" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && -n "$reg" ]]; then
        write_media_res "$out" "yes" "$reg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

# Additional Verified Regional Probes (UK Sky/NOW, Channel 5, Discovery+, Pluto TV, US, JP, TW, HK, KR, EU, AU/NZ)
probe_reg_sky_uk() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 st="" reg="" err_c=""
    reg_fetch "$stack" "https://ovp.nowtv.com/ls/localisation" \
        -H "x-skyott-appnamespace: NOWUK" \
        -H "x-skyott-proposition: NOWOTT" \
        -H "x-skyott-provider: NOWTV" \
        -H "x-skyott-territory: GB" \
        -H "x-skyott-device: COMPUTER" \
        -H "x-skyott-platform: PC" \
        -H "x-skyott-language: en"
    reg_guard_http "$stack" "$out" && return
    st=$(jq -r '.territoryAvailabilityStatus // empty' <<<"$REG_BODY" 2>/dev/null || true)
    reg=$(jq -r '.headers."x-skyott-activeterritory" // empty' <<<"$REG_BODY" 2>/dev/null || true)
    err_c=$(jq -r '.errorCode // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$REG_CODE" == "200" && "$st" == "AVAILABLE" ]]; then
        [[ -z "$reg" || "$reg" == "XX" ]] && reg="GB"
        write_media_res "$out" "yes" "$reg" ""
    elif [[ "$st" == "UNAVAILABLE" || "$err_c" == "OVP_"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_channel5() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.channel5.com/api/fe-config" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "channel5\.com|my5\.tv" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"geo-restriction"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && ! reg_is_generic_html && \
         { { [[ "${REG_BODY,,}" == *"channel5"* || "${REG_BODY,,}" == *"my5"* ]] && ! jq -e 'type == "object" and (length == 0 or has("error") or has("errors"))' <<<"$REG_BODY" >/dev/null 2>&1; } || \
           jq -e 'type == "object" and (length > 0) and (has("error") | not) and (has("errors") | not)' <<<"$REG_BODY" >/dev/null 2>&1; }; then
        write_media_res "$out" "yes" "GB" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_discovery() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 realm="" cc=""
    reg_fetch "$stack" "https://global-prod.disco-api.com/bootstrapInfo" \
        -H "origin: https://www.discoveryplus.com" -H "referer: https://www.discoveryplus.com/" \
        -H "x-disco-client: WEB:UNKNOWN:dplus_us:2.46.0" \
        -H "x-disco-params: bid=dplus,hn=www.discoveryplus.com"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] && jq -e '(.data.attributes | type) == "object"' <<<"$REG_BODY" >/dev/null 2>&1 || { write_media_res "$out" "bad" "" ""; return; }
    realm=$(jq -r '.data.attributes.realm // empty' <<<"$REG_BODY" 2>/dev/null || true)
    cc=$(jq -r '.data.attributes.mainTerritoryCode // empty' <<<"$REG_BODY" 2>/dev/null | tr '[:lower:]' '[:upper:]')
    if [[ "$realm" == "dplusapac" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$cc" =~ ^[A-Z]{2}$ ]]; then
        write_media_res "$out" "yes" "$cc" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_plutotv() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 seg=""
    reg_fetch "$stack" "https://pluto.tv/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "pluto\.tv" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"plutotv-is-not-available"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"pluto"* ]] && ! reg_is_generic_html; then
        seg=$(awk -F'/' '{print toupper($4)}' <<<"$REG_URL")
        [[ "$seg" == "GB_IE" ]] && seg="GB"
        [[ "$seg" == "GSA" ]] && seg="DE"
        [[ "$seg" == "LATAM" ]] && seg="MX"
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_amcplus() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.amcplus.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "amcplus\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"geographic-restriction"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"amc"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "US" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_philo() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 st="" cc=""
    reg_fetch "$stack" "https://content-us-east-2-fastly-b.www.philo.com/geo"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    st=$(jq -r '.status // empty' <<<"$REG_BODY" 2>/dev/null || true)
    cc=$(jq -r '.country // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$st" in
        "SUCCESS") write_media_res "$out" "yes" "${cc:-US}" "" ;;
        "FAIL")    write_media_res "$out" "no" "" "" ;;
        *)         write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_britbox() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 seg=""
    reg_fetch "$stack" "https://www.britbox.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_URL,,}" =~ locationnotsupported|locationnotvalidated|britbox\.co\.uk || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    fi
    reg_url_on_domain "britbox\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"britbox"* ]] && ! reg_is_generic_html; then
        seg=$(awk -F'/' '{print toupper($4)}' <<<"$REG_URL")
        [[ ${#seg} -ne 2 ]] && seg="US"
        write_media_res "$out" "yes" "$seg" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_lemino() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://if.lemino.docomo.ne.jp/v1/user/delivery/watch/ready" -L \
        -H "content-type: application/json" -H "origin: https://lemino.docomo.ne.jp" -H "referer: https://lemino.docomo.ne.jp/" \
        -H "x-service-token: f365771afd91452fa279863f240c233d" -H "x-trace-id: 556db33f-d739-4a82-84df-dd509a8aa179" \
        --data-raw '{"inflow_flows":[null,"crid://plala.iptvf.jp/group/b100ce3"],"play_type":1,"key_download_only":null,"quality":null,"groupcast":null,"avail_status":"1","terminal_type":3,"test_account":0,"content_list":[{"kind":"main","service_id":null,"cid":"00lm78dz30","lid":"a0lsa6kum1","crid":"crid://plala.iptvf.jp/vod/0000000000_00lm78dymn","preview":0,"trailer":0,"auto_play":0,"stop_position":0}]}'
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "docomo\.ne\.jp" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e 'type == "object" and (length > 0) and (has("error") | not) and (has("errors") | not)' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_fod() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://geocontrol1.stream.ne.jp/fod-geo/check.xml?time=1624504256"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "$REG_BODY" == *'TYPE="true"'* ]]; then
        write_media_res "$out" "yes" "JP" ""
    elif [[ "$REG_BODY" == *'TYPE="false"'* ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_telasa() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.telasa.jp")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.telasa.jp/" -L
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
        return
    elif [[ "$REG_CODE" != "200" ]]; then
        write_media_res "$out" "bad" "" ""
        return
    fi
    reg_fetch "$stack" "https://api-videopass-anon.kddi-video.com/v1/playback/system_status" \
        -H "X-Device-ID: d36f8e6b-e344-4f5e-9a55-90aeb3403799"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"IPLocationNotAllowed"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '(.status.type // .type // "") == "OK"' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_dmm() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.dmm.co.jp/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "dmm\.co\.jp|dmm\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"/en/"* || "${REG_URL,,}" == *"foreign"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"dmm"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "JP" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_myvideo() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.myvideo.net.tw")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.myvideo.net.tw/login/" -L --compressed --max-time 10
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "myvideo\.net\.tw" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" =~ serviceareablock|outside-service-area || "$REG_BODY" == *"非服務範圍"* || "$REG_BODY" == *"僅提供台灣"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"myvideo"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "TW" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_nowtv() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "webtvapi.now.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 code=""
    reg_fetch "$stack" "https://webtvapi.now.com/10/7/getLiveURL" \
        -X POST -H "Content-Type: application/json" -H "Origin: https://nowplayer.now.com" -H "Referer: https://nowplayer.now.com/" \
        --data-raw '{"contentId":"630","contentType":"Channel","pin":"","deviceName":"Browser","deviceId":"w-678913af-3998-3998-3998-39983998","deviceType":"WEB","callerReferenceNo":"20261223151500"}'
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    code=$(jq -r '.responseCode // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$code" in
        "SUCCESS"|"NEED_SUB") write_media_res "$out" "yes" "HK" "" ;;
        "GEO_CHECK_FAIL")     write_media_res "$out" "no" "" "" ;;
        *)                    write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_tvbanywhere() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 allow="" cc=""
    reg_fetch "$stack" "https://uapisfm.tvbanywhere.com.sg/geoip/check/platform/android"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    allow=$(jq -r 'if .allow_in_this_country == null then "" else (.allow_in_this_country|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    cc=$(jq -r '.country // empty' <<<"$REG_BODY" 2>/dev/null || true)
    case "$allow" in
        "true")  write_media_res "$out" "yes" "$cc" "" ;;
        "false") write_media_res "$out" "no" "" "" ;;
        *)       write_media_res "$out" "bad" "" "" ;;
    esac
}

probe_reg_tving() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://api.tving.com/v2a/media/stream/info?apiKey=1e7952d0917d6aab1f0293a063697610&mediaCode=RV60891248" -L
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_BODY,,}" == *"available in south korea"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '((.body.content.vod_type // .vod_type // "") != "")' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_kbs() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "cfpwwwapi.kbs.co.kr")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 ret="" surl=""
    reg_fetch "$stack" "https://cfpwwwapi.kbs.co.kr/api/v1/landing/live/channel_code/11"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    ret=$(jq -r '.ret // empty' <<<"$REG_BODY" 2>/dev/null || true)
    surl=$(jq -r '.channel_item[0].service_url // empty' <<<"$REG_BODY" 2>/dev/null || true)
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
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://vod.sooplive.co.kr/player/97464151" -L --compressed
    reg_guard_http "$stack" "$out" && return
    if reg_url_on_domain "sooplive\.com" || [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif reg_url_on_domain "sooplive\.co\.kr" && [[ "$REG_CODE" == "200" ]] && [[ "${REG_BODY,,}" == *"soop"* || "${REG_BODY,,}" == *"afreeca"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "KR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_joyn() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 tok=""
    reg_fetch "$stack" "https://auth.joyn.de/auth/anonymous" --max-time 6 \
        -X POST -H "Content-Type: application/json" \
        -d '{"client_id":"b74b9f27-a994-4c45-b7eb-5b81b1c856e7","client_name":"web","anon_device_id":"b74b9f27-a994-4c45-b7eb-5b81b1c856e7"}'
    reg_guard_http "$stack" "$out" && return
    tok=$(jq -r '.access_token // empty' <<<"$REG_BODY" 2>/dev/null || true)
    [[ -n "$tok" ]] || { write_media_res "$out" "bad" "" ""; return; }

    reg_fetch "$stack" "https://api.joyn.de/content/entitlement-token" --max-time 6 \
        -H "x-api-key: 36lp1t4wto5uu2i2nk57ywy9on1ns5yg" -H "content-type: application/json" \
        -H "authorization: Bearer ${tok}" -d '{"content_id":"daserste-de-hd","content_type":"LIVE"}'
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"ENT_AssetNotAvailableInCountry"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '((.entitlement_token // "") != "")' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "DE" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_sky_de() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://edge.api.brightcove.com/playback/v1/accounts/1050888051001/videos/6247131490001" \
        -H "Origin: https://www.sky.de" \
        -H "Accept: application/json;pk=BCpkADawqM0OXCLe4eIkpyuir8Ssf3kIQAM62a1KMa4-1_vTOWQIxoHHD4-oL-dPmlp-rLoS-WIAcaAMKuZVMR57QY4uLAmP4Ov3V416hHbqr0GNNtzVXamJ6d4-rA3Xi98W-8wtypdEyjGEZNepUCt3D7UdMthbsG-Ean3V4cafT4nZX03st5HlyK1chp51SfA-vKcAOhHZ4_Oa9TTN61tEH6YqML9PWGyKrbuN5myICcGsFzP3R2aOF8c5rPCHT2ZAiG7MoavHx8WMjhfB0QdBr2fphX24CSpUKlcjEnQJnBiA1AdLg9iyReWrAdQylX4Eyhw5OwKiCGJznfgY6BDtbUmeq1I9r9RfmhP5bfxVGjILSEFZgXbMqGOvYdrdare0aW2fTCxeHdHt0vyKOWTC6CS1lrGJF2sFPKn1T1csjVR8s4MODqCBY1PTbHY4A9aZ-2MDJUVJDkOK52hGej6aXE5b9N9_xOT2B9wbXL1B1ZB4JLjeAdBuVtaUOJ44N0aCd8Ns0o02E1APxucQqrjnEociLFNB0Bobe1nkGt3PS74IQcs-eBvWYSpolldMH6TKLu8JqgdnM4WIp3FZtTWJRADgAmvF9tVDUG9pcJoRx_CZ4im-rn-AzN3FeOQrM4rTlU3Q8YhSmyEIoxYYqsFDwbFlhsAcvqQkgaElYtuciCL5i3U8N4W9rIhPhQJzsPafmLdWxBP_FXicyek25GHFdQzCiT8nf1o860Jv2cHQ4xUNcnP-9blIkLy9JmuB2RgUXOHzWsrLGGW6hq9wLUtqwEoxcEAAcNJgmoC0k8HE-Ga-NHXng6EFWnqiOg_mZ_MDd7gmHrrKLkQV"
    reg_guard_http "$stack" "$out" && return
    if [[ "$REG_BODY" == *"CLIENT_GEO"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" ]] && jq -e '((.account_id // "") | tostring | length > 0)' <<<"$REG_BODY" >/dev/null 2>&1; then
        write_media_res "$out" "yes" "DE" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_canalplus() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://boutique-tunnel.canalplus.com/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "canalplus\.com" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" =~ othercountry|other-country-blocking || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"canal"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "FR" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_arte() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 n_streams=""
    reg_fetch "$stack" "https://api.arte.tv/api/player/v2/config/de/LIVE"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] && jq -e '(.data.attributes.streams | type) == "array"' <<<"$REG_BODY" >/dev/null 2>&1 || { write_media_res "$out" "bad" "" ""; return; }
    n_streams=$(jq -r '.data.attributes.streams | length' <<<"$REG_BODY" 2>/dev/null || echo "")
    if [[ "$n_streams" =~ ^[1-9] ]]; then
        write_media_res "$out" "yes" "EU" ""
    elif [[ "$n_streams" == "0" ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_raiplay() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://mediapolisvod.rai.it/relinker/relinkerServlet.htm?cont=VxXwi7UcqjApssSlashbjsAghviAeeqqEEqualeeqqEEqual&output=64"
    reg_guard_http "$stack" "$out" && return
    if [[ "${REG_BODY,,}" == *"video_no_available"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$REG_BODY" == *"<Mediapolis"* ]]; then
        write_media_res "$out" "yes" "IT" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_binge() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "startup.core.indazn.com")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 allowed="" cc=""
    reg_fetch "$stack" "https://startup.core.indazn.com/v1/main/web?Platform=web&LandingPageKey=generic&Languages=en-AU&Brand=binge" \
        --http1.1 -H "Accept: application/json" -H "Origin: https://binge.com.au" -H "Referer: https://binge.com.au/" \
        -H "X-BRAND: binge" -H "x-dazn-marco: true"
    reg_guard_http "$stack" "$out" && return
    allowed=$(jq -r 'if .Region.isAllowed == null then "" else (.Region.isAllowed|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
    cc=$(jq -r '.Region.GeolocatedCountry // .Region.Country // empty' <<<"$REG_BODY" 2>/dev/null | tr '[:lower:]' '[:upper:]')
    if [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" || "$allowed" == "false" || "$REG_BODY" == *"132986"* ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$allowed" == "true" ]]; then
        write_media_res "$out" "yes" "${cc:-AU}" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_sbs() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 cc=""
    reg_fetch "$stack" "https://www.sbs.com.au/api/v3/network?context=odwebsite"
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    cc=$(jq -r '.get.response.country_code // empty' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "$cc" == "AU" ]]; then
        write_media_res "$out" "yes" "AU" ""
    elif [[ "$cc" =~ ^[A-Z]{2}$ ]]; then
        write_media_res "$out" "no" "" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_abciview() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 playable=""
    reg_fetch "$stack" "https://api.iview.abc.net.au/v2/show/abc-kids-live-stream/video/LS1604H001S00?embed=highlightVideo,selectedSeries"
    reg_guard_http "$stack" "$out" && return
    playable=$(jq -r 'if (._embedded.selectedVideo.playable | type) == "boolean" then (._embedded.selectedVideo.playable | tostring) elif (.playable | type) == "boolean" then (.playable | tostring) else "" end' <<<"$REG_BODY" 2>/dev/null || true)
    if [[ "${REG_BODY,,}" == *"unavailable outside australia"* || "$playable" == "false" || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "$playable" == "true" ]]; then
        write_media_res "$out" "yes" "AU" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_9now() {
    local stack="$1" out="$2"
    if [[ "$stack" == "6" && -z "$RAW_PROXY" && -z "$(resolve_aaaa "www.9now.com.au")" ]]; then
        write_media_res "$out" "noipv6" "" ""
        return
    fi
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0
    reg_fetch "$stack" "https://www.9now.com.au/" -L --compressed
    reg_guard_http "$stack" "$out" && return
    reg_url_on_domain "9now\.com\.au" || { write_media_res "$out" "bad" "" ""; return; }
    if [[ "${REG_URL,,}" == *"geoblock"* || "${REG_BODY,,}" == *"geoblock"* || "${REG_BODY,,}" == *"only available in australia"* || "${REG_BODY,,}" == *"not available in your"* || "$REG_CODE" == "403" || "$REG_CODE" == "451" ]]; then
        write_media_res "$out" "no" "" ""
    elif [[ "$REG_CODE" == "200" && "${REG_BODY,,}" == *"9now"* ]] && ! reg_is_generic_html; then
        write_media_res "$out" "yes" "AU" ""
    else
        write_media_res "$out" "bad" "" ""
    fi
}

probe_reg_10play() {
    local stack="$1" out="$2"
    local REG_CODE="000" REG_URL="" REG_BODY="" REG_RC=0 allow=""
    reg_fetch "$stack" "https://e410fasadvz.global.ssl.fastly.net/geo" -L
    reg_guard_http "$stack" "$out" && return
    [[ "$REG_CODE" == "403" || "$REG_CODE" == "451" ]] && { write_media_res "$out" "no" "" ""; return; }
    [[ "$REG_CODE" == "200" ]] || { write_media_res "$out" "bad" "" ""; return; }
    allow=$(jq -r 'if .allow == null then "" else (.allow|tostring) end' <<<"$REG_BODY" 2>/dev/null || true)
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
            us|na|ca|mx) echo "US" ;;
            jp) echo "JP" ;;
            tw) echo "TW" ;;
            hk|mo) echo "HK" ;;
            sg|sea|my|th|id|vn|ph) echo "SG" ;;
            kr) echo "KR" ;;
            gb|uk) echo "GB" ;;
            de|at|ch) echo "EU_DE" ;;
            fr|be|lu) echo "EU_FR" ;;
            eu|nl|it|es|pt|se|no|fi|dk|ie|pl|cz|ro|hu|bg|gr|ua) echo "EU_GEN" ;;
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
            ninenow)   echo "www.9now.com.au" ;;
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
                    mth=$(check_dns_unlock_method "$dom" "$stack")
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
    "bl.mailspike.net"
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

# Pure RFC 5782 DNSBL dig output classifier (returns: skip| , clean| , marked|<tag> , listed|<tag>)
# Requires explicit DNS header status NXDOMAIN or NOERROR from `dig +noall +comments +answer`;
# never misclassifies DNS timeouts, SERVFAIL/REFUSED, open-resolver blocks (127.255.255.*, 127.0.0.255),
# or captive-DNS non-127.* A records as clean.
classify_dnsbl_dig_output() {
    local zone="${1,,}" dig_out="$2"
    local rcode=""
    if [[ "$dig_out" =~ status:[[:space:]]*([A-Z0-9]+) ]]; then
        rcode="${BASH_REMATCH[1]}"
    fi
    if [[ "$rcode" != "NXDOMAIN" && "$rcode" != "NOERROR" ]]; then
        printf 'skip|\n'
        return 0
    fi
    if [[ "$rcode" == "NXDOMAIN" ]]; then
        printf 'clean|\n'
        return 0
    fi

    local -a ips=()
    local tc_re='flags:[^;]*[[:space:]]tc([[:space:];]|$)'
    mapfile -t ips < <(printf '%s\n' "$dig_out" | awk 'NF>=3 && $(NF-2)=="IN" && $(NF-1)=="A" && $NF ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ {print $NF}')
    if ((${#ips[@]} == 0)); then
        if [[ "$dig_out" =~ $tc_re ]]; then
            printf 'skip|\n'
        else
            printf 'clean|\n'
        fi
        return 0
    fi

    local ip_a has_127=0
    for ip_a in "${ips[@]}"; do
        if [[ "$ip_a" =~ ^127\.(255\.255\.[0-9]+|0\.[01]\.255)$ ]]; then
            printf 'skip|\n'
            return 0
        fi
        [[ "$ip_a" == 127.* ]] && has_127=1
    done
    if ((has_127 == 0)); then
        # Non-127.0.0.0/8 answer on DNSBL query indicates captive/hijacked DNS resolver
        printf 'skip|\n'
        return 0
    fi

    if [[ "$zone" == "zen.spamhaus.org" ]]; then
        local has_sbl=0 has_css=0 has_xbl=0 has_drop=0 has_pbl=0
        for ip_a in "${ips[@]}"; do
            case "$ip_a" in
                127.0.0.2)             has_sbl=1 ;;
                127.0.0.3)             has_css=1 ;;
                127.0.0.[4-7])         has_xbl=1 ;;
                127.0.0.9)             has_drop=1 ;;
                127.0.0.10|127.0.0.11) has_pbl=1 ;;
            esac
        done
        local -a tags=()
        ((has_sbl))  && tags+=("SBL")
        ((has_css))  && tags+=("CSS")
        ((has_xbl))  && tags+=("XBL")
        ((has_drop)) && tags+=("DROP")
        ((has_pbl))  && tags+=("PBL")
        local tag_str
        tag_str=$(IFS='+'; echo "${tags[*]}")
        if ((has_sbl || has_css || has_xbl || has_drop)); then
            printf 'listed|%s\n' "${tag_str:-ZEN}"
        elif ((has_pbl)); then
            printf 'marked|%s\n' "${tag_str:-PBL}"
        else
            printf 'skip|\n'
        fi
        return 0
    fi

    local is_listed=0 is_marked=0 is_clean_wl=0
    for ip_a in "${ips[@]}"; do
        [[ "$ip_a" == 127.* ]] || continue
        case "$zone" in
            bl.mailspike.net|z.mailspike.net)
                case "$ip_a" in
                    127.0.0.2|127.0.0.1[0-2]) is_listed=1 ;;
                    127.0.0.1[3-4])           is_marked=1 ;;
                    127.0.0.1[5-9]|127.0.0.20) is_clean_wl=1 ;;
                    *)                        is_marked=1 ;;
                esac ;;
            dnsbl.sorbs.net|spam.dnsbl.sorbs.net)
                if [[ "$ip_a" == "127.0.0.10" ]]; then
                    is_marked=1
                elif [[ "$ip_a" =~ ^127\.0\.0\.([2-9]|1[1-9])$ ]]; then
                    is_listed=1
                else
                    is_marked=1
                fi ;;
            dnsbl.dronebl.org)
                if [[ "$ip_a" =~ ^127\.0\.0\.([2-9]|[12][0-9])$ ]]; then
                    is_listed=1
                else
                    is_marked=1
                fi ;;
            rbl.efnetrbl.org)
                if [[ "$ip_a" =~ ^127\.0\.0\.[1-5]$ ]]; then
                    is_listed=1
                else
                    is_marked=1
                fi ;;
            tor.dan.me.uk)
                is_marked=1 ;;
            black.junkemailfilter.com)
                case "$ip_a" in
                    127.0.0.1)     is_clean_wl=1 ;;
                    127.0.0.2)     is_listed=1 ;;
                    *)             is_marked=1 ;;
                esac ;;
            dnsbl.spfbl.net)
                case "$ip_a" in
                    127.0.0.2|127.0.0.3) is_listed=1 ;;
                    *)                   is_marked=1 ;;
                esac ;;
            *)
                if [[ "$ip_a" =~ ^127\.0\.0\.[2-9]$ ]]; then
                    is_listed=1
                else
                    is_marked=1
                fi ;;
        esac
    done

    if ((is_listed)); then
        printf 'listed|%s\n' "$zone"
    elif ((is_marked)); then
        printf 'marked|%s\n' "$zone"
    elif ((is_clean_wl)); then
        printf 'clean|%s\n' "$zone"
    else
        printf 'clean|%s\n' "$zone"
    fi
}

# Real non-intrusive ESMTP handshake via curl smtp:// (ephemeral source port, respects greet-pause, zero nc needed)
smtp_handshake() {
    local stack="$1" proto="$2" host="$3" port="$4" ehlo="$5"
    local out_txt rc=0
    out_txt=$(curl_s "$stack" "${proto}://${host}:${port}/${ehlo}" -v --connect-timeout 4 --max-time 6 -X "NOOP" 2>&1) || rc=$?

    # Pure Bash /dev/tcp fallback if local curl lacks smtp protocol support (direct IPv4 unbound mode only)
    if [[ "$out_txt" == *"Protocol"*"not supported"* && -z "$RAW_PROXY" && -z "$USE_NIC" && "$stack" == "4" && "$proto" == "smtp" ]]; then
        rc=0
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
        " 2>/dev/null) || rc=$?
    fi

    if [[ "$out_txt" =~ \<[[:space:]]250([[:space:]]|$) ]]; then
        echo "ok"
    elif [[ "$out_txt" =~ \<[[:space:]](421|450|451|452|550|553|554)([-[:space:]]|$) ]]; then
        echo "reject"
    elif [[ "$out_txt" =~ \<[[:space:]]220([-[:space:]]|$) ]]; then
        echo "banner"
    elif [[ "${out_txt,,}" != *"socks5 request granted"* ]] && \
         [[ "${out_txt,,}" =~ (not\ allowed\ by\ ruleset|connection\ not\ allowed|can\'t\ complete\ socks|socks[45].*(rejected|failed|refused)|proxy\ connect\ aborted|received\ http\ code\ [45][0-9][0-9]\ from\ proxy) ]]; then
        echo "proxy_deny"
    elif ((rc == 6)); then
        if [[ "$stack" == "6" && -n "$RAW_PROXY" && -n "$(resolve_a "$host")" ]]; then
            echo "noipv6"
        else
            echo "dnserr"
        fi
    else
        echo "block"
    fi
}

probe_mail_and_dnsbl() {
    local stack="$1" ip="$2" ptr="$3" dir="$4" ptr_db_ok="${5:-1}"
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
                local mx="" mx_raw="" mx_dns_ok=0
                if command -v dig >/dev/null 2>&1; then
                    mx_raw=$(dig +noall +comments +answer +time=2 +tries=1 MX "$dom" 2>/dev/null || true)
                    [[ "$mx_raw" =~ status:[[:space:]]*(NOERROR|NXDOMAIN) ]] && mx_dns_ok=1
                    mx=$(printf '%s\n' "$mx_raw" | awk '
                        NF >= 5 && $(NF-3) == "IN" && $(NF-2) == "MX" && $(NF-1) ~ /^[0-9]+$/ { print $(NF-1), $NF; next }
                        NF == 2 && $1 ~ /^[0-9]+$/ { print $1, $2 }
                    ' | sort -n | awk 'NR==1{print $2}')
                    mx="${mx%.}"
                    [[ "$mx" =~ ^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || mx=""
                    [[ -n "$mx" ]] && mx_dns_ok=1
                else
                    mx_dns_ok=1
                fi
                [[ -z "$mx" ]] && mx="$fb_mx"
                local st="block"
                if [[ -n "$mx" ]]; then
                    if [[ "$stack" == "6" && -z "$RAW_PROXY" ]]; then
                        if [[ -n "$(resolve_aaaa "$mx")" ]]; then
                            st=$(smtp_handshake "$stack" "smtp" "$mx" "25" "$ehlo_host")
                        elif [[ -n "$(resolve_a "$mx")" ]]; then
                            st="noipv6"
                        elif command -v dig >/dev/null 2>&1; then
                            local aaaa_raw=""
                            aaaa_raw=$(dig +noall +comments +answer +time=2 +tries=1 AAAA "$mx" 2>/dev/null || true)
                            if [[ "$aaaa_raw" =~ status:[[:space:]]*(NOERROR|NXDOMAIN) ]]; then
                                st="noipv6"
                            else
                                st="dnserr"
                            fi
                        else
                            st="dnserr"
                        fi
                    elif ((mx_dns_ok == 0)) && [[ "$RAW_PROXY" != socks5h://* && -z "$(resolve_a "$mx")" ]]; then
                        st="dnserr"
                    else
                        st=$(smtp_handshake "$stack" "smtp" "$mx" "25" "$ehlo_host")
                    fi
                fi
                echo "$st" >"$dir/smtp_$name"
            ) &
        done
    fi

    # 2. Mail rDNS / FCrDNS (Forward-Confirmed reverse DNS) validation
    (
        local eff_ptr="$ptr" rdns_status_ok=0
        if [[ -z "$eff_ptr" ]] && command -v dig >/dev/null 2>&1; then
            local ptr_raw=""
            ptr_raw=$(dig +noall +comments +answer +time=2 +tries=1 -x "$ip" 2>/dev/null || true)
            [[ "$ptr_raw" =~ status:[[:space:]]*(NOERROR|NXDOMAIN) ]] && rdns_status_ok=1
            eff_ptr=$(printf '%s\n' "$ptr_raw" | awk '
                NF >= 5 && $(NF-2) == "IN" && $(NF-1) == "PTR" { print $NF; exit }
                NF == 1 && $1 !~ /^;/ && $1 ~ /^[A-Za-z0-9.-]+\.[A-Za-z]{2,}\.?$/ { print $1; exit }
            ')
            eff_ptr="${eff_ptr%.}"
            [[ "$eff_ptr" =~ ^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || eff_ptr=""
        fi
        if [[ -z "$eff_ptr" ]]; then
            if ((rdns_status_ok == 1 || ptr_db_ok == 1)); then
                echo "missing|" >"$dir/mail_fcrdns"
            else
                echo "unknown|" >"$dir/mail_fcrdns"
            fi
        else
            local clean_ptr="${eff_ptr%.}" fwd_raw="" fwd_ips="" fwd_dns_ok=0 matched=0 is_dyn=0
            if [[ "${clean_ptr,,}" =~ (dynamic|dhcp|pool|broadband|adsl|cable|pppoe|in-addr\.arpa|ip6\.arpa) ]]; then
                is_dyn=1
            fi
            if command -v dig >/dev/null 2>&1; then
                local q_rr="A"
                [[ "$stack" == "6" ]] && q_rr="AAAA"
                fwd_raw=$(dig +noall +comments +answer +time=2 +tries=1 "$q_rr" "$clean_ptr" 2>/dev/null || true)
                [[ "$fwd_raw" =~ status:[[:space:]]*(NOERROR|NXDOMAIN) ]] && fwd_dns_ok=1
                fwd_ips=$(printf '%s\n' "$fwd_raw" | awk -v q="$q_rr" '
                    NF >= 5 && $(NF-2) == "IN" && $(NF-1) == q { print $NF; next }
                    NF == 1 && $1 !~ /^;/ && ($1 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ || $1 ~ /^[0-9A-Fa-f:]+$/) { print $1 }
                ')
            elif command -v getent >/dev/null 2>&1; then
                fwd_ips=$(getent ahosts "$clean_ptr" 2>/dev/null | awk '{print $1}' || true)
                [[ -n "$fwd_ips" ]] && fwd_dns_ok=1
            fi
            local fip
            for fip in $fwd_ips; do
                if same_canonical_ip "$fip" "$ip"; then
                    matched=1
                    break
                fi
            done
            if [[ $matched -eq 1 && $is_dyn -eq 0 ]]; then
                echo "pass|$clean_ptr" >"$dir/mail_fcrdns"
            elif [[ $matched -eq 1 && $is_dyn -eq 1 ]]; then
                echo "dyn|$clean_ptr" >"$dir/mail_fcrdns"
            elif [[ -z "$fwd_ips" && $fwd_dns_ok -eq 0 ]]; then
                echo "unknown|$clean_ptr" >"$dir/mail_fcrdns"
            elif [[ $is_dyn -eq 1 ]]; then
                echo "mismatch_dyn|$clean_ptr" >"$dir/mail_fcrdns"
            else
                echo "mismatch|$clean_ptr" >"$dir/mail_fcrdns"
            fi
        fi
    ) &

    # 3. External Mail IP Reputation Websites & Authoritative DNSBL (Dual-Stack IPv4 + IPv6)
    local rev_ip=""
    local -a active_dnsbls=() aux_fam=()
    ((HAS_V4 == 1)) && [[ -z "$RAW_PROXY" ]] && aux_fam=(-4)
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
            mxt_tok=$(curl_aux "${aux_fam[@]}" -fsS --max-time 4 "https://mxtoolbox.com/api/v1/user" -A "$UA_CHROME" | jq -r '.TempAuthKey // empty' 2>/dev/null || true)
            if [[ -n "$mxt_tok" ]]; then
                mxt_html=$(curl_aux "${aux_fam[@]}" -fsS --max-time 7 -G "https://mxtoolbox.com/api/v1/Lookup" \
                    --data-urlencode "command=blacklist" \
                    --data-urlencode "argument=${ip}" \
                    --data-urlencode "resultIndex=1" \
                    --data-urlencode "disableRhsbl=true" \
                    --data-urlencode "format=2" \
                    -H "TempAuthorization: $mxt_tok" -A "$UA_CHROME" | jq -r '.HTML_Value // empty' 2>/dev/null || true)
                if [[ -n "$mxt_html" ]]; then
                    local mxt_clean
                    mxt_clean=$(printf '%s' "$mxt_html" | sed -E 's/NOT([[:space:]]|&nbsp;)+LISTED//gi')
                    ok_cnt=$(printf '%s' "$mxt_clean" | grep -oE 'alt=.Status Ok.' | wc -l | tr -d ' ')
                    list_cnt=$(printf '%s' "$mxt_clean" | grep -oE '(&nbsp;|[[:space:]>])LISTED</td>' | wc -l | tr -d ' ')
                    list_names=$(printf '%s' "$mxt_clean" | grep -oE '(&nbsp;|[[:space:]>])LISTED</td><td[^>]*><span class="bld_name">[^<]+' | sed -E 's/.*>//' | paste -sd ',' - || true)
                    local tot=$((ok_cnt + list_cnt))
                    if ((tot > 0)); then
                        echo "${list_cnt}|${tot}|${list_names}" >"$dir/web_mxtoolbox"
                    fi
                fi
            fi
        ) &

        # 3b. Blocklist.de Abuse/Mail Server Attack API (supports IPv4 & IPv6)
        (
            local blde att="" rep=""
            blde=$(curl_aux "${aux_fam[@]}" -fsS --max-time 5 -G "https://api.blocklist.de/api.php" --data-urlencode "ip=${ip}")
            if [[ "$blde" == *"attacks:"* && "$blde" == *"reports:"* ]]; then
                att=$(printf '%s' "$blde" | grep -oE 'attacks:[[:space:]]*[0-9]+' | grep -oE '[0-9]+' | head -n 1 || true)
                rep=$(printf '%s' "$blde" | grep -oE 'reports:[[:space:]]*[0-9]+' | grep -oE '[0-9]+' | head -n 1 || true)
                if [[ "$att" =~ ^[0-9]+$ && "$rep" =~ ^[0-9]+$ ]]; then
                    echo "${att}|${rep}" >"$dir/web_blocklistde"
                fi
            fi
        ) &

        # 3c. StopForumSpam API (supports IPv4 & IPv6)
        (
            local sfs app freq
            sfs=$(curl_aux "${aux_fam[@]}" -fsS --max-time 5 -G "https://api.stopforumspam.org/api" --data-urlencode "ip=${ip}" --data-urlencode "json=")
            if [[ -n "$sfs" ]] && jq -e 'type == "object" and .success == 1 and (.ip | type == "object") and (.ip.appears != null)' <<<"$sfs" >/dev/null 2>&1; then
                app=$(jq -r '.ip.appears // 0' <<<"$sfs" 2>/dev/null || echo "0")
                freq=$(jq -r '.ip.frequency // 0' <<<"$sfs" 2>/dev/null || echo "0")
                echo "${app}|${freq}" >"$dir/web_sfs"
            fi
        ) &

        # 3d. Spamhaus Direct Authoritative NS Query (with safe local-resolver fallback) + RFC 5782 DNSBLs
        if command -v dig >/dev/null 2>&1; then
            local tc_re='flags:[^;]*[[:space:]]tc([[:space:];]|$)'
            (
                local sh_raw sh_verdict sh_st sh_tag
                sh_raw=$(dig +noall +comments +answer +time=2 +tries=1 @a.gns.spamhaus.org "${rev_ip}.zen.spamhaus.org" A 2>/dev/null || true)
                if [[ "$sh_raw" =~ $tc_re ]]; then
                    sh_raw=$(dig +tcp +noall +comments +answer +time=2 +tries=1 @a.gns.spamhaus.org "${rev_ip}.zen.spamhaus.org" A 2>/dev/null || true)
                fi
                sh_verdict=$(classify_dnsbl_dig_output "zen.spamhaus.org" "$sh_raw")
                if [[ "$sh_verdict" == "skip|"* ]]; then
                    sh_raw=$(dig +noall +comments +answer +time=2 +tries=1 "${rev_ip}.zen.spamhaus.org" A 2>/dev/null || true)
                    if [[ "$sh_raw" =~ $tc_re ]]; then
                        sh_raw=$(dig +tcp +noall +comments +answer +time=2 +tries=1 "${rev_ip}.zen.spamhaus.org" A 2>/dev/null || true)
                    fi
                    sh_verdict=$(classify_dnsbl_dig_output "zen.spamhaus.org" "$sh_raw")
                fi
                IFS='|' read -r sh_st sh_tag <<<"$sh_verdict"
                case "$sh_st" in
                    clean)
                        echo "clean|" >"$dir/web_spamhaus"
                        echo "clean|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org" ;;
                    listed)
                        echo "listed|${sh_tag:-ZEN}" >"$dir/web_spamhaus"
                        echo "listed|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org" ;;
                    marked)
                        echo "pbl|${sh_tag:-PBL}" >"$dir/web_spamhaus"
                        echo "marked|zen.spamhaus.org" >"$dir/bl_zen.spamhaus.org" ;;
                esac
            ) &

            local bl
            for bl in "${active_dnsbls[@]}"; do
                bl="${bl// /}"
                [[ -z "$bl" || "$bl" == "zen.spamhaus.org" ]] && continue
                (
                    local raw_out verdict bst
                    raw_out=$(dig +noall +comments +answer +time=2 +tries=1 "${rev_ip}.${bl}" A 2>/dev/null || true)
                    if [[ "$raw_out" =~ $tc_re ]]; then
                        raw_out=$(dig +tcp +noall +comments +answer +time=2 +tries=1 "${rev_ip}.${bl}" A 2>/dev/null || true)
                    fi
                    verdict=$(classify_dnsbl_dig_output "$bl" "$raw_out")
                    bst="${verdict%%|*}"
                    case "$bst" in
                        clean|marked|listed)
                            echo "${bst}|${bl}" >"$dir/bl_${bl}" ;;
                    esac
                ) &
            done
        fi
    fi
    wait

    # Summarize overall Port 25 outbound status from MX handshake results
    if [[ ! -f "$dir/mail_local" ]]; then
        local n_ok=0 n_rej=0 n_ban=0 n_px=0 n_blk=0 n_no6=0 n_dns=0 entry name st
        for entry in "${MAIL_PROVIDERS[@]}"; do
            name="${entry%%:*}"
            st=""
            [[ -f "$dir/smtp_$name" ]] && st=$(cat "$dir/smtp_$name")
            case "$st" in
                ok)         ((++n_ok)) ;;
                reject)     ((++n_rej)) ;;
                banner)     ((++n_ban)) ;;
                proxy_deny) ((++n_px)) ;;
                noipv6)     ((++n_no6)) ;;
                dnserr)     ((++n_dns)) ;;
                *)          ((++n_blk)) ;;
            esac
        done
        if ((n_ok > 0)); then
            echo "ok" >"$dir/mail_local"
        elif ((n_rej > 0)); then
            echo "reject" >"$dir/mail_local"
        elif ((n_ban > 0)); then
            echo "banner" >"$dir/mail_local"
        elif ((n_px > 0)) && [[ -n "$RAW_PROXY" ]]; then
            echo "proxy_deny" >"$dir/mail_local"
        elif ((n_blk > 0)); then
            echo "block" >"$dir/mail_local"
        elif ((n_no6 > 0)); then
            echo "noipv6" >"$dir/mail_local"
        elif ((n_dns > 0)); then
            echo "dnserr" >"$dir/mail_local"
        else
            echo "block" >"$dir/mail_local"
        fi
    fi
}

# ==============================================================================
# Score Bar Renderer (xykt/IPQuality Visual Style)

# Pure multi-DB IP ownership classifier (returns: dual_isp | isp | single_isp_hosting | enterprise | hosting | unknown)
# Requires positive attribution evidence; never defaults zero-data responses or pure Edu/Gov/Org networks to hosting.
classify_ip_ownership() {
    local res_u="${1:-0}" host_u="${2:-0}" ent_u="${3:-0}"
    local com_isp="${4:-0}" com_host="${5:-0}" com_ent="${6:-0}"
    local srv_y="${7:-0}" srv_n="${8:-0}" dual_pairs="${9:-0}"
    local dual_isp="${10:-}" ippure_res="${11:-}" net_type="${12:-}" lease_matched="${13:-}" c_isp="${14:-0}"

    local has_res_signal=0 has_host_signal=0 has_ent_signal=0 is_majority_host=0
    if ((res_u > 0)) || [[ "$ippure_res" == "true" || "$net_type" == "consumer_isp_likely" ]]; then
        has_res_signal=1
    fi
    if ((host_u > 0 || com_host > 0 || srv_y > 0)) || \
       [[ "$ippure_res" == "false" || "$lease_matched" == "true" || "$dual_isp" == "single_isp_hosting" ]]; then
        has_host_signal=1
    fi
    if ((ent_u > 0 || com_ent > 0)); then
        has_ent_signal=1
    fi
    if ((host_u > res_u)) || \
       ((host_u == res_u && host_u > 0 && com_host > com_isp)) || \
       ((srv_y > 0 && srv_y >= srv_n && host_u >= 1)) || \
       [[ "$lease_matched" == "true" && ( $host_u -ge 1 || $com_host -ge 1 || $srv_y -ge 1 ) ]]; then
        is_majority_host=1
    fi

    if [[ "$lease_matched" != "true" && $is_majority_host -eq 0 ]] && ((com_isp > com_host)) && \
       { [[ "$dual_isp" == "dual_isp" ]] || { [[ -z "$dual_isp" ]] && ((dual_pairs >= 2 || (dual_pairs >= 1 && res_u > host_u))); }; }; then
        printf 'dual_isp\n'
    elif [[ $has_res_signal -eq 1 && $is_majority_host -eq 0 ]] && ((res_u > host_u || srv_n > srv_y)); then
        printf 'isp\n'
    elif [[ "$dual_isp" == "single_isp_hosting" ]] || { [[ "$lease_matched" == "true" && "$c_isp" == "1" ]]; }; then
        printf 'single_isp_hosting\n'
    elif ((is_majority_host == 0 && has_host_signal == 0 && has_ent_signal == 1)); then
        printf 'enterprise\n'
    elif ((has_host_signal == 1 || is_majority_host == 1)); then
        printf 'hosting\n'
    else
        printf 'unknown\n'
    fi
}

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
    probe_db_proxycheck "$stack" "$ip" "$dir/proxycheck" &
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

    local ptr ptr_db_ok=0
    if [[ "$(kv_get "$dir/ipforai" "ptr_checked")" == "1" || \
          "$(kv_get "$dir/iplark" "ptr_checked")" == "1" || \
          "$(kv_get "$dir/ipregistry" "ptr_checked")" == "1" || \
          "$(kv_get "$dir/ipapicom" "ptr_checked")" == "1" ]]; then
        ptr_db_ok=1
    fi
    ptr=$(kv_get "$dir/ipforai" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/iplark" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/ipregistry" "ptr")
    [[ -z "$ptr" ]] && ptr=$(kv_get "$dir/ipapicom" "ptr")

    # ---------------- Stage 3 + 4 (Concurrent): Smart Regional Unlock + Mail & DNSBL ----------------
    local mail_pid=""
    if [[ $SKIP_MAIL -eq 0 ]]; then
        ((quiet_buf == 0)) && start_spinner "$ip_disp" "${L[prog_mail]}" 78
        probe_mail_and_dnsbl "$stack" "$ip" "$ptr" "$dir" "$ptr_db_ok" &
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
    local asn="" org="" lat="" lon="" post="" tz="" cc="" reg_cc="" city_str="" country_name="" reg_name="" dms="" map_url=""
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
    asn="${asn#[Aa][Ss]}"
    [[ "$asn" =~ ^[0-9]+$ ]] || asn=""
    local asn_unassigned=0
    [[ "$(kv_get "$dir/pfxhist" "asn_unassigned")" == "1" ]] && asn_unassigned=1
    org=""
    local rdap_as_org ripe_as_org org_cand org_clean
    rdap_as_org=$(kv_get "$dir/pfxhist" "rdap_as_org")
    ripe_as_org=$(kv_get "$dir/pfxhist" "ripe_as_org")
    for org_cand in \
        "$rdap_as_org" \
        "$ripe_as_org" \
        "$(kv_get "$dir/ipforai" "as_org")" \
        "$(kv_get "$dir/ippure" "org")" \
        "$(kv_get "$dir/ipforai" "org")"; do
        org_clean="$org_cand"
        if [[ $FULL_IP -eq 0 && -n "$org_clean" ]]; then
            org_clean=$(printf '%s' "$org_clean" | sed -E 's/[[:space:]]*\([A-Za-z0-9]+(-[A-Za-z0-9]+)+\)[[:space:]]*$//')
            org_clean=$(mask_inline_ips "$org_clean")
        fi
        if ! is_bad_org_name "$org_clean"; then
            org="$org_clean"
            break
        fi
    done

    cc="$cc_primary"
    local rir_cc rdap_cc w_cc sub_reg_cc fb_reg_cc reg_disp=""
    rir_cc=$(kv_get "$dir/pfxhist" "rir_cc")
    rdap_cc=$(kv_get "$dir/pfxhist" "rdap_cc")
    w_cc=$(kv_get "$dir/pfxhist" "w_cc")
    fb_reg_cc=$(kv_get "$dir/ipforai" "reg_cc")
    [[ "$rir_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && rir_cc=""
    [[ "$rdap_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && rdap_cc=""
    [[ "$w_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && w_cc=""
    [[ "$fb_reg_cc" =~ ^(EU|ZZ|XX|AP)$ ]] && fb_reg_cc=""
    sub_reg_cc="${rdap_cc:-$w_cc}"
    reg_cc="${rir_cc:-${sub_reg_cc:-$fb_reg_cc}}"
    local eff_reg_cc="${sub_reg_cc:-${rir_cc:-$fb_reg_cc}}"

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
    [[ -n "$eff_reg_cc" ]] && reg_name=$(iso2_to_display_name "$eff_reg_cc")
    if [[ -n "$eff_reg_cc" ]]; then
        reg_disp="[${eff_reg_cc}]${reg_name}"
        if [[ -n "$rir_cc" && -n "$sub_reg_cc" && "$rir_cc" != "$sub_reg_cc" ]]; then
            local parent_reg_name
            parent_reg_name=$(iso2_to_display_name "$rir_cc")
            if [[ "$LANG_CODE" == "cn" ]]; then
                reg_disp="[${sub_reg_cc}]${reg_name} (父网:[${rir_cc}]${parent_reg_name})"
            else
                reg_disp="[${sub_reg_cc}]${reg_name} (Parent:[${rir_cc}]${parent_reg_name})"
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
        if [[ "$yt_st" =~ ^(yes|noprem|cn|captcha)$ ]] && [[ "$yt_st" == "cn" || -n "$yt_cc" ]]; then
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

    # Native vs Broadcast vs Unverified (Strictly authoritative 5-RIR delegation/RDAP/WHOIS + active BGP Anycast table;
    # never fabricates Native IP when RIR/WHOIS registration country or GeoIP consensus is unavailable)
    local auth_status_chk bgp_anycast actual_geo_cc is_native=-1
    auth_status_chk="$(kv_get "$dir/pfxhist" "rdap_type") $(kv_get "$dir/pfxhist" "w_status") $(kv_get "$dir/pfxhist" "rdap_name") $(kv_get "$dir/pfxhist" "w_netname")"
    bgp_anycast=$(kv_get "$dir/pfxhist" "bgp_anycast")
    actual_geo_cc=$(resolve_consensus_geo_cc "$cc" \
        "$(kv_get "$dir/ipinfo" "cc")" \
        "$(kv_get "$dir/ipregistry" "cc")" \
        "$(kv_get "$dir/scamalytics" "cc")" \
        "$(kv_get "$dir/ipwhois" "cc")" \
        "$(kv_get "$dir/ipapicom" "cc")" \
        "$(kv_get "$dir/ipquery" "cc")")
    is_native=$(resolve_is_native_ip "$actual_geo_cc" "$rir_cc" "$sub_reg_cc" "$auth_status_chk" "${bgp_anycast:-0}" "$fb_reg_cc")

    local dual_isp ippure_res net_type
    dual_isp=$(kv_get "$dir/ipforai" "dual_isp")
    ippure_res=$(kv_get "$dir/ippure" "is_res")
    net_type=$(kv_get "$dir/ipforai" "net_type")

    # Pre-extract multi-DB usage/company types & server risk flags for cross-validated ownership voting
    local ai_px_avail ai_px_num ai_px_type ai_threat ai_ab_hit ai_acc_raw
    local ai_proxy="" ai_tor="" ai_vpn="" ai_srv="" ai_abuse="" ai_bot=""
    ai_px_avail=$(kv_get "$dir/ipforai" "px_avail")
    ai_px_num=$(kv_get "$dir/ipforai" "px_is_proxy")
    ai_px_type=$(kv_get "$dir/ipforai" "px_type")
    ai_threat=$(kv_get "$dir/ipforai" "px_threat")
    ai_ab_hit=$(kv_get "$dir/ipforai" "ab_hit")
    ai_acc_raw=$(kv_get "$dir/ipforai" "access_type")

    local u_ippure u_ipforai u_ipreg raw_px_usage u_ipinfo u_ipapi
    u_ippure=$(kv_get "$dir/ippure" "utype")
    u_ipforai="$ai_acc_raw"
    [[ -z "$u_ipforai" || "$u_ipforai" == "unknown" ]] && u_ipforai=$(kv_get "$dir/ipforai" "net_type")
    [[ "$net_type" == *"_proxy"* ]] && u_ipforai="$net_type"
    u_ipreg=$(kv_get "$dir/ipregistry" "utype")
    raw_px_usage=$(kv_get "$dir/ipforai" "px_usage")
    if [[ "$ai_px_avail" == "false" ]]; then
        raw_px_usage=""
        ai_px_num=""
        ai_px_type=""
        ai_threat=""
    fi
    u_ipinfo=$(kv_get "$dir/ipinfo" "utype")
    u_ipapi=$(kv_get "$dir/ipapicom" "utype")

    local c_ipforai c_ipreg c_ipinfo c_ipq
    c_ipforai=$(kv_get "$dir/ipforai" "as_cat")
    c_ipreg=$(kv_get "$dir/ipregistry" "ctype")
    c_ipinfo=$(kv_get "$dir/ipinfo" "ctype")
    c_ipq=$(kv_get "$dir/ipquery" "ctype")

    local eff_px_usage="$raw_px_usage"

    local has_px_bool=0 has_px_type=0 has_px_usage=0 has_net_ev=0 has_acc_ev=0 has_acc_nonpx=0
    [[ "${ai_px_num,,}" =~ ^(0|1|true|false)$ ]] && has_px_bool=1
    if [[ -n "$ai_px_type" ]] && ! [[ "${ai_px_type,,}" =~ ^(unknown|null|-|none|n/a|na)$ ]]; then
        has_px_type=1
    fi
    if [[ -n "$eff_px_usage" ]] && ! [[ "${eff_px_usage,,}" =~ ^(unknown|null|-|none|n/a|na)$ ]]; then
        has_px_usage=1
    fi
    if [[ "$ai_px_type" == "-" ]] && ((has_px_bool == 1 && has_px_usage == 1)); then
        has_px_type=1
    fi
    [[ -n "$net_type" && "${net_type,,}" != "unknown" ]] && has_net_ev=1
    [[ -n "$ai_acc_raw" && "${ai_acc_raw,,}" != "unknown" ]] && has_acc_ev=1
    [[ $has_acc_ev -eq 1 && "$ai_acc_raw" != *"proxy"* ]] && has_acc_nonpx=1

    if [[ "${ai_px_num,,}" == "true" || "$ai_px_num" == "1" || "$net_type" == *"_proxy"* || "$ai_acc_raw" == "proxy_network" ]]; then
        ai_proxy="true"
    elif ((has_px_bool == 1 || has_net_ev == 1 || has_acc_ev == 1)); then
        ai_proxy="false"
    fi

    if [[ "$ai_px_type" == "TOR" || "$net_type" == "tor_exit" ]]; then
        ai_tor="true"
    elif ((has_px_type == 1 || has_net_ev == 1)); then
        ai_tor="false"
    fi

    if [[ "$ai_px_type" == "VPN" || "$net_type" == "vpn_proxy" ]]; then
        ai_vpn="true"
    elif ((has_px_type == 1 || has_net_ev == 1)); then
        ai_vpn="false"
    fi

    if [[ "$ai_px_type" == "DCH" || "${eff_px_usage^^}" == "DCH" || "$u_ipforai" == "datacenter"* || "$u_ipforai" == "public_cloud" || "$net_type" == "datacenter"* || "$net_type" == "public_cloud" ]]; then
        ai_srv="true"
    elif ((has_px_type == 1 || has_px_usage == 1 || has_net_ev == 1 || has_acc_nonpx == 1)); then
        ai_srv="false"
    fi

    if [[ "$ai_ab_hit" == "true" ]] || { [[ "$ai_px_avail" != "false" && -n "$ai_threat" ]] && ! [[ "${ai_threat,,}" =~ ^(-|none|null|false|0|clean|low|unknown|n/a|na|unspecified|undetermined)$ ]]; }; then
        ai_abuse="true"
    elif [[ "$ai_ab_hit" == "false" ]] || { [[ "$ai_px_avail" != "false" && "${ai_threat,,}" =~ ^(-|none|clean|false|0)$ ]] && ((has_px_bool == 1 || has_px_usage == 1)); }; then
        ai_abuse="false"
    fi

    if [[ "$ai_px_type" == "SES" || "${eff_px_usage^^}" == "SES" || "$net_type" == *"crawler"* || "$net_type" == *"bot"* ]]; then
        ai_bot="true"
    elif ((has_px_type == 1 || has_net_ev == 1)); then
        ai_bot="false"
    fi

    local res_use_votes=0 host_use_votes=0 ent_use_votes=0 com_isp_votes=0 com_host_votes=0 com_ent_votes=0 srv_yes_votes=0 srv_no_votes=0 u_tok c_tok s_tok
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
    _is_ent_type() {
        case "${1,,}" in
            business|com|commercial|corporate|business_broadband|enterprise|education|edu|educational|government|gov|banking|organization|org|nonprofit) return 0 ;;
            *) return 1 ;;
        esac
    }
    for u_tok in "$u_ippure" "$u_ipforai" "$u_ipreg" "$raw_px_usage" "$u_ipinfo" "$u_ipapi"; do
        if _is_isp_type "$u_tok"; then
            ((++res_use_votes))
        elif _is_host_type "$u_tok"; then
            ((++host_use_votes))
        elif _is_ent_type "$u_tok"; then
            ((++ent_use_votes))
        fi
    done
    for c_tok in "$c_ipforai" "$c_ipreg" "$c_ipinfo" "$c_ipq"; do
        if _is_isp_type "$c_tok"; then
            ((++com_isp_votes))
        elif _is_host_type "$c_tok"; then
            ((++com_host_votes))
        elif _is_ent_type "$c_tok"; then
            ((++com_ent_votes))
        fi
    done
    local dual_pair_hits=0 c_ipforai_is_isp=0
    _is_isp_type "$u_ipinfo" && _is_isp_type "$c_ipinfo" && ((++dual_pair_hits))
    _is_isp_type "$u_ipreg" && _is_isp_type "$c_ipreg" && ((++dual_pair_hits))
    _is_isp_type "$c_ipforai" && c_ipforai_is_isp=1

    for s_tok in \
        "$ai_srv" \
        "$(kv_get "$dir/ipregistry" "srv")" \
        "$(kv_get "$dir/scamalytics" "srv")" \
        "$(kv_get "$dir/ipwhois" "srv")" \
        "$(kv_get "$dir/ipinfo" "srv")" \
        "$(kv_get "$dir/ipquery" "srv")" \
        "$(kv_get "$dir/ipapicom" "srv")"; do
        if [[ "$s_tok" == "true" ]]; then
            ((++srv_yes_votes))
        elif [[ "$s_tok" == "false" ]]; then
            ((++srv_no_votes))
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
        if [[ "$lease_matched" == "true" ]]; then
            lease_name=$(kv_get "$dir/ipforai" "lease_name")
            lease_mnt=$(kv_get "$dir/ipforai" "lease_mnt")
            lease_pfx=$(kv_get "$dir/ipforai" "lease_pfx")
        else
            lease_matched="false"
            lease_name=""
            lease_mnt=""
            lease_pfx=""
        fi
    fi

    local ownership_attr
    ownership_attr=$(classify_ip_ownership \
        "$res_use_votes" "$host_use_votes" "$ent_use_votes" \
        "$com_isp_votes" "$com_host_votes" "$com_ent_votes" \
        "$srv_yes_votes" "$srv_no_votes" "$dual_pair_hits" \
        "$dual_isp" "$ippure_res" "$net_type" "$lease_matched" "$c_ipforai_is_isp")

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
    local l2_org="" l2_cand l2_clean
    for l2_cand in "$rdap_org_strict" "$w_org_strict" "$w_descr" "$shared_mnt_org" "$rdap_org_admin" "$irr_descr" "$sub_org"; do
        l2_clean="$l2_cand"
        if [[ $FULL_IP -eq 0 && -n "$l2_clean" ]]; then
            l2_clean=$(printf '%s' "$l2_clean" | sed -E 's/[[:space:]]*\([A-Za-z0-9]+(-[A-Za-z0-9]+)+\)[[:space:]]*$//')
            l2_clean=$(mask_inline_ips "$l2_clean")
        fi
        if ! is_bad_org_name "$l2_clean"; then
            l2_org="$l2_clean"
            break
        fi
    done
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
            ((++hop_idx))
        done
    fi

    if ((${#plain_bgp_parts[@]} > 0)); then
        local joined_hops
        joined_hops=$(printf '%s -> ' "${plain_bgp_parts[@]}")
        joined_hops="${joined_hops% -> }"
        [[ -n "$hist_plain" ]] && hist_plain+=" | "
        hist_plain+="$joined_hops"
    fi

    local s_ippure_n s_scam_n s_pxc_n s_airisk_n
    s_ippure_n=$(norm_risk_score "$(kv_get "$dir/ippure" "score")")
    s_scam_n=$(norm_risk_score "$(kv_get "$dir/scamalytics" "score")")
    s_pxc_n=$(norm_risk_score "$(kv_get "$dir/proxycheck" "score")")
    s_airisk_n=$(invert_env_to_risk_score "$(kv_get "$dir/ipforai" "env_score")")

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
        elif ((asn_unassigned == 1)); then
            printf "${Font_Cyan}%s${Font_Yellow}%s${Font_Suffix}\n" "${L[s1_asn]}" "${L[s1_noasn]}"
        else
            printf "${Font_Cyan}%s${Font_Yellow}%s${Font_Suffix}\n" "${L[s1_asn]}" "${L[s1_unkasn]}"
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
        elif [[ $is_native -eq 0 ]]; then
            printf "${Back_Red}${Font_White}${Font_B}%s${Font_Suffix} " "${L[s1_bcast]}"
        else
            printf "${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix} " "${L[s1_unver]}"
        fi
        case "$ownership_attr" in
            dual_isp)           printf "${Back_Green}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_dual_isp]}" ;;
            isp)                printf "${Back_Green}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_isp]}" ;;
            single_isp_hosting) printf "${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_single_host]}" ;;
            enterprise)         printf "${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_ent]}" ;;
            unknown)            printf "${Back_Yellow}${Font_White}${Font_B}%s${Font_Suffix}" "${L[s1_own_unk]}" ;;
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
            "$(center_ascii "IPQuery" 10)" \
            "$(center_ascii "IPinfo" 10)" \
            "$(center_ascii "ip-api" 10)"
        printf "${Font_Cyan}%s${Font_Suffix}%b%b%b%b%b%b\n" \
            "${L[s2_use]}" \
            "$(type_badge "$u_ippure")" \
            "$(type_badge "$u_ipforai")" \
            "$(type_badge "$u_ipreg")" \
            "$(type_badge "$c_ipq")" \
            "$(type_badge "$u_ipinfo")" \
            "$(type_badge "$u_ipapi")"
        printf "${Font_Cyan}%s${Font_Suffix}%b%b%b%b%b%b\n" \
            "${L[s2_com]}" \
            "$(type_badge "")" \
            "$(type_badge "$c_ipforai")" \
            "$(type_badge "$c_ipreg")" \
            "$(type_badge "")" \
            "$(type_badge "$c_ipinfo")" \
            "$(type_badge "")"

        # Section 3: Risk Score
        print_section_header "${L[s3_title]}"
        printf "%b\n" "${L[s3_range]}"

        local s_int
        if [[ -n "$s_ippure_n" ]]; then
            s_int=$((10#${s_ippure_n%%.*}))
            local r_lbl="${L[r_low]}"
            ((s_int < 10)) && r_lbl="${L[r_vlow]}"
            ((s_int >= 25 && s_int < 55)) && r_lbl="${L[r_med]}"
            ((s_int >= 55 && s_int < 80)) && r_lbl="${L[r_high]}"
            ((s_int >= 80)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "IPPure" "$s_ippure_n" "$s_ippure_n" 25 55 100 8 "$r_lbl"
        fi

        if [[ -n "$s_scam_n" ]]; then
            s_int=$((10#${s_scam_n%%.*}))
            local r_lbl="${L[r_low]}"
            ((s_int < 10)) && r_lbl="${L[r_vlow]}"
            ((s_int >= 20 && s_int < 60)) && r_lbl="${L[r_med]}"
            ((s_int >= 60 && s_int < 90)) && r_lbl="${L[r_high]}"
            ((s_int >= 90)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "Scamalytics" "$s_scam_n" "$s_scam_n" 20 60 100 13 "$r_lbl"
        fi

        if [[ -n "$s_pxc_n" ]]; then
            s_int=$((10#${s_pxc_n%%.*}))
            local r_lbl="${L[r_low]}"
            ((s_int < 10)) && r_lbl="${L[r_vlow]}"
            ((s_int >= 33 && s_int < 66)) && r_lbl="${L[r_med]}"
            ((s_int >= 66 && s_int < 85)) && r_lbl="${L[r_high]}"
            ((s_int >= 85)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "ProxyCheck" "$s_pxc_n" "$s_pxc_n" 33 66 100 12 "$r_lbl"
        fi

        if [[ -n "$s_airisk_n" ]]; then
            s_int=$((10#${s_airisk_n%%.*}))
            local r_lbl="${L[r_low]}"
            ((s_int <= 10)) && r_lbl="${L[r_vlow]}"
            ((s_int >= 20 && s_int <= 50)) && r_lbl="${L[r_med]}"
            ((s_int > 50 && s_int < 80)) && r_lbl="${L[r_high]}"
            ((s_int >= 80)) && r_lbl="${L[r_vhigh]}"
            render_score_bar "IPForAI" "$s_airisk_n" "$s_airisk_n" 20 55 100 9 "$r_lbl"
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
                        "banner")     p25_txt="${L[s6_p25_banner]}" ;;
                        "reject")     p25_txt="${L[s6_p25_rej]}" ;;
                        "proxy_deny") p25_txt="${L[s6_p25_px_no]}"; listen_note="" ;;
                        "noipv6")     p25_txt="${L[s6_p25_no6]}"; listen_note="" ;;
                        "dnserr")     p25_txt="${L[s6_p25_dnserr]}"; listen_note="" ;;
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
                        [[ "$st" == "ok" || "$st" == "reject" || "$st" == "banner" ]] && any_mx_conn=1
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
                                ok)            mx_badge="+${Back_Green}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
                                reject|banner) mx_badge="!${Back_Yellow}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
                                noipv6|dnserr) mx_badge="~${Font_D}${name}${Font_Suffix}" ;;
                                *)             mx_badge="-${Back_Red}${Font_White}${Font_B}${name}${Font_Suffix}" ;;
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
                    elif [[ "$mail_st" != "noipv6" && "$mail_st" != "dnserr" ]]; then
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
                            unknown)      printf "${Font_Yellow}Unverified (DNS Lookup Timeout/Unavailable)${Font_Suffix}\n" ;;
                            *)            printf "${Font_Red}Missing PTR (Direct Port 25 mail likely rejected)${Font_Suffix}\n" ;;
                        esac
                    else
                        case "$fc_st" in
                            pass)         printf "${Font_Green}通过（PTR 正反向解析闭环）${Font_Suffix}\n" ;;
                            dyn)          printf "${Font_Yellow}受限（正反向闭环，但属动态/泛解析特征）${Font_Suffix}\n" ;;
                            mismatch_dyn) printf "${Font_Yellow}未闭环（泛解析特征且正向未指回本 IP）${Font_Suffix}\n" ;;
                            mismatch)     printf "${Font_Yellow}未闭环（存在 PTR 记录，但正向未指回本 IP）${Font_Suffix}\n" ;;
                            unknown)      printf "${Font_Yellow}待验（反向或正向 DNS 查询不可用）${Font_Suffix}\n" ;;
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
                        local b_a b_r
                        IFS='|' read -r b_a b_r <"$dir/web_blocklistde"
                        if [[ "${b_a:-0}" == "0" && "${b_r:-0}" == "0" ]]; then
                            add_web_badge "$Back_Green" "Blocklist.de:0"
                        elif [[ "${b_r:-0}" != "0" ]]; then
                            add_web_badge "$Back_Red" "Blocklist.de:${b_r}"
                        else
                            add_web_badge "$Back_Red" "Blocklist.de:${b_a}"
                        fi
                    fi
                    if [[ -f "$dir/web_sfs" ]]; then
                        local s_ap s_fr s_hit
                        IFS='|' read -r s_ap s_fr <"$dir/web_sfs"
                        if [[ "${s_ap:-0}" == "0" ]]; then
                            add_web_badge "$Back_Green" "StopForumSpam:0"
                        else
                            s_hit="$s_fr"
                            [[ -z "$s_hit" || "$s_hit" == "0" ]] && s_hit="$s_ap"
                            add_web_badge "$Back_Red" "StopForumSpam:${s_hit}"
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
                        ((++bl_t))
                        IFS='|' read -r bst bname <"$bf"
                        case "$bst" in
                            clean)  ((++bl_c)) ;;
                            marked) ((++bl_m)) ;;
                            listed) ((++bl_b)); bl_hits+=("$bname") ;;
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
                    else
                        printf "${Font_Cyan}%s%b\n" "${L[s6_dnsbl]}" "${L[s6_bl_err]}"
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
            ((++bl_t))
            IFS='|' read -r bst _ <"$bf"
            case "$bst" in clean) ((++bl_c)) ;; marked) ((++bl_m)) ;; listed) ((++bl_b)) ;; esac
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
            --arg reg_cc "$eff_reg_cc" \
            --arg rir_reg_cc "$reg_cc" \
            --arg tz "$tz" \
            --arg ggeo "$gem_loc" \
            --arg gcc "$gem_cc" \
            --arg mcc "$meta_cc" \
            --arg mcountry "$meta_name" \
            --argjson native "$(if [[ $is_native -eq 1 ]]; then echo true; elif [[ $is_native -eq 0 ]]; then echo false; else echo null; fi)" \
            --arg ownership "$ownership_attr" \
            --argjson skip_mail "$SKIP_MAIL" \
            --arg s_ippure "$s_ippure_n" \
            --arg s_scam "$s_scam_n" \
            --arg s_proxycheck "$s_pxc_n" \
            --arg s_ipforai_risk "$s_airisk_n" \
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
                basic: ({
                    asn: (if $asn=="" then null else ("AS"+$asn) end),
                    organization: (if $org=="" then null else $org end),
                    prefixAssignment: (if $prefix_assign=="" then null else $prefix_assign end),
                    leasePlatform: (if $lease_platform=="" then null else $lease_platform end),
                    prefixHistory: (if $prefix_history=="" then null else $prefix_history end),
                    city: (if $city=="" then null else $city end),
                    countryCode: (if $cc=="" then null else $cc end),
                    registeredCountryCode: (if $reg_cc=="" then null else $reg_cc end)
                } + (if ($rir_reg_cc != "" and $rir_reg_cc != $reg_cc) then { parentRegisteredCountryCode: $rir_reg_cc } else {} end) + {
                    timezone: (if $tz=="" then null else $tz end),
                    googleGeo: (if $ggeo=="" then null else { location: $ggeo, countryCode: $gcc } end),
                    metaGeo: (if $mcc=="" then null else { countryCode: $mcc, country: $mcountry } end),
                    isNative: $native,
                    ownership: (if ($ownership=="" or $ownership=="unknown") then null else $ownership end)
                }),
                scores: {
                    ippureFraudScore: ($s_ippure | tonumber? // null),
                    scamalyticsScore: ($s_scam | tonumber? // null),
                    proxycheckRiskScore: ($s_proxycheck | tonumber? // null),
                    ipforaiRiskScore: ($s_ipforai_risk | tonumber? // null)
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
        render_report_svg "Server DeepProbe · IPv${stack} · ${ip_disp}" "$(svg_output_target_path "ip_v${stack}")" 1 <<<"$report_body" || exit $?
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
                limited) tag="⚠️ Limited" ;;
                captcha) tag="⚠️ CAPTCHA" ;;
                ro_edit) tag="⚠️ EditBlocked" ;;
                pending) tag="⏳ Pending" ;;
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
                limited) tag="⚠️ 受约束" ;;
                captcha) tag="⚠️ 需验证" ;;
                ro_edit) tag="⚠️ 禁编辑" ;;
                pending) tag="⏳ 待支持" ;;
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
        local nat_md own_md reg_md org_md="${org//|//}" l2_md="${l2_plain//|//}" lease_md="${lease_name//|//}"
        local asn_md
        if [[ -n "$asn" ]]; then
            asn_md="AS${asn}"
        elif ((asn_unassigned == 1)); then
            asn_md="${L[s1_noasn]}"
        else
            asn_md="${L[s1_unkasn]}"
        fi
        if ((cn)); then
            if [[ $is_native -eq 1 ]]; then nat_md="原生 IP"; elif [[ $is_native -eq 0 ]]; then nat_md="广播 IP"; else nat_md="归属待验"; fi
            case "$ownership_attr" in
                dual_isp)           own_md="双 ISP 家宽" ;;
                isp)                own_md="家宽 ISP" ;;
                single_isp_hosting) own_md="单 ISP 托管" ;;
                enterprise)         own_md="政企 / 教育网" ;;
                unknown)            own_md="类型未知" ;;
                *)                  own_md="机房 / 云托管" ;;
            esac
            reg_md="\`[${eff_reg_cc:--}]\`"
            if [[ -n "$rir_cc" && -n "$sub_reg_cc" && "$rir_cc" != "$sub_reg_cc" ]]; then
                reg_md="\`[${sub_reg_cc}]\` (父网 \`[${rir_cc}]\`)"
            fi
            printf "### IPv%s 质量与流媒体/AI 解锁（\`%s\`）\n\n" "$stack" "$ip_disp"
            [[ -n "$img_url" ]] && printf "![IPv%s 质量与解锁报告](%s)\n\n" "$stack" "$img_url"
            printf "| 基础与风控维度 | 检测结果 |\n| :--- | :--- |\n"
            printf "| **ASN / 组织** | \`%s\` · %s |\n" "$asn_md" "${org_md:-未知}"
            [[ -n "$l2_md" ]] && printf "| **网段归属** | \`%s\`%s |\n" "$l2_md" "${lease_md:+ · 租赁平台: \`$lease_md\`}"
            printf "| **地区与属性** | 注册地 %s / 使用地 \`[%s] %s\` · **%s · %s** |\n" "$reg_md" "${cc:--}" "${country_name:-}" "$nat_md" "$own_md"
            if [[ -n "$gem_loc" || -n "$meta_cc" ]]; then
                printf "| **Google / Meta 定位** | Google: \`[%s] %s\` · Meta: \`[%s] %s\` |\n" "${gem_cc:-?}" "${gem_loc:--}" "${meta_cc:-?}" "${meta_name:--}"
            fi
        else
            if [[ $is_native -eq 1 ]]; then nat_md="Native IP"; elif [[ $is_native -eq 0 ]]; then nat_md="Broadcast IP"; else nat_md="Unverified"; fi
            case "$ownership_attr" in
                dual_isp)           own_md="Dual-ISP Residential" ;;
                isp)                own_md="Residential ISP" ;;
                single_isp_hosting) own_md="Single-ISP Hosting" ;;
                enterprise)         own_md="Enterprise / Edu" ;;
                unknown)            own_md="Unknown Type" ;;
                *)                  own_md="Datacenter / Cloud" ;;
            esac
            reg_md="\`[${eff_reg_cc:--}]\`"
            if [[ -n "$rir_cc" && -n "$sub_reg_cc" && "$rir_cc" != "$sub_reg_cc" ]]; then
                reg_md="\`[${sub_reg_cc}]\` (Parent \`[${rir_cc}]\`)"
            fi
            printf "### IPv%s Quality & Unlock Report (\`%s\`)\n\n" "$stack" "$ip_disp"
            [[ -n "$img_url" ]] && printf "![IPv%s Quality Report](%s)\n\n" "$stack" "$img_url"
            printf "| Attribute | Value |\n| :--- | :--- |\n"
            printf "| **ASN / Org** | \`%s\` · %s |\n" "$asn_md" "${org_md:-Unknown}"
            [[ -n "$l2_md" ]] && printf "| **Prefix / Subnet** | \`%s\`%s |\n" "$l2_md" "${lease_md:+ · Lease: \`$lease_md\`}"
            printf "| **Geo & Type** | Reg %s / Geo \`[%s] %s\` · **%s · %s** |\n" "$reg_md" "${cc:--}" "${country_name:-}" "$nat_md" "$own_md"
            if [[ -n "$gem_loc" || -n "$meta_cc" ]]; then
                printf "| **Google / Meta Geo** | Google: \`[%s] %s\` · Meta: \`[%s] %s\` |\n" "${gem_cc:-?}" "${gem_loc:--}" "${meta_cc:-?}" "${meta_name:--}"
            fi
        fi

        if ((cn)); then
            printf "| **多源风险评分** | IPPure: \`%s\` · Scamalytics: \`%s\` · ProxyCheck: \`%s\` · IPForAI: \`%s\` |\n" \
                "${s_ippure_n:-N/A}" "${s_scam_n:-N/A}" "${s_pxc_n:-N/A}" "${s_airisk_n:-N/A}"
        else
            printf "| **Risk Scores** | IPPure: \`%s\` · Scamalytics: \`%s\` · ProxyCheck: \`%s\` · IPForAI: \`%s\` |\n" \
                "${s_ippure_n:-N/A}" "${s_scam_n:-N/A}" "${s_pxc_n:-N/A}" "${s_airisk_n:-N/A}"
        fi

        if [[ $SKIP_MAIL -eq 0 ]]; then
            local mp25="" mfcr="" bl_t=0 bl_b=0 bf bst
            [[ -f "$dir/mail_local" ]] && mp25=$(cat "$dir/mail_local")
            [[ -f "$dir/mail_fcrdns" ]] && mfcr=$(cut -d'|' -f1 <"$dir/mail_fcrdns")
            for bf in "$dir"/bl_*; do
                [[ -f "$bf" ]] || continue
                ((++bl_t))
                IFS='|' read -r bst _ <"$bf"
                [[ "$bst" == "listed" ]] && ((++bl_b))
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
    local ip_live_av=-1
    IFS='|' read -r _ ip_live_av _ _ <<<"$(read_live_mem_kb)"
    # Run IPv4 and IPv6 concurrently when >= 384 MiB RAM is free; fall back to sequential on ultra-low-RAM (<384 MiB) boxes
    if [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 && $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 ]] && ((ip_live_av < 0 || ip_live_av >= 393216)); then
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
