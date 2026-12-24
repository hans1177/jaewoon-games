--!nonstrict
-- This 3x3 surface-sampling board uses the existing exploration book and buttons.
-- Only the server-supplied revealed cells are shown; input never reveals locally.
local Panel = {}

function Panel.build(parent, data, ui)
	local env = ui.env
	local I, E, U, D = env.Instance, env.Enum, env.UDim2, env.UDim
	local colors = ui.colors
	local result = I.new("Frame")
	result.Name = "MineralDiscovery"
	result.BackgroundTransparency = 1
	result.Size = U.new(1, -6, 0, 0)
	result.AutomaticSize = E.AutomaticSize.Y
	result.Parent = parent
	local list = I.new("UIListLayout")
	list.SortOrder = E.SortOrder.LayoutOrder
	list.Padding = D.new(0, 6)
	list.Parent = result
	ui.label(result, data.title, 22, colors.text, true, 1)
	local busy = false
	local function action(verb, id, tile)
		if busy or not result.Parent then return end
		busy = true
		ui.onAction(verb, id, tile)
		busy = false
	end
	local function btn(parentNode, title, color, size, name, order, callback, enabled)
		local node = ui.button(parentNode, title, color, size, callback, enabled)
		node.Name, node.LayoutOrder = name, order
		return node
	end
	local function text(s)
		ui.label(result, s, 16, colors.muted, false, 2)
	end
	local function finishButton(verb, caption, id, color)
		btn(result, caption, color or colors.gold, U.new(1, -6, 0, 48), "Mineral_" .. verb, 5,
			function() action(verb, id, nil) end, true)
	end
	local b = data.board
	if data.phase == "board" and b and #b.tiles == 9 then
		text(string.format("표본 %d/%d  ·  남은 발굴 %d회\n숫자: 주변 8칸에 처음 들어 있던 표본 수", b.found, b.target, b.remaining))
		local grid = I.new("Frame")
		grid.Name, grid.LayoutOrder = "MineralDigGrid", 3
		grid.BackgroundTransparency = 1
		grid.Size = U.new(1, -6, 0, 166)
		grid.Parent = result
		local layout = I.new("UIGridLayout")
		layout.SortOrder, layout.FillDirection = E.SortOrder.LayoutOrder, E.FillDirection.Horizontal
		layout.FillDirectionMaxCells = 3
		layout.CellPadding = U.fromOffset(5, 5)
		layout.CellSize = U.new(1/3, -4, 0, 52)
		layout.Parent = grid
		for i, tile in b.tiles do
			local covered = tile.status == "covered"
			local hit = tile.status == "sample"
			local caption = if covered then tostring(i) .. "번 · 파기"
				elseif hit then "발견 · " .. data.sample else "빈 칸 · 주변 " .. tostring(tile.nearby)
			local node = btn(grid, caption, colors.paper, U.fromOffset(96, 52), "MineralTile_" .. i, i,
				function() action("dig", b.id, i) end, covered)
			if hit then
				-- The result label remains explicit in monochrome; gold is secondary.
				node.BackgroundColor3 = colors.gold
				local existing = node:FindFirstChildOfClass("UIGradient")
				if existing then existing.Enabled = false end
			end
		end
		finishButton("pause", "발굴 중단", b.id, colors.leather)
	elseif data.phase == "rumor" then
		text("스톡홀름 주점의 ‘소문·이야기’에서 철광 단서를 들어 보세요.")
	elseif data.phase == "survey" then
		text("기존 지상맵에 입장해 현장 조사를 끝내세요. 도감의 발견 기록이 생기면 발굴판이 열립니다.")
	elseif data.phase == "unavailable" then
		text("이 조사에 필요한 광산 원경이 아직 로드되지 않았어요. 발굴은 열지 않았습니다.")
	elseif data.phase == "complete" then
		text(string.format("표본 %d개 확인 · 이 항해의 발굴 기록을 남겼어요. 지식 카드나 교역 화물은 별도로 지급하지 않습니다.", data.target))
	elseif data.phase == "paused" then
		text("발굴을 잠시 멈췄어요. 중단하기 전 남은 횟수부터 이어집니다.")
		finishButton("enter", "발굴 이어하기")
	elseif data.phase == "retry" and not data.canRetry then
		text("오늘의 발굴판을 모두 사용했어요. 다음 게임 날짜에 다시 올 수 있습니다.")
	else
		text(string.format("표본 %d개를 찾아보세요. 발굴판 하나에서 %d번 파볼 수 있어요. 오늘 남은 발굴판 %d개.", data.target, data.taps, data.startsLeft))
		finishButton("enter", if data.phase == "retry" then "새 발굴판 열기" else "발굴 시작")
	end
	return result
end

return Panel
