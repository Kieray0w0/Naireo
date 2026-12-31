"""GIF-inspired expression deltas over Sit, in character axes (+X forward, +Y up)."""

import math

names = ["FallClutch", "FallWail", "FallBlink", "FallHeave"]


def _smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def deform(name, x, y, z, tags):
    side = 1 if z >= 0 else -1
    lateral = abs(z)
    if name == "FallHeave":
        # Lift the chest into the sob while the soles and tail stay seated.
        if any(part in tags for part in ("Tail", "FootL", "FootR")):
            return 0.0, 0.0, 0.0
        lift = _smooth(.34, 1.05, y)
        rim = _smooth(.23, .66, lateral) if "Ear" in tags else 0.0
        return -.023*lift-.032*rim, .048*lift-.029*rim, side*.021*rim
    if "Tail" in tags or "Ear" in tags:
        return 0.0, 0.0, 0.0
    if name == "FallClutch":
        if "Arm" not in tags:
            return 0.0,0.0,0.0
        # Swing the whole mitten about the shoulder, then cross it toward
        # the breast. Moving the flank with it creases the belly in front view.
        u,v,w=x+.012,y-.953,lateral-.345
        c,s=math.cos(.94),math.sin(.94)
        ahead,up=u*c-v*s,u*s+v*c
        c,s=math.cos(.96),math.sin(.96)
        bend = tags.get("Elbow", 0.0)
        elbow = math.exp(-((y-.735)/.095)**2)
        return (ahead*c+w*s-u+.048*bend+.056*elbow, up-v+.096*bend-.043*elbow,
                side*(w*c-ahead*s-w+.048*elbow))
    if name == "FallBlink" and "FallEye" in tags:
        along = (lateral-.230)/.075
        lid = 1.249-.018*along-.018*along*along
        return (-.055 if "Glint" in tags else -.008), .949*(lid-y), 0.0
    if name == "FallWail":
        if "Lip" in tags:
            # The curved mouth interior drawn by FallenMousePose covers the crease.
            return -.018, 0.0, 0.0
        # Raise a soft brow on the unbroken dome above each closed eye.
        brow = (math.exp(-((y - 1.30 - .18 * (.205 - lateral)) / .047) ** 2
                         - ((lateral - .18) / .115) ** 2) * _smooth(.1, .2, x))
        return .030 * brow, .014 * brow, 0.0
    return 0.0, 0.0, 0.0
