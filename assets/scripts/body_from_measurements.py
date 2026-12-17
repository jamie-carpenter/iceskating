# Builds the skater body from body_measurements.txt: horizontal cross-sections (radii at evenly
# spaced angles around a centre, in studs, every 0.05 studs up each part) of the reference body,
# lofted ring to ring into one piece per part (collection "SkaterBodyParts"; the right limbs mirror the
# left), with a fuller bust; the hips and legs are melted together from theirs into one piece. The
# hands (palm, four fingers, thumb) are built from rounded tubes; the feet (a low heel, a gentle arch,
# five toes) are simple shapes melted into the lower shin. Every piece is then fused into one seamless,
# smoothed body (collection "SkaterBody", object "Body") so no lines show where parts
# meet. The base underwear, a bandeau and boy shorts, is painted on: a texture that's white where
# it's worn and transparent elsewhere (assets/textures/skater_body_paint.png), so in Roblox the part
# colour shows through as the skin and the underwear has no thickness. Rigging (bones and skinning)
# happens in Studio with Avatar Auto Setup.
# Run inside Blender: exec(open(r"<repo>/assets/scripts/body_from_measurements.py").read()); build();
# then export_for_game() writes the lighter version that's uploaded to Roblox.
# Units: 1 Blender unit = 1 stud. +Z up, the body faces -Y, the soles sit at z = 0.
import bmesh
import bpy
import math
import os
from mathutils import Vector

HERE = r"C:\Users\jgail\OneDrive\Documents\Roblox Projects\iceskating\assets\scripts"
PAINT_FILE = os.path.join(os.path.dirname(HERE), "textures", "skater_body_paint.png")
# the version that goes into the game: lighter (Roblox takes at most 20,000 triangles in one mesh),
# with its own copy of the paint, exported as GLB
GAME_TRIANGLES = 19600
GAME_PAINT_FILE = os.path.join(os.path.dirname(HERE), "textures", "skater_body_game_paint.png")
GAME_FILE = os.path.join(os.path.dirname(HERE), "models", "skater_body.glb")
# Roblox textures are at most 1024 square; only the painted zone (torso, hips, thighs) gets texture
# space, so the hems stay sharp. PAINT_EDGE is the width (studs) of the soft, anti-aliased hem edge
PAINT_SIZE = 1024
PAINT_EDGE = 0.006
# faces this far (studs) from any painted outline need no detail: they share a plain patch of texture
PAINT_REACH = 0.03
# the root's height above the ground (the reference's, in its raised shoes-on pose, is 4.836);
# measurements are relative to the root
ROOT_HEIGHT = 4.70
SKIN = (0.10, 0.11, 0.14)

# the bust: the front of the chest swells forward by up to BUST_FORWARD (studs). Seen from the side it's
# fullest at BUST_HEIGHT (root y), sloping up into the chest over BUST_ABOVE and rounding in underneath
# over BUST_BELOW; seen from above it's fullest BUST_APART either side of the middle, dips between by
# BUST_DIP (of its depth) and fades out towards the arms over BUST_SIDE
BUST_FORWARD = 0.135
BUST_HEIGHT = 0.42
BUST_ABOVE = 0.42
BUST_BELOW = 0.27
BUST_APART = 0.18
BUST_SIDE = 0.27
BUST_DIP = 0.28

# the left hand's fingers, front (index) to back (little): where along the palm (root z), how long,
# how thick
HAND_FINGERS = [(-0.15, 0.27, 0.033), (-0.06, 0.31, 0.034), (0.03, 0.28, 0.032), (0.11, 0.22, 0.028)]
# the left foot: a short, low foot, its heel only just off the ground. Heights are above the sole.
# FOOT_X is its centre line (root x); FOOT_WIDTH is half its width at the ball and at the heel (the
# edges run straight between them); FOOT_HEEL_LIFT is how far the heel is raised; FOOT_TOES are its
# toes, inner (big) to outer: how far across, how thick, how far forward the tip reaches (root z)
FOOT_X = -0.288
FOOT_WIDTH = (0.119, 0.100)
FOOT_HEEL_LIFT = 0.025
FOOT_TOES = [(0.0865, 0.035, -0.405), (0.0275, 0.024, -0.400), (-0.019, 0.0225, -0.380), (-0.0625, 0.021, -0.352), (-0.1025, 0.019, -0.320)]
# the shin narrows to the ankle this high above the sole. The reference's shin stops well short of
# that (the rest was its foot), so its cross-sections, from LEG_KNEE down to LEG_ANKLE (root y), are
# spread out to reach. ANKLE_SLIM is how much narrower than the reference's the ankle is
ANKLE_HEIGHT = 0.42
ANKLE_SLIM = 0.20
LEG_KNEE = -2.65
LEG_ANKLE = -3.86
# the foot piece carries on up the shin to this height, and the leg piece stops SHIN_OVERLAP below it
SHIN_TOP = 1.15
SHIN_OVERLAP = 0.30
# the hands and feet are fused on their own, finer (fingers and toes are small), then joined onto
# the body; the joins are smoothed within JUNCTION_REACH of where they meet the arm and leg
EXTREMITY_VOXEL = 0.0045
EXTREMITY_SMOOTH = 6
# everything is then fused once more at FINAL_VOXEL into one surface, and brought down to
# TOTAL_TRIANGLES at the end
FINAL_VOXEL = 0.0065
TOTAL_TRIANGLES = 80000
JUNCTIONS = [(-0.98, -0.82, -0.02), (-0.295, -ROOT_HEIGHT + SHIN_TOP - SHIN_OVERLAP / 2, 0.055)]
JUNCTION_REACH = 0.2
JUNCTION_SMOOTH = 150
# fusing the body (all but the hands and feet): the voxel size of the remesh (studs), how much the
# whole surface is smoothed, and how much more around the joints (within JOINT_REACH of each); and
# how much the finished surface is smoothed after its triangles are cut down
VOXEL = 0.011
SMOOTH_ITERATIONS = 16
SMOOTH_FACTOR = 0.7
JOINT_SMOOTH_ITERATIONS = 70
JOINT_REACH = 0.26
SETTLE_ITERATIONS = 2
# where the reference's joints are (root frame; the right side mirrors the left); the elbows and knees
# are evened out on their own, below
JOINTS = [
    (0.0, 1.59, 0.012),  # neck
    (-0.484, 0.96, 0.008),  # shoulder
    (-0.98, -0.80, -0.004),  # wrist
    (0.0, -0.618, -0.03),  # waist
]

# the creases where the arms meet the chest and the hips meet the waist, and the wrists: each is
# melted smooth within an ellipsoid (centre, half-sizes, root frame; the right side mirrors the left)
CREASES = [
    ((-0.50, 0.78, 0.01), (0.24, 0.42, 0.42)),  # shoulder, down to the armpit
    ((-0.45, -0.72, 0.06), (0.34, 0.22, 0.55)),  # hip
]
CREASE_ROUNDS = 220
WRISTS = [((-0.965, -0.78, 0.025), (0.16, 0.15, 0.18))]
WRIST_ROUNDS = 60

# the knee and elbow: the pieces above and below each are measured separately and don't quite line up,
# so their outlines are joined into one across the gap (from, to: root y) and evened out around it,
# over about BEND_EVEN, fading out BEND_REACH away
KNEE_GAP = (-2.68, -2.56)
ELBOW_GAP = (-0.19, -0.06)
BEND_EVEN = 0.11
BEND_REACH = 0.50
BEND_OVERLAP = 0.10

# the hips and legs are one shape, melted together over HIPS_MELT. The reference's hips end in a flat
# underside and its thighs start with a lump, so both are replaced: below HIPS_ROUND_FROM (root y) the
# hips round in underneath to the crotch, HIPS_ROUND_OVER lower; and the thighs carry on up inside them
# from the first height in THIGH_TOP, whose rows give how far they reach to the outside, the front and
# the back at each height (root y), next to what they do there
HIPS_MELT = 0.12
HIPS_ROUND_FROM = -0.99
HIPS_ROUND_OVER = 0.25
THIGH_TOP = [(-1.50, 1.0, 1.0, 1.0), (-1.40, 1.0, 0.995, 1.03), (-1.30, 0.995, 0.997, 1.077), (-1.20, 0.99, 1.0, 1.145),
             (-1.10, 0.965, 1.02, 1.21), (-1.00, 0.905, 1.03, 1.23), (-0.90, 0.77, 0.95, 1.10), (-0.80, 0.55, 0.60, 0.70)]
# how much smaller than the reference's the hips start out, sideways and at the back (melting in the
# thighs fills them out again)
HIPS_SIDE = 0.94
HIPS_BACK = 0.89
HIPS_STEP = 0.011
# the curve of the inner leg: how far (studs) the inside of the leg is pushed in towards the other leg
# (or away, negative) at each height (root y), from the crotch down: thigh, above the knee, knee,
# below the knee, calf
INNER_LEG = [(-3.50, 0.0), (-3.15, 0.014), (-2.88, -0.026), (-2.64, -0.016), (-2.38, -0.042), (-2.10, -0.026),
             (-1.80, 0.010), (-1.55, 0.031), (-1.30, 0.036), (-1.15, 0.030), (-1.00, 0.0)]

# the painted underwear. The bandeau covers the chest between these heights (root y), level all round;
# its ends finish in the creases where the arms meet the chest, at BANDEAU_WIDTH. The boy shorts have
# a low-rise waistband, WAIST_FRONT at the front rising to WAIST_BACK at the back, and leg openings on a slant, LEG_INNER at the inner thigh rising to LEG_OUTER at the outer hip; a band
# WAISTBAND_DEPTH deep along the top is painted a touch darker
BANDEAU = (0.13, 0.595)
WAIST_FRONT = -0.80
WAIST_BACK = -0.70
LEG_INNER = -1.36
LEG_OUTER = -1.13
WAISTBAND_DEPTH = 0.05
WAISTBAND_SHADE = 0.88
# nothing further out than these (root x) is painted: the arms hang beside the bandeau, and the hands
# beside the shorts
BANDEAU_WIDTH = 0.487
SHORTS_WIDTH = 0.80


def load():
    parts = {}
    with open(os.path.join(HERE, "body_measurements.txt")) as f:
        for block in f.read().split("#"):
            lines = [l.split() for l in block.strip().splitlines() if l.strip()]
            name, rows = lines[0][0], lines[1:]
            rings = []
            for row in rows:
                x, y, z = float(row[0]), float(row[1]), float(row[2])
                rings.append([x, y, z, [int(v) / 1000 for v in row[3:]]])
            parts[name] = rings
    return parts


def fill_misses(rings):
    """a missed ray (0) takes the average of its neighbours around the ring"""
    for ring in rings:
        r = ring[3]
        n = len(r)
        for i in range(n):
            if r[i] < 0.005:
                good = [r[(i + k) % n] for k in (-2, -1, 1, 2) if r[(i + k) % n] >= 0.005]
                r[i] = sum(good) / len(good) if good else 0.02
    return rings


def median_along(rings):
    """each angle's radius becomes the median of it and the rings either side (removes stray rays)"""
    out = []
    for k, ring in enumerate(rings):
        lo, hi = max(k - 1, 0), min(k + 1, len(rings) - 1)
        radii = []
        for i in range(len(ring[3])):
            vals = sorted(rings[j][3][i] for j in range(lo, hi + 1))
            radii.append(vals[len(vals) // 2])
        out.append([ring[0], ring[1], ring[2], radii])
    return out


def to_blender(x, y, z):
    """root frame (x right, y up, z back) -> Blender (x right, y back, z up)"""
    return Vector((x, z, y + ROOT_HEIGHT))


def material(name, color, roughness=0.6):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*color, 1.0)
    return mat


def loft(name, collection, rings, mat, grow=0.0, cap_bottom=0.02, cap_top=0.02, subdivide=1):
    """one mesh through `rings` (bottom to top); a cap is a point that far past the end ring, or None
    to leave that end open"""
    n = len(rings[0][3])
    bm = bmesh.new()
    verts = []
    for x, y, z, radii in rings:
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            r = radii[i] + grow
            ring.append(bm.verts.new(to_blender(x + math.cos(a) * r, y, z + math.sin(a) * r)))
        verts.append(ring)
    for k in range(len(verts) - 1):
        for i in range(n):
            bm.faces.new((verts[k][i], verts[k][(i + 1) % n], verts[k + 1][(i + 1) % n], verts[k + 1][i]))
    for end, past in ((0, cap_bottom), (-1, cap_top)):
        if past is None:
            continue
        x, y, z, _ = rings[end]
        sign = -1 if end == 0 else 1
        pole = bm.verts.new(to_blender(x, y + sign * past, z))
        ring = verts[end]
        for i in range(n):
            a, b = ring[i], ring[(i + 1) % n]
            bm.faces.new((pole, b, a) if end == 0 else (pole, a, b))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    if subdivide:
        mod = obj.modifiers.new("Smooth", "SUBSURF")
        mod.levels = subdivide
        mod.render_levels = subdivide
    return obj


def mirror_copy(obj, name, collection):
    mesh = obj.data.copy()
    mesh.name = name
    for v in mesh.vertices:
        v.co.x = -v.co.x
    mesh.flip_normals()
    twin = bpy.data.objects.new(name, mesh)
    collection.objects.link(twin)
    for mod in obj.modifiers:
        m = twin.modifiers.new(mod.name, mod.type)
        if mod.type == "SUBSURF":
            m.levels, m.render_levels = mod.levels, mod.render_levels
    return twin


def finer(rings, around, between):
    """the same outlines with `around` times as many angles and `between` times as many heights,
    along smooth curves through the measured points (first evened out a little, so small dents in the
    measurements don't show, except out at the shoulders, which would lose their slope)"""
    import numpy

    def curve(table, times, closed):
        count = len(table)
        at = numpy.arange(count * times if closed else (count - 1) * times + 1) / times
        i = numpy.minimum(at.astype(int), count - 1 if closed else count - 2)
        t = (at - i)[:, None]
        p0, p1, p2, p3 = (table[(i + k) % count if closed else numpy.clip(i + k, 0, count - 1)] for k in (-1, 0, 1, 2))
        return p1 + 0.5 * t * (p2 - p0 + t * (2 * p0 - 5 * p1 + 4 * p2 - p3 + t * (3 * (p1 - p2) + p3 - p0)))

    table = numpy.array([r[:3] + r[3] for r in rings])
    measured = table.copy()
    for _ in range(2):
        table[1:-1, 3:] = (table[:-2, 3:] + 2 * table[1:-1, 3:] + table[2:, 3:]) / 4
        table[:, 3:] = (numpy.roll(table[:, 3:], 1, 1) + 2 * table[:, 3:] + numpy.roll(table[:, 3:], -1, 1)) / 4
    angles = numpy.arange(len(rings[0][3])) / len(rings[0][3]) * 2 * math.pi
    sides = numpy.clip((numpy.abs(numpy.cos(angles)) - 0.55) / 0.3, 0, 1)
    keep = numpy.clip((table[:, 1:2] - 0.55) / 0.25, 0, 1) * sides
    table[:, 3:] += (measured[:, 3:] - table[:, 3:]) * keep
    table = curve(table, between, False)
    radii = curve(table[:, 3:].T, around, True).T
    return [[float(v) for v in row[:3]] + [[float(v) for v in ring]] for row, ring in zip(table, radii)]


def add_bust(rings):
    """the chest with its front swelled forward into the bust"""
    import numpy
    rings = finer(rings, 4, 4)
    angles = numpy.arange(len(rings[0][3])) / len(rings[0][3]) * 2 * math.pi
    for ring in rings:
        rise = ring[1] - BUST_HEIGHT
        if rise >= BUST_ABOVE or rise <= -BUST_BELOW:
            continue
        radii = numpy.array(ring[3])
        x, z = ring[0] + numpy.cos(angles) * radii, numpy.sin(angles) * radii
        out = numpy.abs(x)
        wide = numpy.where(out < BUST_APART,
                           1 - BUST_DIP * (0.5 + 0.5 * numpy.cos(math.pi * out / BUST_APART)),
                           0.5 + 0.5 * numpy.cos(math.pi * numpy.clip((out - BUST_APART) / BUST_SIDE, 0, 1)))
        if rise > 0:
            tall = 0.5 + 0.5 * math.cos(math.pi * rise / BUST_ABOVE)
        else:
            # its lower edge curves up towards the middle and the sides
            below = BUST_BELOW * (0.55 + 0.45 * wide)
            tall = (1 - numpy.clip(-rise / below, 0, 1) ** 2.2) ** 1.7
        front = numpy.clip(-z / 0.15, 0, 1)
        z = z - BUST_FORWARD * tall * wide * front
        x = x - ring[0]
        # back to a distance at each angle around the ring's centre
        turned = numpy.unwrap(numpy.arctan2(z, x))
        turned, reach = numpy.concatenate([turned - 2 * math.pi, turned, turned + 2 * math.pi]), numpy.tile(numpy.hypot(x, z), 3)
        order = numpy.argsort(turned)
        ring[3] = numpy.interp(angles, turned[order], reach[order]).tolist()
    return rings


def head_rings(rings):
    """the measured head, closed over its flat top with a rounded edge"""
    top = rings[-1]
    extra = [(0.022, 0.93), (0.040, 0.80), (0.052, 0.55)]
    for dy, scale in extra:
        rings.append([top[0], top[1] + dy, top[2], [r * scale for r in top[3]]])
    return rings


def new_collection(name):
    old = bpy.data.collections.get(name)
    if old:
        for obj in list(old.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(old)
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def evaluated_mesh(obj):
    """obj's mesh with its modifiers applied (a new mesh datablock)"""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    return bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))


def apply_modifiers(obj):
    mesh = evaluated_mesh(obj)
    old = obj.data
    obj.modifiers.clear()
    obj.data = mesh
    bpy.data.meshes.remove(old)


def fuse(parts, col, skin):
    """every piece merged into one closed surface (a voxel remesh of their union), the creases where
    pieces met smoothed away, and brought down to the triangle budget"""
    bm = bmesh.new()
    for obj in parts.values():
        mesh = evaluated_mesh(obj)
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    mesh = bpy.data.meshes.new("Body")
    bm.to_mesh(mesh)
    bm.free()
    body = bpy.data.objects.new("Body", mesh)
    col.objects.link(body)
    mesh.remesh_voxel_size = VOXEL
    mesh.remesh_voxel_adaptivity = 0.0
    bpy.context.view_layer.objects.active = body
    with bpy.context.temp_override(active_object=body, object=body, selected_objects=[body], selected_editable_objects=[body]):
        bpy.ops.object.voxel_remesh()

    smooth = body.modifiers.new("Smooth", "LAPLACIANSMOOTH")
    smooth.iterations = SMOOTH_ITERATIONS
    smooth.lambda_factor = SMOOTH_FACTOR
    smooth.use_volume_preserve = True
    smooth.use_normalized = True
    apply_modifiers(body)

    # and much more around every joint, fading out with distance, so the creases where pieces met go
    joints = []
    for x, y, z in JOINTS:
        joints.append(to_blender(x, y, z))
        if x != 0:
            joints.append(to_blender(-x, y, z))
    group = body.vertex_groups.new(name="Joints")
    for v in body.data.vertices:
        weight = max(max(0.0, 1 - (v.co - j).length / JOINT_REACH) for j in joints)
        if weight > 0:
            group.add([v.index], weight, "REPLACE")
    joint_smooth = body.modifiers.new("JointSmooth", "LAPLACIANSMOOTH")
    joint_smooth.iterations = JOINT_SMOOTH_ITERATIONS
    joint_smooth.lambda_factor = SMOOTH_FACTOR
    joint_smooth.use_volume_preserve = True
    joint_smooth.use_normalized = True
    joint_smooth.vertex_group = "Joints"
    apply_modifiers(body)
    body.vertex_groups.clear()
    melt(body, CREASES, CREASE_ROUNDS)
    body.data.materials.clear()
    body.data.materials.append(skin)
    for poly in body.data.polygons:
        poly.use_smooth = True
    return body


def chain(bm, points, widths, depths, side_hint=(1, 0, 0), segments=14, end_rings=3):
    """a smooth tube through `points` (root frame), rounded off at both ends; its cross-section is an
    ellipse `widths[i]` across (towards `side_hint`, root frame) and `depths[i]` the other way"""
    pts = [to_blender(*p) for p in points]
    hint = Vector((side_hint[0], side_hint[2], side_hint[1]))
    rings = []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        tangent = (b - a).normalized()
        side = (hint - tangent * hint.dot(tangent)).normalized()
        other = tangent.cross(side).normalized()
        rings.append((p, tangent, side, other, widths[i], depths[i]))

    def ring_verts(p, side, other, w, d):
        return [bm.verts.new(p + side * math.cos(2 * math.pi * j / segments) * w
                             + other * math.sin(2 * math.pi * j / segments) * d) for j in range(segments)]

    loops = [ring_verts(p, side, other, w, d) for p, _, side, other, w, d in rings]
    # hemispherical ends
    for end in (0, -1):
        p, tangent, side, other, w, d = rings[end]
        out = -tangent if end == 0 else tangent
        reach = (w + d) / 2
        caps = []
        for k in range(1, end_rings + 1):
            theta = (math.pi / 2) * k / (end_rings + 1)
            caps.append(ring_verts(p + out * reach * math.sin(theta), side, other, w * math.cos(theta), d * math.cos(theta)))
        pole = bm.verts.new(p + out * reach)
        if end == 0:
            loops = list(reversed(caps)) + loops
            first_pole = pole
        else:
            loops = loops + caps
            last_pole = pole
    for k in range(len(loops) - 1):
        for j in range(segments):
            bm.faces.new((loops[k][j], loops[k][(j + 1) % segments], loops[k + 1][(j + 1) % segments], loops[k + 1][j]))
    for j in range(segments):
        bm.faces.new((first_pole, loops[0][(j + 1) % segments], loops[0][j]))
        bm.faces.new((last_pole, loops[-1][j], loops[-1][(j + 1) % segments]))


def add_mesh(bm, points, faces):
    verts = [bm.verts.new(p) for p in points]
    for face in faces:
        bm.faces.new([verts[i] for i in face])


def piece(name, collection, mat, build_with):
    bm = bmesh.new()
    build_with(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return obj


def left_hand(bm):
    """a relaxed hanging hand, palm towards the thigh (+x): the palm, four fingers fanning slightly
    and curling a touch towards the palm, and a thumb along the front edge"""
    palm_x, palm_z = -1.005, -0.03
    chain(bm,
          # starting inside the forearm, along its line, so the wrist widens into the palm without a step
          [(-0.950, -0.68, 0.050), (-0.963, -0.75, 0.034), (-0.977, -0.82, 0.014), (-0.991, -0.89, -0.008), (-1.001, -0.95, -0.022),
           (-1.008, -1.01, -0.03), (-1.01, -1.10, -0.03), (-1.01, -1.15, -0.03)],
          [0.066, 0.065, 0.062, 0.058, 0.057, 0.058, 0.055, 0.045], [0.085, 0.088, 0.096, 0.117, 0.142, 0.160, 0.165, 0.150])
    for z, length, r in HAND_FINGERS:
        spread = (z - palm_z) * 0.10
        chain(bm,
              [(palm_x - 0.005, -1.10, z), (palm_x, -1.10 - length * 0.5, z + spread), (palm_x + 0.02, -1.10 - length, z + spread * 2)],
              [r, r * 0.92, r * 0.80], [r, r * 0.92, r * 0.80], segments=10)
    chain(bm,
          [(-0.995, -0.93, -0.14), (-0.985, -1.02, -0.215), (-0.965, -1.10, -0.245)],
          [0.045, 0.036, 0.029], [0.045, 0.036, 0.029], segments=10)


def lower_leg_rings(rings):
    """the shin's cross-sections, spread out to reach down to the ankle, and each smoothed to a plain
    rounded outline (its first few harmonics)"""
    stretch = (LEG_KNEE - (ANKLE_HEIGHT - ROOT_HEIGHT)) / (LEG_KNEE - LEG_ANKLE)
    out = []
    for x, y, z, radii in rings:
        if y < LEG_ANKLE - 0.01:
            continue
        n = len(radii)
        smoothed = [sum(radii) / n] * n
        for h in (1, 2, 3):
            c = 2 / n * sum(r * math.cos(h * 2 * math.pi * i / n) for i, r in enumerate(radii))
            s = 2 / n * sum(r * math.sin(h * 2 * math.pi * i / n) for i, r in enumerate(radii))
            for i in range(n):
                a = h * 2 * math.pi * i / n
                smoothed[i] += c * math.cos(a) + s * math.sin(a)
        out.append([x, LEG_KNEE + (y - LEG_KNEE) * stretch if y < LEG_KNEE else y, z, smoothed])
    return out


def join_at_bend(lower, upper, gap):
    """the outlines below and above a knee or elbow joined into one across `gap`, so no line shows
    where they meet"""
    import numpy
    kept = [r for r in lower if r[1] <= gap[0]] + [r for r in upper if r[1] >= gap[1]]
    step = 0.025
    heights = numpy.arange(kept[0][1], kept[-1][1], step)
    table = numpy.array([[r[0], r[2]] + r[3] for r in kept])
    table = numpy.stack([numpy.interp(heights, [r[1] for r in kept], column) for column in table.T], axis=1)
    reach = int(3 * BEND_EVEN / step)
    bell = numpy.exp(-0.5 * (numpy.arange(-reach, reach + 1) * step / BEND_EVEN) ** 2)
    evened = numpy.stack([numpy.convolve(numpy.pad(column, reach, mode="edge"), bell / bell.sum(), "valid") for column in table.T], axis=1)
    middle = sum(gap) / 2
    t = numpy.clip(1 - numpy.abs(heights - middle) / BEND_REACH, 0, 1)[:, None]
    table = table + (evened - table) * t * t * (3 - 2 * t)
    return [[float(row[0]), float(y), float(row[1]), [float(v) for v in row[2:]]] for y, row in zip(heights, table)]


def split_at_bend(rings, gap):
    """the pieces below and above an elbow, from its joined outline; they overlap a little around it"""
    middle = sum(gap) / 2

    def tucked(ring, past):
        """the ring, drawn in the further it runs `past` the middle, to end inside the other piece"""
        return ring[:3] + [[r * (1 - 0.08 * max(past, 0) / BEND_OVERLAP) for r in ring[3]]]

    return ([tucked(r, r[1] - middle) for r in rings if r[1] <= middle + BEND_OVERLAP],
            [tucked(r, middle - r[1]) for r in rings if r[1] >= middle - BEND_OVERLAP])


def soft_min(a, b, k):
    """the union of two distance fields, blended into each other over about `k`"""
    import numpy
    h = numpy.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def outline_distance(rings, x, heights, z, waves=3, even=0.055, size=None, inner=None, under=None):
    """roughly how far each point of a grid is outside a limb's outline (negative inside). `x` and `z`
    are the grid's points (root frame, indexed x, height, z) and `heights` its heights (root y). The
    outline is smoothed to its first few `waves` around and over `even` studs up and down; `size`
    scales it and `inner` pushes out its +x side, at each height. With `under`, it ends below its first
    ring in a rounded underside reaching that much lower"""
    import numpy
    step = heights[1] - heights[0]
    reach = int(3 * even / step)
    bell = numpy.exp(-0.5 * (numpy.arange(-reach, reach + 1) * step / even) ** 2)

    def evened(values):
        return numpy.convolve(numpy.pad(values, reach, mode="edge"), bell / bell.sum(), "valid")

    at = [r[1] for r in rings]
    cx, cz = (evened(numpy.interp(heights, at, [r[k] for r in rings]))[None, :, None] for k in (0, 2))
    n = len(rings[0][3])
    radii = numpy.array([evened(numpy.interp(heights, at, [r[3][i] for r in rings])) for i in range(n)])
    if size is not None:
        radii = radii * size
    parts = numpy.fft.rfft(radii, axis=0) / n
    angle = numpy.arctan2(z - cz, x - cx)
    outline = numpy.broadcast_to(parts[0].real[None, :, None], angle.shape).copy()
    for k in range(1, waves + 1):
        outline += 2 * (parts[k].real[None, :, None] * numpy.cos(k * angle) - parts[k].imag[None, :, None] * numpy.sin(k * angle))
    if inner is not None:
        outline += evened(evened(inner))[None, :, None] * numpy.maximum(numpy.cos(angle), 0) ** 1.5
    # where the outline widens quickly, the surface is nearer than it is straight across
    lean = numpy.gradient(parts[0].real, step)[None, :, None]
    out = numpy.sqrt((x - cx) ** 2 + (z - cz) ** 2)
    distance = (out - outline) / numpy.sqrt(1 + lean * lean)
    if under is not None:
        below = numpy.maximum(at[0] - heights, 0)[None, :, None]
        near = numpy.sqrt((out / outline) ** 2 + (below / under) ** 2)
        slope = numpy.sqrt((out / outline ** 2) ** 2 + (below / under ** 2) ** 2) + 1e-6
        distance = numpy.where(below > 0, near * (near - 1) / slope, distance)
    return distance


def surface(field, step, low):
    """the mesh (points and faces, Blender coordinates) where a distance field is zero; `low` is the
    grid's lowest corner (root frame)"""
    import numpy
    import openvdb
    grid = openvdb.FloatGrid(1.0)
    grid.copyFromArray(field.astype(numpy.float32))
    points, triangles, quads = grid.convertToPolygons(isovalue=0.0)
    points = points * step + numpy.array(low)
    points = numpy.stack([points[:, 0], points[:, 2], points[:, 1] + ROOT_HEIGHT], axis=1)
    return points.tolist(), triangles.tolist() + quads.tolist()


def left_foot_field(x, h, z, shin):
    """the signed distance to the left foot and shin at points (x from the foot's centre line, h above
    the sole, z back): simple rounded shapes melted into one. `shin` is the distance to the shin"""
    import numpy

    def ball(centre, radii):
        px, ph, pz = ((v - c) / r for v, c, r in zip((x, h, z), centre, radii))
        k0 = numpy.sqrt(px * px + ph * ph + pz * pz) + 1e-6
        k1 = numpy.sqrt((px / radii[0]) ** 2 + (ph / radii[1]) ** 2 + (pz / radii[2]) ** 2) + 1e-6
        return k0 * (k0 - 1) / k1

    def limb(a, b, ra, rb):
        ab = [q - p for p, q in zip(a, b)]
        t = numpy.clip(((x - a[0]) * ab[0] + (h - a[1]) * ab[1] + (z - a[2]) * ab[2]) / sum(v * v for v in ab), 0, 1)
        return numpy.sqrt((x - a[0] - t * ab[0]) ** 2 + (h - a[1] - t * ab[1]) ** 2 + (z - a[2] - t * ab[2]) ** 2) - (ra + (rb - ra) * t)

    # the heel is raised a little: everything behind the ball of the foot shears up
    t = numpy.clip((z + 0.20) / 0.34, 0, 1)
    h = h - FOOT_HEEL_LIFT * t * t * (3 - 2 * t)

    # the body of the foot, one shape from the heel to the ball: its edges run straight, narrowing a
    # little towards the heel; rounded off at both ends
    back, front = 0.120, -0.200
    width = numpy.interp(z, [front, back], [FOOT_WIDTH[0], FOOT_WIDTH[1]])
    t = numpy.clip((z + 0.22) / 0.34, 0, 1)
    middle = (0.100 + 0.112 * t * t * (3 - 2 * t)) / 2
    end = numpy.maximum(z - back, 0) / 0.108 + numpy.maximum(front - z, 0) / 0.085
    p = 2.4
    foot = (numpy.abs(x / width) ** p + numpy.abs((h - middle) / middle) ** p + end ** p) ** (1 / p)
    foot = (foot - 1) * numpy.minimum(width, middle)
    # up the back of the heel into the ankle
    foot = soft_min(foot, limb((-0.002, 0.130, 0.115), (-0.004, 0.360, 0.085), 0.084, 0.030), 0.05)
    # the instep: down from the front of the ankle to the ball of the foot
    instep = limb((0.0, 0.265, 0.035), (0.012, 0.074, -0.155), 0.088, 0.048)
    foot = soft_min(foot, instep, 0.07)
    # a slight hollow under the inner side of the arch
    hollow = ball((0.060, -0.030, -0.010), (0.070, 0.055, 0.120))
    foot = -soft_min(-foot, hollow, 0.03)
    foot = soft_min(foot, shin, 0.09)
    # the ankle bones
    foot = soft_min(foot, ball((0.042, 0.320, 0.065), (0.033, 0.050, 0.050)), 0.05)
    foot = soft_min(foot, ball((-0.050, 0.295, 0.080), (0.033, 0.050, 0.050)), 0.05)

    # the toes: melted together at the base, side by side with a crease between them at the tips
    t = numpy.clip((z + 0.345) / 0.075, 0, 1)
    web = 0.003 + 0.027 * t * t * (3 - 2 * t)
    toes = None
    for dx, r, tip in FOOT_TOES:
        end = tip + r
        knuckle = end + 0.065
        toe = numpy.minimum(limb((dx * 0.84, r + 0.020, -0.19), (dx * 0.97, r + 0.014, knuckle), r, r * 0.96),
                            limb((dx * 0.97, r + 0.014, knuckle), (dx, r * 0.92, end), r * 0.96, r))
        toes = toe if toes is None else soft_min(toes, toe, web)
    foot = soft_min(foot, toes, 0.02)
    # flat where it rests on the ground
    return -soft_min(-foot, h, 0.02)


def left_foot(rings):
    """the left foot and the lower shin as one closed mesh (points and faces, Blender coordinates),
    the surface of left_foot_field. `rings` are the shin's, from lower_leg_rings"""
    import numpy
    step = EXTREMITY_VOXEL
    low = (-0.22, -0.03, -0.48)
    xs, hs, zs = (numpy.arange(a, b, step, dtype=numpy.float32) for a, b in zip(low, (0.22, SHIN_TOP + 0.03, 0.34)))
    x, h, z = numpy.meshgrid(xs, hs, zs, indexing="ij")

    # the shin, with a slimmer ankle, tucking in below it to disappear inside the heel
    slim = numpy.clip((ANKLE_HEIGHT + 0.43 - hs) / 0.43, 0, 1)
    tuck = numpy.clip((ANKLE_HEIGHT - hs) / 0.26, 0, 1)
    size = (1 - ANKLE_SLIM * slim * slim * (3 - 2 * slim)) * (1 - 0.5 * tuck * tuck)
    shin = outline_distance(rings, x + FOOT_X, hs - ROOT_HEIGHT, z, size=size)
    # slipping just inside the leg piece towards the top, so the two cross without an edge
    t = numpy.clip((h - (SHIN_TOP - SHIN_OVERLAP)) / SHIN_OVERLAP, 0, 1)
    shin = shin + 0.012 * t * t
    shin = numpy.maximum(numpy.maximum(shin, h - SHIN_TOP), 0.16 - h)

    return surface(left_foot_field(x, h, z, shin), step, (low[0] + FOOT_X, low[1] - ROOT_HEIGHT, low[2]))


def legs_and_hips(leg, hips):
    """the hips and both legs, down to where the feet take over, as one closed mesh (points and faces,
    Blender coordinates). `leg` and `hips` are the left leg's and the hips' outlines"""
    import numpy
    # the thigh's outline a little way down, carried on up inside the hips
    start, top = THIGH_TOP[0][0], THIGH_TOP[-1][0]
    level = [r for r in leg if start - 0.10 <= r[1] <= start]
    n = len(level[0][3])
    radii = [sum(r[3][i] for r in level) / len(level) for i in range(n)]
    x0, z0 = (sum(r[k] for r in level) / len(level) for k in (0, 2))
    leg = [r for r in leg if r[1] <= start]
    for y in numpy.arange(start + 0.025, top, 0.025):
        outer, front, back = (numpy.interp(y, [row[0] for row in THIGH_TOP], [row[k] for row in THIGH_TOP]) for k in (1, 2, 3))
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            across, along = math.cos(a), math.sin(a)
            side = outer if across < 0 else 1.0
            ring.append(radii[i] * (side * across ** 2 + (front if along < 0 else back) * along ** 2))
        leg.append([x0, float(y), z0, ring])

    # the hips
    hips = [r for r in hips if r[1] > HIPS_ROUND_FROM]
    for ring in hips:
        for i in range(len(ring[3])):
            a = 2 * math.pi * i / len(ring[3])
            ring[3][i] *= (1 - (1 - HIPS_SIDE) * math.cos(a) ** 2) * (1 - (1 - HIPS_BACK) * max(math.sin(a), 0) ** 2)
    step = HIPS_STEP
    low = (-step * round(0.80 / step), leg[0][1] - 0.03, -0.50)
    xs = low[0] + numpy.arange(2 * round(0.80 / step) + 1) * step
    hs, zs = numpy.arange(low[1], hips[-1][1] + 0.03, step), numpy.arange(low[2], 0.66, step)
    x, h, z = numpy.meshgrid(xs.astype(numpy.float32), hs.astype(numpy.float32), zs.astype(numpy.float32), indexing="ij")

    # the inside of the leg curves in and out on its way down
    inner = numpy.interp(hs, [p[0] for p in INNER_LEG], [p[1] for p in INNER_LEG])
    end = numpy.clip((leg[0][1] + 0.10 - hs) / 0.10, 0, 1)
    left = outline_distance(leg, x, hs, z, inner=inner, size=1 - 0.08 * end)
    left = numpy.maximum(numpy.maximum(left, h - leg[-1][1]), leg[0][1] - h)
    both = numpy.minimum(left, left[::-1])
    middle = outline_distance(hips, x, hs, z, waves=6, even=0.03, under=HIPS_ROUND_OVER)
    middle = numpy.maximum(middle, h - hips[-1][1])
    return surface(soft_min(both, middle, HIPS_MELT), step, low)


def build_parts(col, skin):
    """the body's pieces, each closed: the measured ones lofted through their rings, the hips and legs
    melted into one, the hands and feet built with fingers and toes"""
    data = {k: fill_misses(v) for k, v in load().items()}
    data["UpperTorso"] = add_bust(data["UpperTorso"])
    # the leg piece stops partway down the shin, and the foot piece carries on from there
    shin = lower_leg_rings(data["LeftLowerLeg"])
    leg = [r for r in shin if r[1] + ROOT_HEIGHT >= SHIN_TOP - SHIN_OVERLAP]
    leg = join_at_bend(leg, data["LeftUpperLeg"], KNEE_GAP)
    hips = data["LowerTorso"]
    arm = join_at_bend(data["LeftLowerArm"], data["LeftUpperArm"], ELBOW_GAP)
    data["LeftLowerArm"], data["LeftUpperArm"] = split_at_bend(arm, ELBOW_GAP)
    parts = {}
    for part, rings in data.items():
        if part in ("LeftHand", "LeftFoot", "LeftUpperLeg", "LeftLowerLeg", "LowerTorso"):
            continue
        if part == "Head":
            parts[part] = loft(part, col, head_rings(rings), skin, cap_bottom=0.004, cap_top=0.004)
            continue
        parts[part] = loft(part, col, rings, skin)
    parts["HipsAndLegs"] = piece("HipsAndLegs", col, skin, lambda bm: add_mesh(bm, *legs_and_hips(leg, hips)))
    parts["LeftHand"] = piece("LeftHand", col, skin, left_hand)
    parts["LeftFoot"] = piece("LeftFoot", col, skin, lambda bm: add_mesh(bm, *left_foot(shin)))
    for part in list(parts):
        if part.startswith("Left"):
            twin = "Right" + part[len("Left"):]
            parts[twin] = mirror_copy(parts[part], twin, col)
    return parts


def underwear_planes():
    """the planes outlining the underwear, as (point, normal) in the root frame (kept side: along the
    normal): the shorts' waistband and leg openings, and the waistband's trim"""
    slope = (WAIST_BACK - WAIST_FRONT) / 0.8
    mid = (WAIST_FRONT + WAIST_BACK) / 2

    def leg(xa, ya, xb, yb):
        dx, dy = xb - xa, yb - ya
        return (xa, ya, 0.0), ((-dy, dx, 0.0) if dx > 0 else (dy, -dx, 0.0))

    return {
        "shorts": [((0.0, mid, 0.0), (0.0, -1.0, slope)),
                   leg(-0.08, LEG_INNER, -0.70, LEG_OUTER), leg(0.08, LEG_INNER, 0.70, LEG_OUTER)],
        "trim": [((0.0, mid - WAISTBAND_DEPTH, 0.0), (0.0, 1.0, -slope))],
    }


def underwear_depth(x, y, z):
    """how far inside the underwear each point on the body (root frame) is, and how far inside the
    waistband's trim: studs, negative outside"""
    import numpy

    def inside(planes):
        depth = None
        for (px, py, pz), (nx, ny, nz) in planes:
            d = ((x - px) * nx + (y - py) * ny + (z - pz) * nz) / math.sqrt(nx * nx + ny * ny + nz * nz)
            depth = d if depth is None else numpy.minimum(depth, d)
        return depth

    planes = underwear_planes()
    bandeau = numpy.minimum(numpy.minimum(y - BANDEAU[0], BANDEAU[1] - y), BANDEAU_WIDTH - numpy.abs(x))
    shorts = numpy.minimum(inside(planes["shorts"]), SHORTS_WIDTH - numpy.abs(x))
    return numpy.maximum(bandeau, shorts), numpy.minimum(shorts, inside(planes["trim"]))


def paint_underwear(body, name="SkaterSkinPainted", file=PAINT_FILE):
    """paints the bandeau and boy shorts onto the body as a texture that's white where they're worn
    and transparent elsewhere (so in Roblox the part's colour, the skin, shows through). Only faces
    near an outline get texture space of their own; the rest share a plain white or plain transparent
    patch down the texture's right side. Each texel's position on the body is baked, and the outlines
    are worked out from it exactly, with a soft edge, so the hems are straight and smooth. `name` is the
    material it gets and `file` where the texture is saved"""
    import numpy
    co = numpy.empty(len(body.data.vertices) * 3, dtype=numpy.float32)
    body.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    # Blender (x, y, z) -> root frame (x, y up, z back)
    depth, trim = underwear_depth(co[:, 0], co[:, 2] - ROOT_HEIGHT, co[:, 1])

    zone, worn_faces = set(), set()
    for poly in body.data.polygons:
        corners = list(poly.vertices)
        if depth[corners].max() < -PAINT_REACH:
            continue
        if depth[corners].min() > PAINT_REACH and trim[corners].max() < -PAINT_REACH:
            worn_faces.add(poly.index)
        else:
            zone.add(poly.index)

    # unwrap the zone into most of the texture, and park the other faces on the plain patches
    bpy.context.view_layer.objects.active = body
    for obj in bpy.context.view_layer.objects:
        obj.select_set(obj == body)
    bpy.ops.object.mode_set(mode="OBJECT")
    for poly in body.data.polygons:
        poly.select = poly.index in zone
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = body.data.uv_layers.active.data
    for poly in body.data.polygons:
        for li in poly.loop_indices:
            if poly.index in zone:
                uv[li].uv = uv[li].uv * 0.94
            else:
                uv[li].uv = (0.975, 0.25 if poly.index in worn_faces else 0.75)

    # bake each texel's position on the body (faces outside the zone mark theirs as "none")
    image = bpy.data.images.get("BodyPosition")
    if image:
        bpy.data.images.remove(image)
    image = bpy.data.images.new("BodyPosition", PAINT_SIZE, PAINT_SIZE, alpha=True, float_buffer=True)
    image.colorspace_settings.name = "Non-Color"
    body.data.materials.clear()
    for pass_name, zoned in (("PaintNone", False), ("PaintZone", True)):
        mat = bpy.data.materials.get(pass_name) or bpy.data.materials.new(pass_name)
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        nodes.clear()
        out = nodes.new("ShaderNodeOutputMaterial")
        emit = nodes.new("ShaderNodeEmission")
        links.new(emit.outputs["Emission"], out.inputs["Surface"])
        if zoned:
            geometry = nodes.new("ShaderNodeNewGeometry")
            links.new(geometry.outputs["Position"], emit.inputs["Color"])
        else:
            emit.inputs["Color"].default_value = (0.0, 0.0, -100.0, 1.0)
        target = nodes.new("ShaderNodeTexImage")
        target.image = image
        nodes.active = target
        body.data.materials.append(mat)
    for poly in body.data.polygons:
        poly.material_index = 1 if poly.index in zone else 0
    scene = bpy.context.scene
    engine = scene.render.engine
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT", use_clear=True)
    scene.render.engine = engine

    # the outlines, from each texel's position
    pos = numpy.empty(PAINT_SIZE * PAINT_SIZE * 4, dtype=numpy.float32)
    image.pixels.foreach_get(pos)
    pos = pos.reshape(-1, 4)
    on_body = (pos[:, 2] > -50) & (pos[:, 3] > 0.5)
    depth, trim = underwear_depth(pos[:, 0], pos[:, 2] - ROOT_HEIGHT, pos[:, 1])

    def soft(distance):
        """0..1 across an outline, softened over PAINT_EDGE"""
        t = numpy.clip(distance / PAINT_EDGE + 0.5, 0, 1)
        return t * t * (3 - 2 * t)

    worn = numpy.where(on_body, soft(depth), 0.0)
    shade = numpy.where(on_body, 1.0 - (1.0 - WAISTBAND_SHADE) * soft(trim), 1.0)
    # the plain patches: white below, transparent above
    u = (numpy.arange(PAINT_SIZE * PAINT_SIZE) % PAINT_SIZE) / PAINT_SIZE
    v = (numpy.arange(PAINT_SIZE * PAINT_SIZE) // PAINT_SIZE) / PAINT_SIZE
    worn = numpy.where(u > 0.95, numpy.where(v < 0.5, 1.0, 0.0), worn)
    shade = numpy.where(u > 0.95, 1.0, shade)
    paint = numpy.stack([shade, shade, shade, worn], axis=1).astype(numpy.float32)

    result = bpy.data.images.get(name + "Texture")
    if result:
        bpy.data.images.remove(result)
    result = bpy.data.images.new(name + "Texture", PAINT_SIZE, PAINT_SIZE, alpha=True)
    result.pixels.foreach_set(paint.ravel())
    result.filepath_raw = file
    result.file_format = "PNG"
    result.save()

    # the body's own material: the skin colour under the paint (as Roblox shows it)
    body.data.materials.clear()
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.6
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = result
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (*SKIN, 1.0)
    links.new(tex.outputs["Alpha"], mix.inputs["Factor"])
    links.new(tex.outputs["Color"], mix.inputs[7])
    links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    body.data.materials.append(mat)
    for poly in body.data.polygons:
        poly.material_index = 0


def melt(obj, spots, rounds):
    """smooths away creases inside each spot (an ellipsoid; see CREASES), fading out towards its edge:
    every point moves towards the average of its neighbours, over and over"""
    import numpy
    mesh = obj.data
    count = len(mesh.vertices)
    co = numpy.empty(count * 3, dtype=numpy.float32)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3).astype(numpy.float64)
    weight = numpy.zeros(count)
    for centre, half in spots:
        for side in (1, -1):
            middle = numpy.array(to_blender(centre[0] * side, centre[1], centre[2]))
            away = numpy.linalg.norm((co - middle) / numpy.array((half[0], half[2], half[1])), axis=1)
            t = numpy.clip(1.8 * (1 - away), 0, 1)
            weight = numpy.maximum(weight, t * t * (3 - 2 * t))
    edges = numpy.empty(len(mesh.edges) * 2, dtype=numpy.int64)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    edges = edges[(weight[edges[:, 0]] > 0) | (weight[edges[:, 1]] > 0)]
    # work on just the points these edges touch
    used, edges = numpy.unique(edges, return_inverse=True)
    edges = edges.reshape(-1, 2)
    a, b = numpy.concatenate([edges[:, 0], edges[:, 1]]), numpy.concatenate([edges[:, 1], edges[:, 0]])
    points, pull = co[used], (weight[used] * 0.5)[:, None]
    neighbours = numpy.bincount(a, minlength=len(used))[:, None]
    for _ in range(rounds):
        average = numpy.stack([numpy.bincount(a, points[b, i], len(used)) for i in range(3)], axis=1) / neighbours
        points = points + (average - points) * pull
    co[used] = points
    mesh.vertices.foreach_set("co", co.astype(numpy.float32).ravel())
    mesh.update()


def remesh(obj, voxel):
    obj.data.remesh_voxel_size = voxel
    obj.data.remesh_voxel_adaptivity = 0.0
    bpy.context.view_layer.objects.active = obj
    with bpy.context.temp_override(active_object=obj, object=obj, selected_objects=[obj], selected_editable_objects=[obj]):
        bpy.ops.object.voxel_remesh()


def smooth(obj, iterations, group=None):
    mod = obj.modifiers.new("Smooth", "LAPLACIANSMOOTH")
    mod.iterations = iterations
    mod.lambda_factor = SMOOTH_FACTOR
    mod.use_volume_preserve = True
    mod.use_normalized = True
    if group:
        mod.vertex_group = group
    apply_modifiers(obj)


def fuse_extremity(obj, col):
    """a hand or foot fused on its own, fine enough to keep the fingers or toes apart (a foot is
    already one smooth surface)"""
    mesh = evaluated_mesh(obj)
    fused = bpy.data.objects.new(obj.name + "Fused", mesh)
    col.objects.link(fused)
    if obj.name.endswith("Hand"):
        remesh(fused, EXTREMITY_VOXEL)
        smooth(fused, EXTREMITY_SMOOTH)
    return fused


def weight_group(obj, name, points, reach):
    """a vertex group weighted 1 at each point, fading to 0 at `reach` (Blender coordinates)"""
    import numpy
    count = len(obj.data.vertices)
    co = numpy.empty(count * 3, dtype=numpy.float32)
    obj.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    weight = numpy.zeros(count, dtype=numpy.float32)
    for p in points:
        d = numpy.linalg.norm(co - numpy.array(p, dtype=numpy.float32), axis=1)
        weight = numpy.maximum(weight, 1 - d / reach)
    group = obj.vertex_groups.new(name=name)
    # in steps of 1/32, so the group fills in a few batches rather than one vertex at a time
    steps = numpy.ceil(weight * 32)
    for level in range(1, 33):
        indices = numpy.nonzero(steps == level)[0]
        if len(indices):
            group.add(indices.tolist(), level / 32, "REPLACE")
    return group


def attach_extremities(body, extremities):
    """joins the hands and feet onto the body: everything is fused once more, finely, into one
    surface, the joins at the wrists and ankles are smoothed so no line shows, and the whole is
    brought down to the triangle budget"""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    for obj in extremities:
        bm.from_mesh(obj.data)
    bm.to_mesh(body.data)
    bm.free()
    for obj in extremities:
        bpy.data.objects.remove(obj, do_unlink=True)
    remesh(body, FINAL_VOXEL)

    points = []
    for x, y, z in JUNCTIONS:
        points += [to_blender(x, y, z), to_blender(-x, y, z)]
    weight_group(body, "Junctions", points, JUNCTION_REACH)
    smooth(body, JUNCTION_SMOOTH, "Junctions")
    body.vertex_groups.clear()
    melt(body, WRISTS, WRIST_ROUNDS)

    triangles = sum(len(p.vertices) - 2 for p in body.data.polygons)
    if triangles > TOTAL_TRIANGLES:
        decimate = body.modifiers.new("Decimate", "DECIMATE")
        decimate.ratio = TOTAL_TRIANGLES / triangles
        apply_modifiers(body)
        # cutting triangles leaves small bumps: iron them out (plain smoothing; the volume-keeping
        # kind throws up spikes on uneven triangles)
        settle = body.modifiers.new("Settle", "SMOOTH")
        settle.factor = 0.5
        settle.iterations = SETTLE_ITERATIONS
        apply_modifiers(body)
    for poly in body.data.polygons:
        poly.use_smooth = True


def build():
    # clear earlier builds first, so the new pieces get their plain names
    for old in ("DollBody", "DollBody_Female", "SkaterBody", "SkaterBodyParts"):
        new_collection(old)
        bpy.data.collections.remove(bpy.data.collections[old])
    skin = material("SkaterSkin", SKIN)

    parts_col = new_collection("SkaterBodyParts")
    parts = build_parts(parts_col, skin)
    col = new_collection("SkaterBody")
    ends = ("LeftHand", "RightHand", "LeftFoot", "RightFoot")
    body = fuse({k: v for k, v in parts.items() if k not in ends}, col, skin)
    attach_extremities(body, [fuse_extremity(parts[k], col) for k in ends])
    paint_underwear(body)
    # the pieces stay for reference, out of sight
    parts_col.hide_viewport = True
    parts_col.hide_render = True
    return {"Body": body}


def export_for_game():
    """the version that's uploaded to Roblox (collection "SkaterGameBody", object "SkaterBody"): the
    finished body brought down to GAME_TRIANGLES, shaded by the detailed body's normals so it still
    looks smooth, painted again for its own triangles and saved as GAME_FILE"""
    body = bpy.data.objects["Body"]
    col = new_collection("SkaterGameBody")
    game = bpy.data.objects.new("SkaterBody", body.data.copy())
    game.data.name = "SkaterBody"
    col.objects.link(game)
    triangles = sum(len(p.vertices) - 2 for p in game.data.polygons)
    lighter = game.modifiers.new("Decimate", "DECIMATE")
    lighter.ratio = GAME_TRIANGLES / triangles
    lighter.use_collapse_triangulate = True
    apply_modifiers(game)
    for layer in list(game.data.uv_layers):
        game.data.uv_layers.remove(layer)
    game.data.uv_layers.new(name="UVMap")
    paint_underwear(game, "SkaterGameSkin", GAME_PAINT_FILE)
    shade = game.modifiers.new("Normals", "DATA_TRANSFER")
    shade.object = body
    shade.use_loop_data = True
    shade.data_types_loops = {"CUSTOM_NORMAL"}
    shade.loop_mapping = "POLYINTERP_NEAREST"
    apply_modifiers(game)

    # tidy names, and only the one material, for the file
    game.data.name = "SkaterBody"
    skin = bpy.data.materials["SkaterGameSkin"]
    game.data.materials.clear()
    game.data.materials.append(skin)

    os.makedirs(os.path.dirname(GAME_FILE), exist_ok=True)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(obj == game)
    bpy.context.view_layer.objects.active = game
    bpy.ops.export_scene.gltf(filepath=GAME_FILE, export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=False, export_normals=True, export_texcoords=True)
    return game
