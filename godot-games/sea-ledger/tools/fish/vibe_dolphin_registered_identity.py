#!/usr/bin/env python3
"""Immutable registered-dolphin identity check, no model work or write.
The first registered knowledge viewer predates a committed recipe-scope
manifest; these exact reviewed blobs migrate its identity without rebaking.
Changed sources/recipes/registration are explicitly held for a future
authorized revision, never silently skipped or overwritten.
"""
import hashlib,json,re,subprocess
from pathlib import Path
ID="zoo_dolphin"
SOURCE="2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6"
CANDIDATE="90b7a72b262ef00883747b241b89b9bb8859fdb5bdaeb57dfd06793e6b1b38b9"
MODEL="assets/animals/zoo_dolphin_original.glb"
MODEL_BLOB="e3d37f55d89442ee98beb306c8da777b1525c990"
PROOF_SHA="83f1b040521460bbebdc9ddf754aaa519dd37c0949200dffd184c4ee23e7420f"
PROOF="tools/registration_evidence/zoo_dolphin_"+PROOF_SHA+".json"
PROOF_BLOB="3bfa7b93ae754df53cad9c1544722452a11df65f"
PROOF_COMMIT="da93a56e8bc53e25ef0e58392f07bbf29e725408"
REGISTRY="data/native_knowledge_models.json"
PROFILE="dolphin-v5-creative-viewer-exact-20261229"
BENCHMARK="tools/registration_evidence/dolphin_v5_creative_calibration.json"
BENCHMARK_SHA="365bae60d8f07f27e5b3e442dda2d81592db89635c3ace98686e03a9a191c2fd"
RECIPE_SCOPE={
 "tools/fish/references/dolphin_reference.png":"20d0ea67ae09d95af2f068456e69b783ea042a49",
 "tools/fish/references/dolphin_reference_receipt.json":"5e3178cc421e25a6360f370f46a685be42102a97",
 "tools/fish/references/dolphin_ventral_reference.png":"e3b797aaa9ef808b5d82d353bc1065de71f46aa5",
 "tools/fish/references/dolphin_ventral_reference_receipt.json":"319266d6f456061296009ca04dc6fcc418658ae5",
 "tools/fish/evidence/dolphin_source_semantic_receipt.json":"7f261c39c115c077be48c32d4d51763a427a8925",
 "tools/fish/dolphin_source_semantics.py":"5281b2039b5f58e9c3da0dc861f686c9b8ce794b",
 "tools/fish/dolphin_ventral_texture_repair.py":"a746ec09899ce77c74c54409724924f1dd954cb2",
 "tools/fish/evidence/dolphin_ventral_texture_repair_evidence.json":"9f2957289330b3ef4c8e32bf7b3a2776d4708183",
 "tools/fish/cetacean_generator.py":"c5ab534dcc120c5f4302297848482cdadb0c8671",
 "tools/fish/cetacean_motion_probe.gd":"740d6de93a542b6cb7aa1f912820ecfceff52fd0",
 "tools/fish/fish_gltf.py":"5c9aec1bdd067caa26ba5f81bf699e0bcb29baf3",
 "tools/fish/swim_motion.py":"f15406672ec298d1e9eb8aaffc802c578cc4a4fd",
 "tools/fish/marine_native_stage.py":"26cb76a861c2dcdb9d635fe34634e2e3957e89a3",
 "tools/fish/flat_ray_stage.py":"83f174ab507363e12a4840b12ef232dd2f342ea0"}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def registered_state(game,root,commit):
    game=Path(game).resolve();root=Path(root).resolve()
    base={"family":"fish","source":"dolphin_reference.png","species":"dolphin","registered_asset":ID,
          "production_activation":False,"existing_runtime_preserved":True}
    def hold(reason,changed=None):
        return {**base,"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":reason,**({"changed_paths":changed} if changed else {})}
    def git(*a):return subprocess.check_output(["git","-C",str(root),*a],text=True,timeout=12,stderr=subprocess.DEVNULL).strip()
    def tree(rel):return git("rev-parse",commit+":"+(game/rel).relative_to(root).as_posix())
    def exact(rel,blob=None,allow_sparse=False):
        p=game/rel;actual=tree(rel)
        if not re.fullmatch(r"[0-9a-f]{40}",actual) or (blob is not None and actual!=blob):raise ValueError("committed identity changed: "+rel)
        if p.is_symlink():raise ValueError("symlink outside exact identity: "+rel)
        if p.is_file():
            if git("hash-object","--no-filters",str(p))!=actual:raise ValueError("working bytes changed: "+rel)
        elif not allow_sparse:raise ValueError("expected committed file missing: "+rel)
        return p
    try:
        if git("rev-parse","HEAD")!=commit:raise ValueError("exact registration checkout changed")
        # The migration marker is installed only after the first actual
        # registration. Missing registry/model/proof is an explicit hold,
        # not permission to regenerate or restore it without a revision.
        registry=exact(REGISTRY);d=json.loads(registry.read_bytes())
        row=d.get("models",{}).get(ID,{})
        expected={"asset":"zoo_dolphin_original","candidate_sha256":CANDIDATE,"registration_proof_sha256":PROOF_SHA,
                  "route":"knowledge_only","source_sha256":SOURCE,"status":"REGISTERED_EXACT"}
        if d.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or row!=expected:return hold("REGISTERED_MODEL_RECORD_CHANGED_OR_MISSING")
        model=exact(MODEL,MODEL_BLOB,allow_sparse=True)
        if model.is_file() and sha(model)!=CANDIDATE:return hold("REGISTERED_MODEL_SHA_CHANGED")
        proof=exact(PROOF,PROOF_BLOB);p=json.loads(proof.read_bytes())
        if sha(proof)!=PROOF_SHA or p.get("schema")!="sea-ledger-native-knowledge-registration-v1" or p.get("source_commit")!=PROOF_COMMIT or p.get("production_activation") is not False:
            return hold("REGISTERED_PROOF_IDENTITY_CHANGED")
        decision=p.get("decision",{});runtime=p.get("runtime_proof",{})
        if (decision.get("status")!="REGISTRATION_CANDIDATE_READY" or decision.get("id")!=ID or decision.get("route")!="knowledge_only"
            or decision.get("source_sha256")!=SOURCE or decision.get("candidate_sha256")!=CANDIDATE or decision.get("profile_id")!=PROFILE
            or runtime.get("schema")!="sea-ledger-registration-runtime-proof-v1" or runtime.get("candidate_sha256")!=CANDIDATE or runtime.get("id")!=ID
            or not all(runtime.get(k) is True for k in ("actual_godot_load","actual_consumer_route","discovered_gate","existing_fishing_preserved","unsupported_registration_refused"))):
            return hold("REGISTERED_PROOF_RUNTIME_ROUTE_CHANGED")
        changed=[]
        for rel,blob in RECIPE_SCOPE.items():
            try:exact(rel,blob)
            except (ValueError,OSError,subprocess.SubprocessError):changed.append(rel)
        if changed:return hold("SOURCE_OR_CREATOR_RECIPE_CHANGED; EXPLICIT_REVISION_REQUIRED",changed)
        policy=json.loads(exact("tools/vibe_native_registration_policy.json").read_bytes())
        profile=policy.get("calibrated_profiles",{}).get("dolphin",{})
        if (profile.get("profile_id")!=PROFILE or profile.get("status")!="CALIBRATED" or profile.get("benchmark_path")!=BENCHMARK or profile.get("benchmark_sha256")!=BENCHMARK_SHA
            or sha(exact(BENCHMARK))!=BENCHMARK_SHA):return hold("REGISTERED_CALIBRATION_CHANGED")
        return {**base,"status":"SKIP_REGISTERED_EXACT","reason":"EXACT_REGISTERED_MODEL_PROOF_AND_SOURCE_RECIPE_UNCHANGED",
                "candidate_sha256":CANDIDATE,"registration_proof_sha256":PROOF_SHA,"model_git_blob":MODEL_BLOB,"source_sha256":SOURCE}
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:return hold("REGISTERED_IDENTITY_HOLD: "+str(e)[:180])
