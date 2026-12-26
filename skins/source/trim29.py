# SPDX-License-Identifier: AGPL-3.0-only
"""Refit the original Nightline / mars-tw Blender tail hardware (CC BY-SA 4.0).

python -B skins/source/trim29.py [--evidence <audit directory>]
Requires NumPy. Only the fittings are exported. Paint, body, wing, plate text,
light signature and all suspension / flame sockets stay on the original car.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
MOTORS = ROOT / "app/motors"
DEST = MOTORS / "tail24/trim29"
sys.path.insert(0, str(ROOT / "tools/modules"))
from modules import Source, White


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def model(cid, tier="Race"):
    return Source(MOTORS / "platform" / tier / (cid + ".glb"))


def surface(car, name):
    g = car.g
    for part in g["meshes"][0]["primitives"]:
        if g["materials"][part["material"]]["name"] == name:
            a = part["attributes"]
            return tuple(np.array(car.decode(a[k])) for k in ("POSITION", "NORMAL", "TEXCOORD_0")) + (
                np.array(car.decode(part["indices"])).reshape(-1, 3),)
    raise ValueError(name)


def cut(raw, box, triangles):
    # Selection in donor space, in mm. Keep split normals and the donor UV seam.
    p, n, uv, ix = raw
    lo, hi = np.array(box).reshape(2, 3) * .001
    # Weld only for connected-component lookup. The original indices remain
    # intact. The port recess alone shares its edges with a body panel.
    select = np.all((p[ix] >= lo) & (p[ix] <= hi), axis=(1, 2))
    if select.sum() != triangles:
        welded = np.unique(p.round(5),axis=0,return_inverse=True)[1].ravel()
        parent = list(range(len(p)))
        def root(i):
            while parent[i] != i:
                i = parent[i]
            return i
        for a,b,c in welded[ix]:
            parent[root(b)] = parent[root(c)] = root(a)
        owners = np.array([root(j) for j in welded[ix[:,0]]])
        groups = [owners==j for j in np.unique(owners[select])]
        group, = [g for g in groups if g.sum()==triangles and select[g].all()]
        select = group
    ids = ix[select]
    assert len(ids) == triangles, (box, len(ids))
    picked, local = np.unique(ids, return_inverse=True)
    return p[picked], n[picked], uv[picked], local.reshape(-1, 3)


def library():
    base = surface(model("c04"), "tail24")
    # The louvres, plinth, strakes and center light are real sections of the
    # Blender mesh. Use one baked sheet, with no copies of any whole rear end.
    die = {
        "louvre": cut(base, (319,508,1874, 537,636,1922), 40),
        "plinth": cut(base, (-243,504,1896, 243,626,1916), 28),
        "valance": cut(base, (-717,87,1859, 717,402,2065), 392),
        "strake": cut(base, (233,87,2031, 248,319,2109), 10),
        "stop": cut(base, (-27,143,2070, 27,183,2085), 10),
        "bezel": cut(base, (-43,131,2050, 43,195,2079), 10),
        "round": cut(base, (536,122,1954, 695,280,2061), 242),
    }
    for shape, key, bounds, count in (
        ("twin","c07",(395,141,2289, 517,261,2396),242),
        ("oval","c06",(422,133,2262, 630,269,2369),242),
        ("hex","c09",(455,119,2484, 597,283,2591),66),
        ("trapezoid","c08",(406,137,2699, 646,265,2806),176)):
        die[shape] = cut(surface(model(key), "tail24"), bounds, count)
    return die


class Assembly:
    def __init__(self, die):
        self.die = die
        self.layers = []

    def fit(self, part, size, center, role, *, shear=0., rake=0., shade=1.):
        # A negative width mirrors a left/right component, including winding.
        p, n, uv, ix = self.die[part]
        unit = (p - p.min(0)) / np.ptp(p, axis=0) - .5
        basis = np.diag(np.array(size, float) / np.ptp(p, axis=0))
        basis[2,0] += rake / np.ptp(p[:,0])
        basis[1,0] += shear / np.ptp(p[:,0])
        xyz = (p - (p.min(0) + p.max(0)) * .5) @ basis.T + center
        normal = n @ np.linalg.inv(basis)
        normal /= np.linalg.norm(normal, axis=1)[:,None]
        if size[0] < 0:
            ix = ix[:,::-1]
        # The donor tubes all have the same six swept rings. Project each
        # profile onto c04's circular lip by ring depth, not screen-space XY.
        if role == 3:
            q = unit[:,:2].copy()
            radii = np.interp(unit[:,2] + .5, [0.,5/106,30/106,74/106,96/106,104/106,1.],
                              [0.,.45,1.16,.76,.84,.98,1.06])
            q *= (radii * .068 / np.maximum(.0001,np.linalg.norm(q,axis=1)))[:,None]
            uv = [.5,.5] + (q + [.615, .201-.53]) * [1/1.92,-1/.96]
            shade = np.interp(unit[:,2]+.5, [0.,.69,.91,1.], [.015,.055,.56,1.])
        elif role == 1:
            # Keep the carbon insert clear of the donor plate and lamps.
            uv = [.323,.822] + unit[:,:2] * [.102,-.268]
        elif role == 2:
            # Clamp border texels to the original carved recess.
            uv = np.clip(uv, [.674,.397], [.774,.514])
        elif role == 4:
            uv = [.493,.881] + unit[:,:2] * [.008,-.026]
        channels = np.tile([role / 8.,1.], (len(p),1))
        channels[:,1] = shade
        self.layers.append((xyz,normal,uv,channels,ix))

    def export(self, cid):
        glb = White("trim29")
        g = glb.g
        g["asset"]["generator"] = "Nightline Rush 29 | rear hardware"
        pos,norm,uv,coat = (np.vstack([z[i] for z in self.layers]) for i in range(4))
        offset = np.cumsum([0]+[len(z[0]) for z in self.layers[:-1]])
        index = np.concatenate([z[4].flatten()+j for z,j in zip(self.layers,offset)])
        assert index.max()<len(pos)<65536 and index.min()>=0
        assert np.isfinite(np.c_[pos,norm,uv,coat]).all()
        assert np.allclose(np.linalg.norm(norm,axis=1),1.)
        assert np.all((uv>=0.) & (uv<=1.))
        # Keep a single surface. UV2 carries the finish index and baked shade.
        attr = {key:glb.field(x.tolist(),"f",x.shape[1],5126,34962,key=="POSITION")
                for key,x in zip(("POSITION","NORMAL","TEXCOORD_0","TEXCOORD_1"),(pos,norm,uv,coat))}
        g["materials"] = [dict(name="trim29", doubleSided=True)]
        g["meshes"] = [dict(name="Trim29", primitives=[dict(attributes=attr,
            indices=glb.field(index.tolist(),"H",1,5123,34963), material=0)])]
        g["nodes"] = [dict(name="Trim29",mesh=0)]
        g["scenes"][0]["nodes"] = [0]
        out = DEST / (cid+".glb")
        out.write_bytes(glb.pack())
        config = Path(str(out)+".import")
        if not config.exists():
            ref = (MOTORS/"platform/Parts"/(cid+".glb.import")).read_text("utf8")
            config.write_text("[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\n\n[params]\n"+
                              ref.split("[params]\n")[1].replace("meshes/light_baking=1","meshes/light_baking=0")
                              .replace("meshes/create_shadow_meshes=true","meshes/create_shadow_meshes=false")
                              .replace("meshes/ensure_tangents=true","meshes/ensure_tangents=false"),"utf8",newline="\n")
        return out, len(index)//3, pos


def fit_car(cid, car, die):
    source = model(cid)
    studio = model(cid,"Showroom")
    for name in ("Plate","JetR","JetL","LampR","LampL"):
        assert source.nodes[name]["translation"] == studio.nodes[name]["translation"]
    x,y,z = source.nodes["JetR"]["translation"]
    _,py,pz = source.nodes["Plate"]["translation"]
    shell = car["shell"]
    wide = shell["width"] * .005
    tail = shell["tail"]
    tall = x > .58
    sport = x < .45
    quad = shell["shape"] in ("muscle","box","longnose","bridge") or shell["feature"]=="engine"
    blade = tail in ("grid","tower","pillar","fang")
    style = ("twin" if quad else "hex" if sport or tail in ("arrow","cross","claw") else
             "trapezoid" if blade else "oval" if tail in ("bar","orbit","boomerang","blade") else "round")
    # Fit the two/four original pipes rather than centering quad tips over the gap.
    span = .132 if quad else .221 if sport else .191
    gap = x - (.0695 if quad else 0.) - span*.5 - .022
    top = min(py-.09, .31 if tall else .234 if sport else .264)
    body = Assembly(die)
    body.fit("valance", (gap*2.,top-.079,.094), (0.,(.079+top)*.5,z-.067), 1)
    count = 2 if sport else 3 if quad else 5 if tall else 4
    for a in np.linspace(.24,.94,count):
        for s in (-1,1):
            body.fit("strake",(.014,top*.84-.078,.091),(s*gap*a,(top*.84+.078)*.5,z-.045-.025*a**3),
                     5, shade=.82 if a>.91 else .29)
    body.fit("bezel",(.18,.067,.052),(0.,.155,z-.025),1)
    body.fit("stop",(.145 if sport else .108,.032,.018),(0.,.155,z-.004),4)
    body.fit("plinth",(.51,.15,.034),(0.,py,pz-.021),5,shade=.72)
    body.fit("plinth",(.485,.13,.009),(0.,py,pz-.0065),0)
    # Locate the stock lamp edges before fitting the paired ventilation ports.
    leds = surface(source,"led")[0]
    lens = leds[(leds[:,2] > z-.27) & (abs(leds[:,1]-py)<.076) & (leds[:,0]>.28)]
    outer = min(wide*.70, lens[:,0].min()-.025 if len(lens) else .705)
    # Short tails put a high exhaust or tall lens in the normal port pocket.
    lo = max(py-.062, y + span*.5+.012)
    hi = py+.062
    if hi-lo < .049 and sport:
        outer = min(wide*.738, .717)
        inner = x + span*.5 + .018
        lo = py-.054
    elif hi-lo < .049:
        outer = gap
        inner = .285
        lo = py-.054
    else:
        inner = .285
    assert outer-inner > .06, (cid,lo,hi,inner,outer)
    # A curved bezel, stepped duct and marker blade follow each shoulder.
    pitch = (.011 if blade else -.008) if hi-lo>.07 else 0.
    for s in (-1,1):
        for dx in ((-.0695,.0695) if quad else (0.,)):
            cy = span * (1. if style!="oval" and style!="trapezoid" else .88)
            body.fit(style,(span,cy,.045),(s*(x+dx),y,z-.0235),3)
        w = outer-inner
        cx = s*(inner+outer)*.5
        cy = (lo+hi)*.5
        rake = -.028 if tall else -.02
        body.fit("plinth",(s*(w+.022),hi-lo+.014,.055),(cx,cy,pz-.053),5,rake=rake,shear=pitch,shade=.42)
        body.fit("louvre",(s*w,hi-lo,.039),(cx,cy,pz+.007),2,rake=rake*.44,shear=pitch)
        body.fit("stop",(s*w*.72,.012,.023),(cx,hi-.01,pz+.021),4,rake=rake*.65,shear=pitch*.72)
    out,tris,pos = body.export(cid)
    assert np.max(abs(pos[:,0])) < wide and pos[:,1].min() > .045 and tris<2400
    return out, dict(id=cid, name=car["name"],tail=tail, profile=style, pipes=4 if quad else 2,
                     jet=[round(v,4) for v in (x,y,z)],plate=[round(v,4) for v in (py,pz)],
                     fins=count*2, port_width_mm=round(w*1000), triangles=tris, surfaces=1,
                     bytes=out.stat().st_size, sha256=sha(out))


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--evidence", type=Path)
    evidence = args.parse_args().evidence
    dest = DEST
    dest.mkdir(exist_ok=True, parents=True)
    cars = json.loads((ROOT/"app/data/catalog.json").read_text("utf8"))["cars"]
    existing = {p.name[:-8] for p in (MOTORS/"tail24").glob("*_map.png")}
    assert len(existing)==12 and len(cars)==95
    report, skins, die = [], [], library()
    for cid, car in cars.items():
        if cid in existing:
            continue
        out, row = fit_car(cid,car,die)
        report.append(row)
        skins.append(dict(path=out.relative_to(ROOT).as_posix(),source="skins/source/trim29.py",
                          author="Nightline Rush / mars-tw",license="CC-BY-SA-4.0",
                          rebuild="python -B skins/source/trim29.py ; refit the original Race hardware to this car.",
                          sha256=row["sha256"],sourceSha256=sha(Path(__file__))))
    assert len(report)==83 and len({o["sha256"] for o in report})==83
    if evidence:
        evidence.mkdir(parents=True, exist_ok=True)
        for name,rows in (("fit.json",report),("skin.json",skins)):
            (evidence/name).write_text(json.dumps(rows,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")
    print(len(report),"sets,",sum(o["bytes"] for o in report),"bytes,",
          max(o["triangles"] for o in report),"triangles max per vehicle")


if __name__ == "__main__":
    main()
