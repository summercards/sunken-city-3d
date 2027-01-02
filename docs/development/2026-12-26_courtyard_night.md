# 海心四合院 V3 · 屏风与夜灯

2026-12-26 · SEA-BUILDING R16、R71、R78、R82 · 关联 [V2 验收](2026-12-26_courtyard_v2_review.md)

## 屏风复现与修复

旧版用一个与房间对齐的长方体包住整架折屏。在游戏中用默认角色沿两个空折角走，分别还差约 54 cm 和 30 cm 就被拦住。改成三扇相接的木框，每扇各有一个随角度旋转的阻挡体。单扇模型宽 62 cm、厚 7 cm。默认角色的头发宽于半径 22 cm 的身体胶囊，实机斜靠仍可能穿面，所以只在游戏烘焙时沿每扇正反面各增加 18 cm 净距。角色中心正向停在离屏面中线约 43.5 cm 处。宽度和全局胶囊均保持原值。

用游戏 CharacterMotor 复走正反六面、两个接缝、两端和两个空折角。正反面及接缝均阻挡，原误挡路线双向到点偏差约 2 至 3 mm。下层通行、楼层剖切、移动屏风后原位释放均通过。该净距按本次默认角色实测，其他体型和头饰仍需单独复核。

## 夜景与操作

先用 V2 的入口、海心院及卧室三张同机位日景参考，通过 Nano Banana 3 制作三张蓝调夜景，再以檐下暖光、窗格透光和床边阅读光为准调灯。参考图仅供打光，几何与水面以工程为准。

- Blender 源文件为 `art_source/scenes/courtyard_house/v003/house_v3.blend`。选择第 360 帧，场景自定义属性 `hour` 为 21。用渲染视图或 F12 查看。165 个构件保留五期装配动画。灯具随施工到位后亮起。旧 V2 独立保留。
- Godot 实例化 `res://scenes/buildables/courtyard_house.tscn`。成屋含 170 个角色阻挡体，引用 `res://assets/models/courtyard_house/courtyard.scn`。海水来自游戏。7 盏檐灯与 2 盏床灯共用游戏时钟，纸罩、点光和 6 处窗格联动。木框、床头柜不发光。局部冷色补光仅作用于四合院。
- 根节点 `lamp_mode` 默认 Auto，每日 18:00 含起点至次日 06:00 不含终点。可在检查器改为 Always 或 Off。夜间单灯 30 米内有有效太阳能板时亮度提升 22%。优先使用 DaylightRig 的时间，独立预览可用 `bind_clock` 绑定 WorldClock。没有时钟时按正午处理。
- 在隔离的 Main 场景中实例化成屋并录制，未改主地图或玩家存档。本轮不包括整屋图纸发放、委托施工与读档接线、船只泊位交互、独立开关界面或模式持久化。Blender 动画保留在源文件。

## 复核方法与记录

1. Blender 后台使用 `--disable-autoexec` 重开 V3，复核施工前后、17:59 附近、18:00、午夜、05:59 附近、06:00 与正午。只读核查无错误或待复核项。通过 `tools/blender/export_courtyard.py` 导出 GLB 和装配表，两次 GLB 字节一致。
2. 将 `COURTYARD_SOURCE` 指向含 house.glb 和 assembly.json 的绝对目录，执行 `python3 -B scripts/run_verification.py courtyard-bake --label yard-courtyard-bake`，在隔离工程 outputs 下生成 courtyard.scn。核实构件、灯和屏风数量后再更新模型资源。
3. 以同一入口分别运行 `courtyard-house` 和 `visual-courtyard-house`。前者通过 273 项断言，后者在 Metal Forward+ 通过 5836 项逐帧与场景断言。实机 486 帧，24 fps。第 29 帧 18:00 亮 9 盏，第 439 帧 06:00 剩 0 盏。测试还覆盖手动模式、供电范围以及多实例材质隔离。
4. 建造回归通过，building-life 55 项，building-estate 283 项，building-save-compat 39 项，building-interior 38 项。上述存档回归覆盖已有建造内容。

交付包中的 review.mp4 前段展示黄昏与夜景，9.5 秒起展示屏风接触及绕行，16.25 秒起展示清晨关灯。三张夜景图位于 concept，游戏截图位于 stills。工程文件依赖本项目现有角色、渲染和建造系统。
