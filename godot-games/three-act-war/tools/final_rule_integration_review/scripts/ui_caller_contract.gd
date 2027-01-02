extends SceneTree
const Cards=preload("res://scripts/cards.gd")
const Battle=preload("res://scripts/battle.gd")
const GOLD=Color("#e1c475")
var battle:=Battle.new()
var side=0
var final_title:Label
var final_summary:Label
var final_hero:TextureRect
var final_scores:Array=[]
var final_alive:Array=[]
var final_stages:Array=[]
var final_stage_human:Array=[]
var final_stage_undead:Array=[]
var battle_page:Control
var results_page:Control
var host:Control
var failures:Array=[]
var records:Array=[]
func _initialize()->void:
	call_deferred("run")
func _card_art(_id:String)->Texture2D:
	# Test-only texture placeholder. Does not read or represent game art.
	var img:=Image.create(2,2,false,Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)
func make_ui()->void:
	host=Control.new();root.add_child(host)
	battle_page=Control.new();host.add_child(battle_page)
	results_page=Control.new();host.add_child(results_page)
	final_title=Label.new();results_page.add_child(final_title)
	final_summary=Label.new();results_page.add_child(final_summary)
	final_hero=TextureRect.new();results_page.add_child(final_hero)
	for i in range(2):
		var score:=Label.new();results_page.add_child(score);final_scores.append(score)
		var alive:=Label.new();results_page.add_child(alive);final_alive.append(alive)
	for i in range(3):
		var panel:=PanelContainer.new();results_page.add_child(panel)
		var inner:=VBoxContainer.new();panel.add_child(inner)
		var label:=Label.new();inner.add_child(label);final_stages.append(label)
		var human:=ProgressBar.new();inner.add_child(human);final_stage_human.append(human)
		var undead:=ProgressBar.new();inner.add_child(undead);final_stage_undead.append(undead)
func check(k:String,ok:bool)->void:
	if not ok:failures.append(k)
func run()->void:
	make_ui()
	var f:=FileAccess.open("res://output/integration_contract.json",FileAccess.READ)
	var proof=JSON.parse_string(f.get_as_text());f.close()
	var two:Dictionary={};var three:Dictionary={}
	for rec in proof.native_runs:
		if rec.seconds==60 and two.is_empty():two=rec
		elif rec.seconds==90 and three.is_empty():three=rec
	check("real two+three fixtures exist",not two.is_empty() and not three.is_empty())
	for rec in [two,three,two]:
		battle=Battle.new()
		check("begin",battle.begin(rec.h,rec.u,rec.h_leader,rec.u_leader)=="")
		results_page.hide();battle_page.show()
		while not battle.finished:battle.step()
		var result:Dictionary=battle.result()
		var actual:int=result.stages.size()
		_show_results()
		check("results shown "+str(actual),results_page.visible and not battle_page.visible)
		check("active last actual act "+str(actual),_active_battle_act()==actual-1)
		check("final score text exact "+str(actual),final_scores[0].text==tr("전력 %.0f")%result.human and final_scores[1].text==tr("전력 %.0f")%result.undead and final_summary.text.contains(str(int(result.seconds))+"초") and final_summary.text.contains("%d:%d"%[result.match_points[0],result.match_points[1]]))
		for i in range(3):
			var panel:CanvasItem=final_stages[i].get_parent().get_parent()
			check("played row visibility "+str(actual)+":"+str(i),panel.visible==(i<actual))
			if i<actual:
				check("played row text "+str(i),final_stages[i].text==tr("%d막  ·  인간 전력 %.0f  :  언데드 전력 %.0f")%[i+1,result.stages[i].human,result.stages[i].undead])
			else:check("no fabricated row",final_stages[i].text=="" and final_stage_human[i].value==0 and final_stage_undead[i].value==0)
		records.append({"seconds":result.seconds,"last_active":_active_battle_act(),"result_title":final_title.text,"summary":final_summary.text,"rows":final_stages.map(func(x):return x.get_parent().get_parent().visible)})
	for id in ["ironwall_formation","cavalry_charge","arrow_rain","bone_prison","plague_spread","skeleton_legion","earthquake","silence"]:
		check("new card effect text "+id,_effect(Cards.CARDS[id])!="사거리 내 적을 자동으로 공격.")
	for id in Cards.CARDS:check("legacy card row index-safe "+id, Cards.CARDS[id].size()==9 and not _effect(Cards.CARDS[id]).is_empty())
	var info={"pass":failures.is_empty(),"failures":failures,"tested_scope":"three exact adapted caller methods from pinned main.gd, real engine replay, Control nodes; not full UI scene or FX","records":records}
	f=FileAccess.open("res://output/ui_caller_contract.json",FileAccess.WRITE);f.store_string(JSON.stringify(info,"  "));f.close()
	print(JSON.stringify(info))
	quit(0 if failures.is_empty() else 1)
func _show_results()->void:
	if not battle.finished or battle.stages.size()<2 or battle.stages.size()>3:return
	var report:=battle.result()
	var winner:String=report.winner
	var player:String=["인간","언데드"][side]
	final_title.text=tr("무승부" if winner=="무승부" else ("승리" if winner==player else "패배"))
	final_title.add_theme_color_override("font_color",GOLD if winner==player or winner=="무승부" else Color("#f1b2a5"))
	final_summary.text=tr("%s 진영 · %s · %d초 종료")%[tr(player),tr("무승부") if winner=="무승부" else tr("%s 승리")%tr(winner),int(report.seconds)]
	final_summary.text+=" · %d:%d"%[int(report.match_points[0]),int(report.match_points[1])]
	if bool(report.get("tie_break_candidate",false)):final_summary.text+=" · "+tr("전력 판정")
	final_hero.texture=_card_art("leon" if winner=="인간" else ("morden" if winner=="언데드" else ["leon","morden"][side]))
	var vals: Array=[report.human,report.undead]
	for f in range(2):
		final_scores[f].text=tr("전력 %.0f")%vals[f]
		final_alive[f].text=tr("생존 %d명")%battle.alive(f).size()
	for i in range(3):
		var played:bool=i<report.stages.size()
		(final_stages[i].get_parent().get_parent() as CanvasItem).visible=played
		if not played:
			final_stages[i].text="";final_stage_human[i].value=0;final_stage_undead[i].value=0
			continue
		var st:Dictionary=report.stages[i]
		final_stages[i].text=tr("%d막  ·  인간 전력 %.0f  :  언데드 전력 %.0f")%[i+1,st.human,st.undead]
		var max_power:=maxf(1.0,maxf(st.human,st.undead))
		final_stage_human[i].value=100.0*st.human/max_power
		final_stage_undead[i].value=100.0*st.undead/max_power
	battle_page.hide()
	results_page.show()

func _active_battle_act()->int:
	if battle.finished and not battle.stages.is_empty():return battle.stages.size()-1
	return mini(2,int(battle.tick/120))

func _effect(c:Array)->String:
	match c[3]:
		"tank":return "받는 피해 22% 감소."
		"spear":return "돌격 병과 우선 공격, 돌격 대상 피해 40% 증가."
		"command":return "5m 내 인간 아군 공격력 25% 증가." if int(c[0])==Cards.HUMAN else "모르덴: 조건 충족 시 최대 3명 집단부활 (전투당 한 번)."
		"charge":return "원거리·치유·소환 병과 우선 공격."
		"heal":return "범위 내 생명력이 낮은 아군 치유."
		"plague":return "공격 적중 시 4초 동안 독 피해."
		"raise":return "영혼 3개로 쓰러진 언데드 1명 부활 (막당 총 3명 상한)."
		"shield":return "아군 보호막 부여. 최대 60."
		"boost":return "아군 3명 이상일 때 인간 공격속도 35% 증가 (10초)."
		"blast":return "적 2명 이상일 때 범위 피해."
		"poison":return "적에게 6초 동안 독 부여."
		"cleanse":return "아군의 독 상태 제거."
		"revive":return "영혼 3개씩 사용해 최대 3명 부활 (막당 총 3명 상한)."
		"soul":return "주변 언데드 사망에서 영혼 추가 수집."
		"tactic_ironwall":return "전열 2명 이상, 최대 4명 진형 방어 15초."
		"tactic_recharge":return "기병 최대 2기 다음 공격 강화 60%, 8초 내 한 번."
		"tactic_arrow_rain":return "후방 적 2명 이상, 최대 4명 피해 38."
		"tactic_bone_prison":return "적 기병 최대 2기 이동 속박 6초, 재돌격 해제."
		"tactic_plague_spread":return "감염자 근처 최대 4명에게 역병 6초 확산."
		"tactic_skeleton_legion":return "영혼 3개로 해골검병 3명 소환."
		"tactic_earthquake":return "밀집 적 진형 최대 4명 분산·진형 해제."
		"tactic_silence":return "적 시전자 최대 2명 6초 봉쇄·대기 마법 4초 지연."
		_:return "사거리 내 적을 자동으로 공격."
