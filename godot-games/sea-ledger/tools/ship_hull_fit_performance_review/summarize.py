import json,statistics as s
from pathlib import Path
import numpy as np
def summary(path):
    d=[json.loads(x.split("SAMPLE ",1)[1]) for x in Path(path).read_text().splitlines() if x.startswith("SAMPLE ")]
    assert len(d)==12 and all(len(x["ms"])==40 and x["meshes"]==31 and x["cloth"]==1 for x in d)
    assert [(x["pair"],x["mode"]) for x in d]==[(p,m) for p in range(6) for m in (("baseline","candidate") if p%2==0 else ("candidate","baseline"))]
    block={(x["pair"],x["mode"]):s.median(x["ms"]) for x in d}
    pairs=[]
    for p in range(6):
        a,b=block[p,"baseline"],block[p,"candidate"];pairs.append({"pair":p,"baseline_median_ms":a,"candidate_median_ms":b,"candidate_pct":100*(b/a-1)})
    modes={}
    for mode in ("baseline","candidate"):
        rows=[x for x in d if x["mode"]==mode];samples=np.array([y for x in rows for y in x["ms"]]);blocks=np.array([block[p,mode] for p in range(6)])
        modes[mode]={"pooled_frames":len(samples),"frame_median_ms":float(np.median(samples)),"frame_p10_p90_ms":np.percentile(samples,[10,90]).tolist(),"frame_q25_q75_ms":np.percentile(samples,[25,75]).tolist(),"block_median_ms":float(np.median(blocks)),"block_min_max_ms":[float(blocks.min()),float(blocks.max())],"calls":sorted(set(x["calls"] for x in rows)),"primitives":sorted(set(x["primitives"] for x in rows))}
    dif=[x["candidate_pct"] for x in pairs]
    return {"modes":modes,"paired_blocks":pairs,"paired_pct_median":s.median(dif),"paired_pct_range":[min(dif),max(dif)],"candidate_slower_pairs":sum(x>0 for x in dif)}
print(json.dumps({m:summary("bench_"+m+".log") for m in ("pc","mobile")},indent=2))
