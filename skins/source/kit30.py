# SPDX-License-Identifier: AGPL-3.0-only
"""Blender 5.2: refit original Nightline meshes; never export a second car.

blender -b --factory-startup -noaudio -t 1 --python-exit-code 1 -P skins/source/kit30.py -- <evidence folder>
"""
import hashlib
import json
from pathlib import Path
import sys

import bpy
import bmesh
import numpy as np

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/modules"))
sys.path.insert(0, str(ROOT / "skins/source"))
from modules import Source, White
from trim29 import library

PLATFORM = ROOT / "app/motors/platform"
OUT = PLATFORM / "kit30.glb"
EVIDENCE = Path(sys.argv[sys.argv.index("--") + 1])
EVIDENCE.mkdir(exist_ok=True, parents=True)
gltf = White("kit30")
gltf.g["asset"]["generator"] = "Nightline Rush / Blender " + bpy.app.version_string
gltf.g["materials"] = [dict(name="kit30", doubleSided=True)]
report = {"generator": gltf.g["asset"]["generator"], "mesh": {}, "anchors": {}}
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
CARBON, PAINT, EDGE, TITANIUM, DARK, COPPER = range(6)


def pieces(source, node, materials):
    # Keep disconnected trim, blade, mount and fender islands independent.
    for material, p, _, _, indices in source.mesh(node):
        if material not in materials:
            continue
        xyz = np.array(p) + source.nodes[node].get("translation", [0, 0, 0])
        faces = np.array(indices).reshape(-1, 3)
        merged = np.unique(xyz.round(5), axis=0, return_inverse=True)[1].ravel()
        parents = list(range(len(xyz)))

        def root(i):
            while parents[i] != i:
                i = parents[i]
            return i

        for a, b, c in merged[faces]:
            parents[root(b)] = parents[root(c)] = root(a)
        tags = np.array([root(i) for i in merged[faces[:, 0]]])
        for tag in np.unique(tags):
            used, local = np.unique(faces[tags == tag], return_inverse=True)
            yield material, xyz[used], local.reshape(-1, 3)


class Fitting:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.weight = self.bm.verts.layers.float.new("light")

    def graft(self, points, faces, finish, weight=1.0):
        # Work in the donor's Y-up coordinates. Split seams before polishing.
        vertices = [self.bm.verts.new(point) for point in points]
        for v, brightness in zip(vertices, np.broadcast_to(weight, len(points))):
            v[self.weight] = float(brightness)
        for triangle in faces:
            if len(set(triangle)) < 3:
                continue
            face = self.bm.faces.new([vertices[i] for i in triangle])
            face.material_index = finish

    def mount(self, donor, size, center, finish, *, slope=0., inward=0., weight=1.):
        p, faces = donor
        unit = (p - p.min(0)) / np.ptp(p, axis=0) - .5
        xyz = unit * size + center
        xyz[:, 1] += slope * unit[:, 2]
        xyz[:, 0] -= inward * unit[:, 2]
        self.graft(xyz, faces[:, ::-1] if np.prod(size) < 0 else faces, finish, weight)

    def finish(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.000015)
        bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=.000003)
        bm.normal_update()
        # Keep the hard rim of a lip, the inside of a bore and the visible
        # carbon skin on different normals even after batching in Godot.
        hard = [e for e in bm.edges if e.is_manifold and
                (e.link_faces[0].material_index != e.link_faces[1].material_index or e.calc_face_angle() > .74)]
        if hard:
            bmesh.ops.split_edges(bm, edges=hard)
        bm.normal_update()
        bm.verts.index_update()
        P = np.array([v.co[:] for v in bm.verts])
        N = np.array([v.normal[:] for v in bm.verts])
        N[np.linalg.norm(N, axis=1) < .5] = (0, 1, 0)
        UV = np.array([(v.link_faces[0].material_index / 8., v[self.weight]) if v.link_faces else (0, 0) for v in bm.verts])
        I = np.array([[v.index for v in f.verts] for f in bm.faces]).ravel()
        assert np.isfinite(np.c_[P, N, UV]).all() and I.max() < len(P) < 65535
        assert len(I) and len(I) % 3 == 0
        g = gltf.g
        attrs = {k: gltf.field(data.tolist(), "f", data.shape[1], 5126, 34962, k == "POSITION")
                 for k, data in zip(("POSITION", "NORMAL", "TEXCOORD_0"), (P, N, UV))}
        prim = dict(attributes=attrs, indices=gltf.field(I.tolist(), "H", 1, 5123, 34963), material=0)
        gltf.marker(self.name, [0., 0., 0.])
        g["nodes"][-1]["mesh"] = len(g["meshes"])
        g["meshes"].append(dict(name=self.name, primitives=[prim]))
        report["mesh"][self.name] = dict(triangles=len(I)//3, extent=np.ptp(P, axis=0).round(4).tolist(),
                                           sha256=hashlib.sha256(P.tobytes()+I.tobytes()).hexdigest())
        bm.free()


def wing(source):
    for style in (4, 5, 6):
        name = "Wing3" if style == 6 else "Wing2"
        mount = np.array(source.nodes[name]["translation"])
        f = Fitting("Blade" + str(style))
        for key, pos, ix in pieces(source, name, ("accent", "carbon")):
            p = pos - mount
            half = np.abs(p[:, 0])
            pole = p[:, 1].min() < .02
            endplate = half.min() > .89
            metal = EDGE if key == "accent" else CARBON
            if style == 4:
                if endplate:
                    continue
                # Road trim, laid back stays and swept tips without endplates.
                p[:, 0] *= .89
                p[:, 2] += half**2 * .205 - .035
                p[:, 1] = p[:, 1] * .70 + (half**2 - .3025) * .065
                if not pole and metal == CARBON:
                    metal = PAINT
            elif style == 5:
                # Tall outer shoulders and a recessed centre channel.
                p[:, 1] = p[:, 1] * .9 + (.24 * (half - .55)**2 + .11 * (half - .55))
                p[:, 2] += (half - .55)**2 * .26
                if endplate and metal == CARBON:
                    metal = PAINT
            else:
                # High double element. Widen the second tier and bring the
                # inner uprights close to the centre of the deck.
                p[:, 0] *= .65 if pole else 1.07
                if pole:
                    p[:, 0] += np.sign(p[:, 0]) * p[:, 1] * .21
                p[:, 1] *= 1.11
                p[:, 2] += p[:, 1] * .14
                if not pole:
                    p[:, 1] += .07 * (half - .5)**2
                    if endplate or (p[:, 1].mean() > .68 and metal == CARBON):
                        metal = PAINT
            f.graft(p, ix, metal)
        f.finish()


def aero(source, stock):
    # Front and rear corners, full side sills and diffuser combs from c06.
    parts = list(pieces(source, "Aero2", ("carbon", "accent")))
    for style in (3, 4, 5, 6):
        f = Fitting("Floor" + str(style))
        for key, p, ix in parts:
            x, y, z = p.mean(0)
            q = p.copy()
            q[:, 2] += .055
            side = np.sign(x)
            finish = EDGE if key == "accent" else CARBON
            fin = len(ix) in (12, 20)
            if fin:
                if style in (3, 5) or (style == 4 and abs(x) > .36):
                    continue
                q[:, 1] = .05 + (q[:, 1] - .05) * (1.77 if abs(x)<.32 else .95)
                q[:, 2] += .075 if style == 6 else .045
            elif len(ix) == 48:
                if style in (3, 4) or y > .23:
                    continue
                for j in range(3 if style == 5 else 2):
                    copy = q.copy()
                    copy[:, 0] += side * (.016 * j)
                    copy[:, 1] += j * (.08 if style == 5 else .103)
                    copy[:, 2] -= np.sign(z) * j * .042
                    f.graft(copy, ix, PAINT if j == 1 else CARBON)
                continue
            elif abs(z) < .4:
                q[:, 1] = .053 + (q[:, 1] - .053) * {3:2.48, 4:1.27, 5:2.2, 6:3.1}[style]
                q[:, 0] += side * {3:.06, 4:.004, 5:.037, 6:.052}[style]
                if style in (3, 5):
                    finish = PAINT if key == "carbon" else DARK
                if style == 5:
                    for j in range(3):
                        rake = q.copy()
                        rake[:, 2] = rake[:, 2] * .14 + .475 + .133*j
                        rake[:, 1] += .09 + .026*j + (rake[:, 2] - .55) * .28
                        rake[:, 0] += .018 * side
                        f.graft(rake, ix, EDGE if key == "accent" else CARBON)
            else:
                q[:, 0] *= {3:1.075, 4:1., 5:1.018, 6:1.067}[style]
                q[:, 2] += np.sign(z) * {3:.01, 4:.155 if z<0 else .03, 5:.04, 6:.095}[style]
                if style == 3 and key == "carbon":
                    finish = PAINT
                if style == 6 and z < 0:
                    shelf = q.copy()
                    shelf[:, 2] += .074
                    shelf[:, 1] += .063
                    f.graft(shelf, ix, EDGE if key == "accent" else PAINT)
            f.graft(q, ix, finish)
        f.finish()
    # Roll out the original front-right n2 fender. The anchors in Godot
    # place the same flares over each axle, regardless of wheelbase.
    for style in (3, 6):
        f = Fitting("Flare" + str(style))
        for key, p, ix in stock:
            if len(ix) not in (252, 84) or p[:, 0].min()<.91 or p[:, 2].max()>-1.1:
                continue
            if key not in ("paint", "carbon"):
                continue
            q = p.copy()
            q[:, 2] += 1.51
            q[:, 0] = .89 + (p[:, 0]-.928)*(1.18 if style == 3 else 1.40)
            q[:, 2] *= 1.04
            q[:, 1] += (p[:, 1]-.35) * (.04 if style == 3 else .07)
            for side in (-1,1):
                f.graft(q * [side,1,1], ix if side>0 else ix[:,::-1],
                        (PAINT if style == 3 else CARBON) if key == "paint" else EDGE)
        f.finish()


def tips(tubes):
    # Native lip, bore and swept sections; mounting plane z=0 follows JetL/R.
    styles = (("round", .226,.216), ("oval",.288,.159), ("hex",.242,.204),
              ("trapezoid",.293,.155), ("twin",.144,.141), ("hex",.105,.109))
    for i, (die,w,h) in enumerate(styles, 1):
        f = Fitting("Tail" + str(i))
        points, _, _, faces = tubes[die]
        unit = (points - points.min(0)) / np.ptp(points, axis=0) - .5
        for x in {5:(-.076,.076), 6:(-.112,0.,.112)}.get(i, (0.,)):
            p = unit * [w,h,.146] + [x,0.,.026]
            if i in (4,6):
                p[:,2] += p[:,1]*.27 - abs(x)*.20
            weight = np.interp(unit[:,2]+.5,[0.,.67,.85,1.],[.008,.04,.36,1.])
            f.graft(p,faces,COPPER if i in (2, 5) else TITANIUM,weight)
        f.finish()


def hoods(stock, tubes):
    # n2 supercharger intake, c22 roof scoop and c04 vent / slat profiles.
    scoop = list(pieces(Source(PLATFORM/"Showroom/c22.glb"), "Coachwork", ("paint","trim")))
    def grab(pool, material, count, test):
        item, = [(p,ix) for k,p,ix in pool if k==material and len(ix)==count and test(p)]
        return item
    cap = grab(scoop,"paint",384,lambda p:p[:,1].min()>1.28)
    slit = grab(scoop,"trim",140,lambda p:p[:,1].min()>1.4 and p[:,2].min()>.14 and p[:,2].max()<.23)
    housing = grab(stock,"paint",140,lambda p:p[:,1].min()>.82 and p[:,2].max()<-1)
    nozzle = grab(stock,"brushed",80,lambda p:abs(p[:,0].mean())<.01 and p[:,1].min()>.81 and p[:,2].max()<-1.49)
    bore = grab(stock,"black",40,lambda p:abs(p[:,0].mean())<.01 and p[:,1].min()>.81 and p[:,2].max()<-1.56)
    slats = tubes["louvre"][0], tubes["louvre"][3]
    for i in range(1,7):
        f = Fitting("Bonnet"+str(i))
        if i in (1,3,6):
            for side in ((0,) if i == 1 else (-1,1)):
                x = side*(.217 if i==6 else .184)
                w = {1:.59,3:.32,6:.408}[i]
                height = {1:.165,3:.101,6:.19}[i]
                f.mount(cap, (w,height*2,.68), (x,-.039,0), PAINT if i==1 else CARBON,
                        inward=.052*side, slope=-.045)
                f.mount(slit,(w*.64,height*.46,.082),(x+side*.016,height*.43,-.246),DARK)
                f.mount(slit,(w*.59,.012,.086),(x+side*.016,height*.45,-.244),EDGE if i==6 else TITANIUM)
                if i==6:
                    f.mount(cap,(.254,.238,.415),(x,.052,.101),PAINT,inward=.061*side,slope=.03)
                    f.mount(slit,(.192,.036,.053),(x+side*.022,.126,-.044),DARK)
        elif i in (2,4):
            for side in ((0,) if i==4 else (-1,1)):
                x=side*.251
                width=.684 if i==4 else .293
                f.mount(housing,(width,.121,.596),(x,-.025,0.),CARBON,inward=side*.056)
                for j in range(6 if i==4 else 4):
                    z=-.224+j*(.089 if i==4 else .132)
                    f.mount(slats,(width*.91,.063,.083),(x-side*z*.086,.047,z),
                            TITANIUM if i==2 else EDGE,slope=.031)
        else:
            f.mount(housing,(.601,.226,.533),(0.,.036,0.),CARBON)
            f.mount(housing,(.536,.094,.47),(0.,.132,.023),PAINT)
            for x in (-.177,0.,.177):
                f.mount(nozzle,(.158,.154,.101),(x,.083,-.275),TITANIUM)
                f.mount(bore,(.149,.144,.006),(x,.083,-.316),DARK)
        f.finish()


def mounts():
    cars=json.loads((ROOT/"app/data/catalog.json").read_text("utf8"))["cars"]
    layouts=json.loads((ROOT/"app/data/modules.json").read_text("utf8"))["cars"]
    for cid,car in cars.items():
        body=Source(PLATFORM/"Showroom"/(cid+".glb"))
        prim=next(p for p in body.g["meshes"][body.nodes["Coachwork"]["mesh"]]["primitives"]
                  if body.g["materials"][p["material"]]["name"]=="paint")
        pts=np.array(body.decode(prim["attributes"]["POSITION"]))
        tri=pts[np.array(body.decode(prim["indices"])).reshape(-1,3)]
        shell=car["shell"]
        z0=body.nodes["Bonnet"]["translation"][2]
        z=z0-min(.47,max(.19,.46*shell["fore"]*.01))
        scale=min(1.,(shell["hood"]*.01 - (z-z0+shell["fore"]*.01)-.048)/.34,
                  (z-z0+shell["fore"]*.01-.113)/.34)
        scale=max(.61,scale)
        # For the four factory superchargers, keep the new bonnet forward of the inlet.
        if shell["feature"]=="blower":
            scale=.85
            z=z0-.392
        a,b,c=tri[:,0],tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]
        det=b[:,0]*c[:,2]-b[:,2]*c[:,0]
        det[np.abs(det)<1.e-10]=np.nan
        def ray(x,z):
            u=((x-a[:,0])*c[:,2]-(z-a[:,2])*c[:,0])/det
            v=(b[:,0]*(z-a[:,2])-b[:,2]*(x-a[:,0]))/det
            hit=(u>=-1.e-5)&(v>=-1.e-5)&(u+v<=1.00001)
            return np.max((a[:,1]+b[:,1]*u+c[:,1]*v)[hit])
        points=[(s,ray(x,z+s*scale)) for x in (.021,.21,.31) for s in (-.25,0.,.25)]
        slope,y=np.polyfit(*np.array(points).T,1)
        y+=.008
        assert .22<y<1.2 and -.2<slope<.58,(cid,y,slope)
        # A named marker stores the local elevation, pitch and z. An auxiliary
        # marker stores the axial scale; neither adds rendering surfaces.
        gltf.marker("Mount_"+cid,[float(y),float(slope),float(z)])
        gltf.g["nodes"][-1]["scale"]=[1.,1.,float(scale)]
        report["anchors"][cid]=dict(hood=[round(i,4) for i in (y,slope,z,scale)],
                                      wing=layouts[cid]["parts"]["Wing3"]["origin"],
                                      nozzle=body.nodes["JetR"]["translation"])


source=Source(PLATFORM/"Parts/c06.glb")
stock=list(pieces(Source(PLATFORM/"Showroom/n2.glb"),"Coachwork",("paint","carbon","black","brushed")))
tubes=library()
wing(source)
aero(source,stock)
tips(tubes)
hoods(stock,tubes)
mounts()
assert len(report["mesh"])==21 and len(report["anchors"])==95
assert len({x["sha256"] for x in report["mesh"].values()})==21
OUT.write_bytes(gltf.pack())
config=Path(str(OUT)+".import")
if not config.exists():
    ref=(PLATFORM/"Parts/c06.glb.import").read_text("utf8")
    params=ref.split("[params]\n")[1].replace("meshes/light_baking=1","meshes/light_baking=0")
    for key in ("create_shadow_meshes","generate_lods","ensure_tangents"):
        params=params.replace("meshes/"+key+"=true","meshes/"+key+"=false")
    config.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n'+params,"utf8",newline="\n")
report["sha256"]=sha(OUT)
skin=[dict(path=OUT.relative_to(ROOT).as_posix(),source="skins/source/kit30.py",author="Nightline Rush / mars-tw",
           license="CC-BY-SA-4.0",rebuild="Blender 5.2 -b --factory-startup -P skins/source/kit30.py -- <audit folder>. Refit original Nightline panels, wheel arches, intakes and exhaust lips.",
           sourceSha256=sha(Path(__file__)),sha256=sha(OUT))]
for name,data in (("skin",skin),("fit",report)):
    (EVIDENCE/(name+".json")).write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")
print("Kit30",len(report["mesh"]),"new fittings",len(report["anchors"]),"cars",OUT.stat().st_size,"bytes")
