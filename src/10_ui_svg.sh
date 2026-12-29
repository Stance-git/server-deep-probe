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
            proxy*|*_proxy|vpn*|tor*)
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
            proxy*|*_proxy|vpn*|tor*)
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

# Expand ONLY literal \033[ ANSI CSI prefixes without decoding backslashes in untrusted text
_expand_ansi_esc() {
    printf '%s' "${1//\\033\[/$'\033['}"
}

# Terminal display width (ASCII/Latin=1, combining=0, CJK/Fullwidth=2)
display_width() {
    local expanded
    expanded=$(_expand_ansi_esc "$1")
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
    local txt
    txt=$(_expand_ansi_esc "$1")
    local target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w < target_w)); then
        printf "%s%*s" "$txt" "$((target_w - cur_w))" ""
    else
        printf "%s" "$txt"
    fi
}

# Left-pad UTF-8/ANSI text to exact display width
pad_cols_left() {
    local txt
    txt=$(_expand_ansi_esc "$1")
    local target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w < target_w)); then
        printf "%*s%s" "$((target_w - cur_w))" "" "$txt"
    else
        printf "%s" "$txt"
    fi
}

# Center UTF-8/ANSI text inside exact display width
center_cols() {
    local txt
    txt=$(_expand_ansi_esc "$1")
    local target_w="$2"
    local cur_w
    cur_w=$(display_width "$txt")
    if ((cur_w >= target_w)); then
        printf "%s" "$txt"
        return
    fi
    local left=$(((target_w - cur_w) / 2))
    local right=$((target_w - cur_w - left))
    printf "%*s%s%*s" "$left" "" "$txt" "$right" ""
}

center_line_72() {
    local text
    text=$(_expand_ansi_esc "$1")
    local w
    w=$(display_width "$text")
    local pad=$(((72 - w) / 2))
    ((pad < 0)) && pad=0
    printf "%*s%s\n" "$pad" "" "$text"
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

# Normalize numeric risk score in [0, 100] (strips octal-prone leading zeros; rejects <0, >100, non-numeric)
norm_risk_score() {
    local raw="${1:-}"
    [[ "$raw" =~ ^[0-9]+(\.[0-9]+)?$ ]] || return 0
    LC_ALL=C awk -v s="$raw" 'BEGIN {
        v = s + 0
        if (v < 0 || v > 100) exit
        if (index(s, ".") > 0) {
            out = sprintf("%.2f", v)
            sub(/0+$/, "", out)
            sub(/\.$/, "", out)
            print out
        } else {
            printf "%d\n", int(v + 0.000001)
        }
    }'
}

invert_env_to_risk_score() {
    local norm
    norm=$(norm_risk_score "${1:-}")
    [[ -n "$norm" ]] || return 0
    LC_ALL=C awk -v s="$norm" 'BEGIN {
        v = 100 - (s + 0)
        if (v < 0) v = 0
        if (v > 100) v = 100
        if (index(s, ".") > 0) {
            out = sprintf("%.2f", v)
            sub(/0+$/, "", out)
            sub(/\.$/, "", out)
            print out
        } else {
            printf "%d\n", int(v + 0.5)
        }
    }'
}

# Risk score bar (Green -> Yellow -> Red; lower = better)
render_score_bar() {
    local label="$1" disp_txt="$2" val_raw="$3" p3="$4" p4="$5" p5="$6" lbl_w="$7" risk_txt="$8"
    local val_int="${val_raw%%.*}"
    val_int=$((10#${val_int:-0}))
    local val="$val_int"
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
    unset NO_PROXY no_proxy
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

resolve_a() {
    local host="$1" ip=""
    if command -v dig >/dev/null 2>&1; then
        ip=$(dig +short +time=2 +tries=1 A "$host" 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1)
    fi
    if [[ -z "$ip" ]] && command -v getent >/dev/null 2>&1; then
        ip=$(getent ahostsv4 "$host" 2>/dev/null | awk 'NR==1 && $1 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ {print $1; exit}')
    fi
    printf '%s' "$ip"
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
    local -a q_args=()
    if [[ -n "$RAW_PROXY" ]]; then
        q_args+=(--noproxy '')
        [[ -n "$USE_NIC" ]] && q_args+=(--interface "$USE_NIC")
        # Add -x only if caller did not already pass -x / --proxy explicitly
        local has_px=0 a
        for a in "$@"; do
            if [[ "$a" == "-x" || "$a" == "--proxy" || "$a" == --proxy=* ]]; then
                has_px=1; break
            fi
        done
        ((has_px == 0)) && q_args+=(-x "$PROXY_REMOTE")
    elif [[ -n "$USE_NIC" ]]; then
        q_args+=(--noproxy '*')
    fi
    curl -q -A "$UA_CHROME" "${q_args[@]}" "$@"
}

curl_aux() {
    local -a aux_args=()
    if [[ -n "$RAW_PROXY" ]]; then
        aux_args+=(--noproxy '')
        [[ -n "$USE_NIC" ]] && aux_args+=(--interface "$USE_NIC")
        aux_args+=(-x "$PROXY_REMOTE")
    elif [[ -n "$USE_NIC" ]]; then
        aux_args+=(--noproxy '*' --interface "$USE_NIC")
    fi
    curl -q -A "$UA_CHROME" "${aux_args[@]}" "$@" 2>/dev/null || true
}

curl_s() {
    local stack="$1"
    local url="$2"
    shift 2

    local -a args=()
    [[ -n "$USE_NIC" ]] && args+=(--interface "$USE_NIC")

    if [[ -z "$RAW_PROXY" ]]; then
        if [[ -n "$USE_NIC" ]]; then
            if [[ "$stack" == "4" ]] && is_valid_ipv6 "$USE_NIC"; then return 6; fi
            if [[ "$stack" == "6" ]] && is_valid_ipv4 "$USE_NIC"; then return 6; fi
        fi
        args+=("-$stack")
        curl_q "${args[@]}" "$@" "$url"
        return $?
    fi

    if [[ $PROXY_IS_SOCKS -eq 1 ]]; then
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

        if [[ "$stack" == "4" ]]; then
            if is_valid_ipv4 "$host"; then
                args+=(-4 -x "$PROXY_LOCAL")
                curl_q "${args[@]}" "$@" "$url"
                return $?
            fi
            if [[ "$RAW_PROXY" == socks5h://* ]]; then
                # Pin IPv4 via single-shot local A lookup when local DNS works; fall back to remote
                # SOCKS5h DNS only when local A resolution is unavailable (never running curl twice).
                local a4
                a4=$(resolve_a "$host")
                if [[ -n "$a4" ]]; then
                    args+=(-x "$PROXY_LOCAL" --resolve "${host}:${port}:${a4}")
                else
                    args+=(-x "$PROXY_REMOTE")
                fi
                curl_q "${args[@]}" "$@" "$url"
                return $?
            fi
            args+=(-4 -x "$PROXY_LOCAL")
            curl_q "${args[@]}" "$@" "$url"
            return $?
        else
            if [[ "$host" == *:* ]]; then
                args+=(-x "$PROXY_REMOTE")
                curl_q "${args[@]}" "$@" "$url"
                return $?
            fi

            local aaaa
            aaaa=$(resolve_aaaa "$host")
            if [[ -z "$aaaa" ]]; then
                if [[ "$RAW_PROXY" == socks5h://* ]]; then
                    # Only fall back to remote SOCKS5h DNS on stack=6 when local DNS itself is offline;
                    # if local DNS resolves A for $host (or canary AAAA), $host has no AAAA (IPv4-only)
                    # and must return 6 (noipv6) instead of leaking an IPv4 connection onto IPv6 results!
                    if [[ -n "$(resolve_a "$host")" || -n "$(resolve_aaaa "cloudflare.com")" || -n "$(resolve_aaaa "www.google.com")" ]]; then
                        return 6
                    fi
                    args+=(-x "$PROXY_REMOTE")
                    curl_q "${args[@]}" "$@" "$url"
                    return $?
                fi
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
    local -a octets=()
    read -r -a octets <<<"$ip"
    local o
    for o in "${octets[@]}"; do
        [[ "$o" =~ ^0[0-9]+$ ]] && return 1
        ((10#$o >= 0 && 10#$o <= 255)) || return 1
    done
    return 0
}

# Canonicalize IPv4 ("v4:d.d.d.d") or RFC 4291 IPv6 ("v6:<32-hex>"); outputs empty string if invalid
canon_ip() {
    local raw="${1:-}"
    [[ -n "$raw" ]] || return 0
    LC_ALL=C awk -v S="$raw" '
    BEGIN {
        gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", S)
        sub(/%.*/, "", S)
        if (S == "") exit
        if (index(S, ":") == 0) {
            n = split(S, a, ".")
            if (n != 4) exit
            for (i = 1; i <= 4; i++) {
                if (a[i] !~ /^[0-9]+$/ || (length(a[i]) > 1 && substr(a[i], 1, 1) == "0")) exit
                v = a[i] + 0
                if (v < 0 || v > 255) exit
                a[i] = v
            }
            printf "v4:%d.%d.%d.%d", a[1], a[2], a[3], a[4]
            exit
        }
        if (S ~ /:::/ || S ~ /^:[^:]/ || S ~ /[^:]:$/ || S !~ /^[0-9a-fA-F:]+$/) exit
        tmp = S
        if (gsub(/::/, "::", tmp) > 1) exit
        pos = index(S, "::")
        idx = 0
        if (pos > 0) {
            ls = substr(S, 1, pos - 1)
            rs = substr(S, pos + 2)
            nl = (ls == "" ? 0 : split(ls, la, ":"))
            nr = (rs == "" ? 0 : split(rs, ra, ":"))
            for (i = 1; i <= nl; i++) if (la[i] == "") exit
            for (i = 1; i <= nr; i++) if (ra[i] == "") exit
            z = 8 - nl - nr
            if (z < 1) exit
            for (i = 1; i <= nl; i++) g[++idx] = la[i]
            for (i = 1; i <= z; i++)  g[++idx] = "0"
            for (i = 1; i <= nr; i++) g[++idx] = ra[i]
        } else {
            idx = split(S, g, ":")
            if (idx != 8) exit
        }
        hex32 = ""
        for (i = 1; i <= 8; i++) {
            h = tolower(g[i])
            if (h !~ /^[0-9a-f]+$/ || length(h) < 1 || length(h) > 4) exit
            while (length(h) < 4) h = "0" h
            hex32 = hex32 h
        }
        printf "v6:%s", hex32
    }'
}

same_canonical_ip() {
    local c1 c2
    c1=$(canon_ip "${1:-}")
    [[ -n "$c1" ]] || return 1
    c2=$(canon_ip "${2:-}")
    [[ -n "$c2" && "$c1" == "$c2" ]]
}

is_valid_ipv6() {
    local ip="${1:-}"
    [[ "$ip" == *:* && "$ip" =~ ^[0-9a-fA-F:]+$ ]] || return 1
    local c
    c=$(canon_ip "$ip")
    [[ "$c" == v6:* ]]
}

# Resolve -i <iface|ip> into family-consistent (status|dev|ip):
#   status = "none" (USE_NIC unset), "ok" (matched interface/IP for fam), or "mismatch" (-i gave IP of other stack)
resolve_outbound_binding() {
    local fam="${1:-4}"
    if [[ -z "$USE_NIC" ]]; then
        printf 'none||\n'
        return 0
    fi
    local b_dev="" b_ip=""
    if is_valid_ipv4 "$USE_NIC"; then
        if [[ "$fam" != "4" ]]; then
            printf 'mismatch||\n'
            return 0
        fi
        b_ip="$USE_NIC"
        if command -v ip >/dev/null 2>&1; then
            b_dev=$(ip -4 -o addr show 2>/dev/null | awk -v t="$USE_NIC" '{split($4,a,"/"); if (a[1]==t) {print $2; exit}}')
        fi
        printf 'ok|%s|%s\n' "$b_dev" "$b_ip"
        return 0
    fi
    if is_valid_ipv6 "$USE_NIC"; then
        if [[ "$fam" != "6" ]]; then
            printf 'mismatch||\n'
            return 0
        fi
        b_ip="$USE_NIC"
        if command -v ip >/dev/null 2>&1; then
            b_dev=$(ip -6 -o addr show 2>/dev/null | awk -v t="${USE_NIC,,}" '{split(tolower($4),a,"/"); if (a[1]==t) {print $2; exit}}')
        fi
        printf 'ok|%s|%s\n' "$b_dev" "$b_ip"
        return 0
    fi
    b_dev="$USE_NIC"
    if command -v ip >/dev/null 2>&1; then
        b_ip=$(ip -"${fam}" -o addr show dev "$USE_NIC" scope global 2>/dev/null | awk 'NR==1 {split($4,a,"/"); print a[1]}')
        if [[ -z "$b_ip" && "$fam" == "4" ]]; then
            b_ip=$(ip -4 -o addr show dev "$USE_NIC" 2>/dev/null | awk 'NR==1 {split($4,a,"/"); print a[1]}')
        fi
    fi
    printf 'ok|%s|%s\n' "$b_dev" "$b_ip"
}

detect_egress_ips() {
    IPV4=""
    IPV6=""
    HAS_V4=0
    HAS_V6=0

    local nic_only_v6=0 nic_only_v4=0
    if [[ -n "$USE_NIC" && -z "$RAW_PROXY" ]]; then
        is_valid_ipv6 "$USE_NIC" && nic_only_v6=1
        is_valid_ipv4 "$USE_NIC" && nic_only_v4=1
    fi

    if [[ $CHECK_V4 -eq 1 && $nic_only_v6 -eq 0 ]]; then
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
                if [[ -z "$resp" && "$RAW_PROXY" == socks5h://* ]]; then
                    resp=$(curl_q ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" -fsS --max-time 4 "$api" 2>/dev/null || true)
                fi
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

    if [[ $CHECK_V6 -eq 1 && $nic_only_v4 -eq 0 ]]; then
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

_mask_single_prefix() {
    local pfx="$1"
    pfx=$(printf '%s' "$pfx" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    [[ -n "$pfx" ]] || return 0
    local mask_part="" addr_part="$pfx" raw_plen=""
    if [[ "$pfx" == */* ]]; then
        addr_part="${pfx%%/*}"
        raw_plen="${pfx#*/}"
    fi
    if [[ "$addr_part" == *:* ]]; then
        if [[ "$addr_part" =~ ^([0-9A-Fa-f:]+)[[:space:]]*-[[:space:]]*([0-9A-Fa-f:]+)$ ]]; then
            local v6_l="${BASH_REMATCH[1]}" v6_r="${BASH_REMATCH[2]}"
            printf '%s - %s' "$(_mask_single_prefix "$v6_l")" "$(_mask_single_prefix "$v6_r")"
            return
        fi
        local plen_num=-1
        if [[ "$raw_plen" =~ ^0*([0-9]{1,3})$ ]]; then
            plen_num=$((10#${BASH_REMATCH[1]}))
            ((plen_num <= 128)) && mask_part="/${plen_num}"
        fi
        if [[ -n "$mask_part" ]] && ((plen_num >= 0 && plen_num <= 32)); then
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
        local o1="${BASH_REMATCH[1]}" o2="${BASH_REMATCH[2]}"
        if [[ "$raw_plen" =~ ^0*([0-9]{1,3})$ ]]; then
            local plen4=$((10#${BASH_REMATCH[1]}))
            ((plen4 <= 32)) && mask_part="/${plen4}"
        fi
        printf "%s.%s.*.*%s" "$o1" "$o2" "$mask_part"
    else
        mask_inline_ips "$pfx"
    fi
}

mask_prefix() {
    local pfx="$1"
    if [[ -z "$pfx" || $FULL_IP -eq 1 ]]; then
        printf '%s' "$pfx"
        return
    fi
    if [[ "$pfx" == *,* || "$pfx" == *";"* ]]; then
        local -a _mp_parts=() _mp_out=()
        local seg mseg
        IFS=',;' read -r -a _mp_parts <<<"$pfx"
        for seg in "${_mp_parts[@]}"; do
            mseg=$(_mask_single_prefix "$seg")
            [[ -n "$mseg" ]] && _mp_out+=("$mseg")
        done
        local joined="" idx
        for ((idx = 0; idx < ${#_mp_out[@]}; idx++)); do
            ((idx > 0)) && joined+=", "
            joined+="${_mp_out[idx]}"
        done
        printf '%s' "$joined"
        return
    fi
    _mask_single_prefix "$pfx"
}

mask_inline_ips() {
    local txt="${1:-}"
    if [[ -z "$txt" || ${FULL_IP:-0} -eq 1 ]]; then
        printf '%s' "$txt"
        return
    fi
    LC_ALL=C awk '
    function valid_v6_core(s,   tmp, pos, ls, rs, nl, nr, la, ra, i, z, idx, g, h) {
        if (s ~ /:::/ || s ~ /^:[^:]/ || s ~ /[^:]:$/ || s !~ /^[0-9A-Fa-f:]+$/) return ""
        tmp = s
        if (gsub(/::/, "::", tmp) > 1) return ""
        pos = index(s, "::")
        idx = 0
        if (pos > 0) {
            ls = substr(s, 1, pos - 1)
            rs = substr(s, pos + 2)
            nl = (ls == "" ? 0 : split(ls, la, ":"))
            nr = (rs == "" ? 0 : split(rs, ra, ":"))
            for (i = 1; i <= nl; i++) if (la[i] == "") return ""
            for (i = 1; i <= nr; i++) if (ra[i] == "") return ""
            z = 8 - nl - nr
            if (z < 1) return ""
            for (i = 1; i <= nl; i++) g[++idx] = la[i]
            for (i = 1; i <= z; i++)  g[++idx] = "0"
            for (i = 1; i <= nr; i++) g[++idx] = ra[i]
        } else {
            idx = split(s, g, ":")
            if (idx != 8) return ""
        }
        for (i = 1; i <= 8; i++) {
            h = g[i]
            if (h !~ /^[0-9A-Fa-f]+$/ || length(h) < 1 || length(h) > 4) return ""
        }
        return tolower(g[1]) ":" tolower(g[2]) ":*:*:*:*:*:*"
    }
    {
        line = $0
        out = ""
        while (match(line, /[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}/)) {
            pre = substr(line, 1, RSTART - 1)
            tok = substr(line, RSTART, RLENGTH)
            post = substr(line, RSTART + RLENGTH)
            split(tok, o, ".")
            if (o[1]+0 <= 255 && o[2]+0 <= 255 && o[3]+0 <= 255 && o[4]+0 <= 255) {
                out = out pre o[1] "." o[2] ".*.*"
            } else {
                out = out pre tok
            }
            line = post
        }
        line = out line
        out = ""
        while (match(line, /[0-9A-Fa-f:]{2,}/)) {
            pre = substr(line, 1, RSTART - 1)
            tok = substr(line, RSTART, RLENGTH)
            post = substr(line, RSTART + RLENGTH)
            pch = (length(pre) > 0 ? substr(pre, length(pre), 1) : "")
            if (tok ~ /^:[^:]/) {
                pre = pre ":"
                tok = substr(tok, 2)
                pch = ":"
            } else if (pch ~ /[G-Zg-z_]/ && index(tok, ":") > 1 && substr(tok, index(tok, ":"), 2) != "::") {
                k = index(tok, ":")
                pre = pre substr(tok, 1, k)
                tok = substr(tok, k + 1)
                pch = ":"
            }
            nch = (length(post) > 0 ? substr(post, 1, 1) : "")
            if (tok ~ /[^:]:$/) {
                post = ":" post
                tok = substr(tok, 1, length(tok) - 1)
                nch = ":"
            } else if (nch ~ /[G-Zg-z_]/ && match(tok, /[^:]:[0-9A-Fa-f]+$/)) {
                k = RSTART + 1
                post = substr(tok, k) post
                tok = substr(tok, 1, RSTART)
                nch = ":"
            }
            masked = ""
            if (index(tok, ":") > 0 && pch !~ /[A-Za-z0-9_]/ && nch !~ /[A-Za-z0-9_]/) {
                masked = valid_v6_core(tok)
            }
            out = out pre (masked != "" ? masked : tok)
            line = post
        }
        printf "%s%s", (NR > 1 ? "\n" : ""), out line
    }' <<<"$txt"
}

# ----------------------------- Dependencies -----------------------------------
_pkg_is_installed() {
    local mgr="$1" pkg="$2"
    case "$mgr" in
        apt)            dpkg-query -W -f='${db:Status-Abbrev}\n' "$pkg" 2>/dev/null | grep -q '^ii' ;;
        dnf|yum|zypper) rpm -q "$pkg" >/dev/null 2>&1 ;;
        apk)            apk info -e "$pkg" >/dev/null 2>&1 ;;
        pacman)         pacman -Qi "$pkg" >/dev/null 2>&1 ;;
        *)              return 1 ;;
    esac
}

_snapshot_installed_pkgs() {
    local mgr="$1"
    case "$mgr" in
        apt)            dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null | awk '$1 ~ /^ii/ {print $2}' | LC_ALL=C sort -u ;;
        dnf|yum|zypper) rpm -qa --qf '%{NAME}\n' 2>/dev/null | LC_ALL=C sort -u ;;
        apk)            apk info 2>/dev/null | LC_ALL=C sort -u ;;
        pacman)         pacman -Qq 2>/dev/null | LC_ALL=C sort -u ;;
    esac
}

# Resolve exact packages owned by a single install transaction: root package + transitive deps inside step_delta
# Excludes any unrelated package installed concurrently by another task during the same window.
_resolve_tx_owned_pkgs() {
    local mgr="$1" root_pkg="$2"; shift 2
    local -a delta=("$@")
    if ((${#delta[@]} == 0)); then
        _pkg_is_installed "$mgr" "$root_pkg" && printf '%s\n' "$root_pkg"
        return 0
    fi
    if ((${#delta[@]} == 1)) && [[ "${delta[0]}" == "$root_pkg" ]]; then
        printf '%s\n' "$root_pkg"
        return 0
    fi

    case "$mgr" in
        apt)
            local meta=""
            meta=$(dpkg-query -W -f='${Package}|${Depends},${Pre-Depends}|${Provides}\n' "$root_pkg" "${delta[@]}" 2>/dev/null || true)
            LC_ALL=C awk -F'|' -v root="$root_pkg" -v dlist="${delta[*]}" '
            BEGIN {
                nd = split(dlist, da, " ")
                for (i = 1; i <= nd; i++) if (da[i] != "") in_delta[da[i]] = 1
                in_delta[root] = 1
            }
            NF >= 2 && $1 != "" {
                pkg = $1
                sub(/:.*/, "", pkg)
                deps_raw[pkg] = $2
                np = split($3, pa, ",")
                for (i = 1; i <= np; i++) {
                    t = pa[i]
                    gsub(/^[ \t]+|[ \t]+$/, "", t)
                    sub(/[ \t(].*$/, "", t)
                    sub(/:.*/, "", t)
                    if (t != "" && in_delta[pkg]) prov[t] = prov[t] " " pkg
                }
            }
            END {
                qh = 1; qt = 1; q[1] = root; vis[root] = 1
                while (qh <= qt) {
                    cur = q[qh++]
                    raw = deps_raw[cur]
                    gsub(/\|/, ",", raw)
                    m = split(raw, arr, ",")
                    for (i = 1; i <= m; i++) {
                        t = arr[i]
                        gsub(/^[ \t]+|[ \t]+$/, "", t)
                        sub(/[ \t(].*$/, "", t)
                        sub(/:.*/, "", t)
                        if (t == "") continue
                        if (in_delta[t] && !vis[t]) { vis[t] = 1; q[++qt] = t }
                        if (t in prov) {
                            k = split(prov[t], pv, " ")
                            for (j = 1; j <= k; j++) {
                                p2 = pv[j]
                                if (p2 != "" && in_delta[p2] && !vis[p2]) { vis[p2] = 1; q[++qt] = p2 }
                            }
                        }
                    }
                }
                for (i = 1; i <= qt; i++) print q[i]
            }' <<<"$meta"
            ;;
        apk)
            local -A in_d=() vis=()
            local p dep
            for p in "$root_pkg" "${delta[@]}"; do [[ -n "$p" ]] && in_d["$p"]=1; done
            local -a queue=("$root_pkg")
            vis["$root_pkg"]=1
            local idx=0
            while ((idx < ${#queue[@]})); do
                p="${queue[$idx]}"; idx=$((idx + 1))
                while IFS= read -r dep; do
                    dep="${dep%%[<>=~]*}"
                    dep="${dep#so:}"; dep="${dep%% *}"
                    if [[ -n "$dep" && -n "${in_d[$dep]:-}" && -z "${vis[$dep]:-}" ]]; then
                        vis["$dep"]=1
                        queue+=("$dep")
                    fi
                done < <(apk info -R "$p" 2>/dev/null | awk 'NR>1 && NF>0 {print $1}')
            done
            printf '%s\n' "${queue[@]}"
            ;;
        dnf|yum|zypper)
            local -A in_d=() vis=()
            local p req prov_p
            for p in "$root_pkg" "${delta[@]}"; do [[ -n "$p" ]] && in_d["$p"]=1; done
            local -a queue=("$root_pkg")
            vis["$root_pkg"]=1
            local idx=0
            while ((idx < ${#queue[@]})); do
                p="${queue[$idx]}"; idx=$((idx + 1))
                while IFS= read -r req; do
                    req="${req%% *}"
                    [[ -z "$req" || "$req" == rpmlib* ]] && continue
                    if [[ -n "${in_d[$req]:-}" && -z "${vis[$req]:-}" ]]; then
                        vis["$req"]=1
                        queue+=("$req")
                    else
                        while IFS= read -r prov_p; do
                            if [[ -n "$prov_p" && -n "${in_d[$prov_p]:-}" && -z "${vis[$prov_p]:-}" ]]; then
                                vis["$prov_p"]=1
                                queue+=("$prov_p")
                            fi
                        done < <(rpm -q --whatprovides "$req" --qf '%{NAME}\n' 2>/dev/null || true)
                    fi
                done < <(rpm -q --requires "$p" 2>/dev/null || true)
            done
            printf '%s\n' "${queue[@]}"
            ;;
        pacman)
            local -A in_d=() vis=()
            local p dep
            for p in "$root_pkg" "${delta[@]}"; do [[ -n "$p" ]] && in_d["$p"]=1; done
            local -a queue=("$root_pkg")
            vis["$root_pkg"]=1
            local idx=0
            while ((idx < ${#queue[@]})); do
                p="${queue[$idx]}"; idx=$((idx + 1))
                while IFS= read -r dep; do
                    dep="${dep%%[<>=:]*}"
                    if [[ -n "$dep" && -n "${in_d[$dep]:-}" && -z "${vis[$dep]:-}" ]]; then
                        vis["$dep"]=1
                        queue+=("$dep")
                    fi
                done < <(LC_ALL=C pacman -Qi "$p" 2>/dev/null | awk -F: '/^Depends On/ {gsub(/[ \t]+/, "\n", $2); print $2}')
            done
            printf '%s\n' "${queue[@]}"
            ;;
        *)
            printf '%s\n' "$root_pkg"
            ;;
    esac
}

_append_unique_temp_pkg() {
    local pkg="$1" existing
    [[ -z "$pkg" ]] && return 0
    for existing in "${SDP_TEMP_PKGS[@]}"; do
        [[ "$existing" == "$pkg" ]] && return 0
    done
    SDP_TEMP_PKGS+=("$pkg")
}

_install_tracked_pkg_any() {
    local mgr="$1" sudo_cmd="$2"; shift 2
    local cand
    for cand in "$@"; do
        [[ -z "$cand" ]] && continue
        if _pkg_is_installed "$mgr" "$cand"; then
            return 0
        fi
        local pre_snap="" post_snap="" ok=0
        pre_snap=$(_snapshot_installed_pkgs "$mgr")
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
            post_snap=$(_snapshot_installed_pkgs "$mgr")
            local -a step_delta=() owned_pkgs=()
            if [[ -n "$pre_snap" && -n "$post_snap" ]]; then
                mapfile -t step_delta < <(LC_ALL=C comm -13 <(printf '%s\n' "$pre_snap") <(printf '%s\n' "$post_snap") 2>/dev/null || true)
            fi
            mapfile -t owned_pkgs < <(_resolve_tx_owned_pkgs "$mgr" "$cand" "${step_delta[@]}")
            if ((${#owned_pkgs[@]} > 0)); then
                local op
                for op in "${owned_pkgs[@]}"; do
                    _append_unique_temp_pkg "$op"
                done
            else
                _append_unique_temp_pkg "$cand"
            fi
            hash -r 2>/dev/null || true
            return 0
        fi
    done
    return 1
}

_apt_sim_planned_removals() {
    local sudo_c="$1"; shift
    local sim_out="" sim_rc=0
    sim_out=$(LC_ALL=C DEBIAN_FRONTEND=noninteractive $sudo_c apt-get -s remove "$@" 2>/dev/null) || sim_rc=$?
    ((sim_rc != 0)) && return 1
    awk '$1 == "Remv" && NF >= 2 { p = $2; sub(/:.*/, "", p); if (p != "") print p }' <<<"$sim_out" | LC_ALL=C sort -u
}

_notify_retained_rollback_pkgs() {
    local kept_str="$1" ext_str="$2"
    [[ -z "$kept_str" ]] && return 0
    if [[ "${LANG_CODE:-cn}" == "en" ]]; then
        if [[ -n "$ext_str" ]]; then
            printf "${Font_Yellow}[Rollback] Retained packages required by other software: %s (required by: %s)${Font_Suffix}\n" "$kept_str" "$ext_str" >&2
        else
            printf "${Font_Yellow}[Rollback] Skipped unsafe package removal to protect reverse dependencies: %s${Font_Suffix}\n" "$kept_str" >&2
        fi
    else
        if [[ -n "$ext_str" ]]; then
            printf "${Font_Yellow}[依赖回滚] 保留被其他软件依赖的包: %s (外部依赖方: %s)${Font_Suffix}\n" "$kept_str" "$ext_str" >&2
        else
            printf "${Font_Yellow}[依赖回滚] 模拟校验未通过，跳过卸载以保护外部依赖: %s${Font_Suffix}\n" "$kept_str" >&2
        fi
    fi
}

rollback_ephemeral_packages() {
    ((${#SDP_TEMP_PKGS[@]} > 0)) || return 0
    [[ -n "$SDP_PKG_MGR" ]] || return 0
    local sudo_cmd=""
    if [[ $(id -u) -ne 0 ]]; then
        sudo -n true 2>/dev/null || return 0
        sudo_cmd="sudo"
    fi

    local -a rm_pkgs=("${SDP_TEMP_PKGS[@]}")
    local -A owned_set=()
    local p
    for p in "${rm_pkgs[@]}"; do
        [[ -n "$p" ]] && owned_set["$p"]=1
    done

    case "$SDP_PKG_MGR" in
        apt)
            local -a batch_rems=() safe_pkgs=() kept_pkgs=() ext_deps=()
            local -A ext_seen=()
            local r has_ext=0
            if ! mapfile -t batch_rems < <(_apt_sim_planned_removals "$sudo_cmd" "${rm_pkgs[@]}"); then
                _notify_retained_rollback_pkgs "${rm_pkgs[*]}" ""
                SDP_TEMP_PKGS=()
                return 0
            fi
            for r in "${batch_rems[@]}"; do
                [[ -z "$r" ]] && continue
                if [[ -z "${owned_set[$r]:-}" ]]; then
                    has_ext=1
                    break
                fi
            done
            if ((has_ext == 0)); then
                DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get remove -y -qq "${rm_pkgs[@]}" >/dev/null 2>&1 || true
            else
                for p in "${rm_pkgs[@]}"; do
                    local -a single_rems=()
                    local p_unsafe=0
                    if ! mapfile -t single_rems < <(_apt_sim_planned_removals "$sudo_cmd" "$p"); then
                        p_unsafe=1
                    else
                        for r in "${single_rems[@]}"; do
                            [[ -z "$r" ]] && continue
                            if [[ -z "${owned_set[$r]:-}" ]]; then
                                p_unsafe=1
                                if [[ -z "${ext_seen[$r]:-}" ]]; then
                                    ext_seen["$r"]=1
                                    ext_deps+=("$r")
                                fi
                            fi
                        done
                    fi
                    if ((p_unsafe == 1)); then
                        kept_pkgs+=("$p")
                    else
                        safe_pkgs+=("$p")
                    fi
                done
                if ((${#safe_pkgs[@]} > 0)); then
                    local -a verify_rems=()
                    local verify_bad=0
                    if ! mapfile -t verify_rems < <(_apt_sim_planned_removals "$sudo_cmd" "${safe_pkgs[@]}"); then
                        verify_bad=1
                    else
                        for r in "${verify_rems[@]}"; do
                            [[ -n "$r" && -z "${owned_set[$r]:-}" ]] && { verify_bad=1; break; }
                        done
                    fi
                    if ((verify_bad == 0)); then
                        DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get remove -y -qq "${safe_pkgs[@]}" >/dev/null 2>&1 || true
                    else
                        kept_pkgs+=("${safe_pkgs[@]}")
                    fi
                fi
                _notify_retained_rollback_pkgs "${kept_pkgs[*]}" "${ext_deps[*]}"
            fi
            ;;
        dnf|yum|zypper)
            local -a safe_rpm=() kept_rpm=() ext_rpm=()
            local -A ext_r_seen=()
            for p in "${rm_pkgs[@]}"; do
                local req_by="" r_unsafe=0
                while IFS= read -r req_by; do
                    [[ -z "$req_by" || "$req_by" == *"no package requires"* ]] && continue
                    if [[ -z "${owned_set[$req_by]:-}" ]]; then
                        r_unsafe=1
                        [[ -z "${ext_r_seen[$req_by]:-}" ]] && { ext_r_seen["$req_by"]=1; ext_rpm+=("$req_by"); }
                    fi
                done < <(LC_ALL=C rpm -q --whatrequires "$p" --qf '%{NAME}\n' 2>/dev/null || true)
                ((r_unsafe == 1)) && kept_rpm+=("$p") || safe_rpm+=("$p")
            done
            if ((${#safe_rpm[@]} > 0)) && LC_ALL=C $sudo_cmd rpm -e --test "${safe_rpm[@]}" >/dev/null 2>&1; then
                case "$SDP_PKG_MGR" in
                    dnf)    $sudo_cmd dnf remove -y -q --setopt=clean_requirements_on_remove=False "${safe_rpm[@]}" >/dev/null 2>&1 || true ;;
                    yum)    $sudo_cmd yum remove -y -q "${safe_rpm[@]}" >/dev/null 2>&1 || true ;;
                    zypper) $sudo_cmd zypper --non-interactive rm "${safe_rpm[@]}" >/dev/null 2>&1 || true ;;
                esac
            elif ((${#safe_rpm[@]} > 0)); then
                kept_rpm+=("${safe_rpm[@]}")
            fi
            _notify_retained_rollback_pkgs "${kept_rpm[*]}" "${ext_rpm[*]}"
            ;;
        apk)
            local -a sim_apk=() safe_apk=() kept_apk=() ext_apk=()
            local -A ext_a_seen=()
            local a_out="" a_bad=0 r
            a_out=$(LC_ALL=C $sudo_cmd apk del --simulate "${rm_pkgs[@]}" 2>/dev/null || true)
            mapfile -t sim_apk < <(awk '/Deleting / {for(i=1;i<=NF;i++) if($i=="Deleting" && i<NF){print $(i+1); break}}' <<<"$a_out")
            for r in "${sim_apk[@]}"; do
                if [[ -n "$r" && -z "${owned_set[$r]:-}" ]]; then
                    a_bad=1
                    [[ -z "${ext_a_seen[$r]:-}" ]] && { ext_a_seen["$r"]=1; ext_apk+=("$r"); }
                fi
            done
            if ((a_bad == 0)); then
                $sudo_cmd apk del -q "${rm_pkgs[@]}" >/dev/null 2>&1 || true
            else
                for p in "${rm_pkgs[@]}"; do
                    local p_out="" p_bad=0
                    p_out=$(LC_ALL=C $sudo_cmd apk del --simulate "$p" 2>/dev/null || true)
                    while IFS= read -r r; do
                        [[ -n "$r" && -z "${owned_set[$r]:-}" ]] && { p_bad=1; break; }
                    done < <(awk '/Deleting / {for(i=1;i<=NF;i++) if($i=="Deleting" && i<NF){print $(i+1); break}}' <<<"$p_out")
                    ((p_bad == 1)) && kept_apk+=("$p") || safe_apk+=("$p")
                done
                ((${#safe_apk[@]} > 0)) && { $sudo_cmd apk del -q "${safe_apk[@]}" >/dev/null 2>&1 || true; }
                _notify_retained_rollback_pkgs "${kept_apk[*]}" "${ext_apk[*]}"
            fi
            ;;
        pacman)
            $sudo_cmd pacman -Rs --noconfirm "${rm_pkgs[@]}" >/dev/null 2>&1 || \
                _notify_retained_rollback_pkgs "${rm_pkgs[*]}" "" ;;
    esac
    SDP_TEMP_PKGS=()
}

ensure_dependencies() {
    # Step 1: Zero-host-pollution ephemeral runtime bootstrap into $BIN_ROOT
    local need_net_ops=1
    if [[ $RUN_MOD_IP -eq 0 && $RUN_MOD_NET -eq 0 && $SKIP_GB5 -eq 1 && $UPLOAD_IMG -eq 0 && $UPLOAD_PASTE -eq 0 && $UPLOAD_GIST -eq 0 ]] && \
       { [[ $SKIP_FIO -eq 1 ]] || command -v fio >/dev/null 2>&1; }; then
        need_net_ops=0
    fi
    if ((need_net_ops == 1)); then
        bootstrap_ephemeral_ca_bundle || true
        command -v curl >/dev/null 2>&1 || resolve_ephemeral_curl_bin || true
    fi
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
    if [[ $RUN_MOD_NET -eq 1 ]]; then
        if ! command -v ping >/dev/null 2>&1; then
            need_ping=1
        elif [[ -L "$(command -v ping)" && "$(readlink "$(command -v ping)" 2>/dev/null)" == *busybox* ]]; then
            # Alpine BusyBox ping lacks -M do (PMTU DF) and fractional -i
            need_ping=1
        fi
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
        if [[ "$mgr" == "apt" ]]; then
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
svg_output_target_path() {
    local suffix="$1"
    local svg_ext="${OUTPUT_FILE##*.}"
    local svg_base="${OUTPUT_FILE%.*}"
    printf '%s_%s.%s\n' "$svg_base" "$suffix" "$svg_ext"
}

render_report_svg() {
    local win_title="$1" out_svg="$2" excl="${3:-0}"
    if ((excl == 1)); then
        if [[ -e "$out_svg" || -L "$out_svg" ]] || ! ( set -o noclobber; render_report_svg "$win_title" "$out_svg" 0 ) 2>/dev/null; then
            echo -e "${Font_Red}${Font_B}${L[err_out_exists]}${Font_Suffix}" >&2
            return 10
        fi
        return 0
    fi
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
    function xml_esc(s,   i, n, b, r, ch) {
        r = ""
        n = length(s)
        for (i = 1; i <= n; i++) {
            ch = substr(s, i, 1)
            b = ord[ch] + 0
            if ((b < 32 && b != 9 && b != 10 && b != 13) || b == 127) continue
            if (ch == "&") r = r "&amp;"
            else if (ch == "<") r = r "&lt;"
            else if (ch == ">") r = r "&gt;"
            else if (ch == "\"") r = r "&quot;"
            else r = r ch
        }
        return r
    }
    function char_step(s, idx, slen,   b1, b2, b3, b4) {
        STEP_BAD = 0
        b1 = ord[substr(s, idx, 1)] + 0
        if (b1 < 32 || b1 == 127) { STEP_LEN = 1; STEP_W = (b1 == 9 ? 1 : 0); STEP_BAD = (b1 != 9); return }
        if (b1 < 128) { STEP_LEN = 1; STEP_W = 1; return }
        if (b1 >= 194 && b1 < 224) {
            if (idx + 1 > slen) { STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return }
            b2 = ord[substr(s, idx + 1, 1)] + 0
            if (b2 < 128 || b2 >= 192) { STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return }
            STEP_LEN = 2
            STEP_W = (b1 == 204 || (b1 == 205 && b2 < 176)) ? 0 : 1
            return
        }
        if (b1 >= 224 && b1 < 240) {
            if (idx + 2 > slen) { STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return }
            b2 = ord[substr(s, idx + 1, 1)] + 0
            b3 = ord[substr(s, idx + 2, 1)] + 0
            if (b2 < 128 || b2 >= 192 || b3 < 128 || b3 >= 192 || (b1 == 224 && b2 < 160) || (b1 == 237 && b2 >= 160)) {
                STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return
            }
            STEP_LEN = 3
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
        if (b1 >= 240 && b1 <= 244) {
            if (idx + 3 > slen) { STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return }
            b2 = ord[substr(s, idx + 1, 1)] + 0
            b3 = ord[substr(s, idx + 2, 1)] + 0
            b4 = ord[substr(s, idx + 3, 1)] + 0
            if (b2 < 128 || b2 >= 192 || b3 < 128 || b3 >= 192 || b4 < 128 || b4 >= 192 ||
                (b1 == 240 && b2 < 144) || (b1 == 244 && b2 >= 144)) {
                STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1; return
            }
            STEP_LEN = 4
            STEP_W = 2; return
        }
        STEP_LEN = 1; STEP_W = 1; STEP_BAD = 1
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
                if (STEP_BAD && cw == 0) {
                    idx += blen
                    continue
                }

                n_ch++
                c_ch[n_ch] = STEP_BAD ? "?" : substr(s, idx, blen)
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

            has_hl_arrow = 0
            for (q = 1; q < n_ch; q++) {
                if (c_col[q] >= 16 && c_ch[q] == "-" && c_ch[q + 1] == ">" && c_fg[q] == "#fbbf24") {
                    has_hl_arrow = 1
                    break
                }
            }

            k = 1
            while (k <= n_ch) {
                if (c_bg[k] != "" || c_i[k] != 0 || c_ch[k] == " ") { k++; continue }
                if (has_hl_arrow && c_col[k] >= 16) {
                    sc = c_col[k]
                    printf "<text x=\"%.1f\" y=\"%.1f\" font-family=\"%s\" font-size=\"14\" xml:space=\"preserve\">", \
                        base_x + sc * CELL_W, text_y, FF
                    while (k <= n_ch && c_bg[k] == "" && c_i[k] == 0) {
                        if (c_ch[k] == " " && (k + 1 > n_ch || c_ch[k + 1] == " ")) break
                        sfg = (c_d[k] ? "#64748b" : (c_fg[k] != "" ? c_fg[k] : "#e2e8f0"))
                        sb_fl = c_b[k]
                        sd_fl = c_d[k]
                        stok = ""
                        while (k <= n_ch && c_bg[k] == "" && c_i[k] == 0) {
                            if (c_ch[k] == " " && (k + 1 > n_ch || c_ch[k + 1] == " ")) break
                            nfg = (c_d[k] ? "#64748b" : (c_fg[k] != "" ? c_fg[k] : "#e2e8f0"))
                            if (c_ch[k] != " " && (nfg != sfg || c_b[k] != sb_fl || c_d[k] != sd_fl)) break
                            stok = stok c_ch[k]
                            k++
                        }
                        sw_attr = (sb_fl ? " font-weight=\"700\"" : "")
                        printf "<tspan fill=\"%s\"%s>%s</tspan>", sfg, sw_attr, xml_esc(stok)
                    }
                    printf "</text>\n"
                    continue
                }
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
        curl -q -A "$UA_CHROME" "${net_args[@]}" "$@" 2>/dev/null || true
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
        curl -q -A "$UA_CHROME" "${net_args[@]}" -fsS --max-time 22 "$wsrv_url" -o "$png_path" 2>/dev/null || true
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
            curl -q -A "$UA_CHROME" "${net_args[@]}" -fsS --max-time 8 -X DELETE -H "Authorization: Bearer ${pv_del}" \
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
        curl -q -A "$ua" "${net_args[@]}" "$@" 2>/dev/null || true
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
