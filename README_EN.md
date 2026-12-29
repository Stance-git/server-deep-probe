# Server DeepProbe (`sdp.sh`)

[简体中文](README.md) | English

Linux dedicated server and VPS inspection & benchmark suite covering hardware benchmarks (`hw`), dual-stack IP quality & streaming/AI/mail checks (`ip`), and China return routes & global speedtests (`net`), with default privacy masking, PNG report cards, and Markdown share links.

## Overview

- **Hardware & System Info (`hw`)**: Bare-metal vs. VM detection, CPU specs & ISA extensions, clocksource & vulnerability mitigations, CPU steal/throttling & wakeup jitter; dedicated server motherboard/IPMI, NIC link/PCIe/optical DOM, ECC memory, and temperature/power telemetry.
- **Storage, Memory & CPU Benchmarks (`hw`)**: NVMe/SATA/SAS and RAID/ZFS SMART health; single-core DRAM throughput, multi-core STREAM bandwidth & cache latency ladder; multi-disk adaptive FIO; multi-core CPU suite (compile, compression, `FP32 FMA`, `AES-256-GCM`, core-to-core latency) and Geekbench 5.
- **Dual-Stack IP Quality & Unlock (`ip`)**: Concurrent `IPv4/IPv6` inspection, RIR/WHOIS & BGP history, subnet lease & native/residential classification, multi-DB risk scores & factors, streaming, AI & web access checks, plus Port 25 SMTP, FCrDNS, and DNSBL checks.
- **Return Routes & Global Speedtests (`net`)**: Dual-stack Path MTU, global & China 3-ISP TCP latency, NextTrace 9-route return analysis; nearest dual-stack multi-thread & global single-thread `iperf3` tests; STUN NAT discovery, `QUIC/STUN/DNS` probes, and cross-continental `200 Mbps` bidirectional UDP tests.
- **Privacy, Export & Cleanup**: Masks IPs, prefixes, and hardware serials by default; supports PNG cards, `:::: tabs` Markdown share links, `./sdp_history.md` local logs, and `.json/.md/.ansi/.svg/.txt` exports; runtime dependencies run in an isolated temp directory and roll back on exit.

## Quick Start

Default full run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -E
```

Run specific modules:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M hw -E
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M ip -E
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M net -4 -E
```

Clone and run locally:

```bash
git clone https://github.com/Stance-git/server-deep-probe.git && cd server-deep-probe && chmod +x sdp.sh && ./sdp.sh -E
```

## Options

| Option | Description |
| --- | --- |
| `-M <hw,ip,net>` | Select modules to run (default: `all`; e.g. `-M hw`, `-M ip`, `-M hw,net`) |
| `-4` / `-6` | Test IPv4 only / Test IPv6 only (default: dual-stack) |
| `-f` | Show full IPs, prefixes, WHOIS handles, and drive/hardware serials (default: masked) |
| `--skip-cpu` | Skip multi-core CPU deep benchmark |
| `-G`, `--skip-gb` | Skip Geekbench 5 benchmark |
| `--skip-fio` / `--skip-mem` | Skip FIO disk benchmark / Skip DRAM bandwidth & cache latency benchmark |
| `--skip-speed` / `--skip-trace` | Skip TCP/UDP throughput speedtests / Skip NextTrace China return route trace |
| `--no-swap` | Disable temporary disk swap guard for Geekbench 5 on low-RAM hosts |
| `-R <region>` | Regional streaming suite: `auto` (default), `us`, `gb`, `jp`, `tw`, `hk`, `sg`, `kr`, `eu`, `au`, `cn`, `none` |
| `-S` | Skip Port 25 SMTP, FCrDNS, and DNSBL checks |
| `-i <iface\|ip>` | Bind to an outbound interface or local source IP |
| `-x <proxy_url>` | Use an `http(s)://` or `socks5(h)://` proxy |
| `-I`, `--no-img` | Disable PNG report card generation and upload |
| `-P`, `--no-paste` | Disable cloud Markdown paste upload |
| `--no-log` | Do not append to `./sdp_history.md` in `$PWD` |
| `--gist` | Upload secret Markdown Gist to GitHub (requires `GITHUB_TOKEN`) |
| `-l <cn\|en>` / `-E` | Report language: `cn` (CST, default) or `-l en` / `-E` (UTC) |
| `-o <filepath>` | Export report locally (no overwrite): `.md`, `.json`, `.ansi`, `.svg`, `.txt` |
| `-j` | Output structured JSON to `stdout` |
| `-n` / `-y` / `--keep-deps` | Skip dependency check / Allow auto-install / Keep newly installed OS packages |
| `-V`, `--version` | Show version information |
| `-h`, `--help` | Show help message |

## Examples

```bash
# Default full benchmark in English
./sdp.sh -E

# Bare-metal hardware acceptance (with full serial numbers)
./sdp.sh -M hw -f -E

# Quick hardware + network check skipping Geekbench 5
./sdp.sh -M hw,net -G -E

# Bind to an interface or use a SOCKS5 proxy for IP checks
./sdp.sh -M ip -i wg0 -4 -E
./sdp.sh -M ip -E -x socks5://user:pass@198.51.100.10:1080

# Local JSON export only (no image/paste upload or local history file)
./sdp.sh -E -I -P --no-log -o report.json
```

## Coverage

### 1. Network & Routes (`net`)
- **China 3-ISP Latency & Return Routes**: Beijing / Shanghai / Guangzhou × Telecom / Unicom / Mobile dual-stack TCP latency and NextTrace 9-route tiering.
- **Global TCP Throughput**: Nearest dual-stack `8`-thread speedtest + randomized single-thread `10G–200G` endpoints across Europe, North America, and Asia-Pacific.
- **UDP Connectivity & Throughput**: STUN NAT type, `QUIC/443`, `STUN/3478`, `DNS/53` probes, and 4-region `200 Mbps` bidirectional UDP tests.

### 2. Streaming & AI (`ip`)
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
| `eu` (DE/FR/EU) | ZDF, Joyn, Sky DE, Canal+, Molotov, SkyShowtime, ARTE, RaiPlay, HBO Max, Discovery+, Paramount+, Pluto TV |
| `au` (AU/NZ) | Binge, SBS On Demand, ABC iView, 9Now, 10 play, BritBox, Paramount+, HBO Max, TVBAnywhere+ |
| `cn` (CN) | Bilibili CN |

## Build & Test

Requires `bash >= 4.0`. Missing tools are bootstrapped in an isolated temporary directory and cleaned up on exit. After editing `src/*.sh`, build and run the test suite:

```bash
bash build.sh
bash tests/smoke_test.sh
```

## License

[GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE)

## Acknowledgments

- Image rendering & hosting: [wsrv.nl](https://wsrv.nl/), [Freeimage.host](https://freeimage.host/), [BeeIMG](https://beeimg.com/), [pomf2.lain.la](https://pomf2.lain.la/)
- Paste hosting: [pastes.dev](https://pastes.dev/), [dpaste.org](https://dpaste.org/), [paste.rs](https://paste.rs/)
- Open-source tools & references: [NextTrace](https://github.com/nxtrace/NTrace-core), [FIO](https://github.com/axboe/fio), [iperf3](https://github.com/esnet/iperf), [smartmontools](https://www.smartmontools.org/), [Geekbench](https://www.geekbench.com/), [YABS](https://github.com/masonr/yet-another-bench-script), [xykt/IPQuality](https://github.com/xykt/IPQuality)
