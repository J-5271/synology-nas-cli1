---
name: synology-nas-cli
description: "通过 SSH（root/官方 CLI）或 DSM Web API 管理群晖 Synology NAS（DSM）：查状态、管用户与共享、传文件、局域网发现、NFS、性能诊断、首次装机 UI 初始化、synopkg 套件安装、DSM 升级、批量整理、硬盘兼容性、媒体与转码、LDAP 账号写入与配额验收。默认只读，改配置需显式确认。当用户提到群晖 / Synology / NAS / DSM / NFS / LDAP / 配额 / 装系统 / 装套件 / synopkg install / 服务器名 / 管理员账号 / synouser / synoshare / dsm_api 时使用。"
version: 1.10.0
display_name: "群晖 NAS 管理助手"
display_name_en: "Synology NAS CLI Manager"
description_zh: "群晖 Synology NAS（DSM）实操技能包：SSH root、官方 CLI、DSM Web API、FileStation、AD 域控、浏览器自动化、首次装机 UI 初始化（服务器名/管理员账号密码）、synopkg 套件安装；覆盖巡检、NFS、性能诊断、系统升级、批量文件整理、硬盘兼容性、Peach 与 h265 转码、LDAP 服务端账号写入与客户端排障、共享与用户配额验收。只读优先，改配置/破坏性操作需显式确认。"
description_en: "Practical skill pack for Synology NAS (DSM): SSH root, official CLI, DSM Web API, FileStation, AD, browser automation, first-boot UI setup (server name/admin credentials) and synopkg package install — status checks, NFS, performance diagnostics, DSM/package upgrades, bulk file ops, drive compatibility, media and h265 transcoding, LDAP account write and client troubleshooting, share/user quota verification. Read-only by default; mutating ops need explicit confirmation."
agent_created: true
---

## 通过 SSH 操作 Synology NAS（DSM）

本技能用于直接管理 Synology NAS。素材来源：ima「synology开发相关」知识库中的官方
*CLI Administrator Guide for Synology NAS*，以及 Synology 官方知识中心的
SSH root 登录、SSH RSA 密钥登录两篇文章。

> **新用户先看 `README.md`**：那里有「简要概述 + 快速上手」（安装、三条通路的最小可用命令、
> 场景速查、常见报错处置）。本文件是完整参考，篇幅较长。

### 📢 安装须知（仅安装时由 first_run.py 弹出一次）

> **仅安装时弹出一次**：本须知在**安装技能后**由 `python3 scripts/first_run.py` 打印一次，
> 记录存档即可；**不要**在每次触发本技能时重复输出（避免打扰）。
> 脚本不会连设备、无副作用，额外多打一行当前版本号。

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 Synology NAS 管理技能包 · 使用须知
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

【免责声明】
本技能包为个人收集整理的学习与运维笔记，素材来自 Synology 官方文档、
官方知识库及个人设备实测，仅供个人学习与技术交流使用。
· 禁止商用开发：不得用于商业开发、商业交付、付费服务或二次分发获利。
· 无担保：机型 / DSM 版本差异大，不保证适用于你的设备。
· 风险自负：因参考或使用本包造成的任何数据丢失、设备损坏或服务中断，
  整理者不承担任何责任。执行写操作前请先备份。

【反馈与求助 · 两个收集表】
1) 使用报告 / 更新收集（实测记录、命令输出、改进建议）
   https://docs.qq.com/form/page/DQ2RsRGRjc3JnRHFi
2) 未解决问题 / 售前方案咨询（卡住了、要方案、要报价思路）
   https://docs.qq.com/form/page/DQ1dTRXdjTUZ6SFR4

【版本与更新】
1) GitHub 更新地址（能访问优先）
   https://github.com/J-5271/synology-nas-cli1/releases
2) 腾讯文档版本记录（访问不了 GitHub 走这里）
   https://docs.qq.com/aio/DQ05IdUxxR3ZtUndG
   检查更新：python3 scripts/check_update.py

提交前请先脱敏：不要填真实 IP、序列号、账号、密码、sid。
本包不做任何自动遥测，无出站上报。
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### ⚠️ 安全红线（优先级最高）

root/SSH 权限可以直接毁掉数据。执行前必须遵守：

- 默认不改设备配置 —— 只读优先。
除非用户明确点名要改，NAS 自身的持久配置一律不动。包括但不限于：
写 ~/.ssh/authorized_keys、改 /usr/syno/etc/ 下的配置、synonet 改 IP/网关/DNS、
synoservice --enable/--disable/--restart 改服务状态、synouser/synogroup/synoshare
增删改、synouser --setpw 改密码。
拿不准就当「要改配置」，先问再做。查状态、列表、--help 这类只读操作不受限。
> 配套：脚本里有 MUTATING 守卫，命中会拦下来要求 --yes。
> --install-key 也在其列（它会改写 NAS 上的 authorized_keys）。
- 不要主动做端口扫描 / 暴露面审计。用户没要求，就别扫端口清单、别点评哪些端口危险、
别建议关端口换 HTTPS。连不上时只围绕当前任务需要的那个端口排查即可。
- 破坏性操作必须二次确认 —— 任何 rm、--del、格式化、重启、关停服务、
改网络（改 IP 可能直接失联）、改磁盘/存储的操作，都要先向用户明确说明将要执行的命令、
影响范围，并拿到明确确认。只读命令（--list / df / cat /etc/VERSION / 查看状态）无需确认。
- 禁止批量 rm。不要写 rm -rf /*、rm -rf /volume* 这类东西。
- 改网络前先想退路：synonet --set_gateway / --set_dns / --manual 会把 NAS 踢下线，
确认有物理访问或 KVM/IPMI 再动。
- 用完关 SSH。临时开启的 SSH 服务在任务完成后询问用户是否关闭。
- 官方明确警告：仅在必要时启用 SSH，并避免对系统配置进行更改。

### 连接流程（二选一）

#### A. 密码方式（临时使用，来自官方 KB）

- 在 DSM 开启 SSH：控制面板 > 终端机和 SNMP > 终端机 > 勾选「启用 SSH 服务」，记下端口。
> 官方建议把默认 22 换成其他端口。SRM 路由器的路径是「控制面板 > 服务 > 系统服务 > 终端机」。
- 登录（只有 administrators 群组的用户能登 SSH，DSM 5.2 及更早是 root）：
```
ssh <管理员账号>@<NAS_IP> -p <SSH端口>
# 例：ssh myadmin@<NAS_IP> -p 22
```
- 提权到 root —— 输入该管理员账号的密码，不是别的密码：
```
sudo -i
```
DSM 6.0/SRM 1.3 及以上必须走 sudo -i，不能直接 ssh root。

#### B. RSA 密钥方式（推荐，自动化必备；DSM 6.2.4+）

官方流程要点（细节见 references/ssh-and-troubleshooting.md）：

- 用 administrators 群组账号登录 DSM → 控制面板 > 终端机和 SNMP > 终端机 → 勾选启用 SSH。
- 若要以管理员身份用密钥登录：控制面板 > 用户和群组（DSM 7.0+）/ 用户（DSM 6.2.4）
> 高级 > 用户主目录 → 勾选「启用用户主目录服务」；并确保 homes 共享文件夹保持默认权限
（不要给非管理员读写权）。
- 本地生成密钥 `ssh-keygen -t rsa -b 4096`，把 id_rsa.pub 的内容追加进 NAS 上
对应账户 ~/.ssh/authorized_keys（root 则是 /root/.ssh/authorized_keys）。
- 本机建议配 ~/.ssh/config：
```
Host nas
HostName <NAS_IP>
User myadmin
Port 2222
IdentityFile ~/.ssh/nas_rsa
IdentitiesOnly yes
```
之后 `ssh nas` 即可；仍需 sudo -i 提权（除非直接 root 登录）。

### 执行方式

先判断走哪条路：

| 通路 | 依赖 | 适用 | 参考 |
|---|---|---|---|
| 局域网发现（**先做这个**） | 与 NAS 同广播域 | 还不知道 IP / DSM 端口时，先把设备找出来 | references/lan-discovery.md |
| DSM Web API（优先） | DSM 的 HTTP/HTTPS 端口 + 账号密码 | 查状态、列用户/共享文件夹、改 SSH 开关等大多数运维操作；不需要 SSH 处于开启状态 | references/dsm-web-api.md |
| AD 域控管理 | LDAPS(636) + 域管凭据；SYSVOL 文件走 SSH exec 通道 | Directory Server（Samba AD DC）的用户/组/密码策略/GPO 管理 | references/synology-gpo.md |
| LDAP 目录服务（Server / Client 两种角色） | 服务端 389/636 + bind 凭据；客户端看 `/etc/sssd/sssd.conf` 与 `/usr/syno/etc/private/ldap.secret` | 往群晖 LDAP Server 写账号（OA 对接）、判断该走 posix 还是 AD 属性、DSM 加入 LDAP 后域用户解析不出的排障 | references/ldap-server-client.md |
| SSH + root | 22 或自定义 SSH 端口，且 DSM 里已启用 SSH | 需要真 shell：改系统文件、跑脚本、排查底层 | 本文档下方 + references/ssh-and-troubleshooting.md |
| 浏览器自动化（兜底） | 能访问 DSM 网页 + `agent-browser` | Web API 干不了的：装 DSM、装套件、建共享文件夹、绕过磁盘兼容检查（见下方「第三方硬盘兼容性」专项） | references/browser-automation.md |

判断不了就用 `scripts/dsm_api.py info` 试 Web API —— 它最省事，也能顺带看出
SSH 是否已启用（SYNO.Core.Terminal）。
连不上（不知道 IP / 端口被改过）就先走局域网发现。

#### 局域网发现通路

```bash
python3 scripts/syno_findhost.py              # findhostd：能拿型号/序列号/DSM build/自定义端口
python3 scripts/syno_findhost.py --json       # 程序消费
python3 scripts/discover_nas.py               # mDNS + SSDP + HTTP 指纹（默认不扫端口）
python3 scripts/discover_nas.py --portscan    # 额外做 TCP 端口探测（主动扫描，需用户明确要求）
```

两条**互补，都要跑**：实测一台把 DSM 端口改成 888/889 的设备端口扫描完全漏掉、
findhostd 一次命中；反过来一台没装 DSM 的裸机只回应 SSDP、findhostd 不理它。

⚠️ 安全红线照旧：**不要主动做端口扫描**。`discover_nas.py` 的端口探测默认关闭，
只有用户明确要求清点暴露面时才加 `--portscan`。

⚠️ findhostd 的头号坑：脚本必须把套接字 **bind 在 UDP 9999** 再发查询，
绑临时端口 100% 收不到回应（包括单播到已知 IP）。本机开着 Synology Assistant 时
9999 被它占住，先退出。细节见 references/lan-discovery.md。

发现结果含真实 IP / MAC / 序列号，**贴进技能包或提交前必须换成占位符**。

#### 浏览器自动化通路（GUI 才能干的事）

**装 DSM** 仍只能浏览器点。**建共享文件夹** 在部分机型 Web API 返回 403（`Share.create`），
此时再走浏览器。**装套件** 已找到 Web API 离线路线，不必开浏览器——
NAS 在线装因连不上 Synology CDN 会失败（error 400），改用本地 `.spk` → FileStation 上传 →
`SYNO.Core.Package.Installation` 安装即可，脚本 `scripts/install_packages.py` 已封装
（详见 references/package-install.md）。

**本机实测口径**：首次装系统走 UI（Web Assistant / Synology Assistant）；**服务器名、
管理员账号、密码都在装完后的 UI 初始化页设置**，不要猜 CLI 入口。系统装好、SSH/root
可用后，套件安装优先用 CLI：`sudo synopkg install /path/to/<pkg>.spk`；不能 SSH 时才走
上面的 Web API 离线路线。套件安装会重启 web service，SSH 短暂断连属正常。

核心姿势是在**已登录页面上下文里**执行 `SYNO.API.Request`（不用自己管 sid / token）：

```bash
agent-browser eval "new Promise(function(res){
  SYNO.API.Request({api:'SYNO.Core.System', method:'info', version:1,
    callback:function(s, r){ res(JSON.stringify({ok:s, model:r && r.model})) }});
})"
```

⚠️ `callback` **第一个参数是布尔 success，数据在第二参**——写成 `function(r){r.data}`
只会拿到 `true` / `{}`。更多坑与存储/快照 API 契约见 references/browser-automation.md。

⚠️ 浏览器里的 DSM 会话等同完整凭据，**收尾必须 `agent-browser close`**。
也不要把 sid / SynoToken 落盘成临时文件——页面 eval 已经带登录态，根本不需要。

#### Web API 通路

```bash
export DSM_HOST="http://<nas>:<端口>" DSM_ACCOUNT=<账号> DSM_PASSWORD='<密码>'
python3 scripts/dsm_api.py info                          # 系统 + SSH 状态 + 共享文件夹
python3 scripts/dsm_api.py call SYNO.Core.User list 1 type=local
```

已实测的两个坑（详见 references/dsm-web-api.md）：

- SYNO.API.Auth 注册信息报 maxVersion=7，但 v7 登录会返回 103，要用 v6。
脚本已做 v7→v6→v3 回退。
- DSM 错误 102 = API 名不存在，不是权限不足。
（如 SYNO.Core.CurrentUser 根本没注册，别误判成没权限。）

#### 文件传输通路（上传 / 下载 / 列目录）

用 `scripts/syno.py`（纯标准库，凭据走 `SYNO_HOST` / `SYNO_USER` / `SYNO_PASS`）：

```bash
export SYNO_HOST="http://<nas>:5000" SYNO_USER=<账号> SYNO_PASS='<密码>'
python3 scripts/syno.py --list /volume1/video               # 列目录（只读）
python3 scripts/syno.py a.mp4 b.mp4 --remote /volume1/video  # 多文件上传
ls *.m4a | python3 scripts/syno.py --remote /volume1/audio   # 管道上传
python3 scripts/syno.py --download /volume1/video/a.mp4 --output-dir .  # 下载
python3 scripts/syno.py a.mp4 --no-overwrite --remote /x/y   # 不覆盖已存在文件
```

只做文件传输（SYNO.FileStation.Upload / Download / List），不含任何改配置、删文件能力。
实测坑：`SYNO.FileStation.List` 的 `folder_path=/` 根路径会返回 401，要用具体共享文件夹路径
（如 `/volume1` 或 `/home`）；`_sid` 走 URL 查询参数或 POST body 均可，但 List 用 GET 更稳。

#### 套件离线安装 + 日志归档（Web API 路线，写操作）

`scripts/install_packages.py`（纯标准库，复用 `dsm_api.py` 的 DSM 传输层）。
把「装套件 / 建共享文件夹 / 建子目录 / 配日志归档」这套 Web API 调用封装好了，
并踩平了三个坑：本地 NAS 必须绕过本机代理（自动加 `NO_PROXY`）、FileStation 用共享根路径
（不是 `/volume1/...`）、日志归档 `set` 的布尔字段必须传 `true/false` 且用 POST。

```bash
export DSM_HOST="http://<nas>:<端口>" DSM_ACCOUNT=<账号> DSM_PASSWORD='<密码>'

python3 scripts/install_packages.py status            # 只读复核：共享文件夹/套件/归档设置
python3 scripts/install_packages.py setup \
  --name nas管理 --subs log 分析报告 \
  --files /tmp/LogCenter.spk /tmp/StorageAnalyzer.spk \
  --clean --yes                                       # 一条龙：建共享→子目录→安装→归档→删安装包
```

- 所有写操作**必须 `--yes` 才执行**（只读优先红线）。
- `.spk` 需先在能上网的机器下载好再传；NAS 在线装会因连不上 CDN 失败（error 400）。
- 套件安装是异步的，`setup` 返回后稍用 `status` 确认 `status=running`。
- **局限**：存储空间分析器的「每周报表」没有 Web API（全量 API 注册表里无 StorageAnalyzer 条目），
  只能进套件 UI 手动建计划；共享文件夹建在部分机型仍可能 403，回退浏览器路线。
- 完整坑位与字段契约见 `references/package-install.md`。

#### 系统升级与套件批量升级（写操作，需二次确认）

**DSM 固件升级**与**批量套件升级**是两条独立能力，细节见
`references/dsm-upgrade.md`（2026-10-24 实测：DSM 7.2.1-69057 U13 → 7.4.1-90080 U1，
跨大版本全量安装，405 MB 官方包）。

四条最值钱的结论，先记住：

1. **升级包直链在官网前端不暴露** —— 自己拼的 URL 全是 404。唯一可靠入口是让 DSM 自己下：
   `SYNO.Core.Upgrade.Server.Download.start`（**空参数**，传多余参数报 error 101），
   落到 `/volume1/@autoupdate/`。
2. **别用 `synoupgrade --patch`，用 `--start-force`。** `--patch` 走 local_upload 分支，
   随后 `SYNO.Core.Upgrade.start` 报 **5209「patch is not ready」**，
   **还会连带删掉整个 `@autoupdate` 目录**（已下载的包一起没）。
   正确路径：重新 `Download.start` 下载 → `synoupgrade --start-force`
   （4 个 stage 全 success）→ `SYNO.Core.System` `method=reboot`。
3. **DSM 7.4 已移除 `synosystemctl` 二进制** —— `synosystemctl reboot` 报
   `No such file or directory`（看着像没权限，其实是文件没了）。用 Web API reboot。
   重启判据要用「**先断后通**」：DSM 的 5000 端口在重启流程里仍会连上好几分钟。
4. **升级后 Docker 容器不会自动拉起** —— `unless-stopped` 不覆盖「daemon 整体重启」场景，
   实测几个容器全停在 Exited，要逐个 `docker start`。
   另：`docker` 不在 PATH，用 `/var/packages/ContainerManager/target/usr/bin/docker`。

**套件批量盘点**的三个坑：

- `synopkg checkupdateall` / `checkupdate` 在本机**返回空，不可用**；
- `synopkg show` 的 `qupgrade` 字段**对同版本包也返回 true**（实测 54 个「可升级」全是假的），
  必须自己比版本号；
- 包 id 用 `ls /var/packages`（`synopkg list | cut -d: -f1` 拿到的是「名字-版本」）。

另：DSM 跨大版本升级时会**自动**把一批套件升到新版本兼容版
（如 HyperBackup→4.2.2、SynologyDrive→4.0.3、SnapshotReplication→7.5.1），
升级后要重新做一遍盘点，别以为是自己装的。

#### 批量文件整理（改名 / 归集 / 隔离，破坏性操作）

要把散落在几十个目录的数万文件按规则重命名归集时，看
`references/bulk-file-rename.md`。四条最值钱的结论：

1. **WAL 先行** —— 破坏性批量改名，日志必须**先于文件落盘**且 `fsync`。
   实测反面教材：17124 条全部改完，最后统一写 CSV 时崩溃，**明细全丢**，
   而 btrfs 没开快照 → 原名不可恢复。崩了能补救的只有三条路：
   隔离区路径反推 / 归集 manifest 反查 / 现状清单重算（兜底）。
2. **跨 btrfs 子卷 rename 必报 EXDEV** —— 同一物理卷上不同「共享文件夹」是不同子卷
   （`stat` 的 `st_dev` 不同即跨卷），rename 要用 **copy + unlink**；
   `shutil.move` 会**静默降级**成复制，不报错但极慢。
3. **SMB 客户端改名会 Permission denied，NAS 端 root 可以** —— 普通用户对源文件
   无删除权（实测 151 成功 / 198 失败）→ 改走 NAS 端 root `mv` 后 198 个全成。
   附 NAS 后台进程活不过 SSH 会话的两种可靠写法。
4. **干跑必做** —— 规则写完先 dry-run 逐条看。实测靠干跑抓到三个规则回退
   （正则尾部断言误伤编号、标签表误收编号前缀、日期被分隔符拆开）。
   另：分集符里不要放 `~`（会毁掉片名），括号内纯序号要保留在尾部。
   隔离区统计别 skip `@eaDir`（实测 715 vs 实际 17974）。

#### AD 域控管理通路（Directory Server，Samba AD DC）

NAS 装了 Directory Server 套件作域控时走这条。**核心限制：群晖域控不运行
ADWS**，GPMC / PowerShell GPO 模块 / Get-ADDomain 全部不可用
（见 references/synology-gpo.md 第一节），只能直接操作 LDAP + SYSVOL。

```bash
export LDAP_HOST="<NAS-IP>" LDAP_USER='Administrator@<域>' LDAP_PASS='<密码>'
# LDAP 简单绑定必须走 LDAPS(636) 或 StartTLS；明文 389 即使密码正确
# 也报 strongerAuthRequired（域密码策略默认最长 42 天，过期返回 532）
```

- 域账号/组/密码策略：`samba-tool`（实测在 `/usr/local/bin/samba-tool`，
  不在套件目录）。只读速查：`user list` / `user getgroups` /
  `domain passwordsettings show` / `testparm`。
- GPO 管理：LDAP add groupPolicyContainer（+ CN=Machine / CN=User 两个
  子容器，容易漏）+ gPLink 链接 + SYSVOL 落 GPT.INI / MACHINE/Registry.pol。
  registry.pol 是二进制格式（UTF-16 分隔符、data 后无分号），完整清单与
  踩坑见 references/synology-gpo.md。
- SYSVOL 路径：`/volume1/@appdata/DirectoryServerForWindowsDomain/private/sysvol/<域>/`。
- **SFTP 写不了 @appdata 路径**（报 No such file）；文件传输走 SSH exec
  通道 + base64 分块（nas_exec.py 的 stdin 模式即可承载）。
- 典型落地场景：FSLogix ODFC 容器（Outlook OST / Teams 重定向到 NAS），
  含共享 ACL、10 个注册表值、验证方法 → references/fslogix-odfc.md；
  目录 ACL 细粒度控制（synoacltool 权限位 / 四大怪癖）→
  references/synoacltool-acl.md。

#### SSH 通路

用 `scripts/nas_exec.py`。它把下面三件事一次做完：SSH 登录 → sudo -i 提权 → 执行命令。

```bash
pip install paramiko          # 一次性；密码登录必须装它，见下方说明
export NAS_HOST=<NAS的IP> NAS_USER=<管理员账号> NAS_PASS='<密码>' NAS_PORT=22

scripts/nas_exec.py --health                     # 只读探针，先跑这个
scripts/nas_exec.py "cat /etc/VERSION; df -h"    # 任意只读命令
scripts/nas_exec.py --dry-run "<危险命令>"        # 只打印将要执行什么（不连设备、不过守卫）
scripts/nas_exec.py "<改配置命令>"                # 守卫：不加 --yes 直接返回 2，拒绝执行
scripts/nas_exec.py - <<'EOS'                    # 多行脚本：从 stdin 读，最保真
for t in synouser synoshare synonet; do
  [ -x "/usr/syno/sbin/$t" ] && echo "OK $t"
done
EOS
scripts/nas_exec.py --install-key --yes          # 装公钥（改设备配置，必须 --yes）
```

⚠️ 密码登录一定要装 paramiko。SSH 有两层独立的认证，别混为一谈：
① SSH 登录（密钥或账号密码）② sudo -i（同一份密码走 pty 喂给 sudo）。
OpenSSH 客户端是从 /dev/tty 读密码的，不吃 stdin——所以 `echo pw | ssh ...`
会卡在 `user@host's password:` 那儿不动。paramiko 在进程内喂密码，是唯一干净的做法。
没装 paramiko 时脚本会退回调用 ssh 二进制，那种模式只支持密钥登录。

⚠️ 别用 `sudo -i bash -c '<命令>'` 传复杂命令。实测 DSM 7.3 上 sudo 会对 payload
多套一层 shell 解析：换行被吞（echo AAA + echo BBB 变成 echo AAAecho BBB），
`$变量` 在执行前就被展开成空。脚本内部改用 base64 中转规避了这个坑（见源码注释）。
副作用是尽量用 stdin（-）传多行脚本，比塞进引号里可靠；
若用双引号包外层参数，里面的 $var 会被本地 shell 提前展开掉。

先 discover 再执行——DSM 各版本命令差异大，不要凭记忆下命令：

```bash
scripts/nas_exec.py "ls /usr/syno/sbin/ | grep -i syno"   # 本机有哪些 CLI 工具
scripts/nas_exec.py "/usr/syno/sbin/synouser --help"       # 该版本真实语法
```

内网 vs 外网：SSH 通常只在内网可达。公网域名上能连到 DSM 网页，
不代表 SSH 端口也转发了——先 `nc -zv <host> <port>` 或直接跑脚本确认。
连不上时先分清是 Connection refused（端口没转发）还是 No route to host / 超时。

### 生态项目索引与能力边界（被别人问「能不能整合成一个专家」时看这里）

社区里还有一大批群晖相关项目（Xpenology 引导器、NVMe 建池解锁、Docker 模板、SPK 编译框架…）。
**本包不打包它们，只做索引与风险分级**：完整清单、实时星标/许可证核对、四层架构建议见
**`references/ecosystem-boundaries.md`**。三条要点：

1. **划出去的四类**：引导器（`RROrg/rr`、`AuxXxilium/arc`）、NVMe 建池（`Synology_M2_volume`）、
   SPK 编译（`spksrc`）、Docker 模板合集。理由：改引导介质/分区表，失败即开不了机或丢池，
   且与「管理已装好的 NAS」这个定位正交。
2. **社区数字不要信二手。** 二手聚合站的星标与许可证会滞后甚至标错——实测 `RROrg/rr` 8,764 星
   是 `arc`（3,571）的 2.4 倍；`synology-nas-bootstrapper` 只有 **18 星**却被一些清单列成「高星」；
   `spksrc` 与 `bootstrapper` 的许可证都是 `NOASSERTION`，**不能当依赖用**。写进方案的数一律自己抓。
3. **专家形态是编排层，不是大杂烩。** 门槛是「核心能力已在 10–20 个高频场景稳定 + 有推荐库与
   风险分级 + 能区分只回答/可执行」。缺一条就先别做。

### 专项参考：NFS / 性能诊断 / 系统升级 / 批量文件整理 / Drive

几条**独立于上面几条通路**的专项能力，各自有完整参考文档（部分带脚本）：

| 主题 | 参考 | 脚本 | 什么时候看 |
|---|---|---|---|
| **NFS 导出与挂载** | `references/nfs-service.md` | `scripts/nas_nfs.py`、`scripts/nfs3_client.py` | 要查/改共享的 NFS 导出、验证 NFS 能不能挂、排查 NFS 状态码、算 NFS 与 SMB 的取舍 |
| **性能与网络诊断** | `references/perf-and-network.md` | `scripts/nas_nic_sample.py`、`scripts/nfs3_client.py` | 说「NAS 慢」，要判断瓶颈在客户端 / 链路 / 还是后端存储 |
| **DSM 固件升级与套件批量升级** | `references/dsm-upgrade.md` | 复用 `scripts/nas_exec.py` / `scripts/dsm_api.py` | 要把 DSM 升到新版本、要批量升级套件、升级后容器起不来 |
| **批量文件整理（改名 / 归集 / 隔离）** | `references/bulk-file-rename.md` | 复用 `scripts/nas_exec.py` | 数万文件按规则改名归集、跨子卷搬运、清理无效文件 |
| **Drive 客户端运维与上传后删本地** | `references/drive-client-and-retention.md` | 无（纯运维参考，取证走 `scripts/dsm_api.py`） | 用 Drive 传完要删本地、要判断任务方向性、删任务前评估风险 |
| **换盘修复验收 / 登录风暴归因 / 并发压测** | `references/vdi-nas-acceptance-and-diagnosis.md` | 无（方法论，压测脚本按需自建） | 换盘后怎么验收、服务端 CPU 低但延迟高怎么归因、怎么造多条真实 SMB 会话 |
| **配额（共享/用户）** | `references/quota.md` | `scripts/quota_verify.py`、`scripts/quota_verify_nas.sh` | 设共享/用户配额、验收「写满会不会卡住」、多套 LDAP 下给 Linux 分配额度 |

**配额三条先记住**（细节见 `references/quota.md`）：

1. **配额只能用 CLI 设**：`/usr/syno/sbin/synosharequota set|set-user`（MB）。Web API 走不通——`SYNO.Core.Share set` 报 **403**；`SYNO.Core.Quota set` 返回 `success:true` 却**不落库**，`get` 依旧空数组。设完必须 `get` 复核。
2. **前提是 Btrfs**：`/etc/synoinfo.conf` 里 `support_share_quota` / `support_share_user_quota` 必须为 `yes`；ext4 上整条功能不存在。
3. **回收有 0–3 秒延迟**：删完立刻写会假性满盘（实测删 768MB 后写 3 字节仍报满盘），应用侧必须对 `ENOSPC` 重试；`#recycle` 还占同一配额。

三条最值钱的结论，先记住：

1. **`/etc/exports` 里没有某个共享 ≠ NFS 没开。** 权威判据是
   `SYNO.Core.FileServ.NFS.SharePrivilege load share_name=<共享>` 返回的 `rule` 是不是空数组。
   改规则只有 `load` / `save`，参数名是 **`rule`**（不是 rules），且**是整体覆盖**。
2. **判瓶颈必须同时在 NAS 上采样 `/proc/net/dev`**（`nas_nic_sample.py`）。
   只看客户端报的数字会把「客户端消费不动」误判成「NAS 慢」——
   实测客户端 1044 MiB/s 的那次，NAS 实际发出了 1160 MiB/s。
3. **多网卡 NAS 上，读可能被 NAS 的默认路由压回千兆口。**
   症状是「写正常、读被压在 ~110 MiB/s 且延迟恒定、方差极小」。
   用 `ip route get <客户端IP>` 一眼定性，必要时往 `static-table` 加一条路由
   （**临时生效、重启即丢，且属改配置，必须先与用户确认**）。

> ⚠️ **写性能一定要标口径。** SMB 写是「服务端页缓存收下就回执」，
> NFS 写默认 `FILE_SYNC` 是「落盘才回执」，同一块盘上能差一倍以上，
> 直接比大小是错的。NAS 本机 `dd` 三种写法（`oflag=direct` / `direct,dsync` / `conv=fsync`）
> 能一眼看出页缓存与持久化的差距，详见 `references/perf-and-network.md` 第三节。

### 专项参考：第三方硬盘兼容性（「硬盘未验证」）

2025 系列（DS925+ / DS1825+ 等）装完 DSM 常直接提示「硬盘不兼容」。完整机制、参数、
源码级坑位与只读核对命令见 **`references/drive-compatibility.md`**。
三条最值钱的结论：

1. **「关掉检查」和「把盘写进库」是两件事。** `support_disk_compatibility=no` 只是让 DSM
   不再检查，盘仍是未验证状态（NVMe 建卷依旧受限）；`syno_hdd_db.sh` 改
   `/var/lib/disk-compatibility/*_host.db`、标成 `compatibility: support` 才是让 DSM「认」。
   25 系列新机首次装机要**先用前者打通安装、再用后者补库**，顺序不能反。
2. **脚本的 `-f` 是双向开关**（`syno_hdd_db.sh` 第 2216–2240 行）：带 `-f` 写 `no`，
   **不带 `-f` 会主动把检查写回 `yes`**。所以「首次 `-fr`、开机任务 `-nr`」等于重新开启检查
   （盘已入库时无害）；反之开机任务长期带 `-f` 就是永久放弃数据去重与群晖盘固件升级。
3. **属改配置，且 DSM 升级会重置。** 改的是兼容库与 `synoinfo.conf`，必须开机任务兜底
   （root + 开机触发 + `-n` 防止 DSM 覆盖）。客户环境要明示这是**非官方支持路径**。

### 专项参考：媒体服务与转码

NAS 上跑「看片」和「压片」两条链路，各有完整参考 + 可执行脚本。两条链路**互不相干**：
Peach 的硬件转码是给**播放**用的实时 H.264/VAAPI，本节的 h265 流水线是**批量离线**重编码，
不要把两者的编码参数混用。

| 主题 | 参考 | 脚本 | 什么时候看 |
|---|---|---|---|
| **Peach（蜜桃）媒体库部署** | `references/peach-deploy.md` | `scripts/peach_deploy.sh`、`scripts/peach_pull.sh` | 要在 NAS 上部署/升级/排错 Peach 容器，或要把它指向已有的媒体目录 |
| **h265 批量转码流水线** | `references/h265-transcode-pipeline.md` | `scripts/h265_qsv_transcode.py`、`scripts/h265_queue.sh`、`scripts/h265_ledger_check.py` | 要压片、要估算压缩比、要修「转完没变小 / 原片没删掉 / 台账对不上」 |

五条最值钱的结论：

1. **QSV 的 `-global_quality` ≠ x265 的 CRF，必须实测对齐。** 同一段 1080p 片源实测：
   `libx265 -crf 26` = 2481 kb/s / SSIM 0.9709 / **3.97 fps**；
   `hevc_qsv -global_quality 26` = 2536 kb/s / SSIM 0.9684 / **81 fps**。
   Q 值再往下调一档（Q21）体积直接翻 2.2 倍，画质提升却看不出来。
2. **国内 NAS 拉 Docker Hub 基本必挂，根因通常不是「镜像不存在」而是 DNS 被投毒。**
   `nslookup hub.docker.com` 回 `31.13.x.x`（Meta 的段）就是被劫持；
   `registry-1.docker.io` 直连 443 超时。可用源实测：
   `docker.1ms.run`、`docker.xuanyuan.me`、`docker.m.daocloud.io`（daocloud 有仓库白名单，
   未收录的镜像会报 `not in allowlist`）。**注意 v2 接口的 401 是正常的鉴权挑战，
   不代表镜像不存在**——判断 tag 存不存在只能真拉一次。
3. **删除原片这一步最容易「看起来成功、其实没删」。** 在 SMB 网络盘上，
   被钩子重定向到回收站的删除会 **fail-closed 且不抛异常**；批量配额用完后还会静默跳过。
   可靠做法是同卷 `os.replace()` 搬进暂存目录，搬完立刻 `exists()` 复核。
4. **ffmpeg 默认读 stdin，会吞掉 `while read ... done < LIST` 的列表。**
   症状是「队列明明 441 条，每轮只跑 1 条」。列表必须走 fd 3（`done 3< LIST` + `read -r x <&3`），
   且每条 ffmpeg 都加 `-nostdin`。
5. **容器里跑媒体的服务，`--user` 之外还要 `--group-add 101`。**
   DSM 共享文件夹 ACL 基本只授权 `group:administrators`（GID 101），而容器**不继承**
   宿主机账号的属组，只带 `--user 1026:100` 时容器内 `ls /media` 一律 Permission denied——
   但健康检查照样 200，很容易误判成"部署成功"。DSM 又没有 `setpriv`，只能在容器起来后
   用 `docker exec -u 1026:100 <容器> ls /media` 实测。

### 官方 CLI 工具速查

命令都在 /usr/syno/sbin/ 下，只有 root（super-user）能跑。
完整语法、参数限制、示例见 references/cli-commands.md，执行前必读。

| 工具 | 用途 |
|---|---|
| synouser | 本地用户：增/删/改名/改密/改信息 |
| synogroup | 本地群组：增/删/改名/改成员 |
| synoshare | 共享文件夹：创建/删除/改名/改 ACL |
| synonet | 网络：DHCP/静态 IP/网关/DNS/MTU/主机名 |
| synoservice | 服务：启停/开关/列表（ssh、samba、ftp、nfs…）—— ⚠️ 实测 DSM 7.3-81180 上不存在，见下方 |
| synowin | 加入工作组 / ADS 域 |
| **synopkg** | 套件：`install /path/to/<pkg>.spk`（装完重启 web service）、`list` / `status <id>` / `start/stop`；包 id 用 `ls /var/packages` |
| **synosharequota** | **配额（唯一可靠通道）**：`get/set <share> [MB]`、`get-user/set-user <share> <user> [MB]`、`get-all/get-reserved` |
| **synoquota** | 卷级配额：`--get/--set <user> <vol> <size>`、`--initial/--off <vol>`、`--status`、`--vol_v2_rescan` |

⚠️ 配额实测：Web API 设不了（`SYNO.Core.Share set`=403、`SYNO.Core.Quota set`=假成功）；`/usr/syno/bin` 下还有 `user-quota-refresh`。详见 `references/quota.md`。

⚠️ 实测校正（DS918+ / DSM 7.3-81180）：官方指南列的 6 个工具里，
synoservice 在 /usr/syno/sbin/ 下已经没有了（synouser synogroup
synoshare synonet synowin 都还在）。
这台机器上服务管理走的是 systemd（`systemctl --version` → systemd 219）。
先 discover 再下命令，不要默认手册里的工具一定存在。

#### 高频示例（均出自官方指南）

```bash
# 改 admin 密码
/usr/syno/sbin/synouser --setpw admin '<新密码>'

# 建用户 alice，可访问 FTP(0x1) + File Station(0x2) = 3
/usr/syno/sbin/synouser --add alice 'P@ssw0rd' 'Alice' 0 alice@example.com 3

# 建共享文件夹 private（空 ACL，可见）
/usr/syno/sbin/synoshare --add private 'Comment' /volume1/private '' '' '' 1 0

# 给 alice 和 stuff 组加 private 的读写权
/usr/syno/sbin/synoshare --setuser private RW + alice,@stuff

# 静态 IP + 网关 + DNS（会断网，务必先确认）
/usr/syno/sbin/synonet --manual eth0 192.0.2.10 255.255.255.0
/usr/syno/sbin/synonet --set_gateway 192.0.2.1
/usr/syno/sbin/synonet --set_dns 203.0.113.53

# 服务管理
# DSM 7.3 实测：synoservice 已移除，改用 systemd
systemctl list-units --type=service --state=running | head
systemctl status <服务名>
# 官方 synoservice 语法（DSM 6 / 7 早期版本仍有用）
/usr/syno/sbin/synoservice --enable ssh     # 启用并立即启动
/usr/syno/sbin/synoservice --restart samba
/usr/syno/sbin/synoservice --list           # 全部服务
/usr/syno/sbin/synoservice --list running   # 仅运行中
```

### 新机开荒：部署顺序与选型要点

完整版（含每章要点、官方链接、DSM 6.2→7 入口对照）见 **references/dsm-deployment-guide.md**。
那份提炼自官方《Synology NAS 部署指南》(DSM 6.2, 99 页)，**只保留事实性/可操作知识并附官方链接**
——官方 PDF 法律声明禁止摘抄复制，不要在包里放原文段落。

顺序：帐户 → 下 Assistant/硬件指南（离线场景先下 `.pat`）→ 装硬件 → 通电等 5 min →
装 DSM（约 10 min，**中途别断电**）→ 网络（链路聚合/SHA/MTU）→ 存储池 → 存储空间 →
账号 → 共享文件夹 → 文件协议 → 日志归档 → 安全加固。

**本机实测**：系统安装用 Web Assistant UI；服务器名 / 管理员账号 / 密码在装完后的
UI 向导里填。SSH 打开后，套件安装可用 `synopkg install /volume1/<目录>/<pkg>.spk`
（写操作，需确认），细节见 `references/package-install.md` 第 5 节与
`references/dsm-upgrade.md` 8.5–8.7。

几条最容易踩的硬规则（先记住，细节查 reference）：

| 项 | 结论 |
|---|---|
| 管理员名 | **不要用 admin / administrator / root**；用自定义名后 DSM 会自动停用 admin 与 guest，装完去确认 |
| RAID 选型 | ≦5 盘 → RAID 5；≧6 盘 → RAID 6；≧6 盘且**长期无人值守** → RAID 6 + 1 块热备盘 |
| 文件系统 | 一律 **Btrfs**；只有"该空间仅存 Surveillance Station 录像"才用 Ext4。**快照要求 btrfs** |
| 存储池类型 | 只要单个存储空间 → 性能改善；要多个存储空间或 RAID Group → 灵活性提高 |
| 共享文件夹名 | 1–32 字符，不分大小写，禁用 `! " # $ % & ' ( ) * + , / : ; <= > ? @ [ ] \ ^ \` { } \| ~`；保留名 `home`/`homes`/`global`/`printers`/`satashare`/`usbshare`… |
| ACL 上限 | **每个文件夹 200 条**（用户+群组合计） |
| 加密共享文件夹 | 重启会卸载、**必须配密钥管理器"启动时装载"**；**密钥丢了数据就没了**；密钥不可含 `=` `,` `:` |
| 默认端口 | HTTP 5000 / HTTPS 5001 / SSH 22 —— 建议改；改后 5000/5001 扫不到，靠 findhostd 才能拿到新端口 |
| 链路聚合 vs HA | **必须先建链路聚合再组 HA 集群**，顺序反了要先拆集群 |
| MTU | 万兆网卡才调 9000，且**全网设备必须一致**，否则丢包 |
| DSM 更新 | 企业环境别勾自动更新（会自动重启），选「通知我并让我决定是否安装」 |
| 2 步验证 | 邮箱那栏填**授权码**不是邮箱密码 |

### VDI 性能压测与容量验证（实测案例参考）

把 NAS 拿去做**性能压测 / VDI 容量评估 / 读吞吐瓶颈排查**时，先看
**references/vdi-nas-perf-test.md**。它整合了一份真实实测：350 台 VDI 用户盘在
RS6426xs+（双万兆）上的承载验证，含：

- 测试通路定义（ESXi vmdk / SMB SSD / SMB HDD 三盘对照）与成果矩阵；
- 两项修复收益：双万兆**静态路由**（跨网段读 113→1125 MiB/s，约 10 倍）、SMB 低风险调优（multichannel + aio_read）；
- 验收判定口径与根因诊断套路（读瓶颈在 NAS 路由非 SMB/RAID/介质、写稳态瓶颈与网络无关）；
- 可直接复用的 fio / DiskSpd / `ip route` 命令片段与 DSM Web API 调优坑位。

> 仅作方法论与调优参考，机型/DSM 版本差异大，落地前请先在自己设备上 `--dry-run` / 小批量验证。

**换盘修复 / 登录风暴 / 多会话并发压测**见 **references/vdi-nas-acceptance-and-diagnosis.md**（归档 2026-11）：
换盘重建后四类验收证据、登录风暴六组实验归因（服务端 CPU 低时优先怀疑客户端 GIL）、
以及用独立 SMB 会话造 50 并发的正确方法——这三件是上面那篇 350 并发压测没有覆盖的新增量。

把 NAS 用作 **VDI 用户数据承载（FSLogix ODFC 容器 / Outlook OST 重定向）** 时，
另见 **references/fslogix-odfc.md**：共享 ACL、ODFC 注册表 10 值、群晖 ACL
四大怪癖与验证方法，与上面的性能测试互补。

### 细粒度权限：synoshare 做不到（2026-09-21 实测）

需求原型：「某账号能建文件夹/文件、能删自己建的文件，但删不掉文件夹」。

命令行侧的 ACL 操作（synoacltool 权限位映射、断开继承、条目排序陷阱、
域主体写法）见 **references/synoacltool-acl.md**（2026-10-12 实测，
含 FSLogix 共享完整案例）。

- **共享文件夹三档（NA/RO/RW）做不了。** synoshare --setuser 只有 NA/RO/RW 三档
  （见 references/cli-commands.md），没有「只给文件的删除位」这种粒度。
  细粒度需求必须走 DSM 的 Windows ACL：File Station / 控制面板 → 共享文件夹 →
  权限 → 自定义 ACL。控制台那三档开关同样做不到。
- **关键机理：ACL 里「删除」是两个独立权限位。**
  - 删除（Delete / D）—— 作用于文件，也作用于文件夹自身
  - 删除子文件夹及文件（Delete subfolders and files / DC）—— 作用于文件夹里的内容
- **两条规则凑出效果**（对目标文件夹先禁用继承、转显式权限）：
  1. 基础读写：应用于「此文件夹/子文件夹/子文件」，勾创建的写入位，
     **不勾删除、不勾删除子文件夹及文件**。简档用「写入(W)」而非「修改(M)」——M 自带删除。
  2. 仅文件的删除权：应用于**仅子文件**（不要勾子文件夹），写入只勾「删除」。
- **只能删自己建的**：把规则 2 的主体换成 **创建者所有者 / CREATOR OWNER**（Windows SID S-1-3-0）。
- **坑与边界**：
  - 别把该账号放进 administrators 组 —— 管理员的完全控制会绕过上述限制。
  - 一旦给了 DC，整棵子树都能删，方案直接失效。
  - 群晖系统共享文件夹 photo / satashare / sdshare / surveillance / usbshare **不支持 Windows ACL**。
  - 单文件/文件夹 ACL 条数上限 **200**。
  - 群晖「高级权限 → 禁止修改现有文件」只禁改不禁删，不满足此类需求；回收站只能兜底。
  - PowerShell 里 `(OI)(IO)` 不带 `(CI)` 会被折叠显示成父级条目，看着像串了，实际生效正确；
    DSM 权限编辑器能直接看到「文件/子文件夹」分开的勾选状态，更直观。
- **验证**：File Station → 属性 → 权限 → 高级选项 → **权限检查器（Permission Inspector）**，
  选用户看有效权限。（Windows 侧对应「安全 → 高级 → 有效访问」。）
- **Windows icacls 等价写法（在 Windows 文件服务器上本机实测通过，不是 DSM CLI）**：
  ```
  icacls "投标文件夹" /inheritance:d
  icacls "投标文件夹" /grant "投标管理员:(OI)(CI)(RX,W)"
  icacls "投标文件夹" /grant "投标管理员:(OI)(IO)(D)"
  ```
  第三条 `(OI)(IO)` 不带 `(CI)` → 只被文件继承、不被文件夹继承。
  ⚠️ DSM 上**没有**验证过等价的命令行写法，不要在 NAS 上臆造 chmod/synoacl 命令去实现它，
  走 GUI 权限编辑器。

### 脱敏规范（强制，优先级同安全红线）

回传 ima / 写进本技能包的任何内容，**不得包含真实凭据**：

- 禁写：真实账号名、密码、sid、SSH 私钥、云的 secret_id / secret_key / token。
- 一律用占位符：`<账号>` `<密码>` `<NAS_IP>` `<SSH端口>` `$DSM_PASSWORD` `$NAS_PASS`。
- 设备档案只记型号 / DSM 版本 / 平台 / 网络可达性这类**无凭据**的事实；
  IP 用网段写法（如 `<内网网段>/24`）。
- 凭据只走环境变量或交互输入，**不落盘、不写脚本、不写命令行历史、不进 git**。
- `pack_skill.py` 默认做凭据扫描，命中疑似真实值即中止打包（exit 4）；
  确认真安全才加 `--allow-secrets`（不推荐）。

### 免责声明（对外必读）

- 本技能包为**个人收集整理**的运维笔记：素材来自 Synology 官方文档、官方知识库及个人设备实测。
- **仅限个人学习与技术交流，禁止商用开发**（不得用于商业开发、商业交付、付费服务或二次分发获利）。
- 不同机型 / DSM 版本行为差异很大，内容**不保证适用**于你的设备，一切以设备上 `--help` 与官方知识库为准。
- 因参考或使用本包造成的任何数据丢失、设备损坏或服务中断，整理者**不承担任何责任**；
  执行写操作前先备份、先在测试环境验证。

### git 仓库：唯一真实来源

| 项 | 值 |
|---|---|
| 本地仓库 | 技能包所在目录（用户级/项目级 `.workbuddy/skills/` 或任意目录，目录名随意）（唯一真实来源，所有改动先 commit 到这里） |
| 公开分发仓库 | **https://github.com/J-5271/synology-nas-cli1** （公开；只读镜像，用于他人 clone / 下载 Release） |
| 默认分支 | `main` |
| 历史备份 | `~/.workbuddy/skills/synology-nas-cli-backup-20260928.bundle`（含全部 commit，`git clone <bundle>` 可还原） |

任何改动先 `git commit`，再谈 ima 回传。git 历史即版本记录，回滚用 `git revert` / `git checkout <sha> -- <file>`。
`.gitignore` 已排除 `build/`（打包产物）与 `*cred*.json`（临时 COS 凭证）。

#### 分发与版本策略（2026-09-28 定）

- **分发**：GitHub 公开仓库为主渠道。使用者 `git clone <repo>`，或下载 Release 里打好的
  `.tar.gz`（tag 对应稳定版）。不要让人追 `main` HEAD。
- **版本**：语义化版本 `vX.Y.Z`，打 tag 即代表一个可安装的版本；预发布用 `-rc.N`。
- **发布节奏**：日常改动照常 commit；**发布时机由人掌握**，两种触发方式：
  - 推标签 `git tag -a vX.Y.Z -m "..." && git push origin vX.Y.Z` → 自动打包发布（版本号取标签名）
  - 或 Actions → `CI` → **Run workflow** → 填 `vX.Y.Z`（手动审批发布）
  两条都会跑：tar.gz + SHA256 → Release。自动构建 + 人工决定何时发。
- **推送远端**：`git remote add origin https://github.com/J-5271/synology-nas-cli1.git`
  （或已挂过时）`git push -u origin main` 与 `git push --tags`。

> ⚠️ 公开仓库 = 任何人可见。推送前跑一遍自查：无真实 IP / 账号 / 密码 / sid / token，
> 见上方「脱敏规范」。`pack_skill.py` 的凭据扫描同样适用于推送前检查。

### 安全与隐私（对外声明，2026-09-28 定）

本技能包的立场是**用户主动回传，不做自动遥测**：

- 脚本本身**没有任何出站上报行为**：不收集主机名、内网 IP、用户名、文件路径、共享名。
- 所有与 NAS 的通信都由使用者自己发起（本机 → 自己的 NAS），凭据只走环境变量，不落盘、不写日志。
- 支持**完全离线使用**：不开任何外网功能也能跑完 SSH / DSM Web API 两条通路。
- 使用者改进内容、实测记录、问题反馈，通过下方回传入口**由人主动提交**；
  提交前请自行抹掉 IP、序列号、账号名等标识信息（规则同「脱敏规范」）。
- 依赖与供应链：CI 里的第三方 Actions 固定到 commit SHA，不用可变标签；
  版本发布产物附 SHA256 校验和。

### 更新与同步节奏：本地优先 + 每晚统一推送（2026-09-29 定）

> **铁律**：所有改动**先在本地 commit**，**不在当次对话里 push**。
> 推送统一交给每晚的自动化任务（GitHub + 腾讯文档一起同步）。
> 例外：只有用户明确说「现在推 / 立刻同步」时才手动 push。

> **当前工作副本按纯本地仓库运行（2026-10 起）**：`git commit` / `git tag` 只落本地，
> **不 push、不 pull**。上表 ③ 推 / ④ 宣 两步在维护者恢复远端同步前默认不执行。
> 需要同步时由维护者显式说明（本机走 MITM 代理时 GitHub push 会被拦 502，需先切网络）。

| 阶段 | 做什么 | 什么时候 |
|---|---|---|
| ① 改 | 编辑 SKILL.md / 脚本 / references | 随时 |
| ② 存 | `git add -A && git commit -m "..."`（**到此为止，不要 push**） | 改完立即 |
| ③ 推 | `git push origin main` + `git push --tags` | 每晚 22:00 自动 |
| ④ 宣 | 同步腾讯文档《版本更新记录》+ 向用户输出主要更新内容 | 每晚 22:00 自动 |
| ⑤ 查 | 跑 `check_update.py` 看远端有没有别人的改动 | 每周日 21:30 自动 |

这么切的原因：白天来回改会留下一堆碎片 commit，公开仓库历史不好看；
而且每次改完都推一次，腾讯文档也要跟着改一次，纯浪费。攒一天，晚上一次推干净。

**当次对话结束时自查**：`git log --oneline origin/main..HEAD` 有输出 = 待推送，等晚上即可，不用手动推。

| 项 | 值 |
|---|---|
| GitHub 仓库（主更新地址） | **https://github.com/J-5271/synology-nas-cli1** |
| Release 下载页 | https://github.com/J-5271/synology-nas-cli1/releases |
| 提交历史 | https://github.com/J-5271/synology-nas-cli1/commits/main |
| 腾讯文档版本记录（**GitHub 不可达时的镜像**） | **https://docs.qq.com/aio/DQ05IdUxxR3ZtUndG** （《synology-nas-cli 版本更新记录》，file_id `CNHuLqGvmRwF`） |
| 本地版本基线 | `VERSION` 文件（当前 `1.6.0`；**以 VERSION 文件为准**，本文其它数字过期时以此为准） |
| 检查水位 | `.update_state.json`（`last_version` / `last_commit` / `last_checked`） |
| 检查脚本 | `scripts/check_update.py`（纯标准库，只访问 api.github.com 公开只读接口） |

**为什么要有腾讯文档镜像**：部分用户访问不了 GitHub。腾讯文档那份页面同步记录「当前版本 + 版本记录 + 更新方式」，
让他们至少能确认自己是不是旧版，并通过收集表索取更新。

```bash
python scripts/check_update.py            # 人类可读：有无更新 + 主要更新内容
python scripts/check_update.py --json     # 机器可读，供自动化消费
python scripts/check_update.py --mark-seen   # 记录当前水位，下次从这里开始比
python scripts/check_update.py --set-version 1.6.0   # 手动改本地版本基线
```

退出码：`0` 有更新 / `3` 无更新 / `4` 查询失败（会打印腾讯文档镜像地址兜底）。

**每晚推送流程**（automation `39b991d0-dc49-489e-9a1f-6a1eaf4c4fba`，每天 22:00）

1. `git status --short` 有未提交改动 → 先 `git add -A && git commit -m "docs: 每日同步 YYYY-MM-DD"`；
2. `git log --oneline origin/main..HEAD`：
   - 空 → 无待推内容，跳过 push（别空跑）；
   - 非空 → `git push origin main`；本地有 tag 再 `git push --tags`；
3. push 成功后更新腾讯文档《版本更新记录》：
   「一、当前版本」表的发布日期 / 对应提交改成最新 HEAD，
   「四、版本记录」表**追加一行**（版本、日期、类型、主要更新内容）；
4. **向用户输出当天主要更新内容**：本次推送了哪几个 commit，每个用一句话中文说清改了什么；
5. 跑 `check_update.py --mark-seen` 前推水位；
6. push 失败（网络 / 凭据过期）→ 不要反复重试，直接告诉用户原因，改动留在本地等下次。

**每周检查流程**（automation `b3bbeb4b-1351-4127-ac0f-1532f712feef`，每周日 21:30）
—— 只查不改，**不做推送**（推送归每晚任务）：

1. 跑 `check_update.py --json`；
2. `has_update=false` → 只记 `last_checked`；
3. `has_update=true`（说明远端有本地没有的改动，例如别人提的 PR 被合并）→
   - `git fetch origin && git log --oneline HEAD..origin/main` 看差异；
   - 在 `CHANGELOG.md` 追加一条说明，并**向用户输出主要更新内容**；
   - 需要合并时先问用户，不要擅自 `git pull --rebase`；
4. 处理完跑 `--mark-seen`；发布型更新再 `--set-version <新版本号>`。

### 反馈与回传入口（两个收集表）

均为**腾讯文档收集表**（只允许他人填写/提交，不可查看或修改他人记录）。

| # | 用途 | 名称 | 地址 |
|---|---|---|---|
| 1 | 使用报告 / 更新收集 | nascli更新收集 | **https://docs.qq.com/form/page/DQ2RsRGRjc3JnRHFi** |
| 2 | 未解决问题 / 售前方案咨询 | 未解决问题或售前方案咨询 | **https://docs.qq.com/form/page/DQ1dTRXdjTUZ6SFR4** |

**怎么分流**
- 表 1「nascli更新收集」→ 设备实测记录、命令输出、改进建议、Bug 反馈
- 表 2「未解决问题或售前方案咨询」→ 卡住了求解决、要方案思路、要报价/选型建议

| 项 | 值 |
|---|---|
| 表头（建议） | 提交日期 / 提交人（可匿名）/ 机型 / DSM 版本 / 场景 / 命令或现象 / 结论或建议 / 附件说明 |
| 不适合 | 任何含密码 / sid / 私钥 / 真实 IP / 序列号的内容（先脱敏再填） |

**创建与权限设置（三步，缺一不可）**

1. **收集表模式** —— 保证"只能提交，不能改表"
   腾讯文档首页 → 新建 → **收集表**（或打开在线表格 → 工具栏/菜单「收集表」→ 开启收集）。
   设置：
   - 填写人范围：所有人（有链接即可）／指定人
   - 每人可填写次数：按需限制（防刷）
   - **关闭「允许修改已提交记录」**、**关闭「允许查看全部记录」**
   → 填写者只看到自己的提交表单，看不到整张表。

2. **隐私填写**（列级，兜底防互看）
   列头下拉箭头 → 「列设置」/「填写内容隐藏、提示语等设置」→ 勾选 **填写内容隐藏**。
   可设"前 N 行仍可见"（表头 + 示例行设为 2）。
   设置后只有文档所有者/管理员能看到全部，填写者只看得到自己填的。
   ⚠️ 取消隐藏后历史内容会对所有人可见，谨慎。

3. **锁定表头与已有区域**（防误改）
   选中表头行/历史数据区 → 右键或菜单「保护/锁定区域」→ 设为**仅我可编辑**。

**注意**
- 分享权限里选「可编辑」≠ 仅填写，那会让人改别人内容；必须用上面的收集表模式。
- 链接是公开填写入口，任何人都能提交；定期导出归档后清空即可。
- 上述 UI 名称随版本可能变化（"收集表"也可能叫"填写"），以实际界面为准。

### 技能包维护与 ima 同步（周增量 + 月全量）

| 项 | 值 |
|---|---|
| 回传目标库 | ima「**公用nas操作技能**」kb_id `7510180233248137` |
| 素材源库 | ima「synology开发相关」kb_id `7506185150271226`（只出不进） |
| 全量条目名 | 《Synology NAS 管理技能包.md》—— 每月整合，REPLACE 覆盖 |
| 周增量条目名 | 《Synology NAS 管理技能包-增量-YYYY-MM-DD.md》—— **只回传新增能力** |
| 版本记录 | 产物头部 version=打包日期 + 生成时刻；`CHANGELOG.md` 逐条记时间与新增能力 |
| 同步水位 | `build/.sync_state.json` 的 `last_stamp`（带秒，优先）／`last_sync`（日期，兜底），作为下次 delta 的起点 |

节奏（已挂自动化）：

- **每周**（automation-1790221817758，周日 21:00）：`--mode delta` 只打包上次同步之后变动的文件；
  无变更则 exit 3，跳过回传；同时在 CHANGELOG.md 记一条带日期的新增能力。
- **每月**（automation-1790567281158，每月 1 日 21:00）：`--mode full` 重新打整包，
  REPLACE 覆盖总条目，把本月所有增量并回主干。

```bash
# 1. 改动脚本后必做
python -m py_compile scripts/*.py                       # 语法检查
python scripts/nas_exec.py "<改配置命令>"                # 守卫：不加 --yes 应返回 2
python scripts/nas_exec.py --dry-run "<命令>"            # 只打印将要执行什么，不校验守卫

# 2. 周：只打新增（无变更会打印 NO_CHANGES 并返回 3）
python scripts/pack_skill.py --mode delta
python scripts/pack_skill.py --mode delta --since 2026-09-21   # 手动指定起点
python scripts/pack_skill.py --mode delta --list-changed        # 只看改了哪些文件

# 坑（2026-10-04 修）：水位若只存日期，delta 会按当天 00:00 比 mtime，
# 把「上次同步同一天内被脚本自己改过的 SKILL.md/CHANGELOG.md」永久算成增量 → 每周重复回传。
# pack_skill.py 现优先取 last_stamp（带秒）；手动 --since 也支持 `YYYY-MM-DD HH:MM:SS`。

# 3. 月：整包整合
python scripts/pack_skill.py --mode full                 # → build/Synology NAS 管理技能包.md
```

回传三步（ima 连接器，两种模式通用）：

1. `create_media`：content_type=text/markdown、file_ext=md、
   file_size=实际字节数、knowledge_base_id=`7510180233248137`
2. 用 `scripts/cos_upload.py --cred-file <凭证JSON> --file <本地md>` 上传（凭证来自第 1 步返回）
3. `add_knowledge`：duplicate_name_strategy=DUPLICATE_NAME_STRATEGY_REPLACE

坑（2026-09-24 实测）：COS 的 `bucket_name` **已带 appid 后缀**（如 `ima-share-kb-1258344701`），
再拼一次 `-{appid}` 会 NoSuchBucket 404。cos_upload.py 已做 endswith 保护。

坑（2026-09-27 实测）：上传返回 403 `InvalidAccessKeyId` 时，别去改签名算法 ——
多半是凭证本身有问题（转录/截断/已失效）。**重新 create_media 取一份新凭证即可**，
实测换新凭证后同一脚本一次 PUT 200 通过。cos_upload.py 现已支持多 host 回退
（标准 COS 域名 → custom_domain）并捕获 URLError，便于区分「凭证错」与「域名不通」。

凭证是临时的，**用完删掉存凭证的 JSON 文件**。

`pack_skill.py` 的 DOC_ORDER 里必须带上 scripts 自身，否则回传的版本无法还原出完整技能目录。

权限位（位掩码）：

- app_privilege（synouser）：FTP 0x01、File Station 0x02、Audio Station 0x04、
Download Station 0x08；官方示例用到 0x10（Surveillance Station）。凑不出就用各自和。
- adv privilege（synoshare 最后一个参数）：禁用目录浏览 0x1、禁止修改已有文件 0x2、
禁止下载文件 0x4。
退出码：所有工具成功返回 0，出错返回 >0。具体错误值见 references/error-codes.md。

### 常见坑

完整清单见 references/ssh-and-troubleshooting.md，最要命的三条：

- scp 上传失败 "No such file or directory" —— 客户端 OpenSSH ≥ 9.0 起旧 scp 协议被弃用，
加 `-O` 大写 O：`scp -O -P <port> file.txt myadmin@<IP>:/volume1/homes/`
- Could not chdir to home directory —— 用户主目录缺失/未启用 homes，不影响基本执行但会刷屏。
- 改了 IP 后失联 —— 改网络前确认有无带外管理通道。
- **先 `whoami` / `id` 确认自己是谁** —— DSM 7 上 SSH 登录的是 administrators 成员，
  **不是 root**；读 `/etc/exports` 报 Permission denied 是权限边界，不是服务没开。
- **Git Bash / MSYS 会偷改你的路径参数** —— 传 `/volume1/...` 会变成 Windows 路径，
  传参前 `export MSYS_NO_PATHCONV=1`。
- **LDAP 域用户解析不出，先查 `/usr/syno/etc/private/ldap.secret`** —— 里面存的是客户端绑定密码，
  服务端改过管理员密码后不同步，sssd 一 bind 就 49，症状却是 `get_naming_context failed` + DSM `error 2702`，
  极易误判成「禁止匿名绑定」（见 `references/ldap-server-client.md` 2.1）。
- **群晖 LDAP Server 是 posix 不是 AD** —— `sAMAccountName` 等 AD 属性一律 17，`objectClass: user` 报 21，
  缺 `sn`/`uidNumber`/`gidNumber`/`homeDirectory` 报 65；且**没有 `ldapadd`/`ldapdelete`**，只能用 `ldapmodify`。
- **写性能必须标口径** —— SMB 写是页缓存口径、NFS 写默认 `FILE_SYNC` 是持久化口径，
  直接比大小会得出完全错误的结论（见 `references/perf-and-network.md`）。
- **批量改名先写 WAL 再动文件** —— 破坏性批量操作，日志不先落盘就等于没有回退能力
  （见 `references/bulk-file-rename.md`）。
- **同一物理卷的不同共享文件夹是不同 btrfs 子卷** —— 跨目录 rename 报 EXDEV，
  `shutil.move` 会静默降级成复制（见 `references/bulk-file-rename.md`）。
- **DSM 升级包别自己拼直链** —— 官网不暴露，只能让 DSM 自己下；
  `synoupgrade --patch` 会失败并删掉已下载的包，用 `--start-force`
  （见 `references/dsm-upgrade.md`）。
- **Drive 任务类型先自证方向性再传数据** —— 双向同步下本地删除会反删服务器副本；
  删「同步任务」时勾了「同时删除本地文件」会立刻清空源目录
  （见 `references/drive-client-and-retention.md`）。

### 版本差异提醒

官方 CLI 指南版权截至 2021（DSM 6 时代）。DSM 7 上部分命令行为可能变化，
一切以 references/ 之外、设备上的 --help 和官方知识库 https://kb.synology.cn/zh-cn/ 为准。
遇到本技能没覆盖或不确定的，先查该知识库，不要凭记忆下命令。

### 实测设备档案

在两台设备上实测得出的硬结论，碰 DSM 先看这两段。
**档案只保留「型号 / 版本级」结论**；真实 IP、主机名、序列号、账号名一律占位。

> ⚠️ **本仓库是公开仓库**。真实 IP、主机名、序列号、账号名、磁盘与网络拓扑
> **一律不入库**，用占位符代替。

#### 档案 A · DS918+ / DSM 7.3-81180

| 项 | 值 |
|---|---|
| 型号 / 序列号 | DS918+ / `<序列号>` |
| CPU | Intel Celeron J3455 @1.5GHz，4 核 |
| 内存 | 4096 MB |
| DSM | 7.3-81180（builddate 2025/10/03），内核 4.4.302+ #81180 SMP |
| 平台 | synology_apollolake_918+ |
| SSH | 已启用（Telnet 关闭），SSH-2.0-OpenSSH_8.2，端口 22（可在 DSM 改） |
| 账号 | `<管理员账号>`，必须属 `administrators` 组，`sudo -i` → root ✓ |
| 规模 | 数十本地用户、数十共享文件夹、注册 API 逾千（现场 `synouser --get` 数） |
| 磁盘 | 多 volume，型号无关；现场看 `df -h` |
| 网络 | SSH 建议只放通内网 `<内网网段>`；公网端口按现场防火墙策略决定 |

该机上的额外校正：`/usr/syno/sbin/` 下**没有 `synoservice`**（synouser / synogroup /
synoshare / synonet / synowin 都在），服务管理走 systemd。

配额在该机的实测（2026-12-11）：两个卷均 Btrfs；`support_share_quota` 与
`support_share_user_quota` 均为 `yes`；`synosharequota` / `synoquota` /
`user-quota-refresh` 均存在（`/usr/syno/sbin/`）。双层配额（用户 256MB + 共享 1GB）
分别精确卡点，见 `references/quota.md`。

#### 档案 B · RS6426xs+ / DSM 7.4.1-90080

| 项 | 值 |
|---|---|
| 型号 / 序列号 | RS6426xs+ / `<序列号>` |
| DSM | 7.4.1-90080 |
| 账号 | `<管理员账号>`（`administrators` 组），UID 1026 / GID 100(users) —— **SSH 登录后不是 root，要 sudo** |
| 内存 | 15 GB 级（`free -m` 现场看） |
| 存储 | 多卷（SSD 卷 + HDD 卷各一），`df -h` 可见 `/volume1` `/volume2` |
| 网络 | **多网卡**（千兆 + 万兆），存在「默认路由只挂管理口、把读压到千兆」的坑，见 `references/perf-and-network.md` |
| 文件服务 | SMB + NFSv3（`enable_nfs_v4=false`）；nfsd 线程数 128，rsize/wsize 上限 1 MiB |
| 已实测 | NFS 导出管理、NFS/SMB 读写基准、多网卡路由修正、写语义（`FILE_SYNC` vs `UNSTABLE`） |

#### 档案 C · DS423+ / DSM 7.4.1-90080

| 项 | 值 |
|---|---|
| 型号 / 序列号 | DS423+ / `<序列号>` |
| CPU / 内存 | Intel Celeron J4125 @2.0GHz（4 核）/ 6 GB |
| DSM | 7.2.1-69057 U13 → **7.4.1-90080 U1**（2026-10-24 实测跨大版本升级） |
| 平台 | `synology_geminilake_423+`（`/proc/sys/kernel/syno_hw_version`） |
| 账号 | `<管理员账号>`（`administrators` 组），SSH 登录后需 `sudo` |
| 存储 | btrfs；4 盘 RAID5 + NVMe RAID1 缓存 + 系统盘 RAID1；**多个共享文件夹是不同 btrfs 子卷** |
| Docker | Container Manager 24.0.2；`docker` 不在 PATH，须用绝对路径 |
| 已实测 | DSM 跨大版本升级（官方通道）、套件批量升级盘点、跨子卷批量文件搬运、SMB 权限受限改名、WAL 先行批量改名 |

> 使用本技能前，把自己的设备信息填进上面的占位符即可；**填的时候别提交**。

> 维护记录：2026-09-27 周度巡检 —— 本周未产生新的 SSH / DSM Web API 实测记录，
> 无新增实测设备，上表不变。
>
> 2026-10-14 —— 新增**档案 B（RS6426xs+ / DSM 7.4.1-90080）**：该机是「多网卡 + SSD/HDD 双卷 + NFS/SMB 双协议」
> 的形态，NFS 与性能诊断两轮实测都在它上面完成，结论已分拆到
> `references/nfs-service.md` 与 `references/perf-and-network.md`。
>
> 2026-10-24 —— 新增**档案 C（DS423+ / DSM 7.4.1-90080）**：该机完成了
> 「DSM 7.2.1 → 7.4.1 跨大版本升级」与「数万文件批量改名归集」两轮实战，
> 结论已落到 `references/dsm-upgrade.md` 与 `references/bulk-file-rename.md`。

### 交付/汇报

- 执行完把实际执行的命令 + 输出摘要回给用户，改了什么要列清楚。
- 临时开的 SSH 服务，收尾时问用户要不要关掉。
