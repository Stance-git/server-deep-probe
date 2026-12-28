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
