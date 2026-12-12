--!nonstrict
-- Presentation only. The order comes from Trade.HaggleStart; this never creates an input or computes a grade.
local H={}
local profiles={
	tea={
		kind="tea", title="덖는 차의 박자", intro="찻잎을 판정선에 맞춰 눌러요 · 띠는 유지 후 떼기",
		ready="덖을 준비", pads={"팬에 올리기","잎 뒤집기","팬에서 내리기"},
		beat={"sfx_workshop_chop","sfx_book_turn","sfx_contract_stamp"}, finish="찻잎의 박자",
		colors={{220,160,104},{145,194,136},{226,194,122}}, ground={29,35,28}, tone={163,180,116},
	},
	loom={
		kind="loom", title="직조의 박자", intro="셔틀이 중앙에 닿으면 해당 줄 버튼 · 띠는 유지 후 떼기",
		ready="베틀 준비", pads={"위 줄","가운데 줄","아래 줄"},
		beat={"sfx_rope_pull","sfx_book_turn","sfx_workshop_chop"}, finish="셔틀의 박자",
		colors={{211,152,113},{226,190,124},{137,187,178}}, ground={39,29,27}, tone={215,169,111},
	},
	fiber={
		kind="fiber", title="섬유 선별의 박자", intro="섬유를 판정선에서 골라요 · 띠는 유지 후 떼기",
		ready="선별 준비", pads={"왼쪽 결","가운데 결","오른쪽 결"},
		beat={"sfx_book_turn","sfx_rope_pull","sfx_book_turn"}, finish="섬유 선별",
		colors={{222,180,148},{157,203,178},{188,166,222}}, ground={39,31,40}, tone={196,162,171},
	},
	spice={
		kind="spice", title="향신료의 박자", intro="향신료를 저울 눈금에 맞춰요 · 띠는 유지 후 떼기",
		ready="저울 준비", pads={"왼쪽 저울","가운데 저울","오른쪽 저울"},
		beat={"sfx_workshop_chop","sfx_contract_stamp","sfx_book_turn"}, finish="저울의 박자",
		colors={{228,162,94},{225,192,112},{153,182,131}}, ground={43,31,24}, tone={207,161,99},
	},
	heavy={
		kind="heavy", title="화물 점검의 박자", intro="선택 화물을 판정선에 맞춰요 · 띠는 유지 후 떼기",
		ready="화물 점검 준비", pads={"왼쪽 받침","가운데 받침","오른쪽 받침"},
		beat={"sfx_rope_pull","sfx_workshop_chop","sfx_contract_stamp"}, finish="화물 점검",
		colors={{205,151,109},{171,191,157},{182,170,211}}, ground={31,34,40}, tone={169,155,122},
	},
	default={
		kind="default", title="교역품의 박자", intro="이 상품이 판정선에 닿을 때 터치 · 띠는 유지 후 떼기",
		ready="상품 확인", pads={"왼쪽","가운데","오른쪽"},
		beat={"sfx_click","sfx_book_turn","sfx_contract_stamp"}, finish="교역품의 박자",
		colors={{219,154,102},{132,201,175},{196,164,221}}, ground={35,29,41}, tone={174,145,168},
	},
}
function H.forGood(id,kind)
	if id=="tea" then return profiles.tea end
	if id=="cloth" or id=="silk" then return profiles.loom end
	if kind=="textile" then return profiles.fiber end
	if kind=="spice" then return profiles.spice end
	if kind=="ore" or kind=="timber" or kind=="gem" then return profiles.heavy end
	return profiles.default
end

-- delta is the server note time minus Workspace:GetServerTimeNow() elapsed.
-- Every profile reaches its own visible judgment line at exactly delta==0.
function H.position(kind,lane,index,delta,lead,held)
	local d = if held then 0 else math.clamp(delta/lead,-.16,1)
	if kind=="loom" then
		local dir=if lane==1 or (lane==2 and index%2==0) then -1 else 1
		return .5+dir*.46*d,.5,dir*math.clamp(d*12,-8,12)
	end
	local turn=0
	if kind=="tea" then
		if lane==1 then turn=math.sin(d*math.pi*2)*7
		elseif lane==2 then turn=math.sin(d*math.pi)*31
		else turn=-14*d end
	elseif kind=="fiber" then turn=math.sin(d*math.pi*2)*5 end
	return .5,.82-.76*d,turn
end
return H
