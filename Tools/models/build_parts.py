"""Modèles provisoires de la roue et du frein avant.
Usage : python build_parts.py values.csv Models   (module bpy requis)

Repère : mètres, axe de roue selon Y, +Y vers l'extérieur de la voiture, origine du
moyeu sur la face d'appui de la roue. Les cotes viennent de values.csv ; les formes
et ce qui n'y figure pas sont estimés.
"""
import csv, math, sys
from pathlib import Path
import bpy, bmesh

mm = {r["id"]: float(r["value"]) for r in csv.DictReader(open(sys.argv[1], encoding="utf-8")) if r["unit"] == "mm"}
out = Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)

DISC_MID = -35.0                         # plan médian du disque
DISC_HALF = mm["disque_epaisseur_mm"] / 2
PAD = mm["plaquette_epaisseur_mm"]
FACE_OUT, FACE_IN = DISC_MID + DISC_HALF, DISC_MID - DISC_HALF
R_DISC = mm["disque_diam_mm"] / 2
R_PAD = mm.get("rayon_efficace_mm", 115)
R_BRIDGE = R_DISC + 2                    # tout ce qui enjambe le disque passe au-dessus


def lathe(bm, profile, mat=0, n=64):
    """Profil fermé (rayon, y) tourné autour de Y."""
    rings = [[bm.verts.new((r * math.cos(t), y, r * math.sin(t))) for r, y in profile]
             for t in (2 * math.pi * i / n for i in range(n))]
    k = len(profile)
    for i in range(n):
        a, b = rings[i], rings[(i + 1) % n]
        for j in range(k):
            f = bm.faces.new((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]))
            f.material_index = mat


def sector(bm, r0, r1, a0, a1, y0, y1, mat=0, n=10):
    """Portion d'anneau autour de l'axe de roue ; angles en degrés, 0 selon +X."""
    rows = []
    for i in range(n + 1):
        t = math.radians(a0 + (a1 - a0) * i / n)
        rows.append([bm.verts.new((r * math.cos(t), y, r * math.sin(t))) for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))])
    faces = [rows[0], rows[-1]]
    for a, b in zip(rows, rows[1:]):
        faces += [(a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]) for j in range(4)]
    for f in faces:
        bm.faces.new(f).material_index = mat


def cylinder(bm, x, z, r, y0, y1, mat=0, n=24):
    lo, hi = ([bm.verts.new((x + r * math.cos(2 * math.pi * i / n), y, z + r * math.sin(2 * math.pi * i / n)))
               for i in range(n)] for y in (y0, y1))
    faces = [lo, hi] + [(lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]) for i in range(n)]
    for f in faces:
        bm.faces.new(f).material_index = mat


def polar(r, deg):
    return r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg))


def finish(name, bm, colors, origin=(0, 0, 0), cuts=(), bevel=1.0):
    """Perce, adoucit, passe en mètres, place l'origine et exporte."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for i, (color, metal, rough) in enumerate(colors):
        m = bpy.data.materials.new(f"{name}_{i}")
        m.use_nodes = True
        b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough
        m.diffuse_color = (*color, 1)
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for x, z, r, y0, y1 in cuts:
        cb = bmesh.new()
        cylinder(cb, x, z, r, y0, y1)
        bmesh.ops.recalc_face_normals(cb, faces=cb.faces)
        cm = bpy.data.meshes.new("cut")
        cb.to_mesh(cm)
        cb.free()
        cutter = bpy.data.objects.new("cut", cm)
        bpy.context.scene.collection.objects.link(cutter)
        mod = obj.modifiers.new("cut", "BOOLEAN")
        mod.object, mod.operation, mod.solver = cutter, "DIFFERENCE", "EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width, mod.segments, mod.limit_method, mod.angle_limit = bevel, 1, "ANGLE", math.radians(40)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for v in obj.data.vertices:
        v.co = [(c - o) / 1000 for c, o in zip(v.co, origin)]
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    bpy.ops.export_scene.fbx(filepath=str(out / f"{name}.fbx"), use_selection=True, object_types={"MESH"},
                             apply_scale_options="FBX_SCALE_UNITS", mesh_smooth_type="FACE")
    bpy.data.objects.remove(obj)


STEEL, CAST = ((0.55, 0.55, 0.57), 1.0, 0.35), ((0.16, 0.15, 0.15), 0.7, 0.6)
bpy.ops.wm.read_factory_settings(use_empty=True)

# Roue : pneu et jante tôle 15 pouces, déport 43 mm (estimé), voile bombé pour l'étrier.
R, half, mid, rim = mm["roue_diam_mm"] / 2, mm["roue_largeur_mm"] / 2, -43.0, 15 * 25.4 / 2
bolt_r = mm["roue_entraxe_vis_mm"] / 2
bolts = [polar(bolt_r, 45 + 90 * i) for i in range(4)]
bm = bmesh.new()
side = [(rim - 4, half - 14), (rim + 12, half - 7), (rim + 60, half), (R - 22, half - 6), (R - 6, half - 18), (R, half - 32)]
groove = []
for g in (45, 15):
    groove += [(R, g + 4), (R - 7, g + 3), (R - 7, g - 3), (R, g - 4)]
right = [p for p in side + groove if p[1] > 0]
tyre = right + [(r, -y) for r, y in reversed(right)]
lathe(bm, [(r, y + mid) for r, y in tyre] + [(rim - 4, mid)], 0, 96)
barrel = [(rim + 10, half - 12), (rim + 10, half - 8), (rim - 8, half - 9), (rim - 10, half - 24), (rim - 14, 40), (rim - 14, -40),
          (rim - 10, 24 - half), (rim - 8, 9 - half), (rim + 10, 8 - half), (rim + 10, 12 - half), (rim - 4, 14 - half), (rim - 6, -40),
          (rim - 10, -38), (rim - 10, 38), (rim - 6, 40), (rim - 4, half - 14)]
lathe(bm, [(r, y + mid) for r, y in barrel], 1, 96)
lathe(bm, [(32, 0), (68, 0), (88, 17), (150, 20), (rim - 13, 0), (rim - 13, 5), (152, 25), (86, 22), (66, 5), (32, 5)], 1, 96)
vents = [(*polar(124, 30 * i), 13, -10, 45) for i in range(12)]
finish("roue", bm, [((0.015, 0.015, 0.016), 0, 0.85), ((0.42, 0.43, 0.45), 0.9, 0.4)],
       cuts=vents + [(x, z, 7, -10, 20) for x, z in bolts], bevel=0)

# Vis de roue, origine sous la tête.
bm = bmesh.new()
cylinder(bm, 0, 0, 6, -26, 0)
lathe(bm, [(0.5, -5), (6, -5), (11, 1), (11, 3), (0.5, 3)], 0, 24)
cylinder(bm, 0, 0, 9.8, 2, 16, 0, 6)
finish("vis_roue", bm, [STEEL], bevel=0.5)

# Disque ventilé : bol, deux pistes, ailettes.
bm = bmesh.new()
track = 7.0
lathe(bm, [(32, -7), (32, 0), (72, 0), (72, FACE_OUT - track + 1), (65, FACE_OUT - track + 1), (65, -7)], 1, 96)
lathe(bm, [(65, FACE_OUT - track), (65, FACE_OUT), (R_DISC, FACE_OUT), (R_DISC, FACE_OUT - track)], 0, 96)
lathe(bm, [(78, FACE_IN), (78, FACE_IN + track), (R_DISC, FACE_IN + track), (R_DISC, FACE_IN)], 0, 96)
for i in range(36):
    sector(bm, 80, R_DISC - 2, 10 * i, 10 * i + 3, FACE_IN + track - 0.5, FACE_OUT - track + 0.5, 1, 1)
finish("disque", bm, [STEEL, CAST],
       cuts=[(x, z, 7, -20, 5) for x, z in bolts] + [(*polar(bolt_r, a), 4, -20, 5) for a in (0, 180)], bevel=0)

# Plaquette : garniture (y=0 contre le disque) et support acier.
bm = bmesh.new()
sector(bm, R_PAD - 23, R_PAD + 23, -21, 21, 0, PAD - 5.5, 0)
sector(bm, R_PAD - 25, R_PAD + 24, -23, 23, PAD - 5.5, PAD, 1)
finish("plaquette", bm, [((0.09, 0.08, 0.075), 0.1, 0.9), ((0.05, 0.05, 0.055), 0.6, 0.5)], origin=(R_PAD, 0, 0))

# Étrier flottant : pont, doigts extérieurs, corps et logement du piston.
OUT, IN = FACE_OUT + PAD, FACE_IN - PAD
bm = bmesh.new()
sector(bm, R_BRIDGE, 160, -24, 24, IN - 10, OUT + 13)
for a in (-23.5, 4):  # retraits de 0,5 à 1 mm : deux faces confondues scintillent
    sector(bm, 96, R_BRIDGE + 4, a, a + 19.5, OUT, OUT + 12)
sector(bm, 88, 159, -23.5, 23.5, IN - 12, IN)
cylinder(bm, R_PAD, 0, mm["piston_diam_mm"] / 2 + 8, IN - 45, IN - 10, 0, 40)
cylinder(bm, R_PAD, 0, mm["piston_diam_mm"] / 2, IN - 12, IN, 1, 40)
for s in (-1, 1):
    sector(bm, 108, 134, *sorted((s * 22, s * 36)), IN - 24, IN - 14)
    cylinder(bm, *polar(121, s * 31), 7, IN - 31, IN - 24, 1, 6)
etrier_at = (polar(121, 31)[0], IN - 14, 0)
finish("etrier", bm, [((0.30, 0.30, 0.31), 0.8, 0.5), STEEL], origin=etrier_at)

# Support d'étrier : deux montants qui enjambent le disque, reliés côté moyeu.
bm = bmesh.new()
for s in (-1, 1):
    a = sorted((s * 25.5, s * 36))
    b = [a[0] + 0.5, a[1] - 0.5]
    sector(bm, 78, R_BRIDGE + 7, *b, IN - 14, FACE_IN - 3)
    sector(bm, R_BRIDGE, R_BRIDGE + 8, *a, IN - 15, OUT + 8)
    sector(bm, 95, R_BRIDGE + 7, *b, FACE_OUT + 3, OUT + 7)
    cylinder(bm, *polar(88, s * 31), 9, IN - 22, IN - 14, 1, 6)
sector(bm, 66, 80, -34, 34, IN - 13, IN - 2)
support_at = (polar(88, 31)[0], IN - 14, 0)
finish("support", bm, [CAST, STEEL], origin=support_at)

rows = [("roue", "roue", (0, 0, 0), 0), ("disque", "disque", (0, 0, 0), 0),
        ("support", "support", support_at, 0), ("etrier", "etrier", etrier_at, 0),
        ("plaquette_int", "plaquette", (R_PAD, FACE_IN, 0), 180), ("plaquette_ext", "plaquette", (R_PAD, FACE_OUT, 0), 0)]
rows += [(f"vis_roue_{i + 1}", "vis_roue", (x, 7, z), 0) for i, (x, z) in enumerate(bolts)]
with open(out / "placement.csv", "w", encoding="utf-8", newline="\n") as f:
    f.write("piece,modele,x,y,z,rotation_x_deg\n")
    for piece, model, p, rot in rows:
        f.write(f"{piece},{model},{p[0] / 1000:.5f},{p[1] / 1000:.5f},{p[2] / 1000:.5f},{rot}\n")
