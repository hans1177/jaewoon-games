"""설치 용량 줄이기: 이미 손실 압축된 그림(webp·jpg)을 고도가 무손실로 다시 부풀려 담지 않게 한다. 여러 번 돌려도 같다."""
import glob, re, os
n = 0
for f in glob.glob("assets/**/*.import", recursive=True):
    src = f[:-7]; s = open(f, encoding="utf-8").read(); o = s
    if src.endswith((".webp", ".jpg", ".jpeg")) and "compress/mode=0" in s:
        data = re.search(r"(_n|_nor|_normal|roughness|/m\d)\.\w+$", src)   # 방향·지도 자료는 더 곱게
        s = s.replace("compress/mode=0", "compress/mode=1")
        s = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=%s" % ("0.95" if data else "0.86"), s)
    if s != o: open(f, "w", encoding="utf-8").write(s); n += 1
print("바꾼 설정", n)
