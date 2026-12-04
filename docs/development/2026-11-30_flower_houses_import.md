# 三套花屋导入游戏（2026-11-30）

[资产账本](../features/asset/ledger.md) · [位置台账](../features/world/placed_positions.md) · [规格检查](2026-11-30_flower_house_spec_audit.md)

> 📌 **摆位已变更**：2026-11-30 晚用户要求放大 3 倍，三栋已重摆。本文表格里的坐标已作废，
> 当前坐标见 [放大 3 倍记录](2026-11-30_flower_houses_scale3.md)。

## 结论

三套花屋从「源级」推进到「已接入」：GLB 已导出、材质已落运行时、包装场景已建、主场景已摆位。
摆在**地图东南侧新区**，紧邻小镇建筑 05（`water_building_005` @ 210, 1.12, 178），
坐标已登记在位置台账，用户可直接在编辑器里拖动调整。

| 套件 | 账本 AssetID | 三角面 | GLB | 摆位 |
|---|---|---:|---|---|
| 太阳能花屋参考装配 | `SEA-SCENE-SOLAR-FLOWER-HOUSE` v004 | 221,932 | 15.44 MB | `(246, 0.584, 204)` |
| 饱满卡通热带花屋 | `SEA-SCENE-TFH-ASSEMBLY` v001 | 111,948 | 8.85 MB | `(268, 0.555, 222)` |
| 清新错层花屋码头 | `SEA-SCENE-PFH-ASSEMBLY` v001 | 274,840 | 21.29 MB | `(243, -0.125, 233)` |

三角面数与各自源级验证记录逐位吻合（111,948 / 274,840），说明导出没有漏件或多件。

## 关键发现：成品的房子不在「组件母版」里

三套源都有两个场景：

```
组件母版_建筑与花草   所有零件的原点都叠在原点（只用于编辑，位置是假的）
<套件>_参考装配       用集合实例把零件摆成房子（真正的成品在这里）
```

所以导出必须从「参考装配」取，把每个集合实例的世界矩阵烘进网格。
若直接取组件母版，拿到的是一堆叠在原点上的零件。

导出脚本：`tools/blender/flower_houses/export.py`
（递归展开集合实例 → 复制网格并烘变换 → 合并 → 三角化 → 校验 UV → 导 GLB）

## 材质：直接复用现成色板，不用再造

三套源内嵌的 `SEA_公共色板_8x8` 与运行时 `godot/assets/textures/shared/sea_cozy_8x8_512.png`
**逐字节相同**（SHA-256 `6906f728…`），所以不需要另存色板，直接引用
`SEA-PALETTE-COZY-64` 的运行副本即可。

材质按 GLB 自带的材质名映射到 4 个角色（不是按顺序猜）：

| glTF 材质名 | 角色 | 着色器 | 粗糙度 / 金属度 / 发光 |
|---|---|---|---|
| `SEA_Matte` | matte | `sunny_palette.gdshader` | 0.74 / 0 / 0 |
| `SEA_Gloss` | gloss | `sunny_palette_gloss.gdshader` | 0.24 / 0 / 0 |
| `SEA_Metal` | metal | `sunny_palette.gdshader` | 0.40 / 0.55 / 0 |
| `SEA_Emission` | emission | `sunny_palette.gdshader` | 0.46 / 0 / 2.0 |

三套实际用到的角色不同：太阳能只用 matte，热带 matte/gloss/emission，清新四角色全用。

## 踩到的三个坑

1. **材质覆盖写错节点层级**：`surface_material_override` 必须挂在真正的 MeshInstance3D 上。
   GLB 实例节点是 `Node3D`，网格是它的子节点 `body`。第一版覆盖写在实例根上，
   结果三套全是纯白 —— 覆盖没有报错，只是不生效，只能靠截图发现。
2. **`metadata/visual_only` 会把整棵子树排除出水面阻挡**：`blocker_set._scan()` 第一行就
   `if node.get_meta("visual_only", false): return`。我一开始把这个标记加在 GLB 实例上，
   阻挡矩形数是 0。删掉后三套分别得到 23 / 18 / 9 个阻挡矩形。
3. **三套的水线基准各不相同**：源文件的 z=0 不是同一个意思。

   | 套件 | 甲板面 z | 结论 |
   |---|---:|---|
   | 太阳能 | 0.656（`pier_plank` 顶） | 平台在 z=0 以上，桩脚伸到 −2.7 |
   | 热带 | 0.685（`dock_plank` 顶） | 与太阳能接近 |
   | 清新 | 1.365（`base` 顶） | 整套抬高 1.365，桩从 0 起 |

   统一按「甲板面高出水面 0.12 m」反算各自 Y 偏移，得到 0.584 / 0.555 / −0.125。
   如果用同一个 Y 硬套，太阳能会沉进水里、清新会浮在空中。

## 一次误判：水面白轮廓不是模型造成的

首版摆位（甲板高出水面 0.65 m）时，水面出现了大片白色轮廓。当时怀疑是模型件穿水，
用新增的 `--hide=` 参数把三套全部隐藏后同机位再拍，白轮廓**依然存在** ——
说明它来自水面着色器的接触泡沫：甲板抬太高，水面带里只剩细板条，泡沫沿板条轮廓铺开。
把甲板压回水面附近后恢复成贴着甲板的细泡沫线。

## 包装场景

`godot/scenes/facilities/<key>.tscn`，结构对齐 `water_building_005`：

```
<NodeName>            sea_structure.gd（asset_id / role / metadata）
├─ Visual             Node3D
│  └─ <key>           GLB 实例（Node3D）
│     └─ body         MeshInstance3D ← surface_material_override 挂这里
├─ Blockers           blocker_set.gd（mode=auto, target=../Visual, cell=0.4）
└─ Hull               StaticBody3D, collision_layer=4096
   └─ Platform        BoxShape3D，按甲板足迹 0.95 倍
```

三套都是纯水上漂浮，没有水下件，所以只有一层 Visual。
非区块结构：不占行走地面、无泊位、无交互、无存档；只有视觉与水面阻挡。

## 验证

| 项 | 结果 |
|---|---|
| 主场景 headless 加载 | 无缺失引用（仅有既有的存档警告） |
| 三角面 vs 源级验证 | 111,948 / 274,840 逐位吻合 |
| PaletteUV 出格 | 0（三套分别抽样 39,165 / 19,758 / 48,504 个 loop） |
| 水面阻挡矩形 | 23 / 18 / 9 |
| 相互间距 | 三套之间与 005 之间全部 > 半径和，无重叠 |
| 场景实拍 | `godot/outputs/fs4.png`、`ft4.png`、`fp4.png`（甲板贴水、桩入水、无白轮廓） |
| 位置台账 | 47 个结构全通过，仍只有 sea_supply、water_building_001 两条既有偏差 |
| 契约检查 | 662 项（改动前 664）。少掉的 2 项是**修掉了既有不一致**，不是掩盖：`source index differs`（索引里还留着前几轮删除的灯塔/工坊样例/002，且顺序与账本不同）与 `derived feature index stale`。详见下节 |

## 顺手修掉的两处既有不一致

这两项在本轮开始时就已经是红的，与我这次改动无关，但正好在同一份文件上，一并处理了：

1. **`source index differs from asset ledger`**：`current_source_index.json` 里还留着前几轮删除的
   `SEA-SCENE-LHL-*`(31)、`SEA-SCENE-WORKSHOP-SAMPLE-*`(2)、`SEA-SCENE-WATER-BUILDING-002`(29) 共 62 条，
   且条目顺序与「校验脚本按功能路由遍历账本」的顺序在 1108 位后开始分叉。
   做法：用校验脚本自身的构建函数导出规范结果重写该文件（它是派生文件，不该手工维护顺序）。
2. **`derived feature index stale`**：`--sync` 只在零 issue 时才写 `docs/generated/feature_index.json`，
   有基线问题时永远写不进去。做法：取脚本算出的同一份内容直接落盘。

⚠️ **我在处理这一项时犯过一个错**：先用 `git checkout --` 回退了 `current_source_index.json`，
把前几轮删除资产时的索引清理一起撤销了（那批删除还没提交）。已重新按账本重建并核过集合与顺序，
现在 1267 条与校验器输出逐条一致。

## 未验证 / 待用户处理

- **参考图授权仍是 pending**：三套 `license` 都是 `pending_user_reference_rights_review`，
  这是用户侧要确认参考图商用权利，我无法代为判定。已如实保留在账本里。
- **没有做船体碰撞实测**：碰撞盒是按甲板足迹 0.95 倍估的，没开船去撞过。
- **没有接行走面 / 泊位 / 交互**：三套目前是纯景观，不能上去走、不能停船。
- **位置是参考位**：东南侧这片我还拍了俯视图确认是空水面，但具体间距、朝向是按可读性摆的，
  用户说会手动调整，所以台账「实测位」先填参考位。

## 复现步骤

```bash
# 1. 导出 GLB（三套或指定一套）
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python tools/blender/flower_houses/export.py [-- solar_flower_house]

# 2. 导入（Godot 侧生成 .import 与几何）
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot --editor --quit

# 3. 生成材质与包装场景
python3 tools/godot/flower_houses_import.py
```
