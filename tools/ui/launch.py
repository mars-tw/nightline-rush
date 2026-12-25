# SPDX-License-Identifier: AGPL-3.0-only
"""開場主視覺：遊戲裡拍的基隆雨夜，載入時整個畫面都是它。
1. bash tools/pack/web_app.sh shots
2. python tools/ui/launch.py list <清單.json>，再用 tests/look.py 照清單拍
3. python tools/ui/launch.py cut <挑中的圖.png>        → app/art/launch.jpg 和 ios/launch.jpg"""
import sys,json
if sys.argv[1]=='list':
    c=dict(size=[956,440],dpr=3,safe='',save='tests/saves-22/early.json')
    J=[dict(name='p%d'%d,do=([{"slow":2000},{"call":{"scene":"m06","track":0}},{"race":1}] if d==560 else [])+[{"call":{"poster":d}},{"wait":.8}],**c) for d in (560,620,700,1080)]
    json.dump(J,open(sys.argv[2],'w',encoding='utf8'),ensure_ascii=False)
else:
    from PIL import Image
    i=Image.open(sys.argv[2]).convert('RGB')
    if i.height>1320:i=i.resize((round(i.width*1320/i.height),1320),Image.LANCZOS)
    i.save('ios/launch.jpg',quality=88);i.resize((round(i.width*880/i.height),880),Image.LANCZOS).save('app/art/launch.jpg',quality=88)   # 遊戲裡只閃一下，小一點省記憶體
