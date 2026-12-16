# 家园潜水员装备与动作

## 接入契约

家园入口为 `sunroom_region.tscn / DiverVisual / DiverCharacter`。沿用 `Character` 的运行时外观、21 骨肢体蒙皮、`BodyPivot` 和 `arm.R.tip / RightHandAttachment / ItemSocket`。原角色由 `avatar_visual.gd` 和 `character.gd` 装配，基线没有可替换的整人 GLB。装备只随角色显示，控制器独占位移、碰撞、空气、状态与镜头。家园的捕捉事件由玩法发出，模型和动作不判定成功，也不写存档。旧九张图沿用既有装备。

新背包沿用 `BodyPivot/DivingEquipment`，保持脚蹼和面罩。三件捕捉用品均属 held 类，局部前向 -Z、上向 +Y，米制，根为单位缩放。角色手部挂点与工具 `HoldAnchor` 对齐。每件的 `Tip` 给出纯视觉起点。海上库存、丢弃与碰撞不参与本组资产。

验证入口包括 `test_dive_control.gd`、`test_dive_maps.gd` 和家园实景录制。检查切换、悬浮、游动、瞄准、收网与回退，沿用既有游动控制和短臂镜头净空规则。

## 制作与验证记录

- `art_source/items/tide_capture/v001/` 保存四份独立模型源和 `capture_actions.blend` 动作源。每份模型保留可编辑组件集合，导出时重开已保存原稿，仅选择合并输出并三角化。四个 GLB 都只有一个网格和一个材质。顶点色控制珐琅配色，共用运行材质，无额外贴图。
- `godot/assets/models/items/tide_capture/v001/` 与 `godot/scenes/components/items/tide_capture/v001/` 分别存放模型和独立预制场景。物品域登记泡泡环、潮网、回声铃，角色域登记背包。各自 manifest 记录上下界、握点、版本和 SHA-256。
- `capture_motion.gd` 是从 Blender 六个姿态控制节点采样的 30 Hz 动作数据，`capture_outfit.gd` 消费这组数据。持握和瞄准循环播放，切换、出手、收网、捕获和受击单次播放。脚蹼尖端随蹬腿受力弯曲，靠墙时减弱动作。瞄准时保留原背包位置，工具向持握侧偏转以让出面部轮廓。
- 调用 `DiverVisual.set_capture_pose(index, aiming, target_world)` 选择工具，0、1、2 依次为泡泡环、潮网、回声铃，-1 收起。调用 `capture_action` 触发 `cast`、`reel`、`caught` 或 `hit`。特效读取 `capture_origin()` 返回的世界坐标。恢复旧表现时移除家园装备适配器并显示原气瓶，其他地图不受影响。

| 资产 | 三角面 | 局部高度 |
|---|---:|---:|
| 珍珠泡泡环 | 7,572 | 0.786 米 |
| 编织潮网 | 8,996 | 0.715 米 |
| 回声铃 | 7,304 | 0.562 米 |
| 罗盘双瓶背包 | 5,268 | 0.535 米 |

四份模型首轮实机检查发现自动材质没有启用顶点色，已在装配时统一绑定顶点色材质。独立可视验证使用正式角色、骨骼和装备，采用独立相机与受光环境。Godot 4.7.2 Metal Forward+ 实测 41 项通过，退出码 0。验证了真实手部挂点误差小于 1 毫米、原尺寸、单件可见、顶点色、动作响应、无额外碰撞和无根位移，生成各工具正背两张截图。此测试不覆盖捕捉命中、奖励、受伤规则及完整场景光照。

复验时从工程根运行以下命令。专用入口只在本次进程向公共隔离验证器添加用例，不修改公共脚本。

```sh
python3 art_source/items/tide_capture/v001/verify.py --label capturefit visual-capture-outfit
```

本次证据在 `../sea-work/verification/20261213-123915-capturefit3-fda43b/`，日志文件为 `visual-capture-outfit.log`，截图位于该目录下的 `project/outputs/`。
