--!nonstrict
-- Exercise the same decision Core invokes within the existing player UpdateAsync.
return function(D: any, State: any, check: (string, any, any?) -> ())
	local guard = require("./Services/PlayerSnapshotGuard")
	local context = table.clone(D)
	local transfer = require("./Shared/FirstSupplyTransfer")
	context.FirstSupplyTransfer = transfer
	local campaign = "aaaaaaaa-1111-2222-3333-aaaaaaaaaaaa"
	local other = "bbbbbbbb-1111-2222-3333-bbbbbbbbbbbb"
	local request = "cccccccc-1111-2222-3333-cccccccccccc"
	local op = "dddddddd-1111-2222-3333-dddddddddddd"
	local royal = { receipt = "eeeeeeee-1111-2222-3333-eeeeeeeeeeee", year = 1517, amount = 40 }
	local tech = "guild_accounting"
	local study = D.FirstTechnologyResearch.ByTech[tech]
	local base: any = {
		campaignId = campaign, coins = 200, portId = "lisbon", day = 7,
		cargo = { timber = 3 }, basis = { timber = 20 }, royalGrant = royal,
		discovered = { [study.studyId] = true },
		cardOrigins = { [study.studyId] = { method = "research", portId = study.portId, day = 7 } },
		researchFirst = { [tech] = { studyId = study.studyId, portId = study.portId, day = 7, status = "pending" } },
	}
	local function decide(previous, data, claim, research, reservation)
		return guard.decide(context, State, previous, campaign, data, claim, research, reservation)
	end
	local paid = table.clone(base)
	paid.researchFirst = { [tech] = table.clone(base.researchFirst[tech]) }
	paid.researchFirst[tech].status, paid.coins = "paid", 200 + study.coins
	local research = { techId = tech, status = "paid" }
	check("개인 공통 저장: 평범한 같은 캠페인 저장 가능", decide(base, base) == "write")
	check("개인 공통 저장: 왕실 지급 영수증 재처리도 기존 스냅샷 보존", decide(base, base, { receipt = royal.receipt }) == "replay")
	local changedCampaign = table.clone(base)
	changedCampaign.campaignId = other
	check("개인 공통 저장: 실제 다른 캠페인과 덮어쓰기 거절", decide(changedCampaign, base) == "stale")
	check("개인 공통 저장: 첫 연구 지급은 원래 지갑과 같은 쓰기, 지급 재시도는 그대로",
		decide(base, paid, nil, research) == "write" and decide(paid, paid, nil, research) == "replay")
	check("개인 공통 저장: 낡은 자동저장이 최초 연구 지급과 돈을 지우지 않음", decide(paid, base) == "stale")
	local quote = { contractId = "first_supply:dry_dock:lisbon", portId = "lisbon", goodId = "timber", amount = 2, paid = 37, cost = 40 }
	local reserved = assert(transfer.reserve(paid, quote, request, op))
	local initialEscrow = { expected = nil }
	check("개인 공통 저장: 이미 받은 연구 후원을 보존하면서 실제 화물 예약",
		decide(paid, reserved, nil, nil, initialEscrow) == "write" and reserved.coins == 245 and reserved.cargo.timber == 1)
	check("개인 공통 저장: 같은 화물 예약 재시도는 한 번만 차감",
		decide(reserved, reserved, nil, nil, initialEscrow) == "replay" and decide(reserved, paid) == "stale")
	local filled = assert(transfer.finish(reserved, op, "settled", { amount = 2, paid = 37, cost = 40 }, D.Ports))
	check("개인 공통 저장: 확정 도시 납품 후 기존 연구·왕실 영수증 및 두 지급 보존",
		filled.coins == 282 and filled.researchFirst[tech].status == "paid" and filled.royalGrant.receipt == royal.receipt
		and decide(filled, filled) == "write" and decide(filled, paid) == "stale")
	check("개인 공통 저장: 진행 중 또는 응답 불명인 증서가 있으면 일반 저장 보류",
		guard.hasUnfinishedReceipt({ state = reserved })
		and guard.hasUnfinishedReceipt({ state = paid, pendingFirstResearchSettlement = {} })
		and guard.hasUnfinishedReceipt({ state = paid, supplyBusy = true })
		and guard.hasUnfinishedReceipt({ state = paid, pendingSupplyStart = {} }))
	check("개인 공통 저장: 정산 뒤 일반 종료·자동 저장 가능", not guard.hasUnfinishedReceipt({ state = filled }))
end
