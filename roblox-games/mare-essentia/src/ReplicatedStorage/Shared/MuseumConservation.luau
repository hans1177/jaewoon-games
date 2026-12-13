--!nonstrict
-- One private museum research pilot. Exact timestamps live in the existing
-- server-owned academy ledger; they are not an asset ID, discovery, or reward.
local M={}
M.Case=table.freeze({
	port="copenhagen", card="relic_runestone", scholar="worm", published=1643,
	exhibit="museum:copenhagen:runestone:exhibit",
	preserve="museum:copenhagen:runestone:preserve",
	study="museum:copenhagen:runestone:study",
	name="룬석 보존 기록",
	notes="원석에 표시를 덧대지 않고 글자 위치와 마모된 부분을 따로 기록한다.",
	finding="옛 모사본과 원석을 대조해 남은 글자, 닳은 자리, 해석이 불확실한 부분을 구분했다.",
	reference="올레 보름, Danicorum monumentorum libri sex (1643)",
})
local C=M.Case

local function timestamp(last,key,day)
	local stamp=last and last[key]
	return if type(stamp)=="number" and stamp>=0 and stamp<=day and stamp%1==0 then stamp else nil
end

-- Called after a real existing Expo selected and admitted this exact owned relic.
function M.recordExhibit(state,last,cardId,hasMuseum)
	if state.portId~=C.port or cardId~=C.card or not hasMuseum
		or not (state.discovered and state.discovered[C.card]==true) then return end
	if not timestamp(last,C.exhibit,state.day) then last[C.exhibit]=state.day end
end

function M.progress(state,hasMuseum,scholar,year,hasStudyFacility)
	if state.portId~=C.port then return nil end
	local owns=state.discovered and state.discovered[C.card]==true
	if not owns and not hasMuseum then return nil end
	local last=state.academy and state.academy.last
	local exhibit=timestamp(last,C.exhibit,state.day)
	local preserve=timestamp(last,C.preserve,state.day)
	local study=timestamp(last,C.study,state.day)
	local phase,message
	if not owns then phase,message="need_card","먼저 기존 룬석 지식을 발견하세요. 원본은 보관함에 남아요."
	elseif not hasMuseum then phase,message="need_museum","코펜하겐에 기존 박물관을 건축한 뒤 이곳에서 전시하세요."
	elseif exhibit==nil then phase,message="need_exhibit","코펜하겐 박람회의 실제 전시 목록에 룬석을 올리세요. 다른 항구 전시는 계산하지 않아요."
	elseif preserve==nil or preserve<exhibit then phase,message="preserve","전시에 사용한 룬석의 마모 상태와 비문 위치를 보존 장부에 기록하세요."
	elseif study~=nil and study>=preserve then phase,message="done",C.finding
	elseif not scholar or scholar.portId~=C.port or year>scholar.toYear then
		phase,message="scholar_unavailable","지금은 올레 보름과 이 연구를 진행할 수 없어요."
	elseif year<math.max(scholar.fromYear,C.published) then
		phase,message="before_publication","보존 기록은 남아요. 1643년 출판 이후 올레 보름과 문헌을 대조할 수 있어요."
	elseif not hasStudyFacility then phase,message="need_study","이 항구 서재에서 문헌을 대조해 주세요."
	elseif not (state.scholarsMet and state.scholarsMet[C.scholar]==true) then
		phase,message="meet_scholar","이 항구 학자 목록에서 올레 보름을 먼저 만나세요."
	else phase,message="study","올레 보름과 보존 기록을 읽고 1643년 석비 문헌의 모사본과 대조하세요." end
	return {label=C.name,message=message,phase=phase,
		action=if phase=="preserve" or phase=="study" then phase else nil,
		reference=if phase=="study" or phase=="done" then C.reference else nil}
end

function M.apply(state,last,requested,hasMuseum,scholar,year,hasStudyFacility)
	local view=M.progress(state,hasMuseum,scholar,year,hasStudyFacility)
	if not view then return false,"코펜하겐의 개인 박물관 보존 기록만 이어갈 수 있어요." end
	if view.phase=="done" then return false,"이미 같은 연구를 완료했어요." end
	if type(requested)~="string" or not view.action or requested~=view.action then return false,view.message end
	if requested=="preserve" then
		last[C.preserve]=state.day
		return true,"룬석 보존 기록을 남겼어요. "..C.notes
	end
	last[C.study]=state.day
	return true,C.finding
end
return M
