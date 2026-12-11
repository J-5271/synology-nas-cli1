#!/bin/bash
# 群晖配额验收脚本 —— 必须在 NAS 本机以 root 执行
#   sudo -i
#   SHARE=quota-vtest VOL=/volume2 SHARE_MB=128 USER_MB=32 bash /tmp/quota_verify_nas.sh
#
# 覆盖 20 项：Btrfs 前提 / 能力开关 / CLI 存在 / 建共享与账号 / 授权功能验证 /
#             双层配额落库 / 写满卡点 / 兜底卡点 / 越权拒绝 / 回收延迟 / 中文名 / 清理
#
# 输出协议:  PASS|<item>   FAIL|<item>|<detail>   SKIP|<item>|<reason>
# 末行:      SUMMARY|PASS=n|FAIL=n|SKIP=n

set -u

SHARE="${SHARE:-quota-vtest}"
VOL="${VOL:-/volume2}"
SHARE_MB="${SHARE_MB:-128}"
USER_MB="${USER_MB:-32}"
U1="${U1:-qvtest_u1}"
U2="${U2:-qvtest_u2}"
PW="${PW:-QuotaTest#2026}"     # 仅测试账号用，生产环境请用 PW 覆盖
KEEP="${KEEP:-0}"

S=/usr/syno/sbin
DIR="$VOL/$SHARE"
PASS=0; FAIL=0; SKIP=0
ok(){   echo "PASS|$1"; PASS=$((PASS+1)); }
ng(){   echo "FAIL|$1|$2"; FAIL=$((FAIL+1)); }
sk(){   echo "SKIP|$1|$2"; SKIP=$((SKIP+1)); }
sz(){   stat -c %s "$1" 2>/dev/null || echo 0; }
mb(){   echo $(( $1 / 1048576 )); }
asu(){  su -s /bin/sh -c "$1" "$U1" 2>&1; }

echo "=== verify start $(date '+%F %T') share=$SHARE vol=$VOL share_mb=$SHARE_MB user_mb=$USER_MB"

# ---------- 1. 前置条件 ----------
fs=$(df -T "$VOL" 2>/dev/null | awk 'NR==2{print $2}')
[ "$fs" = "btrfs" ] && ok "volume is btrfs ($VOL)" || ng "volume is btrfs" "got=$fs"

grep -q 'support_share_quota="yes"' /etc/synoinfo.conf && ok "support_share_quota=yes" || ng "support_share_quota=yes" "disabled"
grep -q 'support_share_user_quota="yes"' /etc/synoinfo.conf && ok "support_share_user_quota=yes" || ng "support_share_user_quota=yes" "disabled"

for t in synoshare synouser synosharequota; do
  [ -x "$S/$t" ] && ok "cli $t" || ng "cli $t" "missing"
done

# ---------- 2. 建共享文件夹 ----------
$S/synoshare --get "$SHARE" >/dev/null 2>&1 && $S/synoshare --del FALSE "$SHARE" >/dev/null 2>&1
$S/synoshare --add "$SHARE" 'quota verify' "$DIR" '' '' '' 0 0 >/dev/null 2>&1
[ -d "$DIR" ] && ok "shared folder created ($DIR)" || { ng "shared folder created" "no dir"; echo "SUMMARY|PASS=$PASS|FAIL=$FAIL|SKIP=$SKIP"; exit 1; }

# ---------- 3. 建测试账号 ----------
for u in "$U1" "$U2"; do
  if $S/synouser --get "$u" >/dev/null 2>&1; then
    ok "user exists $u (reused)"
  else
    $S/synouser --add "$u" "$PW" "quota verify $u" 0 '' 0 >/dev/null 2>&1
    $S/synouser --get "$u" >/dev/null 2>&1 && ok "user created $u" || ng "user created $u" "add failed"
  fi
done

# ---------- 4. 授权（功能验证，不解析 ACL 文本 —— 各小版本打印格式不一致） ----------
$S/synoshare --setuser "$SHARE" RW + "$U1" >/dev/null 2>&1
rm -f "$DIR/.acl_probe" 2>/dev/null
su -s /bin/sh -c "touch '$DIR/.acl_probe'" "$U1" >/dev/null 2>&1
if [ -f "$DIR/.acl_probe" ]; then ok "acl: $U1 can write (RW effective)"; else ng "acl: $U1 can write" "touch denied"; fi
rm -f "$DIR/.acl_probe" 2>/dev/null

# ---------- 5. 设配额（CLI 是唯一可用通道） ----------
$S/synosharequota set "$SHARE" "$SHARE_MB" >/dev/null 2>&1
q=$($S/synosharequota get "$SHARE" 2>/dev/null)
echo "$q" | grep -q "limit is $SHARE_MB\.0" && ok "share quota = ${SHARE_MB}MB" || ng "share quota = ${SHARE_MB}MB" "$q"

$S/synosharequota set-user "$SHARE" "$U1" "$USER_MB" >/dev/null 2>&1
uq=$($S/synosharequota get-user "$SHARE" "$U1" 2>/dev/null)
echo "$uq" | grep -q "limit is $USER_MB\.0" && ok "user quota = ${USER_MB}MB" || ng "user quota = ${USER_MB}MB" "$uq"

# ---------- 6. 用户配额触发（以 u1 身份写 2 倍额度） ----------
out=$(asu "dd if=/dev/zero of='$DIR/f1.bin' bs=1M count=$((USER_MB*2)) 2>&1")
f1=$(sz "$DIR/f1.bin"); f1m=$(mb "$f1")
if [ "$f1m" -ge $((USER_MB-2)) ] && [ "$f1m" -le $((USER_MB+2)) ]; then
  ok "user quota enforced (file=${f1m}MB, limit=${USER_MB}MB)"
else
  ng "user quota enforced" "file=${f1m}MB limit=${USER_MB}MB"
fi
echo "$out" | grep -qiE "no space|quota" && ok "disk-full error returned on quota hit" || ng "disk-full error returned" "no ENOSPC/EDQUOT in output"

# ---------- 7. 共享文件夹配额兜底（放开用户配额后继续写） ----------
$S/synosharequota set-user "$SHARE" "$U1" $((SHARE_MB*4)) >/dev/null 2>&1
out2=$(asu "dd if=/dev/zero of='$DIR/f2.bin' bs=1M count=$((SHARE_MB*2)) 2>&1")
f2=$(sz "$DIR/f2.bin")
total=$(( (f1 + f2) / 1048576 ))
if [ "$total" -ge $((SHARE_MB-2)) ] && [ "$total" -le $((SHARE_MB+2)) ]; then
  ok "share quota backstop enforced (total=${total}MB, limit=${SHARE_MB}MB)"
else
  ng "share quota backstop enforced" "total=${total}MB limit=${SHARE_MB}MB"
fi

# ---------- 8. 无权限账号隔离 ----------
rm -f "$DIR/u2.txt" 2>/dev/null
su -s /bin/sh -c "touch '$DIR/u2.txt'" "$U2" >/dev/null 2>&1
if [ -f "$DIR/u2.txt" ]; then ng "no-access user blocked" "u2 was able to write"; else ok "no-access user blocked ($U2 denied)"; fi

# ---------- 9. 配额回收（实测有 0~3s 延迟 → 轮询最多 40s） ----------
rm -f "$DIR/f1.bin" "$DIR/f2.bin" 2>/dev/null
i=0; used=99999999999
while [ "$i" -lt 20 ]; do
  used=$($S/synosharequota get "$SHARE" 2>/dev/null | grep -o '[0-9]\+ Bytes' | head -1 | grep -o '[0-9]\+')
  used=${used:-0}
  [ "$used" -lt 1048576 ] && break
  sleep 2
  i=$((i+1))
done
if [ "$used" -lt 1048576 ]; then
  ok "quota released after delete (delay ~$((i*2))s, used=$((used/1024))KB)"
else
  ng "quota released after delete" "used=$((used/1048576))MB after $((i*2))s"
fi

# ---------- 10. 中文文件名 ----------
cjk=$(asu "printf abc > '$DIR/测试 文件.txt' && echo WOK" 2>&1)
if [ -f "$DIR/测试 文件.txt" ]; then ok "CJK filename ok (测试 文件.txt)"; else ng "CJK filename ok" "$cjk"; fi

# ---------- 11. 清理 ----------
if [ "$KEEP" = "1" ]; then
  sk "cleanup" "KEEP=1"
else
  rm -f "$DIR"/*.bin "$DIR"/测试*.txt 2>/dev/null
  $S/synoshare --del FALSE "$SHARE" >/dev/null 2>&1
  sleep 1
  $S/synoshare --get "$SHARE" >/dev/null 2>&1 && ng "cleanup: share removed" "still present" || ok "cleanup: share removed"
  $S/synouser --del "$U1" "$U2" >/dev/null 2>&1
  $S/synouser --get "$U1" >/dev/null 2>&1 && ng "cleanup: users removed" "$U1 still present" || ok "cleanup: users removed"
  rmdir "$DIR" >/dev/null 2>&1
fi

echo "SUMMARY|PASS=$PASS|FAIL=$FAIL|SKIP=$SKIP"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
