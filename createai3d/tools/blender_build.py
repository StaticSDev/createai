"""CreateAI 3D — построение игровых ассетов в Blender и экспорт в GLB для Godot.

Запуск:  blender --background --python tools/blender_build.py
Фронт моделей смотрит в -Y (стандарт Blender), экспортёр glTF сам конвертирует
Z-up -> Y-up, в Godot фронт становится -Z; в коде игры инстансы разворачиваются на PI.

Ассеты:
  rack_cabinet.glb  — серверная стойка 1.7 x 1.05 x 4.4 м, origin на полу
  server_unit.glb   — 1U-юнит 1.5 x 0.55 x 0.52 м, origin в центре; узлы Face, LED1..3
  terminal.glb      — киоск-терминал, origin на полу; узел Screen
  generator.glb     — дизель-генератор, origin на полу
  ac_unit.glb       — настенный кондиционер с вентилятором
  drone.glb         — патрульный дрон
"""
import bpy
import math
import os
from mathutils import Vector

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- материалы
def mat(name, color, metallic=0.0, roughness=0.6, emission=None, estr=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = estr
    return m

M_COAT   = mat("PowderCoat",  (0.145, 0.165, 0.19), 0.55, 0.45)   # корпус стойки
M_EDGE   = mat("FrameEdge",   (0.32, 0.36, 0.4),    0.75, 0.35)   # рёбра/ручки
M_VENT   = mat("VentDark",    (0.03, 0.035, 0.04),  0.3,  0.8)    # вентиляционные щели
M_FACE   = mat("FaceMetal",   (0.23, 0.26, 0.3),    0.85, 0.32)   # лицо юнита (Godot перекрашивает по температуре)
M_CHASSIS= mat("Chassis",     (0.1, 0.11, 0.12),    0.6,  0.55)
M_AMBER  = mat("AccentAmber", (0.55, 0.35, 0.08),   0.2,  0.5, (0.91, 0.64, 0.24), 1.6)
M_BLACK  = mat("RubberBlack", (0.02, 0.02, 0.02),   0.0,  0.9)
M_SCREEN = mat("ScreenGlow",  (0.02, 0.05, 0.06),   0.1,  0.35, (0.2, 0.75, 0.7), 1.4)
M_LED_G  = mat("LEDGreen",    (0.05, 0.1, 0.03),    0.0,  0.4, (0.62, 0.85, 0.35), 3.0)
M_LED_T  = mat("LEDTeal",     (0.02, 0.08, 0.07),   0.0,  0.4, (0.44, 0.9, 0.8), 3.0)
M_LED_O  = mat("LEDOff",      (0.08, 0.09, 0.1),    0.0,  0.5)
M_RED    = mat("GenRed",      (0.42, 0.1, 0.07),    0.4,  0.5)
M_YELLOW = mat("SafetyYellow",(0.65, 0.5, 0.1),     0.3,  0.55)

# ---------------------------------------------------------------- примитивы
def _finish(obj, material, bevel=0.0):
    if material:
        obj.data.materials.append(material)
    if bevel > 0.0:
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj

def box(name, loc, dims, material, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, material, bevel)

def cyl(name, loc, radius, depth, material, rot=(0, 0, 0), verts=24, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth,
                                        location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    return _finish(o, material, bevel)

def torus(name, loc, major, minor, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                     major_segments=28, minor_segments=10,
                                     location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    return _finish(o, material)

def sphere(name, loc, radius, material, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=20, ring_count=12)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, material)

def join_and_name(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    return joined

def export_glb(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    tris = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("EXPORTED %s objects=%d tris=%d -> %s" % (filename, len(objs), tris, path))
    bpy.ops.object.select_all(action="DESELECT")
    return path

def clear_asset(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        if o.name in bpy.data.objects:
            o.select_set(True)
    bpy.ops.object.delete()

FRONT = -1  # фронт смотрит в -Y

# ================================================================ СТОЙКА
def build_rack():
    parts = []
    # корпус: две боковины, задняя стенка, верх, цоколь — полый шкаф, а не монолит
    parts.append(box("sideL", (-0.82, 0, 2.2), (0.06, 1.0, 4.4), M_COAT, 0.008))
    parts.append(box("sideR", (0.82, 0, 2.2), (0.06, 1.0, 4.4), M_COAT, 0.008))
    parts.append(box("back", (0, 0.5, 2.2), (1.7, 0.05, 4.4), M_VENT, 0.005))
    parts.append(box("top", (0, 0, 4.36), (1.7, 1.05, 0.08), M_COAT, 0.01))
    parts.append(box("plinth", (0, 0, 0.07), (1.66, 1.0, 0.14), M_BLACK, 0.01))
    # передняя рама: вертикальные стойки + горизонтальные планки между юнитами
    parts.append(box("railL", (-0.8, -0.53, 2.2), (0.1, 0.06, 4.4), M_EDGE, 0.008))
    parts.append(box("railR", (0.8, -0.53, 2.2), (0.1, 0.06, 4.4), M_EDGE, 0.008))
    for i in range(7):
        y = 0.31 + i * 0.62
        parts.append(box("railH%d" % i, (0, -0.53, y), (1.7, 0.06, 0.07), M_EDGE, 0.005))
    # боковые вентиляционные щели (ряды тонких вставок)
    for side in (-1, 1):
        for r in range(10):
            z = 0.7 + r * 0.36
            parts.append(box("vent", (side * 0.858, 0.05, z), (0.015, 0.62, 0.16), M_VENT))
    # верхняя панель с вентиляторами: тёмный круг + кольцо
    parts.append(cyl("fanTop", (0, 0.1, 4.41), 0.34, 0.03, M_VENT, verts=28))
    parts.append(torus("fanRing", (0, 0.1, 4.43), 0.3, 0.025, M_EDGE))
    # акцентная полоса и табличка сверху спереди
    parts.append(box("accent", (0, -0.545, 4.18), (1.7, 0.03, 0.07), M_AMBER))
    parts.append(box("plate", (0, -0.545, 4.02), (0.7, 0.02, 0.16), M_EDGE, 0.004))
    # колёсики
    for sx in (-0.65, 0.65):
        for sy in (-0.38, 0.38):
            parts.append(cyl("caster", (sx, sy, 0.06), 0.07, 0.05, M_BLACK,
                             rot=(0, math.radians(90), 0), verts=16))
    cab = join_and_name(parts, "RackCabinet")
    export_glb([cab], "rack_cabinet.glb")
    clear_asset([cab])

# ================================================================ ЮНИТ 1U
def build_unit():
    chassis = []
    chassis.append(box("chassis", (0, 0.06, 0), (1.46, 0.5, 0.48), M_CHASSIS, 0.01))
    # верхние вентиляционные прорези корпуса
    for i in range(6):
        chassis.append(box("topvent", (-0.5 + i * 0.2, 0.08, 0.245), (0.1, 0.34, 0.012), M_VENT))
    chassis_obj = join_and_name(chassis, "Chassis")
    # лицо: отдельная пластина — Godot красит её материал по температуре/типу
    face_parts = [box("faceplate", (0, -0.22, 0), (1.5, 0.06, 0.52), M_FACE, 0.008)]
    # вентиляционная решётка лица: горизонтальные щели слева
    for i in range(4):
        face_parts.append(box("fvent", (-0.42, -0.255, -0.15 + i * 0.1), (0.52, 0.015, 0.045), M_VENT))
    face_obj = join_and_name(face_parts, "Face")
    extras = []
    # ручки-скобы по бокам лица
    for sx in (-0.68, 0.68):
        extras.append(box("handleV", (sx, -0.27, 0), (0.05, 0.05, 0.34), M_EDGE, 0.01))
        extras.append(box("handleT", (sx, -0.245, 0.17), (0.05, 0.1, 0.05), M_EDGE, 0.01))
        extras.append(box("handleB", (sx, -0.245, -0.17), (0.05, 0.1, 0.05), M_EDGE, 0.01))
    # винты по углам
    for sx in (-0.68, 0.68):
        for sz in (-0.2, 0.2):
            extras.append(cyl("screw", (sx, -0.26, sz), 0.025, 0.02, M_EDGE,
                              rot=(math.radians(90), 0, 0), verts=12))
    # блок питания справа с собственной щелью
    extras.append(box("psu", (0.52, -0.26, -0.12), (0.34, 0.03, 0.18), M_VENT, 0.005))
    extras_obj = join_and_name(extras, "Details")
    # LED-индикаторы: отдельные объекты, Godot находит по именам LED1..3
    led1 = box("LED1", (0.18, -0.265, 0.14), (0.09, 0.02, 0.06), M_LED_G, 0.004)
    led2 = box("LED2", (0.32, -0.265, 0.14), (0.09, 0.02, 0.06), M_LED_T, 0.004)
    led3 = box("LED3", (0.46, -0.265, 0.14), (0.09, 0.02, 0.06), M_LED_O, 0.004)
    # фирменная полоса
    led4 = box("AccentStrip", (-0.42, -0.26, 0.2), (0.52, 0.015, 0.045), M_AMBER)
    export_glb([chassis_obj, face_obj, extras_obj, led1, led2, led3, led4], "server_unit.glb")
    clear_asset([chassis_obj, face_obj, extras_obj, led1, led2, led3, led4])

# ================================================================ ТЕРМИНАЛ
def build_terminal():
    parts = []
    parts.append(box("base", (0, 0, 0.25), (1.15, 0.75, 0.5), M_COAT, 0.02))
    parts.append(box("neck", (0, 0.12, 0.85), (0.8, 0.4, 0.75), M_COAT, 0.015))
    parts.append(box("foot", (0, 0, 0.04), (1.35, 0.95, 0.08), M_BLACK, 0.015))
    body = join_and_name(parts, "TerminalBody")
    # наклонный экран: рамка + светящаяся поверхность отдельным объектом Screen
    frame_parts = [box("frame", (0, 0, 0), (1.55, 0.08, 1.2), M_EDGE, 0.02)]
    frame = join_and_name(frame_parts, "ScreenFrame")
    frame.location = (0, -0.05, 1.5)
    frame.rotation_euler = (math.radians(-18), 0, 0)
    screen = box("Screen", (0, 0, 0), (1.42, 0.03, 1.06), M_SCREEN, 0.008)
    screen.parent = frame
    screen.location = (0, -0.045, 0)
    screen.rotation_euler = (0, 0, 0)
    export_glb([body, frame], "terminal.glb")
    clear_asset([body, frame])

# ================================================================ ГЕНЕРАТОР
def build_generator():
    parts = []
    parts.append(box("body", (0, 0, 0.85), (2.6, 1.15, 1.35), M_RED, 0.04))
    parts.append(box("roof", (0, 0, 1.56), (2.4, 1.0, 0.08), M_BLACK, 0.02))
    parts.append(box("stripe", (0, -0.585, 1.25), (2.6, 0.02, 0.16), M_YELLOW))
    # боковые жалюзи
    for sx in (-1, 1):
        for i in range(5):
            parts.append(box("louver", (sx * 1.305, 0, 0.65 + i * 0.16), (0.02, 0.8, 0.08), M_VENT))
    # панель управления спереди с маленьким экраном
    parts.append(box("panel", (-0.85, -0.59, 0.95), (0.6, 0.03, 0.5), M_COAT, 0.01))
    parts.append(box("genscreen", (-0.85, -0.61, 1.05), (0.4, 0.015, 0.22), M_SCREEN))
    parts.append(cyl("genled", (-0.65, -0.61, 0.78), 0.03, 0.02, M_LED_G, rot=(math.radians(90), 0, 0), verts=12))
    # выхлоп и заливная горловина
    parts.append(cyl("exhaust", (0.95, 0.25, 1.78), 0.07, 0.4, M_VENT, verts=16))
    parts.append(cyl("exhaustTip", (0.95, 0.25, 1.98), 0.09, 0.07, M_BLACK, verts=16))
    parts.append(cyl("cap", (0.5, -0.3, 1.64), 0.09, 0.08, M_YELLOW, verts=16))
    # колёса
    for sx in (-0.95, 0.95):
        for sy in (-0.45, 0.45):
            parts.append(cyl("wheel", (sx, sy, 0.22), 0.22, 0.14, M_BLACK,
                             rot=(0, math.radians(90), 0), verts=20))
            parts.append(cyl("hub", (sx, sy * 1.18, 0.22), 0.09, 0.16, M_EDGE,
                             rot=(0, math.radians(90), 0), verts=16))
    gen = join_and_name(parts, "Generator")
    export_glb([gen], "generator.glb")
    clear_asset([gen])

# ================================================================ КОНДИЦИОНЕР
def build_ac():
    parts = []
    parts.append(box("acbody", (0, 0, 0), (2.2, 0.65, 1.1), M_COAT, 0.03))
    body = join_and_name(parts, "ACBody")
    # вентилятор на лице (-Y): тёмный круг, лопасти, кольцо решётки, ступица
    fan = []
    fan.append(cyl("fanhole", (0, -0.33, 0), 0.42, 0.02, M_BLACK, rot=(math.radians(90), 0, 0), verts=32))
    for i in range(6):
        ang = i * math.radians(60)
        fan.append(box("blade", (math.cos(ang) * 0.22, -0.35, math.sin(ang) * 0.22),
                       (0.3, 0.015, 0.13), M_EDGE, 0.005, rot=(0, 0, ang + 0.5)))
    fan.append(cyl("hub", (0, -0.36, 0), 0.1, 0.05, M_EDGE, rot=(math.radians(90), 0, 0), verts=16))
    fan.append(torus("grille", (0, -0.38, 0), 0.42, 0.02, M_VENT, rot=(0, 0, 0)))
    for rr in (0.14, 0.24, 0.34):
        fan.append(torus("grilleR", (0, -0.36, 0), rr, 0.008, M_EDGE))
    fan_obj = join_and_name(fan, "ACFan")
    # жалюзи справа + LED + акцент
    extra = []
    for i in range(4):
        extra.append(box("acvent", (0.82, -0.335, -0.3 + i * 0.2), (0.5, 0.015, 0.1), M_VENT))
    extra.append(box("acled", (-0.9, -0.335, 0.35), (0.2, 0.015, 0.05), M_LED_T))
    extra.append(box("acstripe", (0, -0.335, -0.48), (2.2, 0.015, 0.06), M_AMBER))
    extra_obj = join_and_name(extra, "ACDetails")
    export_glb([body, fan_obj, extra_obj], "ac_unit.glb")
    clear_asset([body, fan_obj, extra_obj])

# ================================================================ ДРОН
def build_drone():
    parts = []
    parts.append(sphere("dronebody", (0, 0, 0), 0.26, M_COAT, scale=(1.25, 1.5, 0.55)))
    parts.append(box("dronebottom", (0, 0, -0.1), (0.3, 0.42, 0.1), M_BLACK, 0.02))
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(box("arm", (sx * 0.32, sy * 0.3, 0.05), (0.34, 0.09, 0.06), M_EDGE, 0.01,
                             rot=(0, 0, math.radians(sx * sy * -38))))
            parts.append(torus("rotorring", (sx * 0.42, sy * 0.38, 0.1), 0.17, 0.022, M_VENT))
            parts.append(cyl("propdisc", (sx * 0.42, sy * 0.38, 0.11), 0.15, 0.008, M_BLACK, verts=20))
            parts.append(cyl("motor", (sx * 0.42, sy * 0.38, 0.06), 0.045, 0.08, M_EDGE, verts=12))
    body = join_and_name(parts, "DroneBody")
    eye = sphere("DroneEye", (0, -0.34, -0.02), 0.07, M_LED_T, scale=(1.4, 0.6, 0.8))
    export_glb([body, eye], "drone.glb")
    clear_asset([body, eye])


# ================================================================ НОУТБУК
def build_laptop():
    parts = []
    parts.append(box("laptop_base", (0, 0, 0.035), (1.5, 1.02, 0.07), M_EDGE, 0.015))
    parts.append(box("keyboard", (0, 0.08, 0.075), (1.34, 0.72, 0.015), M_VENT, 0.005))
    parts.append(box("touchpad", (0, -0.32, 0.075), (0.5, 0.22, 0.015), M_COAT, 0.005))
    for sx in (-0.6, 0.6):
        parts.append(cyl("hinge", (sx, 0.5, 0.07), 0.035, 0.28, M_BLACK, rot=(0, 0, math.radians(90)), verts=14))
    body = join_and_name(parts, "LaptopBody")
    frame = box("LaptopFrame", (0, 0, 0), (1.5, 0.06, 1.04), M_COAT, 0.015)
    frame.location = (0, 0.53, 0.58)
    frame.rotation_euler = (math.radians(12), 0, 0)
    screen = box("LaptopScreen", (0, 0, 0), (1.38, 0.02, 0.92), M_SCREEN, 0.006)
    screen.parent = frame
    screen.location = (0, -0.045, 0)
    webcam = sphere("webcam", (0, 0, 0), 0.018, M_LED_T)
    webcam.parent = frame
    webcam.location = (0, -0.04, 0.44)
    export_glb([body, frame], "laptop.glb")
    clear_asset([body, frame])

# ================================================================
build_rack()
build_unit()
build_terminal()
build_generator()
build_ac()
build_drone()
build_laptop()
print("ALL_ASSETS_DONE out=", OUT_DIR)
