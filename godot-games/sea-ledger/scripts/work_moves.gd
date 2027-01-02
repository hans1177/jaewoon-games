extends "res://scripts/easy_body.gd"
## 일하는 몸(움직임 엔진): 도구 끝이 지나갈 길을 적어 두면 두 손·허리·무릎·발이 따라온다.
## 녹화본은 선 자세만 쓰고 나머지는 매 순간 푼다. 사람마다 빠르기가 다르고, 한참 일하면 허리를 펴고 숨을 고른다.
## 좌표는 몸 기준: x 왼쪽 +, y 위, z 앞. 시각은 한 바퀴를 1 로 본다.
##  len 한 바퀴(초) · hit 닿는 때 · tip 도구 끝 길 · top 도구 뒤끝(자루 위쪽) 길 · tool [손잡이 0점에서 끝까지, 오른손 자리, 왼손 자리] · l 왼손 따로 둘 자리
##  hip 골반 옮김 · bend (앞숙임, 비틀기, 기울기) · foot [왼발, 오른발] · once 한 번만
const JOBS := {
	"hammer": {"len": 1.15, "hit": 0.62, "tool": [0.235, 0.0, 0.0], "aim": Vector3(-0.02, 0.80, 0.60),
		"tip": [[0.0, Vector3(-0.05, 0.22, -0.05)], [0.24, Vector3(-0.20, 0.72, -0.34)], [0.46, Vector3(-0.24, 0.78, -0.62)], [0.62, Vector3.ZERO], [0.72, Vector3(-0.02, 0.09, -0.03)]],
		"top": [[0.0, Vector3(-0.15, 0.12, -0.27)], [0.24, Vector3(-0.25, 0.52, -0.44)], [0.46, Vector3(-0.24, 0.60, -0.50)], [0.62, Vector3(-0.10, 0.07, -0.21)], [0.72, Vector3(-0.12, 0.09, -0.22)]],
		"l": [Vector3(0.17, 0.045, -0.13), Vector3(-0.55, -0.32, 0.75), Vector3(-0.1, -1, -0.3)],
		"hip": [[0.0, Vector3(0, -0.05, -0.05)], [0.46, Vector3(-0.03, -0.03, -0.06)], [0.62, Vector3(0.02, -0.09, -0.03)]], "bend": [[0.0, Vector3(0.40, 0, 0)], [0.46, Vector3(0.24, -0.42, -0.06)], [0.62, Vector3(0.52, 0.22, 0.03)], [0.76, Vector3(0.45, 0.10, 0)]], "foot": [Vector3(0.17, 0, 0.12), Vector3(-0.17, 0, -0.14)]},
	"saw": {"len": 1.3, "hit": 0.02, "tool": [0.58, 0.0, 0.0], "aim": Vector3(-0.12, 0.74, 0.62),
		"tip": [[0.0, Vector3(-0.02, -0.10, 0.22)], [0.44, Vector3(-0.02, 0.06, -0.08)], [0.52, Vector3(-0.02, 0.06, -0.09)]], "top": [[0.0, Vector3(-0.05, 0.28, -0.22)], [0.44, Vector3(-0.06, 0.42, -0.52)], [0.52, Vector3(-0.06, 0.42, -0.53)]],
		"l": [Vector3(0.30, 0.05, 0.0), Vector3(-0.35, -0.25, 0.9), Vector3(0, -1, -0.2)],
		"hip": [[0.0, Vector3(0.02, -0.08, 0.0)], [0.48, Vector3(-0.02, -0.07, -0.08)]], "bend": [[0.0, Vector3(0.62, 0.24, 0.04)], [0.48, Vector3(0.46, -0.30, -0.02)]], "foot": [Vector3(0.18, 0, 0.20), Vector3(-0.18, 0, -0.20)]},
	"sweep": {"len": 1.9, "hit": 0.2, "tool": [1.23, 0.0, 0.46], "out": -1.0, "aim": Vector3(0, 0.03, 0.72),
		"tip": [[0.0, Vector3(-0.52, 0.0, -0.10)], [0.42, Vector3(0.44, 0.0, 0.02)], [0.55, Vector3(0.54, 0.12, 0.02)], [0.86, Vector3(-0.50, 0.14, -0.12)]], "top": [[0.0, Vector3(-0.02, 1.22, -0.52)], [0.42, Vector3(-0.14, 1.20, -0.46)], [0.86, Vector3(-0.04, 1.28, -0.52)]],
		"hip": [[0.0, Vector3(-0.05, -0.05, -0.02)], [0.45, Vector3(0.05, -0.06, 0.0)]], "bend": [[0.0, Vector3(0.36, -0.36, -0.05)], [0.45, Vector3(0.42, 0.34, 0.05)]], "foot": [Vector3(0.19, 0, 0.13), Vector3(-0.17, 0, -0.12)]},
	"dig": {"len": 3.1, "hit": 0.14, "cross": true, "size": 0.85, "tool": [0.75, -0.387, 0.0], "aim": Vector3(0.02, 0.0, 0.66),
		"tip": [[0.0, Vector3(0, 0.22, 0)], [0.14, Vector3(0, -0.02, 0)], [0.24, Vector3(0, -0.17, 0.01)], [0.38, Vector3(0, -0.10, 0.03)], [0.52, Vector3(-0.02, 0.30, 0.18)], [0.66, Vector3(0.46, 0.50, 0.16)], [0.74, Vector3(0.52, 0.34, 0.10)]],
		"top": [[0.0, Vector3(-0.10, 1.28, -0.36)], [0.14, Vector3(-0.10, 1.08, -0.34)], [0.24, Vector3(-0.10, 0.92, -0.34)], [0.38, Vector3(-0.16, 0.80, -0.56)], [0.52, Vector3(-0.20, 0.92, -0.58)], [0.66, Vector3(-0.30, 0.98, -0.46)], [0.74, Vector3(-0.26, 1.06, -0.40)]],
		"hip": [[0.0, Vector3(0, -0.03, -0.04)], [0.24, Vector3(0, -0.14, 0.02)], [0.38, Vector3(0, -0.22, -0.08)], [0.52, Vector3(0, -0.10, -0.05)], [0.66, Vector3(0.05, -0.05, 0)]], "bend": [[0.0, Vector3(0.28, 0, 0)], [0.24, Vector3(0.56, 0.05, 0)], [0.38, Vector3(0.62, 0, 0)], [0.52, Vector3(0.40, 0, 0)], [0.66, Vector3(0.24, 0.45, 0.05)]], "foot": [Vector3(0.20, 0, 0.20), Vector3(-0.19, 0, -0.10)]},
	"chop": {"len": 2.4, "hit": 0.54, "tool": [0.54, 0.0, -0.10], "aim": Vector3(0, 0.52, 0.74),
		"tip": [[0.0, Vector3(-0.02, 0.10, -0.04)], [0.22, Vector3(-0.30, 0.72, -0.40)], [0.42, Vector3(-0.10, 1.34, -0.98)], [0.54, Vector3.ZERO], [0.66, Vector3(0, 0.02, 0)]], "top": [[0.0, Vector3(0.02, 0.36, -0.48)], [0.22, Vector3(-0.02, 0.56, -0.44)], [0.42, Vector3(0.0, 1.16, -0.52)], [0.54, Vector3(0.01, 0.34, -0.46)], [0.66, Vector3(0.01, 0.34, -0.46)]],
		"slide": [[0.0, Vector3(0.10, 0, 0)], [0.24, Vector3(0.34, 0, 0)], [0.44, Vector3(0.10, 0, 0)], [0.54, Vector3(0.02, 0, 0)]],
		"hip": [[0.0, Vector3(0, -0.05, -0.05)], [0.42, Vector3(0, 0.02, 0.03)], [0.54, Vector3(0, -0.20, -0.10)], [0.7, Vector3(0, -0.14, -0.07)]], "bend": [[0.0, Vector3(0.38, 0, 0)], [0.22, Vector3(0.16, -0.30, 0)], [0.42, Vector3(-0.20, 0, 0)], [0.54, Vector3(0.66, 0.04, 0)], [0.7, Vector3(0.56, 0, 0)]], "foot": [Vector3(0.23, 0, 0.06), Vector3(-0.23, 0, 0.0)]},
	"rope": {"len": 1.7, "hit": 0.1, "aim": Vector3(0, 1.0, 0.4),
		"r": [[0.0, Vector3(-0.05, 0.10, 0.26)], [0.52, Vector3(-0.08, -0.02, -0.18)], [0.62, Vector3(-0.15, 0.03, -0.12)], [0.86, Vector3(-0.12, 0.15, 0.20)]],
		"hip": [[0.0, Vector3(0, -0.12, -0.10)], [0.25, Vector3(0, -0.15, -0.17)], [0.5, Vector3(0, -0.12, -0.10)], [0.75, Vector3(0, -0.15, -0.17)]], "bend": [[0.0, Vector3(0.12, 0.30, 0)], [0.25, Vector3(-0.08, 0.0, 0)], [0.5, Vector3(0.12, -0.30, 0)], [0.75, Vector3(-0.08, 0.0, 0)]], "foot": [Vector3(0.17, 0, 0.32), Vector3(-0.18, 0, -0.16)]},
	"fish_reel": {"len": 5.2, "hit": 0.5, "tool": [2.4, 0.0, -0.24], "aim": Vector3(-0.08, 1.04, 0.30), "from_top": true,
		"tip": [[0.0, Vector3(0.0, 0.46, 0.89)], [0.3, Vector3(0.05, 0.52, 0.85)], [0.42, Vector3(0.0, 0.66, 0.75)], [0.55, Vector3(-0.03, 0.50, 0.86)], [0.8, Vector3(0.03, 0.44, 0.90)]], "top": [[0.0, Vector3.ZERO], [0.42, Vector3(0, 0.05, -0.05)], [0.55, Vector3(0, 0.01, 0)]],
		"hip": [[0.0, Vector3(0.03, -0.02, 0)], [0.42, Vector3(0.0, -0.03, -0.05)], [0.8, Vector3(-0.02, -0.02, 0)]], "bend": [[0.0, Vector3(0.05, 0.05, 0)], [0.42, Vector3(-0.08, 0, 0)], [0.8, Vector3(0.07, -0.06, 0)]], "foot": [Vector3(0.18, 0, 0.14), Vector3(-0.18, 0, -0.08)]},
	"fish_cast": {"len": 1.6, "hit": 0.60, "once": true, "tool": [2.4, 0.0, -0.24], "aim": Vector3(-0.10, 1.10, 0.28), "from_top": true,
		"tip": [[0.0, Vector3(0.0, 0.5, 0.86)], [0.34, Vector3(-0.12, 0.90, -0.42)], [0.44, Vector3(-0.12, 0.80, -0.58)], [0.60, Vector3(0, 0.55, 0.83)], [0.70, Vector3(0, 0.30, 0.95)], [1.0, Vector3(0.0, 0.46, 0.89)]], "top": [[0.0, Vector3.ZERO], [0.40, Vector3(-0.06, 0.38, -0.22)], [0.60, Vector3(0.02, 0.20, 0.14)], [1.0, Vector3(0.02, -0.06, 0.02)]],
		"hip": [[0.0, Vector3.ZERO], [0.40, Vector3(-0.05, -0.04, -0.07)], [0.62, Vector3(0.03, -0.05, 0.07)], [1.0, Vector3(0.03, -0.02, 0)]], "bend": [[0.0, Vector3.ZERO], [0.40, Vector3(-0.14, -0.40, 0)], [0.62, Vector3(0.16, 0.20, 0)], [1.0, Vector3(0.05, 0.05, 0)]], "foot": [Vector3(0.18, 0, 0.20), Vector3(-0.18, 0, -0.14)]},
	"pickup": {"len": 1.55, "hit": 0.42, "once": true, "aim": Vector3(0, 0.30, 0.46), "both": true,
		"r": [[0.0, Vector3(-0.24, 0.56, -0.30)], [0.36, Vector3(-0.24, 0.04, 0.02)], [0.50, Vector3(-0.215, 0.02, 0.0)], [1.0, Vector3(-0.215, 0.78, -0.10)]],
		"hip": [[0.0, Vector3.ZERO], [0.36, Vector3(0, -0.44, -0.16)], [0.52, Vector3(0, -0.42, -0.14)], [1.0, Vector3(0, -0.02, -0.03)]], "bend": [[0.0, Vector3.ZERO], [0.36, Vector3(0.82, 0, 0)], [0.55, Vector3(0.66, 0, 0)], [1.0, Vector3(-0.05, 0, 0)]], "foot": [Vector3(0.20, 0, 0.08), Vector3(-0.20, 0, -0.04)]},
}
## 맨손 일: [한 바퀴 초, 닿을 곳, 오른손 길, 왼손 길 또는 "same"(같이) · "swap"(번갈아), 오른손 모양, 왼손 모양, 앞숙임 길, 덧붙임]
## 손 모양: down 손바닥 아래 · in 안쪽 · up 위 · pen 붓 쥠 · high 손 들기 · pray 합장
const HANDS := {
	"knead": [1.3, Vector3(0, 0.90, 0.44), [[0, -0.09, 0.06, -0.06], [0.45, -0.07, 0.0, 0.14], [0.6, -0.07, 0.01, 0.13]], "same", "down", "down", [[0, 0.30, 0, 0], [0.5, 0.50, 0, 0]], {}],
	"scrub": [0.95, Vector3(0, 0.44, 0.52), [[0, -0.16, 0.0, -0.06], [0.25, -0.05, 0.0, 0.04], [0.5, 0.05, 0.0, -0.02], [0.75, -0.06, 0.0, -0.12]], [[0, 0.20, 0.01, -0.02]], "down", "down", [[0, 0.58, 0.10, 0], [0.5, 0.60, -0.10, 0]], {"hip": Vector3(0, -0.40, -0.16)}],
	"stir": [1.7, Vector3(0, 1.02, 0.42), [[0, -0.12, 0.06, 0.0], [0.25, -0.03, 0.06, 0.09], [0.5, 0.06, 0.06, 0.0], [0.75, -0.03, 0.06, -0.09]], [[0, 0.24, -0.06, -0.12]], "down", "down", [[0, 0.22, 0.06, 0], [0.5, 0.24, -0.06, 0]], {"prop": "ladle"}],
	"write": [2.6, Vector3(0, 1.10, 0.33), [[0, -0.05, 0.035, 0.04], [0.10, -0.04, 0.045, 0.06], [0.20, -0.02, 0.035, 0.03], [0.30, 0.0, 0.045, 0.05], [0.42, 0.02, 0.035, 0.03], [0.55, 0.05, 0.04, 0.05], [0.70, 0.02, 0.08, 0.02], [0.85, -0.10, 0.07, 0.0]], [[0, 0.09, -0.02, 0.0], [0.5, 0.09, -0.015, 0.0]], "pen", "up", [[0, 0.14, 0, 0], [0.5, 0.16, 0, 0]], {"prop": "book"}],
	"read": [6.0, Vector3(0, 1.12, 0.32), [[0, -0.13, -0.01, 0.0], [0.62, -0.13, -0.01, 0.0], [0.70, -0.05, 0.08, 0.02], [0.78, 0.08, 0.07, 0.0], [0.88, -0.13, 0.0, 0.0]], [[0, 0.09, -0.02, 0.0]], "up", "up", [[0, 0.08, 0.03, 0], [0.5, 0.11, -0.03, 0]], {"prop": "book"}],
	"count": [1.5, Vector3(0, 1.04, 0.34), [[0, -0.16, -0.04, 0.06], [0.30, 0.02, 0.05, 0.0], [0.42, 0.04, 0.035, 0.0], [0.60, -0.05, 0.08, 0.04], [0.85, -0.16, -0.03, 0.07]], [[0, 0.09, 0.0, 0.0]], "pen", "up", [[0, 0.16, 0, 0]], {}],
	"polish": [0.9, Vector3(0, 1.02, 0.36), [[0, -0.03, 0.03, 0.05], [0.25, 0.04, 0.05, 0.0], [0.5, 0.0, 0.02, -0.05], [0.75, -0.06, 0.02, 0.0]], [[0, 0.09, -0.01, 0.0], [0.5, 0.085, 0.0, 0.01]], "down", "up", [[0, 0.24, 0.02, 0], [0.5, 0.26, -0.02, 0]], {}],
	"carve": [1.1, Vector3(0, 0.98, 0.40), [[0, -0.12, 0.05, -0.07], [0.40, -0.02, 0.03, 0.09], [0.55, -0.01, 0.05, 0.10]], [[0, 0.12, 0.0, 0.03]], "in", "down", [[0, 0.28, -0.06, 0], [0.45, 0.34, 0.06, 0]], {}],
	"sew": [2.0, Vector3(0, 1.06, 0.33), [[0, 0.02, 0.0, 0.02], [0.14, 0.02, 0.03, 0.0], [0.45, -0.26, 0.14, 0.02], [0.60, -0.26, 0.12, 0.03], [0.88, -0.02, -0.02, 0.03]], [[0, 0.08, -0.01, 0.0], [0.45, 0.10, -0.02, -0.01]], "pen", "up", [[0, 0.20, 0, 0], [0.45, 0.16, -0.05, 0]], {"prop": "cloth"}],
	"knit": [1.3, Vector3(0, 1.02, 0.34), [[0, -0.06, 0.0, 0.0], [0.3, -0.02, 0.05, 0.04], [0.6, -0.13, 0.04, 0.0]], "swap", "pen", "pen", [[0, 0.18, 0.03, 0], [0.5, 0.18, -0.03, 0]], {}],
	"offer": [4.2, Vector3(0, 1.06, 0.40), [[0, -0.12, -0.06, -0.08], [0.22, -0.08, 0.05, 0.16], [0.55, -0.09, 0.04, 0.17], [0.75, -0.14, -0.05, -0.06]], [[0, 0.14, -0.10, -0.12], [0.3, 0.12, -0.02, -0.02], [0.6, 0.12, -0.02, -0.02], [0.8, 0.14, -0.10, -0.12]], "up", "up", [[0, 0.02, 0, 0], [0.3, 0.14, 0.12, 0], [0.55, 0.12, 0.1, 0]], {"far": true}],
	"wave": [1.2, Vector3(0, 1.62, 0.16), [[0, -0.40, 0.0, 0.0], [0.5, -0.20, 0.03, 0.02]], [[0, 0.27, -0.80, -0.10]], "high", "side", [[0, -0.03, -0.06, 0.04], [0.5, -0.03, 0.02, 0.0]], {"far": true}],
	"point": [4.0, Vector3(0, 1.32, 0.52), [[0, -0.16, -0.22, -0.28], [0.18, -0.16, 0.02, 0.02], [0.45, -0.06, 0.04, 0.03], [0.62, -0.20, 0.02, 0.02], [0.82, -0.18, -0.26, -0.30]], [[0, 0.26, -0.34, -0.48]], "out", "side", [[0, 0.02, 0, 0], [0.2, 0.04, 0.20, 0], [0.6, 0.04, 0.10, 0]], {"far": true}],
	"inspect": [4.4, Vector3(0, 1.22, 0.30), [[0, -0.05, -0.04, 0.0], [0.3, -0.06, 0.06, -0.02], [0.55, -0.02, 0.04, 0.03], [0.8, -0.08, -0.02, 0.02]], [[0, 0.06, -0.06, 0.0], [0.4, 0.05, 0.02, -0.01], [0.7, 0.08, -0.03, 0.02]], "in", "up", [[0, 0.12, 0.05, 0], [0.5, 0.18, -0.05, 0.04]], {}],
	"bell": [2.2, Vector3(0, 1.36, 0.36), [[0, -0.04, 0.30, 0.02], [0.38, -0.04, -0.26, -0.04], [0.52, -0.04, -0.24, -0.04], [0.9, -0.04, 0.30, 0.02]], [[0, 0.04, 0.16, 0.0], [0.38, 0.04, -0.40, -0.04], [0.52, 0.04, -0.38, -0.04], [0.9, 0.04, 0.16, 0.0]], "grab", "grab", [[0, -0.10, 0, 0], [0.4, 0.26, 0, 0], [0.55, 0.24, 0, 0]], {"far": true, "hips": [[0, 0, 0.0, 0], [0.4, 0, -0.14, -0.05], [0.55, 0, -0.13, -0.05]]}],
	"plane": [1.6, Vector3(0, 0.90, 0.46), [[0, -0.05, 0.03, -0.16], [0.45, -0.05, 0.02, 0.20], [0.60, -0.05, 0.06, 0.17]], [[0, 0.05, 0.03, 0.0], [0.45, 0.05, 0.02, 0.36], [0.60, 0.05, 0.06, 0.33]], "down", "down", [[0, 0.30, -0.12, 0], [0.5, 0.60, 0.08, 0]], {"hips": [[0, 0, -0.06, -0.10], [0.5, 0, -0.08, 0.06]]}],
	"fold": [3.0, Vector3(0, 1.04, 0.38), [[0, -0.30, 0.06, 0.02], [0.35, -0.04, 0.10, 0.02], [0.50, -0.06, 0.0, 0.0], [0.75, -0.14, -0.08, 0.04]], "same", "in", "in", [[0, 0.12, 0, 0], [0.5, 0.24, 0, 0], [0.8, 0.30, 0, 0]], {}],
	"pray": [7.0, Vector3(0, 1.20, 0.22), [[0, -0.022, 0.0, 0.0], [0.5, -0.022, 0.015, 0.01]], "same", "pray", "pray", [[0, 0.16, 0, 0], [0.4, 0.30, 0, 0], [0.7, 0.26, 0, 0]], {}],
	"water": [3.6, Vector3(0, 0.92, 0.42), [[0, -0.12, -0.02, -0.04], [0.30, -0.12, 0.14, 0.05], [0.60, -0.12, 0.13, 0.08], [0.85, -0.12, -0.02, -0.03]], [[0, 0.12, -0.06, 0.0], [0.30, 0.12, 0.20, -0.02], [0.60, 0.12, 0.22, -0.02], [0.85, 0.12, -0.06, 0.0]], "in", "in", [[0, 0.20, 0, 0], [0.45, 0.10, 0.05, 0]], {"prop": "jar"}],
	"weigh": [3.4, Vector3(0, 1.08, 0.36), [[0, -0.17, 0.04, 0.0], [0.5, -0.17, -0.05, 0.02]], "swap", "up", "up", [[0, 0.08, 0.05, 0.03], [0.5, 0.08, -0.05, -0.03]], {}],
	"clap": [0.62, Vector3(0, 1.18, 0.32), [[0, -0.02, 0.0, 0.0], [0.45, -0.17, 0.02, -0.01]], "same", "in", "in", [[0, 0.02, 0.03, 0], [0.5, 0.0, -0.03, 0]], {"far": true}],
	"sow": [1.7, Vector3(0, 1.02, 0.36), [[0, 0.12, -0.04, -0.10], [0.20, 0.10, -0.02, -0.06], [0.50, -0.42, 0.10, 0.02], [0.62, -0.46, 0.06, -0.06]], [[0, 0.17, -0.06, -0.12]], "down", "up", [[0, 0.16, 0.22, 0], [0.5, 0.14, -0.28, 0]], {"far": true, "prop": "sack"}],
	"harvest": [2.4, Vector3(0, 0.36, 0.48), [[0, -0.10, 0.0, 0.0], [0.14, -0.06, -0.02, 0.06], [0.28, -0.08, 0.10, 0.0], [0.52, 0.08, 0.16, -0.08], [0.66, 0.08, 0.13, -0.08], [0.88, -0.14, 0.05, 0.02]], [[0, 0.20, 0.10, -0.08]], "in", "up", [[0, 0.78, 0.06, 0], [0.5, 0.60, 0.16, 0]], {"hip": Vector3(0, -0.24, -0.16)}],
	"stack": [4.0, Vector3(0, 0.60, 0.46), [[0, -0.23, -0.32, 0.02], [0.10, -0.215, -0.33, 0.0], [0.40, -0.215, 0.42, -0.08], [0.55, -0.215, 0.40, 0.08], [0.64, -0.26, 0.36, 0.04], [0.88, -0.25, -0.18, 0.0]], "same", "in", "in", [[0, 0.72, 0, 0], [0.12, 0.70, 0, 0], [0.42, -0.02, 0, 0], [0.58, 0.16, 0, 0], [0.88, 0.60, 0, 0]], {"hips": [[0, 0, -0.42, -0.15], [0.12, 0, -0.41, -0.14], [0.42, 0, -0.02, -0.02], [0.60, 0, -0.03, 0.0], [0.90, 0, -0.36, -0.13]]}],
	"wipe": [3.4, Vector3(0, 1.62, 0.15), [[0, -0.20, -0.70, 0.02], [0.24, -0.10, 0.02, 0.0], [0.50, 0.08, 0.03, 0.0], [0.62, 0.02, -0.02, 0.05], [0.86, -0.22, -0.72, 0.0]], [[0, 0.24, -0.62, -0.10]], "brow", "side", [[0, 0.02, 0, 0], [0.3, -0.12, 0, 0.04], [0.55, -0.12, 0.05, 0]], {"far": true}],
	# 강아지에게 내민 손은 움직이지 않고 기다렸다가, 손바닥을 펴고 천천히 머리를 쓰다듬는다.
	"pet_offer": [3.2, Vector3(-0.08, 0.54, 0.48), [[0, 0, 0, 0], [0.5, 0.0, 0.004, 0.003]], "same", "up", "down", [[0, 0.64, 0.04, 0.0], [0.5, 0.66, 0.025, 0.0]], {"hip": Vector3(0, -0.46, -0.14)}],
	"pet_stroke": [2.1, Vector3(-0.06, 0.54, 0.46), [[0, 0, 0.020, -0.025], [0.28, 0.01, 0.005, 0.035], [0.55, 0, 0.013, -0.02], [0.82, -0.008, 0.038, -0.045]], "same", "down", "down", [[0, 0.67, 0.04, 0.0], [0.5, 0.69, 0.025, 0.0]], {"hip": Vector3(0, -0.46, -0.14)}],
	"pet_rest": [3.6, Vector3(-0.16, 0.49, 0.24), [[0, 0, 0, 0], [0.5, 0.002, 0.004, 0]], "same", "down", "down", [[0, 0.52, 0.03, 0], [0.5, 0.54, 0.025, 0]], {"hip": Vector3(0, -0.43, -0.14)}],
}
## 고장 춤(축제): HANDS 와 같은 짜임 + fl·fr 왼발·오른발 길. 진짜 춤을 본떠 새로 지은 짧은 되풀이 동작
const DANCES := {
	"dance_korea": [3.2, Vector3(0, 1.30, 0.10), [[0, -0.60, 0.02, 0.06], [0.22, -0.56, -0.10, 0.12], [0.5, -0.62, 0.24, -0.02], [0.75, -0.60, 0.10, 0.08]], [[0, 0.62, 0.24, -0.02], [0.25, 0.60, 0.10, 0.08], [0.5, 0.60, 0.02, 0.06], [0.72, 0.56, -0.10, 0.12]], "down", "down", [[0, 0.02, 0.16, 0.10], [0.25, -0.04, 0, 0], [0.5, 0.02, -0.16, -0.10], [0.75, -0.04, 0, 0]],
		{"hips": [[0, 0.08, -0.07, 0], [0.13, 0.05, -0.01, 0], [0.25, 0, -0.07, 0], [0.38, -0.05, -0.01, 0], [0.5, -0.08, -0.07, 0], [0.63, -0.05, -0.01, 0], [0.75, 0, -0.07, 0], [0.88, 0.05, -0.01, 0]], "fr": [[0, -0.15, 0.02, 0.0], [0.08, -0.16, 0.16, 0.16], [0.2, -0.15, 0, 0.08], [0.6, -0.15, 0, -0.04]], "fl": [[0, 0.15, 0, -0.04], [0.5, 0.15, 0.02, 0.0], [0.58, 0.16, 0.16, 0.16], [0.7, 0.15, 0, 0.08]]}],
	"dance_japan": [4.0, Vector3(0, 1.28, 0.26), [[0, -0.20, 0.30, 0.06], [0.2, -0.36, 0.10, 0.10], [0.34, -0.22, 0.32, 0.08], [0.5, -0.34, -0.10, 0.12], [0.66, -0.03, -0.08, 0.14], [0.72, -0.16, -0.08, 0.12], [0.80, -0.03, -0.08, 0.14]], [[0, 0.34, 0.08, 0.10], [0.2, 0.20, 0.32, 0.08], [0.34, 0.34, 0.10, 0.10], [0.5, 0.34, -0.10, 0.12], [0.66, 0.03, -0.08, 0.14], [0.72, 0.16, -0.08, 0.12], [0.80, 0.03, -0.08, 0.14]], "out", "out", [[0, 0.04, 0.12, 0], [0.2, 0.04, -0.12, 0], [0.5, 0.12, 0, 0], [0.75, 0.10, 0, 0]],
		{"hips": [[0, 0.03, -0.05, 0.03], [0.25, -0.03, -0.05, 0.03], [0.5, 0, -0.09, -0.05], [0.75, 0, -0.07, -0.02]], "fr": [[0, -0.12, 0, 0.16], [0.12, -0.12, 0.05, 0.08], [0.25, -0.12, 0, -0.08], [0.9, -0.12, 0.05, 0.06]], "fl": [[0, 0.12, 0, -0.08], [0.25, 0.12, 0, 0.16], [0.4, 0.12, 0.05, 0.06], [0.5, 0.12, 0, -0.04]]}],
	"dance_china": [4.4, Vector3(0, 1.25, 0.16), [[0, -0.50, 0.50, 0.0], [0.18, -0.66, 0.10, 0.10], [0.32, -0.36, -0.30, 0.22], [0.5, 0.18, 0.0, 0.26], [0.66, -0.10, 0.34, 0.20], [0.84, -0.42, 0.58, 0.04]], [[0, 0.44, -0.12, 0.22], [0.18, 0.10, 0.02, 0.28], [0.34, 0.12, 0.34, 0.20], [0.5, 0.48, 0.52, 0.0], [0.68, 0.66, 0.10, 0.10], [0.84, 0.52, -0.22, 0.20]], "out", "out", [[0, -0.06, 0.26, 0.08], [0.25, 0.10, 0.0, 0], [0.5, -0.06, -0.26, -0.08], [0.75, 0.10, 0.0, 0]],
		{"hips": [[0, 0.09, -0.06, 0], [0.25, 0, -0.12, -0.03], [0.5, -0.09, -0.06, 0], [0.75, 0, -0.12, -0.03]], "fr": [[0, -0.20, 0, 0.12], [0.2, -0.16, 0, 0.0], [0.55, -0.12, 0.10, 0.10], [0.75, -0.22, 0, 0.04]], "fl": [[0, 0.12, 0.10, 0.10], [0.2, 0.22, 0, 0.04], [0.5, 0.20, 0, 0.12], [0.7, 0.16, 0, 0]]}],
	"dance_ottoman": [2.0, Vector3(0, 1.34, 0.04), [[0, -0.52, 0.0, 0.04], [0.25, -0.52, 0.05, 0.02], [0.5, -0.52, 0.0, 0.04], [0.75, -0.52, 0.05, 0.02]], "same", "out", "out", [[0, 0, 0.05, 0], [0.5, 0, -0.05, 0]],
		{"hips": [[0, 0.02, -0.06, 0], [0.125, 0, 0.0, 0], [0.25, 0, -0.06, 0], [0.375, 0, 0.0, 0], [0.5, -0.02, -0.06, 0], [0.625, 0, 0, 0], [0.75, 0, -0.06, 0], [0.875, 0, 0, 0]], "fr": [[0, -0.12, 0, 0.02], [0.1, -0.06, 0.22, 0.26], [0.22, 0.02, 0.10, 0.22], [0.30, -0.12, 0, 0.02]], "fl": [[0, 0.12, 0, 0], [0.5, 0.12, 0, 0.02], [0.6, 0.06, 0.22, 0.26], [0.72, -0.02, 0.10, 0.22], [0.80, 0.12, 0, 0.02]]}],
	"dance_malabar": [3.0, Vector3(0, 1.30, 0.20), [[0, -0.42, 0.42, 0.0], [0.22, -0.42, 0.44, 0.0], [0.30, -0.10, 0.0, 0.18], [0.48, -0.10, 0.02, 0.18], [0.56, -0.52, -0.04, 0.14], [0.78, -0.50, 0.0, 0.14]], [[0, 0.52, -0.04, 0.14], [0.22, 0.50, 0.0, 0.14], [0.30, 0.10, 0.02, 0.18], [0.48, 0.10, 0.0, 0.18], [0.56, 0.42, 0.42, 0.0], [0.78, 0.42, 0.44, 0.0]], "out", "out", [[0, 0.0, 0.10, 0.14], [0.35, 0.05, 0, 0], [0.56, 0, -0.10, -0.14], [0.85, 0.05, 0, 0]],
		{"hips": [[0, 0.09, -0.15, 0], [0.28, 0.05, -0.15, 0], [0.40, 0, -0.12, 0], [0.56, -0.09, -0.15, 0], [0.85, -0.05, -0.15, 0]], "fr": [[0, -0.24, 0, 0.0], [0.06, -0.24, 0.14, 0.02], [0.12, -0.24, 0, 0.0], [0.18, -0.24, 0.14, 0.02], [0.24, -0.24, 0, 0]], "fl": [[0, 0.24, 0, 0], [0.56, 0.24, 0, 0], [0.62, 0.24, 0.14, 0.02], [0.68, 0.24, 0, 0], [0.74, 0.24, 0.14, 0.02], [0.80, 0.24, 0, 0]]}],
	"dance_swahili": [1.3, Vector3(0, 1.08, 0.24), [[0, -0.30, 0.10, 0.08], [0.25, -0.32, -0.08, -0.04], [0.5, -0.30, 0.02, 0.04], [0.75, -0.32, -0.08, -0.04]], "swap", "in", "in", [[0, 0.26, 0.10, 0.05], [0.25, 0.16, 0, 0], [0.5, 0.26, -0.10, -0.05], [0.75, 0.16, 0, 0]],
		{"hips": [[0, 0.05, -0.15, -0.06], [0.25, 0, -0.05, -0.02], [0.5, -0.05, -0.15, -0.06], [0.75, 0, -0.05, -0.02]], "fr": [[0, -0.18, 0, 0.0], [0.25, -0.18, 0.20, 0.12], [0.45, -0.18, 0, 0.02]], "fl": [[0, 0.18, 0, 0.02], [0.5, 0.18, 0, 0], [0.75, 0.18, 0.20, 0.12], [0.95, 0.18, 0, 0.02]]}],
	"dance_iberia": [2.4, Vector3(0, 1.62, 0.10), [[0, -0.12, 0.18, 0.02], [0.2, -0.34, 0.06, 0.04], [0.45, -0.42, -0.24, 0.12], [0.65, -0.30, 0.04, 0.10], [0.85, -0.14, 0.18, 0.02]], [[0, 0.40, -0.26, 0.12], [0.2, 0.32, 0.02, 0.10], [0.45, 0.12, 0.18, 0.02], [0.65, 0.34, 0.06, 0.04], [0.9, 0.42, -0.22, 0.12]], "up", "up", [[0, -0.10, 0.22, 0.06], [0.45, -0.10, -0.22, -0.06]],
		{"hips": [[0, 0.05, -0.03, 0.02], [0.12, 0.04, 0.0, 0.02], [0.25, 0, -0.04, 0], [0.5, -0.05, -0.03, 0.02], [0.62, -0.04, 0, 0.02], [0.75, 0, -0.04, 0]], "fr": [[0, -0.10, 0, 0.06], [0.05, -0.10, 0.10, 0.06], [0.10, -0.10, 0, 0.06], [0.15, -0.10, 0.10, 0.06], [0.20, -0.10, 0, 0.06], [0.6, -0.12, 0, -0.10]], "fl": [[0, 0.12, 0, -0.10], [0.5, 0.10, 0, 0.06], [0.55, 0.10, 0.10, 0.06], [0.60, 0.10, 0, 0.06], [0.65, 0.10, 0.10, 0.06], [0.70, 0.10, 0, 0.06]]}],
	"dance_ring": [1.8, Vector3(0, 1.06, 0.06), [[0, -0.52, 0.10, 0.04], [0.25, -0.52, 0.0, 0.10], [0.5, -0.52, 0.10, 0.04], [0.75, -0.52, 0.0, -0.02]], "same", "in", "in", [[0, -0.02, 0.08, 0.04], [0.5, -0.02, -0.08, -0.04]],
		{"hips": [[0, 0.03, -0.06, 0], [0.13, 0.02, 0.03, 0], [0.25, 0, -0.05, 0], [0.5, -0.03, -0.06, 0], [0.63, -0.02, 0.03, 0], [0.75, 0, -0.05, 0]], "fr": [[0, -0.12, 0, 0.0], [0.13, -0.12, 0.20, 0.16], [0.28, -0.12, 0, 0.06]], "fl": [[0, 0.12, 0, 0.06], [0.5, 0.12, 0, 0], [0.63, 0.12, 0.20, 0.16], [0.78, 0.12, 0, 0.06]]}],
	"dance_court": [4.8, Vector3(0, 1.30, 0.20), [[0, -0.46, 0.02, 0.10], [0.4, -0.44, 0.10, 0.12], [0.62, -0.42, 0.0, 0.10], [0.75, -0.10, -0.18, 0.10], [0.9, -0.34, -0.16, 0.16]], [[0, 0.30, -0.36, -0.16], [0.62, 0.30, -0.36, -0.16], [0.75, 0.34, -0.30, 0.0], [0.9, 0.34, -0.32, -0.08]], "up", "side", [[0, -0.05, -0.16, 0], [0.4, -0.05, -0.05, 0], [0.62, -0.03, 0, 0], [0.78, 0.40, 0.06, 0], [0.92, 0.02, -0.08, 0]],
		{"hips": [[0, 0.03, -0.01, 0.03], [0.2, -0.03, 0.0, 0.03], [0.4, 0.03, -0.01, 0.03], [0.62, 0, -0.02, 0], [0.78, 0, -0.12, -0.10], [0.92, 0, -0.03, 0]], "fr": [[0, -0.11, 0, 0.18], [0.12, -0.11, 0.04, 0.05], [0.22, -0.11, 0, -0.06], [0.36, -0.11, 0.04, 0.10], [0.46, -0.11, 0, 0.16], [0.7, -0.13, 0, -0.20], [0.9, -0.12, 0, -0.10]], "fl": [[0, 0.11, 0, -0.06], [0.12, 0.11, 0.04, 0.08], [0.22, 0.11, 0, 0.18], [0.44, 0.11, 0, -0.04], [0.7, 0.12, 0, 0.14], [0.9, 0.11, 0, 0.0]]}],
	"dance_mexica": [1.6, Vector3(0, 1.18, 0.14), [[0, -0.54, 0.22, 0.06], [0.25, -0.54, 0.02, 0.10], [0.5, -0.54, 0.14, 0.06], [0.75, -0.54, 0.02, 0.10]], "swap", "grab", "grab", [[0, 0.12, 0.14, 0.04], [0.25, 0.04, 0, 0], [0.5, 0.12, -0.14, -0.04], [0.75, 0.04, 0, 0]],
		{"hips": [[0, 0.05, -0.08, 0], [0.22, 0.05, 0.0, 0], [0.5, -0.05, -0.08, 0], [0.72, -0.05, 0.0, 0]], "fr": [[0, -0.15, 0, 0], [0.20, -0.15, 0.34, 0.22], [0.40, -0.15, 0, 0.04]], "fl": [[0, 0.15, 0, 0.04], [0.5, 0.15, 0, 0], [0.70, 0.15, 0.34, 0.22], [0.90, 0.15, 0, 0.04]]}],
}
const GRIPS := {"down": [Vector3(-0.30, -0.18, 0.94), Vector3(0.05, -1, -0.15)], "in": [Vector3(-0.12, -0.12, 0.98), Vector3(-1, -0.05, -0.1)], "up": [Vector3(-0.35, 0.02, 0.94), Vector3(-0.1, 1, 0.05)], "pen": [Vector3(-0.52, -0.40, 0.76), Vector3(-0.55, -0.70, -0.45)],
	"high": [Vector3(0.05, 1, 0.12), Vector3(-0.1, -0.1, 1)], "out": [Vector3(-0.05, 0.05, 1), Vector3(-0.5, -0.8, 0)], "side": [Vector3(0.05, -1, 0.16), Vector3(-1, 0, 0.1)], "pray": [Vector3(-0.08, 0.86, 0.50), Vector3(-1, 0, 0)], "grab": [Vector3(-0.5, 0.45, 0.74), Vector3(-0.6, -0.3, -0.5)], "brow": [Vector3(-0.92, 0.32, -0.05), Vector3(0, -0.1, -1)]}   # 왼손 기준(오른손은 뒤집는다)
## 원본 주민 직업표(resident_job_profiles.json)의 일 이름 → 몸짓
const AS := {"hammer": "hammer", "forge": "hammer", "repair": "hammer", "saw": "saw", "sweep": "sweep", "scrub_deck": "sweep", "hoe": "dig", "plant": "dig", "weed": "harvest", "haul_rope": "rope", "net": "rope", "reel": "fish_reel", "fish": "fish_reel", "lift": "stack", "stack": "stack", "unload": "stack", "carry": "stack", "pack": "stack", "push_cart": "stack",
	"knead": "knead", "scrub": "scrub", "wash": "scrub", "stir": "stir", "taste": "stir", "write": "write", "seal": "write", "ledger": "write", "chart": "write", "read": "read", "roll_call": "read", "teach": "point", "count": "count", "sort_crop": "count", "polish": "polish", "sharpen": "polish", "carve": "carve", "sew": "sew", "knit": "knit", "mend_net": "knit", "knot": "knit", "offer": "offer", "serve": "offer", "receive": "offer", "bargain": "offer",
	"wave": "wave", "cheer": "wave", "point": "point", "guide": "point", "drill": "point", "inspect": "inspect", "check_compass": "inspect", "listen": "idle", "nod": "idle", "talk": "talk", "bell": "bell", "plane_wood": "plane", "fold": "fold", "measure": "fold", "pray": "pray", "kneel": "pray", "bless": "point", "water": "water", "milk": "scrub", "weigh": "weigh", "dance": "clap", "clap": "clap", "sow": "sow", "harvest": "harvest", "stoop": "harvest", "wipe_brow": "wipe",
	"warm": "offer", "look": "idle", "watch": "idle", "scan_horizon": "idle", "patrol": "idle", "salute": "wave", "lock_gate": "bell"}
static var _book := {}
static func book() -> Dictionary:   # 도구 일과 맨손 일을 한 권으로
	if not _book.is_empty(): return _book
	_book = JOBS.duplicate(true)
	var ln := func(l: Array) -> Array: return l.map(func(q): return [float(q[0]), Vector3(q[1], q[2], q[3])])
	var all := HANDS.duplicate()
	all.merge(DANCES)
	for n in all:
		var h: Array = all[n]
		var x: Dictionary = h[7]
		var j := {"len": h[0], "hit": 0.4, "aim": h[1], "r": ln.call(h[2]), "bend": ln.call(h[6]), "foot": [Vector3(0.15, 0, 0.08), Vector3(-0.15, 0, -0.05)], "rg": h[4], "lg": h[5], "far": x.get("far", false), "prop": x.get("prop", "")}
		j["hip"] = ln.call(x.hips) if x.has("hips") else [[0.0, x.get("hip", Vector3(0.015, -0.025, -0.02))], [0.5, x.get("hip", Vector3(-0.015, -0.03, -0.02)) + Vector3(0.0, 0.008, 0.0)]]
		if h[3] is String: j["both"] = h[3] == "same"
		else: j["l2"] = ln.call(h[3])
		if x.has("fl"):
			j.fl = ln.call(x.fl)
			j.fr = ln.call(x.fr)
			j.far = true
		_book[n] = j
	return _book

var job := {}
var jname := ""
var ph := 0.0               # 지금 몇 바퀴째 어디쯤
var jw := 0.0               # 일하는 자세의 세기
var speed := 1.0
var breath := 0.0           # 숨 고르는 중(0~1)
var laps := 0
var off := {}               # 갑자기 바뀐 만큼. 서서히 0 으로 준다(뚝 끊기지 않게)
var out_ := {}
var tool_x := Transform3D.IDENTITY   # 도구 자리(골격 기준)
var tool_on := false
var aim := Vector3.INF      # 닿을 곳을 따로 정할 때(몸 기준)
# Remember the final real stance for a short work-to-work or work-to-walk
# handoff. World anchor is transient and discarded on a teleport.
const WORK_HANDOFF_SEC := 0.30
var _work_handoff_feet := {}
var _work_handoff_age := 0.0
var _work_handoff_root := Vector3.INF
var pet_gaze := Vector3.INF   # 입양 장면만: 손의 목표와 눈길을 따로 둔다
static var _lines := {}
signal struck(name: String)

func _init(m: Node3D) -> void:
	super(m)
	speed = randf_range(0.88, 1.14)

func begin(s: String) -> bool:   # 이 일을 엔진이 맡으면 참
	tool_on = false
	if not book().has(s):
		if not job.is_empty(): _leave()
		return false
	if not job.is_empty() and jname != s: _remember_work_feet()
	job = book()[s]
	var same := jname == s
	jname = s
	ph = 0.0 if job.get("once", false) or same else randf()
	laps = 0
	aim = Vector3.INF
	off = out_.duplicate()
	for k in off: off[k] = [off[k], true]
	weigh([[clock + 0.22, 1.0, 0.0]])
	return true

func _leave() -> void:
	_remember_work_feet()
	# Work posing writes sway directly. Seed the idle hip line from that
	# actual value before releasing it, otherwise a crouching worker snaps
	# straight up on the first non-work frame.
	hip.k = []
	hip.rest = sway
	hip.to(clock, [[clock + 0.40, Vector3.ZERO, Vector3.ZERO]])
	twist.to(clock, [[clock + 0.40, Vector3.ZERO, Vector3.ZERO]])
	weigh([[clock + 0.32, 0.0, 0.0]])
	job = {}
	jname = ""
	next = clock + 0.40
	off = {}
	out_ = {}

func _remember_work_feet() -> void:
	_work_handoff_feet.clear()
	if sk == null or not is_instance_valid(sk): return
	_work_handoff_root = man.global_position
	_work_handoff_age = 0.0
	for side in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + side])
		var ca := sk.get_bone_global_pose(ix["calf_" + side])
		var fo := sk.get_bone_global_pose(ix["foot_" + side])
		_work_handoff_feet[side] = [sk.global_transform * fo, sk.global_basis * (ca.origin - (th.origin + fo.origin) * 0.5)]

func _work_feet_handoff(d: float) -> void:
	if _work_handoff_feet.is_empty() or d <= 0.0: return
	if sk == null or not is_instance_valid(sk) or man.combat_motion or man._gone or man._state in LOOSE or man.global_position.distance_to(_work_handoff_root) > 0.65:
		_work_handoff_feet.clear()
		return
	_work_handoff_age = minf(_work_handoff_age + minf(d, 0.05), WORK_HANDOFF_SEC)
	var u := _work_handoff_age / WORK_HANDOFF_SEC
	if u >= 1.0:
		_work_handoff_feet.clear()
		return
	var e := u * u * (3.0 - 2.0 * u)
	var inv := sk.global_transform.affine_inverse()
	for side in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + side])
		var ca := sk.get_bone_global_pose(ix["calf_" + side])
		var fo := sk.get_bone_global_pose(ix["foot_" + side])
		var old: Transform3D = inv * (_work_handoff_feet[side][0] as Transform3D)
		var old_pole: Vector3 = inv.basis * (_work_handoff_feet[side][1] as Vector3)
		var pole := ca.origin - (th.origin + fo.origin) * 0.5
		var goal := old.origin.lerp(fo.origin, e)
		var q := old.basis.orthonormalized().get_rotation_quaternion().slerp(fo.basis.orthonormalized().get_rotation_quaternion(), e)
		_leg(side, goal, old_pole.lerp(pole, e), Basis(q), 0.0)

## secs 뒤에 도구가 닿게 맞춘다(단추를 눌러 때릴 때)
func strike_in(secs: float) -> void:
	if job.is_empty(): return
	off = {}
	for k in out_: off[k] = [out_[k], true]
	ph = float(job.hit) - secs * speed / float(job.len)

func _val(k: String, u: float) -> Vector3:   # 한 바퀴로 이어지는 줄에서 값 읽기
	var id := jname + k
	if not _lines.has(id):
		var l := Line.new()
		var q: Array = job[k]
		if job.get("once", false): l.k = q.map(func(e): return [e[0], e[1], null])
		else:
			for r in [-1, 0, 1]: for e in q: l.k.append([float(e[0]) + r, e[1], null])
		_lines[id] = l
	return _lines[id].at(u)

func _soft(k: String, v: Vector3, d: float) -> Vector3:
	if off.has(k):
		if off[k][1] is bool: off[k] = [(off[k][0] as Vector3) - v, 1.0]
		off[k][1] = maxf(0.0, off[k][1] - d / 0.28)
		var e: float = off[k][1]
		e = e * e * (3.0 - 2.0 * e)
		v += (off[k][0] as Vector3) * e
		if off[k][1] <= 0.0: off.erase(k)
	out_[k] = v
	return v

func tick(d: float) -> void:
	if job.is_empty():
		jw = move_toward(jw, 0.0, d * 5.0)
		super(d)
		_work_feet_handoff(d)
		return
	if sk == null or not is_instance_valid(sk) or d <= 0.0: return
	d = minf(d, 0.05)
	clock += d
	t += d
	jw = move_toward(jw, 1.0, d * 4.5)
	var was := ph
	var once: bool = job.get("once", false)
	breath = move_toward(breath, 1.0 if laps < 0 else 0.0, d * 1.6)
	if laps >= 0: ph += d * speed / float(job.len) * (1.0 - breath)
	else:
		_rest_t -= d
		if _rest_t <= 0.0: laps = 0
	if was < float(job.hit) and ph >= float(job.hit): struck.emit(jname)
	if once: ph = minf(ph, 1.0)
	elif ph >= 1.0:
		ph -= 1.0
		laps += 1
		if laps > 5 and not job.has("fl") and randf() < 0.16 and not jname.begins_with("fish") and not jname.begins_with("pet_"):   # 허리를 펴고 숨을 고른다
			laps = -1
			_rest_t = randf_range(1.6, 3.0)
	var at: Vector3 = aim if aim != Vector3.INF else job.aim
	var hv := _val("hip", ph)
	if wide > 0.0: hv.y *= 0.62   # 폭 넓은 옷은 덜 쪼그린다(자락이 뒤집히지 않게)
	var hp := _soft("hip", hv, d).lerp(Vector3(0, -0.01, -0.03), breath)
	var bd := _soft("bend", _val("bend", ph), d).lerp(Vector3(-0.14, 0.1, 0), breath)
	sway = hp * jw
	twist.k = []
	twist.rest = bd * jw
	jolt_v += (-jolt * 130.0 - jolt_v * 13.0) * d
	jolt += jolt_v * d
	on = move_toward(on, 1.0, d * 4.0)
	_stand_legs()
	_body(d)
	gaze = man.global_transform * (at + (Vector3(0, -0.1, 0.1) if not (jname.begins_with("fish") or job.get("far", false)) else Vector3(0, -0.05, 6.0))) if breath < 0.3 else Vector3.INF
	if jname.begins_with("pet_") and pet_gaze != Vector3.INF: gaze = pet_gaze
	_torso(d, "idle")
	_hands(at, d)
	for s in ["l", "r"]: _arm(s)
	if job.has("tool"): _place_tool()
	_work_feet_handoff(d)
var _rest_t := 0.0
var _ax := Vector3.UP
var _gr := 0.0

func _stand_legs() -> void:
	var pb: int = ix.pelvis
	var cl := {}
	for s in ["l", "r"]: cl[s] = sk.get_bone_global_pose(ix["foot_" + s])
	sk.set_bone_pose_position(pb, sk.get_bone_pose_position(pb) + sway)
	var m2s := sk.global_transform.affine_inverse() * man.global_transform
	for i in 2:
		var s: String = "lr"[i]
		var f: Vector3 = _soft("f" + s, _val("f" + s, ph), 0.016) if job.has("fl") else job.foot[i]
		var y := 0.0
		if ground.is_valid():
			var w: Vector3 = man.global_transform * f
			y = clampf((float(ground.call(w.x, w.z)) - man.global_position.y) / man.scale.y, -0.3, 0.3)
		var yaw_f := 0.22 if s == "l" else -0.30
		var goal: Vector3 = m2s * (f + Vector3(0, y + (rest["foot_" + s] as Vector3).y + sin(PI * jw) * 0.04, 0))
		var b := m2s.basis.orthonormalized() * Basis(Vector3.UP, yaw_f)
		var c: Transform3D = cl[s]
		b = Basis(c.basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), jw))
		_leg(s, c.origin.lerp(goal, jw), m2s.basis * Vector3(0.22 if s == "l" else -0.22, 0, 1), b, 0.0)

## 자루를 쥔 손: 손가락이 자루를 감도록 손끝·손바닥 방향을 정하고 손목 자리를 거꾸로 구한다
## 손목은 아래팔이 뻗은 쪽에서 50도 넘게 꺾이지 않는다: 자루가 팔과 나란할수록 손바닥에 비스듬히 걸친다(사람 손이 그렇다)
func _wrap(s: String, grip_at: Vector3, ax: Vector3) -> void:
	var to_man := man.global_transform.affine_inverse() * sk.global_transform
	var sh: Vector3 = to_man * sk.get_bone_global_pose(ix["upperarm_" + s]).origin
	var k := to_man.basis.get_scale().x
	var l1: float = (rest["upperarm_" + s] as Vector3).distance_to(rest["lowerarm_" + s]) * k
	var l2: float = (rest["lowerarm_" + s] as Vector3).distance_to(rest["hand_" + s]) * k
	var po := (to_man.basis.orthonormalized() * sk.get_bone_global_pose(ix.spine_03).basis.orthonormalized()) * _side(s, Vector3(0.72, -0.62, -0.30))
	var len_ := float(hand0[s + "len"]) * 0.82
	var at := grip_at - (grip_at - sh).normalized() * len_
	var f := Vector3(0, 0, 1)
	var p := Vector3.DOWN
	for n in 3:
		var v := at - sh
		var dd := clampf(v.length(), 0.12, (l1 + l2) * 0.996)
		var dir := v.normalized()
		var h := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
		var pl := (po - dir * po.dot(dir)).normalized()
		var el := sh + dir * h + pl * sqrt(maxf(0.0004, l1 * l1 - h * h))
		var fo := (grip_at - el).normalized()
		var c := fo.dot(ax)
		var flat := fo - ax * c
		if flat.length() < 0.04: flat = Vector3(0, 0, 1) - ax * ax.z
		flat = flat.normalized()
		c = clampf(c, -0.64, 0.64)
		f = flat * sqrt(1.0 - c * c) + ax * c
		var out := (ax - f * ax.dot(f)).normalized()
		p = (out.cross(f) if s == "r" else f.cross(out)).normalized()
		at = grip_at - f * len_ - p * 0.027
	_put(s, at, f, p)

func _put(s: String, at: Vector3, f: Vector3, p: Vector3) -> void:
	hand[s].k = []
	fing[s].k = []
	palm[s].k = []
	hand[s].rest = at
	fing[s].rest = f
	palm[s].rest = p
	pole[s] = _side(s, Vector3(0.72, -0.62, -0.30))

func _hands(at: Vector3, d: float) -> void:
	if jname.begins_with("pet_"):
		# 왼손은 무릎 가까이에서 몸을 받치고, 오른손의 손바닥만 실제 목표에 닿게 한다.
		var f: Vector3 = _side("r", GRIPS[job.rg][0]).normalized()
		var p: Vector3 = _side("r", GRIPS[job.rg][1])
		var point := at + _soft("pet_r", _val("r", ph), d)
		_put("r", point - f * float(hand0.rlen) * 0.80, f, p)
		_put("l", Vector3(0.21, 0.49, 0.22), Vector3(0.02, -0.24, 0.97).normalized(), Vector3(0, -1, -0.08))
		return
	if job.has("tool"):
		var tl: Array = job.tool
		var tip := _soft("tip", _val("tip", ph), d)
		var top := _soft("top", _val("top", ph), d)
		_gr = float(tl[1]) + (_soft("slide", _val("slide", ph), d).x if job.has("slide") else 0.0)
		var zero: Vector3
		if job.get("from_top", false):   # 낚싯대: 손 자리와 방향
			_ax = tip.normalized()
			zero = at + top
		else:
			_ax = (tip - top).normalized()
			zero = at + tip - _ax * float(tl[0])
		if breath > 0.0: zero += Vector3(0, 0.04, -0.05) * breath
		if job.get("cross", false):   # 삽: 윗손은 자루 끝 가로대를 위에서 쥔다
			var bar := Vector3(1, 0, 0) - _ax * _ax.x
			_wrap("r", zero + _ax * _gr, bar.normalized())
		else: _wrap("r", zero + _ax * _gr, _ax)
		if job.has("l"):
			var q: Array = job.l
			_put("l", at + q[0], (q[1] as Vector3).normalized(), q[2])
		else: _wrap("l", zero + _ax * float(tl[2]), _ax * float(job.get("out", 1.0)))
		return
	for i in 2:   # 맨손: 밧줄 당기기 · 짐 들기
		var s: String = "rl"[i]
		var v := _val("r", ph if s == "r" or job.get("both", false) else fposmod(ph + 0.5, 1.0))
		if s == "l" and job.has("l2"): v = _val("l2", ph)
		elif s == "l": v.x = -v.x
		v = at + _soft("h" + s, v, d)
		if jname == "rope": _wrap(s, v, Vector3(0, 0.05, 1).normalized())
		elif job.has("rg"):
			var g: Array = GRIPS[job.rg if s == "r" else job.lg]
			_put(s, v - _side(s, g[0]).normalized() * float(hand0[s + "len"]) * 0.8, _side(s, g[0]).normalized(), _side(s, g[1]))
		else: _put(s, v, _side(s, Vector3(-0.10, -0.55, 0.8)).normalized(), _side(s, Vector3(-1, 0.25, 0.1)))

func _place_tool() -> void:
	var h := sk.get_bone_global_pose(ix.hand_r)
	var q: Basis = hand0.r   # 손 기준 [바깥, 손끝, 손바닥]
	var c := h.origin + h.basis * (q.y * float(hand0.rlen) * 0.82 + q.z * 0.027)
	var ax := ((sk.global_transform.affine_inverse() * man.global_transform).basis * _ax).normalized()
	var side := Vector3(1, 0, 0)
	if jname == "saw": side = Vector3.UP
	elif jname in ["chop", "hammer"]: side = Vector3(1, 0, 0).cross(ax)
	var x := (side - ax * side.dot(ax)).normalized()
	tool_x = Transform3D(Basis(x, ax, x.cross(ax)) * float(job.get("size", 1.0)), c - ax * _gr)
	tool_on = true
