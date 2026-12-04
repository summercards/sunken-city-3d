# 隧道楼层区01一楼地砖与下层墙体修补

归 SEA-WORLD-R69、SEA-ASSET-R100。参考图中一楼高架下的地砖缺口已封补，保留 v006 原有地砖，并在外圈增补大小错落的地砖。补砖带有轻微旋转和小幅下坍，保持与原一楼铺面同一层级的视觉关系。左右楼房与后塔的下层墙体在 `Submerged/LowerWalls` 重新对位。

补件全部放在 `Submerged` 观赏子树，不新增角色或船只碰撞。主场景当前用户手摆变换保持不变，二楼铁轨水线由根节点标高补偿维持。

## 实测

| 检查 | 结果 | 退出码 |
|---|---:|---:|
| 隔离 Godot 重新导入 | PASS | 0 |
| `town-tunnel` | 34／0 | 0 |
| `visual-town-tunnel` | 37／0 | 0 |
| `formal-facility-berths` | 97／0 | 0 |
| `water-layer` | 2100／0 | 0 |
| 摆位台账 | 43／0 | 0 |

证据目录为 `sea-work/verification/20261124-231958-tunnel_floor_lower_repairs_v2-bcfc4f/`。Blender MCP 直连当前未启用，本轮沿用已验 v006 Blender 组件和 GLB，未覆盖源文件。
