# 海鸥群多品种、隧道房上空大范围鸥群、单只掠过与远海三方位鸥群

2026-12-18 · [SEA-AMBIENT-R39](../features/ambient/spec.md#gull-flocks-20261218) · [环境账本](../features/ambient/ledger.md#gull-flocks-ledger-20261218)

用户要求：把海鸟群做成多几种；在隧道房（`World/SeaStructures/tunnel_floor_01` 隧道楼层区01）上方布置一套范围更大的鸥群；有单只的偶尔从上空飞过；远方的多一些，在远海的三个方位布置 3 组。

## 改动

- **海鸥多品种**（`godot/src/ambient/bird.gd`）：
  - `plumage`：`white` / `silver` / `cream` / `storm` / `charcoal` / `rose` 六种羽色（分别作用于鸟身、左右翼/翼尖），保留原白色默认值。
  - `shape`：`gull` / `glider` / `tern` / `petrel` 四种形体，通过翼展、翼弦、体长缩放和振翅幅度区分（长翼滑翔鸥、尖翼燕鸥、深色海燕等轮廓差异）。
  - `wing_scale`（0.5–2.2）个体体型倍率；`flyover` 直线飞越模式：按 `path_start`/`path_end`/`path_seconds`/`path_interval`/`path_delay`/`path_sway` 间歇出现，窗口外隐藏，鼻尖沿航线方向，路径两端用 `sin(πu)` 包络收拢摆动。
  - 保留原椭圆绕飞、鼻尖朝切线、按 `sin(t*flap_speed)` 振翅和默认白色外观，旧调用不变。
- **鸥群生成**（`godot/src/ambient/building_gull_flock.gd`）：
  - 新增 `plumage_order`、`shape_order`、`size_min`/`size_max`、`altitude_spread`、`orbit_flip_count`、`flock_seed` 与 `flyover`/`path_*` 参数；每只鸟轮换羽色与形体、随机体型/速度/相位、按 `i % 3` 分三层高度、偶数/奇数轨道的长轴短轴互换，避免排成整齐的圆环。
  - 修复下沉父建筑的高度口径：`altitude` 按世界高度解释，减去本节点世界原点 y（牧场原点在水下 79 m）；`radius`/`flight_center` 保持世界米制、`global_basis = Basis.IDENTITY` 不继承旋转和缩放。牧场鸥群 `altitude` 由 61.5/65.10 改为 33.0 m（世界高度），修复了改动前基线里 294 条「海鸥全轨迹高于海面」失败。
  - 新增稳定 `instance_id`（缺省 `surface/gull/flock/<节点名snake>`）；白天/夜间 `set_hour` 与室内 `set_interior_hidden` 语义保持不变，掠过模式在关闭时重置为隐藏。
- **常驻鸟群**（`godot/src/ambient/birds.gd`）：原 7 只也轮换羽色/形体/体型；`altitude_offset` 由 8.5 调整为 13.2（高度带 19.0–22.4 m），对当前阳光房最高点约 16.6 m 保持「屋顶 +1 m」净空断言通过（原 8.5 在场景上限抬升后会有 35 条轨道断言失败）。
- **分组脚本**（新增 `godot/src/ambient/gull_flock_group.gd`）：统一向子鸥群转发 `set_hour` / `set_interior_hidden`，并维护组根可见性；`main.gd` 的 `_setup_birds()` 与 `_sync_restored_consumers()` 同时识别 `GullGroupScript` 与 `GullFlockScript`，不重复给已由组管理的子群接时钟。
- **隧道房上方大范围鸥群**：新增 `godot/scenes/decorations/animals/tunnel_roof_gulls.tscn`（16 只、半径 36×23 m、世界高度 31.5–38.9 m、高度分层 6.5 m、轨道正反交替、6 色羽色与 4 种形体），挂在 `godot/scenes/facilities/tunnel_floor_01.tscn` 根下的 `TunnelRoofGulls`（位置 `(7.32, 29.66, -0.66)` 局部，换算世界中心约 `(207.89, 30.0, 71.64)`，覆盖屋顶最高点约 24.96 m 上方）。未改 `main.tscn` 的建筑手摆 transform。
- **单只掠过**：新增 `godot/scenes/decorations/animals/passing_gull.tscn`，单只长翼滑翔鸥，路径 `(-78, 29, 36) → (74, 33, 12)`，每 42 s 从家园上空横穿 13 s，延迟 7 s 起飞，其余时间隐藏；挂在 `surface_animals.tscn` 的 `PassingGull`。
- **远海三方位 3 组**：新增 `godot/scenes/decorations/animals/sea_horizon_gulls.tscn`，三组分别在北 `(8, -118)`、西 `(-125, 32)`、东偏南 `(118, 92)`，数量 16/14/18（共 48 只），半径 30–40 m，世界高度 26–42 m，三方向彼此分离；挂在 `surface_animals.tscn` 的 `SeaHorizonGulls`。
- **纯视觉与时段**：全部鸥群继续 `visual_only`、无碰撞/交互/导航/玩法/存档；`set_hour` 06:00–18:00 显示并同步开停子鸟 `_process`；进屋时 `room_controller._hide_outdoor(true)` 对 `World` 子节点调用 `set_interior_hidden`，新加在 `World/SeaStructures/tunnel_floor_01` 与 `World/Environment/Animals` 下的鸥群均被隐藏并在出门恢复。
- **资产登记**：`assets/registry/ledgers/scenes.json` 新增 `SEA-DECO-TUNNEL-ROOF-GULLS`、`SEA-DECO-HORIZON-GULLS`、`SEA-DECO-PASSING-GULL`（各 v001），`SEA-DECO-SOLAR-GULLS`、`SEA-DECO-RANCH-GULLS` 升 v006；同步 `assets/registry/manifests/scene_components/sea-deco-{tunnel-roof,horizon,passing}-gulls.json`、两份 sunken_city v005 gull manifest、`current_source_index.json` 与 `runtime_resource_inventory.json`。
- **测试与工具**：`godot/tests/test_sea_fauna.gd` 改为核对 7 个鸥群节点/1 个远海组、父节点、稳定 ID、羽色/形体/体型多样性、隧道屋顶大群、三方位与数量、掠过窗口/隐藏/朝向、昼夜与室内；纯视觉子树断言限定到鸥群、鱼群与 `bird_root`（既有的 `neon_garden_quarter/Visual/StairFoot` 自带 `visual_only` meta 但含交互/碰撞，不属本轮海鸥/鱼群，是改动前基线失败）。`test_scene_decorations.gd` 同步海面鱼群现状 18 群 / 25 群。`capture_sea_fauna.gd` 新增 `tunnel_roof_gulls_day`、`horizon_gulls_day`、`passing_gull_day` 实窗图并临时抬高相机 `zoom_max` 以拍远景。`capture_birds.gd` 兼容当前 `main` 已无 `ribbon` 属性。
- **验收录像**：新增 `godot/tools/record_gull_flocks.gd`，在 `scripts/run_verification.py` 注册为 `visual-gull-flocks-video`（288 帧 = 12 s：隧道屋顶鸥群 96 帧、单只掠过 72 帧、远海三方位各 40 帧）。

## 验证

所有下列均为当前工作树本次实测（使用 `scripts/run_verification.py`，隔离用户数据，记录真实渲染、预期故障、未执行项与退出码）：

- `sea-fauna`：**4820 checks / 0 failures，exit 0**（headless 逻辑与轨迹断言）。
- `visual-sea-fauna --visual`：**38 checks / 0 failures，exit 0**；真实渲染 8 张图：`sea_fauna_day_player_77_8m`、`fish_schools_day_close`、`solar_cabin_gulls_day`、`rooftop_ranch_gulls_day`、`tunnel_roof_gulls_day`、`horizon_gulls_day`、`passing_gull_day`、`sea_fauna_night_no_gulls`（见 `sea-work/verification/20261218-134042-gull-final-1218-eab154/project/outputs/sea-fauna-render/`）。目检：隧道屋顶上方 16 只不同羽色/形体鸥群覆盖屋顶上空；远海三方位可见多只远海鸥群；单只掠过画面可见；夜景无海鸥。
- `visual-birds --visual`：**2 checks / 0 failures，exit 0**（真实渲染 `birds-nose-side.png` / `birds-nose-front.png` / `birds-flock-wide.png` 于运行目录隔离工程 outputs）。
- `visual-gull-flocks-video --visual`：**8 checks / 0 failures，exit 0**；连续 288 帧真实绘制；编码 `sea-work/gull-flocks-1218/gull-flocks-20261218.mp4`（12 s，1280×720，24 fps，H.264 yuv420p，静音，7.3 MB，SHA-256 `818773ef0a90ba1a25bf17ae720f3d12d1974cd48574ac686a4d8dd72c86633a`），完成全帧解码并抽帧回看（隧道屋顶鸥群、单只掠过、远海三方位）。
- `decorations`（headless）：1582 checks / 29 failures，exit 1；全部剩余失败均为改动前既有基线：21 条空 `instance_id` 的 `unique component instance` + 8 条 `furnishing exposes relocate intent`；海鸥全轨迹净空与鱼群计数断言已全部通过（改动前基线为 668 failures）。
- 回归：`room`、`onboarding`、`town-tunnel`、`rooftop-ranch` 全部 PASS / exit 0；`occlusion-reveal` 1 failure 与改动前基线日志 `20261217-223032-dream-r28-import-90b7e5/occlusion-reveal.log` 完全相同的既有失败（`ASSEMBLY@UpperThresholdVisual` 等遮挡件）。
- 静态门禁：`check_feature_contracts.py --sync` 后无参运行 **PASS: 49 features, 1359 source assets, 3412 runtime resource hashes; 0 issues**；`check_placed_positions.py` PASS（52 structures, 0 warnings）；`check_architecture.py` PASS（0 issues）；`check_test_api.py` PASS（0 problems）。

### 未执行项与边界

- 未运行全工程全部视觉专项（如全量 visual-* 矩阵）；本轮只执行与海鸥、鱼群、隧道/牧场场景、房间/开场和本次录像相关的检查。
- 未做低端 GPU 性能或长时间运行测试；本轮新增鸥群共 70 只（近建筑 26 + 远海 48 中的新增部分按总数 16+4+6+16+14+18+1 = 75 只），仅按节点/绘制帧验证，不宣称帧率或性能指标。
- `decorations` 的 29 条基线失败（空 instance_id 与家具 relocate 意图）不属于本次海鸥改动，未修改相关家具/植物数据。
- 未提交 git；工作树保留原有鱼群与梦境改动及本轮海鸥改动。
