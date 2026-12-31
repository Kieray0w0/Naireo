"""blender -b --python-exit-code 1 -P verify_milk_gaits.py -- path/to/MilkMouse.glb"""
from pathlib import Path
import json
import sys

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree


def positions(key):
    coords = np.empty(3 * len(key.data), np.float32)
    key.data.foreach_get("co", coords)
    return coords.reshape(-1, 3).astype(float)


def islands(mesh, basis):
    # Export splits UV seams and material boundaries. Weld coincident positions
    # for connectivity only, retaining all exported vertices in the checks.
    _, inverse = np.unique(basis, axis=0, return_inverse=True)
    parent = list(range(int(inverse.max()) + 1))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for edge in mesh.edges:
        a, b = inverse[list(edge.vertices)]
        parent[root(a)] = root(b)
    groups = {}
    for index, vertex in enumerate(inverse):
        groups.setdefault(root(vertex), []).append(index)
    return [np.array(group) for group in groups.values()]


bpy.ops.wm.read_factory_settings(use_empty=True)
args = sys.argv[sys.argv.index("--")+1:]
bpy.ops.import_scene.gltf(filepath=str(Path(args[0]).resolve()))
mesh = bpy.data.objects["MilkMouse"].data
keys = mesh.shape_keys.key_blocks
basis = positions(keys[0])
for name in ("ArmsOpen", "Breath", "Tuck", "Sit", "EarBack", "EarForward",
             "TailSwing", "FallClutch", "FallWail"):
    assert name in keys, name
parts = islands(mesh, basis)
feet = [v for v in parts if basis[v, 2].min() < 0]
assert len(feet) == 2
feet.sort(key=lambda v: basis[v, 1].mean())  # +game Z (FootL) first
torso = max(parts, key=len)
torso_indices = set(torso)
triangles = [tuple(f.vertices) for f in mesh.polygons if f.vertices[0] in torso_indices]

skin = BVHTree.FromPolygons(basis, triangles, all_triangles=True)
def depth(y, z):
    return skin.ray_cast((1,-z,y),(-1,0,0))[0].x

# Recompute the expression projection samples from the exported facial surface.
for height, radius in ((.90,.49),(.94,.47),(.98,.455),(1.02,.445),(1.06,.432),
                       (1.10,.421),(1.14,.410),(1.18,.401),(1.22,.393),(1.26,.385)):
    front = depth(height,0)
    rx = (front-depth(height,.27))/(1-np.sqrt(1-(.27/radius)**2))
    print("Face row",height, np.round([front,rx,radius],5))
assert depth(1.08,0) > .53 and depth(1.08,0)-depth(.85,0) > .09
print(f"Front depth at mouth height 1.08: {depth(1.08,0):.5f}")

if len(args) == 2:
    # Test the triangles actually emitted by FallenMousePose in the full sit/wail pose.
    capture = json.loads(Path(args[1]).read_text())
    crying = basis.copy()
    for key, weight in capture["weights"].items():
        crying += weight*(positions(keys[key])-basis)
    face = BVHTree.FromPolygons(crying, triangles, all_triangles=True)
    clearances = []
    mouth = np.array(capture["surfaces"][0]["points"]).reshape(-1,3,3)
    for patch in mouth:
        for x,y,z in [*patch, patch.mean(axis=0)]:
            hit = face.ray_cast((1,-z,y),(-1,0,0))[0]
            assert hit
            clearances.append(x-hit.x)
    print(f"Crying mouth clearance {min(clearances):.5f}..{max(clearances):.5f}")
    assert min(clearances) > .001 and max(clearances) < .02

arms = [v for v in parts if .48 < basis[v,2].min() < .60 and basis[v,2].max() < 1.1]
assert len(arms) == 2
def arm_landmark(indices, center):
    # Reconstruct the internal landmark as an affine combination of nearby skin vertices.
    points = basis[indices]
    nearest = indices[np.argsort(np.linalg.norm(points-center,axis=1))[:40]]
    weights = np.linalg.lstsq(np.vstack((basis[nearest].T,np.ones(len(nearest)))),
                              [*center,1],rcond=None)[0]
    return nearest, weights

def elbow_angle(pose, markers):
    shoulder, elbow, wrist = [w @ pose[v][:,[0,2]] for v,w in markers]
    u,v = shoulder-elbow,wrist-elbow
    return np.rad2deg(np.arccos(np.clip(u@v/(np.linalg.norm(u)*np.linalg.norm(v)),-1,1)))

for gait in ("Walk", "Run"):
    poses = [positions(keys[f"{gait}{i:02d}"]) for i in range(8)]
    for arm in arms:
        s = np.sign(basis[arm,1].mean())
        markers = [arm_landmark(arm,(x,s*z,y)) for x,y,z in
                   ((-.012,.967,.333),(-.078,.745,.588),(.034,.570,.658))]
        angles = [elbow_angle(pose,markers) for pose in poses]
        print(f"{gait} side {s:+.0f} projected elbow {min(angles):.1f}..{max(angles):.1f} degrees")
        assert np.ptp(angles) > (38 if gait=="Run" else 9)
    worst_scale = 1.
    worst_contact = 0.
    for i, start in enumerate(poses):
        end = poses[(i+1) % 8]
        support = 0 if i < 4 else 1
        for sub in range(9):
            t = sub / 8
            pose = start + t*(end-start)
            assert np.isfinite(pose).all()
            hull = BVHTree.FromPolygons(pose, triangles, all_triangles=True)
            for side, indices in enumerate(feet):
                src, dst = basis[indices], pose[indices]
                src_centered = src - src.mean(axis=0)
                dst_centered = dst - dst.mean(axis=0)
                transform = np.linalg.lstsq(src_centered, dst_centered, rcond=None)[0]
                error = np.abs(src_centered @ transform - dst_centered).max()
                scales = np.linalg.svd(transform, compute_uv=False)
                # One orientation-preserving affine map for every foot vertex
                # rules out local creases, including across the sole/ankle join.
                assert error < 2e-6 and np.linalg.det(transform) > 0, (gait, i, error)
                assert scales.min() > .90 and scales.max() < 1.00001, (gait, i, scales)
                if sub in (0, 8):
                    assert scales.min() > .99999
                worst_scale = min(worst_scale, scales.min())
                cap = dst[src[:, 2] > src[:, 2].max() - .003].mean(axis=0)
                nearest, normal, _, _ = hull.find_nearest(cap)
                assert np.dot(cap - nearest, normal) < 0, (gait, i, sub, side, "ankle exposed")
                floor = dst[:, 2].min()
                assert floor >= -1e-5, (gait, i, floor)
                if gait == "Walk" and side == support:
                    sole = src[:, 2] < src[:, 2].min() + .0001
                    assert abs(dst[sole, 2]).max() < .00011
                    worst_contact = max(worst_contact, abs(floor))
        if gait == "Run":
            expected = (.069, 0, 0, .012)[i % 4]
            assert abs(min(start[v, 2].min() for v in feet)-expected) < 1e-5
    print(f"{gait}: min foot scale {worst_scale:.6f}, all ankle caps embedded")
    if gait == "Walk":
        print(f"Max stance height error {worst_contact:.8f}")
