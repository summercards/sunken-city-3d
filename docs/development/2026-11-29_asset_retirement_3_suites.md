# 巨手灯塔 / 海风公寓 / 潮痕旧楼 下线

日期：2026-11-29 21:20。FeatureID：SEA-ASSET（资产登记与生命周期）。

用户指令：删除巨手灯塔、潮痕旧楼、海风公寓，包括资产与账本内容。

## 删除对象

| 建筑 | 套件目录 | 文件数 | 账本条目 |
|---|---|---|---|
| 巨手灯塔 | `art_source/scenes/liberty_lighthouse/v001/` | 66（5.4 MB） | 31（`SEA-SCENE-LHL-*`，总装 1 + 部件 30） |
| 海风公寓 | `art_source/scenes/building_workshop/v001/workshop_sample_001/` | 5 | 1（`SEA-SCENE-WORKSHOP-SAMPLE-001`） |
| 潮痕旧楼 | `art_source/scenes/building_workshop/v001/workshop_sample_002/` | 5 | 1（`SEA-SCENE-WORKSHOP-SAMPLE-002`） |

## 影响面实测

删除前逐项核过，三项都是**源级**资产：

- 无 GLB、无包装场景、无 `godot/src` 引用，`main.tscn` 里没有实例，游戏运行不含其任何网格。
- 无房间、泊位、行走面、交互、存档字段，删除不改变任何已接入建筑的行为。
- 无 `docs/` 正文引用（除资产分账本自身的登记行）。
- 灯塔的 `palette_asset_id = SEA-PALETTE-COZY-64` 为多套件共用，未删。

## 联动处理：工坊样例夹具

`workshop_sample_001/002` 同时是建筑工坊的样例导出夹具。`godot/tools/export_workshop_samples.gd` 把这两个 ID 写死在 `SAMPLE_IDS`，并逐项断言形状（rectangle / L）、3 层、damage 0 / 0.45、plants 0.7 —— 样例删掉该脚本必然跑挂，且脚本原本就只服务这两栋。

用户确认「一起下线」，故同步删除：

- `godot/data/workshop/samples/workshop_sample_001.recipe.json`
- `godot/data/workshop/samples/workshop_sample_002.recipe.json`
- `godot/tools/export_workshop_samples.gd`（含 `.uid`）

保留工坊四份默认配方 `workshop_default_{courtyard,harbor_market,lighthouse_studio,sea_breeze}.recipe.json`，它们与这两栋无关。工坊本体（`godot/addons/scene_assembly`、`godot/src/workshop/`）不受影响，用户自己在工坊里另存的作品照常。

## 账本与索引同步

| 文件 | 变化 |
|---|---|
| `assets/registry/ledgers/scenes.json` | 1285 → 1252 条（删 33） |
| `assets/registry/current_source_index.json` | 1329 → 1252 条（只减不增） |
| `assets/registry/views/buildings_above_water.json` | 824 → 792 |
| `assets/registry/views/buildings_underwater.json` | 238 → 237 |

## 校验

- `python3 scripts/check_placed_positions.py`：45 个结构，仍只有 sea_supply、water_building_001 两项既有偏差，无新增。
- `python3 scripts/check_feature_contracts.py`：46 功能、1296 源资产、2883 运行时哈希、664 项问题 —— 与删除前同数，无新增失败。
- `python3 scripts/check_architecture.py`：PASS，0 issues。
- 全仓 grep `liberty_lighthouse` / `LHL-` / `WORKSHOP-SAMPLE` / 三个中文名：0 残留（`outputs/`、`sea-work/` 历史产物除外）。

## 回滚

文件均在 git 跟踪内（66 + 10 个），`git checkout HEAD -- art_source/scenes/liberty_lighthouse art_source/scenes/building_workshop godot/data/workshop/samples godot/tools/export_workshop_samples.gd` 即可恢复；账本与索引需一并 `git checkout`。按用户要求未保留本地备份副本。

## 清单更新

`outputs/building_units_20261129.html` 重算：52 → 48 栋（水上 25 → 22、底座 10 → 9、海底 17 不变），源级 10 → 6。
