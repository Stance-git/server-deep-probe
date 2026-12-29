# Copyright (c) 2026 Stance-git
# SPDX-License-Identifier: AGPL-3.0-only
# ==============================================================================
# Ephemeral Runtime Binary Manager ($BIN_ROOT) & Dual-Track Fallbacks
# Primary mirror: GitHub Repo Release (Stance-git/server-deep-probe @ deps-v1)
# Fallback mirror: Official upstream releases
# Leaves zero files in /usr/bin or /usr/local/bin.
# ==============================================================================

REPO_DEPS_MIRROR_BASE="https://github.com/Stance-git/server-deep-probe/releases/download/deps-v1"
PREFETCH_BINS_PID=""
SDP_CA_BUNDLE=""

init_ephemeral_workspace() {
    local live_avail_kb=-1 tmp_fs="" tmp_free_kb=0
    IFS='|' read -r _ live_avail_kb _ _ <<<"$(read_live_mem_kb)"
    if [[ -d /tmp ]]; then
        read -r _ tmp_fs tmp_free_kb _ < <(df -PTk /tmp 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
    fi
    [[ "$tmp_free_kb" =~ ^[0-9]+$ ]] || tmp_free_kb=0

    # On low-RAM hosts (<2 GiB available) where /tmp is tmpfs/ramfs (or /tmp has <1 GiB free),
    # place WORK_ROOT on real disk (/var/tmp or $ORIG_HOME) so ~280 MB of extracted tools never eat physical RAM.
    WORK_ROOT=""
    if [[ "$tmp_fs" =~ ^(tmpfs|ramfs|devtmpfs)$ ]] && (( (live_avail_kb >= 0 && live_avail_kb < 2097152) || tmp_free_kb < 1048576 )); then
        local d_cand d_fs d_kb
        for d_cand in "/var/tmp" "${ORIG_HOME:-}"; do
            [[ -n "$d_cand" && -d "$d_cand" && -w "$d_cand" ]] || continue
            read -r _ d_fs d_kb _ < <(df -PTk "$d_cand" 2>/dev/null | awk 'NR==2 {print $1, $2, $5, $7}')
            if [[ ! "$d_fs" =~ ^(tmpfs|ramfs|devtmpfs)$ && "$d_kb" =~ ^[0-9]+$ ]] && ((d_kb >= 524288)); then
                WORK_ROOT=$(mktemp -d "${d_cand}/.sdp_work.XXXXXX" 2>/dev/null || true)
                [[ -n "$WORK_ROOT" ]] && break
            fi
        done
    fi
    if [[ -z "$WORK_ROOT" ]]; then
        WORK_ROOT=$(mktemp -d 2>/dev/null || mktemp -d -t sdp.XXXXXX)
    fi

    BIN_ROOT="$WORK_ROOT/bin"
    mkdir -p "$BIN_ROOT" "$WORK_ROOT/home" "$WORK_ROOT/cache" "$WORK_ROOT/config" "$WORK_ROOT/tmp"

    # Guard against hardened workspace mounted with 'noexec': test executing a tiny shell stub
    local probe_exec="$BIN_ROOT/.exec_test"
    printf '#!/bin/sh\nexit 0\n' >"$probe_exec"
    chmod +x "$probe_exec" 2>/dev/null || true
    if ! "$probe_exec" >/dev/null 2>&1; then
        local alt_dir="" cand_base
        for cand_base in "/var/tmp" "/dev/shm" "${ORIG_HOME:-/tmp}" "/tmp"; do
            if [[ -d "$cand_base" && -w "$cand_base" ]]; then
                alt_dir=$(mktemp -d "${cand_base}/.sdp_bin.XXXXXX" 2>/dev/null || true)
                if [[ -n "$alt_dir" ]]; then
                    printf '#!/bin/sh\nexit 0\n' >"$alt_dir/.exec_test"
                    chmod +x "$alt_dir/.exec_test" 2>/dev/null || true
                    if "$alt_dir/.exec_test" >/dev/null 2>&1; then
                        rm -f "$alt_dir/.exec_test"
                        BIN_ROOT="$alt_dir"
                        break
                    fi
                    rm -rf "$alt_dir"
                    alt_dir=""
                fi
            fi
        done
    fi
    rm -f "$probe_exec" 2>/dev/null || true

    # Isolate PATH, temp sockets, XDG caches & OpenSSL RANDFILE strictly inside $WORK_ROOT
    export PATH="$BIN_ROOT:$PATH"
    export TMPDIR="$WORK_ROOT/tmp"
    export XDG_CACHE_HOME="$WORK_ROOT/cache"
    export XDG_CONFIG_HOME="$WORK_ROOT/config"
    export RANDFILE="$WORK_ROOT/.rnd"
}

# Universal bootstrap downloader that works BEFORE curl exists (curl -> wget -> python3)
_bootstrap_raw_fetch() {
    local url="$1" dest="$2" max_t="${3:-45}" allow_insec="${4:-0}"
    rm -f "$dest" 2>/dev/null || true
    if command -v curl >/dev/null 2>&1; then
        local -a c_extra=()
        ((allow_insec == 1)) && c_extra+=(-k)
        if [[ -n "$RAW_PROXY" ]]; then
            [[ -n "$USE_NIC" ]] && c_extra+=(--interface "$USE_NIC")
            c_extra+=(-x "$PROXY_REMOTE")
        elif [[ -n "$USE_NIC" ]]; then
            c_extra+=(--noproxy '*' --interface "$USE_NIC")
        fi
        if curl -q -A "$UA_CHROME" "${c_extra[@]}" -fsSL --connect-timeout 6 --max-time "$max_t" "$url" -o "$dest" 2>/dev/null && [[ -s "$dest" ]]; then
            return 0
        fi
        # Do not fall through to unproxied/unbound wget/python if user mandated -i or -x
        [[ -n "$RAW_PROXY" || -n "$USE_NIC" ]] && { rm -f "$dest" 2>/dev/null || true; return 1; }
    fi
    if command -v wget >/dev/null 2>&1; then
        local -a w_extra=()
        ((allow_insec == 1)) && w_extra+=(--no-check-certificate)
        [[ -n "$USE_NIC" ]] && is_valid_ipv4 "$USE_NIC" && w_extra+=(--bind-address="$USE_NIC")
        if [[ -n "$RAW_PROXY" && $PROXY_IS_SOCKS -eq 0 ]]; then
            if https_proxy="$PROXY_REMOTE" http_proxy="$PROXY_REMOTE" wget -q "${w_extra[@]}" -U "$UA_CHROME" -T "$max_t" -O "$dest" "$url" 2>/dev/null && [[ -s "$dest" ]]; then
                return 0
            fi
        elif [[ -z "$RAW_PROXY" ]]; then
            if wget -q "${w_extra[@]}" -U "$UA_CHROME" -T "$max_t" -O "$dest" "$url" 2>/dev/null && [[ -s "$dest" ]]; then
                return 0
            fi
        fi
    fi
    if command -v python3 >/dev/null 2>&1 && [[ -z "$USE_NIC" ]] && { [[ -z "$RAW_PROXY" ]] || [[ $PROXY_IS_SOCKS -eq 0 ]]; }; then
        if python3 -B - "$url" "$dest" "$max_t" "$UA_CHROME" "$allow_insec" "$PROXY_REMOTE" 2>/dev/null <<'PY' && [[ -s "$dest" ]]; then
import ssl, sys, urllib.request
url, dest, t, ua, insec, px = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], int(sys.argv[5]), sys.argv[6]
ctx = ssl._create_unverified_context() if insec else ssl.create_default_context()
handlers = [urllib.request.HTTPSHandler(context=ctx)]
if px:
    handlers.append(urllib.request.ProxyHandler({"http": px, "https": px}))
opener = urllib.request.build_opener(*handlers)
req = urllib.request.Request(url, headers={"User-Agent": ua})
with opener.open(req, timeout=t) as r, open(dest, "wb") as f:
    f.write(r.read())
PY
            return 0
        fi
    fi
    rm -f "$dest" 2>/dev/null || true
    return 1
}

# Ensure a valid TLS CA bundle exists (exports CURL_CA_BUNDLE into $WORK_ROOT/cacert.pem on bare containers lacking ca-certificates)
bootstrap_ephemeral_ca_bundle() {
    local ca_p
    for ca_p in \
        "/etc/ssl/certs/ca-certificates.crt" \
        "/etc/pki/tls/certs/ca-bundle.crt" \
        "/etc/ssl/cert.pem" \
        "/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem" \
        "/etc/ssl/ca-bundle.pem"; do
        if [[ -s "$ca_p" ]]; then
            SDP_CA_BUNDLE="$ca_p"
            return 0
        fi
    done
    local eph_ca="$WORK_ROOT/cacert.pem"
    # Try verified TLS first (e.g. hashed /etc/ssl/certs or Python built-in cert store), fallback only on stripped bare rootfs
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/cacert.pem" "$eph_ca" 20 0 || \
       _bootstrap_raw_fetch "https://curl.se/ca/cacert.pem" "$eph_ca" 25 0 || \
       _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/cacert.pem" "$eph_ca" 20 1 || \
       _bootstrap_raw_fetch "https://curl.se/ca/cacert.pem" "$eph_ca" 25 1; then
        local cert_cnt=0
        cert_cnt=$(grep -c "BEGIN CERTIFICATE" "$eph_ca" 2>/dev/null || echo 0)
        if ((cert_cnt >= 50)) && grep -q "ISRG Root X1" "$eph_ca" 2>/dev/null; then
            SDP_CA_BUNDLE="$eph_ca"
            export CURL_CA_BUNDLE="$eph_ca"
            export SSL_CERT_FILE="$eph_ca"
            return 0
        fi
    fi
    rm -f "$eph_ca" 2>/dev/null || true
    return 1
}

# Bootstrap ephemeral static curl into $BIN_ROOT/curl (zero host package needed if wget or python3 exists)
resolve_ephemeral_curl_bin() {
    command -v curl >/dev/null 2>&1 && return 0
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch mirror_fn="" up_url="" is_txz=0
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)
            mirror_fn="curl_linux_amd64"
            up_url="https://github.com/moparisthebest/static-curl/releases/download/v8.21.0/curl-amd64" ;;
        aarch64)
            mirror_fn="curl_linux_arm64"
            up_url="https://github.com/stunnel/static-curl/releases/download/8.24.0/curl-linux-aarch64-musl-8.24.0.tar.xz"
            is_txz=1 ;;
        *)
            return 1 ;;
    esac
    local bin="$BIN_ROOT/curl" tmp_dl="$BIN_ROOT/.curl_dl.$$"
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/${mirror_fn}" "$tmp_dl" 40 0; then
        chmod +x "$tmp_dl" 2>/dev/null || true
        if "$tmp_dl" --version >/dev/null 2>&1; then
            mv -f "$tmp_dl" "$bin"
            [[ -n "$SDP_CA_BUNDLE" ]] && export CURL_CA_BUNDLE="$SDP_CA_BUNDLE"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    if _bootstrap_raw_fetch "$up_url" "$tmp_dl" 45 0; then
        if ((is_txz == 1)); then
            tar -xJf "$tmp_dl" -C "$BIN_ROOT" "curl" 2>/dev/null || true
            rm -f "$tmp_dl" 2>/dev/null || true
        else
            mv -f "$tmp_dl" "$bin" 2>/dev/null || true
        fi
        chmod +x "$bin" 2>/dev/null || true
        if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
            [[ -n "$SDP_CA_BUNDLE" ]] && export CURL_CA_BUNDLE="$SDP_CA_BUNDLE"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    rm -f "$tmp_dl" "$bin" 2>/dev/null || true
    return 1
}

# Bootstrap ephemeral static jq into $BIN_ROOT/jq (zero host package needed)
resolve_ephemeral_jq_bin() {
    command -v jq >/dev/null 2>&1 && return 0
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch mirror_fn="" up_url=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)
            mirror_fn="jq_linux_amd64"
            up_url="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-amd64" ;;
        aarch64)
            mirror_fn="jq_linux_arm64"
            up_url="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-arm64" ;;
        *)
            return 1 ;;
    esac
    local bin="$BIN_ROOT/jq" tmp_dl="$BIN_ROOT/.jq_dl.$$"
    if _bootstrap_raw_fetch "${REPO_DEPS_MIRROR_BASE}/${mirror_fn}" "$tmp_dl" 35 0 || \
       _bootstrap_raw_fetch "$up_url" "$tmp_dl" 40 0; then
        chmod +x "$tmp_dl" 2>/dev/null || true
        if "$tmp_dl" --version >/dev/null 2>&1; then
            mv -f "$tmp_dl" "$bin"
            hash -r 2>/dev/null || true
            return 0
        fi
    fi
    rm -f "$tmp_dl" "$bin" 2>/dev/null || true
    return 1
}

# Pure-Python3 RFC 1035 DNS resolver shim in $BIN_ROOT/dig when dnsutils/bind-utils is absent
install_ephemeral_dig_shim() {
    command -v dig >/dev/null 2>&1 && return 0
    command -v python3 >/dev/null 2>&1 || return 1
    local shim="$BIN_ROOT/dig"
    cat <<'PYEOF' >"$shim"
#!/usr/bin/env python3
import os, random, socket, struct, sys

QTYPES = {"A": 1, "NS": 2, "CNAME": 5, "PTR": 12, "MX": 15, "TXT": 16, "AAAA": 28}

def enc_name(name):
    out = b""
    for lbl in name.strip(".").split("."):
        if not lbl:
            continue
        b = lbl.encode("idna")
        out += struct.pack("!B", len(b)) + b
    return out + b"\x00"

def dec_name(buf, off):
    labels, jumped, orig_end, seen = [], False, off, set()
    while off < len(buf):
        if off in seen:
            break
        seen.add(off)
        ln = buf[off]
        if ln == 0:
            off += 1
            if not jumped:
                orig_end = off
            break
        if (ln & 0xC0) == 0xC0:
            if off + 1 >= len(buf):
                break
            ptr = ((ln & 0x3F) << 8) | buf[off + 1]
            if not jumped:
                orig_end = off + 2
                jumped = True
            off = ptr
        else:
            off += 1
            labels.append(buf[off:off + ln].decode("ascii", "replace"))
            off += ln
            if not jumped:
                orig_end = off
    return (".".join(labels) + "." if labels else "."), orig_end

def get_resolvers(explicit_ns):
    if explicit_ns:
        return [explicit_ns]
    ns = []
    try:
        with open("/etc/resolv.conf", "r", encoding="utf-8", errors="ignore") as f:
            for ln in f:
                ln = ln.split("#", 1)[0].strip()
                if ln.startswith("nameserver"):
                    parts = ln.split()
                    if len(parts) >= 2:
                        ns.append(parts[1])
    except Exception:
        pass
    return ns or ["1.1.1.1", "8.8.8.8"]

def query_once(server, qname, qtype, timeout_s):
    txid = random.randint(1, 65534)
    pkt = struct.pack("!HHHHHH", txid, 0x0100, 1, 0, 0, 0) + enc_name(qname) + struct.pack("!HH", qtype, 1)
    infos = socket.getaddrinfo(server, 53, socket.AF_UNSPEC, socket.SOCK_DGRAM)
    for fam, _, _, _, sockaddr in infos[:2]:
        s = socket.socket(fam, socket.SOCK_DGRAM)
        s.settimeout(timeout_s)
        try:
            s.sendto(pkt, sockaddr)
            resp, _ = s.recvfrom(4096)
            if len(resp) >= 12 and struct.unpack("!H", resp[:2])[0] == txid:
                flags = struct.unpack("!H", resp[2:4])[0]
                if flags & 0x0200:  # TC truncated -> retry over TCP
                    st = socket.socket(fam, socket.SOCK_STREAM)
                    st.settimeout(timeout_s)
                    try:
                        st.connect(sockaddr)
                        st.sendall(struct.pack("!H", len(pkt)) + pkt)
                        rl_b = st.recv(2)
                        if len(rl_b) == 2:
                            need = struct.unpack("!H", rl_b)[0]
                            rbuf = b""
                            while len(rbuf) < need:
                                ch = st.recv(need - len(rbuf))
                                if not ch:
                                    break
                                rbuf += ch
                            if len(rbuf) >= 12:
                                resp = rbuf
                    finally:
                        st.close()
                return resp
        except Exception:
            pass
        finally:
            s.close()
    return None

def main():
    ns, qnames, qtype_s, timeout_s, tries = None, [], "A", 2.0, 1
    want_comments, want_short = False, False
    for arg in sys.argv[1:]:
        if arg.startswith("@"):
            ns = arg[1:]
        elif arg.startswith("+time="):
            try: timeout_s = max(0.5, float(arg.split("=", 1)[1]))
            except Exception: pass
        elif arg.startswith("+tries="):
            try: tries = max(1, int(arg.split("=", 1)[1]))
            except Exception: pass
        elif arg == "+comments":
            want_comments = True
        elif arg == "+short":
            want_short = True
        elif arg.startswith("+") or arg.startswith("-"):
            continue
        elif arg.upper() in QTYPES:
            qtype_s = arg.upper()
        else:
            qnames.append(arg)
    if not qnames:
        return 0
    qtype = QTYPES.get(qtype_s, 1)
    rcodes = {0: "NOERROR", 1: "FORMERR", 2: "SERVFAIL", 3: "NXDOMAIN", 4: "NOTIMP", 5: "REFUSED"}
    resolvers = get_resolvers(ns)
    any_resp = False
    for qname in qnames:
        resp = None
        for srv in resolvers:
            for _ in range(tries):
                try:
                    resp = query_once(srv, qname, qtype, timeout_s)
                except Exception:
                    resp = None
                if resp:
                    break
            if resp:
                break
        if not resp or len(resp) < 12:
            continue
        any_resp = True
        rid, flags, qd, an, _, _ = struct.unpack("!HHHHHH", resp[:12])
        rcode = flags & 0x000F
        if want_comments and not want_short:
            rstr = rcodes.get(rcode, f"RCODE{rcode}")
            print(f";; ->>HEADER<<- opcode: QUERY, status: {rstr}, id: {rid}")
        if rcode != 0 or an == 0:
            continue
        off = 12
        for _ in range(qd):
            _, off = dec_name(resp, off)
            off += 4
        q_lbl = qname.rstrip(".") + "."
        for _ in range(an):
            if off >= len(resp):
                break
            an_nm, off = dec_name(resp, off)
            if off + 10 > len(resp):
                break
            rtype, _, ttl, rdlen = struct.unpack("!HHIH", resp[off:off + 10])
            off += 10
            rdata = resp[off:off + rdlen]
            r_off = off
            off += rdlen
            if rtype != qtype:
                continue
            val = None
            if rtype == 1 and len(rdata) == 4:
                val = socket.inet_ntop(socket.AF_INET, rdata)
            elif rtype == 28 and len(rdata) == 16:
                val = socket.inet_ntop(socket.AF_INET6, rdata)
            elif rtype == 15 and len(rdata) >= 3:
                pref = struct.unpack("!H", rdata[:2])[0]
                mx_h, _ = dec_name(resp, r_off + 2)
                val = f"{pref} {mx_h}"
            elif rtype in (2, 5, 12):
                nm, _ = dec_name(resp, r_off)
                val = nm
            elif rtype == 16:
                p, parts = 0, []
                while p < len(rdata):
                    tl = rdata[p]; p += 1
                    parts.append(rdata[p:p + tl].decode("utf-8", "replace"))
                    p += tl
                val = '"' + "".join(parts) + '"'
            if val is not None:
                if want_comments and not want_short:
                    print(f"{an_nm or q_lbl}\t{ttl}\tIN\t{qtype_s}\t{val}")
                else:
                    print(val)
    return 0 if any_resp else 9

if __name__ == "__main__":
    sys.exit(main())
PYEOF
    chmod +x "$shim" 2>/dev/null || true
    hash -r 2>/dev/null || true
    command -v dig >/dev/null 2>&1
}

detect_host_arch() {
    local raw_arch bitness
    raw_arch=$(uname -m 2>/dev/null || echo "unknown")
    bitness=$(getconf LONG_BIT 2>/dev/null || echo "64")
    case "$raw_arch" in
        x86_64|amd64)
            if [[ "$bitness" == "32" ]]; then echo "i386"; else echo "x86_64"; fi ;;
        i386|i486|i586|i686)
            echo "i386" ;;
        aarch64|arm64)
            if [[ "$bitness" == "32" ]]; then echo "armv7"; else echo "aarch64"; fi ;;
        armv7*|armv8l|armhf|arm*)
            echo "armv7" ;;
        riscv64)
            echo "riscv64" ;;
        *)
            echo "$raw_arch" ;;
    esac
}

# Download single URL using Chrome UA (no retries on fast-fail mode for instant 404 mirror failover)
_fetch_single_url() {
    local url="$1" dest="$2" max_t="${3:-60}" retries="${4:-2}"
    local tmp_dl="${dest}.dl.${BASHPID:-$$}"
    local ok=0
    local -a r_args=()
    ((retries > 0)) && r_args=(--retry "$retries")

    if [[ -n "$RAW_PROXY" ]]; then
        if curl -q -A "$UA_CHROME" ${USE_NIC:+--interface "$USE_NIC"} -x "$PROXY_REMOTE" \
            -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    elif [[ -n "$USE_NIC" ]]; then
        if curl -q -A "$UA_CHROME" --noproxy '*' --interface "$USE_NIC" \
            -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    else
        if curl -q -A "$UA_CHROME" -fsSL --connect-timeout 6 --max-time "$max_t" "${r_args[@]}" "$url" -o "$tmp_dl" 2>/dev/null && [[ -s "$tmp_dl" ]]; then
            ok=1
        fi
    fi
    if [[ $ok -eq 1 ]]; then
        mv -f "$tmp_dl" "$dest" 2>/dev/null || cp -f "$tmp_dl" "$dest" 2>/dev/null || true
        rm -f "$tmp_dl" 2>/dev/null || true
        [[ -s "$dest" ]] && return 0
    fi
    rm -f "$tmp_dl" 2>/dev/null || true
    return 1
}

# Download asset trying self-hosted GitHub repo release mirror FIRST, then official upstream fallback
fetch_runtime_asset_mirror() {
    local mirror_name="$1" upstream_url="$2" dest="$3" max_t="${4:-60}"
    if [[ -n "$mirror_name" ]]; then
        if _fetch_single_url "${REPO_DEPS_MIRROR_BASE}/${mirror_name}" "$dest" "$max_t" 0; then
            return 0
        fi
    fi
    if [[ -n "$upstream_url" ]]; then
        if _fetch_single_url "$upstream_url" "$dest" "$max_t" 2; then
            return 0
        fi
    fi
    return 1
}

fetch_runtime_asset() {
    local url="$1" dest="$2" max_t="${3:-60}"
    _fetch_single_url "$url" "$dest" "$max_t" 2
}

_wait_prefetch_lock() {
    local lock_file="$1"
    local spins=0
    while [[ -f "$lock_file" ]] && ((spins < 600)); do
        sleep 0.2 2>/dev/null || sleep 1
        spins=$((spins + 1))
    done
}

# 1. FIO static binary resolver (repo deps-v1 mirror -> YABS upstream -> native dd fallback)
resolve_fio_bin() {
    if command -v fio >/dev/null 2>&1; then
        command -v fio
        return 0
    fi
    local bin="$BIN_ROOT/fio" lock="$BIN_ROOT/.lock_fio"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch yabs_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  yabs_arch="x64";     mirror_fn="fio_x64" ;;
        aarch64) yabs_arch="aarch64"; mirror_fn="fio_aarch64" ;;
        armv7)   yabs_arch="arm" ;;
        i386)    yabs_arch="x86" ;;
        riscv64) yabs_arch="riscv64" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/masonr/yet-another-bench-script/releases/download/fio-3.43/fio_${yabs_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 2. iperf3 static binary resolver (repo deps-v1 mirror -> YABS upstream -> Cloudflare HTTP fallback)
resolve_iperf3_bin() {
    if command -v iperf3 >/dev/null 2>&1; then
        command -v iperf3
        return 0
    fi
    local bin="$BIN_ROOT/iperf3" lock="$BIN_ROOT/.lock_iperf3"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch yabs_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  yabs_arch="x64";     mirror_fn="iperf3_x64" ;;
        aarch64) yabs_arch="aarch64"; mirror_fn="iperf3_aarch64" ;;
        armv7)   yabs_arch="arm" ;;
        i386)    yabs_arch="x86" ;;
        riscv64) yabs_arch="riscv64" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/masonr/yet-another-bench-script/releases/download/iperf3-3.22.2/iperf3_${yabs_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 3. NextTrace static binary resolver (repo deps-v1 mirror -> NTrace-core upstream -> traceroute fallback)
resolve_nexttrace_bin() {
    if command -v nexttrace >/dev/null 2>&1; then
        command -v nexttrace
        return 0
    fi
    local bin="$BIN_ROOT/nexttrace" lock="$BIN_ROOT/.lock_nexttrace"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch nt_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  nt_arch="amd64"; mirror_fn="nexttrace_linux_amd64" ;;
        aarch64) nt_arch="arm64"; mirror_fn="nexttrace_linux_arm64" ;;
        armv7)   nt_arch="armv7" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_b="${bin}.tmp.${BASHPID:-$$}"
    local url="https://github.com/nxtrace/NTrace-core/releases/latest/download/nexttrace_linux_${nt_arch}"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tmp_b" 45; then
        chmod +x "$tmp_b" 2>/dev/null || true
        if "$tmp_b" --version >/dev/null 2>&1; then
            mv -f "$tmp_b" "$bin" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tmp_b" "$lock" 2>/dev/null || true
    return 1
}

# 4. speedtest-go static binary resolver (repo deps-v1 mirror -> showwin upstream)
resolve_speedtest_go_bin() {
    if command -v speedtest-go >/dev/null 2>&1; then
        command -v speedtest-go
        return 0
    fi
    local bin="$BIN_ROOT/speedtest-go" lock="$BIN_ROOT/.lock_stgo"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch st_arch="" mirror_fn=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  st_arch="x86_64"; mirror_fn="speedtest-go_1.8.3_Linux_x86_64.tar.gz" ;;
        aarch64) st_arch="arm64";  mirror_fn="speedtest-go_1.8.3_Linux_arm64.tar.gz" ;;
        i386)    st_arch="i386" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tgz="$BIN_ROOT/speedtest-go.${BASHPID:-$$}.tar.gz"
    local url="https://github.com/showwin/speedtest-go/releases/download/v1.8.3/speedtest-go_1.8.3_Linux_${st_arch}.tar.gz"
    if fetch_runtime_asset_mirror "$mirror_fn" "$url" "$tgz" 45; then
        tar -xzf "$tgz" -C "$BIN_ROOT" speedtest-go 2>/dev/null || tar -xzf "$tgz" -C "$BIN_ROOT" 2>/dev/null || true
        rm -f "$tgz" "$lock" 2>/dev/null || true
        chmod +x "$bin" 2>/dev/null || true
        if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
            echo "$bin"
            return 0
        fi
    fi
    rm -f "$tgz" "$bin" "$lock" 2>/dev/null || true
    return 1
}

# 5. smartctl static binary resolver (repo deps-v1 mirror -> upstream)
resolve_smartctl_bin() {
    if command -v smartctl >/dev/null 2>&1; then
        command -v smartctl
        return 0
    fi
    if [[ -x /usr/sbin/smartctl ]]; then
        echo "/usr/sbin/smartctl"
        return 0
    fi
    local bin="$BIN_ROOT/smartctl" lock="$BIN_ROOT/.lock_smartctl"
    _wait_prefetch_lock "$lock"
    if [[ -x "$bin" ]] && "$bin" --version >/dev/null 2>&1; then
        echo "$bin"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" && $(id -u) -eq 0 ]] || return 1
    local arch
    arch=$(detect_host_arch)
    if [[ "$arch" == "x86_64" ]]; then
        : >"$lock"
        local tmp_b="${bin}.tmp.${BASHPID:-$$}"
        local url="https://github.com/Aniverse/inexistence-files/raw/master/binary/amd64/smartctl"
        if fetch_runtime_asset_mirror "smartctl_amd64" "$url" "$tmp_b" 35; then
            chmod +x "$tmp_b" 2>/dev/null || true
            if "$tmp_b" --version >/dev/null 2>&1; then
                mv -f "$tmp_b" "$bin" 2>/dev/null || true
                rm -f "$lock" 2>/dev/null || true
                echo "$bin"
                return 0
            fi
        fi
        rm -f "$tmp_b" "$lock" 2>/dev/null || true
    fi
    return 1
}

# 6. Geekbench 5.5.1 ephemeral binary resolver (repo deps-v1 mirror -> cdn.geekbench.com fallback)
resolve_gb5_bin() {
    if command -v geekbench5 >/dev/null 2>&1; then
        command -v geekbench5
        return 0
    fi
    local gb_dir="$BIN_ROOT/gb5" lock="$BIN_ROOT/.lock_gb5"
    _wait_prefetch_lock "$lock"
    if [[ -x "$gb_dir/geekbench5" ]]; then
        echo "$gb_dir/geekbench5"
        return 0
    fi
    [[ "$(uname -s)" == "Linux" ]] || return 1
    local arch pkg=""
    arch=$(detect_host_arch)
    case "$arch" in
        x86_64)  pkg="Geekbench-5.5.1-Linux.tar.gz" ;;
        aarch64) pkg="Geekbench-5.5.1-LinuxARMPreview.tar.gz" ;;
        *)       return 1 ;;
    esac
    : >"$lock"
    local tmp_dir="$BIN_ROOT/gb5.tmp.${BASHPID:-$$}"
    mkdir -p "$tmp_dir"
    local tgz="$BIN_ROOT/${pkg}.${BASHPID:-$$}"
    local url="https://cdn.geekbench.com/${pkg}"
    if fetch_runtime_asset_mirror "$pkg" "$url" "$tgz" 120; then
        if ! tar -xzf "$tgz" --strip-components=1 -C "$tmp_dir" 2>/dev/null; then
            tar -xzf "$tgz" -C "$tmp_dir" 2>/dev/null || true
            local sub_d
            for sub_d in "$tmp_dir"/Geekbench-*; do
                [[ -d "$sub_d" ]] && mv -f "$sub_d"/* "$tmp_dir"/ 2>/dev/null || true
            done
        fi
        rm -f "$tgz" 2>/dev/null || true
        chmod +x "$tmp_dir/geekbench5" "$tmp_dir"/geekbench_* 2>/dev/null || true
        if [[ -x "$tmp_dir/geekbench5" ]]; then
            rm -rf "$gb_dir" 2>/dev/null || true
            mv -f "$tmp_dir" "$gb_dir" 2>/dev/null || true
            rm -f "$lock" 2>/dev/null || true
            echo "$gb_dir/geekbench5"
            return 0
        fi
    fi
    rm -rf "$tgz" "$tmp_dir" "$lock" 2>/dev/null || true
    return 1
}

# Non-blocking background prefetcher: downloads missing runtime tools in parallel
# while early hardware/system inspection runs, eliminating serial download stalls.
prefetch_runtime_bins_async() {
    [[ "$(uname -s)" == "Linux" ]] || return 0
    local live_av=-1 live_sw=0
    IFS='|' read -r _ live_av _ live_sw <<<"$(read_live_mem_kb)"
    local eff_av=$((live_av >= 0 ? live_av : 0))
    local headroom_kb=$((eff_av + live_sw))
    (
        if [[ $RUN_MOD_HW -eq 1 ]]; then
            [[ $SKIP_FIO -eq 0 ]] && ! command -v fio >/dev/null 2>&1 && resolve_fio_bin >/dev/null 2>&1 &
            # Only prefetch 100MB GB5 archive before swap guard when >= 1.35 GiB RAM+Swap is already free;
            # on low-RAM hosts, run_gb5_benchmark mounts ephemeral swap FIRST before downloading/extracting GB5!
            if [[ $SKIP_GB5 -eq 0 ]] && ((headroom_kb >= 1415577)) && ! command -v geekbench5 >/dev/null 2>&1; then
                resolve_gb5_bin >/dev/null 2>&1 &
            fi
        fi
        if [[ $RUN_MOD_NET -eq 1 ]]; then
            [[ $SKIP_TRACE -eq 0 ]] && ! command -v nexttrace >/dev/null 2>&1 && resolve_nexttrace_bin >/dev/null 2>&1 &
            [[ $SKIP_SPEED -eq 0 ]] && ! command -v iperf3 >/dev/null 2>&1 && resolve_iperf3_bin >/dev/null 2>&1 &
        fi
        wait
    ) >/dev/null 2>&1 &
    PREFETCH_BINS_PID=$!
}
