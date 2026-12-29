"""Image de contrôle. Usage : python render_preview.py Models sortie.png monte|eclate"""
import csv, math, sys
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

folder, target, mode = Path(sys.argv[1]).resolve(), str(Path(sys.argv[2]).resolve()), sys.argv[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
shift = {"roue": .55, "vis_roue": .78, "disque": .12, "support": -.10, "plaquette_int": .0, "plaquette_ext": .26, "etrier": -.30}
for r in csv.DictReader(open(folder / "placement.csv", encoding="utf-8")):
    bpy.ops.import_scene.fbx(filepath=str(folder / f"{r['modele']}.fbx"))
    o = bpy.context.selected_objects[0]
    if mode == "monte" and r["modele"] in ("roue", "vis_roue"):
        o.hide_render = True
    y = shift.get(r["piece"], shift.get(r["modele"], 0)) if mode == "eclate" else 0
    m = o.matrix_world.copy()
    o.matrix_world = Matrix.Translation((float(r["x"]), float(r["y"]) + y, float(r["z"]))) @ Matrix.Rotation(math.radians(float(r["rotation_x_deg"])), 4, "X") @ m
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (.75, .8, .88, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = .7
for loc, e in (((1.2, 1.5, 1.5), 60), ((-1.5, 1, .8), 25)):
    l = bpy.data.lights.new("l", "AREA"); l.energy, l.size = e, 1
    lo = bpy.data.objects.new("l", l); lo.location = loc
    lo.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler(); scene.collection.objects.link(lo)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); scene.collection.objects.link(cam); scene.camera = cam
aim = Vector((0, .22, 0)) if mode == "eclate" else Vector((.02, -.03, 0))
cam.location = aim + (Vector((1.75, .95, .75)) if mode == "eclate" else Vector((.42, .62, .28)))
cam.rotation_euler = (aim - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 50
scene.render.engine = "CYCLES"; scene.cycles.samples = 48
scene.render.resolution_x, scene.render.resolution_y = 1400, 900
scene.view_settings.view_transform = "Standard"
scene.render.filepath = target
bpy.ops.render.render(write_still=True)
