"""blender -b --python-exit-code 1 -P CheeseTools/build_cookie_layers.py -- CheeseRun"""
from math import atan2, cos, hypot, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_nailiao import is_center_stamp, make_stamp


def front_wafer(cookie, dragon):
    mesh = cookie.data.copy()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    discard = []
    for face in bm.faces:
        material = mesh.materials[face.material_index]
        if (material.name == "Vanilla filling" or face.verts[0].co.y > 0
                or (dragon and is_center_stamp(material, face.verts))):
            discard.append(face)
        elif all(abs(v.co.y + .095) < 1e-6 for v in face.verts):
            face.smooth = False
    bmesh.ops.delete(bm, geom=discard, context="FACES")
    for vertex in bm.verts:
        p = vertex.co
        radius = hypot(p.x, p.z)
        if radius > .765:
            # Match MultiCream's .800 rolling radius at the fluted crests.
            angle = atan2(p.z, p.x)
            ripple = .002 * sin(23 * angle + 1.8 * abs(p.y))
            factor = 1 - ripple * min(1, (radius - .765) / .02) / radius
            p.x *= factor
            p.z *= factor
    bm.to_mesh(mesh)
    bm.free()
    name = "DragonWafer" if dragon else "OreoWafer"
    mesh.name = name
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def vanilla_layer():
    # Flat caps and two bevelled shoulders leave a visible groove at a joint.
    profile = [(-.095, .720), (-.090, .735), (-.079, .749), (-.063, .755),
               (.063, .755), (.079, .749), (.090, .735), (.095, .720)]
    segments = 192
    vertices, faces = [], []
    for depth, radius in profile:
        for i in range(segments):
            a = tau * i / segments
            r = radius - .002 * (1 - cos(12 * a))
            vertices.append((r * cos(a), -depth, r * sin(a)))
    for row in range(len(profile) - 1):
        for i in range(segments):
            a = row * segments + i
            b = row * segments + (i + 1) % segments
            faces.append((a, b, b + segments, a + segments))
    faces.append(tuple(reversed(range(segments))))
    faces.append(tuple(range(len(vertices) - segments, len(vertices))))
    mesh = bpy.data.meshes.new("VanillaLayer")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(bpy.data.materials["Vanilla filling"])
    mesh.update()
    for face in mesh.polygons:
        face.use_smooth = len(face.vertices) == 4
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def export(obj, models):
    # Blender -Y maps to glTF/Godot +Z. Bake the offset into the vertices.
    depths = [-v.co.y for v in obj.data.vertices]
    back, front = min(depths), max(depths)
    expected = {"OreoWafer": (.095, .326), "DragonWafer": (.095, .324),
                "VanillaLayer": (-.095, .095)}
    assert all(abs(value - ref) < 1e-6
               for value, ref in zip((back, front), expected[obj.name])), obj.name
    center = (back + front) / 2
    for v in obj.data.vertices:
        v.co.y += center
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(models / (obj.name + ".glb")),
                              use_selection=True, export_format="GLB", export_yup=True,
                              export_animations=False, export_vertex_color="NONE")


def build(project):
    models = project / "models"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(models / "Cookie.glb"))
    cookie, = bpy.context.selected_objects
    export(front_wafer(cookie, dragon=False), models)
    dragon = front_wafer(cookie, dragon=True)
    stamp = make_stamp(project, bpy.data.materials["Pressed cocoa"], baked=True)
    stamp.select_set(True)
    dragon.select_set(True)
    bpy.context.view_layer.objects.active = dragon
    bpy.ops.object.join()
    export(dragon, models)
    export(vanilla_layer(), models)


if __name__ == "__main__":
    build(Path(sys.argv[-1]).resolve())
