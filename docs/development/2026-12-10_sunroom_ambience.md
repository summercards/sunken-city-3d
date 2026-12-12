# 家园海底氛围三件套：鱼群路线发射器 / 海草 / 沙层

交付日期：2026-12-10。范围：阳光房下方「家园海底」场景的氛围优化 —— 鱼群系统（路线 + 范围发射器）、海草（面片 + 贴图 + 扭动 shader）、海床沙层（沙粒 shader + 踩踏软沙），并盘点既有珊瑚。

功能契约：[SEA-DIVE-R96–R104](../features/dive/spec.md#dive-sunroom-ambience-20261210)。实施承接：[SEA-DIVE 账本](../features/dive/ledger.md#dive-sunroom-ambience-ledger-20261210)。

## 需求

用户要求（逐字要点）：

1. **鱼群**：要一套海底专门用的鱼群系统，用**鱼群的路线**布置，而不是把鱼群的动态和路径直接做成一个文件。路径可以在游戏中自由编辑、带曲线、生动。鱼群以「单个鱼的模型 + 动画」为单位做成一个或一群鱼的 FBX，需要有完整的 Blender 模型 + 蒙皮文件 + 动画文件，动画包含鱼的自然向前游动，做 2–3 种。游戏中像粒子发射器一样，在一个范围内产生不同的鱼群、随机位置、朝向跟着路径，把范围发射器绑在设计好的路径里。为保证效率要有近 / 中 / 远三档 LOD。
2. **海草**：用面片 + 贴图制作，不要模型，参考陆地上的树叶和草地，有一个在海底扭动的 shader 支持动态，要很长的海草，做 1 组。同样三档 LOD。近处和中景的海草面对阳光时要有植物透过光的感觉。
3. **海床沙子**：自己想办法做一个 shader，角色过去后会有踩踏的软沙感受。

用户拍板两项（AskUserQuestion）：

- 沙地落点 → 「叠一个和地表一致的模型，要注意开销，然后做 shader」
- 鱼群共处 → 「替换：旧鱼群下掉」

## 交付内容

### 鱼群

| 文件 | 作用 |
|---|---|
| `art_source/underwater/fish/sea_fish.blend` | Blender 5.3.0 源：单条鱼、7 骨骼蒙皮、三档 LOD、三套游动动画 |
| `tools/blender/underwater_fish/build_fish.py` | 生成脚本（`SWIM_PROFILES` 与运行时同名同值） |
| `tools/blender/underwater_fish/render_fish_preview.py` | 源文件预览渲染 |
| `godot/assets/models/underwater/fish/sea_fish.fbx` | 导出 FBX（含蒙皮与动画） |
| `godot/assets/models/underwater/fish/sea_fish.json` | 资产契约：骨骼区间、动画曲线参数、三档面数、UV / 顶点色约定 |
| `godot/shaders/fish_swim.gdshader` | GPU 摆尾：按 UV.x 的脊椎参数 s 做侧向位移 |
| `godot/src/diving/fish_species.gd` | 6 个鱼种的外观预设（配色 + 游动曲线 + 体长） |
| `godot/src/diving/fish_mesh_library.gd` | 从 FBX 烘出三档网格 |
| `godot/src/diving/fish_path_emitter.gd` | 范围发射器（`@tool`，可在编辑器里调） |
| `godot/scenes/underwater/sunroom_region/fish_paths.tscn` | 8 条 `Path3D` + 8 个 `Emitter`，合计 170 条鱼 |
| `godot/tools/build_fish_paths.gd` | 初始摆点工具（重跑会覆盖手调结果） |

**路线即路径**：`Path3D` 的 `Curve3D` 就是鱼群路线，在编辑器里直接拖控制点与手柄。发射器放在 `Path3D` 下（或用 `path_node` 指到任意 `Path3D`）。

**范围发射器**：每条鱼在路线包络内有一个随机偏移 —— 横向 `spread_width`、竖向 `spread_height`、沿路径前后 `spread_length`（用弧长实现，不改曲线本身），`boxiness` 把截面从椭圆拉成矩形（礁石缝里更贴墙）。`loop=false` 时鱼在两端淡出淡入，表现成持续出鱼的发射器；`spawn_span < 1` 时鱼只从路线前段随机出发。个体还有小幅游走（`drift`），所以群里的鱼不是死板保持初始偏移。

**按群发射**（本轮补）：`count` 按 `school_size` 切成若干群，每群共用一个出发位置与游速（个体游速差 ±18% 时，60 秒后同群两条鱼会拉开 20 m 以上）；群心的可用范围从路线包络里扣掉 `school_radius`，所以整群仍落在包络内、不会顶出去钻墙。

**群内不穿插**（本轮补）：群内位置用带间距约束的拒绝采样（`school_spacing`），判据是平行盒子的分离轴检测 —— 同群所有成员共用同一曲线帧与同一条朝向，所以鱼身是互相平行的盒子，三条棱轴就是完整的分离轴集，不需要任何近似。盒子取近景模型实测包围盒（体侧 0.268 × 背腹 0.424 × 体长 1.000，且中心在 `(0, 0.0218, 0.08)` 而**不是**原点）叠加着色器的摆尾与起伏位移，摆幅从鱼种表读（与着色器 uniform 同一个来源）；间距里还要扣掉两条鱼各自的游走量。

**LOD**：三档网格 647 / 219 / 69 三角面，每档一个 MultiMesh、逐档一个 draw call，按鱼到相机的距离分档（`lod_for_distance()` 是判定的唯一来源，`sample()` 与验收接口共用），每条鱼在同一帧只属于一档。相机在远处时整群按路线包围盒裁剪。

**8 条路线**：入水点正下方小环、浅水大环线、中层 S 形长线、深层绕柱大环、上层主街、下层街道、横向短街、南侧街区小环。6 个鱼种全部用上（琥珀雀鲷 / 蓝吊 / 小丑鱼 / 银梅鲷 / 紫花鮨 / 薄荷光鳃鱼），其中蓝吊占 3 条路线。其中四条的控制点不是手摆的，是求解器在真实碰撞体上解出来的（见踩坑「路线必须在真实碰撞体上重解」）。

**运行时不走骨骼**：摆尾由 `fish_swim.gdshader` 按 UV.x 的脊椎参数 s 计算。资产侧的骨骼与三套动画（`swim_cruise` 1.0 s / `swim_dart` 0.5 s / `swim_idle` 2.4 s）保持齐备，缺了就没法改回骨骼动画。

### 海草

| 文件 | 作用 |
|---|---|
| `tools/blender/underwater_seaweed/make_seaweed_atlas.py` | 图集生成器（4 列形态 × 3 行 LOD，1024²） |
| `tools/blender/underwater_seaweed/inspect_atlas.py` | 量各行色值 |
| `godot/assets/textures/vegetation/seaweed_atlas.png` | 图集贴图 |
| `godot/shaders/seaweed_card.gdshader` | 水下扭动 + 逆光透射 |
| `godot/src/diving/seaweed_patch.gd` | 种植器：物理射线接地 + 沙面可见性判据 + 块级 LOD |
| `godot/scenes/underwater/sunroom_region/seaweed_layout.tscn` | 8 丛，共 758 株、25 块 |

一株 = 一对交叉面片（X 形），贴图取图集四列形态之一。三档竖向分段 `LOD_SEGMENTS = [8, 4, 1]`，每株 32 / 16 / 4 三角面。LOD 按块切（`chunk_size` 12 m），实例变换只写一次，运行时不做逐株重排。

### 沙层

| 文件 | 作用 |
|---|---|
| `godot/tools/build_seabed_sand.gd` | 离线烘焙器（含落盘前自检） |
| `godot/assets/baked/seabed_sand.{bin,json}` | 沙层网格：19,774 三角面 / 11,767 顶点 / 36 块 / 29,696 m² |
| `godot/assets/baked/seabed_sand_mask.bin` | 1 m 分辨率的「到非平坦区距离」场（240²） |
| `godot/shaders/seabed_sand.gdshader` | 沙粒 + 沙斑形状 + 压痕 |
| `godot/shaders/sand_puff.gdshader` | 扬沙 |
| `godot/src/diving/seabed_sand.gd` | 加载烘焙产物 + 压痕窗口 + 扬沙池 |

沙层是叠在地表之上、与地表一致的独立网格，**纯视觉、不建碰撞**（玩家踩的仍是城市铺装），不写 ALPHA、走边缘 discard。

### 珊瑚（只盘点，未改）

`ecology.tscn` 的 32 簇珊瑚、模型、摆位与碰撞全部保持。盘点结论：**珊瑚几乎全摆在沙斑边缘**（实测 32 簇里 29 簇距离 ≤ 1 m，沿路缘摆的）。这条结论成为海草落点规则的前提 —— 「草站在沙里」和「草贴着珊瑚」天然冲突，光挪种植中心解不了，正确解法是**放大半径 + 只种在沙里**：草从沙斑内部一路铺到珊瑚脚下，两种东西才读成同一片礁区。

### 修改

- `godot/scenes/underwater/sunroom_region.tscn`：旧 `FishSchools`（8 个 `fish_school.tscn` 实例）整段删除，换成 `FishPaths` / `SeaweedLayout` / `SeabedSand`。
- `godot/src/diving/sunroom_region.gd`：新增 `fish_emitters()` / `sample_fish()` / `seabed_sand()` / `_update_seabed_sand()`；去掉旧的 `school.apply_underwater_materials()` 循环；`_update_underwater_view()` 推水位与视角深度给沙层。
- `godot/src/diving/uw_materials.gd`：新增 `register_external` / `unregister_external` / `_apply_state`，让不走 `get_material()` 的外部材质（鱼群 GPU 摆尾材质）同样跟随深度 / 太阳 / 头灯。
- `godot/src/diving/sunroom_region_collision.gd`：MultiMesh 分支优先读 `instance_transforms` meta（见下文「headless 碰撞体差异」）。
- `scripts/run_verification.py`：注册 `sunroom-ambience`。

## 关键设计决定

### 沙层为什么必须离线烘焙

城市全部三角面 **2,903,296**，可行走地面 119,110 面 / 148,259 m²，运行时遍历城市网格接地要几十秒。烘焙一次落盘后是 19,774 面 —— 城市的 **0.68%**。

### 沙斑边缘必须是「网格内部的连续场」

四条都是踩过才知道的：

1. **顶点属性必须全部是位置函数**。`_corner_sample` 只依赖 px/pz。按 2 m 格平均再写进顶点时，`_weld` 按位置合并只留先到的那个 → 覆盖值在格边界跳变 → 沙斑边缘是 2 m 方格硬边。高度兜底同理：相邻格共用角点算出不同高度 → weld 键不同 → 网格裂缝。改成「角点 4 m 邻域都找不到平坦格就整格不出」。
2. **网格判据必须是「任一角点 weight > 0 就出」**。角点被四格共用，于是网格最外圈角点 weight 必然恰为 0，着色器（cover = 0 → discard）自然把边缘撕在网格内部。按「本格 2×2 有沙才出」时网格边界正好压在沙斑边界上；再加一圈固定宽度的边也不够 —— 密度是平滑梯度，固定宽度总会切在非零处。
3. **着色器的 cover 必须用密度（UV.y），不能用「到非平坦区距离」（UV.x）**：距离只描述离台阶多远，沙斑自身的洞不在里面，边界就只能落在网格线上。
4. **噪声只能调制边缘带宽度**，内部（cover = 1）永不丢。早期写成 `cover * (0.55 + 0.9 * blotch) < jitter * edge_noise + 0.24`，内部也被丢 → 沙斑碎成零星小块。

### 沙色偏绿是环境光压的，要逐通道实测反推

- gain=(1,1,1) 时沙面出屏 **(0.389, 0.507, 0.372)** —— 红只有绿的 0.77 倍，读成「黄绿苔地」。统一增益改不了红/绿比，必须逐通道给。
- ⚠️⚠️ **旧定值 `(3.8, 1.8, 1.7)` 已作废（2026-12-11）**。它是按「浅米色目标 TARGET (0.74, 0.66, 0.50)」扫出来的 —— **目标本身错了**：在 111 m 深的青绿水体里把红通道推到 3.8 倍，沙面会比同水层的铺装亮太多、暖太多，俯视实拍读成「贴上去的一块暖色补丁」（用户反馈：「沙床的材质和周围环境不匹配」）。
- ✅ **现定值 `tint_gain = (1.4, 1.2, 1.15)`**，目标是「与同一水层里的铺装同调」，不是「在空气里好看的浅米色」。依据 `tools/_probe_sand_match.gd`（12 m 俯视机位 + 1.5 m 近景机位两套读数，完整扫描表见 `godot/shaders/seabed_sand.gdshader` 里的注释）：
  - 12 m 俯视：亮/周围 **1.23**、色相差 **0.191**（旧值 1.55 / 0.432）。
  - 1.5 m 近景：亮/铺装 **1.03**、色相差 **0.109**（旧值 1.31 / 0.348）。
- ⚠️ **补丁感是距离放大的，近景测不出来**：近景下沙面铺满画面，比值看起来正常；俯视下水雾按视距衰减把远处铺装压成青绿，反照率高出 3–4 倍的沙面会顶穿水雾。**扫描必须在玩家第三人称量级（8–14 m）的机位上做**。
- ⚠️ 定值只能取扫描表里**实测过的那一组**，不能按两组读数插值外推。
- ⚠️ **定值与机位绑定**：换机位 / 换环境光 / 换水深 / 换 tonemap 都要重跑扫描。
- 头灯下不跟着 `tint_gain` 放大（水深约 123 m 时 `uw_emission` 只剩头灯项，4 倍反照率 × 头灯会烧成白）。

### 沙粒必须是离散圆点

粗层一颗 4.5 cm 的格子在近景有 17 px 宽，value noise 出来是连成片的软斑驳，读成苔地。改成**每格一颗位置随机、半径随机的圆点**（查 3×3 邻域，会越到邻格）。格子号先 `mod 2048`：世界坐标 ±120 m 除以 0.5 cm 到 ±24000，hash 里乘 123.34 后 float32 只剩两位小数精度。实测相邻像素亮度差 0.00275 → **0.00517**。

### 压痕的立体感必须自己算

水深约 123 m，直射日光到不了，光照几乎全是**各向同性**环境光 —— 法线怎么扰动明暗都不变，压痕只会是一块平涂暗斑。改为按压痕梯度给一道斜光（`stamp_relief` 0.55）+ 坑底环境遮蔽（0.22 × packed）。梯度量级约 1.9 /m（强度 0.78 / 半径 0.42 m），系数给大了整圈坑壁会硬切成黑白两半。

### 踩踏的「软」是三层叠出来的

缺一层就只是硬地：

1. **压痕图**：角色贴底时往一张跟随潜水员的世界空间窗口图里盖软印章（512² / 64 m），着色器按压痕梯度扰动出坑的明暗，压实处变暗（湿沙）、颗粒对比度降低。压痕不消失（深海沙没有潮水回填），只在窗口滑走时自然丢在身后。
2. **扬沙**：贴底移动时从脚边扬起一小团沙尘，悬浮颗粒慢慢沉下去。
3. **沉陷感**：角色贴底时盖一个更深的章（身体下沉与收蹼姿势由 `DiveRuntimeController` 承担）。

沙层只在**真正潜水**时推进压痕与扬沙，预览机位不留下脚印。

### 海草的逆光透光

透射项**不能乘两次 base**：`EMISSION = uw_emission(base, n_w) + through * sun_strength`。写成 `through * base * sun_strength` 等于 base²（叶身线性仅约 0.06），逆光时叶片完全不发亮。另：法线已朝上混合 0.75，**不要再按 `FRONT_FACING` 翻转**，否则背光面整片变暗。

## 踩坑（跨会话有用）

### ⭐ 判「草脚下有没有沙」不能打射线，比两个现成的数

沙层纯视觉、不建碰撞，所以「沙可不可见」= **沙面高度（沙层网格三角形插值）vs 株位地面高度（种植器打的真实碰撞）**，外加着色器不在该点 discard。三条都满足才算可见。

- 早先的射线判据是**假阳性**：从沙面上方往下打会撞到头顶 `city_structure` 的**朝下面**（阳台/骑楼底板，`backface_collision=true`），把「头顶有东西」误判成「沙被埋」。玩家并不从正上方看。
- 实测（`_probe_seaweed_foot.gd`）第一版选点 SouthEastCorner 84 株里 80 株沙面低于株位地面 → 草和沙根本不在同一层。种植器新增 `_sand_ok_at()` 三重校验后 758/758 通过。
- **着色器 discard 判据必须逐字复现进种植器**：`dist < 1.0 || dist + jitter * edge_noise < edge_width`（`edge_width=2.0` / `edge_noise=1.1`，jitter 幅度约 ±1.0 m）。`sand_min_depth` 默认从 1.2 改 **2.0**（= 一定出沙）；设 1.2 会让 3–17% 的株位站在着色器实际丢掉的边缘上。

### ⭐ headless 下碰撞体装配会丢光旋转/缩放

`sunny_bloom_visual.gd` 把阳光房基座 298 个构件全烘成 **MultiMeshInstance3D**，而 `sunroom_region_collision.gd` 靠 `multi.get_instance_transform(index)` 摆碰撞体 —— headless 是 dummy renderer，**读回恒为恒等变换**。实测（`_probe_collision_modes.gd`）：solar_base 碰撞体包围盒 headless `z∈[-10.53, 28.32]` vs 带渲染 `z∈[-12.57, 28.96]`。**headless 量的地面和游戏里不是同一个。**

修法：优先读 `sunny_bloom_visual` 落盘的 `instance_transforms` meta，有它就不读 MultiMesh。修后两边包围盒完全一致（`pos=(-7.272383, -23.95605, -12.56906) end=(31.78903, 49.96394, 28.96054)`）。凡是用 headless 探针选点/量地面的，都要注意这件事。

### ⭐ 种植器中心探针必须「穿透斜坡」

`_ground_at` 撞到 `normal.y < 0.85` 就返回 `{}`，而中心探针一旦返回 `{}`，`rebuild()` **整丛放弃** → 永久 0 株。实测 `BaseFootingGrove` 中心点 (20, -22.53, -12) 正压在基座斜坡上（solar_base y=-21.9782，normal=(0, 0.600, 0.800)）→ 30 帧全 0 株。

新增 `_ground_below()`：逐层往下打，穿透斜坡/立面（最多 `CENTER_PROBE_LAYERS := 8` 层）直到找到朝上的面。**株位探针仍用 `_ground_at`** —— 斜坡上本来就不该种草。

另：`_dirty` 初值 true 会在第 1 帧抢跑 `rebuild()`（碰撞体未提交 → 中心射线打空 → 永久留空），所以 `_build_when_ready()` 与 `_process()` 的 `_dirty` 分支都改成**重试到中心射线打中为止**（`BUILD_RETRY_FRAMES := 240`）。

### 选点探针不能自己复刻判据，必须用生产种植器试种

第一版自己量遮罩面积选点，选出的点草和沙不在同一层。改成**直接 new 一个生产种植器试种**、读 `statistics()` 的 `placed` / `rejected_off_sand` / `rejected_buried` / `plant_positions`。另加 `MAX_REJECT_RATIO := 1.2`：沙斑远小于圆盘时会靠 `attempts = count × 6` 硬凑满 placed，那种点真正种 100 株时大半会被筛掉。

### 抓图机位判据（错了两版）

只判「相机→目标」一条射线通会出两种废图：相机贴墙/钻进屋里（中心线通但画面大半是墙）、机位只比屋顶高十几米（斜着看撞到近处屋顶）。判据要同时满足**相机自身净空（`intersect_shape` 球体 r=1.6）+ 目标上下左右五条视线都通**，并试多档半径与高度。

「全景」机位一律作废（y=6 拍到招牌，y=26 / 退 120 m 已在围挡外）→ 改**玩家视角：每丛外侧 16 m、眼高（地面 + 1.7 m）**。

### 海草贴图与着色器的四条反直觉事实

1. **MultiMesh 下 `MODEL_MATRIX` 含实例变换**，`INSTANCE_CUSTOM` 在 `vertex()` 可读。所以「世界空间水流方向」的设计成立；但**压低量/bend 必须整体过 `inverse(MODEL_MATRIX)`**，否则实例缩放会把位移放大。
2. **Godot 的 UV.y = 0 是图像顶部**。图集自上而下是 LOD0→LOD2、格内根在下尖在上，格内高度 v（0 根→1 尖）换算必须是 `(lod_row + 1.0 - v) / ATLAS_ROWS`，按「从底部算」写会采到相邻档。
3. **bpy 落盘 PNG 不做色彩管理**：按线性意图写值 → Godot `source_color` 再解码一次 → 二次压暗到近黑（实测叶片线性只剩 0.013/0.066/0.011）。**贴图必须按 sRGB 美术色写**，与 `sunroom_underwater_palette` 同口径。
4. **实体水下材质不能写 ALPHA**（水面 shader 会把不写深度的透明物体当「水下空白」抹掉）→ 海草用手动 `discard` + `depth_draw_opaque`；`CELL_INSET = 0.03` 防高层 mip 串格。

贴图生成器已把根部压暗到 0.55，着色器 `root_darkness` 就别再乘 0.55（改 0.86）。

### 探针假阳性（两次）

- **海草版**：`placed == 0` 时「扭动像素变化」「on/off 像素差」居然也通过 —— 量到的是气泡与焦散。像素量测前必须先冻环境（`scene.set_process(false)`、`atmosphere.autonomous = false`、`atmosphere.sample(0.001)`、`scene.sample_underwater_optical_time(0.001)`），并加 `placed == 0` 早退。
- **沙层版**：**选点不能按「面积最大」** —— 网格外圈多出一圈边缘格，三角面和内部一样大但密度低、会被 discard，选到那种格子拍出来几乎看不到沙（on/off 像素差掉到 61）。必须要求三顶点密度 ≥ 0.9。
- 判「旁边有没有沙」**不能用物理射线**（沙层不建碰撞，射线打到的永远是城市铺装）。改用 1.5 m 格子表查沙层自己的顶点。`get_faces()` 返回三角形汤，索引对不上 UV 数组，要用 `surface_get_arrays` 的原始顶点/索引。

### LOD 坐标 bug

`chunk["center"]` 是**节点局部坐标**（实例姿态过过 `to_self`），相机是**世界坐标** —— 直接比距离时，种植点离世界原点越远 LOD 判得越错：实测把节点放在 (-10, -22, -64)、相机贴到 8 m 外，判出来仍是远景档。之前探针把节点摆在原点（局部 == 世界）所以一直没暴露。修法：先过 `global_transform`。

### ⭐ 鱼是「看得见才算过」的资产，结构断言证明不了

`sunroom-ambience` 133/0 全绿的时候，正式场景里**一张鱼群实拍都没有**（`capture_fish_schools.gd` 是旧鱼群的工具，新系统用不上）。补了带渲染的 `tools/_probe_fish_schools.gd`（注册成 `visual-sunroom-fish-schools`）之后，第一轮就抓到两件结构断言查不出的事：

- **CrossStreet 有 1 条鱼穿进建筑**（`Proxy00516`）—— 路线中心线 121 个采样点里有 4 个本来就在建筑里，旧路线是手摆的，没在真实碰撞体上验过。
- **8 群都不成群** —— 实拍里是零散几条。量化：沿程间距均值 2.4–8.5 m，最近邻 1.84–6.29 m（5–23 个体长）。根因是鱼**沿整条路线均匀撒开**：88 m 环线上 22 条鱼，相邻平均隔 3.7 m。

实拍判据必须**不依赖读回**：同一机位开 / 关 `FishPaths` 的像素差证明鱼真的被渲染（每张至少 60 像素）；逐条球体查询证明没有鱼穿进建筑。

### ⭐ 鱼群密度探针只量「平均最近邻」，漏掉穿插

改成按群发射之后，密度探针报「最差群内最近邻 0.79 m = 2.0 体长」看着达标，但实拍里 EntryRing 中间四条、NorthLoop 七条**叠成一坨**。`_probe_fish_overlap.gd` 量化出来：同群两条鱼最近 **0.06 m = 0.16 体长**，EntryRing 11 对、NorthLoop 13 对穿插。**平均值把少数几条贴在一起完全抹掉了 —— 穿插是最小间距的问题，不是平均的问题。**

这个探针的判据本身改了三版：

1. 第一版用「欧氏距离 < 最长体长」，**比发射器的判据还粗**：两条鱼并排隔 0.3 m、纵向对齐时欧氏距离只有 0.3 m，可体侧半宽才 0.052 m，它们根本不穿插 —— 会把「并排」误报成「穿插」。
2. 第二版用世界空间 15 轴 SAT（与发射器判据互相独立），抓到 EntryRing 在 t=3.7 有 1 对交叠，而采样约束全满足 —— 说明发射器的判据漏了项。打印数值定位到：那一对鱼竖向只留 0.0083 m 余量，而着色器的整体起伏 bob 要占 0.0123 m，正好差 0.004 m。
3. 顺带证实网格中心在 `(0, 0.0218, 0.08)` **而不是原点** —— 两条体长不同的鱼，拿实例原点当盒子中心会算错半个身位。

修法：发射器的判据改成**平行盒子的 SAT**（同群共用同一朝向，三条棱轴即完整分离轴集，精确无近似），摆幅从鱼种表读、盒子中心用实测中心、间距扣掉两条鱼各自的游走量。修后世界空间 SAT 实测同群交叠 **0 对**，成群度仍达标（最差 2.2 体长）。

### ⭐ 路线必须在真实碰撞体上重解

最初定路线时的扫掠跑在 headless 的**错误碰撞体**上（见上一条「碰撞体装配会丢光旋转/缩放」）。修好碰撞体后重扫，**8 条路线里 4 条被挡**（DeepColumn 106 处 / MainStreet 21 处 / CrossStreet 20 处 / NorthLoop 38 处），旧结论「路线全程通畅」是假的。

- **竖向绕不过去**：被挡点竖向 ±14 m 都没有净空（整栋楼占满），只能水平绕。
- **`_nearest_free` 必须吸附到最大连通域**：街区里散着 16–18 个互不连通的口袋（楼间小天井），只找「最近的可通行格」会把航点吸进口袋，A* 必然无路可走。改用 4 邻域连通域标记取最大区域后，四条全部解出、被挡 0 处。
- 求解器 `tools/_probe_fish_solve_routes.gd`：栅格 A* + RDP 抽稀 + Catmull-Rom→Bezier 手柄。**改城市布局后要重跑。**

### ⭐ 朝向判据不能用「最近点切线」

`test_sunroom_ambience.gd` 原本拿「离鱼**最近**的曲线点」的切线当期望朝向。NorthLoop 在弧长 108.7 m 与 116.6 m 处有个发卡弯，两条腿空间只隔 0.26 m 而切线相反，鱼横向偏出后「最近点」落到另一条腿上 —— 4 条鱼游得完全正确（自己那段弧长的切线 · 朝向 = **1.000**）却被判成倒着游。

改成不采样曲线的判据：**过 0.25 秒后，鱼有没有朝自己面前走**。实测 170/170 条全判、0 条跳过，最差方向余弦 0.9385（DeepColumn 弯道处）—— 比旧判据更严也更准。

### ⭐ LOD 判据不能看「多数档」

鱼群紧凑之后，一条 260 m 的路线上同时有好几个群：相机离焦点鱼 9 m 时分布是 `[9, 18, 1]`，多数档是 1（中景）—— 多数档这个判据本身就问错了问题。改成看**指定那条鱼自己**落在哪一档（发射器新增 `agent_lods()`，与 `sample()` 共用 `lod_for_distance()`）。

## 正式回归

鱼群 / 海草 / 沙层此前**只有临时探针在验 —— 探针不进 runner 等于没有回归**。新增 `godot/tests/test_sunroom_ambience.gd` 并注册 `sunroom-ambience`（不需要 `visual-` 前缀，全走不依赖渲染服务器的口径）。

四段：

- `_check_fish_asset()`：FBX 蒙皮 7 骨骼权重归一、3 套动画、三档 LOD 递减、UV/顶点色、帧约定。
- `_check_fish_emitters()`：路线有长度、每条鱼在包络内、朝向跟切线、缩放合理、LOD 按距离分档。
- `_check_seaweed()`：每丛种上、每株脚下有沙、三档 LOD。
- `_check_sand()`：踩踏 / 悬空 / 扬沙 / 窗口滑走。

### 断言口径

| 对象 | 用 | 不用 |
|---|---|---|
| 鱼群 | `agent_transforms()` / `agent_world_positions()` | `MultiMesh.get_instance_transform()`（headless 读回恒等） |
| 海草 | 种植器自记的 `_plant_positions` | 同上 |
| 沙层压痕 | `stamp_at()` 直接读压痕图 | 采样屏幕像素 |

### 写测试时改错的两处判据

- **LOD 基准必须是「某条鱼的实际位置」**，不能用 `emitter.global_position`（那是曲线起点，鱼沿几十米曲线分布，相机贴起点时仍判远景档 —— 第一版因此 6 条全红）。
- **沙层压痕窗口跟随潜水员**：验「压痕不消失」必须让角色留在压痕附近；验「悬空不留痕」要用窗口内的点。角色走远后整窗丢弃是**有意的内存边界**，不是 bug。已新增一条「窗口滑走后旧压痕丢弃」把设计固化成断言。

## 验证

引擎 Godot 4.7.2.stable，Metal 4.0 / Forward+ / Apple M6。

| 检查 | 结果 |
|---|---|
| `sunroom-ambience` | **133 checks, 0 failures**（exit 0） |
| `visual-sunroom-fish-schools` | **36 checks, 0 failures**（exit 0）—— 八条路线近景与群像各 8/8、像素差证明 8/8 真被渲染、穿模 0 条、焦点鱼在 9/36/110 m 分落近/中/远三档 |
| `_probe_fish_overlap.gd` | 同群交叠 **0 对**（世界空间 15 轴 SAT）、跨群最多 2 对（DeepColumn t=120）、采样未满足约束 0 条 |
| `_probe_fish_schools_density.gd` | 最差群内最近邻 0.94 m = 2.2 体长（判据 < 3 体长）、穿模 0/170 |
| `_probe_fish_sweep.gd` | 八条路线全程通畅 8/8（修碰撞体后重扫） |
| 新朝向判据（一次性核对，已移出工程） | 170/170 条全判、0 条跳过、最差方向余弦 0.9385 |
| `sunroom-collision` | PASS（exit 0） |
| `underwater-experience` | PASS（exit 0） |
| `sunroom-underwater` | 80 checks **1 failure**（exit 1）= HEAD `be00d554` 基线红 |
| `_probe_seaweed_layout.gd` | 19 checks, 0 failures |
| `_probe_fbx_skin.gd` | 7 骨骼、3 个 bind、3 套动画（各 14 轨道）、权重和≠1 的顶点 = 0 |
| `_probe_collision_modes.gd` | headless 与带渲染的 solar_base 碰撞体包围盒修后完全一致 |

`sunroom-underwater` 的红项 `every retained instance still points at the same packed component` 比对的是本地布局实例的 `scene_file_path`，在 HEAD `be00d554` 就存在，与本轮改动无关。

证据：`/Users/zyq/work/sea-work/verification/20261210-203803-fish-regress2-05ce99`（`sunroom-ambience`）、`/Users/zyq/work/sea-work/verification/20261210-203101-fish-shot3-b557d4`（`visual-sunroom-fish-schools`）。

鱼群实拍：八条路线近景与群像各一张、三档 LOD 各一张，共 20 张 PNG。逐张看过关键几张 —— 修完间距后 EntryRing 十条鱼各自独立、NorthLoop 散开成一小群，不再叠成一坨。

海草实拍：八丛逐丛抓图 8/8、同框 8/8、玩家视角 4/4；四张玩家视角确认海草站在沙地上、毛边自然、无穿模。

### 门禁

`python3 scripts/check_feature_contracts.py` 报 **32 issues**。**没有做批量刷新来掩盖这些漂移**（AGENTS 第 9 条）。逐条归因如下。

| 类别 | 条数 | 归因 |
|---|---|---|
| `source hash drift: SEA-SCENE-SUNROOM-UNDERWATER-REGION` | 1 | 账本登记 `2cd77b6a…`，HEAD 登记 `f499e533…`，工作树实际是第三个数。**三处都不一致** —— 账本里这个值已被上一轮（12-07 挂 `MaterialLayout` 时）改过，但 tscn 之后又被本轮换鱼群/海草/沙层改了一次，所以两边都对不上。 |
| `source hash drift: UI-NOTEBOOK-001` | 1 | 早于本轮（12-10 鱼类图鉴轮次）。 |
| `runtime hash drift` | 29 | `refresh_runtime_inventory.py --quiet` 报 `drift: 0 | untracked/uncommitted: 29` —— 工具按 AGENTS 第 9 条刻意 SKIP，**不是「可以刷新的漂移」而是「不许刷新的漂移」**。其中本工作树相对 HEAD 有实际改动的 24 条，多数来自 12-07 收藏品 / 12-09 天空 / 12-10 钓鱼等更早轮次；本轮三件套只碰了其中 4 条（`sunroom_region.tscn`、`sunroom_region.gd`、`sunroom_region_collision.gd`、`run_verification.py`）。 |
| `derived feature index stale` | 1 | `--sync` 只在 `not issues` 时才写 `docs/generated/feature_index.json`，要先提交工作树才能同步。 |

⚠️ **三件套的 12 个新文件（发射器 / 海草 / 沙层源码、着色器、图集、FBX、烘焙产物、新测试）全部不在 `runtime_resource_inventory.json` 里** —— 清单不是自动扫描的，而是每轮交付时逐条登记的。这不影响门禁（门禁只查已登记条目），但意味着这批文件目前没有任何内容基线。

对照：在 `git worktree add --detach` 出的 HEAD（`be00d554`）上跑同一脚本是 **4 issues**（两条 `broken link` 指向仓库根的 `outputs/*.zip` + 两条对应账本链接），与本轮无关。HEAD 与工作树的 47 vs 49 features 差额来自 `fishing` / `home_expansion` 两个未提交的新功能目录。

按 AGENTS 第 3 条跑了 `--sync`：脚本在 `issues` 非空时不写任何文件（`if not issues and sync`），所以这一步对当前工作树是空操作，等提交后重跑才生效。

## 遗留

- **三件套只覆盖家园海底**，未接旧九图。
- **鱼群不参与捕鱼 / 图鉴 / 存档**，纯观赏（承 R05）。
- **没有性能实测数据**：三角面与 draw call 数已量（鱼群每档 1 个 draw call、海草 25 块 × 每档 1 个、沙层 36 块），帧率未测。
- **沙斑内部仍有约 609 个点（20%）沙面低于铺装**，最深 0.498 m，集中在 xz=(82..86, -118..-112)。已确认主要是头顶架空结构造成的假阳性，未做进一步处理。
- **新资产未登记进资产分账本**：`SEA-UW-FISH`（`sea_fish.fbx`）、海草图集、沙层烘焙产物都还没有 AssetID，`scenes.json` 里只有海面的 `scenic_sea_fish_schools`（不同资产）。按 AGENTS 第 9 条标为 pending，不批量更新哈希。
- 临时探针从 62 个清到 10 个（被源码 / 着色器 / 场景注释引用的必须留，`seaweed_layout.tscn` 明确写了「改城市布局或沙层后重跑 `_probe_seaweed_sites.gd`」）。备份在 `/tmp/sea_probe_backup/`（124 文件 / 560K）。本轮鱼群新增 7 个：留 `_probe_fish_solve_routes.gd`（路线求解器）、`_probe_fish_sweep.gd`（路线扫掠复核）、`_probe_fish_overlap.gd`（穿插 SAT）、`_probe_fish_schools.gd`（实拍验收，已进 runner）、`_probe_fish_schools_density.gd`（成群度）；`density` / `solve` / `map` / `levels` / `regions` / `tangent` / `heading_check` 七 个是一次性定位用的，已移出工程，备份在 `/tmp/sea_probe_backup/fish_cleanup/`。
- **跨群鱼偶发擦身而过**：同一条路线上不同群在发卡弯处可能迎面穿过（实测 DeepColumn 在 t=120 秒有 2 对交叠）。当前只约束了同群间距，未做跨群约束。
- `fish_school_visual.gd` 仍被海面 `sea_props.gd` 用（水面装饰鱼群，未动）。
