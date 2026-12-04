# 隧道楼层区01独立装配

归 SEA-WORLD-R67、SEA-ASSET-R99、SEA-SAVE-R27。小镇按海面规划范围管理。隧道楼层区01的 v006 建筑场景直接挂在 Main 的 `World/SeaStructures` 下，沿用原世界变换，由建筑登记二楼步道和木码头。旧浮岛白盒保留为规划参考。摆位以主场景为准。[独立建筑场景](../../godot/scenes/facilities/tunnel_floor_01.tscn) · [摆位台账](../features/world/placed_positions.md)。

复用 v006 的 65 份 GLB 和 415 个场景组件。铁轨位于二楼水线，码头甲板高出水面约 0.30 米。一楼街道、路灯和更深残街归水下观赏，布置最深约 15 米。游戏默认展示完工态，保留 8.5 秒逐件落装动画。

## 运行验证

| 检查 | 断言（通过／失败） | 退出码 |
|---|---|---|
| Godot 隔离重新导入 | 导入成功 | 0 |
| 设施专项 `town-tunnel` | 30／0 | 0 |
| 实窗 `visual-town-tunnel` | 33／0 | 0 |
| 正式泊位 `formal-facility-berths` | 97／0 | 0 |
| 水层 `water-layer` | 2100／0 | 0 |
| 摆位台账 | 43／0 | 0 |
| 通用存档边界 `save-boundaries` | 162／6 | 1 |

- 正式泊位覆盖船只直进净空、上下船和组件跟随。设施专项覆盖现有二楼路线、落装动画和两种旧 `town` 档恢复。原隧道泊位继续使用原船位及角色落脚位。旧小镇白盒岸上档恢复到存档船位的船上。
- 真实渲染见工程外 `sea-work/verification/20261124-191633-tunnel_independent_import-a22634/project/outputs/town_tunnel/` 下的 `tunnel.png`、`rail_and_dock.png`、`submerged.png`。同次运行报告在该验证目录的 `report.json`。
- 通用存档边界有六项旧格式断言失败。同一场景用改前的存档代码对照，六项失败一致。修改后日志在 `20261124-191431-tunnel_independent-e2f87e`，对照日志在 `20261124-191633-tunnel_save_baseline-82027a`。
- 全库功能契约同步和正式校验均退出 1，分别报 617 和 618 项既有问题，摘要同步未写入。正式校验从改前 622 项降到 618 项，消除了区块索引和三个资源哈希报错，逐条对照无新增报错。对照日志与隔离导入报告归在同一目录。
- 本次范围为 Godot 装配与旧档衔接。Blender 源重导出、玩家自由潜水往返及性能压测未执行。商业参考授权沿用资产账本的待核验状态。
