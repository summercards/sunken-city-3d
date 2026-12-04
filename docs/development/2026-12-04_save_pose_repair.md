# 2026-12-04 · 存档审计修复：设施位移姿态与旧版农田迁移

[主设计](../../GDD_V1.0.md#sea-save) · [功能规范](../features/save/spec.md#2026-12-04-设施位移后的世界姿态修复) · [功能账本](../features/save/ledger.md#2026-12-04-设施位移后的世界姿态修复)

## 问题与根因

2026-12-04 的存档审计在真实玩家槽位和回归套件里各发现一处缺口：

1. **设施位移让旧档整档校验失败。** 玩家档停在 `tunnel_floor_01`，人物 `(98.72, 1.42, 140.48)`、船 `(91.08, 1.12, 135.65)`；该设施在当前 `main.tscn` 已被手工搬到 `(207.29, -5.59, 62.84)`。旧位置上下 0.45 m 内没有物理支撑，也不在任何 WalkArea 内，`Main.validate_world_state()` 返回 `Saved player is outside walkable ground`。读档失败后 `_save_protected=true`，自动存档冻结，手动 F5 被拒绝；界面上没有第二个槽位可选，玩家只有「重置存档」一条出路。
2. **v0–v3 迁移留下孤儿作物。** `SaveGame.decode()` 对 `version<4` 把 `building` 换成空快照，却保留 `economy.farm.plots["dynamic/*"]`；`SaveSchema` 随后判 `Orphan dynamic crop`。历史 v3 档现实中不会有动态格，但回归套件持续失败，且旧账本里 `save-boundaries` 不在验证列表。

## 实现

### 世界姿态修复（SEA-SAVE-R28）

- `godot/src/save/save_game.gd`
  - `read(path, registry, repair := Callable())`、`read_recoverable(path, registry, repair := Callable())`、`validate_read_result(result, registry, repair := Callable())` 增加可选宿主修复钩子。
  - 只有完整注册表校验失败时才调用 `repair`；修复后重新跑同一套 `registry.validate()`。通过则带 `repaired=true` 和 `repair_note` 返回，否则仍按原错误拒绝。
  - `write(path, host, repair := Callable())` 的主档/备份轮换资格使用同一修复口径。否则会出现「修好能读、却因为旧文件校验不过而永远写不进去」。
- `godot/src/bootstrap/main.gd`
  - `Main._repair_world_pose(snapshot, error)` 只接受 `Saved player is outside walkable ground` 与 `Saved boat intersects a structure`。
  - 在存档原 `zone` 的现存泊位里选点：优先原 `landing`，该泊位自身站不住/停不下时取同区第一个可用泊位。角色落到 `landStand`，船随同一次迁移停到同一 `boatPark`，避免人被搬到新码头、船留在旧水面。
  - 其他模块、背包、日期、建造与农田原样保留；修完仍由注册表全量校验。
  - `load_game()` 成功后若 `repaired=true`，立即 `SaveGameLib.write()` 把修复姿态写回槽位，旧文件轮换为 `.bak`；写失败只记录，不否定本次内存读档。提示语报告「角色已移到某泊位安全落脚点」。
  - 读档失败的保护提示改成可执行的中文：「原存档读取失败，已保护旧档不被覆盖；按 F9 可重试读档，或重置存档（旧档会归档保留）」。

### 旧版农田迁移（SEA-SAVE-R29）

- `decode()` 在 `version<4` 置空 `building` 时调用 `_drop_dynamic_plots()`，删除 `economy.farm.plots` 中以 `dynamic/` 开头的格；普通格（如 `home_plot`）保留。

## 运行证据

验证目录：六项总跑 `/Users/zyq/work/sea-work/verification/20261204-160745-save-fix-1204-6e499c/`；补两条船位断言后的存档两项复跑 `/Users/zyq/work/sea-work/verification/20261204-161500-save-fix-1204b-eb8710/`；读档接线回归 `/Users/zyq/work/sea-work/verification/20261204-161848-save-fix-integration-8a0790/`，均含 `report.json`。命令：
```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py \
  save-seed save-corrupt-seed save-protection save-boundaries save-reset framework-modules \
  --label save-fix-1204
```

| 入口 | 修复前 | 修复后 |
|---|---|---|
| `save-boundaries` | 168 项 / 6 失败 | **180 项 / 0 失败**，exit 0 |
| `save-reset` | 195 项 / 6 失败 | **207 项 / 0 失败**，exit 0 |
| `save-seed` | 通过 | `ok=true`，exit 0 |
| `save-corrupt-seed` | 通过 | `complete`，exit 0 |
| `save-protection` | 通过 | `ok=true protected=true unchanged=true separate=true`，exit 0 |
| `framework-modules` | 通过 | 51 项 / 0 失败，exit 0 |
| `framework-integration`（含 `save-seed`） | 通过 | 52 项 / 0 失败，exit 0 |

`save-boundaries` 新增断言：v3 含 `dynamic/*` 仍可迁移且动态格被丢弃、普通格保留；越界站位无修复时拒绝；按同区泊位修复并报告；修复后站位有实体支撑；未修复口径不能覆盖姿态坏档、修复口径可以，且写回后主档恢复可读；非姿态语义坏档不借修复放行；修复后角色落在同区现存泊位，船停在同一 `boatPark`。

真实玩家槽副本（未改动 `~/Library/Application Support/Godot/app_userdata/sea/` 原文件）在隔离 `user://` 中实测：

- 读取前：`version=4`、第 159 天、80 瓶盖、10 个建造件、7 块农田、人物在 `tunnel_floor_01` 旧位置。
- 修复后：`_save_protected=false`，人物 `(184.79, 1.48, 71.96)` 落在隧道区01码头且有实体支撑；船 `(179.85, 1.12, 71.85)` 停同一泊位；日期、瓶盖、建造件、农田数量与内容不变。
- 落盘后再次读取 `repaired=false`，说明修复已持久化，不会每次启动重算；旧文件已轮换为 `.bak`。

诊断期间曾复用 12:05 审计轮次（`20261204-120519-save-audit-1204-4c9f52`）的 `project/` 副本跑探针，该副本因此不再与当时源码逐字节一致；其 `report.json` 与各 `*.log` 仍是当时的历史记录，本次结论以新目录为准。

## 边界

- 只修姿态失效。缺模块、坏字段、未来版本、主备均损坏仍按 R05/R06 拒绝并保护原档。
- 修复以「同区现存泊位」为落点，不跨区搬人；区域没有可用泊位时不做修复，维持原拒绝。
- 单槽位、无槽位列表与缩略图、退出时不自动保存、照片文件与 JSON 非原子等旧缺口不在本轮范围。
- 真实断电、磁盘满、跨平台文件系统仍未实测；`flush`/读回/SHA 不等于目录 fsync。
