# 2026-12-20 · 一块蓝布，一张旧屋图

[从菜园到第一间屋](../systems/garden_to_home.md) · [小满的日历](../systems/sea_paradise.md) · [扩地和封顶实录](../../sea-work/SeaGardenDIY.mp4) · [花园日常实录](../../sea-work/BlueCloth.mp4)

## 设计与框架核对

初见木头叔就能打开所有配方，原本菜园扩种与造房没有先后关系。现在新旅程可以先在屋前种一格，去制造区用现成六畦，也能用首漂额外送的两块木板和一捧土添一小畦。学种、学扩地、得图和封顶都有居民的来信或真实操作作为起因。收到图即可留存，学会种法仍需自己备种。固定木屋升级与小满的五封信保留自己的玩法。

- **主线**由 JourneyProgress 记事，读取 FarmModel、出货、TidePost、潜水返航、施工完工与小满扎根事件。信件仍归 TidePost。旧旅程无 garden 字段时保留既有权限，测试全开保留。
- **种植**从完整作物表派生当前品种。笔记、地格、商店、温室同口径，购买和开工时再核对，旧作物与领货仍走完整表。新档提前持有种子不会越过教学。
- **建造**由 BuildingService 接收配方查询，手册隐藏未学卡片和空分类。原版在门口搭屋顶时，5.086335 米高的墙顶超出 3.1 米施工高差。现在屋顶和横梁能取已完工立柱、门墙、窗墙或实墙的有效承重点，站在支撑所在楼层即可施工。船上不放宽，陆上仍要求距离构件占地不超过 2 米。自动瞄准、手动换层、鼠标、键盘提交使用同一支撑规则。教学按合法完工的屋顶件判断，无需强行封闭四面。
- **家园**新增八处修屋对话、十六则照料中的回信和五则结尾日常。小满的蓝布从晾绳到猫窝，剩下一角铺在桌上。花从楼梯口开到海边。原有游戏日历、寄件日期与树的生长日决定近况。信、居民对话和观察入口共用现有界面，无新增领奖按钮、签到或计时器。

## 实机分段验收

Godot 正式主场景，统一由 scripts/run_verification.py 隔离用户数据。以下编号对应同级 sea-work/verification 目录。两部均为无音轨 H.264、1280×720、24 fps。用 FFmpeg 逐帧完整解码，并抽看关键镜头。

| 成片 | 批次与结果 | 实际经过的入口 | 录制条件 |
|---|---|---|---|
| [扩地、来信和封顶](../../sea-work/SeaGardenDIY.mp4) | 20261220-004550-diy-garden-eb6588，DIY_GARDEN=1，visual-home-projects-video，18 项，退出 0，1146 帧，47.75 秒 | K 手册选土、确认施工、L 查看阿海来信。站在门口从手册选平顶，自动高度预览，Enter 扣 10 块木板，施工结束才看到桌椅 | 注入初见、首浇、收成与带泥返航经历，预置材料、位置、镜头、时间和光标。底板与四墙走施工服务。真正从屋顶箱带泥返航另有专项 |
| [小满的蓝布](../../sea-work/BlueCloth.mp4) | 20261220-003149-bluecloth-home-8aad0c，WARM_PORCH=1，visual-canopy，17 项，退出 0，1134 帧，47.25 秒 | 九次换天完成修复，五次寄件，蓝布收起、两猫安家、花苞开放、生活页查看小满来信、晚灯与汤桌 | 使用测试全开，事先备齐物资。调用实际寄件与日历，指定拍摄时刻、镜头，省略出海收集时间 |

## 自动回归

| 批次 | 结果 |
|---|---|
| 20261220-003932-porch-final-c5dd68 | 17 个专项退出 0。dive-progression 91 项，实际定位营养箱、模拟满包、开箱、取瓶、采泥、水下未得图、上浮才得图。测试把角色放在目标附近。另含 journey 95、tide-post 62、canopy 436、grove-deck 94、grove-season 193、ranch-life 88、farm-day-change 23、farming 43、shop-rules 258、npc-careers 87 和 6 个建造专项 |
| 20261220-004230-garden-continuity-24f23b | 13 个专项退出 0。first-days、save-reset、initial-planters、walk-on-planters、building-integration、workshop-dock、fishery、building-open-rules、canopy、tide-post、ranch-life、grove-season、journey。覆盖起始六畦、换档、照料变化、温室、阿汐首单与小满寄图 |
| 20261220-004618-garden-ceiling-6a6c65 | 封顶修正后 home-projects 58、building-ui-unified 76、building-kit 225、building 74、building-5m-rules 446、building-5m-experience 598、building-join 37、keyboard-building 47、building-integration 48、building-save-compat 39 均退出 0。另见下方海上建造复核 |
| 20261220-004949-ocean-current-695343 | building-ocean 34 项，退出 0。以停船近距起板、实体码头上下船、海上培养土播种、泊位和作物存读、占用保护和离泊后拆除退款覆盖现行玩法 |

首版录制的屋顶由测试直接调用施工规则搭建，掩盖了角色触达问题。最终版改成在门口预览和实际按键封顶。海上专项原测试调用已经移除的 WaterNavigation.plan_route_to 后停滞，结束该失效进程，记录为退出 -15。测试已更新并单独复验。各批次按专项名取最终结果，合计 31 个专项、4137 项检查，包含两段录像。

## 范围

录制使用分段情境，未做从新建存档连续游玩一个月的人工平衡验收，也未核验低端设备。部分场景日志仍有导航烘焙精度、停靠标记控件锚点和退出时 ObjectDB 实例未释放警告。未修改用户摆放的建筑、旧档内容或手摆场景位置。
