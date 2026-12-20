# 从楼顶鸟巢到自建房

[家园生活](../systems/ranch.md) · [建造](../systems/building.md) · [经营条款](../features/ranch/spec.md) · [实机验收视频](../../sea-work/HomeProjects.mp4)

## 设计和健康检查

- 旧流程将扩建、留种与鱼池分散在手册、屋顶和水边。保留原来的现场操作，把状态、随身材料和下一步收进建造手册。木头叔、灯伯、阿海仍各自解锁对应能力。培育页隐藏拆除工具，退出后恢复原分类与焦点。
- 先盖房、先修屋顶都能继续。温室和鸟巢留在顶层牧场，鱼池沿用水边渔场。鸟巢用四块木板，给小浪留一条普通鱼，次日即可把它安置到最近的自建平顶。长期离家无惩罚，拆顶回巢。现有鸟舍组件和海鸟模型复用为一座小屋和一只会停栖、转头、绕飞的海鸥。未移动主场景手摆建筑。
- HomeProjects 连接手册、现场距离和已有服务。背包、日历、建造与渔场各自维护数据。屋顶列表随布局变化失效，避免每次刷手册都深拷贝全屋。ranch v1 的可选鸟巢只记录留鱼日和自建构件 ID。候选日历、建筑和宠物一起检查，读档重新绑定场景。没有额外的生产时钟。
- 风险仍在多栋房屋紧挨时的选顶精度。首版按距离选完工平顶，不能在坡顶或任意点放置。没有多宠物、畜牧产出和自定义养殖配方。未做长期经济平衡、低端设备、手柄或全仓全部专项。

## 联调中发现的问题

早期批次 20261219-211229-home-unified-4d70af 的 building-5m-experience 与 20261219-211825-roof-ui-9e0488 的 keyboard-building 分别退出 1。两项旧测试依赖空开局、远程自动走到工地或已删除的 pending。保留对六块初始培养土的检查，再按现行近距离施工、键盘控制和有效泊位构造测试。无泊位的孤立高层会触发原有返航保护，读档站位测试改为合法泊位。

恢复行走覆盖后，普通步速登梯会在顶端前约 18 厘米停住。角色停在可走斜面且确实往上推时，沿切线再次用胶囊扫掠。未改手摆坐标、楼层高度和承重判定。复验按每物理帧一步输入，连续上下和半高横穿均无需退步或冲刺。第二版影片补了逐件搭房，并去掉培育页下方的建造工具栏。

## 可复核证据

Godot 4.7.2，统一由 scripts/run_verification.py 在隔离用户目录执行。批次在工程外 sea-work/verification 下。下表共 22 次专项执行，累计 4940 条断言，包含同一流程的实窗与无窗口复验。最后各项退出码均为 0，无预期故障。控制台仍有导航体素取整、部分标记控件锚点警告。

| 批次 | 覆盖 | 结果 |
|---|---|---|
| 20261219-212136-home-final-9b7563 | 无窗口。home-projects、building-5m-rules、building-ui-unified、keyboard-building、building-integration、building-save-compat、fishery、fishery-production、ranch-life、rooftop-ranch、rooftop-ranch-safety、journey、save-reset、character-motor、ground-space、walk-on-planters、farm-day-change、workshop-dock | 18 项，4238 条断言 |
| 20261219-212205-roof-experience-ad3e0c | 无窗口。building-5m-experience，包含并排、连续、楼梯接缝、拆除保护与磁盘读档 | 十阶段，598 条断言 |
| 20261219-212218-home-cut-0198f6 | Metal Forward+。visual-home-projects-video 和 visual-keyboard-building | 分别 14 和 50 条断言 |
| 20261219-212817-home-garden-00ab1d | Metal Forward+。visual-ranch-life-video，未学建造时直接经营 | 40 条断言 |

[HomeProjects.mp4](../../sea-work/HomeProjects.mp4) 为 1280×720、24 fps、1040 帧，时长 43.33 秒。测试预置已修好的楼顶、材料和权限，分段移动角色与机位，推进游戏日、调用建造服务缩短施工并实际触发鼠标按钮。片中可见搭巢、留鱼、翌日入住、拼房、搬家和拆顶回巢。字幕后加，无音轨。FFmpeg 完整解码退出 0，回看了成片关键帧。没有从零开档手动连续航行。屋顶修复和加工另见[修复与生产记录](2026-12-19_ranch_life.md)。

[RanchGarden.mp4](../../sea-work/RanchGarden.mp4) 由同版本补录，共 946 帧，24 fps，约 39.4 秒。测试场景从新旅程和破损屋顶开始，预置作物与普通鱼，定位至各处拍下修复、总装、温室留种、中途写盘读盘、笔记与风车制肥。手册尚未解锁，保留经营点直达温室的路径。日历通过睡醒命令推进。成片含字幕，无音轨，已抽查画面并完整解码。

功能契约检查通过，覆盖 50 个功能与 3430 条运行资源记录，另有 51 条历史外部证据链接未核实。架构边界与 52 处场景位置检查通过。
