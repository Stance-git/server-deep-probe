# Server DeepProbe (`sdp.sh`)

[简体中文](README.md) | English

A fast, concurrent, zero-residue Linux dedicated server & VPS deep inspection and benchmark suite. Integrates **Hardware & Bare-Metal SMART Telemetry (DRAM/Cache / FIO / Geekbench 5)**, **Dual-Stack IP Quality & Streaming/AI/Mail Verification**, and **China 3-ISP Dual-Stack TCP Latency / NextTrace 9-Route Return Analysis & Global TCP/UDP Throughput Benchmarks**, rendering lossless dark-card PNGs into a single `:::: tabs` Markdown share link.

## Features

- **Bare-Metal Verification & Deep Hardware Telemetry (`hw`)**: Combines CPUID, DMI, PCI bus, and block device heuristics to distinguish genuine bare-metal servers from stealth KVM/VMware VMs; resolves the host CPU's native physical core/thread spec alongside allocated `vCPU`s; inspects kernel clocksource, CPU vulnerability mitigations, idle/load CPU Steal `%st`, `cgroup` CPU throttling (`nr_throttled`), and high-resolution vCPU wakeup jitter (`P50/P99 µs`). On dedicated servers, automatically collects motherboard/BIOS info, IPMI/BMC redundant PSU/fan/inlet telemetry (separating BMC USB `cdc_ether` NICs without leaking OOB IPs), physical NIC max vs. negotiated link speed, media type, PCIe width, driver queues, CRC/carrier flap counters, SFP+ optical DOM temperature & TX/RX dBm (`ethtool -m`), memory channel topology & ECC `CE/UE` counts, plus idle-to-load CPU temperature and RAPL package power (`W`).
- **Enterprise SMART, Anti-KSM DRAM Ladder, Multi-Disk Up-to-`8 GiB` FIO & Geekbench 5 (`hw`)**: Detects `mdadm` / ZFS healthy and degraded (`[U_]`) arrays, penetrates direct NVMe/SATA/SAS and hardware RAID controllers (`MegaRAID`, `HP SmartArray`), accurately distinguishes virtual block devices (`VirtIO-SCSI` / `VirtIO` / `vDisk` even when `rotational=1`) from physical spinning HDDs, and extracts wear life (including Intel `ID 233`), temperature, power-on hours, total read/write TB, defects, and NVMe spare/thermal-warning/unsafe-shutdown counters; embedded zero-libc probe touches up to `2.0 GiB` of non-compressible pseudo-random pages (defeating KSM/Zswap deduplication) to measure real DRAM bandwidth and `L1 -> L2 -> L3 -> DRAM` pointer-chasing latency up to `256 MiB`; FIO deduplicates mounted partitions by underlying physical drives/pools, adaptively scaling test files up to **`8.0 GiB`** with `--end_fsync=1` real-disk commit while automatically capping physical HDDs and slow stone-disk hosts at `256–512 MiB`; Geekbench 5 parses scores via `.csv` + HTML fallback with ephemeral disk-backed Swap protection on `< 1.37 GiB` RAM hosts.
- **Dual-Stack IP Quality, 7-DB Geo Consensus, Streaming/AI/Web-Risk & Mail Reputation (`ip`)**: Runs `IPv4 + IPv6` concurrently, querying 5-RIR RDAP/WHOIS (including RFC 8805 `geofeed`) and BGP routing history for lease platform detection, Native vs. Broadcast & Dual-ISP classification, atomic 7-DB metro-clustered city/postal/coordinate consensus, 9 risk databases, real-time Google/Meta geolocation, 7 global platforms + 5 AI services + 3 passive search & web risk access checks (Google Search, Cloudflare WAF, Wikipedia anonymous edit block) + 10 auto-selected regional streaming suites, Port 25 ESMTP handshakes across 10 MX providers, FCrDNS, and 36 DNSBLs.
- **Dual-Stack Latency, NextTrace 9-Route & Shuffled 10G–200G TCP/UDP Benchmarks (`net`)**: Probes unfragmented DF Path MTU blackholes, 9 global hubs, and Beijing/Shanghai/Guangzhou 3-ISP dual-stack TCP latency (10 probes each); traces 9 China return routes via NextTrace (`CN2 GIA`, `CN2 GT`, `CTGNet`, `CUII 9929`, `CUG 10099`, `CMIN2`, `163`, `4837`, `CMI`); shuffles a 20+ city `10G–200G` multi-provider `iperf3` pool (displaying per-node `10G`/`40G`/`100G`/`200G` port rates), running **nearest `IPv4 8T` and `IPv6 8T` multi-thread benchmarks** for dual-stack port capacity plus strict single-thread (`-P 1`) across global hubs with TCP retransmit counts; includes zero-dependency RFC 5780 STUN NAT discovery, dual-stack `QUIC/443` + `STUN/3478` + `DNS/53` handshakes, and 4-hub cross-continental `200 Mbps` bidirectional UDP stream testing (delivered bitrate, RFC 3550 jitter, and packet loss).
- **Lossless PNG Cards, `:::: tabs` Share & Zero-Residue Self-Healing**: Renders per-module lossless PNGs via [wsrv.nl](https://wsrv.nl/) ([Freeimage.host](https://freeimage.host/) / [BeeIMG](https://beeimg.com/) / [pomf2.lain.la](https://pomf2.lain.la/) failover), assembles a clean `:::: tabs` Markdown snippet on [pastes.dev](https://pastes.dev/) ([dpaste.org](https://dpaste.org/) / [paste.rs](https://paste.rs/) failover), and appends `./sdp_history.md` in `$PWD`. Runtime static binaries are self-hosted in GitHub Releases (`deps-v1`) and executed strictly in ephemeral workspace; if minimal base packages must be installed on stripped containers, an exact package-diff rollback removes them on exit (including `Ctrl+C`), leaving zero residue outside `./sdp_history.md`.

## Quick Start

Default full suite (all 3 modules, masked IPs/serials, PNG cards + `pastes.dev` share link, and `./sdp_history.md` log):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -E
```

Run selected modules (e.g., hardware benchmark only, or IPv4 network & routes only):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M hw -E
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M net -4 -E
```

Clone and run locally:

```bash
git clone https://github.com/Stance-git/server-deep-probe.git && cd server-deep-probe && chmod +x sdp.sh && ./sdp.sh -E
```

## Options

| Option | Description |
| --- | --- |
| `-M <hw,ip,net>` | Select modules to run (default: `all`; supports single or combined e.g. `-M hw`, `-M ip`, `-M hw,net`) |
| `-4` / `-6` | Test IPv4 only / IPv6 only (default: dual-stack; recommended when pairing with `-i <source_ip>`) |
| `-f` | Show full IP addresses, unmasked prefixes, WHOIS handles, and full drive/hardware serials (default: masked) |
| `-G`, `--skip-gb` | Skip Geekbench 5 CPU benchmark |
| `--skip-fio` / `--skip-mem` | Skip FIO disk I/O benchmark / Skip DRAM bandwidth & cache latency benchmark |
| `--skip-speed` / `--skip-trace` | Skip TCP/UDP throughput speedtests / Skip NextTrace China 3-ISP return route trace |
| `--no-swap` | Disable ephemeral disk swap guard for Geekbench 5 on `< 1.37 GiB` RAM systems |
| `-R <region>` | Regional streaming suite: `auto` (default), `us`, `gb`, `jp`, `tw`, `hk`, `sg`, `kr`, `eu`, `au`, `cn`, `none` (skip) |
| `-S` | Skip Port 25 SMTP, FCrDNS, mail reputation, and DNSBL checks |
| `-i <iface\|ip>` | Bind to an outbound interface (e.g. `eth1`, `wg0`) or local source IP; bypasses env proxies & `.curlrc` when `-x` is unset |
| `-x <proxy_url>` | Use an `http(s)://` or `socks5(h)://` proxy; SOCKS5 supports dual-stack & Port 25 checks |
| `-I`, `--no-img` | Disable lossless PNG card generation & upload (enabled by default) |
| `-P`, `--no-paste` | Disable Markdown cloud paste upload (enabled by default) |
| `--no-log` | Do not append a benchmark record to `./sdp_history.md` in `$PWD` |
| `--gist` | Also upload Markdown report to a secret GitHub Gist (requires `GITHUB_TOKEN`) |
| `-l <cn\|en>` / `-E` | Report language: `cn` (CST, default) or `-l en` / `-E` (UTC) |
| `-o <filepath>` | Save report locally (no overwrite): `.md`, `.json`, `.ansi`, `.svg`, `.txt` |
| `-j` | Output combined structured JSON to `stdout` (includes elapsed timings & share URLs) |
| `-n` / `-y` / `--keep-deps` | Skip dependency check / Explicitly allow auto-install / Keep newly installed OS packages after exit |
| `-V`, `--version` | Show version information |
| `-h`, `--help` | Show help message |

## Examples

```bash
# Default full-suite benchmark in English
./sdp.sh -E

# Bare-metal delivery acceptance (Hardware, SMART, DRAM/Cache, FIO & GB5 with full drive serials)
./sdp.sh -M hw -f -E

# Concurrent dual-stack IP quality & unlock check only
./sdp.sh -M ip -E

# Network latency, NextTrace 9-route backtrace & global TCP/UDP throughput only
./sdp.sh -M net -E

# Quick hardware + network check skipping Geekbench 5
./sdp.sh -M hw,net -G -E

# Bind to a specific interface or SOCKS5 proxy for IP checks
./sdp.sh -M ip -i wg0 -4 -E
./sdp.sh -M ip -E -x socks5://user:pass@198.51.100.10:1080

# Export structured JSON or query fields with jq
./sdp.sh -E -I -P --no-log -o report.json
./sdp.sh -M hw -G -E -I -P --no-log -j | jq '{elapsed: .head.elapsedSeconds, cpu: .hardware.cpu}'
```

## Detection & Speedtest Coverage

### 1. Network Latency, Return Routes & Throughput Hubs (`net`)
- **China 3-ISP Dual-Stack TCP Latency & NextTrace 9-Route Matrix**: Beijing / Shanghai / Guangzhou × China Telecom / China Unicom / China Mobile (10 TCP handshake probes each + ASN return route tiering).
- **Global TCP Throughput Pool (Dual-Stack Nearest `IPv4 8T` & `IPv6 8T` + Shuffled Global 1-Thread)**: Multi-provider `10G–200G` endpoints across Frankfurt, Amsterdam (`10G–100G`), London, Paris (`40G–100G`), Vienna (`200G`), Zurich (`20G–100G`), New York, Ashburn, Atlanta, Chicago, Dallas, Kansas City (`200G`), Los Angeles, San Francisco, Seattle, Phoenix, Tokyo, Hong Kong, Taipei, Singapore, Pune, and Sydney — randomized per run across servers and port pools to prevent multi-user congestion.
- **Cross-Continental `200 Mbps` Bidirectional UDP Rotating Pool**: Dynamically samples and fails over across 4 regional pools per run — Europe (London, Amsterdam, Frankfurt, Paris `40G–100G`, Vienna `200G`, Milan), North America East/Central (New York, Ashburn, Atlanta, Dallas, Kansas City `200G`), North America West (Los Angeles, Phoenix), and Asia-Pacific/Eurasia (Hong Kong, Mainland China Chengdu/Ningbo/Zhengzhou, Istanbul) — paired with RFC 5780 STUN NAT discovery and dual-stack `QUIC/443`, `STUN/3478`, and `DNS/53` probes.

### 2. Streaming & AI Coverage (`ip`)
- **Global**: TikTok, Disney+, Netflix, YouTube Premium, Amazon Prime Video, Spotify, Reddit
- **AI**: ChatGPT, Claude, Gemini, Grok, Meta AI

| Region (`-R`) | Services |
| --- | --- |
| `us` (US/CA/MX) | HBO Max, Hulu, Peacock, Paramount+, Discovery+, AMC+, Sling TV, Fubo TV, Tubi TV, Pluto TV, Philo, BritBox |
| `gb` (GB) | BBC iPlayer, ITVX, Channel 4, Channel 5, Sky / NOW TV, Discovery+, Paramount+, Pluto TV |
| `jp` (JP) | AbemaTV, DMM TV, DMM, Hulu JP, TVer, Lemino, FOD, Telasa, Niconico, Radiko, Rakuten TV JP |
| `tw` (TW) | Bilibili TW, KKTV, LiTV, MyVideo, Hami Video, 4GTV, CatchPlay+, HBO Max, iQIYI |
| `hk` (HK/MO) | Bilibili HK/MO/TW, Viu.com, ViuTV, MyTVSuper, Now TV, TVBAnywhere+, HBO Max, iQIYI |
| `sg` (SG/SEA) | B-Global, MeWatch, Viu.com, CatchPlay+, TVBAnywhere+, HBO Max, iQIYI, Paramount+ |
| `kr` (KR) | Wavve, Tving, KBS, Naver TV, SOOP, iQIYI |
| `eu` (DE/FR/EU) | DACH: ZDF, Joyn, Sky DE · FR: Canal+, Molotov · Pan-EU: SkyShowtime, ARTE, RaiPlay, HBO Max, Discovery+, Paramount+, Pluto TV |
| `au` (AU/NZ) | Binge, SBS On Demand, ABC iView, 9Now, 10 play, BritBox, Paramount+, HBO Max, TVBAnywhere+ |
| `cn` (CN) | Bilibili CN |

## Requirements, Build & Testing

- **Runtime**: `bash >= 4.0`. Missing utilities (`curl`, `jq`, `dig`, `fio`, `geekbench5`, `iperf3`, `nexttrace`, `smartctl`) are automatically bootstrapped in an isolated ephemeral workspace from this repository's `deps-v1` GitHub Release (with upstream fallback), and any temporary OS packages installed on stripped containers are rolled back on exit.
- **Modular Build & Smoke Suite**: Edit modular sources under `src/*.sh`, compile standalone `sdp.sh` via `build.sh`, and run the verification suite:

```bash
bash build.sh
bash tests/smoke_test.sh
```

## License

Licensed under the [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE).

## Acknowledgments

- Thanks to [wsrv.nl](https://wsrv.nl/) (with transient staging via [PixelVault](https://pixelvault.dev/)) for free, reliable cloud SVG-to-PNG rasterization with CJK font support on minimal systems.
- Thanks to [Freeimage.host](https://freeimage.host/), [BeeIMG](https://beeimg.com/), and [pomf2.lain.la](https://pomf2.lain.la/) for uncompressed permanent PNG hosting, and [pastes.dev](https://pastes.dev/), [dpaste.org](https://dpaste.org/), and [paste.rs](https://paste.rs/) for Markdown snippet hosting.
- Thanks to [NextTrace](https://github.com/nxtrace/NTrace-core), [FIO](https://github.com/axboe/fio), [iperf3](https://github.com/esnet/iperf), [smartmontools](https://www.smartmontools.org/), [Geekbench](https://www.geekbench.com/), [YABS](https://github.com/masonr/yet-another-bench-script), and [xykt/IPQuality](https://github.com/xykt/IPQuality).
