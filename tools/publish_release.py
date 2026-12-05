#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""源3/源4：GitHub / Gitee Release 建版并上传 HAP 资产（幂等：同名资产跳过）。

仓库：
  GitHub  180lisilence/couplet-daquan
  Gitee   lcllllllliiiiiii/couplet-daquan

令牌：GitHub 取 E:\\workaddress\\github-token.env 的 GITHUB_TOKEN；
      Gitee 取 git remote gitee URL 内嵌口令。不回显明文。
"""
import argparse
import json
import os
import re
import subprocess
import sys
import urllib.parse
import urllib.request

ENV_FILE = r"E:\workaddress\github-token.env"
GH_OWNER, GH_REPO = "180lisilence", "couplet-daquan"
GEE_OWNER, GEE_REPO = "lcllllllliiiiiii", "couplet-daquan"


def load_env():
    env = {}
    if os.path.isfile(ENV_FILE):
        for line in open(ENV_FILE, encoding="utf-8"):
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            env[k.strip()] = v.strip().strip('"').strip("'")
    return env


def http(method, url, token, body=None, raw=None, ctype=None, timeout=60):
    h = {"Accept": "application/vnd.github+json", "User-Agent": "couplet-publish"}
    if token:
        h["Authorization"] = "token " + token
    data = None
    if raw is not None:
        data = raw
        h["Content-Type"] = ctype or "application/octet-stream"
    elif body is not None:
        data = json.dumps(body).encode("utf-8")
        h["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            txt = r.read().decode("utf-8", "ignore")
            return r.status, (json.loads(txt) if txt else {})
    except urllib.error.HTTPError as e:
        txt = e.read().decode("utf-8", "ignore")
        try:
            return e.code, json.loads(txt)
        except Exception:
            return e.code, {"raw": txt}


def curl_upload(args):
    r = subprocess.run(["curl.exe", "-sS", "--max-time", "300", "-w",
                        "\n%{http_code}"] + args,
                       capture_output=True, text=True)
    body, _, code = r.stdout.rpartition("\n")
    try:
        return int(code), json.loads(body) if body.strip() else {}
    except Exception:
        return int(code or "0"), {"raw": body[:300], "err": r.stderr[:300]}


def github_release(token, tag, notes, hap, asset_name):
    base = "https://api.github.com/repos/%s/%s" % (GH_OWNER, GH_REPO)
    st, rel = http("GET", base + "/releases/tags/" + tag, token)
    if st == 200:
        print("GitHub Release 已存在：%s" % tag)
    else:
        st, rel = http("POST", base + "/releases", token, body={
            "tag_name": tag, "name": tag, "body": notes, "target_commitish": "main",
            "draft": False, "prerelease": False,
        })
        if st not in (200, 201):
            sys.exit("GitHub 建 Release 失败 %s: %s" % (st, json.dumps(rel, ensure_ascii=False)[:300]))
        print("GitHub Release 已建：%s" % tag)

    rid = rel["id"]
    st, assets = http("GET", base + "/releases/%d/assets" % rid, token)
    asset_list = assets if isinstance(assets, list) else assets.get("assets", [])
    existing = {a["name"]: a for a in asset_list} if st == 200 else {}
    if asset_name in existing:
        print("GitHub 资产已存在，跳过：%s" % asset_name)
        return existing[asset_name]["browser_download_url"]

    up = ("https://uploads.github.com/repos/%s/%s/releases/%d/assets?name=%s"
          % (GH_OWNER, GH_REPO, rid, urllib.parse.quote(asset_name)))
    args = ["-X", "POST", "-H", "Authorization: token " + token,
            "-H", "Content-Type: application/octet-stream",
            "--data-binary", "@" + hap, up]
    st, a = curl_upload(args)
    if st not in (200, 201):
        sys.exit("GitHub 上传资产失败 %s: %s" % (st, json.dumps(a, ensure_ascii=False)[:300]))
    print("GitHub 资产已上传：%s (%d B)" % (asset_name, os.path.getsize(hap)))
    return a["browser_download_url"]


def gitee_token():
    p = subprocess.run(["git", "-C", os.path.dirname(os.path.dirname(
        os.path.abspath(__file__))), "remote", "get-url", "gitee"],
        capture_output=True, text=True)
    pr = urllib.parse.urlparse(p.stdout.strip())
    return pr.password or os.environ.get("GITEE_TOKEN", "")


def gitee_release(token, tag, notes, hap, asset_name):
    base = "https://gitee.com/api/v5/repos/%s/%s" % (GEE_OWNER, GEE_REPO)
    st, rels = http("GET", base + "/releases?per_page=20", token)
    rel = next((r for r in rels if r.get("tag_name") == tag), None) if st == 200 else None
    if rel:
        print("Gitee Release 已存在：%s" % tag)
    else:
        st, rel = http("POST", base + "/releases", token, body={
            "tag_name": tag, "name": tag, "body": notes,
            "target_commitish": "main", "prerelease": False,
        })
        if st not in (200, 201):
            sys.exit("Gitee 建 Release 失败 %s: %s" % (st, json.dumps(rel, ensure_ascii=False)[:300]))
        print("Gitee Release 已建：%s" % tag)

    rid = rel["id"]
    st, atts = http("GET", base + "/releases/%d" % rid, token)
    atts = atts.get("assets", []) if isinstance(atts, dict) else []
    if any(a.get("name") == asset_name for a in atts):
        print("Gitee 资产已存在，跳过：%s" % asset_name)
        return
    up = base + "/releases/%d/attach_files" % rid
    args = ["-X", "POST", up,
            "-F", "access_token=" + token,
            "-F", "release_id=%d" % rid,
            "-F", "file=@%s;type=application/octet-stream" % hap]
    st, a = curl_upload(args)
    if st not in (200, 201):
        sys.exit("Gitee 上传资产失败 %s: %s" % (st, json.dumps(a, ensure_ascii=False)[:300]))
    print("Gitee 资产已上传：%s (%d B)" % (asset_name, os.path.getsize(hap)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--platform", choices=["github", "gitee", "both"], default="both")
    ap.add_argument("--hap", required=True)
    ap.add_argument("--tag", required=True)
    a = ap.parse_args()

    notes = json.load(open(os.path.join(os.path.dirname(os.path.dirname(
        os.path.abspath(__file__))), "latest.json"), encoding="utf-8")).get("notes", "")
    asset_name = os.path.basename(a.hap)
    env = load_env()
    token = env.get("GITHUB_TOKEN", "")

    print("tag=%s  asset=%s  hap=%d B" % (a.tag, asset_name, os.path.getsize(a.hap)))

    if a.platform in ("github", "both"):
        url = github_release(token, a.tag, notes, a.hap, asset_name)
        print("GitHub 下载：" + url)
    if a.platform in ("gitee", "both"):
        gitee_release(gitee_token(), a.tag, notes, a.hap, asset_name)


if __name__ == "__main__":
    main()
