--!nonstrict
-- 완전히 창작된 한 주민 사건. 도시 정책·재판 기능·채무 시스템을 나타내지 않는다.
local Case = {
	id = "courtroom_books",
	docket = "장부 18호",
	title = "법정에 들어온 장부",
	portId = "antwerp",
	place = "안트베르펀 시가지 기록실",
}
local CREDIT = "courtroom_books_creditor_ledger"
local RECEIPT = "courtroom_books_debtor_receipt"
local VERDICT = "courtroom_books_personal_verdict"

Case.Events = {
	{
		id = CREDIT, title = "직물점 원장", chapter = Case.title, portId = Case.portId,
		journalOnly = true, art = "library", npc = "직물점 장부지기",
		lines = {
			"시가지 안쪽 기록실에 직물점 원장이 놓인다. 바깥 비에 팔다 남은 천 냄새가 섞여 들어온다.",
			"장부 18호, 4일. 회색 리넨 두 필을 넘겼고 대금은 외상으로 적었다. 뒷장의 여백에는 '아직 받지 못함'이라고 쓰여 있다.",
			"장부지기는 원장을 손으로 눌렀다. “천을 내어 준 날의 기록입니다. 나중에 누가 대금을 받았는지는 이 장에는 없어요.”",
		},
		choices = {
			{ text = "원장을 확인하고 받은 날과 거래번호를 적는다", effect = {}, result = "장부 18호의 직물점 원장을 확인했다. 4일의 물건 인도는 근거가 있지만, 나중에도 돈을 받지 못했는지는 이 장만으로 알 수 없다." },
		},
	},
	{
		id = RECEIPT, title = "접힌 완납 영수증", chapter = Case.title, portId = Case.portId,
		journalOnly = true, art = "library", npc = "염색공 조합의 회계인",
		lines = {
			"옆 기록탁에서 조합 회계인이 자루 안의 문서를 꺼낸다. 가게에서 가져온 원장과 다른 곳에서 보관한 영수증이다.",
			"장부 18호, 9일. 회색 리넨 두 필의 대금 전액을 받았다는 문장 옆에 직물점 장부지기의 인장과 서명이 있다.",
			"회계인은 접힌 종이를 편다. “4일은 천을 받은 날이고, 9일은 돈을 낸 날입니다. 기록이 서로 다른 날을 말하는 게 아닐까요?”",
		},
		choices = {
			{ text = "영수증 원본의 거래번호·지급일·서명을 대조한다", effect = {}, result = "장부 18호의 별도 완납 영수증을 확인했다. 9일에 같은 거래의 대금을 받았다는 근거다. 직물점 원장을 확인해야 두 장이 말하는 차이를 정리할 수 있다." },
		},
	},
	{
		id = VERDICT, title = "어느 날의 기록인가", chapter = Case.title, portId = Case.portId,
		journalOnly = true, art = "library", npc = "시가지 기록관",
		requires = { { id = CREDIT, choice = 1 }, { id = RECEIPT, choice = 1 } },
		lines = {
			"기록관이 두 기록을 날짜순으로 놓는다. 모두 장부 18호다. 뒤쪽의 영수증은 앞장의 외상 기록과 같은 천 두 필을 가리킨다.",
			"“원장에는 인도, 영수증에는 뒤늦은 지급이 적혀 있어요. 서로 거짓말을 한 것이 아니라 서로 다른 날을 기록했군요.”",
			"서류 한 장을 건너뛰면, 이미 돈을 낸 사람이 다시 대금을 내게 된다. 당신은 두 기록을 어떻게 남길까?",
		},
		choices = {
			{ text = "완납 의견과 두 장의 근거를 함께 남긴다", effect = {}, result = "기록관은 이 사건 파일에 완납 의견을 남겼다. 원장과 영수증은 날짜순으로 첨부했다. 다른 사건의 법과 판결이 바뀐 것은 아니다." },
			{ text = "판단을 보류하고 독립 대조를 요청한다", effect = {}, result = "기록관은 재청구 의견을 보류하고 두 원본을 함께 봉인했다. 독립 확인을 요청했다는 사실만 자신의 사건 기록에 남겼다." },
		},
	},
}

-- 서버가 기록한 표준 Story 선택만 읽어 개인 저널에 표시한다. 문서나 판정을 클라이언트가 보내지 않는다.
function Case.viewOf(state, blocked)
	local seen = state.story or {}
	local ledger = seen[CREDIT]==1
	local receipt = seen[RECEIPT]==1
	local atPlace = state.portId==Case.portId
	if not (atPlace or ledger or receipt) then return nil end
	local choice = if ledger and receipt then Case.Events[3].choices[seen[VERDICT]] else nil
	local scenes = {}
	if atPlace and not choice then
		for _, event in ipairs(Case.Events) do
			if not blocked(state,event) then
				local choices = {}
				for index, def in ipairs(event.choices) do table.insert(choices,{index=index,text=def.text}) end
				table.insert(scenes,{id=event.id,title=event.title,chapter=Case.title,art=event.art,
					npc=event.npc,lines=event.lines,choices=choices})
			end
		end
	end
	return {id=Case.id,title=Case.title,docket=Case.docket,place=Case.place,
		ledger=ledger,receipt=receipt,atPlace=atPlace,done=choice~=nil,result=choice and choice.result or nil,scenes=scenes}
end

return Case
