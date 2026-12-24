#!/usr/bin/env python3
"""tools/nature-check.luau를 Roblox 서버에서 한 번 돌리고 결과를 출력한다 (Open Cloud Luau Execution).

게임을 바꾸거나 게시하지 않는다. GitHub Actions(.github/workflows/roblox-check.yml)에서만 돌린다.
키 권한: universe.place.luau-execution-session:write, asset:read
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "https://apis.roblox.com"


def call(path, body=None):
    request = urllib.request.Request(
        API + path,
        data=json.dumps(body).encode() if body else None,
        headers={"x-api-key": os.environ["ROBLOX_API_KEY"].strip(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.status, json.loads(response.read())
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode(errors="replace")


def script():
    kit = (ROOT / "src/server/Modules/NatureKit.lua").read_text()
    # 게임 트리 밖에서 돌므로 require와 script 참조만 바꿔 끼운다
    kit, a = re.subn(r"local GameConfig = require\(.*\)", "local GameConfig = { NATURE_MODELS = { PicnicPark = true } }", kit)
    kit, b = re.subn(r"script\.Parent\.Parent:FindFirstChild\(\"NatureLooks\"\)", "nil", kit)
    if a != 1 or b != 1:
        sys.exit("::error::NatureKit.lua 모양이 바뀌어 점검 코드를 만들 수 없습니다")
    return kit.replace("\nreturn NatureKit\n", "\n") + (ROOT / "tools/nature-check.luau").read_text()


def main():
    looks = (ROOT / "src/server/NatureLooks.model.json").read_text()
    for asset in re.findall(r"rbxassetid://(\d+)", looks):
        status, body = call(f"/assets/v1/assets/{asset}")
        print("TEXTURE", asset, status, body.get("moderationResult") if status == 200 else body)
    universe, place = ("".join(c for c in os.environ[k] if c.isdigit()) for k in ("UNIVERSE_ID", "PLACE_ID"))
    status, task = call(
        f"/cloud/v2/universes/{universe}/places/{place}/luau-execution-session-tasks",
        {"script": script(), "timeout": "120s"},
    )
    if status != 200:
        sys.exit(f"::error::점검을 시작하지 못했습니다 (HTTP {status}): {task}")
    for _ in range(50):
        time.sleep(4)
        status, now = call("/cloud/v2/" + task["path"])
        if status == 200 and now["state"] not in ("QUEUED", "PROCESSING"):
            break
    else:
        sys.exit("::error::점검이 끝나지 않았습니다")
    _, logs = call("/cloud/v2/" + task["path"] + "/logs")
    print("LOGS", json.dumps(logs, ensure_ascii=False)[:4000])
    if now["state"] != "COMPLETE":
        sys.exit(f"::error::점검 실패: {json.dumps(now.get('error'), ensure_ascii=False)}")
    report = json.loads(now["output"]["results"][0])
    for mesh in report.pop("meshes"):
        print("MESH", json.dumps(mesh))
    print("REPORT", json.dumps(report, ensure_ascii=False))


main()
