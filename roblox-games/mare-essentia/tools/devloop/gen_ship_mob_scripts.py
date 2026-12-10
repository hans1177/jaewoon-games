#!/usr/bin/env python3
"""배·몹 Studio 촬영 스크립트 만들기 (바이브 엔진 v7 · 2026-11-29 오너: "선박 몹 제작 중 … 모두 적용").

만드는 것(studio-scripts/ 에 저장):
  mare-ship-gallery-1.json, -2.json : 등록된 배(Naval/*-v5)를 하늘 위 빈 곳에 앞·옆·뒤 세 방향으로 세우고 한 장씩 찍는다.
                                       첫 판에서 DevChecks.ships() 로 모든 배 조립 검사 숫자도 남긴다.
  mare-mob-check.json               : 기존 필드 전투 스크립트(mare-fieldcombat.json)의 시작 부분을 그대로 써서 몹을 띄운 뒤
                                       뼈대 표준(DevChecks.rigs) · 관절·발·맞는 범위(DevChecks.mobs) · 행동 기록(mobTrace) · 렉(crowd) 을 재고
                                       가까이서 대기 → 공격받음 → 쓰러짐 순서로 찍는다(v9: 카메라는 몹 너머 — 플레이어가 가리지 않게).
배를 새로 등록하면 이 도구를 다시 돌리면 된다: python3 tools/devloop/gen_ship_mob_scripts.py
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))), "tools", "devloop"))
import studio_pages  # noqa: E402  (v9: 긴 결과는 400자 자름을 피해 나눠 받는다)

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(HERE, "studio-scripts")
IDS = os.path.join(GAME, "src", "ReplicatedStorage", "Shared", "AssetIds.luau")

DC = "require(game:GetService('ReplicatedStorage').Shared.DevChecks)"


def luau(code):
    return {"type": "luau", "ctx": "Client", "code": code}


def checked(expr, tag):
    return luau(f"local ok,r=pcall(function() return {DC}.{expr} end) return if ok then r else '{tag} error '..tostring(r)")


BIND_CAM = ("for _,g in ipairs(game.Players.LocalPlayer.PlayerGui:GetChildren()) do if g:IsA('ScreenGui') then g.Enabled=false end end "
            "local RS=game:GetService('RunService') pcall(function() RS:UnbindFromRenderStep('MareShot') end) "
            "pcall(function() RS:UnbindFromRenderStep('FcCam') end) "
            "RS:BindToRenderStep('MareShot',Enum.RenderPriority.Last.Value+2,function() local cam=workspace.CurrentCamera "
            "local cf=workspace:GetAttribute('ShotCF') if cf then cam.CameraType=Enum.CameraType.Scriptable cam.CFrame=cf "
            "cam.FieldOfView=workspace:GetAttribute('ShotFov') or 65 end end) return 'bound'")
WAIT_ASSETS = ("local RS=game:GetService('ReplicatedStorage') local t=os.clock() "
               "while not RS:GetAttribute('MareAssetsSettled') and os.clock()-t<40 do task.wait(1) end "
               "local g=RS:FindFirstChild('MareAssets') and RS.MareAssets:FindFirstChild('Naval') local n=0 "
               "for _,m in ipairs(g and g:GetChildren() or {}) do if string.sub(m.Name,-3)=='-v5' then n+=1 end end "
               "return 'ASSETS settled='..tostring(RS:GetAttribute('MareAssetsSettled'))..' navalV5='..n")


def ships():
    text = open(IDS, encoding="utf-8").read()
    return sorted(set(re.findall(r'"Naval/([a-z_]+-v5)"', text)))


def ship_gallery():
    names = ships()
    half = (len(names) + 1) // 2
    files = []
    for idx, chunk in enumerate((names[:half], names[half:]), 1):
        steps = [{"type": "wait", "ms": 35000}, luau(BIND_CAM), luau(WAIT_ASSETS)]
        if idx == 1:
            steps += studio_pages.steps("ships", "ships", "60", 18, DC)
        for n in chunk:
            steps.append(checked(f"stageShip('{n}')", "STAGE"))
            steps.append({"type": "wait", "ms": 1500})
            short = n[:-3]
            steps.append({"type": "capture", "name": f"ship_{short}",
                          "expect": f"'{short}' 배가 앞·옆·뒤 세 방향으로 보이고, 돛·돛대·대포가 선체에 붙어 있으며 조각이 떨어져 있지 않다"})
        steps.append(luau("local s=workspace:FindFirstChild('MareShipStage') if s then s:Destroy() end workspace:SetAttribute('ShotCF',nil) return 'stage cleared'"))
        path = os.path.join(OUT, f"mare-ship-gallery-{idx}.json")
        json.dump(steps, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        files.append((path, len(chunk)))
    return files


NEAREST_SHOT = ("local f=workspace:FindFirstChild('FieldScene') local ch=game.Players.LocalPlayer.Character "
                "local me=ch and ch:FindFirstChild('HumanoidRootPart') local best,bd=nil,1e9 "
                "for _,m in ipairs(f and f:GetChildren() or {}) do if m:IsA('Model') and m.Name=='FieldEnemy' then "
                "local d=me and (m:GetPivot().Position-me.Position).Magnitude or 0 if d<bd then best,bd=m,d end end end "
                "if not best then return 'MOBSHOT none' end local cf,size=best:GetBoundingBox() "
                "local far=math.max(8,size.Y*2.2) workspace:SetAttribute('ShotFov',45) "
                "local away=me and (cf.Position-me.Position)*Vector3.new(1,0,1) or cf.LookVector local dir=away.Magnitude>0.1 and away.Unit or Vector3.new(0,0,1) "
                "local side=Vector3.new(-dir.Z,0,dir.X) "
                "workspace:SetAttribute('ShotCF',CFrame.lookAt(cf.Position+dir*far+side*far*0.35+Vector3.new(0,size.Y*0.3,0),cf.Position)) "
                "return 'MOBSHOT '..tostring(best:GetAttribute('MotionRole') or best.Name)..string.format(' d=%.1f h=%.1f',bd,size.Y)")


def mob_check():
    base = json.load(open(os.path.join(OUT, "mare-fieldcombat.json"), encoding="utf-8"))
    # 시작 부분(설정 → 필드 시작 → 카메라 → 장면 확인 → 대기)만 그대로 쓴다
    start = base[:8]
    steps = list(start)
    # 뼈대 표준(ANIMAL_RIG_MOTION 1·2절): 등록된 몹·동물 모델 전부
    steps += studio_pages.steps("rigs", "rigs", "", 12, DC)
    steps.append(checked("mobs()", "CHECK mobs=FAIL"))
    steps.append(checked("crowd()", "CHECK crowd=FAIL"))
    steps.append(checked("mobTrace(8)", "MOBTRACE"))
    steps.append(luau(BIND_CAM))
    steps.append(luau(NEAREST_SHOT))
    steps.append({"type": "wait", "ms": 600})
    steps.append({"type": "capture", "name": "mob_idle", "expect": "몹이 땅 위에 서 있고(박히거나 뜨지 않음) 무기가 손에 붙어 있다"})
    steps.append(luau("workspace:SetAttribute('DevFieldSkill','attack') return 'attack'"))
    steps.append({"type": "wait", "ms": 250})
    steps.append(luau(NEAREST_SHOT))
    steps.append({"type": "capture", "name": "mob_hit", "expect": "공격받은 몹이 맞는 반응을 보이고 관절이 꺾이지 않는다"})
    steps.append(luau("workspace:SetAttribute('DevFieldSkill','heavy') return 'heavy'"))
    steps.append({"type": "wait", "ms": 1200})
    steps.append(luau(NEAREST_SHOT))
    steps.append({"type": "capture", "name": "mob_after", "expect": "몹 동작(공격·쓰러짐 등)이 자연스럽고 몸이 땅에 박히지 않는다"})
    steps.append(checked("mobTrace(6)", "MOBTRACE"))
    steps.append(checked("mobs()", "CHECK mobs=FAIL"))
    path = os.path.join(OUT, "mare-mob-check.json")
    json.dump(steps, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return path


def main():
    for path, n in ship_gallery():
        print(f"{os.path.basename(path)}: 배 {n}척")
    print(os.path.basename(mob_check()) + ": 몹 검사")


if __name__ == "__main__":
    main()
