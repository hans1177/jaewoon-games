# 제미나이 눈 검수(선택): 완성 사진을 보고 어색한 곳을 짚게 한다. 참고 의견일 뿐 합격·불합격은 inspector/bodycheck 가 정한다
# 쓰는 법: python3 gemini_review.py <사진.png> [이름]   → 표준출력 JSON. 무료 열쇠가 없거나 한도에 걸리면 조용히 건너뛴다(끝 코드 0)
import json,os,sys
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),*['..']*4));sys.path.insert(0,os.path.join(ROOT,'tools'))
AREAS=['eye','ear','hair','jaw_neck','hand_grip','wrist_elbow','armor_trim','cloth']
def review(png,name=''):
    try: from vibe_gemini import ask_json
    except ImportError: return None
    r=ask_json('This contact sheet shows several views of one stylised 3D game soldier'+(' ('+name+')' if name else '')+'. List visible modelling or texture defects only: holes, torn edges, floating bits, stray spikes, skin showing through hair, sagging jaw or neck, badly held weapon. Do not guess; skip anything you cannot clearly see. Answer JSON {"issues":[{"area":one of '+json.dumps(AREAS)+',"panel":row-major panel number from 1,"what":short Korean sentence,"severity":1-3}]} with at most 8 issues.',png)
    if not isinstance(r,dict): return None
    return [dict(area=x['area'],panel=x.get('panel'),what=str(x.get('what',''))[:160],severity=x.get('severity')) for x in r.get('issues',[]) if isinstance(x,dict) and x.get('area') in AREAS][:8]
if __name__=='__main__':
    r=review(sys.argv[1],sys.argv[2] if len(sys.argv)>2 else '');print(json.dumps(dict(검수='건너뜀(무료 열쇠 없음·한도·오류)' if r is None else '참고의견',문제=r or []),ensure_ascii=False,indent=1))
