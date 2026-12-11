# 群晖 LDAP：服务端写入 / 客户端对接 / 排障

> **版本跟踪 2026-12-11**：上游 DSM LDAP Server / Client；实测基线 DS3018xs DSM 7.3.2 + DS918+ DSM 7.3（2026-12-11 实测，本文最新）。

> 2026-12-11 在两套真实环境实测（DS3018xs DSM 7.3.2 服务端 + DS918+ DSM 7.3 客户端）：
> 15 项属性兼容性测试 + 完整闭环验证。**本文所有返回码都是实测值，不是推测。**

---

## 0. 先分清这台是 Server 还是 Client

同一台 NAS 上可能同时存在「LDAP Server 套件」和「客户端加入」两种角色，**必须分开判断**：

| 判断 | 命令 / 位置 | Server 特征 | Client 特征 |
|---|---|---|---|
| 端口 | `netstat -tlnp \| grep -E '389\|636'` | slapd 监听 389/636 | 不监听 |
| 进程 | `ps w \| grep slapd` | `/usr/sbin/slapd -F .../slapd.d` | 无 |
| 套件 | `ls /var/packages/ \| grep -iE 'ldap\|directory'` | `DirectoryServer` | 同上 + 配置在 sssd |
| 身份 | `/etc/nsswitch.conf` | `passwd: files` | `passwd: files sss` |
| 客户端守护 | `systemctl is-active sssd synoldapclientd` | 无 sssd | sssd / synoldapclientd 在跑 |

> 群晖 LDAP Server = 套件 `DirectoryServer`（DSM 界面显示「LDAP Server」），后端 OpenLDAP + bdb，
> 配置目录 `<pkg>/target/etc/data/slapd.d/`。

---

## 1. 服务端（群晖 LDAP Server）

### 1.1 它是纯 posix 体系，不是 AD

已加载 schema：`core / cosine / inetorgperson / nis / openldap / ppolicy / samba / apple / syno`。

**samba 只提供 samba3 的辅助属性（sambaNTPassword/LMPassword/SID/AcctFlags），
schema 里没有 `sAMAccountName`，也没有 `objectClass: user`。**

这是所有「AD 对接群晖」失败的总根因。15 项实测：

| 写入内容 | 结果 | 返回码 |
|---|---|---|
| posix 完整集（top/person/orgPerson/inetOrgPerson/posixAccount/shadowAccount + 8 个必备属性） | 接受 | — |
| `sAMAccountName` | 拒绝 | **17** Undefined attribute type |
| `unicodePwd`（代替 userPassword） | 拒绝 | **17** |
| `userAccountControl` | 拒绝 | **17** |
| `userPrincipalName` | 拒绝 | **17** |
| `objectCategory` | 拒绝 | **17** |
| `objectClass: user` | 拒绝 | **21** Invalid syntax（⚠️ 不是 17） |
| 中文 cn/sn/givenName/displayName/mail/telephoneNumber/mobile/description/title/departmentNumber | 接受 | — |
| 缺 `uidNumber` | 拒绝 | **65** Object class violation |
| 缺 `sn` | 拒绝 | **65** |
| `sambaSamAccount` + `sambaSID` | 接受 | — |
| `sambaSamAccount` 缺 `sambaSID` | 拒绝 | **65** |
| `ou=<部门>,cn=users`（organizationalUnit） | 接受 | — |
| `cn=<组>,cn=groups`（posixGroup + gidNumber） | 接受 | — |
| 普通账号（非 root）执行 add | 拒绝 | **50** `no write access to parent` |

**判据技巧**：报 17 = 属性名不对（AD 属性）；报 21 = 类名不对（objectClass: user）；
报 65 = 必填属性缺失。三者对应三个完全不同的修复动作。

### 1.2 必备属性（缺一即 65）

```
objectClass: top; person; organizationalPerson; inetOrgPerson; posixAccount; shadowAccount
uid / cn / sn / uidNumber / gidNumber / homeDirectory / userPassword
```

- `uidNumber`：群晖自留 1000000 起，业务账号建议 30000+ 且**必须全局唯一**
- `gidNumber`：指向主组（`cn=<组>,cn=groups` 的 gidNumber）
- `homeDirectory`：`/home/<uid>`（与 LDAP 用户被 DSM 识别后的家目录规则一致）
- `shadowExpire: -1` 不过期 / `1` 立即过期（禁用账号用这个改，不要删条目）

### 1.3 幂等写入（同步任务必须这样写）

```
1. search (uid=<账号>)       # 判断存在
2. 不存在 → add             # 重复 add 直接报 68 Already exists
3. 存在   → modify（replace）# 可反复执行，安全
```

组成员用组的 `memberUid`，只 `add`/`delete` 单个值，**不要整体 replace**（会冲掉别人的成员关系）。

### 1.4 群晖没有 ldapadd / ldapdelete

只有 `/usr/bin/ldapmodify` 和 `ldapsearch`：

```bash
# 新增（-a = add 模式）
ldapmodify -x -H ldap://127.0.0.1:389 -D "<BIND_DN>" -y /tmp/.pw -a -f user.ldif

# 删除（changetype: delete）
printf 'dn: uid=xxx,cn=users,<BASE>\nchangetype: delete\n' \
  | ldapmodify -x -H ldap://127.0.0.1:389 -D "<BIND_DN>" -y /tmp/.pw

# 密码（ldappasswd 存在）
ldappasswd -x -H ldap://127.0.0.1:389 -D "<BIND_DN>" -y /tmp/.pw -s '<新密码>' "uid=xxx,..."
```

密码走 `-y 密码文件` 而不是 `-w`（`-w` 会留在进程列表与 shell 历史）。

### 1.5 API（图形界面能做的）

套件自带 API，客户端侧的同名 API **不存在**：

```
SYNO.DirectoryServer.User    v1  methods: list / get / set / delete / activate / import…
SYNO.DirectoryServer.Group   v1  methods: list / get / set / delete
```

> 在 **LDAP 客户端** 上调用 `SYNO.Core.Directory.LDAP.User` 会返回 `error 103`（无此方法）。
> 客户端侧配置读取用 `SYNO.Core.Directory.LDAP` 的 `get`（返回 base_dn / host / ldap_schema / error）。

---

## 2. 客户端（DSM 加入 LDAP）

### 2.1 头号坑：`ldap.secret` 密码失效（★★★ 最值得先查）

**症状三件套**（外观一模一样，很容易误判成「服务端禁匿名绑定」）：

```
[be[<domain>]] [sdap_set_config_options_with_rootdse] get_naming_context failed.
DSM API SYNO.Core.Directory.LDAP  →  error: 2702
sssctl domain-status <domain>     →  "Unable to get online status"
NSS 侧：域内用户一个都解析不出，getent/id 全部 not found
```

**真正原因**：客户端 `/usr/syno/etc/private/ldap.secret` 里保存的**绑定密码是旧的**
（服务端改过 LDAP 管理员密码，客户端没同步）。sssd 一 bind 就 49。

**一行验证**（最关键的一步）：

```bash
sudo ldapsearch -x -H ldap://<SERVER>:389 \
  -D "<BIND_DN>" -y /usr/syno/etc/private/ldap.secret \
  -s base -b "" namingContexts
# ldap_bind: Invalid credentials (49)   ← 就是这个
```

**修复**：

```bash
sudo cp -a /usr/syno/etc/private/ldap.secret{,.bak.$(date +%Y%m%d)}
sudo sh -c 'printf <当前管理员密码> > /usr/syno/etc/private/ldap.secret'
sudo chmod 600 /usr/syno/etc/private/ldap.secret
sudo systemctl restart sssd && sudo sss_cache -E
```

> DSM 界面**看不到**这个字段；重做「加入 LDAP」也会覆盖它，但会丢其他客户端配置。
> 建议把「改服务端密码 → 同步所有客户端 ldap.secret」写进变更流程。

### 2.2 客户端只认全限定名（FQN）

```bash
id nobody_test@<domain>     # ✅ uid=30002(nobody_test@<domain>) gid=30001(<组>@<domain>)
id nobody_test              # ❌ no such user
```

短名不解析是常态（DSM 侧的 sssd 配置如此）。所以：
- 排查一律带 `@<domain>` 后缀
- 历史故障里 `ldap\user`（反斜杠形式）与拼错的域名同样会失败，`user@domain` 最稳

### 2.3 本地同名账号会遮蔽 LDAP 账号（★★ 上线必查）

```bash
id zhangsan                 # uid=1077(zhangsan)  ← DSM 本地用户
id zhangsan@<domain>        # uid=30002           ← LDAP 用户
```

DSM 的 `nsswitch` 是 `passwd: files sss`，**本地优先**。
→ OA 同步的账号必须加业务前缀（`oa_` / `ec_`），否则与本地账号撞名且行为不可预期。

### 2.4 日志与诊断

```
/var/log/sssd/sssd_<domain>.log     # 后端（绑定、搜索、离线）
/var/log/sssd/sssd_nss.log          # NSS 请求（"Sending reply: not found"）
/var/log/sssd/sssd.log              # monitor
```

调日志级别（会显著增大日志量，排完记得改回 1）：

```bash
sudo sed -i 's/^debug_level = 1$/debug_level = 9/' /etc/sssd/sssd.conf
sudo systemctl restart sssd
```

读日志时优先 grep：`bind` / `get_naming_context` / `Going offline` / `SDAP`。

### 2.5 客户端侧的其它可能阻塞（与对接无关）

| 现象 | 性质 |
|---|---|
| DSM Web 登录返回 `error 402` | 权限问题（LDAP 用户的 DSM 应用权限），不是对接问题 |
| SSH 登录 Permission denied | 「终端机」权限 / `pam.d/sshd` 的 pam_ldap 链路 |

---

## 3. 排障决策树

```
域用户解析不出
├─ ① ldapsearch -y /usr/syno/etc/private/ldap.secret 报 49？
│   └─ 是 → 更新 ldap.secret + 重启 sssd（最常见，先查这个）
├─ ② 带正确密码能 bind、能查到用户？
│   ├─ 否 → 服务端问题：服务是否在跑、base DN 是否对、账号是否真写进去了
│   └─ 是 → ③ 用 id <user>@<domain>（必须带后缀）还查不到？
│            ├─ 否 → 客户端 sssd 配置 / 缓存问题：sss_cache -E、重启 sssd
│            └─ 是 → ④ id <user> 短名返回的是本地用户？
│                     └─ 是 → 同名遮蔽，OA 账号需加前缀
└─ 写入时报错
    ├─ 17 → 写了 AD 属性（sAMAccountName / unicodePwd / userAccountControl…
    ├─ 21 → objectClass 用了 user
    ├─ 65 → 缺 sn / uidNumber / gidNumber / homeDirectory
    ├─ 68 → 重复 add，改走 modify
    └─ 50 → 绑定账号不是 root DN / Directory Operators 成员
```

---

## 4. 服务端配置文件位置与手改风险

| 文件 | 内容 |
|---|---|
| `<pkg>/target/etc/data/slapd.d/cn=config.ldif` | 全局：`olcDisallows` `olcRequires` `olcSecurity` `olcTLS*` |
| `.../cn=config/cn=schema/*.ldif` | 已加载 schema（判断某属性存不存在，最权威） |
| `.../cn=config/olcDatabase=*.ldif` | 各库：`olcSuffix` `olcRootDN` `olcAccess` |
| `/etc/sssd/sssd.conf`（客户端） | `ldap_uri` `ldap_search_base` `ldap_default_bind_dn` `ldap_default_authtok_type = syno_secret` |

⚠️ **`slapd.d/*.ldif` 首行带 CRC32 校验**：

```
# AUTO-GENERATED FILE - DO NOT EDIT!! Use ldapmodify.
# CRC32 7d74c372
```

CRC 算法实测为 `zlib.crc32(第 3 行起到文件尾)`。手改文件后若不重算 CRC，
slapd 可能忽略该文件（配置静默回退）。**优先用 `ldapmodify -H ldapi://` 或 DSM 界面改；
必须手改时先备份、改完重算 CRC、重启后核对 `grep` 结果。**

判断某属性存不存在（比翻日志快）：

```bash
grep -rn "sAMAccountName" <pkg>/target/etc/data/slapd.d/   # 无输出 = 不存在
```

---

## 5. 命令速查

```bash
# 服务端连通 / 根 DSE
ldapsearch -LLL -x -H ldap://127.0.0.1:389 -D "$D" -y /tmp/.pw -s base -b "" namingContexts

# 列全部用户
ldapsearch -LLL -x -H ldap://127.0.0.1:389 -D "$D" -y /tmp/.pw \
  -b "dc=xxx,dc=com" "(objectClass=posixAccount)" dn | grep -c '^dn:'

# 查单个用户全部属性（* 用户属性，+ 操作属性）
ldapsearch -LLL -x -H ldap://127.0.0.1:389 -D "$D" -y /tmp/.pw \
  -b "cn=users,dc=xxx,dc=com" "(uid=zhangsan)" "*" "+"

# 验证某个账号密码（不依赖 sssd）
ldapsearch -LLL -x -H ldap://<SERVER>:389 -D "uid=<账号>,cn=users,<BASE>" \
  -w '<密码>' -s base -b "<BASE>" "(objectClass=*)" dn

# 客户端
sudo sss_cache -E && sudo systemctl restart sssd
id <账号>@<域名>
```

中文值回读显示成 `sn:: 5byg` 是 ldapsearch 对非 ASCII 的 base64 输出，值是「张」，无需处理；
确认中文可用 `-o ldif-wrap=no` 只为防折行，不解 base64。

---

## 6. 实测环境档案（2026-12-11）

| 角色 | 型号 / DSM | 关键点 |
|---|---|---|
| LDAP Server | DS3018xs / 7.3.2 | slapd 2.4.59，389+636，base `dc=synobj,dc=cn`，匿名绑定被禁 |
| LDAP Client | DS918+ / 7.3-81180 | sssd 2.3.1，域 `synobj.cn`，修复 `ldap.secret` 后全通 |

补丁记录：客户端 debug_level 临时改 9 已改回；服务端 `cn=config.ldif` 若被临时改过，
务必用 `*.bak.<日期>` 还原并重启 `pkg-ldap-server`，再复核匿名绑定状态。
