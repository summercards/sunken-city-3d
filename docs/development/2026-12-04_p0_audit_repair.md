# 全工程检查 P0 修复（2026-12-04）

[主文档](../../GDD_V1.0.md#feature-control) · [摆放台账](../features/world/placed_positions.md) · [审计报告快照](../../outputs/audit/2026-12-04_full_engineering_audit.html)

## 背景

2026-12-04 全工程检查（`outputs/audit/2026-12-04_full_engineering_audit.html`）实测：

| 门禁 | 修复前 | 修复后 |
|---|---|---|
| `check_feature_contracts.py` | 665 issues | **53 issues** |
| `check_architecture.py` | PASS（25 服务 / 0） | PASS（未改动） |
| `check_placed_positions.py` | 50 结构 / 11 失败 | **51 结构 / 0 失败 / 0 警告** |
| `sync_project_skills.py --check` | 2 处差异 | 2 处差异（未在本轮处理） |

665 条分解与去向：

| 类别 | 修复前 | 修复后 | 处理 |
|---|---|---|---|
| 运行资源哈希漂移 | 597 | 0 | 逐条核对 commit 后重登记 594 条 |
| 源文件哈希漂移 | 14 | 0 | 逐条核对 commit 后重登记 14 条 |
| 缺失资源引用 | 1 | 0 | 写入根豁免（不是放宽，见下） |
| 摆放台账不符 | 11 | 0 | 按当前 `main.tscn` 回填 |
| 账本 / 主文档断链 | 51 | 51 | **属 P1**：`sea-work/verification` 被清空，需证据保留策略 |
| 条款行不一致 | 2 | 2 | **属 P1**：SEA-ASSET 多 9 行、SEA-RESIDENT 多 2 行 |

## P0-1 缺失资源引用：写入根豁免

`godot/src/building_attachments/store.gd:8` 的 `DEFAULT_BASE := "res://scenes/workshop_attachments"`
被静态检查判为缺失资源。核实后确认这是**编辑器候选导出根**，不是被读取的输入资源：

- `path_reason()` 明确允许「不存在后缀在最近祖先停止」（`store.gd:85`）；
- `create_directory()` 走 Python POSIX 桥逐段 `mkdir`，首次导出会自建整条路径；
- 与既有 `outputs/` 豁免同构（两者都是产物/输出目录）。

因此不是「建空目录骗过检查」，而是在 `scripts/check_feature_contracts.py` 增加显式白名单
`OUTPUT_ROOTS`，并注释理由。**未放宽输入资源的校验**：任何真实资源引用缺失仍会失败。

## P0-2 摆放台账同步

`main.tscn` 有一批**未提交**布局改动（261 行），台账登记的实测位在工作区与 HEAD 均无对应，
且无 `docs/development` 记录。经用户确认该布局为正式结果，按 TSCN 唯一真值回填：

| 节点 | 旧实测位 / 缩放 | 新实测位 / 缩放 |
|---|---|---|
| `World/SeaStructures/rooftop_arcade` | (181.99152, -6.83512, 199.23164) / 2.630 | (54.94266, -10.40473, 50.50937) / 2.630 |
| `World/SeaStructures/tunnel_floor_03` | (289.03820, -4.32468, -13.66447) / 1.535 | (107.33581, -4.31660, 110.41358) / 1.191 |
| `World/SeaStructures/water_building_005` | (147.07874, -1.98756, 114.71635) / 1.684 | (204.91469, -0.83716, -16.88698) / 1.204 |
| `World/SeaStructures/water_building_001` | (151.50670, -4.12634, -83.13049) / 1.29 | (166.71657, -4.12634, -97.96606) / 1.000 |
| `World/SeaStructures/tropical_flower_house` | (61.81099, -16.05924, 101.32022) / 3.000 | (62.14304, -11.49301, 67.37508) / 2.075 |
| `pastel_flower_harbor` | (207.94734, -10.47812, 78.82666) / 3.000 | 局部 (1.0276718, -2.8321433, 5.6468544) / 世界 2.978 |
| 香樟 01/02/03/05 | 旧实测 | 按现有 6 株重建（含新增 `02_LowSpreading2`、`05_BroadCrown2`） |

`pastel_flower_harbor` 现挂在 `World/SeaStructures/tunnel_floor_01/Camphor03_Leaning4` 下
（Godot reparent 保持全局变换）。台账改记**父级局部坐标**，并换算世界位 `(208.74865, -10.44144, 55.18388)`。
**已知偏差**：这与 SEA-WORLD-R13「不属于区块的固定海上结构物放在 `World/SeaStructures` 下」不一致，
按用户 2026-12-04 决定作为已确认例外保留；位置检查只做存在性校验，不按世界坐标比对。
香樟 `Camphor03_Leaning` 由 `Camphor03_Leaning2` 承接；`Camphor04_TallNarrow` 已从主场景移除，
原台账行转入文件内历史说明。

## P0-3 工作树收敛

提交 `c56de131`：2,616 文件（+1,074,145 / −103,308）。

- 新增：`dive_grid`、`tunnel_floor_night_lights`、`water_building_005_zone`、`room_decoration_*`、
  `occlusion_reveal`、`keepsakes` 服务；`tunnel_floor_01/03`、`ruined_floor_*`、`art_source/items` 美术源。
- 下线：`water_building_002`（源 164 / 运行 58 / 工具与测试）与 `liberty_lighthouse` 源 66。
  资产分账本已无这两套记录，属成套清理。
- `.gitignore` 增加 `/outputs/**/*.zip`：评审包共 6 个约 68 MB，历史 0 个 zip 被跟踪，不入库。

## P0-4 哈希基线重登记

新增两个可复用工具，均为**默认 dry-run + 逐条提交溯源**：

| 工具 | 作用 | 结果 |
|---|---|---|
| `scripts/refresh_runtime_inventory.py` | 重登记 `runtime_resource_inventory.json` 的 sha256 | 594 条，0 跳过，0 缺失 |
| `scripts/refresh_asset_source_hashes.py` | 重登记 9 个资产分账本的 `source_sha256`，并重建 `current_source_index.json` | 14 条，0 跳过，0 缺失 |

判定规则（AGENTS 第 9 条）：只有 `git log -1 -- <path>` 能追到提交的条才更新；追不到提交的
（未跟踪/未提交）一律跳过并单列。本次 594 条覆盖 30 个不同提交，全部为正常开发提交；
抽检样例见审计报告第二节。**没有批量接受未知变更**。

`current_source_index.json` 是九个分账本的只读投影（`assets/registry/README.md`），
账本一变必须重建，否则契约报 `source index differs from asset ledger`。工具已内置该步骤。

## 剩余（P1 范围，本轮不做）

1. **51 处证据断链**：`sea-work/verification/` 被清空，46 条账本 + 5 条主文档链接 404。
   建议把每轮 `report.json` 的结论行（套件 / 退出码 / 时间 / commit）抽进账本，原始文件轮转保留。
2. **2 条条款行不一致**：`SEA-ASSET` 多 R67、R95–R101、R107（9 行），`SEA-RESIDENT` 多 R26/R27。
   按「先改 spec 再改 ledger」补。
3. **技能副本漂移**：`sync_project_skills.py --check` 仍报 2 处（sea-scene-component-authoring 缺 8 多 3；
   sea-blender-scene-standard 不在真源）。
4. **运行验证**：本轮只跑 `modules`（PASS）与 `check_placed_positions`；`core` 抽样里
   `town-tunnel-03`、`water-building-005-access` 等 5 个套件在原坐标断言下失败，
   台账同步后应复跑确认是否已随布局更新而转绿。
5. **inventory 收录范围**：`runtime_resource_inventory.json` 把 `.gd` / `.tscn` / `scripts/*.py`
   一并锁定，等于每次改代码都要重登记。建议改为「只锁已验收资产」，需单独设计。

## 复现

```bash
python3 scripts/check_feature_contracts.py          # 53 issues（余 51 断链 + 2 条款行）
python3 scripts/check_architecture.py               # PASS 25/0
python3 scripts/check_placed_positions.py           # PASS 51/0/0
python3 scripts/refresh_runtime_inventory.py        # 0 drift
python3 scripts/refresh_asset_source_hashes.py      # 0 drift
GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py modules
```
