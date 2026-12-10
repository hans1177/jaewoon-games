#!/usr/bin/env python3
"""버그 재현 촬영 만들기 (바이브 엔진 v6 QA · 2026-11-29).

사용자가 말한 문제를 바로 촬영 스크립트로 만든다: 새 게임 → (항구 장면) → (창 열기/개발 호출) → 사진(볼 것) + 자동 판정.
고친 뒤 같은 스크립트를 다시 돌려 전후를 비교한다(studio_report --prev).
사용: repro_new.py <이름> "<볼 것(정상이라면 이렇게 보여야 함)>" [--tab trade] [--dev 개발호출] [--port london] [--clock 13]
결과: roblox-games/mare-essentia/tools/devloop/studio-scripts/repro-<이름>.json
"""
import json
import os
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
SD = os.path.join(ROOT, "roblox-games/mare-essentia/tools/devloop")
sys.path.insert(0, SD)
from studio_shots import capture, check_step, clock_step  # noqa: E402


def arg(argv, k, d=None):
    return argv[argv.index(k) + 1] if k in argv else d


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    name, expect = argv[0], argv[1]
    base = json.load(open(os.path.join(SD, "studio-scripts/mare-playbot.json"), encoding="utf-8"))[:3]
    steps = list(base) + [{"type": "wait", "ms": 3000},
                          {"type": "luau", "ctx": "Client", "code": "workspace:SetAttribute('DevCall','HudOnly') task.wait(1.5) return 'REPRO hud'"}]
    port = arg(argv, "--port")
    if port:
        steps.append({"type": "luau", "ctx": "Client", "code": f"local ok,err=pcall(function() require(game:GetService('ReplicatedStorage').Shared.PortScene).build({{portId='{port}',portName='{port}',level=3,shipId='galleon',hasShipyard=true,facilities={{}},storyCount=0,companions={{}}}},function() end) end) return 'REPRO port '..tostring(ok)..' '..tostring(err)"})
        steps.append({"type": "wait", "ms": 6000})
    if arg(argv, "--clock"):
        steps.append(clock_step(float(arg(argv, "--clock"))))
    if arg(argv, "--tab"):
        steps.append({"type": "luau", "ctx": "Client", "code": f"workspace:SetAttribute('DevCall','Tab:{arg(argv, '--tab')}') task.wait(2) return 'REPRO tab'"})
    if arg(argv, "--dev"):
        steps.append({"type": "luau", "ctx": "Client", "code": f"workspace:SetAttribute('DevResult',nil) workspace:SetAttribute('DevCall','{arg(argv, '--dev')}') for i=1,16 do task.wait(0.25) if workspace:GetAttribute('DevResult') then break end end return 'REPRO dev '..tostring(workspace:GetAttribute('DevResult'))"})
    steps += [capture(f"repro_{name}", expect), check_step("all")]
    out = os.path.join(SD, f"studio-scripts/repro-{name}.json")
    json.dump(steps, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"재현 촬영: {os.path.relpath(out, ROOT)} ({len(steps)}단계) → studio_queue.py --ref <가지> --script 이 파일")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
