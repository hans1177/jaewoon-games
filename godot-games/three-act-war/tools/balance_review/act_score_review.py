import json,collections
r=json.load(open('/tmp/triwar_balance_check/baseline_rows.json'))
def side(x):return 'H' if x>1e-9 else 'U' if x< -1e-9 else 'T'
patterns=collections.Counter(); majority=collections.Counter();final=collections.Counter(); changed=collections.Counter();delta=collections.Counter();dt=collections.Counter()
for m in r:
 g=[s['human']-s['undead'] for s in m['stages']]
 p=''.join(map(side,g));patterns[p]+=1
 f=side(g[2]);final[f]+=1
 w=side(p.count('H')-p.count('U')); majority[w]+=1
 if f!=w:changed[f+w]+=1
 d=''.join(map(side,[g[0],g[1]-g[0],g[2]-g[1]]));delta[d]+=1;dt[side(d.count('H')-d.count('U'))]+=1
n=len(r)
first=collections.Counter();first_win=collections.Counter();late=collections.Counter()
for a,k in patterns.items():
 first[a[0]]+=k
 if a[0]==side(a.count('H')-a.count('U')):first_win[a[0]]+=k
 if a in ('HUU','UHH'):late[a]+=k
res={'n':n,'patterns':dict(patterns),'final_winner':dict(final),'majority_winner':dict(majority),'winner_change':dict(changed),'first_act_winner':dict(first),'first_act_winner_match_winner':dict(first_win),'first_act_loss_then_two_wins':dict(late),'both_first_two_wins':sum(k for p,k in patterns.items() if p[:2] in ('HH','UU')),'stage_delta_patterns_exploratory':dict(delta),'stage_delta_majority_exploratory':dict(dt)}
print(json.dumps(res,indent=2))
