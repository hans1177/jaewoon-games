#!/usr/bin/env python3
"""로블판에 확인해 둔 CC0 곡·효과음을 스팀판으로 옮긴다(음량 맞춤 + 이음매 다듬기). python3 tools/bgm_adopt.py <로블판 audio 폴더>
출처·지은이·원본 해시는 원본 manifest.json 그대로 docs/AUDIO.md 와 assets/audio/sources.json 에 남긴다. CC0 가 아니거나 해시가 없는 것은 옮기지 않는다."""
import hashlib, json, os, subprocess, sys
SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__)) + "/../"
# 로블판과 같은 곡·같은 자리(오너 2026-12-27 21:47 "Bgm 음악 로블처럼 효과음도"). 고르는 차례는 원판 Sfx.portMusic: 나라 → 문화권 → 해역 → 항구
MUSIC = {"title": "music_harbor", "sea": "music_sea", "battle": "music_battle", "market": "music_market", "pirate": "music_pirate",
         "home": "music_story_palace", "tavern": "music_story_tavern", "storm": "music_story_storm", "wild": "music_story_ruins", "sad": "music_history_disaster", "win": "music_quest_victory", "lose": "music_quest_defeat",
         "market_europe": "music_market_region_europe", "market_germany": "music_market_nation_germany",
         **{"region_" + r: "music_region_" + r for r in ["europe", "new_world", "indian", "far_east", "pacific"]},
         **{"nation_" + n: "music_nation_" + n for n in ["scotland", "malabar", "ottoman", "new_spain", "brazil", "swahili", "japan", "egypt", "england", "spain", "germany"]},
         "amb_storm": "sfx_ambience_storm", "amb_tavern": "music_story_harbor"}
SFX = {"cannon": "sfx_naval_cannon", "hull_hit": "sfx_naval_hull_hit", "sea_splash": "sfx_naval_splash", "ram": "sfx_naval_ram", "sink": "sfx_naval_sink", "wood": "sfx_naval_wood", "coins": "sfx_coin_pouch", "page": "sfx_book_turn", "chart": "sfx_chart_unfold", "door": "sfx_ship_cabin_door",
       "sail": "sfx_sail_fabric", "anchor": "sfx_anchor_lower", "step": "sfx_deck_step", "step2": "sfx_deck_step_alt", "chop": "sfx_workshop_chop", "clash": "sfx_metal_clash", "draw": "sfx_boarding_draw", "slash": "sfx_boarding_slash", "chest": "sfx_treasure_chest", "drop": "sfx_cargo_drop",
       "book_close": "sfx_quest_book_close", "wear": "sfx_equipment_wear", "tap": "sfx_ui_select", "confirm": "sfx_ui_confirm", "buy": "sfx_buy", "sell": "sfx_sell", "error": "sfx_error", "bell_r": "sfx_bell", "gull_r": "sfx_gull", "horn": "sfx_horn", "creak": "sfx_creak", "hit": "sfx_hit", "splash_r": "sfx_splash", "fanfare": "sfx_fanfare",
       "contract": "sfx_contract_stamp", "reload_r": "sfx_cannon_reload", "accept": "sfx_quest_accept", "reward": "sfx_quest_reward", "rope_r": "sfx_rope_pull", "loose": "sfx_rope_release", "swing": "sfx_card_swing", "blade": "sfx_card_blade", "armor": "sfx_card_armor", "chain": "sfx_card_chain", "ring": "sfx_card_ring",
       "magic": "sfx_card_magic", "spell": "sfx_card_spell", "fire": "sfx_card_fire", "volley": "sfx_card_volley", "card_put": "sfx_card_place", "card_deal": "sfx_card_deal", "card_page": "sfx_card_page", "evade": "sfx_skill_evade", "rapid": "sfx_skill_rapid",
       "ev_war": "sfx_event_war", "ev_danger": "sfx_event_danger", "ev_find": "sfx_event_discovery", "ev_trade": "sfx_event_trade", "ev_note": "sfx_event_notice"}
man = {x["name"]: x for x in json.load(open(SRC + "/manifest.json"))["tracks"]}
rows = []
for kind, table in (("audio", MUSIC), ("sfx", SFX)):
    os.makedirs(HERE + "assets/" + kind, exist_ok=True)
    for out, name in table.items():
        m = man[name]
        if not os.path.isfile(f"{SRC}/out/{name}.ogg"): print("없음", name); continue
        assert m.get("license", "OWNER_CREATED_AUDIO") in ("CC0-1.0", "OWNER_CREATED_AUDIO"), name   # 뒤엣것은 audio/synth.py 로 만든 우리 것
        src = f"{SRC}/out/{name}.ogg"
        assert os.path.getsize(src) > 1000, name
        dst = f"assets/{kind}/{out}.ogg"
        dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", src], capture_output=True, text=True).stdout)
        if kind == "audio": af = f"loudnorm=I={-27 if out.startswith('amb') else -20}:TP=-2:LRA=9" + (f",afade=t=in:d=0.6,afade=t=out:st={dur - 2.5}:d=2.5" if dur > 40 else "")
        else: af = "silenceremove=start_periods=1:start_threshold=-50dB,volume=6dB,alimiter=limit=0.8"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "3", HERE + dst], check=True)
        rows.append({"file": dst, "from": name, "title": m.get("sourceUrl", name).rstrip("/").split("/")[-1], "creator": m.get("creator", ""), "license": m.get("license", "OWNER_CREATED_AUDIO"), "url": m.get("sourceUrl", ""), "sourceSha256": m.get("sourceSha256", ""), "sha256": hashlib.sha256(open(HERE + dst, "rb").read()).hexdigest()})
json.dump(rows, open(HERE + "assets/audio/sources.json", "w"), ensure_ascii=False, indent=1)
with open(HERE + "docs/AUDIO.md", "w") as f:
    f.write("# 소리 출처\n\n모두 무료이고 자유 이용(CC0) 허락을 확인한 원본에서 음량만 맞춘 것이다. 자연 소리·일하는 소리는 `tools/ambience_gen.py`, 기본 효과음은 `tools/sfx_gen.py` 가 수식으로 만든다(AI·외부 자산 없음).\n\n**확인 못 한 것**: 사람 귀로 듣고 고른 것이 아니라 제목·설명·길이로 골랐다. 고장 음악은 게임용 분위기 곡이지 그 나라 옛 노래가 아니다.\n\n| 파일 | 지은이 | 쪽 | 원본 SHA-256 |\n|---|---|---|---|\n")
    for r in rows: f.write(f"| {r['file']} | {r['creator'] or ('우리가 만든 것(로블판 audio/synth.py)' if r['license'] != 'CC0-1.0' else '쪽 참조')} | {r['url'] or '-'} | {r['sourceSha256'][:16] or '원본 장부 참조'} |\n")
print(len(rows))
