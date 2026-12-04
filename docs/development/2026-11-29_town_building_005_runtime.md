# 小镇建筑05 运行时接入

归属 [SEA-ASSET 功能账本](../features/asset/ledger.md)、[场景资产分账本](../../assets/registry/ledgers/scenes.json) 与 [海上结构物摆放台账](../features/world/placed_positions.md)。

承接 2026-11-28 的[制作源登记](2026-11-28_town_building_05.md)。本轮把已验的 Blender 源导入 Godot 并放进正式主场景。

| 环节 | 结果 |
|---|---|
| 色板 | 源内嵌「海巷小镇 · 8×8 色板」→ `art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png`（512²，8×8，最近邻，不生成 MipMap）+ 同名字格元数据 |
| 派生源 | `art_source/scenes/water_building_005/v001/export/v001/water_building_005_{above_water,underwater}_optimized_v001.blend` |
| GLB | `godot/assets/models/facilities/water_building_005/water_building_005_{above_water,underwater}.glb` |
| 材质 | `godot/assets/materials/water_building_005/{matte,metal,gloss,emission}.tres`，四档引用同一色板 |
| 预制体 | `godot/scenes/facilities/water_building_005.tscn` |
| 主场景 | `World/SeaStructures/water_building_005` @ `(210, 1.12, 178)` |

## 导出契约

- Blender 5.3.0 → glTF 2.0 GLB，Y 上，`-Y`→`-Z`，单位米，**不内嵌贴图**（`export_image_format=NONE`）。
- 只导出游戏输出集合：水上 `A · 水上商住楼与平台`（82 网格），水下 `B · 水下整体基座 004`（2 网格）。显示用的 `90 展示 · 结构剖视` 不进运行时。
- 36 个「落装 NN · …」空物体承载各构件摆位。导出前把它们的世界变换烘进网格数据再删父级；**顺序不能反**——先删父级会让 `matrix_world` 塌回局部矩阵，包围盒从 `x∈[-9.586, 8.686]` 缩到 `±9.136`（本次首轮导出即败在此处）。
- 三角化后再导出，绕序不变（导出前断言 `matrix_world.determinant() > 0`）。

## 层高与比例（本次验收口径）

| 部位 | 实测 | 说明 |
|---|---|---|
| 水上总高 | 15.7585 m | 首层 1.80–6.90、二层 7.07–11.12、屋顶露台 11.10–11.315、梯间顶 15.7585 |
| 水上层高 | 5.1 m | 一层地面 2.008 → 二层楼板 7.10 |
| 水下总深 | 47.24 m | 顶面 Z=0，底面 Z=−47.24 |
| 水下层高 | 9.3 m × 5 层 | 每层等分 9.30 m，实测 46.5 m + 底部 0.74 m |
| 水线接口 | Z=0 | 水上件底面与水下列顶面都落在 0，整体 Y=1.12 即让接口贴住水面 |
| 平面尺寸 | 18.22 × 12.85 m | 水上件包围盒 X∈[−9.586, 8.686]，Y∈[−6.699, 6.149] |

导出脚本对上述数值逐项断言，bounds 偏离容差 1 mm 即失败。

## 材质与色板

四个角色按 GLB 自带材质名映射，不按手写顺序猜：

| glTF 材质 | 项目角色 | 材质文件 | roughness / metallic / emission |
|---|---|---|---|
| `SEA_Matte` | matte | `matte.tres` | 0.74 / 0 / 0 |
| `SEA_Metal` | metal | `metal.tres` | 0.40 / 0.55 / 0 |
| `SEA_Glaze` | gloss | `gloss.tres` | 0.24 / 0 / 0（`sunny_palette_gloss.gdshader`） |
| `SEA_Glow` | emission | `emission.tres` | 0.46 / 0 / 2.0 |

水上 82 网格共 82 个 surface 组，水下 4 个。颜色写成预制体里序列化的 `surface_material_override/N`，不靠运行期脚本上色——否则编辑器里重新实例化会退回 GLB 灰底。

**节点路径必须从 Godot 实测**：GLB 里的场景根名在实例化后会变成预制体节点名，重名节点还会被加 `_001` 后缀。预制体由 `godot/tools/dump_glb_surfaces.gd` 的实测节点树生成，自行拼路径会得到 25 个「已修改又消失」的节点警告且颜色全丢。

## 包装场景职责

| 节点 | 职责 |
|---|---|
| `Visual/Above` | 82 网格，`cast_shadow=1`，接受光照 |
| `Visual/Underwater` | 2 网格，`cast_shadow=0`，`visual_only=true`，不参与空间派生 |
| `Blockers` | `blocker_set.gd`，`mode=auto`，`target_path=../Visual/Above`，`cell=0.4`，只从水上件派生水面阻挡 |
| `Hull` | `StaticBody3D`，`collision_layer=4096`，`collision_mask=0`，18.22×2.0×12.85 的方箱贴水面 |

根节点挂 `sea_structure.gd`，`asset_id=SEA-SCENE-WATER-BUILDING-005`、`role=ordinary_building`。**不承担**行走地面、泊位、交互与存档——与 001/002 同一条契约。

## 验收

- 导出：`Blender --background --factory-startup --python tools/blender/water_building_005/v001/export.py`，两件 bounds 与层高断言全过，UV 抽样 108,564 环 0 越界。
- 导入：`Godot --headless --path godot --import`，三件 GLB 均生成 `.import`，无导入错误。
- 预制体：`res://tools/probe_water_building_005.gd` 实测 84 个网格节点、0 个缺材质覆盖、0 条「已修改又消失」警告、世界包围盒 `(-9.586, -47.24, -6.149) → (8.960, 15.759, 8.035)`。
- 实拍：`wb005_front.png`（水上外观，色板与百叶、条纹棚、水塔均正确）与 `wb005_under.png`（水下五层洞口与绿色腰线，水线以下连续下落）。
- 未验：船体航线端到端、用户美术验收、商业参考授权、性能实测。

## 回滚

删除 `World/SeaStructures/water_building_005` 实例并复原 `assets/registry` 中三条记录即可；源文件与既有色板均未被改写。
