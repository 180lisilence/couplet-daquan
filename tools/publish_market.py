#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""源1 阿里云 ECS 市场投递（HAP 适配，幂等，只新增不删旧包）。

与 APK 版差异：
  - 包名 / versionCode / versionName 从 HAP 内 module.json 读取（不读 AndroidManifest）；
  - 产物扩展名 .hap；HAP 未签名，signerSha256 留空；
  - 配套 side json 提供 name/notes/category/tags/platform/force/updatedAt。

流程：
  1. 本地读 HAP 元信息 / 大小 / md5 / sha256；
  2. 构造同名 <编号>_<包名>_<code>_<ver>.hap 与配套 .json；
  3. SFTP 上传（同名同大小跳过）；可选补登 apps.json；
  4. 远端 scan.py 刷新清单、sign.py 重签；
  5. 回读 manifest.json 核对 code/版本/大小/sha256。

凭据：私钥走环境变量 MARKET_KEY，默认 C:\\Users\\Administrator\\.ssh\\yun.pem，不明文展开。
"""
import argparse
import hashlib
import json
import os
import sys
import tempfile
import zipfile

import paramiko

HOST, USER = "59.110.105.227", "root"
KEY = os.environ.get("MARKET_KEY", r"C:\Users\Administrator\.ssh\yun.pem")
BASE = "/www/wwwroot/updater"
INBOX = BASE + "/inbox"
APPS_JSON = BASE + "/apps.json"


def read_hap_meta(hap_path):
    with zipfile.ZipFile(hap_path) as z:
        data = json.loads(z.read("module.json").decode("utf-8"))
    app = data["app"]
    return app["bundleName"], int(app["versionCode"]), app["versionName"]


def digest(path, algo):
    h = hashlib.new(algo)
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--no", required=True, type=int)
    ap.add_argument("--hap", required=True)
    ap.add_argument("--name", default="门联大全")
    ap.add_argument("--notes", default="")
    ap.add_argument("--category", default="生活")
    ap.add_argument("--tags", default="春联,对联,新春")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--register", action="store_true", help="补登 apps.json 兜底条目")
    ap.add_argument("--direct", default="", help="覆盖清单下载直链（绕开边缘缓存，如 8081 直链）")
    a = ap.parse_args()

    if not os.path.isfile(a.hap):
        sys.exit("HAP 不存在：" + a.hap)

    pkg, code, ver = read_hap_meta(a.hap)
    size = os.path.getsize(a.hap)
    md5 = digest(a.hap, "md5")
    sha = digest(a.hap, "sha256")

    tags = [t.strip() for t in a.tags.split(",") if t.strip()]
    base = "%d_%s_%d_%s" % (a.no, pkg, code, ver)
    hap_name = base + ".hap"
    json_name = base + ".json"

    side = {
        "name": a.name,
        "notes": a.notes.strip(),
        "force": bool(a.force),
        "appId": a.no,
        "packageName": pkg,
        "versionCode": code,
        "versionName": ver,
        "size": size,
        "md5": md5,
        "sha256": sha,
        "signer": "",
        "direct": a.direct.strip(),
        "category": a.category,
        "platform": "android",
        "tags": tags,
    }

    key = paramiko.RSAKey.from_private_key_file(KEY)
    cli = paramiko.SSHClient()
    cli.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    cli.connect(HOST, username=USER, pkey=key, timeout=25)
    sftp = cli.open_sftp()

    def run(cmd):
        _, out, err = cli.exec_command(cmd, timeout=180)
        o = out.read().decode("utf-8", "ignore").strip()
        e = err.read().decode("utf-8", "ignore").strip()
        print("$ " + cmd)
        if o:
            print(o)
        if e:
            print("ERR " + e)
        return o, e

    # 主包（幂等：同名同大小跳过）
    dst_hap = INBOX + "/" + hap_name
    try:
        st = sftp.stat(dst_hap)
        if st.st_size == size:
            print("HAP 已存在，跳过：%s (%d B)" % (hap_name, st.st_size))
        else:
            raise FileNotFoundError
    except FileNotFoundError:
        print("上传 %s (%.1f MB)" % (hap_name, size / 1048576.0))
        sftp.get_channel().settimeout(600)
        sftp.put(a.hap, dst_hap)
        sftp.chmod(dst_hap, 0o644)

    # 配套 json
    dst_json = INBOX + "/" + json_name
    fd, tmp = tempfile.mkstemp(suffix=".json")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(side, f, ensure_ascii=False, indent=2)
    sftp.put(tmp, dst_json)
    sftp.chmod(dst_json, 0o644)
    os.remove(tmp)
    print("已写配套 json：%s" % json_name)

    # 可选补登 apps.json
    if a.register:
        _, apps_raw, _ = cli.exec_command("cat %s" % APPS_JSON, timeout=60)
        try:
            apps = json.loads(apps_raw.read().decode("utf-8"))
        except Exception:
            apps = {}
        apps[pkg] = {
            "name": a.name,
            "no": a.no,
            "category": a.category,
            "summary": a.notes.strip(),
            "tags": tags,
        }
        fd2, tmp2 = tempfile.mkstemp(suffix=".json")
        with os.fdopen(fd2, "w", encoding="utf-8") as f:
            json.dump(apps, f, ensure_ascii=False, indent=2)
        sftp.put(tmp2, APPS_JSON)
        sftp.chmod(APPS_JSON, 0o644)
        os.remove(tmp2)
        print("已补登 apps.json：%s" % pkg)

    sftp.close()

    run("python3 %s/scan.py" % BASE)
    run("python3 %s/sign.py" % BASE)

    # 回读核对
    _, out, _ = cli.exec_command("cat %s/manifest.json" % BASE, timeout=60)
    doc = json.loads(out.read().decode("utf-8"))
    items = doc if isinstance(doc, list) else doc.get("apps") or doc.get("items") or []
    hit = next((i for i in items if i.get("packageName") == pkg), None)
    cli.close()

    if not hit:
        sys.exit("manifest 未找到 %s" % pkg)

    ok = (hit.get("versionCode") == code and hit.get("versionName") == ver
          and hit.get("size") == size and str(hit.get("sha256", "")).lower() == sha)
    print("-" * 60)
    print("manifest 条目：")
    print(json.dumps(hit, ensure_ascii=False, indent=2))
    print("-" * 60)
    print("code/版本/大小/sha256 一致：%s" % ("✓" if ok else "✗"))
    if not ok:
        sys.exit("manifest 核对未通过")


if __name__ == "__main__":
    main()
