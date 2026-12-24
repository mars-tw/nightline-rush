# SPDX-License-Identifier: AGPL-3.0-only
"""首頁出發卡的底圖：從遊戲裡拍的 18 條賽道實景挑一張、裁成長條。
1. bash tools/pack/web_app.sh shots
2. python tools/ui/cards.py list <清單.json>，再用 tests/look.py 照清單拍進 <資料夾>
3. python tools/ui/cards.py cut <資料夾>        → app/art/start/<賽道>.jpg"""
import sys,json,os
# 每條賽道挑的位置（公尺），避開隧道，拍得到地標
PICK={0:1080,1:330,2:150,3:1080,4:330,5:330,6:560,7:330,8:560,9:800,10:800,11:560,12:560,13:150,14:560,15:1080,16:800,17:560}
if sys.argv[1]=='list':
    C=json.load(open('app/data/catalog.json',encoding='utf8'));first={}
    for m in C['missions']:
        if m['goal']!='choice':first.setdefault(m['ch'],m['id'])
    J=[]
    for ch,at in PICK.items():
        s=dict(size=[1400,560],dpr=1,save='tests/saves-22/late.json')
        J+=[dict(name=str(ch),do=[{"slow":2000},{"call":{"scene":first.get(ch,'play0'),"track":ch}},{"race":1},{"call":{"at":at}},{"wait":.4}],**s),dict(name='x',do=[{"call":{"do":"leave_race"}},{"wait":.5}],**s)]
    json.dump(J,open(sys.argv[2],'w',encoding='utf8'),ensure_ascii=False)
else:
    from PIL import Image
    d='app/art/start';os.makedirs(d,exist_ok=True)
    for ch in PICK:
        f=os.path.join(sys.argv[2],'%d.png'%ch)
        if not os.path.exists(f):print('缺',ch);continue
        i=Image.open(f).convert('RGB');w,h=i.size;i.crop((0,int(h*.10),w,int(h*.72))).save(d+'/%d.jpg'%ch,quality=92)
