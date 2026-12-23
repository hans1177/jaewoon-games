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
function M.texture(ids: { [string]: any }, culture: string?, female: boolean, smile: boolean): string?
	local id = ids[M.key(culture, female, smile)]
	if type(id) == "number" and id > 0 then return "rbxassetid://" .. tostring(id) end
	return nil
end
return M
