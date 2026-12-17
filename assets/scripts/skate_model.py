# Builds a stylized figure skate in the open Blender scene (collection "IceSkate").
# Run inside Blender: exec(open(r"<repo>/assets/scripts/skate_model.py").read())
# Units are metres; +X is toe, +Z is up. The sole sits at z = 0, the blade below it.
import bmesh
import bpy
import math
from mathutils import Vector

COLLECTION = "IceSkate"

# --- helpers -----------------------------------------------------------------


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def piecewise(points, x):
    if x <= points[0][0]:
        return points[0][1]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if x <= x1:
            return lerp(y0, y1, (x - x0) / (x1 - x0))
    return points[-1][1]


def material(name, color, metallic=0.0, roughness=0.5):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*color, 1.0)
    return mat


def srgb(hex_str):
    def channel(c):
        c = c / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return tuple(channel(int(hex_str[i : i + 2], 16)) for i in (0, 2, 4))


def new_object(name, bm, mat, collection, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    return obj


def superellipse_ring(w, zlo, zhi, n_top, n_bot, count):
    zc, hh = (zlo + zhi) / 2, (zhi - zlo) / 2
    ring = []
    for i in range(count):
        a = 2 * math.pi * i / count
        c, s = math.cos(a), math.sin(a)
        n = n_top if s >= 0 else n_bot
        y = w * math.copysign(abs(c) ** (2 / n), c)
        z = zc + hh * math.copysign(abs(s) ** (2 / n), s)
        ring.append((y, z))
    return ring


def loft(stations, section, ring_count=16):
    """Lofts superellipse cross-sections along X; each end is capped with a fan."""
    bm = bmesh.new()
    rings = []
    for x in stations:
        w, zlo, zhi, n_top, n_bot = section(x)
        rings.append([bm.verts.new((x, y, z)) for y, z in superellipse_ring(w, zlo, zhi, n_top, n_bot, ring_count)])
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(ring_count):
            j = (i + 1) % ring_count
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        centre = bm.verts.new(sum((v.co for v in ring), Vector()) / len(ring))
        for i in range(ring_count):
            j = (i + 1) % ring_count
            bm.faces.new((centre, ring[j], ring[i]) if flip else (centre, ring[i], ring[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def extruded_profile(points, thickness):
    """A polygon in the XZ plane extruded symmetrically along Y."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -thickness / 2, z)) for x, z in points]
    back = [bm.verts.new((x, thickness / 2, z)) for x, z in points]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    # the outline is concave (toe pick), so ear-clip the side faces instead of leaving ngons
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    bmesh.ops.triangulate(bm, faces=ngons, quad_method="BEAUTY", ngon_method="EAR_CLIP")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def box(x0, x1, y_half, z0, z1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x = lerp(x0, x1, v.co.x + 0.5)
        v.co.y *= 2 * y_half
        v.co.z = lerp(z0, z1, v.co.z + 0.5)
    return bm


def add_bevel(obj, width, segments=1):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"


# --- shape -------------------------------------------------------------------

X_HEEL, X_TOE = -0.13, 0.175
BOOT_BOTTOM = 0.012  # the sole is under it
HEEL_ROUND, TOE_ROUND = 0.03, 0.05

WIDTH = [(-0.13, 0.040), (-0.06, 0.045), (0.02, 0.047), (0.09, 0.050), (0.14, 0.043), (0.175, 0.034)]


def boot_height(x):
    # tall ankle shaft at the back, sloping down over the instep to a low toe box
    height = lerp(0.26, 0.095, smoothstep(-0.005, 0.075, x))
    if x > 0.075:
        height = lerp(height, 0.058, smoothstep(0.075, X_TOE, x))
    return height


def end_factor(x):
    """1 along the body, falling to 0 at the rounded heel and toe."""
    t = 0.0
    if x < X_HEEL + HEEL_ROUND:
        t = (X_HEEL + HEEL_ROUND - x) / HEEL_ROUND
    elif x > X_TOE - TOE_ROUND:
        t = (x - (X_TOE - TOE_ROUND)) / TOE_ROUND
    return math.sqrt(max(0.0, 1 - min(1.0, t) ** 2))


def boot_section(x):
    f = end_factor(x)
    height = boot_height(x)
    lift = 0.35 if x > 0 else 0.15  # how far the bottom curls up at each end
    zlo = BOOT_BOTTOM + (1 - f) * height * lift
    zhi = zlo + height * max(f, 0.02) * (1 - (1 - f) * lift)
    return piecewise(WIDTH, x) * max(f, 0.02), zlo, zhi, 3.2, 6.0


def boot_top(x, y):
    """Height of the boot's upper surface at (x, y), used to lay the laces on it."""
    w, zlo, zhi, n, _ = boot_section(x)
    zc, hh = (zlo + zhi) / 2, (zhi - zlo) / 2
    return zc + hh * max(0.0, 1 - abs(y / w) ** n) ** (1 / n)


def stations(x0, x1, count):
    # cosine spacing: denser at the rounded ends
    return [x0 + (x1 - x0) * (1 - math.cos(math.pi * (i + 0.5) / count)) / 2 for i in range(count)]


SOLE_X0, SOLE_X1 = -0.122, 0.168


def sole_section(x):
    f = end_factor(x)
    _, zlo, _, _, _ = boot_section(x)
    w = piecewise(WIDTH, x) * max(f, 0.15) + 0.004
    return w, zlo - BOOT_BOTTOM, zlo + 0.004, 6.0, 6.0


# Blade: a shallow rocker along the bottom, a toe pick at the front.
BLADE_TOP = -0.065
ROCKER_R = 1.2


def rocker(x):
    return -0.095 + x * x / (2 * ROCKER_R)


def blade_profile():
    pts = [(x / 1000, rocker(x / 1000)) for x in range(-128, 131, 32)]
    cx, cz, r = 0.13, rocker(0.13) + 0.025, 0.025
    for k, deg in enumerate(range(-80, 75, 8)):
        rad = r + (0.007 if -64 <= deg <= 24 and k % 2 == 1 else 0.0)  # toe pick teeth
        a = math.radians(deg)
        pts.append((cx + rad * math.cos(a), cz + rad * math.sin(a)))
    pts += [(0.12, -0.052), (0.10, BLADE_TOP), (-0.12, BLADE_TOP), (-0.137, -0.078)]
    return pts


# --- build -------------------------------------------------------------------


def build():
    # fresh collection, and drop Blender's default cube
    old = bpy.data.collections.get(COLLECTION)
    if old:
        for obj in list(old.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(old)
    cube = bpy.data.objects.get("Cube")
    if cube and cube.type == "MESH" and len(cube.data.vertices) == 8:
        bpy.data.objects.remove(cube, do_unlink=True)
    col = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(col)

    leather = material("SkateLeather", srgb("F3F1EC"), roughness=0.45)
    lining = material("SkateLining", srgb("2A3442"), roughness=0.8)
    collar = material("SkateCollar", srgb("DCE3EA"), roughness=0.7)
    sole = material("SkateSole", srgb("7A4E33"), roughness=0.6)
    steel = material("SkateSteel", srgb("C4CCD4"), metallic=0.0, roughness=0.3)  # Roblox Metal material on import
    lace = material("SkateLace", srgb("8FCBEF"), roughness=0.7)

    boot = new_object("Boot", loft(stations(X_HEEL, X_TOE, 22), boot_section), leather, col)
    new_object("Sole", loft(stations(SOLE_X0, SOLE_X1, 14), sole_section, ring_count=8), sole, col)

    heel = new_object("Heel", box(-0.124, -0.056, 0.036, -0.025, 0.001), sole, col, smooth=False)
    add_bevel(heel, 0.006)

    # the opening at the top of the shaft, with a padded collar round it
    top_z = BOOT_BOTTOM + boot_height(-0.07)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=1, depth=0.004, location=(-0.068, 0, top_z + 0.0005))
    opening = bpy.context.active_object
    opening.name = "Opening"
    opening.scale = (0.052, 0.031, 1)
    opening.data.materials.append(lining)
    bpy.ops.mesh.primitive_torus_add(
        major_segments=20, minor_segments=5, major_radius=1, minor_radius=0.13, location=(-0.068, 0, top_z + 0.002)
    )
    ring = bpy.context.active_object
    ring.name = "Collar"
    ring.scale = (0.058, 0.037, 0.05)
    ring.data.materials.append(collar)
    for obj in (opening, ring):
        for c in obj.users_collection:
            c.objects.unlink(obj)
        col.objects.link(obj)
        for poly in obj.data.polygons:
            poly.use_smooth = True

    # blade, the two stanchions holding it, and the mounting plates
    new_object("Blade", extruded_profile(blade_profile(), 0.008), steel, col, smooth=False)
    toe_stanchion = [(0.035, BLADE_TOP - 0.002), (0.115, BLADE_TOP - 0.002), (0.14, -0.004), (0.02, -0.004)]
    heel_stanchion = [(-0.112, BLADE_TOP - 0.002), (-0.07, BLADE_TOP - 0.002), (-0.06, -0.028), (-0.122, -0.028)]
    for name, pts in (("ToeStanchion", toe_stanchion), ("HeelStanchion", heel_stanchion)):
        obj = new_object(name, extruded_profile(pts, 0.012), steel, col, smooth=False)
        add_bevel(obj, 0.002)
    for name, args in (("SolePlate", (0.01, 0.15, 0.034, -0.006, 0.0)), ("HeelPlate", (-0.124, -0.056, 0.033, -0.03, -0.024))):
        obj = new_object(name, box(*args), steel, col, smooth=False)
        add_bevel(obj, 0.002)

    # laces criss-crossing up the front, between eyelets
    centre = [(x / 1000, boot_top(x / 1000, 0)) for x in range(125, -10, -1)]
    lengths = [0.0]
    for (xa, za), (xb, zb) in zip(centre, centre[1:]):
        lengths.append(lengths[-1] + math.hypot(xb - xa, zb - za))
    rows = []
    for k in range(8):
        target = lengths[-1] * k / 7
        idx = min(range(len(lengths)), key=lambda i: abs(lengths[i] - target))
        x = centre[idx][0]
        y = piecewise(WIDTH, x) * 0.55
        rows.append([Vector((x, s * y, boot_top(x, s * y) + 0.003)) for s in (-1, 1)])

    curve = bpy.data.curves.new("LacesCurve", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.0028
    curve.bevel_resolution = 0  # 4-sided tubes
    curve.resolution_u = 3

    def segment(a, b):
        spline = curve.splines.new("POLY")
        spline.points.add(1)
        spline.points[0].co = (*a, 1)
        spline.points[1].co = (*b, 1)

    segment(rows[0][0], rows[0][1])
    for (l0, r0), (l1, r1) in zip(rows, rows[1:]):
        segment(l0, r1)
        segment(r0, l1)
    # a bow at the top: two loops and two loose ends
    top_mid = (rows[-1][0] + rows[-1][1]) / 2 + Vector((0.004, 0, 0.004))
    for side in (-1, 1):
        loop = curve.splines.new("NURBS")
        loop.points.add(3)
        for i, p in enumerate(
            [top_mid, top_mid + Vector((0.012, side * 0.028, 0.006)), top_mid + Vector((0.028, side * 0.02, -0.004)), top_mid]
        ):
            loop.points[i].co = (*p, 1)
        loop.use_endpoint_u = True
        loop.order_u = 3
        tail = curve.splines.new("NURBS")
        tail.points.add(2)
        for i, p in enumerate(
            [top_mid, top_mid + Vector((0.02, side * 0.012, -0.02)), top_mid + Vector((0.03, side * 0.018, -0.045))]
        ):
            tail.points[i].co = (*p, 1)
        tail.use_endpoint_u = True
        tail.order_u = 3

    laces = bpy.data.objects.new("Laces", curve)
    col.objects.link(laces)
    laces.data.materials.append(lace)

    # bake the laces to plain mesh so the export is geometry only
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    laces.select_set(True)
    bpy.context.view_layer.objects.active = laces
    bpy.ops.object.convert(target="MESH")

    return boot


def triangle_count():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in bpy.data.collections[COLLECTION].objects:
        mesh = obj.evaluated_get(depsgraph).to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        obj.evaluated_get(depsgraph).to_mesh_clear()
    return total


build()
print("built", COLLECTION, len(bpy.data.collections[COLLECTION].objects), "objects,", triangle_count(), "triangles")
