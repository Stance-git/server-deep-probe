# Server DeepProbe — 服务器硬件、IP 质量与网络深度评测套件（`sdp.sh`）

简体中文 | [English](README_EN.md)

一款无广告、高并发、零宿主机残留的 Linux 独立服务器与 VPS 综合评测脚本，集成**硬件与独服深度遥测（SMART / 内存缓存 / FIO / Geekbench 5）**、**双栈 IP 质量与流媒体/AI/邮局核验**、**中国大陆三网双栈 TCP 延迟 / NextTrace 回程路由与全球 TCP/UDP 吞吐测速**三大模块，自动渲染无损暗色卡片 PNG 并生成 `:::: tabs` 横向标签页 Markdown 分享链接。

## 核心特性

- **真假独服核验 & 独服深度遥测（`hw`）**：结合 CPUID、DMI、PCI 总线与块设备特征区分真实物理独服与伪装虚拟机；自动识别处理器芯片本身的原生物理核与线程规格（对比 VPS 实际分配 `vCPU` 或独服开启核数）；检测内核时钟源、CPU 漏洞缓解、VPS 待机/满载 Steal `%st`、`cgroup` 限流次数与高精度 vCPU 调度唤醒抖动（`P50/P99 µs`）。在独立服务器上自动采集主板/BIOS、IPMI/BMC 电源冗余/风扇/进风温度（自动剥离 BMC USB 虚拟网口且不泄露带外 IP）、物理网卡硬件上限 vs 实际协商速率/接口介质/PCIe 带宽/驱动队列/错包闪断/SFP+ 光模块收发光功率（`ethtool -m`）、内存通道数/降频与 ECC `CE/UE` 计数、压测前后 CPU 温度与 RAPL 封装满载功耗（`W`）。
- **企业级硬盘 SMART、四级缓存、多盘去重与最高 `8 GiB` 真实落盘 FIO / GB5 基准（`hw`）**：识别 `mdadm` / ZFS 阵列正常与降级告警（`[U_]`），穿透 NVMe/SATA/SAS 与阵列卡（`MegaRAID`、`HP SmartArray`），精准区分虚拟块设备（`VirtIO-SCSI` / `VirtIO` / `vDisk`，杜绝 `rotational=1` 虚拟盘误标 `HDD`）与真实机械盘，提取剩余寿命（兼容 Intel `ID 233`）、温度、通电时长、累计读写量、坏道及企业级 NVMe 备用余量/过热时长/硬断电计数；内置免依赖微内核使用不可压缩伪随机页（穿透宿主机 KSM 同页合并与 Zswap 零页压缩）实测最高 `2.0 GiB` 真实物理内存吞吐与穿透超大 L3 缓存的 `L1 -> L2 -> L3 -> DRAM` 延迟阶梯；FIO 自动按底层独立物理盘/存储池去重逐盘测试，基于可用空间与 1 秒预探写速自适应扩容至最高 **`8.0 GiB`**（`--end_fsync=1` 强制刷盘测真实落盘，并对物理 `HDD` 与低速石头盘自动熔断限制在 `256~512 MiB` 防卡顿）；Geekbench 5 通过 `.csv` + HTML 双通道提取跑分与多核扩展倍率，支持低内存（`< 1.37 GiB`）自动挂载真实磁盘临时 Swap 防 OOM。
- **双栈 IP 质量、多源城市定位共识、流媒体/AI/无损浏览风控与邮局信誉（`ip`）**：双栈 `IPv4 + IPv6` 并发执行，直连五大 RIR RDAP/WHOIS（含 RFC 8805 `geofeed`）与 BGP 路由历史识别网段租赁、原生/广播与双 ISP 家宽属性；聚合 7 库原子定位元组投票共识（彻底消除租赁网段跨库城市/邮编错位）与 9 大风控数据库交叉评分、Google/Meta 实时服务端定位、7 项跨国流媒体 + 5 项 AI 服务 + 3 项无损搜索与站点风控准入（Google Search / Cloudflare WAF / Wikipedia 匿名编辑封禁）+ 10 大分区流媒体智能检测，以及 10 大主流邮局 25 端口 ESMTP 握手、FCrDNS 与 36 家并发 DNSBL。
- **三网双栈延迟、NextTrace 九路回程 & 双栈峰值/全球随机分流测速（`net`）**：实测双栈无分片路径 MTU（PMTU 黑洞探测）、国际 9 节点及北上广三网双栈 TCP 延迟（10 次探测）；并发追踪北京/上海/广州 × 电信/联通/移动 9 条回程路由（识别 `CN2 GIA`、`CN2 GT`、`CTGNet`、`CUII 9929`、`CUG 10099`、`CMIN2`、`163`、`4837`、`CMI` 等）；内置全球 20+ 城 `10G~200G` 多服务商随机分流池（节点实时标注 `10G`/`40G`/`100G`/`200G` 端口速率），自动选取 **IPv4 与 IPv6 就近节点分别运行 8 线程测速**探明双栈口子上限，其余全球代表节点随机洗牌执行**单线程（`iperf3 -P 1`）测速**并输出 TCP 重传数；内置零依赖 RFC 5780 STUN NAT 类型识别、双栈 `QUIC/443` + `STUN/3478` + `DNS/53` 握手及跨洲 4 节点 `200 Mbps` 双向定量 UDP 流测试（实达吞吐、抖动与丢包率）。
- **无损暗色卡片 PNG、`:::: tabs` 分享 & 零残留自愈环境**：按模块生成独立高清无损 PNG（[wsrv.nl](https://wsrv.nl/) 渲染，[Freeimage.host](https://freeimage.host/) / [BeeIMG](https://beeimg.com/) / [pomf2.lain.la](https://pomf2.lain.la/) 容灾），汇总封装为纯图片 `:::: tabs` 横向标签页上传至 [pastes.dev](https://pastes.dev/)（[dpaste.org](https://dpaste.org/) / [paste.rs](https://paste.rs/) 容灾），并在当前目录追加测试记录 `./sdp_history.md`。外部静态组件统一托管于本仓库 Releases（`deps-v1`）运行时内存级加载；极简缺依赖系统自动补齐并在结束（含 `Ctrl+C` 中断）时按包快照差集 100% 卸载回滚，除 `./sdp_history.md` 外零残留。

## 快速开始

默认全量运行（三大模块全测、隐私打码、生成 PNG 卡片与 `pastes.dev` 分享链接，并写入 `./sdp_history.md`）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh)
```

按需选择模块运行（例如仅测硬件基准，或仅测 IPv4 网络与回程）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M hw
bash <(curl -fsSL https://raw.githubusercontent.com/Stance-git/server-deep-probe/main/sdp.sh) -M net -4
```

克隆至本地运行：

```bash
git clone https://github.com/Stance-git/server-deep-probe.git && cd server-deep-probe && chmod +x sdp.sh && ./sdp.sh
```

## 参数说明

| 参数 | 说明 |
| --- | --- |
| `-M <hw,ip,net>` | 选择运行模块（默认 `all` 全跑，支持单个或组合如 `-M hw`、`-M ip`、`-M hw,net`） |
| `-4` / `-6` | 仅测试 IPv4 / 仅测试 IPv6（默认双栈；配合 `-i <源IP>` 时建议显式指定） |
| `-f` | 显示完整 IP、未打码网段、WHOIS 标识及完整硬盘/硬件序列号（默认打码） |
| `-G`, `--skip-gb` | 跳过 Geekbench 5 处理器跑分 |
| `--skip-fio` / `--skip-mem` | 跳过 FIO 磁盘 I/O 基准 / 跳过内存带宽与缓存延迟基准 |
| `--skip-speed` / `--skip-trace` | 跳过 TCP/UDP 带宽吞吐测速 / 跳过 NextTrace 三网回程路由追踪 |
| `--no-swap` | 禁用低内存（`< 1.37 GiB`）运行 Geekbench 5 时的临时磁盘 Swap 保护 |
| `-R <region>` | 地区流媒体套组：`auto`（默认）、`us`、`gb`、`jp`、`tw`、`hk`、`sg`、`kr`、`eu`、`au`、`cn`、`none`（跳过） |
| `-S` | 跳过 25 端口邮局、FCrDNS、邮件信誉与 DNSBL 检测 |
| `-i <iface\|ip>` | 指定出站网卡（如 `eth1`、`wg0`）或本机源 IP；未指定 `-x` 时自动忽略环境变量代理与 `.curlrc` |
| `-x <proxy_url>` | 指定 `http(s)://` 或 `socks5(h)://` 代理；SOCKS5 支持双栈与 25 端口检测 |
| `-I`, `--no-img` | 关闭无损 PNG 报告卡片生成与图床上传（默认开启） |
| `-P`, `--no-paste` | 关闭 Markdown 报告云端分享上传（默认开启） |
| `--no-log` | 不在当前目录追加 `./sdp_history.md` 本地测试记录（默认开启） |
| `--gist` | 额外上传一份私密 Markdown 至 GitHub Secret Gist（需环境变量 `GITHUB_TOKEN`） |
| `-l <cn\|en>` / `-E` | 报告语言：默认 `cn`（CST 时间），`-l en` 或 `-E` 切换英文（UTC 时间） |
| `-o <filepath>` | 导出本地报告（不覆盖已有文件），支持 `.md` / `.json` / `.ansi` / `.svg` / `.txt` |
| `-j` | 输出完整结构化 JSON 至 `stdout`（含分模块耗时与图片/分享链接） |
| `-n` / `-y` / `--keep-deps` | 跳过依赖检查 / 显式允许自动补齐依赖 / 结束时保留临时安装的系统基础包 |
| `-V`, `--version` | 显示版本信息 |
| `-h`, `--help` | 显示帮助信息 |

## 使用示例

```bash
# 默认全量深度评测（硬件 + 双栈 IP + 三网回程 & 全球 TCP/UDP 测速）
./sdp.sh

# 独服交付验收（仅跑硬件、SMART、内存缓存、FIO 与 GB5，显示完整硬盘序列号）
./sdp.sh -M hw -f

# 快速检测双栈 IP 质量（与 ip.sh 体验一致，双栈并发执行）
./sdp.sh -M ip

# 仅跑网络延迟、NextTrace 三网回程与 TCP/UDP 吞吐测速
./sdp.sh -M net

# 快速硬件与网络巡检（跳过耗时的 Geekbench 5）
./sdp.sh -M hw,net -G

# 指定网卡 / 源 IP 或通过 SOCKS5 代理检测 IP 模块
./sdp.sh -M ip -i wg0 -4
./sdp.sh -M ip -x socks5://user:pass@198.51.100.10:1080

# 英文报告 + 不写当前目录历史记录
./sdp.sh -E --no-log

# 导出本地 JSON 或通过 jq 提取核心指标
./sdp.sh -I -P --no-log -o report.json
./sdp.sh -M hw -G -I -P --no-log -j | jq '{elapsed: .head.elapsedSeconds, cpu: .hardware.cpu}'
```

## 检测与测速节点覆盖

### 1. 网络延迟、回程与吞吐节点（`net`）
- **中国大陆三网双栈 TCP 延迟 & NextTrace 九路回程**：北京 / 上海 / 广州 × 中国电信 / 中国联通 / 中国移动（各 10 次 TCP 握手探测 + 九路回程自治系统定级）。
- **国际 TCP 测速节点池（双栈就近 `IPv4 8T` + `IPv6 8T` + 全球多服务商随机洗牌单线程）**：覆盖德国法兰克福、荷兰阿姆斯特丹（`10G~100G`）、英国伦敦、法国巴黎（`40G~100G`）、奥地利维也纳（`200G`）、瑞士苏黎世（`20G~100G`）、美国纽约/阿什本/亚特兰大/芝加哥/达拉斯/堪萨斯城（`200G`）/洛杉矶/旧金山/西雅图/凤凰城、日本东京、中国香港、中国台湾、新加坡、印度浦那、澳大利亚悉尼等 `10G~200G` 多端口节点，每次运行自动随机打散同区候选节点与端口防止并发拥塞。
- **跨洲 `200 Mbps` 双向 UDP 流动态轮换池**：按四大地理分区动态随机抽样与占线自动递补——欧洲区（伦敦 / 阿姆斯特丹 / 法兰克福 / 巴黎 `40G~100G` / 维也纳 `200G` / 米兰）、美东与美中区（纽约 / 阿什本 / 亚特兰大 / 达拉斯 / 堪萨斯城 `200G`）、美西区（洛杉矶 / 凤凰城）、亚太与欧亚区（中国香港 / 中国大陆成都·宁波·郑州 / 土耳其伊斯坦布尔），配合 RFC 5780 STUN NAT 类型与双栈 `QUIC/443`、`STUN/3478`、`DNS/53` 连通性探测。

### 2. 流媒体与 AI 服务覆盖（`ip`）
- **跨国流媒体与社交**：TikTok、Disney+、Netflix、YouTube Premium、Amazon Prime Video、Spotify、Reddit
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
| `eu`（欧洲） | 德语区：ZDF、Joyn、Sky DE · 法语区：Canal+、Molotov · 泛欧：SkyShowtime、ARTE、RaiPlay、HBO Max、Discovery+、Paramount+、Pluto TV |
| `au`（大洋洲） | Binge、SBS On Demand、ABC iView、9Now、10 play、BritBox、Paramount+、HBO Max、TVBAnywhere+ |
| `cn`（中国大陆） | Bilibili 大陆 |

## 依赖、构建与测试

- **运行环境**：`bash >= 4.0`。其余工具（`curl`、`jq`、`dig`、`fio`、`geekbench5`、`iperf3`、`nexttrace`、`smartctl` 等）缺失时均自动在隔离临时目录自举运行（优先从本仓库 Releases `deps-v1` 下载静态组件），无需手工预装；若极简系统临时调用包管理器补齐底包，退出时自动按包差集回滚清理。
- **模块化构建与静态/单元校验**：源码位于 `src/*.sh`，修改后通过 `build.sh` 编译生成单文件 `sdp.sh` 并执行 `tests/smoke_test.sh` 全套测试：

```bash
bash build.sh
bash tests/smoke_test.sh
```

## 开源协议

本项目采用 [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE)。

## 致谢

- 感谢 [wsrv.nl](https://wsrv.nl/)（以及临时中转服务 [PixelVault](https://pixelvault.dev/)）提供免费稳定的云端矢量 SVG 转无损 PNG 渲染支持。
- 感谢 [Freeimage.host](https://freeimage.host/)、[BeeIMG](https://beeimg.com/) 与 [pomf2.lain.la](https://pomf2.lain.la/) 提供免登录无压缩图片托管，以及 [pastes.dev](https://pastes.dev/)、[dpaste.org](https://dpaste.org/) 与 [paste.rs](https://paste.rs/) 提供 Markdown 云端代码片段托管支持。
- 感谢 [NextTrace](https://github.com/nxtrace/NTrace-core)、[FIO](https://github.com/axboe/fio)、[iperf3](https://github.com/esnet/iperf)、[smartmontools](https://www.smartmontools.org/)、[Geekbench](https://www.geekbench.com/)、[YABS](https://github.com/masonr/yet-another-bench-script) 与 [xykt/IPQuality](https://github.com/xykt/IPQuality) 社区生态的开源工具与灵感。
