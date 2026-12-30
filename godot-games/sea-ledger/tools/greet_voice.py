#!/usr/bin/env python3
"""교역소 상인 인사 녹음 만들기: data/greeting.json 의 인사말을 무료 음성 모델로 읽어 assets/audio/greet/ 에 넣는다.
 열 가지 말 = Supertonic 3(코드 MIT, 모델 OpenRAIL-M: 상업 이용 허용·금지 용도만 지킴) · 중국말 = Kokoro 82M v1.0(Apache-2.0, sherpa-onnx)
 AI 합성 목소리다(ASSET_SOURCES.md 에 밝힌다). 실제 사람을 흉내 내지 않은, 모델에 딸린 기본 목소리만 쓴다.
 python3 tools/greet_voice.py <kokoro 폴더>"""
import json, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)) + "/../"
OUT = HERE + "assets/audio/greet/"
VOICE = json.load(open(HERE + "data/greeting.json"))["voice"]


def save(name, wav, sr):
    wav = np.asarray(wav, dtype=np.float32).reshape(-1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-af",
        "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,loudnorm=I=-17:TP=-2,aecho=0.8:0.5:22:0.12", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "2", OUT + name + ".ogg"], input=wav.tobytes(), check=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    from supertonic import TTS
    tts = TTS(model="supertonic-3", auto_download=True)
    men = [tts.get_voice_style(voice_name=n) for n in ("M2", "F2")]
    import sherpa_onnx
    k = sys.argv[1]
    zh = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
        model=k + "/model.onnx", voices=k + "/voices.bin", tokens=k + "/tokens.txt", data_dir=k + "/espeak-ng-data", dict_dir=k + "/dict", lexicon=k + "/lexicon-us-en.txt," + k + "/lexicon-zh.txt"), num_threads=2)))
    n = 0
    for lang, v in VOICE.items():
        for when in ("morning", "day", "evening"):
            for i, line in enumerate(v[when]):
                for g in (0, 1):
                    if lang == "zh":
                        a = zh.generate(line, sid=(49, 46)[g], speed=0.95)
                        save(f"{lang}_{when}{i}_{g}", a.samples, a.sample_rate)
                    else:
                        w, _ = tts.synthesize(line, voice_style=men[g], lang=lang, total_steps=10, speed=1.0)
                        save(f"{lang}_{when}{i}_{g}", w, 44100)
                    n += 1
    print("녹음", n)


main()
