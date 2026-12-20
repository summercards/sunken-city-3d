# 海面观赏鱼群改用海底鱼模型与鲜艳配色

2026-12-18 · [SEA-AMBIENT-R38](../features/ambient/spec.md#surface-ornament-fish-20261218) · [环境账本](../features/ambient/ledger.md#surface-ornament-fish-ledger-20261218)

用户反馈：海面观赏鱼群仍是旧的程序化扁鱼，颜色偏淡，数量太多（每群 6–14 条），而且贴着海面。要求换成海底那套动画效果好的鱼模型、配色更鲜艳、每群 3–4 条、往水下放一点。

## 改动

- `godot/src/ambient/decorative_fish_school.gd`：`palette == "surface"` 时走新分支 `_build_seabed()` / `_sample_seabed()`，复用 `godot/src/diving/fish_mesh_library.gd` 的近景网格（`sea_fish.fbx`，吻端 -Z）与 `fish_species.gd` 的摆尾参数；椭圆巡游、贴合海面波浪采样、`submerged_y` 口径保持。海面群不再生成旧 `Eyes`/`Fin` 分割件。
- 新着色器 `godot/shaders/fish_surface_ornament.gdshader`：unshaded、`depth_draw_opaque`，避免水面着色器把透明物体当水下空白抹掉；体色是抗吸收的品红/紫/珊瑚红/亮橙，按 `INSTANCE_CUSTOM.z` 在每组两种体色间交替，鳍柠檬黄，`EMISSIVE` 托底保持鲜艳；`INSTANCE_CUSTOM.x` 逐鱼相位驱动 GPU 摆尾。仍会被海面 `water_absorption` 着色器正常折射、吸收。
- 场景：`surface_animals.tscn`、`solar_cabin_fish_schools.tscn`、`scenic_sea_fish_schools.tscn`、`wild_fishery.tscn`（FisherySchools）每群 3–4 条，`size_scale = 1.15`，`submerge_min/max = 1.2/3.0`（后续按用户「再低一点、不用都靠近海面」加深）；小于 0.5 m 的鱼种在运行时放大到约 0.5 m 体长；各组按序在 1.2–3.0 m 间分散沉深，形成纵深层次。阳光房三群的轨道半径/散布收窄，整群包络避开海下基座。
- 资产登记：`SEA-DECO-ANIMAL-FISH-SCHOOL` v008、`SEA-DECO-SOLAR-FISH-VARIANTS` v006、`SEA-DECO-SCENIC-SEA-FISH` v002；manifest、`current_source_index.json`、`runtime_resource_inventory.json` 同步。

## 验证

- `scenic-fish-distribution`：2644/0，exit 0（几何 = 海底鱼近景网格、着色器 = `fish_surface_ornament.gdshader`、链接着色器配色、每群 3–4 条、沉深 1.2–3.0 m、游动避障抽样无穿插）。
- `visual-scenic-fish-distribution --visual`：416/0，exit 0（10 群 12/18 m 近景 + 3 张 77.8 m 环境图真实渲染，逐群 fish-on/off 像素差均通过；抽帧可见品红/紫/珊瑚/橙黄鱼体）。
- `visual-fish-schools --visual`：159/0，exit 0；上屏中位饱和度 Home 0.40 / East 0.25 / West 0.53；含渔场两群、可捕获黑影与水下鱼群回归。
- `fishery-environment`：42/0，exit 0。
- `visual-surface-fish-video --visual`：6/0，exit 0；`sea-work/fish-surface-1218/surface-fish-deep-20261218.mp4`（192 帧，8 秒，1280×720，24 fps，H.264 yuv420p，静音，SHA-256 `37d4a037da0655950a549b185e5c5b0ff7b61353a9179dd58bee06878807956f`，已完整解码并抽帧回看）。加深后复验：`scenic-fish-distribution` 2644/0、`fishery-environment` 42/0、`visual-fish-schools` 159/0、`visual-scenic-fish-distribution` 416/0、`visual-surface-fish-video` 6/0。
- 说明：`sea-fauna`（13302 检查，298 失败：294 条既有海鸥全轨迹高度断言 + 4 条纯视觉子树断言）与 `visual-sea-fauna`（24/1：玩家机位距离断言）在本轮改动前后的基线批次 `20261218-090638-fish-baseline-481a5f` 中已同样失败，属既有环境问题（海鸥高度/父变换与相机距离设置），不在本次鱼群改动范围；`decorations` 亦为既有的海鸥轨道/唯一实例失败，鱼群计数断言在旧测试硬编码 5 群处更新后语义不变。所有鱼群相关专项均通过。

## 补记：去掉观赏鱼自发光

用户截图显示夜间海面观赏鱼仍然像光点一样发亮，要求去掉自发光。

- `godot/shaders/fish_surface_ornament.gdshader`：`render_mode` 由 `unshaded` 改为 `diffuse_toon, specular_disabled, cull_disabled, depth_draw_opaque`，只输出受光 `ALBEDO = base * surface_gain`，不写 `EMISSION`，删除未使用的 `color_preserve` uniform。
- `godot/src/ambient/decorative_fish_school.gd`：删除 `color_preserve` 参数，并把旧程序化分支的 `glow` 常量归零，确保没有任何分支再打开 `emission_enabled`。
- `godot/tests/test_scenic_fish_distribution.gd`：每个鱼群的材质检查新增「着色器剥离注释后不得含 `unshaded`/`EMISSION`、必须含 `ALBEDO`」。
- 资产哈希：`godot/shaders/fish_surface_ornament.gdshader`、`godot/src/ambient/decorative_fish_school.gd`、`godot/tests/test_scenic_fish_distribution.gd` 在 `runtime_resource_inventory.json` 同步；`scenes.json` / `current_source_index.json` 中两条鱼群资产源哈希同步，`SEA-DECO-ANIMAL-FISH-SCHOOL` note 追加说明。
- 验证（`/Applications/Godot.app/Contents/MacOS/Godot`）：
  - `scenic-fish-distribution`：2654 checks / 0 failures，进程 exit 0；runner 判 FAIL 仅因既有退出时 `Lambda capture ... freed` 错误。
  - `fishery-environment`：42/0，exit 0。
  - `visual-scenic-fish-distribution --visual`：416/0，exit 0（10 群近景 + 3 张 77.8 m 环境图）。
  - `visual-surface-fish-video --visual`：6/0，exit 0；新录像 `sea-work/fish-surface-1218/surface-fish-noglow-20261218.mp4`（192 帧，8 秒，1280×720，24 fps，H.264 yuv420p）。
  - `visual-fish-schools --visual --full-world`：159 checks / 1 failure，EastSchool 上屏中位饱和度 0.12 < 0.22；用旧 `unshaded` 着色器在隔离工程复跑结果同为 0.12，属既有基线问题，Home 0.38 / West 0.52 通过。
  - 夜间 21:00 近景实测（`sea-work/verification/20261218-181756-fish-no-glow-gain19-77fbc5/project/outputs/night_fish.png`）：鱼体随夜色暗下，无自发光光点。
  - 已知取舍：去掉自发光后白天鱼体亮度/饱和度略降，EastSchool 饱和度检查未过；如后续需要兼顾白天鲜艳与夜晚不发光，可再加按场景光照/昼夜驱动的受控补偿。
