"""Build the practice room's furniture in Blender. Export local Z-up meshes as glTF."""
import bpy
import bmesh
import math
import random
import sys
from mathutils import Vector
from pathlib import Path
import numpy as np

bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = Path(sys.argv[-1])
rng = random.Random(137)
TAU = math.tau


def material(name, rgb, rough=.5, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgb, 1)
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = rough
    return m


def grain(m):
    y, x = np.mgrid[:512, :512] / 512
    phase = TAU * (19*y + .33*np.sin(TAU*x) + .11*np.sin(TAU*(3*x+y)))
    tone = .53 + .10*np.sin(phase) + .055*np.sin(phase*3+.4) + .08*np.sin(TAU*3*y) + np.random.default_rng(14).normal(0,.024,x.shape)
    rgba = np.ones((512,512,4),np.float32)
    rgba[:,:,:3] = tone[:,:,None]*[.94,.59,.35]
    image = bpy.data.images.new("Quarter-sawn walnut",512,512)
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    m.node_tree.links.new(tex.outputs["Color"],m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])


wood = material("Waxed walnut",(.27,.12,.045),.35)
grain(wood)
edge = material("Turned walnut",(.17,.066,.028),.36)
honey = material("Golden inlay",(.56,.30,.105),.36)
ebony = material("French polished ebonised wood",(.021,.016,.015),.23)
ebedge = material("Lacquered rim",(.046,.032,.027),.27)
gold = material("Antique piano brass",(.62,.34,.097),.28,.55)
wire = material("Copper wound strings",(.59,.32,.12),.36,.45)
brass = material("Satin hardware",(.34,.21,.09),.34,.48)
ivory = material("Warm ivory",(.88,.81,.67),.28)
felt = material("Burgundy felt",(.28,.033,.039),.96)
leather = material("Oxblood leather",(.15,.037,.025),.58)
ceramic = material("Celadon glaze",(.21,.46,.388),.22)
blue = material("Underglaze band",(.062,.21,.22),.3)
red = material("Carmine apple",(.54,.035,.026),.34)
green = material("Green pear",(.36,.46,.086),.52)
orange = material("Mandarin rind",(.87,.26,.024),.74)
leaf = material("Fresh leaf",(.085,.21,.058),.59)
cream = material("Oatmeal linen",(.76,.65,.50),.91)
rug = material("Woven wine red",(.22,.056,.05),.96)
paper = material("Sheet music",(.85,.77,.60),.82)
ink = material("Printer ink",(.069,.049,.033))


def obj(name, verts, faces, m, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    mesh.materials.append(m)
    for p in mesh.polygons: p.use_smooth=smooth
    return o


def bevel(o,r):
    if r:
        mod=o.modifiers.new("Rounded edges","BEVEL")
        mod.width=r
        mod.segments=3
        o.modifiers.new("Face normals","WEIGHTED_NORMAL")
    return o


def box(name,p,s,m,r=0):
    x,y,z=[v/2 for v in s]
    o=obj(name,[(a*x,b*y,c*z) for c in [-1,1] for b in [-1,1] for a in [-1,1]],
          [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],m)
    o.location=p
    return bevel(o,r)


def lathe(name,p,profile,m,n=48,aspect=1,lobes=0):
    verts=[]
    for z,r in profile:
        for k in range(n):
            a=TAU*k/n
            radius=r*(1+lobes*math.cos(5*a))
            verts.append((radius*math.cos(a),radius*aspect*math.sin(a),z))
    faces=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(profile)-1) for j in range(n)]
    faces.extend([tuple(range(n)),tuple(range(len(verts)-n,len(verts)))])
    o=obj(name,verts,faces,m,True)
    o.location=p
    return o


def rod(name,a,b,r,m,r2=None,n=12):
    a,b=Vector(a),Vector(b)
    o=lathe(name,a,[(0,r),((b-a).length,r if r2 is None else r2)],m,n)
    o.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler()
    return o


def slab(name,outline,z,h,m,r=.04):
    n=len(outline)
    o=obj(name,[(x,y,t) for t in [0,h] for x,y in outline],
          [tuple(range(n)),tuple(range(n,n*2))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)],m)
    o.location.z=z
    return bevel(o,r)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.convert(target="MESH")
    for o in list(bpy.context.selected_objects):
        if wood not in list(o.data.materials): continue
        uv=o.data.uv_layers.new(name="Grain")
        for f in o.data.polygons:
            for i in f.loop_indices:
                v=o.data.vertices[o.data.loops[i].vertex_index].co
                a,b=(v.x,v.y) if abs(f.normal.z)>.65 else (v.z, v.y if abs(f.normal.x)>.65 else v.x)
                uv.data[i].uv=(a/7,b/3)
    bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.context.object.name=name
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",use_selection=True)
    bpy.ops.object.delete()


def fruit(name,x,y,z,kind,s=1):
    if kind=="apple":
        profile=[(.04,.08),(.01,.20),(.09,.39),(.28,.52),(.53,.58),(.79,.53),(.93,.41),(.96,.29),(.87,.10),(.83,.018)]
        m=red
    elif kind=="pear":
        profile=[(.02,.08),(.04,.23),(.20,.41),(.44,.47),(.68,.40),(.87,.24),(1.06,.17),(1.23,.14),(1.27,.02)]
        m=green
    else:
        profile=[(.02,.04),(.06,.23),(.18,.38),(.38,.45),(.57,.38),(.71,.23),(.75,.04)]
        m=orange
    lathe(name,(x,y,z),[(h*s,r*s) for h,r in profile],m,64,lobes=.026 if kind=="apple" else .012)
    top=z+s*profile[-1][0]
    rod("Stalk",(x,y,top-.04*s),(x+.075*s,y+.03*s,top+.16*s),.032*s,edge,.019*s)
    verts=[(x+.04*s,y,top+.11*s),(x+.17*s,y-.095*s,top+.20*s),(x+.47*s,y+.06*s,top+.18*s),
           (x+.19*s,y+.12*s,top+.23*s),(x+.21*s,y+.025*s,top+.27*s)]
    obj("Leaf",verts,[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],leaf)


# Table top with a moulded lip, cabriole-like turned legs and a shallow fruit bowl.
lathe("Elliptical walnut top",(0,0,4.81),[(0,4.96),(.07,5.10),(.19,5.18),(.30,5.12),(.33,5.02)],wood,96,.65)
lathe("Inlaid rim",(0,0,4.88),[(0,5.08),(.045,5.14)],honey,96,.65)
for x in [-3.4,3.4]:
    for y in [-1.82,1.82]:
        profile=[(0,.25),(.09,.30),(.23,.33),(.34,.21),(.65,.18),(1.7,.25),(2.8,.34),(3.0,.23),
                 (3.13,.32),(3.25,.38),(3.58,.41),(3.8,.26),(3.92,.36),(4.08,.32),(4.83,.33)]
        lathe("Turned table leg",(x,y,0),profile,edge,32)
        lathe("Leg collar",(x,y,3.11),[(0,.32),(.055,.35)],honey,32)
for y in [-1.82,1.82]: box("Apron",(0,y,4.46),(7.06,.23,.76),wood,.07)
for x in [-3.4,3.4]: box("Side apron",(x,0,4.46),(.23,3.82,.76),wood,.07)
# A narrow woven runner drapes over the front edge.
rows=[(2.7,5.16),(1.0,5.16),(-1.4,5.16),(-3.07,5.16),(-3.28,5.08),(-3.37,4.88),(-3.39,4.36),(-3.43,3.94)]
def ribbon(x,w,m,lift):
    verts=[(x+u,y-lift,z+lift+.024*math.sin(u*9)) for y,z in rows for u in [-w/2,0,w/2]]
    obj("Woven runner",verts,[(i*3+j,i*3+j+1,i*3+j+4,i*3+j+3) for i in range(len(rows)-1) for j in range(2)],m)
ribbon(0,2.24,cream,0)
for x in [-.94,-.83,.83,.94]: ribbon(x,.046,felt,.011)
lathe("Footed ceramic fruit bowl",(0,0,5.18),[(0,.63),(.13,.68),(.21,.55),(.33,.73),(.53,1.16),
      (.81,1.58),(.93,1.65),(.99,1.63),(.99,1.54),(.82,1.46),(.57,1.04),(.40,.60),(.38,.01)],ceramic,72)
lathe("Painted bowl rim",(0,0,5.18),[(.89,1.633),(.93,1.657),(.95,1.655)],blue,72)
for args in [(-.65,-.26,5.89,"apple",1.15),(.36,-.52,5.94,"apple",1.03),(.83,.27,5.89,"pear",1.15),
             (-.3,.58,5.98,"mandarin",1.22),(-.20,.12,6.43,"pear",1.02)]:
    fruit("Orchard fruit",*args)
fruit("Loose mandarin",2.45,-.75,5.15,"mandarin",1.05)
export("OrchardTable")

# Concert grand viewed from the keyboard. A sampled curved right rim narrows into the tail.
outline=[(-4.2,-1.63),(4.2,-1.63),(4.2,-.35)]
def cubic(p,a,b,c,n=14):
    for i in range(1,n+1):
        t=i/n
        outline.append(tuple((1-t)**3*p[k]+3*(1-t)**2*t*a[k]+3*(1-t)*t*t*b[k]+t**3*c[k] for k in (0,1)))
cubic(outline[-1],(4.3,2.0),(1.08,1.72),(.49,4.15))
cubic(outline[-1],(.02,6.28),(-.6,7.1),(-2.3,7.10))
cubic(outline[-1],(-3.68,7.10),(-4.2,6.48),(-4.2,5.75))
slab("Curved piano case",outline,3.32,1.02,ebony,.12)
slab("Rim moulding",outline,3.29,.15,ebedge,.055)
inside=[(x*.94,y*.95+.04) for x,y in outline]
slab("Soundboard",inside,4.345,.055,wood,.015)
for i in range(46):
    x=-3.64+i*.153
    length=max(.6,6.55-(x+3.65)*.89)
    rod("Strings",(x,-.83,4.48),(x-.12,length,4.48),.009,wire,n=6)
for x,end in [(-3.51,5.88),(-2,5.9),(-.25,3.5),(1.8,1.55)]:
    rod("Cast plate rib",(x,-.94,4.48),(x-.27,end,4.55),.077,gold)
box("Damper felt",(0,-.80,4.54),(7.56,.105,.09),felt)
# The lid pivots on the straight left rim; keep the keyboard and strings visible.
lid_outline=[(x,max(y,-1.1)) for x,y in outline]
lid_outline=[p for i,p in enumerate(lid_outline) if i==0 or p!=lid_outline[i-1]]
lid=slab("Raised lid",[(x+4.18,y) for x,y in lid_outline],4.52,.16,ebony,.047)
lid.location.x=-4.18
lid.rotation_euler.y=-math.radians(27)
rod("Lid prop",(2.22,1.0,4.45),(1.64,1.0,7.47),.076,edge)
box("Keybed",(0,-1.99,3.80),(8.67,1.37,.33),ebony,.07)
# The keyboard is built in Godot so each key can move and sound independently.
for x in [-4.06,4.06]: box("Cheek block",(x,-1.99,4.21),(.44,1.30,.57),ebony,.065)
box("Fallboard",(0,-1.48,4.56),(8.13,.3,.85),ebedge,.10)
box("Brass lock",(0,-1.645,4.63),(.5,.033,.11),gold,.025)
for x,y in [(-3.54,-1.84),(3.54,-1.84),(-2.15,5.68)]:
    lathe("Concert leg",(x,y,.29),[(0,.16),(.19,.19),(.29,.14),(2.20,.28),(2.53,.31),(2.68,.24),(2.8,.34),(3.21,.34)],ebony,32)
    lathe("Caster",(x,y,0),[(0,.20),(.12,.24),(.26,.23),(.31,.17)],gold,24)
for x in [-.63,.63]: rod("Lyre post",(x,-.76,1.0),(x,-.76,3.51),.09,ebedge)
box("Pedal lyre",(0,-.78,.86),(1.74,.48,.36),ebony,.13)
for x in [-.39,0,.39]: rod("Damper pedal",(x,-.79,.84),(x,-1.35,.71),.077,gold,.112)
# Open score on a sloped music rest. Ink and staves are actual geometry.
stand=box("Music rack",(0,-.65,5.49),(3.53,.17,1.87),ebony,.10)
stand.rotation_euler.x=-.17
cover=box("Score cover",(0,-.774,5.50),(3.14,.075,1.72),leather,.023)
cover.rotation_euler.x=-.17
spine=box("Score spine",(0,-.833,5.50),(.12,.105,1.70),leather,.028)
spine.rotation_euler.x=-.17
for side in [-1,1]:
    page=box("Score page",(side*.77,-.823,5.50),(1.48,.055,1.63),paper,.022)
    page.rotation_euler.x=-.17
    for system in range(3):
        for line in range(5):
            z=5.03+system*.42+line*.045
            box("Staff",(side*.77,-.865+(z-5.50)*.17,z),(1.19,.012,.009),ink)
        for note in range(6):
            z=5.05+system*.42+rng.randrange(7)*.023
            x=side*.77-.49+note*.18
            box("Note",(x,-.885+(z-5.50)*.17,z),(.051,.014,.035),ink,.009)
            box("Stem",(x+.023,-.885+(z-5.50)*.17,z+.053),(.009,.014,.11),ink)
# Bench and carpet as part of the instrument setting.
cushion=box("Bench cushion",(0,-5.20,2.07),(3.59,1.55,.44),leather,.21)
# Keep the rounded lip and underside. The central leather panel and its
# collision are supplied by the spring-driven height field in Godot.
bpy.context.view_layer.objects.active=cushion
for modifier in list(cushion.modifiers):
    bpy.ops.object.modifier_apply(modifier=modifier.name)
bm=bmesh.new()
bm.from_mesh(cushion.data)
top=max((f for f in bm.faces if f.normal.z>.9999),key=lambda f:f.calc_area())
outer=list(top.verts)
z=top.calc_center_median().z
hx=max(abs(v.co.x) for v in outer)
hy=max(abs(v.co.y) for v in outer)
assert hx>=1.55 and hy>=.55
inner=[bm.verts.new((v.co.x*1.55/hx,v.co.y*.55/hy,z)) for v in outer]
bmesh.ops.delete(bm,geom=[top],context="FACES_ONLY")
for i in range(len(outer)):
    j=(i+1)%len(outer)
    bm.faces.new((outer[i],outer[j],inner[j],inner[i]))
bm.to_mesh(cushion.data)
bm.free()
box("Bench frame",(0,-5.20,1.79),(3.38,1.35,.30),edge,.075)
for x in [-1.45,1.45]:
    for y in [-5.7,-4.7]: rod("Bench leg",(x,y,.08),(x,y,1.78),.11,edge,.18)
box("Carpet",(0,.42,.025),(12.1,16.1,.05),rug,.025)
for x in [-5.66,5.66]: box("Carpet piping",(x,.42,.054),(.11,15.5,.012),honey)
for y in [-7.28,8.12]: box("Carpet piping",(0,y,.055),(11.4,.11,.012),honey)
for y in [-7.11,7.94]:
    for i in range(25):
        diamond=box("Woven lozenge",(-5.27+.44*i,y,.063),(.13,.13,.012),cream)
        diamond.rotation_euler.z=math.pi/4
# The carpet lies on the playfield, so its pile stays thin at concert scale.
for o in bpy.context.scene.objects:
    if o.name.startswith(("Carpet","Woven lozenge")):
        o.location.z *= .06
        o.scale.z *= .06

# Bake the structural surfaces in the same local coordinates as the visible grand.
# Leave the playable keys to Godot and keep small decorative details off the walkable surfaces.
solid_parts = ("Curved piano case","Rim moulding","Soundboard","Raised lid","Lid prop",
               "Keybed","Cheek block","Fallboard","Concert leg","Caster","Lyre post",
               "Pedal lyre","Damper pedal","Music rack","Score cover","Score spine","Score page",
               "Bench cushion","Bench frame","Bench leg")
graph = bpy.context.evaluated_depsgraph_get()
faces = []
for part in bpy.context.scene.objects:
    if not part.name.startswith(solid_parts):
        continue
    evaluated = part.evaluated_get(graph)
    geom = evaluated.to_mesh()
    geom.calc_loop_triangles()
    for triangle in geom.loop_triangles:
        for index in reversed(triangle.vertices):  # Godot uses clockwise fronts.
            v = evaluated.matrix_world @ geom.vertices[index].co
            faces.append(f"{v.x:.6f},{v.z:.6f},{-v.y:.6f}")
    evaluated.to_mesh_clear()
(OUT/"PianoShell.tres").write_text(
    '[gd_resource type="ConcavePolygonShape3D" format=3]\n\n[resource]\n'
    'backface_collision = true\ndata = PackedVector3Array(' + ','.join(faces) + ')\n',
    encoding="utf-8")
export("ParlorGrand")
