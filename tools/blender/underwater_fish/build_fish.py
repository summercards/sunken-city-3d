"""生成家园海底鱼群用的单鱼资产：模型 + 骨架 + 蒙皮 + 三套循环游动动画 + 三档 LOD。

用法：
  Blender -b --python tools/blender/underwater_fish/build_fish.py -- \
      --blend art_source/underwater/fish/sea_fish.blend \
      --fbx godot/assets/models/underwater/fish/sea_fish.fbx \
      --meta godot/assets/models/underwater/fish/sea_fish.json

设计口径（改成任何一项都要同步改 Godot 侧 `fish_swim.gdshaderinc` 的同名常量）：
  · 鱼头朝 Blender +Y、背朝 +Z、体侧 ±X；导出后鱼头朝 Godot -Z（引擎 forward）。
  · 脊椎参数 s ∈ [0,1]，0 = 吻端，1 = 尾鳍末端；spine_length = 1.18 m。
  · 三套动画都由同一条解析曲线生成：
        lateral(s, t) = amp * s^env_power * sin(2π(cycles * t / T - k * s))
        bob(t)        = bob_amp * sin(2π * bob_cycles * t / T)
    骨架按「把这条位移曲线在骨节处做有限差分得到每节偏航角」反解，
    所以 FBX 里的骨骼动画与着色器里的 GPU 摆尾是同一条曲线，不存在两套口径。
  · 运行时鱼群不逐条跑骨骼：MultiMesh 批量 + 着色器按 s 摆尾，
    s 由蒙皮权重推出（见 godot/src/diving/fish_school_*.gd），因此 FBX 的蒙皮仍是唯一来源。
"""

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector


SPINE_LENGTH = 1.0
NOSE_Y = 0.42
BODY_END_S = 0.76  # 躯干末端（尾柄），之后是尾鳍

# 躯干轮廓：t = s / BODY_END_S；半高 hh、半宽 hw、脊线抬升 cz。
# 体型取小型礁鱼（雀鲷/蝴蝶鱼那一档）的侧扁卵形：体高约为体长的 1/3，
# 最大体高靠前（t≈0.30），吻端短而钝，尾柄收得很细，尾鳍才有「摆」的余地。
PROFILE_T = [0.00, 0.04, 0.11, 0.21, 0.30, 0.44, 0.58, 0.73, 0.88, 1.00]
PROFILE_HH = [0.004, 0.056, 0.104, 0.140, 0.154, 0.146, 0.116, 0.074, 0.038, 0.022]
PROFILE_HW = [0.003, 0.024, 0.042, 0.056, 0.062, 0.058, 0.046, 0.031, 0.017, 0.011]
PROFILE_CZ = [0.000, 0.005, 0.010, 0.014, 0.016, 0.013, 0.009, 0.004, 0.001, 0.000]
BELLY_SQUASH = 0.92

# 脊椎骨：名称、起始 s、结束 s。
BONES = [
    ("head", 0.00, 0.10),
    ("spine_01", 0.10, 0.26),
    ("spine_02", 0.26, 0.44),
    ("spine_03", 0.44, 0.62),
    ("tail_01", 0.62, 0.78),
    ("tail_02", 0.78, 0.90),
    ("tail_fin", 0.90, 1.00),
]

# 三套循环游动动画。T = 循环时长（秒），cycles = 每循环摆尾次数。
SWIM_PROFILES = {
    "swim_cruise": {
        "T": 1.0, "cycles": 2.0, "amp": 0.075, "k": 0.85, "env_power": 1.8,
        "bob_amp": 0.012, "bob_cycles": 1.0,
    },
    "swim_dart": {
        "T": 0.5, "cycles": 3.0, "amp": 0.110, "k": 1.10, "env_power": 1.5,
        "bob_amp": 0.0, "bob_cycles": 1.0,
    },
    "swim_idle": {
        "T": 2.4, "cycles": 2.0, "amp": 0.030, "k": 0.60, "env_power": 2.2,
        "bob_amp": 0.020, "bob_cycles": 1.0,
    },
}

# LOD：躯干环数 × 每环分段；fin_detail 控制鳍的细分，2 = 含胸鳍/臀鳍/背鳍。
LODS = {
    "lod0": {"rings": 22, "segments": 14, "fin_detail": 2},
    "lod1": {"rings": 11, "segments": 8, "fin_detail": 1},
    "lod2": {"rings": 6, "segments": 5, "fin_detail": 0},
}

ZONE_BODY, ZONE_FIN, ZONE_EYE = 0.0, 0.5, 1.0


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {}
    for i in range(0, len(argv), 2):
        out[argv[i].lstrip("-")] = argv[i + 1]
    for key in ("blend", "fbx", "meta"):
        if key not in out:
            raise SystemExit(f"缺少 --{key}")
    return out


def sample(table, t):
    """在轮廓表上线性插值；表的两端做钳制。"""
    t = min(max(t, PROFILE_T[0]), PROFILE_T[-1])
    for i in range(len(PROFILE_T) - 1):
        a, b = PROFILE_T[i], PROFILE_T[i + 1]
        if a <= t <= b:
            f = (t - a) / (b - a) if b > a else 0.0
            return table[i] * (1.0 - f) + table[i + 1] * f
    return table[-1]


def body_section(s):
    t = s / BODY_END_S
    return sample(PROFILE_HH, t), sample(PROFILE_HW, t), sample(PROFILE_CZ, t)


def spine_y(s):
    return NOSE_Y - s * SPINE_LENGTH


def back_z(s):
    hh, _, cz = body_section(s)
    return cz + hh


def belly_z(s):
    hh, _, cz = body_section(s)
    return cz - hh * BELLY_SQUASH


class MeshBuilder:
    """收集顶点 / 面 / UV / 顶点色 / 脊椎参数，最后一次性建网格。"""

    def __init__(self):
        self.verts = []
        self.faces = []
        self.uvs = []
        self.zones = []
        self.spine = []
        self.ao = []

    def add(self, position, s, uv, zone, ao):
        self.verts.append(tuple(position))
        self.spine.append(s)
        self.uvs.append(tuple(uv))
        self.zones.append(zone)
        self.ao.append(ao)
        return len(self.verts) - 1

    def tri(self, a, b, c):
        self.faces.append((a, b, c))

    def quad(self, a, b, c, d):
        self.faces.append((a, b, c))
        self.faces.append((a, c, d))


def build_body(mb, rings, segments):
    """纺锤形躯干：吻端单点 → 若干椭圆环 → 尾柄单点。"""
    nose = mb.add((0.0, spine_y(0.0), PROFILE_CZ[0]), 0.0, (0.0, 0.5), ZONE_BODY, 1.0)
    ring_start = []
    for i in range(1, rings):
        s = BODY_END_S * i / rings
        hh, hw, cz = body_section(s)
        ring_start.append(len(mb.verts))
        for j in range(segments):
            angle = 2.0 * math.pi * j / segments
            sin_a, cos_a = math.sin(angle), math.cos(angle)
            # angle = 0 在腹部（z 向下），angle = π 在背部。背部用全高 hh，
            # 腹部压扁到 hh * BELLY_SQUASH —— 与 back_z() / belly_z() 的解析口径一致，
            # 背鳍和臀鳍按解析体表定位才不会悬空。
            radius = hh * BELLY_SQUASH if cos_a > 0.0 else hh
            x = hw * sin_a
            z = cz - radius * cos_a
            # 腹部靠近中线处压暗一点，背部保持全亮，替无阴影的批量渲染补体积。
            ao = 0.72 + 0.28 * (0.5 - 0.5 * cos_a)
            mb.add((x, spine_y(s), z), s, (s, j / segments), ZONE_BODY, ao)
    tail = mb.add((0.0, spine_y(BODY_END_S), PROFILE_CZ[-1]), BODY_END_S, (BODY_END_S, 0.5), ZONE_BODY, 1.0)

    first = ring_start[0]
    for j in range(segments):
        mb.tri(nose, first + (j + 1) % segments, first + j)
    for i in range(len(ring_start) - 1):
        a, b = ring_start[i], ring_start[i + 1]
        for j in range(segments):
            j2 = (j + 1) % segments
            mb.quad(a + j, a + j2, b + j2, b + j)
    last = ring_start[-1]
    for j in range(segments):
        mb.tri(tail, last + j, last + (j + 1) % segments)


def add_fin_strip(mb, points, zone=ZONE_FIN, ao=0.95):
    """points: [(s, z, x)]，按顺序连成一条扇面（胸鳍用：根部一点向外发散）。"""
    ids = [mb.add((x, spine_y(s), z), s, (s, 1.0), zone, ao) for s, z, x in points]
    for i in range(len(ids) - 2):
        mb.tri(ids[0], ids[i + 1], ids[i + 2])
    return ids


def add_fin_ribbon(mb, samples, base_z, direction=1.0, ao_root=0.86, ao_tip=0.98):
    """背鳍 / 臀鳍：底边逐点贴住体表、顶边外扩的双排条带。

    samples: [(s, height)]，height 是离体表的高度（恒为正）。
    direction = +1 向上（背鳍）/ -1 向下（臀鳍）。底边往体表内侧埋 4 mm，
    鳍根与体色在交界处才不会有悬空的硬线。
    """
    root = [mb.add((0.0, spine_y(s), base_z(s) - direction * 0.004), s, (s, 0.0), ZONE_FIN, ao_root)
            for s, _ in samples]
    tip = [mb.add((0.0, spine_y(s), base_z(s) + direction * height), s, (s, 1.0), ZONE_FIN, ao_tip)
           for s, height in samples]
    for i in range(len(samples) - 1):
        mb.quad(root[i], root[i + 1], tip[i + 1], tip[i])


def build_tail_fin(mb, detail):
    """叉形尾鳍，位于 YZ 平面。上下叶之间留深叉，剪影才有辨识度。"""
    s0 = BODY_END_S
    root_top = (s0, 0.022, 0.0)
    root_bot = (s0, -0.022, 0.0)
    notch = (0.865, 0.0, 0.0)
    mid_top = (0.850, 0.078, 0.0)
    mid_bot = (0.850, -0.078, 0.0)
    tip_top = (1.00, 0.190, 0.0)
    tip_bot = (1.00, -0.190, 0.0)
    for a, b, c in ((root_top, root_bot, notch), (root_top, notch, mid_top), (mid_top, notch, tip_top),
                    (root_bot, mid_bot, notch), (mid_bot, tip_bot, notch)):
        ids = [mb.add((x, spine_y(s), z), s, (s, 1.0), ZONE_FIN, 0.9) for s, z, x in (a, b, c)]
        mb.tri(ids[0], ids[1], ids[2])
    if detail >= 1:
        # 鳍条：把外缘再切一段，让近看的尾鳍不是一块纯三角。
        for sign in (1.0, -1.0):
            a = (0.835, 0.044 * sign, 0.0)
            b = (0.950, 0.144 * sign, 0.0)
            c = (0.915, 0.016 * sign, 0.0)
            ids = [mb.add((x, spine_y(s), z), s, (s, 1.0), ZONE_FIN, 0.80) for s, z, x in (a, b, c)]
            mb.tri(ids[0], ids[1], ids[2])


def build_dorsal_fin(mb, detail):
    """背鳍：前缘渐进升起、后缘缓缓收低的帆形，底边逐点贴着脊线。

    前缘如果一步从 4 mm 跳到几十毫米，剪影会像一块翘起的板子；
    所以起落各给两档过渡，读起来才是「长在背上的一叶帆」。
    """
    samples = [(0.16, 0.004), (0.19, 0.022), (0.24, 0.050), (0.31, 0.072), (0.38, 0.080),
               (0.45, 0.074), (0.52, 0.058), (0.59, 0.036), (0.64, 0.016), (0.67, 0.004)]
    if detail == 0:
        samples = [samples[0], samples[4], samples[9]]
    add_fin_ribbon(mb, samples, back_z)


def build_anal_fin(mb, detail):
    if detail == 0:
        return
    samples = [(0.43, 0.004), (0.47, 0.022), (0.52, 0.046), (0.58, 0.048), (0.64, 0.030), (0.69, 0.004)]
    add_fin_ribbon(mb, samples, belly_z, direction=-1.0)


def build_pectoral_fins(mb, detail):
    if detail == 0:
        return
    # 胸鳍从鳃盖后方斜向后下方伸出，是一条能读出「胸鳍」的独立扇面。
    # 侧视时它贴体侧展开成一片斜向的叶形，根部略微埋进体侧。
    s0 = 0.16
    _, hw, cz = body_section(s0)
    for sign in (1.0, -1.0):
        root_x = sign * hw * 0.90
        points = [
            (s0, cz - 0.004, root_x),
            (0.200, cz - 0.020, sign * (hw + 0.040)),
            (0.270, cz - 0.070, sign * (hw + 0.078)),
            (0.290, cz - 0.118, sign * (hw + 0.048)),
            (0.240, cz - 0.074, sign * (hw + 0.018)),
            (0.180, cz - 0.030, root_x),
        ]
        add_fin_strip(mb, points, ao=0.94)


def build_eyes(mb, detail):
    s0 = 0.075
    _, hw, cz = body_section(s0)
    segments = 8 if detail >= 1 else 5
    radius = 0.030 if detail >= 1 else 0.032
    for sign in (1.0, -1.0):
        center = mb.add((sign * hw * 0.94, spine_y(s0), cz + 0.036), s0, (s0, 0.5), ZONE_EYE, 1.0)
        ring = []
        for j in range(segments):
            angle = 2.0 * math.pi * j / segments
            ring.append(mb.add((sign * hw * 0.94, spine_y(s0) + radius * math.cos(angle),
                                cz + 0.036 + radius * math.sin(angle)), s0, (s0, 0.5), ZONE_EYE, 1.0))
        for j in range(segments):
            a, b = ring[j], ring[(j + 1) % segments]
            if sign > 0:
                mb.tri(center, a, b)
            else:
                mb.tri(center, b, a)


def build_mesh(name, rings, segments, fin_detail):
    mb = MeshBuilder()
    build_body(mb, rings, segments)
    build_tail_fin(mb, fin_detail)
    build_dorsal_fin(mb, fin_detail)
    build_anal_fin(mb, fin_detail)
    build_pectoral_fins(mb, fin_detail)
    build_eyes(mb, fin_detail)

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(mb.verts, [], mb.faces)
    mesh.update()

    uv_layer = mesh.uv_layers.new(name="UVMap")
    color = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    for poly in mesh.polygons:
        for loop_index in poly.loop_indices:
            vertex = mesh.loops[loop_index].vertex_index
            uv_layer.data[loop_index].uv = mb.uvs[vertex]
            ao = mb.ao[vertex]
            color.data[loop_index].color = (ao, mb.zones[vertex], 0.0, 1.0)
    for poly in mesh.polygons:
        poly.use_smooth = poly.material_index == 0 and len(poly.vertices) == 3 and False
    # 躯干与鳍统一走平滑法线，鳍面本身很薄，双面材质不需要硬边。
    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["spine_params"] = [mb.spine]
    obj["_spine"] = json.dumps(mb.spine)
    return obj, mb


def bone_centers():
    return [(start + end) * 0.5 for _, start, end in BONES]


def skin_weights(s):
    """把脊椎参数 s 换成七个骨骼的归一化权重：相邻两节线性过渡。"""
    centers = bone_centers()
    weights = [0.0] * len(BONES)
    for i, center in enumerate(centers):
        half = (BONES[i][2] - BONES[i][1]) * 0.5
        span = half * 2.0
        distance = abs(s - center)
        if distance < span:
            weights[i] = max(0.0, 1.0 - distance / span)
    total = sum(weights)
    if total <= 1e-6:
        # 落在骨节之外时夹到最近的一节。
        nearest = min(range(len(centers)), key=lambda i: abs(s - centers[i]))
        weights[nearest] = 1.0
        total = 1.0
    return [w / total for w in weights]


def build_armature():
    arm_data = bpy.data.armatures.new("fish_rig")
    arm = bpy.data.objects.new("fish_rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    previous = None
    for name, start, end in BONES:
        bone = arm_data.edit_bones.new(name)
        bone.head = (0.0, spine_y(start), 0.0)
        bone.tail = (0.0, spine_y(end), 0.0)
        # roll = 0 且骨骼沿 -Y 时，骨骼本地 Z 与世界 Z 对齐，绕 Z 偏航即左右摆尾。
        bone.roll = 0.0
        if previous is not None:
            bone.parent = previous
            bone.use_connect = False
        previous = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def bind(obj, arm, spine_values):
    for index, (name, _, _) in enumerate(BONES):
        obj.vertex_groups.new(name=name)
    for vertex_index, s in enumerate(spine_values):
        weights = skin_weights(s)
        for bone_index, weight in enumerate(weights):
            if weight > 1e-5:
                obj.vertex_groups[BONES[bone_index][0]].add([vertex_index], weight, "REPLACE")
    modifier = obj.modifiers.new(name="Armature", type="ARMATURE")
    modifier.object = arm
    obj.parent = arm


def lateral(s, time, profile):
    """解析摆尾位移：躯干前段几乎不动，越靠尾部摆幅越大。"""
    envelope = s ** profile["env_power"]
    phase = 2.0 * math.pi * (profile["cycles"] * time / profile["T"] - profile["k"] * s)
    return profile["amp"] * envelope * math.sin(phase)


def bob(time, profile):
    return profile["bob_amp"] * math.sin(2.0 * math.pi * profile["bob_cycles"] * time / profile["T"])


def desired_matrices(arm, time, profile):
    """每个骨骼在骨架空间的期望矩阵：让骨链形状贴合 lateral() 位移曲线。"""
    result = {}
    offset_prev = lateral(BONES[0][1], time, profile)
    lift = bob(time, profile)
    for index, (name, start, end) in enumerate(BONES):
        offset_tip = lateral(end, time, profile)
        length = (end - start) * SPINE_LENGTH
        yaw = (offset_tip - offset_prev) / length if length > 1e-6 else 0.0
        yaw = max(-1.2, min(1.2, yaw))
        rest = arm.data.bones[name].matrix_local
        pose = Matrix.Translation((0.0, 0.0, lift)) @ Matrix.Translation(rest.translation) \
            @ Matrix.Rotation(yaw, 4, "Z") @ rest.to_3x3().to_4x4()
        result[name] = pose
        offset_prev = offset_tip
    return result


def local_basis(arm, poses, name):
    """由期望的骨架空间矩阵反解出 pose bone 的本地基，避免依赖依赖图刷新。"""
    bone = arm.data.bones[name]
    rest = bone.matrix_local
    if bone.parent is None:
        return rest.inverted() @ poses[name]
    parent_rest = bone.parent.matrix_local
    return (poses[bone.parent.name] @ parent_rest.inverted() @ rest).inverted() @ poses[name]


def author_action(arm, name, profile, frames_per_second=60):
    arm.animation_data_create()
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    if hasattr(action, "slots"):
        slot = action.slots.new(id_type="OBJECT", name=name)
        arm.animation_data.action_slot = slot
    for bone in arm.pose.bones:
        bone.rotation_mode = "QUATERNION"

    total_frames = max(2, int(round(profile["T"] * frames_per_second)))
    for frame in range(total_frames + 1):
        time = profile["T"] * frame / total_frames
        poses = desired_matrices(arm, time, profile)
        for bone in arm.pose.bones:
            basis = local_basis(arm, poses, bone.name)
            location, rotation, _scale = basis.decompose()
            bone.location = location
            bone.rotation_quaternion = rotation
            bone.keyframe_insert("location", frame=frame)
            bone.keyframe_insert("rotation_quaternion", frame=frame)

    # 末帧与首帧必须逐位一致，循环才不会有跳变。
    first_time, last_time = 0.0, profile["T"]
    first = desired_matrices(arm, first_time, profile)
    last = desired_matrices(arm, last_time, profile)
    for name_ in first:
        if (first[name_].to_translation() - last[name_].to_translation()).length > 1e-5:
            raise SystemExit(f"{name} 首末帧不闭合，循环会跳变")
    return action


def push_to_nla(arm, actions):
    for action in actions:
        track = arm.animation_data.nla_tracks.new()
        track.name = action.name
        strip = track.strips.new(action.name, int(action.frame_range[0]), action)
        if hasattr(strip, "action_slot") and hasattr(action, "slots") and action.slots:
            strip.action_slot = action.slots[0]
    arm.animation_data.action = None


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 60

    arm = build_armature()
    material = bpy.data.materials.new("fish_body")
    material.use_nodes = True
    material.diffuse_color = (0.95, 0.55, 0.20, 1.0)

    meshes = {}
    meta_lods = {}
    for lod_name, lod in LODS.items():
        obj, mb = build_mesh(f"fish_{lod_name}", lod["rings"], lod["segments"], lod["fin_detail"])
        obj.data.materials.append(material)
        bind(obj, arm, mb.spine)
        meshes[lod_name] = obj
        meta_lods[lod_name] = {
            "vertices": len(mb.verts),
            "triangles": sum(len(face) - 2 for face in mb.faces),
            "rings": lod["rings"],
            "segments": lod["segments"],
            "fin_detail": lod["fin_detail"],
        }

    actions = [author_action(arm, name, profile) for name, profile in SWIM_PROFILES.items()]
    push_to_nla(arm, actions)

    blend_path = Path(args["blend"]).resolve()
    blend_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    fbx_path = Path(args["fbx"]).resolve()
    fbx_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for obj in meshes.values():
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    # apply_unit_scale 必须开：否则 FBX 按厘米写，Godot 会在骨架根节点挂 100 倍缩放，
    # MultiMesh 直接取 mesh 时拿到的是缩小 100 倍的局部网格。
    bpy.ops.export_scene.fbx(
        filepath=str(fbx_path),
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        use_mesh_modifiers=False,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="FACE",
        colors_type="LINEAR",
        add_leaf_bones=False,
        bake_anim=True,
        bake_anim_use_all_bones=True,
        bake_anim_use_nla_strips=True,
        bake_anim_use_all_actions=False,
        bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0.0,
    )

    meta = {
        "asset": "SEA-UW-FISH",
        "spine_length": SPINE_LENGTH,
        "nose_y": NOSE_Y,
        "body_end_s": BODY_END_S,
        "bones": [{"name": n, "start": a, "end": b} for n, a, b in BONES],
        "bone_centers": bone_centers(),
        "profiles": SWIM_PROFILES,
        "lods": meta_lods,
        "zones": {"body": ZONE_BODY, "fin": ZONE_FIN, "eye": ZONE_EYE},
        "vertex_color": {"r": "ao", "g": "zone", "b": "reserved", "a": "1"},
        "uv": {"u": "spine_s", "v": "around_body_0_belly_0.5_back"},
        "forward": "blender +Y (godot -Z)",
    }
    meta_path = Path(args["meta"]).resolve()
    meta_path.parent.mkdir(parents=True, exist_ok=True)
    meta_path.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print("FISH_BUILD_OK", json.dumps(meta_lods))
    for name, lod in meta_lods.items():
        print(f"FISH_LOD {name} verts={lod['vertices']} tris={lod['triangles']}")
    print("FISH_ACTIONS", [a.name for a in actions])


main()
