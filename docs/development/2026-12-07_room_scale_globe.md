# 2026-12-07 · 房间陈设与海底同尺寸、地球仪可转

[主设计](../../GDD_V1.0.md#sea-keepsake) · [收藏品规范](../features/keepsakes/spec.md) · [房间规范](../features/room/spec.md)

## 为什么改

用户提出两点：同一件收藏品在海底和在房间里必须一样大，否则摆出来像玩具；地球仪互动时球应该滚动。

改前：家园海底按 `home_span_m` 等比放大，房间预览与提交却用原模型（地球仪只有 37 cm 高），同一件东西出现三种尺寸。地球仪在 GLB 里只有 `globe_Matte` 与 `globe_Metal` 两个合批网格，球体和底座粘在同一网格，无法只转球。

## 房间与海底同一尺寸

- 新增唯一入口 `ItemDB.collectible_display_span(id)`：取 `max(1.70, dive.home_span_m)`，与 `DiveKeepsakes` 的口径一致。家园海底、装饰预览、确认实体、读档恢复四处共用它，`dive_keepsakes` 也改为调用同一函数，避免两处各写一遍 1.70。
- 放大后的真实包络参与承托、越界、叠放与门口通路判定（沿用 `room_decoration_placement` 的原查询）。矮柜台面（世界约 0.63 × 0.99 m）装不下 1.7 m 以上的摆件，因此现在会明确提示「摆件要完整放在矮柜台面内，可改放地面」，不静默缩小、不改放到别处、不扣库存。
- 手持、其他海域和玩家主动丢出物仍用原模型；品相、库存、UID 与 `keepsakes.land` 形状不变。
- 旧档按当前尺寸重建，位置与朝向保持。收藏品不与角色碰撞层相交（角色掩码只有 256/8192），放大后不会卡住玩家；若与家具视觉重叠，玩家仍可在装饰模式明确收回。

## 地球仪 v002：球体独立

以 `scripts/collectibles.py prepare keepsake_globe --version v002` 在工程外建立候选，复用 v001 源，不重建造型：

- 源里「海洋与大陆拼格」单独成一组，导出为 `globe_Rotor_Matte`；底座、承托柱、镶边、双极轴销留在 `globe_Matte`，半环留在 `globe_Metal`。三角面仍为 1944，整体包络与 v001 完全一致（26.8 × 37.4 × 24.4 cm）。
- 包装新增 `metadata/rotor_node`、`metadata/rotor_center_m`、`metadata/rotor_axis`。球心由该网格顶点包围盒求得（Godot 局部 `(0.01219, 0.228, 0)`），轴向取生成脚本里的 `.32 rad` 倾角 `(sin, cos, 0)`。
- 制作总控新增转子契约：`rotor` 声明 `object / node / center_m / axis_m / base_bounds_m`；`glb_contract` 允许一个额外的 `<model>_Rotor_<Role>` 节点，并对 72 个角度做扫掠，要求不超出整体原包络（1 mm 容差）。Blender 导出器在导出时核对球心与工作单一致（1 mm）。
- 运行时 `KeepsakeBody` 把转子元数据复制到刚体，`spin(angle)` 只改球体网格的变换：`T = Basis(axis, angle)`，平移补偿到 `center - T*center`，球心不动、底座与刚体姿态不动。
- 房间内「转动地球仪」由既有使用入口触发（`room_use` → `spin_globe`），Tween 一圈 1.25 s 后归零；关闭柔和动画时直接设最终姿态。破损款与其它没有转子元数据的收藏品不出现入口。

## 验证

| 入口 | 结果 | 覆盖 |
|---|---|---|
| `collectibles.py check` | 退出 0 | 20 件全表、转子节点与球心、72 步扫掠包络、包装、SHA-256 |
| `room-decoration` | 99/0，退出 0 | 实体最长边等于配置的展示尺寸、柜面拒绝并保留库存、第二件落在地板指定点、F5 与读档同尺寸 |
| `room-decoration-restart` | 9/0，退出 0 | 冷启动恢复两件同尺寸陈设 |
| `keepsakes` | 659/0，退出 0 | 球体、底座、半环三网格独立；只有球体转动、绕登记球心、刚体不动；破损无入口；原闹钟两入口回归 |
| `home-seabed-keepsakes` | 551/0，退出 0 | 家园海底仍按同一尺寸放大 |

| `visual-room-decoration` | 99/0，退出 0 | Metal 实窗 3 张；放大后的双耳杯与角色同框，预览贴地、读档后两件同尺寸 |
| `visual-keepsakes` | 659/0，退出 0 | 实窗 5 张；含房间陈列与手持、潜水回归 |
| 地球仪转动取景 | 退出 0 | 正式主场景里 span=2.25、底座静止、球心位移 0.000000；`globe-spin-before/after` 两帧大陆位置明显变化、半环与底座不动 |

证据目录：`sea-work/verification/20261207-120627-room-scale-globe-2-10d754/`、`.../20261207-121435-rotor-check-2-71d77b/`、`.../20261207-120827-rotor-and-scale-0a2467/`、`.../20261207-121720-room-scale-visual-d71ee5/`、`.../20261207-122927-globe-spin-3-4830fc/`。全部隔离 `user://`，未读写玩家存档。成品图在 `sea-work/outputs/collectibles/`。全仓契约只剩本轮之前已有的 `godot/scenes/main.tscn` 指纹差异。

## 边界

- 矮柜台面对收藏品实际已不可用（放大后装不下），这是尺寸统一的结果，不是缺陷；界面给出改放地面的提示。
- 旧档不迁移尺寸字段：同一位置重建为当前尺寸，若与家具重叠不会自动挪位。
- 未做：球体惯性与手柄转轮、转动音效、其他收藏品的可动部件、跨平台实拍。v001 资源保留，可回滚。
