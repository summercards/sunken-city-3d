# 海上整屋 Blender 制作与验收工具

2026-12-26 · [制作手册](../standards/海上整屋制作流程.md) · [六地域蓝图](../features/building/spec.md#blueprint-cultures-building) · [建造账本](../features/building/ledger.md)

项目 Skill `$sea-blender-house` 位于 `.agents/skills/sea-blender-house/`。手册按拆件建模与图集、装配动画与视觉验收、阻挡制作与通行验证三步组织。设计中心从「规范与专题」进入。既有制作技能及海心四合院源文件保持原状。此项没有接入 Godot，也没有修改图纸 ID、解锁方式或施工期数。

## 样例复验

使用 Blender 5.3 的独立后台进程读取工程外 `sea-work/tang_courtyard_blender_20261224/tang_courtyard_house_v1.blend`。对比运行前后文件 SHA-256，一致。手册插图来自 `cultures-20261224/06_build_tang_hall.jpg`、`tang_courtyard_atlas_1024.png` 与 `anim_6frames_sheet.jpg`，均为历史样例。

| 试验 | 实测 |
|---|---|
| 主楼、动画、四图与 4 × 4 UV 格 | 结构 105、室内 23、户外 27。共 155 件，全部检测到运动，首帧 0 件、末帧 155 件。颜色图、法线、金属度、粗糙度尺寸及连接符合示例。无跨格。 |
| 同一工程要求额外 10 px 内缩 | 按预期返回 2。27 个网格数据块共 517 个面未达指定边距。报告提供示例面索引。 |
| 只选第五期静态陈列 | 同为 155 件，运动数 0。按预期返回 2，未误判成建造动画。 |
| 指定不存在的集合 | 按预期返回 2，列出缺失的集合名称。 |
| 用 512 px 条件检查 1024 px 贴图 | 按预期返回 2，列出不匹配的材质与通道。 |
| 同时选主集合和子集合 | 去重后仍为 155 件。 |

**需要人工复核的旧工程现象**　30 fps、1–260 帧。阶段标记在 4、52、94、146、202 帧。完工标记在 252 帧，最后一次主件变化在 254 帧，之后保持 6 帧。05 陈列组允许参与渲染，需逐镜检查是否入画。以上结果只说明工具能够检出风险，此次未修模型。留边不足无法单独证明有闪面，几何、通行、材质观感和全片构图仍需单独验收。

检查报告保存在工程外 `sea-work/sea-blender-house-skill-20261226/`，包括 `full.json`、`padding.json`、`static.json`、`absent.json`、`badsize.json` 和 `overlap.json`。仓库全量合同检查在本次修改前已报告四个 QUICKTOOLS UI 源文件哈希不符，未改相关账本或哈希。

## 三步制作与阻挡检查

原 01–04 合为第一步，原 05–08 合为第二步，第三步单独制作和验收阻挡。随技能附 `assets/collision-parts.csv` 和 `assets/collision-checklist.csv`。第二步的 `audit_house.py` 检查视觉资产与动画，不签署游戏碰撞。

**取值来源**　`godot/src/avatar/avatar_dimensions.gd`、`player/character_motor.gd`（相对 `godot/src/`）、`godot/scenes/main.tscn`、`godot/scenes/buildables/kit/`、`godot/assets/data/{building_kit,building_kit_5m,cottage_kit}.json`。阻挡与可走范围见 `godot/src/building/` 中的 `building_space.gd`、`assembly_surfaces.gd`、`building_world.gd` 及 `kit_visual.gd`。围地与交付见 `building_service.gd`、`survey_boundary.gd`，上岸见 `godot/src/navigation/berth_transfer.gd`。

**隔离复验**　通过 `scripts/run_verification.py` 在 Godot 4.7.2 复核已有项目。全部为无窗口运行。每组报告在工程外 `sea-work/verification/` 对应目录的 `report.json`。

| 目录 | 通过的专项与检查数，均退出 0 | 另列结果 |
|---|---|---|
| `20261226-185719-sea-house-collision-v2-ad4707` | building-5m-rules 453、building-construction 2366、building-estate 283、building-demolition 34 | building-surfaces 在 test_building_surfaces.gd 第 112 行访问当前控制器没有的 pending，超时 124。kit-safety 110 项中失败 2 项，码头用例缺少合法安装条件，且仍断言 32 件，退出 1 |
| `20261226-185841-sea-house-contact-v2-45a7e7` | home-projects 58、sunroom-surface-collision 49、formal-facility-berths 106 | 检查现有家园、阳光房与泊位 |
| `20261226-190129-sea-house-walk-v2-f78de5` | workshop-dock 85、building-5m-experience 637 | 另测专用码头、拼缝、并排梯和连续梯。保留前两项失败记录 |

**适用边界**　四合院未接入游戏。Blender 5.3 只读检查 v1 末帧的两段楼梯，11 级沿 +Y 至 4.70 m，10 级沿 −X 至 7.90 m。按 `build_v4_master.py` 的标称高差和进深算出的直坡分别约 48.69°、48.31°。待接入前调整和实走，不能将现有五米套件的通过结果套给四合院。
