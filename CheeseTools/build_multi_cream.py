"""Build MultiCream.glb from the original wafers. Run in Blender with -- <CheeseRun>."""
from math import atan2, copysign, cos, hypot, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy


models = Path(sys.argv[-1]).resolve() / "models"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(models / "Cookie.glb"))
wafers, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
cream = bpy.data.materials["Vanilla filling"]
bm = bmesh.new()
bm.from_mesh(wafers.data)
old_filling = [face for face in bm.faces if wafers.data.materials[face.material_index] == cream]
assert old_filling, "Original filling missing"
bmesh.ops.delete(bm, geom=old_filling, context="FACES")
layer_height = .19
inner_face = 2 * layer_height
for vertex in bm.verts:
    p = vertex.co
    radius = hypot(p.x, p.z)
    if radius > .765:
        # Remove the original 2 mm ripple at the flutes' crests to set the
        # rolling radius to exactly .8. Leave the seal and petals untouched.
        angle = atan2(p.z, p.x)
        ripple = .002 * sin(23 * angle + 1.8 * abs(p.y))
        weight = min(1., (radius - .765) / .02)
        factor = (radius - ripple * weight) / radius
        p.x *= factor
        p.z *= factor
    p.y += copysign(inner_face - .095, p.y)
bm.to_mesh(wafers.data)
bm.free()
wafers.name = "Original embossed wafers"

# Four soft shoulders meet at three continuous recessed seams. Share each
# seam ring so the filling stays closed even where the edge undulates.
segments = 192
vertices = []
faces = []
profile = [(0, .721), (.09, .739), (.24, .751), (.49, .755),
           (.76, .751), (.91, .739), (1, .721)]
for layer in range(4):
    for t, base_radius in profile[int(layer > 0):]:
        height = -inner_face + (layer + t) * layer_height
        for j in range(segments):
            a = tau * j / segments
            # The continuous height coordinate keeps adjacent profiles aligned.
            h = layer + t
            warp = .004 * sin(4*a + .8*h) + .0025 * cos(7*a - h)
            radius = base_radius + .0045*sin(5*a + h) + .002*cos(13*a - 1.3*h)
            # End rings sit just inside each wafer, including at the low points.
            depth = height + warp + .010 * (height / inner_face)**5
            vertices.append((radius*cos(a), -depth, radius*sin(a)))

rings = len(vertices) // segments
for row in range(rings - 1):
    for j in range(segments):
        a = row * segments + j
        b = row * segments + (j+1) % segments
        faces.append((a, b, b+segments, a+segments))
faces.append(tuple(reversed(range(segments))))
faces.append(tuple(range((rings-1)*segments, rings*segments)))
mesh = bpy.data.meshes.new("Four vanilla layers")
mesh.from_pydata(vertices, [], faces)
mesh.materials.append(cream)
mesh.update()
for poly in mesh.polygons:
    poly.use_smooth = len(poly.vertices) == 4
filling = bpy.data.objects.new(mesh.name, mesh)
bpy.context.collection.objects.link(filling)
bpy.ops.export_scene.gltf(filepath=str(models / "MultiCream.glb"), export_format="GLB",
                          export_yup=True, export_animations=False)
