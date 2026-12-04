# 隧道楼层区01轨道返程小楼梯

归 SEA-WORLD-R70、SEA-ASSET-R101。现有跨轨踏板两端各接一段四级木面石底小楼梯。建筑局部高差 0.647 米，主场景放大后约 0.78 米。楼梯连续斜面与实际轨道槽和木踏板搭接，只提供角色碰撞。轨道槽沿既有混凝土实体登记走面。两个楼梯实例随 `construction` 时间线落下并归位。

Blender 直连服务未运行，使用 Blender 本机后台制作并重开独立 v007 源，由单独保存的优化副本导出。源有八个网格和活动 `PaletteUV`，运行 GLB 有 1,504 个三角面并在 Godot 导入时绑定共享色板。[Blender 源](../../art_source/scenes/tunnel_floor_01/v007/component_packages/rail_access_stair/rail_access_stair.blend) · [独立楼梯](../../godot/scenes/components/facilities/tunnel_floor_01/v007/rail_access_stair.tscn)。

| 验证 | 通过／失败 | 退出码 |
|---|---|---|
| Blender 源重开及导出 | 通过 | 0 |
| Godot 隔离重新导入 | 通过 | 0 |
| `town-tunnel` | 49／0 | 0 |
| `visual-town-tunnel` | 53／0 | 0 |
| `formal-facility-berths` | 97／0 | 0 |
| `water-layer` | 2100／0 | 0 |

角色测试从轨道槽的两段低位地面开始，通过正式行走控制器驱动胶囊，分别上梯、到东侧步道、下梯回到轨道。专项同时检查两条导航路线和落装终点。实窗四图和报告在工程外 `sea-work/verification/20261125-133203-tunnel_rail_stairs-e06342/`，楼梯近景为 `project/outputs/town_tunnel/rail_access_stairs.png`。专项无预期故障。手柄和潜水无专项重跑。

摆位校验退出 1，仍报浮店与普通建筑 001 的两项既有台账偏差。隧道楼层区01摆位通过，主场景文件哈希与本轮改前相同。全库契约同步与常规检查均退出 1，分别报告 617 和 618 项既有问题，摘要同步未写入。本轮新增资源和条款未引入新报错。
