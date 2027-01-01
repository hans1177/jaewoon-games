--!nonstrict
-- One authenticated player session; the only writer is the existing Core snapshot.
-- A lost acknowledgement keeps the identical pending draft and never yields a second crop.
return function(opts)
	return function(player, session, name, p)
		local state = session.state
		local function answer(ok, text, refresh)
			return { ok = ok, message = text,
				view = if refresh and opts.current(player) == session and not session.closing then opts.view(state) else nil }
		end
		if not state or not state._farmOperatorReady or not opts.available(session, name) then
			return answer(false, "현재 농장 장부를 저장할 수 없어요. 잠시 뒤 다시 확인해 주세요.", false)
		end
		local prior = session.pendingIndustry
		if prior and (prior.kind ~= "farm" or (name and (type(p) ~= "table" or p.revision ~= prior.revision
			or p.requestId ~= prior.requestId or p.siteId ~= prior.siteId or name ~= prior.action))) then
			return answer(false, "직전 농장 작업의 같은 요청을 다시 확인해 주세요.", false)
		end
		if not prior and not name then return answer(false, "", false) end
		if prior and opts.clock() - (session.farmRetryAt or -math.huge) < 2 then
			return answer(false, "농장 장부를 아직 확인하는 중이에요.", false)
		end

		session.saving, session.industryBusy = true, true
		local outcome, result = pcall(function()
			if not prior then
				local staged, why = opts.prepare(state, name, p)
				if not staged then return { ok = false, message = why or "농장 장부를 확인해 주세요." } end
				if staged.replay then return { ok = true, message = staged.message } end
				-- First-game writes use the same ordinary baseline writer and produce
				-- its stored version stamp before attempting a farm transaction.
				if not session.marketSaveStamp then
					local baseline = opts.write(player, session, opts.serialize(state), { farmBaseline = true })
					if not baseline or not session.marketSaveStamp then return { stale = true } end
				end
				prior = { kind = "farm", action = name, revision = p.revision, requestId = p.requestId, siteId = p.siteId,
					snapshot = opts.serialize(staged.draft), marker = staged.marker, message = staged.message }
				session.pendingIndustry = prior
			end
			session.farmRetryAt = opts.clock()
			local stored = opts.write(player, session, prior.snapshot, { farmAction = prior.marker })
			if not stored or not opts.confirm(stored, prior) then return { stale = true } end
			return { ok = true, stored = stored, message = prior.message }
		end)
		session.saving, session.industryBusy = false, false

		if not outcome then return answer(false, "농장 저장 응답을 확인하지 못했어요. 같은 작업을 다시 확인해 주세요.", false) end
		if result.stale then
			session.pendingIndustry, session.saveSuperseded = nil, true
			return answer(false, "다른 접속의 농장 장부가 최신이에요. 다시 접속해 주세요.", false)
		end
		if opts.current(player) ~= session then return answer(false, "", false) end
		if result.stored then
			opts.apply(state, result.stored, prior.action, prior.siteId)
			session.pendingIndustry, session.dirty = nil, false
		end
		return answer(result.ok, result.message, name ~= nil)
	end
end
