"""Blender -b -P preview_milk_profile.py -- old.glb new.glb cry.json output_dir"""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector


def aim(obj, target):
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()


def setup(model):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(model))
    body = bpy.data.objects["MilkMouse"]
    body.data.shape_keys.animation_data_clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.color = (.28,.30,.34)
    for position,power,size in [((3,-4,5),310,3),((-2,2,3),230,2.5)]:
        bpy.ops.object.light_add(type="AREA",location=position)
        light=bpy.context.object
        light.data.energy,light.data.shape,light.data.size=power,"DISK",size
        aim(light,(0,0,.8))
    bpy.ops.object.camera_add()
    scene.camera=bpy.context.object
    scene.camera.data.type="ORTHO"
    scene.render.resolution_x,scene.render.resolution_y=360,300
    scene.render.resolution_percentage=100
    return body


def render(body, name, weights, front=False):
    scene=bpy.context.scene
    for key in list(body.data.shape_keys.key_blocks)[1:]:
        key.value=weights.get(key.name,0)
    target=(0,0,.91) if front else (-.35,0,.89)
    camera=scene.camera
    camera.location=Vector(target)+Vector((3.8,-2.4,.4) if front else (.85,-5,.20))
    camera.data.ortho_scale=2.55 if front else 2.83
    aim(camera,target)
    scene.render.filepath=str(folder/(name+".png"))
    bpy.ops.render.render(write_still=True)


def crying_geometry(data):
    objects=[]
    for surface in data["surfaces"]:
        points=[(x,-z,y) for x,y,z in surface["points"]]
        mesh=bpy.data.meshes.new("Expression")
        mesh.from_pydata(points,[],[(i,i+1,i+2) for i in range(0,len(points),3)])
        obj=bpy.data.objects.new("Expression",mesh)
        bpy.context.collection.objects.link(obj)
        colors={}
        for poly in mesh.polygons:
            rgb=tuple(round(c,2) for c in surface["colors"][poly.vertices[0]])
            if rgb not in colors:
                material=bpy.data.materials.new("Expression color")
                material.diffuse_color=(*rgb,1)
                colors[rgb]=len(mesh.materials)
                mesh.materials.append(material)
            poly.material_index=colors[rgb]
        objects.append(obj)
    for x,y,z,sx,sy,sz in data["drops"]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,location=(x,-z,y))
        obj=bpy.context.object
        obj.scale=(sx,sz,sy)
        obj.data.materials.append(objects[-1].data.materials[0])
        objects.append(obj)
    return objects


old,new,cry,folder=map(lambda s:Path(s).resolve(),sys.argv[-4:])
folder.mkdir(parents=True,exist_ok=True)
for label,model in (("old",old),("new",new)):
    body=setup(model)
    for i in (range(16) if label=="new" else (0,4,8,12)):
        phase=i//2
        blend=(i%2)*.5
        render(body,f"{label}-{i:02}",{f"Run{phase:02}":1-blend,
                                      f"Run{(phase+1)%8:02}":blend,"Breath":.73})
    render(body,label+"-rest",{},True)
render(body,"walk",{"Walk03":1})
captured=json.loads(cry.read_text())
overlays=crying_geometry(captured)
render(body,"cry",captured["weights"],True)
render(body,"cry-side",captured["weights"])
for obj in overlays:
    obj.hide_render=True
render(body,"recovery",{},True)
