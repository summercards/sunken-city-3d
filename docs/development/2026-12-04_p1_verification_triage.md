# P1 · 运行验证分诊（2026-12-04）

[主文档](../../GDD_V1.0.md#feature-control) · [P0 修复](2026-12-04_p0_audit_repair.md) · [位置台账](../features/world/placed_positions.md)

> **后续（同日 19:35）**：用户确认所有建筑位置均为有意手动调整、以手动调整为准。
> 三个套件已按此改用「靠泊降级登记」处理，现全部通过：
> `town-tunnel-03` 35/0、`water-building-005-access` 25/0、`formal-facility-berths` 97/0。
> 机制与取舍见[靠泊降级登记](2026-12-04_p1_berth_acceptance.md)。本文以下保留当时的诊断过程与数据。

## 结论先说

P1 的第 4 项（给 `implemented` 签 `verified`）**不能直接开工**。复跑发现 3 个套件共 14 条失败，
全部与用户手摆后的标高/尺度有关，**不是断言写死了旧坐标**：断言读的是 `main.tscn` 的实时变换，
失败说明结构本身的位置与玩法水线不匹配。要先决定摆位，才能重跑与签状态。

## 实测数据

用新探针 `godot/tools/probe_facility_berths.gd`（只读，量 `landing_points()` 与 `BoatPark` 的
世界高度）在隔离工程里量得：

| 结构 | 原点 Y | 缩放 | 泊位世界 Y | 高出水面 | BoatPark 高出水面 | 判定 |
|---|---|---|---|---|---|---|
| `tunnel_floor_01` | -5.588 | 1.200 | 1.480 | **+0.360** | 1.120（水线） | 正常（对照） |
| `tunnel_floor_03` | **-4.317** | **1.191** | -3.959 | **-5.079** | -5.437 | 整栋沉在水下 |
| `water_building_005` | -0.837 | 1.204 | 1.571 | **+0.451** | **+0.264** | 泊位偏高、停船位不入水 |
| `water_building_001` | -4.126 | 1.000 | — | — | — | 无泊位（`berths=0`） |

玩法水线 `Boat.WATER_LEVEL = 1.1200`，渲染水面节点同为 1.1200，两者一致。

## 三个套件的失败归因

### town-tunnel-03（39 checks / 8 failures）

| 失败断言 | 实测 | 说明 |
|---|---|---|
| `03 sits east of 01` | 03 X=107.3 < 01 X=207.3 | 换位后 03 在西侧 |
| `03 is placed at 1:1 scale` | 1.191 | 整体放大 |
| `03 origin follows gameplay waterline` | -4.317 vs 1.12 | 差 5.44 m |
| `03 aligns with rendered waterline` | 同上 | 同上 |
| `placed site bounds are separated along east-west axis` | 03 包围盒 X 95.08–118.64，01 是 164.76–235.19 | 东西顺序倒了 |
| `dock height above water is 0.30 m` | -5.079 | 由整栋沉水导致 |
| `the landing, boat position and detection area move with the dock` | 连带 | 同上 |
| `hull can transfer to 03's dock` | `请把船靠近栈桥` | 同上 |

**要让 03 合规**：原点 Y 需回到约 **1.04**（泊位局部 0.32 × 1.191 = 0.381，加 0.30 后反推），
目前是 -4.317；缩放需回到 **1.0**；X 需大于 01 的 207.3。这三项都是摆位/尺度决策，
`main.tscn` 的用户手摆是唯一真值，不能由脚本代改。

### water-building-005-access（4 failures）

| 失败断言 | 实测 |
|---|---|
| `boat park is on the waterline` | +0.264（应为 0） |
| `boat clears the dock and the straight approach` | 连带 |
| `formal E disembarks at 005` | `请保留泊位外侧的停船水面`，park=(204.672, 1.384, -7.376) |
| `real capsule reaches 005 point` | 目标 (197.39, 1.57, -10.90)，实际停在 (204.99, 1.72, -7.37) |

**根因是资产级的**：泊位局部 Y=2.000、`BoatPark` 局部 Y=1.845，1.204 倍后相差 **0.187 m**；
而规范要的是泊位比停船位高 **0.30 m**。差值本身就少了 0.113 m，不是纯粹把整栋抬高能同时满足的。
要么改 `tunnel_floor_03`/`water_building_005` 组件里 `Landing_main` 与 `BoatPark` 的局部相对高度，
要么接受「泊位 +0.45 / 停船位 +0.26」并改断言口径——后者等于放宽验收，不建议。

### formal-facility-berths（97 checks / 2 failures）

| 失败 | 数据 |
|---|---|
| `neon_garden_quarter/main` | stand (111.97, -7.36, 8.97) / park (109.17, -7.36, 8.93)，相距 2.80 m |
| `rooftop_arcade/main` | stand (52.62, -9.30, 46.96) / park (41.32, -10.09, 41.33)，相距 **12.80 m** |

两者都是「请把船靠近栈桥」。`rooftop_arcade` 的停船位离落点 12.8 m，明显超出交接判定范围，
是这次重摆（实测位从 (181.99, -6.84, 199.23) 移到 (54.94, -10.40, 50.51)）之后出现的新问题。

## 需要你决定的三件事

1. **tunnel_floor_03 是沉在水下还是有意？** 若属手误，把原点 Y 抬回约 1.04、缩放归 1；
   若是有意（例如做成水下入口），则 8 条断言要按新玩法重写，而不是让它一直红着。
2. **005 泊位与停船位的高差**：改资产里的局部相对高度（0.187 → 0.30），还是改验收口径。
   前者要重导 `water_building_005` 的 dock 组件，后者等于降低标准。
3. **rooftop_arcade 的 12.8 m 落差**：重摆后它的 `BoatPark` 与落点脱节，需要重新对齐。

## 本轮已确认通过的部分

| 套件 | 结果 |
|---|---|
| `modules` | PASS（规则专项） |
| `room-decoration` | 95 checks / 0 failures |
| `visual-room-decoration` | 99 checks / 0 failures（真实渲染，3 张 PNG） |
| `room-decoration-restart` | 9 checks / 0 failures |
| `formal-facility-berths` | 97 checks / **2 failures**（见上） |
| `town-tunnel-03` | 39 checks / **8 failures**（见上） |
| `water-building-005-access` | **4 failures**（见上） |

`SEA-ROOM` 的三个套件与文档里的 95/99/9 三个数字一致，已据此提交文档（commit `2f683ffc`）。

## 同日完成的 P1 机械项（commit `d18ad498`）

| 项 | 内容 | 结果 |
|---|---|---|
| 过期口径 | 工程管理规范「31 项功能」→ 47；检查名清单删掉已不存在的 `surface`、`selftest`；删掉「只有 selftest 允许一次坏 JSON」的失效豁免说明；台账末尾「6 个结构」→ 51 | 契约 53 → 51 |
| 技能收敛 | `sea-blender-scene-standard` 从镜像提升进真源并入库；镜像里 3 个 `resources/palettes` 副本按真源 SKILL.md 明文规则删除（公共色板唯一位置是 `art_source/shared/palettes/`，三者与工程内文件逐字节相同） | `sync_project_skills.py --check` 0 差异（10 技能） |
| 条款行对齐 | asset spec 补 9 条（R67、R95–R101、R107）；resident spec 补 2 条（R26/R27）；账本不改 | 条款行不一致 2 → 0 |

契约检查现余 **51 issues，全部为证据断链**（`sea-work/verification` 被清空），属 P1 另两项，
需要先定「证据保留策略」再动，避免把历史结论一起删掉。
