#!/usr/bin/env bash
# ==============================================================================
# Copyright (c) 2026 Stance-git (https://github.com/Stance-git/server-deep-probe)
# SPDX-License-Identifier: LicenseRef-Stance-NCSA-NoClaude-1.0
# License: NCSA-NC-1.0 (Share-Alike | Non-Commercial & Ad-Free | No Claude)
# ------------------------------------------------------------------------------
# Server DeepProbe (sdp.sh) Modular Single-File Compiler
# Assembles src/*.sh into standalone sdp.sh and validates syntax & ShellCheck.
# ==============================================================================

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$ROOT_DIR/src"
OUT_FILE="$ROOT_DIR/sdp.sh"

MODULES=(
    "00_header.sh"
    "10_ui_svg.sh"
    "20_runtime_bins.sh"
    "30_mod_hw.sh"
    "40_mod_ip.sh"
    "50_mod_net.sh"
    "90_share_main.sh"
)

TMP_OUT="$(mktemp)"
trap 'rm -f "$TMP_OUT"' EXIT

for idx in "${!MODULES[@]}"; do
    mod="${MODULES[$idx]}"
    mod_path="$SRC_DIR/$mod"
    if [[ ! -f "$mod_path" ]]; then
        echo "ERROR: Missing source module: $mod_path" >&2
        exit 1
    fi
    if ((idx == 0)); then
        cat "$mod_path" >>"$TMP_OUT"
    else
        printf '\n# ============================ MODULE: %s ============================\n' "$mod" >>"$TMP_OUT"
        # Strip leading shebang or shellcheck global directives if present on line 1
        awk 'NR==1 && /^#!/ { next } { print }' "$mod_path" >>"$TMP_OUT"
    fi
done

bash -n "$TMP_OUT"
if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -S warning "$TMP_OUT"
fi

mv "$TMP_OUT" "$OUT_FILE"
chmod +x "$OUT_FILE"
VER_INFO=$(awk -F'"' '/^(CORE|HW_MOD|IP_MOD|NET_MOD)_VERSION="/ {sub(/_VERSION=$/, "", $1); sub(/_MOD$/, "", $1); printf "%s=%s ", tolower($1), $2}' "$OUT_FILE" | sed 's/[[:space:]]*$//')
echo "Built standalone script: $OUT_FILE ($(wc -l <"$OUT_FILE") lines) [$VER_INFO]"
