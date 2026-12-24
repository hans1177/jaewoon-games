--!strict
-- [복장 2단계 얼굴 2026-12-24] 선장·주민 기본 얼굴 데칼(1517 화풍, 지역 4 × 성별 2 × 표정 2).
-- 원본: tools/faces/draw_faces.py (PROJECT_ORIGINAL_ART) → Portraits/face_<지역>_<m|f>_<idle|smile>.
-- 등록 번호가 아직 없으면 nil → 호출 쪽은 기존 기본 얼굴을 유지한다.
local M = {}
local REGION: { [string]: string } = {
	korea = "eastasia", china = "eastasia", japan = "eastasia", seasia = "eastasia",
	ottoman = "mideast", desert = "mideast",
	swahili = "southafrica", wafrica = "southafrica", malabar = "southafrica",
}
function M.key(culture: string?, female: boolean, smile: boolean): string
	local region = (culture and REGION[culture]) or "europe"
	return "Portraits/face_" .. region .. "_" .. (if female then "f" else "m") .. "_" .. (if smile then "smile" else "idle")
end
-- [2026-12-24 오너 실기기 '얼굴 없어' + Studio run 51478776093] 등록된 얼굴 이미지가 화면에 안 그려짐(이미지 심사 미통과 추정)
-- → 심사 통과 확인 전까지 꺼서 기본 얼굴을 쓴다. 통과 확인되면 true로.
M.ENABLED = false
function M.texture(ids: { [string]: any }, culture: string?, female: boolean, smile: boolean): string?
	if not M.ENABLED then return nil end
	local id = ids[M.key(culture, female, smile)]
	if type(id) == "number" and id > 0 then return "rbxassetid://" .. tostring(id) end
	return nil
end
return M
