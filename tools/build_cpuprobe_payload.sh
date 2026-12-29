#!/usr/bin/env bash
# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Reproducible Payload Builder for Embedded memprobe_tiny & sdp-cpuprobe
# Rebuilds MEMPROBE_X86_64_GZ_B64, CPUPROBE_X86_64_GZ_B64 & CPUPROBE_CSRC_GZ_B64
# ==============================================================================

set -euo pipefail

TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-all}"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sdp_probe_build.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

# 1. Build freestanding Linux x86_64 memprobe_tiny static ELF (baseline x86-64 ABI, runtime CPUID SIMD)
gcc -Wall -Wextra -march=x86-64 -mtune=generic -fno-pie -no-pie \
    -ffreestanding -nostdlib -static -O3 \
    -fno-tree-loop-distribute-patterns -fno-stack-protector \
    -fno-ident -fno-asynchronous-unwind-tables -Wl,--build-id=none -s \
    "$TOOLS_DIR/memprobe_tiny_x86_64.c" -o "$TMP_DIR/memprobe_x64"
gzip -9nc "$TMP_DIR/memprobe_x64" | base64 -w 76 >"$TMP_DIR/mem_x64.b64"

# 2. Build freestanding Linux x86_64 sdp-cpuprobe static ELF (baseline x86-64 ABI, runtime CPUID SIMD)
gcc -Wall -Wextra -Wno-unused-function -march=x86-64 -mtune=generic -fno-pie -no-pie \
    -ffreestanding -DFREESTANDING_X86_64 -nostdlib -static -O3 \
    -fno-tree-loop-distribute-patterns -fno-stack-protector \
    -fno-ident -fno-asynchronous-unwind-tables -Wl,--build-id=none -s \
    -I"$TOOLS_DIR" "$TOOLS_DIR/cpuprobe.c" -o "$TMP_DIR/cpuprobe_x64"
gzip -9nc "$TMP_DIR/cpuprobe_x64" | base64 -w 76 >"$TMP_DIR/cpu_x64.b64"

# 3. Assemble amalgamated single-file portable C99 source (for aarch64/riscv64 cc fallback)
awk -v hdr="$TOOLS_DIR/cpuprobe_cc.h" '
    /^#include "cpuprobe_cc\.h"/ {
        while ((getline line < hdr) > 0) print line
        close(hdr)
        next
    }
    { print }
' "$TOOLS_DIR/cpuprobe.c" >"$TMP_DIR/cpuprobe_amalg.c"

gcc -Wall -Wextra -Wno-unused-function -O3 "$TMP_DIR/cpuprobe_amalg.c" -o "$TMP_DIR/cpuprobe_amalg_test"
gzip -9nc "$TMP_DIR/cpuprobe_amalg.c" | base64 -w 76 >"$TMP_DIR/cpu_csrc.b64"

case "$MODE" in
    --inject)
        HW_SH="$TOOLS_DIR/../src/30_mod_hw.sh"
        python3 - "$HW_SH" "$TMP_DIR/mem_x64.b64" "$TMP_DIR/cpu_x64.b64" "$TMP_DIR/cpu_csrc.b64" <<'PY'
import re, sys
hw_path, mem_p, cpu_p, csrc_p = sys.argv[1:5]
src = open(hw_path, "r", encoding="utf-8").read()
mem_b64  = open(mem_p, "r", encoding="utf-8").read().strip()
cpu_b64  = open(cpu_p, "r", encoding="utf-8").read().strip()
csrc_b64 = open(csrc_p, "r", encoding="utf-8").read().strip()

def repl_var(text, name, val):
    pat = rf"({name}='\n)[\s\S]*?(\n')"
    new_t, cnt = re.subn(pat, lambda m: m.group(1) + val + m.group(2), text, count=1)
    assert cnt == 1, f"Failed to locate {name} in {hw_path}"
    return new_t

src = repl_var(src, "MEMPROBE_X86_64_GZ_B64", mem_b64)
src = repl_var(src, "CPUPROBE_X86_64_GZ_B64", cpu_b64)
src = repl_var(src, "CPUPROBE_CSRC_GZ_B64", csrc_b64)
with open(hw_path, "w", encoding="utf-8") as f:
    f.write(src)
print("Successfully refreshed MEMPROBE & CPUPROBE embedded payloads in 30_mod_hw.sh")
PY
        ;;
    *)
        printf "MEMPROBE_X86_64_GZ_B64='\n%s\n'\n\n" "$(cat "$TMP_DIR/mem_x64.b64")"
        printf "CPUPROBE_X86_64_GZ_B64='\n%s\n'\n\n" "$(cat "$TMP_DIR/cpu_x64.b64")"
        printf "CPUPROBE_CSRC_GZ_B64='\n%s\n'\n" "$(cat "$TMP_DIR/cpu_csrc.b64")"
        ;;
esac
