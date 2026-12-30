--!nonstrict
-- 학자의 서재 표시에만 쓰는 읽기 퀴즈 도우미. 서버 채점·저장·지급에는 관여하지 않는다.
local ScholarQuiz = {}

-- 기존 지식 백과의 문장 위치만 가리킨다. 정답 번호나 별도 채점표를 추가하지 않는다.
local Excerpts = {
	nav_portolan = { {2, 1}, {3, 2}, {4, 1} },
	nav_dead_reckoning = { {1, 2}, {3, 1}, {3, 2} },
	nav_compass_rose = { {2, 1}, {3, 1}, {3, 3} },
	nav_chronometer = { {1, 1}, {2, 2}, {1, 2} },
	nav_log_line = { {1, 1}, {2, 3}, {3, 1} },
	nav_mercator = { {1, 1}, {2, 1}, {3, 1} },
	nav_longitude_problem = { {1, 1}, {2, 2}, {3, 2} },
	nav_backstaff = { {1, 1}, {1, 2}, {3, 1} },
	nav_cross_staff = { {1, 1}, {2, 1}, {3, 1} },
	nav_lead_line = { {1, 2}, {2, 1}, {3, 2} },
	nav_buoy = { {1, 1}, {2, 1}, {3, 2} },
	nav_star_compass = { {1, 1}, {2, 2}, {3, 1} },
	nav_pilot_book = { {1, 2}, {2, 1}, {1, 1} },
	nav_octant = { {1, 2}, {2, 1}, {3, 1} },
	nav_lighthouse = { {1, 1}, {3, 2}, {3, 3} },
	bot_tulip = { {1, 2}, {2, 1}, {3, 1} },
	med_cinchona = { {1, 1}, {2, 1}, {2, 2} },
	min_amber = { {1, 1}, {2, 1}, {3, 2} },
	phy_microscope = { {2, 1}, {2, 1}, {3, 1} },
	phy_newcomen_engine = { {1, 1}, {1, 2}, {3, 1} },
	med_lime_scurvy = { {1, 1}, {2, 1}, {3, 2} },
}

function ScholarQuiz.tierLabel(tier)
	return if tier == "applied" then "응용" elseif tier == "advanced" then "심화" else "기초"
end

function ScholarQuiz.catalog(cards, wiki)
	local model = { rows = {}, byId = {}, subjects = {}, locked = 0, total = 0, solved = 0 }
	local groups = {}
	for _, card in cards do
		local entry = wiki[card.id]
		if not (entry and entry.quiz and #entry.quiz > 0) then continue end
		model.total += 1
		if card.found ~= true then
			model.locked += 1
			continue
		end
		local subject = if type(card.discipline) == "string" and card.discipline ~= "" then card.discipline else "분야 미분류"
		local tierSet = {}
		for _, question in entry.quiz do tierSet[ScholarQuiz.tierLabel(question.tier or entry.tier)] = true end
		local labels = {}
		for _, label in { "기초", "응용", "심화" } do if tierSet[label] then table.insert(labels, label) end end
		local row = { id = card.id, title = card.name, subject = subject, done = card.quizDone == true, count = #entry.quiz, tier = table.concat(labels, "·") }
		table.insert(model.rows, row)
		model.byId[row.id] = row
		groups[subject] = (groups[subject] or 0) + 1
		if row.done then model.solved += 1 end
	end
	for title, count in groups do table.insert(model.subjects, { title = title, count = count }) end
	table.sort(model.subjects, function(a, b) return a.title < b.title end)
	table.sort(model.rows, function(a, b)
		if a.done ~= b.done then return not a.done end
		if a.subject ~= b.subject then return a.subject < b.subject end
		if a.title ~= b.title then return a.title < b.title end
		return a.id < b.id
	end)
	return model
end

function ScholarQuiz.questions(entry)
	local result = {}
	for _, question in (entry and entry.quiz) or {} do
		-- 화면에 필요한 문장과 보기만 읽는다.
		table.insert(result, { text = question.q, options = question.options, tier = ScholarQuiz.tierLabel(question.tier or entry.tier) })
	end
	return result
end

local function optionIndex(value: unknown, optionCount: number): number?
	if type(value) ~= "number" then return nil end
	if value >= 1 and value <= optionCount and value % 1 == 0 then return value end
	return nil
end

function ScholarQuiz.select(picks, questions, index, option)
	local question = questions[index]
	if not question then return false end
	local chosen = optionIndex(option, #question.options)
	if not chosen then return false end
	picks[index] = chosen
	return true
end

function ScholarQuiz.submission(card, picks, questions)
	if not card or card.done or #questions == 0 or card.count ~= #questions then return nil end
	local answers = {}
	for i, question in questions do
		local chosen = optionIndex(picks[i], #question.options)
		if not chosen then return nil end
		answers[i] = chosen
	end
	return { id = card.id, answers = answers }
end

-- Position captures find the period and the next sentence without treating decimal points as sentence endings.
local SENTENCE_BOUNDARY = "()%.%s+()"

function ScholarQuiz.excerpt(id, entry, index)
	local question = entry and entry.quiz and entry.quiz[index]
	if question and type(question.explanation) == "string" and question.explanation ~= "" then
		return "해설", question.explanation
	end
	local choice = Excerpts[id] and Excerpts[id][index]
	local section = choice and entry and entry.sections and entry.sections[choice[1]]
	if not section then return nil end
	local cursor = 1
	for _ = 2, choice[2] do
		local _, nextStart = section.body:match(SENTENCE_BOUNDARY, cursor)
		if not nextStart then return nil end
		cursor = nextStart
	end
	local stop = section.body:match(SENTENCE_BOUNDARY, cursor) or #section.body
	local quote = section.body:sub(cursor, stop)
	return section.title, if quote ~= "" then quote else nil
end

return ScholarQuiz
