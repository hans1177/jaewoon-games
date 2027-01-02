# 가벼운 모델 지름길: 몸은 완성된 확대용을 줄여 굽으므로(bake.py), 가벼운 쪽에서 원화 입히기를 다시 하지 않고 확대용 결과를 그대로 넘긴다
import sys,shutil,json,os
i=sys.argv[1];A='sl/taw/%s/'%i;B='sl/taw/%s_lite/'%i
for f in('art.png','info.json','joints.json','chains.json','view.json','hand.png'): os.path.exists(A+f) and shutil.copyfile(A+f,B+f)
json.dump({},open(B+'armor.json','w'));print('가벼운 모델: 확대용 결과를 이어 씀')
