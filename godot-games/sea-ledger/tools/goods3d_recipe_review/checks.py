"""Optional CPU fixture; synthetic accepted receipts are not production evidence."""
import copy,json,struct,sys,tempfile
from pathlib import Path
from PIL import Image
from recipe_memory import *

if len(sys.argv)!=2:raise SystemExit("usage: checks.py EXACT_NEGATIVE_JSON_DIR")
root=Path(sys.argv[1]);checks=[]
def ok(n,v):
    assert v,n
    checks.append(n)
def hold(c,rs,root=None,fixture=False):
    res=select_recipe(c,rs,root,allow_fixture=fixture)
    return res["status"]=="HOLD" and not res["reused"]
def git_blob(p):
    b=p.read_bytes()
    return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
pins={"first8.json":"1d49a835fba07093742cc618f36757e6d5e2cd7d","cloth.json":"951f42816311710ca7ec3efe988c2f98d6ba806d","clothpbr.json":"f5d8672313e0f62f3e5cfba35d8ac7fd092d5e6a","cinnamon.json":"839d6f191303b76f6a76ab437e4a10f8efa083bb","beer.json":"aaeb7528c4a059deb2bc0ba8d01331fd96eb6bfb"}
actual={}
for f,sha in pins.items():
    p=root/f
    ok("exact negative source blob "+f,git_blob(p)==sha)
    actual[f]=json.loads(p.read_text())
for gid,r in actual["first8.json"]["files"].items():
    ok("first8 actual source HOLD "+gid,r["decision"]=="HOLD_UNREVIEWED" and r["visual_result"].startswith("HOLD:"))
    # Actual context is incomplete: there is no accepted matte, actual model
    # weights/package profile or positive four-view evidence. Do not invent it.
    current={"good_id":gid,"source_sha256":r["source_sha256"],"rgba_pixel_sha256":r["rgba_pixel_sha256"]}
    ok("first8 actual no reuse "+gid,hold(current,[r]))
ok("eight actual records",len(actual["first8.json"]["files"])==8)
ok("actual preflight zero model/GLB",actual["first8.json"]["actual_preflight"]["model_loads"]==0 and actual["first8.json"]["actual_preflight"]["GLB_outputs"]==0)
# Explicitly synthetic context and test visual files: none are game evidence.
h=lambda x:digest({"fixture":x})
packages={k:"fixture-version" for k in PACKAGE_KEYS};packages["tsr_source_commit"]="a"*40
ctx={"good_id":"fixture_only","source_sha256":h("source"),"mask_sha256":h("mask"),"rgba_pixel_sha256":h("rgba"),"matte_method":"manual_alpha","producer_git_blob":"b"*40,"adapter_git_blob":"c"*40,
     "model":{"id":"fixture-model","weights_sha256":h("weights"),"config_sha256":h("config")},
     "generation":{"mc_resolution":256,"smooth":6,"max_tris":10000,"texture_px":1024,"project":True,"roughness_profile_sha256":h("roughness"),"hints_sha256":h("hints")},
     "packages":packages,"package_profile_sha256":digest(packages)}
ok("synthetic context complete",valid_context(ctx))
for f,r in actual.items():
    ok("actual raw receipt not accepted "+f,hold(ctx,[r]))
with tempfile.TemporaryDirectory() as d:
    d=Path(d)
    def ref(p):return {"path":p.name,"sha256":digest_bytes(p.read_bytes())}
    # A valid synthetic minimal glTF triangle, not a producer output.
    def glb(p,z=0.0):
        bin_data=struct.pack("<9f",0,0,z,1,0,z,0,1,z)
        doc={"asset":{"version":"2.0"},"buffers":[{"byteLength":len(bin_data)}],"bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":len(bin_data)}],"accessors":[{"bufferView":0,"componentType":5126,"count":3,"type":"VEC3","min":[0,0,z],"max":[1,1,z]}],"meshes":[{"primitives":[{"attributes":{"POSITION":0}}]}],"nodes":[{"mesh":0}],"scenes":[{"nodes":[0]}],"scene":0}
        j=json.dumps(doc,separators=(",",":")).encode();j+=b" "*((-len(j))%4)
        total=12+8+len(j)+8+len(bin_data)
        p.write_bytes(struct.pack("<4sII",b"glTF",2,total)+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(bin_data),b"BIN\x00")+bin_data)
    candidate=d/"fixture_triangle.glb";glb(candidate)
    views={}
    for i,v in enumerate(VIEWS):
        full=d/(v+"_full.png");crop=d/(v+"_192.png")
        Image.new("RGB",(320,240),(20+i*31,60,90)).save(full)
        Image.new("RGB",(192,192),(23+i*31,70,100)).save(crop)
        views[v]={"decision":"ACCEPT","full":ref(full),"crop192":ref(crop)}
    positive={"schema":SCHEMA,"context":copy.deepcopy(ctx),"recipe":{"fg":0.85,"strip":False},"candidate_glb":ref(candidate),
              "review":{"decision":"ACCEPT","reviewer":"SYNTHETIC TEST ONLY","kind":"actual_native_four_view_192","engine_version":"fixture-not-engine","views":views,"fixture_only":True}}
    before=canonical(positive)
    ok("fixture never production positive",hold(ctx,[positive],d))
    res=select_recipe(ctx,[positive],d,allow_fixture=True)
    ok("explicit fixture only accepted path",res["status"]=="REVIEWED" and res["fixture_only"] and res["recipe"]==positive["recipe"])
    dup=select_recipe(ctx,[positive,copy.deepcopy(positive)],d,allow_fixture=True)
    ok("identical duplicate idempotent",dup["recipe"]==res["recipe"] and dup["duplicates"]==1 and dup["receipt_sha256"]==res["receipt_sha256"])
    ok("source records immutable",canonical(positive)==before)
    # Every exact source/mask/version/profile/params change denies reuse.
    for field,new in [("good_id","other"),("source_sha256",h("changed source")),("mask_sha256",h("changed mask")),("rgba_pixel_sha256",h("changed rgba")),("matte_method","border_near_white_4conn_v1"),("producer_git_blob","d"*40),("adapter_git_blob","e"*40)]:
        x=copy.deepcopy(ctx);x[field]=new;ok("mismatch "+field,hold(x,[positive],d,True))
    for field in ("weights_sha256","config_sha256","id"):
        x=copy.deepcopy(ctx);x["model"][field]=h("changed "+field);ok("mismatch model "+field,hold(x,[positive],d,True))
    for field,value in [("mc_resolution",192),("smooth",3),("max_tris",9000),("texture_px",768),("project",False),("roughness_profile_sha256",h("changed roughness")),("hints_sha256",h("changed hints"))]:
        x=copy.deepcopy(ctx);x["generation"][field]=value;ok("mismatch generation "+field,hold(x,[positive],d,True))
    x=copy.deepcopy(ctx);x["packages"]["torch"]="other";x["package_profile_sha256"]=digest(x["packages"]);ok("mismatch complete package profile",hold(x,[positive],d,True))
    x=copy.deepcopy(ctx);x["package_profile_sha256"]=h("wrong profile");ok("package digest invalid",hold(x,[positive],d,True))
    x=copy.deepcopy(ctx);del x["mask_sha256"];ok("missing approved mask",hold(x,[positive],d,True))
    for decision in ("HOLD","FAIL","REJECT"):
        x=copy.deepcopy(positive);x["review"]["decision"]=decision
        ok("negative never selected "+decision,hold(ctx,[x],d,True))
        ok("negative same recipe blocks positive "+decision,hold(ctx,[positive,x],d,True))
    x=copy.deepcopy(positive);x["review"]["views"]["rear"]["decision"]="HOLD";ok("rear review HOLD",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);del x["review"]["views"]["left"];ok("missing view",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["views"]["left"]=copy.deepcopy(x["review"]["views"]["front"]);ok("recycled view rejected",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["reviewer"]="";ok("missing reviewer",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["kind"]="front_score_only";ok("front score not approval",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["recipe"]["strip"]=True;ok("largest component strip rejected",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["views"]["left"]["crop192"]=x["review"]["views"]["left"]["full"];ok("wrong crop size",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["views"]["left"]["full"]["sha256"]=h("bad");ok("tampered evidence hash",hold(ctx,[x],d,True))
    x=copy.deepcopy(positive);x["review"]["views"]["left"]["full"]["path"]="../outside.png";ok("path traversal rejected",hold(ctx,[x],d,True))
    ok("evidence missing root",hold(ctx,[positive],None,True))
    x=copy.deepcopy(positive);x["recipe"]["fg"]=0.75;ok("multiple positive recipes HOLD",hold(ctx,[positive,x],d,True))
    other=d/"fixture_triangle2.glb";glb(other,1.0);x=copy.deepcopy(positive);x["candidate_glb"]=ref(other);ok("same recipe multiple output hashes HOLD",hold(ctx,[positive,x],d,True))
    bad=d/"not_glb.glb";bad.write_bytes(b"not model");x=copy.deepcopy(positive);x["candidate_glb"]=ref(bad);ok("malformed GLB witness not accepted",hold(ctx,[x],d,True))
print("RECIPE_LOOKUP_CHECKS",len(checks),"PASS")
print(json.dumps(checks))
