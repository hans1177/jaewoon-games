from pathlib import Path
import json, math, hashlib
P=Path(__file__).parent
SEEDS=(20270116,20270117)
H=["wall","charge","holy"]; U=["revive","summon","plague"]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def ci_pair(p):
 n=sum(p);d=(p[1]-p[2])/n;se=math.sqrt((p[1]+p[2]-n*d*d)/(n*(n-1)))
 return [round(100*z,3) for z in [d,d-1.96*se,d+1.96*se]]
def wilson(k,n):
 p=k/n;z=1.96;den=1+z*z/n;cen=(p+z*z/(2*n))/den;d=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/den
 return [round(100*x,3) for x in (cen-d,cen+d)]
def summ(rows):
 out={}
 for key in ['wins','final','losses','comeback']:
  out[key]=[sum(r[key][i] for r in rows) for i in range(len(rows[0][key]))]
 out['first2']=sum(r['first2'] for r in rows);out['peak']=max(r['peak'] for r in rows)
 for key in ['casts','cast_games','events']:
  out[key]={}
  for r in rows:
   for k,v in r[key].items():out[key][k]=out[key].get(k,0)+v
 return out
cases={k:[] for k in range(17)}; sources=[]
for seed in SEEDS:
 for group in range(6):
  p=P/f'holdout_{seed}_{group}.json'; a=json.loads(p.read_text());assert a['seed']==seed and a['n']==200
  sources.append({'file':p.name,'sha256':sha(p),'rejected_fixtures':a['failures']})
  for r in a['results']:
   if r['id'] not in [11,12,14]:cases[r['id']].append(r)
 p=P/f'holdoutfix_{seed}.json';a=json.loads(p.read_text());assert a['seed']==seed and a['n']==200
 sources.append({'file':p.name,'sha256':sha(p),'rejected_fixtures':a['failures']})
 for r in a['results']:
  assert r['id'] in [11,12,14];cases[r['id']].append(r)
for k,rs in cases.items():
 assert len(rs)==2,(k,len(rs))
 for r in rs:assert len(r['rows'])==200 and sum(r['control']['wins'])==200,(k,r['control']['wins'])
m=[];c=[]
for k,rs in cases.items():
 a=summ([r['control'] for r in rs]); row={'id':k,'H':rs[0]['human'],'U':rs[0]['undead'],'control':a,'seed_wins':[r['control']['wins'] for r in rs],'fixture_sha256':[r['fixture_sha256'] for r in rs]}
 if k<9:
  row['H_pct']=a['wins'][0]/4;row['H_ci']=wilson(a['wins'][0],400);m.append(row);continue
 b=summ([r['on'] for r in rs]);pair=[sum(r['paired'][i] for r in rs) for i in range(4)];s=rs[0]['side'];on=rs[0]['on_card'];cast=sum(r['cast_on_loss_win'][0]+r['cast_on_loss_win'][1] for r in rs)
 assert sum(pair)==400 and sum(b['wins'])==400
 row.update({'side':s,'off':rs[0]['off_card'],'on':on,'on_result':b,'paired':pair,'delta_ci_pp':ci_pair(pair),'off_pct':a['wins'][s]/4,'on_pct':b['wins'][s]/4,'cast_games':cast,'seed_pair':[r['paired'] for r in rs]});c.append(row)
a=summ([r['control'] for r in m]);rows=[sum(m[i*3+j]['control']['wins'][0] for j in range(3))/12 for i in range(3)];cols=[sum(m[i*3+j]['control']['wins'][1] for i in range(3))/12 for j in range(3)]
common=[]
for side in (0,1):
 rs=[]
 for seed in SEEDS:
  p=P/f'common_{seed}_{side}.json';r=json.loads(p.read_text());assert r['seed']==seed and r['n']==200 and not r['failures'],r['failures'];assert len(r['rows'])==200
  sources.append({'file':p.name,'sha256':sha(p),'rejected_fixtures':r['failures']});rs.append(r)
 a1=summ([r['common'] for r in rs]);b=summ([r['mixed'] for r in rs]);pair=[sum(r['paired'][i] for r in rs) for i in range(4)];row={'side':side,'common':a1,'mixed':b,'paired':pair,'delta_ci_pp':ci_pair(pair),'common_pct':a1['wins'][side]/4,'mixed_pct':b['wins'][side]/4,'seed_pair':[r['paired'] for r in rs],'by_opponent':[r['by_opponent'] for r in rs],'fixture_sha256':[r['fixture_sha256'] for r in rs]};common.append(row)
raw={'matrix_counter':{str(k):rs for k,rs in cases.items()},'common':{str(side):[json.loads((P/f'common_{seed}_{side}.json').read_text()) for seed in SEEDS] for side in (0,1)}}
(P/'outcomes.json').write_text(json.dumps(raw,separators=(',',':'),ensure_ascii=False)+'\n')
res={'seeds':SEEDS,'source_files':sources,'actual_battles':9*400+8*400*2+2*400*2,'matrix':m,'counter_comparisons':c,'common_mixed':common,'matrix_total':a,'matrix_H_pct':a['wins'][0]/36,'matrix_U_pct':a['wins'][1]/36,'matrix_H_ci':wilson(a['wins'][0],3600),'human_deck_means':rows,'undead_deck_means':cols,'loss_to_comeback_pct':[100*a['comeback'][i]/a['losses'][i] for i in (0,1)],'outcomes_sha256':sha(P/'outcomes.json'),'engine_sha256':sha(P/'scripts/battle.gd'),'cards_sha256':sha(P/'scripts/cards.gd'),'comparison_sha256':sha(P/'scripts/counter_compare.gd'),'common_sha256':sha(P/'scripts/common_mix_compare.gd')}
(P/'results.json').write_text(json.dumps(res,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({'battles':res['actual_battles'],'matrix':[[r['id'],r['control']['wins'],r['H_pct']] for r in m],'total':a['wins'],'H':res['matrix_H_pct'],'CI':res['matrix_H_ci'],'row':rows,'col':cols,'comeback':res['loss_to_comeback_pct'],'locked':a['first2'],'counter':[[r['id'],r['on'],r['off_pct'],r['on_pct'],r['delta_ci_pp'],r['cast_games']] for r in c],'common':[[r['side'],r['common_pct'],r['mixed_pct'],r['delta_ci_pp']] for r in common],'raw_sha':res['outcomes_sha256']},ensure_ascii=False))
