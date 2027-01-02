extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
var base:={}
func cost(d)->int:
	var c:=0
	for i in d: c+=int(Cards.CARDS[i][2])
	return c
func shuf(a,rng):
	for i in range(a.size()-1,0,-1): var z:int=rng.randi_range(0,i);var t=a[i];a[i]=a[z];a[z]=t
func shuffle_valid(b,f,rng):
	while true:
		var a:Array=b.duplicate();shuf(a,rng)
		if Cards.validate(a,f)=="": return a
func random_deck(f,rng,lo,hi):
	var pool:=[]
	for id in Cards.CARDS:
		if int(Cards.CARDS[id][0]) in [f,-1]: pool.append(id); if int(Cards.CARDS[id][2])<7: pool.append(id)
	while true:
		shuf(pool,rng);var a:Array=pool.slice(0,15);var c:int=cost(a)
		if c<lo or c>hi: continue
		for t in range(6):
			if Cards.validate(a,f)=="": return a
			shuf(a,rng)
func play(h,u):
	var b:=Battle.new();if b.begin(h,u)!="": return null
	while not b.finished: b.step()
	return b
const ARCH={
 "H돌격":["cavalry","cavalry","leon","order","order","standard","standard"],
 "H방어":["shield","shield","royal","priest","priest","bless","bless"],
 "H원거리":["archer","archer","shield","shield","priest","priest"],
 "H물량":["spear","spear","sword","sword","archer","archer","standard","standard","order"],
 "H영웅":["leon","paladin","royal","bless","bless"],
 "U물량":["bones","bones","ghoul","ghoul","zombie","zombie","bone_archer"],
 "U부활":["necromancer","necromancer","revive","revive","soul","soul"],
 "U역병":["zombie","zombie","lich","mist","mist"],
 "U방어":["bone_shield","bone_shield","zombie","zombie","necromancer"],
 "U원거리":["bone_archer","bone_archer","bone_shield","bone_shield","lich"],
 "U영웅":["knight","lich","morden","fire","fire"]}
func arch_deck(name,rng):
	var f:=0 if name[0]=="H" else 1;var core:Array=ARCH[name];var pool:=[]
	for id in Cards.CARDS:
		if int(Cards.CARDS[id][0]) in [f,-1]:
			for c in (2 if int(Cards.CARDS[id][2])<7 else 1)-core.count(id): pool.append(id)
	while true:
		shuf(pool,rng);var a:Array=core+pool.slice(0,15-core.size());var c:int=cost(a)
		if c<74 or c>86: continue
		for t in 8:
			shuf(a,rng)
			if Cards.validate(a,f)=="": return a
func _initialize():
	for k in Cards.CARDS: base[k]=Cards.CARDS[k].duplicate()
	for cfg in JSON.parse_string(FileAccess.get_file_as_string("res://mcfg.json")):
		for k in base: Cards.CARDS[k]=base[k].duplicate()
		for k in base:
			if int(base[k][0])==1 and int(base[k][4])>0: Cards.CARDS[k][5]*=cfg.hp/1.3;Cards.CARDS[k][6]*=cfg.dmg/1.14
		for k in cfg.get("set",{}): for i in cfg.set[k]: Cards.CARDS[k][int(i)]=cfg.set[k][i]
		Battle.K=cfg.get("k",{});Battle.MULT=cfg.get("mult",{});print("== ",cfg.name);var rng:=RandomNumberGenerator.new();rng.seed=4242;var tot:=0.;var us:=["U물량","U부활","U역병","U방어","U원거리","U영웅"]
		print("인간승%\t"+"\t".join(us)+"\t평균")
		var col:=[0,0,0,0,0,0]
		for h in ["H돌격","H방어","H원거리","H물량","H영웅"]:
			var row:="";var sm:=0
			for ui in 6:
				var w:=0
				for g in int(cfg.n): w+=1 if play(arch_deck(h,rng),arch_deck(us[ui],rng)).result().winner=="인간" else 0
				var p:int=100*w/int(cfg.n);row+="\t%d"%p;sm+=p;col[ui]+=p
			print(h+row+"\t%d"%(sm/6));tot+=sm/6.
		print("열평균\t"+"\t".join(col.map(func(x):return str(x/5)))+"\t전체 %d"%(tot/5))
	quit()
