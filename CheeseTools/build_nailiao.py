"""Build the two-sided Naiwa line stamp. Run in Blender with -- <CheeseRun>."""
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np


def is_center_stamp(material, vertices):
    return material.name == "Pressed cocoa" and all(
        v.co.x**2 + v.co.z**2 < .45**2 for v in vertices)


def trace_paths(project):
    # Work in top-down reference pixels so the hand-traced landmarks below can be
    # checked directly against naiwa.png. Blender exposes linear RGB, bottom-up.
    image = bpy.data.images.load(str(project / "naiwa.png"))
    width, height = image.size
    assert (width, height) == (647, 626), "Update stroke landmarks for the new reference."
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    rgb = pixels.reshape(height, width, 4)[::-1, :, :3].clip(0, 1) ** (1 / 2.2)
    red, green, blue = rgb.transpose(2, 0, 1)
    rows, cols = np.ogrid[:height, :width]
    # The reference cuts through the lower torso. Round that cut inside the seal.
    body = ((red - blue > .12) | (green - blue > .12) | (rgb.max(2) < .5))
    body &= rows < 624 - .00085 * (cols - 320) ** 2
    eyes = (green - red > .045) & (green - blue > .07)
    pupils = rgb.max(2) < .18

    def boundary(mask, center, reach, angles):
        """Sample the last foreground pixel along each ray, within its feature."""
        direction = np.column_stack((np.cos(angles), np.sin(angles)))
        distance = np.arange(reach + 1)
        samples = center + direction[:, None, :] * distance[None, :, None]
        x, y = np.rint(samples).astype(int).transpose(2, 0, 1)
        inside = (x >= 0) & (x < width) & (y >= 0) & (y < height)
        hit = inside & mask[y.clip(0, height-1), x.clip(0, width-1)]
        assert np.all(hit.any(1)), "A reference feature could not be traced."
        radius = np.max(hit * distance, axis=1)
        return center + direction * radius[:, None]

    full_circle = np.linspace(0, 2 * np.pi, 144, endpoint=False)
    outline = boundary(body, (310, 345), 460, full_circle)
    outline = (np.roll(outline, 1, axis=0) + 2 * outline + np.roll(outline, -1, axis=0)) / 4
    paths = [(outline[::2], 6.7, True)]
    # The far eye shares its outside edge with the head silhouette.
    for mask, center, reach, angles, radius, closed in [
        (eyes, (159, 193), 41, np.radians(np.linspace(-106, 109, 21)), 5.0, False),
        (eyes, (307, 154), 46, full_circle[::8], 5.4, True),
    ]:
        paths.append((boundary(mask, center, reach, angles), radius, closed))

    # Fit the soft pupil boundaries to ellipses using the second moments of
    # their dark interiors. Inset the stroke to keep a gap next to the eyelid.
    angles = full_circle[::9]
    circle = np.stack((np.cos(angles), np.sin(angles)))
    for x, y, radius in [(154, 196, 3.5), (309, 158, 4.1)]:
        py, px = np.where(pupils & ((rows-y)**2 + (cols-x)**2 < 26**2))
        cloud = np.stack((px, py))
        variances, axes = np.linalg.eigh(np.cov(cloud, bias=True))
        semiaxes = 2 * np.sqrt(variances) - radius * .5
        ellipse = cloud.mean(1)[:, None] + axes @ (semiaxes[:, None] * circle)
        paths.append((ellipse.T, radius, True))

    # Trace only the expression and the boundaries needed to read the pose. Each
    # open stroke ends where the edge fades or disappears behind the next finger.
    for radius, points in [
        (6.1, [(196,260), (215,253), (244,244), (272,236), (291,232)]),  # mouth
        (5.3, [(163,263), (174,278), (182,294)]),                         # thumb
        (5.8, [(176,299), (195,283), (217,275), (238,275), (250,282),
               (250,290), (244,297), (229,299), (213,300)]),               # index
        (5.4, [(244,298), (251,305), (253,315), (248,320), (231,322)]),  # middle
        (5.4, [(250,319), (258,326), (262,340), (258,351), (248,359),
               (242,362)]),                                               # ring finger
        (6.0, [(246,347), (238,374), (229,397), (222,431), (209,486),
               (192,546), (174,587), (163,603)]),                        # supporting arm
        (5.9, [(430,445), (419,467), (406,502), (397,534), (394,555),
               (374,561), (336,569), (295,581), (251,598), (206,613)]),  # folded arm
    ]:
        paths.append((points, radius, False))
    return paths


def make_stamp(project, material, baked=False):
    """Build the traced front in the original Cookie coordinate frame."""
    scale = .00132
    curve = bpy.data.curves.new("Naiwa linework", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 4
    curve.bevel_depth = scale * 1.42
    curve.bevel_resolution = 2
    curve.use_fill_caps = True
    for points, radius, closed in trace_paths(project):
        spline = curve.splines.new("BEZIER")
        spline.bezier_points.add(len(points) - 1)
        spline.use_cyclic_u = closed
        for i, (knot, (x, y)) in enumerate(zip(spline.bezier_points, points)):
            knot.co = ((x - 314) * scale, -.300, (343 - y) * scale)
            knot.handle_left_type = knot.handle_right_type = "AUTO"
            end = min(i, len(points) - 1 - i)
            knot.radius = radius if closed or end > 1 else radius * (.20 if end == 0 else .85)

    front = bpy.data.objects.new("Naiwa front", curve)
    bpy.context.collection.objects.link(front)
    bpy.context.view_layer.objects.active = front
    bpy.ops.object.select_all(action="DESELECT")
    front.select_set(True)
    bpy.ops.object.convert(target="MESH")
    mesh = front.data
    mesh.materials.append(material)
    for poly in mesh.polygons:
        poly.use_smooth = True
    if baked:
        # Sink the rounded bevel into the wafer and flatten its crown.
        for vertex in mesh.vertices:
            vertex.co.y = -.299 + .75 * (vertex.co.y + .300)
    return front


def build_legacy(project):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(project/"models/Cookie.glb"))
    removed = 0
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        centre = []
        for f in bm.faces:
            if is_center_stamp(o.data.materials[f.material_index], f.verts):
                centre.append(f)
        removed += len(centre)
        bmesh.ops.delete(bm,geom=centre,context="FACES")
        bm.to_mesh(o.data)
        bm.free()
    assert removed > 0, "Original centre seal was not found."

    material = bpy.data.materials.new("Naiwa biscuit relief")
    material.use_nodes = True
    bs = material.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Roughness"].default_value = .88
    color_node = material.node_tree.nodes.new("ShaderNodeVertexColor")
    color_node.layer_name = "Vanilla ink"
    material.node_tree.links.new(color_node.outputs["Color"], bs.inputs["Base Color"])
    mesh = make_stamp(project, material).data
    attr = mesh.color_attributes.new(name="Vanilla ink", type="FLOAT_COLOR", domain="POINT")
    attr.data.foreach_set("color", np.tile(np.float32([.91, .78, .57, 1]), len(mesh.vertices)))
    back = bpy.data.objects.new("Naiwa back", mesh)
    back.rotation_euler.z = np.pi
    bpy.context.collection.objects.link(back)

    bpy.ops.export_scene.gltf(filepath=str(project / "models/Nailiao.glb"), export_format="GLB",
                              export_yup=True, export_animations=False, export_vertex_color="MATERIAL")


if __name__ == "__main__":
    build_legacy(Path(sys.argv[-1]).resolve())
