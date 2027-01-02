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
func _initialize():
	for k in Cards.CARDS: base[k]=Cards.CARDS[k].duplicate()
	var out:=[]
	for cfg in JSON.parse_string(FileAccess.get_file_as_string("res://cfg.json")):
		for k in base: Cards.CARDS[k]=base[k].duplicate()
		for k in base:
			if int(base[k][0])==1 and int(base[k][4])>0: Cards.CARDS[k][5]*=cfg.hp/1.3;Cards.CARDS[k][6]*=cfg.dmg/1.14
		for k in cfg.get("set",{}): for i in cfg.set[k]: Cards.CARDS[k][int(i)]=cfg.set[k][i]
		var r:=[];var n:int=cfg.n
		for mode in range(2):
			var rng:=RandomNumberGenerator.new();rng.seed=int(cfg.get("seed",777))+mode;var w:=0;var st:=[0,0,0]
			for g in n:
				var h;var u
				if mode==0: h=shuffle_valid(Cards.HUMAN_DECK,0,rng);u=shuffle_valid(Cards.UNDEAD_DECK,1,rng)
				else: var t:int=[75,80,85][g%3];h=random_deck(0,rng,t-1,t+1);u=random_deck(1,rng,t-1,t+1)
				var b=play(h,u);var q=b.result();w+=1 if q.winner=="인간" else 0
				for j in 3: st[j]+=1 if q.stages[j].human>q.stages[j].undead else 0
			r.append("%.0f%% (막별 %d/%d/%d)"%[100.*w/n,100*st[0]/n,100*st[1]/n,100*st[2]/n])
		var d=play(Cards.HUMAN_DECK,Cards.UNDEAD_DECK).result()
		print(cfg.name," 기본덱섞기 ",r[0]," 무작위덱 ",r[1]," 기본그대로 ",d.winner)
	quit()
