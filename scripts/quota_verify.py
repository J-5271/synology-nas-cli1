#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
群晖配额验收 —— 本机一键执行器

把同目录的 quota_verify_nas.sh 上传到 NAS，用 sudo -i 执行，解析 PASS/FAIL 汇总。
只依赖 paramiko。覆盖共享文件夹配额 + 用户配额 + 权限隔离（20 项）。

    pip install paramiko
    export MSYS_NO_PATHCONV=1        # Windows Git Bash 必加，否则 /volume2 被改写成 C:\\...

    python scripts/quota_verify.py --host <NAS_IP> --user admin --password '***'
    python scripts/quota_verify.py ... --volume /volume2 --share-mb 64 --user-mb 16
    python scripts/quota_verify.py ... --keep      # 保留测试资源人工复查

退出码: 0 全通过 / 1 有 FAIL / 2 未取到结果行

两个实测坑（别改回去）:
  1) DSM 的 SFTP 是 chroot 的，写不到 /tmp —— 这里用 SSH exec + base64 分块落盘。
  2) paramiko 的传输线程有时不退出，跑完必须 os._exit()，否则脚本"跑完了但挂住"。
"""
import argparse
import base64
import os
import sys
import time

try:
    import paramiko
except ImportError:
    sys.exit("need paramiko: pip install paramiko")

HERE = os.path.dirname(os.path.abspath(__file__))
LOCAL_SH = os.path.join(HERE, "quota_verify_nas.sh")


def ssh_client(host, port, user, password):
    c = paramiko.SSHClient()
    c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    c.connect(host, port=port, username=user, password=password,
              timeout=15, banner_timeout=30, auth_timeout=30,
              look_for_keys=False, allow_agent=False)
    return c


def run_remote(host, port, user, password, cmd, timeout=900):
    """SSH + sudo(pty) 执行，返回 (rc, 合并输出)。"""
    c = ssh_client(host, port, user, password)
    try:
        chan = c.get_transport().open_session()
        chan.settimeout(timeout)
        chan.get_pty()
        chan.exec_command(cmd)
        chan.send(password + "\n")
        chunks = []
        deadline = time.time() + timeout
        while time.time() < deadline:
            if chan.recv_ready():
                chunks.append(chan.recv(65536))
                continue
            if chan.exit_status_ready():
                while chan.recv_ready():
                    chunks.append(chan.recv(65536))
                break
            time.sleep(0.2)
        rc = chan.recv_exit_status()
        chan.close()
        return rc, b"".join(chunks).decode("utf-8", "replace")
    finally:
        c.close()


def upload(host, port, user, password, local, remote):
    """base64 分块写入（绕开 DSM SFTP chroot）。"""
    with open(local, "rb") as f:
        b64 = base64.b64encode(f.read()).decode("ascii")

    c = ssh_client(host, port, user, password)
    try:
        first = True
        for i in range(0, len(b64), 3000):
            chunk = b64[i:i + 3000]
            op = ">" if first else ">>"
            _, _, e = c.exec_command(f"printf '%s' '{chunk}' {op} {remote}.b64", timeout=30)
            err = e.read().decode("utf-8", "replace").strip()
            if err:
                raise RuntimeError(f"write chunk failed: {err}")
            first = False
        _, o, e = c.exec_command(
            f"base64 -d {remote}.b64 > {remote} && rm -f {remote}.b64 && wc -c < {remote}",
            timeout=30)
        size = o.read().decode("utf-8", "replace").strip()
        err = e.read().decode("utf-8", "replace").strip()
        if err:
            raise RuntimeError(f"base64 decode failed: {err}")
        print(f"      uploaded {size} bytes")
    finally:
        c.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", required=True)
    ap.add_argument("--ssh-port", type=int, default=22)
    ap.add_argument("--user", required=True, help="需在 administrators 组（要 sudo）")
    ap.add_argument("--password", required=True)
    ap.add_argument("--share", default="quota-vtest", help="现场建议加客户前缀")
    ap.add_argument("--volume", default="/volume2", help="必须是 Btrfs 且非生产数据卷")
    ap.add_argument("--share-mb", type=int, default=128)
    ap.add_argument("--user-mb", type=int, default=32, help="须小于 --share-mb")
    ap.add_argument("--keep", action="store_true", help="保留测试资源不清理")
    ap.add_argument("--timeout", type=int, default=900)
    a = ap.parse_args()

    if not os.path.isfile(LOCAL_SH):
        sys.exit(f"missing {LOCAL_SH}")
    if a.user_mb >= a.share_mb:
        sys.exit("--user-mb must be smaller than --share-mb")

    remote = f"/tmp/quota_verify_{int(time.time())}.sh"
    print(f"[1/3] upload -> {a.host}:{remote}")
    upload(a.host, a.ssh_port, a.user, a.password, LOCAL_SH, remote)

    env = (f"SHARE='{a.share}' VOL='{a.volume}' SHARE_MB={a.share_mb} "
           f"USER_MB={a.user_mb} KEEP={1 if a.keep else 0}")
    cmd = f"sudo -S -i env {env} bash {remote}"

    print(f"[2/3] run  -> share={a.share} vol={a.volume} "
          f"share_mb={a.share_mb} user_mb={a.user_mb} keep={a.keep}")
    t0 = time.time()
    rc, out = run_remote(a.host, a.ssh_port, a.user, a.password, cmd, a.timeout)
    print(f"[3/3] done -> rc={rc} {time.time()-t0:.1f}s\n")

    rows, summary = [], None
    for line in out.replace("\r", "").splitlines():
        line = line.rstrip()
        if line.startswith(("PASS|", "FAIL|", "SKIP|")):
            rows.append(line.split("|"))
        elif line.startswith("SUMMARY|"):
            summary = line
        elif line.strip().lower().startswith(("password", "[sudo]")):
            continue
        elif a.password and a.password in line:
            continue
        elif line.strip():
            print("  nas>", line)

    if not rows:
        print("!! no result lines — raw tail:")
        print(out[-2000:])
        return 2

    width = max(len(r[1]) for r in rows) + 2
    for r in rows:
        detail = r[2] if len(r) > 2 else ""
        print(f"  [{r[0]}] {r[1].ljust(width)} {detail}")

    print()
    print("=" * 62)
    print(summary or f"SUMMARY|PASS=?|FAIL=?|SKIP=? (rc={rc})")
    print("=" * 62)
    print(f"\nremote script left at {remote}")

    return 0 if rc == 0 else 1


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(code)
