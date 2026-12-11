# 海底泥土与种子采集（SEA-DIVE R89）

交付日期：2026-12-07。范围：家园海底新增两件可采集物模型与六处定点，产出海上既有物品。

## 需求

用户要求：在海底增加泥土和种子的收集物，需要有自己的模型，但收集后进入海上已有的那些物品，并摆放在海底若干位置。

因此本轮不新增背包物品 ID、品相、库存或第二套经济数据：两件模型只做世界陈设，采集结果分别落到既有 `soil`（土壤）与 `seed`（种子）。

## 资产

| 模型键 | AssetID | 说明 | 三角面 |
|---|---|---|---|
| `soil_pile` | SEA-ITEM-SEABED-SOIL-PILE | 三块互相咬合的湿泥丘、碎土、湿石、露头枯根与三株嫩芽；宽 × 高 × 深约 1.08 × 0.48 × 0.83 m（原尺寸） | 1 896 |
| `seed_cache` | SEA-ITEM-SEABED-SEED-CACHE | 敞口麻袋（袋口布边、内腔、袋内种子）、溢到地面的种子、两枚种荚、叠放粗布与小木铲 | 3 340 |

- 源：`art_source/items/seabed_materials/v001/{soil_pile,seed_cache}.blend`，单件生成器同目录 `build_seabed_materials.py`；共享色板 `art_source/shared/palettes/sea_cozy_8x8_512.png`，只使用 `PaletteUV` 与 `SEA_Matte`。
- 运行：`godot/assets/models/items/seabed_materials/v001/*.glb`，包装 `godot/scenes/components/items/seabed_materials/v001/*.tscn`（`Visual` + `PhysicsCollision`，原点在底面中心）。
- 资产账本：`assets/registry/ledgers/items.json` 新增两条 `category: seabed_material`，带 `outcome_items` 标明产出的既有物品。

模型迭代记录：初版泥土堆表面贴片与种子袋「罐状袋口」都被判读错误，改为纯体块叠置、单色土丘、开口袋腔后定稿。

## 玩法

- 场景：`godot/scenes/underwater/sunroom_region/material_layout.tscn`，挂在 `sunroom_region.tscn` 的 `MaterialLayout` 下，共六处：

| key | 物品 | 数量 | 位置（世界 X/Y/Z） |
|---|---|---|---|
| `soil_lower` | 土壤 | 2 | 54, -17.81, 46 |
| `soil_north` | 土壤 | 1 | 56, -17.82, 40 |
| `soil_east` | 土壤 | 1 | 60, -17.82, 52 |
| `seed_bridge` | 种子 | 2 | 44, -15.18, 42 |
| `seed_bridge_east` | 种子 | 1 | 50, -15.18, 42 |
| `seed_far` | 种子 | 2 | 72, -17.61, 20 |

  位置取自隔离探针在家园海底实测的开阔路面（法线 y ≥ 0.93、1.35 m 见方净空、可站立水深 ≥ -18.25 m），并与 20 件收藏品定点保持 ≥ 2.5 m 间距。

- 运行时：`godot/src/diving/seabed_materials.gd`。只做陈设、提示与 `G` 采集命令；不发背包写入，不注册海面泛用 `interactable`。
- 展示尺寸：模型保持原尺寸，海底实例按 `DISPLAY_SPAN` 等比放大（泥土 1.25 m、种子 1.05 m 最长可见边），与收藏品「海底可辨认」的取景标准一致；背包与资产不变。
- 结算：`DiveSession.collect_material` 走与宝箱相同的 `reward_prepare / reward_commit / reward_rollback` 原子事务；失败时整份拒绝、模型留在原地、不占用当天名额。
- 记录：`dive.expedition.materials`（key → 采集日），随远征快照保存；当天重入不刷新，次日或快照复位后恢复。不写入 `keepsakes`。
- HUD：`dive_map_hud` 在收藏品提示为空时读取同一行提示，显示 `[G] 采集 · 土壤 / 种子`。

## 验证

| 用例 | 结果 | 覆盖 |
|---|---|---|
| `seabed-materials` | 74/0，exit 0 | 六处定点全出现、产出物品正确、落地不悬空、与收藏品 ≥ 2.5 m、展示尺寸实测、满包拒绝不消耗、`G` 物理帧结算、当天已采、快照校验拒绝非法 key/日期、同进程读回、当天重入不刷、次日恢复 |
| `visual-seabed-materials` | 75/0 + 2 PNG，exit 0 | 实窗近景泥土与种子（隐藏角色、相机贴近），HUD 提示可见 |

隔离 `user://`，未读写玩家存档。逻辑与实窗证据目录：`sea-work/verification/20261207-153001-seabed-materials-visual-4-15dc29/`（实窗近景）、`.../20261207-*seabed-materials-final*/`（逻辑）；各 `report.json` 存逐项命令与退出码。首轮两张远景图只用于确认放置，不作为可读性证据。

## 未覆盖

- 只做了家园海底一处；其他九个来源海域未放置采集点，也没有追加采集点编辑器或数据表。
- 未做手柄与触屏入口（仍沿用 `G`）；未测多语言与不同分辨率下的提示换行。
- 模型是程序化单件导出，未做 LOD、法线烘焙或单独贴图；色板取自共享 8×8。
- 日志仍保留引擎既有警告（`landing_markers` 锚点、ObjectDB 退出泄漏），与本轮改动无关，未签零警告。
