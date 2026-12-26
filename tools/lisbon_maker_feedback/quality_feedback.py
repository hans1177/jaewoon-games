"""Private, read-only advisory for existing makers; not the canonical XP motor.
Receipts must be caller-authorized and digest-pinned. No source payload is stored.
"""
import hashlib, json, math, re
from pathlib import Path
from dataclasses import dataclass, asdict

HEX = re.compile(r"[0-9a-f]{64}\Z")
CATEGORIES = frozenset(("LOWER_SKIRT", "UPPER_OVERLAY", "HAND_MOTION", "HEADWEAR", "HEADWEAR_HAIR_COMBINATION"))
VERDICTS = frozenset(("HOLD", "REJECT"))
REASONS = frozenset(("NONE", "FLOATING_UPPER", "INCOMPLETE_SKIN", "HAIR_OVERLAP", "VISUAL_RUNTIME_PENDING"))
METRIC_LIMIT = 1000000000
ALLOWED_METRICS = frozenset(("frames", "checks", "contacts", "waist_samples", "waist_median_mm", "waist_p95_mm", "waist_min_mm", "waist_max_mm", "shoulder_max_mm", "errors", "hair_overlap_pairs", "hem_min_ground_height_m"))
def sha(data):
    return hashlib.sha256(data).hexdigest()
def digest_obj(value):
    return sha(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode())
def assert_hash(value):
    if not isinstance(value, str) or not HEX.fullmatch(value):
        raise ValueError("exact SHA256 required")
    return value
def read_pin(path, expected):
    expected = assert_hash(expected)
    p = Path(path)
    if p.is_symlink() or not p.is_file() or p.stat().st_size > 2000000:
        raise ValueError("small regular receipt required")
    raw = p.read_bytes()
    if sha(raw) != expected:
        raise ValueError("receipt digest mismatch")
    return json.loads(raw)
@dataclass(frozen=True)
class Scope:
    source_sha256: str
    rig_signature_sha256: str
    category: str
    def __post_init__(self):
        assert_hash(self.source_sha256)
        assert_hash(self.rig_signature_sha256)
        if self.category not in CATEGORIES: raise ValueError("unknown category")

def source_fingerprint(source_dir, expected_by_name):
    """Validate exact already-authorized source bytes; names/hashes only fingerprinted."""
    if not expected_by_name: raise ValueError("no source pins")
    source_dir = Path(source_dir)
    for name, expected in sorted(expected_by_name.items()):
        if not isinstance(name, str) or Path(name).name != name or name in (".", ".."):
            raise ValueError("unsafe source name")
        p=source_dir/name
        if p.is_symlink() or not p.is_file(): raise ValueError("source file missing")
        h=hashlib.sha256()
        with p.open("rb") as f:
            for block in iter(lambda: f.read(1024*1024), b""): h.update(block)
        if h.hexdigest()!=assert_hash(expected): raise ValueError("source digest mismatch")
    return digest_obj(sorted(expected_by_name.items()))

def normalize(scope, artifact_sha, receipt_hashes, metrics, numeric_status, visual_verdict="HOLD", reason="VISUAL_RUNTIME_PENDING"):
    """Explicit owner verdict supplied separately; numeric PASS never yields approval."""
    if not isinstance(scope, Scope): raise ValueError("scope required")
    assert_hash(artifact_sha)
    hashes=sorted(set(assert_hash(x) for x in receipt_hashes))
    if not hashes: raise ValueError("receipt digest required")
    if numeric_status not in ("SAMPLED_ZERO_CONTACTS", "MEASURED_FAILURE"):
        raise ValueError("unsupported numeric status")
    if visual_verdict not in VERDICTS or reason not in REASONS:
        raise ValueError("no implicit approval")
    if visual_verdict=="REJECT" and reason in ("NONE","VISUAL_RUNTIME_PENDING"):
        raise ValueError("explicit rejection cause needed")
    if set(metrics)-ALLOWED_METRICS or not metrics:
        raise ValueError("unknown/no metrics")
    for k,v in metrics.items():
        if type(v) not in (int,float) or not math.isfinite(v) or not 0<=v<=METRIC_LIMIT:
            raise ValueError("invalid metric")
    if numeric_status=="SAMPLED_ZERO_CONTACTS" and (metrics.get("contacts")!=0 or metrics.get("checks",0)<=0):
        raise ValueError("zero-contact evidence required")
    if numeric_status=="MEASURED_FAILURE" and not (metrics.get("contacts",0)>0 or metrics.get("errors",0)>0 or metrics.get("hair_overlap_pairs",0)>0 or visual_verdict=="REJECT"):
        raise ValueError("failure evidence required")
    row=dict(scope=asdict(scope), artifact_sha256=artifact_sha, receipt_sha256=hashes,
             measurements=metrics, numeric_status=numeric_status, visual_verdict=visual_verdict,
             reason=reason, authority="PRIVATE_ADVISORY_ONLY", xp=0,
             runtime_pass=False, production_approval=False)
    row["receipt_id"]=digest_obj(row)
    return row

def skirt_measurements(receipt):
    modules=("Body","Arms","Legs","Feet")
    names={"source/Female_Peasant_"+m+".gltf" for m in modules}
    if not isinstance(receipt,dict) or set(receipt["contacts"])!=names or set(receipt["max_contacts_per_frame"])!=names:
        raise ValueError("incomplete body checks")
    f=receipt["frames"]; n=receipt["body_module_samples"]
    if type(f)!=int or type(n)!=int or f<=0 or n!=4*f or receipt["waist_samples"]!=160*f:
        raise ValueError("unmatched sampled scope or waistband rows")
    if any(type(x)!=int or x<0 for k in ("contacts","max_contacts_per_frame") for x in receipt[k].values()):
        raise ValueError("invalid contact counters")
    c=sum(receipt["contacts"].values())
    if c==0 and (receipt["frames_with_contacts"]!=0 or any(receipt["max_contacts_per_frame"].values())):
        raise ValueError("inconsistent contact evidence")
    m={k:receipt[k] for k in ("frames","waist_samples","waist_median_mm","waist_p95_mm","waist_min_mm","waist_max_mm")}
    m.update(checks=n, contacts=c)
    if not m["waist_min_mm"] <= m["waist_median_mm"] <= m["waist_p95_mm"] <= m["waist_max_mm"]:
        raise ValueError("invalid waist distribution")
    return m, "MEASURED_FAILURE" if c else "SAMPLED_ZERO_CONTACTS"

def advise(scope, records):
    """Exact tuple only; contradictory rows are held; raw arrays never returned."""
    matches={}
    conflict=set()
    for r in records:
        if r.get("scope")!=asdict(scope): continue
        if r.get("authority")!="PRIVATE_ADVISORY_ONLY" or r.get("xp")!=0 or r.get("runtime_pass") is not False or r.get("production_approval") is not False:
            raise ValueError("unexpected authority")
        core={k:v for k,v in r.items() if k!="receipt_id"}
        if digest_obj(core)!=r.get("receipt_id"): raise ValueError("corrupted normalized receipt")
        key=r["artifact_sha256"]
        old=matches.get(key)
        if old is not None and old["receipt_id"]!=r["receipt_id"]:
            conflict.add(key)
        else: matches[key]=r
    result=[]
    for key,r in sorted(matches.items()):
        if key in conflict:
            action="CONFLICT_REMEASURE"
        elif r["visual_verdict"]=="REJECT" or r["numeric_status"]=="MEASURED_FAILURE":
            action="AVOID_EXACT_REJECTED_CANDIDATE"
        else:
            action="REMEASURE_SAMPLED_CANDIDATE"
        result.append(dict(artifact_sha256=key,action=action,measurement=r["measurements"],reason=r["reason"],visual_verdict=r["visual_verdict"]))
    return result
