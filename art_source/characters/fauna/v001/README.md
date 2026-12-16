# 珊瑚鲸鳐与三只共生小精灵

SEA-DIVE 独立生物角色首版。家园海底控制器通过 res://scenes/underwater/fauna/<名字>.tscn 实例化，仅表现层接收 set_motion(state, speed) 和 set_enraged(active)。swim、idle、attack 均为原地剪辑。移动、碰撞、交互和状态由外层持有。模型保持局部原点居中，朝向 +Z，Y 朝上，米制体长 1（极光狮鬃水母按冠顶至腕足）。展示尺寸由调用方统一缩放。无道具或装备接口，单套蒙皮、单份顶点色材质。首版回退时移除调用和注册即可，旧鱼群路径和网格保持独立。

- coral_leviathan 珊瑚鲸鳐，以珊瑚树冠、双翼和双叶鲸尾呈现体量。
- lantern_hare 灯笼兔鱼，以耳鳍、触须和发光球辨识。
- shell_puffer 螺壳河豚，以螺旋壳和圆短刺辨识。
- aurora_jelly 极光狮鬃水母，以渐变伞裙、鬃毛和长腕辨识。

制作入口为 Blender 5.3 后台运行 build.py。每个 source 目录下的 model 和 actions 文件保存同一绑定的静态网格和动画预览，导出副本在 export。GLB 在 godot/assets/models/fauna/v001。独立资产清单位于 assets/registry/manifests/fauna。项目已有海草、鱼群的共享光照参数由 uw_materials 统一维护。正式验收由独立水下区域的加载、动作切换、游戏渲染负责。

## 复核与证据

2026-12-13，使用 Blender 5.3 后台执行同目录 audit.py，重新打开 12 份源文件和导出副本，核验骨架签名、权重和、三角面数、材质数、动作变化和首尾衔接，退出码 0。模型与动作分别保存，同一版本导出采用动作文件中的已绑定几何。各版本 SHA-256 记录在清单，后续修改源文件需重导并复核。

从仓库根运行 `python3 art_source/characters/fauna/v001/review.py --import-assets`。验收记录 `20261213-123543-fauna-assets-bc79fb` 位于 SEA_WORK_ROOT/verification。隔离重导、Metal Forward+ 独立加载检查均为退出码 0。实拍图在该次工程的 `project/outputs/fauna/actors.png`。四个物种共 12 个动作，检测骨骼真实变化、体长、蒙皮材质和分实例激怒参数。无预期故障。本专项仅核对独立生物表现，场景移动、捕捉和战斗由集成测试另验。
