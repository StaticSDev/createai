import bpy, math, os, sys
from mathutils import Vector

OUT = "/home/statics/Desktop/CreateAI/assets/models"
os.makedirs(OUT, exist_ok=True)

# ---------- материалы ----------
def mat(name, color, metallic=0.0, rough=0.6, emission=None, estr=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission is not None:
        try:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = estr
        except Exception:
            pass
    return m

M_FRAME   = mat("frame_dark",  (0.10, 0.11, 0.13), 0.7, 0.45)
M_PANEL   = mat("panel_gray",  (0.20, 0.22, 0.26), 0.6, 0.5)
M_PANEL2  = mat("panel_light", (0.30, 0.33, 0.38), 0.5, 0.55)
M_BLACK   = mat("matte_black", (0.03, 0.03, 0.035), 0.2, 0.85)
M_VENT    = mat("vent_dark",   (0.05, 0.055, 0.065), 0.4, 0.7)
M_STEEL   = mat("steel",       (0.45, 0.47, 0.5), 0.9, 0.35)
M_RUBBER  = mat("rubber",      (0.04, 0.04, 0.045), 0.0, 0.95)
M_CARD    = mat("cardboard",   (0.45, 0.34, 0.2), 0.0, 0.9)
M_YELLOW  = mat("safety_yellow", (0.85, 0.55, 0.08), 0.1, 0.6)
M_RED     = mat("tool_red",    (0.55, 0.12, 0.09), 0.3, 0.5)
M_GLASS   = mat("glass_dark",  (0.02, 0.04, 0.06), 0.1, 0.15)
M_AMBER_E = mat("amber_emit",  (0.2, 0.12, 0.02), 0.0, 0.5, emission=(1.0, 0.65, 0.2), estr=2.0)
M_TEAL_E  = mat("teal_emit",   (0.02, 0.15, 0.12), 0.0, 0.5, emission=(0.15, 0.9, 0.8), estr=2.0)
M_GREEN_E = mat("green_emit",  (0.08, 0.2, 0.02), 0.0, 0.5, emission=(0.5, 1.0, 0.2), estr=2.0)
M_WHITE_E = mat("white_emit",  (0.5, 0.5, 0.48), 0.0, 0.6, emission=(1.0, 0.95, 0.85), estr=1.2)
M_SCREEN  = mat("screen_teal", (0.02, 0.1, 0.11), 0.0, 0.35, emission=(0.1, 0.75, 0.7), estr=1.4)

# ---------- примитивы ----------
def _finish(obj, name, material, parent, bevel=0.0):
    obj.name = name
    if material:
        obj.data.materials.append(material)
    if bevel > 0.0:
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    if parent:
        obj.parent = parent
    return obj

def box(name, loc, size, material, parent=None, rot=(0, 0, 0), bevel=0.008):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object
    o.dimensions = size
    return _finish(o, name, material, parent, bevel)

def cyl(name, loc, radius, depth, material, parent=None, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish(o, name, material, parent, 0.0)

def torus(name, loc, major, minor, material, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=28, minor_segments=10, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish(o, name, material, parent, 0.0)

def sph(name, loc, radius, material, parent=None, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    return _finish(o, name, material, parent, 0.0)

def root_empty(name):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    e.empty_display_type = 'PLAIN_AXES'
    e.empty_display_size = 0.2
    return e

def vent_rows(parent, cx, cy, cz, width, rows, row_h, gap, depth, material, along_x=True):
    for i in range(rows):
        z = cz - (rows - 1) * (row_h + gap) / 2.0 + i * (row_h + gap)
        if along_x:
            box("vent", (cx, cy, z), (width, depth, row_h), material, parent, bevel=0.002)
        else:
            box("vent", (cx, cy, z), (depth, width, row_h), material, parent, bevel=0.002)

def screws(parent, positions, material=M_STEEL, r=0.018):
    for i, pos in enumerate(positions):
        cyl("screw%d" % i, pos, r, 0.015, material, parent, rot=(math.pi/2, 0, 0), verts=12)

def export_model(root, filename):
    bpy.ops.object.select_all(action='DESELECT')
    objs = [root] + list(root.children_recursive)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root
    # мировой bbox
    mins = Vector((1e9, 1e9, 1e9)); maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type == 'MESH':
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                mins = Vector(map(min, mins, w)); maxs = Vector(map(max, maxs, w))
    dims = maxs - mins
    path = os.path.join(OUT, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True, export_yup=True)
    print("EXPORTED %s dims=%.2f x %.2f x %.2f parts=%d" % (filename, dims.x, dims.y, dims.z, len(objs)))
    for o in objs:
        o.select_set(False)
    for o in list(objs):
        bpy.data.objects.remove(o, do_unlink=True)

def clean_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)

# ширина X, глубина Y (фронт = -Y), высота Z. Экспорт в glTF Y-up: фронт-Blender(-Y) -> +Z Godot.
# ============ 1) СТОЙКА ============
def build_rack():
    r = root_empty("RackCabinet")
    # плаinth и верх
    box("plinth", (0, 0, 0.13), (1.72, 1.08, 0.26), M_FRAME, r, bevel=0.015)
    box("top", (0, 0, 4.16), (1.72, 1.08, 0.1), M_PANEL, r, bevel=0.015)
    # боковины
    for sx in (-0.83, 0.83):
        box("side", (sx, 0, 2.18), (0.07, 1.06, 4.05), M_PANEL, r, bevel=0.008)
        # вентиляции на боковинах: прорези
        for i in range(7):
            box("side_vent", (sx * 1.012, 0.1, 0.85 + i * 0.48), (0.02, 0.6, 0.16), M_VENT, r, bevel=0.002)
    # задняя стенка с горизонтальными прорезями
    box("back", (0, 0.5, 2.18), (1.6, 0.06, 4.0), M_FRAME, r, bevel=0.005)
    for i in range(9):
        box("back_slat", (0, 0.545, 0.8 + i * 0.38), (1.35, 0.02, 0.13), M_VENT, r, bevel=0.002)
    # передние направляющие с отверстиями под болты (4U рейки)
    for sx in (-0.74, 0.74):
        box("rail", (sx, -0.5, 2.18), (0.09, 0.05, 3.95), M_STEEL, r, bevel=0.004)
        for i in range(14):
            cyl("rail_hole", (sx, -0.53, 0.55 + i * 0.26), 0.016, 0.02, M_BLACK, r, rot=(math.pi/2, 0, 0), verts=10)
    # верхний хедер со светящейся полосой и шильдиком
    box("header", (0, -0.5, 3.98), (1.6, 0.06, 0.3), M_PANEL2, r, bevel=0.01)
    box("header_strip", (0, -0.54, 3.9), (1.5, 0.02, 0.05), M_AMBER_E, r, bevel=0.002)
    box("header_plate", (0.45, -0.54, 4.06), (0.5, 0.02, 0.1), M_BLACK, r, bevel=0.002)
    # кабельный канал справа внутри
    box("cable_channel", (0.68, -0.18, 2.18), (0.12, 0.3, 3.9), M_VENT, r, bevel=0.005)
    # вентиляторы на крыше
    for fx in (-0.5, 0.0, 0.5):
        cyl("top_fan", (fx, 0, 4.23), 0.17, 0.05, M_BLACK, r, verts=20)
        cyl("top_fan_hub", (fx, 0, 4.26), 0.06, 0.04, M_PANEL2, r, verts=12)
    # ножки
    for sx in (-0.72, 0.72):
        for sy in (-0.42, 0.42):
            cyl("foot", (sx, sy, 0.03), 0.055, 0.07, M_BLACK, r, verts=12)
    screws(r, [(-0.74, -0.54, 0.45), (0.74, -0.54, 0.45), (-0.74, -0.54, 3.85), (0.74, -0.54, 3.85)])
    return r

# ============ 2) ЮНИТ СЕРВЕРА ============
def build_unit():
    r = root_empty("ServerUnit")
    # шасси 1U
    box("chassis", (0, 0.03, 0), (1.5, 0.62, 0.5), M_PANEL, r, bevel=0.012)
    box("top_cover", (0, 0.03, 0.255), (1.44, 0.56, 0.03), M_PANEL2, r, bevel=0.008)
    for i in range(5):
        box("top_vent", (-0.5 + i * 0.25, 0.12, 0.275), (0.14, 0.3, 0.012), M_VENT, r, bevel=0.002)
    # лицевая панель — узел Face (мир перекрашивает её материал)
    box("Face", (0, -0.3, 0), (1.5, 0.06, 0.5), M_STEEL, r, bevel=0.01)
    # корзины дисков слева
    for i in range(4):
        x = -0.58 + i * 0.24
        box("bay", (x, -0.345, 0.02), (0.19, 0.02, 0.34), M_BLACK, r, bevel=0.004)
        box("bay_led", (x, -0.358, 0.13), (0.12, 0.006, 0.02), M_GREEN_E, r, bevel=0.001)
    # ручки по бокам
    for sx in (-0.68, 0.68):
        box("handle", (sx, -0.4, 0), (0.05, 0.14, 0.4), M_FRAME, r, bevel=0.008)
    # сетка вентиляции справа на лице
    vent_rows(r, 0.42, -0.335, 0.0, 0.34, 4, 0.045, 0.035, 0.012, M_VENT)
    # LED-индикаторы (имена LED1..3 ждёт мир)
    for i, nm in enumerate(["LED1", "LED2", "LED3"]):
        box(nm, (0.56 + i * 0.09, -0.345, -0.16), (0.05, 0.015, 0.07), M_GREEN_E if i < 2 else M_BLACK, r, bevel=0.002)
    # порты USB/serial
    box("usb", (0.35, -0.34, -0.16), (0.14, 0.015, 0.06), M_BLACK, r)
    cyl("serial", (0.52, -0.34, 0.18), 0.028, 0.03, M_STEEL, r, rot=(math.pi/2, 0, 0), verts=12)
    return r

# ============ 3) ТЕРМИНАЛ ============
def build_terminal():
    r = root_empty("Terminal")
    box("base", (0, 0, 0.07), (0.95, 0.72, 0.14), M_FRAME, r, bevel=0.02)
    box("column", (0, 0.06, 0.92), (0.6, 0.48, 1.65), M_PANEL, r, bevel=0.02)
    for i in range(6):
        box("col_vent", (0.31, 0.06, 0.45 + i * 0.2), (0.02, 0.3, 0.08), M_VENT, r, bevel=0.002)
    # полка клавиатуры
    box("shelf", (0, -0.38, 1.02), (0.92, 0.38, 0.06), M_PANEL2, r, rot=(math.radians(-8), 0, 0), bevel=0.01)
    # голова с наклоном назад
    tilt = math.radians(-14)
    box("head", (0, -0.1, 1.78), (1.18, 0.16, 0.88), M_FRAME, r, rot=(tilt, 0, 0), bevel=0.02)
    # экран спереди головы (узел Screen ждёт мир)
    box("Screen", (0, -0.2, 1.8), (1.02, 0.03, 0.72), M_SCREEN, r, rot=(tilt, 0, 0), bevel=0.004)
    box("head_strip", (0, -0.21, 1.42), (1.0, 0.02, 0.04), M_AMBER_E, r, rot=(tilt, 0, 0), bevel=0.002)
    # картридер справа и LED
    box("reader", (0.36, -0.2, 1.2), (0.16, 0.1, 0.3), M_BLACK, r, bevel=0.01)
    box("reader_led", (0.36, -0.26, 1.3), (0.08, 0.01, 0.03), M_GREEN_E, r)
    # акцентные полосы по бокам колонны
    for sx in (-0.31, 0.31):
        box("accent", (sx, -0.19, 0.92), (0.03, 0.02, 1.3), M_TEAL_E, r, bevel=0.002)
    return r

# ============ 4) НОУТБУК ============
def build_laptop():
    r = root_empty("Laptop")
    # основание 1.35 x 0.95
    box("base", (0, 0, 0.03), (1.35, 0.95, 0.06), M_PANEL, r, bevel=0.015)
    box("deck", (0, 0.03, 0.065), (1.27, 0.85, 0.012), M_BLACK, r, bevel=0.004)
    # клавиши: ряды тонких планок с насечками
    for row in range(5):
        y = 0.3 - row * 0.13
        for col in range(11):
            x = -0.53 + col * 0.106
            box("key", (x, y, 0.075), (0.088, 0.1, 0.012), M_VENT, r, bevel=0.003)
    box("trackpad", (0, -0.3, 0.072), (0.42, 0.24, 0.008), M_PANEL2, r, bevel=0.004)
    # шарнир
    cyl("hinge", (0, 0.47, 0.07), 0.035, 1.3, M_STEEL, r, rot=(0, math.pi/2, 0), verts=16)
    # крышка: задняя панель + узел LaptopScreen спереди, наклон назад
    pivot = bpy.data.objects.new("ScreenPivot", None)
    bpy.context.collection.objects.link(pivot)
    pivot.location = (0, 0.47, 0.07)
    pivot.rotation_euler = (math.radians(18), 0, 0)  # верх назад (+Y)
    pivot.parent = r
    lid_back = box("LidBack", (0, 0.48, 0.53), (1.38, 0.035, 0.94), M_FRAME, r, bevel=0.012)
    lid_back.parent = pivot
    lid_back.location = (0, 0.02, 0.47)
    lid_back.rotation_euler = (0, 0, 0)
    scr = box("LaptopScreen", (0, 0.44, 0.53), (1.3, 0.03, 0.88), M_GLASS, r, bevel=0.006)
    scr.parent = pivot
    scr.location = (0, -0.005, 0.47)
    scr.rotation_euler = (0, 0, 0)
    # лого-точка на крышке сзади
    dot = cyl("logo_dot", (0, 0.5, 0.53), 0.05, 0.012, M_AMBER_E, r, rot=(math.pi/2, 0, 0), verts=16)
    dot.parent = pivot
    dot.location = (0, 0.045, 0.47)
    dot.rotation_euler = (math.pi/2, 0, 0)
    return r

# ============ 5) ГЕНЕРАТОР ============
def build_generator():
    r = root_empty("Generator")
    # салазки
    for sy in (-0.38, 0.38):
        box("skid", (0, sy, 0.07), (2.1, 0.14, 0.14), M_FRAME, r, bevel=0.01)
    box("body", (0, 0, 0.72), (1.95, 0.95, 1.1), M_YELLOW, r, bevel=0.03)
    box("body_top", (0, 0, 1.3), (1.7, 0.8, 0.08), M_FRAME, r, bevel=0.015)
    # дверцы с прорезями спереди (-Y)
    for dx in (-0.48, 0.48):
        box("door", (dx, -0.49, 0.75), (0.85, 0.03, 0.85), M_PANEL, r, bevel=0.01)
        for i in range(5):
            box("door_vent", (dx, -0.51, 0.5 + i * 0.13), (0.65, 0.015, 0.05), M_VENT, r, bevel=0.002)
        box("door_handle", (dx + 0.32, -0.53, 0.78), (0.16, 0.03, 0.04), M_STEEL, r)
    # выхлопная труба сверху с弯 колпаком
    cyl("exhaust", (0.65, 0.2, 1.5), 0.06, 0.4, M_VENT, r, verts=16)
    cyl("exhaust_cap", (0.72, 0.2, 1.72), 0.09, 0.04, M_BLACK, r, rot=(0, math.radians(25), 0), verts=16)
    # панель управления: экран, кнопки, аварийная кнопка
    box("panel", (0.78, -0.52, 1.02), (0.34, 0.04, 0.4), M_BLACK, r, bevel=0.008)
    box("panel_screen", (0.78, -0.545, 1.12), (0.24, 0.01, 0.14), M_TEAL_E, r)
    cyl("btn_green", (0.7, -0.55, 0.94), 0.028, 0.03, M_GREEN_E, r, rot=(math.pi/2, 0, 0), verts=12)
    cyl("btn_red", (0.86, -0.55, 0.94), 0.035, 0.035, M_RED, r, rot=(math.pi/2, 0, 0), verts=12)
    # топливная горловина и петли подъёма
    cyl("fuel_cap", (-0.6, 0.1, 1.36), 0.09, 0.06, M_BLACK, r, verts=16)
    for px in (-0.8, 0.8):
        torus("lift_eye", (px, 0, 1.38), 0.07, 0.022, M_FRAME, r, rot=(0, math.pi/2, 0))
    # предупредительная полоса внизу спереди
    box("warn_stripe", (0, -0.49, 0.24), (1.9, 0.02, 0.09), M_BLACK, r)
    box("warn_stripe2", (0, -0.5, 0.24), (1.9, 0.012, 0.045), M_AMBER_E, r)
    return r

# ============ 6) КОНДИЦИОНЕР ============
def build_ac():
    r = root_empty("AcUnit")
    box("body", (0, 0, 0), (1.55, 0.55, 1.12), M_PANEL, r, bevel=0.025)
    box("top_cap", (0, 0, 0.58), (1.5, 0.5, 0.06), M_FRAME, r, bevel=0.01)
    # два вентилятора спереди (-Y): кольцо, ступица, спицы
    for fx in (-0.39, 0.39):
        torus("fan_ring", (fx, -0.29, 0.08), 0.27, 0.025, M_FRAME, r)
        cyl("fan_hub", (fx, -0.29, 0.08), 0.09, 0.05, M_PANEL2, r, rot=(math.pi/2, 0, 0), verts=16)
        for k in range(3):
            box("fan_spoke", (fx, -0.295, 0.08), (0.5, 0.015, 0.035), M_VENT, r, rot=(0, 0, k * math.pi/3), bevel=0.002)
        cyl("fan_blade_disc", (fx, -0.27, 0.08), 0.24, 0.015, M_BLACK, r, rot=(math.pi/2, 0, 0), verts=24)
    # LED полоса сверху и решётка снизу
    box("led_strip", (0, -0.29, 0.47), (1.3, 0.015, 0.045), M_TEAL_E, r)
    for i in range(4):
        box("low_vent", (0, -0.28, -0.32 - i * 0.07), (1.25, 0.015, 0.035), M_VENT, r)
    # трубы сбоку (справа +X)
    cyl("pipe1", (0.82, 0.05, -0.1), 0.045, 0.9, M_STEEL, r, verts=14)
    cyl("pipe2", (0.82, -0.12, -0.1), 0.032, 0.9, M_STEEL, r, verts=14)
    box("side_box", (0.8, 0, 0.42), (0.08, 0.4, 0.16), M_FRAME, r, bevel=0.008)
    return r

# ============ 7) ДРОН (фронт +Y Blender -> -Z Godot, смотрит по look_at) ============
def build_drone():
    r = root_empty("Drone")
    box("body", (0, 0, 0), (0.56, 0.62, 0.2), M_PANEL, r, bevel=0.045)
    box("body_top", (0, -0.02, 0.12), (0.4, 0.4, 0.06), M_PANEL2, r, bevel=0.02)
    sph("gps_dome", (0, -0.05, 0.17), 0.11, M_BLACK, r, scale=(1, 1, 0.55))
    box("nose_stripe", (0, 0.3, 0.02), (0.3, 0.03, 0.06), M_AMBER_E, r)
    # камера-подвес спереди внизу (+Y)
    sph("gimbal", (0, 0.26, -0.12), 0.11, M_BLACK, r)
    cyl("camera_lens", (0, 0.35, -0.13), 0.045, 0.05, M_GLASS, r, rot=(math.pi/2, 0, 0), verts=16)
    cyl("camera_eye", (0, 0.38, -0.13), 0.022, 0.015, M_TEAL_E, r, rot=(math.pi/2, 0, 0), verts=12)
    # руки, моторы, винты
    for sx in (-1, 1):
        for sy in (-1, 1):
            ax = sx * 0.42; ay = sy * 0.42
            ang = math.atan2(ay, ax)
            arm = box("arm", (ax * 0.62, ay * 0.62, 0.02), (0.62, 0.09, 0.06), M_FRAME, r, rot=(0, 0, -ang), bevel=0.015)
            cyl("motor", (ax, ay, 0.05), 0.055, 0.09, M_BLACK, r, verts=14)
            cyl("prop_disc", (ax, ay, 0.12), 0.24, 0.012, M_VENT, r, verts=28)
            box("prop_tip", (ax + 0.2, ay, 0.125), (0.09, 0.045, 0.01), M_YELLOW, r, rot=(0, 0, ang))
            # нога
            box("leg", (ax * 0.8, ay * 0.8, -0.16), (0.05, 0.05, 0.22), M_FRAME, r, rot=(math.radians(sy * 10), math.radians(-sx * 10), 0))
    # хвостовая антенна
    cyl("antenna", (0.12, -0.34, 0.08), 0.012, 0.3, M_BLACK, r, rot=(math.radians(50), 0, 0), verts=8)
    sph("antenna_tip", (0.12, -0.45, 0.18), 0.025, M_RED, r)
    return r

clean_scene()
export_model(build_rack(), "rack_cabinet.glb")
export_model(build_unit(), "server_unit.glb")
export_model(build_terminal(), "terminal.glb")
export_model(build_laptop(), "laptop.glb")
export_model(build_generator(), "generator.glb")
export_model(build_ac(), "ac_unit.glb")
export_model(build_drone(), "drone.glb")
print("ALL_MODELS_DONE")
