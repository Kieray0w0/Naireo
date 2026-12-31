"""Blender background check. Arguments after -- are the exported GLB and output PNG."""
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector


model, output = (Path(arg).resolve() for arg in sys.argv[-2:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(model))
scene = bpy.context.scene
parts = list(scene.objects)
depsgraph = bpy.context.evaluated_depsgraph_get()


def surface(x, z, side):
    hit, _, _, index, obj, _ = scene.ray_cast(
        depsgraph, (side * x, -side, z), (0, side, 0))
    assert hit, (x, z, side)
    return obj.data.materials[obj.data.polygons[index].material_index].name


for side in (1, -1):
    for x, y in [(230, 172), (322, 295), (215, 309), (152, 458), (315, 546)]:
        assert surface((x-314)*.00132, (343-y)*.00132, side) == "Dutch cocoa"
    for x, y in [(244, 244), (217, 275), (248, 320), (229, 397), (406, 502)]:
        assert surface((x-314)*.00132, (343-y)*.00132, side) == "Naiwa biscuit relief"

stamp_hits = 0
samples = 0
for i in range(-40, 41):
    for j in range(-40, 41):
        if i*i + j*j <= 40**2:
            front = surface(i*.011, j*.011, 1)
            back = surface(i*.011, j*.011, -1)
            assert (front == "Naiwa biscuit relief") == (back == "Naiwa biscuit relief")
            stamp_hits += front == "Naiwa biscuit relief"
            samples += 1
print(f"Matching front/back stamp masks on {samples} rays; line coverage {stamp_hits/samples:.1%}")
assert 0.03 < stamp_hits/samples < 0.20

# Display two copies of the imported assembly in identical light.
for obj in parts:
    original = obj.matrix_world.copy()
    other = obj.copy()
    scene.collection.objects.link(other)
    obj.matrix_world = Matrix.Translation((-.85, 0, 0)) @ original
    other.matrix_world = Matrix.Translation((.85, 0, 0)) @ Matrix.Rotation(pi, 4, 'Z') @ original

bpy.ops.object.camera_add(location=(0, -5, 0), rotation=(pi/2, 0, 0))
scene.camera = bpy.context.object
scene.camera.data.type = 'ORTHO'
scene.camera.data.ortho_scale = 3.42
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (.24, .24, .24)
bpy.ops.object.light_add(type='SUN')
sun = bpy.context.object
sun.rotation_euler = Vector((.65, 1, -.85)).to_track_quat('-Z', 'Y').to_euler()
sun.data.energy = 3.2
sun.data.angle = .15
scene.render.engine = 'CYCLES'
scene.cycles.samples = 8
scene.cycles.use_denoising = True
scene.render.resolution_percentage = 100
scene.render.resolution_x = 1440
scene.render.resolution_y = 720
scene.render.filepath = str(output)
bpy.ops.render.render(write_still=True)
