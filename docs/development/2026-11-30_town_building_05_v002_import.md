# 拉取远程 + 小镇建筑05 v002 重新导入（2026-11-30）

[资产账本](../features/asset/ledger.md) · [位置台账](../features/world/placed_positions.md) · [上一版接入记录](2026-11-29_town_building_005_runtime.md)

## 一、拉取

远程 `8010518a → 621f3075`（`feat(assets): 调整小镇建筑05外棱与建模规则`，19 文件）。
本地是远程祖先，可以快进。

**本地有一大批未提交改动**（336 删除 / 287 修改），其中 6 个与远程重叠，按性质分两类处理：

| 文件 | 性质 | 处理 |
|---|---|---|
| `.agents/skills/.../SKILL.md`、`references/underwater-scenery.md`、`docs/features/asset/spec.md` | 行尾幻影（`git diff` 为空） | 还原到 HEAD，不重算哈希 |
| `assets/registry/current_source_index.json` | 派生文件 | 取远程版的三条 005 记录，其余保留本地 |
| `assets/registry/ledgers/scenes.json` | 双方都改但**区域不重叠** | 以本地为底，只替换 005 三条 |
| `docs/features/asset/ledger.md` | 双方都在文末追加 | 三方合并，本地各节在前、远程 v002 一节在后 |

`scenes.json` 没用文本合并（JSON 冲突块没法看），改成读两份 JSON 做语义合并：
远程只改了 3 条（`SEA-SCENE-WATER-BUILDING-005` 及 ABOVE/UNDERWATER，v001 → v002），其余 1167 条未动。

三个新 blend 逐个用 `git hash-object` 校验，与提交里的 SHA 一致，部分克隆没留缺口。

## 二、Skill 安装

`.agents/skills/sea-scene-component-authoring` → `~/.workbuddy/skills/sea-scene-component-authoring`，
先备份到 `~/.workbuddy/skills/.backup_sea-scene-component-authoring_20261130_1700`。

用 `rsync --exclude resources/`：已安装版多一个 `resources/palettes/`，仓库里没有，保留不动。

**这次规则的核心变化**（直接决定 v002 怎么建的）：

> 卡通外露凸棱采用**向外凸出的单段实体倒角**。以设计主平面及其边界为基准，在外侧预留体积，
> 再用一条斜面连接扩出的边和主体平面。保住主面的视觉宽度与标高。

即：不再是往里削的多段圆角，而是往外扩一段的斜面，主体面尺寸和标高不变。

顺带发现一处已安装版落后：`references/above-water.md` 里仓库版多一句
「楼层区02不制作文字招牌」，同步后已一致。

## 三、005 v002 重新导入

### 源结构变了

v001 用一个大集合 `A · 水上商住楼与平台` 装零件；v002 改成 **01–37 号分组集合**，
没有总集合了。所以导出改成「取场景 01 的全部网格」，而不是按集合名挑件。

两个包的关键参数：

| | 水上 | 水下 |
|---|---|---|
| 场景 | `01 · 小镇建筑05｜水上独立源` | `01 · 五层水下底座｜连续结构` |
| 落装帧 | **216** | **38** |
| 网格 | 82 | 2 |
| 三角面 | 195,376 | 4,122 |
| 包围盒（Blender） | −9.658,−6.728,0 → 8.758,6.218,15.7585 | −9.28,−8.035,−47.24 → 8.96,5.19,0 |

**落装帧这一步不能省**：v002 的零件带 216 帧落装动画，父级空物体只有在第 216 帧才是成品姿态。
不定帧直接烘 `matrix_world`，量到的包围盒和导出姿态都会错。

### 导出结果

`tools/blender/water_building_005/v002/export.py`（由 v001 版本改写），
三个断言全过：三角面 195,376 / 4,122 与源 manifest 逐位一致，包围盒误差 < 1e-3，
水上底面与水下顶面都在 Z=0，UV 抽样 0 出格。

**GLB 从 52 MB 降到 14.56 MB**（水上）/ 0.24 MB（水下）。

### 预制体的一个坑

v001 的预制体按**对象名**写 `surface_material_override`（91 个节点）。v002 里 25 件对象的
重名后缀从 `_001` 变成了 `.001`（Godot 的 glTF noding_version 不同），照搬旧名字会直接失效。

更麻烦的是：抽查发现 `木制陈列柜 2.001` 和 `2.002` 两件的**材质槽顺序互换了**
（`matte/metal/gloss` ↔ `matte/metal`），说明按名字或按顺序推断都不可靠。

所以改成让脚本读 **Godot 实际导入后的节点树**（`godot/tools/dump_glb_surfaces.gd` 输出），
每个节点的每个表面按它真实的材质名映射角色。这样无论源怎么改后缀、怎么调槽序都不会错。

`tools/godot/water_building_005_import.py` 也顺手改成从 `export_manifest.json`
读版本与包围盒，不再硬编码 v001 的 `size = Vector3(18.22, 2.0, 12.85)`。

### 验证

| 项 | 结果 |
|---|---|
| 主场景 headless 加载 | 无缺失引用（仅既有存档告警） |
| 材质覆盖 | 116 个表面 **全部**走 ShaderMaterial，无白模 |
| 着色器分布 | `sunny_palette.gdshader` 97 / `sunny_palette_gloss.gdshader` 19 |
| 水面阻挡 | 14 个矩形，覆盖 28.8 × 20.4 m、总面积 550.4 m² |
| 碰撞盒 | 按新包围盒推导：18.416 × 2.0 × 12.946，中心 (−0.45, 1.0, 0.255) |
| 实拍 | `godot/outputs/wb005v2_a/b/c.png` |

## 四、位置台账的连带处理

拉取后跑台账校验，发现主场景里多个结构被手动摆过（你说过会自己调），我按
「main.tscn 是唯一真值、参考位不动」的规则同步了实测位：

| 节点 | 原实测位 | 现实测位 | 缩放 |
|---|---|---|---|
| water_building_005 | (210, 1.12, 178) | **(147.08, −1.373, 111.39)** | **1.555** |
| tunnel_floor_03 | (175, 1.12, 139.93) | (314.30, 1.905, 159.66) | 1.535 |
| floating_shop | (147.57, 1.12, 143.89) | (155.71, 1.12, 179.11) | 1.0 |
| rooftop_arcade | (148, 1, 163) | (148, 1, 205.87) | 1.0 |
| tropical_flower_house | (255, −0.815, 250) | (204.39, −0.815, 129.71) | 3.0 |
| pastel_flower_harbor | (225, −2.855, 285) | (234.15, −2.855, 160.86) | 3.0 |

> `zones.json` 的 `origin` 存的是**带入时参考位**，不随手摆变动 —— 我第一次误把它同步成了实测位，已按台账「参考位」列回填，恢复一致。

### solar_flower_house 已确认由用户手动删除

`World/SeaStructures/solar_flower_house` 节点与 ext_resource 在 main.tscn 里都不存在，
经用户确认是手动删除。台账行已移入「历史撤下记录」；
包装场景 `scenes/facilities/solar_flower_house.tscn`、GLB 与材质**都保留**，需要时可随时重新带入。

### 005 的一个新问题：水下基座插进海床

新位置 (147.08, 111.39) 的**海床只有 −21.06 m**（原参考位是 −61.99）。
而水下基座 47.24 m × 1.555 = **73.5 m**，按当前 Y=−1.373 会插入海床约 52 m。

水下件是纯观赏、无碰撞、水下不可见，所以我没有擅自改标高或缩小。
要基座完整露出，需要换到 ≥75 m 水深的位置，或把缩放调回 ~0.6 以下。

## 五、契约与基线

| 项 | 结果 |
|---|---|
| `check_placed_positions.py` | 46 个结构，剩 2 项：water_building_001 既有偏差 + solar_flower_house 节点缺失 |
| `check_feature_contracts.py` | **660 项**（拉取前 662；差值来自我顺手修掉的两处既有不一致，无新增） |
| 架构检查 | PASS，0 issues |

登记方式照旧：本次有意修改的 6 个文件把旧哈希移入 `previous_sha256` 并写 `audit_note`；
新增 12 条 v002 源/导出件登记。未做批量刷哈希。

## 六、复现

```bash
# 1. 导出（v002）
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python tools/blender/water_building_005/v002/export.py

# 2. Godot 导入
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot --editor --quit

# 3. 转储节点树（预制体生成器读这个，不猜名字）
for p in above_water underwater; do
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path godot \
    --script res://tools/dump_glb_surfaces.gd \
    -- --scene=res://assets/models/facilities/water_building_005/water_building_005_$p.glb \
       --out=$PWD/sea-work/tmp/wb005_$p.json
done

# 4. 旧版重建材质与预制体（历史复现；不要覆盖已接入玩法的正式预制体）
python3 tools/godot/water_building_005_import.py
```

## 2026-12-02 首层泊位与透视

- 复用 v002 自带的临水砖面。`water_building_005.tscn` 声明碰撞、船位、靠泊检测、落脚和首层商铺通路，`water_building_005_zone.gd` 接入现有区块、船岸交接和阻挡收集。保留 GLB、船壳阻挡和 Main 手摆；`zones.json` 保留初摆参考位。
- 透视只应用到水上视觉树，以玩家位置为中心淡化挡视线的表面；材质保留已有色板、玻璃、发光与质感设置，失去目标后恢复原引用。水下底座、脚下拼木、临水砖面及承台不淡化。
- `visual-water-building-005-access`（隔离实窗）29/0，退出 0；验证净空、正式 E 命令往返及真实胶囊进入首层。实拍 `town05-interior-before.png` / `town05-interior-after.png`。二层外梯、二层住宅、屋顶玩法以及夜间观感未验，不列为交付。

## 2026-12-02 隧道楼层区01水花

- 区01此前以步行矩形为种子，并且矩形只加世界平移，未吃旋转缩放。现由 `StreetAndRail` 与平均海面相交生成泡沫，已声明几何来源的设施不再叠加步行矩形。静态实例按每次构图时的当前变换计算，不每帧重建距离图。
- `visual-tunnel-shoreline` 6/0、`shore-distance-cache` 119/0、`occlusion-reveal` 25/0，均退出 0。正式场景验证新截线确实入图、旧错位线无种子；平移、旋转和水平缩放重切后误差小于 1 cm。实拍 `tunnel-shoreline.png`；本轮未另拍双水面并列对比。
- 摆位 51/0、架构校验通过。全库契约检查仍退出 1（660 项），涉及既有分账本、链接和哈希问题；本轮修改的资源没有剩余哈希漂移。

## 2026-12-03 大型建筑分层剖切与船后透视

- `occlusion_reveal.gd` 根据场景声明的室内、楼梯与楼层高度切换完整楼层；保留本层和下方支撑，只切本层近侧遮挡。下一层随楼梯实际登高渐显，而非按时间固定切层。05 水上材质保留原调色板，区01仅处理水上视觉树。`Main` 只注入玩家、相机和现有移动状态。
- 船侧从角色小圆孔改为以船员焦点与建筑整体投影计算宽幅窗口；投影必须覆盖屋顶，避免浅俯角时出现悬空楼层。05 的独立底层地板、码头和承台不绑遮罩；区01混合几何保留基面以下的片元。离开后恢复原材质，未改两栋建筑在 Main 中的摆位及水花路径。
- 05 增加与可见踏步吻合的连续坡面、转台、门槛、护栏及二层住宅行走面；用原正式泊位往返，真实胶囊逐段登梯入门、下楼返船。未接入通屋顶的梯子；区01高级楼层有表现配置，本批仅验证表现，不签署高层实际通行。
- 隔离运行 `visual-water-building-005-access` 47/0，`occlusion-reveal` 31/0，`visual-tunnel-shoreline` 6/0，`shop-sightline` 968/0，全部退出 0。真实渲染：首层对照、外梯过渡、二层、船后同机位对照，以及隧道水线；本批未测夜间、低端性能及玩家手动输入。架构校验、摆位 51/0 与 diff 检查通过。

## 2026-12-03 划船视线使用房屋实体

- 旧判据只查建筑总包围盒，还会在船处于包围盒水平投影内时提前拒绝。现改为物理帧从当前海面镜头向船员躯干及附近五点发射有限线段。实际房屋碰撞命中才启动宽幅透视；持续无命中后恢复，0.10 秒暂留避免掠边闪烁。不移动镜头，也不改变船体或步行碰撞。
- 区01复用 `StreetAndRail` 实体，05 复用 `GroundCollision`；05 的屋顶露台板及梯间壳用原网格派生相机专用碰撞，不供走路或挡船。射线不查水面、船和交互区域，并裁掉底层地板高度带。原宽幅窗口、室内分层与礼品商店独立逻辑不变。
- 隔离证据批次 `sailing-sightline-final-54135b`：05 实窗 52/0（真实船体从空隙行驶至房屋背面，再越过房屋边缘；另核对原材质恢复和相机位姿）、区01透视逻辑 31/0、商店 968/0、相机 21/0，四项退出 0。真实渲染有 `town05-boat-before.png` 和 `town05-boat-after.png` 同机位对照。专项无预期失败；未验其他建筑、所有绕行角度、低端设备与人工手感。架构、摆位和差异格式通过。全库契约同步及检查均退出 1，仍为既有 660 项，本轮涉及的条款和资源未新增报错。
