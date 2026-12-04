# 水上普通建筑 002 下线

日期：2026-11-30。FeatureID：SEA-ASSET。

用户指令：去掉水上普通建筑 002。

## 与 11-29 三次下线的关键差别

前三项（巨手灯塔、海风公寓、潮痕旧楼）都是**源级**：没有 GLB、没有场景、没有主场景实例，删文件就够了。

002 是**已接入**建筑 —— 2026-11-10 首次带入，2026-11-17 由用户手动重摆（标高从 1.12 降到 −24.079，commit `2ebe65e3`）。
它有完整的运行时链路：GLB → 29 个组件场景 → 包装场景 → 主场景实例 → 船壳碰撞 → 实例数据 → 专用测试。
所以这次必须同步拆掉运行时依赖，否则工程一加载就报缺失引用。

## 删除清单

| 类别 | 路径 | 量 |
|---|---|---:|
| 制作源 | `art_source/scenes/water_building_002/` | 164 文件 / 10 MB |
| 运行网格 | `godot/assets/models/facilities/water_building_002/` | 980 KB |
| 包装场景 | `godot/scenes/facilities/water_building_002.tscn` | 80 KB |
| 组件场景 | `godot/scenes/components/facilities/water_building_002/` | 29 个 tscn / 112 KB |
| 船壳碰撞 | `godot/scenes/components/surface_collision/water_building_002_hull_collision.scn` | 20 KB |
| 实例数据 | `godot/assets/data/water_building_002_instances.json` | 119 KB |
| 专用测试 | `godot/tests/test_water_building_002.gd`（+.uid） | 1 |
| 截图工具 | `godot/tools/capture_water_building_002.gd`（+.uid） | 1 |

账本 `SEA-SCENE-WATER-BUILDING-002-*` 共 29 条（1 总装 + 28 组件）全部移除：
场景分账本 1252 → 1223，源索引 1252 → 1223，水上分类视图 792 → 769，水下视图不变。

## 运行时依赖处理（必须一起做）

1. **主场景**：删掉 `[ext_resource ... id="42_water_building_002"]` 与 `World/SeaStructures/water_building_002` 节点块（含 `Transform3D(..., 190.24971, -24.078953, 159.75792)`）。
2. **位置台账**：`docs/features/world/placed_positions.md` 删对应行（45 → 44 个结构）。该行记录的是 11-17 用户手动重摆后的实测位，随建筑一起下线。
3. **验证注册**：`scripts/run_verification.py` 删 `water-building-002` 与 `visual-water-building-002` 两项。它们指向已删除的测试与截图工具，不删会让批量验证报文件不存在。
4. **两处测试引用**：
   - `test_formal_facility_berths.gd`：泊位扫掠循环 `["floating_rest_stop", "water_building_001", "water_building_002"]` → 去掉 002。这条断言原本验证"船壳在 002 处被挡住"，对象不存在后无意义。
   - `test_town_tunnel_03.gd`：删掉截图前「隐藏前景 landmark」的 4 行。原来 `get_node("World/SeaStructures/water_building_002")` 会直接抛错。

**没有放宽任何断言判定条件**，只删掉已无对象的检查项。

## 校验

| 项 | 结果 |
|---|---|
| 主场景 headless 加载 | exit 0，无缺失引用（仅既有 `[save] Saved boat intersects a structure` 存档警告） |
| 实拍确认 | `godot/outputs/after002.png`：原位置为空水面，左侧 001、右侧 005 完好，无残留碎片 |
| `check_placed_positions.py` | 44 个结构，仍只有 sea_supply、water_building_001 两项既有偏差，0 新增 |
| 清单 | 48 → 47 栋（水上 22 → 21，已接入 18 → 17）；页面 47 卡片 / 47 图，0 缺图 |
| 全仓 grep | `water_building_002` 在代码与场景中 0 残留（`outputs/`、`sea-work/`、`art_source` 历史记录除外） |

## 登记簿同步（补齐后契约回到基线）

删文件只做了一半，`check_feature_contracts.py` 从 664 项涨到 760 项，逐项查清：

| 问题 | 数量 | 处理 |
|---|---:|---|
| `missing runtime resource ...water_building_002...` | 89 | `runtime_resource_inventory.json` 删掉 89 条对应登记（2883 → 2794） |
| `SEA-WORLD/SEA-ASSET: unknown verification water-building-002` | 4 | 两个账本 `## 登记头` 的 `verification` 数组删掉这两项 |
| `runtime hash drift`：main.tscn / run_verification.py / test_town_tunnel_03.gd | 3 | 这三处是我**有意修改**的：把旧 sha 移入 `previous_sha256`、写入新 sha 与 bytes、`runtime_verification` 指向本记录、`audit_note` 写明非未知漂移 |

处理完 664 项，与改动前**完全同数**（无新增、无掩盖）。按工程约定第 9 条，只更新有我签名的 3 处，未做批量刷哈希。

## 未完成 / 需要注意

- **`--selftest` 未跑完**：本次 headless 自检在 95 行日志处被 SIGTERM 中断（exit 137），未取得 `passed/failed` 汇总。已确认的不是自检通过，只是主场景加载无误。若要签字"测试全绿"，需要在无干扰环境下重跑 `--headless --path godot -- --selftest`。
- **隧道 03 的截图构图可能变**：`test_town_tunnel_03.gd` 之前靠隐藏 002 来清前景，现在没有这个遮挡物了，`surface` 视角的构图可能比原来更空 — 但这是取景问题，不影响断言。
- 002 在 `zones.json` 里没有登记（本就不是可玩区块），无需清理。
- git 可回滚：`git checkout HEAD -- art_source/scenes/water_building_002 godot/assets/models/facilities/water_building_002 godot/scenes/components/facilities/water_building_002 godot/scenes/facilities/water_building_002.tscn`，账本与主场景需一并还原。
