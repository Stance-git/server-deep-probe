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

    # Horizontal tabs format (:::: tabs / ::: tab-item) with plain ![](https://...) images.
    # If at least one module image uploaded while another module's image upload timed out, preserve that module's
    # structured Markdown fallback inside its tab rather than dropping the module from the report!
    local any_img=0
    [[ -n "$HW_IMG_URL" || -n "$IP4_IMG_URL" || -n "$IP6_IMG_URL" || -n "$NET_IMG_URL" ]] && any_img=1

    if ((any_img)); then
        local -a tab_titles=() tab_bodies=()
        local lbl_hw="Hardware" lbl_v4="IPv4" lbl_v6="IPv6" lbl_net="Network"
        if ((cn)); then
            lbl_hw="硬件基准"; lbl_v4="IPv4 质量"; lbl_v6="IPv6 质量"; lbl_net="网络测速"
        fi
        if [[ -n "$HW_IMG_URL" ]]; then
            tab_titles+=("$lbl_hw"); tab_bodies+=("![]($HW_IMG_URL)")
        elif [[ -n "$HW_MD_SECTION" ]]; then
            tab_titles+=("$lbl_hw"); tab_bodies+=("$HW_MD_SECTION")
        fi

        local ip_md_idx=0
        if [[ -n "$IP4_IMG_URL" ]]; then
            tab_titles+=("$lbl_v4"); tab_bodies+=("![]($IP4_IMG_URL)")
            [[ $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 ]] && ((ip_md_idx++))
        elif [[ $RUN_MOD_IP -eq 1 && $HAS_V4 -eq 1 && $CHECK_V4 -eq 1 && -n "${IP_MD_SECTIONS[$ip_md_idx]:-}" ]]; then
            tab_titles+=("$lbl_v4"); tab_bodies+=("${IP_MD_SECTIONS[$ip_md_idx]}")
            ((ip_md_idx++))
        fi

        if [[ -n "$IP6_IMG_URL" ]]; then
            tab_titles+=("$lbl_v6"); tab_bodies+=("![]($IP6_IMG_URL)")
        elif [[ $RUN_MOD_IP -eq 1 && $HAS_V6 -eq 1 && $CHECK_V6 -eq 1 && -n "${IP_MD_SECTIONS[$ip_md_idx]:-}" ]]; then
            tab_titles+=("$lbl_v6"); tab_bodies+=("${IP_MD_SECTIONS[$ip_md_idx]}")
        fi

        if [[ -n "$NET_IMG_URL" ]]; then
            tab_titles+=("$lbl_net"); tab_bodies+=("![]($NET_IMG_URL)")
        elif [[ -n "$NET_MD_SECTION" ]]; then
            tab_titles+=("$lbl_net"); tab_bodies+=("$NET_MD_SECTION")
        fi

        {
            printf ":::: tabs\n"
            local idx
            for idx in "${!tab_titles[@]}"; do
                ((idx > 0)) && printf "\n"
                printf "::: tab-item %s\n" "${tab_titles[$idx]}"
                printf "%s\n" "${tab_bodies[$idx]}"
                printf ":::\n"
            done
            printf "::::\n"
        } >"$out_md"
        return 0
    fi

    # Fallback when -I (--no-img) disabled image generation or all image hosts were unreachable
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

    _fit_share_path() {
        local p="$1" max_w="$2"
        if (($(display_width "$p") <= max_w)); then
            printf '%s' "$p"
            return
        fi
        local base="${p##*/}"
        local sfx=".../${base}"
        local sfx_w
        sfx_w=$(display_width "$sfx")
        if ((sfx_w <= max_w)); then
            local rem=$((max_w - sfx_w))
            local dir_p="${p%/*}"
            local kept="" i ch cand
            for ((i = 0; i < ${#dir_p}; i++)); do
                ch="${dir_p:i:1}"
                cand="${kept}${ch}"
                if (($(display_width "$cand") > rem)); then
                    break
                fi
                kept="$cand"
            done
            printf '%s%s' "$kept" "$sfx"
        else
            local rem=$((max_w - 3))
            local tail_kept="" i ch cand
            for ((i = ${#p} - 1; i >= 0; i--)); do
                ch="${p:i:1}"
                cand="${ch}${tail_kept}"
                if (($(display_width "$cand") > rem)); then
                    break
                fi
                tail_kept="$cand"
            done
            printf '...%s' "$tail_kept"
        fi
    }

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
            printf "${Font_Cyan}本地测试记录：  ${Font_Green}%s${Font_Suffix}\n" "$(_fit_share_path "$APPENDED_LOG_PATH" 56)"
        fi
        if [[ $MODE_OUTPUT -eq 1 ]]; then
            local disp_out="$OUTPUT_FILE"
            [[ "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]] && disp_out="${OUTPUT_FILE%.[sS][vV][gG]}_*.svg"
            printf "${Font_Cyan}本地输出文件：  ${Font_Green}%s${Font_Suffix}\n" "$(_fit_share_path "$disp_out" 56)"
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
            printf "${Font_Cyan}History File:       ${Font_Green}%s${Font_Suffix}\n" "$(_fit_share_path "$APPENDED_LOG_PATH" 52)"
        fi
        if [[ $MODE_OUTPUT -eq 1 ]]; then
            local disp_out="$OUTPUT_FILE"
            [[ "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]] && disp_out="${OUTPUT_FILE%.[sS][vV][gG]}_*.svg"
            printf "${Font_Cyan}Output File:        ${Font_Green}%s${Font_Suffix}\n" "$(_fit_share_path "$disp_out" 52)"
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
    local -a argv=("$@")
    local idx=0 argc=${#argv[@]}
    _require_opt_val() {
        local val="${1:-}"
        if [[ -z "$val" || "$val" == -* ]]; then
            init_lang
            echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
            exit 1
        fi
    }
    while ((idx < argc)); do
        local arg="${argv[$idx]}"
        ((idx++))
        case "$arg" in
            --no-img|--no-image) UPLOAD_IMG=0 ;;
            --no-paste)          UPLOAD_PASTE=0 ;;
            --no-log|--no-history) SAVE_LOCAL_LOG=0 ;;
            --keep-deps)         KEEP_INSTALLED_DEPS=1 ;;
            --gist)              UPLOAD_GIST=1 ;;
            --no-swap)           ENABLE_TEMP_SWAP=0 ;;
            --skip-cpu|--no-cpu) SKIP_CPUBENCH=1 ;;
            --skip-gb|--no-gb)   SKIP_GB5=1 ;;
            --skip-fio|--no-fio) SKIP_FIO=1 ;;
            --skip-mem|--no-mem) SKIP_MEMBENCH=1 ;;
            --skip-speed)        SKIP_SPEED=1 ;;
            --skip-trace)        SKIP_TRACE=1 ;;
            --version)           show_versions ;;
            --help)              show_help ;;
            --*|-|"")
                init_lang
                echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
                exit 1 ;;
            -*)
                local s="${arg#-}" pos=0 slen=${#arg}
                ((slen--))
                while ((pos < slen)); do
                    local ch="${s:$pos:1}"
                    ((pos++))
                    case "$ch" in
                        4)
                            if [[ $CHECK_V4 -eq 0 ]]; then init_lang; echo -e "${Font_Red}${L[err_param]}${Font_Suffix}" >&2; exit 4; fi
                            CHECK_V6=0 ;;
                        6)
                            if [[ $CHECK_V6 -eq 0 ]]; then init_lang; echo -e "${Font_Red}${L[err_param]}${Font_Suffix}" >&2; exit 6; fi
                            CHECK_V4=0 ;;
                        f) FULL_IP=1 ;;
                        h) show_help ;;
                        j) MODE_JSON=1 ;;
                        n) MODE_NO_DEP=1 ;;
                        y) MODE_YES_DEP=1 ;;
                        E) LANG_CODE="en" ;;
                        G) SKIP_GB5=1 ;;
                        I) UPLOAD_IMG=0 ;;
                        P) UPLOAD_PASTE=0 ;;
                        S) SKIP_MAIL=1 ;;
                        V) show_versions ;;
                        i|l|o|x|M|R)
                            local opt_val=""
                            if ((pos < slen)); then
                                opt_val="${s:$pos}"
                                pos=$slen
                            elif ((idx < argc)); then
                                opt_val="${argv[$idx]}"
                                ((idx++))
                            fi
                            _require_opt_val "$opt_val"
                            case "$ch" in
                                i) USE_NIC="$opt_val" ;;
                                l)
                                    case "${opt_val,,}" in
                                        cn|zh*) LANG_CODE="cn" ;;
                                        *)      LANG_CODE="en" ;;
                                    esac ;;
                                o) MODE_OUTPUT=1; OUTPUT_FILE="$opt_val" ;;
                                x) setup_proxy "$opt_val" ;;
                                M) parse_module_selector "$opt_val" ;;
                                R) REGION_OPT="$opt_val" ;;
                            esac ;;
                        *)
                            init_lang
                            echo -e "${Font_Red}${Font_B}${L[err_param]}${Font_Suffix}" >&2
                            exit 1 ;;
                    esac
                done ;;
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
        if [[ "$OUTPUT_FILE" =~ \.[sS][vV][gG]$ ]]; then
            local svg_cand
            for svg_cand in "$OUTPUT_FILE" \
                "$(svg_output_target_path hw)" \
                "$(svg_output_target_path ip_v4)" \
                "$(svg_output_target_path ip_v6)" \
                "$(svg_output_target_path net)"; do
                if [[ -e "$svg_cand" || -L "$svg_cand" ]]; then
                    echo -e "${Font_Red}${Font_B}${L[err_out_exists]}${Font_Suffix}" >&2
                    exit 10
                fi
            done
            if ! ( set -o noclobber; : >"$OUTPUT_FILE" ) 2>/dev/null; then
                echo -e "${Font_Red}${Font_B}${L[err_out_write]}${Font_Suffix}" >&2
                exit 11
            fi
            rm -f "$OUTPUT_FILE"
        else
            if [[ -e "$OUTPUT_FILE" || -L "$OUTPUT_FILE" ]]; then
                echo -e "${Font_Red}${Font_B}${L[err_out_exists]}${Font_Suffix}" >&2
                exit 10
            fi
            if ! ( set -o noclobber; : >"$OUTPUT_FILE" ) 2>/dev/null; then
                echo -e "${Font_Red}${Font_B}${L[err_out_write]}${Font_Suffix}" >&2
                exit 11
            fi
            _OUTPUT_CREATED=1
        fi
    fi

    init_ephemeral_workspace
    ensure_dependencies

    if [[ $RUN_MOD_IP -eq 1 || $RUN_MOD_NET -eq 1 || ( $RUN_MOD_HW -eq 1 && $SKIP_GB5 -eq 0 ) ]]; then
        detect_egress_ips
    fi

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
