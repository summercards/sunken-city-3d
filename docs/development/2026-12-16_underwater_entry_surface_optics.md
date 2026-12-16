# 入水水面与水下光学收口

2026-12-16 · [主文档](../../GDD_V1.0.md#sea-dive) · [潜水设计](../features/dive/spec.md#dive-entry-surface-optics-20261216) · [潜水账本](../features/dive/ledger.md) · [海洋设计](../features/ocean/spec.md#2026-12-16-入水水面背面与逐层透光) · [海洋账本](../features/ocean/ledger.md)

## 目标

用户反馈刚潜入水下时，头顶海面像一块闷的青色天花板，缺少海水刚下去时的波涛、波纹折射和逐层透光。本轮只处理正式 Godot 渲染中的水面背面、入水过渡和水下逐层光学，不改变潜水状态机、海上波场、船只吃水、地图水位、用户手工摆位或存档。

Pinterest 参考页未能取得可用的视频内容，未进行登录、密码、验证码或授权交接。本轮实现依据用户提供的参考图、现有生产画面和工程内真实渲染结果。

## 实现范围

- `godot/shaders/uw_surface_shared.gdshaderinc`
  - 继续采样现有 `ocean_sample_at()` 和 `large_wave_normals.gb`，不改海上波包。
  - 新增浅层移动细法线、Snell 透射窗口及 facet/fold 调制，让自然第三人称近水平视角能读到连续青绿色透光和局部波面明暗。
  - 白色仍限于原有折射太阳方向窄窗口；没有恢复被否定的虚线、warp 贴膜、满屏白色波带或无差别高光。
- `godot/shaders/sunroom_underwater_surface.gdshader` 与 `godot/src/diving/sunroom_region.gd`
  - 家园一次性入水 wake 使用已有 elapsed 和 `dive_entry_progress()`。
  - wake 中心绑定碰撞解析后的 `_entry_start.xz`；readiness 未验证时为零，phase 到 1 后结束，不新增 Splash 状态或第二个时钟。
  - 旧地图调用传零 wake。
- `godot/shaders/sunroom_underwater_fog.gdshader`
  - Forward+ 光束采样从 8 步提高到 12 步；浅层加入稳定 jitter 与近端权重。
  - 保留真实水位、真实不透明深度、真实折射太阳方向；零日照直接关闭光束和浅层 skylight。
- `godot/shaders/sunroom_underwater_palette.gdshader`
  - 焦散由直接增加 `EMISSION` 改为局部调整 `ALBEDO`，避免水下建筑统一成为平面发光青色。
- `godot/shaders/sunroom_underwater_particles.gdshader`
  - 保留既有 192 泡、200 尘和 world-space 运动，只对小粒子补亚像素抗锯齿和中心柔化。
- `godot/shaders/uw_water_color.gdshaderinc`
  - `uw_irradiance_gain()` 与 `uw_depth_light()` 的浅层衰减起点由 5m 提前到 2m，使 5m→10m 仍能逐层减光，深水终值和零日照规则不变。
- `godot/shaders/uw_ceiling.gdshader`
  - 同步共享函数的新签名；旧海域不接收家园局部 wake。
- `godot/tests/test_underwater_experience.gd`、`godot/tests/test_dive_transition.gd`
  - 增加浅层动态差分、透光 lift、零日照关闭、深度衰减、入水 surface contrast、wake 中心/进度/结束后不续播等断言。

## 真实渲染与专项证据

所有 Godot 运行均使用 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py`，隔离用户数据。渲染器为 Godot 4.7.2、Metal Forward+。报告和 PNG 在工程外 `sea-work/verification/`。

### `20261216-131608-water-entry-depth-curve-304791`

- `visual-underwater-experience`：629 项，exit 0，PASS。
- `visual-dive-transition`：414 项，exit 0，PASS。
- 真实截图覆盖家园与旧海域的浅层、深层、动态时间差、波光开关、零日照和中性灰样板。
- 家园中性灰样板亮度（5/10/20/30/41/70/115m）：`0.1618925482 / 0.1594964371 / 0.1546000093 / 0.1442203002 / 0.1299176514 / 0.0833474236 / 0.0244305879`，严格随深度递减。
- 家园浅层透光 lift（1.35/3/10/20m）：`0.1498285506 / 0.1278371547 / 0.0413216378 / 0`；time0→time2 动态差分：`0.1278050798 / 0.0848861412 / 0.0281496212 / 0`。
- 旧海域浅层透光 lift（1.35/3/10/20m）：`0.1350798899 / 0.1445865322 / 0.0535988841 / 0`；其检查要求的 3m→10m→20m 逐层衰减通过。
- 入水画面 surface contrast：首帧约 `0.0531`、中段约 `0.0900`、末帧约 `0.0809`；中段 `entry_wake.z≈0.505`，末帧 `entry_wake.z=1.0`，结束后不再播放。

### `20261216-131945-water-entry-optics-integration-a13c91`

- `underwater-surface-debug`：PASS，exit 0。
- `sunroom-underwater`：PASS，exit 0。
- `visual-sunroom-underwater`：PASS，exit 0。
- `sunroom-collision`：PASS，exit 0。
- `water-params`：FAIL，exit 1。该入口仍报告既有调参面板与当前 shader 清单不一致：原版 16 处差异、吸收式 5 处差异；本轮没有顺手修改调参面板，也没有用批量刷新哈希掩盖它们。该失败不归因于本轮水下视觉代码，另开任务处理。

## 回归边界、警告与未执行项

- 已确认的专项保持：入水水面动态、wake 时序、浅层透光逐层衰减、零日照关闭、共享波场复用、水下光学区域/碰撞入口。
- 本轮没有重新签署 `water-params`；其既有失败明确保留。
- 回归批次 `20261216-135727-20261216-underwater-entry-regression-60320b`：`dive-control`、`visual-dive-control`、`dive-maps`、`visual-dive-maps`、`ocean` 均 PASS/exit 0。`boat-water-contact` 58 项中 5 项失败、`visual-boat-water-contact` 6 项失败、总 exit 1；失败集中在既有船桨水花/环纹取景与动态标记初始化，不涉及本轮水下 shader、入水 wake 或水下 fog，按范围外既有回归单列，不借此宣称船水接触专项通过。该批次还出现 2D MSAA 无 2D 内容的性能提示。
- Godot 仍有历史警告：`agent_radius` 被 cell_size 向上取整、非等锚点 Control 尺寸覆盖、退出时 ObjectDB 泄漏。它们没有被计入 PASS，也没有被本轮宣称修复。
- 此阶段只留 PNG/JSON/log；实机视频见下文同日补录。低端设备、连续长时性能、全路线人工体验、触屏/手柄和用户最终美术确认仍未签署。
- 未改 `godot/scenes/main.tscn` 的用户手工摆位；未改水上波场、船只吃水、潜水 FSM、Air、存档或水位。

## 静态与契约收尾

以下门禁已在当前工作区实际执行：

| 命令 | 结果 |
|---|---|
| `python3 scripts/check_feature_contracts.py --sync` | exit 0；49 个功能、1,354 个源资产、3,320 个运行资源哈希，0 issues；51 个仓库外证据链接仅作 NOTE，未做事后可达性断言。 |
| `python3 scripts/check_feature_contracts.py` | exit 0；同上。 |
| `python3 scripts/check_placed_positions.py` | exit 0；52 处摆位、0 warning。 |
| `python3 scripts/check_architecture.py` | exit 0；28 个独立规则/存储服务、0 issues。 |
| `git diff --check` | exit 0；本轮范围无空白错误。 |

库存只定点登记本轮确认修改的 shader、潜水区域脚本和测试脚本；没有批量刷新并行改动的资产或运行资源指纹。`GDD_V1.0.md` 的工作区修改包含契约同步生成的其他未提交内容，未在本轮做整体整理或回退。

## 同日补录与新布局复测

`20261216-165056-pickup-maps-and-optics-736e60` 在调整拾取点后重新实窗运行，`visual-dive-transition` 414 项和 `visual-underwater-experience` 629 项均 exit 0。另以正式主泊位菜单进入家园，连续录下入水、仰看浅层波面、屋面开箱和下潜到 119.95 米的过程。见[实机视频与完整解码记录](2026-12-16_dive_pickup_spacing.md#video)：57.21 秒，静音，脚本驱动普通输入。此补录仅补充实机画面，不改变上文各次测试结果与未验边界。
