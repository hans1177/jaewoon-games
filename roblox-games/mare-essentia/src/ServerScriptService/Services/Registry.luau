--!nonstrict
-- 모든 서비스를 만들어 하나의 액션 표(handlers)로 묶는다.
-- 서비스는 Roblox API를 쓰지 않으므로 서버 밖(Luau CLI)에서도 테스트할 수 있다.

-- 서비스 등록부는 이름을 키로 조회하는 이종 서비스 사전이다. 각 서비스 모듈 내부 타입 검사는 그대로 수행한다.
type ServiceMap = { [string]: any }
type ActionHandler = (any, any, any) -> (boolean, string?)
type ActionMap = { [string]: ActionHandler }

return function(D: any): { S: ServiceMap, handlers: ActionMap }
	local S: ServiceMap = {}
	S.State = require(script.Parent.State)(D)
	S.MarketClass = require(script.Parent.Market)(D)
	S.Trade = require(script.Parent.Trade)(D, S)
	S.MarketOperator = require(script.Parent.MarketOperator).bind(D, S)
	S.Perk = require(script.Parent.Perk)(D, S)
	S.Econ = require(script.Parent.Econ)(D, S)
	S.Harbor = require(script.Parent.Harbor)(D, S)
	S.Order = require(script.Parent.Order)(D, S)
	S.Room = require(script.Parent.Room)(D, S)
	S.Shipyard = require(script.Parent.Shipyard)(D, S)
	S.Battle = require(script.Parent.Battle)(D, S)
	S.Boss = require(script.Parent.Boss)(D, S)
	S.Tavern = require(script.Parent.Tavern)(D, S)
	S.TavernKitchen = require(script.Parent.TavernKitchen)
	S.Sailing = require(script.Parent.Sailing)(D, S)
	-- Capture requests have a compact Core path, not the world/quest mutation handler loop.
	S.SeaLifeCapture = require(script.Parent.SeaLifeCapture)(D, S)
	S.SeaLifeCaptureReceipts = require(script.Parent.SeaLifeCaptureReceipts)
	S.seaLifeCaptureWrite = function(previous, data, stamp, entry, reset)
		return S.SeaLifeCaptureReceipts.writeDecision(D, previous, data, stamp, entry, reset)
	end
	S.FisheryTracks = require(script.Parent.FisheryTracks)(D, S)
	S.FieldWildlifeTracks = require(script.Parent.FieldWildlifeTracks)(D)
	S.LandHuntOperations = require(script.Parent.LandHuntOperations).new(D, S.State.year)
	S.LandHuntMaterials = require(script.Parent.LandHuntMaterials)
	S.landHuntWrite = function(previous, data, stamp, entry, reset)
		return S.LandHuntMaterials.writeDecision(D, previous, data, stamp, entry, reset)
	end
	S.MineralDiscovery = require(script.Parent.MineralDiscovery)(D, S)
	S.Discovery = require(script.Parent.Discovery)(D, S)
	S.Facility = require(script.Parent.Facility)(D, S)
	S.Story = require(script.Parent.Story)(D, S)
	S.Codex = require(script.Parent.Codex)(D, S) :: any -- 타입 검사 복잡도 한계 회피(서비스 반환 표만 any, 내부는 그대로 검사)
	S.Research = require(script.Parent.Research)(D, S)
	S.Knowledge = require(script.Parent.Knowledge)(D, S)
	S.InductionWorkshop = require(script.Parent.InductionWorkshop).new(D, S)
	S.WorkshopOperator = require(script.Parent.WorkshopOperator).bind(D, S)
	S.ScholarMail = require(script.Parent.ScholarMail)(D, S)
	S.ScholarResearch = require(script.Parent.ScholarResearch)(D, S)
	S.History = require(script.Parent.History)(D, S)
	S.Stock = require(script.Parent.Stock)(D, S)
	S.People = require(script.Parent.People)(D, S)
	S.World = require(script.Parent.World)(D, S)
	S.Diplomacy = require(script.Parent.Diplomacy)(D, S)
	S.Pace = require(script.Parent.Pace)(D, S)
	S.Build = require(script.Parent.Build)(D, S)
	S.Cardbook = require(script.Parent.Cardbook)(D, S) :: any -- 타입 검사 복잡도 한계 회피
	S.Chronicle = require(script.Parent.Chronicle)(D, S)
	S.Village = require(script.Parent.Village)(D, S)
	S.Quest = require(script.Parent.Quest)(D, S)
	S.Intro = require(script.Parent.Intro)(D, S)
	S.Advice = require(script.Parent.Advice)(D, S) :: any -- 타입 검사 복잡도 한계 회피
	-- 서신은 실제 의뢰/연구를 소유한 서비스에서 만들고 같은 우편함에 읽기 전용으로 모은다.
	S.MailDocuments = function(state)
		local docs = S.ScholarMail.documents(state)
		local court = S.Facility.courtMail and S.Facility.courtMail(state)
		if court then table.insert(docs, 1, court) end
		return docs
	end
	S.FarmOperations = require(script.Parent.FarmOperations).bind(D, S)
	S.CityInvestment = require(script.Parent.CityInvestment)(D, S)
	S.View = require(script.Parent.View)(D, S)

	local handlers: ActionMap = {}
	for _, name in { "Advice", "Cardbook", "Trade", "MarketOperator", "Harbor", "Order", "Perk", "Shipyard", "Battle", "Boss", "Tavern", "Sailing", "Discovery", "InductionWorkshop", "Facility", "Story", "Codex", "Research", "Knowledge", "History", "Stock", "People", "World", "Diplomacy", "Pace", "Build", "Chronicle", "Quest", "Intro", "ScholarMail", "Econ" } do
		for action, fn in S[name].handlers do
			assert(handlers[action] == nil, "duplicate action: " .. action)
			handlers[action] = fn
		end
	end

	-- 실제 직책 요청이 성공한 경우만 입문 의뢰에 반영한다. 미리보기는 이 경로를 타지 않는다.
	local assignStation = assert(handlers.Station, "missing Station action")
	handlers.Station = function(state, payload)
		local ok, message = assignStation(state, payload)
		if ok then S.Quest.confirmFirstStation(state, payload) end
		return ok, message
	end

	-- 사람을 만나 이야기하면(동료 대화·인물 대화·항해자 인사·이야기 장면) 일지에 새 퀘스트가 자동으로 올라온다
	for _, name in { "Talk", "PeopleTalk", "VoyagerMeet", "PlayStory" } do
		local fn = handlers[name]
		if fn then
			handlers[name] = function(state, p, ctx)
				local ok, msg = fn(state, p, ctx)
				if ok then
					local extra = {}
					S.Quest.offer(state, extra, "이야기를 나누다 단서를 들었다", if type(p) == "table" and type(p.companionId) == "string" then p.companionId else nil)
					if #extra > 0 then
						msg = (if msg and msg ~= "" then msg .. "\n" else "") .. table.concat(extra, "\n")
					end
				end
				return ok, msg
			end
		end
	end

	return { S = S, handlers = handlers }
end
