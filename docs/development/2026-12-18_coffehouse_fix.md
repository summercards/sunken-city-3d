# 海上咖啡屋 · 咖啡师尺度与移除顶部布幔（第九轮，2026-12-18）

2026-12-18 · 承接 [SEA-WORLD-R105](../features/world/spec.md#coffehouse-runtime-fix-20261218)、[SEA-RESIDENT-R44](../features/resident/spec.md#coffehouse-barista-scale-20261218)、[SEA-AMBIENT-R41](../features/ambient/spec.md#coffehouse-breeze-canopy-20261218)、[SEA-ASSET-R115](../features/asset/spec.md#coffehouse-runtime-remove-20261218)。

用户反馈原话：「咖啡店的npc为什么这么大。 还有上面的布帘太档了。拿掉吧。」

## 原因与改动

1. **阿汐过大**：用户在 `godot/scenes/main.tscn` 手摆时把 `World/SeaStructures/coffehouse` 整体放大到 1.435 倍；咖啡师 `Barista` 挂在 `BaristaStand` 下，继承父级缩放，实测世界缩放 1.435、可视身高约 2.86 m，玩家约 1.99 m。
   - `godot/src/npc/coffehouse_barista.gd` 在 `bind()` 调用 `configure(PROFILE)` 之前先执行 `_fit_world_scale()`：读取父级 `global_transform.basis.get_scale()`，将自身局部缩放设为倒数（1/1.435 ≈ 0.6969），使阿汐世界缩放回到 1.0、身高约 2.0 m，与玩家和七位居民一致。项目胶囊在世界空间恢复为 1.0 倍；不改设施、座位、对白、工作路线和存档格式。
2. **顶部布幔**：确认是屋顶木架上的 `pergola_canopy_018`（资产名「布幔」，Pergola Canopy），由 `pergola_canopy.tscn` 提供的两道米白布面；用户要求拿掉。
   - 正式总成 `godot/scenes/facilities/coffehouse.tscn` 删除该实例节点及 `ext_resource` 引用，`metadata/instance_count` 由 64 改为 63。
   - `godot/scenes/components/surface_collision/coffehouse_layout.json` 同步移除 `pergola_canopy_018` 并新增 `runtime_removed_instances`。
   - `godot/src/ambient/coffehouse_breeze.gd` 移除对已不存在布幔的两条 `_flex` 绑定，避免启动时对缺失节点报错。
   - `art_source/scenes/coffehouse/v003/component_plan.json` 在 `runtime_revision` 记录 `removed_instances` 与原因；`asset_manifest.json` 更新 `plan` 哈希；重新生成 `runtime_export_manifest.json`（`runtime_scene.instance_count` 63、`source_instance_count` 64、`runtime_removed_instances`）。`tools/blender/coffehouse/make_runtime_manifest.py` 与 `tools/build_coffehouse_scene.py` 支持运行移除清单，并补齐 `from __future__ import annotations` 以适配本机 Python 3.9。
   - 资产源、50 个组件 GLB、v002/v003 历史、`SEA-SCENE-CFH-PERGOLA-CANOPY` 登记行全部保留，可随时恢复；`main.tscn` 用户手摆变换与 `zones.json` 未改。

## 验证

全部验证经 `scripts/run_verification.py` 在隔离工程与隔离用户数据下执行（Godot 4.7.2，Metal Forward+ 实窗用于视觉项）：

| 检查 | 结果 | 退出码 |
|---|---|---:|
| `coffehouse-import` | 0 错误；50 组件、880 表面、源 64 / 运行 63 实例、船壳换色 15 网格 | 0 |
| `coffehouse-scene` | 203/0；实例数 63 且布幔不存在，其余结构/行走/坡道/阻挡/泊位/风动检查通过 | 0 |
| `coffehouse-blocking` | 93/0；布幔不在正式场景，船体、踏台、泊位交接通过 | 0 |
| `coffehouse-main` | 33/0；正式 Main 装配、手摆变换、泊位与导航通过 | 0 |
| `coffehouse-gameplay` | 167/0；新增「阿汐世界缩放为 1.0 且与玩家同尺度」「顶部布幔已移除」；工作、入座、对白、存读档回归通过 | 0 |
| `formal-facility-berths` | 106/0；正式设施泊位回归 | 0 |
| `visual-coffehouse` | 60/0；Metal Forward+ 实窗 17 张 1280×720 图 + 三段各 96 帧风动镜头 | 0 |

证据目录：

- 逻辑与回归：`sea-work/verification/20261218-233529-cfh-final1-f1e43f/`、`20261218-233555-cfh-final1-play-ab9ef1/`、`20261218-233731-cfh-final1-berths-0d2f12/`
- 实窗图与帧序列：`sea-work/verification/20261218-233802-cfh-final1-visual-9ec10e/project/outputs/coffehouse/`（`01_overview.png`–`17_roof_breeze_b.png`、`breeze_bow/`、`breeze_bar/`、`breeze_roof/`）
- 验收视频：`sea-work/coffehouse-fix-1218/coffehouse-fix-20261218.mp4`（1280×720、24 fps、12 s、H.264 yuv420p、842,601 bytes、SHA-256 `fe75ca3a195f4e37fa3ba44bb7aea592956e171eedf15ac1e5acbeaa0e308f54`；完整解码退出 0，抽帧回看吧台阿汐、船头与屋顶无布幔木架）。

抽帧核对：`07_seated.png`、`08_barista_dialogue.png`、`09_barista_at_work.png` 与 `breeze_bar/frame_0000.png` 中阿汐与吧凳、玩家同尺度；`05_roof_garden.png`、`16_roof_breeze_a.png`、`17_roof_breeze_b.png` 与 `breeze_roof/frame_0000.png` 中屋顶木架上方没有白色布幔，木架结构保留。

静态门禁：`check_placed_positions.py` 52 结构 0 失败/0 警告（`main.tscn` 手摆值未改）；`check_architecture.py` 0 issues；`check_test_api.py` 0 problems。`check_feature_contracts.py` 已确认本次 9 个运行文件登记、4 个功能条款与 GDD 条目无报错；当前工作区仍报告 `godot/src/ui/hud.gd`、`godot/src/goals/journey_progress.gd` 两处其他并行改动的运行哈希漂移，以及因该漂移未能 `--sync` 的派生 `feature_index` 过期，不属本轮改动，未刷新或覆盖。运行资源库存按本次工作树字节更新 9 条并追加 `runtime_verified_coffehouse_fix_20261218` 组。

## 未执行项与边界

- 未运行全工程所有视觉专项、跨平台和低端性能测试；本轮仅执行咖啡屋六项专项、正式泊位回归与对应实窗录制。
- 未变动 `main.tscn` 用户手摆变换、碰撞 `.scn`、`zones.json`、参考图授权与美术终审状态。
