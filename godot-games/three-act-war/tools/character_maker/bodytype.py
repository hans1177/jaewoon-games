# 체형 고르기: 원화대로(자동) 만든 몸을 그림은 그대로 둔 채 다른 체형으로 바꾼다. 설정의 "body_type" 또는 BODY=근육 으로 고른다
TYPES={'자동':{},
 '날씬':dict(calf=.90,thigh=.86,fore=.90,upper=.86,waist=.90,width=.94),
 '근육':dict(calf=1.12,thigh=1.13,fore=1.16,upper=1.22,waist=.98,width=1.10,head=.97),
 '거구':dict(calf=1.20,thigh=1.24,fore=1.22,upper=1.25,waist=1.22,width=1.15,foot=1.10,head=.95,height=1.08),
 '땅딸막':dict(legs=.78,torso=.93,calf=1.16,thigh=1.16,fore=1.14,upper=1.15,waist=1.16,width=1.08,head=1.12,height=.84),
 '긴다리':dict(legs=1.10,calf=.94,thigh=.92,waist=.94,height=1.04),
 '큰머리':dict(legs=.80,torso=.90,head=1.38,calf=1.08,thigh=1.05,fore=1.06,upper=1.0,height=.80)}
