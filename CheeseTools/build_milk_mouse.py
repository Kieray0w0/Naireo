"""Build the video-reference milk mouse as one portable mesh with game pose targets."""
import bpy
import bmesh
import math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import milk_stride
import milk_fall_shapes as fall

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[-1]).resolve()
tau = math.tau


def xyz(p):
    return (p[0], -p[2], p[1])


def mat(name, color, roughness):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1)
    bs.inputs["Roughness"].default_value = roughness
    return m


skin = mat("Butterscotch velvet", (.52, .304, .081), .89)
ear_inner = mat("Warm inner ear", (.57, .288, .105), .84)
iris = mat("Sage green iris", (.154, .191, .067), .52)
pupil = mat("Deep olive pupil", (.010, .016, .008), .28)
mouth = mat("Mouth crease", (.072, .030, .012), .92)
glint = mat("Eye reflection", (.67, .725, .57), .25)


def rings_mesh(name, rings, mats, bands=None):
    n = len(rings[0])
    faces = [(i*n+j, i*n+(j+1)%n, (i+1)*n+(j+1)%n, (i+1)*n+j)
             for i in range(len(rings)-1) for j in range(n)]
    faces += [tuple(reversed(range(n))), tuple(range((len(rings)-1)*n, len(rings)*n))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([xyz(p) for row in rings for p in row], [], faces)
    for m in mats:
        mesh.materials.append(m)
    for i, poly in enumerate(mesh.polygons):
        poly.use_smooth = True
        if bands:
            poly.material_index = bands[min(i//n, len(bands)-1)]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    return o


def oval(name, p, scale, m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, location=xyz(p))
    o = bpy.context.object
    o.name = name
    o.scale = (scale[0], scale[2], scale[1])
    o.data.materials.append(m)
    for f in o.data.polygons:
        f.use_smooth = True
    if name in ("Iris","Pupil","Small glint"):
        tag(o,"FallEye")
    if name == "Small glint":
        tag(o,"Glint")
    return o


def select(parts):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]


def subdiv(o, levels):
    select([o])
    mod = o.modifiers.new("Soft contours", "SUBSURF")
    mod.levels = levels
    bpy.ops.object.modifier_apply(modifier=mod.name)


def tube(name, path, widths, m):
    pts = [Vector(p) for p in path]
    rings = []
    for i, p in enumerate(pts):
        tangent = (pts[min(len(pts)-1,i+1)]-pts[max(0,i-1)]).normalized()
        a = tangent.orthogonal().normalized() if i == 0 else (a-tangent*a.dot(tangent)).normalized()
        b = tangent.cross(a)
        rings.append([p+widths[i]*(a*math.cos(tau*j/12)+b*math.sin(tau*j/12)) for j in range(12)])
    return rings_mesh(name, rings, [m])


# Each row is (height, front/back radius, side radius, forward shift).
profile = [(.068,.14,.23,-.035),(.098,.30,.36,-.06),(.18,.409,.48,-.080),
           (.32,.48,.554,-.087),(.51,.506,.593,-.083),(.70,.468,.573,-.067),
           (.85,.440,.519,-.007),(.97,.440,.457,.068),(1.08,.437,.425,.113),
           (1.20,.406,.397,.124),(1.33,.358,.370,.113),(1.435,.278,.306,.078),
           (1.515,.176,.210,.043),(1.553,.093,.108,.024),(1.565,.014,.016,.018)]
rows = [[(cx+rx*math.cos(tau*j/64), y, rz*math.sin(tau*j/64)) for j in range(64)]
        for y,rx,rz,cx in profile]
body = rings_mesh("MilkMouse", rows, [skin])
subdiv(body, 2)
face_tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())


def face_x(y, z):
    point, _, _, _ = face_tree.ray_cast(Vector(xyz((1, y, z))), Vector((-1, 0, 0)))
    assert point is not None, (y, z)
    return point.x

def tag(o, label):
    group = o.vertex_groups.new(name=label)
    group.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")

for sign in [-1,1]:
    arm=tube("Resting arm",[(-.012,.967,sign*.333),(-.038,.899,sign*.441),
             (-.066,.813,sign*.536),(-.080,.750,sign*.588),(-.072,.711,sign*.610),
             (-.041,.664,sign*.632),(.002,.609,sign*.649),(.034,.570,sign*.658),
             (.059,.543,sign*.660),(.073,.530,sign*.658)],
             [.078,.106,.097,.087,.086,.087,.079,.071,.050,.016],skin)
    # Ring-based weights survive subdivision on both sides of each joint.
    for label,weights in [("Elbow",(0,0,.06,.38,.78,1,1,1,1,1)),
                          ("Wrist",(0,0,0,0,0,0,.04,.45,.93,1))]:
        group=arm.vertex_groups.new(name=label)
        for i,weight in enumerate(weights):
            group.add(list(range(i*12,(i+1)*12)),weight,"REPLACE")
    subdiv(arm,1)
    tag(arm,"Arm")

for sign in [-1,1]:
    # A discrete rounded sole and a tapered ankle can pivot out of the belly.
    # The upper rings overlap the haunch, even at full extension in the run.
    foot_rows=[]
    for h,cx,rx,rz in [(-.015,.055,.078,.087),(-.007,.055,.146,.122),
                       (.042,.046,.180,.140),(.113,.015,.174,.145),
                       (.17,-.016,.140,.129),(.25,-.027,.111,.109),
                       (.34,-.018,.069,.075),(.36,-.012,.025,.027)]:
        foot_rows.append([(cx+rx*math.cos(tau*j/32),h,sign*.254+rz*math.sin(tau*j/32))
                          for j in range(32)])
    foot=rings_mesh("Little foot",foot_rows,[skin])
    subdiv(foot,1)
    tag(foot,"FootL" if sign>0 else "FootR")

for s in [-1,1]:
    rings = []
    for r,d in [(.025,-.076),(.54,-.059),(.91,-.031),(1.0,.014),(.99,.047),
                (.93,.059),(.78,.032),(.52,-.003),(.17,-.011),(.025,-.012)]:
        ring=[]
        for j in range(64):
            a=tau*j/64
            u,v=r*math.cos(a),r*math.sin(a)
            ring.append((-.10+d-.105*u,1.571+.285*v-.026*u,s*(.428+.255*u+.066*v+.26*d)))
        rings.append(ring)
    ear=rings_mesh("Dished ear",rings,[skin,ear_inner],[0,0,0,0,0,1,1,1,1])
    subdiv(ear,1)
    tag(ear,"Ear")
    # A single convex eye disk follows the actual cheek at every sample.
    # Its outer rim enters the skin and its material rings share vertices.
    eye_y,eye_z=1.249,s*.230
    eye=[]
    for r in (1.04,1,.88,.68,.60,.41,.22,.035):
        ring=[]
        for j in range(48):
            a=tau*j/48
            y=eye_y+.098*r*math.sin(a)
            z=eye_z+.071*r*math.cos(a)
            ring.append((face_x(y,z)+.030*(1-r*r),y,z))
        eye.append(ring)
    disc=rings_mesh("Eye",eye,[iris,pupil],[0,0,0,0,1,1,1])
    tag(disc,"FallEye")
    y,z=eye_y+.021,eye_z-s*.016
    oval("Small glint",(face_x(y,z)+.027,y,z),(.005,.007,.005),glint)

line=[]
for i in range(33):
    t=(i-16)/16
    z=t*.093
    y=1.015+.019*(1-t*t)
    line.append((face_x(y,z)+.003,y,z))
lip=tube("Downturned mouth",line,[.0016+.0062*(1-((i-16)/16)**2) for i in range(33)],mouth)
tag(lip,"Lip")

tail_path=[]
for i in range(62):
    t=i/61
    tail_path.append((-.30-.34*math.sin(math.pi*.75*t),.19-.10*math.sin(t*tau)+.25*t+.08*math.sin(t*math.pi),
                      .06+.78*t-.077*math.sin(t*tau)))
tail=tube("Curled tail",tail_path,[.038*(1-.88*i/61) for i in range(62)],skin)
tag(tail,"Tail")
tail_along=tail.vertex_groups.new(name="TailAlong")
for i in range(62):
    tail_along.add(list(range(i*12,(i+1)*12)),i/61,"REPLACE")
select([body]+[o for o in bpy.context.scene.objects if o!=body])
bpy.ops.object.join()
body=bpy.context.object
body.name="MilkMouse"
# Cylindrical UVs follow the character through its morphs, including in the standalone GLB.
# The joined glint spheres bring a UV layer that is empty on the skin.
# Put the velvet unwrap in UV0 so Godot derives its tangent frame from it.
while body.data.uv_layers:
    body.data.uv_layers.remove(body.data.uv_layers[0])
uv=body.data.uv_layers.new(name="Velvet UV")
body.data.uv_layers.active=uv
uv.active_render=True
for face in body.data.polygons:
    coords=[]
    for vi in face.vertices:
        x,neg_z,y=body.data.vertices[vi].co
        coords.append(((math.atan2(-neg_z,x)/tau)%1,y))
    seam=max(u for u,_ in coords)-min(u for u,_ in coords)>.5
    for li,(u,y) in zip(face.loop_indices,coords):
        uv.data[li].uv=((u+int(seam and u<.5))*8,y*2.9)
for m in [skin,ear_inner]:
    nodes=m.node_tree.nodes
    bs=nodes["Principled BSDF"]
    bs.inputs["Sheen Weight"].default_value=.24
    bs.inputs["Specular IOR Level"].default_value=.18
    tex=nodes.new("ShaderNodeTexImage")
    tex.image=bpy.data.images.load(str(out.parent/"finishes"/"nap_nr.png"),check_existing=True)
    tex.image.colorspace_settings.name="Non-Color"
    tex.image.pack()
    normal_map=nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value=.055
    m.node_tree.links.new(tex.outputs["Color"],normal_map.inputs["Color"])
    m.node_tree.links.new(normal_map.outputs["Normal"],bs.inputs["Normal"])
body.shape_key_add(name="Basis")


def smoothstep(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)


# Jumping and sitting can be blended independently of the distance-driven run cycle.
for name in ["ArmsOpen","Breath","Tuck","Sit","EarBack","EarForward","TailSwing",*fall.names]:
    key=body.shape_key_add(name=name)
    for vert in body.data.vertices:
        x,neg_z,y=vert.co
        z=-neg_z
        tags={body.vertex_groups[g.group].name:g.weight for g in vert.groups}
        foot="FootL" in tags or "FootR" in tags
        arm=float("Arm" in tags)
        side=1 if z>0 else -1
        dx=dy=dz=0
        if name in fall.names:
            dx,dy,dz=fall.deform(name,x,y,z,tags)
            if name=="FallBlink" and "FallEye" in tags:
                dx+=face_x(y+dy,z)-face_x(y,z)
        elif "Tail" in tags:
            w=smoothstep(.27,.66,-x)
            if name=="Sit": dy=-.11*w; dz=-.20*w
            if name=="TailSwing": dy=.11*w; dz=.14*w
        elif name=="ArmsOpen":
            outward=abs(z)-.41
            up=y-.91
            angle=-1.24*arm
            dy=up*(math.cos(angle)-1)-outward*math.sin(angle)
            dz=side*(outward*(math.cos(angle)-1)+up*math.sin(angle))
            dx=.027*arm
        elif name=="Breath" and "Lip" in tags:
            mid=1.015+.019*(1-(z/.093)**2)
            dy=(y-mid)*1.55-.004*max(0,1-(z/.093)**2)
        elif name=="Tuck":
            dx=.09*foot+.085*arm
            dy=.099*foot+.086*arm
            dz=-side*.081*arm
        elif name=="Sit":
            dy=-.32*smoothstep(.06,1.1,y)
            dx=-.028*smoothstep(.65,1.3,y)
            if foot:
                a=.66
                u,v=x-.025,y-.10
                dx=.195+u*(math.cos(a)-1)-v*math.sin(a)
                dy=.078+u*math.sin(a)+v*(math.cos(a)-1)
                dz=side*.055
        elif name.startswith("Ear") and "Ear" in tags:
            w=smoothstep(.18,.48,abs(z))
            k=1 if name=="EarBack" else -.68
            dx=-.105*w*k; dy=-.048*w*k
        key.data[vert.index].co=vert.co+Vector(xyz((dx,dy,dz)))
    key.value=0

milk_stride.build(body,tail_path)

# The standalone GLB includes a loop at the cadence of the side-view run in the clip.
scene=bpy.context.scene
scene.render.fps=60
scene.frame_start,scene.frame_end=1,26
shapes=body.data.shape_keys
for frame in range(1,27):
    phase=tau*(frame-1)/25
    stride=math.sin(phase)
    sample=(frame-1)*8/25
    first=int(sample)%8
    blend=sample%1
    weights={name:0.0 for name in milk_stride.POSES}
    weights[milk_stride.POSES[first]]=1-blend
    weights[milk_stride.POSES[(first+1)%8]]=blend
    weights["Breath"]=.63+.21*stride*stride
    for channel,value in weights.items():
        block=shapes.key_blocks[channel]
        block.value=value
        block.keyframe_insert(data_path="value",frame=frame)
scene.frame_set(1)
select([body])
bpy.ops.export_scene.gltf(filepath=str(out/"MilkMouse.glb"),export_format="GLB",use_selection=True,
                         export_yup=True,export_morph=True,export_morph_normal=True,
                         export_animation_mode="SCENE",export_frame_range=True)
