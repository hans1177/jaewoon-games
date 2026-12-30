#!/usr/bin/env python3
"""Compile weather/environment continuous presets beside the existing skill VFX author."""
import argparse, json, re
from pathlib import Path
from skill_fx_author import number

def layer(shape, texture, motion, color, opacity, count, life, size, depth, speed, direction, fade, reduced):
    return dict(shape=shape, texture=texture, motion=motion, color=color, opacity=opacity,
                count=dict(zip(("minimum","mobile","desktop"), count)), lifetime=life,
                size=size, depth=depth, speed=speed, direction=direction, fade=fade,
                reduced_count=reduced)

DEFAULT = {
    "rain": {"event":"weather.rain", "layers":[
        layer("streak","rain_taper","fall","#d9e8f2",.65,[40,86,150],.78,[.026,.62],[3.5,32],1.0,[.16,-1],[.10,.14],12),
        layer("streak","rain_taper","fall","#b5cdda",.42,[20,42,80],1.08,[.038,.95],[7,50],.85,[.20,-1],[.12,.18],4)]},
    "storm": {"event":"weather.storm","layers":[
        layer("streak","rain_taper","fall","#d9e8ef",.80,[56,115,200],.53,[.036,.82],[3.5,34],1.2,[.48,-1],[.08,.15],12),
        layer("streak","rain_taper","fall","#bed0dc",.55,[26,52,100],.80,[.047,1.12],[8,55],1.0,[.65,-1],[.12,.18],4),
        layer("veil","mist_noise","drift","#bed1d9",.16,[2,4,7],4.5,[4.0,.60],[9,48],.42,[1,-.08],[.24,.24],2)]},
    "fog": {"event":"weather.fog","layers":[
        layer("veil","mist_noise","drift","#dae2e0",.20,[3,6,11],9,[5.5,1.3],[6,55],.14,[.65,.04],[.28,.28],3)]},
    "head": {"event":"weather.headwind","layers":[
        layer("veil","mist_noise","drift","#e1e8e5",.10,[2,4,6],3.7,[2.8,.26],[12,42],.38,[-1,.02],[.24,.24],1)]},
    "tail": {"event":"weather.tailwind","layers":[
        layer("veil","mist_noise","drift","#e1e8e5",.09,[1,3,5],4.2,[2.5,.22],[12,42],.30,[1,.02],[.25,.25],1)]},
}
def compile_catalog(source):
    if not isinstance(source,dict) or not 1<=len(source)<=32: raise ValueError("expected 1..32 presets")
    for key,p in source.items():
        if not re.fullmatch(r'[a-z][a-z0-9_]{1,48}',key) or not re.fullmatch(r'[a-z][a-z0-9_.]{1,63}',p["event"]): raise ValueError("invalid semantic identifier")
        if not 1<=len(p["layers"])<=3: raise ValueError("expected 1..3 layers")
        counts=dict(minimum=0,mobile=0,desktop=0); reduced=0
        for l in p["layers"]:
            if l["shape"] not in ("streak","veil") or l["texture"] not in ("rain_taper","mist_noise") or l["motion"] not in ("fall","drift"): raise ValueError("unsupported shape/texture/trajectory")
            if not re.fullmatch(r'#[0-9a-fA-F]{6}',l["color"]): raise ValueError("invalid RGB")
            number(l["opacity"],.01,.85); number(l["lifetime"],.25,15); number(l["speed"],.05,2)
            w,h=l["size"]; number(w,.01,8);number(h,.05,3)
            a,b=l["depth"];number(a,2,40);number(b,a,80)
            x,y=l["direction"];number(x,-1,1);number(y,-1,1)
            if abs(x)+abs(y)<.01:raise ValueError("zero direction")
            a,b=l["fade"];number(a,.05,.45);number(b,.05,.45)
            for k in counts:
                n=number(l["count"][k],0,320)
                if not isinstance(n,int):raise ValueError("count integer")
                counts[k]+=n
            n=number(l["reduced_count"],0,24)
            if not isinstance(n,int):raise ValueError("count integer")
            reduced+=n
        if any(counts[k]>v for k,v in dict(minimum=90,mobile=180,desktop=320).items()) or reduced>20:raise ValueError("visual budget")
    return {"schema":1,"presets":source}
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source",type=Path)
    ap.add_argument("--output",type=Path,default=Path(__file__).resolve().parents[1]/"data/continuous_fx_presets.json")
    ap.add_argument("--list",action="store_true")
    args=ap.parse_args()
    if args.list:
        print("\n".join(f"{k}: {v['event']}" for k,v in DEFAULT.items()));return
    data=compile_catalog(json.loads(args.source.read_text()) if args.source else DEFAULT)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(data,sort_keys=True,ensure_ascii=False,indent=2)+"\n")
    print(f"Generated {len(data['presets'])} continuous presets: {args.output}")
if __name__=="__main__":main()
