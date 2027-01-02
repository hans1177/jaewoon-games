extends SceneTree
const MainCards=preload("res://scripts/cards.gd")
const Cards=preload("res://scripts/cards_heroes.gd")
const Battle=preload("res://scripts/battle_heroes.gd")
var checks: Dictionary={}
func expect(label: String, value: bool)->void:checks[label]=value
func setup(id:String)->RefCounted:
	var b=Battle.new()
	var side:int=Cards.CARDS[id][0]
	var h:=MainCards.HUMAN_DECK.duplicate();var u:=MainCards.UNDEAD_DECK.duplicate()
	if side==0:h[h.find("leon")]=id
	else:u[u.find("morden")]=id
	expect(id+"_legal_deck",b.begin(h,u)=="")
	b.spawn(id,side,2)
	b.units[0].pos=Vector2.ZERO
	return b
func add(b,id:String,side:int,pos:Vector2)->Dictionary:
	var n:int=b.units.size()
	b.spawn(id,side,2,true,pos)
	var u:Dictionary=b.units[n]
	u.resurrected=false;u.hp=u.max_hp
	return u
func _initialize()->void:
	var original_unchanged:=true
	for id in MainCards.CARDS:
		if Cards.CARDS[id]!=MainCards.CARDS[id]:original_unchanged=false
	expect("all_26_card_rows_exact",original_unchanged and MainCards.CARDS.size()==26 and Cards.CARDS.size()==34)
	var b=setup("elysia")
	var hero:Dictionary=b.units[0];hero.cool=10.0
	var patients:Array[Dictionary]=[]
	for i in range(4):
		var p:Dictionary=add(b,"sword",0,Vector2(0.2*i,0.2));p.hp=20.0
		if i<2:p.poison=4.0
		patients.append(p)
	b.elysia_act(hero,b.alive(0))
	expect("elysia_3_targets_one_cleanse",patients.filter(func(p):return p.hp>20.0).size()==3 and patients.filter(func(p):return p.poison>0.0).size()==1)
	var healing:float=b.metrics.elysia_aoe_hp;b.tick=1;b.elysia_act(hero,b.alive(0))
	expect("elysia_8s_no_repeat",b.metrics.elysia_aoe_hp==healing and b.state.heal_next==32)
	b=setup("arden");hero=b.units[0]
	var e:Dictionary=add(b,"bone_shield",1,Vector2(0.3,0.0));var e2:=add(b,"bones",1,Vector2(0.4,0.0));var e3:=add(b,"bones",1,Vector2(0.5,0.0))
	for i in range(9):b.arden_spell({"side":0,"target":e,"card":"arden","attacker":hero})
	expect("arden_fire_frost_lightning_order",b.metrics.arden_fire==1 and b.metrics.arden_frost==1 and b.metrics.arden_lightning==1 and b.metrics.arden_lightning_hits==2 and int(e.frost_until)==16)
	b=setup("valen");hero=b.units[0]
	var ally:=add(b,"sword",0,Vector2(0.1,0.0));var far:=add(b,"spear",0,Vector2(0.2,0.0));var fourth:=add(b,"spear",0,Vector2(0.3,0.0))
	b.hero_tick()
	expect("valen_three_targets_shield",hero.shield==22.0 and ally.shield==22.0 and far.shield==22.0 and fourth.shield==0.0)
	var shield:float=hero.shield;b.hero_tick();expect("valen_no_same_tick_shield_repeat",hero.shield==shield)
	e=add(b,"bone_shield",1,Vector2(0.4,0.0));e.hp=10000.0
	for i in range(10):b.valen_counter(hero,e)
	expect("valen_counter_cooldown",b.state.valen_counter==1)
	for i in range(1,12):b.tick=i*4;b.valen_counter(hero,e)
	expect("valen_counter_match_cap",b.state.valen_counter==8)
	b=setup("kyle");hero=b.units[0];e=add(b,"bone_shield",1,Vector2(0.4,0.0))
	b.damage_unit(hero,10000.0)
	expect("kyle_survive_once_and_immune",hero.hp==1.0 and b.state.ky_counter==8 and b.state.ky_used)
	b.damage_unit(hero,10000.0);b.tick=7;b.damage_unit(hero,10000.0)
	expect("kyle_immunity_until_2s",hero.hp==1.0)
	b.tick=8;b.hero_tick();b.damage_unit(hero,10000.0)
	expect("kyle_counter_once_no_second_survive",hero.hp<=0.0 and b.metrics.kyle_counter==1 and b.metrics.kyle_survive==1)
	b=setup("nechron");hero=b.units[0]
	var corpse:Dictionary={"card":"bones","side":1,"resurrected":false,"pos":Vector2.ZERO}
	for i in range(3):
		b.hero_death(corpse);b.hero_death(corpse);b.nechron_summon()
	expect("nechron_max2_and_nonrecyclable",b.state.nechron_summons==2 and b.units.size()==3 and b.units[1].resurrected and b.units[2].resurrected and b.souls==0 and b.dead.is_empty())
	b=setup("vermos");hero=b.units[0]
	e=add(b,"sword",0,Vector2(0.2,0.0))
	var dead_enemy:Dictionary={"id":999,"card":"sword","side":0,"hp":0.0,"resurrected":false,"pos":Vector2.ZERO,"poison":3.0,"vermos_until":20}
	b.hero_death(dead_enemy)
	expect("vermos_spread_unmarked",e.poison==4.0 and not e.has("vermos_until") and b.state.vermos_spread==1)
	e.hp=0.0; b.hero_death(e)
	expect("vermos_non_recursive",b.state.vermos_spread==1)
	e2=add(b,"spear",0,Vector2(0.3,0.0));b.hero_death(dead_enemy)
	e3=add(b,"spear",0,Vector2(0.4,0.0));b.hero_death(dead_enemy)
	expect("vermos_two_spread_cap",b.state.vermos_spread==2 and e2.poison>0.0 and e3.poison==0.0)
	b=setup("karmoth");hero=b.units[0]
	for i in range(7):b.hero_death(corpse)
	expect("karmoth_five_layer_cap",b.state.karmoth_layers==5 and b.metrics.karmoth_layer==5)
	b=setup("mortia");hero=b.units[0]
	for i in range(7):b.hero_death(corpse)
	var revived:Dictionary=corpse.duplicate();revived.resurrected=true
	b.hero_death(revived)
	expect("mortia_max5_no_extra_corpse",b.souls==5 and b.state.mortia_bonus==5 and b.dead.is_empty())
	b.souls=20;b.hero_death(corpse);expect("mortia_soul_cap",b.souls==20)
	var failed:=[]
	for k in checks:
		if not checks[k]:failed.append(k)
	print(JSON.stringify({"checks":checks,"failed":failed,"pass":failed.is_empty()}))
	quit(0 if failed.is_empty() else 1)

