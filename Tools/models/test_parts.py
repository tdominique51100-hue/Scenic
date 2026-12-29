"""Vérifie les modèles générés. Usage : python test_parts.py values.csv Models"""
import csv, sys
from pathlib import Path
import bpy

values = {r["id"]: float(r["value"]) / 1000 for r in csv.DictReader(open(sys.argv[1], encoding="utf-8")) if r["unit"] == "mm"}
folder = Path(sys.argv[2])


def load(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(meshes) == 1 == len(bpy.context.scene.objects), f"{name} : un seul objet attendu"
    o = meshes[0]
    o.data.calc_loop_triangles()
    assert 0 < len(o.data.loop_triangles) < 15000, f"{name} : {len(o.data.loop_triangles)} triangles"
    return [(o.matrix_world @ v.co).copy() for v in o.data.vertices]


def size(pts, axis):
    return max(p[axis] for p in pts) - min(p[axis] for p in pts)


def near(got, want, what):
    assert abs(got - want) < 0.001, f"{what} : {got * 1000:.1f} mm au lieu de {want * 1000:.1f}"


def ring_width(pts, r_min):
    ys = [p.y for p in pts if (p.x ** 2 + p.z ** 2) ** 0.5 > r_min]
    return max(ys) - min(ys)


wheel = load("roue")
near(size(wheel, 0), values["roue_diam_mm"], "diamètre de roue")
near(size(wheel, 2), values["roue_diam_mm"], "diamètre de roue")
near(size(wheel, 1), values["roue_largeur_mm"], "largeur de roue")

disc = load("disque")
near(size(disc, 0), values["disque_diam_mm"], "diamètre du disque")
near(ring_width(disc, values["disque_diam_mm"] / 2 - 0.002), values["disque_epaisseur_mm"], "épaisseur du disque")

pad = load("plaquette")
near(size(pad, 1), values["plaquette_epaisseur_mm"], "épaisseur de plaquette")

# L'étrier doit laisser passer le disque et deux plaquettes neuves : aucun point dans cet espace.
gap = values["disque_epaisseur_mm"] + 2 * values["plaquette_epaisseur_mm"]
place = {r["piece"]: [float(r[k]) for k in ("x", "y", "z")] for r in csv.DictReader(open(folder / "placement.csv", encoding="utf-8"))}
middle = place["plaquette_int"][1] + values["disque_epaisseur_mm"] / 2
r_disc = values["disque_diam_mm"] / 2
for name in ("etrier", "support"):
    pts = [(p.x + place[name][0], p.y + place[name][1], p.z + place[name][2]) for p in load(name)]
    half = gap / 2 if name == "etrier" else values["disque_epaisseur_mm"] / 2
    inside = [p for p in pts if (p[0] ** 2 + p[2] ** 2) ** 0.5 < r_disc and abs(p[1] - middle) < half - 0.0005]
    assert not inside, f"{name} touche le disque ou les plaquettes"
# La roue doit passer par-dessus l'étrier.
caliper = [(p.x + place["etrier"][0], p.y + place["etrier"][1], p.z + place["etrier"][2]) for p in load("etrier")]
top, reach = max((x * x + z * z) ** 0.5 for x, _, z in caliper), max(y for _, y, _ in caliper)
hit = [p for p in wheel if 0.085 < (p[0] ** 2 + p[2] ** 2) ** 0.5 < top + 0.003 and p[1] < reach + 0.002]
assert not hit, "la roue touche l'étrier"
load("vis_roue")
assert len(place) == 6 + 4, "placement.csv incomplet"
print("Modèles : OK")
