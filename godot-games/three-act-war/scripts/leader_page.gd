# leader_page.gd — 리더 선택 화면. 리더는 덱 15장 밖에서 종족마다 한 명 고른다(지속 능력 1 + 조건 능력 1)
extends Control
const Cards = preload("res://scripts/cards.gd")
const PATH := "user://leaders.cfg"
const ART := "res://assets/leaders/%s.webp"
const FIRST := ["marshal","immortal"]
# 능력 설명은 battle.gd 의 실제 효과와 같아야 한다
const TEXT := {
	"marshal":["뭉쳐 싸우는 아군의 공격이 강해짐","아군 5명 이상이면 8초 동안 공격 속도 상승","기병 돌격 · 총공격"],
	"ironwall":["앞줄 병사가 받는 피해가 줄어듦","앞줄이 크게 다치면 최대 4명에게 보호막","철벽 수비"],
	"high_priest":["3초마다 다친 병사 한 명을 치유","2명 이상 다치면 최대 4명을 치유하고 정화","신성 버티기"],
	"immortal":["되살아난 병사의 체력이 늘어남","영혼이 모이면 쓰러진 병사 2명을 되살림","끝없는 부활"],
	"arch_necro":["더 먼 곳의 영혼까지 거둠","강령술사나 리치 곁에 해골검병을 불러냄","소환 물량"],
	"plague":["역병이 더 오래 이어짐","2명 이상 감염되면 가까운 적 3명에게 번짐","역병 소모전"],
}
signal closed
static var picks: Array = []
var side := 0
var tiles: Array[Button] = []
var ids: Array[String] = []
var panel_: Callable
var title: Label
var note: Label
var back: Button

static func chosen(faction:int)->String:
	if picks.is_empty():
		picks=FIRST.duplicate()
		var cfg:=ConfigFile.new()
		if cfg.load(PATH)==OK:
			for f in range(2):
				var id:String=str(cfg.get_value("leader",str(f),FIRST[f]))
				if Cards.validate_leader(id,f):picks[f]=id
	return picks[faction]

static func choose(faction:int,id:String)->bool:
	if not Cards.validate_leader(id,faction):return false
	chosen(faction);picks[faction]=id
	if "--smoke" in OS.get_cmdline_user_args():return true
	var cfg:=ConfigFile.new()
	for f in range(2):cfg.set_value("leader",str(f),picks[f])
	return cfg.save(PATH)==OK

func build(theme_:Theme,panel:Callable,primary:Callable)->void:
	theme=theme_;panel_=panel
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg:=ColorRect.new()
	bg.color=Color("#16273a");add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	for k in ["margin_left","margin_right"]:margin.add_theme_constant_override(k,28)
	for k in ["margin_top","margin_bottom"]:margin.add_theme_constant_override(k,16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",10)
	margin.add_child(root)
	var head:=HBoxContainer.new()
	root.add_child(head)
	title=Label.new()
	title.add_theme_font_size_override("font_size",27);title.add_theme_color_override("font_color",Color("#f1d28a"))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(title)
	back=Button.new()
	primary.call(back)
	back.custom_minimum_size=Vector2(150,54);back.pressed.connect(func()->void:closed.emit())
	head.add_child(back)
	var row:=HBoxContainer.new()
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",16)
	root.add_child(row)
	for i in range(3):
		var b:=Button.new()
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.size_flags_vertical=Control.SIZE_EXPAND_FILL
		b.clip_contents=true
		b.pressed.connect(_pick.bind(i))
		row.add_child(b);tiles.append(b)
		var box:=VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,10)
		box.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_theme_constant_override("separation",4)
		b.add_child(box)
		var art:=TextureRect.new()
		art.name="Art";art.size_flags_vertical=Control.SIZE_EXPAND_FILL
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents=true;art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		box.add_child(art)
		for part in [["Name",23,Color("#ffe6a6")],["Always",15,Color("#e9f0f7")],["Burst",15,Color("#ffd27a")],["Deck",13,Color("#a9bccd")]]:
			var l:=Label.new()
			l.name=part[0];l.add_theme_font_size_override("font_size",part[1]);l.add_theme_color_override("font_color",part[2])
			l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			l.mouse_filter=Control.MOUSE_FILTER_IGNORE
			box.add_child(l)
	note=Label.new()
	note.add_theme_font_size_override("font_size",14);note.add_theme_color_override("font_color",Color("#a9bccd"))
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(note)
	hide()

func open(faction:int)->void:
	side=faction
	ids.clear()
	for id in Cards.LEADERS:
		if int(Cards.LEADERS[id][0])==side:ids.append(id)
	title.text=tr(["인간","언데드"][side])+" · "+tr("리더 선택")
	back.text=tr("완료")
	note.text=tr("리더는 덱 15장과 따로 한 명 고릅니다. 지속 능력은 늘, 조건 능력은 전투에서 한 번 발동합니다.")
	for i in range(3):
		var id:=ids[i]
		var box:=tiles[i].get_child(0)
		(box.get_node("Art") as TextureRect).texture=load(ART%id) as Texture2D
		(box.get_node("Name") as Label).text=tr(str(Cards.LEADERS[id][1]))
		(box.get_node("Always") as Label).text=tr("지속")+": "+tr(TEXT[id][0])
		(box.get_node("Burst") as Label).text=tr("조건")+": "+tr(TEXT[id][1])
		(box.get_node("Deck") as Label).text=tr("어울리는 전략")+": "+tr(TEXT[id][2])
	_mark();show()

func _pick(i:int)->void:
	choose(side,ids[i]);_mark()

func _mark()->void:
	for i in range(3):
		var on:=ids[i]==chosen(side)
		for k in ["normal","hover","pressed"]:
			tiles[i].add_theme_stylebox_override(k,panel_.call(Color("#3b5f83") if on else Color("#22384f"),Color("#ffd27a") if on else Color("#5e7890")))
