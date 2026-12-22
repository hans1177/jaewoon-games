--!nonstrict
-- Fictional private hunt gameplay. This module owns only the server-side game
-- positions, timing, and an abstract success signal. It cannot issue a native
-- encounter, inventory, rewards, permissions, or a durable capture receipt.
local M = {}
local dirs = table.freeze({North={0,-1},South={0,1},West={-1,0},East={1,0}})
local STEP, RATE, MOVE_PERIOD, TIME_LIMIT = 1.5, .20, 1.8, 100
local function finite(n) return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
local function dist2(a,b) return (a.x-b.x)^2+(a.z-b.z)^2 end
local function clear(g,a,b,r)
	return g.allowsFlatSweep(a.x,a.z,b.x,b.z,r)==true
end
local function public(run)
	local clue=run.clues[run.index]
	return {
		phase=run.phase, player={x=run.player.x,z=run.player.z},
		actor={x=run.actor.x,z=run.actor.z}, cluesFound=math.min(2,run.index-1),
		clue=if clue and run.phase=="tracks" then {x=clue.x,z=clue.z} else nil,
		remaining=math.max(0,math.ceil(run.deadline-run.time)),
		canSecure=run.phase=="challenge" and run.nearSince~=nil and run.time-run.nearSince>=.65,
	}
end
-- The scene supplies exact geometry and actor/body footprint measured from
-- the staged models. Positions are chosen by the server, not a client.
function M.new(g,bodyRadius,actorRadius,now)
	if type(g)~="table" or type(g.spawnOnFlat)~="function" or type(g.allowsFlatSweep)~="function"
		or not finite(bodyRadius) or bodyRadius<=0 or bodyRadius>5
		or not finite(actorRadius) or actorRadius<=0 or actorRadius>12 or not finite(now) then return nil end
	local spawn=g.spawnOnFlat(bodyRadius)
	if not spawn or not finite(spawn.x) or not finite(spawn.z) then return nil end
	local start={x=spawn.x,z=spawn.z}
	local actor, stops, clues
	-- Small private board around the authored start; every candidate path is
	-- traversable through the exact compiled game collision geometry.
	for _, sign in {-1,1} do
		local a={x=start.x+sign*4,z=start.z-14-actorRadius}
		local b={x=a.x+sign*4,z=a.z}
		local c={x=a.x,z=a.z-3}
		local one={x=start.x+sign*3,z=start.z-4}
		local two={x=start.x+sign*3,z=start.z-8}
		if clear(g,a,b,actorRadius) and clear(g,b,c,actorRadius) and clear(g,c,a,actorRadius)
			and clear(g,start,one,bodyRadius) and clear(g,one,two,bodyRadius)
			and dist2(start,a)>(bodyRadius+actorRadius+2)^2 then
			actor,stops,clues=a,{a,b,c},{one,two};break
		end
	end
	if not actor then return nil end
	local run={player=start,actor=actor,stops=stops,clues=clues,index=1,actorIndex=1,phase="tracks",
		time=now,deadline=now+TIME_LIMIT,lastInput=now-RATE,lastMove=now,nearSince=nil}
	local function tick(t)
		if not finite(t) or t<run.time then return false end
		run.time=t
		if run.phase=="success" or run.phase=="expired" then return true end
		if t>=run.deadline then run.phase="expired";run.nearSince=nil;return true end
		if t-run.lastMove>=MOVE_PERIOD then
			local nextIndex=run.actorIndex%#run.stops+1
			local nextPos=run.stops[nextIndex]
			if clear(g,run.actor,nextPos,actorRadius)
				and dist2(nextPos,run.player)>(actorRadius+bodyRadius)^2 then
				run.actor,run.actorIndex=nextPos,nextIndex
			end
			run.lastMove=t
		end
		if run.phase=="challenge" then
			local d=dist2(run.actor,run.player)
			local lo,hi=bodyRadius+actorRadius,bodyRadius+actorRadius+7
			if d>lo^2 and d<=hi^2 and clear(g,run.player,run.actor,bodyRadius) then
				run.nearSince=run.nearSince or t
			else run.nearSince=nil end
		end
		return true
	end
	local function input(command,t)
		if type(command)~="string" or not tick(t) or run.phase=="expired" or run.phase=="success"
			or t-run.lastInput<RATE then return false end
		local d=dirs[command]
		if not d and command~="Secure" then return false end
		run.lastInput=t
		if command=="Secure" then
			if run.phase~="challenge" or not run.nearSince or t-run.nearSince<.65 then return false end
			run.phase="success";return true
		end
		local here=run.player
		local nextPos={x=here.x+d[1]*STEP,z=here.z+d[2]*STEP}
		local dx,dz=nextPos.x-here.x,nextPos.z-here.z
		local fraction=math.clamp(((run.actor.x-here.x)*dx+(run.actor.z-here.z)*dz)/(dx*dx+dz*dz),0,1)
		local x,z=here.x+dx*fraction-run.actor.x,here.z+dz*fraction-run.actor.z
		if x*x+z*z<=(bodyRadius+actorRadius)^2 or not clear(g,here,nextPos,bodyRadius) then return false end
		run.player=nextPos
		local clue=run.clues[run.index]
		if run.phase=="tracks" and clue and dist2(nextPos,clue)<=3^2 then
			run.index+=1
			if run.index>#run.clues then run.phase="challenge" end
		end
		tick(t)
		return true
	end
	return table.freeze({view=function(t) if tick(t) then return public(run) end end,
		input=input, succeeded=function() return run.phase=="success" end})
end
return table.freeze(M)
