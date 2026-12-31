"""Build the kitchen game's close-up models. Coordinates in this file use Godot axes."""
import bpy
import math
import random
import sys
from mathutils import Vector
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[-1])
out.mkdir(exist_ok=True)
rng = random.Random(741)
tau = math.tau
V = Vector


def xyz(p):
    return p[0], -p[2], p[1]


def mat(name, rgb, roughness=0.8):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgb, 1)
    bs.inputs["Roughness"].default_value = roughness
    return m


def group(name):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    return obj


def mesh(parent, name, verts, faces, materials, indices=None, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata([xyz(v) for v in verts], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for m in materials:
        data.materials.append(m)
    # Close surfaces and orient connected faces, including mirrored ear cups.
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    for i, f in enumerate(data.polygons):
        f.use_smooth = smooth
        if indices:
            f.material_index = indices[i]
    return obj


def loft(parent, name, rings, materials, bands=None):
    n = len(rings[0])
    faces, ids = [], []
    for i in range(len(rings)-1):
        for j in range(n):
            k = (j+1) % n
            faces.append((i*n+j, i*n+k, (i+1)*n+k, (i+1)*n+j))
            ids.append(bands[i] if bands else 0)
    faces.extend([tuple(reversed(range(n))), tuple(range((len(rings)-1)*n, len(rings)*n))])
    ids.extend([ids[0], ids[-1]])
    return mesh(parent, name, sum(rings, []), faces, materials, ids)


def ell(parent, name, pos, radii, m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=xyz(pos))
    o = bpy.context.object
    o.name = name
    o.parent = parent
    o.scale = radii[0], radii[2], radii[1]
    o.data.materials.append(m)
    for f in o.data.polygons:
        f.use_smooth = True
    return o


def tube(parent, name, points, widths, m):
    rings = []
    for i, point in enumerate(points):
        tangent = (V(points[min(i+1,len(points)-1)])-V(points[max(0,i-1)])).normalized()
        a = tangent.orthogonal().normalized() if i == 0 else (a-tangent*a.dot(tangent)).normalized()
        b = tangent.cross(a)
        rings.append([V(point)+widths[i]*(a*math.cos(tau*j/8)+b*math.sin(tau*j/8)) for j in range(8)])
    loft(parent,name,rings,[m])


coat = mat("Honey chestnut",(.30,.155,.068))
belly = mat("Cream muzzle and bib",(.70,.46,.245))
fur = [mat("Guard hair "+str(i), c) for i,c in enumerate(
    [(.25,.122,.053),(.31,.158,.071),(.37,.20,.097),(.50,.30,.15),(.65,.42,.22)])]
skin = mat("Warm rose velvet",(.61,.304,.255))
ear_skin = mat("Inner ear",(.50,.22,.17))
ear_shadow = mat("Concha",(.29,.105,.082))
eye = mat("Glossy brown cornea",(.012,.007,.004),.13)
glint = mat("Catchlight",(.94,.90,.75),.16)
nose = mat("Nose leather",(.36,.126,.116),.48)
whisker = mat("Whisker",(.37,.265,.18))
claw = mat("Claw tips",(.77,.61,.47),.42)


def pelt(parent, sections, fibers):
    # Catmull-Rom sections give the back, brow and snout their own contours.
    rows = []
    sections = list(map(V,sections))
    for i in range(len(sections)-1):
        a,b,c,d = [sections[min(max(j,0),len(sections)-1)] for j in [i-1,i,i+1,i+2]]
        for j in range(6):
            t = j/6
            rows.append((2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)/2)
    rows.append(sections[-1])
    def surface(row, angle):
        x,y,ry,rz = row
        return V((x,y+max(.002,ry)*math.sin(angle),max(.002,rz)*math.cos(angle)))
    rings = [[surface(row,tau*j/64) for j in range(64)] for row in rows]
    body = loft(parent,"Sculpted pelt",rings,[coat,belly])
    for face in body.data.polygons:
        face.material_index = int(face.normal.z < -.63)
    verts, faces, ids = [], [], []
    for _ in range(fibers):
        i = rng.randrange(1,len(rows)-2)
        row = rows[i].lerp(rows[i+1],rng.random())
        angle = rng.random()*tau
        base = surface(row,angle)
        around = (surface(row,angle+.012)-base).normalized()
        along = (surface(rows[i+1],angle)-surface(rows[i-1],angle)).normalized()
        normal = along.cross(around).normalized()
        if normal.dot(V((0,math.sin(angle),math.cos(angle)))) < 0: normal.negate()
        tip = base-along*rng.uniform(.011,.025)+normal*rng.uniform(.002,.007)
        w = rng.uniform(.0012,.0023)
        k = len(verts)
        verts.extend([base-around*w,base+around*w,tip])
        faces.append((k,k+1,k+2))
        ids.append(rng.choice([3,4]) if math.sin(angle)<-.60 else rng.choice([0,1,1,2,2,3]))
    mesh(parent,"Short directional coat",verts,faces,fur,ids,False)


body = group("Torso")
pelt(body,[(-.32,0,.012,.015),(-.26,.002,.16,.17),(-.11,.006,.218,.234),
           (.07,.015,.201,.207),(.21,.014,.16,.17),(.31,.018,.12,.13),(.35,0,.018,.022)],8100)
for part in body.children:
    part.rotation_euler.y=-1.46
ell(body,"Velvet tummy",(.151,-.044,0),(.089,.216,.149),belly)
knit=mat("Cranberry scarf",(.48,.022,.028),.91)
stripe=mat("Scarf piping",(.81,.25,.12),.83)
for cy,rx,rz in [(.26,.173,.19),(.309,.162,.183)]:
    rings=[]
    for angle in [tau*j/12 for j in range(12)]+[tau]:
        rings.append([(.025+(rx+.028*math.cos(angle))*math.cos(a),cy+.034*math.sin(angle)+.017*math.sin(a),
                       (rz+.025*math.cos(angle))*math.sin(a)) for a in [tau*i/48 for i in range(48)]])
    loft(body,"Folded scarf collar",rings,[knit])
ell(body,"Side knot",(-.109,.255,.148),(.084,.063,.068),knit)
for length,offset in [(.34,.01),(.24,-.042)]:
    rings=[]
    for j in range(16):
        t=j/15
        x=-.108-.19*math.sin(t*1.58)-offset
        y=.248-length*t
        z=.147+offset+.03*math.sin(t*4.8)
        w=.050*(1-.25*t)
        rings.append([(x-.015,y,z-w),(x+.015,y,z-w),(x+.015,y,z+w),(x-.015,y,z+w)])
    loft(body,"Striped scarf ends",rings,[knit,stripe],[1 if j in (10,12) else 0 for j in range(15)])
head = group("Head")
pelt(head,[(-.335,.025,.023,.026),(-.279,.034,.21,.214),(-.16,.041,.305,.298),
           (.018,.04,.328,.308),(.15,.014,.276,.268),(.26,-.018,.172,.199),
           (.36,-.046,.097,.126),(.437,-.037,.049,.057)],7900)
ell(head,"Heart nose",(.432,-.016,0),(.06,.048,.066),nose)
iris=mat("Amber iris",(.177,.084,.031),.27)
for z in [-.022,.022]:
    ell(head,"Incisor",(.336,-.133,z),(.023,.044,.022),glint)
for side in [-1,1]:
    ell(head,"Cream whisker pad",(.296,-.078,.093*side),(.136,.091,.098),belly)
    ell(head,"Iris",(.154,.105,.237*side),(.083,.103,.055),iris)
    ell(head,"Pupil",(.172,.109,.263*side),(.067,.082,.044),eye)
    ell(head,"Eye sparkle",(.193,.146,.296*side),(.023,.022,.012),glint)
    ell(head,"Secondary glint",(.155,.093,.304*side),(.009,.009,.005),glint)
    tube(head,"Soft brow",[(.084,.21,.219*side),(.141,.223,.218*side),(.20,.206,.203*side)],
         [.009,.019,.006],coat)
    rings=[]
    for r,depth in [(.018,-.012),(.55,-.009),(.90,.018),(1,.045),(.94,.063),(.77,.047),(.48,.009),(.08,.006)]:
        ring=[]
        for j in range(48):
            a=tau*j/48
            u,v=r*math.cos(a),r*math.sin(a)
            ring.append((.15*u-.047*v+depth*.77,.145+.228*v,
                         side*(-.159*u+depth*.69+.067*v)))
        rings.append(ring)
    ear = group("FarEar" if side < 0 else "NearEar")
    loft(ear,"Cupped ear",rings,[coat,skin,ear_skin,ear_shadow],[0,0,0,1,1,2,3])
    for j in range(6):
        t=j/5
        points=[(.317,-.103+.047*t,side*.18),
                (.305-.05*t,-.09+.074*t,side*.256),
                (.29-.12*t,-.077+.10*t,side*.377),
                (.26-.20*t,-.10+.15*t,side*(.47+.075*t))]
        tube(head,"Tapered whisker",points,[.003,.0026,.0016,.0006],whisker)
        ell(head,"Whisker follicle",points[0],(.006,.005,.005),nose)

for name,long in [("HindPaw",True),("FrontPaw",False)]:
    root=group(name)
    s=1 if long else .82
    tube(root,"Hind leg" if long else "Bent forearm",
         [(-.032,.18,0),(-.051,.114,.004),(-.026,.052,0),(.003,.022,0)],
         [.061,.071,.052,.039] if long else [.048,.052,.039,.030],coat)
    ell(root,"Heel",(-.022,.038,0),(.073*s,.059,.046),coat)
    ell(root,"Palm",(.039,0,0),(.082*s,.038,.049),skin)
    for j in range(4):
        z=(j-1.5)*.024
        x=.110*s-.012*abs(j-1.5)
        tube(root,"Toe",[(.055,0,z*.6),(x,-.011,z),(x+.027,-.012,z*1.22)],[.016,.012,.005],skin)
        ell(root,"Nail",(x+.026,-.010,z*1.22),(.011,.004,.005),claw)

tail=group("Tail")
points=[(-.50*i/39,.11*math.sin(i/39*tau)-.07*i/39,.14*math.sin(i/39*math.pi)) for i in range(40)]
tube(tail,"Tapered tail",points,[.043*(1-i/41)**.79 for i in range(40)],skin)

wafer=group("Cookie")
cocoa=mat("Dutch cocoa",(.055,.027,.016))
crust=mat("Baked edge",(.088,.046,.027))
stamp=mat("Pressed cocoa",(.105,.057,.034))
cream=mat("Vanilla filling",(.84,.73,.52))
def biscuit_rings(name,profile,materials,bands,side=1):
    rings=[]
    for radius,z,rib in profile:
        ring=[]
        for j in range(512):
            a=tau*j/512
            r=radius+rib*(.5+.5*math.cos(64*a))+.002*math.sin(23*a+1.8*z)
            ring.append((r*math.cos(a),r*math.sin(a),side*z))
        rings.append(ring)
    loft(wafer,name,rings,materials,bands)
biscuit_rings("Cream ribbon",[(.72,-.117,0),(.753,-.092,.006),(.75,-.03,.008),(.754,.04,.007),(.751,.094,.006),(.72,.117,0)],[cream],[0]*5)
for side in [-1,1]:
    biscuit_rings("Fluted wafer",[(.73,.095,0),(.78,.108,.014),(.786,.139,.014),(.784,.251,.014),(.77,.279,.013),(.736,.30,0),(.710,.312,0),(.696,.304,0),(.674,.31,0),(.651,.30,0),(.015,.30,0)],[cocoa,crust],[0,1,0,1,1,0,1,0,1,0],side)
    for i in range(16):
        a=tau*i/16
        for j in range(4):
            b=tau*j/4+a
            x=.56*math.cos(a)+.043*math.cos(b)
            y=.56*math.sin(a)+.043*math.sin(b)
            ell(wafer,"Rosette petal",(x,y,side*.305),(.034,.034,.019),stamp)
    ring=[(.396*math.cos(tau*j/80),.181*math.sin(tau*j/80),side*.312) for j in range(81)]
    tube(wafer,"Oval seal",ring,[.014]*81,stamp)
    text=bpy.data.curves.new("Pressed lettering","FONT")
    text.body="OREO"
    text.align_x=text.align_y="CENTER"
    text.size=.225
    text.extrude=.007
    text.bevel_depth=.0025
    label=bpy.data.objects.new("Lettering",text)
    bpy.context.collection.objects.link(label)
    label.parent=wafer
    label.location=xyz((0,0,side*.309))
    label.rotation_euler=(math.pi/2*side,0,0 if side==1 else math.pi)
    text.materials.append(stamp)
    bpy.context.view_layer.objects.active=label
    bpy.ops.object.select_all(action='DESELECT')
    label.select_set(True)
    bpy.ops.object.convert(target="MESH")

# Batch each animated part into one mesh while retaining its material slots.
for root in [body,head,tail,wafer,*[bpy.data.objects[n] for n in ("FrontPaw","HindPaw","FarEar","NearEar")]]:
    children=list(root.children)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in children: obj.select_set(True)
    bpy.context.view_layer.objects.active=children[0]
    bpy.ops.object.join()
    joined=bpy.context.object
    joined.parent=None
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    name=root.name
    bpy.data.objects.remove(root,do_unlink=True)
    joined.name=name
    bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),export_format="GLB",use_selection=True,export_yup=True)
