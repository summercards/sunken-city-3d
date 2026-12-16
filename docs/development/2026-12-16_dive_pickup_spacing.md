# 海底拾取点分区与入水实录

2026-12-16 · 基线 `8851844a` 加本次工作区 · [潜水 R146](../features/dive/spec.md#pickup-spacing) · [收藏品 R23](../features/keepsakes/spec.md#pickup-spacing) · [交付录像 R06](../features/quality/spec.md#2026-12-16-功能交付录像) · [入水光学](2026-12-16_underwater_entry_surface_optics.md)

家园原有 37 处固定点，最挤的 16×16 米内有 7 处。调整后保留全部 37 处，固定点峰值降为 2；再放入本次实测的 9 件每日收藏品，峰值仍是 2。[播放本次实机验收视频](../../../sea-work/deliveries/2026-12-16/Dive-Pickups.mp4)。

## 分区和摆位

- 同一张独立图按水平 X/Z 算，跨层、跨格一起计数。任意与地图轴平行的 16×16 米方区（含边界）最多两处，任意两处至少相隔 6 米。6 米大于两倍 2.6 米收藏品拾取距离；16 米能拆开家园密集点，又能保留旧图箱位。不改海面 50 米选图格。
- 家园有 20 件定点收藏品、6 处材料、6 个补给箱、4 处供氧裂缝、1 个声贝宝箱。三枚声贝引向同一箱，奖励数量不重复计点。重排 12 件收藏品、3 堆泥土和 4 个补给箱。收藏品仍分 6/6/8 三组编辑，8 件有指定室内承托、12 件在街面。旧九图保留 23 个箱及原 ID。未改奖励、品相、模型、交互距离、库存、存档格式或玩家手摆建筑。
- `DiveSession` 先向材料、远征或旧图查询固定位置，交给该潜次的 `DiveKeepsakes`；定点收藏品按场景标记加入。`dive_pickup_spacing.gd` 只保存本图临时预留，用向下取整的网格查邻近九格。候选与任意两邻点的 X、Z 跨度都不超过 16 米才构成三点同区；分处两端、不能同框的邻点不会误挡中间位置。
- 固定位置不会因已收取或开启而释放。每日槽沿用原地图、日期、槽序和独立随机流，先检间距，再验承托、站位与净空；14 次均不合适可空槽。当天已取的槽仍先算出位置并预留，不再生成实物。不对游动生物、临时渔获、玩家抛出物、包裹丢弃物计数，不以分区为由移动或删除玩家落物。

## 实测与修正

所有游戏检查都通过 `scripts/run_verification.py` 在 Autoload 前隔离用户数据。以下批次在工程外 `sea-work/verification/`，各有 `report.json`、单项日志及 `project/outputs/`。摆位为当次快照，后续以正式场景和运行时位置复测，不将坐标写成验收常量。

1. `20261216-155920-dive-pickup-support-survey-cb7197` 对大量候选逐一做完整胶囊往返，240 秒超时，进程 124、runner 1。改成先筛支撑与净空、再对入选位置验完整路线。`20261216-160446-pickup-surface-candidates-7222e7` 采得街面候选 1,615、屋面候选 3,241，8 项、exit 0，见 `project/outputs/survey.json`。这两次为勘测脚本，不算最终回归。
2. `20261216-160821-pickup-authored-routes-5fc100` 铁盒候选单程 171.28 米超出保守往返预算，收藏品 541 项中 1 项失败、exit 1，材料 106 项、exit 0。缩短铁盒路线后 `20261216-160931-pickup-routes-shorter-d02217` 三项入口均 exit 0。最终 20 件最长单程 163.75 米，按 4.2 米/秒往返并预留 8 秒共约 85.98 秒，低于 87.7 秒预算。
3. `20261216-162608-pickup-spacing-mixed-e1c288` 三次入图同一处旧氧气箱检查失败，exit 1。`20261216-164104-pickup-station-clearance-7613e7` 拆分断言，3 次均为角色胶囊净空不够、往返路线不通，支撑和近取射线正常，6 项失败、exit 1。把该箱移到同一屋面附近空位后，10 处补给的承托、净空、视线、往返余氧均通过。未改碰撞或放宽阈值。

### 实体密度

`dive-pickup-spacing` 不借生产分桶结果作判据：读实际物件位置，逐对检查间距，穷举以任意点 X 和任意点 Z 为起边的窗口。覆盖负坐标、跨格、恰好 6/16 米及两端不能同区的反例。下表为本次样本，非保证每天刷新同样数量，也不表示目录里的所有图都已开放海面入口。

| 图 / 时点 | 固定点 | 每日实物 | 最短水平间距（米） | 16 米方区峰值 |
|---|---:|---:|---:|---:|
| 家园初潜 | 37 | 9 | 6.000 | 2 |
| 家园取一件后同日重入 | 37 | 8 | 6.000 | 2 |
| 家园次日 | 37 | 8 | 6.000 | 2 |
| zone1 | 5 | 3 | 7.514 | 2 |
| zone2 | 2 | 6 | 11.088 | 2 |
| zone3 | 2 | 7 | 6.102 | 2 |
| zone4 | 2 | 6 | 8.902 | 2 |
| zone5 | 1 | 5 | 13.695 | 2 |
| sea_supply | 2 | 7 | 8.555 | 2 |
| rooftop_ranch | 3 | 5 | 6.500 | 2 |
| neon_garden_quarter | 3 | 5 | 6.903 | 2 |
| resident_harbor | 3 | 5 | 7.344 | 2 |

同日首槽收取后不补刷，剩余槽按槽号比对位移小于 5 厘米；次日游戏日递增、耗损清除、位置重排。首次和末次布局另以相同的 37 个固定点口径复算，两次峰值分别为 7 和 2。

### 最终四批

Godot 4.7.2，实窗使用 Metal Forward+。每行按入口顺序列出断言数、警告数、进程退出码。每批 runner 均 exit 0，合计 16 个入口、6,886 项断言，失败 0；各报告预期错误与意外错误数组均为空，不重复计算继承测试的第二行汇总。

| 批次与入口 | 模式 | 断言 | 警告 | exit |
|---|---|---|---|---|
| `20261216-164218-pickup-density-routes-2958dd`：`dive-pickup-spacing`、`home-seabed-keepsakes`、`seabed-materials`、`keepsakes` | headless，数值、物理、事务与存读 | 303 / 541 / 106 / 653 | 134 / 54 / 44 / 44 | 0 / 0 / 0 / 0 |
| `20261216-164352-pickup-render-and-use-52028f`：`dive-supplies`、`visual-home-seabed-keepsakes`、`visual-seabed-materials`、`visual-tide-interface`、`visual-reef-trip`、`visual-first-dive` | `--visual` 实窗，开箱、取物、提示、重潜 | 19 / 579 / 107 / 187 / 121 / 81 | 24 / 54 / 44 / 14 / 14 / 25 | 0 / 0 / 0 / 0 / 0 / 0 |
| `20261216-164916-dive-layout-first-route-08d0dc`：`visual-dive-entry-video` | 实窗，正式控制器连续实录 | 28 | 14 | 0 |
| `20261216-165056-pickup-maps-and-optics-736e60`：`dive-maps`、`sunroom-collision`、`visual-dive-maps`、`visual-dive-transition`、`visual-underwater-experience` | 前二 headless，后三实窗 | 926 / 1254 / 938 / 414 / 629 | 164 / 0 / 164 / 80 / 0 | 0 / 0 / 0 / 0 / 0 |

- 第二批留 37 张 PNG，包括 `project/outputs/home-seabed-keepsakes-*.png`、`seabed-materials-*.png`、`swim.png`，抽查见 `pickup-review.jpg`。部分专项会用测试站位，不能替代下方实录。`dive-supplies` 单独开取前三个箱，不声称逐箱操作了所有补给。
- 第四批留 274 张 PNG，包括 `project/outputs/dive-map-*.png`、`dive-entry-home-frame-*.png`、`underwater-experience-*.png`。`dive-transition-report-visual.json` 家园入水首、中、末帧对比度 0.05337 / 0.09004 / 0.08090。`underwater-experience-visual.json` 中 1.35 / 3 / 10 / 20 米浅层附加透光 0.14983 / 0.12784 / 0.04132 / 0；夜间附加明浪差分为 0。
- 前两批与录制时的本次 Godot 改动逐文件比对，只有录制工具后来扩展了路线；正式玩法与布局相同。最后两批的本次 Godot 文件与交付工作区一致。警告包含导航半径取整、Control 锚点、退出时 ObjectDB 实例未释放和 2D MSAA 提示，未算作已修复。

<a id="video"></a>

## 连续实机验收视频

[主泊位 → 屋顶补给 → 深街拾取，57.21 秒](../../../sea-work/deliveries/2026-12-16/Dive-Pickups.mp4) · `sea-work/deliveries/2026-12-16/Dive-Pickups.mp4` · 30,858,377 字节 · SHA-256 `dadb3a71abc5bc76687fbb26a7d099582e62aa1e3e3ac0a237acdb6972e90f50`。

早期 `20261216-153835-dive-entry-route-ed4554` 直潜受真实屋顶阻挡停在 50.82 米，15 项 exit 0，但为旧布局且未覆盖深街，不交付。调整游泳路线后 `20261216-164854-pickup-movie-compile-dd7390` 仅编译、exit 0；正式实录见第三批。

`python3 scripts/run_verification.py visual-dive-entry-video --visual --timeout 480` 使用隔离新档、`--skip-title --nosave`，脚本点击正式菜单并输入滚轮、右拖、游泳和 G 键。角色由正式控制器负责碰撞、加减速与耗氧；不传送，不直接写相机、时钟、水位或氧气。按固定 24 fps 从视口逐帧读取，不是机器实时帧率测试。全程无剪切、无音轨。

| 成片时间 | 可核对的画面与状态 |
|---|---|
| 00:00–00:06.46 | 主泊位开菜单、选择潜水、圆幕换图；从 1.60 米入水，4.80 米交还游泳。 |
| 00:10.79–00:13.79 | 上游后抬头，角色深约 2.28 米，能看见水面波纹、透光和气泡。 |
| 00:25.29 / 00:27.79 | 约 50.55 米处，第一次 G 打开屋顶补给箱，第二次才取到一瓶氧气。 |
| 00:29.42–00:46.33 | 游过屋沿向下，经过楼体、海草与街道，最大实测深度 119.95 米。 |
| 00:48.17 / 00:54.79 | 拾取破损 MP3，再游向老旧黄色问号盒。两标记水平相距 12.48 米，两次 G 相隔 6.625 秒（含提示、转向和停留），电包从 0/8 到 2/8。片末剩氧约 69%。 |

原帧与同帧状态在录制批次 `project/outputs/dive-entry/`。核对 `capture.json`、`00000.jpg` 至 `01372.jpg` 和绘制帧号 15 至 1387 逐帧连续。FFmpeg 7.1 编码 H.264 High / yuv420p / 1280×720 / 24 fps / faststart；使用 `-xerror` 完整解码 exit 0，1,373 个时间戳逐帧相符。检测到的近黑段仅 2.83–3.88 秒，与正式圆幕闭合、换图和重开吻合。回看由 MP4 解出的 30 帧总览及 7 张单帧：波面、开箱反馈、沿楼下潜和两件拾取均可辨，贴近 MP3 时镜头随碰撞短暂拉近。见同批 `mp4-review/decoded-sheet.jpg`、`mp4-review/verification.json` 与 `mp4-review/decode.log`。

## 静态核验与边界

- `python3 scripts/check_feature_contracts.py --sync` 后再运行不带参数检查：均 exit 0，49 个功能、1,354 个源资产、3,327 个运行资源哈希、0 issues。51 个仓库外历史证据链接不由该脚本保证可达；本次 MP4 已单独核对。运行清单只更新 8 条已核对基线的记录，补登旧图脚本和 3 份脚本及各自 UID，共 7 条；未批量重签。
- `python3 scripts/check_placed_positions.py` 检查 52 处、0 警告；`python3 scripts/check_architecture.py` 检查 28 个独立服务、0 issues；`python3 scripts/collectibles.py check` 检查 20 件及资产链接；`git diff --check` 无空白错误。均 exit 0。主场景 SHA-256 仍为 `3ee4ebdb3165cbd73cc4054407050988d900a62c26a682023bcf2395ad00d7ed`。

本次仅签上述路线与入口。未跑全设备、低端或长时性能、触屏手柄、全路线手动游玩、音频和用户美术终审。此前 `water-params`（原版 16、吸收式 5 项差异）、`boat-water-contact`（5 项失败）及 `visual-boat-water-contact`（6 项失败）各 exit 1，见[原光学记录](2026-12-16_underwater_entry_surface_optics.md)；分区批次未重跑或修复这些入口。不修改 `main.tscn`，不改资产源、原贴图、模型或鱼群路线。
