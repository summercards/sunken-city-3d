# 三套花屋资产现状核查

日期：2026-11-30。FeatureID：SEA-ASSET。

用户问：饱满卡通热带花屋、太阳能花屋参考装配、清新错层花屋码头这三套多余资产目前什么情况。

## 一句话结论

**三套都停在"源级完成、运行时零"的同一状态**：Blender 源完整、源级验证通过、哈希对得上，但一件 GLB 都没有，没有包装场景，没有运行时材质，主场景无实例，参考图授权仍 pending。要接进游戏，每套都要从导出开始，不是"摆一下"就行。

## 逐套现状

| 项 | 太阳能花屋参考装配 | 饱满卡通热带花屋 | 清新错层花屋码头 |
|---|---|---|---|
| AssetID | `SEA-SCENE-SOLAR-FLOWER-HOUSE` | `SEA-SCENE-TFH-ASSEMBLY` | `SEA-SCENE-PFH-ASSEMBLY` |
| 版本 | v004（保留 v001–v003） | v001 | v001（v002 只有 `component_plan.json` 草稿） |
| 账本条目 | 72 条 | 39 条 | 31 条 |
| 组件 / 实例 | 48 / 340 | 38 / 267 | 30 / 142 |
| 母版多边形 | 14,629 | 14,964 | 17,690 |
| 展开三角面 | 未记录在该 manifest | 108,572 | 269,760 |
| 源体积 | 42 MB / 375 文件 | 6.5 MB / 84 文件 | 6.4 MB / 70 文件 |
| 组件包 | 48 个，全部含 blend | 38 个，全部含 blend | 30 个，全部含 blend |
| 源哈希 | 与账本一致 | 与账本一致 | 与账本一致 |
| 源级验证 | `passed: true` | `passed: true` | `passed: true` |
| UV 检查 | 14,629 面全查 | 14,964 面全查 | 17,690 面全查 |
| stage | `source_verified_runtime_pending` | 同 | 同 |
| GLB | **0** | **0** | **0** |
| PackedScene | **无** | **无** | **无** |
| 运行时材质 | **无目录** | **无目录** | **无目录** |
| 主场景实例 | 无 | 无 | 无 |
| 授权 | `pending_user_reference_rights_review` | 同 | 同 |

## 共同缺口（四步，缺一不可）

对照刚接入的小镇建筑 05 的完整链路，这三套每一步都还没做：

1. **GLB 导出**：`tools/blender/<suite>/` 里只有 `build_source.py`、`verify_source.py`、`finalize_packages.py`、`register_sources.py` —— 全是 Blender 建模与登记脚本，**没有一处调用 `export_scene.gltf`**。建筑 05 是靠 `tools/blender/water_building_005/v001/export.py` 逐件导出的。
2. **Godot 材质**：`godot/assets/materials/` 下没有这三套的目录。热带花屋与清新码头声明用 `SEA-PALETTE-COZY-64`，这块色板本身在运行时存在（`godot/assets/textures/shared/sea_cozy_8x8_512.png`），且 `building_kit`、`submerged_neighborhood`、`reference_skiff` 已有现成的四角色材质可直接复用 —— 这块成本最低。
3. **包装场景**：没有 `.tscn`。建筑 05 的包装场景由 `tools/godot/water_building_005_import.py` 生成，其中「节点路径必须实测、不能从 GLB 猜」的坑已经踩过一次，可直接沿用该做法。
4. **授权**：三套的 `license` 都是 `pending_user_reference_rights_review`。这是**用户侧动作**（确认参考图商用权利），我不能代为判定。

## 需要留意的三处数据不一致

1. **太阳能花屋 v004 的 manifest 缺 `metrics` 字段**（值为 null），面数只存在于 `docs/development/2026-10-24_solar_flower_house_v004_verification.json`（14,629 多边形 / 48 组件 / 340 实例）。README 与 manifest 之间口径不统一，日后接入要做预算时会找不到数。
2. **清新错层花屋码头 v002 只有一个 `component_plan.json`**，没有 blend、没有 manifest。这是未完成的重构草稿，账本里所有条目仍指向 v001 —— 如果日后要动它，得先明确 v002 是否作废。
3. **`SEA-PALETTE-COZY-64` 在账本里的 stage 仍是 `source_verified_runtime_pending`**，但 `runtime_path` 有值、文件确实在运行时并被多个套件引用。这个状态字段已滞后于事实。

## 与主角家的关系（承接上一轮结论）

这三套是同一「太阳能水上小屋」主题的三次独立尝试，**不是主角家的版本链**。主角家是另一套 `sunny_bloom_retreat`（`SEA-SCENE-SBR-ASSEMBLY` v008，已接入）。

因此这三套目前的实际定位是：**源级设计备选，暂未排进任何接入计划**（`GDD_V1.0.md` 与 `开发计划_V1.0.md` 均无引用，`docs/features/*/spec.md` 只有制作条款 R08–R12，没有接入条款）。

## 若要接入，成本排序

| 套件 | 组件数 | 展开三角面 | 相对成本 | 说明 |
|---|---:|---:|---|---|
| 饱满卡通热带花屋 | 38 | 108,572 | **最低** | 面数最少、组件最少，与花草分离干净 |
| 太阳能花屋参考装配 | 48 | 未测 | 中 | 组件最多，且要先补测面数 |
| 清新错层花屋码头 | 30 | 269,760 | 最高 | 三角面是热带花屋的 2.5 倍，需要注意性能 |

## 未验证

- 没有重新打开三份 blend 复核几何（只核了文件存在与 SHA-256 与账本一致）。源级验证结论沿用 2026-10-24 的记录，本次没有重跑。
- 没有测过这三套接入后的运行帧率；上表的面数是源级统计，不等于运行时开销。
- 授权状态只读取账本字段，没有做任何权利核查。
