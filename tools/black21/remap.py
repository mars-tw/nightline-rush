# SPDX-License-Identifier: AGPL-3.0-only
"""Move the retail edit ranges in store.py after main.gd, Nightline.swift or engine.mjs changed.
python tools/black21/remap.py <folder with the previous sources> [--write]
Blocks removed for retail must be identical in both versions. Anything else stops and is listed for a manual edit."""
import sys,re,difflib,pathlib,importlib.util,pprint
root=pathlib.Path(__file__).resolve().parents[2];old=pathlib.Path(sys.argv[1]);tool=root/'tools/black21/store.py'
spec=importlib.util.spec_from_file_location('store',tool);store=importlib.util.module_from_spec(spec);spec.loader.exec_module(store)
def public(p):return re.sub(r'https://nightline-rush\.[^.]+\.workers\.dev','https://example.invalid',p.read_text('utf8'))
result={};bad=0
for name,(before,after,ops) in store.EDITS.items():
    a,b=public(old/name).split('\n'),public(root/name).split('\n')
    assert store.digest('\n'.join(a))==before,'Previous source does not match store.py: '+name
    where={}
    for i,j,n in difflib.SequenceMatcher(None,a,b,autojunk=False).get_matching_blocks():
        for k in range(n):where[i+k]=j+k
    moved=[]
    for first,end,lines in ops:
        x,y=where.get(first),where.get(end-1)
        if x is None or y is None or b[x:y+1]!=a[first:end]:bad+=1;print('CHANGED',name,first,end,'->',x,y,a[first][:90]);continue
        moved.append((x,y+1,lines))
    rows=b[:]
    for first,end,lines in reversed(moved):rows[first:end]=lines
    code='\n'.join(rows)
    for token in store.HOOKS:
        if token in code:bad+=1;print('HOOK',name,token,[i+1 for i,v in enumerate(rows) if token in v][:6])
    result[name]=(store.digest('\n'.join(b)),store.digest(code),moved);print(name,len(moved),'edits')
if bad:sys.exit(1)
if '--write' in sys.argv:
    text=tool.read_text('utf8');i=text.index('EDITS={');j=text.index('\ndef digest(');tool.write_text(text[:i]+'EDITS='+pprint.pformat(result,width=150)+text[j:],'utf8',newline='\n');print('store.py updated')
