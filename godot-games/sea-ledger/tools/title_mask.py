#!/usr/bin/env python3
"""시작 그림(title_ship.jpg)이 살아 움직이게 하는 자리표: R 배 · G 돛 · B 깃발. 손으로 딴 윤곽을 부드럽게 번지게 한다."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = (1280, 720)
def poly(ls, blur):
    im = Image.new('L', S); d = ImageDraw.Draw(im)
    for l in ls: d.polygon(l, fill=255)
    return im.filter(ImageFilter.GaussianBlur(blur))
ship = poly([[(618, 362), (735, 330), (770, 170), (850, 100), (930, 60), (1000, 0), (1030, 0), (1070, 80), (1140, 170), (1240, 180), (1262, 400), (1252, 540), (1205, 612), (900, 612), (775, 590), (735, 510), (640, 480)]], 9)
sail = poly([[(935, 85), (1050, 85), (1065, 170), (932, 190)], [(812, 175), (895, 175), (892, 235), (800, 245)], [(895, 212), (1105, 185), (1072, 400), (850, 415)], [(775, 270), (872, 265), (850, 395), (748, 425)], [(1232, 200), (1240, 378), (1075, 425)], [(748, 325), (712, 400), (665, 375)], [(648, 408), (740, 435), (690, 492), (650, 470)]], 7)
flag = poly([[(1012, 8), (1100, 18), (1240, 52), (1238, 74), (1100, 66), (1012, 50)], [(860, 104), (925, 104), (925, 122), (860, 122)], [(1160, 144), (1240, 146), (1240, 166), (1160, 166)]], 4)
Image.merge('RGB', (ship, sail, flag)).resize((640, 360), Image.LANCZOS).save(P + '/assets/ui/title/mask.png', optimize=True)
print('ok')
