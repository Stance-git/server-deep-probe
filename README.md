# Server DeepProbe (`sdp.sh`)

简体中文 | [English](README_EN.md)

Linux 独立服务器与 VPS 综合检测与基准评测脚本，涵盖硬件与性能基准（`hw`）、双栈 IP 质量与流媒体/AI/邮局检测（`ip`）、三网回程与全球网络测速（`net`），默认隐私脱敏并支持生成 PNG 报告卡片与 Markdown 分享链接。

## 功能概览

- **硬件与系统信息（`hw`）**：物理机/虚拟化环境识别、CPU 规格与指令集、时钟源与漏洞缓解、Steal/限流与调度延迟；独服支持主板/IPMI、物理网卡速率/PCIe/光模块、ECC 内存与温度功耗采集。
- **存储、内存与处理器基准（`hw`）**：NVMe/SATA/SAS 与 RAID/ZFS SMART 健康状态；单核内存读写、多核 STREAM 带宽与各级缓存延迟；多盘自适应 FIO；内置多核 CPU 基准（编译、压缩、`FP32 FMA`、`AES-256-GCM`、核间延迟）与 Geekbench 5。
- **双栈 IP 质量与解锁（`ip`）**：`IPv4/IPv6` 并发检测，RIR/WHOIS 与 BGP 路由历史、网段租赁与原生/家宽属性，多库风险评分与因子对照，流媒体、AI 服务与站点风控准入，以及 25 端口邮局、FCrDNS 与 DNSBL 检测。
- **三网回程与全球测速（`net`）**：双栈路径 MTU、国际与北上广三网 TCP 延迟、NextTrace 九路回程路由；双栈就近多线程与全球单线程 `iperf3` 测速；STUN NAT 类型、`QUIC/STUN/DNS` 连通性及跨洲 `200 Mbps` 双向 UDP 测试。
- **隐私脱敏、导出与清理**：默认脱敏 IP、网段与硬件序列号；支持 PNG 卡片、`:::: tabs` Markdown 分享链接、本地 `./sdp_history.md` 记录及 `.json/.md/.ansi/.svg/.txt` 导出；运行时依赖在临时目录隔离加载，退出自动清理。

## 快速开始

默认全量运行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh)
```

按模块运行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M hw
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M ip
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M net -4
```

本地克隆运行：

```bash
git clone https://github.com/Stance-git/server-deep-probe.git && cd server-deep-probe && chmod +x sdp.sh && ./sdp.sh
```

## 参数说明

| 参数 | 说明 |
| --- | --- |
| `-M <hw,ip,net>` | 选择运行模块（默认 `all`，支持组合如 `-M hw`、`-M ip`、`-M hw,net`） |
| `-4` / `-6` | 仅测试 IPv4 / 仅测试 IPv6（默认双栈） |
| `-f` | 显示完整 IP、网段、WHOIS 标识及硬盘/硬件序列号（默认脱敏） |
| `--skip-cpu` | 跳过多核 CPU 深度基准测试 |
| `-G`, `--skip-gb` | 跳过 Geekbench 5 测试 |
| `--skip-fio` / `--skip-mem` | 跳过 FIO 磁盘基准 / 跳过内存带宽与延迟基准 |
| `--skip-speed` / `--skip-trace` | 跳过 TCP/UDP 带宽测速 / 跳过 NextTrace 三网回程追踪 |
| `--no-swap` | 禁用低内存环境运行 Geekbench 5 时的临时磁盘 Swap |
| `-R <region>` | 地区流媒体套组：`auto`（默认）、`us`、`gb`、`jp`、`tw`、`hk`、`sg`、`kr`、`eu`、`au`、`cn`、`none` |
| `-S` | 跳过 25 端口邮局、FCrDNS 与 DNSBL 检测 |
| `-i <iface\|ip>` | 指定出站网卡或本机源 IP |
| `-x <proxy_url>` | 指定 `http(s)://` 或 `socks5(h)://` 代理 |
| `-I`, `--no-img` | 不生成和上传 PNG 报告卡片 |
| `-P`, `--no-paste` | 不上传云端 Markdown 分享链接 |
| `--no-log` | 不写入当前目录 `./sdp_history.md` 本地记录 |
| `--gist` | 额外上传私密 Markdown 至 GitHub Secret Gist（需 `GITHUB_TOKEN`） |
| `-l <cn\|en>` / `-E` | 报告语言：默认 `cn`（CST），`-l en` 或 `-E` 切换英文（UTC） |
| `-o <filepath>` | 导出本地报告（不覆盖已有文件）：`.md` / `.json` / `.ansi` / `.svg` / `.txt` |
| `-j` | 输出结构化 JSON 至 `stdout` |
| `-n` / `-y` / `--keep-deps` | 跳过依赖检查 / 允许自动补齐依赖 / 退出时保留临时安装的系统包 |
| `-V`, `--version` | 显示版本信息 |
| `-h`, `--help` | 显示帮助信息 |

## 常用示例

```bash
# 默认全量评测
./sdp.sh

# 独服硬件验收（显示完整序列号）
./sdp.sh -M hw -f

# 快速硬件与网络巡检（跳过 Geekbench 5）
./sdp.sh -M hw,net -G

# 指定网卡或通过 SOCKS5 代理检测 IP 质量
./sdp.sh -M ip -i wg0 -4
./sdp.sh -M ip -x socks5://user:pass@198.51.100.10:1080

# 仅导出本地 JSON（关闭图床、云端分享与本地历史记录）
./sdp.sh -I -P --no-log -o report.json
```

## 检测范围

### 1. 网络与回程（`net`）
- **中国大陆三网延迟与回程**：北京 / 上海 / 广州 × 电信 / 联通 / 移动双栈 TCP 延迟与 NextTrace 九路回程路由定级。
- **全球 TCP 吞吐测速**：双栈就近节点 `8` 线程测速 + 欧洲、北美、亚太 `10G~200G` 多地区节点随机单线程测速。
- **UDP 连通性与吞吐**：STUN NAT 类型、`QUIC/443`、`STUN/3478`、`DNS/53` 连通性及跨洲四分区 `200 Mbps` 双向 UDP 测试。

### 2. 流媒体与 AI 服务（`ip`）
- **跨国平台**：TikTok、Disney+、Netflix、YouTube Premium、Amazon Prime Video、Spotify、Reddit
- **AI 服务**：ChatGPT、Claude、Gemini、Grok、Meta AI

| 分区（`-R`） | 检测平台 |
| --- | --- |
| `us`（北美） | HBO Max、Hulu、Peacock、Paramount+、Discovery+、AMC+、Sling TV、Fubo TV、Tubi TV、Pluto TV、Philo、BritBox |
| `gb`（英国） | BBC iPlayer、ITVX、Channel 4、Channel 5、Sky / NOW TV、Discovery+、Paramount+、Pluto TV |
| `jp`（日本） | AbemaTV、DMM TV、DMM、Hulu JP、TVer、Lemino、FOD、Telasa、Niconico、Radiko、Rakuten TV JP |
| `tw`（台湾） | Bilibili 台湾、KKTV、LiTV、MyVideo、Hami Video、4GTV、CatchPlay+、HBO Max、iQIYI |
| `hk`（港澳） | Bilibili 港澳台、Viu.com、ViuTV、MyTVSuper、Now TV、TVBAnywhere+、HBO Max、iQIYI |
| `sg`（东南亚） | B-Global、MeWatch、Viu.com、CatchPlay+、TVBAnywhere+、HBO Max、iQIYI、Paramount+ |
| `kr`（韩国） | Wavve、Tving、KBS、Naver TV、SOOP、iQIYI |
| `eu`（欧洲） | ZDF、Joyn、Sky DE、Canal+、Molotov、SkyShowtime、ARTE、RaiPlay、HBO Max、Discovery+、Paramount+、Pluto TV |
| `au`（大洋洲） | Binge、SBS On Demand、ABC iView、9Now、10 play、BritBox、Paramount+、HBO Max、TVBAnywhere+ |
| `cn`（中国大陆） | Bilibili 大陆 |

## 构建与测试

运行环境需 `bash >= 4.0`，缺失的检测工具在运行时自动于临时目录隔离准备并在退出时清理。修改 `src/*.sh` 后可执行构建与回归测试：

```bash
bash build.sh
bash tests/smoke_test.sh
```

## 开源协议

[GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE)

## 致谢

- 图片渲染与托管：[wsrv.nl](https://wsrv.nl/)、[Freeimage.host](https://freeimage.host/)、[BeeIMG](https://beeimg.com/)、[pomf2.lain.la](https://pomf2.lain.la/)
- 文本片段托管：[pastes.dev](https://pastes.dev/)、[dpaste.org](https://dpaste.org/)、[paste.rs](https://paste.rs/)
- 开源工具与参考：[NextTrace](https://github.com/nxtrace/NTrace-core)、[FIO](https://github.com/axboe/fio)、[iperf3](https://github.com/esnet/iperf)、[smartmontools](https://www.smartmontools.org/)、[Geekbench](https://www.geekbench.com/)、[YABS](https://github.com/masonr/yet-another-bench-script)、[xykt/IPQuality](https://github.com/xykt/IPQuality)
