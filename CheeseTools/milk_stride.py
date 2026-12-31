"""Cyclic gait targets in game coordinates (+X forward, +Y up)."""
import math
import numpy as np


POSES = tuple(f"Run{i:02d}" for i in range(8))
WALK = tuple(f"Walk{i:02d}" for i in range(8))
# Side shot, frames 511–528 at 39 fps. Positions are in character-local units.
# Each foot has a fore/aft displacement, lift and sole angle. The opposite half
# of the cycle swaps feet. Each row also sets arm reach, hip pitch, bank and clearance.
HALF = (
    (( .295,.042, .62),(-.43,-.060,-1.10),-.205,.338,.023,.069),  # both soles clear
    (( .170,.000, .22),(-.36,-.005,-1.02),-.132,.352,.052,.000),  # catch
    ((-.035,.006,-.16),(-.060,.167,-.57), .022,.369,.072,.000),  # weight over foot
    ((-.222,.034,-.79),( .156,.120, .20), .155,.342,.048,.012),  # push off
)


def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def coordinates(body):
    raw=np.empty(len(body.data.vertices)*3,np.float32)
    body.data.vertices.foreach_get("co",raw)
    p=raw.reshape(-1,3)[:,[0,2,1]].copy()
    p[:,2]*=-1
    groups={g.index:g.name for g in body.vertex_groups}
    masks={name:np.zeros(len(p),np.float32) for name in groups.values()}
    for v in body.data.vertices:
        for g in v.groups:
            masks[groups[g.group]][v.index]=g.weight
    return p,masks


def set_key(body, name, q):
    key = body.shape_key_add(name=name)
    result = q[:, [0, 2, 1]].copy()
    result[:, 1] *= -1
    key.data.foreach_set("co", result.ravel())
    key.value = 0


def pivot_foot(points, dx, dy, angle):
    q = points.copy()
    u, v = points[:, 0] - .025, points[:, 1] - .175
    c, s = math.cos(angle), math.sin(angle)
    q[:, 0] = .025 + dx + u*c - v*s
    q[:, 1] = .175 + dy + u*s + v*c
    return q


def pose_arm(q, mask, side, shoulder, elbow, wrist):
    selected = (mask["Arm"] > .5) & (side*q[:, 2] > 0)
    hand = q[selected, :2].copy()
    # Distal to proximal: the shoulder carries both the elbow and wrist,
    # and the elbow carries the already posed hand.
    for pivot, rotation in (
        ((.028, .577), wrist * mask["Wrist"][selected]),
        ((-.078, .745), elbow * mask["Elbow"][selected]),
        ((-.012, .967), shoulder),
    ):
        u, v = (hand - pivot).T
        c, s = np.cos(rotation), np.sin(rotation)
        hand = pivot + np.column_stack((u*c - v*s, u*s + v*c))
    q[selected, :2] = hand


def build_walk(body, p, mask):
    # Four equal stance intervals followed by a low swing. Both feet lie
    # flat at the exchanges, so a linear morph always has a planted sole.
    offsets = (.10, .05, 0, -.05, -.10, -.066, .008, .077)
    lifts = (0, 0, 0, 0, 0, .026, .049, .026)
    angles = (0, 0, 0, 0, 0, -.11, .025, .09)
    tail = mask["Tail"] > .5
    t = mask["TailAlong"][tail]
    for i, name in enumerate(WALK):
        phase = math.tau * i / 8
        shift = .030 * math.sin(phase)
        q = p.copy()
        for side in (-1, 1):
            pose_arm(q, mask, side, -.23*side*math.cos(phase),
                     .18-.16*side*math.cos(phase-.55), -.07*side*math.sin(phase))
        q[tail, 0] -= .034*t*np.cos(phase - 1.3*t)
        q[tail, 1] += .022*t*np.sin(2*phase - 1.7*t)
        q[:, 2] += shift
        q[:, 1] += .015 + .013 * math.sin(phase)**2
        for side, offset in (("FootL", 0), ("FootR", 4)):
            foot = mask[side] > .5
            k = (i + offset) % 8
            placed = pivot_foot(p[foot], offsets[k], 0, angles[k])
            placed[:, 1] += lifts[k] - placed[:, 1].min()
            q[foot] = placed
        set_key(body, name, q)


def build(body, tail_path):
    p,mask=coordinates(body)
    x,y,z=p.T
    tail=mask["Tail"]>.5
    ear=mask["Ear"]>.5
    left=mask["FootL"]>.5
    right=mask["FootR"]>.5
    paw=left|right
    t=mask["TailAlong"][tail]
    neutral_tail=np.asarray(tail_path)[np.rint(t*(len(tail_path)-1)).astype(int)]
    for i,name in enumerate(POSES):
        phase=i*math.tau/8
        front,back,reach,tilt,bank,clearance=HALF[i%4]
        lead=1 if i<4 else -1
        q=p.copy()
        for foot_sign,foot_mask in [(1,left),(-1,right)]:
            dx,dy,angle=front if foot_sign==lead else back
            q[foot_mask]=pivot_foot(p[foot_mask],dx,dy,angle)
            q[foot_mask,2]+=foot_sign*.028*math.sin(phase)
        for side in (-1, 1):
            # Open on the backswing; fold the forearm under the chest as
            # the elbow comes forward. Wrist reversal trails the shoulder.
            bend=.38-.55*side*math.cos(phase-.45)
            pose_arm(q, mask, side, -.30+lead*side*reach*3.55, bend,
                     -.14*side*math.sin(phase-.30))
        # Slightly twist the hips toward the supporting foot; the face stays steadier.
        hip=(1-smooth(.50,1.20,y))*.082*math.cos(phase-.25)
        hip[tail]=0
        u=q[:,0].copy()
        w=q[:,2].copy()
        q[:,0]=u*np.cos(hip)+w*np.sin(hip)
        q[:,2]=-u*np.sin(hip)+w*np.cos(hip)
        # At the ear root the bowl stays attached; the outer rim trails each landing.
        rim=smooth(.23,.64,np.abs(z[ear]))
        q[ear,0]-=rim*(.025+.032*math.sin(2*phase-.7))
        q[ear,1]-=rim*.026*math.cos(2*phase-.86)
        # Tail tip swings twice per stride, with a travelling bend and rear-view side sweep.
        q[tail] = (p[tail]-neutral_tail)*(1.22+.25*t[:,None])
        q[tail,0]+=-.34-1.22*t+.038*t*np.sin(2*phase-4*t)
        q[tail,1]+=.39-.30*t+.12*np.sin(math.pi*t)+.25*t**1.12*np.sin(2*phase+4.0-4.5*t)
        q[tail,2]+=.06+.08*t+.20*t**1.25*np.sin(phase-2.4*t)
        # Rotate about the pelvis, then register the lowest sole to the contact plane.
        u=q[:,0].copy()+.04
        v=q[:,1].copy()-.36
        q[:,0]=-.04+u*math.cos(tilt)+v*math.sin(tilt)
        q[:,1]=.36-u*math.sin(tilt)+v*math.cos(tilt)
        # A soft, round haunch stays low beneath the running head.
        q[~paw,1]*=.94
        q[paw,1]-=.06*.175
        a=lead*bank
        v=q[:,1].copy()-.32
        w=q[:,2].copy()
        q[:,1]=.32+v*math.cos(a)-w*math.sin(a)
        q[:,2]=v*math.sin(a)+w*math.cos(a)+lead*.024
        q[:,1]+=clearance-q[paw,1].min()
        set_key(body,name,q)
    build_walk(body,p,mask)
