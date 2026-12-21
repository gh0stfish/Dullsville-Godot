"""Writes scenes/interiors/staff_room.tscn: the staff-only back room behind the store.

Run from the project folder:  python tools/build_staff_room.py
Re-running overwrites the scene, so make layout changes here (or switch to
editing the scene in Godot and stop using this script).

Room: 10 x 8 m, floor at y = 0, origin at the front-left corner. Like the
store, the two walls nearest the camera (front z=0, left x=0) are cut down
to 1 m so the isometric camera can see in; the back (z=8) and right (x=10)
walls are full height with pipes, panels and things hung on them.
"""
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "scenes" / "interiors" / "staff_room.tscn"

MATERIALS = {
    # name: (albedo rgb, roughness, extra lines)
    "wall_upper": ((0.886, 0.851, 0.757), 0.95, []),
    "wall_dado": ((0.247, 0.384, 0.380), 0.9, []),
    "trim": ((0.161, 0.212, 0.212), 0.8, []),
    "metal": ((0.553, 0.561, 0.580), 0.45, ["metallic = 0.4"]),
    "metal_dark": ((0.251, 0.259, 0.282), 0.5, ["metallic = 0.3"]),
    "copper": ((0.690, 0.455, 0.318), 0.4, ["metallic = 0.5"]),
    "cardboard": ((0.690, 0.541, 0.384), 0.95, []),
    "cardboard_dark": ((0.580, 0.443, 0.306), 0.95, []),
    "tape": ((0.820, 0.745, 0.600), 0.7, []),
    "locker": ((0.365, 0.451, 0.522), 0.6, ["metallic = 0.2"]),
    "locker_dark": ((0.212, 0.263, 0.310), 0.6, []),
    "wood_dark": ((0.400, 0.275, 0.200), 0.8, []),
    "wood_light": ((0.655, 0.506, 0.369), 0.8, []),
    "black": ((0.110, 0.106, 0.122), 0.6, []),
    "plastic_dark": ((0.180, 0.180, 0.200), 0.7, []),
    "white": ((0.925, 0.914, 0.875), 0.8, []),
    "beige_metal": ((0.722, 0.678, 0.580), 0.55, ["metallic = 0.2"]),
    "safe": ((0.184, 0.231, 0.208), 0.5, ["metallic = 0.4"]),
    "cork": ((0.761, 0.584, 0.384), 1.0, []),
    "red": ((0.706, 0.322, 0.322), 0.8, []),
    "yellow": ((0.929, 0.800, 0.341), 0.7, []),
    "coat": ((0.455, 0.329, 0.227), 0.95, []),
    "mat": ((0.180, 0.200, 0.220), 1.0, []),
    "void": ((0.070, 0.070, 0.082), 1.0, ["shading_mode = 0"]),
    "counter_top": ((0.290, 0.302, 0.322), 0.6, []),
    "cabinet": ((0.800, 0.776, 0.706), 0.85, []),
    "fridge": ((0.902, 0.898, 0.875), 0.4, []),
    "lamp_glow": ((1.0, 0.957, 0.839), 0.5, ["emission_enabled = true", "emission = Color(1, 0.94, 0.8, 1)",
                                            "emission_energy_multiplier = 2.5"]),
    "led_red": ((0.9, 0.2, 0.2), 0.5, ["emission_enabled = true", "emission = Color(1, 0.15, 0.15, 1)",
                                      "emission_energy_multiplier = 3.0"]),
    "led_green": ((0.3, 0.9, 0.4), 0.5, ["emission_enabled = true", "emission = Color(0.3, 1, 0.45, 1)",
                                        "emission_energy_multiplier = 3.0"]),
}

lines = []
nodes = []
sub_id = 0


def node(name, kind, parent, props=None, transform=None, extra=""):
    head = f'[node name="{name}" type="{kind}" parent="{parent}"{extra}]'
    body = [head]
    if transform:
        body.append(f"transform = {transform}")
    for k, v in (props or {}).items():
        body.append(f"{k} = {v}")
    nodes.append("\n".join(body) + "\n")


def at(x, y, z):
    return f"Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})"


ROT_Y90 = "0, 0, 1, 0, 1, 0, -1, 0, 0"      # local +x -> world -z
ROT_YM90 = "0, 0, -1, 0, 1, 0, 1, 0, 0"     # local +z -> world -x
ROT_X90 = "1, 0, 0, 0, 0, -1, 0, 1, 0"      # cylinder axis -> z
ROT_Z90 = "0, -1, 0, 1, 0, 0, 0, 0, 1"      # cylinder axis -> x


def rot(basis, x, y, z):
    return f"Transform3D({basis}, {x}, {y}, {z})"


def box(name, parent, size, pos, mat, collide=False, transform=None):
    props = {"size": f"Vector3({size[0]}, {size[1]}, {size[2]})", "material": f'SubResource("{mat}")'}
    if collide:
        props = {"use_collision": "true", **props}
    node(name, "CSGBox3D", parent, props, transform or at(*pos))


def cyl(name, parent, radius, height, pos, mat, transform=None, sides=10):
    node(name, "CSGCylinder3D", parent,
         {"radius": radius, "height": height, "sides": sides, "material": f'SubResource("{mat}")'},
         transform or at(*pos))


ART = {}   # texture name -> (width, height) in pixels, for the decal quads


def art(name, parent, tex, size_px, pos, basis="-1, 0, 0, 0, 1, 0, 0, 0, -1"):
    """A pixel-art texture (assets/environment/store/<tex>.png) on a flat quad,
    at 16 px per metre. The default basis faces -z (into the room from the back wall)."""
    ART[tex] = size_px
    node(name, "MeshInstance3D", parent,
         {"cast_shadow": 0, "mesh": f'SubResource("artquad_{tex}")',
          "surface_material_override/0": f'SubResource("artmat_{tex}")'}, rot(basis, *pos))


def use(name, parent, pos, prompt, lines_key="", reach=1.4, priority=0, cycle=False):
    props = {"script": 'ExtResource("3_use")', "prompt": f'"{prompt}"', "reach": reach}
    if lines_key:
        props["lines_key"] = f'"{lines_key}"'
    if priority:
        props["priority"] = priority
    if cycle:
        props["cycle"] = "true"
    node(name, "Node3D", parent, props, at(*pos))


# ---- root ---------------------------------------------------------------------------
node_root = '[node name="StaffRoom" type="Node3D"]\nscript = ExtResource("1_room")\n'

# ---- shell ----------------------------------------------------------------------------
node("Shell", "Node3D", ".")
box("Floor", "Shell", (10.4, 0.2, 8.4), (5, -0.1, 4), "floor_mat", True)
# Back wall (z = 8): dark lower band, light upper, a trim between.
box("BackDado", "Shell", (10.4, 1.1, 0.2), (5, 0.55, 8.1), "wall_dado", True)
box("BackUpper", "Shell", (10.4, 2.1, 0.2), (5, 2.15, 8.1), "wall_upper", True)
box("BackTrim", "Shell", (10.4, 0.06, 0.24), (5, 1.1, 8.08), "trim")
box("BackSkirting", "Shell", (10.4, 0.1, 0.24), (5, 0.05, 8.08), "trim")
# Right wall (x = 10).
box("RightDado", "Shell", (0.2, 1.1, 8.4), (10.1, 0.55, 4), "wall_dado", True)
box("RightUpper", "Shell", (0.2, 2.1, 8.4), (10.1, 2.15, 4), "wall_upper", True)
box("RightTrim", "Shell", (0.24, 0.06, 8.4), (10.08, 1.1, 4), "trim")
box("RightSkirting", "Shell", (0.24, 0.1, 8.4), (10.08, 0.05, 4), "trim")
# Near walls, cut down to 1 m; the door to the shop is in the front wall (x 2.0-3.4).
box("FrontWallA", "Shell", (2.3, 1.0, 0.2), (0.85, 0.5, -0.1), "wall_dado", True)
box("FrontWallB", "Shell", (6.8, 1.0, 0.2), (6.8, 0.5, -0.1), "wall_dado", True)
box("LeftWall", "Shell", (0.2, 1.0, 8.4), (-0.1, 0.5, 4), "wall_dado", True)
# The doorway to the shop: cut away like the wall, so just the threshold and mat.
box("Threshold", "Shell", (1.48, 0.03, 0.22), (2.7, 0.015, -0.1), "metal")
box("DoorMat", "Shell", (1.3, 0.02, 0.9), (2.7, 0.01, 0.6), "mat")
# An invisible wall in the doorway that only Todd bumps into (layer 3):
# the way back to the shop is the "Back to the shop" prompt, not walking off.
node("DoorGate", "StaticBody3D", "Shell", {"collision_layer": 4, "collision_mask": 0})
node("Shape", "CollisionShape3D", "Shell/DoorGate", {"shape": 'SubResource("gate_shape")'}, at(2.7, 1.25, -0.15))
# Darkness all round, so the room doesn't float in the store's grey.
box("Surround", "Shell", (160, 0.2, 160), (5, -0.32, 4), "void")

# Pipes along the back wall and down the corner.
cyl("PipeHigh", "Shell", 0.06, 10.2, None, "copper", rot(ROT_Z90, 5, 2.95, 7.88))
cyl("PipeLow", "Shell", 0.04, 10.2, None, "metal", rot(ROT_Z90, 5, 2.78, 7.9))
cyl("PipeDown", "Shell", 0.05, 2.9, (9.86, 1.5, 7.86), "copper")
for i, x in enumerate((1.0, 3.5, 6.0, 8.5)):
    box(f"PipeClip{i}", "Shell", (0.06, 0.32, 0.12), (x, 2.87, 7.92), "metal_dark")
cyl("PipeRight", "Shell", 0.045, 8.2, None, "metal", rot(ROT_X90, 9.9, 2.92, 4))

# ---- back wall: stock racks, rota, calendar, clock, lockers ------------------------------
node("Stock", "Node3D", ".")
for r, cx in enumerate((1.2, 3.2)):
    rack = f"Rack{r + 1}"
    node(rack, "Node3D", "Stock", None, at(cx, 0, 7.55))
    for px in (-0.88, 0.88):
        for pz in (-0.27, 0.27):
            box(f"Post{'L' if px < 0 else 'R'}{'F' if pz < 0 else 'B'}", f"Stock/{rack}",
                (0.05, 2.3, 0.05), (px, 1.15, pz), "metal_dark")
    for s, y in enumerate((0.12, 0.8, 1.48, 2.16)):
        box(f"Shelf{s}", f"Stock/{rack}", (1.8, 0.04, 0.6), (0, y, 0), "metal", collide=(s == 0))
        green = r == 1 and s == 3
        colours = ("0.55, 0.69, 0.38, 1, 0.47, 0.61, 0.32, 1" if green else
                   "0.69, 0.54, 0.38, 1, 0.62, 0.47, 0.33, 1, 0.75, 0.6, 0.44, 1")
        node(f"Boxes{s}", "Node3D", f"Stock/{rack}", {
            "script": 'ExtResource("2_bin")', "size": "Vector3(1.7, 0.6, 0.5)",
            "shape": 1, "item_size": "Vector3(0.42, 0.3, 0.46)", "colours": f"PackedColorArray({colours})",
            "mound": "false", "stock_seed": 11 + r * 7 + s,
        }, at(0, y + 0.02, 0))
# A pallet of the lime crisps in front of the racks.
box("Pallet", "Stock", (1.2, 0.12, 1.0), (2.3, 0.06, 6.3), "wood_light", True)
box("LimeStack", "Stock", (1.1, 0.9, 0.9), (2.3, 0.57, 6.3), "cardboard", True)
node("LimeBoxes", "Node3D", "Stock", {
    "script": 'ExtResource("2_bin")', "size": "Vector3(1.12, 0.9, 0.92)", "shape": 1,
    "item_size": "Vector3(0.37, 0.3, 0.46)", "colours": "PackedColorArray(0.55, 0.69, 0.38, 1, 0.5, 0.64, 0.34, 1)",
    "mound": "false", "stock_seed": 40}, at(2.3, 0.12, 6.3))
box("LooseBoxA", "Stock", (0.5, 0.36, 0.45), (0.8, 0.18, 6.6), "cardboard_dark", True)
box("LooseBoxB", "Stock", (0.42, 0.3, 0.4), (0.85, 0.51, 6.62), "cardboard", transform=rot("0.94, 0, 0.342, 0, 1, 0, -0.342, 0, 0.94", 0.85, 0.51, 6.62))
box("LooseTape", "Stock", (0.51, 0.02, 0.08), (0.8, 0.37, 6.6), "tape")

node("BackWallThings", "Node3D", ".")
box("Rota", "BackWallThings", (1.0, 0.7, 0.04), (5.0, 1.65, 7.98), "cork")
art("RotaArt", "BackWallThings", "staff_rota_board", (16, 11), (5.0, 1.65, 7.955))   # the papers are in the art
box("Calendar", "BackWallThings", (0.4, 0.55, 0.02), (6.0, 1.7, 7.985), "white")
box("CalendarTop", "BackWallThings", (0.4, 0.1, 0.025), (6.0, 1.93, 7.98), "red")
art("CalendarArt", "BackWallThings", "calendar", (6, 9), (6.0, 1.7, 7.962))   # covers the top and the circled day
cyl("Clock", "BackWallThings", 0.18, 0.05, None, "white", rot(ROT_X90, 5.5, 2.55, 7.97))
box("ClockHand", "BackWallThings", (0.02, 0.12, 0.01), (5.5, 2.59, 7.94), "black")
for i in range(4):
    x = 6.95 + i * 0.7
    box(f"Locker{i}", "BackWallThings", (0.68, 1.9, 0.5), (x, 0.95, 7.75), "locker", True)
    for v in range(3):
        box(f"Locker{i}Vent{v}", "BackWallThings", (0.36, 0.02, 0.01), (x, 1.62 + v * 0.06, 7.497), "locker_dark")
    box(f"Locker{i}Handle", "BackWallThings", (0.03, 0.14, 0.03), (x + 0.24, 1.0, 7.49), "metal")
    box(f"Locker{i}Label", "BackWallThings", (0.16, 0.06, 0.01), (x, 1.45, 7.497), "white")
box("BoxOnLockers", "BackWallThings", (0.55, 0.32, 0.45), (7.4, 2.06, 7.75), "cardboard")

# ---- right wall: filing cabinet, safe, breaker panel, CCTV desk, fridge ---------------------
node("RightWallThings", "Node3D", ".")
box("FilingCabinet", "RightWallThings", (0.55, 1.3, 0.6), (9.7, 0.65, 0.7), "beige_metal", True)
for d in range(3):
    y = 0.28 + d * 0.4
    box(f"Drawer{d}", "RightWallThings", (0.01, 0.02, 0.56), (9.42, y + 0.18, 0.7), "metal_dark")
    box(f"DrawerHandle{d}", "RightWallThings", (0.03, 0.03, 0.14), (9.41, y, 0.7), "metal")
box("Safe", "RightWallThings", (0.7, 0.8, 0.7), (9.6, 0.4, 1.65), "safe", True)
cyl("SafeDial", "RightWallThings", 0.08, 0.03, None, "metal", rot("0, -1, 0, 1, 0, 0, 0, 0, 1", 9.24, 0.5, 1.65))
box("SafeHandle", "RightWallThings", (0.03, 0.04, 0.18), (9.24, 0.32, 1.65), "metal")
box("BreakerPanel", "RightWallThings", (0.12, 0.7, 0.5), (9.94, 1.85, 1.65), "metal")
box("BreakerLabel", "RightWallThings", (0.01, 0.08, 0.3), (9.875, 2.1, 1.65), "yellow")

box("DeskTop", "RightWallThings", (1.0, 0.06, 3.4), (9.45, 0.76, 4.3), "wood_dark", True)
box("DeskBack", "RightWallThings", (0.06, 0.73, 3.3), (9.92, 0.37, 4.3), "wood_dark")
for name, z in (("DeskSideA", 2.63), ("DeskSideB", 5.97)):
    box(name, "RightWallThings", (1.0, 0.73, 0.06), (9.45, 0.37, z), "wood_dark", True)
box("MonitorBracket", "RightWallThings", (0.08, 1.2, 0.12), (9.94, 1.6, 4.3), "metal_dark")
for i, (y, z) in enumerate(((1.32, 3.92), (1.32, 4.68), (1.86, 3.92), (1.86, 4.68))):
    box(f"Monitor{i}", "RightWallThings", (0.14, 0.5, 0.7), (9.82, y, z), "plastic_dark")
    node(f"Screen{i}", "MeshInstance3D", "RightWallThings",
         {"mesh": 'SubResource("screen_mesh")', "surface_material_override/0": f'SubResource("screen_{i}")'},
         rot(ROT_YM90, 9.745, y, z))
box("Keyboard", "RightWallThings", (0.16, 0.03, 0.46), (9.15, 0.805, 4.3), "plastic_dark")
box("Recorder", "RightWallThings", (0.36, 0.1, 0.42), (9.5, 0.84, 5.45), "black")
box("RecorderRed", "RightWallThings", (0.01, 0.02, 0.02), (9.315, 0.85, 5.33), "led_red")
box("RecorderGreen", "RightWallThings", (0.01, 0.02, 0.02), (9.315, 0.85, 5.38), "led_green")
cyl("Mug", "RightWallThings", 0.05, 0.1, (9.25, 0.84, 3.25), "white", sides=8)
box("Papers", "RightWallThings", (0.28, 0.01, 0.36), (9.3, 0.795, 2.95), "white",
    transform=rot("0.94, 0, 0.342, 0, 1, 0, -0.342, 0, 0.94", 9.3, 0.795, 2.95))
cyl("LampBase", "RightWallThings", 0.08, 0.03, (9.6, 0.805, 5.8), "black")
cyl("LampArm", "RightWallThings", 0.015, 0.45, (9.6, 1.03, 5.8), "black", sides=6)
cyl("LampShade", "RightWallThings", 0.1, 0.12, (9.5, 1.25, 5.8), "plastic_dark")
box("LampBulb", "RightWallThings", (0.12, 0.02, 0.12), (9.5, 1.19, 5.8), "lamp_glow")
# The office chair.
cyl("ChairSeat", "RightWallThings", 0.26, 0.08, (8.55, 0.5, 4.3), "plastic_dark", sides=12)
box("ChairBack", "RightWallThings", (0.07, 0.55, 0.46), (8.27, 0.88, 4.3), "plastic_dark")
cyl("ChairPost", "RightWallThings", 0.03, 0.42, (8.55, 0.25, 4.3), "metal_dark", sides=6)
box("ChairFootA", "RightWallThings", (0.6, 0.04, 0.06), (8.55, 0.04, 4.3), "metal_dark")
box("ChairFootB", "RightWallThings", (0.06, 0.04, 0.6), (8.55, 0.04, 4.3), "metal_dark")
node("ChairBlock", "StaticBody3D", "RightWallThings", None, at(8.5, 0, 4.3))
node("Shape", "CollisionShape3D", "RightWallThings/ChairBlock", {"shape": 'SubResource("chair_shape")'}, at(0, 0.5, 0))

box("Fridge", "RightWallThings", (0.7, 1.6, 0.7), (9.65, 0.8, 7.0), "fridge", True)
box("FridgeHandle", "RightWallThings", (0.03, 0.5, 0.04), (9.29, 1.05, 6.74), "metal")
box("FridgeLine", "RightWallThings", (0.01, 0.02, 0.66), (9.298, 1.2, 7.0), "metal")
for i, (y, z, m) in enumerate(((1.45, 6.9, "red"), (1.38, 7.15, "yellow"), (1.55, 7.05, "white"))):
    box(f"Magnet{i}", "RightWallThings", (0.01, 0.07, 0.07), (9.295, y, z), m)

# ---- middle: break table and chairs ----------------------------------------------------------
node("BreakArea", "Node3D", ".")
cyl("TableTop", "BreakArea", 0.6, 0.05, (4.6, 0.74, 3.6), "wood_light", sides=14)
cyl("TablePost", "BreakArea", 0.05, 0.7, (4.6, 0.37, 3.6), "metal_dark", sides=6)
cyl("TableFoot", "BreakArea", 0.3, 0.03, (4.6, 0.015, 3.6), "metal_dark", sides=12)
node("TableBlock", "StaticBody3D", "BreakArea", None, at(4.6, 0, 3.6))
node("Shape", "CollisionShape3D", "BreakArea/TableBlock", {"shape": 'SubResource("table_shape")'}, at(0, 0.4, 0))
for i, (x, z, face) in enumerate(((3.75, 3.6, ROT_Y90), (5.3, 3.05, None))):
    chair = f"Chair{i}"
    node(chair, "Node3D", "BreakArea", None, rot(face, x, 0, z) if face else at(x, 0, z))
    box("Seat", f"BreakArea/{chair}", (0.42, 0.05, 0.42), (0, 0.45, 0), "wood_dark")
    box("Back", f"BreakArea/{chair}", (0.42, 0.45, 0.05), (0, 0.72, 0.19), "wood_dark")
    for lx in (-0.18, 0.18):
        for lz in (-0.18, 0.18):
            box(f"Leg{'L' if lx < 0 else 'R'}{'F' if lz < 0 else 'B'}", f"BreakArea/{chair}",
                (0.04, 0.45, 0.04), (lx, 0.225, lz), "metal_dark")
cyl("TableMug", "BreakArea", 0.05, 0.1, (4.4, 0.81, 3.45), "red", sides=8)
box("Newspaper", "BreakArea", (0.32, 0.015, 0.42), (4.75, 0.77, 3.7), "white",
    transform=rot("0.866, 0, -0.5, 0, 1, 0, 0.5, 0, 0.866", 4.75, 0.77, 3.7))
box("Paperback", "BreakArea", (0.12, 0.03, 0.18), (4.85, 0.78, 3.35), "red")
# Hanging light over the table, its cables running up out of view.
box("LightFitting", "BreakArea", (1.2, 0.08, 0.25), (4.6, 2.6, 3.6), "metal")
box("LightTube", "BreakArea", (1.1, 0.03, 0.15), (4.6, 2.55, 3.6), "lamp_glow")
for x in (4.1, 5.1):
    cyl(f"Cable{x}", "BreakArea", 0.008, 1.0, (x, 3.14, 3.6), "black", sides=4)

# ---- left (cut-away) wall: kitchenette; corner: cleaning things; coat rack by the door ----------
node("Kitchenette", "Node3D", ".")
box("Cabinets", "Kitchenette", (0.6, 0.86, 2.8), (0.35, 0.43, 3.6), "cabinet", True)
box("Worktop", "Kitchenette", (0.66, 0.05, 2.86), (0.36, 0.885, 3.6), "counter_top")
for i, z in enumerate((2.55, 3.25, 3.95, 4.65)):
    box(f"CabinetLine{i}", "Kitchenette", (0.01, 0.7, 0.01), (0.655, 0.43, z), "metal_dark")
box("Sink", "Kitchenette", (0.4, 0.02, 0.5), (0.36, 0.915, 2.6), "metal")
cyl("Tap", "Kitchenette", 0.015, 0.18, (0.15, 1.0, 2.6), "metal", sides=6)
cyl("Kettle", "Kitchenette", 0.08, 0.2, (0.36, 1.01, 3.25), "metal", sides=10)
box("Microwave", "Kitchenette", (0.4, 0.27, 0.45), (0.33, 1.045, 4.45), "white")
box("MicrowaveWindow", "Kitchenette", (0.01, 0.16, 0.26), (0.535, 1.05, 4.4), "black")
for i, z in enumerate((3.55, 3.68)):
    cyl(f"Mug{i}", "Kitchenette", 0.045, 0.09, (0.4, 0.955, z), "white" if i else "yellow", sides=8)
cyl("Bucket", "Kitchenette", 0.22, 0.36, (0.7, 0.18, 0.75), "yellow", sides=10)
cyl("MopHandle", "Kitchenette", 0.02, 1.5, None, "wood_light",
    rot("1, 0, 0, 0, 0.966, -0.259, 0, 0.259, 0.966", 0.72, 0.85, 0.9), sides=6)
cyl("RackPole", "Kitchenette", 0.03, 1.8, (3.95, 0.9, 0.45), "wood_dark", sides=6)
cyl("RackFoot", "Kitchenette", 0.22, 0.03, (3.95, 0.015, 0.45), "wood_dark", sides=8)
box("TrenchCoat", "Kitchenette", (0.42, 0.85, 0.16), (3.95, 1.18, 0.55), "coat")
box("CoatCollar", "Kitchenette", (0.3, 0.08, 0.18), (3.95, 1.62, 0.55), "coat")

# ---- lights -----------------------------------------------------------------------------------
node("Lights", "Node3D", ".")
node("Ceiling", "OmniLight3D", "Lights", {"light_color": "Color(1, 0.95, 0.82, 1)", "light_energy": 1.6,
                                           "shadow_enabled": "true", "omni_range": 8.0}, at(4.6, 2.4, 3.6))
node("Fill", "OmniLight3D", "Lights", {"light_color": "Color(0.85, 0.88, 1, 1)", "light_energy": 0.5,
                                        "omni_range": 9.0}, at(2.0, 2.6, 6.0))
node("MonitorGlow", "OmniLight3D", "Lights", {"light_color": "Color(0.55, 0.82, 0.78, 1)", "light_energy": 0.9,
                                               "omni_range": 3.2}, at(9.2, 1.6, 4.3))
node("DeskLamp", "OmniLight3D", "Lights", {"light_color": "Color(1, 0.82, 0.55, 1)", "light_energy": 0.8,
                                            "omni_range": 2.4}, at(9.45, 1.05, 5.8))

# ---- story points and things to look at ------------------------------------------------------
node("FromStore", "Marker3D", ".", None, at(2.7, 0, 1.2))
node("Use", "Node3D", ".")
use("Monitors", "Use", (9.0, 0, 4.3), "Check the monitors", reach=1.6, priority=10)
use("BackToShop", "Use", (2.7, 0, 0.5), "Back to the shop", reach=1.1, priority=5)
use("Stock", "Use", (2.2, 0, 6.9), "Look", "examine_stock", 1.3)
use("LimeCrisps", "Use", (2.3, 0, 5.6), "Look", "examine_lime_crisps", 1.2)
use("Rota", "Use", (5.0, 0, 7.4), "Look", "examine_rota", 1.3)
use("Calendar", "Use", (6.0, 0, 7.4), "Look", "examine_calendar", 1.1)
use("Lockers", "Use", (7.8, 0, 7.1), "Look", "examine_lockers", 1.3)
use("FilingCabinet", "Use", (9.1, 0, 0.7), "Look", "examine_filing_cabinet", 1.2)
use("Safe", "Use", (8.9, 0, 1.4), "Look", "examine_safe", 1.0)
use("BreakerPanel", "Use", (8.9, 0, 2.15), "Look", "examine_breaker_panel", 0.8)
use("Recorder", "Use", (8.95, 0, 5.6), "Look", "examine_recorder", 0.9)
use("BreakTable", "Use", (4.6, 0, 4.45), "Look", "examine_break_table", 1.0, cycle=True)
use("Microwave", "Use", (1.1, 0, 4.5), "Look", "examine_microwave", 0.9)
use("Sink", "Use", (1.1, 0, 2.6), "Look", "examine_sink", 0.9)
use("Pipes", "Use", (0.6, 0, 7.3), "Look", "examine_pipes", 1.0)
use("Fridge", "Use", (8.9, 0, 7.0), "Look", "examine_staff_fridge", 1.2)
use("Kettle", "Use", (1.05, 0, 3.3), "Kettle", "examine_kettle", 0.9, cycle=True)
use("Coat", "Use", (3.95, 0, 1.15), "Look", "examine_coat", 1.0)
use("Mop", "Use", (1.2, 0, 1.2), "Look", "examine_mop", 1.0)

# ---- write -------------------------------------------------------------------------------------
subs = []
for name, (rgb, rough, extra) in MATERIALS.items():
    s = [f'[sub_resource type="StandardMaterial3D" id="{name}"]',
         f"albedo_color = Color({rgb[0]}, {rgb[1]}, {rgb[2]}, 1)", f"roughness = {rough}"] + extra
    subs.append("\n".join(s) + "\n")
subs.append('[sub_resource type="ShaderMaterial" id="floor_mat"]\nshader = ExtResource("4_floor")\n'
            "shader_parameter/colour_a = Color(0.47, 0.5, 0.47, 1)\n"
            "shader_parameter/colour_b = Color(0.41, 0.44, 0.42, 1)\n"
            "shader_parameter/grout_colour = Color(0.3, 0.32, 0.31, 1)\n"
            "shader_parameter/tile_size = 0.5\nshader_parameter/grout_width = 0.06\n")
for i, feed in enumerate((0.0, 1.3, 2.7, 4.1)):
    subs.append(f'[sub_resource type="ShaderMaterial" id="screen_{i}"]\nshader = ExtResource("5_screen")\n'
                f"shader_parameter/feed = {feed}\n"
                'shader_parameter/picture = ExtResource("6_monitor")\nshader_parameter/use_picture = true\n')
subs.append('[sub_resource type="QuadMesh" id="screen_mesh"]\nsize = Vector2(0.6875, 0.5)\n')   # monitor_screen.png, 11x8
for tex, (w, h) in ART.items():
    subs.append(f'[sub_resource type="StandardMaterial3D" id="artmat_{tex}"]\ntransparency = 2\nalpha_scissor_threshold = 0.5\n'
                f'albedo_texture = ExtResource("art_{tex}")\nroughness = 0.8\ntexture_filter = 0\n')
    subs.append(f'[sub_resource type="QuadMesh" id="artquad_{tex}"]\nsize = Vector2({w / 16}, {h / 16})\n')
subs.append('[sub_resource type="BoxShape3D" id="gate_shape"]\nsize = Vector3(1.7, 2.5, 0.5)\n')
subs.append('[sub_resource type="BoxShape3D" id="chair_shape"]\nsize = Vector3(0.6, 1.0, 0.6)\n')
subs.append('[sub_resource type="CylinderShape3D" id="table_shape"]\nradius = 0.6\nheight = 0.8\n')

header = ['[gd_scene format=3]', '',
          '[ext_resource type="Script" path="res://scripts/interiors/staff_room.gd" id="1_room"]',
          '[ext_resource type="Script" path="res://scripts/props/bin_fill.gd" id="2_bin"]',
          '[ext_resource type="Script" path="res://scripts/systems/interactable.gd" id="3_use"]',
          '[ext_resource type="Shader" path="res://assets/materials/floor_tiles.gdshader" id="4_floor"]',
          '[ext_resource type="Shader" path="res://assets/materials/cctv_screen.gdshader" id="5_screen"]',
          '[ext_resource type="Texture2D" path="res://assets/environment/store/monitor_screen.png" id="6_monitor"]']
header += [f'[ext_resource type="Texture2D" path="res://assets/environment/store/{tex}.png" id="art_{tex}"]' for tex in ART]
header += ['']
OUT.write_text("\n".join(header) + "\n" + "\n".join(subs) + "\n" + node_root + "\n" + "\n".join(nodes),
               encoding="utf-8", newline="\n")
print(f"wrote {OUT} ({len(nodes)} nodes)")
