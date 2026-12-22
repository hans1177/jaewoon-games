#!/usr/bin/env python3
"""드롭박스 → mare-essentia 자동 자산 인입 (2026-11-28 오너 지시: 모든 그림+3D 모델, 자동 검사 통과 시 바로 등록·배치).

드롭박스 폴더 규칙:  /Vibe2Transfer/inbox/<종류>/<이름>.<확장자>
  그림:  CardArt · Icons · Portraits · Goods · Materials       (.png .jpg .jpeg)
  모델:  Animals · Terrain · Relics · Town · Castle · Naval · People · Monsters · Interior · Cargo   (.glb 만 — FBX 는 저장소 대용량(LFS) 규칙 때문에 GLB 로 바꿔서 올린다)
  이름:  소문자·숫자·밑줄·하이픈만 (예: eu_05.png, menu_harbor_02.jpg, zoo_tiger.glb)

자동 검사(하나라도 실패하면 등록 안 함, 이유를 보고서에 기록):
  - 확장자·이름 규칙, 크기(그림 4096px 이하, 128px 이상, 지시서 소형 UI 6종 개별 규격 / 모델 20MB 이하), 파일 머리(PNG·JPG·glTF·FBX)
  - 256색 금지(팔레트·감색) — asset_color_check.color_problem
  - 대륙 카드(eu_/ea_/me_/nw_/af_/sa_ 숫자)는 세로 7:10, 1049×1499 이상, RGB/RGBA 원본 바이트 유지. 기존 승인·시각검수와 다른 원본은 검수 대기.
  - 저장소에 같은 바이트가 이미 있으면 중복으로 건너뜀
통과하면 assets/inbox/<종류>/ + .license.json → 기존 register_asset.py 로 정식 폴더 이동.
모델은 별도 출처 증빙을 보존하고 기존 검수·등록 조건을 만족해야 한다.
처리 기록은 roblox-games/mare-essentia/assets/dropbox-imported.json (드롭박스 content_hash 기준, 같은 파일 재처리 안 함).
비밀값은 환경변수(DROPBOX_APP_KEY / DROPBOX_APP_SECRET / DROPBOX_REFRESH_TOKEN)로만 받고 출력하지 않는다.
사용: dropbox_inbox.py [--dry-run] [--local <폴더>] [--serial-preflight]   (--local: 로컬 시험, --serial-preflight: 비교·비상 복구)
"""
import base64, csv, datetime, hashlib, io, json, os, re, struct, subprocess, sys, urllib.error, urllib.parse, urllib.request
from collections import deque
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GAME = os.path.join(REPO, "roblox-games", "mare-essentia")
STATE = os.path.join(GAME, "assets", "dropbox-imported.json")
APPROVED = os.path.join(GAME, "assets", "APPROVED_IMAGES.json")
ROOT_FOLDER = "/Vibe2Transfer/inbox"
IMAGE_KINDS = {"CardArt", "Icons", "Portraits", "Goods", "Materials"}
MODEL_KINDS = {"Animals", "Terrain", "Relics", "Town", "Castle", "Naval", "People", "Monsters", "Interior", "Cargo"}
NAME = re.compile(r"^[a-z0-9][a-z0-9_\-]{1,60}\.(png|jpg|jpeg|glb)$")
CONTINENT = re.compile(r"^(eu|ea|me|nw|af|sa)_(0[1-9]|[1-4][0-9])\.png$")
MAX_MODEL = 20 * 1024 * 1024
MAX_IMAGE = 25 * 1024 * 1024
MAX_PROOF = 256 * 1024
PREFLIGHT_WORKERS = 4

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asset_color_check import color_problem  # noqa: E402


def log(*a):
    print(*a, flush=True)


# ---------- 드롭박스 ----------
class Dropbox:
    def __init__(self):
        key, secret, refresh = (os.environ.get(k, "") for k in ("DROPBOX_APP_KEY", "DROPBOX_APP_SECRET", "DROPBOX_REFRESH_TOKEN"))
        if not (key and secret and refresh):
            raise SystemExit("DROPBOX_AUTH_NOT_CONFIGURED")
        basic = base64.b64encode((key + ":" + secret).encode()).decode()
        body = urllib.parse.urlencode({"grant_type": "refresh_token", "refresh_token": refresh}).encode()
        tok = json.loads(self._req("https://api.dropboxapi.com/oauth2/token", {"Authorization": "Basic " + basic, "Content-Type": "application/x-www-form-urlencoded"}, body, 65536))
        self.token = tok.get("access_token") or ""
        if not self.token:
            raise SystemExit("DROPBOX_ACCESS_TOKEN_MISSING")

    @staticmethod
    def _req(url, headers, data, limit):
        req = urllib.request.Request(url, data=data, headers=headers, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                raw = r.read(limit + 1)
        except urllib.error.HTTPError as e:
            # Dropbox의 고정 오류 분류만 기록한다. 응답 원문·토큰·세션 ID는 노출하지 않는다.
            if e.code in (401, 403, 409):
                try:
                    payload = json.loads(e.read(65536))
                    error = payload.get("error") if isinstance(payload, dict) else None
                except (ValueError, OSError):
                    error = None
                if isinstance(error, dict):
                    tag = error.get(".tag")
                    if e.code == 409 and tag == "path":
                        path_error = error.get("reason", error.get("path"))
                        if isinstance(path_error, dict):
                            path_error = path_error.get("reason", path_error)
                        if isinstance(path_error, dict):
                            reason = path_error.get(".tag")
                            if reason == "conflict":
                                detail = path_error.get("conflict")
                                conflict = detail.get(".tag") if isinstance(detail, dict) else detail
                                if conflict in ("file", "folder", "file_ancestor"):
                                    raise RuntimeError("DROPBOX_HTTP_409_PATH_CONFLICT_" + conflict.upper()) from None
                            if reason in ("malformed_path", "not_found", "not_folder", "no_write_permission",
                                          "insufficient_space", "disallowed_name", "access_restricted",
                                          "operation_suppressed", "too_many_write_operations",
                                          "team_folder_insufficient_space", "member_folder_insufficient_space",
                                          "upload_traffic_limit_reached", "locked"):
                                raise RuntimeError("DROPBOX_HTTP_409_PATH_" + reason.upper()) from None
                    if e.code in (401, 403):
                        if tag == "missing_scope" and error.get("required_scope") == "files.content.write":
                            raise RuntimeError("DROPBOX_WRITE_SCOPE_REQUIRED") from None
                        if tag in ("expired_access_token", "invalid_access_token"):
                            raise RuntimeError("DROPBOX_ACCESS_TOKEN_REAUTH_REQUIRED") from None
            raise RuntimeError("DROPBOX_HTTP_" + str(e.code)) from None
        except urllib.error.URLError:
            raise RuntimeError("DROPBOX_NETWORK_ERROR") from None
        if len(raw) > limit:
            raise RuntimeError("DROPBOX_RESPONSE_LIMIT")
        return raw

    def rpc(self, endpoint, arg):
        return json.loads(self._req("https://api.dropboxapi.com/2/" + endpoint, {"Authorization": "Bearer " + self.token, "Content-Type": "application/json"}, json.dumps(arg).encode(), 8 * 1024 * 1024))

    def list(self):
        out = []
        try:
            res = self.rpc("files/list_folder", {"path": ROOT_FOLDER, "recursive": True, "limit": 2000})
        except RuntimeError as e:
            if str(e) == "DROPBOX_HTTP_409_PATH_NOT_FOUND":
                log("DROPBOX_INBOX_FOLDER_MISSING", ROOT_FOLDER)
                return []
            raise
        while True:
            out += [e for e in res.get("entries", []) if e.get(".tag") == "file"]
            if not res.get("has_more"):
                break
            res = self.rpc("files/list_folder/continue", {"cursor": res["cursor"]})
        return out

    def download(self, path, limit):
        return self._req("https://content.dropboxapi.com/2/files/download", {"Authorization": "Bearer " + self.token, "Dropbox-API-Arg": json.dumps({"path": path})}, None, limit)

    def upload(self, path, data):
        arg = {"path": path, "mode": "add", "autorename": False, "mute": True, "strict_conflict": True}
        row = json.loads(self._req("https://content.dropboxapi.com/2/files/upload", {
            "Authorization": "Bearer " + self.token, "Content-Type": "application/octet-stream",
            "Dropbox-API-Arg": json.dumps(arg, ensure_ascii=True)}, data, 65536))
        if (row.get("path_lower") != path.lower() or row.get("size") != len(data)
                or row.get("content_hash") != dropbox_hash(data)):
            raise RuntimeError("DROPBOX_UPLOAD_RECEIPT_MISMATCH")
        return row

    def move(self, src, dst):
        try:
            self.rpc("files/move_v2", {"from_path": src, "to_path": dst, "autorename": True})
            return True
        except RuntimeError:
            return False  # 쓰기 권한이 없으면 기록만으로 재처리 방지


class Local:
    """시험용: 로컬 폴더를 드롭박스처럼 읽는다(<폴더>/<종류>/<파일>)."""
    def __init__(self, base):
        self.base = base

    def list(self):
        out = []
        for kind in sorted(os.listdir(self.base)):
            d = os.path.join(self.base, kind)
            if os.path.isdir(d) and not kind.startswith("_"):
                for fn in sorted(os.listdir(d)):
                    p = os.path.join(d, fn)
                    if os.path.isfile(p):
                        h = hashlib.sha256(open(p, "rb").read()).hexdigest()
                        out.append({"path_display": f"{ROOT_FOLDER}/{kind}/{fn}", "content_hash": h, "size": os.path.getsize(p), "_local": p})
        return out

    def download(self, path, limit):
        kind, fn = path[len(ROOT_FOLDER) + 1:].split("/", 1)
        with open(os.path.join(self.base, kind, fn), "rb") as handle:
            data = handle.read(limit + 1)
        if len(data) > limit:
            raise RuntimeError("DROPBOX_RESPONSE_LIMIT")
        return data

    def move(self, src, dst):
        return False


# ---------- 검사 ----------
def check_image(kind, fn, raw, knowledge_card=False):
    from PIL import Image
    if fn.endswith(".png") and raw[:8] != b"\x89PNG\r\n\x1a\n":
        return None, "PNG 머리가 아님"
    if fn.endswith((".jpg", ".jpeg")) and raw[:3] != b"\xff\xd8\xff":
        return None, "JPG 머리가 아님"
    im = Image.open(io.BytesIO(raw))
    w, h = im.size
    # Enforce the existing upper bound before a full decode (two images may be checked at once).
    if max(w, h) > 4096:
        return None, f"크기 {w}×{h} (128~4096px)"
    # Color validation accepts a PIL file-like object; no shared scratch filenames.
    why = color_problem(io.BytesIO(raw))
    if why:
        return None, why
    # 백과사전 지시서: 정확한 네 파일의 PNG 원본과 투명 장식을 보존한다.
    encyclopedia_size = {
        "ency_bg_book": (1600, 1000),
        "ency_tab_sheet": (1024, 1024),
        "ency_map_world": (2048, 1024),
        "ency_scale_people": (512, 512),
    }.get(os.path.splitext(fn)[0]) if kind == "CardArt" else None
    if encyclopedia_size is not None:
        if (w, h) != encyclopedia_size:
            return None, f"백과사전 크기 {w}×{h} (지시서 {encyclopedia_size[0]}×{encyclopedia_size[1]})"
        if not fn.endswith(".png") or len(raw) < 33 or raw[24] != 8 or raw[25] not in (2, 6):
            return None, "백과사전은 8비트 RGB/RGBA PNG 원본만 허용"
        if fn in ("ency_tab_sheet.png", "ency_scale_people.png"):
            if im.mode != "RGBA" or im.getchannel("A").getextrema()[0] != 0 or im.getchannel("A").getextrema()[1] == 0:
                return None, "백과사전 문양·실루엣은 실제 투명 영역과 그림 필수"
        if fn == "ency_tab_sheet.png":
            alpha = im.getchannel("A")
            for index in range(16):
                x, y = (index % 4) * 256, (index // 4) * 256
                bounds = alpha.crop((x, y, x + 256, y + 256)).getbbox()
                if bounds is None or min(bounds[0], bounds[1], 256 - bounds[2], 256 - bounds[3]) < 21:
                    return None, f"백과사전 문양 {index}칸 누락 또는 8% 여백 위반"
        return (fn, raw), None
    # 메뉴/흥정 제작 지시서의 소형 UI 6종만 정확한 개별 규격으로 검사한다.
    # 일반 이미지 최소 크기와 256색 금지 조건은 완화하지 않는다.
    ui_size = {
        "ui_frame_tab_on.png": (256, 96),
        "ui_frame_tab_off.png": (256, 96),
        "ui_button_gold.png": (256, 96),
        "ui_button_green.png": (256, 96),
        "ui_button_grey.png": (256, 96),
        "ui_haggle_needle.png": (64, 256),
    }.get(fn) if kind == "CardArt" else None
    if ui_size is not None:
        if (w, h) != ui_size:
            return None, f"UI 크기 {w}×{h} (지시서 {ui_size[0]}×{ui_size[1]})"
        if len(raw) < 33 or raw[24:26] != b"\x08\x06" or im.mode != "RGBA" or im.getchannel("A").getextrema()[0] != 0:
            return None, "소형 UI는 8비트 RGBA PNG 및 투명 배경 필수"
    elif max(w, h) > 4096 or min(w, h) < 128:
        return None, f"크기 {w}×{h} (128~4096px)"
    if im.mode not in ("RGB", "RGBA"):
        im = im.convert("RGBA" if "A" in im.mode else "RGB")
    out_name, data = fn, raw
    if kind == "CardArt" and CONTINENT.match(fn):
        if w < 1049 or h < 1499 or abs(w * 10 - h * 7) > h * 0.05:
            return None, f"대륙 카드는 세로 7:10, 1049×1499 이상 (지금 {w}×{h})"
        if len(raw) < 33 or raw[24] != 8 or raw[25] not in (2, 6):
            return None, "대륙 카드는 8비트 RGB/RGBA PNG 원본만 허용"
    elif kind == "CardArt" and fn.endswith(".png") and not fn.startswith("ui_"):
        # 2026-12-16 오너 지시: 배경을 채운 백과 카드도 정본 RGBA PNG로 인입한다.
        # 이미 제출된 투명 원본은 기존 인입 규격 그대로 처리한다.
        card_size = w >= 1049 and h >= 1499 and abs(w * 10 - h * 7) <= h * 0.05
        if knowledge_card and im.mode == "RGBA":
            alpha = im.getchannel("A").getextrema()
            if card_size and len(raw) >= 33 and raw[24:26] == b"\x08\x06" and alpha == (255, 255):
                return (fn, raw), None
        if knowledge_card and im.mode == "RGBA" and im.getchannel("A").getextrema()[0] == 0:
            if not card_size:
                return None, f"백과 신규 투명 원화는 세로 7:10, 1049×1499 이상 (지금 {w}×{h})"
            if len(raw) < 33 or raw[24:26] != b"\x08\x06" or im.getchannel("A").getextrema()[1] != 255:
                return None, "백과 신규 투명 원화는 8비트 RGBA 및 실제 그림·투명 배경 필수"
            return (fn, raw), None
        # 기존 일반 불투명 카드의 JPG 등록 경로 유지.
        buf = io.BytesIO()
        im.convert("RGB").save(buf, "JPEG", quality=92, optimize=True)
        data, out_name = buf.getvalue(), fn[:-4] + ".jpg"
    return (out_name, data), None


MODEL_NOTES = {}  # 파일 이름 → 경고 요약(보고서 '이유' 칸에 붙인다)


def model_container_problem(fn, raw):
    if len(raw) > MAX_MODEL:
        return f"모델 {len(raw)//1048576}MB (20MB 이하)"
    if fn.endswith(".glb") and raw[:4] != b"glTF":
        return "glTF(GLB) 머리가 아님"
    if fn.endswith(".fbx") and not raw.startswith(b"Kaydara FBX Binary"):
        return "바이너리 FBX 가 아님"
    # GLB 컨테이너 검사는 선택적 고급 검사기와 독립적으로 항상 수행한다.
    if fn.endswith(".glb"):
        if len(raw) < 20 or int.from_bytes(raw[4:8], "little") != 2 or int.from_bytes(raw[8:12], "little") != len(raw):
            return "GLB_HEADER_LENGTH_OR_VERSION_INVALID"
        offset, json_seen, bin_seen = 12, False, False
        while offset < len(raw):
            if offset + 8 > len(raw):
                return "GLB_CHUNK_HEADER_INVALID"
            length = int.from_bytes(raw[offset:offset+4], "little")
            chunk_type = raw[offset+4:offset+8]
            end = offset + 8 + length
            if length % 4 or end > len(raw):
                return "GLB_CHUNK_LENGTH_INVALID"
            if not json_seen:
                if chunk_type != b"JSON":
                    return "GLB_JSON_CHUNK_REQUIRED"
                try:
                    doc = json.loads(raw[offset+8:end].decode("utf-8"))
                    if not isinstance(doc, dict) or not isinstance(doc.get("asset"), dict) or doc["asset"].get("version") != "2.0":
                        return "GLB_ASSET_VERSION_INVALID"
                except (ValueError, RecursionError):
                    return "GLB_JSON_INVALID"
                json_seen = True
            elif chunk_type == b"JSON" or (chunk_type == b"BIN\x00" and bin_seen):
                return "GLB_DUPLICATE_CORE_CHUNK"
            if chunk_type == b"BIN\x00":
                bin_seen = True
            offset = end
        if not json_seen:
            return "GLB_JSON_CHUNK_REQUIRED"
    return None


def check_model(fn, raw, kind=None, *, container_checked=False):
    # Independent calls still get the exact container gate. The writer receives the same bytes
    # after worker preflight, so it need not parse them a second time before deep inspection.
    if not container_checked:
        reason = model_container_problem(fn, raw)
        if reason:
            return None, reason
    # (바이브 엔진 v8) GLB 입고 검사: 확실한 문제(읽을 수 없음·뼈에 안 묶인 점)만 거부,
    # 나머지(색 수 적은 텍스처·폴리곤 예산·원점·뒤집힌 면·뼈 이름·애니 예고 등)는 경고로 보고서에 남긴다. numpy 가 없으면 건너뜀.
    if fn.endswith(".glb"):
        try:
            import tempfile
            import glb_tool
            if glb_tool.np is not None:
                with tempfile.NamedTemporaryFile(suffix=".glb", delete=False) as t:
                    t.write(raw)
                try:
                    rep = glb_tool.inspect(t.name, kind)
                finally:
                    os.remove(t.name)
                if rep["fail"]:
                    return None, "GLB 검사: " + "; ".join(rep["fail"])[:180]
                if rep["warn"]:
                    MODEL_NOTES[fn] = f"경고 {len(rep['warn'])}: " + "; ".join(rep["warn"][:3])[:160]
        except ValueError as e:
            return None, f"GLB 읽기 실패: {e}"
        except Exception as e:  # 검사기 자체 오류로 오너 업로드를 막지 않는다
            MODEL_NOTES[fn] = f"GLB 검사 건너뜀({type(e).__name__})"
    return (fn, raw), None


def repo_hashes():
    """저장소에 이미 있는 파일의 git blob 해시(내용을 내려받지 않고 색인에서 읽는다)."""
    known = {}
    out = subprocess.run(["git", "-C", REPO, "ls-files", "-s", "--", "roblox-games/mare-essentia/assets"], capture_output=True, text=True).stdout
    for line in out.splitlines():
        meta, path = line.split("\t", 1)
        if "/inbox-hold/" in path or not path.lower().endswith((".png", ".jpg", ".jpeg", ".glb")):
            continue
        known[meta.split()[1]] = path
    return known


def blob_sha(data):
    digest = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0")
    digest.update(data)
    return digest.hexdigest()


# ---------- 모델 출처 증빙 ----------
def owner_public_animal_review_hashes(*, historical=False):
    """오너의 공개 반입 승인은 정확한 원본 해시만 허용한다. 등록 승인이 아니다."""
    try:
        with open(os.path.join(GAME, "docs", "ASSET_MANAGEMENT.md"), encoding="utf-8") as handle:
            doc = handle.read()
        if historical:
            section = doc.split("<!-- MARE_OWNER_ANIMAL_PARENT_HISTORY_BEGIN -->")[1].split(
                "<!-- MARE_OWNER_ANIMAL_PARENT_HISTORY_END -->")[0]
            rows = re.findall(r"(?m)^- `(Animals/[a-z0-9_-]+)` `([0-9a-f]{64})` `([0-9a-f]{40})`$", section)
            result = {(key, digest): revision for key, digest, revision in rows}
            return result if len(rows) == len(result) else {}
        section = doc.split("<!-- MARE_OWNER_PUBLIC_ANIMAL_REVIEW_BEGIN -->")[1].split(
            "<!-- MARE_OWNER_PUBLIC_ANIMAL_REVIEW_END -->")[0]
        rows = re.findall(r"(?m)^- `(Animals/[a-z0-9_-]+)` `([0-9a-f]{64})`$", section)
        result = dict(rows) if len(rows) == len(dict(rows)) else {}
    except (OSError, IndexError, ValueError):
        return {}
    # 오너 지시 2026-12-21 "모두 자동화해 사람없이": 바이브 동물 생성기가 자동 검수 PASS 로 남긴
    # 정확 해시만 같은 공개 검수 승인으로 본다. 야생 카드 키(zoo_/am_/pac_)의 신규 원본만, 문서 승인보다 뒤.
    for folder in ("animals", "inbox/Animals", "inbox-hold/Animals"):
        try:
            with open(os.path.join(GAME, "assets", folder, "vibe-animal-manifest.json"), encoding="utf-8") as handle:
                manifest = json.load(handle)
        except (OSError, ValueError):
            continue
        if not isinstance(manifest, dict) or manifest.get("generator") != "tools/vibe_animal.py" or not isinstance(manifest.get("files"), list):
            continue
        for row in manifest["files"]:
            if not isinstance(row, dict):
                continue
            name, digest = row.get("file"), row.get("sha256")
            if (not isinstance(name, str) or not re.fullmatch(r"(?:zoo|am|pac)_[a-z0-9_]+\.glb", name)
                    or not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest)
                    or row.get("qa") != "PASS" or row.get("source") != "vibe-animal-generator"
                    or row.get("ownerDirective") != "2026-12-21-vibe-animal-generator"
                    or type(row.get("triangles")) is not int or not 1000 <= row["triangles"] <= 3000
                    or type(row.get("bones")) is not int or not 1 <= row["bones"] <= 50):
                continue
            result.setdefault("Animals/" + name[:-4], digest)
    return result


def legacy_private_goat_blob_matches(kind, fn, data, proof, digest):
    """The original private goat receipt labels the parent blob as sourceGitBlobSha1."""
    if (kind != "Animals" or fn != "goat_v2.glb" or proof.get("license") != "CC0-1.0"
            or proof.get("targetAssetKey") != "Animals/goat_v2"
            or proof.get("intakeMode") != "PRIVATE_ARCHIVE_ONLY" or proof.get("derived") is not True
            or proof.get("registrationStatus") != "HOLD_SOURCE_REVIEW"
            or proof.get("archiveApproved") is not True or proof.get("registrationApproved") is not False
            or owner_public_animal_review_hashes().get("Animals/goat_v2") != digest
            or proof.get("derivedGitBlobSha1") != blob_sha(data)):
        return False
    parents = proof.get("originalFiles")
    path = "roblox-games/mare-essentia/assets/inbox-hold/Animals/gobkit-free-goat.glb"
    if not isinstance(parents, list) or len(parents) != 1 or not isinstance(parents[0], dict):
        return False
    parent = parents[0]
    if (parent.get("path") != path or parent.get("repository") != "hans1177/jaewoon-games"
            or parent.get("commit") != "71f81a2b010db10378c19f008b5be42db4af1889"
            or parent.get("license") != "CC0-1.0"
            or parent.get("gitBlobSha1") != proof.get("sourceGitBlobSha1")
            or parent.get("sha256") != proof.get("sourceDerivedSha256")):
        return False
    try:
        prior = subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + path],
                                        stderr=subprocess.DEVNULL, timeout=20)
        sidecar = json.loads(subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + path + ".license.json"],
                                                     stderr=subprocess.DEVNULL, timeout=20))
        return (len(prior) <= MAX_MODEL and blob_sha(prior) == parent.get("gitBlobSha1")
                and hashlib.sha256(prior).hexdigest() == parent.get("sha256")
                and sidecar.get("downloadedBlobSha") == parent.get("gitBlobSha1")
                and sidecar.get("sourceSha256") == parent.get("sha256")
                and sidecar.get("license") == "CC0-1.0" and sidecar.get("commercialUseAllowed") is True
                and sidecar.get("source") == proof.get("source"))
    except (OSError, subprocess.SubprocessError, ValueError, TypeError, AttributeError):
        return False


def check_model_proof(kind, fn, data, raw, *, transfer_only=False, private_processing=False):
    """원본 증빙을 보존하고 기존 검수 기록과 실제 해시를 대조한다."""
    try:
        if not raw or len(raw) > MAX_PROOF:
            raise ValueError("MODEL_PROOF_REQUIRED")
        proof = json.loads(raw)
        digest = hashlib.sha256(data).hexdigest()
        if (not isinstance(proof, dict) or not proof.get("author") or not proof.get("source")
                or (proof.get("sourceSha256") or proof.get("sha256")) != digest
                or any(proof.get(k) is not None and proof[k] != digest for k in ("sha256", "sourceSha256"))
                or proof.get("bytes", proof.get("sourceSizeBytes")) != len(data)
                or (proof.get("sourceGitBlobSha1") is not None and proof["sourceGitBlobSha1"] != blob_sha(data)
                    and not legacy_private_goat_blob_matches(kind, fn, data, proof, digest))):
            raise ValueError("MODEL_PROOF_HASH_OR_SIZE")
        if len(data) < 20 or data[:8] != b"glTF\x02\x00\x00\x00" or int.from_bytes(data[8:12], "little") != len(data):
            raise ValueError("MODEL_PROOF_GLB_HEADER")
        with open(os.path.join(REPO, "company-learning", "platform-release-roadmap.json"), encoding="utf-8") as handle:
            safety = json.load(handle)["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
        blocked = {h for row in safety["blockedAssets"] for h in row.get("sha256", [])}
        blocked_paths = {p for row in safety["blockedAssets"] for p in row.get("sourcePaths", [])}
        blocked_ids = {str(v) for row in safety["blockedAssets"] for v in row.get("assetIds", [])}
        if digest in blocked:
            raise ValueError("MODEL_PROOF_BLOCKED")
        # [동물 비공개 강화] 기존 Windows 가공만 보관 원본을 읽을 수 있다.
        # 정식 인입/공개 전송/등록 호출에서는 이 분기가 절대 실행되지 않는다.
        if (private_processing and transfer_only and kind == "Animals"
                and proof.get("source") == "owner-directed-original-production"
                and proof.get("registrationStatus") == "HOLD_VISUAL_FIT_QA"
                and proof.get("registrationApproved") is False):
            with open(os.path.join(REPO, "company-learning", "platform-release-roadmap.json"), encoding="utf-8") as handle:
                rule = json.load(handle)["ownerCanonicalRules"]["rule5"]["ownerMareOriginalProductionException"]
            if (rule.get("enabled") is not True or rule.get("scope", {}).get("gameId") != "mare-essentia"
                    or rule.get("scope", {}).get("platform") != "ROBLOX"
                    or rule.get("scope", {}).get("assetFamilies") != "ALL_GAME_PRODUCTION_ASSET_FAMILIES"
                    or not re.fullmatch(r"[a-z0-9][a-z0-9_-]{1,60}\.glb", fn)
                    or proof.get("targetAssetKey") != kind + "/" + fn[:-4]
                    or proof.get("license") != "PROJECT_ORIGINAL_ART"
                    or proof.get("ownerDirective") != "2026-12-14"
                    or proof.get("projectOriginal") is not True or proof.get("derived") is not False
                    or proof.get("archiveApproved") is not True or proof.get("externalInputs") != []
                    or proof.get("intakeMode") not in (None, "PRIVATE_ARCHIVE_ONLY")
                    or proof.get("commercialUseAllowed") is False or proof.get("redistributionAllowed") is False
                    or not proof.get("tool") or not proof.get("date")
                    or proof.get("sourceSha256") != digest or proof.get("sourceGitBlobSha1") != blob_sha(data)
                    or proof.get("bytes") != len(data) or not 28 <= len(data) <= 5_000_000
                    or any("roblox-games/mare-essentia/assets/" + folder + "/" + fn in blocked_paths
                           for folder in ("animals", "inbox/Animals", "inbox-hold/Animals"))
                    or model_container_problem(fn, data)):
                raise ValueError("MODEL_PRIVATE_ANIMAL_SOURCE_INVALID")
            model = json.loads(data[20:20 + int.from_bytes(data[12:16], "little")])
            if (len(model.get("buffers", [])) != 1
                    or any("uri" in item for field in ("buffers", "images") for item in model.get(field, []))
                    or not model.get("meshes") or not model.get("skins") or not model.get("animations")):
                raise ValueError("MODEL_PRIVATE_ANIMAL_GEOMETRY_INVALID")
            # 미완성 모션/재질은 가공 대상이다. 출처·권리·시각 승인값은 변경하지 않는다.
            return proof, None
        # 오너가 정확한 현재 원본을 공개 검수로 전환하도록 명시 승인했다.
        # 외부 입력·권리 제한·다른 바이트는 절대 비공개 상태를 해제하지 않는다.
        key = kind + "/" + fn[:-4]
        released = (kind == "Animals" and owner_public_animal_review_hashes().get(key) == digest
                    and proof.get("targetAssetKey") == key and proof.get("source") == "owner-directed-original-production"
                    and proof.get("license") == "PROJECT_ORIGINAL_ART" and proof.get("projectOriginal") is True
                    and proof.get("externalInputs") == [] and proof.get("commercialUseAllowed") is not False
                    and proof.get("redistributionAllowed") is not False
                    and proof.get("registrationStatus") in ("HOLD_VISUAL_FIT_QA", "APPROVED_SOURCE_VISUAL_FIT"))
        if released:
            # 원래 보관 증빙과 동일한 해시를 유지한다. 공개 승인 이력만 정규화한다.
            if proof.get("intakeMode") == "PRIVATE_ARCHIVE_ONLY":
                proof["priorIntakeMode"] = "PRIVATE_ARCHIVE_ONLY"
            proof.update(intakeMode="OWNER_AUTHORIZED_PUBLIC_REVIEW", publicReviewOwnerDirective="2026-12-20",
                         commercialUseAllowed=True, redistributionAllowed=True)
        elif proof.get("intakeMode") in ("PRIVATE_ARCHIVE_ONLY", "OWNER_AUTHORIZED_PUBLIC_REVIEW"):
            return proof, "MODEL_PRIVATE_ARCHIVE_ONLY"
        # 오너 직접 등록 승인 몬스터: 승인된 실제 원본 6종만 기존 입고를 허용한다.
        if proof.get("source") == "owner-directed-original-monster":
            allowed = {
                "boss_g27.glb": "639cda4c335e14d6fc73e6b666f3678edd626fc1227c26ec21cb0c4ae591801a",
                "boss_g32.glb": "1c5f852ba6126b6bec99e417a1175c0f38740a4c5bf8cd7c2cca1efb2e540cf6",
                "giant_chief.glb": "ccd0d126a2d320ea45533893adb6e3018195a4bb94021f0215c07db5d0fdbafd",
                "jungle_beast.glb": "1d579d309e916ed75ea502d6ec823057618a00c3bf723fd02efa7fa0fd53524a",
                "ruin_guardian.glb": "2179078b4e3e22da78872ab58e1ffc192ec3a1ba1a93c80a156bfb001b17daf2",
                "siren.glb": "817dd8b709c6fafb51ca64c2e28af3b9c443170788d67513bf38730975f04b04"
            }
            if (kind != "Monsters" or allowed.get(fn) != digest
                    or proof.get("license") != "PROJECT_ORIGINAL_ART"
                    or proof.get("ownerDirective") != "2026-12-11-monster-registration"
                    or proof.get("registrationStatus") != "OWNER_APPROVED_REGISTRATION"
                    or proof.get("registrationApproved") is not True
                    or proof.get("commercialUseAllowed") is not True
                    or proof.get("projectOriginal") is not True or proof.get("derived") is not False
                    or proof.get("sourceSha256") != digest or proof.get("sourceGitBlobSha1") != blob_sha(data)
                    or proof.get("bytes") != len(data)):
                raise ValueError("MODEL_OWNER_MONSTER_PROOF_INVALID")
            return proof, None
        # 중앙 619 예외: 기존 가축 부족 슬롯의 실제 프로젝트 원본.
        if proof.get("source") == "owner-directed-original-production":
            with open(os.path.join(REPO, "company-learning", "platform-release-roadmap.json"), encoding="utf-8") as handle:
                rule = json.load(handle)["ownerCanonicalRules"]["rule5"]["ownerMareOriginalProductionException"]
            key = kind + "/" + fn[:-4]
            if (rule.get("enabled") is not True or rule.get("scope", {}).get("gameId") != "mare-essentia"
                    or rule.get("scope", {}).get("platform") != "ROBLOX"
                    or kind != "Animals" or (fn not in {"goat.glb", "camel.glb", "turkey.glb"} and not released)
                    or proof.get("license") != "PROJECT_ORIGINAL_ART" or proof.get("targetAssetKey") != key
                    or proof.get("ownerDirective") != "2026-12-14" or proof.get("projectOriginal") is not True
                    or (proof.get("derived") is not False and not (proof.get("derived") is True and released))
                    or proof.get("commercialUseAllowed") is not True
                    or proof.get("redistributionAllowed") is not True or proof.get("externalInputs") != []
                    or not proof.get("tool") or not proof.get("date") or proof.get("sourceSha256") != digest
                    or proof.get("sourceGitBlobSha1") != blob_sha(data) or proof.get("bytes") != len(data)
                    or not 28 <= len(data) <= 5_000_000
                    or any("roblox-games/mare-essentia/assets/" + folder + "/" + fn in blocked_paths
                           for folder in ("animals", "inbox/Animals", "inbox-hold/Animals"))):
                raise ValueError("MODEL_PROJECT_ORIGINAL_PROOF_INVALID")
            if proof.get("derived") is True:
                # 기존 내부 원본을 실제 본판에서 확인한 경우만 파생 계보를 인정한다.
                parents = proof.get("originalFiles")
                # Older authoring receipts pin the same provenance under file/sourceSha256,
                # or a single derivedFrom/derivedFromSha256 pair. Never infer a missing hash.
                if parents is None and "originalFiles" not in proof:
                    ref = proof.get("derivedFrom")
                    if isinstance(ref, str) and re.fullmatch(r"Animals/[a-z0-9_-]+", ref):
                        parents = [{"path": ref.removeprefix("Animals/") + ".glb",
                                    "sha256": proof.get("derivedFromSha256")}]
                if not isinstance(parents, list) or not parents or len(parents) > 16:
                    return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                # Some original receipts list the parent names separately from their
                # contemporaneous exact-hash inputs. Require both lists to agree.
                if all(isinstance(name, str) for name in parents):
                    inputs = proof.get("projectInternalInputs")
                    if (not isinstance(inputs, list) or len(inputs) != len(parents)
                            or len(set(parents)) != len(parents)
                            or not all(isinstance(entry, dict) and isinstance(entry.get("file"), str)
                                       and isinstance(entry.get("sha256"), str) for entry in inputs)
                            or {entry["file"] for entry in inputs} != set(parents)):
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                    parents = inputs
                allowed_parents = owner_public_animal_review_hashes()
                historical_parents = owner_public_animal_review_hashes(historical=True)
                hold_prefix = "roblox-games/mare-essentia/assets/inbox-hold/Animals/"
                for parent in parents:
                    if not isinstance(parent, dict):
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                    parent_path = parent.get("path", parent.get("file"))
                    parent_hash = parent.get("sha256", parent.get("sourceSha256"))
                    if not isinstance(parent_path, str):
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                    parent_name = parent_path.removeprefix(hold_prefix)
                    if (not re.fullmatch(r"[a-z0-9_-]+\.glb", parent_name)
                            or not isinstance(parent_hash, str) or not re.fullmatch(r"[a-f0-9]{64}", parent_hash)
                            or any(parent[k] != parent_path for k in ("file", "path") if k in parent)
                            or any(parent[k] != parent_hash for k in ("sha256", "sourceSha256") if k in parent)
                            or ("license" in parent and parent["license"] != "PROJECT_ORIGINAL_ART")
                            or parent_hash == digest or parent_hash in blocked
                            or any("roblox-games/mare-essentia/assets/" + folder + "/" + parent_name in blocked_paths
                                   for folder in ("inbox-hold/Animals", "inbox/Animals", "animals"))):
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                    parent_key = "Animals/" + parent_name[:-4]
                    revision = historical_parents.get((parent_key, parent_hash))
                    if allowed_parents.get(parent_key) != parent_hash and not revision:
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
                    # 과거 버전은 오너가 명시한 고정 Git 이력으로만 확인한다.
                    # 새 파일의 자체 선언이나 Dropbox 백업에 의존하지 않는다.
                    matched = False
                    references = [("HEAD", "roblox-games/mare-essentia/assets/" + directory + "/" + parent_name)
                                  for directory in ("inbox-hold/Animals", "inbox/Animals", "animals")]
                    if revision:
                        references.append((revision, hold_prefix + parent_name))
                    for ref, base in references:
                        try:
                            if ref != "HEAD" and subprocess.run(
                                    ["git", "-C", REPO, "cat-file", "-e", ref + "^{commit}"],
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20).returncode:
                                subprocess.run(["git", "-C", REPO, "fetch", "--no-tags", "--depth=1", "origin", ref],
                                               timeout=90, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                            prior = subprocess.check_output(["git", "-C", REPO, "show", ref + ":" + base], timeout=20, stderr=subprocess.DEVNULL)
                            prior_proof = json.loads(subprocess.check_output(["git", "-C", REPO, "show", ref + ":" + base + ".license.json"], timeout=20, stderr=subprocess.DEVNULL))
                            if (len(prior) <= 5_000_000 and hashlib.sha256(prior).hexdigest() == parent_hash
                                    and prior_proof.get("sourceSha256") == parent_hash
                                    and prior_proof.get("sourceGitBlobSha1") == blob_sha(prior)
                                    and (not parent.get("gitBlobSha1") or parent["gitBlobSha1"] == blob_sha(prior))
                                    and prior_proof.get("projectOriginal") is True and prior_proof.get("license") == "PROJECT_ORIGINAL_ART"
                                    and prior_proof.get("externalInputs") == []):
                                matched = True
                                break
                        except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
                            pass
                    if not matched:
                        return proof, "MODEL_PROJECT_ORIGINAL_PARENT_REVIEW_REQUIRED"
            if model_container_problem(fn, data):
                raise ValueError("MODEL_PROJECT_ORIGINAL_GLB_INVALID")
            size, tag = struct.unpack_from("<II", data, 12)
            end = 20 + size
            if size % 4 or tag != 0x4e4f534a or end + 8 > len(data):
                raise ValueError("MODEL_PROJECT_ORIGINAL_GLB_INVALID")
            binary_size, binary_tag = struct.unpack_from("<II", data, end)
            if binary_tag != 0x004e4942 or end + 8 + binary_size != len(data):
                raise ValueError("MODEL_PROJECT_ORIGINAL_GLB_INVALID")
            model = json.loads(data[20:end])
            triangles = 0
            textured = 0
            legacy_farm = fn in {"goat.glb", "camel.glb", "turkey.glb"}
            for mesh in model["meshes"]:
                for primitive in mesh["primitives"]:
                    count = model["accessors"][primitive["indices"]]["count"]
                    material = model["materials"][primitive["material"]]
                    if (primitive.get("mode", 4) != 4 or type(count) is not int or count <= 0 or count % 3
                            or not all(k in primitive["attributes"] for k in ("JOINTS_0", "WEIGHTS_0", "TEXCOORD_0"))
                            ):
                        raise ValueError("MODEL_PROJECT_ORIGINAL_GEOMETRY_INVALID")
                    pbr = material.get("pbrMetallicRoughness", {})
                    mapped = all(k in pbr for k in ("baseColorTexture", "metallicRoughnessTexture")) and "normalTexture" in material
                    if legacy_farm and not mapped:
                        raise ValueError("MODEL_PROJECT_ORIGINAL_GEOMETRY_INVALID")
                    if mapped:
                        textured += count // 3
                    triangles += count // 3
            joints = len(model["skins"][0]["joints"])
            clips = {clip["name"] for clip in model["animations"]}
            required = {"Idle", "Walk", "Alert", "Idle_Look", "Flee_Start", "Threat", "Attack", "Hit", "Death"}
            required |= {"Peck", "Run"} if fn == "turkey.glb" else {"Graze", "Gallop"}
            declared_clips = proof.get("animations", [])
            declared_clips = {a.get("name") if isinstance(a, dict) else a for a in declared_clips}
            if (not 1000 <= triangles <= 3000 or triangles != proof.get("triangles")
                    or not (22 if fn == "turkey.glb" else 30 if legacy_farm else 1) <= joints <= 50
                    or joints != proof.get("rigBones", proof.get("jointCount"))
                    or (legacy_farm and not required <= clips)
                    or (not legacy_farm and (not clips or clips != declared_clips or textured <= 0))
                    or not model.get("images")
                    or any("uri" in x for field in ("buffers", "images") for x in model.get(field, []))):
                raise ValueError("MODEL_PROJECT_ORIGINAL_GEOMETRY_INVALID")
            # 기존 대상 일치 검수: 북유럽 zoo_elk는 무스(Alces alces)이며,
            # 북미 와피티 원본의 이전 시각 승인도 이 슬롯의 등록 근거가 될 수 없다.
            if not transfer_only and key == "Animals/zoo_elk" and any(
                    re.search(r"cervus\s+canadensis|wapiti", str(proof.get(field, "")), re.I)
                    for field in ("scientificIdentity", "taxon")):
                return proof, "MODEL_TRUSTED_REVIEW_REQUIRED"
            if transfer_only:
                return proof, None
            # 기존 본판 검수 증빙이 갱신되면 드롭박스 원본을 재전송하지 않는다.
            # 검수 항목만 달라질 수 있으며 출처·권리·대상 키·원본 해시는 모두 같은 쌍이어야 한다.
            review_fields = {"registrationStatus", "registrationApproved", "reviewedSha256",
                             "visualQualityApproved", "historicalFitVerified", "sourceVisualContentReview"}
            provenance = {k: v for k, v in proof.items() if k not in review_fields}
            reviewed_pairs = {}
            for folder in ("inbox/Animals", "inbox-hold/Animals", "animals"):
                rel = "roblox-games/mare-essentia/assets/" + folder + "/" + fn
                try:
                    staged = subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + rel], stderr=subprocess.DEVNULL, timeout=20)
                    receipt = subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + rel + ".license.json"], stderr=subprocess.DEVNULL, timeout=20)
                    if staged != data or len(receipt) > MAX_PROOF:
                        continue
                    reviewed = json.loads(receipt)
                    if (not isinstance(reviewed, dict)
                            or {k: v for k, v in reviewed.items() if k not in review_fields} != provenance):
                        continue
                    review = reviewed.get("sourceVisualContentReview", {})
                    frames = review.get("frameSha256", [])
                    if (reviewed.get("registrationStatus") != "APPROVED_SOURCE_VISUAL_FIT"
                            or reviewed.get("reviewedSha256") != digest or reviewed.get("visualQualityApproved") is not True
                            or reviewed.get("historicalFitVerified") is not True
                            or review.get("reviewScope") != "SOURCE_REGISTRATION_ONLY"
                            or review.get("method") != "VIBE_AGENT_VISUAL_REVIEW"
                            or review.get("targetAssetKey") != key or review.get("sourceSha256") != digest
                            or review.get("registrationApproved") is not True or review.get("uncertain") is not False
                            or any(review.get(k) is not True for k in ("subjectMatch", "contentSafe", "silhouetteClear", "visualQuality", "historicalFit"))
                            or not isinstance(frames, list) or len(frames) != 3 or len(set(frames)) != 3
                            or not all(re.fullmatch(r"[0-9a-f]{64}", h) for h in frames)):
                        continue
                    reviewed_pairs[json.dumps(reviewed, sort_keys=True, ensure_ascii=False)] = reviewed
                except (subprocess.SubprocessError, OSError, ValueError, TypeError, AttributeError):
                    continue
            if len(reviewed_pairs) == 1:
                stored = next(iter(reviewed_pairs.values()))
                if not released:
                    return stored, None
                # 신규 공개전환본은 장부의 실제 관찰 전까지 sidecar 승인 선언만으로 통과시키지 않는다.
                # 이미 등록·사용권까지 확정된 동일 바이트는 기존 정본을 보존한다.
                try:
                    existing_registry = json.loads(subprocess.check_output(
                        ["git", "-C", REPO, "show", "HEAD:roblox-games/mare-essentia/assets-registered.json"],
                        timeout=20, stderr=subprocess.DEVNULL))["assets"].get(key, {})
                    if (existing_registry.get("assetId") and existing_registry.get("assetType") == "Model"
                            and existing_registry.get("usePermissionGranted") is True
                            and existing_registry.get("sourceSha256") == digest
                            and existing_registry.get("license") == "PROJECT_ORIGINAL_ART"):
                        return stored, None
                except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError):
                    pass
            # 같은 정본 해시와 본판 실제 로컬 시각검수 결과만 신규 승격한다.
            if released and proof.get("registrationStatus") in ("HOLD_VISUAL_FIT_QA", "APPROVED_SOURCE_VISUAL_FIT"):
                try:
                    path = "roblox-games/mare-essentia/assets/inbox-hold/Animals/" + fn
                    original = subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + path], timeout=20, stderr=subprocess.DEVNULL)
                    receipt = subprocess.check_output(["git", "-C", REPO, "show", "HEAD:" + path + ".license.json"], timeout=20, stderr=subprocess.DEVNULL)
                    ledger = json.loads(subprocess.check_output(["git", "-C", REPO, "show", "HEAD:roblox-games/mare-essentia/assets-wanted.json"], timeout=20, stderr=subprocess.DEVNULL))
                    rows = [r for r in ledger.get("animalSourcePractice", {}).get("candidates", [])
                            if r.get("projectOriginal") is True and r.get("sourceProvenanceVerified") is True and r.get("source") == path
                            and r.get("targets") == [key] and r.get("sourceSha256") == digest
                            and r.get("sourceProofSha256") == hashlib.sha256(receipt).hexdigest()]
                    held_proof = json.loads(receipt)
                    if (original != data or {k: v for k, v in held_proof.items() if k not in review_fields} != provenance
                            or len(rows) != 1):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    row = rows[0]
                    review = row.get("sourceVisualContentReview", {})
                    obs = row.get("sourceVisualObservation", {})
                    frames = review.get("frameSha256", [])
                    if (review.get("reviewScope") != "SOURCE_REGISTRATION_ONLY"
                            or review.get("method") != "VIBE_AGENT_VISUAL_REVIEW" or review.get("reviewer") != "vibe"
                            or not str(review.get("provider", "")).startswith("local:")
                            or review.get("registrationApproved") is not True or review.get("nativeRuntimeVerified") is not False
                            or review.get("targetAssetKey") != key or review.get("sourceSha256") != digest
                            or review.get("sourceProofSha256") != row["sourceProofSha256"]
                            or obs.get("state") != "SOURCE_VISUAL_OBSERVED_ONLY" or obs.get("sourceMemberSha256") != digest
                            or obs.get("targetAssetKey") != key
                            or review.get("uncertain") is not False or obs.get("uncertain") is not False
                            or any(review.get(k) is not True or obs.get(k) is not True for k in ("subjectMatch", "contentSafe", "silhouetteClear", "visualQuality", "historicalFit"))
                            or any(review.get(k) != obs.get(k) for k in ("sourceRevision", "frameSha256", "responseSha256", "sourceProofSha256"))
                            or not re.fullmatch(r"[a-f0-9]{40}", review.get("sourceRevision", ""))
                            or not re.fullmatch(r"[a-f0-9]{64}", review.get("responseSha256", ""))
                            or not isinstance(frames, list) or len(frames) != 3 or len(set(frames)) != 3
                            or not all(re.fullmatch(r"[a-f0-9]{64}", h) for h in frames)):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    if proof.get("registrationStatus") == "APPROVED_SOURCE_VISUAL_FIT" and proof.get("sourceVisualContentReview") != review:
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    return dict(proof, registrationStatus="APPROVED_SOURCE_VISUAL_FIT", registrationApproved=True,
                                reviewedSha256=digest, visualQualityApproved=True, historicalFitVerified=True,
                                sourceVisualContentReview=review), None
                except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError):
                    pass
            return proof, "MODEL_TRUSTED_REVIEW_REQUIRED"
        if proof.get("license") == "PROJECT_ORIGINAL_ART":
            if (kind != "People" or not re.fullmatch(r"(?:outfit_|hair_|acc_)[a-z0-9_]+\.glb", fn)
                    or proof.get("source") != "owner-directed-original-resident-appearance"
                    or proof.get("ownerDirective") != "2026-11-30" or proof.get("projectOriginal") is not True):
                raise ValueError("MODEL_ORIGINAL_EXCEPTION_REQUIRED")
            # 수염 원본은 실제 내장 텍스처와 삼각면을 확인한다. 승인 값을 만들거나 덮어쓰지 않는다.
            if re.fullmatch(r"hair_(?:mustache|goatee|beard_(?:long|curly|split|coiled))\.glb", fn):
                if proof.get("sourceSha256") != digest or proof.get("sourceGitBlobSha1") != blob_sha(data):
                    raise ValueError("MODEL_BEARD_SOURCE_HASH")
                if len(data) < 28 or struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data)):
                    raise ValueError("MODEL_BEARD_GLB_HEADER")
                size, tag = struct.unpack_from("<II", data, 12)
                end = 20 + size
                if tag != 0x4e4f534a or end + 8 > len(data):
                    raise ValueError("MODEL_BEARD_GLB_JSON")
                gltf = json.loads(data[20:end])
                bin_size, bin_tag = struct.unpack_from("<II", data, end)
                if bin_tag != 0x004e4942 or end + 8 + bin_size != len(data):
                    raise ValueError("MODEL_BEARD_GLB_BINARY")
                from PIL import Image
                triangles = 0
                maps = {key: set() for key in ("pbrColorMap", "pbrNormalMap", "pbrRoughnessMetallicMap")}
                for mesh in gltf.get("meshes", []):
                    for primitive in mesh["primitives"]:
                        count = gltf["accessors"][primitive["indices"]]["count"]
                        if primitive.get("mode", 4) != 4 or count <= 0 or count % 3 or "TEXCOORD_0" not in primitive["attributes"]:
                            raise ValueError("MODEL_BEARD_GEOMETRY")
                        triangles += count // 3
                        material = gltf["materials"][primitive["material"]]
                        pbr = material["pbrMetallicRoughness"]
                        for key, tex in (("pbrColorMap", pbr["baseColorTexture"]), ("pbrNormalMap", material["normalTexture"]), ("pbrRoughnessMetallicMap", pbr["metallicRoughnessTexture"])):
                            img = gltf["images"][gltf["textures"][tex["index"]]["source"]]
                            view = gltf["bufferViews"][img["bufferView"]]
                            start, length = view.get("byteOffset", 0), view["byteLength"]
                            if "uri" in img or view.get("buffer", 0) != 0 or start < 0 or length <= 0 or start + length > bin_size:
                                raise ValueError("MODEL_BEARD_TEXTURE_RANGE")
                            texture = data[end + 8 + start:end + 8 + start + length]
                            with Image.open(io.BytesIO(texture)) as im:
                                im.verify()
                            maps[key].add(hashlib.sha256(texture).hexdigest())
                if not 0 < triangles <= 6000 or triangles != proof.get("triangles") or not all(maps.values()):
                    raise ValueError("MODEL_BEARD_BUDGET_OR_TEXTURE")
            # 등록기의 기존 R15/PBR/외형/해시 검사를 그대로 받는다.
            if (proof.get("reviewedSha256") != digest or proof.get("visualQualityApproved") is not True
                    or proof.get("historicalFitVerified") is not True or proof.get("r15FitQa") != "PASS"
                    or proof.get("registrationStatus") != "APPROVED_SOURCE_VISUAL_FIT"):
                raise ValueError("MODEL_RESIDENT_REVIEW_REQUIRED")
            return proof, None
        # Import legacy far-sea derivative receipts without treating submission as approval.
        # Convert only exact parents that the existing path will re-hash and recheck below.
        if (kind == "Naval" and re.fullmatch(r"sea_[a-z0-9_]+_far\.glb", fn)
                and proof.get("source") == "https://kenney.nl/assets/pirate-kit"
                and proof.get("author") == "Kenney" and proof.get("license") == "CC0-1.0"
                and not ({"derived", "originalFiles", "modification"} & proof.keys())
                and "originalSources" in proof):
            legacy = proof["originalSources"]
            if not isinstance(legacy, list) or not 1 <= len(legacy) <= 2:
                raise ValueError("MODEL_DERIVATION_REQUIRED")
            with open(os.path.join(GAME, "assets-registered.json"), encoding="utf-8") as handle:
                registered_parents = json.load(handle)["assets"]
            legacy_parents = {
                105861031263564: ("Naval/rocks-sand-a", "rocks-sand-a.glb"),
                91866569068251: ("Terrain/coast-grass-patch", "grass-plant.glb"),
            }
            parents = []
            for original in legacy:
                if not isinstance(original, dict) or type(original.get("robloxAssetId")) is not int:
                    raise ValueError("MODEL_PARENT_RIGHTS")
                parent_spec = legacy_parents.get(original["robloxAssetId"])
                if not parent_spec:
                    raise ValueError("MODEL_PARENT_RIGHTS")
                key, basename = parent_spec
                registered = registered_parents.get(key, {})
                expected_url = "https://github.com/Hidencod/tge-assets/blob/main/packs/pirate-kit/" + basename
                if (original.get("source") != expected_url or str(registered.get("assetId")) != str(original["robloxAssetId"])
                        or registered.get("usePermissionGranted") is not True
                        or not re.fullmatch(r"[a-f0-9]{64}", original.get("sourceSha256", ""))
                        or not re.fullmatch(r"[a-f0-9]{40}", original.get("sourceGitBlobSha1", ""))):
                    raise ValueError("MODEL_PARENT_RIGHTS")
                parents.append({"repositoryPath": registered["source"], "originalUrl": expected_url,
                                "sha256": original["sourceSha256"], "gitBlobSha1": original["sourceGitBlobSha1"]})
            if len({parent["repositoryPath"] for parent in parents}) != len(parents):
                raise ValueError("MODEL_DERIVATION_REQUIRED")
            proof = dict(proof, derived=True, originalFiles=parents,
                         modification="Legacy far-sea derivative; original receipt retained.")
        if proof.get("license") != "CC0-1.0" or not str(proof["source"]).startswith("https://"):
            raise ValueError("MODEL_CC0_REQUIRED")
        if proof.get("derived") is True:
            with open(os.path.join(GAME, "assets-registered.json"), encoding="utf-8") as handle:
                registry = json.load(handle)["assets"]
            originals = proof.get("originalFiles")
            if not isinstance(originals, list) or not 1 <= len(originals) <= 32 or not proof.get("modification"):
                raise ValueError("MODEL_DERIVATION_REQUIRED")
            approved = {row["source"]: row for row in registry.values()
                        if row.get("source") and row.get("license") == "CC0-1.0"
                        and row.get("assetType") == "Model" and row.get("usePermissionGranted") is True
                        and re.fullmatch(r"[1-9][0-9]*", str(row.get("assetId", "")))}
            for original in originals:
                source = original["repositoryPath"]
                row = approved.get(source)
                if (row is None or source in blocked_paths or str(row["assetId"]) in blocked_ids
                        or not str(original.get("originalUrl", "")).startswith("https://")
                        or not re.fullmatch(r"roblox-games/mare-essentia/assets/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+\.glb", source)):
                    raise ValueError("MODEL_PARENT_RIGHTS")
                parent = os.path.join(REPO, source)
                if os.path.realpath(parent) != os.path.abspath(parent):
                    raise ValueError("MODEL_PARENT_PATH")
                with open(parent, "rb") as handle:
                    original_data = handle.read(MAX_MODEL + 1)
                parent_hash = hashlib.sha256(original_data).hexdigest()
                if (len(original_data) > MAX_MODEL or parent_hash in blocked or parent_hash == digest
                        or parent_hash != original["sha256"]
                        or (row.get("sourceSha256") and row["sourceSha256"] != parent_hash)
                        or blob_sha(original_data) != original["gitBlobSha1"]):
                    raise ValueError("MODEL_PARENT_HASH")
        elif proof.get("derived") is not False or proof.get("commercialUseAllowed") is not True:
            raise ValueError("MODEL_ORIGINAL_CC0_EVIDENCE_REQUIRED")
        # [항구·배경 자동 검수 인입] 출처와 실제 부모 바이트 확인 후 기존 보류 폴더로만 전달한다.
        # 제출 승인 선언은 신뢰하지 않는다. 본판에 보존된 별도 검수 증빙으로만 정식 승격한다.
        trusted = os.path.join(GAME, "assets", "inbox-hold", kind, fn + ".license.json")
        scenery = kind in {"Town", "Naval", "Terrain", "Castle", "Interior"} and proof.get("derived") is True
        # 기존 권리·해시 확인을 통과한 경관 제작물은 검수 승인과 별개로 전송만 허용한다.
        if transfer_only and scenery:
            return proof, None
        # 필수 외형이 빠진 제작 원본은 전송·보관만 허용하고 시각 판정으로 등록하지 않는다.
        if scenery and proof.get("requiredSubjectDetailsMissing") is True:
            return proof, "MODEL_REQUIRED_SUBJECT_DETAILS_MISSING"
        # 제작 항구 모델은 기존 장면 장부의 실제 로컬 검수와 동일한 본판 파일만 승격한다.
        if kind in ("Town", "Naval") and scenery and not registry.get(kind + "/" + fn[:-4], {}).get("assetId"):
            try:
                ledger = subprocess.check_output(
                    ["git", "-C", REPO, "show", "HEAD:roblox-games/mare-essentia/assets-wanted.json"],
                    timeout=20, stderr=subprocess.DEVNULL)
                scenes = json.loads(ledger).get("animalSourcePractice", {}).get("sceneCandidates", [])
                matches = [row for row in scenes if row.get("derivedPortModel") is True
                           and row.get("targets") == [kind + "/" + fn[:-4]] and row.get("sourceSha256") == digest
                           and row.get("sourceProvenanceVerified") is True]
                if len(matches) == 1:
                    row = matches[0]
                    approval = row.get("sourceVisualContentReview", {})
                    observation = row.get("sourceVisualObservation", {})
                    local_source = row.get("source", "")
                    allowed_sources = [os.path.join("roblox-games", "mare-essentia", "assets", folder, kind, fn)
                                       for folder in ("inbox-hold", "inbox")]
                    brief_path = row.get("portBriefPath", "")
                    brief_match = re.fullmatch(r"roblox-games/mare-essentia/docs/ports/([a-z0-9_]+)\.md", brief_path)
                    common_brief = kind == "Town" and brief_path == "roblox-games/mare-essentia/docs/ports/CULTURE_SET.md"
                    naval_brief = kind == "Naval" and brief_path == "roblox-games/mare-essentia/docs/battle_backdrops/backdrop_prompts.csv"
                    if (local_source not in allowed_sources or not (naval_brief or common_brief or (kind == "Town" and brief_match and fn.startswith(brief_match[1] + "_")))
                            or approval.get("reviewScope") != "SOURCE_REGISTRATION_ONLY"
                            or approval.get("method") != "VIBE_AGENT_VISUAL_REVIEW" or approval.get("reviewer") != "vibe"
                            or not str(approval.get("provider", "")).startswith("local:")
                            or approval.get("targetAssetKey") != kind + "/" + fn[:-4] or approval.get("sourceSha256") != digest
                            or approval.get("derivedPortModel") is not True or approval.get("registrationApproved") is not True
                            or approval.get("nativeRuntimeVerified") is not False or approval.get("uncertain") is not False
                            or observation.get("state") != "SOURCE_VISUAL_OBSERVED_ONLY"
                            or observation.get("sourceMemberSha256") != digest
                            or observation.get("targetAssetKey") != approval["targetAssetKey"]
                            or observation.get("uncertain") is not False
                            or any(approval.get(k) is not True or observation.get(k) is not True
                                   for k in ("subjectMatch", "contentSafe", "silhouetteClear", "visualQuality", "historicalFit"))
                            or any(approval.get(k) != observation.get(k) for k in ("sourceRevision", "frameSha256", "responseSha256"))
                            or any(approval.get(k) != row.get(k) or observation.get(k) != row.get(k)
                                   for k in ("sourceProofSha256", "portBriefPath", "portBriefSha256"))
                            or not re.fullmatch(r"[a-f0-9]{40}", approval.get("sourceRevision", ""))
                            or not re.fullmatch(r"[a-f0-9]{64}", approval.get("responseSha256", ""))
                            or not isinstance(approval.get("frameSha256"), list) or len(approval["frameSha256"]) != 3
                            or not all(re.fullmatch(r"[a-f0-9]{64}", v) for v in approval["frameSha256"])):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    local_model = os.path.join(REPO, local_source)
                    local_proof = local_model + ".license.json"
                    brief = os.path.join(REPO, brief_path)
                    if any(os.path.realpath(v) != os.path.abspath(v) for v in (local_model, local_proof, brief)):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    with open(local_model, "rb") as handle:
                        local_bytes = handle.read(MAX_MODEL + 1)
                    with open(local_proof, "rb") as handle:
                        local_raw = handle.read(MAX_PROOF + 1)
                    with open(brief, "rb") as handle:
                        brief_bytes = handle.read()
                    if naval_brief:
                        match = re.fullmatch(r"sea_[a-z0-9_]+_(near|mid|far)\.glb", fn)
                        brief_has_target = bool(match and sum(
                            row.get("asset_id") == fn[:-4] and row.get("category") == "naval-" + match[1]
                            for row in csv.DictReader(io.StringIO(brief_bytes.decode("utf-8-sig")))) == 1)
                    elif common_brief:
                        roster = os.path.join(GAME, "docs", "residents", "OUTFIT_SPEC.md")
                        with open(roster, encoding="utf-8") as handle:
                            cultures = set(re.findall(r"^\| ([a-z]+)(?:\([^|]*\))? \|", handle.read(), re.M))
                        slots = set(re.findall(r"^\| \x60([a-z0-9_]+)\x60 \|", brief_bytes.decode("utf-8"), re.M))
                        brief_has_target = fn[:-4] in {culture + "_" + slot for culture in cultures for slot in slots}
                    else:
                        brief_has_target = bool(re.search(r"(?m)^#### " + chr(96) + re.escape(fn[:-4]) + chr(96) + r"(?:\s|$)", brief_bytes.decode("utf-8")))
                    if (local_bytes != data or len(local_raw) > MAX_PROOF
                            or (local_raw != raw if naval_brief else json.loads(local_raw) != proof)
                            or hashlib.sha256(local_raw).hexdigest() != approval["sourceProofSha256"]
                            or hashlib.sha256(brief_bytes).hexdigest() != approval["portBriefSha256"]
                            or not brief_has_target):
                        raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
                    return dict(proof, sha256=digest, bytes=len(data), sourceSha256=digest, sourceSizeBytes=len(data),
                                sourceGitBlobSha1=blob_sha(data), sourcePage=proof.get("sourcePage") or proof["source"],
                                commercialUseAllowed=True, reviewedSha256=digest, visualQualityApproved=True,
                                historicalFitVerified=True, sourceVisualContentReview=approval), None
            except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError):
                pass
        if os.path.realpath(trusted) != os.path.abspath(trusted):
            raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
        if not os.path.isfile(trusted):
            return (proof if scenery else None), "MODEL_TRUSTED_REVIEW_REQUIRED"
        with open(trusted, "rb") as handle:
            trusted_raw = handle.read(MAX_PROOF + 1)
        reviewed = json.loads(trusted_raw) if len(trusted_raw) <= MAX_PROOF else None
        if not isinstance(reviewed, dict):
            raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
        same_provenance = reviewed == proof
        if scenery:
            # 원본·가공 이력·라이선스·크기 등은 정확히 같아야 한다.
            # 실제 검수 증빙만 본판에서 갱신될 수 있으므로 Dropbox 재업로드를 요구하지 않는다.
            review_fields = {"reviewedSha256", "visualQualityApproved", "historicalFitVerified"}
            same_provenance = ({k: v for k, v in reviewed.items() if k not in review_fields}
                               == {k: v for k, v in proof.items() if k not in review_fields})
        if (not same_provenance or reviewed.get("reviewedSha256") != digest
                or reviewed.get("visualQualityApproved") is not True
                or reviewed.get("historicalFitVerified") is not True):
            raise ValueError("MODEL_TRUSTED_REVIEW_REQUIRED")
        return reviewed, None
    except (OSError, ValueError, TypeError, KeyError, AttributeError, IndexError, struct.error) as exc:
        reason = str(exc)
        return None, reason if re.fullmatch(r"MODEL_[A-Z_]+", reason) else "MODEL_PROOF_INVALID"


# ---------- 제작 원본 자동 전송: 기존 인입 절차만 사용 ----------
def dropbox_hash(data):
    block = 4 * 1024 * 1024
    return hashlib.sha256(b"".join(hashlib.sha256(data[i:i+block]).digest()
                                  for i in range(0, len(data), block))).hexdigest()


class MyboxMainHandoff:
    """Reuse exactly matched main bytes with the existing inbox format, without cloud storage."""
    def __init__(self):
        self.files = {}
        self.total = 0

    def list(self):
        return [item[0] for item in self.files.values()]

    def upload(self, path, data):
        if self.total + len(data) > 256 * 1024 * 1024:
            raise RuntimeError("MYBOX_HANDOFF_BUDGET")
        entry = {".tag": "file", "path_display": path, "path_lower": path.lower(),
                 "size": len(data), "content_hash": dropbox_hash(data)}
        self.files[path.lower()] = (entry, data)
        self.total += len(data)
        return entry

    def download(self, path, limit):
        data = self.files[path.lower()][1]
        if len(data) > limit:
            raise RuntimeError("MYBOX_HANDOFF_LIMIT")
        return data

    def move(self, src, dst):
        return False



def reviewed_stage_handoff(registry, known, *, collect_pair=None):
    """Read only exact public backdrop bytes named by the reviewed main sidecar.

    The existing inbox and registrar still own canonical promotion and Roblox.
    This source has no Dropbox writeback or authority over anything on main.
    """
    staging = MyboxMainHandoff()
    repo = "hans1177/jaewoon-games"
    if os.environ.get("GITHUB_REPOSITORY") != repo or os.environ.get("GITHUB_REF") != "refs/heads/main":
        return staging
    if subprocess.check_output(["git", "-C", REPO, "rev-parse", "HEAD"]).strip() != subprocess.check_output(
            ["git", "-C", REPO, "rev-parse", "origin/main"]).strip():
        raise RuntimeError("MYBOX_STAGE_MAIN_REQUIRED")
    from mybox_backdrop_intake import collect, intake_request, json_object

    root = "roblox-games/mare-essentia/assets/"
    hold = root + "inbox-hold/"
    slots = set()
    with open(os.path.join(GAME, "docs", "battle_backdrops", "backdrop_prompts.csv"),
              encoding="utf-8-sig", newline="") as handle:
        for slot in csv.DictReader(handle):
            stem, category = slot["asset_id"], slot["category"]
            if category == "field" and re.fullmatch(r"field_[a-z0-9_]+", stem):
                slots.add("Terrain/" + stem)
            if category in ("naval-near", "naval-mid", "naval-far") and re.fullmatch(r"sea_[a-z0-9_]+_" + category[6:], stem):
                slots.add("Naval/" + stem)
    tracked = subprocess.check_output(["git", "-C", REPO, "ls-tree", "-rz", "HEAD", "--",
                                      hold + "Terrain", hold + "Naval"]).decode().split("\0")
    with open(os.path.join(REPO, "company-learning", "platform-release-roadmap.json"), encoding="utf-8") as handle:
        policy = json.load(handle)["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]
    if policy.get("enabled") is not True or not isinstance(policy.get("blockedAssets"), list):
        raise ValueError("MYBOX_STAGE_SAFETY_POLICY_REQUIRED")
    hashes = {h for row in policy["blockedAssets"] for h in row.get("sha256", [])}
    paths = {p for row in policy["blockedAssets"] for p in row.get("sourcePaths", [])}
    seen = {row.get("sourceSha256") for row in registry.values() if row.get("assetId")}
    # Main approval metadata is not part of the original author/licensing record.
    review_fields = {"sourceStage", "reviewedSha256", "visualQualityApproved", "historicalFitVerified",
                     "sourceVisualContentReview", "registrationApproved", "registrationStatus"}
    def held(proof, *, historical_visual_hold=False):
        for k in ("status", "registration", "registrationStatus", "reviewStatus", "holdReason"):
            value = str(proof.get(k, "")).upper()
            # A source-only visual wait can be resolved by the exact independent
            # main review envelope. Other holds, rejections and missing parts stay out.
            if historical_visual_hold and k == "registrationStatus" and value == "HOLD_VISUAL_FIT_QA":
                continue
            if re.search(r"HOLD|BLOCKED|REJECTED|SANCTION|UNSAFE|PENDING", value):
                return True
        return proof.get("requiredSubjectDetailsMissing") is True

    fetch = collect_pair if collect_pair is not None else collect
    attempted = 0
    for entry in tracked:
        match = re.fullmatch(r"100644 blob ([a-f0-9]{40})\t" + re.escape(hold)
                             + r"((?:Terrain/field_[a-z0-9_]+|Naval/sea_[a-z0-9_]+_(?:near|mid|far)))\.glb\.license\.json", entry)
        if not match or match[2] not in slots or attempted >= 3:
            continue
        proof_blob, key = match.groups()
        kind, stem = key.split("/")
        fn = stem + ".glb"
        if registry.get(key, {}).get("assetId") or not NAME.fullmatch(fn):
            continue
        existing = [os.path.join(REPO, root, folder, fn) for folder in (kind.lower(), kind, "inbox/" + kind)]
        if any(os.path.lexists(path + suffix) for path in existing for suffix in ("", ".license.json")):
            continue
        try:
            trusted = hold + key + ".glb.license.json"
            filename = os.path.join(REPO, trusted)
            if os.path.realpath(filename) != os.path.abspath(filename) or not os.path.isfile(filename):
                continue
            with open(filename, "rb") as handle:
                approved = handle.read(MAX_PROOF + 1)
            if len(approved) > MAX_PROOF or blob_sha(approved) != proof_blob:
                continue
            proof = json_object(approved)
            request = proof.get("sourceStage")
            if not isinstance(request, dict) or set(request) != {"branch", "commit", "path", "licenseSha256"}:
                continue
            if proof.get("license") != "CC0-1.0" or held(proof):
                continue
            digest = proof.get("reviewedSha256")
            if (not isinstance(digest, str) or not re.fullmatch(r"[a-f0-9]{64}", digest) or digest in seen or digest in hashes
                    or proof.get("visualQualityApproved") is not True or proof.get("historicalFitVerified") is not True
                    or proof.get("targetAssetKey", key) != key):
                continue
            request, src_kind, src_stem = intake_request(json.dumps(dict(request, sha256=digest)))
            source = request["path"]
            if ((src_kind, src_stem) != (kind, stem) or not request["branch"].startswith("mare/mybox-stage/")
                    or source not in (hold + key + ".glb", root + "inbox/" + key + ".glb")
                    or any(p in paths for p in (source, source + ".license.json", trusted, root + kind.lower() + "/" + fn))):
                continue
            # Bind the existing visual-review envelope to the exact source revision,
            # raw proof hash and a single valid runtime slot. No branch self-approval.
            review = proof.get("sourceVisualContentReview", {})
            frames = review.get("frameSha256")
            if (review.get("method") != "VIBE_AGENT_VISUAL_REVIEW" or review.get("reviewer") != "vibe"
                    or not str(review.get("provider", "")).startswith("local:")
                    or review.get("reviewScope") != "SOURCE_REGISTRATION_ONLY"
                    or review.get("sourceRevision") != request["commit"]
                    or review.get("sourceProofSha256") != request["licenseSha256"]
                    or review.get("targetAssetKey") != key or review.get("sourceSha256") != digest
                    or review.get("uncertain") is not False or review.get("nativeRuntimeVerified") is not False
                    or any(review.get(k) is not True for k in ("subjectMatch", "contentSafe", "silhouetteClear", "visualQuality",
                                                                "historicalFit", "registrationApproved"))
                    or not isinstance(frames, list) or len(frames) != 3
                    or any(not isinstance(h, str) or not re.fullmatch(r"[a-f0-9]{64}", h) for h in frames)
                    or len(set(frames)) != 3 or not re.fullmatch(r"[a-f0-9]{64}", review.get("responseSha256", ""))):
                continue
            attempted += 1
            data, raw = fetch(request, key, check_node_hierarchy=True)
            json_end = 20 + struct.unpack_from("<I", data, 12)[0]
            if json_end + 8 >= len(data):
                raise ValueError("MYBOX_STAGE_EMPTY_GLB")
            bin_size, bin_tag = struct.unpack_from("<II", data, json_end)
            if (bin_tag != 0x004e4942 or bin_size % 4 or json_end + 8 + bin_size != len(data)
                    or not json_object(data[20:json_end]).get("meshes")):
                raise ValueError("MYBOX_STAGE_EMPTY_GLB")
            if blob_sha(data) in known:
                log("MYBOX_STAGE_EXISTING_SOURCE_REUSED", key)
                continue
            candidate = json_object(raw)
            if (held(candidate, historical_visual_hold=True) or "sourceStage" in candidate or not all(proof.get(k) == v for k, v in candidate.items() if k not in review_fields)
                    or {k for k in proof if k not in review_fields} != {k for k in candidate if k not in review_fields}):
                log("MYBOX_STAGE_PROVENANCE_PENDING", key)
                continue
            verified, reason = check_model_proof(kind, fn, data, approved)
            if not verified or reason:
                log("MYBOX_STAGE_TRUSTED_REVIEW_PENDING", key, reason or "MODEL_PROOF_INVALID")
                continue
            remote = ROOT_FOLDER + "/" + key + ".glb"
            staging.upload(remote + ".license.json", approved)
            staging.upload(remote, data)
            seen.add(digest)
            log("MYBOX_STAGE_EXACT_SOURCE_READY", key)
        except urllib.error.HTTPError as err:
            log("MYBOX_STAGE_SOURCE_PENDING", key, err.code)
            if err.code in (403, 429):
                break
        except (OSError, ValueError, TypeError, KeyError, AttributeError, RecursionError):
            log("MYBOX_STAGE_SOURCE_PENDING", key)
    return staging



def export_produced_models(src, entries, registry):
    root = "roblox-games/mare-essentia/assets/"
    # 입고 알림은 기존 본판 원본을 선택할 뿐 출처나 승인 근거가 아니다.
    requested = os.environ.get("MARE_MYBOX_BACKGROUND_MODELS")
    selected = None
    if requested:
        try:
            rows = json.loads(requested)
            if not isinstance(rows, list) or not 1 <= len(rows) <= 300:
                raise ValueError("size")
            selected = {(row["key"], row["sha256"]) for row in rows
                        if re.fullmatch(r"(?:Naval/sea_[a-z0-9_]+_(?:near|mid|far)|Terrain/field_[a-z0-9_]+)", row["key"])
                        and re.fullmatch(r"[a-f0-9]{64}", row["sha256"])}
            if len(selected) != len(rows):
                raise ValueError("entries")
        except (KeyError, TypeError, ValueError):
            log("MYBOX_REGISTRATION_QUEUE_INVALID")
            return set()
        log("MYBOX_REGISTRATION_QUEUE_REQUESTED", len(selected))
    if subprocess.check_output(["git", "-C", REPO, "rev-parse", "HEAD"]).strip() != subprocess.check_output(
            ["git", "-C", REPO, "rev-parse", "origin/main"]).strip():
        raise RuntimeError("DROPBOX_EXPORT_MAIN_REQUIRED")
    tracked = {}
    for line in subprocess.check_output(["git", "-C", REPO, "ls-tree", "-rz", "HEAD", "--",
            root + "inbox", root + "inbox-hold/Town", root + "inbox-hold/Naval",
            root + "inbox-hold/Terrain"]).decode().split("\0"):
        if not line: continue
        meta, name = line.split("\t", 1)
        mode, kind, blob = meta.split()
        if mode == "100644" and kind == "blob":
            tracked[name] = blob
    # 보류 폴더의 외부 원본 팩과 비공개 검수 후보는 제외하고 기존 지시서에 있는 제작 모델만 전송한다.
    slots = set()
    docs = os.path.join(GAME, "docs")
    with open(os.path.join(docs, "port_asset_prompts.csv"), encoding="utf-8", newline="") as handle:
        slots.update(row["asset_id"] for row in csv.DictReader(handle))
    for file in sorted(os.listdir(os.path.join(docs, "ports"))):
        if not re.fullmatch(r"[a-z0-9_]+\.md", file): continue
        with open(os.path.join(docs, "ports", file), encoding="utf-8") as handle:
            slots.update(name for name in re.findall(r"^#### `([a-z0-9_]+)`", handle.read(), re.M)
                         if name.startswith(file[:-3] + "_"))
    # 기존 공용 건축 정본: 주민 문화권 22종 × 공용 건축 슬롯 8종.
    with open(os.path.join(docs, "residents", "OUTFIT_SPEC.md"), encoding="utf-8") as handle:
        cultures = set(re.findall(r"^\| ([a-z]+)(?:\([^|]*\))? \|", handle.read(), re.M))
    with open(os.path.join(docs, "ports", "CULTURE_SET.md"), encoding="utf-8") as handle:
        town_slots = set(re.findall(r"^\| \x60([a-z0-9_]+)\x60 \|", handle.read(), re.M))
    slots.update(culture + "_" + slot for culture in cultures for slot in town_slots)
    background_slots = set()
    with open(os.path.join(docs, "battle_backdrops", "backdrop_prompts.csv"), encoding="utf-8-sig", newline="") as handle:
        for row in csv.DictReader(handle):
            stem, category = row["asset_id"], row["category"]
            if category in ("naval-near", "naval-mid", "naval-far") and re.fullmatch(r"sea_[a-z0-9_]+_(near|mid|far)", stem):
                background_slots.add(("Naval", stem))
            elif category == "field" and re.fullmatch(r"field_[a-z0-9_]+", stem):
                background_slots.add(("Terrain", stem))
    pairs = {}
    for name in tracked:
        match = re.fullmatch(re.escape(root) + r"(inbox|inbox-hold)/([A-Za-z]+)/([a-z0-9_\-]+\.glb)", name)
        if not match or name + ".license.json" not in tracked: continue
        folder, kind, fn = match.groups()
        if kind not in MODEL_KINDS or not NAME.fullmatch(fn): continue
        if folder == "inbox-hold" and not ((kind == "Town" and fn[:-4] in slots)
                or (kind, fn[:-4]) in background_slots): continue
        pairs.setdefault((kind, fn), []).append(name)
    remote = {e["path_display"].lower(): e for e in entries}
    mirrored = set()
    uploaded = 0
    selected_keys = {key for key, _ in selected} if selected is not None else set()
    for (kind, fn), names in sorted(pairs.items()):
        key = kind + "/" + fn[:-4]
        if len({(tracked[n], tracked[n + ".license.json"]) for n in names}) != 1:
            log("DROPBOX_EXPORT_LOCAL_CONFLICT", key)
            continue
        name = names[0]
        row = registry.get(key, {})
        if selected is not None and (row.get("assetId") or key not in selected_keys):
            continue
        if row.get("assetId") and row.get("usePermissionGranted") is True:
            continue
        stage = "prepare"
        stage = "source"
        try:
            model = os.path.join(REPO, name)
            proof = model + ".license.json"
            if any(os.path.realpath(p) != os.path.abspath(p) for p in (model, proof)):
                continue
            with open(model, "rb") as handle: data = handle.read(MAX_MODEL + 1)
            with open(proof, "rb") as handle: raw = handle.read(MAX_PROOF + 1)
            if (len(data) > MAX_MODEL or len(raw) > MAX_PROOF or blob_sha(data) != tracked[name]
                    or blob_sha(raw) != tracked[name + ".license.json"]):
                log("DROPBOX_EXPORT_SOURCE_CHANGED", key)
                continue
            if selected is not None and (key, hashlib.sha256(data).hexdigest()) not in selected:
                continue
            metadata = json.loads(raw)
            if (metadata.get("intakeMode") == "PRIVATE_ARCHIVE_ONLY"
                    or metadata.get("refinementVersion") or metadata.get("registrationStatus") in ("HOLD_VISUAL_FIT_QA", "BLOCKED")):
                continue
            if "/inbox-hold/" in name and metadata.get("derived") is not True:
                # 기존 원경 증빙의 originalSources 형식은 기존 출처 검사가 정규화한다.
                if not (kind == "Naval" and (kind, fn[:-4]) in background_slots
                        and fn.endswith("_far.glb") and isinstance(metadata.get("originalSources"), list)):
                    continue
            # 기존 출처 검사 재사용. 시각 검수 대기는 전송만 허용하고 승인은 하지 않는다.
            checked, reason = check_model_proof(kind, fn, data, raw, transfer_only=True)
            if not checked or reason not in (None, "MODEL_TRUSTED_REVIEW_REQUIRED"):
                log("DROPBOX_EXPORT_PROOF_PENDING", key, reason or "MODEL_PROOF_INVALID")
                continue
            if row.get("assetId") and row.get("sourceSha256") not in (None, hashlib.sha256(data).hexdigest()): continue
            path = ROOT_FOLDER + "/" + kind + "/" + fn
            payloads = [(path + ".license.json", raw), (path, data)]
            def same(entry, payload):
                return entry and entry.get("size") == len(payload) and entry.get("content_hash") == dropbox_hash(payload)
            if any(p.lower() in remote and not same(remote[p.lower()], b) for p,b in payloads):
                log("DROPBOX_EXPORT_REMOTE_CONFLICT", key)
                continue
            if any(all(same(remote.get((ROOT_FOLDER + "/" + archive + p[len(ROOT_FOLDER):]).lower()), b)
                       for p,b in payloads) for archive in ("_done", "_rejected")):
                continue
            missing = [(p,b) for p,b in payloads if p.lower() not in remote]
            if uploaded + len(missing) > (120 if selected is not None else 30): continue
            # 증빙 먼저, 모델 나중. 중간 실패 시 다음 정기 회차에서 부족한 파일만 전송한다.
            for p,b in missing:
                stage = "proof" if p.endswith(".license.json") else "model"
                try:
                    receipt = src.upload(p,b)
                except RuntimeError as err:
                    if str(err) != "DROPBOX_HTTP_409_PATH_CONFLICT_FILE":
                        raise
                    # 목록 이후 동시 입고가 있으면 같은 이름이 아니라 같은 바이트만 인정한다.
                    try:
                        receipt = src.rpc("files/get_metadata", {"path": p})
                    except RuntimeError as lookup_err:
                        if str(lookup_err) == "DROPBOX_HTTP_409_PATH_NOT_FOUND":
                            raise err from None
                        raise
                    if (not isinstance(receipt, dict) or receipt.get(".tag") != "file"
                            or receipt.get("path_lower") != p.lower() or not same(receipt, b)):
                        raise RuntimeError("DROPBOX_EXPORT_REMOTE_BYTES_CONFLICT") from None
                    log("DROPBOX_EXPORT_IDENTICAL_REUSED", key, stage)
                else:
                    uploaded += 1
                remote[p.lower()] = receipt
            if missing: log("DROPBOX_EXPORT_PAIR_CONFIRMED", key)
            # 본판 정식 대기열에 이미 있는 동일 원본은 다시 반입하지 않는다.
            if "/inbox/" in name:
                approved, review_reason = check_model_proof(kind, fn, data, raw)
                if review_reason or not approved or approved.get("sourceVisualContentReview", {}).get("derivedPortModel") is not True:
                    mirrored.add(path.lower())
        except (OSError, ValueError, TypeError, AttributeError, KeyError, RuntimeError) as err:
            log("DROPBOX_EXPORT_PENDING", key, str(err) if isinstance(err, RuntimeError) else type(err).__name__, stage)
            if str(err) in ("DROPBOX_HTTP_401", "DROPBOX_HTTP_403", "DROPBOX_HTTP_429",
                            "DROPBOX_WRITE_SCOPE_REQUIRED", "DROPBOX_ACCESS_TOKEN_REAUTH_REQUIRED"):
                break
    log("MYBOX_HANDOFF_FILES" if selected is not None else "DROPBOX_EXPORT_FILES", uploaded)
    return mirrored


def knowledge_card_fields():
    path = os.path.join(GAME, "docs", "encyclopedia_articles_needed.csv")
    with open(path, encoding="utf-8-sig", newline="") as handle:
        return {row["card_id"]: row["field"] for row in csv.DictReader(handle)}


def knowledge_zoology_ids(fields):
    """Use exact existing encyclopedia card IDs; do not approve by zoo_ prefix."""
    return {card for card, field in fields.items()
            if field == "Zoology" and re.fullmatch(r"[a-z0-9_]+", card)}


def read_listed_bytes(src, path, limit, listed_size, listed_hash, local_source):
    """Read one immutable listing receipt; paths alone are not an identity."""
    if (type(listed_size) is not int or listed_size < 0
            or not isinstance(listed_hash, str) or not re.fullmatch(r"[0-9a-f]{64}", listed_hash)):
        return None, "INBOX_SOURCE_RECEIPT_INVALID", None
    if listed_size > limit:
        return None, "DROPBOX_RESPONSE_LIMIT", None
    # 등록·검수 대기 원본이 이미 있으면 현재 드롭박스 목록의 크기와 콘텐츠 해시로 대조한다.
    raw = None
    if not local_source and path.startswith(ROOT_FOLDER + "/"):
        parts = path[len(ROOT_FOLDER) + 1:].split("/")
        if (len(parts) == 2 and parts[0] in MODEL_KINDS | IMAGE_KINDS
                and re.fullmatch(r"[a-z0-9_-]+[.](?:glb|png|jpg|jpeg)(?:[.]license[.]json)?", parts[1])):
            kind, filename = parts
            for directory in ("inbox-hold/" + kind, "inbox/" + kind, kind.lower()):
                candidate = os.path.join(GAME, "assets", directory, filename)
                try:
                    if (os.path.realpath(candidate) != os.path.abspath(candidate)
                            or not os.path.isfile(candidate) or os.path.getsize(candidate) != listed_size):
                        continue
                    with open(candidate, "rb") as handle:
                        cached = handle.read(listed_size + 1)
                    if len(cached) == listed_size and dropbox_hash(cached) == listed_hash:
                        raw = cached
                        break
                except OSError:
                    continue
    try:
        if raw is None:
            raw = src.download(path, limit)
    except RuntimeError as err:
        return None, str(err), None
    except OSError:
        return None, "INBOX_SOURCE_READ_FAILED", None
    if len(raw) != listed_size:
        return None, "INBOX_SOURCE_CHANGED_AFTER_LIST", None
    raw_hash = hashlib.sha256(raw).hexdigest()
    if (raw_hash if local_source else dropbox_hash(raw)) != listed_hash:
        return None, "INBOX_SOURCE_CHANGED_AFTER_LIST", None
    return raw, None, raw_hash


def local_preflight(src, path, kind, fn, listed_size, listed_hash, local_source, knowledge_card=False):
    """Download and validate immutable bytes; only the caller writes the repository ledger."""
    limit = MAX_IMAGE if kind in IMAGE_KINDS else MAX_MODEL
    raw, why, raw_hash = read_listed_bytes(src, path, limit, listed_size, listed_hash, local_source)
    if why:
        return None, why, None, None
    if kind in IMAGE_KINDS:
        from PIL import Image
        try:
            result, why = check_image(kind, fn, raw, knowledge_card)
        except (OSError, ValueError, SyntaxError, Image.DecompressionBombError):
            return None, "IMAGE_DECODE_INVALID", None, None
    else:
        why = model_container_problem(fn, raw)
        result = (fn, raw) if not why else None
    if why:
        return None, why, None, None
    _, data = result
    digest = raw_hash if data is raw else hashlib.sha256(data).hexdigest()
    return result, None, digest, blob_sha(data)


def preflight_pair(asset_job, proof_entry, registered_digest, known):
    """Read one candidate and its sole proof in the existing bounded worker."""
    result, why, digest, data_blob = asset = local_preflight(*asset_job)
    if not result or why or proof_entry is None or (registered_digest == digest and data_blob in known):
        return asset, None, None
    src, _, _, _, _, _, local_source, _ = asset_job
    raw, why, _ = read_listed_bytes(src, proof_entry["path_display"], MAX_PROOF,
                                     proof_entry.get("size"), proof_entry.get("content_hash"), local_source)
    if why:
        why = {
            "INBOX_SOURCE_CHANGED_AFTER_LIST": "MODEL_PROOF_CHANGED_AFTER_LIST",
            "INBOX_SOURCE_RECEIPT_INVALID": "MODEL_PROOF_RECEIPT_INVALID",
            "DROPBOX_RESPONSE_LIMIT": "MODEL_PROOF_RESPONSE_LIMIT",
        }.get(why, "MODEL_PROOF_DOWNLOAD_FAILED")
    return asset, raw, why


def ordered_preflight(inputs, workers):
    """Download and preflight in a bounded window; consume results in original order."""
    def skipped(why):
        return (None, why, None, None), None, None

    if workers == 1:
        for context, job, why in inputs:
            yield context, preflight_pair(*job) if job is not None else skipped(why)
        return
    # 원본·증빙 읽기는 최대 4개, 검수·상태 기록·충돌 처리·등록은 기존 단일 작성 흐름.
    # Executor.map의 전체 선행 작업 예약을 피하고 요청/메모리 사용량을 제한한다.
    pending = deque()
    with ThreadPoolExecutor(max_workers=workers) as pool:
        for context, job, why in inputs:
            pending.append((context, pool.submit(preflight_pair, *job) if job is not None else None, why))
            if len(pending) == workers:
                current, future, reason = pending.popleft()
                yield current, future.result() if future is not None else skipped(reason)
        while pending:
            current, future, reason = pending.popleft()
            yield current, future.result() if future is not None else skipped(reason)


def main():
    dry = "--dry-run" in sys.argv
    local = next((sys.argv[i + 1] for i, a in enumerate(sys.argv) if a == "--local"), None)
    mybox = bool(os.environ.get("MARE_MYBOX_BACKGROUND_MODELS")) and not local
    with open(os.path.join(GAME, "assets-registered.json"), encoding="utf-8") as handle:
        registry = json.load(handle)["assets"]
    known = repo_hashes()
    approved_stage = None
    if not local and not dry:
        if not mybox:
            try:
                stage = reviewed_stage_handoff(registry, known)
                if stage.files:
                    approved_stage = stage
            except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as err:
                log("MYBOX_STAGE_DEFERRED", type(err).__name__)
    # Use the same importer and acceptance ledger, not a new queue. A stage-only
    # run never mixes or writes Dropbox files; ordinary pulls keep their behavior.
    src = Local(local) if local else approved_stage or (MyboxMainHandoff() if mybox else Dropbox())
    state = json.load(open(STATE, encoding="utf-8")) if os.path.exists(STATE) else {"_안내": "드롭박스 자동 인입 기록. 같은 content_hash 는 다시 받지 않는다.", "files": {}}
    approved_doc = json.load(open(APPROVED, encoding="utf-8"))
    accepted, rejected = [], []
    entries = src.list()
    mirrored = set()
    card_fields = knowledge_card_fields()
    zoology = knowledge_zoology_ids(card_fields)
    if not local and not dry:
        if approved_stage is None:
            try:
                mirrored = export_produced_models(src, entries, registry)
            except (OSError, RuntimeError, subprocess.SubprocessError) as err:
                log("DROPBOX_EXPORT_DEFERRED", type(err).__name__)
            entries = src.list()
    by_path = {e["path_display"].lower(): e for e in entries}
    def inputs():
        for e in entries:
            path = e["path_display"]
            if path.lower() in mirrored or not path.lower().startswith(ROOT_FOLDER.lower() + "/"):
                continue
            rel = path[len(ROOT_FOLDER) + 1:]
            if "/" not in rel or rel.startswith("_"):
                continue
            kind, fn = rel.split("/", 1)
            stem = os.path.splitext(fn)[0]
            zoo_key = "CardArt/" + stem if kind == "CardArt" and stem in zoology else None
            if kind in MODEL_KINDS and re.fullmatch(r"[a-z0-9][a-z0-9_\-]{1,60}(?:\.glb)?\.license\.json", fn):
                continue
            model = kind in MODEL_KINDS and fn.endswith(".glb") and NAME.fullmatch(fn)
            proof_entries = []
            if model:
                for proof_name in (fn + ".license.json", fn[:-4] + ".license.json"):
                    candidate = by_path.get((ROOT_FOLDER + "/" + kind + "/" + proof_name).lower())
                    if candidate:
                        proof_entries.append(candidate)
            proof_hash = [item.get("content_hash") for item in proof_entries]
            prev = state["files"].get(path)
            owner_release_recheck = (model and kind == "Animals" and prev and prev.get("status") == "private_archive_only"
                                     and owner_public_animal_review_hashes().get("Animals/" + stem) == prev.get("sha256"))
            if prev and not owner_release_recheck and prev.get("content_hash") == e.get("content_hash") and prev.get("status") not in ("recheck", "pending_batch_conflict") and (
                    not model or (prev.get("status") in ("accepted", "already_approved", "private_archive_only") and prev.get("proof_hash") == proof_hash)):
                if prev.get("status") != "pending_review":
                    continue
                card = "CardArt/" + os.path.splitext(fn)[0]
                if (approved_doc.get("approved", {}).get(card) != prev.get("sha256")
                        or (fn != "ency_tab_sheet.png" and approved_doc.get("modelOriginals", {}).get(card, {}).get("sourceSha256") != prev.get("sha256"))):
                    continue
            why = None
            if kind not in IMAGE_KINDS | MODEL_KINDS:
                why = f"모르는 종류 폴더 '{kind}'"
            elif "/" in fn or not NAME.match(fn):
                why = "이름 규칙 위반(소문자·숫자·_·- , png/jpg/glb)"
            elif kind == "CardArt" and stem.startswith("zoo_") and not zoo_key:
                why = "ZOOLOGY_UNKNOWN_CARD_ID"
            elif zoo_key and not fn.endswith(".png"):
                why = "ZOOLOGY_ORIGINAL_PNG_REQUIRED"
            elif kind in IMAGE_KINDS and not fn.endswith((".png", ".jpg", ".jpeg")):
                why = "그림 폴더에는 png/jpg 만"
            elif kind in MODEL_KINDS and not fn.endswith(".glb"):
                why = "모델 폴더에는 glb 만(FBX 는 GLB 로 바꿔서)"
            is_knowledge_card = kind == "CardArt" and stem in card_fields
            job = None
            if why is None:
                proof_entry = proof_entries[0] if len(proof_entries) == 1 else None
                existing = registry.get(kind + "/" + stem, {}) if proof_entry else {}
                registered_digest = (existing.get("sourceSha256") if existing.get("assetId")
                                     and existing.get("usePermissionGranted") is True else None)
                asset_job = (src, path, kind, fn, e.get("size"), e.get("content_hash"), bool(local), is_knowledge_card)
                job = (asset_job, proof_entry, registered_digest, known)
            yield (e, path, kind, fn, stem, model, zoo_key, proof_entries, proof_hash, prev), job, why

    workers = 1 if "--serial-preflight" in sys.argv else PREFLIGHT_WORKERS
    log("DROPBOX_INBOX_READ_PARALLELISM", workers)
    public_review_staged = 0
    for context, ((result, why, digest, data_blob), listed_proof, proof_error) in ordered_preflight(inputs(), workers):
        e, path, kind, fn, stem, model, zoo_key, proof_entries, proof_hash, prev = context
        rec = {"content_hash": e.get("content_hash"), "at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%MZ"), "kind": kind}
        if approved_stage is not None:
            rec["intakeTransport"] = "MYBOX_APPROVED_PUBLIC_STAGE"
        elif mybox:
            rec["intakeTransport"] = "MYBOX_VERIFIED_MAIN_SOURCE"
        raw_proof, proof_path, existing_inbox = None, None, False
        if model:
            rec["proof_hash"] = proof_hash
        if (why in ("INBOX_SOURCE_RECEIPT_INVALID", "INBOX_SOURCE_CHANGED_AFTER_LIST", "INBOX_SOURCE_READ_FAILED",
                    "DROPBOX_NETWORK_ERROR", "DROPBOX_ACCESS_TOKEN_REAUTH_REQUIRED", "DROPBOX_WRITE_SCOPE_REQUIRED")
                or (isinstance(why, str) and why.startswith("DROPBOX_HTTP_"))):
            # Metadata no longer identifies these bytes. Retry; never move it to _rejected or stage it.
            rec.update(status="recheck", reason=why)
            if prev and all(prev.get(k) == rec.get(k) for k in ("content_hash", "proof_hash", "status", "reason")):
                rec["at"] = prev.get("at", rec["at"])
            state["files"][path] = rec
            log("DROPBOX_INBOX_PREFLIGHT_RECHECK", path, why)
            continue
        if result and not why and model:
            result, why = check_model(fn, result[1], kind, container_checked=True)
        if result and not why:
            out_name, data = result
            if zoo_key:
                # check_image preserves the canonical 7:10 RGBA original.
                # A JPEG conversion must never stand in for a submitted animal PNG.
                if out_name != fn or not data.startswith(b"\x89PNG\r\n\x1a\n") or data[24:26] != b"\x08\x06":
                    why = "ZOOLOGY_ORIGINAL_RGBA_REQUIRED"
                    rec.update(status="rejected", reason=why)
                    rejected.append((path, why))
                    state["files"][path] = rec
                    continue
                # New originals only. Preserve every existing file and registered/approved identity.
                if (registry.get(zoo_key, {}).get("assetId") or zoo_key in approved_doc.get("approved", {})
                        or any(os.path.lexists(os.path.join(GAME, "assets", "cardart", stem + ext))
                               for ext in (".png", ".jpg", ".jpeg", ".png.license.json"))):
                    rec.update(status="pending_zoology_replacement", file=out_name, sha256=digest,
                               reason="ZOOLOGY_EXISTING_SOURCE_REPLACEMENT_REVIEW_REQUIRED")
                    state["files"][path] = rec
                    log("DROPBOX_INBOX_ZOOLOGY_REPLACEMENT_HELD", zoo_key)
                    continue
            if model:
                registered = registry.get(kind + "/" + out_name[:-4], {})
                if registered.get("assetId") and registered.get("usePermissionGranted") is True and registered.get("sourceSha256") == digest and data_blob in known:
                    rec.update(status="already_approved", file=out_name, sha256=digest, reason="동일 등록 원본 보존")
                    state["files"][path] = rec
                    continue
                reason = "MODEL_PROOF_REQUIRED" if not proof_entries else "MODEL_PROOF_AMBIGUOUS"
                if len(proof_entries) == 1:
                    proof_path = proof_entries[0]["path_display"]
                    reason = proof_error or "MODEL_PROOF_DOWNLOAD_FAILED"
                    raw_proof = listed_proof
                if raw_proof is not None:
                    try:
                        checked_proof, reason = check_model_proof(kind, fn, data, raw_proof)
                        if (not reason or (reason == "MODEL_TRUSTED_REVIEW_REQUIRED" and checked_proof
                                          and checked_proof.get("publicReviewOwnerDirective") == "2026-12-20")) and checked_proof != json.loads(raw_proof):
                            raw_proof = (json.dumps(checked_proof, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
                        if (not dry and reason == "MODEL_TRUSTED_REVIEW_REQUIRED" and checked_proof
                                and ((kind in {"Town", "Naval", "Terrain", "Castle", "Interior"}
                                      and checked_proof.get("derived") is True)
                                     or (kind == "Animals" and checked_proof.get("source") == "owner-directed-original-production"
                                         and checked_proof.get("registrationStatus") == "HOLD_VISUAL_FIT_QA"
                                         and not registered.get("assetId")
                                         and checked_proof.get("redistributionAllowed") is True
                                         and checked_proof.get("intakeMode") != "PRIVATE_ARCHIVE_ONLY"
                                         and (checked_proof.get("publicReviewOwnerDirective") != "2026-12-20" or public_review_staged < 12)))
                                and checked_proof.get("visualQualityApproved") is not True
                                and checked_proof.get("historicalFitVerified") is not True
                                and not checked_proof.get("reviewedSha256")
                                and not checked_proof.get("registrationApproved")
                                and not checked_proof.get("productionVerified")
                                and not checked_proof.get("actualRobloxRuntimeVerified")
                                and data_blob not in known):
                            # 보류본은 실행·등록 대상이 아니다. 정확한 승인 계보의 미등록 보류본만 교체한다.
                            hold = os.path.join(GAME, "assets", "inbox-hold", kind)
                            candidate = os.path.join(hold, out_name)
                            prior_pair = None
                            proof_candidate = candidate + ".license.json"
                            fresh_pair = not os.path.lexists(candidate) and not os.path.lexists(proof_candidate)
                            if (kind == "Animals" and not registered.get("assetId")
                                    and all(os.path.isfile(v) and not os.path.islink(v)
                                            for v in (candidate, proof_candidate))):
                                try:
                                    with open(candidate, "rb") as handle:
                                        prior_data = handle.read(MAX_MODEL + 1)
                                    with open(proof_candidate, "rb") as handle:
                                        prior_raw = handle.read(MAX_PROOF + 1)
                                    prior = json.loads(prior_raw)
                                    prior_digest = hashlib.sha256(prior_data).hexdigest()
                                    target_key = kind + "/" + out_name[:-4]
                                    parent_names = (out_name, "roblox-games/mare-essentia/assets/inbox-hold/Animals/" + out_name)
                                    if (prior_data != data and len(prior_data) <= 5_000_000 and len(prior_raw) <= MAX_PROOF
                                            and prior.get("targetAssetKey") == target_key
                                            and prior.get("sourceSha256") == prior_digest
                                            and prior.get("sourceGitBlobSha1") == blob_sha(prior_data)
                                            and prior.get("registrationStatus") == "HOLD_VISUAL_FIT_QA"
                                            and prior.get("registrationApproved") is False
                                            and prior.get("visualQualityApproved") is not True
                                            and owner_public_animal_review_hashes(historical=True).get((target_key, prior_digest))
                                            and any(isinstance(parent, dict) and parent.get("path", parent.get("file")) in parent_names
                                                    and parent.get("sha256", parent.get("sourceSha256")) == prior_digest
                                                    for parent in checked_proof.get("originalFiles", []))):
                                        prior_pair = (prior_data, prior_raw)
                                except (OSError, ValueError, TypeError, AttributeError):
                                    pass
                            if (os.path.realpath(hold) == os.path.abspath(hold)
                                    and (fresh_pair or prior_pair is not None)):
                                os.makedirs(hold, exist_ok=True)
                                created = []
                                try:
                                    for target, payload in ((candidate, data), (proof_candidate, raw_proof)):
                                        if prior_pair is not None:
                                            with open(target, "wb") as handle:
                                                created.append(target)
                                                handle.write(payload)
                                        else:
                                            with open(target, "xb") as handle:
                                                created.append(target)
                                                handle.write(payload)
                                except BaseException:
                                    if prior_pair is not None:
                                        for target, payload in zip((candidate, proof_candidate), prior_pair):
                                            with open(target, "wb") as handle:
                                                handle.write(payload)
                                    else:
                                        for target in reversed(created):
                                            os.remove(target)
                                    raise
                                if prior_pair is not None:
                                    log("DROPBOX_ANIMAL_SOURCE_REVIEW_REPLACED", kind + "/" + out_name, digest)
                                if kind == "Animals" and checked_proof.get("publicReviewOwnerDirective") == "2026-12-20":
                                    public_review_staged += 1
                                log("DROPBOX_ANIMAL_SOURCE_REVIEW_STAGED" if kind == "Animals" else "DROPBOX_SCENERY_SOURCE_REVIEW_STAGED",
                                    kind + "/" + out_name, digest)
                    except RuntimeError:
                        reason = "MODEL_PROOF_DOWNLOAD_FAILED"
                if not reason:
                    approval = checked_proof.get("sourceVisualContentReview", {})
                    inbox_model = os.path.join(GAME, "assets", "inbox", kind, out_name)
                    if approval.get("derivedPortModel") is True and kind == "Town":
                        try:
                            if all(os.path.isfile(v) and os.path.realpath(v) == os.path.abspath(v)
                                   for v in (inbox_model, inbox_model + ".license.json")):
                                with open(inbox_model, "rb") as handle:
                                    staged_data = handle.read(MAX_MODEL + 1)
                                with open(inbox_model + ".license.json", "rb") as handle:
                                    staged_proof = handle.read(MAX_PROOF + 1)
                                existing_inbox = (staged_data == data and hashlib.sha256(staged_proof).hexdigest()
                                                  == approval["sourceProofSha256"])
                        except (OSError, KeyError):
                            existing_inbox = False
                    if any(os.path.lexists(os.path.join(GAME, "assets", folder, out_name + suffix))
                           for folder in ((kind.lower(), kind) if existing_inbox else (kind.lower(), kind, "inbox/" + kind))
                           for suffix in ("", ".license.json")):
                        reason = "MODEL_DESTINATION_EXISTS"
                if reason:
                    rec.update(status="private_archive_only" if reason == "MODEL_PRIVATE_ARCHIVE_ONLY" else "pending_model_proof",
                               file=out_name, sha256=digest, reason=reason)
                    if prev and all(prev.get(k) == rec.get(k) for k in ("content_hash", "proof_hash", "status", "reason")):
                        rec["at"] = prev.get("at", rec["at"])
                    state["files"][path] = rec
                    continue
            # 독립 원본 16종의 시각 검수와 합성 증빙 없이 기존 시트를 자동 승인하지 않는다.
            if kind == "CardArt" and fn == "ency_tab_sheet.png":
                card = "CardArt/ency_tab_sheet"
                if approved_doc.get("approved", {}).get(card) != digest:
                    rec.update(status="pending_review", file=out_name, sha256=digest, reason="독립 원본 16종 및 최종 합성 시각 검수·승인 대기")
                    state["files"][path] = rec
                    log("DROPBOX_INBOX_CARD_REVIEW_PENDING", card)
                    continue
            # 대륙 원화는 기존 시각 검수/승인 해시를 자동 반입만으로 바꾸지 않는다.
            if kind == "CardArt" and CONTINENT.match(fn):
                card = "CardArt/" + os.path.splitext(fn)[0]
                review = approved_doc.get("modelOriginals", {}).get(card, {})
                if approved_doc.get("approved", {}).get(card) != digest or review.get("sourceSha256") != digest:
                    rec.update(status="pending_review", file=out_name, sha256=digest, reason="기존 원본 검수·승인 절차 대기")
                    state["files"][path] = rec
                    log("DROPBOX_INBOX_CARD_REVIEW_PENDING", card)
                    continue
                if data_blob in known:
                    rec.update(status="already_approved", file=out_name, sha256=digest, reason="동일 승인 원본 보존")
                    state["files"][path] = rec
                    continue
                # 승인 기록만으로 기존 대상의 다른 바이트를 덮어쓰지 않는다.
                # 교체는 기존 원본 승격 등록기만 책임진다.
                target = os.path.join(GAME, "assets", "cardart", out_name)
                if os.path.isfile(target):
                    rec.update(status="pending_review", file=out_name, sha256=digest, reason="기존 원본 승격 등록기 대기")
                    state["files"][path] = rec
                    continue
            # 해전 원형 버튼은 승인된 512px 원본을 자동 인입으로 덮어쓰지 않는다.
            if kind == "Icons" and fn in {"naval_skill.png", "naval_fire.png", "naval_speed.png"}:
                icon = "Menu/" + os.path.splitext(fn)[0]
                target = os.path.join(GAME, "assets", "icons", out_name)
                if os.path.isfile(target):
                    with open(target, "rb") as f:
                        current_digest = hashlib.sha256(f.read()).hexdigest()
                    if digest == current_digest == approved_doc.get("approved", {}).get(icon):
                        rec.update(status="already_approved", file=out_name, sha256=digest, reason="동일 승인 원본 보존")
                    else:
                        rec.update(status="pending_review", file=out_name, sha256=digest, reason="기존 해전 원형 버튼 원본 보존; 정식 교체 검수 대기")
                    state["files"][path] = rec
                    continue
                if approved_doc.get("approved", {}).get(icon) != digest:
                    rec.update(status="pending_review", file=out_name, sha256=digest, reason="해전 원형 버튼 승인 해시 불일치")
                    state["files"][path] = rec
                    continue
            if data_blob in known and not (existing_inbox and known[data_blob] ==
                    os.path.relpath(os.path.join(GAME, "assets", "inbox", kind, out_name), REPO)):
                why = f"중복(이미 {known[data_blob]})"
            else:
                rec.update(status="accepted", file=out_name, sha256=digest)
                if MODEL_NOTES.get(fn):
                    rec["reason"] = MODEL_NOTES[fn] + " (python3 tools/devloop/glb_preview.py all 로 사진·검사표)"
                accepted.append((kind, out_name, data, digest, path, raw_proof, proof_path))
        if why:
            rec.update(status="rejected", reason=why)
            rejected.append((path, why))
        state["files"][path] = rec
    # [등록 전 일괄 검사] 같은 회차 후보끼리도 최종 파일명과 실제 바이트 충돌을 확인한다.
    # 모호한 후보는 모두 보류한다. 임의 선택·원본 이동·등록기 호출은 하지 않는다.
    destinations, digests = {}, {}
    for kind, name, data, digest, path, raw_proof, proof_path in accepted:
        destination = (kind.lower(), name.lower())
        destinations[destination] = destinations.get(destination, 0) + 1
        digests[digest] = digests.get(digest, 0) + 1
    eligible, conflict_count = [], 0
    for row in accepted:
        kind, name, data, digest, path, raw_proof, proof_path = row
        reasons = []
        if destinations[(kind.lower(), name.lower())] > 1:
            reasons.append("BATCH_DESTINATION_CONFLICT")
        if digests[digest] > 1:
            reasons.append("BATCH_DUPLICATE_CONTENT")
        if not reasons:
            eligible.append(row)
            continue
        rec = state["files"][path]
        rec.update(status="pending_batch_conflict", reason="; ".join(reasons))
        conflict_count += 1
        log("DROPBOX_INBOX_BATCH_CONFLICT", path, rec["reason"])
    accepted = eligible
    log(f"DROPBOX_INBOX accepted={len(accepted)} rejected={len(rejected)} pending_batch_conflict={conflict_count}")
    for p, why in rejected:
        log("  거부:", p, "—", why)
    if dry:
        return
    for kind, name, data, digest, path, raw_proof, proof_path in accepted:
        d = os.path.join(GAME, "assets", "inbox", kind)
        os.makedirs(d, exist_ok=True)
        staged_model = os.path.join(d, name)
        staged_proof = staged_model + ".license.json"
        previous_proof = None
        if os.path.lexists(staged_model) or os.path.lexists(staged_proof):
            try:
                approval = json.loads(raw_proof).get("sourceVisualContentReview", {})
                if (kind != "Town" or approval.get("derivedPortModel") is not True
                        or any(os.path.realpath(v) != os.path.abspath(v) for v in (staged_model, staged_proof))):
                    raise ValueError("MODEL_DESTINATION_EXISTS")
                with open(staged_model, "rb") as handle:
                    if handle.read(MAX_MODEL + 1) != data:
                        raise ValueError("MODEL_DESTINATION_EXISTS")
                with open(staged_proof, "rb") as handle:
                    previous_proof = handle.read(MAX_PROOF + 1)
                if hashlib.sha256(previous_proof).hexdigest() != approval["sourceProofSha256"]:
                    raise ValueError("MODEL_DESTINATION_EXISTS")
            except (OSError, ValueError, TypeError, KeyError, AttributeError):
                state["files"][path].update(status="pending_model_proof", reason="MODEL_DESTINATION_EXISTS")
                continue
        else:
            open(staged_model, "wb").write(data)
        if raw_proof is not None:
            with open(os.path.join(d, name + ".license.json"), "wb") as handle:
                handle.write(raw_proof)
        else:
            json.dump({
                "license": "PROJECT_ORIGINAL_ART", "author": "hans1177 (owner)",
                "source": "dropbox:" + path, "sha256": digest,
                "note": "오너 드롭박스 자동 인입(dropbox_inbox.py) — 자동 검사 통과",
            }, open(os.path.join(d, name + ".license.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
        registrar_error = None
        try:
            r = subprocess.run([sys.executable, os.path.join(REPO, "tools", "devloop", "register_asset.py"), GAME, "--kind=" + kind, "--prefix=" + name], capture_output=True, text=True, timeout=180)
            log(r.stdout.strip()[-400:])
        except (OSError, subprocess.TimeoutExpired) as err:
            registrar_error = "REGISTRAR_TIMEOUT" if isinstance(err, subprocess.TimeoutExpired) else "REGISTRAR_START_FAILED"
        if registrar_error or r.returncode != 0 or os.path.exists(staged_model):
            # 재실행 가능한 실패 한 건은 다음 회차로 넘긴다.
            if registrar_error:
                # 실패 시 후속 후보는 계속 처리하되 자동 승인/등록 완료로 표시하지 않는다.
                state["files"][path].update(status="recheck", reason=registrar_error)
            else:
                state["files"][path].update(status="pending_model_proof" if kind in ("People", "Animals") and raw_proof is not None else "rejected", reason="등록기 거부: " + (r.stdout + r.stderr).strip()[-200:])
            if previous_proof is not None:
                if os.path.isfile(staged_model):
                    with open(staged_proof, "wb") as handle:
                        handle.write(previous_proof)
                if not registrar_error:
                    state["files"][path].update(status="pending_model_proof")
            else:
                for f in (name, name + ".license.json"):
                    if os.path.exists(os.path.join(d, f)):
                        os.remove(os.path.join(d, f))
            continue
        if kind == "CardArt" and os.path.splitext(name)[0] in zoology:
            # Staging proves exact bytes/format/rights, not subject or visual approval.
            state["files"][path].update(status="pending_zoology_review", reason="ZOOLOGY_VIBE_VISUAL_REVIEW_REQUIRED")
            log("DROPBOX_INBOX_ZOOLOGY_REVIEW_PENDING", name, digest)
        elif kind == "CardArt":
            approved_doc.setdefault("approved", {})["CardArt/" + os.path.splitext(name)[0]] = digest
        if src.move(path, path.replace(ROOT_FOLDER + "/", ROOT_FOLDER + "/_done/", 1)) and proof_path:
            src.move(proof_path, proof_path.replace(ROOT_FOLDER + "/", ROOT_FOLDER + "/_done/", 1))
    for path, why in rejected:
        src.move(path, path.replace(ROOT_FOLDER + "/", ROOT_FOLDER + "/_rejected/", 1))
    json.dump(approved_doc, open(APPROVED, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    open(APPROVED, "a", encoding="utf-8").write("\n")
    json.dump(state, open(STATE, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    report = os.path.join(GAME, "docs", "assets", "dropbox_inbox_report.md")
    lines = ["# 드롭박스 자동 인입 최근 결과", "", f"갱신: {datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d %H:%M} UTC", ""]
    groups = {}
    pending = {"pending_review", "pending_model_proof", "pending_batch_conflict",
               "pending_zoology_review", "pending_zoology_replacement", "private_archive_only", "recheck"}
    for rec in state["files"].values():
        status, kind = rec.get("status"), rec.get("kind")
        if status not in pending or kind not in IMAGE_KINDS | MODEL_KINDS:
            continue
        reason = str(rec.get("reason") or status)
        code = reason if re.fullmatch(r"[A-Z][A-Z0-9_]{2,80}", reason) else status
        groups[(kind, code)] = groups.get((kind, code), 0) + 1
    if groups:
        lines += ["## 전체 대기·재검사", "", "| 종류 | 차단 사유 | 건수 |", "|---|---|---:|"]
        lines += [f"| {kind} | {reason} | {count} |" for (kind, reason), count in sorted(groups.items())]
        lines += ["", "## 최근 인입 항목", ""]
    rows = sorted(state["files"].items(), key=lambda kv: kv[1].get("at", ""), reverse=True)[:80]
    lines += ["| 시각 | 파일 | 결과 | 이유 |", "|---|---|---|---|"]
    labels = {"accepted": "후보 반입", "rejected": "거부", "pending_review": "검수 대기", "pending_model_proof": "모델 증빙·검수 대기", "private_archive_only": "비공개 보관 전용(등록 제외)", "pending_batch_conflict": "일괄 충돌 검수 대기", "pending_zoology_review": "동물 원화 시각 검수 대기", "pending_zoology_replacement": "동물 원화 교체 보류", "already_approved": "동일 원본 보존", "recheck": "재검사"}
    for p, r in rows:
        lines.append(f"| {r.get('at','')} | `{p}` | {labels.get(r.get('status'), '미확인')} | {r.get('reason','')} |")
    # 내용 변화 없는 정기 회차는 기존 갱신 시각과 파일 바이트를 보존한다.
    previous = []
    if os.path.isfile(report):
        with open(report, encoding="utf-8") as handle:
            previous = handle.read().splitlines()
    if not (len(previous) > 2 and previous[2].startswith("갱신: ") and
            previous[:2] == lines[:2] and previous[3:] == lines[3:]):
        with open(report, "w", encoding="utf-8") as handle:
            handle.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
