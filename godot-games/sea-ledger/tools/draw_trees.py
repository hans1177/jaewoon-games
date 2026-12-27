import json,sys,math
G,O=sys.argv[1:3]
J=lambda n:json.load(open(f'{G}/data/{n}.json'))
N,S,D=J('nation_tech'),J('science_tree'),J('growth_table');P=J('ports')
dn={d['id']:d for d in S['disciplines']};T={t['id']:t for t in N['techs']};st=D['stage']
C={(c['field'],c['stage']):c for c in D['cells']}
col={'agri':('#7f9a3f','#e7f0c4'),'craft':('#b5502f','#fbdccb'),'commerce':('#c08227','#fce9bd'),'sea':('#3f7fa0','#d3e9f3'),'medicine':('#4f9a80','#d5f0e4'),'politics':('#8467a8','#e9dcf6'),'art':('#b8597c','#fbdbe6'),'culture':('#a0762e','#f8e6bf'),'learning':('#4a6fb0','#dbe6fa')}
W,H=1180,1180
def wrap(s,n):
    out=[''];
    for w in s.replace('·',' ·').split(' '):
        if len(out[-1])+len(w)>n and out[-1]: out.append(w)
        else: out[-1]=(out[-1]+' '+w).strip()
    return [o.replace(' ·','·') for o in out]
def tree(f):
    c,l=col[f];g='';pos={};nodes=[]
    for s in range(1,6):
        ts=[t for t in N['techs'] if t['field']==f and st[t['id']]==s];new=[x[0] for x in C[f,s]['tech'] if x[1]==1]
        row=[(t['id'],t['name']['ko'],0) for t in ts]+[('n%d%d'%(s,i),n,1) for i,n in enumerate(new)]
        n=len(row);y=900-(s-1)*178;sp=min(210,1060/max(1,n))
        for i,(k,nm,w) in enumerate(row):
            x=W/2+(i-(n-1)/2)*sp;yy=y+(26 if n>4 and i%2 else 0);pos[k]=(x,yy);nodes.append((k,nm,w,s))
    # 줄기와 가지
    g+=f'<path d="M{W/2-34} 1000 C{W/2-22} 760 {W/2-12} 460 {W/2-4} 130 L{W/2+4} 130 C{W/2+12} 460 {W/2+22} 760 {W/2+34} 1000Z" fill="#6b4524"/>'
    for s in range(1,6):
        y=900-(s-1)*178
        g+=f'<text x="26" y="{y+6}" font-size="20" font-weight="700" fill="#e8c98a">{s}단계</text><path d="M96 {y} H{W-20}" stroke="#e8c98a" stroke-opacity=".13" stroke-dasharray="4 7"/>'
    for k,nm,w,s in nodes:
        x,y=pos[k];ty=y+92;g+=f'<path d="M{W/2} {ty+22} C{W/2+(x-W/2)*.35} {ty} {x} {ty-10} {x} {y+30}" stroke="#7d5430" stroke-width="{11-s*1.4}" fill="none" stroke-linecap="round"/>'
    for t in N['techs']:
        if t['field']!=f: continue
        for a in t['after']:
            if a in pos and st[a]!=st[t['id']]:
                (x0,y0),(x1,y1)=pos[a],pos[t['id']];g+=f'<path d="M{x0} {y0-24} C{x0} {y0-80} {x1} {y1+90} {x1} {y1+30}" stroke="{c}" stroke-width="3" fill="none" opacity=".75"/>'
    for k,nm,w,s in nodes:
        x,y=pos[k];ls=wrap(nm,8);bw=max(118,max(len(q) for q in ls)*17+22);h=20*len(ls)+16
        fr=[]
        if k in T:
            fr=[(N['goods'][i]['name'],'#5f8040') for i in T[k]['goods']][:3];bl=[]
            for b in T[k]['buildings']:
                n0=N['buildings'][b]['name'].split('(')[0]
                if n0 not in bl: bl.append(n0)
            more=len(bl)-2;bt=' · '.join(bl[:2])+(f' 외 {more}' if more>0 else '')
        else:
            i=int(k[-1]);b=[q[0] for q in C[f,s]['build'] if q[1]==1];bt=b[0] if b else '';fr=[(q[0],'#c0392b') for q in C[f,s]['good'] if q[1]==1]
        if bt:
            bt=wrap(bt,13)[:2]
            for i,q in enumerate(bt): g+=f'<text x="{x}" y="{y+h/2+17+i*16}" text-anchor="middle" font-size="14" fill="#f3dfb4" stroke="#1b1009" stroke-width="4" paint-order="stroke">{q}</text>'
        g+=f'<rect x="{x-bw/2}" y="{y-h/2}" width="{bw}" height="{h}" rx="{h/2 if h<40 else 18}" fill="{"#fff0ea" if w else l}" stroke="{"#d2452f" if w else c}" stroke-width="3" {"stroke-dasharray=\'7 4\'" if w else ""}/>'
        for i,q in enumerate(ls): g+=f'<text x="{x}" y="{y-h/2+23+i*20}" text-anchor="middle" font-size="17" font-weight="700" fill="#2f1b0a">{q}</text>'
        for i,(q,cc) in enumerate(fr):
            fx=x+(i-(len(fr)-1)/2)*62;g+=f'<circle cx="{fx}" cy="{y-h/2-13}" r="8" fill="{cc}" stroke="#fff3cf" stroke-width="1.5"/>'
            g+=f'<text x="{fx}" y="{y-h/2-25}" text-anchor="middle" font-size="12.5" fill="#cfe6a6" stroke="#1b1009" stroke-width="3.5" paint-order="stroke">{q.split("·")[0][:6]}</text>'
    br=[q[0] for q in C[f,5]['good'] if q[1]==2]
    for i,q in enumerate(br):
        x=W/2+(i-(len(br)-1)/2)*min(160,1080/len(br));g+=f'<path d="M{W/2} 180 Q{x} 160 {x} 88" stroke="#7d5430" stroke-width="3" fill="none"/><circle cx="{x}" cy="82" r="15" fill="#f0b429" stroke="#fff3cf" stroke-width="2.5"/>'
        for j,z in enumerate(wrap(q,8)): g+=f'<text x="{x}" y="{44+j*17-(len(wrap(q,8))-1)*8}" text-anchor="middle" font-size="14" font-weight="700" fill="#ffd873" stroke="#1b1009" stroke-width="4" paint-order="stroke">{z}</text>'
    # 뿌리: 이 나무의 기술이 쓰는 학문
    use={}
    for t in N['techs']:
        if t['field']==f:
            for d in t['needs']: use[d]=use.get(d,0)+1
    ds=sorted(use,key=lambda d:(dn[d]['kind']!='basic',-use[d]))[:9]
    g+=f'<rect x="0" y="1010" width="{W}" height="{H-1010}" fill="#3a2513"/><path d="M0 1010 q60 -14 118 0 t118 0 118 0 118 0 118 0 118 0 118 0 118 0 118 0 118 0" fill="none" stroke="#6f8a3c" stroke-width="10"/><text x="26" y="1052" font-size="20" font-weight="700" fill="#e8c98a">뿌리</text><text x="26" y="1076" font-size="14" fill="#cbb58c">학문</text>'
    for i,d in enumerate(ds):
        x=170+i*(W-230)/max(1,len(ds)-1) if len(ds)>1 else W/2;y=1078+(38 if i%2 else 0);b=dn[d]['kind']=='basic';q=dn[d]['name']
        g+=f'<path d="M{W/2} 1000 C{W/2} 1040 {x} 1030 {x} {y-14}" stroke="#8a6238" stroke-width="5" fill="none"/><rect x="{x-len(q)*8.5-12}" y="{y-16}" width="{len(q)*17+24}" height="30" rx="15" fill="{"#f3d98d" if b else "#bcd3e6"}" stroke="#1b1009"/><text x="{x}" y="{y+5}" text-anchor="middle" font-size="16" font-weight="700" fill="#2f1b0a">{q}</text>'
    return f'<div class="c" style="border-color:{c}"><h2 style="background:{c}">{D["fields"][f]} 나무</h2><svg viewBox="0 0 {W} {H}">{g}</svg></div>'
fs=list(D['fields'])
css='<meta charset=utf-8><style>*{box-sizing:border-box;margin:0}body{background:#1b1009;color:#f2e4c4;font-family:"Noto Sans KR",sans-serif;padding:20px;width:2480px}h1{font:700 42px "Noto Serif KR",serif;color:#ffdf9a}p{font-size:22px;color:#d9c496;margin:6px 0 16px}.g{display:grid;grid-template-columns:1fr 1fr;gap:20px}.c{border:4px solid;border-radius:18px;overflow:hidden;background:radial-gradient(circle at 50% 30%,#3a2a17,#1f130a)}h2{font:700 32px "Noto Serif KR",serif;color:#fff;padding:8px 22px}svg{width:100%;display:block}b.k{display:inline-block;padding:1px 12px;border-radius:14px;color:#2f1b0a;font-size:19px}</style>'
lead='<p>아래에서 위로 자란다. <b class=k style="background:#f3d98d">기본 학문</b> <b class=k style="background:#bcd3e6">전문 학문(둘을 합침)</b> 이 뿌리, 가운데 이름표가 기술, 그 밑 글씨가 세워지는 건물, <b class=k style="background:#8db865">초록 열매</b> = 교역품, <b class=k style="background:#f0b429">금 열매</b> = 특산 명품, <b class=k style="background:#ffb9a8">빨간 점선</b> = 새 제안</p>'
open(O+'/trees.html','w').write(css+'<h1>아홉 그루의 발전 나무</h1>'+lead+'<div class=g>'+''.join(tree(f) for f in fs)+'</div>')
