# 关闭海面贴图等高线波纹网络

2026-12-18 · [SEA-OCEAN-R57](../features/ocean/spec.md#surface-ripple-off-20261218) · [水面账本](../features/ocean/ledger.md#2026-12-18-关闭海面贴图等高线波纹网络)

用户反馈：海面白色裂纹状波纹近处才出现、镜头拉远就消失，要求直接不要显示这一层。截图红框圈出的白色等高线裂纹来自原版水面着色器 `godot/shaders/water.gdshader` 的 `ripples` 组（`ripple_pattern.png` 等高线墨线网络，按 `ripple_fade_near=10.5` / `ripple_fade_far=28.0` 随视距淡出），不是岸线/吃水线泡沫、船尾迹或桨环。

## 改动

- `godot/assets/materials/water.tres`：`shader_parameter/ripples_enabled` 由 `true` 改为 `false`，原版水面出厂即不绘制等高线波纹网络。
- `godot/shaders/water.gdshader`：`ripples_enabled`  uniforms 默认值改为 `false` 并加注；保留参数、函数与面板开关，需要时仍可在 P 面板重新打开。吸收式 `water_absorption.gdshader` 没有该层，不改。
- `godot/assets/materials/shader_param_contract.json`：契约基线同步为 `"ripples_enabled": "false"`。
- `godot/tools/record_surface_ripple_off.gd`（新增，注册为 `visual-surface-ripple-off-video`）：隔离工程真实渲染，从近景约 12 m 平滑拉到约 72 m 并环绕，连续 240 帧（24 fps、10 s），断言正式材质 `ripples_enabled=false`、水面可见。
- `scripts/run_verification.py`：注册 `visual-surface-ripple-off-video`，与其他录像检查一样使用 `--fixed-fps 24` 与 `--nosave`。

未改波场、船吃水、岸线距离图、接触泡沫、船尾迹、桨环、水面光点、法线细节或布局。`user://water.cfg` 带 `water.tres` 文本指纹；修改材质文件后旧调参存档自动失效，因此运行时使用新的出厂值 `false`。

## 验证（当前工作树实测）

均使用 `scripts/run_verification.py` 隔离工程与真实渲染器记录：

- `ocean`：PASS，exit 0（`sea-work/verification/20261218-173939-ripple-off-ocean-b675ad`）。
- `visual-sea-style --visual`：PASS，exit 0，真实渲染 5 张图（`sea-work/verification/20261218-173950-ripple-off-seastyle-cea909/project/outputs/sea-style-*.png`），港湾/水道开阔水面已无白色裂纹网络。
- `visual-surface-ripple-off-video --visual`：5 checks / 0 failures，exit 0，连续 240 帧真实绘制（`sea-work/verification/20261218-174145-ripple-off-video-f28ac6`）；编码 `sea-work/ripple-off-1218/surface-ripple-off-20261218.mp4`（10 s，1280×720，24 fps，H.264 High，静音，7.6 MB，SHA-256 `812932d54870d8200d6842a46b292708d9fa90d57846072a70d6febdcce10bb1`），完整解码退出 0，抽帧回看首/中/末帧（`f-0.jpg`、`f-120.jpg`、`f-239.jpg`）：近景到远景水面干净，无红框内的白色等高线裂纹。
- `python3 scripts/check_material_params.py`：PASS，exit 0（10 份登记材质、71 份材质文件）。
- `check_water_params.gd`：exit 1，输出为改动前即存在的原版 16 项、吸收式 5 项清单差异（`boat_*`、`outer_sea_*`、`haze_*`、`runtime_contact_count`），本轮未新增差异，也未借此改动清单。

## 预期故障与未执行项

- 预期故障：`water-params` 的既有原版 16 项 / 吸收式 5 项清单差异（见上），不属本轮实现。
- 未执行项：未跑全量 `visual-*` 矩阵；未单独复测吸收式水面的实窗录像（本轮只改原版默认材质与原版着色器默认值，吸收式无此层且未改其材质）；未做低端设备与长时间运行测试；未在用户本机非隔离存档下复测（`water.cfg` 指纹自动失效的机制已在隔离工程验证）。
