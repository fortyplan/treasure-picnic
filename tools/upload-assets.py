#!/usr/bin/env python3
"""assets/nature의 모델과 텍스처를 Roblox에 올리고 애셋 번호를 출력한다.

GitHub Actions(.github/workflows/upload-assets.yml)에서만 돌린다. API 키는 GitHub Secrets에만 있다.
키 권한: asset:read, asset:write
사용: python3 tools/upload-assets.py kit.glb leaves.png ...
"""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "assets" / "nature"
API = "https://apis.roblox.com/assets/v1"
TYPES = {".glb": ("Model", "model/gltf-binary"), ".png": ("Image", "image/png")}


def curl(*args):
    done = subprocess.run(["curl", "-sS", "-w", "\n%{http_code}", *args], capture_output=True, text=True)
    body, _, status = done.stdout.rpartition("\n")
    return status, body or done.stderr


def key_header():
    # 키가 명령줄(프로세스 목록)에 보이지 않게 파일로 넘긴다
    path = Path(os.environ.get("RUNNER_TEMP", "/tmp")) / "roblox-header"
    path.touch(mode=0o600)
    path.write_text("x-api-key: " + os.environ["ROBLOX_API_KEY"].strip())
    return "@" + str(path)


def creator():
    universe = "".join(c for c in os.environ["UNIVERSE_ID"] if c.isdigit())
    status, body = curl(f"https://games.roblox.com/v1/games?universeIds={universe}")
    data = json.loads(body).get("data") if status == "200" else None
    if not data:
        sys.exit(f"게임 주인을 찾지 못했습니다 (HTTP {status}): {body}")
    owner = data[0]["creator"]
    print(f"게임 주인: {owner['type']}")
    return {"groupId" if owner["type"] == "Group" else "userId": str(owner["id"])}


def upload(name, owner, header):
    path = ROOT / name
    kind, mime = TYPES[path.suffix]
    request = {
        "assetType": kind,
        "displayName": f"TP Nature {path.stem}",
        "description": "Trees, bushes and rocks for the park map. Based on a CC0 kit by Quaternius.",
        "creationContext": {"creator": owner},
    }
    status, body = curl(
        "-X", "POST", f"{API}/assets", "-H", header,
        "--form-string", "request=" + json.dumps(request),
        "-F", f"fileContent=@{path};type={mime}",
    )
    if status != "200":
        sys.exit(f"::error::{name} 업로드 실패 (HTTP {status}): {body}")
    operation = json.loads(body)
    for wait in (2, 3, 5, 8, 13, 20, 30, 30, 30, 30):
        if operation.get("done"):
            break
        time.sleep(wait)
        status, body = curl(f"{API}/{operation['path']}", "-H", header)
        if status == "200":
            operation = json.loads(body)
        else:
            print(f"  상태 확인 HTTP {status}: {body}")
    if not operation.get("done") or "response" not in operation:
        sys.exit(f"::error::{name} 처리 실패: {json.dumps(operation)}")
    result = operation["response"]
    print(f"ASSET {name} {result['assetId']} {json.dumps(result.get('moderationResult'))}", flush=True)


def main():
    header, owner = key_header(), creator()
    for name in sys.argv[1:]:
        upload(name, owner, header)


main()
