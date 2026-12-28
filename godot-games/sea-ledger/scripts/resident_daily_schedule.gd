extends RefCounted
class_name ResidentDailySchedule
## Ported from exact original ResidentLife.luau schedule/at/needs core.
## Source Git blob eccef43989845e04e4833ff4458e9c353b7f72d5, exact source
## SHA256 6e5502bec757041e413bb2e97dffa13505bced497785a3152dc016c23d095cc7.
## Visual-only. Does not create actors, movement paths, jobs, faith, or saved state.
## Actual caller supplies historically reviewed calendar and checked destinations.

static func _add(rows:Array, cursor:Array, t0:float,t1:float,stop:String,routine:String,from:String="")->void:
	t0=maxf(t0,cursor[0]);t1=minf(t1,24)
	if t1>t0+.001:
		var row={"t0":t0,"t1":t1,"stop":stop,"routine":routine}
		if not from.is_empty():row["from"]=from
		rows.append(row);cursor[0]=t1

## Reference parity for source day categories (not a universal cultural calendar).
static func reference_schedule(p:Dictionary,times:Dictionary,weekday:int)->Array:
	return _schedule(p,times,weekday,6,2)

## Approved local calendar required; worship additionally needs an identified
## safe religious destination and reviewed personal context. A missing map is HOLD.
static func local_schedule(p:Dictionary,times:Dictionary,weekday:int,calendar:Dictionary,checked_destinations:Dictionary)->Array:
	if weekday<0 or weekday>6 or not calendar.get("historically_reviewed",false)==true:return []
	for stop in ["home","work","market","evening"]:
		if checked_destinations.get(stop,false)!=true:return []
	if not calendar.has("rest_day") or not calendar.has("market_day"):return []
	var rest_day:=int(calendar.rest_day);var market_day:=int(calendar.market_day)
	if rest_day< -1 or rest_day>6 or market_day< -1 or market_day>6 or (rest_day>=0 and rest_day==market_day):return []
	var local:=p.duplicate()
	# Original routine uses work stop for worship. Do not route worship to an ordinary
	# workshop: caller must verify the checked work stop is also a religious site.
	local["devout"]=p.get("devout",false)==true and calendar.get("personal_worship_approved",false)==true and checked_destinations.get("work_is_religious",false)==true
	return _schedule(local,times,weekday,rest_day,market_day)

static func _schedule(p:Dictionary,times:Dictionary,weekday:int,rest_day:int,market_day:int)->Array:
	for k in ["wake","market","leave","home"]:
		if not times.has(k) or not is_finite(float(times[k])):return []
	var job:=String(p.get("job",""))
	var wake:=clampf(float(times.wake)+float(p.get("wakeShift",0)),3.8,9.5)
	if job=="guard" and weekday!=rest_day:wake=maxf(wake,4.8+.8+.6)
	var market_at:=maxf(wake+1.6,float(times.market))
	var leave:=maxf(market_at+2.5,float(times.leave))
	if leave+1.2>23.4:return []
	var home_at:=clampf(float(times.home)+float(p.get("homeShift",0)),leave+1.2,23.4)
	var lunch_at:=clampf(12.1+(int(p.get("seed",0))%9)*.1,market_at+.3,leave-1.2)
	var span:=clampf(.55+float(p.get("lunchExtra",0)),.3,1.2)
	var c:=.8;var rows:=[];var cursor:=[0.0]
	if job=="guard" and weekday!=rest_day:
		_add(rows,cursor,0,4.8,"work","night_watch");_add(rows,cursor,4.8,4.8+c,"home","commute","work");_add(rows,cursor,4.8+c,wake,"home","sleep")
	else:_add(rows,cursor,0,wake,"home","sleep")
	var breakfast_end:=wake+.75
	_add(rows,cursor,wake,breakfast_end,"home","breakfast")
	if weekday==rest_day:
		_add(rows,cursor,breakfast_end,9.5,"home","chores")
		if p.get("devout",false):
			_add(rows,cursor,9.5,9.5+c,"work","commute","home");_add(rows,cursor,9.5+c,11.4,"work","worship");_add(rows,cursor,11.4,11.4+c,"market","commute","work")
		else:
			_add(rows,cursor,9.5,9.5+c,"work","commute","home");_add(rows,cursor,9.5+c,10.6,"work","stroll");_add(rows,cursor,10.6,11.4,"market","commute","work");_add(rows,cursor,11.4,11.4+c,"market","stroll")
		_add(rows,cursor,11.4+c,13.2,"market","lunch");_add(rows,cursor,13.2,16.2,"market","stroll");_add(rows,cursor,16.2,16.2+c,"evening","commute","market");_add(rows,cursor,16.2+c,17.7,"evening","dinner");_add(rows,cursor,17.7,home_at,"evening","leisure")
	else:
		var is_market:=weekday==market_day
		var routine:="market_day" if is_market else "trade"
		_add(rows,cursor,breakfast_end,breakfast_end+c,"work","commute","home");_add(rows,cursor,breakfast_end+c,market_at,"work","work");_add(rows,cursor,market_at,market_at+c,"market","commute","work")
		_add(rows,cursor,market_at+c,lunch_at,"market",routine);_add(rows,cursor,lunch_at,lunch_at+span,"market","lunch")
		var end_trade:=minf(home_at-c-.8,leave+1.2) if is_market else leave
		_add(rows,cursor,lunch_at+span,end_trade,"market",routine);_add(rows,cursor,end_trade,end_trade+c,"evening","commute","market");_add(rows,cursor,end_trade+c,end_trade+c+.7,"evening","dinner");_add(rows,cursor,end_trade+c+.7,home_at,"evening","leisure")
	_add(rows,cursor,home_at,home_at+c,"home","commute","evening")
	if job=="guard" and weekday!=rest_day:
		_add(rows,cursor,home_at+c,22.4,"home","rest");_add(rows,cursor,22.4,22.4+c,"work","commute","home");_add(rows,cursor,22.4+c,24,"work","night_watch")
	else:
		var bed:=minf(23.9,home_at+c+.8);_add(rows,cursor,home_at+c,bed,"home","rest");_add(rows,cursor,bed,24,"home","sleep")
	if not rows.is_empty() and rows[-1].t1<24:rows[-1].t1=24
	return rows

static func at(rows:Array,hour:float)->Dictionary:
	if rows.is_empty():return {}
	for r in rows:
		if hour>=r.t0 and hour<r.t1:return {"row":r,"progress":(hour-r.t0)/maxf(.01,r.t1-r.t0)}
	return {"row":rows[-1],"progress":1.0}

static func needs(p:Dictionary,rows:Array,hour:float)->Dictionary:
	var last_meal:float=-6;var last_sleep:float=0;var last_social:float=-4;var last_fun:float=-6
	for r in rows:
		if r.t0>hour:break
		var done:=minf(hour,r.t1);var rt:=String(r.routine)
		if rt in ["breakfast","lunch","dinner","sleep"]:last_meal=done
		if rt in ["sleep","rest","sick"]:last_sleep=done
		if rt in ["leisure","lunch","dinner","stroll","worship"]:last_social=done
		if rt in ["leisure","stroll","chores"]:last_fun=done
		match r.get("tag",""):
			"need_hunger":last_meal=maxf(last_meal,done-1.8)
			"need_energy":last_sleep=maxf(last_sleep,done-3)
			"need_social":last_social=maxf(last_social,done-2)
			"need_fun":last_fun=maxf(last_fun,done-2)
	return {"hunger":clampf(100-(hour-last_meal)*13*float(p.get("hungerRate",1)),0,100),"energy":clampf(100-(hour-last_sleep)*5.2*float(p.get("energyRate",1)),0,100),"social":clampf(100-(hour-last_social)*9*float(p.get("social",1)),0,100),"fun":clampf(100-(hour-last_fun)*7,0,100)}
