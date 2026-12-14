--!strict
-- Presentation-only descriptor for the real existing starter dockyard fork.
-- orderedIds is display order, never a dependency. Quest data/view owns all eligibility.
return {
	id = "starter:yard-readiness",
	title = "조선소 · 다시 나갈 배",
	first = "intro_yard_1",
	orderedIds = { "intro_yard_1", "intro_yard_2", "intro_yard_3" },
	edges = {
		{ from = "intro_yard_1", to = "intro_yard_2" },
		{ from = "intro_yard_1", to = "intro_yard_3" },
	},
}
