# 마레 주민 복장 원본 정규화 보류

이 폴더의 네 파일은 Studio #4187 실제 실패 자산에 대응하는 **보류 파생본**이다. 활성 키, Roblox 등록·권한, 장부, 승인, 게임 파일은 바꾸지 않는다. 각 라이선스 파일의 해시가 일치하는 파일에만 이 기록이 적용된다.

## 무엇이 재현됐는가
- `male_peasant_arms`, `male_ranger_arms`, `female_ranger_arms`: 기존 Roblox 모델에서 보이는 MeshPart의 Bone이 모두 0. 원본 GLB에는 어깨, 팔꿈치, 손에 실제 좌우 가중치가 있다. 원본의 복수 재질 primitive를 같은 스킨과 기존 계산 결과를 공유하는 단일 primitive 노드로 분리한 실험이며 BIN 바이트, 가중치, 삼각형, 재질은 유지한다. 플랫폼 장애 원인이 복수 재질이라는 단정은 아니다.
- `female_ranger_legs`: 기존 Roblox 모델에는 골반과 대퇴만 있고 좌우 종아리가 빠져 있다. 원본의 영향 2번 세트(`JOINTS_1/WEIGHTS_1`)가 실제로 양수인 685 정점 중 6곳만 4개 이내로 정규화했다. 종아리 영향의 좌 194/우 177 정점과 형상, 재질, 기준 포즈를 보존했다. 끝단 발에는 원래 가중치가 없다.
- 대조 자산 `female_peasant_arms`은 #4187에서 Bone 51개가 로드됐다. 농부 바지는 같은 본 위치지만 순찰복과 밑단·너비·재질이 달라 대체하지 않는다.

## 업로드 없이 실제 Studio에서 확인
1. 공식 [Studio Importer](https://create.roblox.com/docs/studio/importer)에서 저장하지 않을 빈 복제 프로젝트에 열고, **Upload to Roblox를 끈 상태**로 원본 대조군과 후보를 각각 가져온다. 리그/스킨 경고가 있으면 결과를 남긴다. 이 작업은 메인 Runner 대기열과 별도다.
2. Explorer에서 로컬 모델 하나를 선택해 아래 읽기 전용 코드를 Command Bar에서 실행한다. 팔은 `mode="arms"`, 바지만 `mode="legs"`로 설정한다. Bone 이름만 통과했다고 피부 변형이나 권한까지 통과한 것이 아니다.
3. 동일 복제 프로젝트에서 후보의 실제 왼쪽과 오른쪽 어깨·팔꿈치·손, 또는 골반·무릎·발목을 각각 굽혀 메시가 따라오는지 앞·옆·뒤, 준비·굽힘·회복에서 정지 대조군과 비교한다. 몸과 소매/바지가 분리되거나 기존 재질이 사라지면 실패. 스튜디오가 남기는 실제 Bone 계층과 시험 결과를 정확한 후보 해시와 함께 기록한다.
4. 승인된 현재 경로와 실제 Universe 사용 권한을 검증하기 전에는 활성 모델 교체 금지. 다리 후보의 끝단 발 Bone이 또 빠졌고 새 Roblox ID를 사용한다면 #18986의 기존 4개 ID 제한 때문에 별도 증거와 허가가 필요하다. 현 ID 교체나 새 ID는 이 기록으로 허가되지 않는다.

```luau
-- Read-only check for ONE locally imported unsaved outfit; no upload, save, permissions, or asset ID writes.
local mode = "arms" -- use "legs" only when the selected local candidate is female ranger pants
local run = game:GetService("RunService")
assert(run:IsStudio() and not run:IsRunning(),"STUDIO_EDIT_MODE_REQUIRED")
assert(mode=="arms" or mode=="legs","OUTFIT_MODE_REQUIRED")
local s=game:GetService("Selection"):Get()
assert(#s==1 and s[1]:IsA("Model"),"SELECT_EXACTLY_ONE_LOCAL_MODEL")
local root=s[1]
local partCount,sourceFrame=0,false
local sides={l={upper=false,lower=false,terminal=false},r={upper=false,lower=false,terminal=false}}
local topology={}
local a,b,c=if mode=="arms" then "upperarm" else "thigh",if mode=="arms" then "lowerarm" else "calf",if mode=="arms" then "hand" else "foot"
local function direct(parent,child)
 return parent and child and child.Parent==parent and child.CFrame.Position.Magnitude>0.0001
end
for _,mesh in root:GetDescendants() do
 if not mesh:IsA("MeshPart") or mesh.Transparency>=0.95 then continue end
 partCount+=1
 local found={}
 for _,bone in mesh:GetDescendants() do
  if bone:IsA("Bone") and bone:FindFirstAncestorWhichIsA("MeshPart")==mesh then
   local n=bone.Name:lower()
   if found[n]==nil then found[n]=bone else found[n]=false end
  end
 end
 local left,right=found[a.."_l"],found[a.."_r"]
 local pelvis,spine,rest=found.pelvis,found.spine_03,found.root
 if left and right then
  local across=right.WorldPosition-left.WorldPosition
  local up=if pelvis and spine then spine.WorldPosition-pelvis.WorldPosition elseif pelvis and rest then pelvis.WorldPosition-rest.WorldPosition else Vector3.zero
  sourceFrame=sourceFrame or (across.Magnitude>=0.0001 and up.Magnitude>=0.001 and across.Unit:Cross(up.Unit).Magnitude>=0.001)
 end
 local recorded={}
 for side,out in sides do
  local upper,lower,terminal=found[a.."_"..side],found[b.."_"..side],found[c.."_"..side]
  local upperReady=direct(upper,lower)
  local terminalReady=direct(lower,terminal)
  out.upper=out.upper or (upperReady==true)
  out.terminal=out.terminal or (terminalReady==true)
  out.lower=out.lower or (if mode=="arms" then terminalReady==true else upperReady==true)
  recorded[side]={upper=upperReady==true,lower=lower~=nil and lower~=false,terminal=terminalReady==true}
 end
 table.insert(topology,{mesh=mesh.Name,bySide=recorded})
end
local pass=partCount>0 and sourceFrame and sides.l.upper and sides.r.upper and sides.l.lower and sides.r.lower
local report={mode=mode,model=root.Name,visibleParts=partCount,sourceFrame=sourceFrame,bySide=sides,perMesh=topology,
 geometricPrerequisitesPass=pass,skinDeformationNotObserved=true,registeredUniversePermissionNotObserved=true,uploadOffStateNotObservableByProbe=true}
print("MARE_NATIVE_OUTFIT_LOCAL_OBSERVATION "..game:GetService("HttpService"):JSONEncode(report))
assert(pass,"MARE_NATIVE_OUTFIT_REQUIRED_BONES_MISSING")

```

