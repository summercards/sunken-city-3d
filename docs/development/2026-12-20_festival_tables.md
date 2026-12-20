# 2026-12-20 · 从摆桌到散席

[四季设计](../systems/four_seasons.md) · [本版实机影片](../../sea-work/FestivalTables.mp4) · [原有日历与四季记忆](2026-12-20_four_seasons.md)

## 交付范围

沿用 WorldClock、居民目录与对白、屋顶演出、海岛笔记邀请和 festivals 存档。SeasonFestivals 持有筹备日程、问候、分支和记录。SeasonGathering 根据时钟派发邀请、安排两位筹备人与晚宴九人、切换桌面特写。SeasonTable 和 SeasonMenu 将当日摆设和餐点合为一次场景绘制。SeasonFeast 控制座位和灯光。GroveStory 继续走共用对话输入。未移动主场景的牧场根节点。

- 每节前两天开始搭建，前一天备餐，首日白天还有一轮对话。冬 27 日切到春节筹备，日期与天气仍是冬季。春 1 日新档能看到面皮、擀面杖和橘子。
- 春节圆桌的蒸笼与花灯按选择更换，最后给门边红纸题字。读完才一并留下。旧档只写过字的记录仍然有效。回访三晚各有一道谜。夏季双舟、秋季市集和冬季围炉各有独立摆法、照明、菜单、站位和对应特写。
- 预热和节日均为主动应邀。布景按时出现，住户使用演出形象，常驻服务照常。餐点不向背包发放，筹备不要求交材料，灯谜不影响奖励或角色解锁。

## 验收批次

通过 scripts/run_verification.py 隔离，路径以工程外 sea-work/verification 为根。

| 批次 | 环境与检查 |
|---|---|
| 20261220-033749-revel-hosts-e5a55f | 无窗口。season-festivals 421、npc-rules 655、npc-clock 306、ranch-life 88、save-reset 217、canopy 436。合计 2123 项，六项均 PASS，退出码 0。 |
| 20261220-033809-revel-film-5cb968 | Godot 4.7.2 Metal Forward+，Apple M6，visual-four-seasons 86 项，退出码 0。真实 Main 录制，1600×900 原帧，导出 1280×720 H.264，24 fps，3812 帧，158.83 秒。整片解码通过，按四秒间隔抽帧复核。 |

录像按指定日期和晴天展示。使用脚本打开生活页，经按钮与键盘实际完成两年年饭、回访猜谜、各季筹备与赴宴，录下冬末转到春节布置。摄像机包含展示机位，视频无音轨，没有按正常速度连续玩完一个游戏年。录制中保留原导航半径和控件锚点警告。

初测脚本在灯笼题多发一次确定，误选第一项。去掉多余推进后再验。第一版预览暴露了金鱼灯尾挡字、夏夜人物过暗、炉火高光挡脸等问题。调整后补入筹备人，以上两批使用修正后版本。

## 静态复核

架构检查和 52 处手摆位置核对通过。主场景未改动。本轮 11 份代码、测试和录制文件均比对两次隔离工程后登记。全仓契约检查退出 1，独立的海面渲染与验证工作正在改动 scripts/run_verification.py、godot/shaders/water_absorption.gdshader、godot/src/bootstrap/main.gd、godot/src/rendering/water_surface.gd、godot/src/rendering/daylight_rig.gd，五份哈希不一致。未替这些文件更新登记。全量同步因此未写出，使用同一检查脚本的登记解析函数单独同步牧场菜单路径，复查无派生索引或节庆条款错误。另有 51 个既有外部证据链接未逐个核实。
