#!/usr/bin/env python3
"""Original procedural, non-musical game foley preview. No recordings/models."""
import argparse
import hashlib
import json
import math
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 48000
SEED = 20270103
RNG = np.random.default_rng(SEED)

def noise(n, lo, hi):
    raw = RNG.standard_normal(n)
    if lo <= 0:
        sos = butter(2, hi, btype="lowpass", fs=RATE, output="sos")
    else:
        sos = butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    a = sosfilt(sos, raw)
    return a / max(np.std(a), 1e-9)

def env(t, attack=.003, decay=.06):
    return np.minimum(1, t / attack) ** 2 * np.exp(-t / decay)

def soft(t, attack=.07, decay=.15):
    return np.minimum(1, t / attack) ** 2 * np.exp(-t / decay)

def time(n):
    return np.arange(n) / RATE

def layer(y, start, signal, gain=1.0):
    i = round(start * RATE)
    length = min(len(signal), len(y) - i)
    if length > 0:
        y[i:i + length] += gain * signal[:length]

def band_burst(seconds, lo, hi, attack, decay):
    n = round(seconds * RATE); t = time(n)
    return noise(n, lo, hi) * env(t, attack, decay)

def thump(seconds=.18, f=104, decay=.04):
    n = round(seconds * RATE); t = time(n)
    phase = 2 * math.pi * (f*t + 45*.03*(1-np.exp(-t/.03)))
    return .7 * np.sin(phase) * env(t,.005,decay)+.22*band_burst(seconds,38,200,.002,.055)

def metal(seconds=.22, glass=False):
    n=round(seconds*RATE); t=time(n); out=np.zeros(n)
    modes=[(735,.08,.25),(1179,.06,.22),(1963,.045,.20),(3215,.035,.15),(4874,.025,.10),(6791,.019,.06)] if not glass else [(1492,.07,.13),(2378,.10,.23),(3893,.082,.23),(5473,.058,.19),(7728,.031,.10)]
    for f,d,g in modes:
        f *= RNG.uniform(.96,1.04)
        out += g*np.sin(2*np.pi*f*t+RNG.uniform(0,2*np.pi))*env(t,.0015,d)
    return out+.15*band_burst(seconds,1300,10000,.0012,.018)

def grit(seconds, lo=140, hi=3600, bursts=13):
    n=round(seconds*RATE); out=np.zeros(n)
    for start in np.linspace(0,seconds*.8,bursts):
        layer(out, max(0,start+RNG.uniform(-.008,.008)), band_burst(.045,lo,hi,.001,.012), RNG.uniform(.06,.22))
    return out

def metal_hit():
    y=np.zeros(round(.27*RATE))
    layer(y,0,band_burst(.24,550,6700,.012,.045),.15)
    layer(y,.025,metal(.23),.87)
    layer(y,.026,thump(.18,105,.032),.55)
    layer(y,.04,band_burst(.16,250,1600,.003,.051),.19)
    layer(y,.073,band_burst(.12,2200,7800,.002,.022),.11)
    return y

def ranged_hit():
    y=np.zeros(round(.24*RATE))
    layer(y,0,band_burst(.12,1400,8500,.012,.022),.15)
    layer(y,.028,band_burst(.12,410,5600,.0015,.027),.42)
    layer(y,.031,thump(.135,136,.033),.37)
    layer(y,.041,metal(.16),.25)
    return y

def charge_hit():
    y=np.zeros(round(.38*RATE))
    layer(y,0,thump(.18,68,.06),.33)
    layer(y,.018,band_burst(.22,130,2400,.025,.058),.22)
    layer(y,.077,thump(.23,78,.047),.73)
    layer(y,.086,metal(.25),.56)
    layer(y,.098,grit(.20,105,2200,5),.40)
    return y

def bless():
    y=np.zeros(round(.53*RATE)); n=len(y); t=time(n)
    y+=.14*noise(n,500,7800)*soft(t,.075,.19)
    layer(y,.057,metal(.40,True),.47)
    layer(y,.07,band_burst(.41,190,970,.025,.14),.25)
    layer(y,.18,band_burst(.30,3600,9500,.02,.10),.13)
    return y

def order():
    y=np.zeros(round(.38*RATE))
    layer(y,0,band_burst(.23,160,4500,.029,.064),.34)
    layer(y,.066,band_burst(.18,450,9500,.002,.029),.38)
    layer(y,.083,thump(.22,93,.05),.43)
    layer(y,.086,metal(.22),.36)
    return y

def fire():
    y=np.zeros(round(.49*RATE)); n=len(y); t=time(n)
    y+=noise(n,75,400)*soft(t,.03,.18)*.40
    y+=noise(n,500,7500)*soft(t,.028,.105)*.49
    layer(y,.018,thump(.27,65,.055),.55)
    layer(y,.035,grit(.39,900,9000,16),.37)
    return y

def cleanse():
    y=np.zeros(round(.45*RATE)); n=len(y); t=time(n)
    y+=noise(n,450,9200)*soft(t,.085,.13)*.28
    layer(y,.084,metal(.30,True),.21)
    layer(y,.11,band_burst(.29,2200,9500,.035,.075),.30)
    return y

def revive():
    y=np.zeros(round(.58*RATE)); n=len(y); t=time(n)
    y+=noise(n,60,480)*soft(t,.10,.27)*.42
    layer(y,.021,grit(.49,180,3200,18),.65)
    layer(y,.131,thump(.30,75,.065),.46)
    layer(y,.18,band_burst(.36,280,4800,.08,.105),.25)
    return y

def mist():
    y=np.zeros(round(.60*RATE)); n=len(y); t=time(n)
    y+=noise(n,60,510)*soft(t,.12,.24)*.41
    y+=noise(n,380,2300)*soft(t,.13,.23)*.22
    y+=noise(n,3000,7400)*soft(t,.08,.14)*.10
    layer(y,.06,grit(.49,450,2900,8),.32)
    return y

def heal():
    y=np.zeros(round(.32*RATE)); n=len(y); t=time(n)
    y+=noise(n,750,6300)*soft(t,.037,.10)*.19
    layer(y,.035,metal(.25,True),.20)
    layer(y,.066,band_burst(.20,1500,8200,.02,.068),.16)
    return y

SOUNDS = {
    "metal_hit": metal_hit,
    "ranged_hit": ranged_hit,
    "charge_hit": charge_hit,
    "bless": bless, "order": order, "fire": fire, "cleanse": cleanse,
    "revive": revive, "mist": mist, "heal": heal,
}
def main():
    p=argparse.ArgumentParser(); p.add_argument("out", type=Path); args=p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    report={"status":"ORIGINAL_PROCEDURAL_NON_MUSICAL_SFX_REVIEW_ONLY","source":"Original DSP. No samples, speech, music, external game audio or model.", "seed":SEED,"sample_rate":RATE,"numpy":np.__version__,"sounds":{}}
    with tempfile.TemporaryDirectory() as d:
        for key,gen in SOUNDS.items():
            y=gen()
            # DC rejection, soft saturation, gentle onset and tail. Peak max .66.
            y=sosfilt(butter(2,35,btype="highpass",fs=RATE,output="sos"),y)
            y=np.tanh(y*1.45)
            y*=.66/max(float(np.max(np.abs(y))),.66)
            fade=min(round(.008*RATE),len(y)//2)
            y[:fade]*=np.linspace(0,1,fade); y[-fade:]*=np.linspace(1,0,fade)
            pcm=np.rint(y*32767).astype("<i2")
            src=Path(d)/(key+".wav"); dst=args.out/(key+".ogg")
            with wave.open(str(src),"wb") as out:
                out.setparams((1,2,RATE,len(pcm),"NONE","not compressed"))
                out.writeframes(pcm.tobytes())
            subprocess.run(["ffmpeg","-v","error","-y","-i",str(src),"-map_metadata","-1","-c:a","libvorbis","-q:a","5",str(dst)],check=True)
            # Decode actual target output to confirm all samples are valid and unclipped.
            data=subprocess.check_output(["ffmpeg","-v","error","-i",str(dst),"-f","f32le","-acodec","pcm_f32le","-"])
            decoded=np.frombuffer(data,dtype="<f4")
            assert len(decoded)>0 and float(np.max(np.abs(decoded)))<1
            report["sounds"][key]={"duration_seconds":round(len(y)/RATE,3),"decoded_samples":len(decoded),"decoded_peak":round(float(np.max(np.abs(decoded))),5),"decoded_rms":round(float(np.sqrt(np.mean(decoded**2))),5),"sha256":hashlib.sha256(dst.read_bytes()).hexdigest(),"bytes":dst.stat().st_size}
    (args.out/"receipt.json").write_text(json.dumps(report, indent=2)+"\n")
    print(json.dumps(report,indent=2))
if __name__=="__main__":main()
