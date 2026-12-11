# 配额（共享文件夹 / 用户）与 Linux 客户端接入

> **版本跟踪 2026-12-11**：上游 DSM `synosharequota` CLI；实测基线 DS918+ / DSM 7.3-81180（2026-12-11 实测），结论为 CLI 行为不随 Update 变。

> 实测环境：DS918+ / DSM **7.3-81180**（`/volume1` 885GB、`/volume2` 1.8TB，均 Btrfs）。
> 所有"实测"标注均为本机 `synosharequota` + Windows SMB 客户端 + NAS 本地 `su` 写入验证得出。

## 1. 结论先行

| 问题 | 答案 |
|---|---|
| 配额能用 Web API 设吗？ | **不能**。`SYNO.Core.Share set` = **403**；`SYNO.Core.Quota set` = **假成功**（返回 `success:true` 但不落库，`get` 仍返回空数组）。 |
| 唯一可靠通道 | **CLI** `/usr/syno/sbin/synosharequota`（root） |
| 共享文件夹配额前提 | 存储空间必须 **Btrfs**（ext4 无此功能，官方技术规格明确） |
| 用户配额粒度 | Btrfs：按 **共享文件夹**；ext4 机型：只能按 **整卷** |
| 配额是硬限制吗 | 是。写满返回 `ENOSPC` / `EDQUOT`（界面/SMB 显示"磁盘空间不足"） |
| 删除后立刻能写吗 | **不一定**。实测有 **0–3 秒**回收延迟，删完立刻写会假性满盘 |

## 2. 两个 CLI

### 2.1 `synosharequota`（主力，共享与用户配额）

```
/usr/syno/sbin/synosharequota <command> [args]

get       <share>               查共享用量与上限
set       <share> <size>        设共享配额（单位 MB）
get-user  <share> <user>        查某用户在该共享的用量与配额
set-user  <share> <user> <size> 设该用户配额（单位 MB）
get-all   <share>               一次看全（on disk / logical / limit / reserved）
get-reserved     <share>        共享配额预留
get-user-reserved <share> <user> 用户配额预留
```

实测输出样例：

```
Share [demo] quota limit set to 1024 MB success.
Share [demo] user[alice] quota limit set to 256 MB success.
Share [demo] quota used is 268435456 Bytes, limit is 1024.000000 MB.
Share[demo] user[alice] quota used is 268435456 Bytes, limit is 256.000000 MB.
Path [/volume2/demo] quota used (logical) : 1073741824 Bytes
Path [/volume2/demo] quota limit          : 1073741824 Bytes
```

> 单位一律 **MB**（`1024` = 1GB）。`0` 表示**取消该条配额**，不是"无限"的另一种写法。

### 2.2 `synoquota`（卷级/用户级，初始化与修复）

```
/usr/syno/sbin/synoquota --get     <UserName> <DevicePath>
/usr/syno/sbin/synoquota --set     <UserName> <VolumeID> <Quota(M|G)>
/usr/syno/sbin/synoquota --initial <VolumePath>        初始化卷配额功能
/usr/syno/sbin/synoquota --off     <VolumePath>        关闭
/usr/syno/sbin/synoquota --status [Path]               btrfs 配额状态与 rescan 进度
/usr/syno/sbin/synoquota --vol_v2_rescan <VolumePath>  V2 配额重扫描
/usr/syno/sbin/synoquota --sys_v2_rescan               全卷 V2 重扫描
/usr/syno/sbin/synoquota --migrate                     旧配额库迁移
/usr/syno/sbin/synoquota --is_enough <Path> <Uid> <Size>  判断剩余额度是否够
```

用途区分：**日常设额度用 `synosharequota`**；`synoquota` 用于卷级开关、V2 rescan（配额显示异常/迁移后）与"剩多少够不够写"的预判。

### 2.3 Web API 的错误表现（避免误判）

| 调用 | 返回 | 实际 |
|---|---|---|
| `SYNO.Core.Share set` + `{name, quota_value}` | `{"error":{"code":403}}` | 未生效（与该机型 `Share.create` 403 同源） |
| `SYNO.Core.Quota set` + `{name, user_quota:[{share,quota}]}` | `{"success":true,"data":{}}` | **未生效** |
| `SYNO.Core.Quota get` + `{type:"user",name:<已设配额的用户>}` | `{"user_quota":[]}` | 读不到已有配额 |

> 判据：**`success:true` 不等于生效**，一律用 `synosharequota get / get-user` 复核。
> 共享侧 `SYNO.Core.Share get` 的 `quota_value` / `share_quota_used` 是**可读的**，只有写入不行。

## 3. 能力开关（先查这个，再排障）

```bash
grep -i quota /etc/synoinfo.conf
# support_share_quota="yes"        共享文件夹配额可用
# support_share_user_quota="yes"   用户配额可按共享文件夹设
# supportquota="yes"               卷配额总开关
# share_quota_warning_percent="0.95"   95% 触发系统通知
```

上限（官方技术规格）：共享文件夹 **512**、本地用户 **16,000**、单对象 ACL **200** 条。

## 4. 配额模型

| 层级 | 设置位置 | 优先级 |
|---|---|---|
| 用户配额（用户 × 共享文件夹） | 用户和群组 > 用户 > 编辑 > 配额 | 高于群组配额 |
| 用户配额（用户 × 卷，ext4 机型） | 同上 | — |
| 群组配额 | 用户和群组 > 群组 > 编辑 > 配额 | 低 |
| 共享文件夹配额 | 共享文件夹 > 编辑 > 高级 > 启用共享文件夹配额 | 目录总量硬顶 |

**建议**：一个"个人空间"型的共享文件夹，两层填同一个值 —— 用户配额管个人、共享配额兜底，两者可共存（实测同时生效）。

**回收站 `#recycle` 占同一配额**：开了回收站就按 1.1 倍预留额度，否则"删了不释放"。

## 5. 计量与回收（实测）

| 事实 | 细节 |
|---|---|
| 计量口径 | 逻辑大小（`share_quota_used`），与 Btrfs 压缩后的物理占用可能不同 |
| 写满报错 | `ENOSPC` / `EDQUOT` → SMB/界面显示"磁盘空间不足" |
| **回收延迟** | 删除后 **0–3 秒**才回落。实测删 768MB 后同一瞬间写 3 字节仍报满盘 |
| 应用侧要求 | 上传类应用必须对 `ENOSPC` 做**重试 + 退避**，否则"删旧写新"的工作流会偶发失败 |
| 精确度 | 用户配额设 32MB → 文件停在 32MB；设 256MB → 文件恰为 `268435456 B` |

## 6. 客户端差异（决定用 NFS 还是 SMB）

| 维度 | NFS（AUTH_SYS） | SMB |
|---|---|---|
| 身份判定 | 客户端自报 UID/GID，必须与 NAS **完全一致**，否则按 `others` | 账号密码，会话身份确定 |
| 用户配额 | 需 UID 对齐，否则全部记在 others 名下 | 按账号计量，开箱生效 |
| Squash 选项 | 无映射 / root→admin / root→guest / all→admin / all→guest | 不适用 |
| 跨域 | 集群/单机只能加入 1 个目录服务 | 不受限（账号即身份） |
| 同机多账号 | **天然支持**（每用户独立挂载/会话） | Windows 客户端换账号连同一 NAS 报 **1219**，须先 `net use /delete` |

> 官方口径：要给不同 NFS 用户不同权限，只有两条路 —— ① 全部机器与 NAS 加入**同一** LDAP，UID 建议 ≥1,000,000；② 改走 SMB。
> NFS 的「ID 映射」只支持 **Kerberos 主体 → 用户**，不能把任意 UID 映射到本地账号。

## 7. 典型落地：多套 LDAP + 一台 NAS

| 阶段 | 做法 | 配额粒度 |
|---|---|---|
| 一期 | NAS 不加入任何域；每机/每业务一个共享文件夹；NFS `Squash=无映射` + 客户端 IP/32 授权 | 文件夹级（可"一用户一文件夹"降维） |
| 二期 | 两域用户各建本地账号（加域前缀防同名）；Linux 按用户独立 cifs 挂载 + `noperm` | 用户级 + 文件夹级双层 |
| 二期替代 | NAS 加入主域那一侧；另一侧走本地账号 | 一侧真用户配额 |

UID 段规划（NFS 场景必做）：两侧段不得重叠，且避开 NAS 本地段（1026 起）与系统段（0–999）。

## 8. 验收（有脚本）

```bash
# NAS 本机 root
sudo -i
SHARE=quota-vtest VOL=/volume2 SHARE_MB=128 USER_MB=32 bash /tmp/quota_verify_nas.sh

# 本机一键（paramiko）
python scripts/quota_verify.py --host <NAS_IP> --user <管理员> --password '<密码>' --volume /volume2
```

覆盖 20 项：Btrfs 前提、能力开关、三个 CLI、建共享/账号/授权（**功能验证**而非解析 ACL 文本）、双层配额落库、写满卡点、兜底卡点、越权拒绝、回收延迟、中文名、自动清理。

详细用法与 FAIL 定位见技能包外文档《配额验收脚本使用教程》；脚本自带 `--keep` 可保留资源人工复查。

## 9. 排障速查

| 现象 | 原因 | 处置 |
|---|---|---|
| 设了配额但写入不受限 | 用了 Web API 的"假成功" | 改 `synosharequota set[-user]`，再用 `get` 复核 |
| `get` 有值但 `SYNO.Core.Quota get` 空 | API 读不到用户配额 | 监控走 CLI |
| 共享配额设置报 403 | 该机型不允许 API 改共享属性 | 走 CLI；GUI 也可 |
| 共享文件夹选项里没有"配额" | 卷是 ext4 | 建 Btrfs 卷（需迁移） |
| 删完立刻写报满盘 | 回收延迟 | 应用重试；不要当故障 |
| 写入报 ENOSPC 但 `get` 显示未满 | 回收站 `#recycle` 占额度 / 回收延迟 | 清空回收站或关回收站改快照 |
| 配额显示异常、迁移后数字不对 | 配额库版本问题 | `synoquota --status` 看进度，必要时 `--vol_v2_rescan` |
| NFS 挂载后全部权限异常 | UID/GID 与 NAS 不一致 | `Squash=无映射` + 共享对 Everyone 读写，或对齐 UID |
| `synoshare --del TRUE` 后脚本读超时 | 带数据删除耗时长 | 删除仍会完成，事后用 `SYNO.Core.Share list` 复核 |

## 10. 官方出处

| 项 | 出处 |
|---|---|
| 共享文件夹配额仅 Btrfs | `synology.cn/dsm/7.4/software_spec/shared_folders`（Btrfs-dependent Features: Shared folder quotas） |
| 用户配额按共享文件夹（Btrfs）/ 按卷（ext4） | `kb.synology.cn/zh-cn/DSM/help/DSM/AdminCenter/file_user_create` |
| 用户配额优先级、0 = 跟随群组 | `kb.synology.cn/zh-cn/DSM/help/DSM/AdminCenter/file_user_edit` |
| 512 共享 / 16,000 用户 / 200 ACL | 上面技术规格页 + `.../software_spec/file_access` |
| NFS Squash 五选项、UID 必须一致 | `kb.synology.cn/zh-cn/DSM/help/DSM/AdminCenter/file_share_privilege_nfs?version=7` |
| NFS ID 映射仅 Kerberos | `kb.synology.cn/zh-cn/DSM/help/DSM/AdminCenter/file_winmacnfs_nfs` |
| 只能加入一个目录服务 | `kb.synology.com/en-uk/GS/help/GS/AdminCenter/file_directory_service_join`（DSM 同构） |
