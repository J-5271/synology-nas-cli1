# synology-nas-cli

> ## 免责声明
>
> 本技能包为**个人收集整理**的学习与运维笔记，内容来自 Synology 官方文档、官方知识库
> 以及个人设备上的实测记录，**仅供个人学习与技术交流使用**。
>
> - **禁止商用开发**：不得用于任何商业开发、商业交付、付费服务或二次分发获利。
> - **无担保**：不同机型 / DSM 版本差异很大，不保证内容适用于你的设备。
> - **风险自负**：因参考或使用本包造成的任何数据丢失、设备损坏或服务中断，
>   整理者不承担任何责任。执行任何写操作前请自行备份，并先在测试环境验证。
> - 商标与版权归各自权利人所有；若内容涉及侵权，请联系删除。

## 这是什么

> **一句话**：把「群晖 NAS 日常运维」变成**命令行 + 有安全守卫**的技能包，
> 让 AI 助手（或你自己）直接查状态、传文件、管共享文件夹，而**默认不改设备配置**。

本地 git 仓库是唯一真实来源；GitHub 公开仓库 <https://github.com/J-5271/synology-nas-cli1> 是**只读分发镜像**。

### 六条通路，按场景选

| 通路 | 脚本 | 前提 | 能干什么 / 什么时候用 |
|---|---|---|---|
| **局域网发现** | `syno_findhost.py` / `discover_nas.py` | 与 NAS 同广播域 | 不知道 IP / 端口时先找设备；接手陌生网络 |
| **DSM Web API** | `dsm_api.py` | **不用开 SSH**，能访问 DSM 网页 | 查系统信息、共享、用户、SSH 开关；客户不让开 SSH 时的首选 |
| **FileStation 传输** | `syno.py` | 同上（Web API 通道） | 上传 / 下载 / 列目录；传脚本、取日志、导备份 |
| **SSH + root** | `nas_exec.py` | 已开 SSH + administrators 组 | 跑任意命令、读 `/etc/VERSION`、用官方 CLI；巡检与批量改配置 |
| **AD 域控管理** | `nas_exec.py`（samba-tool / LDAPS） | Directory Server，LDAPS 可达 | 域用户/组/密码策略；VDI 加域、FSLogix ODFC、GPO 排查 |
| **浏览器自动化** | `agent-browser`（外部工具） | 能访问 DSM 网页 | GUI 才行的：装 DSM、装套件、绕过磁盘兼容检查 |

### 专项参考

不属于「通路」，每项有独立参考文档（均在 `references/`）：

NFS 导出与挂载 · 性能与网络诊断 · DSM 升级与套件批量升级 · 批量文件整理（改名/归集/隔离） ·
Drive 客户端与上传后删本地 · **第三方硬盘兼容性（硬盘未验证）** · **生态项目索引与能力边界** · Peach 媒体库部署 · h265 批量转码流水线 · LDAP 服务端账号写入与客户端排障 · 配额（共享/用户）与验收

> ⚠️ 其中 **DSM 升级、批量文件整理、硬盘兼容性改动**都属写操作或改配置，可能不可逆地改动设备或数据：
> 动手前先备份、先干跑、先小批量验证。

### 设计取舍（为什么值得用）

- **只读优先**：改配置的命令默认被守卫拦下（exit 2），必须用户明确确认后加 `--yes` 才执行。
  破坏性操作（`rm` / `mkfs` / `reboot` / 改网络）另有一层拦截。
- **凭据不落盘**：全部走环境变量（`NAS_*` / `DSM_*` / `SYNO_*`），脚本不写日志、不缓存。
- **零遥测**：没有任何出站上报，完全离线可用。
- **纯标准库**：除 SSH 密码登录需要 `paramiko` 外无第三方依赖；用 SSH key 连都不用装。
- **能自检更新**：`check_update.py` 对比 GitHub Release / tag / commit，访问不了 GitHub 有腾讯文档镜像。

### 不适合

- 想要一键图形化管理的（这是命令行/AI 驱动的工具包，不是控制面板替代品）
- 商用交付、付费服务、二次分发获利（**明确禁止**，见免责声明）
- 指望"照抄就能跑"：机型 / DSM 版本差异很大，全部命令请先 `--help` 或 `--dry-run` 核实

---

⚠️ 分发仓库是公开的：真实 IP、主机名、序列号、账号、客户名**一律不得入库**，一律占位符。
注意 git **历史**也会留痕——带敏感信息的旧 commit 需要重写（filter-repo），不是删文件就行。

## 安装

```bash
# 方式一：直接 clone（跟随最新提交）。目标目录随意，可放在任意位置（目录名任意）
git clone https://github.com/J-5271/synology-nas-cli1.git <任意目录>/synology-nas-cli
rm -rf <任意目录>/synology-nas-cli/.github     # ← 见下方「目录层级」说明，必须删

# 方式二：用 Release 里的稳定版（推荐）
# 下载 synology-nas-cli-vX.Y.Z.tar.gz + 同名 .sha256，校验后解压到
# <你放置技能包的目录>/synology-nas-cli/（目录名随意）
sha256sum -c synology-nas-cli-vX.Y.Z.sha256
```

> ⚠️ **目录层级：Skill 包只支持「根目录 / 二级目录 / 文件」两级。**
> 本包合规的结构只有 `references/*.md` 和 `scripts/*` 两类二级目录。
> 仓库里的 `.github/workflows/ci.yml` 是**三级**（`根/.github/workflows/文件`），
> 它只为 GitHub CI 服务，**不属于技能内容**：
> - 用 Release 包安装没问题 —— CI 打包时带了 `--exclude='.git*'`，`.github` 已被排除；
> - 用 `git clone` 安装则**必须**执行上面那句 `rm -rf .github`，否则加载/安装会报
>   「目录层级超限 — Skill 包仅支持两级目录结构」；
> - **自己手工打 zip 时同样要排除** `.github`：
>   `git archive --format=zip --prefix=synology-nas-cli-vX.Y.Z/ -o out.zip HEAD ':(exclude).github'`
>
> 其它深层目录（`build/delta/`、`scripts/__pycache__/`）都是生成物，已在 `.gitignore` 里，不要打进包。

## 使用说明（快速上手）

### 0. 准备（一次性）

```bash
pip install paramiko        # 仅 SSH「密码登录」需要；用 SSH key 或只走 Web API 可跳过
python3 scripts/first_run.py   # 先看使用须知（免责声明 + 两个收集表 + 更新入口）
```

技能包可放在用户级 `~/.workbuddy/skills/`、项目级 `<项目>/.workbuddy/skills/`，或任意目录；WorkBuddy 会自动识别前两者，放在别处时其它 agent 可用绝对路径直接调用脚本，脚本通过 `__file__` 自动定位自身，无需固定路径。

> **被其它 agent / 外部程序调用**：脚本靠 `__file__` 自定位根目录，不依赖 CWD 与固定安装路径。
> - 其它 agent 可用绝对路径直接调用 `scripts/*.py`（如 `python /opt/skills/synology-nas-cli/scripts/nas_exec.py --health`）。
> - 若脚本被复制到临时目录运行、无法靠 `__file__` 定位真实根目录，可设环境变量
>   `SYNO_SKILL_ROOT=/真实技能包目录` 重定向（用于读取 `VERSION` / `.update_state.json` / `references` 等）。
> - 凭据仍走环境变量（`SYNO_HOST` 等），不落盘。

### 1. 通路 A：SSH（能力最全）

DSM 侧：控制面板 → 终端机和 SNMP → 终端机 → 勾选「启用 SSH 服务」。
账号必须在 **administrators** 群组，否则 `sudo -i` 提不了权。

```bash
export NAS_HOST=<NAS的IP> NAS_USER=<管理员账号> NAS_PASS='<密码>' NAS_PORT=22

python3 scripts/nas_exec.py --health                  # ① 先跑只读探针，确认连通
python3 scripts/nas_exec.py "cat /etc/VERSION; df -h"  # ② 任意只读命令
python3 scripts/nas_exec.py --dry-run "<命令>"          # ③ 只想看会执行什么：不连设备、不过守卫
python3 scripts/nas_exec.py - <<'EOS'                  # ④ 多行脚本从 stdin 读，最保真
for t in synouser synoshare synonet; do
  /usr/syno/sbin/$t --help | head -20
done
EOS
```

**改配置会被拦**：`nas_exec.py "<改配置命令>"` 不加 `--yes` 直接返回 2 并提示，
不会连设备。确认无误后追加 `--yes` 才真正执行。

想免密登录：`python3 scripts/nas_exec.py --install-key --yes`（会改写 NAS 上的 `authorized_keys`，同样受守卫约束）。

### 2. 通路 B：DSM Web API（不用开 SSH）

```bash
export DSM_HOST="http://<nas>:5000" DSM_ACCOUNT=<账号> DSM_PASSWORD='<密码>'
export DSM_VERIFY_SSL=0        # 仅自签名证书时

python3 scripts/dsm_api.py info                        # 系统 + SSH 状态 + 共享文件夹
python3 scripts/dsm_api.py apis Share                  # 按关键字查注册了哪些 API
python3 scripts/dsm_api.py call SYNO.Core.Share list 1 only_visible=false
python3 scripts/dsm_api.py logout                      # 用完登出（sid 等同完整会话凭据）
```

HTTP 下密码明文上行，只在内网/可信链路用；能走 HTTPS（默认 5001）就走 HTTPS。

### 3. 通路 C：FileStation 文件传输

```bash
export SYNO_HOST="http://<nas>:5000" SYNO_USER=<账号> SYNO_PASS='<密码>'

python3 scripts/syno.py --list /volume1/video            # 列目录（只读）
python3 scripts/syno.py a.mp4 b.mp4 --remote /volume1/video   # 多文件上传
ls *.m4a | python3 scripts/syno.py --remote /volume1/audio    # 管道上传
python3 scripts/syno.py --download /volume1/video/a.mp4 --output-dir .  # 下载
python3 scripts/syno.py a.mp4 --no-overwrite --remote /x/y    # 不覆盖已存在文件
```

> 坑：`--list /` 根路径会返回 401，要用具体共享文件夹路径（`/volume1`、`/home`）。

### 4. 通路 D：局域网发现（先找设备）

```bash
python3 scripts/syno_findhost.py                 # findhostd：型号 / 序列号 / DSM build / 自定义端口
python3 scripts/syno_findhost.py --json          # JSON 输出
python3 scripts/discover_nas.py                  # mDNS + SSDP + HTTP 指纹（默认不扫端口）
python3 scripts/discover_nas.py --portscan       # 额外做 TCP 端口探测（主动扫描，需明确要求）
```

两条互补，实测单用都会漏设备，建议都跑。
findhostd 必须 bind UDP 9999 才有回应（脚本已处理；本机开着的 Synology Assistant 会占住该端口，先退出）。
详见 `references/lan-discovery.md`。

### 5. 通路 E：浏览器自动化（GUI 才能干的事）

```bash
npm install -g agent-browser && agent-browser install
agent-browser open http://<NAS_IP>:5000
# 登录后在页面上下文里直接调 DSM API，不用自己管 sid / token
agent-browser eval "new Promise(function(res){
  SYNO.API.Request({api:'SYNO.Core.System', method:'info', version:1,
    callback:function(s, r){ res(JSON.stringify(r && r.model)) }});
})"
agent-browser close                              # 收尾必做：会话等同完整凭据
```

⚠️ `callback` 第一个参数是布尔 `success`，**数据在第二参**。
装 DSM / 装套件 / 建共享文件夹 / 建 btrfs 卷 + 快照计划的完整实测见
`references/browser-automation.md`。

### 6. 专项：NFS 导出与性能诊断

```bash
# —— NFS 导出规则（默认只读，写操作要 --yes）——
export DSM_HOST="http://<NAS_IP>:5000" DSM_ACCOUNT=<账号> DSM_PASSWORD='<密码>'
python3 scripts/nas_nfs.py list                              # 每个共享的 NFS 规则
python3 scripts/nas_nfs.py list --share <共享名>              # 单个共享
python3 scripts/nas_nfs.py set --share <共享名> --client <网段> --privilege rw --yes
python3 scripts/nas_nfs.py revert --share <共享名> --yes      # 回滚为「未导出」

# —— 没装 NFS 客户端也能验证能不能挂 + 跑基准（纯标准库，不要管理员）——
python3 scripts/nfs3_client.py verify --host <NAS_IP> \
    --export /volume2/<共享名> --subdir <子目录>
python3 scripts/nfs3_client.py read-sweep --host <NAS_IP> --export /volume2/<共享名> \
    --subdir <目录> --file <大文件> --size-mib 8192 --sweep 1,4,8,16
python3 scripts/nfs3_client.py write-sweep --host <NAS_IP> --export /volume2/<共享名> \
    --subdir <目录> --size-mib 8192 --sweep 1,4,16
python3 scripts/nfs3_client.py randread-sweep --host <NAS_IP> --export /volume2/<共享名> \
    --subdir <目录> --file <大文件> --io-kib 32 --sweep 1,4,8,16 --count 2000

# —— 性能诊断：负载正在跑的时候，在另一个窗口采样 NAS 网卡 ——
export NAS_HOST=<NAS_IP> NAS_USER=<管理员账号> NAS_PASS='<密码>'
python3 scripts/nas_nic_sample.py --ifaces eth0,eth2 --seconds 15
```

判读：NAS 的 **TX ≈ 客户端收到的** → 瓶颈不在 NAS；**TX 远大于客户端** → 客户端消费不动；
**RX/TX 和客户端一致、且远低于 NAS 本机裸盘** → 后端存储本身到顶。
多网卡机器上「写正常、读被压在 ~110 MiB/s」多半是 NAS 默认路由走了千兆口，
`ip route get <客户端IP>` 一眼可判（详见 `references/perf-and-network.md`）。

### 7. 场景速查

| 我想… | 用什么 |
|---|---|
| 还不知道 NAS 的 IP / 端口 | `syno_findhost.py` + `discover_nas.py`（两条都跑） |
| 新机开荒，不知道按什么顺序配 | `references/dsm-deployment-guide.md`（11 步 checklist） |
| 该选 RAID 5 还是 6、Btrfs 还是 Ext4 | 同上（选型表 + 安全加固清单） |
| 看这台 NAS 型号 / DSM 版本 / 磁盘 | `nas_exec.py --health` 或 `dsm_api.py info` |
| 给裸机装 DSM、设服务器名 / 管理员账号密码 | Web Assistant UI；见 `references/dsm-deployment-guide.md`（本机实测口径） |
| SSH 可用时装套件 | `sudo synopkg install /volume1/<目录>/<pkg>.spk`（写操作需确认；见 `references/package-install.md` 第 5 节） |
| 不能 SSH 时装套件 / 建共享文件夹 | 浏览器或 Web API 离线路线（`references/package-install.md`、`references/browser-automation.md`） |
| 不改任何东西，先看命令长什么样 | `nas_exec.py --dry-run "<命令>"` |
| 建用户 / 建共享文件夹 / 改权限 | `nas_exec.py "/usr/syno/sbin/synouser --add …" --yes`（守卫会先拦一次） |
| 查这台 DSM 支持哪些 API | `dsm_api.py apis <关键字>` |
| 传脚本到 NAS、取日志回来 | `syno.py` 上传 / 下载 |
| 查某个共享有没有开 NFS 导出 | `nas_nfs.py list --share <共享名>`（空数组 = 未导出） |
| 给共享加 / 清 NFS 导出规则 | `nas_nfs.py set … --yes` / `revert --yes` |
| 没装 NFS 客户端，想验证能不能挂 | `nfs3_client.py verify --host <NAS_IP> --export /volume2/<共享名>` |
| 跑 NFS 的读/写/随机读基准 | `nfs3_client.py read-sweep` / `write-sweep` / `randread-sweep` |
| 有人说「NAS 慢」，先定位瓶颈在哪 | `nas_nic_sample.py` + `references/perf-and-network.md` |
| 该选 NFS 还是 SMB | `references/nfs-service.md` 第六节对照表 |
| 给共享文件夹或用户设额度 | `synosharequota set <共享> <MB>` / `set-user <共享> <用户> <MB>`（**Web API 设不了**，见 `references/quota.md`） |
| 证明「写满真会卡住」给客户看 | `quota_verify.py --host <NAS_IP> --user <管理员> --password ***` |
| 配额设了但写入不受限 / API 报 403 | `references/quota.md` 第 2.3 节（假成功陷阱） |
| 看看有没有新版本 | `check_update.py` |
| 给 NAS 做性能压测 / VDI 容量评估 / 排查读吞吐瓶颈 | `references/vdi-nas-perf-test.md`（fio/DiskSpd 口径 + SMB/静态路由调优 + 踩坑） |
| 换盘重建后怎么验收 / 登录风暴归因 / 造多条真实 SMB 并发会话 | `references/vdi-nas-acceptance-and-diagnosis.md`（四类验收证据 + 六组实验定位 GIL + 独立会话并发法） |
| 群晖作 AD 域控：查域用户/组/密码策略 | `nas_exec.py "samba-tool user list"`（只读；samba-tool 在 `/usr/local/bin/`） |
| 建 GPO / 改 GPO（群晖域控无 ADWS，GPMC 不可用） | `references/synology-gpo.md`（LDAP + SYSVOL 直改完整清单） |
| VDI 用户数据上 NAS：FSLogix ODFC 容器 / OST 重定向 | `references/fslogix-odfc.md`（共享 ACL + 注册表 10 值 + 验证） |
| OA / 任何程序往群晖 LDAP Server 写账号 | `references/ldap-server-client.md`（posix 必备 8 属性、AD 属性必报 17/21/65、幂等 add→modify） |
| DSM 加了 LDAP 域，但域用户一个都解析不出 | `references/ldap-server-client.md` 第 2.1 节（先查 `/usr/syno/etc/private/ldap.secret` 是否 49） |
| 目录 ACL 细粒度控制（谁能建目录、谁能删） | `references/synoacltool-acl.md`（权限位映射 + 四大怪癖） |
| 要把 DSM 升到新版本 / 批量升套件 | `references/dsm-upgrade.md`（官方通道下载 + `--start-force` + 重启收尾） |
| 升级后容器全停了 / 套件版本对不上 | 同上（`docker start` 逐个拉、套件重新盘点） |
| 装完 DSM 提示「硬盘不兼容 / 未验证」，或第三方 NVMe 建不了卷 | `references/drive-compatibility.md`（两条路径的区别、`-f` 双向开关、开机任务兜底） |
| 数万文件按规则改名、归集到一个目录 | `references/bulk-file-rename.md`（WAL 先行 + 干跑 + 冲突跳过） |
| 清理无效文件 / 隔离残片、缩略图 | 同上（隔离区保留原路径，可整体回退） |
| 用 Drive 传上 NAS 后想删本地 | `references/drive-client-and-retention.md`（先自证方向性，再按校验结果删） |
| 要删 / 改建 Drive 同步任务 | 同上（第三节：勾「同时删除本地文件」会清空源目录） |
| 在 NAS 上部署 Peach（蜜桃）媒体库 | `scripts/peach_deploy.sh` + `references/peach-deploy.md`（UID/GID 1000 覆盖、无 `latest` 标签、镜像源回退） |
| 在 NAS / 本机批量把视频压成 h265 | `references/h265-transcode-pipeline.md`（QSV Q26 实测、三段校验、九个坑） |
| 压完发现「体积没变小 / 原片没删掉 / 台账对不上」 | `scripts/h265_ledger_check.py`（以磁盘为准对账）+ 同文档第四节 |
| 提交实测记录 / 求助 | 见下方「反馈与回传」两个收集表 |

### 8. 排错

- 局域网发现一台都找不到 → 同广播域？ / 本机 Assistant 占着 UDP 9999？ /
  设备还没装 DSM（裸机不回应 findhostd，只回应 SSDP）？
- SSH 连不上 → 返回 255，检查：SSH 是否启用、端口、账号是否在 administrators 组
- `sudo -i` 提不了权 → `NAS_USER` 不是 root 且没设 `NAS_PASS`，或账号不在 administrators 组
- 读 `/etc/exports` 报 Permission denied → 权限边界，正常的；套 `sudo` 再看
- DSM 登录失败 → 脚本会按错误码给下一步建议（400 查凭据 / 401 账号被禁 / 403 锁定或 OTP）
- API 报 102 → API 名写错或该 DSM 没注册，不是权限问题，去 `dsm_api.py apis` 查注册表
- API 报 2001 → 多半是「该用 POST + 全字段」的接口被写成了 GET / 少字段（如 `FileServ.SMB`）
- NFS 客户端报 `MNT status=1` → 要么客户端不在导出规则里，要么**请求本身发错了**
  （RPC 头缓存了 proc 是经典原因），见 `references/nfs-service.md`
- 命令报 `0x0300 ACCESS DENIED` → 没提权，见 `references/error-codes.md`

## 版本发布

- 日常改动照常 commit 到本地仓库。
- 发布时机由维护者掌握，二选一：
  ```bash
  git tag -a vX.Y.Z -m "发布说明" && git push origin vX.Y.Z   # 推标签即自动发布
  ```
  或 GitHub Actions → `CI` → **Run workflow** → 填 `vX.Y.Z`（手动审批）。
- 两种都会自动打包 tar.gz + SHA256 并发布到 Release。
- 本机装了 `gh` CLI 时（需先 `gh auth login`）也可手动查发布：
  `gh release view v1.0.0 -R J-5271/synology-nas-cli1`

## 检查更新

```bash
python3 scripts/check_update.py            # 有无更新 + 主要更新内容
python3 scripts/check_update.py --json     # 机器可读
python3 scripts/check_update.py --mark-seen   # 记录当前水位
```

- GitHub 更新地址：<https://github.com/J-5271/synology-nas-cli1>（Release 页可下载带 SHA256 的稳定包）
- **访问不了 GitHub？**看腾讯文档《synology-nas-cli 版本更新记录》：
  <https://docs.qq.com/aio/DQ05IdUxxR3ZtUndG> —— 同步记录当前版本与历史更新内容。
- 维护者每周检查一次；有更新会同步到该文档。

## 使用须知（安装后先看这个）

安装技能后由 `python3 scripts/first_run.py` 弹出一次（**不再每次触发技能时强制输出**）；
也可随时手动查看：

```bash
python3 scripts/first_run.py
```

## 反馈与回传

- 改进建议 / 问题：GitHub Issue 或 PR。
- **使用报告 / 更新收集**（实测记录、命令输出、改进建议）：
  <https://docs.qq.com/form/page/DQ2RsRGRjc3JnRHFi>
- **未解决问题 / 售前方案咨询**（卡住了、要方案、要选型建议）：
  <https://docs.qq.com/form/page/DQ1dTRXdjTUZ6SFR4>
- 两个均为腾讯文档收集表，**仅允许填写提交**，填写前请先脱敏。
- 本包**不做任何自动遥测**，无出站上报，可完全离线使用。

## 目录

| 路径 | 内容 |
|---|---|
| `SKILL.md` | 主入口：实测设备档案、脱敏规范、同步策略、ima 回传流程 |
| `CHANGELOG.md` | 版本记录：日期 + 新增能力 |
| `DEPENDENCIES.md` | 依赖清单：< 1 MB 入库，≥ 1 MB 只记地址 |
| `CONTRIBUTING.md` | 协作规范：分支 + PR、提交前校验、内容红线 |
| `references/cli-commands.md` | DSM CLI 命令（synouser / synoshare / synogroup …） |
| `references/dsm-web-api.md` | DSM Web API 登录与调用 |
| `references/dsm-deployment-guide.md` | 新机开荒：官方部署指南要点（RAID/文件系统选型、安全加固清单、DSM 6.2→7 对照）+ 本机 UI 初始化口径 |
| `references/lan-discovery.md` | 局域网发现：findhostd 协议 + mDNS/SSDP，两个发现脚本 |
| `references/browser-automation.md` | 浏览器通路：装 DSM、装套件、建 btrfs 卷、快照计划 API 契约 |
| `references/package-install.md` | 套件安装：Web API 离线路线 + 本机实测 `synopkg install` CLI 路线、验证与坑位 |
| `references/drive-compatibility.md` | 第三方硬盘兼容性：`support_disk_compatibility` 与兼容库两条路径、`syno_hdd_db.sh` 参数与源码坑、2025 系列政策、回滚 |
| `references/ecosystem-boundaries.md` | 生态项目索引与能力边界：10 个社区项目实时核对（星标/许可证/风险分级）、四层架构、该不该做成「专家」的自检门槛 |
| `references/nfs-service.md` | NFS 文件服务：导出规则读写、NFSv3 协议要点与实测坑、Windows 挂载、NFS vs SMB 取舍 |
| `references/perf-and-network.md` | 性能与网络诊断：瓶颈三层定位、多网卡路由陷阱、页缓存 vs 持久化口径 |
| `references/vdi-nas-perf-test.md` | VDI 性能压测与容量验证实测案例（fio/DiskSpd 口径 + SMB/静态路由调优 + 踩坑） |
| `references/vdi-nas-acceptance-and-diagnosis.md` | 换盘修复验收 / 登录风暴归因 / 轻量 SMB 并发压测方法（2026-11 增量） |
| `references/error-codes.md` | 错误码与排查套路 |
| `references/ssh-and-troubleshooting.md` | SSH 连接与故障处理 |
| `references/synoacltool-acl.md` | synoacltool ACL 实战：权限位映射、模板、四大怪癖、FSLogix 案例 |
| `references/synology-gpo.md` | 群晖域控 GPO 管理：无 ADWS 时的 LDAP + SYSVOL 直改方案 |
| `references/fslogix-odfc.md` | FSLogix ODFC 容器部署（群晖）：共享 ACL、注册表配置、验证 |
| `references/ldap-server-client.md` | LDAP 服务端账号写入 / 客户端对接排障：posix vs AD 属性矩阵、`ldap.secret` 失效、sssd 日志 |
| `references/quota.md` | 共享/用户配额：`synosharequota` 全语法、Web API 假成功、Btrfs 前提、回收延迟、多套 LDAP 落地 |
| `references/dsm-upgrade.md` | DSM 固件升级 + 套件批量升级：官方通道下载、`--start-force`、重启收尾、盘点三坑 |
| `references/bulk-file-rename.md` | 批量文件改名 / 归集 / 隔离：WAL 先行、跨子卷 EXDEV、干跑与冲突保护 |
| `references/drive-client-and-retention.md` | Drive 客户端落点、同步 vs 备份方向性、FileStation 取证、安全删除七件套 |
| `references/peach-deploy.md` | Peach（蜜桃）媒体库 Docker 部署：UID/GID 1000 覆盖、无 `latest` 标签、镜像源回退、路径三层概念、备份卸载 |
| `references/h265-transcode-pipeline.md` | h265 批量转码流水线：QSV Q26 选型实测、分工原则、三段校验、九个必踩的坑 |
| `scripts/syno_findhost.py` | Synology Assistant 同款发现协议客户端（findhostd，只读） |
| `scripts/discover_nas.py` | 局域网 NAS 发现（mDNS + SSDP + HTTP 指纹；端口探测默认关闭） |
| `scripts/nas_exec.py` | SSH 执行器，内置只读/改配置守卫 |
| `scripts/dsm_api.py` | DSM Web API 客户端 |
| `scripts/first_run.py` | 打印使用须知（免责声明 + 两个收集表入口） |
| `scripts/syno.py` | FileStation 上传/下载/列目录（多文件、管道、不覆盖开关、失败不中断汇总） |
| `scripts/nas_nfs.py` | 共享文件夹的 NFS 导出规则读写（默认只读；`set`/`revert` 需 `--yes`） |
| `scripts/nfs3_client.py` | 纯 Python NFSv3 客户端：挂载验证 + 顺序读写 / 随机读 / 延迟基准（不需要管理员） |
| `scripts/nas_nic_sample.py` | 在 NAS 上采样各网卡 RX/TX 速率，用于判定性能瓶颈在哪一侧（只读） |
| `scripts/quota_verify.py` | 配额一键验收：20 项、约 110 秒，含双层配额 / 越权拒绝 / 回收延迟（需参数） |
| `scripts/quota_verify_nas.sh` | NAS 侧配额验收辅助脚本（配合 `quota_verify.py` 使用） |
| `scripts/pack_skill.py` | 打包（full/delta）+ 凭据扫描，命中凭据 exit 4 |
| `scripts/peach_deploy.sh` | Peach 一键部署：前置检查 → 镜像源回退拉取 → `setpriv` 权限自检 → 起容器 → 取登录口令 |
| `scripts/peach_pull.sh` | 国内环境可续传拉镜像：连通性自检分流 → 源 × 轮次重试 → 以「镜像真的落地」判成功 |
| `scripts/h265_qsv_transcode.py` | 本机并行 h265 转码（QSV/CPU 自动），三级编码兜底 + 四重校验 + 原片暂存区 |
| `scripts/h265_queue.sh` | NAS 容器内队列脚本：flock 串行、fd 3 读列表、三段校验、原片搬暂存区 |
| `scripts/h265_ledger_check.py` | 以磁盘实况为准对账 CSV 台账（已转码 / 源文件缺失） |
| `scripts/check_ci.py` | 校验 `.github/workflows/*.yml` 可解析（需 PyYAML，未装则跳过） |
| `scripts/cos_upload.py` | COS 上传（ima 回传第二步） |
| `scripts/check_update.py` | 检查 GitHub 是否有新版本（Release / tag / commit 三级 fallback） |
| `VERSION` | 本地版本基线 |
| `.update_state.json` | 更新检查水位（last_version / last_commit） |

## 版本与同步节奏

> **改动只在本地做，推送统一在每晚 22:00 自动执行**（GitHub + 腾讯文档一起同步）。
> 日常改完只需 `git commit`，不要顺手 `git push`。

- **每天 22:00**：把当天本地 commit 推到 GitHub，同步腾讯文档《版本更新记录》，并汇报当天主要更新内容。
- **每周日 21:30**：只检查远端有没有本地没有的改动（例如他人 PR 被合并），**不推送**。
- **每月**：`pack_skill.py --mode full` 打整包，REPLACE 覆盖 ima 主条目；git 打 tag `vYYYY.MM`。
- **ima 周增量**：`pack_skill.py --mode delta` 打增量，回传 ima「公用nas操作技能」。

## 红线

- 包内禁止真实账号 / 密码 / sid / 云密钥，示例一律占位符（`<账号>` / `<密码>` / `$ENV`）。
- 打包前跑凭据扫描，命中即中止（exit 4），不要用 `--allow-secrets`。
- 临时 COS 凭证用完即删，`*cred*.json` 已被 `.gitignore` 排除。

## 脚本退出码约定

| 码 | 含义 |
|---|---|
| 0 | 成功（`check_update.py` 为「有更新」） |
| 1 | 通用错误（部分文件失败、上传失败等） |
| 2 | 用法错误 / 守卫拦截（`nas_exec.py` 改配置未加 `--yes`） |
| 3 | 无变更（`pack_skill.py --mode delta` 无新增；`check_update.py` 无更新） |
| 4 | 安全类（`pack_skill.py` 脱敏扫描命中；`check_update.py` 查询失败） |

查当前版本：`python3 scripts/nas_exec.py --version`（`dsm_api.py` / `syno.py` 同样支持）。
